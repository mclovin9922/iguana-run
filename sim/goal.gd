class_name Goal extends RefCounted
## What a match is about. Bots, scoring, the hawk and the end card only ever ask
## these questions, so none of them assumes a line to run along.
enum Kind { REACH, STEAL, HOLD, SURVIVE }
var kind: int = Kind.REACH

## How well this one is doing: bigger is better, and the winner has the most.
func score(_sim: MatchSim, _r: MatchSim.Runner) -> float: return 0.0
## The number for the end card, in words.
func say(v: float) -> String: return str(int(v))
## 0 at the start, 1 with nothing left to do. For the end card's bar.
func share(_sim: MatchSim, _v: float) -> float: return -1.0       # below 0: no bar
## Did this one win?
func won(_sim: MatchSim, r: MatchSim.Runner) -> bool: return r.st == MatchSim.S.DONE
func place(sim: MatchSim, r: MatchSim.Runner) -> int: return sim.ranking(r)
## How many did better, where it is the score that counts and not who got there first.
func rank(sim: MatchSim, r: MatchSim.Runner) -> int:
	var v := score(sim, r); return 1 + sim.runners.filter(func(o): return o != r and score(sim, o) > v).size()
## Out of how many places.
func field(sim: MatchSim) -> int: return sim.runners.size()
## The one with the best score, if anybody has any and nobody shares it.
func best(sim: MatchSim) -> MatchSim.Runner:
	var o: MatchSim.Runner = null; var b := 0.0
	for r in sim.runners:
		var v := score(sim, r)
		if v > b: b = v; o = r
		elif v == b: o = null
	return o
## Who is out in front, for the world to show.
func leader(_sim: MatchSim) -> MatchSim.Runner: return null
## Roughly where everyone is, for a hawk with nothing in sight.
func crowd(sim: MatchSim) -> Vector3:
	var o := Vector3.ZERO; var n := 0
	for r in sim.runners: if r.st in [MatchSim.S.RUN, MatchSim.S.SWIM]: o += r.pos; n += 1
	return o / maxf(n, 1)
## How far along a straight run this one is, 0 to 1. Below 0: there is no run to draw.
func along(r: MatchSim.Runner) -> float: return along_at(r.pos)
func along_at(_p: Vector3) -> float: return -1.0
var strip := []                 # the run's stretches, for the line along the top: [ends at 0 to 1, colour]
## What the end card says.
func title(sim: MatchSim, r: MatchSim.Runner) -> String: return "YOU WIN" if won(sim, r) else "TIME'S UP"
