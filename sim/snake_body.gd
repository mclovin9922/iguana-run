class_name SnakeBody extends PredBody
## A snake somebody is: one of the match's seats, which used to be a lizard. The seat
## holds the rules and the input; this gives it a snake's shape, so that everything
## that draws, frames, sounds or warns of a snake works for it as it stands.
var size := 1.0

func move(sim: MatchSim, q: MatchSim.Pred) -> void: (sim as InfectSim).wear(q)
