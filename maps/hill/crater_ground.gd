class_name CraterGround extends Ground
## A crater floating in the sky. Three hills round a lake of lava, each with four
## ramps up, and a spine of rock across the lake between them: the quick way, one
## lizard wide, with nothing either side of it.
const LAKE := 8.6
const EDGE := 28.0                      # past this there is only sky
const HILLS := 15.6                     # from the middle to each hill
const TOP := 3.7                        # how far the flat top reaches
const HIGH := 2.35
const RAMPS := [.80, 1.92, -.80, -1.92]     # turned from straight outward
const RAMP_LONG := 5.6
const SPINE := .85                      # half its width
const LAVA := -1.0

var hills: Array[Vector3] = []
var starts: Array[Vector3] = []

func _init() -> void:
	bare = true; to_sun = Vector3(-.62, .50, -.60).normalized()
	for i in 3: var a := i * TAU / 3 + PI / 2; hills.append(Vector3(cos(a) * HILLS, 0, -sin(a) * HILLS))
	grid(-34, -34, 68, 68, .5, _shape)
	for i in 3: hills[i].y = height(hills[i].x, hills[i].z)
	var R := RandomNumberGenerator.new(); R.seed = 12
	for h in hills:                       # boulders round each top, between the ways up
		var o := atan2(-h.z, h.x)
		for k in 22:
			var a := k * TAU / 22; if absf(wrapf(a - PI, -PI, PI)) < .36 or RAMPS.any(func(r): return absf(wrapf(a - r, -PI, PI)) < .37): continue
			var d := TOP + .95 + R.randf() * .2; var x := h.x + cos(o + a) * d; var p := -h.z + sin(o + a) * d; add_rock(x, p, R.randf_range(.72, .92), HIGH - height(x, -p) + R.randf_range(.75, 1.35), R.randi() % 5, R.randf() * TAU)
	for i in 3:                           # and a few to duck behind out in the open
		var a := i * TAU / 3 + PI / 2 + PI / 3
		for q in [[12.6, 0.0, 1.5], [24.4, .16, 1.25], [24.4, -.16, 1.25]]: add_rock(cos(a + q[1]) * q[0], sin(a + q[1]) * q[0], q[2], q[2] * 1.15, R.randi() % 5, R.randf() * TAU)
	for i in 12: var a := i * TAU / 12 + PI / 2 + TAU / 24; var x := cos(a) * 24.2; var p := sin(a) * 24.2; starts.append(Vector3(x, height(x, -p), -p))

func _shape(x: float, p: float) -> float:
	var d := Vector2(x, p).length(); var h := .22 * sin(x * .37 + 1.0) * cos(p * .31) + .10 * sin(x * .9) * sin(p * .8)
	h += 1.3 * smoothstep(EDGE - 3.4, EDGE - .4, d)                       # the lip
	h = lerpf(-2.4, h, smoothstep(LAKE - .8, LAKE + .5, d + .35 * sin(atan2(p, x) * 5.0)))
	for q in hills:
		var v := Vector2(x - q.x, p + q.z); var l := v.length(); if l > HILLS + 1.0: continue
		var a := wrapf(v.angle() - atan2(-q.z, q.x), -PI, PI); var up := 1.0 - smoothstep(TOP, TOP + 1.3, l)
		for r in RAMPS:
			var w := v.rotated(-atan2(-q.z, q.x) - r); if w.x <= 0: continue
			up = maxf(up, (1.0 - clampf((w.x - TOP + .3) / RAMP_LONG, 0, 1)) * (1.0 - smoothstep(1.05, 2.0, absf(w.y))))
		h = lerpf(h, HIGH, up)
		if absf(a) > PI * .5:                                             # its arm of the spine
			var w := v.rotated(-atan2(-q.z, q.x)); var s := 1.0 - smoothstep(SPINE, SPINE + .55, absf(w.y) + .10 * sin(w.x * 1.7)); if w.x > -HILLS - .6: h = maxf(h, lerpf(h, lerpf(HIGH, 1.35, smoothstep(0.0, HILLS, -w.x)), s))
	if d < 1.9: h = maxf(h, 1.35)
	return lerpf(h, -26.0, smoothstep(EDGE, EDGE + 1.6, d + .5 * sin(atan2(p, x) * 7.0) + .3 * sin(atan2(p, x) * 17.0)))

func deadly(x: float, z: float) -> bool:
	var h := height(x, z); return h < -4.0 or h < LAVA + .1 and x * x + z * z < 150.0
func sandy(x: float, z: float) -> bool: return kind(x, -z) == 1
## 0 burnt rock, 1 ash, 2 bare crust by the lava, 3 the tops
func kind(x: float, p: float) -> int:
	for q in hills: if Vector2(x - q.x, p + q.z).length() < TOP + .2: return 3
	var d := Vector2(x, p).length(); if d < LAKE + 1.2: return 2
	return 1 if d > 20.0 and d < EDGE - 2.0 and height(x, -p) < .8 else 0
func lumps(x: float, z: float) -> float: return [.7, 1.0, .5, .35][kind(x, -z)]
func reach(_p: float) -> float: return 30.0
func ends() -> Vector2: return Vector2(-30, 30)
