class_name Market
extends Node
# Every Place's Market: what each Place asks and pays for each Commodity. A Place is the station
# (`STATION`, null, as the Office's `place` is) or one of the pads (a `Location`); `places()` lists them
# in the order `Commodity.roles` uses. It keeps, per Place and Commodity pair, the Wander and the
# Saturation, and the world time (`world_time`).
#
# Movement, in world time (real seconds while the tree runs): every `WANDER_INTERVAL` each pair at
# every Place, the pilot there or not, takes a mean-reverting random step within its Volatility band
# (`Commodity.WANDER_BANDS`); a New career (`_ready()`) starts each pair at a random point in its band.
# Each pair's Saturation fades toward ×1, its push on the price (as a power) halving every
# `SATURATION_HALF_LIFE`. Neither emits `changed`: the next Career change saves them.
#
# Prices: the Middle price is the Base price × the Place's role factor (Producer ×0.7, neutral ×1,
# Consumer ×1.3) × Wander × Saturation × the Event factor (×1 until Market events exist), clamped
# to 0.3×–5× the Base price. A Place asks the Middle price × 1.05 and pays × 0.95, in whole euros
# (halves rounded up): that Spread is why buying and selling at one Place never pays.
#
# Deals: `quote(place, commodity, crates, conditions)` prices buying (crates above 0) or selling
# (below 0) Crate by Crate, a sold Crate fetching the pay price × its Crate condition: each Crate
# bought multiplies the pair's Saturation by `SATURATION_STEP` before the next is priced, each sold
# divides it, compounding, so a big deal gets a worse average. `trade(quote)` makes
# the quoted deal's Saturation stick and emits `changed`, so the CareerSave writes; the money and the
# Crates are the Economy's and the Hangar's, which the Office moves.
#
# API: `ask(place, commodity)`, `pay(place, commodity)`, `middle(place, commodity)` (and
# `middle_at()`, the same at a given Saturation, for pricing a deal Crate by Crate),
# `role(place, commodity)`, `wander(place, commodity)` and `saturation(place, commodity)`; tests and
# the CareerSave set a pair up with `set_wander()` and `set_saturation()`, and tests seed the `rng`
# with `reseed()`. It runs
# with the default (pausable) process mode, so the market's time stops while the Office or the
# Title screen pauses the tree. Attached to `Market`.

# A deal changed the market: the CareerSave writes the Career.
signal changed

const STATION: Location = null
# Role factors in percent, so that the Middle price of an unmoved market is a whole number and its
# Spread rounds the same everywhere.
const ROLE_PERCENT := {Commodity.Role.PRODUCER: 70, Commodity.Role.NEUTRAL: 100, Commodity.Role.CONSUMER: 130}
const ASK_PERCENT := 105
const PAY_PERCENT := 95
# The band the Middle price stays in, as shares of the Base price.
const MIN_PRICE_SHARE := 0.3
const MAX_PRICE_SHARE := 5.0
# Each Crate bought multiplies its pair's Saturation by this, each Crate sold divides it.
const SATURATION_STEP := 1.004
# Seconds of world time between two Wander steps.
const WANDER_INTERVAL := 30.0
# Each Wander step keeps this share of the pair's offset from ×1 (pulling it back toward the middle)
# and adds a random step with this standard deviation, as a share of the band, then keeps it in the band.
const WANDER_KEEP := 0.85
const WANDER_STEP_SHARE := 0.2
# Seconds of world time for any Saturation to fade halfway back to none.
const SATURATION_HALF_LIFE := 360.0

# Seedable, so tests are deterministic.
var rng := RandomNumberGenerator.new()
# Seconds of world time this Career: real seconds while the world runs (never while the tree is paused).
var world_time := 0.0

# Per Place (places() order), per Commodity (Commodity.ALL order).
var _wander: Array[Array] = []
var _saturation: Array[Array] = []


# A deal priced Crate by Crate at one Place: `crates` above 0 buys, below 0 sells, and `prices` holds
# what each Crate costs or pays, in deal order.
class Quote:
	var place: Location
	var commodity: Commodity
	var crates: int
	var prices: Array[int] = []
	# A sale's Crate conditions, Crate by Crate as `prices`.
	var conditions: Array[float] = []

	func total() -> int:
		var sum := 0
		for price in prices:
			sum += price
		return sum

	func buying() -> bool:
		return crates > 0


static func places() -> Array[Location]:
	var all: Array[Location] = [STATION]
	all.append_array(Location.ALL)
	return all


static func place_index(place: Location) -> int:
	return 0 if place == STATION else Location.ALL.find(place) + 1


func _init() -> void:
	for place in places():
		var ones := []
		ones.resize(Commodity.ALL.size())
		ones.fill(1.0)
		_wander.append(ones)
		_saturation.append(ones.duplicate())


func _ready() -> void:
	rng.randomize()
	scatter_wander()


# Every pair's Wander at a random point in its band, as a New career starts.
func scatter_wander() -> void:
	for place in places():
		for commodity in Commodity.ALL:
			var band: float = Commodity.WANDER_BANDS[commodity.volatility]
			set_wander(place, commodity, 1.0 + rng.randf_range(-band, band))


# Ticked in physics so the --fixed-fps tests stay deterministic. Pausable: no world time passes while
# the tree is paused.
func _physics_process(delta: float) -> void:
	advance(delta)


# World time moves on by this many seconds: each pair takes a Wander step at every whole
# WANDER_INTERVAL passed.
func advance(seconds: float) -> void:
	var steps := floori((world_time + seconds) / WANDER_INTERVAL) - floori(world_time / WANDER_INTERVAL)
	world_time += seconds
	fade_saturation(seconds)
	for i in steps:
		step_wander()


# Every pair's Saturation fades toward ×1 over this many seconds: its push on the price (as a power)
# halves every SATURATION_HALF_LIFE.
func fade_saturation(seconds: float) -> void:
	var keep := pow(0.5, seconds / SATURATION_HALF_LIFE)
	for row in _saturation:
		for i in row.size():
			row[i] = pow(row[i], keep)


# Every pair at every Place takes one mean-reverting random step, kept in its band.
func step_wander() -> void:
	for place in places():
		for commodity in Commodity.ALL:
			var band: float = Commodity.WANDER_BANDS[commodity.volatility]
			var offset := (wander(place, commodity) - 1.0) * WANDER_KEEP + rng.randfn(0.0, WANDER_STEP_SHARE * band)
			set_wander(place, commodity, 1.0 + clampf(offset, -band, band))


# Seeds the Market's RNG. For tests.
func reseed(value: int) -> void:
	rng.seed = value


# Where a Place and Commodity pair's factors sit: (place index, Commodity index).
static func pair(place: Location, commodity: Commodity) -> Vector2i:
	return Vector2i(place_index(place), Commodity.ALL.find(commodity))


func role(place: Location, commodity: Commodity) -> Commodity.Role:
	return commodity.roles[place_index(place)]


func middle(place: Location, commodity: Commodity) -> float:
	return middle_at(place, commodity, saturation(place, commodity))


# The Middle price were the pair's Saturation this.
func middle_at(place: Location, commodity: Commodity, saturation_factor: float) -> float:
	var role_percent: int = ROLE_PERCENT[role(place, commodity)]
	var price: float = commodity.base_price * role_percent / 100.0 \
		* wander(place, commodity) * saturation_factor * event_factor(place, commodity)
	return clampf(price, commodity.base_price * MIN_PRICE_SHARE, commodity.base_price * MAX_PRICE_SHARE)


func ask(place: Location, commodity: Commodity) -> int:
	return roundi(middle(place, commodity) * ASK_PERCENT / 100.0)


func pay(place: Location, commodity: Commodity) -> int:
	return roundi(middle(place, commodity) * PAY_PERCENT / 100.0)


# Buying (crates above 0) or selling (below 0) this many Crates here now, priced Crate by Crate. A
# sale's Crates fetch the pay price × their Crate condition, in sale order (`conditions`, the worst
# first; intact without one).
func quote(place: Location, commodity: Commodity, crates: int, conditions: Array[float] = []) -> Quote:
	var deal := Quote.new()
	deal.place = place
	deal.commodity = commodity
	deal.crates = crates
	var factor := saturation(place, commodity)
	for i in absi(crates):
		var percent := ASK_PERCENT if crates > 0 else PAY_PERCENT
		var price := roundi(middle_at(place, commodity, factor) * percent / 100.0)
		if crates < 0 and i < conditions.size():
			price = roundi(price * conditions[i])
			deal.conditions.append(conditions[i])
		deal.prices.append(price)
		factor = factor * SATURATION_STEP if crates > 0 else factor / SATURATION_STEP
	return deal


# A quoted deal is done: its Saturation stays on the pair.
func trade(deal: Quote) -> void:
	var at := pair(deal.place, deal.commodity)
	_saturation[at.x][at.y] *= pow(SATURATION_STEP, deal.crates)
	changed.emit()


func wander(place: Location, commodity: Commodity) -> float:
	var at := pair(place, commodity)
	return _wander[at.x][at.y]


func saturation(place: Location, commodity: Commodity) -> float:
	var at := pair(place, commodity)
	return _saturation[at.x][at.y]


# Market events will move this; until then every price is at ×1.
func event_factor(_place: Location, _commodity: Commodity) -> float:
	return 1.0


func set_wander(place: Location, commodity: Commodity, factor: float) -> void:
	var at := pair(place, commodity)
	_wander[at.x][at.y] = factor


func set_saturation(place: Location, commodity: Commodity, factor: float) -> void:
	var at := pair(place, commodity)
	_saturation[at.x][at.y] = factor
