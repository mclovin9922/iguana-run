extends GameMap
func _init() -> void: litter = {ball = 9, bottle = 22, lime = 26, cup = 24, nut = 8}; skies = {CLEAR = 3.0, STORM = 1.5, THUNDER = 1.5, HEAT = 1.0}; title = "RESORT"; order = 1; line = "Raid the buffet. Get it home to your burrow."; roams = true
func world() -> World: return ResortWorld.new()
func ground() -> Ground: return ResortGround.new()
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return ResortSim.new(seed_, humans, c)
