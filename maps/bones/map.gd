extends GameMap
func _init() -> void: litter = {bone = 70, stone = 40}; skies = {CLEAR = 2.0, THUNDER = 2.0, FOG = 1.5}; title = "BONEYARD"; order = 3; line = "Outlast the snake, or see the sunrise. The eaten come back as snakes."; roams = true; hawk = false
func world() -> World: return BonesWorld.new()
func ground() -> Ground: return BonesGround.new()
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return InfectSim.new(seed_, humans, c)
