import Foundation
import FSRS

/// One answer with an absolute timestamp. The outer array of a dataset groups answers by card.
public struct TrainingReview: Sendable, Equatable, Codable {
    public let date: Date
    public let rating: Rating

    public init(date: Date, rating: Rating) {
        self.date = date
        self.rating = rating
    }
}

/// A reusable chronological index. Each review is stored once, including for long histories.
public struct TrainingData: Sendable {
    struct Target: Sendable {
        let card: Int
        let row: Int
        let date: Date
    }

    let cards: [[Review]]
    let targets: [Target]

    /// The first answer on each card initializes its state and has no prediction to score.
    public var predictionCount: Int { targets.count }

    /// Pass one array per card. For identical timestamps within a card the first answer wins.
    public init(_ histories: [[TrainingReview]]) throws {
        var cards: [[Review]] = []
        var targets: [Target] = []
        for history in histories {
            try Task.checkCancellation()
            guard history.allSatisfy({ $0.date.timeIntervalSinceReferenceDate.isFinite }) else {
                throw FSRSError.invalidElapsedDays
            }
            var last: Date?
            var card: [Review] = []
            for answer in history.sorted(by: { $0.date < $1.date }) {
                if answer.date == last { continue }
                let days = last.map { Float(answer.date.timeIntervalSince($0) / 86_400) } ?? 0
                guard days.isFinite else { throw FSRSError.invalidElapsedDays }
                if last != nil {
                    targets.append(Target(card: cards.count, row: card.count, date: answer.date))
                }
                card.append(Review(rating: answer.rating, elapsedDays: days))
                last = answer.date
            }
            if !card.isEmpty { cards.append(card) }
        }
        try Task.checkCancellation()
        self.cards = cards
        self.targets = targets.sorted { ($0.date, $0.card) < ($1.date, $1.card) }
    }
}
