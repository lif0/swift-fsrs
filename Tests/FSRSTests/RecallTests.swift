import FSRS
import Testing

@Test func sameDayForgetting() throws {
    let model = FSRS()
    let state = model.initialState(after: .again)
    let now = try model.retrievability(of: state, elapsedDays: 0)
    let minutes = try model.retrievability(of: state, elapsedDays: 10 / 1440)
    let hours = try model.retrievability(of: state, elapsedDays: 8 / 24)
    #expect(abs(now - 0.99999) < 0.000001)
    #expect(abs(minutes - 0.7095) < 0.0001)
    #expect(abs(hours - 0.5743) < 0.0001)
}

@Test func invalidElapsedDays() {
    let model = FSRS()
    for days in [Float.nan, .infinity, -1] {
        #expect(throws: FSRSError.invalidElapsedDays) {
            try model.retrievability(of: model.initialState(after: .good), elapsedDays: days)
        }
    }
}
