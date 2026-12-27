class_name PredBody extends RefCounted
## What a driven predator can do. Reads q.input, moves q, and never asks who
## filled it in. A predator without a body runs its old routine in MatchSim.

func move(_sim: MatchSim, _q: MatchSim.Pred) -> void: pass
