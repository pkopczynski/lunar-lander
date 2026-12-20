class_name Commodity
extends RefCounted
# The Commodity table: the six kinds of Goods traded at every Place's Market, pure data like
# `ShipType` and `Upgrade`. Each has a name, a Base price per Crate (100 kg), a Value tier, a
# Volatility (its Wander band, a share of the price either way), a Fragility (how many times the
# ship's Condition loss its Crates take) and its role at each Place (`roles`, indexed as
# `Market.places()`: the station, then the Valley, Mine and Metropolis pads). Roles are fixed for the
# Career. Listed in `Commodity.ALL` from the cheapest Base price up, as the Market lists them. Named
# like constants, as `ShipType`'s are: never reassign them. All numbers are placeholders for playtests.

enum Role { NEUTRAL, PRODUCER, CONSUMER }
enum Tier { BULK, STAPLE, PRECIOUS }
enum Volatility { STEADY, MODERATE, SWINGY }
enum Fragility { STURDY, DELICATE, FRAGILE }

# How far a Volatility lets the Wander take the price either way.
const WANDER_BANDS := {Volatility.STEADY: 0.05, Volatility.MODERATE: 0.12, Volatility.SWINGY: 0.25}
# How many times the ship's Condition loss a Crate of each Fragility takes.
const FRAGILITY_FACTORS := {Fragility.STURDY: 0, Fragility.DELICATE: 1, Fragility.FRAGILE: 2}
# Each Fragility's name as the Market reads it out (it draws an icon); none for Sturdy.
const FRAGILITY_NAMES := {Fragility.STURDY: "", Fragility.DELICATE: "DELICATE", Fragility.FRAGILE: "FRAGILE"}
const CRATE_MASS := 100.0

const N := Role.NEUTRAL
const P := Role.PRODUCER
const C := Role.CONSUMER

var name: String
# Euros per Crate, before the Place's role and the market's movements.
var base_price: int
var tier: Tier
var volatility: Volatility
var fragility: Fragility
# Per Place, in `Market.places()` order: station, Valley, Mine, Metropolis.
var roles: Array[Role] = []

static var WATER := made("WATER", 900, Tier.BULK, Volatility.STEADY, Fragility.STURDY, [C, N, P, C])
static var ORE := made("ORE", 1200, Tier.BULK, Volatility.MODERATE, Fragility.STURDY, [C, N, P, N])
static var FOOD := made("FOOD", 2400, Tier.STAPLE, Volatility.STEADY, Fragility.DELICATE, [N, P, C, C])
static var ALLOYS := made("ALLOYS", 3000, Tier.STAPLE, Volatility.MODERATE, Fragility.STURDY, [P, C, N, C])
static var MEDICINE := made("MEDICINE", 6600, Tier.PRECIOUS, Volatility.SWINGY, Fragility.FRAGILE, [N, P, C, N])
static var ELECTRONICS := made("ELECTRONICS", 7500, Tier.PRECIOUS, Volatility.SWINGY, Fragility.FRAGILE, [C, C, C, P])
static var ALL: Array[Commodity] = [WATER, ORE, FOOD, ALLOYS, MEDICINE, ELECTRONICS]


static func made(commodity_name: String, price: int, value_tier: Tier, commodity_volatility: Volatility,
		commodity_fragility: Fragility, place_roles: Array[Role]) -> Commodity:
	var commodity := Commodity.new()
	commodity.name = commodity_name
	commodity.base_price = price
	commodity.tier = value_tier
	commodity.volatility = commodity_volatility
	commodity.fragility = commodity_fragility
	commodity.roles = place_roles
	return commodity


func fragility_name() -> String:
	return FRAGILITY_NAMES[fragility]
