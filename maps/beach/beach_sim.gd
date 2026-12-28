class_name BeachSim extends MatchSim
## The gauntlet: a hundred lizards from the nests to the arch, with snakes, hawks,
## a hunter on the cliffs, the surf and a climb with boulders coming down it.

const SEATS := 100
const BIRD_NAMES := ["Talon","Razor","Squall","Cinder","Shrike","Vulcan","Gale","Hook","Comet","Sickle"]
var beach: Course:              # the same ground, with what only a beach has
	get: return course as Course

func _seat(humans: int) -> void:
	goal = BeachGoal.new(); limit = Tune.MATCH_SECONDS
	for i in SEATS:
		var r := Runner.new()
		r.id = i; r.bot = i >= humans; r.star = not r.bot
		r.name = "You" if i == 0 and humans > 0 else NAMES[i % NAMES.size()] + ("" if i < NAMES.size() else str(rng.randi_range(2, 99)))
		var a := i * 2.39996; var q := sqrt(i / float(SEATS))
		# Nests all along the back of the beach, with yours in the middle of the row
		r.pos = Vector3((fposmod(i * .618034 + .5, 1.0) * 2.0 - 1.0) * Tune.NEST_HALF_WIDTH, 0, -(sin(a) * q * Tune.NEST_DEPTH - 1.0))
		r.pos.y = course.height(r.pos.x, r.pos.z) - 0.5
		r.prev = r.pos
		r.skill = clampf(rng.randfn(0.5, 0.22), 0.05, 0.98)
		r.lane = clampf(r.pos.x * Tune.HALF_WIDTH / Tune.NEST_HALF_WIDTH + rng.randf_range(-1, 1) * Tune.BOT_WANDER, 5.0 - Tune.HALF_WIDTH, Tune.HALF_WIDTH - 5.0)
		runners.append(r)

func _spawn() -> void:
	for i in Tune.N_BOULDER: var b := Boulder.new(); b.t = i * 1.3; boulders.append(b)
	hunter.pos = beach.stands[0]
	var hide := [[], [], [], []]          # rocks to lie beside: left, middle, right, and up the climb
	for k in course.rocks:
		var p := -k.pos.z
		if not k.cover: continue
		if p > 22.0 and p < Course.LAVA + 18.0: hide[Course.side(k.pos.x, p) + 1].append(k)
		elif p > Course.ROCK + 40.0 and p < Course.SUMMIT: hide[3].append(k)
	var many := [Tune.N_SNAKE_LEFT, Tune.N_SNAKE_MID, Tune.N_SNAKE_RIGHT, Tune.N_SNAKE_CLIMB]
	for z in 4:
		hide[z].sort_custom(func(a, b): return a.pos.z > b.pos.z)
		for i in mini(many[z], hide[z].size()):
			var s := _pred(K.SNAKE); var k: Ground.Rock = hide[z][int((i + rng.randf()) * hide[z].size() / many[z]) % hide[z].size()]
			# On the near side of its rock or to either flank, looking out over the open ground
			var a := rng.randf_range(-.35, PI + .35); s.pos = Vector3(k.pos.x + cos(a) * (k.r + .3), 0, k.pos.z + sin(a) * (k.r + .3)); s.pos = course.fence(s.pos)
			s.pos.y = course.height(s.pos.x, s.pos.z); s.home = s.pos; s.face = dir_yaw(cos(a), sin(a)); s.yaw = s.face; s.phase = rng.randf() * TAU
	for i in Tune.N_HAWK:
		var h := _pred(K.HAWK)
		h.phase = rng.randf() * TAU; h.face = 1.0 if i % 2 else -1.0
		h.t = 1.0 + i * 0.3; _ring(h, 24.0 + i * 9.0)
		h.pos = _on_ring(h)
	for i in Tune.LOBBY_BIRDS:           # everyone who drew a hawk, flying in to meet them
		var h := _pred(K.HAWK); var b := HawkBody.new(); var x := (i - (Tune.LOBBY_BIRDS - 1) * .5) * Tune.BIRDS_START_APART
		h.body = b; b.name = BIRD_NAMES[i % BIRD_NAMES.size()]; h.driver = HawkBot.new(2 if i % 6 == 2 else 1, rng.randi()); h.yaw = PI; h.pyaw = PI
		h.pos = Vector3(x, 0, -Tune.BIRDS_START_AT + absf(x) * .35); h.pos.y = HawkBody.floor_at(self, h.pos.x, h.pos.z) + Tune.BIRD_STARTS_AT + (i % 3) * 1.6; birds.append(h)
	for i in Tune.GUNS + 1: var m := Gunner.new(); m.id = i; m.bow = i == Tune.GUNS; m.t = Tune.GUN_FROM + i * 2.3; m.pos = beach.stands[i + 1]; guns.append(m)
	for i in Tune.N_SHARK:
		var s := _pred(K.SHARK)
		var p := lerpf(Course.SHORE + 18.0, Course.ROCK - 14.0, (i + .5) / Tune.N_SHARK)
		s.home = Vector3(rng.randf_range(-.68, .68) * Course.half(p), -2.4, -p); s.pos = s.home; s.phase = rng.randf() * TAU
	for d in beach.dens:
		var e := _pred(K.EEL)
		e.pos = d; e.home = d; e.yaw = rng.randf() * TAU
	for i in Tune.N_SEALION:
		var s := _pred(K.SEALION)
		var p := lerpf(Course.SHORE + 26.0, Course.ROCK - 18.0, (i + .5) / Tune.N_SEALION)
		s.home = Vector3(rng.randf_range(-.64, .64) * Course.half(p), -1.6, -p); s.pos = s.home; s.phase = rng.randf() * TAU
	for q in preds: q.prev = q.pos

func _hazards() -> void:
	_climbers = 0
	for r in runners: if r.st == S.RUN and -r.pos.z > Course.ROCK - 4.0: _climbers += 1
	keen = clampf(_pressure() * Tune.KEEN_EASES, Tune.KEEN_LEAST, 1.0); _hunter(); _boulders(); _vents()
	for m in guns: m.step(self, beach.stands, [hunter.stand] + guns.filter(func(o): return o != m).map(func(o): return o.stand))
	for r in runners: if r.star: _director(r)

## The middle one of the birds is yours to fly.
func fly_hawk(driver: Driver = null) -> Pred:
	var q := birds[Tune.LOBBY_BIRDS / 2]; q.driver = driver; q.body.name = "You"; return q

func film() -> Variant: return guns.map(func(m): return [m.bow, m.st, m.t, m.pos, m.yaw, m.aim])
func show_film(a: Variant) -> void:
	while guns.size() < a.size(): guns.append(Gunner.new())
	for i in a.size(): var m := guns[i]; m.id = i; m.bow = a[i][0]; m.st = a[i][1]; m.t = a[i][2]; m.pos = a[i][3]; m.yaw = a[i][4]; m.aim = a[i][5]

func _arrive(r: Runner) -> void:
	if -r.pos.z > Course.FINISH and r.st == S.RUN: finish(r)

func _hawk_strays(q: Pred) -> bool: return -q.home.z < _pack - 38.0

## A ring to patrol: a fixed circle, mostly over open sand, ahead of the pack.
func _ring(q: Pred, p: float) -> void:
	p = clampf(p, 24.0, Course.SUMMIT - 10.0)
	if p > Course.LAVA - 12.0 and p < Course.ROCK + 18.0: p = Course.LAVA - 14.0 - rng.randf() * 60.0 if _pack < Course.LAVA - 40.0 else Course.ROCK + rng.randf_range(20.0, 80.0)
	var u := rng.randf(); var k := Tune.SIDE_FROM; var H := Course.half(p) - 10.0
	var x := rng.randf_range(-1.0, -k) if u < Tune.HAWK_LEFT_SHARE else rng.randf_range(-k, k) if u < Tune.HAWK_LEFT_SHARE + Tune.HAWK_MID_SHARE else rng.randf_range(k, 1.0)
	q.home = Vector3(x * H, course.height(x * H, -p), -p)

## How many are usually left when the pack has got this far. Matches that run
## ahead of or behind it get fewer or more hawks, so 5 to 10 make it.
const PACE := [[0, 100], [95, 92], [215, 69], [330, 54], [415, 42], [500, 30], [585, 19], [660, 10], [716, 6]]
func _pressure() -> float:
	var p := _pack; var e := 6.0
	for i in PACE.size() - 1:
		if p < PACE[i + 1][0]: e = remap(maxf(p, 0), PACE[i][0], PACE[i + 1][0], PACE[i][1], PACE[i + 1][1]); break
	return clampf(1.0 + (alive - e) / e * 3.5, .15, 3.0)

func _hunter() -> void:
	var h := hunter; h.t -= DT
	match h.st:
		0:
			var lead := _pack; var b := 1e9
			for i in beach.stands.size():
				var d := absf(-beach.stands[i].z - 26.0 - lead)
				if d < b: b = d; h.stand = i
			h.pos = beach.stands[h.stand]
			if herd and herd.doomed(self): h.pal = true; h.st = 1; h.t = Tune.DRAW_SECONDS + .5; h.target = herd.focus; h.aim = herd.pal.pos; ev("draw", h.pos, -2); return
			if h.t > 0: return
			var best: Runner = null; var bs := -1.0
			for k in 14:
				var r := runners[rng.randi() % SEATS]
				if r.st != S.RUN or r.safe > 0 or r.hush > 0 or r.pos.distance_to(h.pos) > 150.0 or -r.pos.z < Tune.OPENING + 14.0 or r.hidden(): continue
				var s := rng.randf() + (0.0 if r.bot else .45) - (.5 if course.in_cover(r.pos) else 0.0)
				if s > bs: bs = s; best = r
			if best == null: h.t = .6; return
			h.target = best; h.st = 1; h.t = Tune.DRAW_SECONDS; h.aim = best.pos; ev("draw", h.pos, best.id)
		1:
			var r := h.target
			if h.pal: h.aim = herd.pal.pos + herd.pal.vel * maxf(Tune.ARROW_FLIGHT + h.t, 0); h.aim.y = course.height(h.aim.x, h.aim.z)
			elif h.t > Tune.ARROW_COMMITS and r.st == S.RUN:   # leads you, then commits
				var a := r.pos + Vector3(r.vel.x, 0, r.vel.z) * (Tune.ARROW_FLIGHT + Tune.ARROW_COMMITS) * .85
				h.aim = h.aim.lerp(a, .22); h.aim.y = course.height(h.aim.x, h.aim.z)
			h.yaw = dir_yaw(h.aim.x - h.pos.x, h.aim.z - h.pos.z)
			if h.t <= 0: h.st = 2; h.t = Tune.ARROW_FLIGHT; if h.pal: h.aim = herd.pal.pos + herd.pal.vel * Tune.ARROW_FLIGHT; h.aim.y = course.height(h.aim.x, h.aim.z)
			if h.st == 2: ev("loose", h.pos, r.id)
		2:
			if h.t <= 0:
				h.st = 0; h.t = Tune.ARROW_EVERY - Tune.DRAW_SECONDS - Tune.ARROW_FLIGHT
				var pal := h.pal; h.pal = false
				if pal:      # his, not yours: it lands on his far side
					var off := Vector3(h.aim.x - herd.focus.pos.x, 0, h.aim.z - herd.focus.pos.z); var gap := off.length()
					if gap < 3.4: h.aim += off / (gap + .01) * (3.4 - gap); h.aim.y = course.height(h.aim.x, h.aim.z)
					herd.lose(self, h.aim)
				blast(h.aim, Tune.ARROW_KILLS, Tune.ARROW_THROWS, .25, K.ARROW, 1.25)
				if pal:   # thrown high, and back toward you
					var to := (herd.focus.pos + herd.focus.vel * .7 - h.aim).limit_length(5.0); herd.pal.st = Herd.H.DOWN; herd.pal.vel = Vector3(to.x * .8 + 1.0, 9.5, to.z * .8)

## Boulders come off the summit while there is anyone on the climb. The path is
## worked out BOULDER_WARNS ahead of the rock, so pebbles, shadow and shaking
## always get to a spot first.
func _boulders() -> void:
	var lead := int(Tune.BOULDER_WARNS / DT)
	for b in boulders:
		b.prev = b.pos; b.t -= DT
		if not b.on:
			if b.t > 0 or _climbers == 0: continue
			b.on = true; b.going = true; b.live = false; b.path.clear(); b.told.clear(); b.r = rng.randf_range(.9, 1.6); b.gvel = Vector3(rng.randf_range(-2, 2), 0, 5); b.t = 16.0
			var x := rng.randf_range(-34, 34); var z := -(Course.SUMMIT - rng.randf_range(0, 40)); b.gpos = Vector3(x, course.height(x, z) + b.r, z)
			ev("crack", b.gpos)
		if b.going: _roll_ahead(b)
		if b.path.size() <= lead and b.going: continue
		if b.path.is_empty(): b.on = false; b.live = false; b.t = rng.randf_range(.4, 2.2); ev("splash", b.pos); continue
		var q: Vector4 = b.path.pop_front(); b.pos = Vector3(q.x, q.y, q.z)
		if not b.live: b.live = true; b.prev = b.pos
		b.roll += (b.pos.z - b.prev.z) / b.r
		if q.w > 0: ev("knock", b.pos, -1, int(b.r * 10))
		for r in runners:
			if not r.st in [S.RUN, S.SWIM, S.HELD] or r.pos.y > b.pos.y + b.r * .7 or r.pos.y < b.pos.y - b.r - 1.0: continue
			var d := Vector2(r.pos.x - b.pos.x, r.pos.z - b.pos.z)
			if d.length_squared() < (b.r + .25) * (b.r + .25): r.warn[K.BOULDER] = b.told.get(r.id, time); strike_dead(r, K.BOULDER)

func _roll_ahead(b: Boulder) -> void:
	var n := course.normal(b.gpos.x, b.gpos.z); var hit := 0.0
	b.gvel.x += n.x * 15.0 * DT; b.gvel.z += (n.z * 15.0 + 2.2) * DT; b.gvel.y -= 20.0 * DT
	b.gvel.z = clampf(b.gvel.z, 3.0, 12.5); b.gvel.x = clampf(b.gvel.x, -6, 6)
	for k: Ground.Rock in course.rocks_near(-b.gpos.z, b.gpos.x):
		var d := Vector2(b.gpos.x - k.pos.x, b.gpos.z - k.pos.z)
		if d.length() < k.r * .8 + b.r * .8:
			b.gpos.x += signf(d.x) * .35; b.gvel.x = signf(d.x) * 5.0; b.gvel.y = maxf(b.gvel.y, 4.0)
	b.gpos += b.gvel * DT
	var g := course.height(b.gpos.x, b.gpos.z) + b.r * .9
	if b.gpos.y < g:
		if b.gvel.y < -4.5: hit = 1.0
		b.gpos.y = g; b.gvel.y = absf(b.gvel.y) * .35
	b.path.append(Vector4(b.gpos.x, b.gpos.y, b.gpos.z, hit))
	if b.t <= 0 or -b.gpos.z < Course.ROCK + 1.0 or absf(b.gpos.x) > Course.half(-b.gpos.z) + 2: b.going = false
	for r in runners:
		if r.st != S.RUN and r.st != S.HELD: continue
		var d2 := Vector2(r.pos.x - b.gpos.x, r.pos.z - b.gpos.z).length_squared()
		if d2 < 324.0 and not b.told.has(r.id): b.told[r.id] = time
		if r.star and d2 < 12.0 and time - r.seen.get("rumble", -9.0) > 2.0: r.seen["rumble"] = time; ev("rumble", b.gpos, r.id)

func _vents() -> void:
	if _climbers == 0: return
	for i in beach.vents.size():
		var ph := vent_phase(i)
		if ph < DT: ev("vent", beach.vents[i])
		if ph > .35: continue
		for r in runners:
			if r.st == S.RUN and r.safe <= 0 and r.vel.y < 5.0 and Vector2(r.pos.x - beach.vents[i].x, r.pos.z - beach.vents[i].z).length_squared() < 3.2:
				r.vel = Vector3(rng.randf_range(-4, 4), 11.0, rng.randf_range(-2, 5)); r.stun = .5; r.pos.y += .1; ev("thrown", r.pos, r.id, 90)

func _think(r: Runner) -> void:
	var p := -r.pos.z; var rim := Course.half(p) - 5.0; var sharp := r.skill > Tune.BOT_RECKLESS
	if r.bury > 0: r.mark_t = time
	if p > r.mark + 1.0: r.mark = p; r.mark_t = time
	elif time - r.mark_t > 2.5:   # wedged: back off sideways and hop
		r.mark_t = time; r.back = rng.randf_range(.7, 1.6); r.back_x = 1.0 if rng.randf() < .5 else -1.0; r.lane = r.pos.x + r.back_x * 12.0; r.bleap = true; r.mark = p - 3.0
	if rng.randf() < .02: r.lane += rng.randf_range(-12, 12)
	r.lane = clampf(r.lane, -rim, rim)
	var way := beach.way(r.lane, p, r.skill > .5)
	var w := Vector2(clampf((way - r.pos.x) * (.06 if way == r.lane else .16), -.9, .9), 1.0)
	# The sharp ones dash and ease off; the reckless hold it down until they drop
	r.bsprint = r.stamina > .1 if not sharp else r.stamina > Tune.BOT_SPRINT_FROM or (r.bsprint and r.stamina > Tune.BOT_SPRINT_TO)
	r.bwalk = false
	if r.st == S.RUN and r.leap <= 0:      # a gap or a step ahead: worth a leap
		var h := course.height(r.pos.x, r.pos.z); var hn := course.height(r.pos.x + r.vel.x * .16, r.pos.z + r.vel.z * .16)
		if absf(hn - h) > .38 and p < Course.LAVA and rng.randf() < .3 + r.skill: r.bleap = true
	r.bdive = r.bdive and r.breath > .22 and rng.randf() < .8
	if r.st == S.RUN and course.trunk_hit(r.pos + Vector3(r.vel.x, 0, r.vel.z) * .22, .25) != Vector3.ZERO: r.bleap = true; if r.cool > .3: w.x += .9 if r.id % 2 else -.9
	if hunter.st > 0 and r.st == S.RUN:
		var a := Vector2(r.pos.x - hunter.aim.x, r.pos.z - hunter.aim.z); var al := a.length()
		if al < 6.0 and rng.randf() < .25 + r.skill * .7: w = Vector2(a.x, -a.y) / (al + .1); r.bsprint = true
	if _climbers and r.st == S.RUN and p > Course.ROCK:
		for b in boulders:
			for k in range(0, b.path.size(), 7):
				var dx := r.pos.x - b.path[k].x
				if absf(r.pos.z - b.path[k].z) < 3.0 and absf(dx) < b.r + 1.4:
					if rng.randf() < .3 + r.skill * .7: w = Vector2(signf(dx + .01) * 1.2, .1); r.bsprint = true
					break
	for k: Ground.Rock in course.rocks_near(p + 2.5, r.pos.x):
		var dp := -k.pos.z - p; var dx := k.pos.x - r.pos.x
		if k.low and r.skill > .5 and r.cool <= 0:
			if dp > 0 and dp < 2.4 and absf(dx) < 1.0: r.bleap = true
			continue
		if dp > -k.r and dp < k.r + 3.5 and absf(dx) < k.r + .7:
			w.x += (-1.0 if dx > 0 else 1.0) * (1.5 if absf(dx) < k.r else .7)
	for q in preds:
		if absf(q.pos.z - r.pos.z) > 13.0 and q.target != r: continue
		var d := Vector2(q.pos.x - r.pos.x, q.pos.z - r.pos.z)
		var l := d.length()
		if l > 13 and q.kind != K.HAWK: continue
		match q.kind:
			K.SNAKE:
				if q.target == r and q.st in [1, 2, 3, 6]:
					if q.st == 2 and l < 7.0: _bot_rolls(r)
					r.bsprint = r.stamina > .05; r.bdig = 0.0
					if q.st == 3 and q.t < .30 and rng.randf() < r.skill * .75: r.bleap = true
					w -= Vector2(d.x, -d.y) / (l + .1) * .8
				elif q.st in [2, 3, 7] and l < 5: w.x -= signf(d.x) * .4
				elif q.st == 0 and sharp and d.y < 1.0 and l < 14.0 and not r.hunted[K.HAWK]:      # one that has not seen us: keep wide and go quietly
					if absf(wrapf(dir_yaw(-d.x, -d.y) - q.face, -PI, PI)) < Tune.SNAKE_CONE + .5 and course.sight(q.pos + Vector3(0, .45, 0), r.pos + Vector3(0, .25, 0)):
						r.bsprint = false; w.x -= signf(d.x) * r.skill * clampf(1.6 - absf(d.x) / 9.0, 0, 1.2)
						if l < Tune.SNAKE_SIGHT * Tune.NOISE_RUN + 1.5 and l > 3.0: r.bwalk = true
			K.HAWK:
				if q.target != r: continue
				if q.st == 5 or q.st == 2 and q.t > .6: _bot_rolls(r)
				if q.st in [1, 5] and r.bdig <= 0 and r.st == S.RUN and r.hunted[K.SNAKE] == 0 and course.sandy(r.pos.x, r.pos.z) and rng.randf() < r.skill * Tune.BOT_DIGS: r.bdig = rng.randf_range(Tune.BOT_DIG_MIN, Tune.BOT_DIG_MAX)
				elif q.st == 2 and rng.randf() < r.skill * .30:
					w.x += (1 if rng.randf() < .5 else -1) * 1.4
					if q.t < .4 and rng.randf() < r.skill: r.bleap = true
			K.SHARK, K.SEALION:
				if q.st == (2 if q.kind == K.SHARK else 1) and q.target == r:
					r.bsprint = true
					w.x -= signf(d.x) * .9
					if l < 4.5 and rng.randf() < r.skill * .5: r.bleap = true
					if q.kind == K.SEALION and rng.randf() < r.skill: r.bdive = true
			K.EEL:
				if l < 5: w.x -= signf(d.x) * .5 * r.skill
	if r.st == S.SWIM:
		var sd := Course.surge_d(r.pos.x, p, time)
		if sd > -9 and sd < 2.5 and r.breath > .25 and rng.randf() < .3 + r.skill * .7: r.bdive = true
	if sharp and r.bdig <= -4.0 and r.stamina < .6 and r.hunted[K.SNAKE] == 0 and p > 20.0 and r.st == S.RUN and course.sandy(r.pos.x, r.pos.z) and rng.randf() < r.skill * .10: r.bdig = rng.randf_range(1.2, 2.2)      # catch a breath out of sight
	r.back -= DT * 6.0
	r.want = w.normalized() if r.back <= 0 else Vector2(r.back_x, -.5).normalized()
	if absf(r.pos.x) > rim + 2.0 and r.want.x * r.pos.x > 0: r.want.x *= -.5
	if r.fear > 0 and r.st == S.RUN and r.hunted[K.SNAKE] == 0: _hides(r)

## Fear needs quiet. For each real player: after a stretch of trouble, a lull
## in which nothing attacks, then the nearest snake starts to shadow them.
func _director(r: Runner) -> void:
	if r.st != S.RUN: r.hush = 0.0; r.calm = 0.0; return
	var p := -r.pos.z
	if r.hush > 0:
		r.hush -= DT
		if r.hush <= 0: _stalk(r)
		return
	r.calm += DT
	if r.calm > 11.0 and threats(r).is_empty() and hunter.st == 0 and (p > 40.0 and p < Course.LAVA - 45.0 or p > Course.ROCK + 12.0 and p < Course.SUMMIT - 60.0):
		r.calm = 0.0; r.hush = rng.randf_range(4.2, 6.0); hunter.t = maxf(hunter.t, r.hush + 2.0); ev("hush", r.pos, r.id)

