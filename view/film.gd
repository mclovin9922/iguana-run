class_name Film extends Node
## Turns the last replay into a short landscape film to share. The sound is taken
## down while you watch; the pictures are then drawn again, one by one, off screen.
## Everything lands in user://share, and on a phone tools/ios/share turns that into
## a video and opens the share sheet. Nothing is filmed unless somebody asks.
const DIR := "user://share"
var main: Node3D
var busy := false               # drawing the film
var want := false               # asked for while the replay was still running
var done := 0.0                 # how much of it is drawn
var vp: SubViewport
var eye: Camera3D
var _rec := AudioEffectRecord.new()
var _wav: AudioStreamWAV
var _of: Array = []             # which replay that sound belongs to

func _ready() -> void: _rec.format = AudioStreamWAV.FORMAT_16_BITS

## Only where there is a share sheet to hand it to.
func able() -> bool: return OS.has_feature("ios") or main.demo.has("film")
func offer() -> bool: return able() and (main.replay.on or not main.replay.clip.is_empty()) and not busy

func listen() -> void:
	if not able(): return
	if AudioServer.get_bus_effect_count(0) == 0: AudioServer.add_bus_effect(0, _rec)
	_wav = null; _of = []; _rec.set_recording_active(false); _rec.set_recording_active(true)

## The replay has stopped, at its end or because somebody skipped it.
func heard() -> void:
	if not _rec.is_recording_active(): return
	_rec.set_recording_active(false)
	if main.replay.over(): _wav = _rec.get_recording(); _of = main.replay.clip
	if want and _wav: want = false; _make()

func ask() -> void:
	if busy or not offer(): return
	if main.replay.on: want = true
	elif _wav and _of == main.replay.clip: _make()
	else: want = true; listen(); main.replay.start()      # it was skipped: once more, for the sound

func forget() -> void: want = false; _wav = null; _of = []; if _rec.is_recording_active(): _rec.set_recording_active(false)

func _make() -> void:
	busy = true; done = 0.0; var m := main; var R: Replay = m.replay
	DirAccess.make_dir_recursive_absolute(DIR); for f in DirAccess.get_files_at(DIR): DirAccess.remove_absolute(DIR + "/" + f)
	vp = SubViewport.new(); var W := int(m.demo.get("clip", Tune.CLIP_WIDTH)); vp.size = Vector2i(W, W * Tune.CLIP_HEIGHT / Tune.CLIP_WIDTH); vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; vp.world_3d = m.get_viewport().find_world_3d(); vp.msaa_3d = Viewport.MSAA_2X; add_child(vp)
	eye = Camera3D.new(); eye.near = m.cam.near; eye.far = m.cam.far; vp.add_child(eye); eye.make_current()
	var was: Camera3D = m.cam; var root: Viewport = m.get_viewport(); var on: bool = m.snd.on; m.snd.on = false; m.cam = eye; m.rig.cam = eye; root.disable_3d = true
	var fps := int(m.demo.get("fps", Tune.CLIP_FPS)); R.start(true); var n := 0; var whole := _length(R)
	while R.step(1.0 / fps):
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE; await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_jpg("%s/%04d.jpg" % [DIR, n], .92); n += 1; done = n / whole
		if not busy: break
	R.stop(); m.cam = was; m.rig.cam = was; was.make_current(); root.disable_3d = false; m.snd.on = on; vp.queue_free(); vp = null
	if _wav: _wav.save_to_wav(DIR + "/sound.wav")
	var f := FileAccess.open(DIR + "/go.json", FileAccess.WRITE); f.store_string(JSON.stringify({frames = n, fps = fps, width = Tune.CLIP_WIDTH, height = Tune.CLIP_HEIGHT, name = "Iguana Run"})); f.close()
	var t := 0.0                  # until the sheet is up
	while OS.has_feature("ios") and t < 15.0 and not FileAccess.file_exists(DIR + "/done"): await get_tree().create_timer(.1).timeout; t += .1
	busy = false; done = 0.0

static func _length(R: Replay) -> float:
	var n := 0.0; var was := R.at
	while not R.over() and n < 900: R.at += R.rate(); n += 1.0
	R.at = was; return maxf(n, 1.0)
