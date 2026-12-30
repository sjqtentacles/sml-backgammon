(* backgammon.sml - board, pip count, and legal-move generation.

   `board` is represented as a 25-slot array (index 0 unused; indices 1..24
   are the points) of SIGNED counts (positive = White, negative = Black),
   plus bar/off counts per side. Every public operation that "changes" a
   board (applyMove) copies the array first and returns a new record, so
   boards are persistent values (mirroring the copy-on-update style used
   elsewhere in this fleet, e.g. sml-fenwick). *)

structure Backgammon :> BACKGAMMON =
struct

  datatype player = White | Black

  fun other White = Black
    | other Black = White

  datatype origin = Bar | Point of int
  datatype dest = Off | To of int

  type dieMove = { mover : player, origin : origin, die : int, dest : dest }

  type roll = int * int

  fun isDouble ((d1, d2) : roll) = d1 = d2

  (* ---------------------------------------------------------------- *)
  type board =
    { points : int array, barWhite : int, barBlack : int, offWhite : int, offBlack : int }

  fun copyArr a = Array.tabulate (Array.length a, fn i => Array.sub (a, i))

  fun pointCount ({ points, ... } : board) p =
    if p < 1 orelse p > 24 then raise Subscript else Array.sub (points, p)

  fun barCount ({ barWhite, barBlack, ... } : board) player =
    case player of White => barWhite | Black => barBlack

  fun offCount ({ offWhite, offBlack, ... } : board) player =
    case player of White => offWhite | Black => offBlack

  fun mkBoard { white, black, barWhite, barBlack, offWhite, offBlack } : board =
    let
      val arr = Array.array (25, 0)
      fun place sign (p, c) =
        if p < 1 orelse p > 24 orelse c <= 0 then raise Domain
        else if Array.sub (arr, p) <> 0 then raise Domain
        else Array.update (arr, p, sign * c)
      val () = if List.exists (fn n => n < 0) [barWhite, barBlack, offWhite, offBlack]
               then raise Domain else ()
      val () = List.app (place 1) white
      val () = List.app (place ~1) black
    in
      { points = arr, barWhite = barWhite, barBlack = barBlack
      , offWhite = offWhite, offBlack = offBlack }
    end

  val startingBoard =
    mkBoard
      { white = [(24,2), (13,5), (8,3), (6,5)]
      , black = [(1,2), (12,5), (17,3), (19,5)]
      , barWhite = 0, barBlack = 0, offWhite = 0, offBlack = 0 }

  fun isBlocked board player p =
    case player of
        White => pointCount board p <= ~2
      | Black => pointCount board p >= 2

  fun allCheckersHome board player =
    barCount board player = 0
    andalso
    (case player of
         White => List.all (fn p => pointCount board p <= 0) (List.tabulate (18, fn i => i + 7))
       | Black => List.all (fn p => pointCount board p >= 0) (List.tabulate (18, fn i => i + 1)))

  val canBearOff = allCheckersHome

  fun distanceOf player p = case player of White => p | Black => 25 - p

  fun pipCount board player =
    let
      fun contribution p =
        let val c = pointCount board p
        in
          case player of
              White => if c > 0 then p * c else 0
            | Black => if c < 0 then (25 - p) * (~c) else 0
        end
      val onBoard = List.foldl (fn (p, acc) => acc + contribution p) 0 (List.tabulate (24, fn i => i + 1))
    in onBoard + 25 * barCount board player end

  (* ---------------------------------------------------------------- *)
  fun destPoint player origin die =
    case origin of
        Bar => (case player of White => To (25 - die) | Black => To die)
      | Point p =>
          (case player of
               White => if p - die <= 0 then Off else To (p - die)
             | Black => if p + die >= 25 then Off else To (p + die))

  (* farthest-from-home occupied home-board point (0 if none occupied) *)
  fun maxHomeDistance board player =
    let
      val homePoints = case player of White => List.tabulate (6, fn i => i + 1)
                                     | Black => List.tabulate (6, fn i => i + 19)
      fun owns p = case player of White => pointCount board p > 0 | Black => pointCount board p < 0
      val dists = List.mapPartial (fn p => if owns p then SOME (distanceOf player p) else NONE) homePoints
    in List.foldl Int.max 0 dists end

  fun legalSingleMoves board player die =
    if die < 1 orelse die > 6 then raise Domain
    else if barCount board player > 0 then
      case destPoint player Bar die of
          To q => if isBlocked board player q
                  then []
                  else [{ mover = player, origin = Bar, die = die, dest = To q }]
        | Off => []   (* unreachable: bar entries never overshoot *)
    else
      let
        val home = allCheckersHome board player
        val maxDist = if home then maxHomeDistance board player else 0
        fun owns p = case player of White => pointCount board p > 0 | Black => pointCount board p < 0
        fun moveFrom p =
          if not (owns p) then NONE
          else
            case destPoint player (Point p) die of
                To q =>
                  if isBlocked board player q then NONE
                  else SOME { mover = player, origin = Point p, die = die, dest = To q }
              | Off =>
                  if not home then NONE
                  else
                    let val dist = distanceOf player p
                    in
                      if die = dist orelse (die > dist andalso dist = maxDist)
                      then SOME { mover = player, origin = Point p, die = die, dest = Off }
                      else NONE
                    end
      in List.mapPartial moveFrom (List.tabulate (24, fn i => i + 1)) end

  fun applyMove (board : board) (move : dieMove) : board =
    let
      val { mover, origin, die = _, dest } = move
      (* slot 0 exists but is not a point, so the array's own check is not enough *)
      fun checkPoint p = if p < 1 orelse p > 24 then raise Subscript else ()
      val () = case origin of Bar => () | Point p => checkPoint p
      val () = case dest of Off => () | To q => checkPoint q
      val arr' = copyArr (#points board)
      val (bw0, bb0) = (#barWhite board, #barBlack board)
      val (ow0, ob0) = (#offWhite board, #offBlack board)
      val delta = case mover of White => 1 | Black => ~1

      (* remove the moving checker from its origin *)
      val (bw1, bb1) =
        case origin of
            Bar => (case mover of White => (bw0 - 1, bb0) | Black => (bw0, bb0 - 1))
          | Point p =>
              (Array.update (arr', p, Array.sub (arr', p) - delta); (bw0, bb0))

      (* place it at its destination *)
      val (bw2, bb2, ow1, ob1) =
        case dest of
            Off =>
              (bw1, bb1,
               case mover of White => ow0 + 1 | Black => ow0,
               case mover of Black => ob0 + 1 | White => ob0)
          | To q =>
              let
                val cur = Array.sub (arr', q)
                val hit = case mover of White => cur = ~1 | Black => cur = 1
                val (bw', bb') =
                  if hit then (case mover of White => (bw1, bb1 + 1) | Black => (bw1 + 1, bb1))
                  else (bw1, bb1)
                val newVal = if hit then delta else cur + delta
              in
                Array.update (arr', q, newVal);
                (bw', bb', ow0, ob0)
              end
    in
      { points = arr', barWhite = bw2, barBlack = bb2, offWhite = ow1, offBlack = ob1 }
    end

  (* ---------------------------------------------------------------- *)
  fun distinctInts xs =
    List.foldr (fn (x, acc) => if List.exists (fn y => y = x) acc then acc else x :: acc) [] xs

  fun removeFirst v [] = []
    | removeFirst v (x :: xs) = if x = v then xs else x :: removeFirst v xs

  (* full-tree search: at each step, try every legal move for every still-
     available die VALUE (not a fixed order), so both orderings of a mixed
     roll and every arrangement of a double are all explored. *)
  fun searchSeqs board player remaining =
    let
      val vals = distinctInts remaining
      val branches =
        List.concat
          (map (fn v =>
                  map (fn mv => (mv, applyMove board mv, removeFirst v remaining))
                      (legalSingleMoves board player v))
               vals)
    in
      if null branches then [[]]
      else
        List.concat
          (map (fn (mv, board', remaining') =>
                  map (fn rest => mv :: rest) (searchSeqs board' player remaining'))
               branches)
    end

  fun legalMoveSequences board player ((d1, d2) : roll) =
    let
      val remaining = if d1 = d2 then [d1, d1, d1, d1] else [d1, d2]
      val allSeqs = searchSeqs board player remaining
      val maxLen = List.foldl (fn (s, m) => Int.max (length s, m)) 0 allSeqs
      val maxSeqs = List.filter (fn s => length s = maxLen) allSeqs
    in
      if d1 <> d2 andalso maxLen = 1 then
        let
          val higherDie = Int.max (d1, d2)
          val higherPossible =
            List.exists (fn s => case s of [mv] => #die mv = higherDie | _ => false) maxSeqs
        in
          if higherPossible
          then List.filter (fn s => case s of [mv] => #die mv = higherDie | _ => false) maxSeqs
          else maxSeqs
        end
      else maxSeqs
    end

end
