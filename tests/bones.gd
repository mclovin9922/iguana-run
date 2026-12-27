extends SceneTree
## The boneyard: every room has two ways out even with every crawlway shut, the risen get up far
## off and out of sight, and nobody can sit anywhere for good.
func _init() -> void:
	var c := BonesGround.new(); var s := InfectSim.new(4, 0, c); var least := 9
	for i in 9:
		var n := 0
		for d in c.doors: var q := Vector3(d.x, 0, -d.y); if maxf(absf(q.x - c.rooms[i].x), absf(q.z - c.rooms[i].z)) < 11.0: n += 1; if s._wide.is_point_solid(Vector2i(roundi(q.x), roundi(q.z))): print("shut door ", d)
		least = mini(least, n)
	print("fewest always-open ways out of a room: ", least)
	# Take each doorway away in turn: everywhere can still be reached, so nothing is a dead end
	var cut := 0; s.nav = s._wide
	for d in c.doors:
		var a := Rect2i(roundi(d.x) - 3, roundi(-d.y) - 3, 7, 7); var was := []
		for z in range(a.position.y, a.end.y): for x in range(a.position.x, a.end.x): was.append(s.nav.is_point_solid(Vector2i(x, z))); s.nav.set_point_solid(Vector2i(x, z), true)
		for r in c.rooms: if s.way_length(c.rooms[4] + Vector3(4.5, 0, 4.5), r + Vector3(4.5, 0, 4.5)) == 0: cut += 1
		var k := 0
		for z in range(a.position.y, a.end.y): for x in range(a.position.x, a.end.x): s.nav.set_point_solid(Vector2i(x, z), was[k]); k += 1
	print("rooms cut off when any one doorway is blocked: ", cut)
	var near := 99.0; var seen := 0; var n := 0; var at := {}
	for k in 3:
		s = InfectSim.new(200 + k, 0, c); var was := 0
		while not s.over:
			s.step()
			if s.stuck > was: was = s.stuck; for r in s.runners: if r.back > .49: var z := Vector2i(snappedi(int(r.pos.x), 3), snappedi(int(-r.pos.z), 3)); at[z] = at.get(z, 0) + 1
			for e in s.events: if e.t == "back": n += 1; for o in s.living(): near = minf(near, o.pos.distance_to(e.pos)); seen += int(c.sight(o.pos + Vector3(0, .5, 0), e.pos + Vector3(0, .5, 0)))
			s.events.clear()
	print("got up again %d times, never nearer than %.1f, in sight of somebody %d" % [n, near, seen]); print("freed at ", at)
	# Somebody who never moves, wherever they are
	var longest := 0.0
	for k in 12:
		s = InfectSim.new(300 + k, 1, c); var r := s.runners[0]; if r.side == 1: continue
		r.bot = false; r.pos = [c.tunnels[k % 4].pos, c.perches[k % 6].pos + Vector3(0, BonesGround.PERCH, 0), c.rooms[k % 9] + Vector3(8.5, 0, 8.5)][k % 3]; if k % 3 == 2: r.input.dig = true
		while not s.over and r.side == 0 and r.st != MatchSim.S.DEAD: s.step()
		longest = maxf(longest, s.time); s.events.clear()
	print("sitting still, the longest anyone lasted: %.0f s" % longest); quit()
