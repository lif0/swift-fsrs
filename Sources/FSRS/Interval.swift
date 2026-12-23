import Foundation

extension FSRS {
    /// Raw review interval in days, before any application-specific scheduling rules.
    public func interval(for state: MemoryState, desiredRetention: Float = 0.9) throws -> Float {
        guard desiredRetention > 0, desiredRetention < 1 else { throw FSRSError.invalidRetention }
        let target = desiredRetention.clamped(to: 0.0001...0.9999)
        guard target < 0.9999 else { return 0 }
        return ForgettingCurve(state: state, parameters: parameters).interval(target: target)
    }
}

extension ForgettingCurve.Trace {
    fileprivate func derivative(_ days: Float) -> Float {
        decay * pow(base(days), decay - 1) * factor / stability
    }
}

extension ForgettingCurve {
    private var initialGuess: Float { max(fast.stability, slow.stability) }

    // Newton's method in log time handles intervals from seconds to decades.
    func interval(target: Float) -> Float {
        let minimum = log(Float(1) / 86_400)
        let maximum = log(MemoryState.stabilityRange.upperBound)
        var logDays = log(initialGuess)
        for _ in 0..<7 {
            logDays = logDays.clamped(to: minimum...maximum)
            let days = exp(logDays)
            let slope = weightedMean(fast.derivative(days), slow.derivative(days)) * (1 - 2e-5)
            let step = (recall(days) - target) / min(slope * days, -1e-12)
            logDays -= step.clamped(to: -4...4)
            if !logDays.isFinite { return bisect(target: target) }
        }

        let days = min(exp(logDays), MemoryState.stabilityRange.upperBound)
        if abs(recall(days) - target) <= 0.001 { return days }
        return bisect(target: target)
    }

    private func bisect(target: Float) -> Float {
        let limit = MemoryState.stabilityRange.upperBound
        var low: Float = 0
        var high = max(initialGuess, 1)
        while high < limit && recall(high) > target {
            high = min(high * 2, limit)
        }
        for _ in 0..<50 {
            let mid = (low + high) * 0.5
            if recall(mid) > target {
                low = mid
            } else {
                high = mid
            }
        }
        return (low + high) * 0.5
    }
}
