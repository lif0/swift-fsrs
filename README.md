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

## License

[BSD 3-Clause](LICENSE)
