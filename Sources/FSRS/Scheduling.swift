/// The outcome of one possible rating. The interval is measured in fractional days.
public struct ReviewResult: Sendable, Equatable {
    public let state: MemoryState
    public let intervalDays: Float
    /// Nil for a card that has never been rated.
    public let retrievabilityBefore: Float?
}

/// The four alternatives for the same card at the same moment.
public struct NextStates: Sendable, Equatable {
    public let again: ReviewResult
    public let hard: ReviewResult
    public let good: ReviewResult
    public let easy: ReviewResult

    public subscript(_ rating: Rating) -> ReviewResult {
        switch rating {
        case .again: again
        case .hard: hard
        case .good: good
        case .easy: easy
        }
    }
}

extension FSRS {
    /// Schedules one answer. Pass nil and zero elapsed days for the first review.
    public func review(
        state: MemoryState?,
        rating: Rating,
        elapsedDays: Float,
        desiredRetention: Float = 0.9
    ) throws -> ReviewResult {
        let review = Review(rating: rating, elapsedDays: elapsedDays)
        let next = try nextState(after: state, review: review)
        let interval = try interval(for: next, desiredRetention: desiredRetention)
        let recall = try state.map { try retrievability(of: $0, elapsedDays: elapsedDays) }
        return ReviewResult(state: next, intervalDays: interval, retrievabilityBefore: recall)
    }

    /// Previews all ratings without mutating the card.
    public func nextStates(
        after state: MemoryState?,
        elapsedDays: Float,
        desiredRetention: Float = 0.9
    ) throws -> NextStates {
        func outcome(_ rating: Rating) throws -> ReviewResult {
            try review(
                state: state, rating: rating, elapsedDays: elapsedDays,
                desiredRetention: desiredRetention
            )
        }
        return try NextStates(
            again: outcome(.again), hard: outcome(.hard),
            good: outcome(.good), easy: outcome(.easy)
        )
    }
}
