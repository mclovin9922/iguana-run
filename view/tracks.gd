class_name Tracks extends SubViewport
## Sand that remembers. A height map of the ground round the camera, drawn on by
## every foot, belly, coil and blast, and read by patch.gdshader. It wraps, so
## moving along only wipes the strip that comes into reach.
const PX := 1024
const SPAN := 20.48          # metres across
const DEEP := .10            # black to grey, metres
var soft: Callable           # does the ground here take a print?
var pen := Pen.new()
var at := Vector2(1e6, 0)
var art := {}

class Pen extends Node2D:
	var jobs: Array = []     # [texture, centre px, size px, angle, alpha] or [Rect2]
	func _draw() -> void:
		for j in jobs:
			if j.size() == 1: draw_rect(j[0], Color(.5, .5, .5)); continue
			var r: float = maxf(j[2].x, j[2].y) * .75; var c: Vector2 = j[1].posmod(PX)
			for ox in [0, -PX, PX]:
				if ox and (c.x + ox < -r or c.x + ox > PX + r): continue
				for oy in [0, -PX, PX]:
					if oy and (c.y + oy < -r or c.y + oy > PX + r): continue
					draw_set_transform(c + Vector2(ox, oy), j[3]); draw_texture_rect(j[0], Rect2(-j[2] * .5, j[2]), false, Color(1, 1, 1, j[4]))
			draw_set_transform(Vector2.ZERO)
		jobs.clear()

func _init() -> void:
	size = Vector2i(PX, PX); disable_3d = true; render_target_clear_mode = CLEAR_MODE_NEVER; render_target_update_mode = UPDATE_DISABLED; add_child(pen)
	# Heights in metres over a square -1..1, y toward the heel. Sand pushed out of a dent stands up round it.
	art.body = _art(func(x, y): var d := sqrt(x * x + y * y); return [-.055 * maxf(0, 1.0 - d * d * 2.4) + .024 * exp(-pow((d - .80) / .11, 2)), smoothstep(1.0, .82, d)])
	art.groove = _art(func(x, y): return [-.034 * maxf(0, 1.0 - x * x * 3.4) + .016 * exp(-pow((absf(x) - .74) / .13, 2)), smoothstep(1.0, .86, absf(x)) * smoothstep(1.0, .55, absf(y))])
	art.bowl = _art(func(x, y): var d := sqrt(x * x + y * y); var a := atan2(y, x); return [-.095 * maxf(0, 1.0 - d * d * 2.0) + .035 * exp(-pow((d - .78 - .05 * sin(a * 7.0)) / .10, 2)), smoothstep(1.0, .86, d)])
	art.mound = _art(func(x, y): var d := sqrt(x * x + y * y * .8); return [.078 * exp(-d * d * 3.6) - .022 * exp(-pow((d - .86) / .10, 2)), smoothstep(1.0, .8, d)])
	art.paw = _art(func(x, y):
		var h := -.042 * exp(-(x * x * 9.0 + pow(y - .30, 2) * 7.0)); var m := maxf(absf(x) * .9, absf(y))
		for i in 5:
			var a := (i - 2) * .42; var p := Vector2(x, y - .25).rotated(-a); var l := clampf(-p.y / .95, 0, 1); h = minf(h, -.036 * exp(-pow(p.x / .10, 2)) * smoothstep(0, .1, l) * smoothstep(1.0, .8, l))
		return [h + .012 * exp(-pow((Vector2(x, y - .2).length() - .62) / .16, 2)), smoothstep(1.0, .75, m)])

static func _art(f: Callable) -> ImageTexture:
	var n := 64; var im := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for j in n: for i in n: var q: Array = f.call((i + .5) / n * 2 - 1, (j + .5) / n * 2 - 1); var v: float = clampf(.5 + q[0] / DEEP * .5, 0, 1); im.set_pixel(i, j, Color(v, v, v, q[1]))
	return ImageTexture.create_from_image(im)

## Press a shape into the sand: wide and long in metres, heading as the animals' yaw.
func stamp(what: String, p: Vector3, w: float, l: float, yaw: float, alpha := 1.0) -> void:
	if maxf(absf(p.x - at.x), absf(p.z - at.y)) > SPAN * .5 - .5 or not soft.call(p) or pen.jobs.size() > 2000: return
	pen.jobs.append([art[what], Vector2(p.x, p.z) / SPAN * PX, Vector2(w, l) / SPAN * PX, -yaw, alpha])

func drag(a: Vector3, b: Vector3, w: float, alpha := 1.0) -> void:
	var d := b - a; var l := Vector2(d.x, d.z).length()
	if l > .01: stamp("groove", (a + b) * .5, w, l * 2.0, atan2(-d.x, -d.z), alpha)

func wipe() -> void: at = Vector2(1e6, 0)

func follow(c: Vector3) -> void:
	var to := Vector2(snappedf(c.x, .5), snappedf(c.z, .5)); var d := to - at; var fresh: Array = []
	if maxf(absf(d.x), absf(d.y)) > SPAN * .5: pen.jobs.clear(); fresh.append([Rect2(0, 0, PX, PX)])
	else:
		if d.x: _strip(fresh, at.x + SPAN * .5 if d.x > 0 else to.x - SPAN * .5, absf(d.x), true)
		if d.y: _strip(fresh, at.y + SPAN * .5 if d.y > 0 else to.y - SPAN * .5, absf(d.y), false)
	at = to
	if fresh: pen.jobs = pen.jobs + fresh          # after anything older that was still waiting to be drawn
	if pen.jobs: pen.queue_redraw(); render_target_update_mode = UPDATE_ONCE

func _strip(o: Array, from: float, w: float, vert: bool) -> void:
	var k := PX / SPAN; var a := floorf(fposmod(from * k, PX)); var b := ceilf(w * k) + 1.0
	for q in [a, a - PX]:
		if q + b > 0: o.append([Rect2(q, 0, b, PX) if vert else Rect2(0, q, PX, b)])
