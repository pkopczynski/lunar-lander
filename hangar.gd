class_name Hangar
extends Node
# Owns the player's Owned ships, the ship in service and the per-type name counters (Career
# state in a scene node, ADR 0003). Owned ships change only through its named operations; the
# Office calls them and never edits a ship. Attached to `Hangar`.
#
# `_ready()` starts the Career with SPARROW 1 in service. Hits wear its Condition down in flight
# (the Lander does that). A crash (the Lander's `crashed`) makes the ship in service a Wreck
# (Condition 0%); `recover()` brings it back Docked at the station, still in service (Recovery,
# after a crash or when Stranded); `repair(ship)` restores any owned ship to 100%. `buy(type)` adds a new owned ship of that
# type to a free berth, full tank, not in service; `sell(ship)` takes one that isn't in service and
# holds no Goods out of the Hangar; `fit(ship, upgrade)` fits an Upgrade (`OwnedShip.fitted_after()`: what it replaces
# goes, its refund paid already) and `remove(ship, upgrade)` takes one off (its line steps back a
# tier), each repainting the Lander when it's the ship in service; `fuel_above_cap_without()` is the
# fuel removing an upgrade sells back. Every physics frame the ship in service spends Flying (not held)
# wears its fitted upgrades (`OwnedShip.wear_for()`), and a crash wears them by a wreck;
# `load_goods(ship, commodity, count)` puts Crates of Goods already paid for aboard an owned ship (or
# takes sold ones off, count below 0, the worst first): with `wear_goods(loss)` (the Lander's `damaged`:
# its Delicate and Fragile Crates wear down) and a crash (every Crate lost), the only ways Goods
# change, which no Contract touches, besides `transfer_goods(from, to, commodity, count)`, a Transfer
# between two owned ships that moves the Crates with their Crate conditions, and Confiscation's
# `confiscate_goods(ship, commodity, count)` (the best first). Crates lost are shown
# through `Lander.show_crates_lost()`.
# Opening the parachute (the Lander's `parachute_used`) uses the ship in service's pack, and
# `repack(ship)` packs it again; `put_in_service(ship)` is the Ship swap: it hands the ship to the Lander (`fly()`)
# and docks it in the parking spot (`start_docked()`), keeping each ship's own fuel. The Lander
# never learns of the Hangar. The Hangar has `BERTHS` berths and the ship in service takes one;
# `berthed()` is every other owned ship (what Confiscation may take, through `remove()` and `sell()`;
# Goods it takes from any owned ship through `confiscate_goods()`).
# `changed` tells the CareerSave of each change to the owned ships; `restore()` takes a saved Career's.
#
# A Test flight (`start_test_flight(ship)`, `end_test_flight()`, `test_flight` while one is under way)
# puts the tested ship in service only for the test, after finishing any pumping, and makes the
# Lander `indestructible`; it wears no upgrade. Its end puts the tested ship's fuel, Condition and
# parachute pack back as they were at the start, and docks the ship in service from before it.
# Money is the Economy's: the Office charges a purchase and pays a sale there.
#
# `refuel(ship, kg)` takes fuel already paid for: a ship in a berth gets it at once, the ship in
# service has it pumped at `PUMP_RATE` up to `pumped_to` (`fuel_after_pumping()`), which runs while the
# Office pauses the world (process mode Always) and tells the Lander how long it has left
# (`pump_time_left`), so the ship can't lift off or undock meanwhile. A Ship swap finishes any pumping
# at once. Handling (`handle(seconds)`, `handling_left`) holds the ship in service the same way while
# Crates are moved aboard or off (`handling_time(crates, fuel_kg)`: 1 s per 1 000 kg of Crates plus
# the time to pump out any fuel sold back with them); a Ship swap or Test flight finishes it at once.
# `fuel_sold_for_goods(ship, crates)` is the fuel above the cap once that many more Crates are aboard,
# which a purchase sells back. `fuel_cap(ship)` counts the Lander's Contract load for the ship in service, and
# what every ship carries itself. `top_up()` is the Tester
# panel's Auto-refuel: the ship in service's fuel straight to its fuel cap, free.
#
# Names count up per Ship type and are never reused, even after a ship is sold: selling MULE 1
# leaves MULE 2, and the next Mule is MULE 3.
#
# Must stay below `Lander` in `main.tscn` (its `_ready()` docks the first ship, so the Lander must
# be ready) and above `UI`, `Economy` and `Office` (they read the ship in service from theirs).

# A Career change to the owned ships or the ship in service (a purchase, sale, Ship swap, fitting,
# removal, repair, repack, Goods loaded or taken off, or a Transfer): the CareerSave writes the Career.
signal changed

const BERTHS := 4
# Litres a second the station pumps into (or out of) the ship in service.
const PUMP_RATE := 500.0
# Seconds Handling takes per 1 000 kg of Crates moved.
const HANDLING_PER_TONNE := 1.0

var ships: Array[OwnedShip] = []
var in_service: OwnedShip
# Ship type → the last number given to a ship of that type.
var last_numbers: Dictionary[ShipType, int] = {}
# Whether the station is pumping fuel into or out of the ship in service, and the kg it will hold
# once done (all paid for already).
var pumping := false
var pumped_to := 0.0
# Seconds of Handling left on the ship in service.
var handling_left := 0.0
# The Test flight under way, or null.
var test_flight: TestFlight = null


# A Test flight: the ship tested, the ship in service to put back in the parking spot afterwards,
# and the tested ship's fuel, Condition and parachute pack as they were before it.
class TestFlight:
	var ship: OwnedShip
	var back_in_service: OwnedShip
	var fuel: float
	var condition: float
	var parachute_packed: bool

@onready var lander: Lander = $"../Lander"


func _ready() -> void:
	put_in_service(add_ship(ShipType.SPARROW))
	lander.crashed.connect(wreck)
	lander.damaged.connect(wear_goods)
	lander.parachute_used.connect(func() -> void: in_service.use_parachute())


# A crash: the ship in service becomes a Wreck, which wears every upgrade fitted to it, and every
# Crate aboard is lost (the Crashed message says how many).
func wreck() -> void:
	in_service.condition = 0.0
	in_service.wear_by_wreck()
	lander.show_crates_lost(in_service.lose_goods())


# A hit or Hard landing took this share of Condition from the ship in service: its Delicate and
# Fragile Crates wear down, and the flight message says how many were lost.
func wear_goods(loss: float) -> void:
	if in_service.crates_aboard() == 0:
		return
	lander.show_crates_lost(in_service.wear_goods(loss))
	changed.emit()


# Recovery: the ship in service, a Wreck after a crash or as it was when Stranded, goes back
# Docked into the parking spot.
func recover() -> void:
	lander.start_docked()


# A Parachute repack already paid for: the ship's parachute is ready to open again.
func repack(ship: OwnedShip) -> void:
	ship.repack()
	changed.emit()


# Crates of a Commodity already paid for go aboard an owned ship (count above 0; a Market sells only
# intact ones, tests may load them at another Crate condition), or sold ones come off (below 0, the
# worst first).
func load_goods(ship: OwnedShip, commodity: Commodity, count: int, condition := 1.0) -> void:
	ship.add_crates(commodity, count, condition)
	changed.emit()


# A Transfer: this many Crates of a Commodity move from one owned ship to another, each keeping its
# Crate condition (the worst first). Any fuel pushed past the receiving ship's cap is sold back and
# Handling started by the caller.
func transfer_goods(from: OwnedShip, to: OwnedShip, commodity: Commodity, count: int) -> void:
	to.put_crates(commodity, from.take_crates(commodity, count))
	changed.emit()


# Confiscation takes this many Crates of a Commodity off an owned ship, the best first, and returns
# their Crate conditions. The money is the Economy's.
func confiscate_goods(ship: OwnedShip, commodity: Commodity, count: int) -> Array[float]:
	var taken := ship.take_crates(commodity, count, true)
	changed.emit()
	return taken


# A repair is always full.
func repair(ship: OwnedShip) -> void:
	ship.condition = 1.0
	changed.emit()


# Pumping runs whether the Office shows or not (process mode Always). Only Flying wears the ship
# in service's upgrades: never Docked, Landed, Crashed, Stranded, held or on a Test flight.
func _physics_process(delta: float) -> void:
	if lander.state == Lander.State.FLYING and not lander.held and not test_flight:
		in_service.wear_for(delta)
	if handling_left > 0.0:
		handling_left = maxf(handling_left - delta, 0.0)
		lander.handling_time_left = handling_left
	if not pumping:
		return
	in_service.fuel = move_toward(in_service.fuel, pumped_to, pump_step(delta))
	pumping = in_service.fuel != pumped_to
	show_pump_time()


# Kg the pump moves in this many seconds.
static func pump_step(seconds: float) -> float:
	return PUMP_RATE * OwnedShip.KG_PER_LITRE * seconds


# Fuel bought (kg above 0) or sold back (kg below 0) for an owned ship, already paid for: pumped
# into or out of the ship in service, at once for a ship in a berth.
func refuel(ship: OwnedShip, kg: float) -> void:
	if ship != in_service:
		ship.fuel += kg
		return
	pumped_to = fuel_after_pumping(ship) + kg
	pumping = true
	show_pump_time()


# Holds the ship in service this many seconds more while Crates are moved aboard or off.
func handle(seconds: float) -> void:
	handling_left += seconds
	lander.handling_time_left = handling_left


# Seconds Handling takes to move this many Crates and pump this much fuel (kg) out with them.
static func handling_time(crates: int, fuel_kg := 0.0) -> float:
	return absi(crates) * Commodity.CRATE_MASS / 1000.0 * HANDLING_PER_TONNE + fuel_kg / pump_step(1.0)


# Whole seconds of Handling, as shown (HANDLING 3 S).
static func handling_seconds(crates: int, fuel_kg := 0.0) -> int:
	return ceili(handling_time(crates, fuel_kg) - 0.0001)


# Kg of fuel an owned ship would hold above its fuel cap (once pumping is done) with this many more
# Crates aboard; the ship in service's cap counts its Contract load.
func fuel_sold_for_goods(ship: OwnedShip, crates: int) -> float:
	var contract_load := lander.contract_load + lander.incoming_load if ship == in_service else 0.0
	return maxf(fuel_after_pumping(ship) - ship.fuel_cap(contract_load + crates * Commodity.CRATE_MASS), 0.0)


# Whatever Handling is left ends at once.
func finish_handling() -> void:
	handling_left = 0.0
	lander.handling_time_left = 0.0


# Tells the Lander how long pumping has left, which keeps it from lifting off meanwhile.
func show_pump_time() -> void:
	lander.pump_time_left = absf(pumped_to - in_service.fuel) / pump_step(1.0) if pumping else 0.0


# The fuel in an owned ship's tank once any pumping under way is done.
func fuel_after_pumping(ship: OwnedShip) -> float:
	return pumped_to if pumping and ship == in_service else ship.fuel


# Whatever is still to pump goes in (or out) at once, as for a ship in a berth.
func finish_pumping() -> void:
	in_service.fuel = fuel_after_pumping(in_service)
	pumping = false
	show_pump_time()


# Tester mode's Auto-refuel: the ship in service's fuel straight to its fuel cap, free, no
# Transaction. It waits while pumping is under way, so paid fuel (or a sell-back) still finishes.
func top_up() -> void:
	if not pumping:
		in_service.fuel = fuel_cap(in_service)


# The most fuel an owned ship may hold: the ship in service's counts the Contract load aboard or coming
# aboard; every ship counts what it carries itself.
func fuel_cap(ship: OwnedShip) -> float:
	return lander.fuel_cap() if ship == in_service else ship.fuel_cap()


# A new owned ship of this type in a free berth, with a full tank; it doesn't go into service.
func buy(type: ShipType) -> OwnedShip:
	assert(not full(), "buying needs a free berth")
	var ship := add_ship(type)
	changed.emit()
	return ship


# Fits an upgrade already paid for to an owned ship, unworn, until it's removed or replaced (what it
# replaces was refunded already). The ship in service shows its paint at once.
func fit(ship: OwnedShip, upgrade: Upgrade) -> void:
	refit(ship, ship.fitted_after(upgrade))


# Removes a fitted upgrade already refunded (and any fuel above the new cap already sold back): its
# line steps back to the tier below, keeping that tier's wear.
func remove(ship: OwnedShip, upgrade: Upgrade) -> void:
	refit(ship, ship.fitted_without(upgrade))


func refit(ship: OwnedShip, fitted: Array[Upgrade]) -> void:
	ship.refit(fitted)
	if ship == in_service:
		lander.repaint()
	changed.emit()


# Kg of fuel above an owned ship's fuel cap once this upgrade is removed (once pumping is done),
# which removing it sells back.
func fuel_above_cap_without(ship: OwnedShip, upgrade: Upgrade) -> float:
	var contract_load := lander.contract_load if ship == in_service else 0.0
	return maxf(fuel_after_pumping(ship) - ship.without_upgrade(upgrade).fuel_cap(contract_load), 0.0)


# Takes a ship out of the Hangar for good; never the ship in service nor one holding Goods.
func sell(ship: OwnedShip) -> void:
	assert(ship != in_service, "the ship in service can't be sold")
	assert(ship.crates_aboard() == 0, "a ship holding Goods can't be sold")
	ships.erase(ship)
	changed.emit()


func add_ship(type: ShipType) -> OwnedShip:
	var number: int = last_numbers.get(type, 0) + 1
	last_numbers[type] = number
	var ship := OwnedShip.new(type, number)
	ships.append(ship)
	return ship


# The Ship swap: this owned ship goes Docked into the parking spot with its own fuel.
func put_in_service(ship: OwnedShip) -> void:
	if in_service:
		finish_pumping()
	finish_handling()
	in_service = ship
	lander.fly(ship)
	lander.start_docked()
	changed.emit()


# A restored Career's owned ships, name counters and ship in service, which goes Docked into the
# parking spot. Only the CareerSave calls it, before the Career starts.
func restore(saved: Array[OwnedShip], saved_in_service: OwnedShip, saved_numbers: Dictionary[ShipType, int]) -> void:
	ships = saved
	last_numbers = saved_numbers
	in_service = null
	pumping = false
	put_in_service(saved_in_service)


# A Test flight: the ship goes Docked into the parking spot, in service only for the test, with any
# pumping finished first. Its fuel, Condition and parachute pack are kept to put back at the end, and
# the Lander makes it indestructible.
func start_test_flight(ship: OwnedShip) -> void:
	finish_pumping()
	finish_handling()
	test_flight = TestFlight.new()
	test_flight.ship = ship
	test_flight.back_in_service = in_service
	test_flight.fuel = ship.fuel
	test_flight.condition = ship.condition
	test_flight.parachute_packed = ship.parachute_packed
	in_service = ship
	lander.indestructible = true
	lander.fly(ship)
	lander.start_docked()


# The end of a Test flight: the tested ship's fuel, Condition and parachute pack go back as they
# were, and the ship in service before it goes Docked into the parking spot. Returns the tested ship.
func end_test_flight() -> OwnedShip:
	var tested := test_flight.ship
	tested.fuel = test_flight.fuel
	tested.condition = test_flight.condition
	tested.parachute_packed = test_flight.parachute_packed
	in_service = test_flight.back_in_service
	test_flight = null
	lander.indestructible = false
	lander.fly(in_service)
	lander.start_docked()
	return tested


# The owned ships in berths: every one but the ship in service.
func berthed() -> Array[OwnedShip]:
	return ships.filter(func(ship: OwnedShip) -> bool: return ship != in_service)


func full() -> bool:
	return ships.size() >= BERTHS


# How many owned ships are of this type.
func count_of(type: ShipType) -> int:
	return ships.filter(func(ship: OwnedShip) -> bool: return ship.ship_type == type).size()
