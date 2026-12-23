class_name MarketScreen
extends RefCounted
# The Market screen (the Trade desk), the TRADE screen's MARKET tab at the station: input,
# observable text and drawing for the Commodity list on the left, about 63% of the width. Each row
# shows the Commodity's name, its Fragility icon (FRAGILE a red cracked glass, DELICATE a white egg,
# none for Sturdy), what this Place ASKS and PAYS for a Crate, and the Crates ABOARD. The row under
# the cursor is inverted, its icon turning black.
#
# Return on a row's name opens it (one row at a time: opening another closes it), and Return again
# closes it. An open row shows the Crates of that Commodity aboard the ship in service (`ABOARD 12`,
# one block per Crate) and the Crates control (`< BUY +5 >`, `< SELL -3 >`, `< 0 CRATES >`) with
# `TOTAL €x` or `YOU GET €x` beside it. The cursor has two stops on an open row, its name and its
# control; Up/Down walk every stop, and only the stop under the cursor is lit. Left/Right on the
# control set the Crates one per press, stopping at every Crate aboard (selling) and at the Room
# (buying); closing the row drops the amount. Under the control, its red reason (`reason()`): a
# purchase past the Credit limit, `NOT ENOUGH CREDIT: €x SHORT`. Return on the control (`confirm()`)
# refuses a deal with a reason (its reason as a red notice), else asks first (`BUY 3 ALLOYS FOR
# €6 642?`, with a red `THIS LEAVES YOU AT -€x` when a purchase ends below €0); Yes has the Economy
# book it, the Hangar move the Crates and the Market keep its Saturation, then notices `3 ALLOYS
# BOUGHT` (or `SOLD`). Right of the list: the ship in service's name, then `CREDIT €x`
# (`credit_text()`, what's left of the Credit limit) while the balance is below the start balance.
# `key_hint()` gives the Office the hint for an open row's stops. Up from the top row and Escape are
# the Office's (the TRADE tabs and the main screen, or in a Workshop no tabs and the Ship page).
# Drawn in the Office's `palette`, so a Workshop's MARKET is orange. The Office creates it and calls
# it while the MARKET screen shows; the Market prices it at the Office's `place` (the pad, in a
# Workshop), and it deals only with the ship in service.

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
# mark's wine glass, a lightning crack down its bowl. DELICATE: an egg, a highlight on its shell.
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
]

const COMMODITY_HEAD := "COMMODITY"
const ASKS_HEAD := "ASKS"
const PAYS_HEAD := "PAYS"
const ABOARD_HEAD := "ABOARD"
const ABOARD_TEXT := "ABOARD %d"
const BUY_TEXT := "< BUY +%d >"
const SELL_TEXT := "< SELL -%d >"
const NONE_TEXT := "< 0 CRATES >"
const BUY_QUESTION := "BUY %d %s FOR %s?"
const SELL_QUESTION := "SELL %d %s FOR %s?"
const BOUGHT_NOTICE := "%d %s BOUGHT"
const SOLD_NOTICE := "%d %s SOLD"
# The key hint on an open row's name and on its Crates control; elsewhere the Office's own.
const OPEN_ROW_HINT := "UP DOWN MOVE   RETURN CLOSE   ESC BACK"
const CONTROL_HINT := "← → CRATES   UP DOWN MOVE   RETURN DEAL   ESC BACK"
const NOT_ENOUGH_CREDIT := "NOT ENOUGH CREDIT: %s SHORT"
const CREDIT_TEXT := "CREDIT %s"
const TOTAL_TEXT := "TOTAL %s"
const YOU_GET_TEXT := "YOU GET %s"
# An open row's lines under it: the Crates aboard, the Crates control with its total, its reason.
const DETAIL_LINES := 3
const DETAIL_LINE_HEIGHT := Office.TEXT_SIZE + Office.LINE_GAP
const CONTROL_SIZE := Vector2(220, 26)
const CRATE_BLOCK := 8.0
const CRATE_GAP := 3.0
const DETAILS_ALPHA := 0.14
const COLUMN_GAP := 32.0

var office: Office
var market: Market
var economy: Economy
var hangar: Hangar
# The Commodity row under the cursor, in Commodity.ALL order, and whether the cursor is on its
# Crates control rather than its name.
var row := 0
var on_crates := false
# The open row (-1 with none) and its Crates: above 0 to buy, below 0 to sell.
var opened := -1
var amount := 0


func _init(owner: Office, owner_market: Market, owner_economy: Economy, owner_hangar: Hangar) -> void:
	office = owner
	market = owner_market
	economy = owner_economy
	hangar = owner_hangar


# Each opening of TRADE starts on the top row, every row closed.
func open() -> void:
	row = 0
	on_crates = false
	close_row()


# Returns whether it used the event: Up/Down walk the stops, Return opens or closes a row, Left/Right
# set the Crates. Up from the top row and Escape are left to the Office.
func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up") and not at_top():
		if on_crates:
			on_crates = false
		else:
			row -= 1
			on_crates = row == opened
	elif event.is_action_pressed("ui_down"):
		if row == opened and not on_crates:
			on_crates = true
		elif row < Commodity.ALL.size() - 1:
			row += 1
			on_crates = false
	elif event.is_action_pressed("ui_accept") and not on_crates:
		if row == opened:
			close_row()
		else:
			opened = row
			amount = 0
	elif event.is_action_pressed("ui_accept"):
		if amount != 0:
			confirm()
	elif on_crates and event.is_action_pressed("ui_left"):
		amount = maxi(amount - 1, -aboard(commodity()))
	elif on_crates and event.is_action_pressed("ui_right"):
		amount = mini(amount + 1, maxi(economy.room(), 0)) if amount >= 0 else amount + 1
	else:
		return false
	return true


# Return on the Crates control: refused with its reason when it has one, else asks first, then pays
# at once and moves the Crates aboard or off the ship in service.
func confirm() -> void:
	if reason() != "":
		office.show_notice(reason(), true)
		return
	var deal := quote()
	var ship := hangar.in_service
	var count := absi(deal.crates)
	var on_yes := func() -> void:
		economy.pay_for_goods(ship, deal)
		hangar.load_goods(ship, deal.commodity, deal.crates)
		market.trade(deal)
		amount = 0
		office.show_notice((BOUGHT_NOTICE if deal.buying() else SOLD_NOTICE) % [count, deal.commodity.name])
	if deal.buying():
		var after := economy.balance - deal.total()
		office.ask(BUY_QUESTION % [count, deal.commodity.name, "%s"], Economy.eur(deal.total()), on_yes,
			HangarScreen.DEBT_WARNING % Economy.eur(after) if after < 0 else "")
	else:
		office.ask(SELL_QUESTION % [count, deal.commodity.name, "%s"], Economy.eur(deal.total()), on_yes)


func close_row() -> void:
	opened = -1
	amount = 0


func at_top() -> bool:
	return row == 0 and not on_crates


# The Commodity of the open row.
func commodity() -> Commodity:
	return Commodity.ALL[opened]


# The deal the Crates control holds, priced Crate by Crate at this Place.
func quote() -> Market.Quote:
	return market.quote(office.place, commodity(), amount)


# Observable state

func selected_row() -> int:
	return row


# Per row: name, Fragility ("FRAGILE", "DELICATE", "" for Sturdy; shown as an icon), ASKS, PAYS and ABOARD, as shown.
func rows() -> Array[PackedStringArray]:
	var lines: Array[PackedStringArray] = []
	for commodity in Commodity.ALL:
		lines.append(PackedStringArray([commodity.name, commodity.fragility_name(),
			Economy.eur(market.ask(office.place, commodity)), Economy.eur(market.pay(office.place, commodity)),
			str(aboard(commodity))]))
	return lines


# Crates of this Commodity aboard the ship in service.
func aboard(of: Commodity) -> int:
	return hangar.in_service.crates(of)


# The key hint for the stop under the cursor, or "" for the Office's.
func key_hint() -> String:
	if on_crates:
		return CONTROL_HINT
	return OPEN_ROW_HINT if row == opened else ""


# The open row, or -1.
func open_row() -> int:
	return opened


func on_control() -> bool:
	return on_crates


func aboard_text() -> String:
	return ABOARD_TEXT % aboard(commodity())


func crates_text() -> String:
	if amount > 0:
		return BUY_TEXT % amount
	if amount < 0:
		return SELL_TEXT % -amount
	return NONE_TEXT


# Why the chosen deal can't go ahead, or "": a purchase past the Credit limit. A sale always can.
func reason() -> String:
	if amount <= 0:
		return ""
	var short := economy.credit_shortfall(quote().total())
	return NOT_ENOUGH_CREDIT % Economy.eur(short) if short > 0 else ""


# CREDIT €x, what's left of the Credit limit, while the balance is below the start balance; else "".
func credit_text() -> String:
	return CREDIT_TEXT % Economy.eur(economy.credit_left()) if economy.balance < Economy.START_BALANCE else ""


# TOTAL €x for a purchase, YOU GET €x for a sale.
func total_text() -> String:
	return (YOU_GET_TEXT if amount < 0 else TOTAL_TEXT) % Economy.eur(quote().total())


# A row's Fragility icon colour: red for FRAGILE, white for DELICATE, black on the selected row.
func icon_color(index: int) -> Color:
	if is_lit(index):
		return Office.BLACK
	return office.palette.error if Commodity.ALL[index].fragility == Commodity.Fragility.FRAGILE \
		else office.palette.value


# The row is inverted: its name is under the cursor, and the cursor isn't on the TRADE tabs.
func is_lit(index: int) -> bool:
	return index == row and not on_crates and not office.on_trade_tabs


# The open row's Crates control is lit: it's under the cursor, with no popup over it.
func control_lit() -> bool:
	return on_crates and not office.on_trade_tabs and office.popup == Office.PopupKind.NONE


# Drawing

func draw(area: Rect2) -> void:
	var palette := office.palette
	var list := Rect2(area.position, Vector2(area.size.x * LIST_SHARE, area.size.y))
	var column_x := list.end.x + COLUMN_GAP
	draw_ship_column(Rect2(column_x, area.position.y, area.end.x - column_x, area.size.y))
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
		if i == opened:
			draw_details(Rect2(list.position.x, y, list.size.x, DETAIL_LINES * DETAIL_LINE_HEIGHT + ROW_PADDING))
			y += DETAIL_LINES * DETAIL_LINE_HEIGHT + ROW_PADDING


# The open row's lines: ABOARD n and a block per Crate, the Crates control with its total beside it,
# and its red reason.
func draw_details(box: Rect2) -> void:
	var palette := office.palette
	office.terminal.draw_rect(box, Color(palette.ink, DETAILS_ALPHA))
	var x := box.position.x + ROW_PADDING
	var baseline := box.position.y + DETAIL_LINE_HEIGHT - Office.LINE_GAP / 2.0
	var aboard_line := aboard_text()
	office.draw_text(aboard_line, Vector2(x, baseline), Office.TEXT_SIZE)
	var block_x := x + office.text_width(aboard_line, Office.TEXT_SIZE) + Office.LINE_GAP
	for i in aboard(commodity()):
		if block_x + CRATE_BLOCK > box.end.x - ROW_PADDING:
			break
		office.terminal.draw_rect(Rect2(block_x, baseline - CRATE_BLOCK, CRATE_BLOCK, CRATE_BLOCK), palette.value)
		block_x += CRATE_BLOCK + CRATE_GAP
	var control := Rect2(Vector2(x, box.position.y + DETAIL_LINE_HEIGHT + ROW_PADDING / 2.0), CONTROL_SIZE)
	office.draw_action(control, crates_text(), "", control_lit())
	var total_baseline := Vector2(control.end.x + Office.LINE_GAP, control.get_center().y + Office.TEXT_SIZE / 2.0)
	office.draw_text(total_text(), total_baseline, Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, palette.value)
	office.draw_text(reason(), Vector2(x, box.end.y - ROW_PADDING), Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT,
		palette.error)


# Right of the list: the ship in service's name, then what's left of the Credit limit when it applies.
func draw_ship_column(column: Rect2) -> void:
	var y := column.position.y + Office.STAT_SIZE
	office.draw_text(hangar.in_service.name, Vector2(column.position.x, y), Office.STAT_SIZE, column.size.x,
		HORIZONTAL_ALIGNMENT_LEFT, office.palette.value)
	if credit_text() != "":
		y += Office.LINE_GAP + Office.TEXT_SIZE
		office.draw_text(credit_text(), Vector2(column.position.x, y), Office.TEXT_SIZE, column.size.x)


# A row's Fragility icon, its strokes scaled into an ICON_SIZE square at top_left.
func draw_icon(index: int, top_left: Vector2) -> void:
	var strokes := FRAGILE_ICON if Commodity.ALL[index].fragility == Commodity.Fragility.FRAGILE \
		else DELICATE_ICON
	for stroke: Array in strokes:
		var points := PackedVector2Array()
		for point: Vector2 in stroke:
			points.append(top_left + point * ICON_SIZE)
		office.terminal.draw_polyline(points, icon_color(index), Office.LINE_WIDTH)
