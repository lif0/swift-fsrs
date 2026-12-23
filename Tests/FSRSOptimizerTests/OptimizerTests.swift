import FSRS
@testable import FSRSOptimizer
import Testing

@Test func skipsSparseHistoryAndPreservesCustomWeights() async throws {
    var values = Parameters.default.values
    values[0] = 0.5
    let custom = try Parameters(values)
    let sparse = try TrainingData([(0...63).map { answer(Double($0), .good) }])
    let firstOnly = try TrainingData(Array(repeating: [answer(0, .good), answer(2, .again)], count: 100))
    for data in [sparse, firstOnly] {
        let result = try await Optimizer().fit(data, startingFrom: custom)
        #expect(result == custom)
    }
}

@Test func repeatableFitWithMultipleBatches() async throws {
    let history = [answer(0, .good), answer(3, .again), answer(3.1, .hard), answer(5, .good)]
    let data = try TrainingData(Array(repeating: history, count: 180))
    let optimizer = Optimizer()
    let fitted = try await optimizer.fit(data)
    let repeatFit = try await optimizer.fit(data)
    #expect(fitted != .default)
    #expect(fitted == repeatFit)
    #expect(try Parameters(fitted.values) == fitted)
}

@Test func cancelledFitThrows() async throws {
    let task = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try await Optimizer().fit(TrainingData([]))
    }
    await #expect(throws: CancellationError.self) { try await task.value }
}
