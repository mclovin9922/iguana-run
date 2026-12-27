extends GameMap
const SEED := 11
func _init() -> void: title = "BEACH"; order = 0; line = "A whole beach hatches. A handful reach the summit."; opening = true
func ground() -> Ground: return Course.new(SEED)
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return BeachSim.new(seed_, humans, c)
func world() -> World: return BeachWorld.new()
func herd(f: MatchSim.Runner, s: MatchSim, n: int) -> Herd: return Herd.new(f, s, n)
