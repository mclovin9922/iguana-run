extends GameMap
func _init() -> void: marks_you = true; litter = {stone = 55, stick = 22, bone = 10}; skies = {CLEAR = 2.0, EMBERS = 2.0, STORM = 1.0, DUST = 1.0}; title = "CRATER"; order = 2; line = "Hold the throne of rock. Alone."; roams = true; hawk = false
func world() -> World: return CraterWorld.new()
func ground() -> Ground: return CraterGround.new()
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return HillSim.new(seed_, humans, c)
