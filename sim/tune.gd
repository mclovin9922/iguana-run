class_name Tune
## Every number that shapes how the run plays. Metres, seconds, metres a second,
## unless a name says otherwise. Nothing here is about looks.

# --- Moving ---------------------------------------------------------------
const WALK_SPEED := 3.4            # stick held part way
const RUN_SPEED := 6.6             # stick held out; free, and there when you are spent
const SPRINT_SPEED := 9.9
const SWIM_SPEED := 5.2
const SWIM_SPRINT_SPEED := 7.6
const WALK_STICK := 0.70           # stick shorter than this walks
const SCRAMBLE_SLOPE := 1.0        # rise per metre that needs hands as well as feet
const SCRAMBLE := 0.42             # share of speed left while scrambling

# --- Stamina: never shown as a number --------------------------------------
const SPRINT_SECONDS := 4.0        # from full to empty
const SWIM_SPRINT_SECONDS := 4.5
const REFILL_SECONDS := 6.0        # from empty to full, on the move
const REFILL_STILL := 1.8          # times faster standing still
const REFILL_DUG_IN := 2.4         # times faster buried
const SPRINT_AGAIN_AT := 0.22      # once empty, this much has to come back first
const FADE_FROM := 0.40            # sprint speed starts slipping below this much
const LEAP_STAMINA := 0.12

# --- Noise: how far off predators notice you, as a share of a walker --------
const NOISE_STILL := 0.45
const NOISE_WALK := 1.0
const NOISE_RUN := 1.45
const NOISE_SPRINT := 2.0
const NOISE_FADES := 1.2           # per second, after you slow down

# --- Digging in -------------------------------------------------------------
const DIG_SECONDS := 1.0
const BURST_SECONDS := 0.4
const SNAKE_FINDS_AFTER := 4.0     # seconds buried before a close snake smells you
const SNAKE_FINDS_WITHIN := 3.6
const BURIED_BLAST := 0.5          # share of a blast that reaches you

# --- Leaping ----------------------------------------------------------------
const LEAP_SECONDS := 0.42
const LEAP_COOLDOWN := 1.5
const LEAP_SPEED := 12.0
const LEAP_UP := 4.4
const LEAP_CLEARS := 0.32          # feet this far off the ground are over a strike

# --- Birds: patrol, notice, lock on, attack, give up --------------------------
const N_HAWK := 6                 # wild ones, that nobody flies
const HAWK_SIGHT := 14.0           # along the ground, for a walker
const HAWK_RING := 11.0            # radius of the circle it flies
const HAWK_HEIGHT := 14.0
const HAWK_PATROL_SPEED := 10.0
const HAWK_NOTICE := 0.8
const HAWK_LOCK := 1.35            # the screech; the last moment to get under
const HAWK_LOCKS_FROM := 9.0        # hangs this far ahead of you while it lines up, never behind
const HAWK_LINES_UP := 19.0        # speed getting there
const HAWK_STOOP := 1.15           # the dive itself. Digging no longer helps
const HAWK_FORGETS := 0.35         # out of sight this long and it loses interest
const HAWK_REST := 2.4
const HAWK_LEFT_SHARE := 0.45      # of rings over the open left; the rest mid, then right
const HAWK_MID_SHARE := 0.33
const HAWKS_AT_ONCE := 0.066       # attacks under way at once, per lizard still alive

# --- Snakes: patrol (watch), notice, lock on (chase), attack, give up ---------
const N_SNAKE_RIGHT := 26
const N_SNAKE_MID := 14
const N_SNAKE_LEFT := 6
const N_SNAKE_CLIMB := 9
const SNAKE_SIGHT := 7.0           # for a walker
const SNAKE_CONE := 1.25           # half the angle it watches, radians
const SNAKE_FEELS := 2.2           # notices anything that moves this close, any side
const SNAKE_SWEEP := 0.55          # how far its head swings either way
const SNAKE_SWEEP_RATE := 0.7
const SNAKE_NOTICE := 0.6
const SNAKE_CHASE_MIN := 3.0       # seconds it will run before giving up
const SNAKE_CHASE_MAX := 5.0
const SNAKE_FAST := 10.4           # fresh
const SNAKE_TIRED := 7.6
const SNAKE_FORGETS := 0.9         # out of sight this long and it goes home
const SNAKE_LOSES_AT := 20.0
const SNAKE_STRIKE_AT := 2.7
const REAR_SECONDS := 0.44         # its tell: from rearing up to the bite
const LUNGE_SECONDS := 0.15
const SNAKE_SEARCH := 7.0          # noses about where you went under
const SNAKE_REST := 2.0

# --- The beach ---------------------------------------------------------------
const HALF_WIDTH := 88.0           # middle to cliff on the beach
const HALF_WIDTH_CLIMB := 44.0     # and up the climb; the cliffs close in through the surf
const SIDE_FROM := 0.33            # left and right begin this share of the way out
const ROCK_CLUSTERS_LEFT := 9
const ROCK_CLUSTERS_MID := 25
const ROCK_CLUSTERS_RIGHT := 46
const TRUNKS_BEACH := 30
const OVERHANGS_LEFT := 2
const OVERHANGS_MID := 4
const OVERHANGS_RIGHT := 6
const TRENCHES := 13               # gaps to leap; you can always climb through
const TRENCH_WIDTH := 3.0
const TRENCH_DEPTH := 1.25
const LEDGE_HEIGHT := 0.8          # shortcut openings in the boulder walls
const LOW_ROCK := 0.38            # rows of small rocks to clear
const NEST_HALF_WIDTH := 46.0      # how far the hundred nests are spread, either way
const NEST_DEPTH := 6.0

# --- Bots ----------------------------------------------------------------------
const BOT_RECKLESS := 0.22         # below this skill they just sprint
const BOT_DIGS := 0.55             # chance, times skill, to dig in when a bird calls
const BOT_DIG_MIN := 1.6
const BOT_DIG_MAX := 3.2
const BOT_SPRINT_FROM := 0.95
const BOT_SPRINT_TO := 0.55
const BOT_WANDER := 14.0           # how far off its own share of the width a bot may pick its lane

# --- Being caught: only a snake, a bird or a moray lets you fight ---------------
const GRABS_TO_DIE := 3            # this grab kills, whoever makes it
const GRIP_TAPS := [13.0, 11.0, 0.0, 7.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 12.0]       # taps to break free: snake, bird, (shark), moray, ..., cat
const GRIP_SECONDS := [3.2, 6.0, 0.0, 1.45, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 3.0]     # time you get. A bird's real limit is height, below
const GRIP_SLIPS_BACK := 0.15      # share of the way out you lose each second
const SECOND_GRAB_TAPS := 1.4      # times as many taps the second time
const FIRST_EVER_TIME := 1.8       # a new player's very first grab: this much longer
const TAILLESS_LAND := 0.93        # share of speed left without a tail
const TAILLESS_WATER := 0.68
const SAFE_AFTER_ESCAPE := 2.6

# --- Dropped by a bird -----------------------------------------------------------
const BIRD_CLIMB_FROM := 1.6       # how fast it rises with you: at first,
const BIRD_CLIMB_TO := 7.0         # and once it has got going
const BIRD_CLIMB_AFTER := 2.5
const DROP_LOW := 5.0              # let go below this: winded, no worse
const DROP_DEADLY := 12.0          # above this it is too late to get free
const DROP_STUN := 0.55
const LIMP_SPEED := 0.84           # share of speed left on a broken leg
const LIMP_PULL := 0.10            # radians it drags you toward that side

# --- What kills outright, and how long before it you are told ---------------------
const OPENING := 90.0              # none of the four before you have come this far
const SEA_FROM_BEHIND := 1.5       # sharks and sea lions only start on someone no further ahead of them than this
const SHARK_FIN_MIN := 1.9         # fin up, circling
const SHARK_FIN_MAX := 2.8
const SHARK_UNDER := 1.25          # the dark shape passing beneath you
const SHARK_CHARGE := 10.8
const SEALION_SHOWS_AHEAD := 5.0  # it splashes up this far in front of you
const SEALION_KEEPS_UP := 3.5     # and gets there this much faster than you swim
const SEALION_WARNS := 1.3         # the splash, while everyone near it scatters
const SEALION_CHARGE := 9.0
const SCATTER_WITHIN := 10.0
const BOULDER_WARNS := 1.4         # pebbles and shadow run this far ahead of the rock
const ARROW_KILLS := 1.6           # metres from where it lands
const ARROW_THROWS := 6.0
const ARROW_COMMITS := 0.55        # the spot is fixed this long before it is loosed

# --- Bite and roll ------------------------------------------------------------------
const ROLL_REACH := 1.7
const ROLL_SECONDS := 0.5          # until they are on top of you
const ROLL_COVER := 1.0            # how long you can hold them there
const ROLL_EXPOSED := 0.9          # stuck, if nothing took them
const ROLL_COOLDOWN := 15.0
const BOT_ROLLS := 0.05            # chance each time a hunted bot thinks, with someone in reach
const BOT_ROLLS_PLAYER := 0.35     # and this share of that when the someone is a person
const BOT_LUNGE := 0.5             # you see it come at you for this long first
const BOT_TAPS_MIN := 2.8          # taps a second when caught, dullest to sharpest
const BOT_TAPS_MAX := 6.2

# --- The dead ------------------------------------------------------------------------
const BODIES_KEPT := 40            # left lying on the beach at once

# --- The rest of the course -------------------------------------------------------
const BREATH_SECONDS := 9.0
const BODY := 0.80                 # how close two lizards can stand
const ARROW_EVERY := 10.0
const DRAW_SECONDS := 1.7          # between the hunter picking a spot and letting go
const ARROW_FLIGHT := 0.55
const VENT_GAP := 5.0
const N_BOULDER := 10
const N_SHARK := 16
const N_SEALION := 10
const MATCH_SECONDS := 330.0

# --- Steering, on the device ---------------------------------------------------------
const STICK_STRAIGHT := 9.0        # degrees either side of straight ahead that count as straight
const CAMERA_FOLLOWS := 0.55       # share of your heading the camera turns; higher multiplies thumb error

# --- Camera -------------------------------------------------------------------
const LOOK_DEGREES := 210.0        # turn for a drag right across the screen
const LOOK_RETURNS := 0.5          # seconds to ease back behind you
const LOOK_BEHIND_SWING := 0.14    # seconds to swing right round when the button goes down
const CAMERA_FIRST_WAIT := 3.0     # after hatching, before any hunter is framed
const CAMERA_RESTS := 8.0          # after one hunter, before the next
const CAMERA_FRAMES_IN := 0.45     # seconds to move over to it
const CAMERA_FRAMES_OUT := 0.8
const CAMERA_FRAMES_RATE := 8.0    # how briskly it keeps up with a moving hunter
const CAMERA_PULLS_BACK := 5.6     # furthest it will go from you
const CAMERA_TURNS := 26.0         # most it swings off straight ahead, degrees
const HOLD_CAMERA_BACK := 4.9      # with a place to defend: this far behind the middle of it,
const HOLD_CAMERA_UP := 3.1        # this high over it,
const HOLD_CAMERA_FOV := 60.0
const HOLD_CAMERA_IN := 0.55       # seconds to rise into it
const HOLD_CAMERA_OUT := 0.70      # and to come back down behind you
const HOLD_CAMERA_TURNS := 1.5     # how briskly it swings round to face whoever is coming
const HOLD_CAMERA_LAGS := 0.35     # share of your own steps it follows; 0 stays over the middle
const NEAR_CAMERA_BACK := 2.9      # going round the outside of it instead
const NEAR_CAMERA_UP := 1.35
const NEAR_CAMERA_LEANS := 22.0    # degrees it looks in at the prize as you pass
const CAMERA_ROOM_ROUND_YOU := .4 # share of half the picture kept between your lizard and its edge
const CAMERA_SHOWS_AHEAD := 7.0    # this much of your path stays in the picture
const INSET_SECONDS := 1.0         # what the shark or sea lion sees
const INSET_SIZE := 0.34           # of the short side of the screen

# --- Sound --------------------------------------------------------------------
const HUNTER_VOICES := 5           # hunters heard at once
const HUNTER_CARRIES := 12.0       # metres at which it is at its set level; twice as far is 6 dB less
const HUNTER_HEARD := 42.0         # metres
const HUNTER_DB := [-18.0, -9.0, -2.0, 0.0]      # patrolling, noticed, locked on, attacking
const HUNTER_OWN_DB := { shark = -3.0, snake = 2.0, eel = 2.0, hawk = 1.0 }     # makes up for what the ear and the ambience do to each
const HUNTER_FOR_YOU_DB := 3.0     # louder still when it is you it wants
const STEREO := 2.6                # how hard sounds go left and right
const AMBIENCE_DUCKS_DB := -14.0   # surf, wind and birds while something is locked on to you
const MUSIC_LEVEL := 0.045         # almost nothing
const DRUMS_LEVEL := 0.13
const HEARTBEAT_LEVEL := 0.30

# --- Flying a hawk yourself ------------------------------------------------------------
const BIRD_ROUND := 180.0          # seconds at most
const BIRD_STARTS_AT := 17.0       # height
const BIRD_GLIDE := 11.5           # speed it settles to
const BIRD_FLAP := 12.5
const BIRD_SINKS := 0.075          # radians below level in a glide
const BIRD_TURN := 1.75            # radians a second, stick right over
const BIRD_TURN_DIVING := 0.85
const BIRD_CLIMB_ANGLE := 0.46
const BIRD_FLAP_SECONDS := 5.5     # of flapping, from full to spent
const BIRD_GLIDE_RESTS := 7.0      # seconds of gliding, from spent to full
const BIRD_CEILING := 30.0         # above the sand
const BIRD_SKIMS := 3.0            # it levels out here unless you hold the dive
const BIRD_DIVE_ANGLE := 0.80
const BIRD_DIVE_BENDS := 0.35      # the stick makes a dive this much steeper or shallower
const BIRD_DIVE_GAINS := 17.0      # speed gained each second
const BIRD_DIVE_SPEED := 27.0
const BIRD_TIPS_OVER := 4.5        # how fast it goes into a dive
const BIRD_PULLS_UP := 3.0         # and comes out of one. Leave it late and you hit the sand
const BIRD_SLOWS := 7.0            # speed lost each second after a dive
const BIRD_STRIKES_AT := 17.0      # still quick enough to grab with for a moment after letting go
const BIRD_REACH := 1.05           # talons to lizard
const BIRD_LOSES_AT := 0.6         # dug in this far, 0 to 1, a lizard can no longer be grabbed
const BIRD_HELP := 0.35            # how hard a nearly right dive bends to its lizard. 0 for none
const BIRD_HELP_WITHIN := 0.16     # radians off that count as nearly right
const BIRD_GROUNDED := 2.0         # after a miss
const BIRD_UP_AGAIN := 0.35        # stamina it takes off with at least
const BIRD_LOADED_CLIMB := 1.15    # share of its climb with a lizard. DROP_DEADLY is the height that kills
const BIRD_EATS := 2.0
# How lizards notice it, and what they do then
const BIRD_SHADOW_WIDTH := 3.2     # metres from the middle of its shadow
const SHADOW_NOTICED := 0.75       # chance each fifth of a second, for the sharpest
const BIRD_SEEN_WITHIN := 15.0     # in front of them; further when it dives
const BIRD_NOTICED := 0.30
const LIZARD_LOOKS := 1.15         # half the angle they see, radians
const PANIC_WITHIN := 7.0          # of a crash or a catch
const FEAR_LASTS := 2.6
const FEAR_DIGS := 0.55            # chance of digging in, for a middling lizard
const FEAR_COVER_WITHIN := 9.0
const FEAR_JINKS_AT := 13.0
const BURIED_SHOWS_WITHIN := 34.0  # the patch of stirred sand over a buried lizard
const BIRD_CAMERA_BACK := 6.0
const BIRD_CAMERA_UP := 2.1
const BIRD_CAMERA_TIPS := 0.24     # looks down at the beach by this much in a glide
const BIRD_CAMERA_TURNS := 7.0

# --- The replay after a death, and the clip you can share -------------------
const REPLAY_SECONDS := 4.0           # shown before the end
const REPLAY_AFTER := .8              # and after it
const REPLAY_SLOW := .30              # how fast time runs through the moment itself
const REPLAY_SLOW_FROM := .55         # it slows this long before
const REPLAY_SLOW_TO := .30           # and picks up again this long after

# --- The birds of the lobby: what is out to get them ---------------------------
const LOBBY_BIRDS := 6             # flown by players, or bots in their place. The other 100 are lizards
const KEEN_EASES := 0.6             # smaller, and they ease off sooner
const KEEN_LEAST := 0.25           # how short-sighted snakes and sea hunters get when the birds have eaten too many
const LOBBY_BIRD_CHANCE := 0.34    # of being put in one of them
const LOBBY_LIZARDS_IN_A_ROW := 3  # after this many you are a bird
const BIRDS_START_AT := 125.0      # metres down the beach, flying back toward the nests
const BIRDS_START_APART := 9.0
const BIRD_DOWN_FOR := 1.6         # seconds to watch yourself fall
const BIRD_HEALS := 0.012          # of its health each second
const BIRD_HURT_TIRES := 0.5       # stamina a hit takes out of it
const GUNS := 2                    # men with shotguns. One more has a bow
const GUN_FROM := 9.0              # seconds before the first shot
const GUN_EVERY := 7.0
const GUN_AIMS := 1.5              # from the clack to the bang
const GUN_COMMITS := 0.30          # the aim is fixed this long before it goes off
const GUN_SHOT_FLIGHT := 0.32
const GUN_SHOT_WIDTH := 2.5        # metres from the line of it
const GUN_SHOT_HURTS := 0.55       # two in quick succession kill
const GUN_CARRIES_ON := 9.0        # metres past where he aimed
const GUN_RANGE := 175.0
const GUN_SAME_BIRD := 8.0         # seconds before anyone aims at the same one again
const GUN_ARROW_EVERY := 14.0
const GUN_ARROW_AIMS := 2.0
const GUN_ARROW_FLIGHT := 0.45
const GUN_ARROW_WIDTH := 1.3       # and this one kills outright
const BOT_BIRD_DODGES := [0.3, 0.55, 0.85]      # how often each kind of bot swerves in time
const BIRD_DIVES_IN := 1.4         # water at least this deep, or it is a crash
const BIRD_BREATH := 2.4           # seconds under at most
const BIRD_SWIMS := 6.5            # speed under water
const BIRD_SINKS_TO := 3.4         # metres down at most
const BIRD_SHAKES_OFF := 0.7       # on the surface before it can lift off
const BIRD_WET_FOR := 1.2          # still low enough over the water to be pulled back
const BIRD_SEA_SMELLS := 19.0      # how far off a shark or a sea lion notices the splash
const BIRD_SEA_WARNS := 1.25       # fin or splash, before it comes
const BIRD_SEA_REACH := 1.5

const REPLAY_BIRD_BEFORE := 2.2       # hawk rounds: seconds shown before the strike
const CLIP_WIDTH := 1280              # the shared film, in pixels
const CLIP_HEIGHT := 720
const CLIP_FPS := 30

# --- Arenas: what all of them share --------------------------------------------
const ARENA_THREAT_WITHIN := 13.0    # a bot starts dealing with whatever wants it this close
const ARENA_HIDE_SECONDS := 2.6      # how long it stays in cover
const ARENA_BIRD_RING := 14.0

# --- Beach resort ----------------------------------------------------------------
static var RESORT_TEAMS := 4         # 2 to 8
const RESORT_TEAM_SIZE := 2
const RESORT_SECONDS := 300.0
const RESORT_STASH_FULL := 45.0      # points in the stash that win it outright
const RESORT_BACK_AFTER := 5.0       # seconds before the dead are home again
const STASH_SAFE := .30               # this share of a full stash lies buried where thieves cannot get at it
# Something big over the hole
const BLOCK_SECONDS := 20.0          # then it falls in on itself
const BLOCK_AGAIN_AFTER := 30.0      # and the same hole stays clear at least this long
const BLOCK_EATEN_IN := 6.0          # seconds for one lizard; two are twice as fast
const BLOCK_PUSHED_IN := 1.0         # seconds for two heaving at it together
const BLOCK_REACH := 1.0             # from its edge
# Thieves
const STEAL_SECONDS := 2.0           # digging one thing out of the pile
const STEAL_REACH := 1.5
const STOLEN_WORTH := .7             # what it counts for, unless the leaders had it
# How upset the resort is, 0 to 1: everybody adds to it, and everybody pays
const ALARM_SEEN := .022             # a second, for one lizard in plain sight of a guest
const ALARM_SEEN_WITHIN := 15.0
const ALARM_LOADED := 1.7            # times that with food in its mouth
const ALARM_SPILL := .06
const ALARM_FIGHT := .04
const ALARM_MESS := .06              # a cake pushed about, or falling in
const ALARM_BODY := .04
const ALARM_FADES := .040            # a second
const ALARM_WARY := .42              # heads turn and the cat wakes
const ALARM_WARY_ENDS := .20
const ALARM_CHAOS := 1.0             # stampede
const ALARM_CHAOS_ENDS := .40
const ALARM_CHAOS_FADES := .05
const HAWKS_WHEN_WARY := .5          # share of their usual number at once
const RESORT_LOUNGERS := 4           # guests lying about until something happens
const STAMPEDE_STEP := .56           # seconds
const STAMPEDE_FLINGS := 8.0         # a running foot sends you flying, it does not kill
const BROOM_WARN := 1.05             # raised, its shadow where it will land
const BROOM_EVERY := 3.2
const BROOM_FROM := 10.0
const BROOM_REACH := 2.5
const BROOM_FLINGS := 10.0
const CAT_WOKEN_WITHIN := 5.5        # somebody sprinting this near wakes it all the same
# The last minute
const FEAST_AT := 60.0               # seconds from the end
const FEAST_ROLLS := 6.5
const FEAST_ALARM := .5
const TUNNEL_SHOVES := 1.8           # metres a second an enemy in the way gives, unless it pushes back
# Clamping on to somebody
const DRAG_REACH := 1.5
const DRAG_SECONDS := 3.0            # at the very most
const DRAG_SPEED := .55              # of a run, with somebody in your jaws
const DRAG_TIRES := .24              # stamina a second, both of them
const DRAG_TIRES_LOADED := 1.3       # times that for a victim with food
const DRAG_FIGHT := .10              # more, for whoever is being pulled against, and half for pulling
const DRAG_LOSER_DAZED := 1.0        # seconds; and the loser drops what it had
const DRAG_REST := 6.0               # before the same lizard can clamp on again
const DRAG_IMMUNE := 4.0             # before anybody can clamp on to the same one
# How the bots think here
const BOT_RAIDS_BEHIND := 6.0        # points off the lead before a raid tempts them
const BOT_RAID_LIKES := 2.4          # against going for food
const BOT_BLOCKS_AT := .3            # how full the leaders are when somebody thinks of a cake
const BOT_BLOCKS_EVERY := 75.0
const RESORT_HAWKS := 3
const RESORT_HAWKS_AT_ONCE := 2
const RESORT_FOOD := [["fruit", 1, 0.96, 1], ["burger", 3, 0.80, 1], ["slice", 2, 0.88, 1], ["lobster", 9, 0.60, 2], ["cake", 0, 0.46, 2], ["feast", 0, 0.0, 9]]      # what, points, speed left while carrying it, lizards it takes
const RESORT_FOOD_SIZE := [.40, .80, .80, 3.0, 2.1, 6.4]      # longest way across
const RESORT_FOOD_ROOM := [.40, .80, .72, 1.5, 2.1, 6.4]      # and how much floor it wants
const RESORT_FOOD_TALL := [.34, .48, .52, .55, .85, 2.3]
const HAUL_REACH := 1.5              # this near, you can take hold
const FEAST_SLICE := 4.0             # points for a slice of the big one
const CAKE_SLICES := 6
const FEAST_SLICES := 18
const CAKE_BITE_SECONDS := .8        # leaning on a cake, for a slice of it
const CAKE_BACK := 40.0              # seconds until there is another
const CAT_PAWS_FOR := 5.2            # seconds the cat feels about in a hole somebody went down
const CAT_PAW_EVERY := 1.7
const CAT_PAW_IN := 1.9              # metres in it can reach
const STASH_SHOWS_AT := .75         # this full, food lies about the mouth
const CRAWL_SPEED := 4.6             # in a burrow
const CRAWL_SPRINT := 6.4
const RESORT_FOOD_BACK := 14.0       # seconds before the buffet is topped up
const RESORT_CARRIER_BONUS := 2      # extra for a hawk that takes one with food
const RESORT_GUESTS := 3             # pairs of feet walking about
const RESORT_STEP_SECONDS := 1.15    # a boot is in the air this long, its shadow on the ground
const RESORT_STEP_LENGTH := 7.5
const RESORT_FOOT := Vector2(1.0, 2.1)      # half of the sole that kills
const RESORT_CART_SPEED := 4.2
const RESORT_SPRINKLER_EVERY := 8.0
const RESORT_SPRINKLER_RUNS := 3.6
const RESORT_SPRINKLER_REACH := 10.0
const RESORT_SPRINKLER_PUSH := 7.0
const CAT_SIGHT := 17.0              # for a walker
const CAT_CONE := 1.1
const CAT_STALKS := 1.35             # low and still, staring: your warning
const CAT_FAST := 10.8
const CAT_TIRES := 3.6               # seconds of chase
const CAT_WALKS := 3.2
const CAT_REACH := 1.25
const CAT_RESTS := 3.5
const CAT_LOW := 3.0                 # it cannot follow under anything lower
const LIGHT_GOES_FROM := 0.5         # share of the match after which the light begins to go

# --- King of the hill -----------------------------------------------------------
const HILL_SEATS := 8
const HILL_TARGET := 40.0            # seconds alone on the throne, added up, that win it
const HILL_GROUPS := 8               # groups of spines the target is split into
const HILL_SECONDS := 300.0          # then the most lit spines win
const HILL_TIE_HOLD := 3.0           # a tie goes to the first of them to hold the throne this long alone
const HILL_TIE_AT_MOST := 90.0       # if none of them can in this long, the longest hold wins
const HILL_BACK_AFTER := 3.0

# The throne: a slab afloat on the lava
const SLAB_SECONDS := 45.0           # from coming up to going under
const SLAB_SINKS := 4.0              # the last of them, cracking
const SLAB_BUBBLES := 3.0            # the lava boils this long before the next one
const SLAB_RISES := 1.4
const SLAB_RADIUS := 3.4
const SLAB_FREE := 0.85              # how high it floats
const SLAB_TILTS := [0.0, 3.0, 13.0, 27.0, 33.0]     # degrees, for the weight of 0, 1, 2, 3 and 4 lizards right at one edge
const SLAB_TILT_RATE := 1.5          # how quickly it goes over
const SLAB_SLIPPERY := 7.0           # degrees at which feet begin to slip
const SLAB_THROWS := 21.0            # and at which nobody can stay on
const SLAB_SLIDE := 26.0             # pull down the slope, metres a second each second at SLAB_THROWS

# Headbutts: each pair is a tap and a full charge
const BUTT_CHARGE := 0.85            # seconds held for a full one
const BUTT_HOLD := 2.2               # it goes off by itself after this
const BUTT_WIND_SPEED := 0.55        # share of speed left while charging
const BUTT_SECONDS := [0.18, 0.34]   # how long the lunge lasts
const BUTT_SPEED := [13.0, 17.5]
const BUTT_THROWS := [10.5, 19.0]
const BUTT_LIFTS := [3.2, 5.2]
const BUTT_STUN := [0.40, 0.90]
const BUTT_COOLDOWN := [1.1, 2.4]
const BUTT_REACH := 1.15
const BUTT_CHARGED := 0.5            # from here up it counts as charged: it can clash, and a miss slides
const BUTT_SLIDES := 0.55            # seconds a charged miss carries you on, out of control
const CLASH_THROWS := 17.0           # two of them head to head
const CLASH_STUN := 0.45
const CLING_SECONDS := 2.0           # hanging from an edge
const CLING_TAPS := 5                # to climb back up
const CLING_SPEED := 20.0            # thrown faster than this, there is no catching hold
const STOMP_REACH := 1.5             # a leap this close to where someone hangs knocks them off
const SNEEZE_REACH := 2.7
const SNEEZE_BLINDS := 1.0
const SNEEZE_COOLDOWN := 11.0

# Whose doing it was when somebody ends up in the lava
const STEAL_SHOVE_COUNTS := 3.0      # seconds since the last shove
const STEAL_TILT_COUNTS := 1.5       # seconds since feet slipped on the slab

# Heat, counted in seconds on the throne
const HEAT_FRESH := 4.0              # this long after climbing on, headbutts are stronger
const HEAT_FRESH_BUTT := 1.20
const HEAT_HOT := 15.0               # from here on: slower, and thrown further
const HEAT_SPENT := 25.0             # nothing more lights up until you have cooled
const HEAT_COOLED := 7.0             # and below this you are yourself again
const HEAT_SPEED := 0.80
const HEAT_THROWN := 1.35
const HEAT_POOL_COOLS := 6.0         # seconds of heat lost a second in a pool
const HEAT_AWAY_COOLS := 0.6         # and anywhere off the crater

# Lava down the ways up
const HILL_SNEEZE := false           # the salt sneeze, here: off, to keep the fight to a shove and a jump
const STEAL_WORTH := 2.5             # seconds of the throne taken from whoever you put in the lava; a group is 5
const STEAL_WORTH_LATE := 5.0        # and once the mountain has gone up: a whole group
const SNAG_WITHIN := 1.1             # metres short of an edge at which claws still find it
const SNAG_AGAIN := 8.0              # seconds before they will again
const KICK_WITHIN := 2.2             # thrown off something, how long you have to press LEAP and kick yourself back
const KICK_UP := 6.8
const KICK_SPEED := 11.5
const KICK_COOLDOWN := 8.0
const BUTT_HELP := 24.0              # degrees a butt turns towards somebody it nearly points at
const STREAM_FIRST := 75.0
const STREAM_EVERY := 26.0           # seconds with every way open in between
const STREAM_WARNS := 2.6            # rumble and glow before any comes
const STREAM_LASTS := 15.0
const STREAM_SPEED := 5.0            # you can outrun it
const STREAM_TWO := 0.2             # how often it takes two of the four at once; never more

# The eruption
const ERUPT_AT := 240.0
const ERUPT_LIT := 6                 # or as soon as anyone has this many groups
const ERUPT_WARNS := 3.5
const ERUPT_RISES := 38.0            # seconds from the foot to its highest
const ERUPT_TOP := 5.35              # below the ledge and the rim
const BOT_SHORT_CUT := 0.35          # share of bots bold enough for the short cut

# --- Infection ------------------------------------------------------------------
const INFECT_SEATS := 10
const INFECT_SECONDS := 240.0        # until the sun is up
const INFECT_HEAD_START := 5.0       # the first snake lies still this long
const INFECT_BACK_AFTER := 3.0       # eaten to snake
const INFECT_BACK_FROM := 12.0       # it comes up no nearer the living than this, if it can help it
# How a snake moves. A lizard runs at RUN_SPEED and sprints at SPRINT_SPEED
const SNAKE_CRAWL := 6.1
const SNAKE_BURST := 11.8
const SNAKE_BURST_SECONDS := 1.9
const SNAKE_BURST_REFILL := 7.5
const SNAKE_TURNS := 3.9             # radians a second when crawling
const SNAKE_TURNS_FAST := 2.7
const SNAKE_FIRST_FASTER := 1.05     # the first one, until there are this many
const SNAKE_FIRST_REACHES := 1.15
const SNAKE_FIRST_UNTIL := 3
# Its strike: hold to coil, let go to spring
const STRIKE_COILS := 0.55           # seconds to a full coil
const STRIKE_SPEED := [12.0, 18.0]   # tapped, and fully coiled
const STRIKE_SECONDS := 0.27
const STRIKE_REACH := 0.95
const STRIKE_STRETCHED := 1.0        # lying there after a miss
const STRIKE_COOLDOWN := 0.9
# Once it has hold
const SQUEEZE_SECONDS := 3.0         # alone
const SQUEEZE_TAPS := 9.0
const SQUEEZE_HARDER := 1.35         # times as many taps for every escape before
const SQUEEZE_PILED := 1.0           # with a second snake on: no fighting that
const SQUEEZE_SAFE := 2.0            # after getting out
const SQUEEZE_SHAKEN := 0.9          # the snake that lost its meal
const SQUEEZE_FEEDS := 0.9           # and the ones that did not
# Rescues
const RESCUE_REACH := 1.7
const RESCUE_STUNS := 1.5
const RESCUE_STUCK := 0.5
# What a snake sees is movement
const SENSE_CLOSE := 3.9             # two lizards long: always seen this near
const SENSE_OVER := 0.9              # dug in: only from right on top
const SENSE_FAR := 34.0              # a sprint shows this far off; the rest is a share of it
const HEAT_STILL := 0.03
const HEAT_WALK := 0.26
const HEAT_RUN := 0.60
const HEAT_FADES := 0.9              # a second
const FLARE_SAND := [0.75, 2.4]      # how bright, and how long: sand thrown up
const FLARE_BONES := [1.0, 4.5]      # a stack of bones coming down
const HEART_AFTER := 9.0                # seconds in one place, still or dug in, before a lizard's heart gives it away
const HEART_EVERY := 3.0                # then a beat this often that snakes can see
const HEART_SHOWS := .85                # how brightly
const HEART_CARRIES := 20.0            # seconds in one place before the beats carry over walls
const HEART_ROOM := 2.5                 # metres it has to move to settle again
const STACK_BACK_AFTER := 25.0
# Holes
const HOLE_REACH := 1.5
const HOLE_TRAVEL := 2.0             # the way out hisses for all of it
const HOLE_CHOOSE := 5.0             # then it goes where it is pointing
const HOLE_FELT := 11.0              # lizards this near feel something coming up
const LID_SECONDS := 2.0
const LID_BREAKS := 5.0
const LID_BACK_AFTER := 12.0
# The last minute: [seconds before sunrise, how far from the middle still holds]
const CAVE_RINGS := [[60.0, 27.0], [40.0, 20.0], [20.0, 13.0]]
const CAVE_WARNS := 6.0
# Bots
const BOT_FREEZES := 0.55
const BOT_RESCUES := 0.55
const BOT_BLOCKS := 0.35
const BOT_BETRAYS := 0.20
const BOT_SIDESTEPS := 0.55          # how often a good one jumps clear of a strike
const BOT_BORED := 5.0               # a snake that has seen nothing this long looks for a hole

# --- Weather -----------------------------------------------------------------
# heard: how far off you are noticed. hawks: attacks at once. snakes: how far they see. tires: what
# a sprint costs. rests: how fast you get it back. wind: push in the open, metres a second each second.
# falls: what comes down; every: seconds between them with 100 lizards out (fewer lizards, fewer of them);
# near: seconds between those meant for a real player's surroundings; warns: how long the shadow shows first.
const WEATHER := {
	CLEAR = {},
	STORM = {heard = .80, hawks = .25, snakes = .72, wind = 15.0, falls = {kind = "HAIL", every = .15, near = 1.7, warns = 1.35, kills = .95, throws = 3.6, hurts = .34, power = .95, spread = 11.0}},
	THUNDER = {heard = .75, hawks = .50, snakes = .75, wind = 6.0, falls = {kind = "BOLT", every = .8, near = 9.0, warns = 1.7, kills = 1.4, throws = 5.0, hurts = .45, power = 1.2, spread = 9.0}},
	DUST = {heard = .84, hawks = .80, snakes = .95, wind = 17.0},
	FOG = {heard = .78, hawks = .80, snakes = .90},
	HEAT = {hawks = 1.10, snakes = 1.10, tires = 1.30, rests = .80},
	EMBERS = {heard = .95, falls = {kind = "EMBER", every = .25, near = 5.0, warns = 1.5, kills = .9, throws = 4.0, hurts = .30, power = 1.1, spread = 12.0}},
	ERUPTION = {heard = .95, falls = {kind = "EMBER", every = .13, near = 4.5, warns = 1.6, kills = .85, throws = 3.4, hurts = .25, power = .8, spread = 6.0}}}
const WEATHER_FROM := 5.0            # seconds before anything falls
const WEATHER_MISSES_BY := 2.6       # but at least this far from where they are heading
const WIND_IN_THE_AIR := 1.7         # times the push once your feet are off the ground
const WIND_ON_A_BIRD := 0.17         # share of it that carries a hawk somebody is flying
