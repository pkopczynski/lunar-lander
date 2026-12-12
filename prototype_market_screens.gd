extends Control
# PROTOTYPE: throwaway, never merge. Wayfinder ticket "The Market and Offers screens on the
# Terminal" (#154, map #148). Run: Godot --path . prototype_market_screens.tscn
#
# Round 2: three variants of the TRADE DESK (round 1's B), switchable with TAB. All share the
# user's rules: RETURN opens a Commodity and any number stay open (ESC closes the one under the
# cursor); UP/DOWN walk the rows, open or not; on an open row LEFT/RIGHT set its Crates and RETURN
# deals (no MAX or DEAL buttons); in an open row this Place is on top, the others show only what
# they PAY, bright when above what this Place asks; FRAGILE/DELICATE tags stay readable when
# selected; the hold bar on the right previews the chosen deal live; no HOLD title; fewer News.
# The variants differ in damaged Crates, Crates steps and News:
#   B1  COUNTS        "8 INTACT  4 DAMAGED, SELL AT 62%"; 1 Crate per press, holding speeds up;
#                     three News headlines, the newest with its direction.
#   B2  PIPS          one pip per Crate, a damaged one red and filled to its condition; steps
#                     1 2 3 4 5 10 15 20 30 ... plus the limits; two News items with direction.
#   B4  COMBINED      round 3, the user's pick: B3's News, B2's pips with B1's words, B1's steps,
#                     and two cursor stops per open row: its name (RETURN opens or closes it) and
#                     its Crates control (LEFT/RIGHT Crates, RETURN deals).
#   B3  VALUE         "WORTH €24 100 HERE  DAMAGE -€3 800"; 1 Crate, SHIFT for 10; the newest
#                     News large, two older ones dim.
# F1 moves to the next Place (station, then each pad's Workshop; the old Place's prices freeze),
# F2 toggles Contracts aboard (less room), F3 fires a News item (unseen marker), F4 a Hard landing
# (Delicate and Fragile Crates lose condition), F5 cycles the balance.
# All state is in memory; every price follows #151/#155's placeholders.

enum Screen { MAIN, TRADE, SHIP, MARKET, BANK }

const FONT := preload("res://fonts/Silkscreen-Regular.ttf")
const VARIANTS := ["B1", "B2", "B3", "B4"]
const VARIANT_NAMES := ["COUNTS, HOLD TO SPEED UP", "CRATE PIPS, ROUND STEPS", "VALUE, SHIFT FOR 10",
	"COMBINED"]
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

var variant := 3
# B4: whether the cursor is on the open row's Crates control rather than its name.
var on_control := false
var place := 0
var screen := Screen.MAIN
var tile := 2
var ship_row := 2
var tab := 0
var on_tabs := false
var row := 0
var amount := 0
# The open Commodities (any number), each row's own Crates amount, the list's scroll.
var opened := {}
var amounts := {}
var list_scroll := 0.0
# B1: how long LEFT or RIGHT has been held, and the time to the next repeat.
var held_time := 0.0
var repeat_left := 0.0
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
	var redraw := screen in [Screen.TRADE, Screen.MARKET]
	# B1: holding LEFT or RIGHT repeats, faster the longer it's held.
	var d := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	var on_crates := opened.has(row) and (variant == 0 or variant == 3 and on_control)
	if d != 0 and on_crates and popup.is_empty():
		held_time += delta
		if held_time > 0.35:
			repeat_left -= delta
			if repeat_left <= 0.0:
				step(d)
				repeat_left = lerpf(0.12, 0.02, clampf((held_time - 0.35) / 2.0, 0.0, 1.0))
	else:
		held_time = 0.0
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


const LADDER := [0, 1, 2, 3, 4, 5, 10, 15, 20, 30, 40, 50, 60, 70, 80, 90, 100]


# B1 and B3: 1 Crate (B3: 10 with SHIFT). B2: the next round amount on LADDER, stopping at the
# limits (all aboard, all the room) too.
func step(direction: int, shift := false) -> void:
	if variant == 1:
		var stops := [lowest(), highest()]
		for v: int in LADDER:
			stops.append(v)
			stops.append(-v)
		stops = stops.filter(func(v: int) -> bool: return v >= lowest() and v <= highest())
		stops.sort()
		var next := amount
		for v: int in stops:
			if direction > 0 and v > amount:
				next = v
				break
		if direction < 0:
			for i in range(stops.size() - 1, -1, -1):
				if stops[i] < amount:
					next = stops[i]
					break
		amount = next
		return
	amount = clampi(amount + direction * (10 if shift and variant == 2 else 1), lowest(), highest())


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
	amounts.erase(c)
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
	opened = {}
	amounts = {}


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


# The Commodity under the cursor.
func row_commodity() -> int:
	return clampi(row, 0, 5)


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
			opened = {}
			amounts = {}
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
	if variant == 3:
		b4_input(e)
		return
	if e.is_action_pressed("ui_up"):
		if row == 0:
			on_tabs = screen == Screen.TRADE
		else:
			select_row(row - 1)
	elif e.is_action_pressed("ui_down"):
		select_row(mini(row + 1, 5))
	elif (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right")) and opened.has(row):
		var d := -1 if e.is_action_pressed("ui_left") else 1
		var shift: bool = e is InputEventKey and e.shift_pressed
		step(d, shift)
		held_time = 0.0
		repeat_left = 0.0
	elif e.is_action_pressed("ui_accept"):
		if opened.has(row):
			ask_deal()
		else:
			opened[row] = true
	elif e.is_action_pressed("ui_cancel"):
		if opened.has(row):
			amounts.erase(row)
			amount = 0
			opened.erase(row)
		else:
			leave_market()


# B4: an open row has two stops, its name and its Crates control.
func b4_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_up"):
		if on_control:
			on_control = false
		elif row == 0:
			on_tabs = screen == Screen.TRADE
		else:
			select_row(row - 1)
			on_control = opened.has(row)
	elif e.is_action_pressed("ui_down"):
		if not on_control and opened.has(row):
			on_control = true
		elif row < 5:
			select_row(row + 1)
			on_control = false
	elif (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right")) and on_control:
		step(-1 if e.is_action_pressed("ui_left") else 1)
		held_time = 0.0
		repeat_left = 0.0
	elif e.is_action_pressed("ui_accept"):
		if on_control:
			ask_deal()
		elif opened.has(row):
			opened.erase(row)
			amounts.erase(row)
			amount = 0
		else:
			opened[row] = true
	elif e.is_action_pressed("ui_cancel"):
		leave_market()


# The cursor moves to another row, which keeps its own amount.
func select_row(next: int) -> void:
	amounts[row] = amount
	row = next
	amount = amounts.get(row, 0)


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
	if variant == 3:
		if on_control:
			return "UP DOWN MOVE   LEFT RIGHT CRATES   RETURN DEAL   ESC BACK"
		return "UP DOWN MOVE   RETURN %s   ESC BACK" % ("CLOSE" if opened.has(row) else "OPEN")
	if opened.has(row):
		return "UP DOWN MOVE   LEFT RIGHT CRATES   RETURN DEAL   ESC CLOSE"
	return "UP DOWN MOVE   RETURN OPEN   ESC BACK"


func _draw() -> void:
	var view := Rect2(Vector2.ZERO, size)
	draw_rect(view, BLACK)
	var frame := view.grow(-MARGIN)
	var inner := frame.grow(-PADDING)
	var rule_y := inner.position.y + HEADER + GAP
	var hint_rule := inner.end.y - TEXT - GAP
	var body := Rect2(inner.position.x, rule_y + GAP, inner.size.x, hint_rule - rule_y - 2.0 * GAP)
	var market := screen in [Screen.TRADE, Screen.MARKET] and not (screen == Screen.TRADE and tab == 1)
	# The Market list scrolls: draw it first, black out everything outside its window, then the rest.
	if market:
		var area := body
		if screen == Screen.TRADE:
			area = Rect2(body.position.x, body.position.y + 42.0, body.size.x, body.size.y - 42.0)
		draw_b(area)
		draw_rect(Rect2(0, 0, size.x, area.position.y), BLACK)
		draw_rect(Rect2(0, area.end.y, size.x, size.y - area.end.y), BLACK)
	draw_rect(frame, ink(), false, BORDER)
	t(header_text(), inner.position.x, inner.position.y + HEADER, HEADER)
	t(eur(balance), inner.position.x, inner.position.y + HEADER, HEADER, RED if balance < 0 else val(), inner.size.x,
		HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(frame.position.x, rule_y), Vector2(frame.end.x, rule_y), ink(), LINE)
	draw_line(Vector2(frame.position.x, hint_rule), Vector2(frame.end.x, hint_rule), ink(), LINE)
	t(hint_text(), inner.position.x, inner.end.y, TEXT, Color(0, 0, 0, 0), inner.size.x, HORIZONTAL_ALIGNMENT_CENTER)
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
			if not market:
				draw_offers(area)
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


func news_age(n: Dictionary) -> String:
	var h: int = n.age
	if h == 0:
		return "NOW"
	return "%d D AGO" % (h / 24) if h >= 24 else "%d H AGO" % h


# A Fragility tag. On the selected (inverted) row it turns black with coloured text.
func frag_tag(c: int, x: float, y_top: float, selected: bool) -> float:
	var f: String = COMMODITIES[c].frag
	if f == "":
		return 0.0
	var color := RED if f == "FRAGILE" else val()
	if selected:
		return tag(f, x, y_top, BLACK, SMALL, color)
	return tag(f, x, y_top, color)


func pulse() -> float:
	return lerpf(0.15, 0.6, 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * TAU * 1.5))


# The list on the left: closed rows and any number of open ones, scrolled to keep the cursor's
# row in view. The ship, its live hold bar and the News on the right.
func draw_b(area: Rect2) -> void:
	var lw := area.size.x * 0.63
	var x0 := area.position.x
	var top := area.position.y
	var list_top := top + SMALL + 6.0
	var list_bottom := area.end.y - 22.0
	# Heights, then a scroll that keeps the cursor's whole block in view.
	var heights := []
	for c in COMMODITIES.size():
		heights.append(ROW_H + (details_height(c) if opened.has(c) else 0.0))
	var start := 0.0
	for c in row:
		start += heights[c]
	var end: float = start + heights[row]
	if end - list_scroll > list_bottom - list_top:
		list_scroll = end - (list_bottom - list_top)
	if start < list_scroll:
		list_scroll = start
	var y := list_top - list_scroll
	for c in COMMODITIES.size():
		var h: float = heights[c]
		if y + h > list_top and y < list_bottom:
			draw_row(c, Rect2(x0, y, lw, ROW_H))
			if opened.has(c):
				draw_details(c, Rect2(x0, y + ROW_H, lw, h - ROW_H))
		y += h
	# Clip: black over what scrolled out, then the column heads on top.
	draw_rect(Rect2(x0 - 2.0, top - 2.0, lw + 4.0, list_top - top + 2.0), BLACK)
	draw_rect(Rect2(x0 - 2.0, list_bottom, lw + 4.0, area.end.y - list_bottom + 2.0), BLACK)
	t("COMMODITY", x0 + 6.0, top + SMALL, SMALL, dim())
	t("ASKS", x0 + 300.0, top + SMALL, SMALL, dim())
	t("PAYS", x0 + 430.0, top + SMALL, SMALL, dim())
	t("ABOARD", x0 + 6.0, top + SMALL, SMALL, dim(), lw - 12.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var more := PackedStringArray()
	if list_scroll > 0.5:
		more.append("MORE ABOVE")
	if y > list_bottom + 0.5:
		more.append("MORE BELOW")
	t("   ".join(more), x0, list_bottom + SMALL + 6.0, SMALL, dim(), lw, HORIZONTAL_ALIGNMENT_CENTER)
	draw_side(Rect2(x0 + lw + 28.0, top, area.end.x - x0 - lw - 28.0, area.size.y))


func draw_row(c: int, r: Rect2) -> void:
	var co: Dictionary = COMMODITIES[c]
	var sel := c == row and not on_tabs and not (variant == 3 and on_control)
	draw_rect(r, ink() if sel else Color(ink(), 0.08 if c % 2 == 0 else 0.04))
	var fg := BLACK if sel else ink()
	t(co.name, r.position.x + 6.0, r.position.y + ROW_H - 7.0, TEXT, fg)
	frag_tag(c, r.position.x + 6.0 + tw(co.name) + 10.0, r.position.y + 6.0, sel)
	t(eur(asks(place, c)), r.position.x + 300.0, r.position.y + ROW_H - 7.0, TEXT, BLACK if sel else val())
	t(eur(pays(place, c)), r.position.x + 430.0, r.position.y + ROW_H - 7.0, TEXT, BLACK if sel else val())
	var n := aboard(c)
	var right := r.end.x - 6.0
	t(str(n) if n > 0 else "-", r.position.x, r.position.y + ROW_H - 7.0, TEXT, fg, right - r.position.x,
		HORIZONTAL_ALIGNMENT_RIGHT)
	if damaged(c):
		var mark := damage_mark(c)
		t(mark, r.position.x, r.position.y + ROW_H - 8.0, SMALL, BLACK if sel else RED,
			right - r.position.x - tw(str(n)) - 10.0, HORIZONTAL_ALIGNMENT_RIGHT)


# The closed row's hint that some Crates aboard are damaged.
func damage_mark(c: int) -> String:
	match variant:
		0, 3:
			return "%d DAMAGED" % damaged_count(c)
		1:
			return "•"
	return "-" + eur(damage_value(c))


func damaged_count(c: int) -> int:
	var n := 0
	for g: Array in goods.get(c, []):
		if g[1] < 100:
			n += g[0]
	return n


# What the damage costs if every Crate were sold here now.
func damage_value(c: int) -> int:
	var lost := 0.0
	for g: Array in goods.get(c, []):
		lost += g[0] * pays(place, c) * (100 - g[1]) / 100.0
	return int(round(lost))


func worth(c: int) -> int:
	var total := 0.0
	for g: Array in goods.get(c, []):
		total += g[0] * pays(place, c) * g[1] / 100.0
	return int(round(total))


const PLACE_LINE := 22.0
const CONTROL_H := 32.0


func details_height(c: int) -> float:
	return 6.0 + PLACES.size() * PLACE_LINE + (condition_height(c) if aboard(c) > 0 else 0.0) + 10.0 + CONTROL_H \
		+ SMALL + 14.0


func condition_height(c: int) -> float:
	return [PLACE_LINE, 24.0, PLACE_LINE, 24.0 + PLACE_LINE][variant]


# Every Place, this one on top: its role, ASKS and PAYS here, the others' last-seen PAYS (bright
# when above what this Place asks); then the Crates aboard and the Crates control.
func draw_details(c: int, r: Rect2) -> void:
	var co: Dictionary = COMMODITIES[c]
	var sel := c == row and not on_tabs and (variant != 3 or on_control)
	draw_rect(r, Color(ink(), 0.14))
	var x := r.position.x + 16.0
	var y := r.position.y + 6.0
	var order := [place]
	for p in PLACES.size():
		if p != place:
			order.append(p)
	for p: int in order:
		y += PLACE_LINE
		var here := p == place
		t(PLACES[p], x, y - 4.0, TEXT, val() if here else ink())
		t(ROLE_TEXT[co.roles[p]], x + 150.0, y - 5.0, SMALL, dim())
		if here:
			t("ASKS", x + 250.0, y - 5.0, SMALL, dim())
			t(eur(asks(p, c)), x + 250.0 + tw("ASKS ", SMALL), y - 4.0, TEXT, val())
		var pay := known_pay(p, c)
		var bright := here or pay > asks(place, c)
		t("PAYS", x + 400.0, y - 5.0, SMALL, dim())
		t(eur(pay), x + 400.0 + tw("PAYS ", SMALL), y - 4.0, TEXT, val() if bright else dim())
		t(age_text(p), r.position.x, y - 5.0, SMALL, dim(), r.size.x - 12.0, HORIZONTAL_ALIGNMENT_RIGHT)
	if aboard(c) > 0:
		y = draw_condition(c, x, y, r.end.x - 12.0 - x)
	y += 10.0
	var amt := Rect2(x, y, 220.0, CONTROL_H)
	box(amt, sel)
	var a: int = amount if sel else amounts.get(c, 0)
	t(amount_text_for(a), amt.position.x, amt.get_center().y + TEXT / 2.0, TEXT, BLACK if sel else ink(), amt.size.x,
		HORIZONTAL_ALIGNMENT_CENTER)
	if a != 0:
		t("%s %s" % ["TOTAL" if a > 0 else "YOU GET", eur(deal_total(c, a))], amt.end.x + 16.0,
			amt.get_center().y + TEXT / 2.0, TEXT, val())
	var why := ""
	if sel:
		why = reason() if a != 0 or handling > 0.0 else ""
		if why == "" and fuel_sold(a) > 0:
			why = "SELLS %s L FUEL" % group(fuel_sold(a))
	t(why, x, amt.end.y + SMALL + 6.0, SMALL, RED)
	if sel and a == 0 and handling <= 0.0:
		t(step_hint(), x, amt.end.y + SMALL + 6.0, SMALL, dim())


func amount_text_for(a: int) -> String:
	if a > 0:
		return "< BUY +%d >" % a
	if a < 0:
		return "< SELL -%d >" % -a
	return "< 0 CRATES >"


func step_hint() -> String:
	match variant:
		0, 3:
			return "LEFT RIGHT 1 CRATE, HOLD TO SPEED UP"
		1:
			return "LEFT RIGHT 1 2 3 4 5 10 15 20 30 40 50 CRATES, AND THE LIMIT"
	return "LEFT RIGHT 1 CRATE, SHIFT 10"


# The Crates aboard: B1 words, B2 pips, B3 value, B4 pips then words. Returns the new y.
func draw_condition(c: int, x: float, y: float, w: float) -> float:
	match variant:
		0:
			y += PLACE_LINE
			t("ABOARD %d" % aboard(c), x, y - 4.0, TEXT, val())
			draw_condition_words(c, x + 150.0, y)
		1:
			y = draw_pips(c, x, y, w, true)
		2:
			y += PLACE_LINE
			t("ABOARD %d" % aboard(c), x, y - 4.0, TEXT, val())
			t("WORTH %s HERE" % eur(worth(c)), x + 150.0, y - 5.0, SMALL, val())
			if damaged(c):
				t("DAMAGE -%s" % eur(damage_value(c)), x + 360.0, y - 5.0, SMALL, RED)
		3:
			y = draw_pips(c, x, y, w, false)
			y += PLACE_LINE
			draw_condition_words(c, x + 150.0, y)
	return y


# "8 INTACT   4 DAMAGED, SELL AT 38-76%" on the line at y.
func draw_condition_words(c: int, x: float, y: float) -> void:
	var bad := damaged_count(c)
	if bad == 0:
		t("%d INTACT" % aboard(c), x, y - 5.0, SMALL, dim())
		return
	var worst := 100
	var best := 0
	for g: Array in goods[c]:
		if g[1] < 100:
			worst = mini(worst, g[1])
			best = maxi(best, g[1])
	var range_text := "%d%%" % worst if worst == best else "%d-%d%%" % [worst, best]
	t("%d INTACT   %d DAMAGED, SELL AT %s" % [aboard(c) - bad, bad, range_text], x, y - 5.0, SMALL, RED)


# One pip per Crate: a full one intact, a red one filled to its condition.
func draw_pips(c: int, x: float, y: float, w: float, legend: bool) -> float:
	y += 24.0
	t("ABOARD %d" % aboard(c), x, y - 6.0, TEXT, val())
	var px := x + 150.0
	var pip := Vector2(8.0, 14.0)
	for g: Array in goods[c]:
		for i in g[0]:
			if px + pip.x > x + w:
				break
			var cell := Rect2(px, y - 6.0 - pip.y, pip.x, pip.y)
			if g[1] >= 100:
				draw_rect(cell, val())
			else:
				var fill: float = pip.y * g[1] / 100.0
				draw_rect(Rect2(cell.position.x, cell.end.y - fill, pip.x, fill), RED)
				draw_rect(cell, RED, false, 1.0)
			px += pip.x + 3.0
	if legend and damaged(c):
		t("RED: DAMAGED, FILL = VALUE LEFT", px + 8.0, y - 6.0, SMALL, dim())
	return y


# Right column: the ship, its Load and a hold bar that previews the chosen deal; then the News.
func draw_side(r: Rect2) -> void:
	var x := r.position.x
	var y := r.position.y + TEXT
	t("SPARROW 1", x, y, TEXT, val())
	var a := amount if opened.has(row) else 0
	var lines := [["LOAD", load_text()], ["GOODS", "%d CRATES" % goods_crates()],
		["ROOM", "%d CRATES" % room() + ("" if a == 0 else ", AFTER %d" % (room() - a))]]
	for l: Array in lines:
		y += SMALL + 9.0
		t(l[0], x, y, SMALL, dim())
		t(l[1], x + 70.0, y, SMALL, val())
	y += 14.0
	var bar := Rect2(x, y, r.size.x, 16.0)
	var per := bar.size.x / HOLD_CRATES
	var cargo := cargo_crates()
	var g := goods_crates()
	var seg := func(from: float, count: float, color: Color) -> void:
		if count > 0.0:
			draw_rect(Rect2(bar.position.x + from * per, bar.position.y, count * per, bar.size.y), color)
	seg.call(0.0, cargo, dim())
	if a < 0:
		seg.call(cargo, g + a, ink())
		seg.call(cargo + g + a, -a, Color(ink(), pulse()))
	else:
		seg.call(cargo, g, ink())
		var free_left := maxi(FUEL_FREE - cargo - g, 0)
		seg.call(cargo + g, mini(a, free_left), Color(val(), pulse()))
		seg.call(cargo + g + free_left, maxi(a - free_left, 0), Color(RED, pulse()))
	draw_rect(bar, ink(), false, LINE)
	var cap_x := bar.position.x + FUEL_FREE * per
	draw_line(Vector2(cap_x, bar.position.y - 4.0), Vector2(cap_x, bar.end.y + 4.0), val(), LINE)
	y = bar.end.y + SMALL + 4.0
	t("CARGO", x, y, SMALL - 2, dim())
	t("FUEL CAP", cap_x - tw("FUEL CAP", SMALL - 2) / 2.0, y, SMALL - 2, val())
	if a > 0 and fuel_sold(a) > 0:
		t("RED: SELLS FUEL", x, y, SMALL - 2, RED, r.size.x, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 16.0
	draw_line(Vector2(x, y), Vector2(r.end.x, y), dim(), 1.0)
	draw_news(Rect2(x, y + 8.0, r.size.x, r.end.y - y - 8.0))


# The News, three ways: fewer items than before.
func draw_news(r: Rect2) -> void:
	var x := r.position.x
	var y := r.position.y + TEXT
	t("NEWS", x, y, TEXT)
	match variant:
		0:
			# Three headlines, one line each; the newest also gets its direction.
			for i in mini(3, news.size()):
				var n: Dictionary = news[i]
				y += SMALL + 12.0
				t(fit(n.head, SMALL, r.size.x - 80.0), x, y, SMALL, val() if i == 0 else ink())
				t(news_age(n), x, y, SMALL, dim(), r.size.x, HORIZONTAL_ALIGNMENT_RIGHT)
				if i == 0 and n.dir != "":
					y += SMALL + 5.0
					t(fit(n.dir, SMALL, r.size.x), x, y, SMALL, dim())
		1:
			# Two items, headline and direction.
			for i in mini(2, news.size()):
				var n: Dictionary = news[i]
				y += SMALL + 14.0
				t(fit(n.head, SMALL, r.size.x - 80.0), x, y, SMALL, val())
				t(news_age(n), x, y, SMALL, dim(), r.size.x, HORIZONTAL_ALIGNMENT_RIGHT)
				y += SMALL + 5.0
				t(fit(n.dir if n.dir != "" else "RUMOUR", SMALL, r.size.x), x, y, SMALL, ink() if n.dir != "" else dim())
		_:
			# The newest large, with its direction; two older ones dim underneath.
			if news.is_empty():
				return
			var n: Dictionary = news[0]
			t(news_age(n), x, y, SMALL, dim(), r.size.x, HORIZONTAL_ALIGNMENT_RIGHT)
			y += TEXT + 12.0
			t(fit(n.head, TEXT, r.size.x), x, y, TEXT, val())
			if n.dir != "":
				y += SMALL + 8.0
				t(fit(n.dir, SMALL, r.size.x), x, y, SMALL, ink())
			y += 8.0
			for i in range(1, mini(3, news.size())):
				var o: Dictionary = news[i]
				y += SMALL + 10.0
				t(fit(o.head, SMALL, r.size.x - 80.0), x, y, SMALL, dim())
				t(news_age(o), x, y, SMALL, dim(), r.size.x, HORIZONTAL_ALIGNMENT_RIGHT)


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
