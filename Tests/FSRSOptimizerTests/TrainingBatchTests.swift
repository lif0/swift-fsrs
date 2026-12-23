import FSRS
@testable import FSRSOptimizer
import Testing

@Test func batchGradientMatchesFiniteDifferences() throws {
    let history = [answer(0, .good), answer(0.1, .again), answer(2, .easy), answer(6, .hard)]
    let data = try TrainingData(Array(repeating: history, count: 25))
    let batch = try #require(try data.batches(through: 70).first)
    #expect(batch.count == 70)
    #expect(batch.cards.compactMap { $0.weights.first }.min() == 0.0667)
    #expect(batch.cards.filter { $0.reviews.count == 3 }.count == 5)
    let weights = Parameters.default.values.map(Double.init)
    let gradient = try batch.gradient(at: weights, tape: Tape())
    checkGradient(gradient, at: weights) { w in
        batch.cards.reduce(0.0) { $0 + $1.loss(Model(w: w)) }
    }
}

@Test func capsHistoriesAndKeepsWholeCards() throws {
    let history = (0...1100).map { answer(Double($0), .good) }
    let data = try TrainingData([history, Array(history.prefix(310)), Array(history.prefix(210))])
    let batches = try data.batches(through: data.predictionCount)
    #expect(batches.map(\.count) == [209, 309, 1023])
    #expect(batches.last?.cards.first?.reviews.count == 1024)
}
