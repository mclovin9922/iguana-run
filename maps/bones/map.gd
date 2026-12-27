extends GameMap
func _init() -> void: title = "BONEYARD"; order = 3; roams = true; hawk = false
func world() -> World: return BonesWorld.new()
func ground() -> Ground: return BonesGround.new()
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return InfectSim.new(seed_, humans, c)
