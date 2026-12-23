import Foundation
import FSRS

struct TrainingCard {
    let reviews: ArraySlice<Review>
    let weights: [Double]

    /// Score each answer before using it to update the two memory traces.
    func loss<N: ModelNumber>(_ model: Model<N>) -> N {
        var state = model.initialState(after: reviews[0].rating.rawValue)
        var loss = N(0)
        for i in weights.indices {
            let review = reviews[i + 1]
            let elapsed = N(Double(review.elapsedDays))
            let recall = model.retrievability(after: elapsed, of: state)
            let likelihood = review.rating == .again ? 1 - recall : recall
            loss = loss - likelihood.log() * weights[i]
            if i + 1 < weights.count {
                state = model.state(
                    after: state, elapsed: elapsed, rating: review.rating.rawValue, predicted: recall
                )
            }
        }
        return loss
    }
}

struct TrainingBatch {
    var cards: [TrainingCard] = []
    var count = 0

    func gradient(at weights: [Double], tape: Tape) throws -> [Double] {
        var gradient = Array(repeating: 0.0, count: weights.count)
        for card in cards {
            try Task.checkCancellation()
            let loss = card.loss(Model(w: tape.parameters(weights)))
            tape.backward(from: loss, into: &gradient)
        }
        return gradient
    }
}

extension TrainingData {
    /// Match fsrs-rs windowed training without allocating one history per prediction.
    func batches(through end: Int) throws -> [TrainingBatch] {
        guard end >= 64 else { return [] }
        var weights = Array(repeating: [Double](), count: cards.count)
        var longTerm = Array(repeating: 0, count: cards.count)
        var onlyFirst = true
        for (index, target) in targets.prefix(end).enumerated() {
            if index.isMultiple(of: 512) { try Task.checkCancellation() }
            let id = target.card
            if cards[id][target.row].elapsedDays >= 1 { longTerm[id] += 1 }
            if longTerm[id] != 1 { onlyFirst = false }
            guard target.row < 1024 else { continue }
            let position = Double(index) / Double(end)
            weights[id].append(0.0667 + 0.9333 * pow(position, 11.25))
        }
        guard !onlyFirst else { return [] }

        let order = weights.indices.filter { !weights[$0].isEmpty }.sorted {
            (weights[$0].count, $0) < (weights[$1].count, $1)
        }
        var batches: [TrainingBatch] = []
        var batch = TrainingBatch()
        for id in order {
            let count = weights[id].count
            // A long card can occupy a batch by itself. Never split its history.
            if batch.count > 0 && batch.count + count > 512 {
                batches.append(batch)
                batch = TrainingBatch()
            }
            batch.cards.append(TrainingCard(reviews: cards[id][...count], weights: weights[id]))
            batch.count += count
        }
        if batch.count > 0 { batches.append(batch) }
        return batches
    }
}
