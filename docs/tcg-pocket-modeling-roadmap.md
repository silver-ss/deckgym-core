# TCG Pocket modeling roadmap

This project targets **Pokemon TCG Pocket**, not the physical Pokemon TCG. Every
card, deck, rule, and tournament record must be traceable to the mobile game.

## Core data contract

- Use a canonical card key of `{set_id}-{card_number}` (for example,
  `B4-233`). Keep both components as strings and preserve the source spelling.
- Store source URL, retrieval time, and source revision beside every raw
  snapshot. Never silently overwrite a snapshot.
- Reject unknown set IDs and quarantine conflicting card text rather than
  mixing Pocket and physical-TCG data.
- Separate observed facts (deck lists and match results) from inferred fields
  (archetype, role, matchup estimate, or OCR output).
- Split model evaluation chronologically and by tournament. A deck or match
  from a held-out event must not leak into training through aggregate features.

## Phase 0: reproducible foundation

1. Maintain `upstream` as `https://github.com/bcollazo/deckgym-core` and use the
   project fork as `origin`.
2. Pin the upstream commit used for every experiment.
3. Establish a Windows build and record:
   - the full upstream test result;
   - `card_status` coverage;
   - games per second for random and stronger available players;
   - CPU count, player configuration, simulator revision, and RNG policy.
4. Snapshot Pocket-only card data and validate its IDs against DeckGym's
   database. A useful independent catalog is
   `flibustier/pokemon-tcg-pocket-database`; DeckGym remains the executable
   rule source.
5. Add golden rule tests for every discrepancy found in real battles. A rule
   correction is complete only when its failing fixture is reproducible.

The current upstream README reports 3,340 of 3,761 card implementations
(88.8%). Missing or partial cards must be explicit in experiment output; they
must not be treated as neutral cards.

## Phase 1: predict and improve winning decks

Phase 1 is supervised learning plus bounded simulation search, not RL.

### 1A. Tournament outcome dataset

Use Limitless Pocket tournament data for deck lists, pairings, standings, and
match winners. Limitless does not provide turn-by-turn game actions, so it is a
source of outcome labels and meta prevalence, not expert demonstrations.

Store at least:

- event ID, date, format, round, and stage;
- player and opponent IDs (hashed in derived public data);
- both normalized 20-card lists when available;
- match outcome and any reported drop/byes;
- raw archetype labels plus a versioned normalized archetype;
- player history features computed using past events only;
- the card-pool and simulator revision effective at the event date.

Begin with transparent baselines before a complex model:

1. archetype prevalence and empirical matchup rates;
2. a regularized Bradley-Terry or pairwise logistic model;
3. a tree model over sparse card-count differences, archetype, player prior,
   and time/meta context.

The primary output is a calibrated probability for deck A versus deck B, with
an uncertainty interval. Report log loss, Brier score, calibration, and
chronological held-out accuracy. Do not select a larger model unless it beats
the simple baselines on future tournaments.

### 1B. Time-budgeted simulator search

The existing `optimize` command exhaustively fills up to four missing slots
from a supplied candidate list. That is useful for small questions but is not
the general deck-improvement loop. The broader search should:

1. Start from a valid seed deck and a Pocket-legal candidate pool.
2. Generate constrained one- and two-card swaps. Rank candidates using
   tournament co-occurrence, card roles, and the outcome model rather than
   generating every legal deck.
3. Evaluate against a frozen, prevalence-weighted meta deck suite.
4. Swap player position and reuse paired random seeds so comparisons have less
   noise.
5. Use successive halving: run a small simulation batch for all candidates,
   retain the strongest fraction, and spend larger batches only on finalists.
6. Cache results by both decks, player policies, simulator revision, and seed.
7. Stop on a wall-clock budget such as 60 minutes and return the incumbent,
   confidence interval, matchup deltas, and total games played.

A reasonable first objective is:

`predicted_meta_win_rate + simulator_delta - uncertainty_penalty`

Also report the worst common matchup so a small average gain cannot hide a
catastrophic weakness. The learned predictor is a prior and ranking signal;
the simulator is a counterfactual check. Neither should be presented as ground
truth.

Before trusting optimizer results, address these current implementation risks:

- a supplied optimizer seed is reused for every game rather than expanded into
  a reproducible seed schedule;
- the candidate deck is always evaluated in player slot zero;
- player-policy strength changes throughput by orders of magnitude;
- unimplemented cards and incorrect rules can bias an otherwise precise win
  estimate.

Whether a useful search fits in an hour is an empirical benchmark, not an
assumption. Random-policy throughput can screen many candidates quickly, but
finalists must be reevaluated with the strongest policy that fits the budget.

### Phase 1 delivery slices

1. `data`: versioned Pocket card snapshots and Limitless event ingestion.
2. `predict`: leakage-safe baselines, chronological evaluation, and model card.
3. `benchmark`: reproducible simulator throughput and policy-quality report.
4. `search`: legal neighborhood generator, cache, paired evaluation,
   successive halving, and a strict time budget.
5. `validate`: compare recommendations with held-out tournaments and expert
   review before acting on them.

## Phase 2: recordings, simulator fidelity, and learned play

Screen recordings should first improve the deterministic simulator and create
expert trajectories. They cannot reveal hidden opponent cards, so unknown
state must stay unknown.

For each recorded battle, retain the video plus a compact manifest containing
season, rank band, known deck list, first/second player, outcome, app version,
and notes. Convert video into timestamped candidate events with OCR and visual
matching, then review uncertain events in a correction UI. Hash opponent names
in derived data.

Each confirmed simulator disagreement should become a minimal regression test:

`video evidence -> corrected event sequence -> simulator fixture -> rule test`

Once rule fidelity and partial-observation masking are credible, the same
reviewed trajectories can support behavior cloning, policy evaluation, and
eventually offline/online RL. The simulator's full internal state must never be
exposed to a policy as if it were legally observable game state.

## Go/no-go checks

- Phase 0: clean build, passing tests, coverage report, and reproducible speed
  benchmark on the target machine.
- Phase 1A: a chronologically evaluated model beats prevalence/matchup
  baselines and remains calibrated.
- Phase 1B: the one-hour search is deterministic under a fixed seed schedule,
  reports uncertainty, and improves held-out or expert-reviewed decks.
- Phase 2: extracted actions have measured review accuracy, rule discrepancies
  become tests, and hidden information is explicitly masked.
