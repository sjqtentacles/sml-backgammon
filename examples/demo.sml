(* demo.sml - a short deterministic playthrough. Dice are drawn from a
   seeded PRNG (sml-prng's SplitMix64, demo-only dependency; the engine
   itself takes no randomness at all) and, each turn, the FIRST legal move
   sequence returned by Backgammon.legalMoveSequences is played (not
   necessarily the best move -- this demo exercises move generation and
   application, not strategy). Deterministic: identical output on every run
   and on both compilers. *)

structure B = Backgammon
structure R = Prng.SplitMix64

fun rollDice state =
  let
    val (d1, state1) = R.intRange (1, 6) state
    val (d2, state2) = R.intRange (1, 6) state1
  in ((d1, d2), state2) end

fun showRoll ((d1, d2) : B.roll) = "(" ^ Int.toString d1 ^ "," ^ Int.toString d2 ^ ")"
fun originStr B.Bar = "bar"
  | originStr (B.Point p) = Int.toString p
fun destStr B.Off = "off"
  | destStr (B.To p) = Int.toString p
fun moveStr ({ origin, dest, ... } : B.dieMove) = originStr origin ^ "/" ^ destStr dest
fun seqStr s = String.concatWith " " (map moveStr s)
fun playerName B.White = "White"
  | playerName B.Black = "Black"

fun playTurn (board, player, state) =
  let
    val (roll, state') = rollDice state
    val chosen = hd (B.legalMoveSequences board player roll)
    val board' = List.foldl (fn (mv, b) => B.applyMove b mv) board chosen
    val () =
      print (playerName player ^ " rolls " ^ showRoll roll
             ^ (if null chosen then "  -> no legal move (pass)\n"
                else "  -> plays " ^ seqStr chosen ^ "\n"))
  in (board', state') end

fun loop (board, _, state, 0) = (board, state)
  | loop (board, player, state, n) =
      let val (board', state') = playTurn (board, player, state)
      in loop (board', B.other player, state', n - 1) end

val seed = R.seed 0wxFEED5EEDCAFEBABE

val () = print "sml-backgammon demo: a short deterministic seeded playthrough\n"
val () = print "Deterministic seed 0wxFEED5EEDCAFEBABE (SplitMix64 dice)\n\n"
val () = print ("Starting pip counts: White "
                 ^ Int.toString (B.pipCount B.startingBoard B.White)
                 ^ ", Black " ^ Int.toString (B.pipCount B.startingBoard B.Black) ^ "\n\n")

val (finalBoard, _) = loop (B.startingBoard, B.White, seed, 6)

val () = print "\nAfter 6 turns:\n"
val () = print ("  White pip count: " ^ Int.toString (B.pipCount finalBoard B.White) ^ "\n")
val () = print ("  Black pip count: " ^ Int.toString (B.pipCount finalBoard B.Black) ^ "\n")
val () = print ("  White bar: " ^ Int.toString (B.barCount finalBoard B.White)
                 ^ "   Black bar: " ^ Int.toString (B.barCount finalBoard B.Black) ^ "\n")
