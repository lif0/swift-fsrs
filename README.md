# swift-fsrs

A pure Swift implementation of the Free Spaced Repetition Scheduler (FSRS-7) for offline review scheduling.

**Status** — Early development. The Swift package is not yet available to install.

## How FSRS-7 works

The [Free Spaced Repetition Scheduler](https://github.com/open-spaced-repetition/free-spaced-repetition-scheduler)
estimates how likely a learner is to recall a card. Given a target retention of
90%, it looks for the point when the probability of recall falls to 90%.

[FSRS-7](https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm#fsrs-7)
tracks each card’s difficulty, short-term stability, and long-term stability.
It combines two forgetting curves and measures elapsed time in fractional days.
That lets it distinguish a review ten minutes after the last answer from one
eight hours later, even when both happen on the same day.

## Package scope

The goal is a dependency-free Swift package for Apple platforms and Linux.
Apps will be able to

- Preview the next memory state and review interval for **Again**, **Hard**, **Good**, and **Easy**.
- Estimate recall probability at a given time and replay a card’s review history.
- Use the 34 default FSRS-7 parameters or supply a set fitted to a learner’s history.

The host app will manage storage, review queues, and learning steps.
Parameter fitting can run separately, so scheduling stays offline.

## Reference implementation

This project will port the FSRS-7 scheduler from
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

These values come from the Rust implementation and serve as targets for future Swift tests.

## License

[BSD 3-Clause](LICENSE)
