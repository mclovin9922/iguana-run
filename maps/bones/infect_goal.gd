class_name InfectGoal extends Goal
## A lizard wants to see the sun, or be the last. A snake is ranked by what it ate.
const WON := 100.0
func _init() -> void: kind = Kind.SURVIVE
func score(sim: MatchSim, r: MatchSim.Runner) -> float:
	var s := sim as InfectSim; return (WON if won(sim, r) else 0.0) + s.eaten.get(r.id, 0) + s.lasted.get(r.id, 0.0) * .0001      # eaten level: whoever stayed a lizard longer
func say(v: float) -> String: return "survived" if v >= WON else "%d eaten" % int(v)
func won(sim: MatchSim, r: MatchSim.Runner) -> bool: return sim.over and r.side == 0 and r.st != MatchSim.S.DEAD
func title(sim: MatchSim, r: MatchSim.Runner) -> String:
	return ("SUNRISE" if sim.time > sim.limit else "LAST ONE LEFT") if won(sim, r) else "FANGED"
