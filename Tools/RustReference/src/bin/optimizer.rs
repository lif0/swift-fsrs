//! Generate deterministic training and holdout scores using fsrs-rs 7.0.0.
use fsrs::{ComputeParametersInput, FSRS, FSRSItem, FSRSReview, compute_parameters};

fn run(cards: usize, penalties: bool) {
    // All cards start within the first hour. Each subsequent round starts
    // after all cards from the previous round have been answered.
    let mut histories = vec![Vec::new(); cards];
    let mut items = Vec::new();
    let mut ids = Vec::new();
    for round in 0..=10 {
        for (id, history) in histories.iter_mut().enumerate() {
            let code = (id * 17 + round * 31 + id * round * 7) % 101;
            let rating = match code {
                0..=28 => 1,
                29..=46 => 2,
                47..=84 => 3,
                _ => 4,
            };
            let delta_t = match round {
                0 => 0.0,
                1 | 4 | 7 => 0.125,
                _ => round as f32,
            };
            history.push(FSRSReview { rating, delta_t });
            if round > 0 {
                items.push(FSRSItem { reviews: history.clone() });
                ids.push(id as i64);
            }
        }
    }
    let test = items.split_off(8 * cards);
    let test_ids = ids.split_off(8 * cards);
    let weights = compute_parameters(ComputeParametersInput {
        train_set: items,
        card_ids: Some(ids),
        enable_sched_penalties: penalties,
        ..Default::default()
    })
    .unwrap();
    print!("{cards},{penalties}");
    for parameters in [&[][..], weights.as_slice()] {
        let score = FSRS::new(parameters)
            .unwrap()
            .evaluate_with_card_ids(test.clone(), test_ids.clone(), |_| true)
            .unwrap();
        print!(",{},{}", score.log_loss, score.rmse_bins);
    }
    for w in weights {
        print!(",{w}");
    }
    println!();
}

fn main() {
    println!("cards,penalties,defaultLoss,defaultRMSE,fittedLoss,fittedRMSE,weights0...33");
    for cards in [32, 256] {
        for penalties in [false, true] {
            run(cards, penalties);
        }
    }
}
