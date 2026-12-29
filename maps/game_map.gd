class_name GameMap extends RefCounted
## One place to play. To add a map, make a folder in res://maps with a map.gd that
## extends this: the picker finds it, and nothing else has to know.
var id := ""                    # its folder, filled in by Maps; also names its records
var title := "MAP"
var line := ""                  # one line under the title: what you are here to do
var order := 100                # where it comes in the picker
var hawk := true                # can you play the hawk here?
var lobby := false              # lizards and birds in the same match, and you are put in as one of them
var marks_you := false          # pale bands on your own back, where eight look alike
var roams := false              # you go every way here, so the camera follows every way
var skies := {CLEAR = 1.0}      # weather it can have, and how often (see Tune.WEATHER)
var litter := {}                 # loose things to kick about: how many of each kind (see view/loose.gd)
var opening := false            # the two staged kills as you come up

func ground() -> Ground: return Ground.new()                       # what is where
func rules(_seed: int, _humans: int, _ground: Ground) -> MatchSim: return null      # the match and its goal
func world() -> World: return World.new()                          # what it looks like
func herd(_focus: MatchSim.Runner, _sim: MatchSim, _n: int) -> Herd: return null    # extras
