class_name ResortGoal extends Goal
## Points in your team's stash. First to fill it wins, or the fullest when time runs out.
func _init() -> void: kind = Kind.STEAL
func score(sim: MatchSim, r: MatchSim.Runner) -> float: return (sim as ResortSim).stash(sim.team(r))
func share(_sim: MatchSim, v: float) -> float: return clampf(v / Tune.RESORT_STASH_FULL, 0, 1)
func say(v: float) -> String: return "%d in the stash" % roundi(v)
## Teams with more. Team mates stand or fall together.
func rank(sim: MatchSim, r: MatchSim.Runner) -> int:
	var s := sim as ResortSim; var v := score(sim, r); return 1 + range(s.teams()).filter(func(t): return s.stash(t) > v).size()
func field(sim: MatchSim) -> int: return (sim as ResortSim).teams()
func best(sim: MatchSim) -> MatchSim.Runner: var s := sim as ResortSim; var t := s.ahead(); return s.runners[t * Tune.RESORT_TEAM_SIZE] if t >= 0 else null
func won(sim: MatchSim, r: MatchSim.Runner) -> bool: return sim.over and score(sim, r) > 0 and rank(sim, r) == 1
func leader(sim: MatchSim) -> MatchSim.Runner: return best(sim)
func title(sim: MatchSim, r: MatchSim.Runner) -> String: return "FEAST" if won(sim, r) else "TIME'S UP" if sim.time >= sim.limit else "OUT-EATEN"
