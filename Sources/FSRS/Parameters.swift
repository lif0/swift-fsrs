/// The 34 FSRS-7 weights in the order used by fsrs-rs.
public struct Parameters: Sendable, Equatable, Codable {
    public static let count = 34
    public let values: [Float]

    public enum ValidationError: Error, Equatable {
        case wrongCount(Int)
        case nonFinite(index: Int)
    }

    /// Rejects malformed vectors and clips finite weights to the reference bounds.
    public init(_ weights: [Float]) throws {
        guard weights.count == Self.count else {
            throw ValidationError.wrongCount(weights.count)
        }
        if let index = weights.firstIndex(where: { !$0.isFinite }) {
            throw ValidationError.nonFinite(index: index)
        }
        var w = weights
        // Initial stability must increase monotonically from Again to Easy.
        w[0] = w[0].clamped(to: 0.0001...50)
        for i in 1...3 {
            w[i] = w[i].clamped(to: w[i - 1]...100)
        }
        for (i, range) in Self.bounds.enumerated() {
            w[i + 4] = w[i + 4].clamped(to: range)
        }
        w[26] = max(w[25], w[26])
        values = w
    }

    // The first four bounds depend on earlier weights and are applied above.
    private static let bounds: [ClosedRange<Float>] = [
        // Difficulty (4...6)
        1...10, 0.001...4, 0.1...4,
        // Long-term stability (7...14)
        0...4, 0...1.2, 0.3...3, 0.01...1.5, 0.1...1, 0...3.5, 0...1, 1...7,
        // Short-term stability (15...22)
        0...4, 0...2, 0.5...6, 0.001...1.5, 0.001...1, 0...5, 0...1, 1...7,
        // Forgetting curves (23...33)
        0.01...0.25, 0.01...0.95, 0.2...0.85, 0.5...0.99, 0.01...1, 0.1...1,
        0...0.9, 0.1...1.1, 0...1, 0...0.6, 0...0.6
    ]

    /// Standard FSRS-7 weights from fsrs-rs 7.0.0.
    public static let `default` = Parameters(defaults: [
        0.1104, 2.2395, 3.9221, 11.7841, 6.1686, 0.6457, 3.6807,
        1.9795, 0, 1.3826, 0.7024, 0.5999, 0.8146, 0.6398, 1,
        1.3207, 0.6707, 3.8668, 0.4416, 0.0934, 1.8631, 0.6162, 1.0869,
        0.1567, 0.0801, 0.2421, 0.9464, 0.1433, 0.7145, 0, 0.5667, 0.3734, 0.5333, 0.3048
    ])

    private init(defaults: [Float]) {
        values = defaults
    }

    public init(from decoder: Decoder) throws {
        try self.init(decoder.singleValueContainer().decode([Float].self))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(values)
    }
}

extension Float {
    func clamped(to range: ClosedRange<Float>) -> Float {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
