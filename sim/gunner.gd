class_name Gunner extends RefCounted
## A man on the cliffs who is after the birds. He hears or sees nothing of who is
## flying one. st: 0 watching, 1 aiming (the glint, and the clack of the pump or
## the creak of the bow), 2 it is in the air. A bird that holds its course gets hit;
## one that turns or drops once he has committed does not.
var id := 0
var bow := false               # one of them has a bow: narrower, and it kills
var st := 0
var t := 4.0
var pos := Vector3.ZERO
var yaw := 0.0
var aim := Vector3.ZERO
var stand := -1
var bird: MatchSim.Pred = null

const UP := Vector3(0, 10.5, 0)      # shoulder height, for a man that big
func flight() -> float: return Tune.GUN_ARROW_FLIGHT if bow else Tune.GUN_SHOT_FLIGHT

func step(sim: MatchSim, stands: Array[Vector3], taken: Array) -> void:
	t -= MatchSim.DT
	match st:
		0:
			if t > 0: return
			var birds := sim.birds.filter(func(q): return _fair(sim, q))
			if birds.is_empty(): t = .5; return
			var o: MatchSim.Pred = birds[sim.rng.randi() % birds.size()]; var best := Tune.GUN_RANGE; var w := -1
			for i in stands.size():
				var d := stands[i].distance_to(o.pos)
				if not i in taken and d < best: best = d; w = i
			if w < 0: t = .5; return
			stand = w; pos = stands[w]; bird = o; st = 1; t = Tune.GUN_ARROW_AIMS if bow else Tune.GUN_AIMS; aim = o.pos
			(o.body as HawkBody).shot_at = sim.time; sim.ev("gun_aim", pos, -1, o.id)
		1:
			if not _up(bird): st = 0; t = 1.0; bird = null; return
			var fix := Tune.GUN_COMMITS
			if t > fix: aim = aim.lerp(bird.pos + bird.vel * (fix + flight()), .30)
			yaw = MatchSim.dir_yaw(aim.x - pos.x, aim.z - pos.z)
			if t <= 0: st = 2; t = flight(); sim.ev("gun_bow" if bow else "gun_shot", pos, -1, id)
		2:
			if t > 0: return
			sim.ev("gun_lands", aim, -1, id); var from := pos + UP; var past := aim + (aim - from).normalized() * Tune.GUN_CARRIES_ON
			for q in sim.birds:
				if not _up(q): continue
				var d := Geometry3D.get_closest_point_to_segment(q.pos, from, past).distance_to(q.pos)
				if d < (Tune.GUN_ARROW_WIDTH if bow else Tune.GUN_SHOT_WIDTH): (q.body as HawkBody).hurt(sim, q, 9.0 if bow else Tune.GUN_SHOT_HURTS, MatchSim.K.ARROW)
			st = 0; bird = null; t = (Tune.GUN_ARROW_EVERY if bow else Tune.GUN_EVERY) * sim.rng.randf_range(.8, 1.2)

## In the air, where he could hit it.
static func _up(q: MatchSim.Pred) -> bool: return q != null and q.st in [0, 2, 4]
func _fair(sim: MatchSim, q: MatchSim.Pred) -> bool:
	var b: HawkBody = q.body
	return _up(q) and sim.time > Tune.GUN_FROM and sim.time - b.shot_at > Tune.GUN_SAME_BIRD and q.pos.y - HawkBody.floor_at(sim, q.pos.x, q.pos.z) > 2.0
