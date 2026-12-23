import FSRS

/// The selected parameters and, when fitting was possible, scores on the same held-out answers.
public struct OptimizationResult: Sendable, Equatable {
    public enum Decision: Sendable {
        case insufficientData
        case keptCurrent
        case accepted
    }

    public let parameters: Parameters
    public let decision: Decision
    public let baseline: Evaluation?
    public let candidate: Evaluation?
}

extension Optimizer {
    /// Fits on the oldest 80% of predictions, keeping equal timestamps together.
    /// Requires 500 predictions and keeps the current weights unless held-out log loss falls.
    #if compiler(>=6.2)
    @concurrent
    #endif
    public func optimize(
        _ data: TrainingData, startingFrom current: Parameters = .default
    ) async throws -> OptimizationResult {
        try Task.checkCancellation()
        let skipped = OptimizationResult(
            parameters: current, decision: .insufficientData, baseline: nil, candidate: nil
        )
        guard data.predictionCount >= 500 else { return skipped }
        var cut = data.predictionCount * 4 / 5
        let date = data.targets[cut].date
        while cut > 0 && data.targets[cut - 1].date == date { cut -= 1 }

        guard let fitted = try train(data, through: cut, initial: current),
              let baseline = try data.evaluate(current, from: cut),
              let candidate = try data.evaluate(fitted, from: cut)
        else { return skipped }
        try Task.checkCancellation()
        let accept = candidate.logLoss < baseline.logLoss
        return OptimizationResult(
            parameters: accept ? fitted : current,
            decision: accept ? .accepted : .keptCurrent,
            baseline: baseline, candidate: candidate
        )
    }
}
