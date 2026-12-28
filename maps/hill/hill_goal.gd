class_name HillGoal extends Goal
## Seconds alone on the throne, kept as groups of lit spines: eight win, or the most when
## time runs out. The spines are the only thing that shows it until the match is over.
const EACH := Tune.HILL_TARGET / Tune.HILL_GROUPS
func _init() -> void: kind = Kind.HOLD
## Whole groups first, then the part of the next one; whoever won stands above a tie.
func score(sim: MatchSim, r: MatchSim.Runner) -> float:
	var s := sim as HillSim; var h: float = s.held.get(r.id, 0.0); return minf(h, Tune.HILL_TARGET) + (.01 if s.winner == r else 0.0)
func say(v: float) -> String: return "%d of %d spines" % [int(v / EACH + .0001), Tune.HILL_GROUPS]
func share(_sim: MatchSim, v: float) -> float: return clampf(v / Tune.HILL_TARGET, 0, 1)
func won(sim: MatchSim, r: MatchSim.Runner) -> bool: return sim.over and best(sim) == r
func best(sim: MatchSim) -> MatchSim.Runner: var w := (sim as HillSim).winner; return w if w else super(sim)
func place(sim: MatchSim, r: MatchSim.Runner) -> int: return 1 if (sim as HillSim).winner == r else maxi(rank(sim, r), 2 if (sim as HillSim).winner else 1)
func title(sim: MatchSim, r: MatchSim.Runner) -> String: return "KING" if won(sim, r) else "DETHRONED"
