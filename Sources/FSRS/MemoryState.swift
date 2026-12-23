/// Answer buttons in the order used by FSRS review logs.
public enum Rating: Int, CaseIterable, Sendable, Codable {
    case again = 1, hard, good, easy
}

public enum FSRSError: Error, Equatable, Sendable {
    case invalidMemoryState
    case invalidElapsedDays
    case invalidRetention
}

/// The two stability traces are in days. Difficulty ranges from 1 to 10.
public struct MemoryState: Codable, Equatable, Sendable {
    public let stability: Float
    public let shortTermStability: Float
    public let difficulty: Float

    static let stabilityRange: ClosedRange<Float> = 0.0001...36_500

    /// Restores an existing memory. Use a nil state for an unseen card.
    public init(stability: Float, shortTermStability: Float, difficulty: Float) throws {
        guard Self.stabilityRange.contains(stability),
              Self.stabilityRange.contains(shortTermStability),
              (1...10).contains(difficulty) else {
            throw FSRSError.invalidMemoryState
        }
        self.stability = stability
        self.shortTermStability = shortTermStability
        self.difficulty = difficulty
    }

    init(clampingStability slow: Float, fast: Float, difficulty: Float) {
        stability = slow.clamped(to: Self.stabilityRange)
        shortTermStability = fast.clamped(to: Self.stabilityRange)
        self.difficulty = difficulty.clamped(to: 1...10)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            stability: c.decode(Float.self, forKey: .stability),
            shortTermStability: c.decode(Float.self, forKey: .shortTermStability),
            difficulty: c.decode(Float.self, forKey: .difficulty)
        )
    }
}
