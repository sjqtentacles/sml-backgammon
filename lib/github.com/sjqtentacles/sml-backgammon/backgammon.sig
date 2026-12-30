(* backgammon.sig

   A backgammon engine in pure Standard ML: board representation, pip
   counting, and legal-move generation from a dice roll (bar re-entry,
   blocked-point/hitting rules, and bear-off legality including the
   "overshoot only from the farthest checker" rule).

   Points are numbered 1..24 on a single fixed board. White moves from 24
   toward 1 (White's home board is 1..6, White bears off past point 1).
   Black moves from 1 toward 24 (Black's home board is 19..24, Black bears
   off past point 24). This matches the standard starting position and the
   standard pip-count formula (167 for both sides at the start; see
   Wikipedia, "Backgammon", and the US Backgammon Federation rules for the
   underlying rule specifics: starting position, movement direction per
   player, hitting/bar/re-entry, bearing off).

   A point holds checkers of at most one color at a time; `pointCount`
   reports a SIGNED count: positive for White checkers, negative for Black.
   A hit checker goes to the bar and must re-enter in the OPPONENT's home
   board before any other move: White enters via die d at point (25-d);
   Black enters via die d at point d. This is why a checker on the bar
   counts as 25 pips from home in the standard pip-count formula.

   No FFI, threads, clock, or randomness in the engine itself: every
   function is a pure function of its board/player/roll arguments and
   agrees between MLton and Poly/ML. Where a demo needs dice, the roll must
   be passed in or derived from an explicit seed (see examples/demo.sml,
   which vendors sml-prng).

   Scope cut: this library implements exact bear-off *legality* (including
   the standard "overshoot from the farthest checker only" rule) but does
   not include a full bear-off equity/win-probability table, which would
   require a large precomputed database even for modest checker counts;
   that is out of scope here (see the README for the exact cut). *)

signature BACKGAMMON =
sig
  datatype player = White | Black

  val other : player -> player

  (* A point of origin for a single die-move: a specific numbered point
     (1..24), or the bar. *)
  datatype origin = Bar | Point of int

  (* The destination of a single die-move: a specific numbered point, or
     bearing off. *)
  datatype dest = Off | To of int

  type dieMove = { mover : player, origin : origin, die : int, dest : dest }

  (* A dice roll: two values, each in [1,6]. (d1,d2) and (d2,d1) are
     equivalent rolls; a double is d1 = d2. *)
  type roll = int * int

  val isDouble : roll -> bool

  (* ---- Board ---- *)

  type board

  (* The standard starting position: White 2@24, 5@13, 3@8, 5@6; Black
     (mirrored) 2@1, 5@12, 3@17, 5@19. Both sides start at pip count 167. *)
  val startingBoard : board

  (* Signed checker count at point p (1..24): positive = White, negative =
     Black, 0 = empty. Raises Subscript if p is outside [1,24]. *)
  val pointCount : board -> int -> int

  val barCount : board -> player -> int
  val offCount : board -> player -> int

  (* Construct an arbitrary board from explicit per-point checker counts
     (point, count>0) for each side plus bar/off totals. Does NOT enforce
     the standard 15-checkers-per-side invariant (constructing partial /
     analysis positions, e.g. small bear-off scenarios, is intentional).
     Raises Domain if a point number is outside [1,24], a count is <= 0, a
     bar/off total is negative, or the same point is given for both white and
     black (a point cannot hold both colors at once). *)
  val mkBoard :
    { white : (int * int) list, black : (int * int) list
    , barWhite : int, barBlack : int, offWhite : int, offBlack : int } -> board

  (* True iff point p has >= 2 checkers belonging to the player OPPOSING
     `player` (i.e. `player` cannot land there). *)
  val isBlocked : board -> player -> int -> bool

  (* True iff `player` has no checkers on the bar and none outside their own
     home board (the precondition for bearing off). *)
  val allCheckersHome : board -> player -> bool
  val canBearOff : board -> player -> bool   (* alias of allCheckersHome *)

  (* Standard pip count: sum of each checker's distance to bear off (a
     checker on the bar counts as 25). The standard starting position is
     167 for both sides. *)
  val pipCount : board -> player -> int

  (* ---- Move geometry & legality ---- *)

  (* Pure arithmetic destination of playing `die` from `origin`, ignoring
     board state (blocking, bar-first, bear-off eligibility): Off whenever
     the arithmetic destination would fall at or past the player's own exit
     (<=0 for White, >=25 for Black). Bar entries never land on Off. *)
  val destPoint : player -> origin -> int -> dest

  (* All legal single-die moves for `player` playing exactly one die of
     value `die` (1..6) against the CURRENT board. If the player has any
     checkers on the bar, only bar-entry moves are returned (bar-first
     rule); otherwise every occupied origin is considered, including
     bear-off moves once `allCheckersHome` holds (respecting the exact- or
     farthest-checker overshoot rule). Raises Domain if die is outside
     [1,6]. *)
  val legalSingleMoves : board -> player -> int -> dieMove list

  (* Apply one die-move to a board, returning a new board (the argument is
     never mutated). Landing on a lone opposing checker sends it to that
     opponent's bar (a hit). Does not itself check legality, but raises
     Subscript if the origin or destination point is outside [1,24]. *)
  val applyMove : board -> dieMove -> board

  (* All maximal legal move sequences for playing a full roll: a double
     gives up to 4 uses of the same die, a mixed roll up to 2. Honors the
     standard forced-move rules: a player must use as many dice as
     possible, and if a mixed (non-double) roll can only ever play exactly
     one of its two dice (never both), the higher die must be the one
     played whenever playing it alone is itself legal. If the player has no
     legal move at all, returns the single empty sequence [[]] (a forced
     pass). Every returned sequence has the same (maximal) length. *)
  val legalMoveSequences : board -> player -> roll -> dieMove list list
end
