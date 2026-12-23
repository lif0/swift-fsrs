import Foundation

/// A rating and the time since the preceding review, in fractional days.
public struct Review: Sendable, Equatable, Codable {
    public let rating: Rating
    public let elapsedDays: Float

    public init(rating: Rating, elapsedDays: Float) {
        self.rating = rating
        self.elapsedDays = elapsedDays
    }
}

extension FSRS {
    /// Applies a rating without computing an interval. An unseen card has no prior state.
    public func nextState(after state: MemoryState?, review: Review) throws -> MemoryState {
        let days = review.elapsedDays
        guard days.isFinite, days >= 0 else { throw FSRSError.invalidElapsedDays }
        guard let state else { return initialState(after: review.rating) }

        let curve = ForgettingCurve(state: state, parameters: parameters)
        let recall = curve.recall(days)
        let rating = review.rating
        let slow = updatedStability(
            state.stability, difficulty: state.difficulty, rating: rating, recall: recall, offset: 7
        )
        // Only the fast trace uses its own recall probability.
        let fast = updatedStability(
            state.shortTermStability, difficulty: state.difficulty, rating: rating,
            recall: curve.fast.recall(days), offset: 15
        )
        let delta = -parameters.values[6] * Float(rating.rawValue - 3)
        let change = rating == .again ? delta * (recall + 0.1) : delta
        let difficulty = state.difficulty + (10 - state.difficulty) * change / 9
        return MemoryState(
            clampingStability: slow,
            fast: rating == .again ? min(fast, slow * 0.8) : fast,
            difficulty: initialDifficulty(.easy) * 0.01 + difficulty * 0.99
        )
    }

    /// Replays reviews in chronological order. Empty input preserves the starting state.
    public func memoryState(
        after reviews: some Sequence<Review>, startingFrom state: MemoryState? = nil
    ) throws -> MemoryState? {
        try reviews.reduce(state) { try nextState(after: $0, review: $1) }
    }

    private func updatedStability(
        _ s: Float, difficulty: Float, rating: Rating, recall: Float, offset i: Int
    ) -> Float {
        let w = parameters.values
        if rating == .again {
            let remaining = w[i + 3] * (pow(s + 1, w[i + 4]) - 1) * exp((1 - recall) * w[i + 5])
            return min(s, remaining).clamped(to: MemoryState.stabilityRange)
        }

        let growth = exp(w[i] - 1.5) * (11 - difficulty) * pow(s, -w[i + 1])
        let spacing = exp((1 - recall) * w[i + 2]) - 1
        let hard = rating == .hard ? w[i + 6] : 1
        let easy = rating == .easy ? w[i + 7] : 1
        return (s * (growth * spacing * hard * easy + 1)).clamped(to: MemoryState.stabilityRange)
    }
}
