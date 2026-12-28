extends GameMap
const SEED := 11
func _init() -> void: litter = {stick = 90, nut = 40, shell = 90, bottle = 30, stone = 60}; skies = {CLEAR = 3.0, STORM = 2.0, DUST = 1.5, FOG = 1.0, HEAT = 1.0}; title = "BEACH"; order = 0; line = "A whole beach hatches. A handful reach the summit."; opening = true; lobby = true
func ground() -> Ground: return Course.new(SEED)
func rules(seed_: int, humans: int, c: Ground) -> MatchSim: return BeachSim.new(seed_, humans, c)
func world() -> World: return BeachWorld.new()
func herd(f: MatchSim.Runner, s: MatchSim, n: int) -> Herd: return Herd.new(f, s, n)
