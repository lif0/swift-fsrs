import Foundation
import FSRS

/// Fits FSRS-7 weights locally. Each call owns its working memory and uses one worker.
public struct Optimizer: Sendable {
    public let schedulePenalties: Bool

    public init(schedulePenalties: Bool = true) {
        self.schedulePenalties = schedulePenalties
    }

    /// Trains on all eligible answers without validating the candidate on unseen reviews.
    /// Returns the starting parameters when fsrs-rs would skip training.
    #if compiler(>=6.2)
    @concurrent
    #endif
    public func fit(_ data: TrainingData, startingFrom initial: Parameters = .default) async throws -> Parameters {
        try train(data, through: data.predictionCount, initial: initial) ?? initial
    }

    func train(_ data: TrainingData, through end: Int, initial: Parameters) throws -> Parameters? {
        try Task.checkCancellation()
        let batches = try data.batches(through: end)
        let total = batches.reduce(0) { $0 + $1.count }
        guard total > 0 else { return nil }

        let epochs = 9
        let tape = Tape()
        let prior = initial.values.map(Double.init)
        var parameters = initial
        var adam = Adam(steps: epochs * batches.count)
        var order = Array(batches.indices)
        var random = BatchRandom()
        for _ in 0..<epochs {
            for i in order.indices.dropFirst().reversed() {
                let j = random.next().multipliedFullWidth(by: UInt64(i + 1)).high
                order.swapAt(i, Int(j))
            }
            for index in order {
                let batch = batches[index]
                let weights = parameters.values.map(Double.init)
                var gradient = try batch.gradient(at: weights, tape: tape)
                let schedule = schedulePenalties ? SchedulePenalty.penalty(weights, tape: tape).gradient : nil
                let fraction = Double(batch.count) / Double(total)
                for i in weights.indices {
                    let sigma = Self.standardDeviations[i]
                    let l2 = 2 * 0.3333 * (weights[i] - prior[i]) / (sigma * sigma)
                    gradient[i] += fraction * (l2 + (schedule?[i] ?? 0))
                }
                parameters = try adam.update(parameters, gradient: gradient)
            }
        }
        try Task.checkCancellation()
        return parameters
    }

    // fsrs-rs training_v7.rs, PARAMS_STDDEV. The first four weights have a weak prior.
    private static let standardDeviations = [
        9999.0, 9999.0, 9999.0, 9999.0, 0.523, 0.2528, 0.4329, 0.2966, 0.2139, 0.2889, 0.1862, 0.175,
        0.3812, 0.3013, 0.9104, 0.3234, 0.2448, 0.3273, 0.1842, 0.1735, 0.4608, 0.311, 0.864, 0.0418,
        0.2596, 0.0798, 0.0682, 0.1282, 0.1397, 0.1407, 0.1489, 0.2, 0.15, 0.15
    ]
}

private struct Adam {
    let steps: Int
    var step = 0
    var first = Array(repeating: 0.0, count: Parameters.count)
    var second = Array(repeating: 0.0, count: Parameters.count)

    mutating func update(_ parameters: Parameters, gradient: [Double]) throws -> Parameters {
        let rate = 0.0118 * 0.5 * (1 + cos(.pi * Double(step) / Double(steps)))
        step += 1
        let mScale = 1 - pow(0.7, Double(step))
        let vScale = 1 - pow(0.98, Double(step))
        var values = parameters.values
        for i in values.indices {
            let g = gradient[i]
            first[i] = 0.7 * first[i] + 0.3 * g
            second[i] = 0.98 * second[i] + 0.02 * g * g
            let change = rate * (first[i] / mScale) / (sqrt(second[i] / vScale) + 1e-8)
            values[i] -= Float(change)
        }
        return try Parameters(values)
    }
}

// SplitMix64 for repeatable batch order, adapted from FSRSKit (see NOTICE).
private struct BatchRandom {
    var state: UInt64 = 2023

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
