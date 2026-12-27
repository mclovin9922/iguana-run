extends GameMap
func _init() -> void: title = "RESORT"; order = 1; roams = true
func world() -> World: return ResortWorld.new()
func ground() -> Ground: return ResortGround.new()
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return ResortSim.new(seed_, humans, c)
