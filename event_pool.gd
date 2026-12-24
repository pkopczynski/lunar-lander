class_name EventPool
extends RefCounted
# The Event pool: every Market event that can happen on the planet, hand-written, pure data like
# `Commodity`. Each entry (`EventPool.Entry`) has a headline (its News, and its name: `named()` finds
# one by it), 0–3 Effects (`EventPool.Effect`: a Place, or every Place, a Commodity and the peak
# factor its price is pushed to), a weight for the draw (0 for a Follow-up-only entry, never drawn)
# and at most one Follow-up (`EventPool.FollowUp`: the entry it may lead to, the chance and the delay
# from the event's start). An entry without Effects is a Rumour: it moves no prices. The Market fires
# entries and runs their curve; this table only describes them. Listed in `EventPool.ALL`, each
# drawable entry followed by its Follow-ups. Named like constants, as `Commodity`'s are: never
# reassign them. All peaks, chances, delays, weights and wording are placeholders for playtests.


# One price an entry moves: a Commodity at a Place (the station is `Market.STATION`, null) or at every
# Place, pushed to `peak` × its usual Middle price.
class Effect:
	var place: Location
	var everywhere := false
	var commodity: Commodity
	var peak: float

	func places() -> Array[Location]:
		return Market.places() if everywhere else [place] as Array[Location]

	func hits(at: Location, of: Commodity) -> bool:
		return of == commodity and (everywhere or at == place)

	# The Place and Commodity pairs it moves, as `Market.pair()` gives them.
	func pairs() -> Array[Vector2i]:
		var all: Array[Vector2i] = []
		for at in places():
			all.append(Market.pair(at, commodity))
		return all


# The entry an event may lead to, by its headline (a test checks each one names an entry): rolled at
# `chance` (0–1) once `delay` seconds of world time have passed since the event started.
class FollowUp:
	var entry: String
	var chance: float
	var delay: float


class Entry:
	var headline: String
	var effects: Array[Effect] = []
	# How likely the draw picks it, against the other drawable entries; 0: only ever a Follow-up.
	var weight := 0.0
	var follow_up: FollowUp

	func is_rumour() -> bool:
		return effects.is_empty()

	func drawable() -> bool:
		return weight > 0.0

	# Every Place and Commodity pair its Effects move.
	func pairs() -> Array[Vector2i]:
		var all: Array[Vector2i] = []
		for effect in effects:
			all.append_array(effect.pairs())
		return all


static var ALL: Array[Entry] = [
	entry("GREENHOUSE PESTS SPOTTED IN THE VALLEY", 1.0, [], then("VALLEY CROP BLIGHT", 0.5, 4.0)),
	entry("VALLEY CROP BLIGHT", 0.0, [at(Location.VALLEY, Commodity.FOOD, 2.5)],
		then("FOOD SHORTAGE IN METROPOLIS", 0.4, 8.0)),
	entry("FOOD SHORTAGE IN METROPOLIS", 0.0, [at(Location.METROPOLIS, Commodity.FOOD, 2.0)]),
	entry("BUMPER HARVEST IN THE VALLEY", 1.0, [at(Location.VALLEY, Commodity.FOOD, 0.5)]),
	entry("MINERS REPORT TREMORS", 1.0, [], then("CAVE-IN AT THE MINE", 0.6, 4.0)),
	entry("CAVE-IN AT THE MINE", 0.0,
		[at(Location.MINE, Commodity.ORE, 3.0), at(Location.MINE, Commodity.MEDICINE, 2.5)],
		then("MINE REOPENS", 0.7, 12.0)),
	entry("MINE REOPENS", 0.0, [at(Location.MINE, Commodity.ORE, 0.5)]),
	entry("ICE SEAM STRUCK AT THE MINE", 1.0, [at(Location.MINE, Commodity.WATER, 0.4)]),
	entry("RICH VEIN AT THE MINE", 1.0, [at(Location.MINE, Commodity.ORE, 0.4)]),
	entry("SMELTER CREWS REPORT FAULTS", 1.0, [], then("STATION SMELTER BREAKDOWN", 0.6, 4.0)),
	entry("STATION SMELTER BREAKDOWN", 0.0,
		[at(Market.STATION, Commodity.ALLOYS, 3.0), at(Market.STATION, Commodity.ORE, 0.5)],
		then("SMELTER BACK ONLINE", 0.6, 10.0)),
	entry("SMELTER BACK ONLINE", 0.0, [at(Market.STATION, Commodity.ORE, 2.0)]),
	entry("SMELTER OVERPRODUCTION", 1.0, [at(Market.STATION, Commodity.ALLOYS, 0.5)]),
	entry("CRACKS FOUND IN METROPOLIS RESERVOIR", 1.0, [], then("RESERVOIR LEAK IN METROPOLIS", 0.6, 3.0)),
	entry("RESERVOIR LEAK IN METROPOLIS", 0.0, [at(Location.METROPOLIS, Commodity.WATER, 3.0)]),
	entry("COUGHING REPORTED AT THE MINE", 1.0, [], then("FEVER AT THE MINE", 0.5, 4.0)),
	entry("FEVER AT THE MINE", 0.0, [at(Location.MINE, Commodity.MEDICINE, 4.0)],
		then("FEVER REACHES METROPOLIS", 0.5, 6.0)),
	entry("FEVER REACHES METROPOLIS", 0.0, [at(Location.METROPOLIS, Commodity.MEDICINE, 3.0)]),
	entry("MEDICAL SHIPMENT REACHES THE MINE", 1.0, [at(Location.MINE, Commodity.MEDICINE, 0.5)]),
	entry("BIOLAB CONTAMINATION IN THE VALLEY", 1.0, [at(Location.VALLEY, Commodity.MEDICINE, 3.0)]),
	entry("FAB WORKERS THREATEN STRIKE", 1.0, [], then("FAB STRIKE IN METROPOLIS", 0.5, 4.0)),
	entry("FAB STRIKE IN METROPOLIS", 0.0, [at(Location.METROPOLIS, Commodity.ELECTRONICS, 2.5)]),
	entry("NEW FAB LINE IN METROPOLIS", 1.0, [at(Location.METROPOLIS, Commodity.ELECTRONICS, 0.6)]),
	entry("METROPOLIS PLANS NEW DISTRICT", 1.0, [], then("CONSTRUCTION BOOM IN METROPOLIS", 0.7, 5.0)),
	entry("CONSTRUCTION BOOM IN METROPOLIS", 0.0, [at(Location.METROPOLIS, Commodity.ALLOYS, 2.5)]),
	entry("VALLEY IRRIGATION PROJECT", 1.0,
		[at(Location.VALLEY, Commodity.ALLOYS, 2.0), at(Location.VALLEY, Commodity.ELECTRONICS, 2.0)]),
	entry("SUNSPOT ACTIVITY RISING", 0.5, [], then("SOLAR STORM", 0.4, 3.0)),
	entry("SOLAR STORM", 0.0, [everywhere(Commodity.ELECTRONICS, 1.8)]),
	entry("SUPPLY FREIGHTER AT THE STATION", 1.0,
		[at(Market.STATION, Commodity.FOOD, 0.5), at(Market.STATION, Commodity.WATER, 0.5)]),
]


static func entry(headline: String, weight: float, effects: Array[Effect],
		follow_up: FollowUp = null) -> Entry:
	var made := Entry.new()
	made.headline = headline
	made.weight = weight
	made.effects = effects
	made.follow_up = follow_up
	return made


static func at(place: Location, commodity: Commodity, peak: float) -> Effect:
	var effect := Effect.new()
	effect.place = place
	effect.commodity = commodity
	effect.peak = peak
	return effect


static func everywhere(commodity: Commodity, peak: float) -> Effect:
	var effect := at(Market.STATION, commodity, peak)
	effect.everywhere = true
	return effect


# A Follow-up to the named entry, at this chance, this many minutes of world time after the start.
static func then(headline: String, chance: float, minutes: float) -> FollowUp:
	var follow_up := FollowUp.new()
	follow_up.entry = headline
	follow_up.chance = chance
	follow_up.delay = minutes * 60.0
	return follow_up


# The entry with this headline, or null.
static func named(headline: String) -> Entry:
	for each in ALL:
		if each.headline == headline:
			return each
	return null
