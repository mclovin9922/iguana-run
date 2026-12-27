class_name ResortGoal extends Goal
## Points for food that has reached your own burrow. Most when time runs out wins.
func _init() -> void: kind = Kind.STEAL
func score(sim: MatchSim, r: MatchSim.Runner) -> float: return (sim as ResortSim).bank.get(r.id, 0)
func say(v: float) -> String: return "%d stolen" % int(v)
func won(sim: MatchSim, r: MatchSim.Runner) -> bool: return sim.over and score(sim, r) > 0 and rank(sim, r) == 1
func leader(sim: MatchSim) -> MatchSim.Runner: return best(sim)
func title(sim: MatchSim, r: MatchSim.Runner) -> String: return "FEAST" if won(sim, r) else "TIME'S UP"
