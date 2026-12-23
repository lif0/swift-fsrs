import FSRS
import Testing

@Test func previewMatchesAppliedRating() throws {
    let model = FSRS()
    let first = try model.nextStates(after: nil, elapsedDays: 0)
    #expect(first.again.retrievabilityBefore == nil)
    let state = first.hard.state
    let preview = try model.nextStates(after: state, elapsedDays: 0.125, desiredRetention: 0.85)
    let recall = try model.retrievability(of: state, elapsedDays: 0.125)
    for rating in Rating.allCases {
        let applied = try model.review(
            state: state, rating: rating, elapsedDays: 0.125, desiredRetention: 0.85
        )
        #expect(preview[rating] == applied)
        #expect(applied.retrievabilityBefore == recall)
    }
}

@Test func personalizedWeightsAffectSchedule() throws {
    var weights = Parameters.default.values
    weights[2] = 7
    let model = FSRS(parameters: try Parameters(weights))
    let custom = try model.review(state: nil, rating: .good, elapsedDays: 0)
    let baseline = try FSRS().review(state: nil, rating: .good, elapsedDays: 0)
    #expect(custom.state.stability == 7)
    #expect(custom.intervalDays > baseline.intervalDays)
}
