import Foundation
import FSRS
@testable import FSRSOptimizer
import Testing

@Test func noPredictions() throws {
    #expect(try TrainingData([]).evaluate() == nil)
    #expect(try TrainingData([[answer(0, .hard)]]).evaluate() == nil)
}

@Test func heldOutScoreUsesAllEarlierAnswers() throws {
    let data = try TrainingData([[answer(0, .good), answer(1, .hard), answer(4, .again)]])
    let metrics = try #require(try data.evaluate(.default, from: 1))
    let scheduler = FSRS()
    let state = try scheduler.nextState(
        after: scheduler.initialState(after: .good), review: Review(rating: .hard, elapsedDays: 1)
    )
    let p = Double(try scheduler.retrievability(of: state, elapsedDays: 3))
    #expect(metrics.count == 1)
    #expect(abs(metrics.logLoss + log(1 - p)) < 1e-8)
    #expect(abs(metrics.rmseBins - p) < 1e-8)
}
