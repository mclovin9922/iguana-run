class_name Maps
## Every map there is, found by looking in res://maps.
static func all() -> Array[GameMap]:
	var o: Array[GameMap] = []
	for d in ResourceLoader.list_directory("res://maps"):
		var m := one(d.trim_suffix("/"))
		if m: o.append(m)
	o.sort_custom(func(a, b): return a.order < b.order); return o

static func one(id: String) -> GameMap:
	var p := "res://maps/%s/map.gd" % id
	if not ResourceLoader.exists(p): return null
	var m: GameMap = load(p).new(); m.id = id; return m
