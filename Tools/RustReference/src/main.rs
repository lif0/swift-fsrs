//! Generate deterministic review cases with the published Rust scheduler.
//! The first two lines hold the weight vectors. Each subsequent row contains
//! one transition, including its inputs, so floating-point errors do not
//! accumulate across a long series when comparing platforms.
use fsrs::{DEFAULT_PARAMETERS, FSRS, MemoryState};
use std::io::{self, Write};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let count: usize = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "64".into())
        .parse()?;
    let mut custom = DEFAULT_PARAMETERS;
    for (index, value) in custom.iter_mut().enumerate() {
        *value *= if index % 2 == 0 { 0.96 } else { 1.04 };
    }
    custom[29] = 0.13;
    let weights = [DEFAULT_PARAMETERS, custom];
    let models = [FSRS::default(), FSRS::new(&custom)?];
    let mut out = io::BufWriter::new(io::stdout().lock());
    for vector in weights {
        let values = vector.map(|weight| weight.to_string());
        writeln!(out, "{}", values.join(","))?;
    }

    let mut seed = 127_u32;
    let mut random = || {
        seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
        seed >> 8
    };
    let mut previous: Option<MemoryState> = None;
    for index in 0..count {
        let group = (index / 16) % models.len();
        let model = &models[group];
        let days = match index % 16 {
            0 => {
                previous = None;
                0.0
            }
            1 => 1.0 / 86400.0,
            2 => 10.0 / 1440.0,
            3 => 0.0,
            4 => 0.5,
            5 => 365.0,
            _ => (random() % 8_640_000) as f32 / 86400.0,
        };
        let target = [0.8, 0.9, 0.95, 0.99][(random() % 4) as usize];
        let rating = (random() % 4) as usize;
        let next = model.next_states_with_elapsed_days(previous, target, days)?;
        let result = [next.again, next.hard, next.good, next.easy].into_iter().nth(rating).unwrap();
        let state = result.memory;
        write!(out, "{group},{},{days},{target},", rating + 1)?;
        if let Some(old) = previous {
            write!(
                out,
                "{},{},{},{},",
                old.stability,
                old.stability_fast,
                old.difficulty,
                model.current_retrievability(old, days)
            )?;
        } else {
            write!(out, "0,0,0,0,")?;
        }
        writeln!(
            out,
            "{},{},{},{}",
            state.stability, state.stability_fast, state.difficulty, result.interval
        )?;
        previous = Some(state);
    }
    out.flush()?;
    Ok(())
}
