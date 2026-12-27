class_name HillGoal extends Goal
## Seconds alone on the hill. First to the target, or most when time runs out.
func _init() -> void: kind = Kind.HOLD
func score(sim: MatchSim, r: MatchSim.Runner) -> float: return (sim as HillSim).held.get(r.id, 0.0)
func say(v: float) -> String: return "%d seconds" % int(v)
func share(_sim: MatchSim, v: float) -> float: return clampf(v / Tune.HILL_TARGET, 0, 1)
func won(sim: MatchSim, r: MatchSim.Runner) -> bool: return sim.over and best(sim) == r
func leader(sim: MatchSim) -> MatchSim.Runner: return best(sim)
func title(sim: MatchSim, r: MatchSim.Runner) -> String: return "KING" if won(sim, r) else "DETHRONED"
