import FSRS
import Testing

@Test func referenceIntervalsAfterFirstRating() throws {
    let model = FSRS()
    let expected: [Float] = [3.8275626e-5, 0.5974598, 4.7777247, 53.869392]
    for (rating, target) in zip(Rating.allCases, expected) {
        let interval = try model.interval(for: model.initialState(after: rating))
        #expect(abs(interval / target - 1) < 0.0001)
    }
}

@Test func higherRetentionShortensIntervals() throws {
    let model = FSRS()
    let state = model.initialState(after: .good)
    var previous: Float = .infinity
    for target: Float in [0.8, 0.9, 0.95, 0.99] {
        let days = try model.interval(for: state, desiredRetention: target)
        #expect(days < previous)
        let probability = try model.retrievability(of: state, elapsedDays: days)
        #expect(abs(probability - target) <= 0.001)
        previous = days
    }
}

@Test func intervalLimits() throws {
    let model = FSRS()
    let state = model.initialState(after: .easy)
    for target in [Float.nan, .infinity, -1, 0, 1] {
        #expect(throws: FSRSError.invalidRetention) {
            try model.interval(for: state, desiredRetention: target)
        }
    }
    #expect(try model.interval(for: state, desiredRetention: 0.9999) == 0)
    #expect(try model.interval(for: state, desiredRetention: 0.001) == 36_500)
}
