import Foundation
import FSRS
@testable import FSRSOptimizer
import Testing

// Matches Tools/RustReference/src/bin/optimizer.rs, with one second between cards.
private func sample(cards: Int) throws -> TrainingData {
    let histories = (0..<cards).map { id in
        var day = Double(id) / 86_400
        return (0...10).map { round in
            let code = (id * 17 + round * 31 + id * round * 7) % 101
            let rating: Rating = switch code {
            case 0...28: .again
            case 29...46: .hard
            case 47...84: .good
            default: .easy
            }
            day += [1, 4, 7].contains(round) ? 0.125 : Double(round)
            return answer(day, rating)
        }
    }
    return try TrainingData(histories)
}

@Test func rustOptimizerReference() throws {
    let path = ProcessInfo.processInfo.environment["FSRS_OPTIMIZER_REFERENCE"]
    let url = try path.map { URL(fileURLWithPath: $0) }
        ?? #require(Bundle.module.url(forResource: "optimizer", withExtension: "csv"))
    let text = try String(contentsOf: url, encoding: .utf8)
    let rows = text.split(whereSeparator: \.isNewline).dropFirst()
    try #require(rows.count == 4)
    for row in rows {
        let fields = row.split(separator: ",")
        try #require(fields.count == 6 + Parameters.count)
        let cards = try #require(Int(fields[0]))
        try #require(fields[1] == "true" || fields[1] == "false")
        let penalties = fields[1] == "true"
        let scores = fields[2...5].compactMap { Double($0) }
        try #require(scores.count == 4)
        let rust = try Parameters(fields.dropFirst(6).compactMap { Float($0) })
        let data = try sample(cards: cards)
        let cut = cards * 8
        for (i, parameters) in [Parameters.default, rust].enumerated() {
            let score = try #require(try data.evaluate(parameters, from: cut))
            #expect(abs(score.logLoss - scores[2 * i]) < 1e-5)
            #expect(abs(score.rmseBins - scores[2 * i + 1]) < 1e-5)
        }

        let optimizer = Optimizer(schedulePenalties: penalties)
        let swift = try #require(try optimizer.train(data, through: cut, initial: .default))
        let score = try #require(try data.evaluate(swift, from: cut))
        if cut <= 512 {
            // The Rust vectorized kernel uses Float approximations for exp and log.
            for (i, weight) in swift.values.enumerated() {
                #expect(abs(weight - rust.values[i]) < 0.002, "weight \(i)")
            }
        }
        // Batch order differs across languages. Compare predictions after multiple batches.
        let tolerance = cut <= 512 ? 0.0002 : 0.005
        #expect(abs(score.logLoss - scores[2]) < tolerance)
        #expect(abs(score.rmseBins - scores[3]) < tolerance)
        #expect(score.logLoss < scores[0])
    }
}
