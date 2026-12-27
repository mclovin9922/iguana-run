extends SceneTree
## Can the course be run, and does a leap pay? Lone lizards, nothing hunting.
##  1 every trench, ledge and low row: with a leap, and without one
##  2 what a body pushing at the sides meets: is it always rock or bank?
##  3 rocks you can see but not reach
## godot --headless --path . -s tests/course.gd
var c := Course.new(11)
func lone() -> MatchSim:
	var s := BeachSim.new(3, 1, c); s.runners[0].st = MatchSim.S.RUN; return s
func go(s: MatchSim, x: float, p: float, to: float, leap_at: float, secs := 9.0) -> float:
	var m: MatchSim.Runner = s.runners[0]; m.pos = Vector3(x, c.height(x, -p), -p); m.vel = Vector3(0, 0, -6.6); m.stamina = 1; m.cool = 0; m.leap = 0; m.st = MatchSim.S.RUN; m.peak = -99
	for t in int(secs * 30):
		m.hp = 1; m.safe = 9; m.input.move = Vector2(clampf((x - m.pos.x) * .3, -.5, .5), 1); m.input.leap = m.input.leap or leap_at > 0 and -m.pos.z > leap_at and -m.pos.z < leap_at + .5; s._move(m); m.input.leap = false
		if -m.pos.z > to: return t / 30.0
	return -1.0
func _initialize() -> void:
	var s := lone(); var bad := 0
	for t in c.trenches:
		var a := go(s, t.x, t.p - 6.0, t.p + 6.0, 0); var b := go(s, t.x, t.p - 6.0, t.p + 6.0, t.p - 2.4); print("trench  p %.0f x %.0f  climb through %.2f s, leap %.2f s" % [t.p, t.x, a, b]); bad += int(a < 0)
	for l in c.ledges:
		var a := go(s, l.x, l.y - 9.0, l.y + 5.0, 0); var b := go(s, l.x, l.y - 9.0, l.y + 5.0, l.y - 7.0); print("ledge   p %.0f x %.0f  scramble up %.2f s, leap %.2f s" % [l.y, l.x, a, b]); bad += int(a < 0)
	var low_ok := 0; var low_n := 0
	for w in c.gaps.size(): for g in c.gaps[w]:
		if g[2] == 0: if go(s, g[0], Course.WALLS[w] - 7.0, Course.WALLS[w] + 7.0, 0) < 0: print("CLEAR WAY BLOCKED wall ", w, " x ", g[0]); bad += 1
		if g[2] == 2: low_n += 1; low_ok += int(go(s, g[0], Course.WALLS[w] - 7.0, Course.WALLS[w] + 7.0, Course.WALLS[w] - 2.6, 3.0) > 0)
	print("low rows cleared with a leap ", low_ok, " of ", low_n, "   blocked ways ", bad)
	# the sides
	var bare := 0; var n := 0; var where := []
	for j in range(0, Course.NP, 3):
		var p := Course.P0 + j * Course.CELL; if p < 2.0 or p > Course.FINISH: continue
		for g in [-1.0, 1.0]:
			n += 1; var x: float = -c.side_l[j] if g < 0 else c.side_r[j]
			var rise := c.height(x + g * 2.5, -p) - c.height(x - g, -p); var rock := false
			for q in c.cliffs:
				var L: float = CliffShape.BOX[q.kind][1].x * q.scale.x; if signf(q.at.x) == g and q.at.z < 13.0 and absf(-q.at.z - p) < L * .5 + 1.5: rock = true
			if not rock and rise < 1.2: bare += 1; where.append([int(p), g])
	print("side stops with nothing to see there: ", bare, " of ", n, " ", where.slice(0, 12))
	var off := 0; for k in c.rocks: var j := clampi(roundi((-k.pos.z - Course.P0) / Course.CELL), 0, Course.NP - 1); if -k.pos.z < Course.LAVA and (k.pos.x - k.r > c.side_r[j] or k.pos.x + k.r < -c.side_l[j]): off += 1
	print("beach rocks out of reach ", off); quit()
