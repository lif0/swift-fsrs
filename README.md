# swift-fsrs

A pure Swift implementation of the Free Spaced Repetition Scheduler (FSRS-7).

An independent Swift package for offline review scheduling and on-device training. The API is under development.

## How FSRS-7 works

The [Free Spaced Repetition Scheduler](https://github.com/open-spaced-repetition/free-spaced-repetition-scheduler)
estimates how likely a learner is to recall a card. Given a target retention of
90%, it looks for the point when the probability of recall falls to 90%.

[FSRS-7](https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm#fsrs-7)
tracks each card’s difficulty, short-term stability, and long-term stability.
It combines two forgetting curves and measures elapsed time in fractional days.
That lets it distinguish a review ten minutes after the last answer from one
eight hours later, even when both happen on the same day.

## Installation

The library requires Swift 6.0 or later and has no external dependencies.
In Xcode, add the local `swift-fsrs` folder as a package dependency and link the
`FSRS` product. In a sibling Swift package, use `.package(path: "../swift-fsrs")`
and add `.product(name: "FSRS", package: "swift-fsrs")` to your target.

## Schedule a review

```swift
import FSRS

let scheduler = FSRS()
let first = try scheduler.review(state: nil, rating: .again, elapsedDays: 0)

// Preview the four possible answers ten minutes later.
let preview = try scheduler.nextStates(
    after: first.state,
    elapsedDays: 10 / 1440,
    desiredRetention: 0.9
)
let chosen = preview[.good]
let nextState = chosen.state
let secondsUntilReview = Double(chosen.intervalDays) * 86_400
```

Persist the chosen memory state and the actual time of the answer.
For the next review, divide elapsed seconds by 86,400. The interval returned
by the scheduler can be shorter than a minute. The host app controls rounding,
learning steps, notifications, and the review queue.

### Use personalized parameters

`Parameters` encodes as an array of 34 numbers. The initializer rejects an
incorrect count or nonfinite values and clips finite weights to the reference
bounds. Replay the history with
the new weights to refresh the state of an existing card.

```swift
import FSRS

func rebuild(weights: [Float], history: [Review]) throws -> MemoryState? {
    let scheduler = FSRS(parameters: try Parameters(weights))
    return try scheduler.memoryState(after: history)
}
```

Supply reviews in chronological order. Each `Review.elapsedDays` is the gap
since the preceding answer, with zero for the first rating. Empty histories
return `nil` unless a starting state is provided.

## Fit parameters on device

Link the optional `FSRSOptimizer` product alongside `FSRS`. Training runs locally
on one worker and supports task cancellation. The app supplies one array of
timestamped answers per card, grouped for a single learner. The library stores
nothing on disk. Keep the saved weights until a run succeeds.

```swift
import FSRS
import FSRSOptimizer

func personalize(
    histories: [[TrainingReview]],
    current: Parameters = .default
) async throws -> OptimizationResult {
    let data = try TrainingData(histories)
    return try await Optimizer().optimize(data, startingFrom: current)
}
```

Create each answer with `TrainingReview(date: reviewedAt, rating: .good)`.
`TrainingData` sorts each history and keeps the first answer at a duplicate
timestamp on the same card. It computes gaps in fractional days. A card's first
answer initializes memory. Each later answer contributes one prediction.
Building this index and calling `data.evaluate(current)` are synchronous, so do
that work off the main actor for large histories.

Use `result.parameters` with `FSRS(parameters:)`. Check `result.decision` before
writing to storage or rebuilding card states.

| Decision | Meaning |
| --- | --- |
| `.insufficientData` | Training was skipped. The result keeps the current weights and has no scores. |
| `.keptCurrent` | The candidate failed to lower log loss on the held-out answers. |
| `.accepted` | Save the candidate and replay card histories with the new weights. |

`optimize` requires at least 500 predictions. It trains on the oldest 80% and
scores both sets of weights on the remaining answers, keeping ties at the cutoff
together in the test set. Earlier answers still contribute to each card's memory.
The result includes `baseline` and `candidate` scores with recency-weighted log
loss and binned RMSE. The cutoff and acceptance rule are Swift package defaults.

For experiments, `try await Optimizer().fit(data)` uses the full training set
without a holdout. Both paths skip training below 64 training predictions or
when every training history prefix has exactly one gap of at least a day.
Training uses up to 1,024 answers per card, nine epochs of Adam, cosine learning
rate decay, and an L2 penalty centered on the starting weights. Scheduling
penalties discourage extreme interval growth and very short intervals. Pass
`Optimizer(schedulePenalties: false)` to disable them.

## Reference implementation

This project ports the FSRS-7 scheduler from
[Open Spaced Repetition’s `fsrs-rs`](https://github.com/open-spaced-repetition/fsrs-rs)
to Swift. The [algorithm specification](https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm#fsrs-7)
explains the equations. The Rust implementation defines the expected numerical
results, including the behavior at parameter bounds.

All source links below point to [commit `c114a02`](https://github.com/open-spaced-repetition/fsrs-rs/tree/c114a02fcd3108024e62c2bf8529be4329d7cbb6),
the revision published as [`fsrs` 7.0.0](https://docs.rs/fsrs/7.0.0/fsrs/).

| Scheduling step | Rust reference |
| --- | --- |
| Load the 34 model parameters | [Default values](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/inference_v7.rs#L1-L5) and [parameter bounds](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/parameter_clipper_v7.rs#L17-L61) |
| Create a memory state from the first rating | [Initial state](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/model.rs#L222-L243) |
| Update difficulty and both stability values | [Review update](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/model_v7.rs#L180-L217) |
| Estimate the probability of recall | [Combined forgetting curve](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/model_v7.rs#L219-L244) |
| Find the interval for a target retention | [Newton iteration](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/model_v7.rs#L373-L410) and [bisection fallback](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/model_v7.rs#L297-L325) |
| Preview all four ratings with fractional days | [`next_states_with_elapsed_days`](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/inference.rs#L415-L463) |

### How to compare results

Use the same parameters, ratings, elapsed times, and target retention in both
implementations. After each review, compare difficulty, both stability values,
recall probability, and the raw interval in days. Keep fractional days throughout
the comparison. For example, a ten-minute gap is `10 / 1440` days. Apply any
app-specific learning steps or rounding only after comparing the results.

### First review at 90% retention

For a new card with default parameters, the
[Rust example](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/inference.rs#L381-L405)
gives the following results. Intervals are in days, before the app applies
learning steps or rounding.

| Rating | Short-term stability | Long-term stability | Difficulty | Interval (days) |
| --- | ---: | ---: | ---: | ---: |
| Again | 0.08832 | 0.1104 | 6.1686 | 0.000038275626 |
| Hard | 1.7916001 | 2.2395 | 5.261278 | 0.5974598 |
| Good | 3.13768 | 3.9221 | 3.5307243 | 4.7777247 |
| Easy | 9.427279 | 11.7841 | 1.0 | 53.869392 |

## Verification

Run `swift test` to check both products against the bundled Rust examples.
The extended check requires Cargo and uses the pinned Rust crate only to
generate test data.

```sh
reference=$(mktemp)
cargo run --locked --release --manifest-path Tools/RustReference/Cargo.toml -- 100000 > "$reference"
FSRS_REFERENCE_FILE="$reference" swift test -c release --filter rustReference
```

The generator uses two parameter sets, all four ratings, and gaps from zero
to a year. Each row starts from a Rust snapshot to isolate a single transition.
Tests compare both stability values, difficulty, recall, and the next interval.
Relative tolerances are 0.01% for state and recall and 0.1% for intervals.
Near zero, the absolute tolerance is 0.000001 for state and recall, and
0.0000001 days for the interval.

### Optimizer checks

The training loop follows [fsrs-rs training](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/training.rs)
and its [FSRS-7 penalties](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/training_v7.rs).
The differentiable model, reverse-mode differentiation, scheduling penalties,
and batch random number generator include code adapted from
[FSRSKit](https://github.com/yasinErdemli/FSRSKit/tree/667051e2323025e55d256054e592245eb314f947).
Neither Swift product requires Rust or FSRSKit at runtime.

Tests check gradients using central differences. The Rust generator trains on
eight rounds of synthetic reviews and evaluates the next two, with scheduling
penalties both enabled and disabled. To regenerate the comparisons locally, run

```sh
optimizer=$(mktemp)
cargo run --locked --release --manifest-path Tools/RustReference/Cargo.toml --bin optimizer > "$optimizer"
FSRS_OPTIMIZER_REFERENCE="$optimizer" swift test -c release --filter rustOptimizerReference
```

With identical weights, the metric tolerance is 0.00001. For a single batch
the tests compare all 34 fitted weights within 0.002 and scores within 0.0002.
Swift differentiates in `Double` and uses a different deterministic shuffle
from Rust. For multiple batches the tests compare held-out log loss and binned
RMSE within 0.005 and require lower log loss than the default on these fixtures.

## License

[BSD 3-Clause](LICENSE). See [NOTICE](NOTICE) for upstream licenses.
