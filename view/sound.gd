class_name Sound extends Node
var pool: Array[AudioStreamPlayer3D] = []
var beds := {}
var streams := {}
var k := 0
var on := true

func _ready() -> void:
	for n in ["screech", "hiss", "thud", "splash", "crunch", "bark", "pop", "scratch", "whoosh", "win", "lose"]:
		streams[n] = load("res://assets/audio/%s.ogg" % n)
	for i in 14:
		var p := AudioStreamPlayer3D.new(); p.unit_size = 9.0; p.max_distance = 60.0; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.playback_type = AudioServer.PLAYBACK_TYPE_STREAM if not OS.has_feature("web") else AudioServer.PLAYBACK_TYPE_SAMPLE
		add_child(p); pool.append(p)
	for n in ["surf", "wind", "under", "drums", "scurry"]:
		var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n); s.loop = true
		p.stream = s; p.volume_db = -60; add_child(p); beds[n] = p

func start() -> void:
	for n in beds: if not beds[n].playing: beds[n].play()

func bed(n: String, v: float) -> void: beds[n].volume_db = linear_to_db(maxf(v if on else 0.0, .0005))

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0) -> void:
	if not on: return
	var p := pool[k]; k = (k + 1) % pool.size()
	p.stream = streams[n]; p.position = pos; p.volume_db = db; p.pitch_scale = pitch * randf_range(.92, 1.08); p.play()
