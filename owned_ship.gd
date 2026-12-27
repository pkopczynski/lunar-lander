class_name OwnedShip
extends RefCounted
# An Owned ship: one ship the player owns. Its Ship type, its automatic name (the type plus a
# per-type number, "SPARROW 1"), its fuel in tank (in kg), its Condition (1.0 is 100%; no effect
# on flight) and its fitted upgrades (`upgrades`, in the order fitted; a Wreck keeps them all).
#
# Its effective numbers (`dry_mass()`, `maximum_weight()`, `tank()`, `thrust()`, `burn_rate()`,
# `turn_rate()`, `full_tank_cargo()`) are what the Lander flies: its Ship type's with every fitted
# upgrade's factors and dry-mass change, so read a ship's numbers through these, never from its type.
# Dry mass never drops below `DRY_MASS_FLOOR` of its type's. Seats and the maximum capacity are the
# type's alone. `hull_color()` is its paint's colour, or the bare hull's.
#
# Fitting: each upgrade fits at most once (`has_fitted()`, a lower tier of a fitted line counting as
# fitted), and `fitted_after(upgrade)` is the list once that upgrade is fitted: the tier below it in
# its line goes (one tier per line) and so does everything it REPLACES (`replaced_by()`, paid its
# `line_refund()` first). `fitted_without(upgrade)` is the list once a fitted upgrade is removed: its
# line steps back to the tier below. The Hangar sets either list through `refit()` (`Hangar.fit()`,
# `remove()`); `with_upgrade(upgrade)` and `without_upgrade(upgrade)` are throwaway copies, for
# showing what buying or removing it would change.
#
# Wear: `wear` holds each fitted tier's `Wear` (every tier of a fitted line, `fitted_tiers()`; one
# without an entry is unworn): seconds flown, added by `wear_for()` while the ship in service is
# Flying, and wrecks, added by `wear_by_wreck()`. `refit()` drops the wear of tiers no longer fitted.
# A tier's removal refund (`removal_refund(tier)`) is its step price × `refund_share(tier)`: 75%
# unflown, 1 point less per whole minute flown down to 25%, 10 points less per wreck down to 0%.
# Only money from it is ever shown, never the wear.
#
# Its value (`value()`: its Ship type's price plus what every fitted upgrade cost, all tiers of its
# line, unchanged by wear; a replaced or removed upgrade no longer counts), the repair cost of its
# missing Condition at a place (`repair_cost(place)`: missing share × its type's repair rate × value
# × the place markup; at the station when the place is null),
# whether it's a Wreck (`is_wreck()`, Condition 0%), the fee for its Recovery after a crash
# (`recovery_fee()`: `RECOVERY_FEE_SHARE` of its type's price) and what selling it pays (`sale_price()`:
# `SALE_SHARE` of its type's price plus every fitted tier's removal refund (`upgrade_refunds()`) less
# the repair cost, never below €0; the fuel in its tank earns nothing).
#
# Its parachute: `has_parachute()` (the LANDING PARACHUTE fitted) and `parachute_packed`. Any opening
# uses the pack (`use_parachute()`), and a used parachute does nothing until a Parachute repack
# (`repack()`, at `repack_price()`: `REPACK_SHARE` of its parachute's price for its Ship type). A
# parachute comes packed when fitted, so removing a used one and fitting it again repacks it at the
# upgrade's price; whether it's packed never changes its removal refund or value.
#
# Fuel is kept in kg (it's mass) and shown in litres, `KG_PER_LITRE` to the litre. Its price per
# litre at a place (`fuel_price(place)`, in cents) is `FUEL_PRICE_CENTS` × the place markup × its
# type's fuel multiplier, rounded to the cent (the station when the place is null, a pad's Workshop
# otherwise: `Location.markup`); `fuel_cost(kg, place)` is that many litres at that price, in whole
# euros, for buying. Fuel sold back fetches the buy-back price (`buy_back_price(place)`,
# `buy_back_value(kg, place)`): the station's price at the station, and `PAD_BUY_BACK_SHARE` of the
# station's price × the fuel multiplier on a pad, with no place markup (`buy_back_share(place)`). A
# place is a `Location` (its pad) or null (the station). `fuel_cap(contract_load)` is the most fuel it may hold with that Contract load
# aboard on top of `carried_mass()`.
#
# Its Goods (`goods`: Crates per Commodity; `crates(commodity)`, `crates_aboard()`) are what it
# carries itself, its own part of the Load (`carried_mass()`, `Commodity.CRATE_MASS` a Crate): they
# stay aboard whatever happens to the Contracts (Unloading, cancelling, a free flight, Stranded) until
# sold. They count toward the fuel cap and the full-Tank cargo, and the Lander adds them to the
# Contract load; `capacity_left()` is the maximum capacity less them, and `room_for(contract_cargo,
# contract_load)` how many more Crates fit under the maximum capacity and the Maximum weight (fuel
# not counted: a purchase may push the fuel past the fuel cap). The `with_upgrade()` and
# `without_upgrade()` copies carry them over, so a preview's fuel cap counts them. A ship holding
# Goods can't be sold: they're sold or moved to another owned ship first (a Transfer).
#
# Crate condition: each Delicate or Fragile Crate's, 1.0 (intact, as bought) down to 0 (lost);
# `damaged` holds the conditions below 1.0 per Commodity, worst first, the rest being intact.
# `conditions(commodity)` lists every Crate's, worst first, and `damaged_crates(commodity)` only the
# damaged ones'. `add_crates()` takes sold Crates off the worst first; `take_crates()` (the worst
# first), `take_best_crates()` (the best first, for Confiscation) and `put_crates()` move Crates with their conditions. `wear_goods(loss)` wears each Delicate or Fragile
# Crate by the loss × its Fragility and drops those worn to 0%, and `lose_goods()` (a crash) drops
# them all; each returns how many were lost. Nothing restores a Crate's condition.
#
# Owned ships belong to the Hangar: only its named operations create or change them (its Goods
# through `Hangar.load_goods()`, `transfer_goods()`, `wear_goods()`, `confiscate_goods()` and `wreck()`). The exceptions are the ship in service's fuel in tank, which the
# Lander burns, and its Condition, which the Lander wears down on each hit (ADR 0009). The Lander only reports
# opening the parachute (its `parachute_used`); the Hangar uses the pack.

# Selling a ship pays this share of its Ship type's price, plus its upgrades' removal refunds, less
# its repair cost.
const SALE_SHARE := 0.5
# A removal refund is the price paid × a share: REFUND_SHARE unflown, less WEAR_PER_MINUTE for each
# whole minute flown down to REFUND_FLOOR, less WEAR_PER_WRECK for each wrecking crash down to 0.
const REFUND_SHARE := 0.75
const WEAR_PER_MINUTE := 0.01
const REFUND_FLOOR := 0.25
const WEAR_PER_WRECK := 0.1
# A Parachute repack costs this share of the ship's parachute price.
const REPACK_SHARE := 0.1
# Recovery after a crash costs this share of its Ship type's price (upgrades not counted).
const RECOVERY_FEE_SHARE := 0.05
# Fuel's density, everywhere.
const KG_PER_LITRE := 0.8
# A litre of fuel at the station for a ship type whose fuel multiplier is 1, in cents.
const FUEL_PRICE_CENTS := 60
# A pad's Workshop buys fuel back at this share of the station's price (no place markup).
const PAD_BUY_BACK_SHARE := 0.9
# A Crate worn to this Crate condition or below is lost (0%, give or take rounding).
const CRATE_LOST_BELOW := 0.0001
# Upgrades never take dry mass below this share of the Ship type's.
const DRY_MASS_FLOOR := 0.7
# The hull's colour without paint.
const BARE_HULL := Color(0.9, 0.9, 0.95)

var ship_type: ShipType
var name: String
var fuel: float
var condition := 1.0
var upgrades: Array[Upgrade] = []
# Each fitted tier's wear since it was fitted (every tier of a fitted line, not only the top one);
# a tier without an entry is unworn.
var wear: Dictionary[Upgrade, Wear] = {}
# Whether its parachute is ready to open; true while none is fitted, so one comes packed when fitted.
var parachute_packed := true
# Crates of each Commodity aboard; a Commodity with none has no entry.
var goods: Dictionary[Commodity, int] = {}
# The Crate condition of each damaged Crate (below 1.0) of a Commodity aboard, worst first; the rest
# of its Crates are intact. A Commodity with none damaged has no entry.
var damaged: Dictionary[Commodity, Array] = {}


# A fitted tier's wear: the seconds the ship flew in service with it fitted, and its wrecking crashes.
class Wear:
	var seconds_flown := 0.0
	var wrecks := 0


func _init(type: ShipType, number: int) -> void:
	ship_type = type
	name = "%s %d" % [type.name.to_upper(), number]
	fuel = tank()


func dry_mass() -> float:
	var mass := ship_type.default_dry_mass
	for upgrade in upgrades:
		mass += upgrade.dry_mass_change(ship_type)
	return maxf(mass, ship_type.default_dry_mass * DRY_MASS_FLOOR)


func maximum_weight() -> float:
	return ship_type.maximum_weight


func tank() -> float:
	return ship_type.tank * upgrade_factor(&"tank_factor")


# Thrust acceleration in px/s² at the reference mass.
func thrust() -> float:
	return ship_type.thrust * upgrade_factor(&"thrust_factor")


# Fuel burn in kg/s at the reference mass.
func burn_rate() -> float:
	return ship_type.burn_rate * upgrade_factor(&"burn_factor")


# The product of one of the fitted upgrades' factors (`Upgrade.tank_factor`…).
func upgrade_factor(factor: StringName) -> float:
	var product := 1.0
	for upgrade in upgrades:
		product *= upgrade.get(factor)
	return product


# Rad/s.
func turn_rate() -> float:
	return ship_type.turn_rate


# The full-Tank cargo: the cargo that, with these passengers and what the ship carries itself
# aboard, still leaves room for a full Tank under the Maximum weight, never above what the maximum
# capacity has left.
func full_tank_cargo(passengers := 0) -> float:
	return clampf(maximum_weight() - dry_mass() - tank() - carried_mass()
		- passengers * TransportOffer.PASSENGER_MASS, 0.0, capacity_left())


# The fuel cap: a full Tank, or less if this Contract load and what the ship carries itself would
# push it past its Maximum weight.
func fuel_cap(contract_load := 0.0) -> float:
	return clampf(maximum_weight() - dry_mass() - carried_mass() - contract_load, 0.0, tank())


# The mass the ship carries itself, in kg: its Goods, its own part of the Load, which no Contract
# settles or clears.
func carried_mass() -> float:
	return crates_aboard() * Commodity.CRATE_MASS


func crates(commodity: Commodity) -> int:
	return goods.get(commodity, 0)


# Crates of every Commodity aboard.
func crates_aboard() -> int:
	var total := 0
	for commodity: Commodity in goods:
		total += goods[commodity]
	return total


# Crates bought (above 0, all at this Crate condition) or sold (below 0, the worst first) of a
# Commodity; none left leaves no entry.
func add_crates(commodity: Commodity, count: int, condition_each := 1.0) -> void:
	if count < 0:
		take_crates(commodity, -count)
		return
	var conditions: Array[float] = []
	for i in count:
		conditions.append(condition_each)
	put_crates(commodity, conditions)


# Takes this many Crates of a Commodity off, the worst first, and returns their Crate conditions.
func take_crates(commodity: Commodity, count: int) -> Array[float]:
	assert(count <= crates(commodity), "a ship can't hold fewer than 0 Crates")
	var taken: Array[float] = []
	taken.assign(conditions(commodity).slice(0, count))
	set_conditions(commodity, conditions(commodity).slice(count))
	return taken


# Takes this many Crates of a Commodity off, the best first (as Confiscation takes them), and returns
# their Crate conditions, the worst first.
func take_best_crates(commodity: Commodity, count: int) -> Array[float]:
	assert(count <= crates(commodity), "a ship can't hold fewer than 0 Crates")
	var kept := crates(commodity) - count
	var taken: Array[float] = []
	taken.assign(conditions(commodity).slice(kept))
	set_conditions(commodity, conditions(commodity).slice(0, kept))
	return taken


# Puts Crates of a Commodity aboard, one per Crate condition.
func put_crates(commodity: Commodity, added: Array[float]) -> void:
	var all := conditions(commodity)
	all.append_array(added)
	set_conditions(commodity, all)


# The Crate condition of every Crate of a Commodity aboard, the worst first (1.0 for an intact one).
func conditions(commodity: Commodity) -> Array[float]:
	var all: Array[float] = []
	all.assign(damaged.get(commodity, []))
	for i in crates(commodity) - all.size():
		all.append(1.0)
	return all


# The Crate conditions of the damaged Crates of a Commodity aboard, the worst first.
func damaged_crates(commodity: Commodity) -> Array[float]:
	var worn: Array[float] = []
	worn.assign(damaged.get(commodity, []))
	return worn


func set_conditions(commodity: Commodity, all: Array) -> void:
	var worn: Array[float] = []
	for condition_left: float in all:
		if condition_left < 1.0:
			worn.append(condition_left)
	worn.sort()
	if all.is_empty():
		goods.erase(commodity)
	else:
		goods[commodity] = all.size()
	if worn.is_empty():
		damaged.erase(commodity)
	else:
		damaged[commodity] = worn


# A hit or Hard landing took this share of Condition from the ship: each Delicate or Fragile Crate
# aboard loses it × its Fragility, and a Crate worn to 0% is lost. Returns the Crates lost.
func wear_goods(loss: float) -> int:
	var lost := 0
	for commodity: Commodity in goods.keys():
		var factor: int = Commodity.FRAGILITY_FACTORS[commodity.fragility]
		if factor == 0:
			continue
		var left: Array[float] = []
		for condition_left in conditions(commodity):
			var worn := condition_left - loss * factor
			if worn > CRATE_LOST_BELOW:
				left.append(worn)
			else:
				lost += 1
		set_conditions(commodity, left)
	return lost


# A crash: every Crate aboard is lost. Returns how many.
func lose_goods() -> int:
	var lost := crates_aboard()
	goods.clear()
	damaged.clear()
	return lost


# The Room: how many more Crates fit with this Contract cargo (under the maximum capacity) and this
# Contract load (under the Maximum weight) aboard, fuel not counted.
func room_for(contract_cargo: float, contract_load: float) -> int:
	var by_capacity := capacity_left() - contract_cargo
	var by_weight := maximum_weight() - dry_mass() - carried_mass() - contract_load
	return maxi(floori(minf(by_capacity, by_weight) / Commodity.CRATE_MASS), 0)


# What the maximum capacity has left for cargo once what the ship carries itself is aboard, in kg.
func capacity_left() -> float:
	return maxf(ship_type.cargo_capacity - carried_mass(), 0.0)


# Cents per litre of fuel at a place: a pad's Workshop, or the station (null).
func fuel_price(place: Location = null) -> int:
	return roundi(FUEL_PRICE_CENTS * Location.markup_at(place) * ship_type.fuel_multiplier)


# Euros this much fuel (kg) costs at a place.
func fuel_cost(kg: float, place: Location = null) -> int:
	return roundi(kg / KG_PER_LITRE * fuel_price(place) / 100.0)


# The share of the station's price a place buys fuel back at: all of it at the station, less on a pad.
static func buy_back_share(place: Location = null) -> float:
	return PAD_BUY_BACK_SHARE if place else 1.0


# Cents per litre a place pays for fuel sold back: the station's price × the buy-back share.
func buy_back_price(place: Location = null) -> int:
	return roundi(FUEL_PRICE_CENTS * buy_back_share(place) * ship_type.fuel_multiplier)


# Euros this much fuel (kg) sold back pays at a place.
func buy_back_value(kg: float, place: Location = null) -> int:
	return roundi(kg / KG_PER_LITRE * buy_back_price(place) / 100.0)


# Euros: its Ship type's price and what its fitted upgrades cost.
func value() -> int:
	var total := ship_type.price
	for upgrade in upgrades:
		total += upgrade.line_price(ship_type)
	return total


# Its paint's colour, or the bare hull's.
func hull_color() -> Color:
	for upgrade in upgrades:
		if upgrade.is_paint():
			return upgrade.paint
	return BARE_HULL


# Fitted already: the upgrade itself, or a higher tier of its line.
func has_fitted(upgrade: Upgrade) -> bool:
	for fitted in upgrades:
		if fitted.line == upgrade.line and fitted.tier >= upgrade.tier:
			return true
	return false


# The fitted upgrades once this one is fitted: without the tier below it and anything it replaces.
func fitted_after(upgrade: Upgrade) -> Array[Upgrade]:
	var after: Array[Upgrade] = upgrades.filter(func(fitted: Upgrade) -> bool:
		return fitted.line != upgrade.line and not fitted in replaced_by(upgrade))
	after.append(upgrade)
	return after


# The fitted upgrades this one would remove as it REPLACES them (not the tier below it).
func replaced_by(upgrade: Upgrade) -> Array[Upgrade]:
	return upgrades.filter(func(fitted: Upgrade) -> bool: return fitted.name in upgrade.replaces)


# A throwaway copy of this ship fitted with the upgrade, to show what buying it would change.
func with_upgrade(upgrade: Upgrade) -> OwnedShip:
	var copy := OwnedShip.new(ship_type, 0)
	copy.upgrades = fitted_after(upgrade)
	copy.goods = goods.duplicate()
	copy.damaged = damaged.duplicate(true)
	return copy


# A crashed ship: Condition 0%. It can't be put in service or fly until repaired.
func is_wreck() -> bool:
	return condition <= 0.0


# Euros Recovery costs after a crash: a share of its Ship type's price.
func recovery_fee() -> int:
	return roundi(ship_type.price * RECOVERY_FEE_SHARE)


# Euros to repair its missing Condition at a place: a pad's Workshop, or the station (null).
func repair_cost(place: Location = null) -> int:
	return roundi((1.0 - condition) * ship_type.repair_rate * value() * Location.markup_at(place))


# Euros selling it pays: a share of its Ship type's price plus every fitted tier's removal refund,
# less its repair cost, never below €0. Removing an upgrade first pays the same in all.
func sale_price() -> int:
	return maxi(roundi(ship_type.price * SALE_SHARE) + upgrade_refunds() - repair_cost(), 0)


# Every tier of every fitted line, the lower tiers first in each line.
func fitted_tiers() -> Array[Upgrade]:
	var tiers: Array[Upgrade] = []
	for upgrade in upgrades:
		tiers.append_array(upgrade.tiers_up_to())
	return tiers


# The share of its price a fitted tier's removal refund pays, from its wear.
func refund_share(tier: Upgrade) -> float:
	var tier_wear: Wear = wear.get(tier, Wear.new())
	var minutes := floorf(tier_wear.seconds_flown / 60.0)
	var share := maxf(REFUND_SHARE - minutes * WEAR_PER_MINUTE, REFUND_FLOOR) - tier_wear.wrecks * WEAR_PER_WRECK
	return maxf(share, 0.0)


# Euros removing this fitted tier pays: its step price × its share.
func removal_refund(tier: Upgrade) -> int:
	return roundi(tier.price(ship_type) * refund_share(tier))


# Euros removing a whole fitted line pays, as when it's replaced: every tier's removal refund up to this one.
func line_refund(upgrade: Upgrade) -> int:
	return refunds_of(upgrade.tiers_up_to())


# Euros all the fitted tiers' removal refunds add up to.
func upgrade_refunds() -> int:
	return refunds_of(fitted_tiers())


# Euros buying this upgrade pays back for the fitted ones it REPLACES: each whole line's refund.
func replaced_refund(upgrade: Upgrade) -> int:
	var total := 0
	for fitted in replaced_by(upgrade):
		total += line_refund(fitted)
	return total


func refunds_of(tiers: Array[Upgrade]) -> int:
	var total := 0
	for tier in tiers:
		total += removal_refund(tier)
	return total


# Removable: the fitted tier of its line (a tier below it waits for that one to come off first).
func is_removable(upgrade: Upgrade) -> bool:
	return upgrade in upgrades


# The fitted tier of this upgrade's line, or null.
func fitted_tier_of(upgrade: Upgrade) -> Upgrade:
	for fitted in upgrades:
		if fitted.line == upgrade.line:
			return fitted
	return null


# The fitted upgrades once this fitted one is removed: its line steps back to the tier below.
func fitted_without(upgrade: Upgrade) -> Array[Upgrade]:
	var after: Array[Upgrade] = upgrades.duplicate()
	var at := after.find(upgrade)
	if upgrade.previous_tier():
		after[at] = upgrade.previous_tier()
	else:
		after.remove_at(at)
	return after


# A throwaway copy of this ship without the fitted upgrade, to show what removing it would change.
func without_upgrade(upgrade: Upgrade) -> OwnedShip:
	var copy := OwnedShip.new(ship_type, 0)
	copy.upgrades = fitted_without(upgrade)
	copy.goods = goods.duplicate()
	copy.damaged = damaged.duplicate(true)
	return copy


# Sets the fitted upgrades; a tier no longer fitted loses its wear, a newly fitted one starts unworn.
# A parachute removed is packed again when it's next fitted.
func refit(fitted: Array[Upgrade]) -> void:
	upgrades = fitted
	if not has_parachute():
		parachute_packed = true
	var tiers := fitted_tiers()
	for tier: Upgrade in wear.keys():
		if not tier in tiers:
			wear.erase(tier)


# Wears every fitted tier for seconds flown in service.
func wear_for(seconds: float) -> void:
	for tier in fitted_tiers():
		wear_of(tier).seconds_flown += seconds


# A wrecking crash wears every tier fitted at that moment.
func wear_by_wreck() -> void:
	for tier in fitted_tiers():
		wear_of(tier).wrecks += 1


# A fitted tier's wear, starting it unworn the first time.
func wear_of(tier: Upgrade) -> Wear:
	if not wear.has(tier):
		wear[tier] = Wear.new()
	return wear[tier]


func has_parachute() -> bool:
	return has_fitted(Upgrade.LANDING_PARACHUTE)


# A fitted parachute that is packed: the only kind that opens.
func parachute_ready() -> bool:
	return has_parachute() and parachute_packed


# An opening (opened, torn or cut away) uses the pack.
func use_parachute() -> void:
	parachute_packed = false


func repack() -> void:
	parachute_packed = true


# Euros its parachute costs for its Ship type, fitted or not.
func parachute_price() -> int:
	return Upgrade.LANDING_PARACHUTE.price(ship_type)


# Euros a Parachute repack costs: a share of its parachute's price.
func repack_price() -> int:
	return roundi(parachute_price() * REPACK_SHARE)
