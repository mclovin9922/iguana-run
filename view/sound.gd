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
var low := AudioEffectLowPassFilter.new()        # surf, wind and birds, under water
var wet := AudioEffectLowPassFilter.new()        # everything with a place in the world, under water
var back := AudioEffectLowPassFilter.new()       # dulled, because it is behind you
var amb := 0
var hunters: Array[AudioStreamPlayer3D] = []     # one voice for each of the nearest hunters
var hunted: Array[int] = []                      # which hunter has it
var drums: AudioStreamPlayer
var lock := 0.0               # 0..1, something is locked on to you
var ear: Camera3D
var cut := 20000.0
var level := 0.0
var gone := 0.0               # seconds the score stays silent
var deaf := 0.0               # ears ringing after a close blast

const FX := ["screech", "slide", "hiss", "thud", "splash", "crunch", "bark", "pop", "scratch", "whoosh", "win", "lose", "snap", "boom", "pump", "shot", "draw", "loose", "vent", "crack", "menace", "whistle",
	"kill_hawk", "kill_snake", "kill_shark", "kill_sealion", "kill_eel", "kill_boulder", "kill_arrow",
	"yowl", "butt", "butt_big", "prize", "toll", "turn", "beam", "gasp_all", "panic_all", "cheer_all", "fanfare",
	"rumble", "bubbles", "clash", "sneeze", "steal", "sizzle", "erupt"]
const HUNTS := ["snake", "hawk", "shark", "eel", "sealion", "", "", "boulder", "", "", "cat", "", "cart"]      # by MatchSim.K
# Real people, recorded screaming (see README)
const LINES := {taken = 9, caught = 10, grief = 7, panic = 4, hurt = 9, warn = 6, go = 4, shock = 13, doom = 3, effort = 7, yes = 9, gasp = 3, smirk = 4, curse = 3}

func _ready() -> void:
	var web := OS.has_feature("web")
	for b in ["Music", "Ambience", "World", "Behind"]:
		AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, b)
		var f := lp if b == "Music" else low if b == "Ambience" else wet if b == "World" else back; AudioServer.add_bus_effect(i, f); f.cutoff_hz = 20000
	AudioServer.set_bus_send(AudioServer.get_bus_index("Behind"), "World"); back.cutoff_hz = 3600; amb = AudioServer.get_bus_index("Ambience")
	for n in FX: streams[n] = load("res://assets/audio/%s.ogg" % n)
	for i in 18: pool.append(_p3(9.0, 60.0, web))
	for i in 5: voices.append(_p3(7.0, 90.0, web)); riding.append(null); pitch0.append(1.0)
	for n in LINES:
		lines[n] = []
		for i in LINES[n]:
			var f := "res://assets/audio/vo/%s%d.ogg" % [n, i]
			if ResourceLoader.exists(f): lines[n].append(load(f))
	for n in ["surf", "wind", "gulls", "scurry", "rain", "crowd", "riot"]: beds[n] = _p2("res://assets/audio/%s.ogg" % n, "Ambience")
	for n in ["under", "pulse"]: beds[n] = _p2("res://assets/audio/%s.ogg" % n, "Master")
	for i in Tune.HUNTER_VOICES: hunters.append(_p3(Tune.HUNTER_CARRIES, Tune.HUNTER_HEARD + 8.0, web)); hunters[i].max_db = 6.0; hunted.append(-1)
	for n in HUNTS:
		if n: var st: AudioStreamOggVorbis = load("res://assets/audio/hunt_%s.ogg" % n); st.loop = true; streams["hunt_" + n] = st
	for g in ["sand", "rock", "wet"]: for i in 3: streams["claw_%s%d" % [g, i]] = load("res://assets/audio/claw_%s%d.ogg" % [g, i])
	drums = _p2("res://assets/audio/drums_low.ogg", "Music")
	beds["breath"] = _p2("res://assets/audio/vo/breath0.ogg", "Master")
	for n in ["menu", "chase"]: music[n] = _p2("res://assets/audio/music_%s.ogg" % n, "Music")

func _p3(unit: float, far: float, web: bool) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.unit_size = unit; p.max_distance = far; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; p.panning_strength = Tune.STEREO; p.bus = "World"
	p.playback_type = AudioServer.PLAYBACK_TYPE_SAMPLE if web else AudioServer.PLAYBACK_TYPE_STREAM
	add_child(p); return p

func _p2(path: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load(path); s.loop = true
	p.stream = s; p.volume_db = -60; p.bus = bus; add_child(p); return p

func start() -> void:
	drums.play()
	for n in beds: if not beds[n].playing: beds[n].play()

func bed(n: String, v: float) -> void: beds[n].volume_db = linear_to_db(maxf(v if on else 0.0, .0005))

func pitch(n: String, v: float) -> void: beds[n].pitch_scale = v

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if not on: return
	var p := pool[k]; k = (k + 1) % pool.size()
	p.stream = streams[n]; p.position = pos; p.volume_db = db; p.pitch_scale = pitch * randf_range(.92, 1.08); p.bus = _side(pos, "World"); p.play()

## Two speakers cannot say front from back, so what is behind you is dulled.
func _side(pos: Vector3, was: StringName) -> StringName:
	if ear == null: return "World"
	var d := pos - ear.global_position; var k := d.normalized().dot(-ear.global_basis.z)
	return "Behind" if d.length() > 1.5 and k < (-.05 if was == &"Behind" else -.25) else "World"

## The voices of whatever is hunting nearby. Each entry: [id, kind, stage 0-3, place, after you].
func hunt(list: Array) -> void:
	var want := {}
	for h in list: want[h[0]] = h
	for i in hunters.size():
		if not want.has(hunted[i]) or not on:
			if hunters[i].playing: hunters[i].volume_db -= 2.5; if hunters[i].volume_db < -45.0: hunters[i].stop()
			if not hunters[i].playing: hunted[i] = -1
	for h in list:
		if not on: return
		var i := hunted.find(h[0])
		if i < 0:
			i = hunted.find(-1)
			if i < 0: continue
			hunted[i] = h[0]; hunters[i].stream = streams["hunt_" + HUNTS[h[1]]]; hunters[i].volume_db = -40.0; hunters[i].position = h[3]; hunters[i].play(randf() * 1.5)
		var p := hunters[i]; p.position = h[3]; p.bus = _side(h[3], p.bus)
		p.volume_db = lerpf(p.volume_db, Tune.HUNTER_DB[h[2]] + float(Tune.HUNTER_OWN_DB.get(HUNTS[h[1]], 0.0)) + (Tune.HUNTER_FOR_YOU_DB if h[4] else 0.0), .14); p.pitch_scale = lerpf(p.pitch_scale, .94 + .09 * h[2], .1)

func claw(ground: String, pos: Vector3, db: float) -> void: at("claw_%s%d" % [ground, randi() % 3], pos, db)

## A lizard says something. `who` has a pos that the voice follows, so someone
## carried off by a hawk really does fade into the distance.
func say(kind: String, who: Object, id: int, db := 0.0) -> void:
	if not on or not lines.get(kind): return
	var i := -1
	for j in voices.size(): if not voices[j].playing: i = j; break
	if i < 0:
		if not kind in ["taken", "grief"]: return
		i = 0
	var bag: Array = last.get(kind, [])          # every line gets its turn before one comes round again
	if bag.is_empty(): bag = range(lines[kind].size()); bag.shuffle(); last[kind] = bag
	var n: int = bag.pop_back()
	var p := voices[i]; riding[i] = who; pitch0[i] = .95 + fmod(id * .137, .13)
	p.stream = lines[kind][n]; p.position = who.pos; p.volume_db = db + 3.0; p.pitch_scale = pitch0[i]; p.play()

func follow(_dt: float, cam: Camera3D) -> void:
	ear = cam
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

## Next to no music: low drums, and only while something is locked on to you. The
## surf, the wind and the birds step back to make room for your own heart.
func mood(v: float, under: float, locked: float) -> void:
	lock = lerpf(lock, locked, .12 if locked > lock else .03)
	AudioServer.set_bus_volume_db(amb, Tune.AMBIENCE_DUCKS_DB * lock)
	drums.volume_db = linear_to_db(maxf(lock * Tune.DRUMS_LEVEL if on else 0.0, .0005))
	gone = maxf(0, gone - get_process_delta_time())
	if tune:
		level = lerpf(level, 0.0 if gone > 0 else v, .05)
		music[tune].volume_db = linear_to_db(maxf(level * (Tune.MUSIC_LEVEL if tune == "chase" else .3) if on else 0.0, .0005))
	# Muffled under water or sand
	var c := 20000.0
	if under > .4: c = 700.0
	deaf = maxf(0, deaf - .016)
	if deaf > 0: c = 350.0
	cut = lerpf(cut, c, .16); lp.cutoff_hz = cut; low.cutoff_hz = cut; wet.cutoff_hz = lerpf(wet.cutoff_hz, 1100.0 if under > .4 else 20000.0, .16)      # your ears may ring, but a hunter still comes through
