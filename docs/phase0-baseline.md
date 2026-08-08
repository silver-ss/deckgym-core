# Phase 0 local baseline

Measured on 2026-08-07 at upstream commit
`a65a76ce7e8f563322993c25523c96e0c56f25bd`.

## Environment

- Windows 10.0.26200.0
- AMD64 Family 26 Model 36, 24 logical processors
- `rustc 1.97.1 (8bab26f4f 2026-07-14)`
- `cargo 1.97.1 (c980f4866 2026-06-30)`
- Microsoft Visual Studio 2022 C++ Build Tools

## Verification

The upstream test command completed successfully:

```powershell
./scripts/windows-cargo.ps1 test --locked --features 'tui test-utils'
```

`card_status` reported:

| Status | Cards |
|---|---:|
| Total | 3,761 |
| Complete | 3,342 (88.9%) |
| Incomplete | 419 (11.1%) |
| Attack effect missing | 283 |
| Ability missing | 82 |
| Trainer logic missing | 46 |
| Tool missing | 8 |

The measured count is two cards ahead of the 3,340-card README badge at this
revision.

## Release throughput

Commands used the optimized `target/release/deckgym.exe`, 24 Rayon threads,
`benchmark-electric.txt` versus `fire.txt`, and no fixed seed. Rates below use
wall-clock command time and therefore include startup overhead.

| Policies | Games | Games/sec | Player 0 | Player 1 | Draws |
|---|---:|---:|---:|---:|---:|
| value/value (`v,v`) | 10,000 | 1,086.3 | 62.66% | 32.17% | 5.17% |
| expectiminimax depth 1 (`e1,e1`) | 1,000 | 468.5 | 88.20% | 11.70% | 0.10% |
| expectiminimax depth 2 (`e2,e2`) | 100 | 88.3 | 84.00% | 16.00% | 0.00% |

The reversed depth-1 run (`fire.txt` in player slot zero) ran at 528.6
games/sec: fire won 11.40%, benchmark-electric won 88.60%, and no games drew.
This particular result is stable across seat order, but candidate evaluation
must still pair both positions.

Weighted random reached 1,435 games/sec in a debug exploratory run but drew
40.84% of games. Plain random with a fixed seed drew all 10,000 games. Fast
policies are not suitable screening policies until their draw rate and ranking
agreement with stronger policies are measured.

## Implication for a one-hour search

At the measured depth-2 rate, 200,000 simulated games take about 38 minutes of
raw simulation time. One possible initial budget is:

- 1,000 candidates x 50 games = 50,000 games;
- 100 semifinalists x 500 games = 50,000 games;
- 20 finalists x 5,000 games = 100,000 games.

Those are total games across the weighted matchup suite, not games per matchup.
Real runtime will vary by cards, branching factor, deck length, cache behavior,
and search bookkeeping. The implementation must stop by elapsed time rather
than assuming a fixed throughput.

## Known reproducibility defect

Both `simulate` and `optimize` currently reuse a supplied seed for every game.
Omitting the seed produces variation but is not replayable. Phase 1 needs a
deterministic seed schedule (for example, a master seed expanded by game index)
and the same paired schedule for every candidate and seat order.

