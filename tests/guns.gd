## Is a shot at a bird fair? The same shots at one that holds its course, one that
## swerves on the sound, one that swerves late, and one that drops.
## gd --headless --path . -s tests/guns.gd
extends SceneTree
func _initialize() -> void:
	var course := Course.new(11)
	for bow in [false, true]:
		for how in ["straight", "turns at once", "turns half a second before", "dives"]:
			var hit := 0; var n := 0
			for s in 12:
				var sim := BeachSim.new(s + 1, 0, course); var q := sim.fly_hawk(); sim.time = 30.0; q.pos = Vector3(-30 + s * 5, 17, -180); q.yaw = s * .5; q.body.stamina = 1.0
				for m in sim.guns: m.t = 0.0 if m.bow == bow else 999.0; if m.t == 0.0 and not bow and m.id > 0: m.t = 999.0
				for o in sim.birds: if o != q: o.st = 10
				var me: Gunner = null
				for k in 30 * 5:
					for m in sim.guns: if m.st == 1: me = m
					q.input.sprint = q.pos.y < 14.0 and how != "dives"; q.input.move = Vector2.ZERO; q.input.dive = false
					if me and me.st == 1:
						if how == "turns at once" and me.t < (Tune.GUN_ARROW_AIMS if bow else Tune.GUN_AIMS) - .3 or how == "turns half a second before" and me.t < .5: q.input.move.x = 1.0
						if how == "dives" and me.t < .35: q.input.dive = true
					elif me and me.st == 2: q.input.move.x = float(how.begins_with("turns")); q.input.dive = how == "dives"
					elif me: break
					sim.step()
				if me: n += 1; hit += int(q.body.hp < .9)
			print("%s  %s: hit %d of %d" % ["bow " if bow else "shot", how, hit, n])
	quit()
