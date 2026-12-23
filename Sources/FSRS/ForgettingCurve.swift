import Foundation

/// Precompute the parts that stay fixed while searching for an interval.
struct ForgettingCurve {
    struct Trace {
        let stability: Float
        let decay: Float
        let factor: Float
        let weight: Float

        func base(_ days: Float) -> Float {
            1 + factor * (days / stability)
        }

        func recall(_ days: Float) -> Float {
            pow(base(days), decay)
        }
    }

    let fast: Trace
    let slow: Trace

    init(state: MemoryState, parameters: Parameters) {
        let w = parameters.values
        let fastS = state.shortTermStability
        let slowS = state.stability
        let d = state.difficulty - 5
        let fastDecay = -(w[23] * pow(fastS, w[33] - 0.3)).clamped(to: 0.01...0.95)
        let slowDecay = -w[24]
        fast = Trace(
            stability: fastS,
            decay: fastDecay,
            factor: exp(min(60, log(w[25]) / fastDecay)) - 1,
            weight: w[27] * pow(fastS, -w[29])
        )
        slow = Trace(
            stability: slowS,
            decay: slowDecay,
            factor: (pow(w[26], 1 / slowDecay) - 1) * exp(d * (w[32] - 0.3)),
            weight: w[28] * pow(slowS, w[30]) * exp(d * (w[31] - 0.5))
        )
    }

    func weightedMean(_ first: Float, _ second: Float) -> Float {
        (fast.weight * first + slow.weight * second) / (fast.weight + slow.weight)
    }

    func recall(_ days: Float) -> Float {
        let mean = weightedMean(fast.recall(days), slow.recall(days))
        // Match the reference's small margin at both probability endpoints.
        return Float(1e-5).addingProduct(mean, 1 - 2e-5)
    }
}

extension FSRS {
    /// Probability of recall after a nonnegative, possibly fractional number of days.
    public func retrievability(of state: MemoryState, elapsedDays: Float) throws -> Float {
        guard elapsedDays.isFinite, elapsedDays >= 0 else { throw FSRSError.invalidElapsedDays }
        return ForgettingCurve(state: state, parameters: parameters).recall(elapsedDays)
    }
}
