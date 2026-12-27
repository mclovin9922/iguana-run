class_name InfectGoal extends Goal
## Stay alive. Points for every second you do, and for everyone you catch once you have not.
func _init() -> void: kind = Kind.SURVIVE
func score(sim: MatchSim, r: MatchSim.Runner) -> float:
	var s := sim as InfectSim; return s.lasted.get(r.id, sim.time) + s.caught.get(r.id, 0) * Tune.INFECT_CATCH_POINTS + (Tune.INFECT_LAST_POINTS if won(sim, r) else 0.0)
func say(v: float) -> String: return "%d points" % int(v)
func share(_sim: MatchSim, v: float) -> float: return clampf(v / (Tune.INFECT_SECONDS + Tune.INFECT_LAST_POINTS), 0, 1)
func won(sim: MatchSim, r: MatchSim.Runner) -> bool: return sim.over and r.side == 0 and r.st == MatchSim.S.RUN
func title(sim: MatchSim, r: MatchSim.Runner) -> String:
	return ("LAST ONE LEFT" if (sim as InfectSim).living().size() == 1 else "SURVIVED") if won(sim, r) else "RISEN"
