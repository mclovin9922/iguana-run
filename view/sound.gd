class_name Sound extends Node
## Effects, voices that travel with whoever is shouting, and the score.
var pool: Array[AudioStreamPlayer3D] = []
var voices: Array[AudioStreamPlayer3D] = []
var riding: Array = []        # what each voice is attached to: a runner or a predator
var pitch0: PackedFloat32Array = []
var beds := {}
var streams := {}
var lines := {}               # kind -> [streams]
var last := {}
var music := {}
var tune := ""
var k := 0
var on := true
var lp := AudioEffectLowPassFilter.new()
var cut := 20000.0
var level := 0.0
var gone := 0.0               # seconds the score stays silent
var deaf := 0.0               # ears ringing after a close blast

const FX := ["screech", "hiss", "thud", "splash", "crunch", "bark", "pop", "scratch", "whoosh", "win", "lose", "snap", "boom", "draw", "loose", "vent", "crack", "menace", "whistle"]
# Real people, recorded screaming (see README)
const LINES := {taken = 6, caught = 7, grief = 4, panic = 4, hurt = 4}

func _ready() -> void:
	var web := OS.has_feature("web")
	AudioServer.add_bus(); var b := AudioServer.bus_count - 1; AudioServer.set_bus_name(b, "Music"); AudioServer.add_bus_effect(b, lp); lp.cutoff_hz = 20000
	for n in FX: streams[n] = load("res://assets/audio/%s.ogg" % n)
	for i in 18: pool.append(_p3(9.0, 60.0, web))
	for i in 5: voices.append(_p3(7.0, 90.0, web)); riding.append(null); pitch0.append(1.0)
	for n in LINES:
		lines[n] = []
		for i in LINES[n]:
			var f := "res://assets/audio/vo/%s%d.ogg" % [n, i]
			if ResourceLoader.exists(f): lines[n].append(load(f))
	for n in ["surf", "wind", "under", "scurry", "pulse", "slide"]: beds[n] = _p2("res://assets/audio/%s.ogg" % n, "Master")
	beds["breath"] = _p2("res://assets/audio/vo/breath0.ogg", "Master")
	for n in ["menu", "chase"]: music[n] = _p2("res://assets/audio/music_%s.ogg" % n, "Music")

func _p3(unit: float, far: float, web: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.unit_size = unit; p.max_distance = far; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE if web else AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p); return p

func _p2(path: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load(path); s.loop = true
	p.stream = s; p.volume_db = -60; p.bus = bus; add_child(p); return p

func start() -> void:
	for n in beds: if not beds[n].playing: beds[n].play()

func bed(n: String, v: float) -> void: beds[n].volume_db = linear_to_db(maxf(v if on else 0.0, .0005))

func pitch(n: String, v: float) -> void: beds[n].pitch_scale = v

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if not on: return
	var p := pool[k]; k = (k + 1) % pool.size()
	p.stream = streams[n]; p.position = pos; p.volume_db = db; p.pitch_scale = pitch * randf_range(.92, 1.08); p.play()

## A lizard says something. `who` has a pos that the voice follows, so someone
## carried off by a hawk really does fade into the distance.
func say(kind: String, who: Object, id: int, db := 0.0) -> void:
	if not on or not lines.get(kind): return
	var i := -1
	for j in voices.size(): if not voices[j].playing: i = j; break
	if i < 0:
		if not kind in ["taken", "grief"]: return
		i = 0
	var n: int = randi() % int(lines[kind].size())
	if n == last.get(kind, -1): n = (n + 1) % lines[kind].size()
	last[kind] = n
	var p := voices[i]; riding[i] = who; pitch0[i] = .95 + fmod(id * .137, .13)
	p.stream = lines[kind][n]; p.position = who.pos; p.volume_db = db + 3.0; p.pitch_scale = pitch0[i]; p.play()

func follow(_dt: float, cam: Camera3D) -> void:
	for i in voices.size():
		if not voices[i].playing or riding[i] == null: continue
		voices[i].position = riding[i].pos
		voices[i].pitch_scale = pitch0[i] * (1.0 - .12 * clampf(cam.global_position.distance_to(riding[i].pos) / 40.0, 0, 1))

## The score comes in with the first breath of air.
func score(n: String) -> void:
	if n == tune and n != "chase": return
	tune = n
	for m in music: if m != n: music[m].stop()
	if n: level = 1.0 if n == "chase" else 0.0; music[n].play()

func mood(v: float, under: float, dread: float) -> void:
	if not tune: return
	# Silence is part of the score: it drops out for a lull and slams back in
	gone = maxf(0, gone - get_process_delta_time())
	level = lerpf(level, 0.0 if gone > 0 else v * (.42 + dread * .58) * (1.0 - under * .25), .05 if gone > 0 else .10 if dread > .5 else .02)
	music[tune].volume_db = linear_to_db(maxf(level * .62 if on else 0.0, .0005))
	# Muffled under water or sand
	var c := 20000.0
	if under > .4: c = 700.0
	deaf = maxf(0, deaf - .016)
	if deaf > 0: c = 350.0
	cut = lerpf(cut, c, .16); lp.cutoff_hz = cut
