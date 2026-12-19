class_name MarketScreen
extends RefCounted
# The Market screen (the Trade desk), the TRADE screen's MARKET tab at the station: input,
# observable text and drawing for the Commodity list on the left, about 63% of the width. Each row
# shows the Commodity's name, its Fragility icon (FRAGILE a red cracked glass, DELICATE a white egg,
# none for Sturdy), what this Place ASKS and PAYS for a Crate, and the Crates ABOARD. The row under
# the cursor is inverted, its icon turning black. Read-only for now: Up/Down walk the rows; Up from
# the top row is the Office's (it reaches the TRADE tabs), as is Escape. Drawn in the Office's
# `palette`, so a Workshop can show it in orange. The Office creates it and calls it while the
# MARKET tab shows; the Market prices it at the Office's `place`.

const LIST_SHARE := 0.63
const ROW_HEIGHT := TransportOffersScreen.ROW_HEIGHT
const ROW_PADDING := TransportOffersScreen.ROW_PADDING
# The column heads' line above the rows, and where ASKS and PAYS start, as shares of the list's width.
const HEADS_HEIGHT := 24.0
const ASKS_SHARE := 0.5
const PAYS_SHARE := 0.7
const ICON_GAP := 10.0
const ICON_SIZE := 20.0
# The Fragility icons as line strokes in a unit square, top-left origin. FRAGILE: the packaging
# mark's wine glass, a lightning crack down its bowl. DELICATE: an egg, a
# highlight on its shell and a small crack in from its right side.
const FRAGILE_ICON: Array[Array] = [
	[Vector2(0.18, 0.04), Vector2(0.82, 0.04), Vector2(0.78, 0.32), Vector2(0.62, 0.5), Vector2(0.5, 0.54),
		Vector2(0.38, 0.5), Vector2(0.22, 0.32), Vector2(0.18, 0.04)],
	[Vector2(0.56, 0.04), Vector2(0.42, 0.22), Vector2(0.58, 0.27), Vector2(0.46, 0.46)],
	[Vector2(0.5, 0.54), Vector2(0.5, 0.9)],
	[Vector2(0.26, 0.94), Vector2(0.74, 0.94)],
]
const DELICATE_ICON: Array[Array] = [
	[Vector2(0.50, 0.08), Vector2(0.59, 0.10), Vector2(0.68, 0.16), Vector2(0.76, 0.26), Vector2(0.83, 0.38),
		Vector2(0.86, 0.52), Vector2(0.86, 0.66), Vector2(0.82, 0.78), Vector2(0.74, 0.88), Vector2(0.63, 0.94),
		Vector2(0.50, 0.96), Vector2(0.37, 0.94), Vector2(0.26, 0.88), Vector2(0.18, 0.78), Vector2(0.14, 0.66),
		Vector2(0.14, 0.52), Vector2(0.17, 0.38), Vector2(0.24, 0.26), Vector2(0.32, 0.16), Vector2(0.41, 0.10),
		Vector2(0.50, 0.08)],
	[Vector2(0.3, 0.6), Vector2(0.31, 0.44), Vector2(0.37, 0.3)],
	[Vector2(0.86, 0.52), Vector2(0.77, 0.46), Vector2(0.7, 0.55), Vector2(0.62, 0.49)],
]

const COMMODITY_HEAD := "COMMODITY"
const ASKS_HEAD := "ASKS"
const PAYS_HEAD := "PAYS"
const ABOARD_HEAD := "ABOARD"

var office: Office
var market: Market
# The Commodity row under the cursor, in Commodity.ALL order.
var row := 0


func _init(owner: Office, owner_market: Market) -> void:
	office = owner
	market = owner_market


# Each opening of TRADE starts on the top row.
func open() -> void:
	row = 0


# Returns whether it used the event: Up/Down walk the rows. Up from the top row and Escape are
# left to the Office.
func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up") and row > 0:
		row -= 1
	elif event.is_action_pressed("ui_down"):
		row = mini(row + 1, Commodity.ALL.size() - 1)
	else:
		return false
	return true


func at_top() -> bool:
	return row == 0


# Observable state

func selected_row() -> int:
	return row


# Per row: name, Fragility ("FRAGILE", "DELICATE", "" for Sturdy; shown as an icon), ASKS, PAYS and ABOARD, as shown.
func rows() -> Array[PackedStringArray]:
	var lines: Array[PackedStringArray] = []
	for commodity in Commodity.ALL:
		lines.append(PackedStringArray([commodity.name, commodity.fragility_tag(),
			Economy.eur(market.ask(office.place, commodity)), Economy.eur(market.pay(office.place, commodity)),
			str(aboard(commodity))]))
	return lines


# Crates of this Commodity aboard the ship in service: none can be bought yet.
func aboard(_commodity: Commodity) -> int:
	return 0


# A row's Fragility icon colour: red for FRAGILE, white for DELICATE, black on the selected row.
func icon_color(index: int) -> Color:
	if is_lit(index):
		return Office.BLACK
	return office.palette.error if Commodity.ALL[index].fragility == Commodity.Fragility.FRAGILE \
		else office.palette.value


# The row is inverted: it's under the cursor, and the cursor isn't on the TRADE tabs.
func is_lit(index: int) -> bool:
	return index == row and not office.on_trade_tabs


# Drawing

func draw(area: Rect2) -> void:
	var palette := office.palette
	var list := Rect2(area.position, Vector2(area.size.x * LIST_SHARE, area.size.y))
	var width := list.size.x - 2.0 * ROW_PADDING
	var x := list.position.x + ROW_PADDING
	var heads_y := list.position.y + Office.TEXT_SIZE
	for head: Array in [[COMMODITY_HEAD, 0.0], [ASKS_HEAD, ASKS_SHARE], [PAYS_HEAD, PAYS_SHARE]]:
		office.draw_text(head[0], Vector2(x + width * head[1], heads_y), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, palette.dim_ink)
	office.draw_text(ABOARD_HEAD, Vector2(x, heads_y), Office.TEXT_SIZE, width, HORIZONTAL_ALIGNMENT_RIGHT,
		palette.dim_ink)
	var y := list.position.y + HEADS_HEIGHT
	var lines := rows()
	for i in lines.size():
		var box := Rect2(list.position.x, y, list.size.x, ROW_HEIGHT)
		var lit := is_lit(i)
		office.terminal.draw_rect(box, palette.ink if lit else palette.row_tint(i))
		var baseline := Vector2(x, box.get_center().y + Office.TEXT_SIZE / 2.0)
		var ink := Office.BLACK if lit else palette.ink
		var value := Office.BLACK if lit else palette.value
		office.draw_text(lines[i][0], baseline, Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, ink)
		if Commodity.ALL[i].fragility != Commodity.Fragility.STURDY:
			draw_icon(i, Vector2(x + office.text_width(lines[i][0], Office.TEXT_SIZE) + ICON_GAP,
				box.get_center().y - ICON_SIZE / 2.0))
		office.draw_text(lines[i][2], baseline + Vector2(width * ASKS_SHARE, 0.0), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, value)
		office.draw_text(lines[i][3], baseline + Vector2(width * PAYS_SHARE, 0.0), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, value)
		office.draw_text(lines[i][4], baseline, Office.TEXT_SIZE, width, HORIZONTAL_ALIGNMENT_RIGHT, ink)
		y += ROW_HEIGHT


# A row's Fragility icon, its strokes scaled into an ICON_SIZE square at top_left.
func draw_icon(index: int, top_left: Vector2) -> void:
	var strokes := FRAGILE_ICON if Commodity.ALL[index].fragility == Commodity.Fragility.FRAGILE \
		else DELICATE_ICON
	for stroke: Array in strokes:
		var points := PackedVector2Array()
		for point: Vector2 in stroke:
			points.append(top_left + point * ICON_SIZE)
		office.terminal.draw_polyline(points, icon_color(index), Office.LINE_WIDTH)
