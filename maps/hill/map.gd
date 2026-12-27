extends GameMap
func _init() -> void: title = "CRATER"; order = 2; line = "Hold the sunlit hill. Alone."; roams = true; hawk = false
func world() -> World: return CraterWorld.new()
func ground() -> Ground: return CraterGround.new()
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return HillSim.new(seed_, humans, c)
