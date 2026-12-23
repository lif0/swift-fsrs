import FSRS
import Testing

@Test func lapseCapsBothTraces() throws {
    let model = FSRS()
    let state = model.initialState(after: .easy)
    let next = try model.nextState(after: state, review: Review(rating: .again, elapsedDays: 12))
    #expect(next.stability <= state.stability)
    #expect(next.shortTermStability <= state.shortTermStability)
    #expect(next.shortTermStability <= 0.8 * next.stability)
    #expect(next.difficulty > state.difficulty)
}

@Test func replayResumesFromSnapshot() throws {
    let model = FSRS()
    let reviews = [
        Review(rating: .again, elapsedDays: 0),
        Review(rating: .good, elapsedDays: 1 / 1440),
        Review(rating: .hard, elapsedDays: 0.25),
        Review(rating: .easy, elapsedDays: 5)
    ]
    #expect(try model.memoryState(after: []) == nil)
    let snapshot = try model.memoryState(after: reviews.prefix(2))
    let resumed = try model.memoryState(after: reviews.dropFirst(2), startingFrom: snapshot)
    #expect(try model.memoryState(after: reviews) == resumed)
    #expect(try model.memoryState(after: [], startingFrom: snapshot) == snapshot)
    #expect(throws: FSRSError.invalidElapsedDays) {
        try model.memoryState(after: [Review(rating: .again, elapsedDays: -1)])
    }
}
