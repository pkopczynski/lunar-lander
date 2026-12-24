class_name HangarScreen
extends RefCounted
# The Office's HANGAR screen and each owned ship's Ship page (`HANGAR // SPARROW 1`).
#
# The Hangar is a table of berths headed `BERTHS n/4`: one row per owned ship (name and IN SERVICE,
# Condition, fuel in litres, parachute, number of upgrades), then a dim row per empty berth. Up/Down
# move, Return on a ship opens its Ship page, Return on an empty berth opens the Shipyard.
#
# The Ship page shows the ship's name, IN SERVICE tag, wireframe and fitted upgrades (NO UPGRADES
# when none) on the left,
# CONDITION, FUEL, DRY MASS, CARGO, GOODS (Crates aboard), PARACHUTE (PACKED, USED in red, or – without one) and VALUE in
# the middle, and its actions in a column on the right: PUT IN SERVICE (the Ship swap: free and instant, each ship keeps its own fuel; blocked with
# Contracts and for a Wreck), UPGRADES (opens its `UpgradesScreen`, whose offers carry their own
# blocks), FUEL (opens its `FuelScreen`; blocked for a Wreck), REPAIR €x (instant and always full, at the ship's `repair_cost(place)`, the station's in the Office;
# allowed with Contracts and on credit, its confirm warning in red when it ends below €0; blocked with
# NO DAMAGE at 100%), REPACK PARACHUTE €x (shown only with a parachute fitted: a Parachute repack at
# the ship's `repack_price()`; allowed with Contracts, as it changes no mass; blocked for a Wreck, with
# ALREADY PACKED, and when the balance can't pay it), TEST FLIGHT (a free Test flight of this ship from the
# station, `Office.start_test_flight()`; blocked for a Wreck and with Contracts), TRANSFER GOODS (only on a
# berthed ship's page: opens its `TransferScreen`; blocked when either ship is a Wreck, `WRECK IN SERVICE` for the ship in service; allowed with
# Contracts) and SELL €x (blocked for the ship in service and for a ship holding Goods; allowed in debt). In a pad's
# Workshop the page is the Landed ship's and shows only FUEL and REPAIR, at that pad's place markup,
# and MARKET under them (that pad's Market, `Office.Screen.MARKET` without tabs, tagged NEWS while
# there's unseen News, `tags()`); Escape there leaves the Workshop. A Wreck's
# Condition reads WRECKED in red. Every action asks first;
# a blocked one is dimmed, and Return on it only shows its red reason under it, until the cursor
# moves or the page is left (`reasons()`, `shown_reason()`). Escape goes
# back to the berths table. The Office creates it and calls it while either screen shows; it calls
# the Hangar's and the Economy's named operations and never edits a ship. It draws in the Office's
# palette (`Office.palette`), so a Workshop's page is orange.

enum Action { PUT_IN_SERVICE, UPGRADES, FUEL, REPAIR, REPACK_PARACHUTE, TEST_FLIGHT, TRANSFER_GOODS, SELL, MARKET }

const BERTHS_TEXT := "BERTHS %d/%d"
const EMPTY_BERTH_TEXT := "EMPTY BERTH: BUY A SHIP IN THE SHIPYARD"
const COLUMNS := ["SHIP", "CONDITION", "FUEL", "PARACHUTE", "UPGRADES"]
# Where each column starts, as a share of the table's width.
const COLUMN_SHARES := [0.0, 0.4, 0.55, 0.72, 0.87]
const NO_PARACHUTE := "–"
const PACKED_TEXT := "PACKED"
const USED_TEXT := "USED"
const NO_UPGRADES := "NO UPGRADES"
# The only actions a Workshop sells.
const WORKSHOP_ACTIONS: Array[Action] = [Action.FUEL, Action.REPAIR, Action.MARKET]
const ACTION_LABELS := {Action.PUT_IN_SERVICE: "PUT IN SERVICE", Action.UPGRADES: "UPGRADES", Action.FUEL: "FUEL", Action.REPAIR: "REPAIR ",
	Action.REPACK_PARACHUTE: "REPACK PARACHUTE ", Action.TEST_FLIGHT: "TEST FLIGHT",
	Action.TRANSFER_GOODS: "TRANSFER GOODS", Action.SELL: "SELL ",
	Action.MARKET: "MARKET"}
const SERVICE_QUESTION := "PUT %s IN SERVICE?"
const SELL_QUESTION := "SELL %s FOR %s?"
const REPAIR_QUESTION := "REPAIR %s FOR %s?"
const REPAIRED_NOTICE := "%s REPAIRED"
const REPACK_QUESTION := "REPACK %s'S PARACHUTE FOR %s?"
const REPACKED_NOTICE := "%s'S PARACHUTE REPACKED"
const TEST_FLIGHT_QUESTION := "TEST-FLY %s?"
# The confirm's red line when paying would take the balance below €0.
const DEBT_WARNING := "THIS LEAVES YOU AT %s"
const NO_DAMAGE := "NO DAMAGE"
const ALREADY_PACKED := "ALREADY PACKED"
const ALREADY_IN_SERVICE := "ALREADY IN SERVICE"
const CONTRACTS_LOCK := "LOCKED: CONTRACTS ACCEPTED"
const IN_SERVICE_CANT_BE_SOLD := "THE SHIP IN SERVICE CAN'T BE SOLD"
const WRECK_REASON := "WRECK: REPAIR IT FIRST"
const WRECK_IN_SERVICE_REASON := "WRECK IN SERVICE: REPAIR IT FIRST"
const GOODS_ABOARD := "SELL OR TRANSFER ITS GOODS FIRST"

const ROW_HEIGHT := TransportOffersScreen.ROW_HEIGHT
const ROW_PADDING := TransportOffersScreen.ROW_PADDING
# Space above and below the rule under the column headings.
const HEADING_RULE_GAP := 8.0
const ACTION_SIZE := Vector2(300, 36)
# From the top of one action's button to the next, leaving a line for its reason.
const ACTION_STEP := 36.0 + 2.0 * Office.LINE_GAP + Office.TEXT_SIZE
# Under a button, at least: its reason's line and a small gap before the next button.
const REASON_SPACE := Office.LINE_GAP + Office.TEXT_SIZE + 4.0
const STATUS_LABEL_WIDTH := 140.0

var office: Office
var hangar: Hangar
var economy: Economy
# The berth row under the cursor in the table.
var row := 0
# The ship whose page is open, and the action under its cursor.
var ship: OwnedShip
var action := Action.PUT_IN_SERVICE
# Whether Return on the blocked action under the cursor showed its reason; moving or opening the
# page hides it again.
var reason_revealed := false


func _init(owner: Office, owner_hangar: Hangar, owner_economy: Economy) -> void:
	office = owner
	hangar = owner_hangar
	economy = owner_economy


func open_page(owned: OwnedShip, at := Action.PUT_IN_SERVICE) -> void:
	ship = owned
	action = at
	reason_revealed = false
	row = hangar.ships.find(owned)


# Returns whether it used the event; Escape on the berths table is left to the Office.
func handle_input(event: InputEvent) -> bool:
	if office.screen == Office.Screen.SHIP_PAGE:
		return handle_page_input(event)
	if event.is_action_pressed("ui_up"):
		row = maxi(row - 1, 0)
	elif event.is_action_pressed("ui_down"):
		row = mini(row + 1, Hangar.BERTHS - 1)
	elif event.is_action_pressed("ui_accept"):
		if row < hangar.ships.size():
			office.open_ship_page(hangar.ships[row])
		else:
			office.open_screen(Office.Screen.SHIPYARD)
	else:
		return false
	return true


func handle_page_input(event: InputEvent) -> bool:
	var shown := shown_actions()
	var index := shown.find(action)
	if event.is_action_pressed("ui_up"):
		move_to(shown[maxi(index - 1, 0)])
	elif event.is_action_pressed("ui_down"):
		move_to(shown[mini(index + 1, shown.size() - 1)])
	elif event.is_action_pressed("ui_accept"):
		take_action()
	elif event.is_action_pressed("ui_cancel"):
		if office.in_workshop():
			office.leave_workshop()
		else:
			office.open_screen(Office.Screen.HANGAR)
	else:
		return false
	return true


func move_to(which: Action) -> void:
	if which != action:
		reason_revealed = false
	action = which


func take_action() -> void:
	if action_reason(action) != "":
		reason_revealed = true
		return
	var owned := ship
	match action:
		Action.PUT_IN_SERVICE:
			office.ask(SERVICE_QUESTION % owned.name, "", func() -> void: hangar.put_in_service(owned))
		Action.UPGRADES:
			office.open_upgrades_screen(owned)
		Action.FUEL:
			office.open_fuel_screen(owned)
		Action.MARKET:
			office.open_screen(Office.Screen.MARKET)
		Action.TRANSFER_GOODS:
			office.open_transfer_screen(owned)
		Action.REPAIR:
			var place := office.place
			var cost := owned.repair_cost(place)
			var after := economy.balance - cost
			office.ask(REPAIR_QUESTION % [owned.name, "%s"], Economy.eur(cost), func() -> void:
				economy.pay_for_repair(owned, place)
				hangar.repair(owned)
				office.show_notice(REPAIRED_NOTICE % owned.name),
				DEBT_WARNING % Economy.eur(after) if after < 0 else "")
		Action.REPACK_PARACHUTE:
			office.ask(REPACK_QUESTION % [owned.name, "%s"], Economy.eur(owned.repack_price()), func() -> void:
				economy.pay_for_repack(owned)
				hangar.repack(owned)
				office.show_notice(REPACKED_NOTICE % owned.name))
		Action.TEST_FLIGHT:
			office.ask(TEST_FLIGHT_QUESTION % owned.name, "", func() -> void: office.start_test_flight(owned))
		Action.SELL:
			office.ask(SELL_QUESTION % [owned.name, "%s"], Economy.eur(owned.sale_price()), func() -> void:
				economy.get_paid_for_ship(owned)
				hangar.sell(owned)
				row = mini(row, hangar.ships.size() - 1)
				office.open_screen(Office.Screen.HANGAR))


# Observable state

func berths_text() -> String:
	return BERTHS_TEXT % [hangar.ships.size(), Hangar.BERTHS]


# One per berth, its columns split by two spaces: SPARROW 1 IN SERVICE  100%  6 250 L  –  0, then
# the empty berths.
func rows() -> PackedStringArray:
	var texts := PackedStringArray()
	for owned in hangar.ships:
		texts.append("  ".join(row_cells(owned)))
	for i in Hangar.BERTHS - hangar.ships.size():
		texts.append(EMPTY_BERTH_TEXT)
	return texts


func row_cells(owned: OwnedShip) -> PackedStringArray:
	var title := owned.name
	if owned == hangar.in_service:
		title += " " + Office.IN_SERVICE_TEXT
	return PackedStringArray([title, condition_text(owned), Office.litres(owned.fuel), parachute_text(owned),
		str(owned.upgrades.size())])


# The Ship page's text, top to bottom and left to right, as label and value lines.
func page_lines() -> PackedStringArray:
	var texts := PackedStringArray([ship.name])
	if ship == hangar.in_service:
		texts.append(Office.IN_SERVICE_TEXT)
	texts.append_array(fitted_lines())
	for pair: Array in status():
		texts.append("%s %s" % pair)
	return texts


func status() -> Array[Array]:
	return [["CONDITION", condition_text(ship)],
		["FUEL", "%s / %s" % [Office.litres(ship.fuel).trim_suffix(" L"), Office.litres(ship.tank())]],
		["DRY MASS", Office.kg(ship.dry_mass())], ["CARGO", Office.kg(ship.full_tank_cargo())],
		["GOODS", MarketScreen.CRATES_TEXT % ship.crates_aboard()],
		["PARACHUTE", parachute_text(ship)], ["VALUE", Economy.eur(ship.value())]]


# The fitted upgrades' names, in the order fitted, or NO UPGRADES.
func fitted_lines() -> PackedStringArray:
	var names := PackedStringArray()
	for upgrade in ship.upgrades:
		names.append(upgrade.name)
	return names if not names.is_empty() else PackedStringArray([NO_UPGRADES])


# The actions the page shows: all but MARKET in the Office (REPACK PARACHUTE only with a parachute
# fitted, TRANSFER GOODS only on a berthed ship's page), FUEL, REPAIR and MARKET in a Workshop.
func shown_actions() -> Array[Action]:
	if office.in_workshop():
		return WORKSHOP_ACTIONS
	var all: Array[Action] = []
	all.assign(Action.values())
	all.erase(Action.MARKET)
	if not ship.has_parachute():
		all.erase(Action.REPACK_PARACHUTE)
	if ship == hangar.in_service:
		all.erase(Action.TRANSFER_GOODS)
	return all


# The action column's labels, top to bottom: PUT IN SERVICE, FUEL, REPAIR €62 500, SELL €125 000
# (FUEL, REPAIR €x and MARKET in a Workshop).
func actions() -> PackedStringArray:
	var texts := PackedStringArray()
	for each: Action in shown_actions():
		texts.append(label_of(each))
	return texts


func selected_action() -> String:
	return label_of(action)


# One action's label with its price: REPAIR €62 500.
func label_of(which: Action) -> String:
	return ACTION_LABELS[which] + action_price(which)


# Each shown action's tag, top to bottom: NEWS on a Workshop's MARKET while there's unseen News, else "".
func tags() -> PackedStringArray:
	var texts := PackedStringArray()
	for each: Action in shown_actions():
		texts.append(Office.NEWS_TAG if each == Action.MARKET and office.market.news_unseen else "")
	return texts


# The red reason under each action: only the selected one's, after Return on it while it's blocked.
func reasons() -> PackedStringArray:
	var texts := PackedStringArray()
	for each: Action in shown_actions():
		texts.append(shown_reason() if each == action else "")
	return texts


# The one red reason showing, under the selected action, or "".
func shown_reason() -> String:
	return action_reason(action) if reason_revealed else ""


# The dimmed (blocked) actions' labels, top to bottom.
func blocked() -> PackedStringArray:
	var texts := PackedStringArray()
	for each: Action in shown_actions():
		if action_reason(each) != "":
			texts.append(label_of(each))
	return texts


# Why the player can't take this action, "" when they can; a blocked action is dimmed and this
# shows under it only after Return on it.
func action_reason(which: Action) -> String:
	match which:
		Action.PUT_IN_SERVICE:
			if ship == hangar.in_service:
				return ALREADY_IN_SERVICE
			if ship.is_wreck():
				return WRECK_REASON
			if not economy.contracts.is_empty():
				return CONTRACTS_LOCK
		Action.FUEL:
			if ship.is_wreck():
				return WRECK_REASON
		Action.REPAIR:
			if ship.condition >= 1.0:
				return NO_DAMAGE
		Action.REPACK_PARACHUTE:
			if ship.is_wreck():
				return WRECK_REASON
			if ship.parachute_packed:
				return ALREADY_PACKED
			var short := economy.shortfall(ship.repack_price())
			if short > 0:
				return ShipyardScreen.NOT_ENOUGH_MONEY % Economy.eur(short)
		Action.TEST_FLIGHT:
			if ship.is_wreck():
				return WRECK_REASON
			if not economy.contracts.is_empty():
				return CONTRACTS_LOCK
		Action.TRANSFER_GOODS:
			if ship.is_wreck():
				return WRECK_REASON
			if hangar.in_service.is_wreck():
				return WRECK_IN_SERVICE_REASON
		Action.SELL:
			if ship == hangar.in_service:
				return IN_SERVICE_CANT_BE_SOLD
			if ship.crates_aboard() > 0:
				return GOODS_ABOARD
	return ""


func action_price(which: Action) -> String:
	match which:
		Action.REPAIR:
			return Economy.eur(ship.repair_cost(office.place))
		Action.REPACK_PARACHUTE:
			return Economy.eur(ship.repack_price())
		Action.SELL:
			return Economy.eur(ship.sale_price())
	return ""


# The status values drawn red: a Wreck's Condition and a used parachute.
static func is_alarming(text: String) -> bool:
	return text in [Office.WRECKED_TEXT, USED_TEXT]


# PACKED, USED (drawn red), or – without a parachute.
static func parachute_text(owned: OwnedShip) -> String:
	if not owned.has_parachute():
		return NO_PARACHUTE
	return PACKED_TEXT if owned.parachute_packed else USED_TEXT


# 87%, or WRECKED (drawn red) for a Wreck.
static func condition_text(owned: OwnedShip) -> String:
	if owned.is_wreck():
		return Office.WRECKED_TEXT
	return "%d%%" % roundi(owned.condition * 100.0)


# Drawing

func draw(area: Rect2) -> void:
	if office.screen == Office.Screen.SHIP_PAGE:
		draw_page(area)
	else:
		draw_table(area)


# BERTHS n/4, the column headings in green over a rule, then one row per berth; the selected
# row is inverted.
func draw_table(area: Rect2) -> void:
	var y := area.position.y + Office.TEXT_SIZE
	office.draw_text(berths_text(), Vector2(area.position.x, y), Office.TEXT_SIZE, -1.0,
		HORIZONTAL_ALIGNMENT_LEFT, office.palette.value)
	y += Office.LINE_GAP
	var width := area.size.x - 2.0 * ROW_PADDING
	var heading := Rect2(area.position.x, y, area.size.x, ROW_HEIGHT)
	draw_cells(PackedStringArray(COLUMNS), heading, width, office.palette.ink, office.palette.ink)
	y += ROW_HEIGHT + HEADING_RULE_GAP
	office.terminal.draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), office.palette.ink, Office.LINE_WIDTH)
	y += Office.LINE_WIDTH + HEADING_RULE_GAP
	for i in Hangar.BERTHS:
		var rect := Rect2(area.position.x, y, area.size.x, ROW_HEIGHT)
		var selected := i == row
		var owned: OwnedShip = hangar.ships[i] if i < hangar.ships.size() else null
		var lit := office.palette.ink if owned != null else office.palette.dim_ink
		office.terminal.draw_rect(rect, lit if selected else office.palette.row_tint(i))
		if owned != null:
			draw_cells(row_cells(owned), rect, width, Office.BLACK if selected else office.palette.ink,
				Office.BLACK if selected else office.palette.value, not selected)
		else:
			office.draw_text(EMPTY_BERTH_TEXT, cell_baseline(rect, 0.0), Office.TEXT_SIZE, width,
				HORIZONTAL_ALIGNMENT_LEFT, Office.BLACK if selected else office.palette.dim_ink)
		y += ROW_HEIGHT


# The first cell in label colour, the others in value colour (an alarming one red, unless the row
# is selected and inverted), each at its column.
func draw_cells(cells: PackedStringArray, rect: Rect2, width: float, label_color: Color, value_color: Color,
		red_allowed := false) -> void:
	for i in cells.size():
		var x: float = COLUMN_SHARES[i] * width
		var color := label_color if i == 0 else office.palette.error if red_allowed and is_alarming(cells[i]) else value_color
		office.draw_text(cells[i], cell_baseline(rect, x), Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, color)


static func cell_baseline(rect: Rect2, x: float) -> Vector2:
	return Vector2(rect.position.x + ROW_PADDING + x, rect.get_center().y + Office.TEXT_SIZE / 2.0)


# Three columns: the ship (name, IN SERVICE, wireframe, fitted upgrades), its status, its actions.
func draw_page(area: Rect2) -> void:
	var third := area.size.x / 3.0
	var y := area.position.y + Office.HEADER_SIZE
	office.draw_text(ship.name, Vector2(area.position.x, y), Office.HEADER_SIZE, third)
	if ship == hangar.in_service:
		office.draw_in_service_tag(Vector2(area.position.x, y + Office.LINE_GAP))
	var picture := Rect2(area.position.x, y + 2.0 * Office.LINE_GAP + Office.TEXT_SIZE, third, area.size.y * 0.55)
	office.draw_wireframe(ship.ship_type.hull, picture)
	var line_y := picture.end.y + Office.LINE_GAP + Office.TEXT_SIZE
	for line in fitted_lines():
		office.draw_text(line, Vector2(area.position.x, line_y), Office.TEXT_SIZE, third, HORIZONTAL_ALIGNMENT_LEFT,
			office.palette.dim_ink if ship.upgrades.is_empty() else office.palette.value)
		line_y += Office.TEXT_SIZE + Office.LINE_GAP / 2.0

	var x := area.position.x + third
	y = area.position.y + Office.TEXT_SIZE
	for pair: Array in status():
		office.draw_text(pair[0], Vector2(x, y), Office.TEXT_SIZE, STATUS_LABEL_WIDTH)
		office.draw_text(pair[1], Vector2(x + STATUS_LABEL_WIDTH, y), Office.TEXT_SIZE, third - STATUS_LABEL_WIDTH,
			HORIZONTAL_ALIGNMENT_LEFT, office.palette.error if is_alarming(pair[1]) else office.palette.value)
		y += Office.TEXT_SIZE + Office.LINE_GAP

	# A long column (eight actions on a berthed ship with a parachute fitted) is squeezed to fit, buttons lower, each
	# keeping its reason's line.
	var shown := shown_actions()
	var step := minf(ACTION_STEP, area.size.y / shown.size())
	var button := Rect2(Vector2(area.position.x + 2.0 * third, area.position.y),
		Vector2(third, minf(ACTION_SIZE.y, step - REASON_SPACE)))
	var shown_tags := tags()
	for i in shown.size():
		var each := shown[i]
		office.draw_action(button, ACTION_LABELS[each], action_price(each), each == action and office.popup == Office.PopupKind.NONE,
			action_reason(each), false, each == action and reason_revealed)
		if shown_tags[i] != "":
			office.draw_corner_tag(shown_tags[i], button)
		button.position.y += step
