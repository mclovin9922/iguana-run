class_name Save
## What this device remembers between runs.
const PATH := "user://iguana.cfg"
static var best := 0.0          # furthest anyone has got here, metres
static var caught := false      # has been grabbed at least once, ever
static var gore := false        # false low, true full
static var hawk := false        # which side was picked last
static var most := 0            # lizards eaten in one round
static var keep := true         # off for test shots

static func open() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK: best = c.get_value("run", "best", 0.0); caught = c.get_value("run", "caught", false); gore = c.get_value("set", "gore", false); hawk = c.get_value("set", "hawk", false); most = c.get_value("hawk", "most", 0)
	apply()

static func apply() -> void: RenderingServer.global_shader_parameter_set("gore", 1.0 if gore else 0.0)

static func store() -> void:
	apply()
	if not keep: return
	var c := ConfigFile.new(); c.set_value("run", "best", best); c.set_value("run", "caught", caught); c.set_value("set", "gore", gore); c.set_value("set", "hawk", hawk); c.set_value("hawk", "most", most); c.save(PATH)
