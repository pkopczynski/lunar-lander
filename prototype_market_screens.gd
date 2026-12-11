extends Control
# PROTOTYPE: throwaway, never merge. Wayfinder ticket "The Market and Offers screens on the
# Terminal" (#154, map #148). Run: Godot --path . prototype_market_screens.tscn
#
# Three variants of the Market screen, switchable with TAB. The station's TRADE tile (MARKET and
# OFFERS tabs), the Workshop's MARKET entry, the YES/NO confirm and the Bank account are shared.
#   A  PRICE BOARD  one grid: every Commodity against HERE (asks / pays) and the three other
#                   Places' last-seen PAYS with their age; ← → sets the deal on the row, RETURN deals.
#                   NEWS is a strip of the latest three under the deal bar.
#   B  TRADE DESK   like Transport offers: Commodity rows on the left, RETURN opens one (roles and
#                   last-seen prices at every Place, its Crates aboard, then AMOUNT / MAX / DEAL
#                   buttons as on the FUEL screen). The right column is the HOLD and all the NEWS.
#   C  ROUTES       pick where you'll sell (< STATION >, with its age): rows sorted by margin per
#                   Crate, BUY HERE against SELL THERE; a narrow NEWS column on the right.
# F1 moves to the next Place (station, then each pad's Workshop; the old Place's prices freeze),
# F2 toggles Contracts aboard (less room), F3 fires a News item (unseen marker), F4 a Hard landing
# (Delicate and Fragile Crates lose condition), F5 cycles the balance.
# All state is in memory; every price follows #151/#155's placeholders.

enum Screen { MAIN, TRADE, SHIP, MARKET, BANK }

const FONT := preload("res://fonts/Silkscreen-Regular.ttf")
const VARIANTS := ["A", "B", "C"]
const VARIANT_NAMES := ["PRICE BOARD", "TRADE DESK", "ROUTES"]
const GREEN := Color(0.25, 1.0, 0.4)
const ORANGE := Color(1.0, 0.62, 0.15)
const WHITE := Color(0.9, 1.0, 0.92)
const WARM_WHITE := Color(1.0, 0.96, 0.9)
const RED := Color(1.0, 0.3, 0.25)
const BLACK := Color.BLACK
const MARGIN := 24.0
const PADDING := 32.0
const BORDER := 3.0
const LINE := 2.0
const HEADER := 24
const TEXT := 16
const SMALL := 12
const STAT := 24
const GAP := 14.0
const ROW_H := 28.0

const PLACES := ["STATION", "VALLEY", "MINE", "METROPOLIS"]
const ROLE_FACTOR := {"P": 0.7, "-": 1.0, "C": 1.3}
const ROLE_TEXT := {"P": "PRODUCES", "-": "", "C": "NEEDS"}
const COMMODITIES := [
	{"name": "FOOD", "base": 2400, "frag": "DELICATE", "roles": ["-", "P", "C", "C"]},
	{"name": "WATER", "base": 900, "frag": "", "roles": ["C", "-", "P", "C"]},
	{"name": "ORE", "base": 1200, "frag": "", "roles": ["C", "-", "P", "-"]},
	{"name": "ALLOYS", "base": 3000, "frag": "", "roles": ["P", "C", "-", "C"]},
	{"name": "ELECTRONICS", "base": 7500, "frag": "FRAGILE", "roles": ["C", "C", "C", "P"]},
	{"name": "MEDICINE", "base": 6600, "frag": "FRAGILE", "roles": ["-", "P", "C", "-"]},
]
# Hold: a Sparrow with a full tank holds about 72 Crates; past FUEL_FREE Crates of Load the fuel
# cap bites and each Crate more sells back 125 L.
const HOLD_CRATES := 72
const FUEL_FREE := 44
const LITRES_PER_CRATE := 125
const STATION_FUEL := 0.60
const BALANCES := [48000, 6200, 210000]
const NEWS_POOL := [
	["MINERS REPORT TREMORS", ""],
	["CAVE-IN AT THE MINE", "ORE AND MEDICINE PRICES RISING AT THE MINE"],
	["SMELTER OVERPRODUCTION", "ALLOYS PRICES FALLING AT THE STATION"],
	["SUNSPOT ACTIVITY RISING", ""],
	["SOLAR STORM", "ELECTRONICS PRICES RISING EVERYWHERE"],
]

var variant := 0
var place := 0
var screen := Screen.MAIN
var tile := 2
var ship_row := 2
var tab := 0
var on_tabs := false
var row := 0
var amount := 0
# B: whether the selected Commodity is open, and the cursor over its buttons (-1: on the row).
var b_open := false
var b_button := -1
# C: the Place you'd sell at.
var c_target := 2
var balance_index := 0
var balance := BALANCES[0]
var contracts := true
var wander := {}
var saturation := {}
var event := {}
# Last-seen prices per Place: {"ask": [...], "pay": [...], "age": hours}.
var seen := {}
# Goods aboard: Commodity index -> Array of [count, condition %].
var goods := {}
var news: Array = []
var news_unseen := false
var news_drawn := 0
var transactions: Array = []
var bank_row := 0
var handling := 0.0
var popup := {}
var popup_yes := true
var notice := ""
var notice_red := false
var notice_left := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 154
	for p in PLACES.size():
		for c in COMMODITIES.size():
			wander[key(p, c)] = rng.randf_range(0.9, 1.1)
			saturation[key(p, c)] = 1.0
			event[key(p, c)] = 1.0
	event[key(2, 2)] = 2.6
	event[key(2, 5)] = 2.2
	event[key(0, 3)] = 0.6
	for p in PLACES.size():
		seen[p] = snapshot(p)
	seen[1].age = 7
	seen[2].age = 3
	seen[3].age = 30
	seen[0].age = 0
	goods = {2: [[12, 100]], 4: [[8, 100], [4, 62]], 0: [[6, 100]]}
	news = [
		{"head": "CAVE-IN AT THE MINE", "dir": "ORE AND MEDICINE PRICES RISING AT THE MINE", "age": 2},
		{"head": "MINERS REPORT TREMORS", "dir": "", "age": 6},
		{"head": "SMELTER OVERPRODUCTION", "dir": "ALLOYS PRICES FALLING AT THE STATION", "age": 11},
		{"head": "BUMPER HARVEST IN THE VALLEY", "dir": "FOOD PRICES FALLING IN THE VALLEY", "age": 31},
		{"head": "NEW FAB LINE IN METROPOLIS", "dir": "ELECTRONICS PRICES FALLING IN METROPOLIS", "age": 52},
	]
	transactions = [
		{"label": "CONTRACT  MINE", "payout": 11250, "details": [["DELIVERED", "2 PASSENGERS"]]},
		{"label": "FUEL  STATION  2 000 L", "payout": -1200, "details": [["PRICE", "€0.60 / L"]]},
	]


func key(p: int, c: int) -> String:
	return "%d,%d" % [p, c]


func _process(delta: float) -> void:
	var redraw := false
	if notice_left > 0.0:
		notice_left -= delta
		redraw = true
	if handling > 0.0:
		handling = maxf(handling - delta, 0.0)
		redraw = true
	if redraw:
		queue_redraw()


# Model

func mid(p: int, c: int) -> float:
	var co: Dictionary = COMMODITIES[c]
	return co.base * ROLE_FACTOR[co.roles[p]] * wander[key(p, c)] * saturation[key(p, c)] * event[key(p, c)]


func asks(p: int, c: int) -> int:
	return int(round(mid(p, c) * 1.05))


func pays(p: int, c: int) -> int:
	return int(round(mid(p, c) * 0.95))


func snapshot(p: int) -> Dictionary:
	var a := []
	var b := []
	for c in COMMODITIES.size():
		a.append(asks(p, c))
		b.append(pays(p, c))
	return {"ask": a, "pay": b, "age": 0}


# What the player knows: live here, last-seen elsewhere.
func known_ask(p: int, c: int) -> int:
	return asks(p, c) if p == place else seen[p].ask[c]


func known_pay(p: int, c: int) -> int:
	return pays(p, c) if p == place else seen[p].pay[c]


func age_text(p: int) -> String:
	if p == place:
		return "NOW"
	var h: int = seen[p].age
	return "%d D AGO" % (h / 24) if h >= 24 else "%d H AGO" % h


func aboard(c: int) -> int:
	var n := 0
	for g: Array in goods.get(c, []):
		n += g[0]
	return n


func goods_crates() -> int:
	var n := 0
	for c in goods:
		n += aboard(c)
	return n


func cargo_crates() -> int:
	return 18 if contracts else 0


func room() -> int:
	return HOLD_CRATES - goods_crates() - cargo_crates()


func groups_text(c: int) -> String:
	var parts := PackedStringArray()
	for g: Array in goods.get(c, []):
		parts.append("%d @ %d%%" % [g[0], g[1]])
	return "  ".join(parts)


func damaged(c: int) -> bool:
	for g: Array in goods.get(c, []):
		if g[1] < 100:
			return true
	return false


# Crate by Crate: each one bought raises the price 0.4%, each one sold lowers it 0.4%. Sells the
# best Crates first.
func deal_total(c: int, n: int) -> int:
	var total := 0.0
	if n > 0:
		for i in n:
			total += asks(place, c) * pow(1.004, i)
		return int(round(total))
	var left := -n
	var i := 0
	for g: Array in goods.get(c, []):
		for j in mini(g[0], left):
			total += pays(place, c) * pow(0.996, i) * g[1] / 100.0
			i += 1
		left -= mini(g[0], left)
	return int(round(total))


func fuel_sold(n: int) -> int:
	if n <= 0:
		return 0
	var load := goods_crates() + cargo_crates()
	return maxi(load + n - maxi(FUEL_FREE, load), 0) * LITRES_PER_CRATE


func fuel_price() -> float:
	return STATION_FUEL * (1.0 if place == 0 else 0.9)


func lowest() -> int:
	return -aboard(row_commodity())


func highest() -> int:
	return maxi(room(), 0)


func step(direction: int) -> void:
	var size := 1 if absi(amount + direction) <= 5 and absi(amount) <= 5 else 5
	var next := amount + direction * size
	if size == 5:
		next = int(round(float(next) / 5.0)) * 5
	amount = clampi(next, lowest(), highest())


func reason() -> String:
	if handling > 0.0:
		return "HANDLING %d S" % ceili(handling)
	if amount == 0:
		return "NO CRATES CHOSEN"
	if amount > 0 and deal_total(row_commodity(), amount) > balance:
		return "NOT ENOUGH MONEY"
	return ""


func deal_label() -> String:
	var name: String = COMMODITIES[row_commodity()].name
	if amount > 0:
		return "BUY %d %s" % [amount, name]
	if amount < 0:
		return "SELL %d %s" % [-amount, name]
	return "DEAL"


func amount_text() -> String:
	if amount > 0:
		return "< BUY +%d >" % amount
	if amount < 0:
		return "< SELL -%d >" % -amount
	return "< 0 CRATES >"


func ask_deal() -> void:
	if reason() != "":
		show_notice(reason(), true)
		return
	var c := row_commodity()
	var n := amount
	var total := deal_total(c, n)
	var warning := ""
	var litres := fuel_sold(n)
	if litres > 0:
		warning = "SELLS %s L FUEL FOR %s" % [group(litres), eur(int(litres * fuel_price()))]
	var text := ("%s FOR %%s?" % deal_label())
	popup = {"text": text, "price": eur(total), "warning": warning, "yes": func() -> void: do_deal(c, n, total, litres)}
	popup_yes = true


func do_deal(c: int, n: int, total: int, litres: int) -> void:
	var co: Dictionary = COMMODITIES[c]
	var first := asks(place, c) if n > 0 else pays(place, c)
	var details := [["COMMODITY", co.name], ["CRATES", str(absi(n))], ["SHIP", "SPARROW 1"]]
	if n > 0:
		balance -= total
		var list: Array = goods.get(c, [])
		if not list.is_empty() and list[0][1] == 100:
			list[0][0] += n
		else:
			list.push_front([n, 100])
		goods[c] = list
		details.append(["PRICE", "%s TO %s" % [eur(first), eur(int(first * pow(1.004, n - 1)))]])
	else:
		balance += total
		var left := -n
		var sold := PackedStringArray()
		for g: Array in goods[c]:
			var take := mini(g[0], left)
			if take > 0:
				sold.append("%d @ %d%%" % [take, g[1]])
			g[0] -= take
			left -= take
		goods[c] = goods[c].filter(func(g: Array) -> bool: return g[0] > 0)
		if goods[c].is_empty():
			goods.erase(c)
		details.append(["PRICE", "%s TO %s" % [eur(first), eur(int(first * pow(0.996, -n - 1)))]])
		details.append(["CONDITION", "  ".join(sold)])
	details.append(["AVERAGE", eur(total / absi(n)) + " / CRATE"])
	saturation[key(place, c)] *= pow(1.004 if n > 0 else 0.996, absi(n))
	var verb := "BUY" if n > 0 else "SELL"
	transactions.push_front({"label": "GOODS  %s  %s %d %s" % [PLACES[place], verb, absi(n), co.name],
		"payout": -total if n > 0 else total, "details": details})
	if litres > 0:
		var back := int(litres * fuel_price())
		balance += back
		transactions.push_front({"label": "FUEL  %s  -%s L" % [PLACES[place], group(litres)], "payout": back,
			"details": [["BUY-BACK", "100%" if place == 0 else "90%"]]})
	handling = absi(n) * 0.1 + litres / 500.0
	amount = 0
	b_button = 0 if b_open else -1
	show_notice("%s: HANDLING %d S" % [deal_label_past(n, co.name), ceili(handling)])


func deal_label_past(n: int, name: String) -> String:
	return ("%d %s BOUGHT" if n > 0 else "%d %s SOLD") % [absi(n), name]


func show_notice(text: String, red := false) -> void:
	notice = text
	notice_red = red
	notice_left = 2.5


func move_place() -> void:
	seen[place] = snapshot(place)
	for p in PLACES.size():
		if p != place:
			seen[p].age += 3
	place = (place + 1) % PLACES.size()
	seen[place].age = 0
	screen = Screen.MAIN if place == 0 else Screen.SHIP
	amount = 0
	c_target = 0 if place != 0 else 2
	b_open = false
	b_button = -1


func fire_news() -> void:
	var item: Array = NEWS_POOL[news_drawn % NEWS_POOL.size()]
	news_drawn += 1
	for n: Dictionary in news:
		n.age += 2
	news.push_front({"head": item[0], "dir": item[1], "age": 0, "new": true})
	news = news.slice(0, 8)
	news_unseen = true


func hard_landing() -> void:
	for c in goods:
		var frag: String = COMMODITIES[c].frag
		if frag == "":
			continue
		var loss := 12 * (2 if frag == "FRAGILE" else 1)
		var merged := {}
		for g: Array in goods[c]:
			var cond := maxi(g[1] - loss, 0)
			if cond > 0:
				merged[cond] = merged.get(cond, 0) + g[0]
		var list := []
		for cond: int in merged:
			list.append([merged[cond], cond])
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
		goods[c] = list
	show_notice("HARD LANDING: DELICATE AND FRAGILE CRATES DAMAGED", true)


# The Commodity under the cursor (C sorts its rows).
func row_commodity() -> int:
	if variant == 2:
		return c_order()[clampi(row, 0, 5)]
	return clampi(row, 0, 5)


func c_order() -> Array:
	var order := range(COMMODITIES.size())
	order.sort_custom(func(a: int, b: int) -> bool: return margin(a) > margin(b))
	return order


func margin(c: int) -> int:
	return known_pay(c_target, c) - asks(place, c)


func c_targets() -> Array:
	return range(PLACES.size()).filter(func(p: int) -> bool: return p != place)


# Input

func _unhandled_input(event_in: InputEvent) -> void:
	if not event_in is InputEventKey or not event_in.pressed:
		return
	var k: Key = event_in.keycode
	match k:
		KEY_TAB:
			variant = (variant + 1) % VARIANTS.size()
			row = 0
			amount = 0
			b_open = false
			b_button = -1
		KEY_F1:
			move_place()
		KEY_F2:
			contracts = not contracts
		KEY_F3:
			fire_news()
		KEY_F4:
			hard_landing()
		KEY_F5:
			balance_index = (balance_index + 1) % BALANCES.size()
			balance = BALANCES[balance_index]
		_:
			if not popup.is_empty():
				popup_input(event_in)
			else:
				screen_input(event_in)
	dump()
	queue_redraw()
	accept_event()


func popup_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
		popup_yes = not popup_yes
	elif e.is_action_pressed("ui_accept"):
		var yes: Callable = popup.yes
		var was_yes := popup_yes
		popup = {}
		if was_yes:
			yes.call()
	elif e.is_action_pressed("ui_cancel"):
		popup = {}


func screen_input(e: InputEvent) -> void:
	match screen:
		Screen.MAIN:
			if e.is_action_pressed("ui_left"):
				tile = maxi(tile - 1, 0)
			elif e.is_action_pressed("ui_right"):
				tile = mini(tile + 1, 3)
			elif e.is_action_pressed("ui_accept"):
				if tile == 2:
					open_market(Screen.TRADE)
				elif tile == 3:
					screen = Screen.BANK
		Screen.SHIP:
			if e.is_action_pressed("ui_up"):
				ship_row = maxi(ship_row - 1, 0)
			elif e.is_action_pressed("ui_down"):
				ship_row = mini(ship_row + 1, 2)
			elif e.is_action_pressed("ui_accept") and ship_row == 2:
				open_market(Screen.MARKET)
		Screen.BANK:
			if e.is_action_pressed("ui_up"):
				bank_row = maxi(bank_row - 1, 0)
			elif e.is_action_pressed("ui_down"):
				bank_row = mini(bank_row + 1, transactions.size() - 1)
			elif e.is_action_pressed("ui_cancel"):
				screen = Screen.MAIN
		Screen.TRADE, Screen.MARKET:
			if screen == Screen.TRADE and (on_tabs or tab == 1):
				tabs_input(e)
			else:
				market_input(e)


func open_market(which: Screen) -> void:
	screen = which
	tab = 0
	on_tabs = false
	row = 0
	amount = 0
	news_unseen = false


func tabs_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
		tab = 1 - tab
		on_tabs = true
	elif e.is_action_pressed("ui_down") and tab == 0:
		on_tabs = false
	elif e.is_action_pressed("ui_up"):
		on_tabs = true
	elif e.is_action_pressed("ui_cancel"):
		screen = Screen.MAIN


func leave_market() -> void:
	screen = Screen.MAIN if place == 0 else Screen.SHIP


func market_input(e: InputEvent) -> void:
	match variant:
		0:
			a_input(e)
		1:
			b_input(e)
		2:
			c_input(e)


# A: UP/DOWN rows (UP from the top reaches the tabs), ← → the deal, RETURN deals.
func a_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_up"):
		if row == 0:
			on_tabs = screen == Screen.TRADE
		else:
			row -= 1
			amount = 0
	elif e.is_action_pressed("ui_down"):
		row = mini(row + 1, 5)
		amount = 0
	elif e.is_action_pressed("ui_left"):
		step(-1)
	elif e.is_action_pressed("ui_right"):
		step(1)
	elif e.is_action_pressed("ui_accept"):
		ask_deal()
	elif e.is_action_pressed("ui_cancel"):
		leave_market()


# B: rows; RETURN opens one, its buttons AMOUNT / MAX / DEAL walked with UP/DOWN; ESC closes.
func b_input(e: InputEvent) -> void:
	if b_open and b_button >= 0:
		if e.is_action_pressed("ui_up"):
			b_button -= 1
		elif e.is_action_pressed("ui_down"):
			if b_button < 2:
				b_button += 1
			else:
				b_button = -1
				row = mini(row + 1, 5)
				b_open = false
		elif e.is_action_pressed("ui_left") and b_button == 0:
			step(-1)
		elif e.is_action_pressed("ui_right") and b_button == 0:
			step(1)
		elif e.is_action_pressed("ui_accept"):
			if b_button == 1:
				amount = highest() if amount >= 0 else lowest()
				b_button = 2
			elif b_button == 2:
				ask_deal()
		elif e.is_action_pressed("ui_cancel"):
			b_open = false
			b_button = -1
		return
	if e.is_action_pressed("ui_up"):
		if b_open:
			b_open = false
		elif row == 0:
			on_tabs = screen == Screen.TRADE
		else:
			row -= 1
		amount = 0
	elif e.is_action_pressed("ui_down"):
		if b_open:
			b_button = 0
		else:
			row = mini(row + 1, 5)
			amount = 0
	elif e.is_action_pressed("ui_accept"):
		b_open = not b_open
		b_button = 0 if b_open else -1
		amount = 0
	elif e.is_action_pressed("ui_cancel"):
		if b_open:
			b_open = false
		else:
			leave_market()


# C: row -1 is the SELL AT selector (← → cycles the Place); rows below as in A.
func c_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_up"):
		if row == -1:
			on_tabs = screen == Screen.TRADE
		else:
			row -= 1
			amount = 0
	elif e.is_action_pressed("ui_down"):
		row = mini(row + 1, 5)
		amount = 0
	elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
		var d := -1 if e.is_action_pressed("ui_left") else 1
		if row == -1:
			var t := c_targets()
			c_target = t[posmod(t.find(c_target) + d, t.size())]
		else:
			step(d)
	elif e.is_action_pressed("ui_accept") and row >= 0:
		ask_deal()
	elif e.is_action_pressed("ui_cancel"):
		leave_market()


func dump() -> void:
	print("[%s %s] %s  screen=%s row=%d amount=%d balance=%s room=%d goods=%s handling=%.1f" % [
		VARIANTS[variant], VARIANT_NAMES[variant], PLACES[place], Screen.keys()[screen], row, amount,
		eur(balance), room(), goods, handling])


# Formatting

static func group(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func eur(n: int) -> String:
	return ("-€%s" if n < 0 else "€%s") % group(absi(n))


# Drawing

func ink() -> Color:
	return GREEN if place == 0 else ORANGE


func dim() -> Color:
	return Color(ink(), 0.35)


func val() -> Color:
	return WHITE if place == 0 else WARM_WHITE


func t(text: String, x: float, y: float, size := TEXT, color := Color(0, 0, 0, 0), width := -1.0,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(FONT, Vector2(x, y), text, align, width, size, ink() if color.a == 0.0 else color)


func fit(text: String, size: int, width: float) -> String:
	if tw(text, size) <= width:
		return text
	while text.length() > 1 and tw(text + "..", size) > width:
		text = text.left(text.length() - 1)
	return text + ".."


func tw(text: String, size := TEXT) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func box(r: Rect2, filled: bool, color := Color(0, 0, 0, 0)) -> void:
	var c := ink() if color.a == 0.0 else color
	if filled:
		draw_rect(r, c)
	else:
		draw_rect(r, c, false, LINE)


func tag(text: String, x: float, y_top: float, color: Color, size := SMALL, text_color := BLACK) -> float:
	var w := tw(text, size) + 8.0
	draw_rect(Rect2(x, y_top, w, size + 6.0), color)
	t(text, x + 4.0, y_top + size + 2.0, size, text_color)
	return w


func header_text() -> String:
	if place == 0:
		var s: String = ["OFFICE", "TRADE", "", "", "BANK ACCOUNT"][screen]
		return "ORBITAL FREIGHT CO. // " + s
	var pad: String = PLACES[place] + " PAD // WORKSHOP"
	return pad + (" // MARKET" if screen == Screen.MARKET else "")


func hint_text() -> String:
	match screen:
		Screen.MAIN:
			return "LEFT RIGHT MOVE   RETURN OPEN   ESC LEAVE"
		Screen.SHIP:
			return "UP DOWN MOVE   RETURN SELECT   ESC LEAVE"
		Screen.BANK:
			return "UP DOWN MOVE   RETURN OPEN   ESC BACK"
	if on_tabs or tab == 1:
		return "LEFT RIGHT TABS   DOWN MARKET   ESC BACK"
	match variant:
		0:
			return "UP DOWN COMMODITY   LEFT RIGHT CRATES   RETURN DEAL   ESC BACK"
		1:
			return "UP DOWN MOVE   LEFT RIGHT CRATES   RETURN OPEN / SELECT   ESC BACK"
	return "UP DOWN MOVE   LEFT RIGHT CRATES / PLACE   RETURN DEAL   ESC BACK"


func _draw() -> void:
	var view := Rect2(Vector2.ZERO, size)
	draw_rect(view, BLACK)
	var frame := view.grow(-MARGIN)
	draw_rect(frame, ink(), false, BORDER)
	var inner := frame.grow(-PADDING)
	t(header_text(), inner.position.x, inner.position.y + HEADER, HEADER)
	t(eur(balance), inner.position.x, inner.position.y + HEADER, HEADER, RED if balance < 0 else val(), inner.size.x,
		HORIZONTAL_ALIGNMENT_RIGHT)
	var rule_y := inner.position.y + HEADER + GAP
	draw_line(Vector2(frame.position.x, rule_y), Vector2(frame.end.x, rule_y), ink(), LINE)
	var hint_rule := inner.end.y - TEXT - GAP
	draw_line(Vector2(frame.position.x, hint_rule), Vector2(frame.end.x, hint_rule), ink(), LINE)
	t(hint_text(), inner.position.x, inner.end.y, TEXT, Color(0, 0, 0, 0), inner.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var body := Rect2(inner.position.x, rule_y + GAP, inner.size.x, hint_rule - rule_y - 2.0 * GAP)
	match screen:
		Screen.MAIN:
			draw_main(body)
		Screen.SHIP:
			draw_ship(body)
		Screen.BANK:
			draw_bank(body)
		Screen.TRADE, Screen.MARKET:
			var area := body
			if screen == Screen.TRADE:
				area = draw_tabs(body)
			if tab == 1 and screen == Screen.TRADE:
				draw_offers(area)
			else:
				[draw_a, draw_b, draw_c][variant].call(area)
	if notice_left > 0.0:
		t(notice, body.position.x, body.end.y, TEXT, RED if notice_red else val())
	if not popup.is_empty():
		draw_popup(view)
	draw_switcher(view)
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0, 0, 0, 0.35), 1.0)
		y += 4.0


# The prototype's own bar, not part of any design.
func draw_switcher(view: Rect2) -> void:
	var text := "PROTOTYPE  TAB: %s (%s)   F1 PLACE  F2 CONTRACTS  F3 NEWS  F4 HARD LANDING  F5 MONEY" % [
		VARIANTS[variant], VARIANT_NAMES[variant]]
	var w := tw(text, SMALL) + 16.0
	var r := Rect2(view.get_center().x - w / 2.0, view.end.y - 20.0, w, 18.0)
	draw_rect(r, Color(1, 0, 1))
	t(text, r.position.x + 8.0, r.end.y - 3.0, SMALL, BLACK)


func draw_main(area: Rect2) -> void:
	var labels := ["SHIPYARD", "HANGAR", "TRADE", "BANK ACCOUNT"]
	var tile_w := minf(220.0, (area.size.x - 3 * 32.0) / 4.0)
	var x := area.get_center().x - (4 * tile_w + 3 * 32.0) / 2.0
	for i in 4:
		var r := Rect2(x, area.get_center().y - 90.0, tile_w, 180.0)
		var sel := i == tile
		if sel:
			draw_rect(r, ink())
		else:
			draw_rect(r, ink(), false, BORDER)
		var lines: PackedStringArray = labels[i].split(" ") if tw(labels[i], STAT) > tile_w - 32 else PackedStringArray([labels[i]])
		var y := r.get_center().y + STAT / 2.0 - (lines.size() - 1) * (STAT + GAP) / 2.0
		for line in lines:
			t(line, r.position.x, y, STAT, BLACK if sel else ink(), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			y += STAT + GAP
		if i == 2 and news_unseen:
			news_marker(Vector2(r.end.x - 12.0, r.position.y + 12.0), sel)
		x += tile_w + 32.0


# The unseen-News marker: a NEWS tag at a tile's or button's top right corner.
func news_marker(top_right: Vector2, on_ink: bool) -> void:
	var w := tw("NEWS", SMALL) + 8.0
	tag("NEWS", top_right.x - w, top_right.y, BLACK if on_ink else val(), SMALL, ink() if on_ink else BLACK)


# The Workshop's home: the Landed ship's page, now with MARKET beside FUEL and REPAIR.
func draw_ship(area: Rect2) -> void:
	t("SPARROW 1", area.position.x, area.position.y + HEADER, HEADER)
	var lines := [["CONDITION", "84%"], ["FUEL", "1 900 L"], ["LOAD", load_text()], ["GOODS", "%d CRATES" % goods_crates()]]
	var y := area.position.y + HEADER + GAP + TEXT
	for l: Array in lines:
		y += TEXT + GAP
		t(l[0], area.position.x, y)
		t(l[1], area.position.x + 160.0, y, TEXT, val())
	var bx := area.position.x + area.size.x * 0.55
	var labels := ["FUEL", "REPAIR  €1 900", "MARKET"]
	for i in 3:
		var r := Rect2(bx, area.position.y + i * 52.0, area.end.x - bx, 36.0)
		box(r, i == ship_row)
		t(labels[i], r.position.x, r.get_center().y + TEXT / 2.0, TEXT, BLACK if i == ship_row else ink(), r.size.x,
			HORIZONTAL_ALIGNMENT_CENTER)
		if i == 2 and news_unseen:
			news_marker(Vector2(r.end.x - 6.0, r.position.y + 6.0), i == ship_row)


func load_text() -> String:
	return "2 PASSENGERS  1 800 KG CARGO" if contracts else "EMPTY"


# TRADE's tabs: MARKET and OFFERS. The open one is outlined, and inverted while the cursor is on it.
func draw_tabs(area: Rect2) -> Rect2:
	var x := area.position.x
	for i in 2:
		var label: String = ["MARKET", "OFFERS"][i]
		var r := Rect2(x, area.position.y, tw(label) + 40.0, 30.0)
		if i == tab:
			box(r, on_tabs)
			t(label, r.position.x, r.get_center().y + TEXT / 2.0, TEXT, BLACK if on_tabs else ink(), r.size.x,
				HORIZONTAL_ALIGNMENT_CENTER)
		else:
			t(label, r.position.x, r.get_center().y + TEXT / 2.0, TEXT, dim(), r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		x += r.size.x + 8.0
	var y := area.position.y + 30.0
	draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), dim(), 1.0)
	return Rect2(area.position.x, y + 12.0, area.size.x, area.size.y - 42.0)


func draw_offers(area: Rect2) -> void:
	t("THE TRANSPORT OFFERS SCREEN, UNCHANGED: OFFERS ON THE LEFT, CONTRACTS ON THE RIGHT.", area.position.x,
		area.position.y + TEXT, TEXT, dim())
	var offers := ["2 PASSENGERS TO THE MINE   DELIVER WITHIN 4 H   €7 500",
		"1 800 KG TO METROPOLIS   DELIVER WITHIN 6 H   €5 400", "4 PASSENGERS TO THE VALLEY   €15 000"]
	for i in offers.size():
		var y := area.position.y + 40.0 + i * ROW_H
		draw_rect(Rect2(area.position.x, y, area.size.x * 0.6, ROW_H), Color(ink(), 0.08 if i % 2 == 0 else 0.04))
		t(offers[i], area.position.x + 6.0, y + ROW_H - 7.0)


func draw_bank(area: Rect2) -> void:
	var y := area.position.y
	for i in transactions.size():
		var tr: Dictionary = transactions[i]
		var sel := i == bank_row
		var r := Rect2(area.position.x, y, area.size.x, ROW_H)
		draw_rect(r, ink() if sel else Color(ink(), 0.08 if i % 2 == 0 else 0.04))
		t(tr.label, r.position.x + 6.0, y + ROW_H - 7.0, TEXT, BLACK if sel else ink())
		t(eur(tr.payout), r.position.x, y + ROW_H - 7.0, TEXT,
			BLACK if sel else (RED if tr.payout < 0 else val()), r.size.x - 6.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += ROW_H
		if sel:
			draw_rect(Rect2(area.position.x, y, area.size.x, 8.0 + tr.details.size() * (TEXT + 8.0)), Color(ink(), 0.14))
			for d: Array in tr.details:
				y += TEXT + 8.0
				t(d[0], area.position.x + 24.0, y)
				t(d[1], area.position.x + 220.0, y, TEXT, val())
			y += 12.0
		if y > area.end.y - ROW_H:
			break


func frag_tag(c: int, x: float, y_top: float) -> float:
	var f: String = COMMODITIES[c].frag
	if f == "":
		return 0.0
	return tag(f, x, y_top, RED if f == "FRAGILE" else val())


# A: one grid.
func draw_a(area: Rect2) -> void:
	var x0 := area.position.x
	var cols := {"name": x0, "ask": x0 + 250.0, "pay": x0 + 350.0, "far": x0 + 470.0, "aboard": area.end.x - 150.0}
	var far_w: float = (cols.aboard - cols.far - 10.0) / 3.0
	var others: Array = range(PLACES.size()).filter(func(p: int) -> bool: return p != place)
	var y := area.position.y
	# Header: HERE spans ASKS and PAYS; each other Place its name and age.
	t(PLACES[place] + "  NOW", cols.ask, y + TEXT, TEXT, val())
	for i in others.size():
		t(PLACES[others[i]], cols.far + i * far_w, y + TEXT, TEXT, val())
	t("ABOARD", cols.aboard, y + TEXT)
	y += TEXT + 6.0
	t("COMMODITY", cols.name, y + SMALL, SMALL, dim())
	t("ASKS", cols.ask, y + SMALL, SMALL, dim())
	t("PAYS", cols.pay, y + SMALL, SMALL, dim())
	for i in others.size():
		t("PAYS  " + age_text(others[i]), cols.far + i * far_w, y + SMALL, SMALL, dim())
	t("ROOM %d" % room(), cols.aboard, y + SMALL, SMALL, dim())
	y += SMALL + 8.0
	var rh := 40.0
	for c in COMMODITIES.size():
		var sel := c == row and not on_tabs
		var r := Rect2(x0, y, area.size.x, rh)
		draw_rect(r, ink() if sel else Color(ink(), 0.08 if c % 2 == 0 else 0.04))
		var fg := BLACK if sel else ink()
		var fv := BLACK if sel else val()
		var co: Dictionary = COMMODITIES[c]
		t(co.name, cols.name + 6.0, y + 20.0, TEXT, fg)
		if co.frag != "":
			t(co.frag, cols.name + 6.0, y + 34.0, SMALL, BLACK if sel else (RED if co.frag == "FRAGILE" else dim()))
		t(eur(asks(place, c)), cols.ask, y + 20.0, TEXT, fv)
		t(eur(pays(place, c)), cols.pay, y + 20.0, TEXT, fv)
		t(ROLE_TEXT[co.roles[place]], cols.ask, y + 34.0, SMALL, BLACK if sel else dim())
		for i in others.size():
			var p: int = others[i]
			var better := known_pay(p, c) > asks(place, c)
			t(eur(known_pay(p, c)), cols.far + i * far_w, y + 20.0, TEXT, BLACK if sel else (val() if better else dim()))
			t(ROLE_TEXT[co.roles[p]], cols.far + i * far_w, y + 34.0, SMALL, BLACK if sel else dim())
		var n := aboard(c)
		t(str(n) if n > 0 else "-", cols.aboard, y + 20.0, TEXT, fv if n > 0 else (BLACK if sel else dim()))
		if damaged(c):
			t(groups_text(c), cols.aboard, y + 34.0, SMALL, BLACK if sel else RED)
		y += rh
	# Deal bar.
	y += 10.0
	var amt := Rect2(x0, y, 220.0, 34.0)
	box(amt, not on_tabs)
	t(amount_text(), amt.position.x, amt.get_center().y + TEXT / 2.0, TEXT, BLACK if not on_tabs else ink(), amt.size.x,
		HORIZONTAL_ALIGNMENT_CENTER)
	var info := ""
	if amount != 0:
		info = "%s  %s %s" % [deal_label(), "TOTAL" if amount > 0 else "YOU GET", eur(deal_total(row_commodity(), amount))]
	t(info, amt.end.x + 16.0, amt.get_center().y + TEXT / 2.0, TEXT, val())
	var why := reason() if amount != 0 or handling > 0.0 else ""
	if why == "" and fuel_sold(amount) > 0:
		why = "SELLS %s L FUEL" % group(fuel_sold(amount))
	t(why, amt.end.x + 16.0, amt.get_center().y + TEXT / 2.0, TEXT, RED, area.end.x - amt.end.x - 16.0,
		HORIZONTAL_ALIGNMENT_RIGHT)
	# NEWS strip: the latest three.
	y += 34.0 + 12.0
	draw_line(Vector2(x0, y), Vector2(area.end.x, y), dim(), 1.0)
	y += 4.0
	for i in mini(3, news.size()):
		y += SMALL + 6.0
		var n: Dictionary = news[i]
		if i == 0:
			t("NEWS", x0, y, SMALL)
		var line: String = n.head + ("  " + n.dir if n.dir != "" else "")
		t(line, x0 + 70.0, y, SMALL, val() if n.get("new", false) else ink(), area.size.x - 170.0)
		t(news_age(n), x0, y, SMALL, dim(), area.size.x, HORIZONTAL_ALIGNMENT_RIGHT)


func news_age(n: Dictionary) -> String:
	var h: int = n.age
	if h == 0:
		return "NOW"
	return "%d D AGO" % (h / 24) if h >= 24 else "%d H AGO" % h


# B: list on the left, hold and news on the right.
func draw_b(area: Rect2) -> void:
	var lw := area.size.x * 0.6
	var x0 := area.position.x
	var y := area.position.y
	t("COMMODITY", x0 + 6.0, y + SMALL, SMALL, dim())
	t("ASKS", x0 + 300.0, y + SMALL, SMALL, dim())
	t("PAYS", x0 + 410.0, y + SMALL, SMALL, dim())
	t("ABOARD", x0 + 6.0, y + SMALL, SMALL, dim(), lw - 12.0, HORIZONTAL_ALIGNMENT_RIGHT)
	y += SMALL + 6.0
	for c in COMMODITIES.size():
		var co: Dictionary = COMMODITIES[c]
		var sel := c == row and not on_tabs and b_button < 0
		var r := Rect2(x0, y, lw, ROW_H)
		draw_rect(r, ink() if sel else Color(ink(), 0.08 if c % 2 == 0 else 0.04))
		var fg := BLACK if sel else ink()
		t(co.name, x0 + 6.0, y + ROW_H - 7.0, TEXT, fg)
		if co.frag != "":
			tag(co.frag, x0 + 6.0 + tw(co.name) + 10.0, y + 6.0, BLACK if sel else (RED if co.frag == "FRAGILE" else val()))
		t(eur(asks(place, c)), x0 + 300.0, y + ROW_H - 7.0, TEXT, BLACK if sel else val())
		t(eur(pays(place, c)), x0 + 410.0, y + ROW_H - 7.0, TEXT, BLACK if sel else val())
		var n := aboard(c)
		t(str(n) if n > 0 else "-", x0, y + ROW_H - 7.0, TEXT, fg, lw - 6.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += ROW_H
		if c == row and b_open:
			y = draw_b_details(c, Rect2(x0, y, lw, 0.0))
	# Right column.
	var rx := x0 + lw + 28.0
	var rw := area.end.x - rx
	y = area.position.y + SMALL
	t("HOLD  SPARROW 1", rx, y, TEXT)
	y += TEXT + 10.0
	t("LOAD", rx, y, SMALL, dim())
	t(load_text(), rx + 70.0, y, SMALL, val())
	y += SMALL + 8.0
	t("GOODS", rx, y, SMALL, dim())
	t("%d CRATES" % goods_crates(), rx + 70.0, y, SMALL, val())
	y += SMALL + 8.0
	t("ROOM", rx, y, SMALL, dim())
	t("%d CRATES  (FUEL CAP AFTER %d)" % [room(), maxi(FUEL_FREE - goods_crates() - cargo_crates(), 0)], rx + 70.0, y,
		SMALL, val())
	# Hold bar: Cargo, Goods, room; the fuel cap line.
	y += 12.0
	var bar := Rect2(rx, y, rw, 14.0)
	var per := bar.size.x / HOLD_CRATES
	draw_rect(Rect2(bar.position, Vector2(cargo_crates() * per, bar.size.y)), dim())
	draw_rect(Rect2(bar.position + Vector2(cargo_crates() * per, 0), Vector2(goods_crates() * per, bar.size.y)), ink())
	draw_rect(bar, ink(), false, LINE)
	draw_line(Vector2(bar.position.x + FUEL_FREE * per, bar.position.y - 4.0), Vector2(bar.position.x + FUEL_FREE * per,
		bar.end.y + 4.0), val(), LINE)
	y += 30.0
	draw_line(Vector2(rx, y), Vector2(area.end.x, y), dim(), 1.0)
	y += SMALL + 10.0
	t("NEWS", rx, y, TEXT)
	for n: Dictionary in news:
		if y > area.end.y - 30.0:
			break
		y += SMALL + 10.0
		var fresh: bool = n.get("new", false)
		var w := 0.0
		if fresh:
			w = tag("NEW", rx, y - SMALL - 2.0, val()) + 6.0
		t(fit(n.head, SMALL, rw - 80.0 - w), rx + w, y, SMALL, val() if fresh else ink())
		t(news_age(n), rx, y, SMALL, dim(), rw, HORIZONTAL_ALIGNMENT_RIGHT)
		if n.dir != "":
			y += SMALL + 4.0
			t(fit(n.dir, SMALL, rw), rx, y, SMALL, dim())


# An open Commodity: every Place's role and last-seen prices, its Crates aboard, then the buttons.
func draw_b_details(c: int, r: Rect2) -> float:
	var co: Dictionary = COMMODITIES[c]
	var y := r.position.y
	var h := 8.0 + 4 * (SMALL + 8.0) + 14.0 + (SMALL + 8.0 if aboard(c) > 0 else 0.0) + 40.0 + SMALL + 8.0
	draw_rect(Rect2(r.position.x, y, r.size.x, h), Color(ink(), 0.14))
	y += 4.0
	for p in PLACES.size():
		y += SMALL + 8.0
		t(PLACES[p], r.position.x + 16.0, y, SMALL, val() if p == place else ink())
		t(ROLE_TEXT[co.roles[p]], r.position.x + 150.0, y, SMALL, dim())
		t("ASKS " + eur(known_ask(p, c)), r.position.x + 250.0, y, SMALL, val())
		t("PAYS " + eur(known_pay(p, c)), r.position.x + 380.0, y, SMALL, val())
		t(age_text(p), r.position.x, y, SMALL, dim(), r.size.x - 12.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if aboard(c) > 0:
		y += SMALL + 8.0
		t("ABOARD  " + groups_text(c), r.position.x + 16.0, y, SMALL, RED if damaged(c) else val())
	y += 14.0
	var labels := [amount_text(), "MAX", deal_label() + ("  " + eur(deal_total(c, amount)) if amount != 0 else "")]
	var widths := [170.0, 70.0, r.size.x - 32.0 - 170.0 - 70.0 - 16.0]
	var bx := r.position.x + 16.0
	for i in 3:
		var b := Rect2(bx, y, widths[i], 32.0)
		bx += widths[i] + 8.0
		var blocked := i == 2 and reason() != ""
		var col := dim() if blocked else ink()
		var sel := i == b_button
		if sel:
			draw_rect(b, col)
		else:
			draw_rect(b, col, false, LINE)
		t(labels[i], b.position.x, b.get_center().y + TEXT / 2.0, TEXT, BLACK if sel else col, b.size.x,
			HORIZONTAL_ALIGNMENT_CENTER)
		if i == 2:
			var why := reason()
			if why == "" and fuel_sold(amount) > 0:
				why = "SELLS %s L FUEL" % group(fuel_sold(amount))
			t(why, r.position.x + 16.0, b.end.y + SMALL + 6.0, SMALL, RED)
	return r.position.y + h + 4.0


# C: routes. SELL AT picks the other Place; rows sorted by margin per Crate.
func draw_c(area: Rect2) -> void:
	var lw := area.size.x * 0.7
	var x0 := area.position.x
	var y := area.position.y
	var sel_target := row == -1 and not on_tabs
	t("SELL AT", x0, y + 22.0, TEXT)
	var r := Rect2(x0 + 110.0, y, 240.0, 32.0)
	box(r, sel_target)
	t("< %s >" % PLACES[c_target], r.position.x, r.get_center().y + TEXT / 2.0, TEXT, BLACK if sel_target else ink(),
		r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	t("SEEN " + age_text(c_target), r.end.x + 16.0, y + 22.0, TEXT, dim())
	y += 44.0
	var cols := [x0 + 6.0, x0 + 230.0, x0 + 360.0, x0 + 500.0, x0 + 640.0]
	var heads := ["COMMODITY", "BUY HERE", "SELL THERE", "MARGIN", "ABOARD"]
	for i in heads.size():
		t(heads[i], cols[i], y + SMALL, SMALL, dim())
	y += SMALL + 6.0
	var order := c_order()
	for i in order.size():
		var c: int = order[i]
		var co: Dictionary = COMMODITIES[c]
		var sel := i == row and not on_tabs
		var rr := Rect2(x0, y, lw, 34.0)
		draw_rect(rr, ink() if sel else Color(ink(), 0.08 if i % 2 == 0 else 0.04))
		var fg := BLACK if sel else ink()
		t(co.name, cols[0], y + 22.0, TEXT, fg)
		if co.frag != "":
			t(co.frag[0], cols[0] + tw(co.name) + 8.0, y + 22.0, SMALL, BLACK if sel else RED)
		t(eur(asks(place, c)), cols[1], y + 22.0, TEXT, BLACK if sel else val())
		t(eur(known_pay(c_target, c)), cols[2], y + 22.0, TEXT, BLACK if sel else val())
		var m := margin(c)
		t(("+" if m > 0 else "") + eur(m), cols[3], y + 22.0, TEXT, BLACK if sel else (val() if m > 0 else RED))
		var n := aboard(c)
		t("-" if n == 0 else str(n), cols[4], y + 22.0, TEXT, fg)
		y += 34.0
	y += 10.0
	var amt := Rect2(x0, y, 220.0, 34.0)
	var on_rows := row >= 0 and not on_tabs
	box(amt, on_rows)
	t(amount_text(), amt.position.x, amt.get_center().y + TEXT / 2.0, TEXT, BLACK if on_rows else ink(), amt.size.x,
		HORIZONTAL_ALIGNMENT_CENTER)
	if row >= 0 and amount != 0:
		t("%s %s" % ["TOTAL" if amount > 0 else "YOU GET", eur(deal_total(row_commodity(), amount))], amt.end.x + 16.0,
			amt.get_center().y + TEXT / 2.0, TEXT, val())
	var why := reason() if amount != 0 or handling > 0.0 else ""
	if why == "" and fuel_sold(amount) > 0:
		why = "SELLS %s L FUEL" % group(fuel_sold(amount))
	t(why, amt.position.x, amt.end.y + SMALL + 8.0, SMALL, RED)
	t("ROOM %d CRATES" % room(), amt.position.x, amt.get_center().y + TEXT / 2.0, TEXT, dim(), lw,
		HORIZONTAL_ALIGNMENT_RIGHT)
	if row >= 0 and damaged(row_commodity()):
		t("ABOARD " + groups_text(row_commodity()), amt.end.x + 16.0, amt.end.y + SMALL + 8.0, SMALL, RED)
	# NEWS column.
	var nx := x0 + lw + 24.0
	var nw := area.end.x - nx
	draw_line(Vector2(nx - 12.0, area.position.y), Vector2(nx - 12.0, area.end.y - 24.0), dim(), 1.0)
	y = area.position.y + TEXT
	t("NEWS", nx, y, TEXT)
	for n: Dictionary in news:
		if y > area.end.y - 50.0:
			break
		y += SMALL + 16.0
		t(fit(n.head, SMALL, nw - 70.0), nx, y, SMALL, val() if n.get("new", false) else ink())
		t(news_age(n), nx, y, SMALL, dim(), nw, HORIZONTAL_ALIGNMENT_RIGHT)
		if n.dir != "":
			y += SMALL + 4.0
			t(fit(n.dir, SMALL - 2, nw), nx, y, SMALL - 2, dim())


func draw_popup(view: Rect2) -> void:
	var text: String = popup.text % popup.price
	var w := maxf(440.0, maxf(tw(text, STAT), tw(popup.warning)) + 64.0)
	var r := Rect2(view.get_center() - Vector2(w, 200.0) / 2.0, Vector2(w, 200.0))
	draw_rect(r, BLACK)
	draw_rect(r, ink(), false, BORDER)
	var parts: PackedStringArray = popup.text.split("%s")
	var x := r.get_center().x - tw(text, STAT) / 2.0
	var y := r.position.y + PADDING + STAT
	t(parts[0], x, y, STAT)
	x += tw(parts[0], STAT)
	t(popup.price, x, y, STAT, val())
	x += tw(popup.price, STAT)
	t(parts[1], x, y, STAT)
	if popup.warning != "":
		t(popup.warning, r.position.x, y + GAP + TEXT, TEXT, RED, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var bx := r.get_center().x - 144.0
	for i in 2:
		var b := Rect2(bx + i * 168.0, r.end.y - PADDING - 44.0, 120.0, 44.0)
		var sel := (i == 0) == popup_yes
		box(b, sel)
		t(["YES", "NO"][i], b.position.x, b.get_center().y + TEXT / 2.0, TEXT, BLACK if sel else ink(), b.size.x,
			HORIZONTAL_ALIGNMENT_CENTER)
