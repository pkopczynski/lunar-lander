class_name CareerSave
extends Node
# Saves the Career to one JSON file, `career.json` in `folder`, and restores it when the main scene
# is ready (ADR 0011). It owns the save file and its folder: nothing else reads or writes them. It
# only reads the Career's owners and restores them; it never decides gameplay (an Abandoned flight's
# fees are the Economy's `cancel_mission(true)`; Bankruptcy is the Economy's, and it only deletes).
#
# Saved: the balance, the newest `MAX_TRANSACTIONS` Transactions (the balance is stored on its own,
# so trimming never changes it), every owned ship (Ship type, name, fuel in tank (once any pumping is
# done), Condition, fitted upgrades by name, each fitted tier's wear, its parachute's pack, its
# Goods per Commodity name as its Crates and, for Delicate and Fragile ones, each Crate's condition), the per-type name counters, the ship in service, the offer
# pool with each offer's time left, the next offer number, the Contracts and the delivery phase, the
# planet clock (location, local time, drift count), the Market (each Place and Commodity pair's
# Wander and Saturation, by Place and Commodity name, its world time, each Place's last-seen
# prices with the world time they were seen at, the Market events under way (entry, start, hold),
# the last entry drawn, the event timer's next draw, the News list (headline, direction line, world
# time) and the unseen-News marker), the Debt clock (seconds in debt, the last stage shown by name and
# seconds since it was shown), and the flight-under-way marker
# (`flight_under_way`). Never flight physics: a restored ship in service is Docked at the station.
# Loading isn't kept: a save during it restores
# the Contracts not yet loaded (the fuel sold back stays sold). Tester mode is never saved.
#
# Abandoned flight: undocking sets the marker, holding the ship in service's fuel and Condition then;
# landing, docking, a crash and Stranded clear it. A save restored with it set was closed mid-flight:
# the ship gets that fuel and Condition back (it's Docked at the station anyway), each Contract
# aboard is cancelled for its fee marked ABANDONED (`Economy.cancel_mission(true)`) and the Office's
# main screen says so (`Office.flight_abandoned`); the settled Career is saved at once. A free flight
# costs nothing and shows nothing. A Test flight never sets it (it writes nothing).
#
# Unreadable saves: a corrupt `career.json` is renamed `BAD_FILE` (`corrupt`), and the Career starts
# fresh. A save with a newer `version` is never touched (`newer`): nothing is restored, written or
# deleted, so a stale tab can't destroy it. `has_save()` is false for both: CONTINUE is dimmed.
#
# When: `request()` on every Career change (`Economy.changed`, `Hangar.changed`, `Market.changed`),
# undocking, landing, docking, a crash and Stranded (settled already, so with Recovery applied).
# Requests in one frame
# make one write, at the end of it (`write()`), to a temporary file then renamed, so a failed write
# never corrupts the last good save. A Test flight writes nothing. `save_now()` writes at once (a New
# career), `delete()` removes the save. Bankruptcy, which the Economy decides (`Economy.bankrupt`), is
# the one gameplay path that deletes it (`end_career()`): at once, and nothing is written for that
# Career after it (`ended`). Money is read back with `int()` (JSON numbers come back as floats).
#
# Versions: the file carries `version` (`VERSION`); a save from an older version is brought up to
# date by `migrate()`, one step per version, before it's restored. Every release that changes the
# format bumps `VERSION` and adds its step there.
#
# `folder` is injectable before the scene is ready: tests point it at a throwaway folder, and "" turns
# saving off (the capture tool). Must stay below `Lander`, `Hangar`, `Economy`, `Office` and `Tester`
# in `main.tscn` (it restores them once they're ready) and above `TitleScreen` (which reads `has_save()`).
# Attached to `CareerSave`; process mode Always.

const FILE := "career.json"
const TEMP_FILE := "career.json.tmp"
const BAD_FILE := "career.bad.json"
const DEFAULT_FOLDER := "user://"
# The save format's version; bump it, and add a step to migrate(), whenever the format changes.
const VERSION := 6
const MAX_TRANSACTIONS := 200

const OFFER_FIELDS: Array[StringName] = [&"number", &"title", &"trader", &"passengers", &"cargo_mass",
	&"deadline", &"time_left", &"passenger_reward", &"cargo_reward"]
const TRANSACTION_FIELDS: Array[StringName] = [&"payout", &"reward", &"penalty", &"deadline",
	&"delivery_time", &"deadline_at", &"landed_at", &"delivered_to", &"destination", &"ship", &"cancelled",
	&"failed", &"abandoned", &"upgrade_name", &"upgrade_multiplier", &"value", &"upgrade_refunds", &"repair_cost",
	&"repaired", &"repair_rate", &"fuel_mass", &"fuel_price", &"fuel_multiplier", &"buy_back", &"place", &"place_markup",
	&"commodity", &"crates", &"first_price", &"last_price", &"crate_condition"]
const DELIVERY_FIELDS: Array[StringName] = [&"delivery_time", &"loaded_at", &"landed_at", &"unloading_left"]
const DEBT_FIELDS: Array[StringName] = [&"debt_seconds", &"stage_seconds"]

# Where the save lives; "" turns saving off. Set it before the scene is ready.
var folder := DEFAULT_FOLDER
var write_pending := false
# The flight-under-way marker: the ship in service's fuel and Condition at undocking, while a flight
# from the station is under way; empty otherwise.
var flight_under_way := {}
# The save couldn't be read and was set aside as BAD_FILE.
var corrupt := false
# The save was written by a newer version: it's never written over or deleted.
var newer := false
# The Career ended in Bankruptcy: its save is deleted and nothing more is written for it.
var ended := false

@onready var lander: Lander = $"../Lander"
@onready var hangar: Hangar = $"../Hangar"
@onready var economy: Economy = $"../Economy"
@onready var market: Market = $"../Market"
@onready var clock: PlanetClock = $"../PlanetClock"
@onready var office: Office = $"../Office"


func _ready() -> void:
	var data := read()
	if not data.is_empty():
		restore(data)
	economy.changed.connect(request)
	economy.bankrupt.connect(end_career)
	hangar.changed.connect(request)
	market.changed.connect(request)
	lander.undocked.connect(start_flight)
	for event: Signal in [lander.landed_on_pad, lander.docked_at_station, lander.crashed, lander.stranded]:
		event.connect(end_flight)


func path() -> String:
	return folder.path_join(FILE)


# A save this version can CONTINUE: not a newer version's, and not set aside as corrupt.
func has_save() -> bool:
	return folder != "" and not newer and FileAccess.file_exists(path())


# Undocking: a flight is under way, from the ship's fuel and Condition now. A Test flight's never is.
func start_flight() -> void:
	if hangar.test_flight:
		return
	flight_under_way = {"fuel": hangar.in_service.fuel, "condition": hangar.in_service.condition}
	request()


# Landing, docking, a crash or Stranded: no flight is under way any more.
func end_flight() -> void:
	flight_under_way = {}
	request()


# A Career change: the Career is written once, at the end of this frame.
func request() -> void:
	if write_pending:
		return
	write_pending = true
	write.call_deferred()


func write() -> void:
	write_pending = false
	if folder == "" or newer or ended or hangar.test_flight:
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var temp := folder.path_join(TEMP_FILE)
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(build(), "\t", false, true))
	file.close()
	DirAccess.rename_absolute(temp, path())


func save_now() -> void:
	write()


func delete() -> void:
	if has_save():
		DirAccess.remove_absolute(path())


# Bankruptcy (the Economy's `bankrupt`, which decides it): the save is deleted at once and this Career
# is never written again, so quitting can't undo it.
func end_career() -> void:
	ended = true
	delete()


# The save as a Dictionary, brought up to VERSION, or an empty one without a readable save. A
# corrupt one is set aside as BAD_FILE (`corrupt`); a newer version's is left alone (`newer`).
func read() -> Dictionary:
	if not has_save():
		return {}
	# A JSON instance reports a parse error without logging it.
	var json := JSON.new()
	var data: Variant = json.data if json.parse(FileAccess.get_file_as_string(path())) == OK else null
	if not readable(data):
		set_aside()
		return {}
	if int(data.version) > VERSION:
		newer = true
		return {}
	return migrate(data)


# A Dictionary with a numeric `version` whose sections, where present, are Dictionaries.
static func readable(data: Variant) -> bool:
	if not data is Dictionary or not (data.get("version") is float or data.get("version") is int):
		return false
	for section: String in ["economy", "hangar", "clock", "market", "flight_under_way"]:
		if data.has(section) and not data[section] is Dictionary:
			return false
	return true


func set_aside() -> void:
	corrupt = true
	var bad := folder.path_join(BAD_FILE)
	if FileAccess.file_exists(bad):
		DirAccess.remove_absolute(bad)
	DirAccess.rename_absolute(path(), bad)


# Brings a save from an older version up to VERSION, one step per version. A new step goes at the
# end as `if version == 3: ...` then `version = 4`.
static func migrate(data: Dictionary) -> Dictionary:
	var version := int(data.version)
	# 1 → 2: the flight-under-way marker. A version 1 save had none, so no flight was under way.
	if version == 1:
		data.flight_under_way = {}
		version = 2
	# 2 → 3: Goods and the Market. A version 2 save had neither: every hold is empty and the Market
	# starts fresh, as a new Career's does.
	if version == 2:
		data.market = {}
		version = 3
	# 3 → 4: Crate condition and prices that wander. A version 3 save held each Commodity's Goods as a
	# count of Crates, all intact: each becomes {"crates": n} without conditions. Its Wander never moved
	# from ×1, so it's dropped: each pair starts at a random point in its band, as a new Career's does.
	# Saturation is kept, and world time starts at 0. (Goods and Saturation are kept, not wiped: version 3
	# saves come from 0.23.0, where players already hold Crates.) It had no last-seen prices: every Place is seen
	# as loaded (`restore_market()`), as a new Career sees them at its start.
	if version == 3:
		var hangar_data: Variant = data.get("hangar", {})
		if hangar_data is Dictionary:
			for ship_data: Variant in hangar_data.get("ships", []):
				var goods: Variant = ship_data.get("goods", {}) if ship_data is Dictionary else null
				if goods is Dictionary:
					for commodity_name: String in goods:
						goods[commodity_name] = {"crates": goods[commodity_name]}
		var market_data: Variant = data.get("market", {})
		if market_data is Dictionary:
			for pairs: Variant in market_data.values():
				if pairs is Dictionary:
					for pair: Variant in pairs.values():
						if pair is Dictionary:
							pair.erase("wander")
		version = 4
	# 4 → 5: Market events, Follow-ups, the event timer and News. A version 4 save had none: no event
	# is under way, no Follow-up pending, none was drawn yet, and there's no News, none unseen. It
	# holds no next draw either, so loading it rolls the first draw 3–5 min out (`restore_market()`),
	# as a New career does.
	if version == 4:
		var market_data: Variant = data.get("market", {})
		if market_data is Dictionary:
			market_data.events = []
			market_data.follow_ups = []
			market_data.last_drawn = ""
			market_data.news = []
			market_data.news_unseen = false
		version = 5
	# 5 → 6: the Debt clock. A version 5 save had none: its clock starts at zero (starting now, if its
	# balance is already below €0), with no stage shown.
	if version == 5:
		var economy_data: Variant = data.get("economy", {})
		if economy_data is Dictionary:
			economy_data.debt_seconds = 0.0
			economy_data.stage_seconds = 0.0
			economy_data.debt_stage = "NONE"
		version = 6
	data.version = version
	return data


# Building the save

func build() -> Dictionary:
	return {
		"version": VERSION,
		"economy": build_economy(),
		"hangar": build_hangar(),
		"clock": {"location": clock.location.name, "minutes": clock.minutes, "drift": clock.drift},
		"market": build_market(),
		"flight_under_way": flight_under_way,
	}


func build_economy() -> Dictionary:
	var transactions: Array[Dictionary] = []
	for transaction in economy.transactions.slice(0, MAX_TRANSACTIONS):
		transactions.append(build_transaction(transaction))
	var data := {
		"balance": economy.balance,
		"transactions": transactions,
		"offers": economy.offers.map(build_offer),
		"contracts": economy.contracts.map(build_offer),
		"last_offer_number": economy.last_offer_number,
		"next_offer_left": economy.next_offer_left,
		# Loading isn't kept: its Contracts come back not yet loaded.
		"phase": Economy.Phase.find_key(Economy.Phase.NONE if economy.phase == Economy.Phase.LOADING else economy.phase),
		"landed_location": economy.landed_location.name if economy.landed_location else "",
		"debt_stage": Economy.DebtStage.find_key(economy.debt_stage),
	}
	data.merge(fields_of(economy, DELIVERY_FIELDS))
	data.merge(fields_of(economy, DEBT_FIELDS))
	return data


static func build_offer(offer: TransportOffer) -> Dictionary:
	var data := fields_of(offer, OFFER_FIELDS)
	data.destination = offer.destination.name
	return data


static func build_transaction(transaction: Transaction) -> Dictionary:
	var data := fields_of(transaction, TRANSACTION_FIELDS)
	data.kind = Transaction.Kind.find_key(transaction.kind)
	if transaction.contract:
		data.contract = build_offer(transaction.contract)
	return data


func build_hangar() -> Dictionary:
	var ships: Array[Dictionary] = []
	for ship in hangar.ships:
		var wear := {}
		for tier: Upgrade in ship.wear:
			wear[tier.name] = {"seconds_flown": ship.wear[tier].seconds_flown, "wrecks": ship.wear[tier].wrecks}
		ships.append({
			"type": ship.ship_type.name,
			"name": ship.name,
			"fuel": hangar.fuel_after_pumping(ship),
			"condition": ship.condition,
			"upgrades": ship.upgrades.map(func(upgrade: Upgrade) -> String: return upgrade.name),
			"wear": wear,
			"parachute_packed": ship.parachute_packed,
			"goods": build_goods(ship),
		})
	var last_numbers := {}
	for type: ShipType in hangar.last_numbers:
		last_numbers[type.name] = hangar.last_numbers[type]
	return {"ships": ships, "in_service": hangar.ships.find(hangar.in_service), "last_numbers": last_numbers}


# Crates per Commodity name.
static func build_goods(ship: OwnedShip) -> Dictionary:
	var goods := {}
	for commodity: Commodity in ship.goods:
		var entry := {"crates": ship.goods[commodity]}
		if commodity.fragility != Commodity.Fragility.STURDY:
			entry.conditions = ship.conditions(commodity)
		goods[commodity.name] = entry
	return goods


# Per Place name, per Commodity name: its Wander and Saturation; the world time (`world_time`); per
# Place name its last-seen prices (`last_seen`: `asks` and `pays` per Commodity name, and the world
# time they were seen at, `seen_at`); the Market events under way (`events`: each one's entry by
# headline, the world time it `started`, the `hold` it rolled, each Effect's starting factor `starts`
# and the Effects it `handed` over to its Follow-up, by index), the pending Follow-ups (`follow_ups`:
# each one's entry it follows from by headline, `after`, and the world time it's `due`), the last entry drawn
# (`last_drawn`, its headline, "" before any draw), the event timer's next draw (`next_draw`, a world
# time), the News (`news`, newest first: each item's `headline`, `direction` line and the world time
# `at` it appeared) and `news_unseen`.
func build_market() -> Dictionary:
	var last_seen := {}
	var events := []
	for event in market.events:
		events.append({"entry": event.entry.headline, "started": event.started, "hold": event.hold,
			"starts": event.starts, "handed": event.handed})
	var follow_ups := []
	for follow_up in market.pending:
		follow_ups.append({"after": follow_up.after.headline, "due": follow_up.due})
	var news := []
	for item in market.news_list:
		news.append({"headline": item.headline, "direction": item.direction, "at": item.at})
	var data := {"world_time": market.world_time, "last_seen": last_seen, "events": events,
		"follow_ups": follow_ups, "last_drawn": market.last_drawn.headline if market.last_drawn else "",
		"next_draw": market.next_draw, "news": news, "news_unseen": market.news_unseen}
	for place in Market.places():
		var pairs := {}
		var asks := {}
		var pays := {}
		for commodity in Commodity.ALL:
			pairs[commodity.name] = {"wander": market.wander(place, commodity),
				"saturation": market.saturation(place, commodity)}
			asks[commodity.name] = market.seen_ask(place, commodity)
			pays[commodity.name] = market.seen_pay(place, commodity)
		data[Transaction.place_name(place)] = pairs
		last_seen[Transaction.place_name(place)] = {"seen_at": market.seen_at(place), "asks": asks, "pays": pays}
	return data


static func fields_of(object: Object, names: Array[StringName]) -> Dictionary:
	var data := {}
	for name in names:
		data[name] = object.get(name)
	return data


# Restoring

func restore(data: Dictionary) -> void:
	var clock_data: Dictionary = data.get("clock", {})
	clock.minutes = float(clock_data.get("minutes", clock.minutes))
	clock.move_to(location_named(clock_data.get("location", ""), Location.VALLEY))
	clock.drift = float(clock_data.get("drift", 0.0))
	restore_hangar(data.get("hangar", {}))
	restore_economy(data.get("economy", {}))
	restore_market(data.get("market", {}))
	var flight: Variant = data.get("flight_under_way", {})
	if flight is Dictionary and not flight.is_empty():
		abandon_flight(flight)


# The game closed mid-flight: an Abandoned flight. The ship is back as it undocked, its Contracts
# are cancelled, marked ABANDONED, and the settled Career is saved so it's settled only once.
func abandon_flight(flight: Dictionary) -> void:
	var ship := hangar.in_service
	ship.fuel = float(flight.get("fuel", ship.fuel))
	ship.condition = float(flight.get("condition", ship.condition))
	if economy.mission_under_way():
		economy.cancel_mission(true)
		office.flight_abandoned = true
	request()


func restore_hangar(data: Dictionary) -> void:
	var ships: Array[OwnedShip] = []
	for ship_data: Dictionary in data.get("ships", []):
		var type := ship_type_named(ship_data.get("type", ""))
		if type == null:
			continue
		var ship := OwnedShip.new(type, 0)
		ship.name = ship_data.get("name", ship.name)
		var fitted: Array[Upgrade] = []
		for upgrade_name: String in ship_data.get("upgrades", []):
			var upgrade := upgrade_named(upgrade_name)
			if upgrade:
				fitted.append(upgrade)
		ship.refit(fitted)
		var wear: Dictionary = ship_data.get("wear", {})
		for tier_name: String in wear:
			var tier := upgrade_named(tier_name)
			if tier:
				ship.wear_of(tier).seconds_flown = float(wear[tier_name].get("seconds_flown", 0.0))
				ship.wear_of(tier).wrecks = int(wear[tier_name].get("wrecks", 0))
		ship.fuel = float(ship_data.get("fuel", ship.fuel))
		ship.condition = float(ship_data.get("condition", 1.0))
		ship.parachute_packed = bool(ship_data.get("parachute_packed", true))
		restore_goods(ship, ship_data.get("goods", {}))
		ships.append(ship)
	if ships.is_empty():
		return
	var last_numbers: Dictionary[ShipType, int] = {}
	var numbers: Dictionary = data.get("last_numbers", {})
	for type_name: String in numbers:
		var type := ship_type_named(type_name)
		if type:
			last_numbers[type] = int(numbers[type_name])
	hangar.restore(ships, ships[clampi(int(data.get("in_service", 0)), 0, ships.size() - 1)], last_numbers)


# An owned ship's Goods: per Commodity name, its Crates and, for Delicate and Fragile ones, each
# Crate's condition (one missing is intact).
static func restore_goods(ship: OwnedShip, goods: Variant) -> void:
	if not goods is Dictionary:
		return
	for commodity_name: String in goods:
		var commodity := commodity_named(commodity_name)
		var entry: Variant = goods[commodity_name]
		if commodity == null or not entry is Dictionary:
			continue
		var conditions: Array[float] = []
		var saved: Variant = entry.get("conditions", [])
		for i in maxi(int(entry.get("crates", 0)), 0):
			var condition := 1.0
			if saved is Array and i < saved.size() and (saved[i] is float or saved[i] is int):
				condition = clampf(float(saved[i]), OwnedShip.CRATE_LOST_BELOW, 1.0)
			conditions.append(condition)
		ship.put_crates(commodity, conditions)


func restore_economy(data: Dictionary) -> void:
	if data.is_empty():
		return
	var transactions: Array[Transaction] = []
	for transaction_data: Dictionary in data.get("transactions", []):
		transactions.append(restore_transaction(transaction_data))
	var offers: Array[TransportOffer] = []
	for offer_data: Dictionary in data.get("offers", []):
		offers.append(restore_offer(offer_data))
	var contracts: Array[TransportOffer] = []
	for offer_data: Dictionary in data.get("contracts", []):
		contracts.append(restore_offer(offer_data))
	economy.balance = int(data.get("balance", economy.balance))
	economy.transactions = transactions
	economy.offers = offers
	economy.contracts = contracts
	economy.last_offer_number = int(data.get("last_offer_number", offers.size()))
	economy.next_offer_left = float(data.get("next_offer_left", 0.0))
	set_fields(economy, data, DELIVERY_FIELDS)
	economy.landed_location = location_named(data.get("landed_location", ""), null)
	set_fields(economy, data, DEBT_FIELDS)
	var stage: Variant = Economy.DebtStage.get(data.get("debt_stage", "NONE"))
	economy.debt_stage = stage if stage != null else Economy.DebtStage.NONE
	var phase: Variant = Economy.Phase.get(data.get("phase", "NONE"))
	economy.resume(phase if phase != null else Economy.Phase.NONE)


# A pair or factor the save doesn't hold keeps the Market's own: a New career's. Events whose entry
# the Event pool no longer has are dropped, and so are pending Follow-ups whose entry no longer leads
# to one; News keeps its saved words. Every Place is seen as
# restored, then the save's last-seen prices replace that where it holds them whole: a save without
# them (an older one) has seen every Place on load. A save without the event timer's next draw (an
# older one) has its first draw rolled from the restored world time, as a New career does.
func restore_market(data: Dictionary) -> void:
	market.world_time = float(data.get("world_time", 0.0))
	for place in Market.places():
		var pairs: Variant = data.get(Transaction.place_name(place), {})
		if not pairs is Dictionary:
			continue
		for commodity in Commodity.ALL:
			var pair: Variant = pairs.get(commodity.name, {})
			if not pair is Dictionary:
				continue
			if pair.has("wander"):
				market.set_wander(place, commodity, float(pair.wander))
			if pair.has("saturation"):
				market.set_saturation(place, commodity, float(pair.saturation))
	var events: Variant = data.get("events", [])
	if events is Array:
		for event: Variant in events:
			var entry := EventPool.named(str(event.get("entry", ""))) if event is Dictionary else null
			if entry:
				var starts: Array[float] = []
				for start: Variant in event.get("starts", []):
					starts.append(float(start))
				var handed: Array[int] = []
				for index: Variant in event.get("handed", []):
					handed.append(int(index))
				market.add_event(entry, float(event.get("started", market.world_time)),
					float(event.get("hold", Market.EVENT_HOLD_MIN)), starts, handed)
	var follow_ups: Variant = data.get("follow_ups", [])
	if follow_ups is Array:
		for follow_up: Variant in follow_ups:
			var after := EventPool.named(str(follow_up.get("after", ""))) if follow_up is Dictionary else null
			if after and after.follow_up:
				market.add_follow_up(after, float(follow_up.get("due", market.world_time)))
	market.last_drawn = EventPool.named(str(data.get("last_drawn", "")))
	if data.has("next_draw"):
		market.next_draw = float(data.next_draw)
	else:
		market.schedule_first_draw()
	var news: Variant = data.get("news", [])
	if news is Array:
		for i in range(news.size() - 1, -1, -1):
			var item: Variant = news[i]
			if item is Dictionary:
				market.add_news(str(item.get("headline", "")), str(item.get("direction", "")),
					float(item.get("at", market.world_time)))
	market.news_unseen = bool(data.get("news_unseen", false))
	market.see_all()
	var last_seen: Variant = data.get("last_seen", {})
	if last_seen is Dictionary:
		for place in Market.places():
			restore_seen(place, last_seen.get(Transaction.place_name(place)))


# A Place's last-seen prices, if the save holds a price for every Commodity.
func restore_seen(place: Location, seen: Variant) -> void:
	if not seen is Dictionary or not seen.get("asks") is Dictionary or not seen.get("pays") is Dictionary:
		return
	var asks := []
	var pays := []
	for commodity in Commodity.ALL:
		var ask: Variant = seen.asks.get(commodity.name)
		var pay: Variant = seen.pays.get(commodity.name)
		if not (ask is float or ask is int) or not (pay is float or pay is int):
			return
		asks.append(int(ask))
		pays.append(int(pay))
	market.set_seen(place, asks, pays, float(seen.get("seen_at", market.world_time)))


static func restore_offer(data: Dictionary) -> TransportOffer:
	var offer := TransportOffer.new()
	set_fields(offer, data, OFFER_FIELDS)
	offer.destination = location_named(data.get("destination", ""), Location.VALLEY)
	return offer


static func restore_transaction(data: Dictionary) -> Transaction:
	var transaction := Transaction.new()
	set_fields(transaction, data, TRANSACTION_FIELDS)
	var kind: Variant = Transaction.Kind.get(data.get("kind", ""))
	transaction.kind = kind if kind != null else Transaction.Kind.CONTRACT
	if data.get("contract") is Dictionary:
		transaction.contract = restore_offer(data.contract)
	return transaction


# Sets each field the save holds, as the field's own type: JSON gives every number back as a float.
static func set_fields(object: Object, data: Dictionary, names: Array[StringName]) -> void:
	for name in names:
		if not data.has(name):
			continue
		var value: Variant = data[name]
		match typeof(object.get(name)):
			TYPE_INT:
				value = int(value)
			TYPE_FLOAT:
				value = float(value)
		object.set(name, value)


static func location_named(name: String, otherwise: Location) -> Location:
	for location in Location.ALL:
		if location.name == name:
			return location
	return otherwise


static func ship_type_named(name: String) -> ShipType:
	for type in ShipType.ALL:
		if type.name == name:
			return type
	return null


static func commodity_named(name: String) -> Commodity:
	for commodity in Commodity.ALL:
		if commodity.name == name:
			return commodity
	return null


static func upgrade_named(name: String) -> Upgrade:
	for upgrade in Upgrade.ALL:
		if upgrade.name == name:
			return upgrade
	return null
