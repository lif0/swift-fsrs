import Foundation

/// A stateless FSRS-7 scheduler. Use the same parameters for a card's entire history.
public struct FSRS: Sendable {
    public let parameters: Parameters

    public init(parameters: Parameters = .default) {
        self.parameters = parameters
    }

    /// The memory immediately after the first answer.
    public func initialState(after rating: Rating) -> MemoryState {
        let slow = parameters.values[rating.rawValue - 1]
        return MemoryState(
            clampingStability: slow, fast: slow * 0.8, difficulty: initialDifficulty(rating)
        )
    }

    // The raw Easy value is also the anchor for later difficulty updates.
    func initialDifficulty(_ rating: Rating) -> Float {
        let w = parameters.values
        return w[4] - exp(w[5] * Float(rating.rawValue - 1)) + 1
    }
}
