class_name Transaction
extends RefCounted
# A Transaction: one line in the Bank account, for anything that changed the balance, in euros.
# A settled Contract (delivered, `cancelled` for its fee or `failed` in a crash for its failure fee;
# made by `TransportOffer.settlement()`, `cancellation()` and `failure()`), a ship purchase or sale
# (`ship_purchase()`, `ship_sale()`), an upgrade (`upgrade()`, `UPGRADE — SPARROW 1`), an upgrade's
# removal refund (`upgrade_removal()`, `UPGRADE REMOVED — SPARROW 1`, when removed or replaced), a
# recovery fee (`recovery()`), a repair (`repair()`, `REPAIR  MINE`), a Parachute repack (`repack()`,
# `PARACHUTE REPACK — SPARROW 1`), fuel bought or sold back (`fuel()`, `FUEL  STATION  2 000 L`, or `-2 000 L` sold back), a deal in Goods
# (`goods()`, `GOODS  STATION  BUY 24 ALLOYS` or `SELL 3 ELECTRONICS`, naming the owned ship and the Place), or a Tester adjustment
# (`tester_adjustment()`, `TESTER`, made by the Tester panel; its row has no kind), or a Confiscation lot
# (`confiscation()`, `CONFISCATED  SIDE THRUSTERS (MULE 2)` or `CONFISCATED  MULE 2`, or `confiscated_goods()`,
# `CONFISCATED  12 CRATES ORE`, naming the Place; `lot()`, worth `value` before the Confiscation share; `lot_kind()` tells Goods, upgrade and ship lots apart), each but the Tester adjustment naming the
# owned ship in its details (the row of a repair, fuel or Goods names the place instead). A repair and fuel name their place: the station, or the pad whose Workshop sold them,
# with its place markup in the details when it isn't 1. `label()`, `kind_label()` and `detail_pairs()` are how its row and open details read; `delivered()` is a Contract that reached its destination.

enum Kind { CONTRACT, SHIP_PURCHASE, SHIP_SALE, UPGRADE, UPGRADE_REMOVAL, RECOVERY, REPAIR, REPACK, FUEL, TESTER_ADJUSTMENT, GOODS,
	CONFISCATION }
# What a Confiscation lot took (`lot_kind()`): Crates of Goods, a fitted upgrade, or a ship.
enum Lot { GOODS, UPGRADE, SHIP }

const KIND_SHIP := "SHIP"
const CANCELLED_LABEL := "CANCELLED"
const FAILED_LABEL := "FAILED"
const ABANDONED_LABEL := "ABANDONED"
const PURCHASE_LABEL := "SHIP PURCHASE — %s"
const SALE_LABEL := "SHIP SALE — %s"
const RECOVERY_LABEL := "RECOVERY — %s"
const UPGRADE_LABEL := "UPGRADE — %s"
const UPGRADE_REMOVAL_LABEL := "UPGRADE REMOVED — %s"
const REPAIR_LABEL := "REPAIR  %s"
const REPACK_LABEL := "PARACHUTE REPACK — %s"
const FUEL_LABEL := "FUEL  %s  %s"
const GOODS_LABEL := "GOODS  %s  %s %d %s"
const BUY_WORD := "BUY"
const SELL_WORD := "SELL"
const PRICE_RANGE := "%s TO %s"
const PER_CRATE := "%s / CRATE"
const CONDITION_GROUP := "%d @ %d%%"
const GROUP_GAP := " · "
const CONFISCATED_LABEL := "CONFISCATED  %s"
const UPGRADE_LOT := "%s (%s)"
const CRATES_LOT := "%d CRATES %s"
const CRATE_LOT := "%d CRATE %s"
const TESTER_LABEL := "TESTER"
const TESTER_ADJUSTMENT_LABEL := "TESTER ADJUSTMENT"
# The place of fuel or a repair bought at the station rather than at a pad.
const STATION := "STATION"

var kind := Kind.CONTRACT
# What it added to the balance; negative when it took money.
var payout: int
# Contracts only: the Contract, its reward and what was taken off it.
var contract: TransportOffer
var reward: int
var penalty: int
# Contracts only: the flight deadline it was settled against and the delivery time (seconds from
# the end of loading to landing on the pad).
var deadline: float
var delivery_time: float
# The flight deadline and the landing as local times, in in-game minutes since the midnight
# before loading finished: at or past PlanetClock.MINUTES_PER_DAY on the next day.
var deadline_at: float
var landed_at: float
# The names of the location it was delivered to and of its destination.
var delivered_to: String
var destination: String
# A Contract's: the name of the ship type that delivered it. A ship purchase's or sale's: the
# owned ship's name, as SPARROW 2.
var ship: String
# Given up with its mission: the penalty is the cancellation fee, and nothing was delivered.
var cancelled := false
# Cancelled because its flight was abandoned (the game closed mid-flight): marked ABANDONED, not CANCELLED.
var abandoned := false
# A Failed contract, lost in a crash: the penalty is the failure fee, and nothing was delivered.
var failed := false
# Upgrades and removal refunds: its name. Upgrades only: its base price (held in `value`) and the
# Ship type's upgrade multiplier.
var upgrade_name: String
var upgrade_multiplier := 1.0
# Ship sales: the Ship type's price, its fitted upgrades' removal refunds and the repair cost taken
# off. Recovery: the Ship type's price. Repairs: the ship's value. Upgrades: the upgrade's base price.
# Repacks: the ship's parachute price.
var value: int
var upgrade_refunds: int
var repair_cost: int
# Repairs only: the share of Condition restored and the Ship type's repair rate.
var repaired: float
var repair_rate: float
# Fuel only: how much was bought or sold back (in kg, always positive; the payout's sign tells
# which), its price per litre in cents and where.
var fuel_mass: float
var fuel_price: int
# The Ship type's fuel multiplier the price carries, shown when it isn't 1.
var fuel_multiplier: float
# Fuel sold back only: the share of the station's price it fetched (1.0 at the station, 0.9 on a
# pad); 0 for fuel bought.
var buy_back := 0.0
# Repairs, fuel and Goods: where they were bought (STATION or a pad's location, as MINE). Repairs and
# fuel: its place markup, shown when it isn't 1.
var place: String
var place_markup := 1.0
# Goods only: the Commodity's name, the Crates bought or sold (always positive; the payout's sign
# tells which), and the first and last Crate's price.
var commodity: String
var crates: int
var first_price: int
var last_price: int
# Goods sold only: the sold Crates' Crate conditions grouped, the worst first (`3 @ 38% · 5 @ 100%`),
# or "" when every one was intact.
var crate_condition := ""


static func ship_purchase(owned: OwnedShip) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.SHIP_PURCHASE
	transaction.ship = owned.name
	transaction.value = owned.value()
	transaction.payout = -owned.value()
	return transaction


static func ship_sale(owned: OwnedShip) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.SHIP_SALE
	transaction.ship = owned.name
	transaction.value = owned.ship_type.price
	transaction.upgrade_refunds = owned.upgrade_refunds()
	transaction.repair_cost = owned.repair_cost()
	transaction.payout = owned.sale_price()
	return transaction


# An upgrade bought for the owned ship: its price for the ship's type.
static func upgrade(owned: OwnedShip, bought: Upgrade) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.UPGRADE
	transaction.ship = owned.name
	transaction.upgrade_name = bought.name
	transaction.value = bought.base_price
	transaction.upgrade_multiplier = owned.ship_type.upgrade_multiplier
	transaction.payout = -bought.price(owned.ship_type)
	return transaction


# A fitted upgrade removed from the owned ship (or replaced): its removal refund.
static func upgrade_removal(owned: OwnedShip, removed: Upgrade, refund: int) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.UPGRADE_REMOVAL
	transaction.ship = owned.name
	transaction.upgrade_name = removed.name
	transaction.payout = refund
	return transaction


# Recovery after a crash: the owned ship's recovery fee.
static func recovery(owned: OwnedShip) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.RECOVERY
	transaction.ship = owned.name
	transaction.value = owned.ship_type.price
	transaction.payout = -owned.recovery_fee()
	return transaction


# A repair of the owned ship at a place (a pad's Workshop, or the station: null): its repair cost
# there, restoring all its missing Condition.
static func repair(owned: OwnedShip, at: Location = null) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.REPAIR
	transaction.ship = owned.name
	transaction.value = owned.value()
	transaction.repaired = 1.0 - owned.condition
	transaction.repair_rate = owned.ship_type.repair_rate
	transaction.set_place(at)
	transaction.payout = -owned.repair_cost(at)
	return transaction


# A Parachute repack of the owned ship: its repack price.
static func repack(owned: OwnedShip) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.REPACK
	transaction.ship = owned.name
	transaction.value = owned.parachute_price()
	transaction.payout = -owned.repack_price()
	return transaction


# Fuel bought for the owned ship (kg above 0, a negative payout) at a place's price, or sold back
# from it (kg below 0, a positive payout) at its buy-back price (no place markup): a pad's Workshop,
# or the station (null).
static func fuel(owned: OwnedShip, kg: float, at: Location = null) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.FUEL
	transaction.ship = owned.name
	transaction.fuel_mass = absf(kg)
	transaction.fuel_multiplier = owned.ship_type.fuel_multiplier
	transaction.set_place(at)
	if kg > 0.0:
		transaction.fuel_price = owned.fuel_price(at)
		transaction.payout = -owned.fuel_cost(kg, at)
	else:
		transaction.fuel_price = owned.buy_back_price(at)
		transaction.buy_back = OwnedShip.buy_back_share(at)
		transaction.place_markup = 1.0
		transaction.payout = owned.buy_back_value(-kg, at)
	return transaction


# A deal in Goods for the owned ship, as quoted at its Place: buying costs its total, selling pays it.
static func goods(owned: OwnedShip, deal: Market.Quote) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.GOODS
	transaction.ship = owned.name
	transaction.commodity = deal.commodity.name
	transaction.crates = absi(deal.crates)
	transaction.first_price = deal.prices.front()
	transaction.last_price = deal.prices.back()
	transaction.place = place_name(deal.place)
	transaction.payout = -deal.total() if deal.buying() else deal.total()
	transaction.crate_condition = condition_groups(deal.conditions)
	return transaction


# Crate conditions (the worst first) as groups of equal whole percent, `3 @ 38% · 5 @ 100%`, or ""
# when none is damaged.
static func condition_groups(conditions: Array[float]) -> String:
	if conditions.all(func(condition: float) -> bool: return condition >= 1.0):
		return ""
	var groups := PackedStringArray()
	var count := 0
	for i in conditions.size():
		count += 1
		var percent := roundi(conditions[i] * 100.0)
		if i == conditions.size() - 1 or roundi(conditions[i + 1] * 100.0) != percent:
			groups.append(CONDITION_GROUP % [count, percent])
			count = 0
	return GROUP_GAP.join(groups)


# A lot Confiscation took from the owned ship: a fitted upgrade (worth its removal refund) or, with no
# upgrade, the ship itself (worth its sale price), paid at the confiscated price.
static func confiscation(owned: OwnedShip, worth: int, paid: int, taken: Upgrade = null) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.CONFISCATION
	transaction.ship = owned.name
	transaction.upgrade_name = taken.name if taken else ""
	transaction.value = worth
	transaction.payout = paid
	return transaction


# A lot of Goods Confiscation took from the owned ship: its Crates of one Commodity (their Crate
# conditions, the worst first), worth what the Place pays for them, paid at the confiscated price.
static func confiscated_goods(owned: OwnedShip, taken: Commodity, conditions: Array[float], at: Location, worth: int,
		paid: int) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.CONFISCATION
	transaction.ship = owned.name
	transaction.commodity = taken.name
	transaction.crates = conditions.size()
	transaction.place = place_name(at)
	transaction.crate_condition = condition_groups(conditions)
	transaction.value = worth
	transaction.payout = paid
	return transaction


# What a Confiscation lot took, as its Debt notice line and Bank account row name it:
# 12 CRATES ORE (1 CRATE ORE), SIDE THRUSTERS (MULE 2), or MULE 2.
func lot() -> String:
	match lot_kind():
		Lot.GOODS:
			return (CRATES_LOT if crates != 1 else CRATE_LOT) % [crates, commodity]
		Lot.UPGRADE:
			return UPGRADE_LOT % [upgrade_name, ship]
	return ship


# Which kind of lot a Confiscation took, read from the fields it was saved with (no field of its own,
# so the save needn't change): a Commodity means Goods, else an upgrade name an upgrade, else the ship.
func lot_kind() -> Lot:
	if commodity != "":
		return Lot.GOODS
	return Lot.UPGRADE if upgrade_name != "" else Lot.SHIP


# Money added (or taken, below 0) by the Tester panel. It may take the balance below €0.
static func tester_adjustment(amount: int) -> Transaction:
	var transaction := Transaction.new()
	transaction.kind = Kind.TESTER_ADJUSTMENT
	transaction.payout = amount
	return transaction


# A Place's name: STATION, or its pad's location, as MINE.
static func place_name(at: Location) -> String:
	return at.name if at else STATION


func set_place(at: Location) -> void:
	place = place_name(at)
	place_markup = Location.markup_at(at)


# PLACE MINE, then PLACE MARKUP ×2 when it isn't 1.
func place_pairs() -> Array[Array]:
	var pairs: Array[Array] = [["PLACE", place]]
	if place_markup != 1.0:
		pairs.append(["PLACE MARKUP", factor_text(place_markup)])
	return pairs


# A price factor, as ×0.6, ×1.75 or ×2.
static func factor_text(factor: float) -> String:
	return "×%s" % (str(roundi(factor)) if factor == roundf(factor) else str(factor))


# A Contract delivered to its destination: neither cancelled, nor failed, nor landed at the wrong pad.
func delivered() -> bool:
	return kind == Kind.CONTRACT and not cancelled and not failed and not wrong_destination()


# Landed on another location's pad (drift took the destination away): it pays nothing.
func wrong_destination() -> bool:
	return kind == Kind.CONTRACT and not cancelled and not failed and delivered_to != destination


# Whole seconds overdue, rounded down like the red counter.
func overdue_seconds() -> int:
	return maxi(floori(delivery_time - deadline), 0)


# The whole seconds overdue as in-game minutes.
func overdue_minutes() -> int:
	return roundi(overdue_seconds() * PlanetClock.MINUTES_PER_SECOND)


# The row's left-hand part: #004 INDUSTRIAL SUPPLIES, or SHIP PURCHASE — MULE 1.
func label() -> String:
	match kind:
		Kind.SHIP_PURCHASE:
			return PURCHASE_LABEL % ship
		Kind.SHIP_SALE:
			return SALE_LABEL % ship
		Kind.UPGRADE:
			return UPGRADE_LABEL % ship
		Kind.UPGRADE_REMOVAL:
			return UPGRADE_REMOVAL_LABEL % ship
		Kind.RECOVERY:
			return RECOVERY_LABEL % ship
		Kind.REPAIR:
			return REPAIR_LABEL % place
		Kind.REPACK:
			return REPACK_LABEL % ship
		Kind.FUEL:
			return FUEL_LABEL % [place, ("-" if payout > 0 else "") + Office.litres(fuel_mass)]
		Kind.TESTER_ADJUSTMENT:
			return TESTER_LABEL
		Kind.GOODS:
			return GOODS_LABEL % [place, BUY_WORD if payout < 0 else SELL_WORD, crates, commodity]
		Kind.CONFISCATION:
			return CONFISCATED_LABEL % lot()
	return contract.label()


# The row's kind, before the payout: CARGO, or SHIP; "" for a Tester adjustment, which has none.
func kind_label() -> String:
	if kind == Kind.CONTRACT:
		return TransportOffer.KIND_LABELS[contract.kind()]
	if kind == Kind.TESTER_ADJUSTMENT:
		return ""
	return KIND_SHIP


# How the payout was worked out, as [label, text] pairs, times local. The deadline is the
# flight's, which the penalty was counted against. A wrong destination replaces the penalty
# and names the destination after where it was delivered. A cancelled Contract shows its fee
# and CANCELLED (a label without a value; ABANDONED after an Abandoned flight) in place of the delivery. A ship purchase shows its
# price; a sale its Ship type's price, the share paid for that, its upgrades' removal refunds and the
# repair cost taken off; an upgrade its name, base price and the Ship type's factor when it isn't 1; a
# removed upgrade only its name (never its wear); a recovery fee the
# Ship type's price and the fee's share; a repack the ship's parachute price and the repack's
# share; a repair the share restored, the repair rate, the value and
# the place; fuel its litres and kg, the price per litre, the Ship type's factor when it isn't 1, and
# the place, and fuel sold back its BUY-BACK share. Both show the place markup after the place when it isn't 1. A deal in Goods shows its
# Commodity, Crates, ship, the first to the last Crate's price and the average, and a sale of damaged
# Crates their Crate conditions. A Tester adjustment
# says it's one.
func detail_pairs() -> Array[Array]:
	match kind:
		Kind.TESTER_ADJUSTMENT:
			return [[TESTER_ADJUSTMENT_LABEL, ""], ["PAYOUT", Economy.eur(payout)]]
		Kind.SHIP_PURCHASE:
			return [["SHIP", ship], ["PRICE", Economy.eur(value)], ["PAYOUT", Economy.eur(payout)]]
		Kind.SHIP_SALE:
			return [["SHIP", ship], ["SHIP TYPE PRICE", Economy.eur(value)],
				["SALE SHARE", "%d%%" % roundi(OwnedShip.SALE_SHARE * 100.0)], ["UPGRADES", Economy.eur(upgrade_refunds)],
				["REPAIR COST", Economy.eur(-repair_cost)], ["PAYOUT", Economy.eur(payout)]]
		Kind.UPGRADE:
			var pairs: Array[Array] = [["SHIP", ship], ["UPGRADE", upgrade_name], ["BASE PRICE", Economy.eur(value)]]
			if upgrade_multiplier != 1.0:
				pairs.append(["SHIP TYPE FACTOR", factor_text(upgrade_multiplier)])
			pairs.append(["PAYOUT", Economy.eur(payout)])
			return pairs
		Kind.UPGRADE_REMOVAL:
			return [["SHIP", ship], ["UPGRADE", upgrade_name], ["PAYOUT", Economy.eur(payout)]]
		Kind.CONFISCATION:
			var share := ["CONFISCATION SHARE", "%d%%" % roundi(Economy.CONFISCATION_SHARE * 100.0)]
			var paid := ["PAYOUT", Economy.eur(payout)]
			match lot_kind():
				Lot.GOODS:
					var pairs: Array[Array] = [["SHIP", ship], ["COMMODITY", commodity], ["CRATES", str(crates)],
						["PLACE", place], ["SALE PRICE", Economy.eur(value)]]
					if crate_condition != "":
						pairs.append(["CONDITION", crate_condition])
					pairs.append_array([share, paid])
					return pairs
				Lot.UPGRADE:
					return [["SHIP", ship], ["UPGRADE", upgrade_name], ["REFUND", Economy.eur(value)], share, paid]
			return [["SHIP", ship], ["SALE PRICE", Economy.eur(value)], share, paid]
		Kind.RECOVERY:
			return [["SHIP", ship], ["SHIP TYPE PRICE", Economy.eur(value)],
				["RECOVERY FEE", "%d%%" % roundi(OwnedShip.RECOVERY_FEE_SHARE * 100.0)], ["PAYOUT", Economy.eur(payout)]]
		Kind.REPACK:
			return [["SHIP", ship], ["PARACHUTE PRICE", Economy.eur(value)],
				["REPACK SHARE", "%d%%" % roundi(OwnedShip.REPACK_SHARE * 100.0)], ["PAYOUT", Economy.eur(payout)]]
		Kind.REPAIR:
			var pairs: Array[Array] = [["SHIP", ship], ["REPAIRED", "%d%%" % roundi(repaired * 100.0)],
				["REPAIR RATE", "%d%%" % roundi(repair_rate * 100.0)], ["VALUE", Economy.eur(value)]]
			pairs.append_array(place_pairs())
			pairs.append(["PAYOUT", Economy.eur(payout)])
			return pairs
		Kind.GOODS:
			var price := Economy.eur(first_price) if crates == 1 \
				else PRICE_RANGE % [Economy.eur(first_price), Economy.eur(last_price)]
			var pairs: Array[Array] = [["COMMODITY", commodity], ["CRATES", str(crates)], ["SHIP", ship], ["PRICE", price],
				["AVERAGE", PER_CRATE % Economy.eur(roundi(float(absi(payout)) / maxi(crates, 1)))]]
			if crate_condition != "":
				pairs.append(["CONDITION", crate_condition])
			return pairs
		Kind.FUEL:
			var pairs: Array[Array] = [["SHIP", ship], ["FUEL", Office.litres_and_kg(fuel_mass)],
				["PRICE", Office.per_litre(fuel_price)]]
			if fuel_multiplier != 1.0:
				pairs.append(["SHIP TYPE FACTOR", factor_text(fuel_multiplier)])
			pairs.append_array(place_pairs())
			if buy_back > 0.0:
				pairs.append(["BUY-BACK", "%d%%" % roundi(buy_back * 100.0)])
			pairs.append(["PAYOUT", Economy.eur(payout)])
			return pairs
	if cancelled:
		return [["BASE VALUE", Economy.eur(reward)], ["CANCELLATION FEE", Economy.eur(-penalty)],
			["PAYOUT", Economy.eur(payout)], [ABANDONED_LABEL if abandoned else CANCELLED_LABEL, ""], ["SHIP", ship.to_upper()]]
	if failed:
		return [["BASE VALUE", Economy.eur(reward)], ["FAILURE FEE", Economy.eur(-penalty)],
			["PAYOUT", Economy.eur(payout)], [FAILED_LABEL, ""], ["SHIP", ship.to_upper()]]
	var deduction := ["PENALTY", Economy.eur(0)]
	if wrong_destination():
		deduction = ["WRONG DESTINATION", Economy.eur(-penalty)]
	elif overdue_seconds() > 0:
		deduction[1] = "%s (%d MIN OVERDUE)" % [Economy.eur(-penalty), overdue_minutes()]
	var pairs: Array[Array] = [["BASE VALUE", Economy.eur(reward)], deduction,
		["PAYOUT", Economy.eur(payout)], ["DEADLINE", PlanetClock.local_time(deadline_at)],
		["LANDED", PlanetClock.local_time(landed_at)], ["DELIVERED TO", delivered_to]]
	if wrong_destination():
		pairs.append(["DESTINATION", destination])
	pairs.append(["SHIP", ship.to_upper()])
	return pairs
