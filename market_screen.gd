class_name MarketScreen
extends RefCounted
# The Market screen (the Trade desk), the TRADE screen's MARKET tab at the station and every pad
# Workshop's MARKET (in the whole body, `Office.market_area()`): input, observable text and drawing
# for the Commodity list on the left, about 63% of the width, and the ship in service's column on
# the right. Each row shows a chevron (the `ExpandableList`'s, right while closed, down while open),
# the Commodity's name, its Fragility icon
# (FRAGILE a red cracked glass, DELICATE a white egg, none for Sturdy), what this Place ASKS and PAYS
# for a Crate, and the Crates ABOARD. The row under the cursor is inverted, its icon turning black.
# A row with damaged Crates aboard adds a red `4 DAMAGED` (`damaged_text()`) before ABOARD.
#
# Return on a row's name opens it, and Return again closes it; any number of rows stay open (an
# `ExpandableList` keeps them and the cursor). An open row shows, indented under its name, every Place (`place_lines()`), this
# one on top with its role and what it ASKS and PAYS now (`NOW`), the others with their role and
# their last-seen PAYS with its Price age (`3 H AGO`), bright when above this Place's ask
# (`place_bright()`). Under them, the Crates of that Commodity aboard
# the ship in service (`ABOARD 12`, one block per Crate: full for intact, a red outline filled to its
# Crate condition for a damaged one; `crate_blocks()`), the Crates in words (`condition_text()`:
# `8 INTACT   4 DAMAGED, SELL AT 38-76%`) and the Crates control (`< BUY +5 >`, `< SELL -3 >`,
# `< 0 CRATES >`) with `TOTAL €x` or `YOU GET €x` beside it. A sale takes the worst Crates first,
# each fetching the pay price × its Crate condition. The cursor has two stops
# on an open row, its name and its control; Up/Down walk every stop in order, and only the stop under
# the cursor is lit. Left/Right on a control set its Crates one per press, and a held key repeats
# after REPEAT_DELAY, ever faster (`tick()`); the Crates stop at every Crate aboard (selling) and at
# the Room (buying). Each open row keeps its own Crates while the cursor is elsewhere; closing the row
# drops them. When the open rows don't fit, the list scrolls to keep the cursor's whole row in view,
# with `MORE ABOVE` / `MORE BELOW` under it (`more_text()`). Under a control, its red reason
# (`reason()`): a purchase past the Credit limit, `NOT ENOUGH CREDIT: €x SHORT`, counting the net cost
# (the Goods less any fuel sold back; TOTAL stays the Goods price). Without one, the same line shows
# what else the deal does (`note()`): `SELLS 625 L FUEL` when a purchase pushes the fuel aboard past
# the fuel cap (`fuel_sold()`), and `HANDLING n S`, the seconds the ship is held while the Crates move
# (`Hangar.handling_time()`, the fuel pumped out included). Return on a control (`confirm()`) refuses
# a deal with a reason (its reason as a red notice), else asks first (`BUY 3 ALLOYS FOR €6 642?`, with
# red `SELLS 3 000 L FUEL FOR €1 800` and `THIS LEAVES YOU AT -€x` when a purchase ends below €0);
# Yes has the Economy book it, the Hangar move the Crates, the Economy sell the fuel back as its own
# FUEL Transaction (at `OwnedShip.buy_back_price()`) and hold the ship for Handling
# (`Economy.handle_crates()`, as a Transfer does), and the Market keep its Saturation, then notices `3 ALLOYS BOUGHT: HANDLING 1 S` (or `SOLD`).
#
# The right column (`ship_lines()`): the ship in service's name, LOAD (its Contracts' passengers and
# Cargo), GOODS (Crates aboard) and ROOM (`24 CRATES, AFTER 19` while the row under the cursor holds
# a deal). Under them the hold bar (`bar()`), the maximum capacity filling left to right as the FUEL
# screen's Tank bar does: Cargo dim, Goods solid, Crates being bought pulsing after them, Crates
# being sold pulsing inside the Goods, and a white FUEL CAP line where Cargo and Goods would start
# pushing the fuel aboard past the fuel cap; Crates bought past it pulse red, with `RED: SELLS FUEL`
# under the bar (`bar_note()`). Then `CREDIT €x` (`credit_text()`, what's left of the
# Credit limit) while the balance is below the start balance. Then the NEWS panel (`news_lines()`,
# `draw_news()`): the newest News item large (headline, direction line, age as a Price age) and the
# two before it dim (headline and age), wrapped to the column and cut at its bottom; `NO NEWS`
# without any. The Office marks the News read while this screen shows (`Market.read_news()`).
#
# `key_hint()` gives the Office the hint for an open row's stops. Up from the top row and Escape are
# the Office's (the TRADE tabs and the main screen, or in a Workshop no tabs and the Ship page).
# Drawn in the Office's `palette`, so a Workshop's MARKET is orange; the column heads, the right
# column's labels, CARGO, the Places' roles and ages and the MORE line in its label ink (`label_color()`). The Office creates it, calls it
# while the MARKET screen shows and ticks it every frame; the Market prices it at the Office's
# `place` (the pad, in a Workshop), and it deals only with the ship in service.

const LIST_SHARE := 0.63
const ROW_HEIGHT := TransportOffersScreen.ROW_HEIGHT
const ROW_PADDING := TransportOffersScreen.ROW_PADDING
# The column heads' line above the rows, and where ASKS and PAYS start, as shares of the list's width.
const HEADS_HEIGHT := 24.0
const ASKS_SHARE := 0.38
const PAYS_SHARE := 0.56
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
const ROLE_TEXT := {Commodity.Role.PRODUCER: "PRODUCES", Commodity.Role.NEUTRAL: "", Commodity.Role.CONSUMER: "NEEDS"}
const NOW_TEXT := "NOW"
const HOURS_AGO := "%d H AGO"
const DAYS_AGO := "%d D AGO"
# Where an open row's Place lines put the role, as a share of the list's width.
const ROLE_SHARE := 0.22
const BUY_QUESTION := "BUY %d %s FOR %s?"
const SELL_QUESTION := "SELL %d %s FOR %s?"
const BOUGHT_NOTICE := "%d %s BOUGHT: %s"
const SOLD_NOTICE := "%d %s SOLD: %s"
const HANDLING_TEXT := "HANDLING %d S"
const SELLS_FUEL_TEXT := "SELLS %s FUEL"
const SELLS_FUEL_FOR := "SELLS %s FUEL FOR %s"
const SELLS_FUEL_BAR := "RED: SELLS FUEL"
const NOTE_GAP := "   "
# The key hint on an open row's name and on its Crates control; elsewhere the Office's own.
const OPEN_ROW_HINT := "UP DOWN MOVE   RETURN CLOSE   ESC BACK"
const CONTROL_HINT := "← → CRATES   UP DOWN MOVE   RETURN DEAL   ESC BACK"
const NOT_ENOUGH_CREDIT := "NOT ENOUGH CREDIT: %s SHORT"
const CREDIT_TEXT := "CREDIT %s"
const TOTAL_TEXT := "TOTAL %s"
const YOU_GET_TEXT := "YOU GET %s"
const DAMAGED_TEXT := "%d DAMAGED"
const INTACT_TEXT := "%d INTACT"
const SELL_AT_TEXT := "%s, SELL AT %s"
const WORDS_GAP := "   "
const MORE_ABOVE := "MORE ABOVE"
const MORE_BELOW := "MORE BELOW"
const MORE_GAP := "   "
# The right column's lines.
const LOAD_LABEL := "LOAD"
const GOODS_LABEL := "GOODS"
const ROOM_LABEL := "ROOM"
const EMPTY_LOAD := "EMPTY"
const PASSENGERS_TEXT := "%d PASSENGERS"
const CARGO_TEXT := "%s CARGO"
const LOAD_GAP := "  "
const CRATES_TEXT := "%d CRATES"
const ROOM_AFTER_TEXT := "%s, AFTER %d"
const CARGO_LABEL := "CARGO"
const FUEL_CAP_LABEL := "FUEL CAP"
const COLUMN_LABEL_WIDTH := 80.0
# The NEWS panel: its label, what it says without News, and how many items it shows (the newest
# whole, the rest dim).
const NEWS_LABEL := "NEWS"
const NO_NEWS := "NO NEWS"
const NEWS_SHOWN := 3
const BAR_HEIGHT := 16.0
# How far the FUEL CAP line reaches above and below the bar.
const CAP_OVERHANG := 4.0
# An open row's lines under it: one per Place, the Crates aboard, their condition in words, the
# Crates control with its total, its reason.
const PLACE_LINES := 4
const DETAIL_LINES := PLACE_LINES + 4
const DETAIL_LINE_HEIGHT := Office.TEXT_SIZE + Office.LINE_GAP
const CONTROL_SIZE := Vector2(220, 26)
# The control's stop takes the bottom of the details: the control's line and the reason's.
const CONTROL_SPAN := 2.0 * DETAIL_LINE_HEIGHT + ROW_PADDING / 2.0
const CRATE_BLOCK := 8.0
const CRATE_GAP := 3.0
const DETAILS_ALPHA := 0.14
const COLUMN_GAP := 32.0
# Under the list: the MORE ABOVE / MORE BELOW line, then the Office's notice line.
const MORE_LINE := Office.TEXT_SIZE + Office.LINE_GAP / 2.0
const NOTICE_LINE := Office.TEXT_SIZE + Office.LINE_GAP / 2.0
# A held Left/Right: seconds before it repeats, the first repeats' interval, the fastest one, and the
# seconds of repeating it takes to get there. Placeholders for playtests.
const REPEAT_DELAY := 0.35
const REPEAT_SLOWEST := 0.12
const REPEAT_FASTEST := 0.02
const REPEAT_RAMP := 2.0

var office: Office
var market: Market
var economy: Economy
var hangar: Hangar
# The open rows and the cursor, walking each row's name and, on an open row, its Crates control.
var list: ExpandableList
# Each open row's Crates: above 0 to buy, below 0 to sell. A row without an entry holds 0.
var amounts: Dictionary[Commodity, int] = {}
# How long Left or Right has been held on a Crates control, and when its next repeat is due.
var held_for := 0.0
var repeat_at := 0.0


func _init(owner: Office, owner_market: Market, owner_economy: Economy, owner_hangar: Hangar) -> void:
	office = owner
	market = owner_market
	economy = owner_economy
	hangar = owner_hangar
	open()


# Each opening of TRADE starts on the top row, every row closed.
func open() -> void:
	list = ExpandableList.new(func() -> Array: return Commodity.ALL, func(_item: Object) -> bool: return true,
		measure, CONTROL_SPAN)
	list.keep_open_items_whole = true
	amounts.clear()


# Returns whether it used the event: Up/Down walk the stops, Return opens or closes a row, Left/Right
# set the Crates. Up from the top row and Escape are left to the Office.
func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up") and not at_top():
		list.move(-1)
	elif event.is_action_pressed("ui_down"):
		list.move(1)
	elif event.is_action_pressed("ui_accept") and not on_control():
		list.toggle()
		if not list.selected_index() in list.expanded_rows():
			amounts.erase(list.selected())
	elif event.is_action_pressed("ui_accept"):
		if amount() != 0:
			confirm()
	elif on_control() and event.is_action_pressed("ui_left"):
		step(-1)
	elif on_control() and event.is_action_pressed("ui_right"):
		step(1)
	else:
		return false
	return true


# Every frame: open rows grow open, the list follows the cursor, and a held Left or Right repeats
# once it has been held REPEAT_DELAY, every REPEAT_SLOWEST at first and every REPEAT_FASTEST after
# REPEAT_RAMP more; a popup or leaving the control stops it.
func tick(delta: float) -> void:
	list.tick(delta)
	list.follow(list_area(office.market_area(office.body_area(Rect2(Vector2.ZERO, office.terminal.size)))).size.y)
	var direction := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if direction == 0 or not control_lit() or office.screen != Office.Screen.MARKET or not office.showing:
		held_for = 0.0
		return
	held_for += delta
	if held_for < REPEAT_DELAY:
		repeat_at = REPEAT_DELAY
		return
	while held_for >= repeat_at:
		step(direction)
		repeat_at += lerpf(REPEAT_SLOWEST, REPEAT_FASTEST, clampf((repeat_at - REPEAT_DELAY) / REPEAT_RAMP, 0.0, 1.0))


# One Crate more (1) or fewer (-1) on the control under the cursor, stopping at every Crate aboard and
# at the Room.
func step(direction: int) -> void:
	var commodity := list.selected() as Commodity
	var crates := amount()
	if direction < 0:
		crates = maxi(crates - 1, -aboard(commodity))
	else:
		crates = mini(crates + 1, maxi(economy.room(), 0)) if crates >= 0 else crates + 1
	amounts[commodity] = crates


# Return on the Crates control: refused with its reason when it has one, else asks first, then pays
# at once and moves the Crates aboard or off the ship in service.
func confirm() -> void:
	if reason() != "":
		office.show_notice(reason(), true)
		return
	var deal := quote()
	var ship := hangar.in_service
	var at := office.place
	var count := absi(deal.crates)
	var sold := fuel_sold()
	var handling := HANDLING_TEXT % Hangar.handling_seconds(deal.crates, sold)
	var on_yes := func() -> void:
		economy.pay_for_goods(ship, deal)
		hangar.load_goods(ship, deal.commodity, deal.crates)
		economy.handle_crates(ship, deal.crates, sold, at)
		market.trade(deal)
		amounts[deal.commodity] = 0
		office.show_notice((BOUGHT_NOTICE if deal.buying() else SOLD_NOTICE) % [count, deal.commodity.name, handling])
	if deal.buying():
		var after := economy.balance - net_cost()
		var warnings := PackedStringArray()
		if sold > 0.0:
			warnings.append(SELLS_FUEL_FOR % [Office.litres(sold), Economy.eur(ship.buy_back_value(sold, at))])
		if after < 0:
			warnings.append(HangarScreen.DEBT_WARNING % Economy.eur(after))
		office.ask(BUY_QUESTION % [count, deal.commodity.name, "%s"], Economy.eur(deal.total()), on_yes,
			NOTE_GAP.join(warnings))
	else:
		office.ask(SELL_QUESTION % [count, deal.commodity.name, "%s"], Economy.eur(deal.total()), on_yes)


func at_top() -> bool:
	return list.selected_index() == 0 and not list.on_button()


# A row's Commodity: the cursor's row by default.
func commodity(index := -1) -> Commodity:
	return Commodity.ALL[list.selected_index() if index < 0 else index]


# The Crates a row's control holds: the cursor's row by default; 0 on a closed row.
func amount(index := -1) -> int:
	return amounts.get(commodity(index), 0)


# The deal a row's Crates control holds, priced Crate by Crate at this Place.
func quote(index := -1) -> Market.Quote:
	return market.quote(office.place, commodity(index), amount(index), hangar.in_service.conditions(commodity(index)))


# Kg of fuel a row's purchase pushes past the fuel cap of the ship in service, which it sells back;
# 0 for a sale or nothing chosen.
func fuel_sold(index := -1) -> float:
	return hangar.fuel_sold_for_goods(hangar.in_service, amount(index)) if amount(index) > 0 else 0.0


# What a row's purchase costs once the fuel it sells back is paid for.
func net_cost(index := -1) -> int:
	return quote(index).total() - hangar.in_service.buy_back_value(fuel_sold(index), office.place)


# The Crates being bought (above 0) or sold (below 0) on the row under the cursor, if it's open.
func deal_crates() -> int:
	return amount() if list.selected_index() in list.expanded_rows() else 0


# A row's height and its details' height when open.
func measure(_item: Object) -> Vector2:
	return Vector2(ROW_HEIGHT, DETAIL_LINES * DETAIL_LINE_HEIGHT + ROW_PADDING)


# The list's rows, under the column heads and above the MORE line and the notice line.
static func list_area(area: Rect2) -> Rect2:
	return Rect2(area.position.x, area.position.y + HEADS_HEIGHT, area.size.x * LIST_SHARE,
		area.size.y - HEADS_HEIGHT - MORE_LINE - NOTICE_LINE)


# Observable state

func selected_row() -> int:
	return list.selected_index()


# Per row: name, Fragility ("FRAGILE", "DELICATE", "" for Sturdy; shown as an icon), ASKS, PAYS and ABOARD, as shown.
func rows() -> Array[PackedStringArray]:
	var lines: Array[PackedStringArray] = []
	for each in Commodity.ALL:
		lines.append(PackedStringArray([each.name, each.fragility_name(),
			Economy.eur(market.ask(office.place, each)), Economy.eur(market.pay(office.place, each)),
			str(aboard(each))]))
	return lines


# An open row's Places (the cursor's row by default), this one on top: [name, role, ASKS, PAYS, age].
# This Place shows what it asks and pays now and `NOW`; the others only what they paid when last
# seen, with its Price age (`3 H AGO`, `2 D AGO` past a day) and no ASKS ("").
func place_lines(index := -1) -> Array[PackedStringArray]:
	var of := commodity(index)
	var lines: Array[PackedStringArray] = []
	for place in places_in_order():
		var role: String = ROLE_TEXT[market.role(place, of)]
		if place == office.place:
			lines.append(PackedStringArray([Transaction.place_name(place), role, Economy.eur(market.ask(place, of)),
				Economy.eur(market.pay(place, of)), NOW_TEXT]))
		else:
			lines.append(PackedStringArray([Transaction.place_name(place), role, "",
				Economy.eur(market.seen_pay(place, of)), age_text(place)]))
	return lines


# This Place, then the others in Market order.
func places_in_order() -> Array[Location]:
	var order: Array[Location] = [office.place]
	for place in Market.places():
		if place != office.place:
			order.append(place)
	return order


# A Place's Price age: `3 H AGO`, whole hours rounded down, or `2 D AGO` past a day.
func age_text(place: Location) -> String:
	return hours_text(market.price_age_hours(place))


# An age in whole in-game hours: `3 H AGO`, or `2 D AGO` past a day.
static func hours_text(hours: int) -> String:
	return DAYS_AGO % (hours / 24) if hours >= 24 else HOURS_AGO % hours


# The NEWS panel, newest first: the newest item's headline, direction line ("" for a Rumour) and
# age, then the two before it, headline and age; empty without News.
func news_lines() -> Array[PackedStringArray]:
	var lines: Array[PackedStringArray] = []
	for item in market.news_list.slice(0, NEWS_SHOWN):
		var age := hours_text(market.news_age_hours(item))
		lines.append(PackedStringArray([item.headline, item.direction, age]) if lines.is_empty()
			else PackedStringArray([item.headline, age]))
	return lines


# A Place line's PAYS is bright: this Place's own, or another's last-seen pay above what this Place
# asks now; dim otherwise.
func place_bright(line: int, index := -1) -> bool:
	if line == 0:
		return true
	var of := commodity(index)
	return market.seen_pay(places_in_order()[line], of) > market.ask(office.place, of)


# Crates of this Commodity aboard the ship in service.
func aboard(of: Commodity) -> int:
	return hangar.in_service.crates(of)


# The key hint for the stop under the cursor, or "" for the Office's.
func key_hint() -> String:
	if on_control():
		return CONTROL_HINT
	return OPEN_ROW_HINT if list.selected_index() in list.expanded_rows() else ""


# The open rows, top to bottom.
func open_rows() -> Array[int]:
	return list.expanded_rows()


# The cursor is on an open row's Crates control.
func on_control() -> bool:
	return list.on_button()


func aboard_text(index := -1) -> String:
	return ABOARD_TEXT % aboard(commodity(index))


# A row's red `4 DAMAGED` (its damaged Crates aboard), or "" with none.
func damaged_text(index: int) -> String:
	var count := hangar.in_service.damaged_crates(Commodity.ALL[index]).size()
	return DAMAGED_TEXT % count if count > 0 else ""


# A row's Crates aboard in words (the cursor's row by default): `8 INTACT   4 DAMAGED, SELL AT
# 38-76%`, either part only when it has Crates; "" with none aboard.
func condition_text(index := -1) -> String:
	var worn := hangar.in_service.damaged_crates(commodity(index))
	var intact := aboard(commodity(index)) - worn.size()
	var parts := PackedStringArray()
	if intact > 0:
		parts.append(INTACT_TEXT % intact)
	if not worn.is_empty():
		var worst := roundi(worn.front() * 100.0)
		var best := roundi(worn.back() * 100.0)
		var range_text := ("%d%%" % worst) if worst == best else ("%d-%d%%" % [worst, best])
		parts.append(SELL_AT_TEXT % [DAMAGED_TEXT % worn.size(), range_text])
	return WORDS_GAP.join(parts)


# A row's blocks (the cursor's row by default), one per Crate aboard as its Crate condition: the
# intact first, then the damaged from the best to the worst.
func crate_blocks(index := -1) -> Array[float]:
	var blocks := hangar.in_service.conditions(commodity(index))
	blocks.reverse()
	return blocks


func crates_text(index := -1) -> String:
	var crates := amount(index)
	if crates > 0:
		return BUY_TEXT % crates
	if crates < 0:
		return SELL_TEXT % -crates
	return NONE_TEXT


# Why a row's deal can't go ahead, or "": a purchase past the Credit limit. A sale always can.
func reason(index := -1) -> String:
	if amount(index) <= 0:
		return ""
	var short := economy.credit_shortfall(net_cost(index))
	return NOT_ENOUGH_CREDIT % Economy.eur(short) if short > 0 else ""


# What else a row's deal does, or "" with nothing chosen: SELLS 625 L FUEL when a purchase pushes the
# fuel past the fuel cap, then HANDLING n S.
func note(index := -1) -> String:
	if amount(index) == 0:
		return ""
	return deal_note(amount(index), fuel_sold(index), fuel_sold(index))


# What else moving this many Crates does (a deal or a Transfer): SELLS 625 L FUEL when it sells fuel
# (kg) back, then HANDLING n S, counting the fuel pumped out of the ship in service (kg).
static func deal_note(crates: int, sold: float, pumped_out: float) -> String:
	var parts := PackedStringArray()
	if sold > 0.0:
		parts.append(SELLS_FUEL_TEXT % Office.litres(sold))
	parts.append(HANDLING_TEXT % Hangar.handling_seconds(crates, pumped_out))
	return NOTE_GAP.join(parts)


# RED: SELLS FUEL while the deal under the cursor buys Crates past the FUEL CAP line, else "".
func bar_note() -> String:
	var levels := bar()
	return SELLS_FUEL_BAR if deal_crates() > 0 and levels.z > levels.w + 0.0001 else ""


# CREDIT €x, what's left of the Credit limit, while the balance is below the start balance; else "".
func credit_text() -> String:
	return CREDIT_TEXT % Economy.eur(economy.credit_left()) if economy.balance < Economy.START_BALANCE else ""


# TOTAL €x for a purchase, YOU GET €x for a sale.
func total_text(index := -1) -> String:
	return (YOU_GET_TEXT if amount(index) < 0 else TOTAL_TEXT) % Economy.eur(quote(index).total())


# MORE ABOVE and/or MORE BELOW while open rows lie scrolled out of the list, else "".
func more_text() -> String:
	var more := PackedStringArray()
	if list.more_above():
		more.append(MORE_ABOVE)
	if list.more_below():
		more.append(MORE_BELOW)
	return MORE_GAP.join(more)


# The right column: the ship in service's name, then LOAD, GOODS and ROOM, each "LABEL value".
func ship_lines() -> PackedStringArray:
	var lines := PackedStringArray([hangar.in_service.name])
	for pair: Array in column_pairs():
		lines.append("%s %s" % pair)
	return lines


func column_pairs() -> Array[Array]:
	var room := CRATES_TEXT % economy.room()
	if deal_crates() != 0:
		room = ROOM_AFTER_TEXT % [room, economy.room() - deal_crates()]
	return [[LOAD_LABEL, load_text()], [GOODS_LABEL, CRATES_TEXT % hangar.in_service.crates_aboard()],
		[ROOM_LABEL, room]]


# The Contracts' passengers and Cargo, loaded or not: 2 PASSENGERS  1 800 KG CARGO, or EMPTY.
func load_text() -> String:
	var parts := PackedStringArray()
	if economy.contract_passengers() > 0:
		parts.append(PASSENGERS_TEXT % economy.contract_passengers())
	if economy.contract_cargo() > 0.0:
		parts.append(CARGO_TEXT % Office.kg(economy.contract_cargo()))
	return LOAD_GAP.join(parts) if not parts.is_empty() else EMPTY_LOAD


# The hold bar's levels as shares of the maximum capacity: x the end of the Cargo, y the end of the
# solid Goods, z the end of the pulsing part (Crates being bought after the Goods, or being sold at
# the Goods' end), w the FUEL CAP line (Cargo and Goods past it push the fuel aboard past the fuel cap).
func bar() -> Vector4:
	var ship := hangar.in_service
	var cargo := economy.contract_cargo()
	var goods := cargo + ship.carried_mass()
	var after := goods + deal_crates() * Commodity.CRATE_MASS
	var passengers := economy.contract_load_mass() - cargo
	var cap := ship.maximum_weight() - ship.dry_mass() - hangar.fuel_after_pumping(ship) - passengers
	return Vector4(cargo, minf(goods, after), maxf(goods, after), cap) / ship.ship_type.cargo_capacity


# A row's Fragility icon colour: red for FRAGILE, white for DELICATE, black on the selected row.
func icon_color(index: int) -> Color:
	if is_lit(index):
		return Office.BLACK
	return office.palette.error if Commodity.ALL[index].fragility == Commodity.Fragility.FRAGILE \
		else office.palette.value


# The colour the column heads, the right column's labels, CARGO, the Places' roles and ages and the MORE line are drawn in.
func label_color() -> Color:
	return office.palette.label


# The row is inverted: its name is under the cursor, and the cursor isn't on the TRADE tabs.
func is_lit(index: int) -> bool:
	return index == list.selected_index() and not list.on_button() and not office.on_trade_tabs


# A row's Crates control is lit: it's under the cursor, with no popup over it.
func control_lit(index := -1) -> bool:
	return list.on_button() and (index < 0 or index == list.selected_index()) and not office.on_trade_tabs \
		and office.popup == Office.PopupKind.NONE


# Drawing

func draw(area: Rect2) -> void:
	var palette := office.palette
	var view := list_area(area)
	list.begin_draw(view.size.y)
	var column_x := view.end.x + COLUMN_GAP
	draw_ship_column(Rect2(column_x, area.position.y, area.end.x - column_x, area.size.y))
	var width := view.size.x - 2.0 * ROW_PADDING
	var x := view.position.x + ROW_PADDING
	var heads_y := area.position.y + Office.TEXT_SIZE
	for head: Array in [[COMMODITY_HEAD, 0.0], [ASKS_HEAD, ASKS_SHARE], [PAYS_HEAD, PAYS_SHARE]]:
		office.draw_text(head[0], Vector2(x + width * head[1], heads_y), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, label_color())
	office.draw_text(ABOARD_HEAD, Vector2(x, heads_y), Office.TEXT_SIZE, width, HORIZONTAL_ALIGNMENT_RIGHT,
		label_color())
	# Drawing has no clipping, so tints are cut to the list and lines outside it are skipped.
	var y := view.position.y - list.scroll
	var lines := rows()
	for i in lines.size():
		var box := Rect2(view.position.x, y, view.size.x, ROW_HEIGHT)
		var lit := is_lit(i)
		ExpandableList.draw_clipped_rect(office.terminal, box, view, palette.ink if lit else palette.row_tint(i))
		var baseline := Vector2(x, box.get_center().y + Office.TEXT_SIZE / 2.0)
		var ink := Office.BLACK if lit else palette.ink
		var name_x := list.draw_chevron(office.terminal, Commodity.ALL[i], box, baseline, Office.TEXT_SIZE, view, ink)
		if ExpandableList.line_fits(baseline.y, Office.TEXT_SIZE, view):
			var value := Office.BLACK if lit else palette.value
			office.draw_text(lines[i][0], Vector2(name_x, baseline.y), Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, ink)
			var icon_top := box.get_center().y - ICON_SIZE / 2.0
			if Commodity.ALL[i].fragility != Commodity.Fragility.STURDY \
					and icon_top >= view.position.y and icon_top + ICON_SIZE <= view.end.y:
				draw_icon(i, Vector2(name_x + office.text_width(lines[i][0], Office.TEXT_SIZE) + ICON_GAP, icon_top))
			office.draw_text(lines[i][2], baseline + Vector2(width * ASKS_SHARE, 0.0), Office.TEXT_SIZE, -1.0,
				HORIZONTAL_ALIGNMENT_LEFT, value)
			office.draw_text(lines[i][3], baseline + Vector2(width * PAYS_SHARE, 0.0), Office.TEXT_SIZE, -1.0,
				HORIZONTAL_ALIGNMENT_LEFT, value)
			office.draw_text(lines[i][4], baseline, Office.TEXT_SIZE, width, HORIZONTAL_ALIGNMENT_RIGHT, ink)
			var damaged := damaged_text(i)
			if damaged != "":
				var aboard_width := office.text_width(lines[i][4], Office.TEXT_SIZE) + Office.LINE_GAP
				office.draw_text(damaged, baseline, Office.TEXT_SIZE, width - aboard_width, HORIZONTAL_ALIGNMENT_RIGHT,
					Office.BLACK if lit else palette.error)
		y += ROW_HEIGHT
		var open_height := measure(Commodity.ALL[i]).y * list.open_share(Commodity.ALL[i])
		if open_height > 0.0:
			# Open details grow from the row, cut to their height so far.
			var clip := Rect2(view.position.x, y, view.size.x, open_height).intersection(view)
			var details := Rect2(view.position.x, y, view.size.x, measure(Commodity.ALL[i]).y)
			ExpandableList.draw_clipped_rect(office.terminal, details, clip, Color(palette.ink, DETAILS_ALPHA))
			draw_details(i, list.details_box(Commodity.ALL[i], box, name_x, y, details.size.y), Rect2(x, 0.0, width, 0.0),
				clip)
			y += open_height
	office.draw_text(more_text(), Vector2(view.position.x, view.end.y + MORE_LINE), Office.TEXT_SIZE, view.size.x,
		HORIZONTAL_ALIGNMENT_CENTER, label_color())


# An open row's lines in its details box (indented under the row's name, short of its right edge):
# ABOARD n and a block per Crate (full for intact, a red outline filled to its Crate condition for a
# damaged one), the Crates in words, the Crates control with its total beside it, and its red reason;
# only what lies inside clip is drawn. `columns` is the list's text span (x and width), which the
# Place lines' prices line up under.
func draw_details(index: int, box: Rect2, columns: Rect2, clip: Rect2) -> void:
	var palette := office.palette
	var x := box.position.x
	var baseline := box.position.y + DETAIL_LINE_HEIGHT - Office.LINE_GAP / 2.0
	draw_places(index, Rect2(x, baseline, box.size.x, 0.0), columns, clip)
	baseline += PLACE_LINES * DETAIL_LINE_HEIGHT
	if ExpandableList.line_fits(baseline, Office.TEXT_SIZE, clip):
		var aboard_line := aboard_text(index)
		office.draw_text(aboard_line, Vector2(x, baseline), Office.TEXT_SIZE)
		var block_x := x + office.text_width(aboard_line, Office.TEXT_SIZE) + Office.LINE_GAP
		for block in crate_blocks(index):
			if block_x + CRATE_BLOCK > box.end.x:
				break
			var square := Rect2(block_x, baseline - CRATE_BLOCK, CRATE_BLOCK, CRATE_BLOCK)
			if block >= 1.0:
				office.terminal.draw_rect(square, palette.value)
			else:
				var fill := CRATE_BLOCK * block
				office.terminal.draw_rect(Rect2(square.position.x, square.end.y - fill, CRATE_BLOCK, fill), palette.error)
				office.terminal.draw_rect(square, palette.error, false, 1.0)
			block_x += CRATE_BLOCK + CRATE_GAP
	if ExpandableList.line_fits(baseline + DETAIL_LINE_HEIGHT, Office.TEXT_SIZE, clip):
		office.draw_text(condition_text(index), Vector2(x, baseline + DETAIL_LINE_HEIGHT), Office.TEXT_SIZE)
	var control := Rect2(Vector2(x, box.position.y + (PLACE_LINES + 2.0) * DETAIL_LINE_HEIGHT + ROW_PADDING / 2.0),
		CONTROL_SIZE)
	if clip.encloses(control):
		office.draw_action(control, crates_text(index), "", control_lit(index))
		var total_baseline := Vector2(control.end.x + Office.LINE_GAP, control.get_center().y + Office.TEXT_SIZE / 2.0)
		office.draw_text(total_text(index), total_baseline, Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT,
			palette.value)
	if ExpandableList.line_fits(box.end.y - ROW_PADDING, Office.TEXT_SIZE, clip):
		var red_line := reason(index) if reason(index) != "" else note(index)
		office.draw_text(red_line, Vector2(x, box.end.y - ROW_PADDING), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, palette.error)


# An open row's Place lines, from the first baseline (`line.position`) across `line.size.x`: each
# Place's name (this one's in white), its role, this one's ASKS and its PAYS under the list's own
# ASKS and PAYS heads (shares of `columns`, the list's text span; PAYS bright or dim, as
# `place_bright()`) and, at the right, its age; only lines inside clip are drawn.
func draw_places(index: int, line: Rect2, columns: Rect2, clip: Rect2) -> void:
	var palette := office.palette
	var lines := place_lines(index)
	for i in lines.size():
		var baseline := Vector2(line.position.x, line.position.y + i * DETAIL_LINE_HEIGHT)
		if not ExpandableList.line_fits(baseline.y, Office.TEXT_SIZE, clip):
			continue
		office.draw_text(lines[i][0], baseline, Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT,
			palette.value if i == 0 else palette.ink)
		var column_at := func(share: float) -> Vector2: return Vector2(columns.position.x + columns.size.x * share, baseline.y)
		office.draw_text(lines[i][1], column_at.call(ROLE_SHARE), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, label_color())
		office.draw_text(lines[i][2], column_at.call(ASKS_SHARE), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, palette.value)
		office.draw_text(lines[i][3], column_at.call(PAYS_SHARE), Office.TEXT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, palette.value if place_bright(i, index) else palette.dim_ink)
		office.draw_text(lines[i][4], baseline, Office.TEXT_SIZE, line.size.x, HORIZONTAL_ALIGNMENT_RIGHT,
			label_color())


# Right of the list: the ship in service's name, LOAD, GOODS and ROOM, the hold bar, then what's
# left of the Credit limit when it applies.
func draw_ship_column(column: Rect2) -> void:
	var palette := office.palette
	var x := column.position.x
	var y := column.position.y + Office.STAT_SIZE
	office.draw_text(hangar.in_service.name, Vector2(x, y), Office.STAT_SIZE, column.size.x,
		HORIZONTAL_ALIGNMENT_LEFT, palette.value)
	y += Office.LINE_GAP / 2.0
	for pair: Array in column_pairs():
		y += Office.TEXT_SIZE + Office.LINE_GAP / 2.0
		office.draw_text(pair[0], Vector2(x, y), Office.TEXT_SIZE, COLUMN_LABEL_WIDTH, HORIZONTAL_ALIGNMENT_LEFT,
			label_color())
		office.draw_text(pair[1], Vector2(x + COLUMN_LABEL_WIDTH, y), Office.TEXT_SIZE, column.size.x - COLUMN_LABEL_WIDTH,
			HORIZONTAL_ALIGNMENT_LEFT, palette.value)
	y += Office.LINE_GAP
	var frame := Rect2(x, y, column.size.x, BAR_HEIGHT)
	var cap_x := draw_hold_bar(frame)
	y = frame.end.y + Office.TEXT_SIZE + CAP_OVERHANG
	office.draw_text(CARGO_LABEL, Vector2(x, y), Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, label_color())
	if cap_x >= 0.0:
		var label_width := office.text_width(FUEL_CAP_LABEL, Office.TEXT_SIZE)
		office.draw_text(FUEL_CAP_LABEL, Vector2(clampf(cap_x - label_width / 2.0, x, frame.end.x - label_width), y),
			Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, palette.value)
	if bar_note() != "":
		y += Office.LINE_GAP / 2.0 + Office.TEXT_SIZE
		office.draw_text(bar_note(), Vector2(x, y), Office.TEXT_SIZE, column.size.x, HORIZONTAL_ALIGNMENT_LEFT,
			palette.error)
	if credit_text() != "":
		y += Office.LINE_GAP + Office.TEXT_SIZE
		office.draw_text(credit_text(), Vector2(x, y), Office.TEXT_SIZE, column.size.x)
	draw_news(Rect2(x, y + Office.LINE_GAP, column.size.x, column.end.y - y - Office.LINE_GAP))


# One text of the NEWS panel: its words, size and colour, and whether a gap follows it (after each
# item).
class NewsText:
	var text: String
	var size: int
	var color: Color
	var gap_after: bool

	func _init(words: String, at_size: int, in_color: Color, gap := false) -> void:
		text = words
		size = at_size
		color = in_color
		gap_after = gap


# The NEWS panel under the hold bar: its label, then the newest item large (its headline in white
# at STAT_SIZE, its direction line, its age) and the two before it dim (headline and age), each
# wrapped to the column; lines past its bottom aren't drawn.
func draw_news(panel: Rect2) -> void:
	var palette := office.palette
	var y := panel.position.y + Office.TEXT_SIZE
	office.draw_text(NEWS_LABEL, Vector2(panel.position.x, y), Office.TEXT_SIZE, panel.size.x,
		HORIZONTAL_ALIGNMENT_LEFT, label_color())
	var lines := news_lines()
	if lines.is_empty():
		y += Office.TEXT_SIZE + Office.LINE_GAP / 2.0
		office.draw_text(NO_NEWS, Vector2(panel.position.x, y), Office.TEXT_SIZE, panel.size.x,
			HORIZONTAL_ALIGNMENT_LEFT, palette.dim_ink)
		return
	var texts: Array[NewsText] = []
	var newest := lines[0]
	texts.append(NewsText.new(newest[0], Office.STAT_SIZE, palette.value))
	if newest[1] != "":
		texts.append(NewsText.new(newest[1], Office.TEXT_SIZE, palette.ink))
	texts.append(NewsText.new(newest[2], Office.TEXT_SIZE, label_color(), true))
	for older in lines.slice(1):
		texts.append(NewsText.new(older[0], Office.TEXT_SIZE, palette.dim_value))
		texts.append(NewsText.new(older[1], Office.TEXT_SIZE, palette.dim_ink, true))
	y += Office.LINE_GAP / 2.0
	for text in texts:
		for line in wrapped(text.text, text.size, panel.size.x):
			y += text.size + Office.LINE_GAP / 4.0
			if y > panel.end.y:
				return
			office.draw_text(line, Vector2(panel.position.x, y), text.size, panel.size.x,
				HORIZONTAL_ALIGNMENT_LEFT, text.color)
		if text.gap_after:
			y += Office.LINE_GAP / 2.0


# A text broken into lines at spaces, each fitting this width at this size where a word allows.
func wrapped(text: String, size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in text.split(" ", false):
		var longer := word if line == "" else line + " " + word
		if line != "" and office.text_width(longer, size) > width:
			lines.append(line)
			line = word
		else:
			line = longer
	if line != "":
		lines.append(line)
	return lines


# The hold bar filling left to right, as the FUEL screen's Tank bar fills up: the Cargo dim, the
# Goods solid, the pulsing part (red where Crates bought pass the FUEL CAP line), the frame and the
# FUEL CAP line. Returns the line's x, or -1 when
# the fuel cap lies past the bar.
func draw_hold_bar(frame: Rect2) -> float:
	var palette := office.palette
	var levels := bar()
	var inner := frame.grow(-Office.LINE_WIDTH * 2.0)
	var level_x := func(share: float) -> float: return inner.position.x + inner.size.x * clampf(share, 0.0, 1.0)
	var span := func(from: float, to: float, color: Color) -> void:
		var left: float = level_x.call(from)
		var right: float = level_x.call(to)
		if right > left:
			office.terminal.draw_rect(Rect2(left, inner.position.y, right - left, inner.size.y), color)
	var pulse := lerpf(FuelScreen.PULSE_LOW, FuelScreen.PULSE_HIGH,
		0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * FuelScreen.PULSE_HZ))
	span.call(0.0, levels.x, palette.dim_ink)
	span.call(levels.x, levels.y, palette.ink)
	if deal_crates() > 0 and levels.z > levels.w:
		span.call(levels.y, maxf(levels.y, levels.w), Color(palette.ink, pulse))
		span.call(maxf(levels.y, levels.w), levels.z, Color(palette.error, pulse))
	else:
		span.call(levels.y, levels.z, Color(palette.ink, pulse))
	office.terminal.draw_rect(frame, palette.ink, false, Office.LINE_WIDTH)
	if levels.w < 0.0 or levels.w >= 1.0:
		return -1.0
	var cap_x: float = level_x.call(levels.w)
	office.terminal.draw_line(Vector2(cap_x, frame.position.y - CAP_OVERHANG), Vector2(cap_x, frame.end.y + CAP_OVERHANG),
		palette.value, Office.LINE_WIDTH)
	return cap_x


# A row's Fragility icon, its strokes scaled into an ICON_SIZE square at top_left.
func draw_icon(index: int, top_left: Vector2) -> void:
	var strokes := FRAGILE_ICON if Commodity.ALL[index].fragility == Commodity.Fragility.FRAGILE \
		else DELICATE_ICON
	for stroke: Array in strokes:
		var points := PackedVector2Array()
		for point: Vector2 in stroke:
			points.append(top_left + point * ICON_SIZE)
		office.terminal.draw_polyline(points, icon_color(index), Office.LINE_WIDTH)
