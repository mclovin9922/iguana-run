class_name BeachGoal extends Goal
## Reach the arch.
func score(_sim: MatchSim, r: MatchSim.Runner) -> float: return Course.FINISH if r.st == MatchSim.S.DONE else clampf(-r.pos.z, 0, Course.FINISH)
func say(v: float) -> String: return "%d m" % int(v)
func share(_sim: MatchSim, v: float) -> float: return clampf(v / Course.FINISH, 0, 1)
func crowd(sim: MatchSim) -> Vector3: return Vector3(0, 0, -clampf(sim._pack, 20, Course.FINISH))
func along(r: MatchSim.Runner) -> float: return clampf(-r.pos.z / Course.FINISH, 0, 1)
func title(_sim: MatchSim, _r: MatchSim.Runner) -> String: return "YOU MADE IT"
func _init() -> void: strip = [[Course.SHORE / Course.FINISH, Color(1, .92, .76, .55)], [Course.ROCK / Course.FINISH, Color(.42, .80, .82, .6)], [1.0, Color(.62, .86, .44, .8)]]
