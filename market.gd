class_name Market
extends Node
# Every Place's Market: what each Place asks and pays for each Commodity. A Place is the station
# (`STATION`, null, as the Office's `place` is) or one of the pads (a `Location`); `places()` lists them
# in the order `Commodity.roles` uses. It keeps, per Place and Commodity pair, the Wander and the
# Saturation (both ×1 until the market moves).
#
# Prices: the Middle price is the Base price × the Place's role factor (Producer ×0.7, neutral ×1,
# Consumer ×1.3) × Wander × Saturation × the Event factor (×1 until Market events exist), clamped
# to 0.3×–5× the Base price. A Place asks the Middle price × 1.05 and pays × 0.95, in whole euros
# (halves rounded up): that Spread is why buying and selling at one Place never pays.
#
# API: `ask(place, commodity)`, `pay(place, commodity)`, `middle(place, commodity)` and
# `role(place, commodity)`; tests set up a pair with `set_wander()` and `set_saturation()`. It runs
# with the default (pausable) process mode, so the market's time stops while the Office or the
# Title screen pauses the tree. Attached to `Market`.

const STATION: Location = null
# Role factors in percent, so that the Middle price of an unmoved market is a whole number and its
# Spread rounds the same everywhere.
const ROLE_PERCENT := {Commodity.Role.PRODUCER: 70, Commodity.Role.NEUTRAL: 100, Commodity.Role.CONSUMER: 130}
const ASK_PERCENT := 105
const PAY_PERCENT := 95
# The band the Middle price stays in, as shares of the Base price.
const MIN_PRICE_SHARE := 0.3
const MAX_PRICE_SHARE := 5.0

# Per Place (places() order), per Commodity (Commodity.ALL order).
var _wander: Array[Array] = []
var _saturation: Array[Array] = []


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


# Where a Place and Commodity pair's factors sit: (place index, Commodity index).
static func pair(place: Location, commodity: Commodity) -> Vector2i:
	return Vector2i(place_index(place), Commodity.ALL.find(commodity))


func role(place: Location, commodity: Commodity) -> Commodity.Role:
	return commodity.roles[place_index(place)]


func middle(place: Location, commodity: Commodity) -> float:
	var at := pair(place, commodity)
	var role_percent: int = ROLE_PERCENT[role(place, commodity)]
	var price: float = commodity.base_price * role_percent / 100.0 \
		* _wander[at.x][at.y] * _saturation[at.x][at.y] * event_factor(place, commodity)
	return clampf(price, commodity.base_price * MIN_PRICE_SHARE, commodity.base_price * MAX_PRICE_SHARE)


func ask(place: Location, commodity: Commodity) -> int:
	return roundi(middle(place, commodity) * ASK_PERCENT / 100.0)


func pay(place: Location, commodity: Commodity) -> int:
	return roundi(middle(place, commodity) * PAY_PERCENT / 100.0)


# Market events will move this; until then every price is at ×1.
func event_factor(_place: Location, _commodity: Commodity) -> float:
	return 1.0


func set_wander(place: Location, commodity: Commodity, factor: float) -> void:
	var at := pair(place, commodity)
	_wander[at.x][at.y] = factor


func set_saturation(place: Location, commodity: Commodity, factor: float) -> void:
	var at := pair(place, commodity)
	_saturation[at.x][at.y] = factor
