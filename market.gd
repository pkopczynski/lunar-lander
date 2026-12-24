class_name Market
extends Node
# Every Place's Market: what each Place asks and pays for each Commodity. A Place is the station
# (`STATION`, null, as the Office's `place` is) or one of the pads (a `Location`); `places()` lists them
# in the order `Commodity.roles` uses. It keeps, per Place and Commodity pair, the Wander and the
# Saturation, each Place's last-seen prices, and the world time (`world_time`).
#
# Last-seen prices: while the ship in service is Docked at the station or Landed on a pad (`is_at()`,
# from the Lander's state and the PlanetClock's location), that Place's whole board is recorded every
# frame and after each deal, stamped with the world time; leaving freezes it. Flying past records
# nothing. A New career (`_ready()`) records every Place at its start (`see_all()`), as the CareerSave
# does for a save without them. `seen_ask()`, `seen_pay()` and `seen_at()` read a Place's board, live
# while there; `price_age_hours()` is its Price age, one in-game hour per `HOUR_SECONDS` of world time.
#
# Movement, in world time (real seconds while the tree runs): every `WANDER_INTERVAL` each pair at
# every Place, the pilot there or not, takes a mean-reverting random step within its Volatility band
# (`Commodity.WANDER_BANDS`); a New career (`_ready()`) starts each pair at a random point in its band.
# Each pair's Saturation fades toward ×1, its push on the price (as a power) halving every
# `SATURATION_HALF_LIFE`. Neither emits `changed`: the next Career change saves them.
#
# Prices: the Middle price is the Base price × the Place's role factor (Producer ×0.7, neutral ×1,
# Consumer ×1.3) × Wander × Saturation × the Event factor (below), clamped to 0.3×–5× the Base
# price. A Place asks the Middle price × 1.05 and pays × 0.95, in whole euros
# (halves rounded up): that Spread is why buying and selling at one Place never pays.
#
# Deals: `quote(place, commodity, crates, conditions)` prices buying (crates above 0) or selling
# (below 0) Crate by Crate, a sold Crate fetching the pay price × its Crate condition: each Crate
# bought multiplies the pair's Saturation by `SATURATION_STEP` before the next is priced, each sold
# divides it, compounding, so a big deal gets a worse average. `trade(quote)` makes
# the quoted deal's Saturation stick and emits `changed`, so the CareerSave writes; the money and the
# Crates are the Economy's and the Hangar's, which the Office moves.
#
# Market events (`events`, each a `Market.Event`): an Event pool entry (`EventPool`) fired at a
# world time, rolling a hold of `EVENT_HOLD_MIN`–`EVENT_HOLD_MAX`. Each of its Effects multiplies its
# pair's Event factor, rising from ×1 to its peak over `EVENT_RISE`, holding, then fading back over
# `EVENT_FADE`, after which the event ends (in `advance()`, so it pauses with world time). Events on one
# pair multiply. `fire_next()` is the draw (weighted by each entry's weight, skipping entries that would
# move a pair an event under way moves and the last entry drawn, `last_drawn`): the Tester panel's
# NEXT MARKET EVENT, and the event timer (below). `fire_named()` fires an entry whatever is under way
# (tests), `add_event()` puts one back as the CareerSave restores it. Firing emits `changed`; an event
# ending doesn't. A Rumour (an entry without Effects) is under way for the same time and moves nothing.
#
# Follow-ups: firing an entry with a Follow-up sets it pending (`pending`, each a `Market.Pending`),
# due its delay after the start. `advance()` rolls each once it's due (`roll_follow_ups()`), apart from
# the event timer: one that comes up fires through `follow()`, which goes through `fire()` too, so never
# through `fire_next()` (it would move the timer and `last_drawn`). It's skipped if an Effect would move
# a pair an unrelated event under way moves; on a pair its parent (the newest event under way of the
# entry it follows) still moves, that Effect takes over: it starts from the parent's factor there (the
# Event's `starts`) and the parent hands the Effect over (its `handed`), moving that pair no more. A
# Follow-up that fails its roll or is skipped calls nothing: no News. It can outlast its parent.
# `add_follow_up()` puts one back as the CareerSave restores it.
#
# The event timer: `advance()` draws (`fire_next()`) once world time reaches `next_draw`. A New career
# (`_ready()`, or an older save on load) sets the first draw `FIRST_DRAW_MIN`–`FIRST_DRAW_MAX` in
# (`schedule_first_draw()`); every draw, the timer's or the Tester panel's, sets the next one
# `DRAW_GAP_MIN`–`DRAW_GAP_MAX` after the drawn event ends (a Rumour's end too, Follow-up or not). A
# draw that finds no entry leaves `next_draw` as it is, so the timer tries again each frame. It runs on
# world time, so it stops while the Office or the Title screen shows.
#
# News (`news_list`, each a `Market.News`): every firing (`fire()`) adds one item on top, its
# headline and its direction line (`direction_line()`: the Commodities grouped by direction and
# Place, never a number; "" for a Rumour), stamped with the world time, keeping the last `MAX_NEWS`;
# it sets `news_unseen` and emits `news` with the item (the HUD's News line). An event ending adds
# none, and News never records last-seen prices. `read_news()` (the Office, while a Market screen shows) clears
# `news_unseen`; `news_age_hours()` is an item's age as a Price age; `add_news()` puts one back as
# the CareerSave restores it.
#
# API: `ask(place, commodity)`, `pay(place, commodity)`, `middle(place, commodity)` (and
# `middle_at()`, the same at a given Saturation, for pricing a deal Crate by Crate),
# `role(place, commodity)`, `wander(place, commodity)`, `saturation(place, commodity)` and
# `event_factor(place, commodity)`; `quote()` and `trade()` for deals; `seen_ask()`, `seen_pay()`,
# `seen_at()`, `price_age_hours()` and `see_all()` for last-seen prices; `fire_next()`,
# `fire_named()`, `event_headlines()` and `busy_pairs()` for Market events; `read_news()`,
# `news_age_hours()` and `news_headlines()` for News. The CareerSave restores with `set_wander()`,
# `set_saturation()`, `set_seen()`, `add_event()`, `add_follow_up()`, `add_news()` and
# `schedule_first_draw()`; tests set a pair up with the first two and seed the `rng` with
# `reseed()`. It runs with the default (pausable) process mode, so the market's time stops while the Office or the
# Title screen pauses the tree. Attached to `Market`.

# A deal changed the market: the CareerSave writes the Career.
signal changed
# A Market event started and this News item tells of it (the HUD shows it).
signal news(item: News)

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
# Seconds of world time to one in-game hour of Price age.
const HOUR_SECONDS := 30.0
# A Market event's curve, in seconds of world time: each Effect rises from ×1 to its peak, holds there
# a random time in the hold range, then fades back to ×1, and the event ends.
const EVENT_RISE := 120.0
const EVENT_HOLD_MIN := 360.0
const EVENT_HOLD_MAX := 600.0
const EVENT_FADE := 480.0
# The event timer, in seconds of world time: a New career's first draw comes a random time in the first
# range in, and each later draw a random time in the gap range after the previous drawn event ends.
const FIRST_DRAW_MIN := 180.0
const FIRST_DRAW_MAX := 300.0
const DRAW_GAP_MIN := 360.0
const DRAW_GAP_MAX := 720.0
# News: how many items are kept, and how a direction line names each Place (by its place name).
const MAX_NEWS := 8
const NEWS_PLACES := {"STATION": "AT THE STATION", "VALLEY": "IN THE VALLEY", "MINE": "AT THE MINE",
	"METROPOLIS": "IN METROPOLIS"}
const NEWS_EVERYWHERE := "EVERYWHERE"
const NEWS_LINE := "%s PRICES %s"
const NEWS_RISING := "RISING %s"
const NEWS_FALLING := "FALLING %s"

# Seedable, so tests are deterministic.
var rng := RandomNumberGenerator.new()
# Seconds of world time this Career: real seconds while the world runs (never while the tree is paused).
var world_time := 0.0

# Per Place (places() order), per Commodity (Commodity.ALL order).
var _wander: Array[Array] = []
var _saturation: Array[Array] = []
# Last-seen prices: per Place (places() order), its board when the pilot was last there.
var _seen: Array[Board] = []
# The Market events under way, oldest first.
var events: Array[Event] = []
# The entry the last draw picked (`fire_next()`), never picked twice in a row; null before any draw.
var last_drawn: EventPool.Entry
# The Follow-ups still to roll, in the order they were set.
var pending: Array[Pending] = []
# The world time of the event timer's next draw.
var next_draw := 0.0
# The last MAX_NEWS News items, newest first, and whether any came since a Market screen last showed.
var news_list: Array[News] = []
var news_unseen := false

@onready var lander: Lander = $"../Lander"
@onready var clock: PlanetClock = $"../PlanetClock"


# A Place's board as seen once: what it asked and paid for each Commodity (Commodity.ALL order), and
# the world time then.
class Board:
	var asks: Array = []
	var pays: Array = []
	var at := 0.0


# One News item: an event's headline, which way it sends prices where (`direction`, "" for a
# Rumour) and the world time it appeared.
class News:
	var headline: String
	var direction: String
	var at := 0.0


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


# A Market event under way: its Event pool entry, the world time it started and the hold it rolled,
# each Effect's starting factor (`starts`, in Effect order; ×1 unless it took over its pair from the
# event's parent, and ×1 for any it doesn't list) and the Effects it has handed over to its own
# Follow-up (`handed`, by index), which move nothing any more.
class Event:
	var entry: EventPool.Entry
	var started := 0.0
	var hold := 0.0
	var starts: Array[float] = []
	var handed: Array[int] = []

	func ends() -> float:
		return started + EVENT_RISE + hold + EVENT_FADE

	# Whether its Effect at this index still moves its pairs (not handed over to a Follow-up).
	func moves(index: int) -> bool:
		return not index in handed

	# Where its Effect at this index has pushed the price at this world time: from its starting factor
	# to the peak over the rise, the peak through the hold, back to ×1 over the fade.
	func factor(index: int, time: float) -> float:
		var peak := entry.effects[index].peak
		var since := time - started
		if since < EVENT_RISE:
			var start := starts[index] if index < starts.size() else 1.0
			return lerpf(start, peak, maxf(since, 0.0) / EVENT_RISE)
		if since < EVENT_RISE + hold:
			return peak
		return lerpf(peak, 1.0, minf((since - EVENT_RISE - hold) / EVENT_FADE, 1.0))

	# Every pair the Effects it hasn't handed over move.
	func pairs() -> Array[Vector2i]:
		var all: Array[Vector2i] = []
		for i in entry.effects.size():
			if moves(i):
				all.append_array(entry.effects[i].pairs())
		return all


# A Follow-up still to roll: the entry it follows from (`after`, whose `follow_up` it is) and the world
# time it's due.
class Pending:
	var after: EventPool.Entry
	var due := 0.0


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
		_seen.append(Board.new())


# A New career: every Wander scattered, and every Place seen as it starts.
func _ready() -> void:
	rng.randomize()
	scatter_wander()
	see_all()
	schedule_first_draw()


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
	see_here()


# World time moves on by this many seconds: each pair takes a Wander step at every whole
# WANDER_INTERVAL passed, events past their fade end, and the event timer draws once `next_draw` is due.
func advance(seconds: float) -> void:
	var steps := floori((world_time + seconds) / WANDER_INTERVAL) - floori(world_time / WANDER_INTERVAL)
	world_time += seconds
	fade_saturation(seconds)
	for i in steps:
		step_wander()
	for i in range(events.size() - 1, -1, -1):
		if world_time >= events[i].ends():
			events.remove_at(i)
	roll_follow_ups()
	if world_time >= next_draw:
		fire_next()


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
	see_here()
	changed.emit()


func wander(place: Location, commodity: Commodity) -> float:
	var at := pair(place, commodity)
	return _wander[at.x][at.y]


func saturation(place: Location, commodity: Commodity) -> float:
	var at := pair(place, commodity)
	return _saturation[at.x][at.y]


# Where the events under way have pushed this pair's price now: ×1 with none.
func event_factor(place: Location, commodity: Commodity) -> float:
	var factor := 1.0
	for event in events:
		for i in event.entry.effects.size():
			var effect := event.entry.effects[i]
			if event.moves(i) and effect.hits(place, commodity):
				factor *= event.factor(i, world_time)
	return factor


func set_wander(place: Location, commodity: Commodity, factor: float) -> void:
	var at := pair(place, commodity)
	_wander[at.x][at.y] = factor


func set_saturation(place: Location, commodity: Commodity, factor: float) -> void:
	var at := pair(place, commodity)
	_saturation[at.x][at.y] = factor


# Last-seen prices

# The ship in service is Docked at the station (STATION) or Landed on this pad: that Place's board
# is live, and recorded as it goes.
func is_at(place: Location) -> bool:
	if place == STATION:
		return lander.state == Lander.State.DOCKED
	return lander.state == Lander.State.LANDED and clock.location == place


# Records the board of the Place the ship is Docked or Landed at, if any: leaving freezes the last.
func see_here() -> void:
	for place in places():
		if is_at(place):
			see(place)


# Every Place's board recorded now, as a New career (or an older save, on load) starts.
func see_all() -> void:
	for place in places():
		see(place)


# Records a Place's whole board, what it asks and pays for every Commodity, stamped with world time now.
func see(place: Location) -> void:
	var asks := []
	var pays := []
	for commodity in Commodity.ALL:
		asks.append(ask(place, commodity))
		pays.append(pay(place, commodity))
	set_seen(place, asks, pays, world_time)


# Sets a Place's last-seen board: asks and pays in Commodity.ALL order, and its world-time stamp. For
# the CareerSave.
func set_seen(place: Location, asks: Array, pays: Array, at: float) -> void:
	var board := Board.new()
	board.asks = asks
	board.pays = pays
	board.at = at
	_seen[place_index(place)] = board


# What a Place asked for a Commodity when last seen; live while there.
func seen_ask(place: Location, commodity: Commodity) -> int:
	if is_at(place):
		return ask(place, commodity)
	return _seen[place_index(place)].asks[Commodity.ALL.find(commodity)]


# What a Place paid for a Commodity when last seen; live while there.
func seen_pay(place: Location, commodity: Commodity) -> int:
	if is_at(place):
		return pay(place, commodity)
	return _seen[place_index(place)].pays[Commodity.ALL.find(commodity)]


# The world time a Place's board was last recorded; now while there.
func seen_at(place: Location) -> float:
	return world_time if is_at(place) else _seen[place_index(place)].at


# A Place's Price age in whole in-game hours, rounded down.
func price_age_hours(place: Location) -> int:
	return hours_since(seen_at(place))


# Whole in-game hours since this world time, rounded down.
func hours_since(at: float) -> int:
	return floori((world_time - at) / HOUR_SECONDS)


# Market events

# The next draw fires now: a weighted random pick among the drawable entries, skipping any that would
# move a pair an event under way already moves, and the last entry drawn. Returns the entry fired, or
# null when none can be. The timer's next draw comes DRAW_GAP_MIN–DRAW_GAP_MAX after the drawn event
# ends. The Tester panel's NEXT MARKET EVENT, and the event timer.
func fire_next() -> EventPool.Entry:
	var busy := busy_pairs()
	var candidates: Array[EventPool.Entry] = []
	var total := 0.0
	for each in EventPool.ALL:
		if each.drawable() and each != last_drawn and not each.pairs().any(func(at: Vector2i) -> bool: return at in busy):
			candidates.append(each)
			total += each.weight
	if candidates.is_empty():
		return null
	var roll := rng.randf() * total
	var picked := candidates[-1]
	for each in candidates:
		roll -= each.weight
		if roll < 0.0:
			picked = each
			break
	last_drawn = picked
	var event := fire(picked)
	next_draw = event.ends() + rng.randf_range(DRAW_GAP_MIN, DRAW_GAP_MAX)
	return picked


# The event timer's first draw comes FIRST_DRAW_MIN–FIRST_DRAW_MAX from now, as a New career (or an
# older save without a timer) starts.
func schedule_first_draw() -> void:
	next_draw = world_time + rng.randf_range(FIRST_DRAW_MIN, FIRST_DRAW_MAX)


# The named entry fires now, whatever else is under way. For tests.
func fire_named(headline: String) -> Event:
	return fire(EventPool.named(headline))


# An entry fires now, rolling its hold, each Effect from its starting factor in `starts` (×1 for any
# not listed), and is announced as News; its Follow-up, if any, is set to roll after its delay. The
# CareerSave writes.
func fire(entry: EventPool.Entry, starts: Array[float] = []) -> Event:
	var event := add_event(entry, world_time, rng.randf_range(EVENT_HOLD_MIN, EVENT_HOLD_MAX), starts)
	if entry.follow_up:
		add_follow_up(entry, world_time + entry.follow_up.delay)
	var item := add_news(entry.headline, direction_line(entry), world_time)
	news_unseen = true
	news.emit(item)
	changed.emit()
	return event


# An event under way from this world time with this hold, its Effects' starting factors and those
# handed over, as fired or as the CareerSave restores it.
func add_event(entry: EventPool.Entry, started: float, hold: float, starts: Array[float] = [],
		handed: Array[int] = []) -> Event:
	var event := Event.new()
	event.entry = entry
	event.started = started
	event.hold = hold
	event.starts = starts.duplicate()
	event.handed = handed.duplicate()
	events.append(event)
	return event


# The Follow-up of this entry is due at this world time, as fired or as the CareerSave restores it.
func add_follow_up(after: EventPool.Entry, due: float) -> Pending:
	var follow_up := Pending.new()
	follow_up.after = after
	follow_up.due = due
	pending.append(follow_up)
	return follow_up


# Every Follow-up now due rolls its chance; one that comes up fires (`follow()`), one that doesn't
# is forgotten, with no News.
func roll_follow_ups() -> void:
	for follow_up in pending.duplicate():
		if world_time < follow_up.due:
			continue
		pending.erase(follow_up)
		if rng.randf() < follow_up.after.follow_up.chance:
			follow(follow_up.after)


# The Follow-up of this entry fires now, apart from the event timer, unless one of its Effects would
# move a pair an unrelated event under way moves: then it's skipped, with no News, and null returned.
# An Effect on a pair its parent (the newest event under way of that entry) still moves takes over:
# it starts from the parent's factor there, and the parent hands that Effect over.
func follow(after: EventPool.Entry) -> Event:
	var entry := EventPool.named(after.follow_up.entry)
	assert(entry != null, "No Event pool entry named %s" % after.follow_up.entry)
	var parent: Event = null
	for event in events:
		if event.entry == after:
			parent = event
	var held: Array[Vector2i] = []
	for event in events:
		if event != parent:
			held.append_array(event.pairs())
	var starts: Array[float] = []
	var taken: Array[int] = []
	for effect in entry.effects:
		if effect.pairs().any(func(at: Vector2i) -> bool: return at in held):
			return null
		var start := 1.0
		if parent:
			for i in parent.entry.effects.size():
				if parent.moves(i) and parent.entry.effects[i].pairs() == effect.pairs():
					start = parent.factor(i, world_time)
					taken.append(i)
		starts.append(start)
	if parent:
		parent.handed.append_array(taken)
	return fire(entry, starts)


# Every pair an event under way moves.
func busy_pairs() -> Array[Vector2i]:
	var busy: Array[Vector2i] = []
	for event in events:
		busy.append_array(event.pairs())
	return busy


# The headlines of the events under way, oldest first.
func event_headlines() -> PackedStringArray:
	var headlines := PackedStringArray()
	for event in events:
		headlines.append(event.entry.headline)
	return headlines


# News

# A News item on top of the list, as fired or as the CareerSave restores it (oldest first); only the
# newest MAX_NEWS are kept.
func add_news(headline: String, direction: String, at: float) -> News:
	var item := News.new()
	item.headline = headline
	item.direction = direction
	item.at = at
	news_list.push_front(item)
	news_list.resize(mini(news_list.size(), MAX_NEWS))
	return item


# A Market screen shows the News: none is unseen any more. The CareerSave writes.
func read_news() -> void:
	if news_unseen:
		news_unseen = false
		changed.emit()


# A News item's age in whole in-game hours, rounded down, as a Price age.
func news_age_hours(item: News) -> int:
	return hours_since(item.at)


# The kept News items' headlines, newest first.
func news_headlines() -> PackedStringArray:
	var headlines := PackedStringArray()
	for item in news_list:
		headlines.append(item.headline)
	return headlines


# Which way an entry sends prices where, never by how much: its Commodities grouped by direction and
# Place, in Effect order (`ORE AND MEDICINE PRICES RISING AT THE MINE`, `ELECTRONICS PRICES RISING
# EVERYWHERE`), the groups joined by commas; "" for a Rumour.
static func direction_line(entry: EventPool.Entry) -> String:
	# Each group's way and Place (`RISING AT THE MINE`), by first appearance, and its Commodity names.
	var groups: Dictionary[String, Array] = {}
	for effect in entry.effects:
		var where: String = NEWS_EVERYWHERE if effect.everywhere else NEWS_PLACES[Transaction.place_name(effect.place)]
		var key := (NEWS_RISING if effect.peak > 1.0 else NEWS_FALLING) % where
		if not groups.has(key):
			groups[key] = []
		groups[key].append(effect.commodity.name)
	var parts := PackedStringArray()
	for key in groups:
		var names := PackedStringArray(groups[key])
		var listed := names[-1] if names.size() == 1 else ", ".join(names.slice(0, -1)) + " AND " + names[-1]
		parts.append(NEWS_LINE % [listed, key])
	return ", ".join(parts)
