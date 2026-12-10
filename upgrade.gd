class_name Upgrade
extends RefCounted
# The upgrade table: every Upgrade an owned ship can be fitted with, read-only data like
# `ShipType.ALL` (ADR 0003). `Upgrade.ALL` lists them in the UPGRADES screen's order, grouped by
# category.
#
# Each has a name, a category (`Category`, display-only: FLIGHT AIDS, CAPACITY, FEATURE UNLOCKS,
# PAINT) and an optional sub-heading (display-only, as FUEL SYSTEM), a line and its tier in it (a
# one-tier upgrade is a one-tier line), the Ship types it fits (`fits_type()`), its base price (`price(type)`
# is that × the Ship type's upgrade multiplier, the step up from the tier below), its dry-mass change
# as a share of the Ship type's dry mass (`dry_mass_change(type)`), what it does to the ship's numbers
# (`tank_factor`, `burn_factor`, `thrust_factor`, each 1 when it leaves that alone), a flight-aid jet's
# thrust and burn as shares of the main engine's (`jet_thrust_share`, `jet_burn_share`, 0 for none; the
# Lander fires the jet) or its colour
# (`paint`, a paint's), the effect and CONTROL lines the UPGRADES screen shows, the upgrades it
# REPLACES (by name: removed, for their removal refund, when it's fitted) and an optional UNLOCKS
# feature. The rules for fitting, wearing and removing them are `OwnedShip`'s; this table only describes them.
#
# Named like constants, as `ShipType`'s are: never reassign them (tests may append a temporary entry
# to `ALL` and remove it again).

enum Category { FLIGHT_AIDS, CAPACITY, FEATURE_UNLOCKS, PAINT }

const CATEGORY_NAMES := {Category.FLIGHT_AIDS: "FLIGHT AIDS", Category.CAPACITY: "CAPACITY",
	Category.FEATURE_UNLOCKS: "FEATURE UNLOCKS", Category.PAINT: "PAINT"}
# A paint's price and colours.
const PAINT_PRICE := 10000
const PAINTS := {"RED PAINT": Color(0.95, 0.3, 0.25), "BLUE PAINT": Color(0.35, 0.55, 1.0),
	"YELLOW PAINT": Color(1.0, 0.85, 0.25)}

var name: String
var category: Category
# Display-only, under the category heading; "" for none.
var sub_heading := ""
# The line it is a tier of (its own name for a one-tier upgrade), and its tier, from 1.
var line: String
var tier := 1
# The Ship types it fits; empty for every one (`fits_type()`). The table can't list ShipType.ALL
# itself: its statics may not be built yet when this table's are.
var fits: Array[ShipType] = []
# Euros for the Sparrow (whose upgrade multiplier is 1): the step up from the tier below.
var base_price: int
# Dry mass added (or taken, below 0) as a share of the Ship type's dry mass.
var dry_mass_share := 0.0
var tank_factor := 1.0
var burn_factor := 1.0
var thrust_factor := 1.0
# A flight-aid jet's thrust and burn as shares of the main engine's; 0 for an upgrade without one.
# Its burn share is well above its thrust share, so a push from a jet always costs more fuel than the
# same push from the main engine, even braking at the main engine's highest burn.
var jet_thrust_share := 0.0
var jet_burn_share := 0.0
# A paint's colour; transparent for any other upgrade.
var paint := Color(0, 0, 0, 0)
# The effect line and the CONTROL line ("" for none) on the UPGRADES screen.
var effect: String
var control := ""
# Names of the upgrades it removes, paying their removal refund, when it's fitted.
var replaces: Array[String] = []
# The feature it unlocks, "" for none.
var unlocks := ""

static var LANDING_PARACHUTE := made("LANDING PARACHUTE", Category.FLIGHT_AIDS, 60000, 0.03,
	"SLOWS THE FALL IN AIR TO ABOUT 70 PX/S")
static var SIDE_THRUSTERS := made_jet("SIDE THRUSTERS", 75000, "SIDEWAYS", 0.1, 0.3)
static var REVERSE_THRUST := made_jet("REVERSE THRUST", 60000, "REVERSE", 0.2, 0.5)
static var STRONGER_ENGINE := made("STRONGER ENGINE", Category.FLIGHT_AIDS, 100000, 0.04, "THRUST ×1.25   BURN ×1.25")
static var LARGER_TANK := made("LARGER TANK", Category.CAPACITY, 50000, 0.03, "TANK ×1.5")
static var FUEL_EFFICIENT_ENGINE := made("FUEL-EFFICIENT ENGINE", Category.CAPACITY, 75000, 0.02, "BURN ×0.8")
static var MODERN_FUEL_SYSTEM := made("MODERN FUEL SYSTEM", Category.CAPACITY, 150000, 0.03, "BURN ×0.6")
static var ALL: Array[Upgrade] = table()


static func table() -> Array[Upgrade]:
	LANDING_PARACHUTE.control = "SPACE OPENS, AGAIN CUTS AWAY"
	SIDE_THRUSTERS.control = "A PUSHES RIGHT, D LEFT"
	REVERSE_THRUST.control = "DOWN"
	STRONGER_ENGINE.thrust_factor = 1.25
	STRONGER_ENGINE.burn_factor = 1.25
	LARGER_TANK.tank_factor = 1.5
	FUEL_EFFICIENT_ENGINE.burn_factor = 0.8
	FUEL_EFFICIENT_ENGINE.sub_heading = "FUEL SYSTEM"
	MODERN_FUEL_SYSTEM.burn_factor = 0.6
	MODERN_FUEL_SYSTEM.sub_heading = "FUEL SYSTEM"
	MODERN_FUEL_SYSTEM.replaces = [FUEL_EFFICIENT_ENGINE.name]
	var all: Array[Upgrade] = [STRONGER_ENGINE, LANDING_PARACHUTE, SIDE_THRUSTERS, REVERSE_THRUST,
		LARGER_TANK, FUEL_EFFICIENT_ENGINE, MODERN_FUEL_SYSTEM]
	# Each paint replaces every other paint.
	for paint_name: String in PAINTS:
		var paint := made(paint_name, Category.PAINT, PAINT_PRICE, 0.0, "PAINTS THE HULL " + paint_name.trim_suffix(" PAINT"))
		paint.paint = PAINTS[paint_name]
		for other: String in PAINTS:
			if other != paint_name:
				paint.replaces.append(other)
		all.append(paint)
	return all


static func made(upgrade_name: String, upgrade_category: Category, price_for_sparrow: int, mass_share: float,
		effect_text: String) -> Upgrade:
	var upgrade := Upgrade.new()
	upgrade.name = upgrade_name
	upgrade.category = upgrade_category
	upgrade.line = upgrade_name
	upgrade.base_price = price_for_sparrow
	upgrade.dry_mass_share = mass_share
	upgrade.effect = effect_text
	return upgrade


# A flight-aid jet: 3% of the dry mass, pushing at `thrust_share` of the main engine and burning at
# `burn_share` of it.
static func made_jet(upgrade_name: String, price_for_sparrow: int, thrust_name: String, thrust_share: float,
		burn_share: float) -> Upgrade:
	var upgrade := made(upgrade_name, Category.FLIGHT_AIDS, price_for_sparrow, 0.03,
		"%s THRUST ×%s   BURN ×%s" % [thrust_name, thrust_share, burn_share])
	upgrade.jet_thrust_share = thrust_share
	upgrade.jet_burn_share = burn_share
	return upgrade


func fits_type(type: ShipType) -> bool:
	return fits.is_empty() or type in fits


# Euros for this Ship type: the base price × its upgrade multiplier.
func price(type: ShipType) -> int:
	return roundi(base_price * type.upgrade_multiplier)


# Euros paid for this tier on this Ship type: its price and every tier's below it.
func line_price(type: ShipType) -> int:
	var total := price(type)
	var below := previous_tier()
	if below:
		total += below.line_price(type)
	return total


# Kg of dry mass it adds to (or takes off) a ship of this Ship type.
func dry_mass_change(type: ShipType) -> float:
	return roundf(type.default_dry_mass * dry_mass_share)


func category_name() -> String:
	return CATEGORY_NAMES[category]


func is_paint() -> bool:
	return category == Category.PAINT


# This tier and every one below it in its line, the first tier first.
func tiers_up_to() -> Array[Upgrade]:
	var tiers: Array[Upgrade] = []
	var tier := self
	while tier:
		tiers.push_front(tier)
		tier = tier.previous_tier()
	return tiers


# The tier below it in its line, or null for a first tier.
func previous_tier() -> Upgrade:
	for upgrade in ALL:
		if upgrade.line == line and upgrade.tier == tier - 1:
			return upgrade
	return null
