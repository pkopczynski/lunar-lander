class_name Economy
extends Node
# The Career's economy: the pilot's Bank account balance, the Transport offer pool and the
# Contracts. It lives in the scene, so only a scene reload (a fresh start) wipes it; a crash and
# Recovery keep it. It keeps running while the Office pauses the world. It also runs the delivery: loading, the
# delivery clock and unloading, which settles the Contracts.
#
# The Bank account balance (`START_BALANCE` at the start of a Career), the Transport offer pool
# (starting 5, a new one every 30–90 s while fewer than 7 are listed, expiry), the Contracts (`destination()`, the first Contract's, which they
# all share, or `null` without any; accepting re-checks that the offer is still there and fits, its
# destination included; removing one before loading puts it back in the pool in number order, even
# past 7, with the time left it had when accepted; `offer_expired` when an offer expires), the
# delivery `phase` (`Economy.Phase`: NONE → LOADING → DELIVERING → UNLOADING → NONE, or DELIVERING →
# NONE by `cancel_mission()`, or `cancel_mission(true)` for an Abandoned flight; each change in one function that checks the phase it leaves;
# `mission_under_way()` while DELIVERING, when no offer fits: `MISSION UNDER WAY`) with the loading
# and unloading countdowns, the delivery clock, the local time when loading finished (`loaded_at`)
# and of landing on the pad (`landed_at`, counted on from `loaded_at`'s midnight, with the location
# landed at) and the flight deadline as a local time (`deadline_at()`, counted from that day's
# midnight, so past `PlanetClock.MINUTES_PER_DAY` on the next day), and settling each Contract into
# `transactions` (€0 when landed away from its destination; minus 25% of its reward when cancelled)
# (newest first; `paid_out` with the total), a seedable `rng`, and `Economy.eur()` for writing
# euros. Ship purchases and sales (`pay_for_ship()`, `get_paid_for_ship()`), upgrades (`pay_for_upgrade()`),
# removal refunds (`get_refund_for_upgrade()`, `get_refund_for_replaced()`; `take_off_upgrade()` then
# sells back the fuel above the smaller cap and has the Hangar remove it), repairs
# (`pay_for_repair()`) and Parachute repacks (`pay_for_repack()`) each change the balance and add one
# Transaction naming the owned ship; `shortfall(price)` is how much more a purchase needs, since buying never takes the balance below
# €0. Goods are the exception (`pay_for_goods()`): a purchase may take the balance down to the Credit
# limit, `CREDIT_LIMIT`, also from a balance already in debt (`credit_left()`, `credit_shortfall(price)`);
# selling Goods always works; after Crates move (a deal or a Transfer), `handle_crates()` sells back
# the fuel they push past the cap and starts the Handling. `room()` is the Room: how many more Crates the ship in service can take
# beside its Goods and every Contract. A crash (the Lander's `crashed`) or Stranded (its `stranded`) is settled at once by
# `settle_crash()`: Failed contracts and the recovery fee. Starting to load sells back the fuel
# above the cap for the Contract load (`fuel_sold_for()`). The Tester panel's money options are Tester adjustments
# (`make_tester_adjustment()`). Recovery, repairs, fuel and Tester adjustments may take the balance below €0.
# The Debt clock (`debt_seconds`, `debt_stage`, `stage_seconds`) counts the real seconds below €0 while
# the tree isn't paused (`tick_debt_clock()`: in flight and a Workshop, never in the Office or on the
# Title screen); `due_stage()` is what the next arrival shows (the first notice after
# `DEBT_STAGE_SECONDS` in debt, then Confiscation as long again after the first notice was shown, then
# Bankruptcy as long again after the Confiscation notice), the Office's arrival handlers fire it
# (`fire_debt_stage()`: marked shown, then its effect), and `record()` resets it all once the balance is at €0 or above. The Economy
# decides Bankruptcy: showing it emits `bankrupt`, the Career is over, and the CareerSave deletes the
# save. Confiscation (`confiscate()`) sells the spare assets at
# `CONFISCATION_SHARE` through the Hangar's public operations, one Transaction a lot, until the balance
# is at €0: Goods (berthed ships', then the ship in service's, priced where each ship is, the Market
# untouched), berthed ships' upgrades, then berthed ships; never the ship in service nor its upgrades.
# Once a stage before Bankruptcy has shown and while still in debt there's a deadline (`has_debt_deadline()`):
# `next_stage_left()` real seconds, `next_stage_hours()` world hours rounded down, which the Terminal
# header and the HUD show through `debt_deadline_text()`. `set_debt_time()` is for tests.
# `changed` tells the CareerSave of each Career change; `resume(phase)` picks a restored delivery up. Attached to `Economy`.

# An offer ran out of time and left the pool without being accepted.
signal offer_expired(offer: TransportOffer)
# Unloading finished and the Contracts paid this much in total.
signal paid_out(total: int)
# A Career change: a Transaction, accepting or removing a Contract, or the start of loading. The
# CareerSave writes the Career.
signal changed
# Bankruptcy fired: the Career is over. The CareerSave deletes the save and writes nothing more.
signal bankrupt

const Hud := preload("res://hud.gd")

const PILOT := "PILOT"
const MISSION_UNDER_WAY := "Mission under way"
# Each run starts with START_OFFERS. While fewer than MAX_OFFERS are listed, one more arrives
# every MIN_OFFER_INTERVAL to MAX_OFFER_INTERVAL seconds.
const START_OFFERS := 5
const MAX_OFFERS := 7
const MIN_OFFER_INTERVAL := 30.0
const MAX_OFFER_INTERVAL := 90.0
# Every run starts with this much in the Bank account, in euros.
const START_BALANCE := 20000
# The Credit limit: a purchase of Goods may take the balance down to this, in euros, and no further.
const CREDIT_LIMIT := -20000

# Loading takes LOADING_TIME + LOADING_TIME_PER_PASSENGER per passenger + LOADING_TIME_PER_TONNE
# per 1 000 kg of cargo, in seconds.
const LOADING_TIME := 3.0
const LOADING_TIME_PER_PASSENGER := 1.0
const LOADING_TIME_PER_TONNE := 1.0

# Unloading takes UNLOADING_TIME + UNLOADING_TIME_PER_PASSENGER per passenger
# + UNLOADING_TIME_PER_TONNE per 1 000 kg of cargo, in seconds.
const UNLOADING_TIME := 2.0
const UNLOADING_TIME_PER_PASSENGER := 0.5
const UNLOADING_TIME_PER_TONNE := 0.5

const LOADING_TEXT := "Loading… %ds"
const LOADED_TEXT := "Loaded! Deliver by %s"
const FUEL_LIMITED_TEXT := "Fuel limited to %s"
const UNLOADING_TEXT := "Unloading… %ds"

# Each change of phase happens in one place, which checks the phase it leaves.
enum Phase { NONE, LOADING, DELIVERING, UNLOADING }
# The Debt clock's stages, in order: the last one shown. Later stages go at the end.
enum DebtStage { NONE, FIRST_NOTICE, CONFISCATION, BANKRUPTCY }

# A stage is due this many real seconds after the previous one was shown (the first notice: after
# this long in debt). 300 s is 10 in-game hours of world time.
const DEBT_STAGE_SECONDS := 300.0
# Confiscation sells each asset at this share of what the pilot would get for it themselves.
const CONFISCATION_SHARE := 0.5

# May go negative.
var balance := START_BALANCE
# One per change of the balance (a settled Contract, a ship bought or sold), newest first.
var transactions: Array[Transaction] = []
# The Transport offers on the Terminal, oldest first.
var offers: Array[TransportOffer] = []
var contracts: Array[TransportOffer] = []
var rng := RandomNumberGenerator.new()
var last_offer_number := 0
# Seconds until the next offer arrives; drawn afresh when it next runs after the pool was full.
var next_offer_left := 0.0
var phase := Phase.NONE
var loading_left := 0.0
# Seconds since loading finished; stops when the ship lands on the pad.
var delivery_time := 0.0
# The local time when loading finished, in in-game minutes since that day's midnight.
var loaded_at := 0.0
# The local time of landing on the pad, counted on from loaded_at's midnight (so at or past
# PlanetClock.MINUTES_PER_DAY on the next day), and the location landed at.
var landed_at := 0.0
var landed_location: Location
var unloading_left := 0.0
# The Debt clock: real seconds the balance has spent below €0 without a break, counted only while the
# tree isn't paused; the last stage shown; and real seconds since it was shown.
var debt_seconds := 0.0
var debt_stage := DebtStage.NONE
var stage_seconds := 0.0

@onready var lander: Lander = $"../Lander"
@onready var hangar: Hangar = $"../Hangar"
@onready var clock: PlanetClock = $"../PlanetClock"
@onready var market: Market = $"../Market"


func _ready() -> void:
	rng.randomize()
	start_pool()
	lander.landed_on_pad.connect(start_unloading)
	lander.crashed.connect(settle_crash)
	lander.stranded.connect(settle_crash)


# Ticked in physics so the --fixed-fps tests stay deterministic.
func _physics_process(delta: float) -> void:
	tick_debt_clock(delta)
	for offer in offers.duplicate():
		offer.time_left -= delta
		if offer.time_left <= 0.0:
			offers.erase(offer)
			offer_expired.emit(offer)
	if offers.size() >= MAX_OFFERS:
		next_offer_left = 0.0
	else:
		if next_offer_left <= 0.0:
			next_offer_left = rng.randf_range(MIN_OFFER_INTERVAL, MAX_OFFER_INTERVAL)
		next_offer_left -= delta
		if next_offer_left <= 0.0:
			offers.append(next_offer())
	match phase:
		Phase.LOADING:
			loading_left -= delta
			if loading_left <= 0.0:
				finish_loading()
			else:
				lander.show_status(LOADING_TEXT % ceili(loading_left))
		Phase.DELIVERING:
			delivery_time += delta
		Phase.UNLOADING:
			unloading_left -= delta
			if unloading_left <= 0.0:
				finish_unloading()
			else:
				lander.show_status(UNLOADING_TEXT % ceili(unloading_left))


# NONE → LOADING: keeps the ship Docked while the Contracts' Load goes aboard. Fuel above the
# cap for that Load is sold back at the station's price (one Transaction) and pumped out meanwhile.
func start_loading() -> void:
	if phase != Phase.NONE or contracts.is_empty():
		return
	phase = Phase.LOADING
	var sold := fuel_sold_for(contract_load_mass())
	if sold > 0.0:
		pay_for_fuel(hangar.in_service, -sold)
		hangar.refuel(hangar.in_service, -sold)
	loading_left = LOADING_TIME + contract_passengers() * LOADING_TIME_PER_PASSENGER \
		+ contract_cargo() / 1000.0 * LOADING_TIME_PER_TONNE
	lander.start_loading(contract_load_mass())
	lander.show_status(LOADING_TEXT % ceili(loading_left))
	changed.emit()


# LOADING → DELIVERING: the Load joins the ship's mass and the delivery clock starts.
func finish_loading() -> void:
	if phase != Phase.LOADING:
		return
	phase = Phase.DELIVERING
	delivery_time = 0.0
	loaded_at = clock.minutes
	lander.finish_loading()
	var status := LOADED_TEXT % PlanetClock.time_of_day(deadline_at())
	if lander.fuel_cap() < lander.ship.tank():
		status += "\n" + FUEL_LIMITED_TEXT % Hud.format_litres(lander.fuel_cap())
	lander.show_status(status)


# DELIVERING → UNLOADING: the ship is Landed on the pad. Lift-off is blocked until the Load
# is off; the pad's Workshop may sell fuel meanwhile. Any later landing (a ship settling back) is ignored.
func start_unloading() -> void:
	if phase != Phase.DELIVERING:
		return
	phase = Phase.UNLOADING
	landed_at = loaded_at + delivery_time * PlanetClock.MINUTES_PER_SECOND
	landed_location = clock.location
	unloading_left = UNLOADING_TIME + contract_passengers() * UNLOADING_TIME_PER_PASSENGER \
		+ contract_cargo() / 1000.0 * UNLOADING_TIME_PER_TONNE
	lander.lift_off_blocked = true
	lander.show_status(UNLOADING_TEXT % ceili(unloading_left))


# UNLOADING → NONE: each Contract is settled for how late the ship landed and paid into the
# Bank account, then the Contract load comes off (what the ship carries itself stays) and the ship may lift off.
func finish_unloading() -> void:
	if phase != Phase.UNLOADING:
		return
	phase = Phase.NONE
	var total := 0
	for contract in contracts:
		var transaction := contract.settlement(deadline(), delivery_time, deadline_at(), landed_at, landed_location)
		transaction.ship = lander.ship_type.name
		record(transaction)
		total += transaction.payout
	contracts.clear()
	lander.contract_load = 0.0
	lander.lift_off_blocked = false
	lander.show_status("")
	paid_out.emit(total)


# A crash, or Stranded, is settled the moment it happens: each Contract aboard (a loaded mission) becomes a
# Failed contract for its failure fee, the Contract load is lost, then the recovery fee for the ship in
# service; one Transaction each, which may take the balance below €0. A free flight pays only the
# fee. Contracts accepted but not yet loaded aren't aboard, so they stay.
func settle_crash() -> void:
	if phase == Phase.DELIVERING:
		phase = Phase.NONE
		for contract in contracts:
			var transaction := contract.failure()
			transaction.ship = lander.ship_type.name
			record(transaction)
		contracts.clear()
		lander.contract_load = 0.0
	record(Transaction.recovery(lander.ship))


# Charges a ship bought in the Shipyard: its price, one Transaction.
func pay_for_ship(ship: OwnedShip) -> void:
	record(Transaction.ship_purchase(ship))


# Charges an upgrade bought for this owned ship, before the Hangar fits it: its price for the ship's
# type, one Transaction.
func pay_for_upgrade(ship: OwnedShip, upgrade: Upgrade) -> void:
	record(Transaction.upgrade(ship, upgrade))


# Pays the removal refund of a fitted upgrade's tier, before the Hangar removes it. One Transaction.
func get_refund_for_upgrade(ship: OwnedShip, upgrade: Upgrade) -> void:
	record(Transaction.upgrade_removal(ship, upgrade, ship.removal_refund(upgrade)))


# Pays the removal refund of a fitted upgrade a new one replaces: every tier of its line. One Transaction.
func get_refund_for_replaced(ship: OwnedShip, upgrade: Upgrade) -> void:
	record(Transaction.upgrade_removal(ship, upgrade, ship.line_refund(upgrade)))


# Charges a repair of this owned ship at a place (a pad's Workshop, or the station: null), before the
# Hangar repairs it: its repair cost there, one Transaction, which may take the balance below €0.
func pay_for_repair(ship: OwnedShip, place: Location = null) -> void:
	record(Transaction.repair(ship, place))


# Charges a Parachute repack of this owned ship, before the Hangar repacks it: its repack price, one
# Transaction.
func pay_for_repack(ship: OwnedShip) -> void:
	record(Transaction.repack(ship))


# Charges Goods bought for this owned ship, or pays Goods sold from it, at the quoted Crate-by-Crate
# prices, before the Hangar moves the Crates: one Transaction. A purchase may go as far as the
# Credit limit (`credit_shortfall()`), which the Office checks first.
func pay_for_goods(ship: OwnedShip, deal: Market.Quote) -> void:
	record(Transaction.goods(ship, deal))


# Crates just moved aboard or off an owned ship (a deal or a Transfer): the fuel they pushed past its
# fuel cap (kg) is sold back at a place's price (one FUEL Transaction) and pumped out, and the ship in
# service is held for Handling the Crates and whatever fuel is pumped out of it.
func handle_crates(ship: OwnedShip, crates: int, fuel_sold: float, place: Location = null) -> void:
	if fuel_sold > 0.0:
		pay_for_fuel(ship, -fuel_sold, place)
		hangar.refuel(ship, -fuel_sold)
	hangar.handle(Hangar.handling_time(crates, fuel_sold if ship == hangar.in_service else 0.0))


# Charges fuel bought for this owned ship (kg above 0), or pays fuel sold back from it (kg below 0),
# at a place's price (a pad's Workshop, or the station: null), before the Hangar pumps it: one
# Transaction, which may take the balance below €0.
func pay_for_fuel(ship: OwnedShip, kg: float, place: Location = null) -> void:
	record(Transaction.fuel(ship, kg, place))


# A Tester adjustment from the Tester panel: this many euros added (or taken, below 0), one
# Transaction, which may take the balance below €0.
func make_tester_adjustment(amount: int) -> void:
	record(Transaction.tester_adjustment(amount))


# Pays out a ship sold from the Hangar: its sale price, one Transaction.
func get_paid_for_ship(ship: OwnedShip) -> void:
	record(Transaction.ship_sale(ship))


# The one way the balance changes: by a Transaction, added newest first. One that leaves the balance
# at €0 or above resets the Debt clock: a new debt starts again from the first notice.
func record(transaction: Transaction) -> void:
	transactions.push_front(transaction)
	balance += transaction.payout
	if balance >= 0:
		set_debt_time(0.0)
		debt_stage = DebtStage.NONE
	changed.emit()


# The Debt clock runs while the balance is below €0 and the tree isn't paused (never while the Office,
# the Title screen or the Tester panel shows; a Workshop doesn't pause). A stage becoming due is a
# Career change, so the save keeps it.
func tick_debt_clock(delta: float) -> void:
	if balance >= 0 or get_tree().paused:
		return
	var was_due := due_stage()
	debt_seconds += delta
	if debt_stage != DebtStage.NONE:
		stage_seconds += delta
	if due_stage() != was_due:
		changed.emit()


# The stage the next arrival shows, or NONE: the first notice once DEBT_STAGE_SECONDS in debt, then
# Confiscation DEBT_STAGE_SECONDS after the first notice was shown, then Bankruptcy as long after the
# Confiscation notice was shown; nothing after Bankruptcy. Only ever due: nothing happens
# until the pilot arrives somewhere, and one stage per arrival.
func due_stage() -> DebtStage:
	if balance >= 0:
		return DebtStage.NONE
	match debt_stage:
		DebtStage.NONE when debt_seconds >= DEBT_STAGE_SECONDS:
			return DebtStage.FIRST_NOTICE
		DebtStage.FIRST_NOTICE when stage_seconds >= DEBT_STAGE_SECONDS:
			return DebtStage.CONFISCATION
		DebtStage.CONFISCATION when stage_seconds >= DEBT_STAGE_SECONDS:
			return DebtStage.BANKRUPTCY
	return DebtStage.NONE


# Fires a due stage as its Debt notice appears: it counts as shown, the next stage's wait starts now,
# and the stage does what it does: Confiscation takes the lots, Bankruptcy ends the Career (`bankrupt`, so
# the CareerSave deletes the save before the notice shows). Returns the lots Confiscation took (each a
# Transaction), empty for any other stage.
func fire_debt_stage(stage: DebtStage) -> Array[Transaction]:
	debt_stage = stage
	stage_seconds = 0.0
	changed.emit()
	if stage == DebtStage.CONFISCATION:
		return confiscate()
	if stage == DebtStage.BANKRUPTCY:
		bankrupt.emit()
	return []


# Confiscation: the pilot's spare assets are sold at CONFISCATION_SHARE of their price, one lot (one
# Transaction) at a time, through the Hangar's public operations, until the balance is at €0 or above
# (which resets the Debt clock) or nothing is left to take. The groups go in order, each taken whole
# before the next: Goods (aboard berthed ships, then aboard the ship in service), upgrades fitted to
# berthed ships, then berthed ships. The ship in service and its upgrades are never taken. Returns the
# lots taken, in order.
func confiscate() -> Array[Transaction]:
	var lots: Array[Transaction] = []
	for take_next: Callable in [confiscate_crates, confiscate_upgrade, confiscate_ship]:
		while balance < 0:
			var lot: Transaction = take_next.call()
			if not lot:
				break
			lots.append(lot)
	return lots


# Euros Confiscation pays for an asset worth this much to the pilot.
static func confiscation_price(worth: int) -> int:
	return roundi(worth * CONFISCATION_SHARE)


# Takes Crates of the Commodity whose best Crate is worth most, from the berthed ships or, once they
# hold none worth anything, from the ship in service: the best first, Crate by Crate, until the
# balance would reach €0, each at half what the Place where it is pays (the station for a berthed
# ship) × its Crate condition. The Market isn't touched: no Saturation, no last-seen prices. Returns
# the lot (that ship's Crates of that Commodity), or null when no Crate is worth anything.
func confiscate_crates() -> Transaction:
	for ships: Array in [hangar.berthed(), [hangar.in_service]]:
		var best_ship: OwnedShip
		var best: Commodity
		var best_paid := 0
		for ship: OwnedShip in ships:
			for commodity: Commodity in ship.goods:
				var paid := confiscation_price(crate_worth(ship, commodity, ship.conditions(commodity).back()))
				if paid > best_paid:
					best_ship = ship
					best = commodity
					best_paid = paid
		if best:
			return confiscate_lot(best_ship, best)
	return null


# What the Place where the owned ship is pays for one Crate of this Commodity at this Crate condition.
func crate_worth(ship: OwnedShip, commodity: Commodity, condition: float) -> int:
	return roundi(market.pay(place_of(ship), commodity) * condition)


# The Place where an owned ship is: a berthed ship is at the station, the ship in service at the pad
# it's Landed on, else the station.
func place_of(ship: OwnedShip) -> Location:
	if ship == hangar.in_service and lander.state == Lander.State.LANDED:
		return clock.location
	return Market.STATION


# Takes this ship's Crates of this Commodity, the best first, until the balance would reach €0: one lot.
func confiscate_lot(ship: OwnedShip, commodity: Commodity) -> Transaction:
	var conditions := ship.conditions(commodity)
	conditions.reverse()
	var count := 0
	var worth := 0
	var paid := 0
	for condition in conditions:
		var crate := crate_worth(ship, commodity, condition)
		if balance + paid >= 0 or confiscation_price(crate) <= 0:
			break
		count += 1
		worth += crate
		paid += confiscation_price(crate)
	var taken := hangar.confiscate_goods(ship, commodity, count)
	var lot := Transaction.confiscated_goods(ship, commodity, taken, place_of(ship), worth, paid)
	record(lot)
	return lot


# Takes the upgrade fitted to a berthed ship with the highest removal refund, at half of it, and sells
# back the fuel above the ship's smaller cap as removing it by hand does. Returns its lot, or null when
# no berthed ship has an upgrade worth anything.
func confiscate_upgrade() -> Transaction:
	var best_ship: OwnedShip
	var best: Upgrade
	for ship in hangar.berthed():
		for upgrade in ship.upgrades:
			if not best or ship.removal_refund(upgrade) > best_ship.removal_refund(best):
				best_ship = ship
				best = upgrade
	if not best or confiscation_price(best_ship.removal_refund(best)) <= 0:
		return null
	var refund := best_ship.removal_refund(best)
	var lot := Transaction.confiscation(best_ship, refund, confiscation_price(refund), best)
	record(lot)
	take_off_upgrade(best_ship, best)
	return lot


# Takes a fitted upgrade off an owned ship once its money is recorded (a removal refund or a
# Confiscation lot): the fuel above the smaller cap is sold back at the station's price, one FUEL
# Transaction, and pumped out, then the Hangar removes the upgrade.
func take_off_upgrade(ship: OwnedShip, upgrade: Upgrade) -> void:
	var excess := hangar.fuel_above_cap_without(ship, upgrade)
	if excess > 0.0:
		pay_for_fuel(ship, -excess)
		hangar.refuel(ship, -excess)
	hangar.remove(ship, upgrade)


# Takes the berthed ship with the highest sale price, at half of it. Returns its lot, or null when no
# berthed ship is worth anything. A ship still holding Goods isn't taken.
func confiscate_ship() -> Transaction:
	var best: OwnedShip
	for ship in hangar.berthed():
		if ship.crates_aboard() == 0 and (not best or ship.sale_price() > best.sale_price()):
			best = ship
	if not best or confiscation_price(best.sale_price()) <= 0:
		return null
	var lot := Transaction.confiscation(best, best.sale_price(), confiscation_price(best.sale_price()))
	record(lot)
	hangar.sell(best)
	return lot


# Whether the pilot has a debt deadline: a Debt notice has shown and the balance is still below €0.
# Before the first notice, debt is only the red balance; after Bankruptcy no stage is left to come.
func has_debt_deadline() -> bool:
	return balance < 0 and debt_stage not in [DebtStage.NONE, DebtStage.BANKRUPTCY]


# The debt deadline as one of the two given texts: `due` once the next stage is due, else `counting`
# with the world hours left (`next_stage_hours()`); "" without a deadline. The header and the HUD
# word it each their own way.
func debt_deadline_text(counting: String, due: String) -> String:
	if not has_debt_deadline():
		return ""
	if next_stage_left() <= 0.0:
		return due
	return counting % next_stage_hours()


# Real seconds until the next stage falls due, 0 once it's due (it fires on the next arrival).
func next_stage_left() -> float:
	return maxf(DEBT_STAGE_SECONDS - stage_seconds, 0.0)


# The world hours until the next stage falls due, rounded down (one per Market.HOUR_SECONDS).
func next_stage_hours() -> int:
	return floori(next_stage_left() / Market.HOUR_SECONDS)


# Sets the seconds already spent in debt and since the last stage was shown, so tests needn't wait
# real minutes. For tests, beside the Tester adjustment.
func set_debt_time(in_debt: float, since_stage := 0.0) -> void:
	debt_seconds = in_debt
	stage_seconds = since_stage


# How many euros short the balance is of paying this price without going below €0; 0 when it can.
func shortfall(price: int) -> int:
	return maxi(price - balance, 0)


# Euros a purchase of Goods may still spend before the balance reaches the Credit limit; 0 past it.
func credit_left() -> int:
	return maxi(balance - CREDIT_LIMIT, 0)


# How many euros a purchase of Goods at this price would go past the Credit limit; 0 when it can.
func credit_shortfall(price: int) -> int:
	return maxi(price - credit_left(), 0)


# A restored Career's delivery picks up where it was saved, with the ship Docked at the station: the
# Contract load is aboard while delivering or unloading, and unloading finishes there. Only the CareerSave calls it.
func resume(saved_phase: Phase) -> void:
	phase = saved_phase
	if phase == Phase.DELIVERING or phase == Phase.UNLOADING:
		lander.contract_load = contract_load_mass()
	lander.lift_off_blocked = phase == Phase.UNLOADING


# A loaded mission is under way from the end of loading until it's unloaded or cancelled.
func mission_under_way() -> bool:
	return phase == Phase.DELIVERING


# DELIVERING → NONE, at the station: every Contract is settled as cancelled for its fee and
# paid from the Bank account (which may go negative), the Contract load comes off and the Contracts are
# gone for good, which unlocks accepting offers and ship swap. After an Abandoned flight (only the
# CareerSave says so) each Transaction is marked `abandoned`.
func cancel_mission(abandoned := false) -> void:
	if phase != Phase.DELIVERING:
		return
	phase = Phase.NONE
	for contract in contracts:
		var transaction := contract.cancellation()
		transaction.abandoned = abandoned
		transaction.ship = lander.ship_type.name
		record(transaction)
	contracts.clear()
	lander.contract_load = 0.0
	lander.show_status("")


# Where the Contracts are to be delivered: they all share one destination. Null without any.
func destination() -> Location:
	return null if contracts.is_empty() else contracts[0].destination


# The shortest deadline among the Contracts: they're all delivered in one flight.
func deadline() -> float:
	var shortest := INF
	for contract in contracts:
		shortest = minf(shortest, contract.deadline)
	return shortest


# The flight deadline as a local time, in in-game minutes since the midnight before loading
# finished: at or past PlanetClock.MINUTES_PER_DAY when it falls on the next day.
func deadline_at() -> float:
	return loaded_at + deadline() * PlanetClock.MINUTES_PER_SECOND


# Seconds left to deliver; negative once overdue.
func delivery_left() -> float:
	return deadline() - delivery_time


# Starts the offer pool over from this seed, numbered from #001. For tests.
func reseed(value: int) -> void:
	rng.seed = value
	start_pool()


# A new pool of START_OFFERS, numbered from #001, with a fresh wait for the next one.
func start_pool() -> void:
	offers.clear()
	last_offer_number = 0
	next_offer_left = 0.0
	for i in START_OFFERS:
		offers.append(next_offer())


# Puts a known offer in the pool with the next number, in place of the one closest to
# expiring when the pool is full. For tests.
func put_offer(offer: TransportOffer) -> void:
	if offers.size() >= MAX_OFFERS:
		offers.erase(closest_to_expiring())
	last_offer_number += 1
	offer.number = last_offer_number
	offers.append(offer)


# Makes the offer a Contract, if it's still in the pool and still fits; returns whether it did.
func accept(offer: TransportOffer) -> bool:
	if not offer in offers or misfit_reason(offer) != "":
		return false
	offers.erase(offer)
	contracts.append(offer)
	changed.emit()
	return true


# Gives up a Contract before loading: no payout, no transaction. It goes back to the pool in
# number order, even past MAX_OFFERS, with the time left it had when accepted (a Contract's
# time doesn't run).
func remove_contract(contract: TransportOffer) -> void:
	if phase != Phase.NONE or not contract in contracts:
		return
	contracts.erase(contract)
	var at := offers.size()
	for i in offers.size():
		if offers[i].number > contract.number:
			at = i
			break
	offers.insert(at, contract)
	changed.emit()


# Generated up to the largest ship type, so some won't fit a smaller one.
func next_offer() -> TransportOffer:
	last_offer_number += 1
	return TransportOffer.generate(rng, last_offer_number, largest_seats(), largest_cargo())


func closest_to_expiring() -> TransportOffer:
	var closest := offers[0]
	for offer in offers:
		if offer.time_left < closest.time_left:
			closest = offer
	return closest


# Why the ship can't take this offer on top of the Contracts, or "" when it can. Nothing can be
# added once the Load is aboard.
func misfit_reason(offer: TransportOffer) -> String:
	if mission_under_way():
		return MISSION_UNDER_WAY
	return offer.misfit_reason(seats_left(), cargo_left(), destination())


func seats_left() -> int:
	return lander.ship_type.passenger_seats - contract_passengers()


# What the ship carries itself takes room too.
func cargo_left() -> float:
	return lander.ship.capacity_left() - contract_cargo()


# The Room: how many more Crates of Goods the ship in service can take on top of its Goods and every
# Contract, loaded or not, under its maximum capacity and Maximum weight.
func room() -> int:
	return lander.ship.room_for(contract_cargo(), contract_load_mass())


func contract_passengers() -> int:
	var total := 0
	for contract in contracts:
		total += contract.passengers
	return total


func contract_cargo() -> float:
	var total := 0.0
	for contract in contracts:
		total += contract.cargo_mass
	return total


# Kg of fuel the ship in service would sell back at START LOADING with this Contract load: what it
# holds (once pumping is done) above its fuel cap with that Contract load aboard.
func fuel_sold_for(with_contract_load: float) -> float:
	var aboard := hangar.fuel_after_pumping(hangar.in_service)
	return maxf(aboard - lander.fuel_cap_for(lander.contract_load + with_contract_load), 0.0)


# The Contract load: passengers and cargo, in kg.
func contract_load_mass() -> float:
	var total := 0.0
	for contract in contracts:
		total += contract.load_mass()
	return total


static func largest_seats() -> int:
	var most := 0
	for type in ShipType.ALL:
		most = maxi(most, type.passenger_seats)
	return most


static func largest_cargo() -> float:
	var most := 0.0
	for type in ShipType.ALL:
		most = maxf(most, type.cargo_capacity)
	return most


# Euros with the sign first and thousands split by spaces, as -€12 000; never €-0.
static func eur(amount: int) -> String:
	return ("-€%s" if amount < 0 else "€%s") % Hud.group_thousands(absi(amount))
