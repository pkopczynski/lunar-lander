class_name TransferScreen
extends RefCounted
# The Terminal's TRANSFER GOODS screen for one berthed owned ship, opened by TRANSFER GOODS on its
# Ship page at the station (`HANGAR // MULE 1 // TRANSFER GOODS`): it moves Crates of a Commodity
# either way between that ship and the ship in service (a Transfer).
#
# A table of the six Commodities, with the Crates of each aboard the ship in service (the left
# column, headed with its name) and aboard the berthed ship (the right one); Up/Down move, and the
# row under the cursor is inverted. Left/Right set how many of that row's Crates move and which way:
# Right toward the berthed ship, Left toward the ship in service (`< 5 TO MULE 1 >`, `< 0 CRATES >`),
# never past the Crates the giving ship holds nor past the receiving ship's Room (the ship in
# service's counts its Contracts; fuel not counted). Moving the cursor sets it back to 0. Under the
# table: each ship's ROOM, then the chosen Transfer's note (`note()`): `SELLS 625 L FUEL` when it
# pushes the receiving ship's fuel past its fuel cap, and `HANDLING n S`, the Handling that holds the
# ship in service (`Hangar.handling_time()`, the fuel pumped out of the ship in service included).
#
# Return asks first (`MOVE 5 FOOD TO MULE 1?`, with a red `SELLS 1 000 L FUEL FOR €600` when it sells
# fuel back); Yes has the Hangar move the Crates with their Crate conditions (`Hangar.transfer_goods()`),
# sells the fuel back at the station price as its own FUEL Transaction, holds the ship in service for
# Handling and notices `5 FOOD MOVED TO MULE 1: HANDLING 1 S`. A Transfer is free: no Transaction
# of its own. Escape goes back to the Ship page, on TRANSFER GOODS. The Office creates it and calls it
# while the screen shows; it never edits a ship itself. Drawn in the Office's palette.

const CRATES_TEXT := "< %d TO %s >"
const NO_CRATES_TEXT := "< 0 CRATES >"
const MOVE_QUESTION := "MOVE %d %s TO %s?"
const MOVED_NOTICE := "%d %s MOVED TO %s: %s"
const ROOM_TEXT := "ROOM %d CRATES"
const COMMODITY_HEAD := "COMMODITY"

const ROW_HEIGHT := TransportOffersScreen.ROW_HEIGHT
const ROW_PADDING := TransportOffersScreen.ROW_PADDING
const HEADING_RULE_GAP := HangarScreen.HEADING_RULE_GAP
# Where the ship in service's and the berthed ship's columns start, as shares of the table's width.
const COLUMN_SHARES := [0.0, 0.4, 0.7]

var office: Office
var hangar: Hangar
var economy: Economy
# The berthed ship.
var ship: OwnedShip
# The Commodity row under the cursor.
var row := 0
# Crates to move: above 0 to the berthed ship, below 0 to the ship in service.
var amount := 0


func _init(owner: Office, owner_hangar: Hangar, owner_economy: Economy) -> void:
	office = owner
	hangar = owner_hangar
	economy = owner_economy


func open(owned: OwnedShip) -> void:
	ship = owned
	row = 0
	amount = 0


# Returns whether it used the event.
func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up"):
		row = maxi(row - 1, 0)
		amount = 0
	elif event.is_action_pressed("ui_down"):
		row = mini(row + 1, Commodity.ALL.size() - 1)
		amount = 0
	elif event.is_action_pressed("ui_left"):
		amount = maxi(amount - 1, -mini(ship.crates(commodity()), economy.room()))
	elif event.is_action_pressed("ui_right"):
		amount = mini(amount + 1, mini(hangar.in_service.crates(commodity()), ship.room_for(0.0, 0.0)))
	elif event.is_action_pressed("ui_accept"):
		if amount != 0:
			confirm()
	elif event.is_action_pressed("ui_cancel"):
		office.open_ship_page(ship, HangarScreen.Action.TRANSFER_GOODS)
	else:
		return false
	return true


# Asks first, then moves the Crates, sells any fuel past the receiving ship's cap back and holds the
# ship in service for Handling.
func confirm() -> void:
	var from := giver()
	var to := receiver()
	var of := commodity()
	var count := absi(amount)
	var sold := fuel_sold()
	var handling := MarketScreen.HANDLING_TEXT % Hangar.handling_seconds(count, pumped_out())
	var held := Hangar.handling_time(count, pumped_out())
	var on_yes := func() -> void:
		if sold > 0.0:
			economy.pay_for_fuel(to, -sold)
			hangar.refuel(to, -sold)
		hangar.transfer_goods(from, to, of, count)
		hangar.handle(held)
		amount = 0
		office.show_notice(MOVED_NOTICE % [count, of.name, to.name, handling])
	office.ask(MOVE_QUESTION % [count, of.name, to.name], "", on_yes,
		MarketScreen.SELLS_FUEL_FOR % [Office.litres(sold), Economy.eur(to.buy_back_value(sold))] if sold > 0.0 else "")


func commodity() -> Commodity:
	return Commodity.ALL[row]


# The ship the chosen Crates leave, and the one they go to.
func giver() -> OwnedShip:
	return hangar.in_service if amount > 0 else ship


func receiver() -> OwnedShip:
	return ship if amount > 0 else hangar.in_service


# Kg of fuel the chosen Transfer pushes past the receiving ship's fuel cap, which it sells back.
func fuel_sold() -> float:
	return hangar.fuel_sold_for_goods(receiver(), absi(amount)) if amount != 0 else 0.0


# Kg of that fuel pumped out of the ship in service, which Handling waits for; a berthed ship's goes at once.
func pumped_out() -> float:
	return fuel_sold() if receiver() == hangar.in_service else 0.0


# Observable state

# A row's cells: the Commodity, its Crates aboard the ship in service, and aboard the berthed ship.
func row_texts(index: int) -> PackedStringArray:
	var of: Commodity = Commodity.ALL[index]
	return PackedStringArray([of.name, str(hangar.in_service.crates(of)), str(ship.crates(of))])


func heads() -> PackedStringArray:
	return PackedStringArray([COMMODITY_HEAD, hangar.in_service.name, ship.name])


# `< 5 TO MULE 1 >`, `< 3 TO SPARROW 1 >` or `< 0 CRATES >`.
func crates_text() -> String:
	if amount == 0:
		return NO_CRATES_TEXT
	return CRATES_TEXT % [absi(amount), receiver().name]


# What else the chosen Transfer does: `SELLS 625 L FUEL   HANDLING 9 S`, or "" with nothing chosen.
func note() -> String:
	if amount == 0:
		return ""
	var parts := PackedStringArray()
	if fuel_sold() > 0.0:
		parts.append(MarketScreen.SELLS_FUEL_TEXT % Office.litres(fuel_sold()))
	parts.append(MarketScreen.HANDLING_TEXT % Hangar.handling_seconds(amount, pumped_out()))
	return MarketScreen.NOTE_GAP.join(parts)


# Each ship's Room, the ship in service's first.
func room_texts() -> PackedStringArray:
	return PackedStringArray([ROOM_TEXT % maxi(economy.room(), 0), ROOM_TEXT % ship.room_for(0.0, 0.0)])


# Drawing

# The heads over a rule, a row per Commodity (the cursor's inverted), then the Crates control, each
# ship's Room under its column and the note in red.
func draw(area: Rect2) -> void:
	var width := area.size.x - 2.0 * ROW_PADDING
	var y := area.position.y
	draw_cells(heads(), Rect2(area.position.x, y, area.size.x, ROW_HEIGHT), width, office.palette.ink)
	y += ROW_HEIGHT + HEADING_RULE_GAP
	office.terminal.draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), office.palette.ink, Office.LINE_WIDTH)
	y += Office.LINE_WIDTH + HEADING_RULE_GAP
	for i in Commodity.ALL.size():
		var rect := Rect2(area.position.x, y, area.size.x, ROW_HEIGHT)
		var selected := i == row
		office.terminal.draw_rect(rect, office.palette.ink if selected else office.palette.row_tint(i))
		draw_cells(row_texts(i), rect, width, Office.BLACK if selected else office.palette.value)
		y += ROW_HEIGHT
	y += ROW_HEIGHT
	var rooms := room_texts()
	draw_cells(PackedStringArray(["", rooms[0], rooms[1]]), Rect2(area.position.x, y, area.size.x, ROW_HEIGHT), width,
		office.palette.ink)
	y += ROW_HEIGHT + Office.LINE_GAP
	var button := Rect2(Vector2(area.position.x, y), HangarScreen.ACTION_SIZE)
	office.draw_action(button, crates_text(), "", office.popup == Office.PopupKind.NONE)
	office.draw_text(note(), Vector2(area.position.x, button.end.y + Office.LINE_GAP + Office.TEXT_SIZE), Office.TEXT_SIZE,
		area.size.x, HORIZONTAL_ALIGNMENT_LEFT, office.palette.error)


func draw_cells(cells: PackedStringArray, rect: Rect2, width: float, color: Color) -> void:
	for i in cells.size():
		office.draw_text(cells[i], HangarScreen.cell_baseline(rect, COLUMN_SHARES[i] * width), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, color)
