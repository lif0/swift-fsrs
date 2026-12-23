import Foundation
import FSRS
@testable import FSRSOptimizer
import Testing

func answer(_ day: Double, _ rating: Rating) -> TrainingReview {
    TrainingReview(date: Date(timeIntervalSinceReferenceDate: day * 86_400), rating: rating)
}

@Test func ordersAcrossCardsAndKeepsFractionalGaps() throws {
    let data = try TrainingData([
        [], [answer(3, .hard), answer(1, .good), answer(1, .again)],
        [answer(0, .again), answer(0.5, .easy), answer(3, .again)]
    ])
    #expect(data.predictionCount == 3)
    #expect(data.targets.map(\.card) == [1, 0, 1])
    #expect(data.cards[0].map(\.rating) == [.good, .hard])
    #expect(data.cards[1].map(\.elapsedDays) == [0, 0.5, 2.5])
}

@Test func rejectsInvalidDates() {
    #expect(throws: FSRSError.invalidElapsedDays) {
        try TrainingData([[answer(.nan, .good)]])
    }
}
