class_name Audit
## Test only: finds things you can see but walk through, and things you cannot see but
## bump into.   godot -- --shot=audit --map=resort
const LOW := .14          # what a lizard bumps its chest on
const HIGH := .50

static func run(m: Node3D) -> void:
	var c: Ground = m.course; var sim: MatchSim = m.sim; var seen := {}; var out := {}
	var stack: Array = [m.world]
	while stack:
		var n: Node = stack.pop_back()
		if n is Tracks or n == m.world.near_patch: continue
		var list: Array = []; var mesh: Mesh = null
		if n is Scatter: mesh = n.mms[0].mesh; list = n.at
		else:
			stack.append_array(n.get_children())
			if n is MultiMeshInstance3D and n.visible: mesh = n.multimesh.mesh; for i in n.multimesh.instance_count: list.append(n.global_transform * n.multimesh.get_instance_transform(i))
			elif n is MeshInstance3D and n.visible: mesh = n.mesh; list = [n.global_transform]
		if mesh == null or list.is_empty() or m.world.chunks.any(func(t): return n in t[2]): continue
		var V := mesh.get_faces(); var name_ := "%s %s %.1fx%.1fx%.1f" % [n.get_class(), n.name, mesh.get_aabb().size.x, mesh.get_aabb().size.y, mesh.get_aabb().size.z]
		if V.size() > 60000: V = V.slice(0, V.size())
		for X: Transform3D in list:
			var bb := X * mesh.get_aabb()
			if bb.size.y < LOW or bb.size.x > 300: continue
			var bad := {}; var all := {}
			var step := maxi(1, V.size() / 9000) * 3
			for t in range(0, V.size(), step):
				var a := X * V[t]; var b := X * V[t + 1]; var d := X * V[t + 2]; var k := clampi(int(maxf(a.distance_to(b), maxf(b.distance_to(d), a.distance_to(d))) / .3) + 1, 1, 40)
				for i in k + 1: for j in k + 1 - i:
					var q := a + (b - a) * (i / float(k)) + (d - a) * (j / float(k)); var g := c.height(q.x, q.z)
					if q.y < g + LOW or q.y > g + HIGH or c.has_sea(q.x, -q.z) and g < -.4: continue
					var key := Vector2i(roundi(q.x / .3), roundi(q.z / .3)); seen[key] = true
					if all.has(key): continue
					all[key] = true
					var w := Vector3(q.x, g, q.z)
					if open_(c, w) and open_(c, w + Vector3(.18, 0, 0)) and open_(c, w - Vector3(.18, 0, 0)) and open_(c, w + Vector3(0, 0, .18)) and open_(c, w - Vector3(0, 0, .18)): bad[key] = w
			if bad.size() >= 3 and bad.size() > all.size() * .08:
				var o: Array = out.get_or_add(name_, [0, 0.0, []]); o[0] += 1; o[1] += bad.size() / float(all.size()); if o[2].size() < 3: o[2].append(bad.values()[bad.size() / 2].snapped(Vector3.ONE * .1))
	for k in out: print("GHOST %4d copies, %3d%% of each open  %s  at %s" % [out[k][0], out[k][1] / out[k][0] * 100, k, out[k][2]])
	var hid := {}
	var x := -c.reach(0.0); var E := c.ends()
	while x < c.reach(0.0):
		var p := E.x
		while p < E.y:
			var w := Vector3(x, c.height(x, -p), -p)
			if not c.has_sea(x, p) and c.fence(w).is_equal_approx(w) and not open_(c, w):
				var near := false
				for i in range(-3, 4): for j in range(-3, 4): near = near or seen.has(Vector2i(roundi(x / .3) + i, roundi(w.z / .3) + j))
				if not near: hid[Vector2i(roundi(x / 4), roundi(w.z / 4))] = w
			p += .5
		x += .5
	print("UNSEEN %d places  %s" % [hid.size(), hid.values().slice(0, 12).map(func(v): return v.snapped(Vector3.ONE * .1))])

## Could a lizard stand here?
static func open_(c: Ground, q: Vector3) -> bool:
	if c.fence(q).distance_to(q) > .02: return false
	for k: Ground.Rock in c.rocks_near(-q.z, q.x): if Vector2(q.x - k.pos.x, q.z - k.pos.z).length() < k.edge(q.x - k.pos.x, q.z - k.pos.z) + .18 and q.y < k.pos.y + k.h * 1.05: return false
	if c.trunk_hit(q, .18) != Vector3.ZERO: return false
	return not (c.blocks and c.shove(q, .2).distance_to(q) > .02)
