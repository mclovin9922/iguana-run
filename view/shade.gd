class_name Shade extends SubViewport
## Paints the shadow of everything that never moves, once, for the ground and the
## props to look up: how dark in red, how high the thing casting it is in green.
const PX := 1024
const TALL := 24.0
var from := Vector2.ZERO
var span := 100.0
var jobs: Array = []          # [height, outline in x and z]
var pen := Node2D.new()

func _init(x0: float, z0: float, wide: float) -> void:
	from = Vector2(x0, z0); span = wide; size = Vector2i(PX, PX); disable_3d = true; render_target_clear_mode = CLEAR_MODE_ONCE; render_target_update_mode = UPDATE_ONCE; add_child(pen); pen.draw.connect(_paint)
	var b := ColorRect.new(); b.color = Color.BLACK; b.size = size; add_child(b); move_child(b, 0)
func box() -> Vector4: return Vector4(from.x, from.y, 1.0 / span, 1.0 / span)

## Everything in the map that is solid or overhead.
func gather(c: Ground) -> void:
	var s := Vector2(-c.to_sun.x, -c.to_sun.z) / maxf(c.to_sun.y, .2)
	for r in c.rocks: _add(_disc(r.pos, r.r, 10), r.pos.y, r.h, s)
	for b in c.blocks: if b.on: _add(_slab(b.pos, b.half, b.yaw), b.pos.y, b.h, s)
	for q in c.roofs: var o := _disc(q.pos, q.round, 20) if q.round else _slab(q.pos, Vector2(q.long, q.deep), q.yaw); jobs.append([q.pos.y, _move(o, s * q.pos.y)])
	jobs.sort_custom(func(a, b): return a[0] < b[0]); pen.queue_redraw(); render_target_update_mode = UPDATE_ONCE

func _add(o: PackedVector2Array, y: float, h: float, s: Vector2) -> void: jobs.append([y + h, Geometry2D.convex_hull(_move(o, s * y) + _move(o, s * (y + h)))])
static func _move(o: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var a := PackedVector2Array(); for p in o: a.append(p + by)
	return a
static func _disc(p: Vector3, r: float, n: int) -> PackedVector2Array:
	var a := PackedVector2Array(); for i in n: a.append(Vector2(p.x, p.z) + Vector2.from_angle(i * TAU / n) * r)
	return a
static func _slab(p: Vector3, h: Vector2, yaw: float) -> PackedVector2Array:
	var a := PackedVector2Array()
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: var d: Vector2 = (h * k).rotated(yaw); a.append(Vector2(p.x + d.x, p.z - d.y))
	return a
func _paint() -> void:
	pen.draw_set_transform(-from * PX / span, 0.0, Vector2.ONE * PX / span)
	for j in jobs: pen.draw_colored_polygon(j[1], Color(1, clampf(j[0] / TALL, 0, 1), 0))
