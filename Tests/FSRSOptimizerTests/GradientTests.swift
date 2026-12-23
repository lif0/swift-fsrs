import Foundation
import FSRS
@testable import FSRSOptimizer
import Testing

func checkGradient(_ gradient: [Double], at weights: [Double], evaluate: ([Double]) -> Double) {
    for index in weights.indices {
        let step = 1e-6
        var plus = weights
        var minus = weights
        plus[index] += step
        minus[index] -= step
        let expected = (evaluate(plus) - evaluate(minus)) / (2 * step)
        #expect(abs(expected - gradient[index]) < 1e-5 * max(1, abs(expected)), "weight \(index)")
    }
}

@Test func recallMatchesSchedulerAndFiniteDifferences() throws {
    let weights = Parameters.default.values.map(Double.init)
    let scheduler = FSRS()
    let reviews: [Review] = [
        .init(rating: .hard, elapsedDays: 0.05), .init(rating: .again, elapsedDays: 3),
        .init(rating: .good, elapsedDays: 0.01), .init(rating: .easy, elapsedDays: 2)
    ]
    for first in Rating.allCases {
        func recall<N: ModelNumber>(_ model: Model<N>) -> N {
            var state = model.initialState(after: first.rawValue)
            for review in reviews {
                state = model.state(
                    after: state, elapsed: N(Double(review.elapsedDays)), rating: review.rating.rawValue
                )
            }
            return model.retrievability(after: N(4), of: state)
        }

        let tape = Tape()
        let output = recall(Model(w: tape.parameters(weights)))
        var gradient = Array(repeating: 0.0, count: weights.count)
        tape.backward(from: output, into: &gradient)
        checkGradient(gradient, at: weights) { recall(Model(w: $0)) }

        var state = scheduler.initialState(after: first)
        for review in reviews { state = try scheduler.nextState(after: state, review: review) }
        let p = try scheduler.retrievability(of: state, elapsedDays: 4)
        #expect(abs(output.value - Double(p)) < 1e-5)
    }
}

@Test func schedulePenaltyMatchesFiniteDifferences() {
    let weights = Parameters.default.values.map(Double.init)
    let penalty = SchedulePenalty.penalty(weights)
    #expect(penalty.value > 0)
    checkGradient(penalty.gradient, at: weights) { SchedulePenalty.penalty($0).value }
}
