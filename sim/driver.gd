class_name Driver extends RefCounted
## Who is in control of an animal. All a driver may do is fill in its `input`;
## what the animal can do with that is up to its body (MatchSim._move for a
## lizard, a PredBody for a predator). An animal with no driver waits for somebody
## outside to fill the input in: the person holding this phone or, later, one
## at the other end of a connection.

func think(_sim: MatchSim, _animal: RefCounted) -> void: pass

## Every lizard nobody is playing. What it has on its mind is kept on the lizard.
class LizardBot extends Driver:
	func think(sim: MatchSim, animal: RefCounted) -> void: sim._brain(animal)

static var lizard := LizardBot.new()
