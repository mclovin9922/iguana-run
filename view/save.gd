class_name Save
## What this device remembers between runs.
const PATH := "user://iguana.cfg"
static var tops := {}           # best result by map, and by map + "/hawk"
static var caught := false      # has been grabbed at least once, ever
static var gore := true         # false low, true full
static var hawk := false        # which side was picked last
static var role := 0            # where birds and lizards share a match: 0 whatever comes, 1 lizard, 2 hawk
static var run_ := 0            # times in a row it has been a lizard
static var map := "beach"       # and where
static var keep := true         # off for test shots

static func top(id: String, bird := false) -> float: return tops.get(id + ("/hawk" if bird else ""), 0.0)
static func beat(id: String, v: float, bird := false) -> void:
	if v > top(id, bird): tops[id + ("/hawk" if bird else "")] = v; store()

static func open() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		caught = c.get_value("run", "caught", false); gore = c.get_value("set", "blood", true); hawk = c.get_value("set", "hawk", false); map = c.get_value("set", "map", "beach"); role = c.get_value("set", "role", 0); run_ = c.get_value("run", "in_a_row", 0)
		tops = c.get_value("run", "tops", {"beach": c.get_value("run", "best", 0.0), "beach/hawk": float(c.get_value("hawk", "most", 0))})      # the second half: records from before there were maps
		if tops.get("bones", 0.0) > 109.0: tops.erase("bones")      # from when the boneyard was scored in seconds
	apply()

static func apply() -> void: RenderingServer.global_shader_parameter_set("gore", 1.0 if gore else 0.0)

static func store() -> void:
	apply()
	if not keep: return
	var c := ConfigFile.new(); c.set_value("run", "tops", tops); c.set_value("run", "caught", caught); c.set_value("set", "blood", gore); c.set_value("set", "hawk", hawk); c.set_value("set", "map", map); c.set_value("set", "role", role); c.set_value("run", "in_a_row", run_); c.save(PATH)
