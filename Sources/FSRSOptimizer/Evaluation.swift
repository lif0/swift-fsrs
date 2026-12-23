import Foundation
import FSRS

/// Recency-weighted metrics from fsrs-rs. Lower values are better.
public struct Evaluation: Sendable, Equatable {
    public let count: Int
    public let logLoss: Double
    public let rmseBins: Double
}

private struct Bin: Hashable {
    let interval: Double
    let length: Double
    let lapses: Double

    init(days: Float, longTerm: Int, lapses: Int) {
        func bucket(_ x: Double, _ base: Double, _ scale: Double) -> Double {
            guard x > 0 else { return 0 }
            return (scale * pow(base, floor(log(x) / log(base)))).rounded()
        }
        interval = bucket(Double(days), 3.62, 248)
        length = bucket(Double(longTerm + 1), 1.89, 1.99)
        self.lapses = bucket(Double(lapses), 1.73, 1.65)
    }
}

private struct Totals {
    var residual = 0.0
    var count = 0
    var weight = 0.0
}

extension TrainingData {
    /// Scores every answer after the first on each card. Returns nil for no predictions.
    public func evaluate(_ parameters: Parameters = .default) throws -> Evaluation? {
        try evaluate(parameters, from: 0)
    }

    /// Earlier answers still advance memory when only the last segment is scored.
    func evaluate(_ parameters: Parameters, from start: Int) throws -> Evaluation? {
        let count = targets.count - start
        guard count > 0 else { return nil }
        let scheduler = FSRS(parameters: parameters)
        var states = cards.map { scheduler.initialState(after: $0[0].rating) }
        var lengths = Array(repeating: 0, count: cards.count)
        var lapses = lengths
        var bins: [Bin: Totals] = [:]
        var loss = 0.0
        var totalWeight = 0.0
        for (index, target) in targets.enumerated() {
            if index.isMultiple(of: 512) { try Task.checkCancellation() }
            let id = target.card
            let review = cards[id][target.row]
            let prior = states[id]
            states[id] = try scheduler.nextState(after: prior, review: review)
            let longTerm = review.elapsedDays >= 1
            if longTerm { lengths[id] += 1 }
            let failures = lapses[id]
            if longTerm && review.rating == .again { lapses[id] += 1 }
            guard index >= start else { continue }

            let p = Double(try scheduler.retrievability(of: prior, elapsedDays: review.elapsedDays))
            let actual = review.rating == .again ? 0.0 : 1.0
            let position = Double(index - start) / Double(max(1, count - 1))
            let weight = 0.25 + 0.75 * position * position * position
            let likelihood = actual == 1 ? p : 1 - p
            loss -= weight * log(min(0.9999, max(0.0001, likelihood)))
            totalWeight += weight
            let bin = Bin(days: review.elapsedDays, longTerm: lengths[id], lapses: failures)
            bins[bin, default: Totals()].residual += p - actual
            bins[bin, default: Totals()].count += 1
            bins[bin, default: Totals()].weight += weight
        }

        // Sum in a stable order regardless of the dictionary's randomized layout.
        let errors = bins.values.map { totals in
            let error = totals.residual / Double(totals.count)
            return error * error * totals.weight
        }
        return Evaluation(
            count: count, logLoss: loss / totalWeight,
            rmseBins: sqrt(errors.sorted().reduce(0, +) / totalWeight)
        )
    }
}
