(* Tests for sml-backgammon.

   Reference vectors: the standard starting position and its 167 pip count
   for both sides (well-known constant, see Wikipedia "Backgammon" / the US
   Backgammon Federation rules), hand-derived legal-move sets for specific
   constructed positions (bar entry against a mix of blocked/open/blot
   points, bear-off legality including the "overshoot only from the
   farthest checker" rule, the opening 3-1 roll), and an exhaustive
   structural check over all 36 opening rolls. sml-check properties (over
   randomly generated rolls, seeded via sml-prng through sml-check's shared
   PRNG) round out the coverage. *)

structure Tests =
struct
  open Harness
  open Backgammon

  fun originStr Bar = "Bar"
    | originStr (Point p) = Int.toString p
  fun destStr Off = "Off"
    | destStr (To p) = Int.toString p
  fun moveStr ({ mover, origin, die, dest } : dieMove) =
    (case mover of White => "W" | Black => "B") ^ " " ^ originStr origin
    ^ "/" ^ destStr dest ^ " (die " ^ Int.toString die ^ ")"
  fun seqStr s = "[" ^ String.concatWith "; " (map moveStr s) ^ "]"
  fun showRoll ((d1, d2) : roll) = "(" ^ Int.toString d1 ^ "," ^ Int.toString d2 ^ ")"

  fun checkMoveMember name expected moves =
    Harness.check name (List.exists (fn m => m = expected) moves)
  fun checkSeqMember name expected seqs =
    Harness.check name (List.exists (fn s => s = expected) seqs)

  fun totalCheckers b player =
    let
      fun cnt p = case player of White => Int.max (pointCount b p, 0)
                                | Black => Int.max (~ (pointCount b p), 0)
      val onBoard = List.foldl (fn (p, acc) => acc + cnt p) 0 (List.tabulate (24, fn i => i + 1))
    in onBoard + barCount b player + offCount b player end

  fun runAll () =
    let

      (* ---------------------------------------------------------- *)
      val () = section "player / roll helpers"
      val () = check "other White = Black" (other White = Black)
      val () = check "other Black = White" (other Black = White)
      val () = check "isDouble (3,3)" (isDouble (3, 3))
      val () = check "not (isDouble (3,1))" (not (isDouble (3, 1)))

      (* ---------------------------------------------------------- *)
      val () = section "startingBoard: standard layout and pip count 167 (Wikipedia \"Backgammon\")"
      val () = checkInt "White 24-point"  (2, pointCount startingBoard 24)
      val () = checkInt "White 13-point"  (5, pointCount startingBoard 13)
      val () = checkInt "White 8-point"   (3, pointCount startingBoard 8)
      val () = checkInt "White 6-point"   (5, pointCount startingBoard 6)
      val () = checkInt "Black 1-point"   (~2, pointCount startingBoard 1)
      val () = checkInt "Black 12-point"  (~5, pointCount startingBoard 12)
      val () = checkInt "Black 17-point"  (~3, pointCount startingBoard 17)
      val () = checkInt "Black 19-point"  (~5, pointCount startingBoard 19)
      val () = checkInt "White pip count = 167" (167, pipCount startingBoard White)
      val () = checkInt "Black pip count = 167" (167, pipCount startingBoard Black)
      val () = checkInt "White has 15 checkers total" (15, totalCheckers startingBoard White)
      val () = checkInt "Black has 15 checkers total" (15, totalCheckers startingBoard Black)

      (* ---------------------------------------------------------- *)
      val () = section "mkBoard validation"
      val () = checkRaises "mkBoard: point 0 out of range raises Domain"
                 (fn () => mkBoard { white = [(0,1)], black = [], barWhite=0, barBlack=0, offWhite=0, offBlack=0 })
      val () = checkRaises "mkBoard: point 25 out of range raises Domain"
                 (fn () => mkBoard { white = [(25,1)], black = [], barWhite=0, barBlack=0, offWhite=0, offBlack=0 })
      val () = checkRaises "mkBoard: non-positive count raises Domain"
                 (fn () => mkBoard { white = [(5,0)], black = [], barWhite=0, barBlack=0, offWhite=0, offBlack=0 })
      val () = checkRaises "mkBoard: same point both colors raises Domain"
                 (fn () => mkBoard { white = [(5,1)], black = [(5,1)], barWhite=0, barBlack=0, offWhite=0, offBlack=0 })

      fun raisesDomain name (bw, bb, ow, ob) =
        check name
          ((ignore (mkBoard { white = [(6,1)], black = [], barWhite = bw, barBlack = bb
                            , offWhite = ow, offBlack = ob }); false)
           handle Domain => true)
      val () = raisesDomain "mkBoard: negative barWhite raises Domain" (~1, 0, 0, 0)
      val () = raisesDomain "mkBoard: negative barBlack raises Domain" (0, ~1, 0, 0)
      val () = raisesDomain "mkBoard: negative offWhite raises Domain" (0, 0, ~1, 0)
      val () = raisesDomain "mkBoard: negative offBlack raises Domain" (0, 0, 0, ~1)

      (* ---------------------------------------------------------- *)
      val () = section "isBlocked"
      val () = check "point 12 blocked for White (Black has 5)" (isBlocked startingBoard White 12)
      val () = check "point 24 blocked for Black (White has 2)" (isBlocked startingBoard Black 24)
      val () = check "point 24 NOT blocked for White (own checkers)" (not (isBlocked startingBoard White 24))
      val () = check "point 20 NOT blocked for either (empty)"
                 (not (isBlocked startingBoard White 20) andalso not (isBlocked startingBoard Black 20))

      (* ---------------------------------------------------------- *)
      val () = section "destPoint: pure move geometry"
      val () = check "White 24 with die 3 -> To 21" (destPoint White (Point 24) 3 = To 21)
      val () = check "White 3 with die 5 -> Off (overshoot)" (destPoint White (Point 3) 5 = Off)
      val () = check "White 5 with die 5 -> Off (exact)" (destPoint White (Point 5) 5 = Off)
      val () = check "Black 20 with die 5 -> Off (exact)" (destPoint Black (Point 20) 5 = Off)
      val () = check "Black 18 with die 5 -> To 23" (destPoint Black (Point 18) 5 = To 23)
      val () = check "White enters from Bar with die 3 -> To 22" (destPoint White Bar 3 = To 22)
      val () = check "Black enters from Bar with die 3 -> To 3" (destPoint Black Bar 3 = To 3)

      (* ---------------------------------------------------------- *)
      val () = section "legalSingleMoves: die range validation"
      val () = checkRaises "die 0 raises Domain" (fn () => legalSingleMoves startingBoard White 0)
      val () = checkRaises "die 7 raises Domain" (fn () => legalSingleMoves startingBoard White 7)

      (* ---------------------------------------------------------- *)
      val () = section "Bar re-entry legality + hitting (constructed position)"
      (* White has one checker on the bar. Black holds point 24 with 2 (blocks
         die 1 entry), a lone blot on point 23 (die 2 entry hits it), point 21
         with 2 (blocks die 4 entry), and point 20 open (die 5 enters freely). *)
      val barBoard =
        mkBoard { white = [], black = [(24,2),(23,1),(21,2)]
                , barWhite = 1, barBlack = 0, offWhite = 0, offBlack = 0 }

      val () = check "die 1 entry blocked (point 24 has 2 Black)"
                 (legalSingleMoves barBoard White 1 = [])
      val () = checkMoveMember "die 2 enters on the point-23 blot (a hit)"
                 { mover = White, origin = Bar, die = 2, dest = To 23 }
                 (legalSingleMoves barBoard White 2)
      val () = checkInt "die 2 has exactly one legal move" (1, length (legalSingleMoves barBoard White 2))
      val () = check "die 4 entry blocked (point 21 has 2 Black)"
                 (legalSingleMoves barBoard White 4 = [])
      val () = checkMoveMember "die 5 enters on the open point 20"
                 { mover = White, origin = Bar, die = 5, dest = To 20 }
                 (legalSingleMoves barBoard White 5)

      val hitMove = { mover = White, origin = Bar, die = 2, dest = To 23 } : dieMove
      val afterHit = applyMove barBoard hitMove
      val () = checkInt "hit sends the Black blot to the bar" (1, barCount afterHit Black)
      val () = checkInt "White now occupies point 23" (1, pointCount afterHit 23)
      val () = checkInt "White's bar count drops to 0 after entering" (0, barCount afterHit White)
      val () = checkInt "original barBoard is unchanged (persistence)" (1, barCount barBoard White)

      (* while any checkers remain on the bar, no non-bar move is offered *)
      val () = check "with a checker still on the bar and die 1 (blocked), no moves at all are legal"
                 (null (legalSingleMoves barBoard White 1))

      (* ---------------------------------------------------------- *)
      val () = section "Bear-off legality (exact match, farthest-only overshoot, blocked-by-farther-checker)"
      val notAllHome =
        mkBoard { white = [(6,3),(4,2),(2,1),(10,1)], black = []
                , barWhite = 0, barBlack = 0, offWhite = 0, offBlack = 0 }
      val allHome =
        mkBoard { white = [(6,3),(4,2),(2,1)], black = []
                , barWhite = 0, barBlack = 0, offWhite = 0, offBlack = 0 }
      val allHomeNoSix =
        mkBoard { white = [(4,2),(2,1)], black = []
                , barWhite = 0, barBlack = 0, offWhite = 0, offBlack = 0 }

      val () = check "not all home (checker on 10): allCheckersHome = false" (not (allCheckersHome notAllHome White))
      val () = check "not all home: die 6 offers no bear-off move"
                 (List.all (fn m => #dest m <> Off) (legalSingleMoves notAllHome White 6))
      val () = check "all home: allCheckersHome = true = canBearOff" (allCheckersHome allHome White andalso canBearOff allHome White)
      val () = check "all home, die 6: only the exact bear-off from the 6-point is legal"
                 (legalSingleMoves allHome White 6
                  = [{ mover = White, origin = Point 6, die = 6, dest = Off }])
      val die4Moves = legalSingleMoves allHome White 4
      val () = checkInt "all home, die 4: two legal moves (6/2 regular, 4/off exact)" (2, length die4Moves)
      val () = checkMoveMember "die 4: 6/2 is a legal regular move"
                 { mover = White, origin = Point 6, die = 4, dest = To 2 } die4Moves
      val () = checkMoveMember "die 4: 4/off is a legal exact bear-off"
                 { mover = White, origin = Point 4, die = 4, dest = Off } die4Moves
      val () = check "die 4 does NOT allow bearing off from the 2-point (farther checker on 6 blocks the overshoot)"
                 (not (List.exists (fn m => #origin m = Point 2 andalso #dest m = Off) die4Moves))
      val () = check "once the 6-point is empty, die 6 may bear off the new farthest checker (4-point)"
                 (legalSingleMoves allHomeNoSix White 6
                  = [{ mover = White, origin = Point 4, die = 6, dest = Off }])

      (* ---------------------------------------------------------- *)
      val () = section "Opening roll 3-1: legal responses (hand-derived from the starting position)"
      val seqs31 = legalMoveSequences startingBoard White (3, 1)
      val () = check "every legal 3-1 sequence uses both dice"
                 (List.all (fn s => length s = 2) seqs31)
      val () = checkSeqMember "legal: 6/3 (die 3) then 6/5 (die 1), two checkers off the 6-point"
                 [ { mover = White, origin = Point 6, die = 3, dest = To 3 }
                 , { mover = White, origin = Point 6, die = 1, dest = To 5 } ]
                 seqs31
      val () = checkSeqMember "legal: 6/5 (die 1) then 6/3 (die 3), the other order"
                 [ { mover = White, origin = Point 6, die = 1, dest = To 5 }
                 , { mover = White, origin = Point 6, die = 3, dest = To 3 } ]
                 seqs31
      val () = check "illegal: die 1 alone from the 13-point never appears (point 12 blocked by 5 Black)"
                 (not (List.exists
                         (fn s => List.exists (fn m => #origin m = Point 13 andalso #die m = 1) s)
                         seqs31))

      (* ---------------------------------------------------------- *)
      val () = section "Doubles (5,5): up to 4 moves"
      val seqs55 = legalMoveSequences startingBoard White (5, 5)
      val () = check "every legal (5,5) sequence uses all 4 dice"
                 (List.all (fn s => length s = 4) seqs55)
      val () = checkSeqMember "legal: four checkers walk 13/8, 13/8, 13/8, 13/8"
                 (List.tabulate (4, fn _ => { mover = White, origin = Point 13, die = 5, dest = To 8 }))
                 seqs55

      (* ---------------------------------------------------------- *)
      val () = section "applyMove persistence"
      val someMove = hd (legalSingleMoves startingBoard White 3)
      val _ = applyMove startingBoard someMove
      val () = checkInt "startingBoard itself is never mutated by applyMove" (2, pointCount startingBoard 24)

      (* ---------------------------------------------------------- *)
      val () = section "applyMove point range"
      fun raisesSubscript name mv =
        check name ((ignore (applyMove startingBoard mv); false) handle Subscript => true)
      val () = raisesSubscript "origin Point 0 raises Subscript"
                 { mover = White, origin = Point 0, die = 1, dest = To 5 }
      val () = raisesSubscript "origin Point 25 raises Subscript"
                 { mover = White, origin = Point 25, die = 1, dest = To 24 }
      val () = raisesSubscript "dest To 0 raises Subscript"
                 { mover = White, origin = Point 6, die = 6, dest = To 0 }
      val () = raisesSubscript "dest To 25 raises Subscript"
                 { mover = Black, origin = Point 19, die = 6, dest = To 25 }
      val edge = applyMove startingBoard
                   { mover = White, origin = Point 24, die = 6, dest = To 1 }
      val () = checkInt "points 24 and 1 are in range: origin" (1, pointCount edge 24)

      (* ---------------------------------------------------------- *)
      val () = section "Exhaustive: all 36 opening rolls yield well-formed legal-move sequences"
      val allRolls = List.concat (map (fn d1 => map (fn d2 => (d1, d2)) [1,2,3,4,5,6]) [1,2,3,4,5,6])
      val () =
        check "every roll: every sequence shares the same length, bounded by 2 (or 4 for doubles), never empty"
          (List.all
             (fn roll =>
                let
                  val seqs = legalMoveSequences startingBoard White roll
                  val lens = map length seqs
                  val bound = if isDouble roll then 4 else 2
                in
                  not (null seqs)
                  andalso List.all (fn l => l = hd lens) lens
                  andalso List.all (fn l => l <= bound) lens
                end)
             allRolls)
      val () =
        check "every one of the 36 opening rolls achieves the maximal dice count (start position is never stuck)"
          (List.all
             (fn roll =>
                let
                  val seqs = legalMoveSequences startingBoard White roll
                  val bound = if isDouble roll then 4 else 2
                in length (hd seqs) = bound end)
             allRolls)

      (* ---------------------------------------------------------- *)
      val () = section "Property (sml-check): legal play from the start never increases the mover's own pip count"
      val rollGen = Check.tuple2 (Check.choose (1,6), Check.choose (1,6))

      fun pipNonIncreasing b [] = true
        | pipNonIncreasing b (mv :: rest) =
            let val b' = applyMove b mv
            in pipCount b' White <= pipCount b White andalso pipNonIncreasing b' rest end

      val () =
        Harness.check "prop: every legal sequence from every roll is pip-count non-increasing for White"
          (case Check.quickCheck
                  (Check.forAll rollGen showRoll
                     (fn roll => List.all (pipNonIncreasing startingBoard) (legalMoveSequences startingBoard White roll))) of
               Check.Passed _ => true
             | Check.Failed _ => false)

      val () = section "Property (sml-check): applyMove conserves total checker counts for both players"
      fun conserves b [] = true
        | conserves b (mv :: rest) =
            let val b' = applyMove b mv
            in totalCheckers b' White = totalCheckers b White
               andalso totalCheckers b' Black = totalCheckers b Black
               andalso conserves b' rest
            end

      val () =
        Harness.check "prop: every legal sequence from every roll conserves 15 White + 15 Black checkers"
          (case Check.quickCheck
                  (Check.forAll rollGen showRoll
                     (fn roll => List.all (conserves startingBoard) (legalMoveSequences startingBoard White roll))) of
               Check.Passed _ => true
             | Check.Failed _ => false)

    in
      Harness.run ()
    end

  val run = runAll
end
