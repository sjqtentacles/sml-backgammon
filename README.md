# sml-backgammon

[![CI](https://github.com/sjqtentacles/sml-backgammon/actions/workflows/ci.yml/badge.svg)](https://github.com/sjqtentacles/sml-backgammon/actions/workflows/ci.yml)

A backgammon engine in pure Standard ML: board representation, pip counting,
and legal-move generation from a dice roll — bar re-entry, blocked-point and
hitting rules, and bear-off legality (including the standard "an oversized
die may only bear off the farthest-back checker" rule) — plus the forced-move
rules for a full roll (use both dice if at all possible; if only one of two
different dice can ever be played, the higher one must be it; a double gives
up to four moves of the same value).

No dependencies in the engine itself: no FFI, threads, clock, or randomness.
`legalSingleMoves`, `legalMoveSequences`, `applyMove`, and `pipCount` are pure
functions of their board/player/roll arguments and always agree between
**MLton** and **Poly/ML**. Where a demo needs dice, the roll is derived from
an explicit seed — see [`examples/demo.sml`](examples/demo.sml), which
vendors [`sml-prng`](https://github.com/sjqtentacles/sml-prng) as a demo-only
dependency (also vendored, alongside `sml-check`, as a test-only dependency
for the property-based checks).

Points are numbered 1..24 on a single fixed board. White moves 24 → 1 (home
1..6); Black moves 1 → 24 (home 19..24) — the standard starting position and
the standard 167 pip count for both sides. A checker on the bar must
re-enter in the *opponent's* home board (White via die *d* at point 25-*d*;
Black via die *d* at point *d*), which is why the bar counts as 25 pips in
the pip-count formula.

**Scope cut:** this library implements exact bear-off *legality* but does
not include a full bear-off equity/win-probability table (even a 2-3 checker
table is a substantial precomputed database); see the signature comment in
[`backgammon.sig`](lib/github.com/sjqtentacles/sml-backgammon/backgammon.sig)
for the exact cut.

## API

```sml
signature BACKGAMMON =
sig
  datatype player = White | Black
  val other : player -> player

  datatype origin = Bar | Point of int
  datatype dest = Off | To of int
  type dieMove = { mover : player, origin : origin, die : int, dest : dest }
  type roll = int * int
  val isDouble : roll -> bool

  type board
  val startingBoard : board
  val pointCount : board -> int -> int          (* signed: + White, - Black *)
  val barCount : board -> player -> int
  val offCount : board -> player -> int
  val mkBoard :
    { white : (int * int) list, black : (int * int) list
    , barWhite : int, barBlack : int, offWhite : int, offBlack : int } -> board

  val isBlocked : board -> player -> int -> bool
  val allCheckersHome : board -> player -> bool
  val canBearOff : board -> player -> bool
  val pipCount : board -> player -> int

  val destPoint : player -> origin -> int -> dest
  val legalSingleMoves : board -> player -> int -> dieMove list
  val applyMove : board -> dieMove -> board
  val legalMoveSequences : board -> player -> roll -> dieMove list list
end
```

## Example

```sml
val 167 = Backgammon.pipCount Backgammon.startingBoard Backgammon.White

(* opening 3-1: every legal response uses both dice *)
val seqs = Backgammon.legalMoveSequences Backgammon.startingBoard Backgammon.White (3,1)
val true = List.all (fn s => length s = 2) seqs

(* doubles: (5,5) can play all four fives by walking 13/8 four times *)
val seqs55 = Backgammon.legalMoveSequences Backgammon.startingBoard Backgammon.White (5,5)
val true = List.all (fn s => length s = 4) seqs55
```

Running [`examples/demo.sml`](examples/demo.sml) with `make example` prints:

```
sml-backgammon demo: a short deterministic seeded playthrough
Deterministic seed 0wxFEED5EEDCAFEBABE (SplitMix64 dice)

Starting pip counts: White 167, Black 167

White rolls (5,6)  -> plays 8/3 8/2
Black rolls (2,1)  -> plays 1/3 1/2
White rolls (5,2)  -> plays bar/20 bar/23
Black rolls (6,1)  -> plays 2/8 3/4
White rolls (1,2)  -> plays bar/24 6/4
Black rolls (1,3)  -> plays bar/1 1/4

After 6 turns:
  White pip count: 229
  Black pip count: 157
  White bar: 1   Black bar: 0
```

(The demo always plays the *first* legal sequence returned, not the best
move — it exercises move generation/application, not strategy, which is why
White ends up hit and worse off after six turns.)

## Build & test

Requires [MLton](http://mlton.org/) and/or [Poly/ML](https://polyml.org/).

```sh
make test         # build + run the suite under MLton
make test-poly    # run the suite under Poly/ML
make all-tests    # both + byte-identical verification
make example      # build + run the demo (MLton)
make example-poly # run the demo (Poly/ML)
make clean
```

## Installing with smlpkg

```sh
smlpkg add github.com/sjqtentacles/sml-backgammon
smlpkg sync
```

Reference `lib/github.com/sjqtentacles/sml-backgammon/backgammon.mlb` from
your own `.mlb` (MLton / MLKit), or feed `sources.mlb` to `tools/polybuild`
(Poly/ML).

## Layout

```
sml.pkg                                     smlpkg manifest
Makefile                                    MLton + Poly/ML targets
.github/workflows/ci.yml                    CI: MLton + Poly/ML
lib/github.com/sjqtentacles/sml-backgammon/
  backgammon.sig   BACKGAMMON signature
  backgammon.sml    engine implementation
  sources.mlb       ordered source list
  backgammon.mlb    public basis
lib/github.com/sjqtentacles/sml-prng/       vendored (test + demo only)
lib/github.com/sjqtentacles/sml-test/       vendored (test only, sml-check bridge)
lib/github.com/sjqtentacles/sml-check/      vendored (test only)
examples/
  demo.sml       seeded 6-turn playthrough (dice, moves, hits, pip counts)
test/
  harness.sml    shared assertion harness
  test.sml       72 checks: layout, legality, forced-move rules, properties
  entry.sml / main.sml
tools/polybuild   Poly/ML build wrapper
```

## Tests

72 deterministic checks, run with `make all-tests` to verify identical output
under both compilers:

- **Starting position** — the standard layout at all eight occupied points
  and the well-known 167 pip count for both sides (Wikipedia, "Backgammon").
- **`mkBoard` validation** — out-of-range points, non-positive counts, negative
  bar/off totals, and a point claimed by both colors all raise `Domain`.
- **`isBlocked` / `destPoint`** — blocked-vs-open points from both sides'
  perspective; pure move geometry for regular moves, overshoot-to-off, and
  bar entry for both players.
- **Bar re-entry + hitting** — a constructed position mixing a blocked entry
  point, an open entry point, and a blot (hit on entry); verifies the hit
  checker reaches the opponent's bar, the entering checker occupies the
  point, and the original board is untouched (persistence). While any
  checker remains on the bar, no non-bar move is offered.
- **Bear-off legality** — not-all-home correctly disables bear-off; once
  home, exact-die bear-off is legal; an oversized die may bear off the
  farthest-back occupied point but is correctly rejected from a nearer point
  while a farther one is still occupied; once that farther point clears, the
  oversized die legally bears off the new farthest checker.
- **Opening roll 3-1** — hand-derived from the standard starting position
  (point 12 is blocked for White's die-1, by Black's 5 checkers there):
  every legal response uses both dice, both checker-pair orderings off the
  6-point are legal, and no sequence ever plays a lone die-1 from the
  13-point.
- **Doubles (5,5)** — every legal sequence plays all four dice, including
  walking four separate checkers 13/8.
- **`applyMove` persistence** and an **exhaustive 36-roll structural check**
  from the starting position (every legal sequence for every possible roll
  shares the same maximal length, correctly bounded by 2 or 4, and the
  starting position is never stuck for any roll).
- **Properties (sml-check)** over randomly generated rolls — every legal
  sequence played from the start is pip-count non-increasing for the mover,
  and `applyMove` always conserves 15 White + 15 Black checkers in total
  (on the board, the bar, and borne off).

## License

MIT. See [LICENSE](LICENSE).
