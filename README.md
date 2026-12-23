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

The numerical reference for this independent Swift port is
[Open Spaced Repetition’s `fsrs-rs` 7.0.0](https://docs.rs/fsrs/7.0.0/fsrs/).
The published crate corresponds to commit
[`c114a02`](https://github.com/open-spaced-repetition/fsrs-rs/tree/c114a02fcd3108024e62c2bf8529be4329d7cbb6).
Its [FSRS-7 model](https://github.com/open-spaced-repetition/fsrs-rs/blob/c114a02fcd3108024e62c2bf8529be4329d7cbb6/src/model_v7.rs)
defines the forgetting curves and the interval calculation.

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

These values are targets for future Swift tests. For subsequent reviews,
use `next_states_with_elapsed_days` in Rust to preserve fractional days.

## License

[BSD 3-Clause](LICENSE)
