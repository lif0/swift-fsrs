import Foundation
import FSRS
import Testing

private enum FixtureError: Error {
    case malformed(Int)
    case mismatch(row: Int, field: String, actual: Float, expected: Float)
}

private func compare(
    _ actual: Float, _ expected: Float, field: String, row: Int,
    relative: Float = 0.0001, absolute: Float = 0.000001
) throws {
    guard abs(actual - expected) <= max(absolute, abs(expected) * relative) else {
        throw FixtureError.mismatch(row: row, field: field, actual: actual, expected: expected)
    }
}

/// Each row starts from a Rust snapshot to isolate the first source of a difference.
@Test func rustReference() throws {
    let path = ProcessInfo.processInfo.environment["FSRS_REFERENCE_FILE"]
    let url = try path.map { URL(fileURLWithPath: $0) }
        ?? #require(Bundle.module.url(forResource: "reference", withExtension: "csv"))
    let text = try String(contentsOf: url, encoding: .utf8)
    let rows = text.split(whereSeparator: \.isNewline)
    try #require(rows.count >= 3)
    let models = try rows.prefix(2).map { line in
        let weights = line.split(separator: ",").compactMap { Float($0) }
        return try FSRS(parameters: Parameters(weights))
    }
    #expect(models[0].parameters == .default)

    for (index, line) in rows.enumerated().dropFirst(2) {
        let row = index + 1
        let fields = line.split(separator: ",")
        guard fields.count == 12, let group = Int(fields[0]), models.indices.contains(group),
              let raw = Int(fields[1]), let rating = Rating(rawValue: raw) else {
            throw FixtureError.malformed(row)
        }
        let v = fields.compactMap { Float($0) }
        guard v.count == 12 else { throw FixtureError.malformed(row) }
        let previous = try v[4] == 0 ? nil : MemoryState(
            stability: v[4], shortTermStability: v[5], difficulty: v[6]
        )
        let result = try models[group].review(
            state: previous, rating: rating, elapsedDays: v[2], desiredRetention: v[3]
        )
        try compare(result.retrievabilityBefore ?? 0, v[7], field: "recall", row: row)
        try compare(result.state.stability, v[8], field: "slow", row: row)
        try compare(result.state.shortTermStability, v[9], field: "fast", row: row)
        try compare(result.state.difficulty, v[10], field: "difficulty", row: row)
        try compare(result.intervalDays, v[11], field: "interval", row: row,
                    relative: 0.001, absolute: 0.0000001)
    }
}
