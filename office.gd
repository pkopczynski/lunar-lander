class_name Office
extends CanvasLayer
# The player's Office: a full-window Terminal with a main screen of tiles opening the Shipyard,
# the Hangar (and each owned ship's Ship page and its UPGRADES, FUEL and TRANSFER GOODS screens), TRADE and the Bank account. It pauses
# the world while showing. O while the ship is Docked and free opens it, and while it's Landed and free the pad's
# Workshop (`can_open_by_key()`, which the HUD's hint reads too), holding the ship as Yes on "ENTER THE OFFICE?" does. R after a crash or while Stranded opens it by Recovery (`recover()`), and it can't be left
# while the ship in service is a Wreck (`leave_reason()`); the main screen then tags it WRECKED. After
# an Abandoned flight the CareerSave sets `flight_abandoned`, and the main screen says
# FLIGHT_ABANDONED_TEXT (`main_notice()`) until the Office closes. Buying, selling and the Ship swap go through the Hangar's and the
# Economy's named operations; it never edits an owned ship itself. It never opens by itself but on an
# arrival with a Debt clock stage due (`Economy.due_stage()`; `arrival_stage`): docking or landing on a pad
# then opens it (the pad's Workshop) whichever way the question is answered, and it, like Recovery, shows
# the `DebtNotice` over the Terminal before anything else, marking the stage shown
# (`show_due_notice()`); the notice takes every key until UNDERSTOOD. A Test flight's arrival never
# does. Bankruptcy's UNDERSTOOD ends the Career (`end_career()`): the `BankruptScreen` covers the
# Terminal and takes every key, and its TITLE SCREEN button powers it off and opens the Title screen. The Title screen opens it (CONTINUE, NEW CAREER), and the main screen's house icon (Up from any tile,
# `house_selected`; Down goes back) powers it off and opens the Title screen. While there's unseen
# News (`Market.news_unseen`) the TRADE tile carries a white NEWS tag (`tile_tags()`,
# `draw_corner_tag()`), as a Workshop's MARKET button does (`HangarScreen.tags()`); every frame a
# Market screen shows marks the News read (`Market.read_news()`).
#
# The same Terminal is every pad's Workshop (`place` is the pad's location, null in the Office):
# landing on a pad (`landed_on_pad`) asks "ENTER THE WORKSHOP?" (No selected) over the flight view,
# and Return asks again while the ship stays Landed; O opens it at once while the ship is free. Yes opens it on the Landed ship's Ship page,
# which sells only FUEL (buying, or selling back at its buy-back price) and REPAIR at that pad's place markup, and opens MARKET: the
# Market screen at that pad's prices, without the TRADE tabs, headed `MINE PAD // WORKSHOP //
# MARKET`, Escape going back to the page. The page is headed `MINE PAD // WORKSHOP`
# (`header_text()`), drawn in `TerminalPalette.WORKSHOP` (orange) rather than `OFFICE` (`palette`).
# It doesn't pause the world: the ship stays held instead, and the Workshop swallows every key so
# none reaches the flight behind it. Escape on its page leaves it (`leave_workshop()`),
# releasing the ship. The question goes if the ship stops being Landed. Unloading that finishes
# while it shows (`Economy.paid_out`, `show_payout()`) floats the payout above the balance in
# `Hud.PAYOUT_COLOR`: it pulses, holds, then counts into the balance (`payout_text()`,
# `payout_left()`). The balance is credited at once; only the header lags (`shown_balance()`, which
# `balance_text()` and `balance_red()` read), so purchase checks must read `economy.balance`, never
# the header. Closing the Terminal drops the float.
#
# A Test flight (TEST FLIGHT on a Ship page, `start_test_flight()`; the Hangar's `test_flight`) swaps
# those questions for "FINISH TEST FLIGHT?" (Yes selected, `ask_to_finish_test_flight()`): docking,
# landing on a pad, Return while Landed and R at any moment ask it, holding the ship. Yes
# (`finish_test_flight()`) has the Hangar put everything back and opens the Terminal on the tested
# ship's page; No releases the ship to fly on. O never opens anything during one.
#
# The Office: resetting the mission rows from the planet clock on every opening and starting the
# mission at the chosen destination in the chosen start period at START LOADING (or START, a free
# flight), the Terminal's colours (the `palette`; green, dim green and black, white and red for
# values, and faint green list tints, alternating by row, in the Office), the header with the balance top right (red below €0)
# and, once a Debt notice has shown and while still in debt, the debt deadline in red beside it
# (`deadline_text()`: NEXT NOTICE IN 6 H, NOTICE DUE),
# and Tester mode's tag after its left part while it's on (`header_tag_text()`), the left part
# shortened to keep clear of the balance and deadline (`shown_header_text()`: without ORBITAL
# FREIGHT CO. //, then cut from the front behind an ellipsis), the
# Terminal's screens (the main screen's tiles, and each screen's key hint, the Market's open rows
# giving their own through `MarketScreen.key_hint()`; `ShipyardScreen`, `HangarScreen`, `UpgradesScreen`, `FuelScreen`, `TransferScreen`,
# `TransportOffersScreen`, `MarketScreen` and `BankAccountScreen` handle the others), the TRADE screen's two tabs
# (`TRADE_TABS`: MARKET, the station's Market, and OFFERS, the Transport offers screen; Up from a tab's
# top row puts the cursor on them, `on_trade_tabs`), the YES/NO popups ("ARE YOU
# SURE?" for a Transport offer, "REMOVE CONTRACT?", "CANCEL MISSION?", "ENTER THE OFFICE?", also
# while delivering, "ENTER THE WORKSHOP?", and `ask()`'s confirms naming a thing and its price in white, with an optional
# red warning line, `popup_warning()`), a short notice
# line (`show_notice()`: a purchase done, or a blocked item's red reason), the building blocks the
# screens draw with (`draw_action()` for a button that may be blocked, the wireframe, rating
# blocks, the IN SERVICE tag), pausing the world while showing, and drawing the Terminal.
# Attached to `Office`.

# MARKET and TRANSPORT_OFFERS are the TRADE screen's two tabs, MARKET and OFFERS (`TRADE_TABS`).
enum Screen { MAIN, SHIPYARD, HANGAR, SHIP_PAGE, UPGRADES, FUEL, TRANSPORT_OFFERS, BANK_ACCOUNT, MARKET, TRANSFER }
# CONFIRM is `ask()`'s: its question and price, and what Yes does.
enum PopupKind { NONE, CONFIRM, ENTER_OFFICE, ENTER_WORKSHOP, FINISH_TEST_FLIGHT, ACCEPT_OFFER, REMOVE_CONTRACT, CANCEL_MISSION }
enum Choice { YES, NO }

const HEADER := "ORBITAL FREIGHT CO. // "
# The debt deadline beside the header's red balance, once a Debt notice has shown.
const DEADLINE_TEXT := "NEXT NOTICE IN %d H"
const DEADLINE_DUE_TEXT := "NOTICE DUE"
# A hint's arrows (← → ↑ ↓) are drawn as triangles: Silkscreen has no arrow glyphs.
const KEY_HINTS := {
	Screen.MAIN: "← → MOVE   ↑ TITLE   RETURN OPEN   ESC LEAVE",
	Screen.SHIPYARD: "← → BROWSE   RETURN BUY   ESC BACK",
	Screen.HANGAR: "UP DOWN MOVE   RETURN OPEN   ESC BACK",
	Screen.SHIP_PAGE: "UP DOWN MOVE   RETURN SELECT   ESC BACK",
	Screen.UPGRADES: "UP DOWN MOVE   RETURN BUY   ESC BACK",
	Screen.FUEL: "← → AMOUNT   UP DOWN MOVE   RETURN SELECT   ESC BACK",
	Screen.TRANSPORT_OFFERS: "← → COLUMNS   UP DOWN MOVE   RETURN SELECT   ESC BACK",
	Screen.MARKET: "UP DOWN MOVE   RETURN OPEN   ESC BACK",
	Screen.BANK_ACCOUNT: "UP DOWN MOVE   RETURN OPEN   ESC BACK",
	Screen.TRANSFER: "← → CRATES   UP DOWN MOVE   RETURN MOVE   ESC BACK",
}
# The Workshop's home is the Landed ship's page, which Escape leaves.
const WORKSHOP_PAGE_HINT := "UP DOWN MOVE   RETURN SELECT   ESC LEAVE"
# The Workshop's header: the pad's location, as MINE PAD // WORKSHOP.
const WORKSHOP_TITLE := "%s PAD // WORKSHOP"
const ARROWS := "←→↑↓"
# The house icon on the main screen, which opens the Title screen; selected_tile() names it so.
const TITLE_TEXT := "TITLE"
const HOUSE_SIZE := Vector2(56, 48)
const ARE_YOU_SURE_TEXT := "ARE YOU SURE?"
const ENTER_OFFICE_TEXT := "ENTER THE OFFICE?"
const ENTER_WORKSHOP_TEXT := "ENTER THE WORKSHOP?"
const FINISH_TEST_FLIGHT_TEXT := "FINISH TEST FLIGHT?"
const REMOVE_CONTRACT_TEXT := "REMOVE CONTRACT?"
const CANCEL_MISSION_TEXT := "CANCEL MISSION?"
const IN_SERVICE_TEXT := "IN SERVICE"
# On the TRADE tile and a Workshop's MARKET button while there's unseen News.
const NEWS_TAG := "NEWS"
const WRECKED_TEXT := "WRECKED"
# The main screen's line after an Abandoned flight, until the Office closes.
const FLIGHT_ABANDONED_TEXT := "FLIGHT ABANDONED — CONTRACTS CANCELLED"
# Why the Office can't be left: the ship in service can't fly.
const WRECK_IN_SERVICE := "WRECK IN SERVICE: REPAIR IT OR PUT ANOTHER SHIP IN SERVICE"
const VERSION_PREFIX := "V"
# The main screen's tiles, in order: each opens the screen it names.
const TILES: Array[Screen] = [Screen.SHIPYARD, Screen.HANGAR, Screen.MARKET, Screen.BANK_ACCOUNT]
# The TRADE screen's tabs, left to right, and their labels; the tile opens the first.
const TRADE_TABS: Array[Screen] = [Screen.MARKET, Screen.TRANSPORT_OFFERS]
const TRADE_TAB_LABELS := {Screen.MARKET: "MARKET", Screen.TRANSPORT_OFFERS: "OFFERS"}
# The key hint while the cursor is on the TRADE tabs; %s is the open tab.
const TRADE_TABS_HINT := "← → TABS   DOWN %s   ESC BACK"
# The tabs' row: each tab is its label with this much room either side, and the gap under the row.
const TAB_PADDING := 20.0
const TAB_HEIGHT := 30.0
const TAB_GAP := 8.0
const SCREEN_TITLES := {
	Screen.MAIN: "OFFICE",
	Screen.SHIPYARD: "SHIPYARD",
	Screen.HANGAR: "HANGAR",
	Screen.TRANSPORT_OFFERS: "TRADE",
	Screen.MARKET: "TRADE",
	Screen.BANK_ACCOUNT: "BANK ACCOUNT",
}
# Ratings are drawn as this many blocks.
const RATING_BLOCKS := 5
# Seconds the notice line shows.
const NOTICE_TIME := 2.5
# The payout float above a Workshop's balance, in the HUD's payout green: it pulses (shrinks to
# PAYOUT_PULSE_SCALE and back), holds, then counts down into the balance, fading out at the end.
const PAYOUT_PULSE_TIME := 0.2
const PAYOUT_PULSE_SCALE := 0.85
const PAYOUT_HOLD_TIME := 0.3
const PAYOUT_TRANSFER_TIME := 1.5
const PAYOUT_FADE_TIME := 0.3
# ease() curve for the transfer: fast start, slow finish.
const PAYOUT_TRANSFER_EASE := 0.4
# Between the float's baseline and the top of the balance's capitals.
const PAYOUT_GAP := 6.0

const FONT := preload("res://fonts/Silkscreen-Regular.ttf")
const Hud := preload("res://hud.gd")

const GREEN := Color(0.25, 1.0, 0.4)
const DIM_GREEN := Color(0.25, 1.0, 0.4, 0.25)
const BLACK := Color.BLACK
# Values next to green labels, and values over a limit.
const WHITE := Color(0.9, 1.0, 0.92)
const DIM_WHITE := Color(0.9, 1.0, 0.92, 0.25)
const RED := Color(1.0, 0.3, 0.25)
# A red price on a blocked (dimmed) button.
const DIM_RED := Color(1.0, 0.3, 0.25, 0.25)
# Faint list tints: alternating rows, and open details a little stronger.
const ROW_TINT_LIGHT := Color(0.25, 1.0, 0.4, 0.08)
const ROW_TINT_DARK := Color(0.25, 1.0, 0.4, 0.04)
const DETAILS_TINT := Color(0.25, 1.0, 0.4, 0.14)
# draw_text()'s default colour, standing for the palette's ink (never drawn as itself).
const PALETTE_INK := Color(0.0, 0.0, 0.0, 0.0)
const SCANLINE_COLOR := Color(0.0, 0.0, 0.0, 0.35)
const SCANLINE_SPACING := 4.0

const MARGIN := 24.0
const PADDING := 32.0
const BORDER_WIDTH := 3.0
const LINE_WIDTH := 2.0
const HEADER_SIZE := 24
const NAME_SIZE := 48
const TEXT_SIZE := 16
const STAT_SIZE := 24
const HINT_SIZE := 16
const LINE_GAP := 14.0
const BLOCK_SIZE := Vector2(22, 22)
const BLOCK_GAP := 6.0
const HINT_ARROW_SIZE := 12.0
# Padding around the IN SERVICE tag's text.
const TAG_PADDING := Vector2(8, 4)
# Room the header's title (with Tester mode's tag) keeps clear of the balance and deadline on its right.
const HEADER_GAP := 32.0
# What a header title cut from the front starts with: … // SPARROW 1 // TRANSFER GOODS.
const HEADER_ELLIPSIS := "…"
# Between the balance and the debt deadline beside it, at the header's size.
const DEADLINE_GAP := "  "
# Share of the picture box's width and height the wireframe may fill.
const PICTURE_SHARE := 0.4

# The CRT power-on/off effect: the picture collapses to a bright line, then a dot
# (power-off), or grows back from them (power-on). LINE_SHARE is the part of the
# effect spent on the line and dot.
const POWER_TIME := 0.3
const LINE_SHARE := 0.35
const MIN_PICTURE_SCALE := 0.01
const GLOW := Color(0.8, 1.0, 0.85)
const GLOW_WIDTH := 3.0
const DOT_RADIUS := 4.0
# How bright the glow over the squashed picture starts, fading as the picture opens.
const GLOW_ALPHA := 0.8
# ease() curve for the line's stretch and the picture's opening: slow start, fast finish.
const POWER_EASE := 2.0

# The widest a tile gets; narrower when the row wouldn't fit. A label wider than its tile wraps
# at its space.
const TILE_SIZE := Vector2(300, 180)
const TILE_GAP := 40.0
const TILE_TEXT_INSET := 16.0

const POPUP_SIZE := Vector2(440, 200)
const POPUP_BUTTON_SIZE := Vector2(120, 44)
const POPUP_BUTTON_GAP := 48.0

var showing := false
# The pad whose Workshop the Terminal is (or asks to be), or null for the Office at the station.
var place: Location = null
# The Terminal's colours: the Office's green, or a Workshop's orange, following `place`.
var palette: TerminalPalette:
	get:
		return TerminalPalette.WORKSHOP if place else TerminalPalette.OFFICE
var screen := Screen.MAIN
var tile_index := 0
# The main screen's house icon is selected (Up from any tile); tile_index keeps the tile to go back to.
var house_selected := false
# On the TRADE screen, the cursor is on its tabs (Up from either tab's top row) rather than in the tab.
var on_trade_tabs := false
var popup := PopupKind.NONE
var selected_button := Choice.YES
# A CONFIRM popup's question (with %s where its price goes, white), price, and what Yes does.
var question := ""
var question_price := ""
var on_yes := Callable()
# A CONFIRM popup's red line under the question, such as THIS LEAVES YOU AT -€700, or "".
var question_warning := ""
var notice_text := ""
var notice_red := false
var notice_left := 0.0
# The payout float's total, and the seconds since it appeared (-1 with none showing).
var payout_total := 0
var payout_age := -1.0
# The Career was restored from an Abandoned flight: the main screen says so until the Office closes.
var flight_abandoned := false
# Whether the Terminal is powering on or off. Office input is ignored meanwhile.
var powering := false
# How far the Terminal's picture is powered on: 0 is off, 1 fully on.
var power := 1.0
# The power effect's squash of the picture, which anything drawn with its own transform composes with.
var picture_transform := Transform2D.IDENTITY
# The red reason `draw_action()` drew under a blocked button in the last frame, and that button, for
# tests; empty when none showed.
var drawn_reason := Rect2()
var drawn_reason_button := Rect2()
# Where the header's title (with any Tester tag) ended and its right block (the deadline, else the
# balance) started in the last frame, for tests; 0 before the first drawing.
var drawn_title_end := 0.0
var drawn_right_start := 0.0
var shipyard: ShipyardScreen
var hangar_screen: HangarScreen
var fuel_screen: FuelScreen
var upgrades_screen: UpgradesScreen
var transfer_screen: TransferScreen
var transport_offers: TransportOffersScreen
var market_screen: MarketScreen
var bank_account: BankAccountScreen
var debt_notice: DebtNotice
var bankrupt_screen: BankruptScreen
# The Debt clock stage that was due when the ship arrived (Docked or Landed) and was asked to enter;
# NONE otherwise, and once the question goes. Whichever way it's answered, the stage due then
# (`still_due()`) shows.
var arrival_stage := Economy.DebtStage.NONE

@onready var lander: Lander = $"../Lander"
@onready var hangar: Hangar = $"../Hangar"
@onready var economy: Economy = $"../Economy"
@onready var market: Market = $"../Market"
@onready var clock: PlanetClock = $"../PlanetClock"
@onready var terminal: Control = $Terminal
@onready var tester: Tester = $"../Tester"
@onready var title: TitleScreen = $"../TitleScreen"


func _ready() -> void:
	shipyard = ShipyardScreen.new(self, hangar, economy)
	hangar_screen = HangarScreen.new(self, hangar, economy)
	fuel_screen = FuelScreen.new(self, hangar, economy)
	upgrades_screen = UpgradesScreen.new(self, hangar, economy)
	transfer_screen = TransferScreen.new(self, hangar, economy)
	transport_offers = TransportOffersScreen.new(self, economy)
	market_screen = MarketScreen.new(self, market, economy, hangar)
	bank_account = BankAccountScreen.new(self, economy)
	debt_notice = DebtNotice.new(self, economy)
	bankrupt_screen = BankruptScreen.new(self)
	terminal.draw.connect(draw_terminal)
	tester.changed.connect(terminal.queue_redraw)
	lander.docked_at_station.connect(ask_to_enter)
	lander.landed_on_pad.connect(arrive_on_pad)
	lander.recovery_requested.connect(recover)
	economy.paid_out.connect(show_payout)


# The Transport offers' countdowns tick every second; open details grow open.
func _process(delta: float) -> void:
	# The Workshop's question goes once the ship isn't Landed any more.
	if popup == PopupKind.ENTER_WORKSHOP and lander.state != Lander.State.LANDED:
		drop_question()
	transport_offers.tick(delta)
	bank_account.tick(delta)
	market_screen.tick(delta)
	if showing and screen == Screen.MARKET:
		market.read_news()
	if notice_left > 0.0:
		notice_left = maxf(notice_left - delta, 0.0)
		terminal.queue_redraw()
	if payout_age >= 0.0:
		payout_age += delta
		if payout_age >= payout_duration():
			payout_age = -1.0
		terminal.queue_redraw()
	# The FUEL and Market screens' bars pulse, and fuel being pumped changes the Hangar's readouts.
	if showing and (screen in [Screen.TRANSPORT_OFFERS, Screen.MARKET, Screen.BANK_ACCOUNT, Screen.FUEL] or hangar.pumping):
		terminal.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# The Workshop doesn't pause the world, so no key may reach the flight behind it (R).
	if showing and in_workshop():
		get_viewport().set_input_as_handled()
	if powering:
		return
	if showing and debt_notice.showing:
		debt_notice.handle_input(event)
		handled()
	elif showing and bankrupt_screen.showing:
		bankrupt_screen.handle_input(event)
		handled()
	elif popup != PopupKind.NONE:
		handle_popup_input(event)
	elif not showing:
		# R ends a Test flight at any moment, after asking.
		if event.is_action_pressed("restart") and hangar.test_flight:
			ask_to_finish_test_flight()
			handled()
		# Return asks again while the ship stays Landed; SPACE, a default ui_accept key, is the parachute's.
		elif event.is_action_pressed("ui_accept") and not event.is_action("parachute") and lander.state == Lander.State.LANDED and not lander.held:
			ask_to_enter_workshop()
			handled()
		elif event.is_action_pressed("office") and can_open_by_key():
			enter_by_key()
			handled()
		return
	elif screen == Screen.MAIN:
		handle_main_input(event)
	elif screen in TRADE_TABS and handle_trade_input(event):
		handled()
	elif screen == Screen.BANK_ACCOUNT and bank_account.handle_input(event):
		handled()
	elif screen == Screen.SHIPYARD and shipyard.handle_input(event):
		handled()
	elif screen in [Screen.HANGAR, Screen.SHIP_PAGE] and hangar_screen.handle_input(event):
		handled()
	elif screen == Screen.FUEL and fuel_screen.handle_input(event):
		handled()
	elif screen == Screen.UPGRADES and upgrades_screen.handle_input(event):
		handled()
	elif screen == Screen.TRANSFER and transfer_screen.handle_input(event):
		handled()
	elif event.is_action_pressed("ui_cancel"):
		screen = Screen.MAIN
		on_trade_tabs = false
		notice_left = 0.0
		handled()


# Left/Right move between the tiles; Up selects the house icon and Down goes back to the tile.
func handle_main_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		house_selected = true
	elif event.is_action_pressed("ui_down"):
		house_selected = false
	elif house_selected and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		pass
	elif event.is_action_pressed("ui_left"):
		tile_index = maxi(tile_index - 1, 0)
	elif event.is_action_pressed("ui_right"):
		tile_index = mini(tile_index + 1, TILES.size() - 1)
	elif event.is_action_pressed("ui_accept") and house_selected:
		# The Career is saved already, so it asks nothing.
		house_selected = false
		power_off(title.open)
	elif event.is_action_pressed("ui_accept"):
		open_screen(TILES[tile_index])
	elif event.is_action_pressed("ui_cancel"):
		# Leaves the ship Docked as it is, free to undock.
		if leave_reason() != "":
			show_notice(leave_reason(), true)
		else:
			power_off(lander.release)
	else:
		return
	handled()


# The TRADE screen: on its tabs, Left/Right open MARKET or OFFERS and Down goes into the open tab;
# Up from the tab's top row reaches the tabs. Otherwise the open tab takes the key. Escape is left
# to the caller, which goes back to the main screen. A Workshop's Market has no tabs: Escape there
# goes back to the Ship page, on MARKET.
func handle_trade_input(event: InputEvent) -> bool:
	if in_workshop():
		if event.is_action_pressed("ui_cancel"):
			open_ship_page(hangar.in_service, HangarScreen.Action.MARKET)
			return true
		return market_screen.handle_input(event)
	if on_trade_tabs:
		if event.is_action_pressed("ui_left"):
			open_trade_tab(Screen.MARKET)
		elif event.is_action_pressed("ui_right"):
			open_trade_tab(Screen.TRANSPORT_OFFERS)
		elif event.is_action_pressed("ui_down"):
			on_trade_tabs = false
		else:
			return false
		return true
	var at_top := market_screen.at_top() if screen == Screen.MARKET else transport_offers.at_top()
	if event.is_action_pressed("ui_up") and at_top:
		on_trade_tabs = true
		return true
	if screen == Screen.MARKET:
		return market_screen.handle_input(event)
	return transport_offers.handle_input(event)


# Shows one of the TRADE screen's tabs, as opening it from the main screen would, keeping the cursor
# on the tabs.
func open_trade_tab(which: Screen) -> void:
	if which != screen:
		open_screen(which)
	on_trade_tabs = true


func handled() -> void:
	get_viewport().set_input_as_handled()
	terminal.queue_redraw()


# The Shipyard opens on the ship type of the ship in service, Transport offers on the offer list.
func open_screen(which: Screen) -> void:
	screen = which
	notice_left = 0.0
	if which == Screen.SHIPYARD:
		shipyard.open()
	elif which == Screen.TRANSPORT_OFFERS:
		transport_offers.focus = TransportOffersScreen.Column.OFFERS
	elif which == Screen.MARKET:
		market_screen.open()
	elif which == Screen.BANK_ACCOUNT:
		bank_account.open()
	on_trade_tabs = false


func open_ship_page(ship: OwnedShip, at := HangarScreen.Action.PUT_IN_SERVICE) -> void:
	open_screen(Screen.SHIP_PAGE)
	hangar_screen.open_page(ship, at)


func open_upgrades_screen(ship: OwnedShip) -> void:
	open_screen(Screen.UPGRADES)
	upgrades_screen.open(ship)


func open_fuel_screen(ship: OwnedShip) -> void:
	open_screen(Screen.FUEL)
	fuel_screen.open(ship)


func open_transfer_screen(ship: OwnedShip) -> void:
	open_screen(Screen.TRANSFER)
	transfer_screen.open(ship)


# Asks YES/NO (Yes selected) with this question, its %s replaced by the price in white (none when
# the price is ""), and any warning in red under it; Yes calls on_yes_call.
func ask(text: String, price: String, on_yes_call: Callable, warning := "") -> void:
	question = text
	question_price = price
	on_yes = on_yes_call
	question_warning = warning
	show_popup(PopupKind.CONFIRM, Choice.YES)


# Shows a short line under the screen for NOTICE_TIME: white, or red for a blocked item's reason.
func show_notice(text: String, red := false) -> void:
	notice_text = text
	notice_red = red
	notice_left = NOTICE_TIME


# Unloading paid out: only the Workshop's Terminal, while showing, floats the total above its balance.
# The money is in the balance already; the header lags behind it until the float has counted in.
func show_payout(total: int) -> void:
	if showing and in_workshop():
		payout_total = total
		payout_age = 0.0


static func payout_duration() -> float:
	return PAYOUT_PULSE_TIME + PAYOUT_HOLD_TIME + PAYOUT_TRANSFER_TIME


func handle_popup_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		selected_button = Choice.YES
	elif event.is_action_pressed("ui_right"):
		selected_button = Choice.NO
	elif event.is_action_pressed("ui_accept"):
		answer(selected_button)
	elif event.is_action_pressed("ui_cancel"):
		answer(Choice.NO)
	else:
		return
	handled()


func open() -> void:
	place = null
	showing = true
	visible = true
	screen = Screen.MAIN
	house_selected = false
	popup = PopupKind.NONE
	notice_left = 0.0
	transport_offers.reset_mission_rows(clock)
	get_tree().paused = true
	power_to(1.0)


# Recovery, R after a crash or while Stranded: the ship (a Wreck after a crash) goes back Docked at
# the station, still in service, and the Office opens on its main screen. Nothing reloads: the
# clock, location and offers carry on, and the stop was already settled when it happened.
func recover() -> void:
	hangar.recover()
	open()
	if not hangar.test_flight:
		show_due_notice(economy.due_stage())


# On an arrival with a Debt clock stage due, its Debt notice shows over the Terminal before anything
# else, and the stage counts as shown.
func show_due_notice(stage: Economy.DebtStage) -> void:
	arrival_stage = Economy.DebtStage.NONE
	if stage == Economy.DebtStage.NONE:
		return
	debt_notice.open_stage(stage, economy.fire_debt_stage(stage))
	terminal.queue_redraw()


# After the BANKRUPTCY notice's UNDERSTOOD: the Career is over (its save is gone already) and the
# BANKRUPT end screen shows over the Terminal until its TITLE SCREEN button.
func end_career() -> void:
	popup = PopupKind.NONE
	bankrupt_screen.open()
	terminal.queue_redraw()


# Powers the Terminal off, closes the Office, then calls after_closing: the flight
# view shows only once the effect is over.
func power_off(after_closing: Callable) -> void:
	popup = PopupKind.NONE
	power_to(0.0, func() -> void:
		close()
		after_closing.call())


# Once the Terminal is off, the mission starts at the chosen destination in the chosen start
# period: the local time is re-rolled within it every time. With Contracts, loading starts over
# the flight view; without, it's a free flight: the ship is released, free to undock at once.
func start_mission() -> void:
	if leave_reason() != "":
		show_notice(leave_reason(), true)
		return
	var destination := transport_offers.destination
	var period := transport_offers.start_period
	var free_flight := economy.contracts.is_empty()
	power_off(func() -> void:
		clock.start_mission(destination, period)
		if free_flight:
			lander.release()
		else:
			economy.start_loading())


# Once the Terminal is off, a Test flight of this ship starts Docked at the station, free to undock.
func start_test_flight(ship: OwnedShip) -> void:
	power_off(hangar.start_test_flight.bind(ship))


func power_to(target: float, done := Callable()) -> void:
	powering = true
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(set_power, 1.0 - target, target, POWER_TIME)
	tween.tween_callback(func() -> void:
		powering = false
		if done.is_valid():
			done.call())


func set_power(value: float) -> void:
	power = value
	terminal.queue_redraw()


func close() -> void:
	showing = false
	visible = false
	popup = PopupKind.NONE
	flight_abandoned = false
	payout_age = -1.0
	debt_notice.close()
	bankrupt_screen.close()
	get_tree().paused = false


# Takes the question over the flight view away. Unlike close() it leaves pausing alone: the
# question never paused anything (the Tester panel may have).
func drop_question() -> void:
	popup = PopupKind.NONE
	arrival_stage = Economy.DebtStage.NONE
	visible = false


# Docking asks whether to enter the Office, over the flight view, once the ship is upright. The ship is held
# until the ship is released: by No here, or by leaving the Office. A delivering ship is asked
# too, so the mission can be cancelled. With a Debt clock stage due, either answer opens the Office on
# its Debt notice.
func ask_to_enter() -> void:
	if hangar.test_flight:
		ask_to_finish_test_flight()
		return
	arrival_stage = economy.due_stage()
	if economy.phase != Economy.Phase.NONE and not economy.mission_under_way() \
			and arrival_stage == Economy.DebtStage.NONE:
		return
	ask_over_flight(null, PopupKind.ENTER_OFFICE, Choice.NO)


# R, docking or landing on a pad during a Test flight asks whether to finish it, over the flight
# view (Yes selected), instead of offering the Office or a Workshop. The ship is held until No.
func ask_to_finish_test_flight() -> void:
	ask_over_flight(null, PopupKind.FINISH_TEST_FLIGHT, Choice.YES)


# A question over the flight view, in the palette of the place it's asked at, holding the ship.
func ask_over_flight(at: Location, kind: PopupKind, default_button: Choice) -> void:
	place = at
	lander.hold()
	visible = true
	show_popup(kind, default_button)
	terminal.queue_redraw()


# Yes on FINISH TEST FLIGHT?: everything goes back as it was before the test, with the ship in
# service Docked in the parking spot, and the Terminal opens on the tested ship's page.
func finish_test_flight() -> void:
	var tested := hangar.end_test_flight()
	open()
	open_ship_page(tested, HangarScreen.Action.TEST_FLIGHT)


# Whether O would open the Terminal now: the Office while the ship is Docked and free (not held, not
# loading, not easing upright), the pad's Workshop while it's Landed and free, and only while the
# Terminal shows nothing. The O key and the HUD's hint both read this.
func can_open_by_key() -> bool:
	return not hangar.test_flight and not showing and popup == PopupKind.NONE \
		and (lander.is_free_in_dock() or lander.is_free_on_pad())


# O when it can open: the Office (Docked) or the pad's Workshop (Landed), as Yes on their
# questions opens them, holding the ship until it's left.
func enter_by_key() -> void:
	lander.hold()
	if lander.state == Lander.State.LANDED:
		place = clock.location
		open_workshop()
	else:
		open()


# Landing on a pad is an arrival: with a Debt clock stage due (never on a Test flight), either answer
# to the question opens the Workshop on its Debt notice.
func arrive_on_pad() -> void:
	arrival_stage = Economy.DebtStage.NONE if hangar.test_flight or showing else economy.due_stage()
	ask_to_enter_workshop()


# Landing on a pad (and Return while Landed) asks whether to enter its Workshop, over the flight
# view, in the Workshop's orange. The ship is held until No, or until the Workshop is left; while
# delivering too, since the Workshop doesn't stop unloading.
func ask_to_enter_workshop() -> void:
	if showing:
		return
	if hangar.test_flight:
		ask_to_finish_test_flight()
		return
	ask_over_flight(clock.location, PopupKind.ENTER_WORKSHOP, Choice.NO)


# The pad's Workshop: the Terminal on the Landed ship's page, which sells fuel and repair. Unlike
# the Office it doesn't pause the world: the planet clock, offers, unloading and the pump go on,
# and the ship stays held, so it can't lift off.
func open_workshop() -> void:
	showing = true
	visible = true
	popup = PopupKind.NONE
	notice_left = 0.0
	open_ship_page(hangar.in_service, HangarScreen.Action.FUEL)
	power_to(1.0)


# Escape on the Workshop's page: the ship is released, Landed as before, free to lift off.
func leave_workshop() -> void:
	power_off(lander.release)


func in_workshop() -> bool:
	return place != null


func show_popup(kind: PopupKind, default_button: Choice) -> void:
	popup = kind
	selected_button = default_button


# The Debt clock stage due now, if one was due when the ship arrived; NONE otherwise. Read when the
# question is answered, not trusted from the arrival: unloading may have paid the debt meanwhile.
func still_due() -> Economy.DebtStage:
	return Economy.DebtStage.NONE if arrival_stage == Economy.DebtStage.NONE else economy.due_stage()


func answer(choice: Choice) -> void:
	match [popup, choice]:
		[PopupKind.ENTER_OFFICE, _], [PopupKind.ENTER_WORKSHOP, _] \
				when choice == Choice.YES or still_due() != Economy.DebtStage.NONE:
			var stage := still_due()
			if popup == PopupKind.ENTER_OFFICE:
				open()
			else:
				open_workshop()
			show_due_notice(stage)
		[PopupKind.FINISH_TEST_FLIGHT, Choice.YES]:
			finish_test_flight()
		[PopupKind.ENTER_OFFICE, Choice.NO], [PopupKind.ENTER_WORKSHOP, Choice.NO], \
				[PopupKind.FINISH_TEST_FLIGHT, Choice.NO]:
			# Docked, Landed or Flying as before, free to fly on.
			close()
			lander.release()
		[PopupKind.CONFIRM, Choice.YES]:
			popup = PopupKind.NONE
			on_yes.call()
		[PopupKind.CONFIRM, Choice.NO], [PopupKind.ACCEPT_OFFER, Choice.NO], \
				[PopupKind.REMOVE_CONTRACT, Choice.NO], [PopupKind.CANCEL_MISSION, Choice.NO]:
			popup = PopupKind.NONE
		[PopupKind.ACCEPT_OFFER, Choice.YES]:
			popup = PopupKind.NONE
			transport_offers.confirm_accept()
		[PopupKind.REMOVE_CONTRACT, Choice.YES]:
			popup = PopupKind.NONE
			transport_offers.confirm_remove()
		[PopupKind.CANCEL_MISSION, Choice.YES]:
			popup = PopupKind.NONE
			transport_offers.confirm_cancel()


# Observable state

func tile_labels() -> PackedStringArray:
	var labels := PackedStringArray()
	for tile: Screen in TILES:
		labels.append(SCREEN_TITLES[tile])
	return labels


# Each tile's tag: NEWS on TRADE while there's unseen News, else "".
func tile_tags() -> PackedStringArray:
	var tags := PackedStringArray()
	for tile: Screen in TILES:
		tags.append(news_tag() if tile == Screen.MARKET else "")
	return tags


# The tag on the way into a Market screen (TRADE, a Workshop's MARKET): NEWS while there's unseen
# News, else "".
func news_tag() -> String:
	return NEWS_TAG if market.news_unseen else ""


# Why the player can't leave the Office (Escape on the main screen, START, START LOADING), or "":
# the ship in service is a Wreck.
func leave_reason() -> String:
	return WRECK_IN_SERVICE if hangar.in_service.is_wreck() else ""


# The main screen's line under the tiles: the ship in service's name and its WRECKED tag while
# it's a Wreck; nothing otherwise.
func main_lines() -> PackedStringArray:
	if not hangar.in_service.is_wreck():
		return PackedStringArray()
	return PackedStringArray([hangar.in_service.name, WRECKED_TEXT])


# The main screen's notice under its lines: FLIGHT ABANDONED — CONTRACTS CANCELLED after an
# Abandoned flight, until the Office closes; "" otherwise.
func main_notice() -> String:
	return FLIGHT_ABANDONED_TEXT if flight_abandoned else ""


func selected_tile() -> String:
	return TITLE_TEXT if house_selected else SCREEN_TITLES[TILES[tile_index]]


func screen_title() -> String:
	if in_workshop():
		var title := WORKSHOP_TITLE % place.name
		if screen == Screen.FUEL:
			return title + " // FUEL"
		return title + " // MARKET" if screen == Screen.MARKET else title
	if screen == Screen.SHIP_PAGE:
		return "%s // %s" % [SCREEN_TITLES[Screen.HANGAR], hangar_screen.ship.name]
	if screen == Screen.FUEL:
		return "%s // %s // FUEL" % [SCREEN_TITLES[Screen.HANGAR], fuel_screen.ship.name]
	if screen == Screen.UPGRADES:
		return "%s // %s // UPGRADES" % [SCREEN_TITLES[Screen.HANGAR], upgrades_screen.ship.name]
	if screen == Screen.TRANSFER:
		return "%s // %s // TRANSFER GOODS" % [SCREEN_TITLES[Screen.HANGAR], transfer_screen.ship.name]
	return SCREEN_TITLES[screen]


# The header's left part: ORBITAL FREIGHT CO. // HANGAR in the Office, MINE PAD // WORKSHOP in a Workshop.
func header_text() -> String:
	return screen_title() if in_workshop() else HEADER + screen_title()


# The header's left part as shown: `header_text()`, shortened to leave HEADER_GAP before the balance
# and deadline. Too long, it drops ORBITAL FREIGHT CO. // (as a Workshop's header does), then
# parts from the front behind an ellipsis (… // SPARROW 1 // TRANSFER GOODS), then letters.
func shown_header_text() -> String:
	var room := header_inner_width() - header_right_width() - HEADER_GAP - header_tag_width()
	var title := header_text()
	if text_width(title, HEADER_SIZE) <= room:
		return title
	title = screen_title()
	if text_width(title, HEADER_SIZE) <= room:
		return title
	var parts := title.split(" // ")
	while parts.size() > 1:
		parts.remove_at(0)
		title = " // ".join(PackedStringArray([HEADER_ELLIPSIS]) + parts)
		if text_width(title, HEADER_SIZE) <= room:
			return title
	var last := parts[0]
	while last != "" and text_width(HEADER_ELLIPSIS + last, HEADER_SIZE) > room:
		last = last.substr(1)
	return HEADER_ELLIPSIS + last


# The header's width inside the frame and its padding.
func header_inner_width() -> float:
	return terminal.size.x - 2.0 * (MARGIN + PADDING)


# The header's right block: the balance, and the deadline with its gap if there is one.
func header_right_width() -> float:
	var width := text_width(balance_text(), HEADER_SIZE)
	if deadline_text() != "":
		width += text_width(DEADLINE_GAP, HEADER_SIZE) + text_width(deadline_text(), TEXT_SIZE)
	return width


# Tester mode's tag with the space before it, or 0 while it's off.
func header_tag_width() -> float:
	var tag := header_tag_text()
	if tag == "":
		return 0.0
	return text_width(" ", HEADER_SIZE) + text_width(tag, TEXT_SIZE) + 2.0 * TAG_PADDING.x


# Tester mode's tag after the header's left part while it's on (TESTER: FUEL · IMMUNE), else "".
func header_tag_text() -> String:
	return tester.tag_text()


# The header's balance: the real one, less what the payout float hasn't counted in yet.
func shown_balance() -> int:
	return economy.balance - payout_left()


func balance_text() -> String:
	return Economy.eur(shown_balance())


func balance_red() -> bool:
	return shown_balance() < 0


# Beside the red balance once a Debt notice has shown and while still in debt: NEXT NOTICE IN 6 H
# (world hours to the next notice, rounded down), NOTICE DUE once it's due; "" otherwise.
func deadline_text() -> String:
	return economy.debt_deadline_text(DEADLINE_TEXT, DEADLINE_DUE_TEXT)


# What the payout float still holds: the whole total through the pulse and hold, then counting
# down to 0 through the transfer; 0 with no float.
func payout_left() -> int:
	if payout_age < 0.0:
		return 0
	var transferred := clampf((payout_age - PAYOUT_PULSE_TIME - PAYOUT_HOLD_TIME) / PAYOUT_TRANSFER_TIME, 0.0, 1.0)
	return roundi(payout_total * (1.0 - ease(transferred, PAYOUT_TRANSFER_EASE)))


# The payout float over a Workshop's balance (+€30 000, counting down), or "" with none.
func payout_text() -> String:
	return "" if payout_age < 0.0 else "+" + Economy.eur(payout_left())


# The notice line showing, or "".
func notice() -> String:
	return notice_text if notice_left > 0.0 else ""


# Alternating faint list row tints, lighter on even rows.
static func row_tint(index: int) -> Color:
	return ROW_TINT_LIGHT if index % 2 == 0 else ROW_TINT_DARK


static func kg(value: float) -> String:
	return Hud.format_kg(value).to_upper()


static func to_litres(kg_of_fuel: float) -> float:
	return kg_of_fuel / OwnedShip.KG_PER_LITRE


# Fuel in kg written in litres, as 6 000 L.
static func litres(kg_of_fuel: float) -> String:
	return Hud.group_thousands(roundi(to_litres(kg_of_fuel))) + " L"


# Fuel in kg written in litres with its mass second, as 2 000 L (1 600 KG).
static func litres_and_kg(kg_of_fuel: float) -> String:
	return "%s (%s)" % [litres(kg_of_fuel), kg(kg_of_fuel)]


# A price per litre in cents, as €0.60 / L.
static func per_litre(cents: int) -> String:
	return "€%d.%02d / L" % [cents / 100, cents % 100]


# Drawing

func draw_terminal() -> void:
	drawn_reason = Rect2()
	drawn_reason_button = Rect2()
	var view := Rect2(Vector2.ZERO, terminal.size)
	if not showing:
		# The Enter-the-Office popup sits over the flight view, without the Terminal behind it.
		if popup != PopupKind.NONE:
			draw_popup(view)
		return
	terminal.draw_rect(view, BLACK)
	if power <= LINE_SHARE:
		draw_power_line(view, power / LINE_SHARE)
		return
	# The picture grows from (or shrinks to) the bright line across the middle.
	var picture_scale := maxf(ease((power - LINE_SHARE) / (1.0 - LINE_SHARE), POWER_EASE), MIN_PICTURE_SCALE)
	var centre := view.get_center()
	var scale := Vector2(1.0, picture_scale)
	picture_transform = Transform2D(0.0, scale, 0.0, centre - centre * scale)
	terminal.draw_set_transform_matrix(picture_transform)
	draw_screen(view)
	if picture_scale < 1.0:
		terminal.draw_rect(view, Color(palette.glow, GLOW_ALPHA * (1.0 - picture_scale)))
	picture_transform = Transform2D.IDENTITY
	terminal.draw_set_transform(Vector2.ZERO)
	draw_scanlines(view)


# The first or last moment of the effect: a dot that stretches into a line across
# the screen as `stretch` goes from 0 to 1.
func draw_power_line(view: Rect2, stretch: float) -> void:
	var centre := view.get_center()
	var half_width := view.size.x / 2.0 * ease(stretch, POWER_EASE)
	if half_width < DOT_RADIUS:
		terminal.draw_circle(centre, DOT_RADIUS, palette.glow)
	else:
		terminal.draw_line(centre - Vector2(half_width, 0.0), centre + Vector2(half_width, 0.0), palette.glow, GLOW_WIDTH)


# The Terminal's picture: frame, header, the current screen, key hint and any popup.
func draw_screen(view: Rect2) -> void:
	var frame := view.grow(-MARGIN)
	terminal.draw_rect(frame, palette.ink, false, BORDER_WIDTH)
	var inner := frame.grow(-PADDING)

	var header_baseline := Vector2(inner.position.x, inner.position.y + HEADER_SIZE)
	var title := shown_header_text()
	draw_text(title, header_baseline, HEADER_SIZE)
	drawn_title_end = inner.position.x + text_width(title, HEADER_SIZE) + header_tag_width()
	var tag := header_tag_text()
	if tag != "":
		draw_tag(tag, header_baseline + Vector2(text_width(title + " ", HEADER_SIZE),
			-HEADER_SIZE / 2.0 - TEXT_SIZE / 2.0 - TAG_PADDING.y), Tester.INK)
	draw_text(balance_text(), header_baseline, HEADER_SIZE, inner.size.x, HORIZONTAL_ALIGNMENT_RIGHT,
		palette.error if balance_red() else palette.value)
	drawn_right_start = inner.end.x - header_right_width()
	var deadline := deadline_text()
	if deadline != "":
		draw_text(deadline, header_baseline, TEXT_SIZE, inner.size.x - text_width(balance_text() + DEADLINE_GAP, HEADER_SIZE),
			HORIZONTAL_ALIGNMENT_RIGHT, palette.error)
	if payout_text() != "":
		draw_payout(Vector2(inner.end.x, inner.position.y - PAYOUT_GAP))
	var rule_y := inner.position.y + HEADER_SIZE + LINE_GAP
	terminal.draw_line(Vector2(frame.position.x, rule_y), Vector2(frame.end.x, rule_y), palette.ink, LINE_WIDTH)

	var hint_y := inner.end.y
	var hint_rule_y := hint_y - HINT_SIZE - LINE_GAP
	terminal.draw_line(Vector2(frame.position.x, hint_rule_y), Vector2(frame.end.x, hint_rule_y), palette.ink, LINE_WIDTH)
	draw_key_hint(Vector2(inner.position.x, hint_y))
	draw_text(version_text(), Vector2(inner.position.x, hint_y), HINT_SIZE, inner.size.x,
		HORIZONTAL_ALIGNMENT_RIGHT, palette.dim_ink)

	var body := body_area(view)
	if screen in TRADE_TABS and not in_workshop():
		draw_trade_tabs(body)
	match screen:
		Screen.MAIN:
			draw_tiles(body)
			draw_main_lines(body)
			draw_house(body)
		Screen.SHIPYARD:
			shipyard.draw(body)
		Screen.HANGAR, Screen.SHIP_PAGE:
			hangar_screen.draw(body)
		Screen.FUEL:
			fuel_screen.draw(body)
		Screen.UPGRADES:
			upgrades_screen.draw(body)
		Screen.TRANSFER:
			transfer_screen.draw(body)
		Screen.TRANSPORT_OFFERS:
			transport_offers.draw(trade_tab_area(body))
		Screen.MARKET:
			market_screen.draw(market_area(body))
		Screen.BANK_ACCOUNT:
			bank_account.draw(body)
	if notice() != "":
		draw_text(notice(), Vector2(body.position.x, body.end.y), TEXT_SIZE, body.size.x, HORIZONTAL_ALIGNMENT_LEFT,
			palette.error if notice_red else palette.value)
	if popup != PopupKind.NONE:
		draw_popup(view)
	if debt_notice.showing:
		debt_notice.draw(view)
	if bankrupt_screen.showing:
		bankrupt_screen.draw(view)


# The payout float, its baseline ending at baseline_right (in the padding above the balance), in
# the HUD's payout green: shrinking and growing back through the pulse, fading out at the end.
func draw_payout(baseline_right: Vector2) -> void:
	var text := payout_text()
	var width := text_width(text, HEADER_SIZE)
	var pulse := sin(PI * minf(payout_age / PAYOUT_PULSE_TIME, 1.0))
	var scale := lerpf(1.0, PAYOUT_PULSE_SCALE, pulse)
	var pivot := baseline_right - Vector2(width / 2.0, HEADER_SIZE / 2.0)
	terminal.draw_set_transform_matrix(picture_transform * Transform2D(0.0, Vector2(scale, scale), 0.0, pivot - pivot * scale))
	var fade := clampf((payout_duration() - payout_age) / PAYOUT_FADE_TIME, 0.0, 1.0)
	draw_text(text, baseline_right - Vector2(width, 0.0), HEADER_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT,
		Color(Hud.PAYOUT_COLOR, fade))
	terminal.draw_set_transform_matrix(picture_transform)


# The area between the header's and the key hint's rules, where the current screen draws.
func body_area(view: Rect2) -> Rect2:
	var inner := view.grow(-MARGIN - PADDING)
	var rule_y := inner.position.y + HEADER_SIZE + LINE_GAP
	var hint_rule_y := inner.end.y - HINT_SIZE - LINE_GAP
	return Rect2(inner.position.x, rule_y + LINE_GAP, inner.size.x, hint_rule_y - rule_y - 2.0 * LINE_GAP)


# The part of the body under the TRADE screen's tabs, where the open tab draws.
static func trade_tab_area(body: Rect2) -> Rect2:
	var top := TAB_HEIGHT + TAB_GAP
	return Rect2(body.position.x, body.position.y + top, body.size.x, body.size.y - top)


# Where the Market screen draws: the whole body in a Workshop (no tabs), under the TRADE tabs at the station.
func market_area(body: Rect2) -> Rect2:
	return body if in_workshop() else trade_tab_area(body)


# The TRADE screen's tabs at the top of the body, over a dim rule: the open tab outlined, inverted
# while the cursor is on the tabs, the other one in label ink.
func draw_trade_tabs(body: Rect2) -> void:
	var x := body.position.x
	for tab: Screen in TRADE_TABS:
		var label: String = TRADE_TAB_LABELS[tab]
		var box := Rect2(x, body.position.y, text_width(label, TEXT_SIZE) + 2.0 * TAB_PADDING, TAB_HEIGHT)
		var color := palette.label
		if tab == screen:
			color = BLACK if on_trade_tabs else palette.ink
			if on_trade_tabs:
				terminal.draw_rect(box, palette.ink)
			else:
				terminal.draw_rect(box, palette.ink, false, LINE_WIDTH)
		draw_text(label, Vector2(box.position.x, box.get_center().y + TEXT_SIZE / 2.0), TEXT_SIZE, box.size.x,
			HORIZONTAL_ALIGNMENT_CENTER, color)
		x += box.size.x + TAB_GAP
	var rule_y := body.position.y + TAB_HEIGHT
	terminal.draw_line(Vector2(body.position.x, rule_y), Vector2(body.end.x, rule_y), palette.dim_ink, 1.0)


# The main screen's tiles in a row across the middle; the selected one is inverted.
func draw_tiles(area: Rect2) -> void:
	var tile_width := minf(TILE_SIZE.x, (area.size.x - (TILES.size() - 1) * TILE_GAP) / TILES.size())
	var row_width := TILES.size() * tile_width + (TILES.size() - 1) * TILE_GAP
	var x := area.get_center().x - row_width / 2.0
	var labels := tile_labels()
	var tags := tile_tags()
	for i in TILES.size():
		var tile := Rect2(Vector2(x, area.get_center().y - TILE_SIZE.y / 2.0), Vector2(tile_width, TILE_SIZE.y))
		var selected := i == tile_index
		if selected:
			terminal.draw_rect(tile, palette.ink)
		else:
			terminal.draw_rect(tile, palette.ink, false, BORDER_WIDTH)
		var lines := PackedStringArray([labels[i]])
		if text_width(labels[i], STAT_SIZE) > tile_width - 2.0 * TILE_TEXT_INSET:
			lines = labels[i].split(" ", false, 1)
		var y := tile.get_center().y + STAT_SIZE / 2.0 - (lines.size() - 1) * (STAT_SIZE + LINE_GAP) / 2.0
		for line in lines:
			draw_text(line, Vector2(tile.position.x, y), STAT_SIZE, tile.size.x, HORIZONTAL_ALIGNMENT_CENTER,
				BLACK if selected else palette.ink)
			y += STAT_SIZE + LINE_GAP
		if tags[i] != "":
			draw_corner_tag(tags[i], tile)
		x += tile_width + TILE_GAP


# Under the tiles, centred: the ship in service's name in white and its red WRECKED tag, then the
# main screen's notice in white.
func draw_main_lines(area: Rect2) -> void:
	var lines := main_lines()
	var notice_line := main_notice()
	var top := area.get_center().y + TILE_SIZE.y / 2.0 + TILE_GAP
	if not lines.is_empty():
		var name_text := lines[0] + " "
		var tag_size := FONT.get_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE) + 2.0 * TAG_PADDING
		var width := text_width(name_text, STAT_SIZE) + tag_size.x
		var baseline := Vector2(area.get_center().x - width / 2.0, top + STAT_SIZE)
		draw_text(name_text, baseline, STAT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, palette.value)
		draw_tag(lines[1], baseline + Vector2(text_width(name_text, STAT_SIZE), -STAT_SIZE / 2.0 - tag_size.y / 2.0), palette.error)
		top += STAT_SIZE + LINE_GAP
	if notice_line != "":
		draw_text(notice_line, Vector2(area.position.x, top + TEXT_SIZE), TEXT_SIZE, area.size.x,
			HORIZONTAL_ALIGNMENT_CENTER, palette.value)


# A button the player may not be able to take: its label and a price, inverted while selected.
# A blocked one is dimmed, with its red reason centred just under it unless show_reason is false (the
# Ship page shows it only after Return); an unaffordable price is red.
func draw_action(button: Rect2, label: String, price: String, selected: bool, reason := "", price_red := false,
		show_reason := true) -> void:
	var blocked := reason != ""
	var lit := palette.dim_ink if blocked else palette.ink
	if selected:
		terminal.draw_rect(button, lit)
	else:
		terminal.draw_rect(button, lit, false, LINE_WIDTH)
	var label_color := BLACK if selected else lit
	var price_color := (palette.dim_error if blocked else palette.error) if price_red \
		else BLACK if selected else palette.dim_value if blocked else palette.value
	var width := text_width(label, TEXT_SIZE) + text_width(price, TEXT_SIZE)
	var baseline := Vector2(button.get_center().x - width / 2.0, button.get_center().y + TEXT_SIZE / 2.0)
	draw_text(label, baseline, TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, label_color)
	draw_text(price, baseline + Vector2(text_width(label, TEXT_SIZE), 0.0), TEXT_SIZE, -1.0,
		HORIZONTAL_ALIGNMENT_LEFT, price_color)
	if blocked and show_reason:
		var reason_width := text_width(reason, TEXT_SIZE)
		var reason_baseline := Vector2(button.get_center().x - reason_width / 2.0,
			button.end.y + LINE_GAP / 2.0 + TEXT_SIZE)
		draw_text(reason, reason_baseline, TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, palette.error)
		drawn_reason = Rect2(reason_baseline - Vector2(0.0, TEXT_SIZE), Vector2(reason_width, TEXT_SIZE))
		drawn_reason_button = button


func draw_wireframe(outline: PackedVector2Array, box: Rect2) -> void:
	var bounds := outline_bounds(outline)
	var fit := box.size * PICTURE_SHARE * 2.0 / bounds.size
	var scale := minf(fit.x, fit.y)
	var points := PackedVector2Array()
	for point: Vector2 in outline:
		points.append(box.get_center() + (point - bounds.get_center()) * scale)
	points.append(points[0])
	terminal.draw_polyline(points, palette.ink, BORDER_WIDTH)


# The smallest box around an outline (a hull or flame).
static func outline_bounds(outline: PackedVector2Array) -> Rect2:
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point: Vector2 in outline:
		bounds = bounds.expand(point)
	return bounds


func draw_rating(rating: int, top_left: Vector2) -> void:
	for i in RATING_BLOCKS:
		var block := Rect2(top_left + Vector2(i * (BLOCK_SIZE.x + BLOCK_GAP), 0.0), BLOCK_SIZE)
		if i < rating:
			terminal.draw_rect(block, palette.ink)
		else:
			terminal.draw_rect(block, palette.dim_ink, false, LINE_WIDTH)


func draw_in_service_tag(top_left: Vector2) -> void:
	draw_tag(IN_SERVICE_TEXT, top_left, palette.ink)


# A tag straddling a box's top-right corner, in white: the NEWS tag on TRADE or a Workshop's MARKET.
func draw_corner_tag(text: String, box: Rect2) -> void:
	var tag_size := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE) + 2.0 * TAG_PADDING
	draw_tag(text, Vector2(box.end.x - tag_size.x - TAG_PADDING.x, box.position.y - tag_size.y / 2.0), palette.value)


# A filled tag with black text, such as IN SERVICE (green) or WRECKED (red).
func draw_tag(text: String, top_left: Vector2, color: Color) -> void:
	var text_size := FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE)
	terminal.draw_rect(Rect2(top_left, text_size + 2.0 * TAG_PADDING), color)
	draw_text(text, top_left + TAG_PADDING + Vector2(0, TEXT_SIZE), TEXT_SIZE, -1, HORIZONTAL_ALIGNMENT_LEFT, BLACK)


# The key hint of the screen showing.
func key_hint() -> String:
	if screen in TRADE_TABS and on_trade_tabs:
		return TRADE_TABS_HINT % TRADE_TAB_LABELS[screen]
	if screen == Screen.MARKET and market_screen.key_hint() != "":
		return market_screen.key_hint()
	return WORKSHOP_PAGE_HINT if in_workshop() and screen == Screen.SHIP_PAGE else KEY_HINTS[screen]


# Centred under the screen. Silkscreen has no arrow glyphs, so each arrow is drawn as a triangle.
func draw_key_hint(baseline_left: Vector2) -> void:
	var hint := key_hint()
	var width := 0.0
	for part in hint_parts(hint):
		width += HINT_ARROW_SIZE * 1.5 if part in ARROWS else text_width(part, HINT_SIZE)
	var x := baseline_left.x + (terminal.size.x - 2.0 * (MARGIN + PADDING) - width) / 2.0
	var mid_y := baseline_left.y - HINT_SIZE / 2.0
	var h := HINT_ARROW_SIZE / 2.0
	for part in hint_parts(hint):
		if not part in ARROWS:
			draw_text(part, Vector2(x, baseline_left.y), HINT_SIZE)
			x += text_width(part, HINT_SIZE)
			continue
		var c := Vector2(x + h, mid_y)
		var tip: Vector2 = {"←": Vector2.LEFT, "→": Vector2.RIGHT, "↑": Vector2.UP, "↓": Vector2.DOWN}[part]
		var side := tip.orthogonal()
		terminal.draw_colored_polygon(PackedVector2Array([c + tip * h, c - tip * h + side * h, c - tip * h - side * h]),
			palette.ink)
		x += HINT_ARROW_SIZE * 1.5


# A hint split into its arrows and the runs of text between them.
static func hint_parts(hint: String) -> PackedStringArray:
	var parts := PackedStringArray()
	var run := ""
	for character in hint:
		if character in ARROWS:
			if run != "":
				parts.append(run)
			parts.append(character)
			run = ""
		else:
			run += character
	if run != "":
		parts.append(run)
	return parts


# The house icon top right of the main screen, which opens the Title screen: inverted while selected.
func draw_house(area: Rect2) -> void:
	var box := Rect2(Vector2(area.end.x - HOUSE_SIZE.x, area.position.y), HOUSE_SIZE)
	var ink := palette.ink
	if house_selected:
		terminal.draw_rect(box, ink)
		ink = BLACK
	else:
		terminal.draw_rect(box, ink, false, LINE_WIDTH)
	var inset := box.grow(-10.0)
	var roof_y := inset.position.y + inset.size.y * 0.45
	var wall_left := inset.position.x + inset.size.x * 0.15
	var wall_right := inset.end.x - inset.size.x * 0.15
	terminal.draw_polyline(PackedVector2Array([Vector2(inset.position.x, roof_y), Vector2(inset.get_center().x, inset.position.y),
		Vector2(inset.end.x, roof_y)]), ink, LINE_WIDTH)
	terminal.draw_polyline(PackedVector2Array([Vector2(wall_left, roof_y - 2.0), Vector2(wall_left, inset.end.y),
		Vector2(wall_right, inset.end.y), Vector2(wall_right, roof_y - 2.0)]), ink, LINE_WIDTH)
	var door := Rect2(Vector2(inset.get_center().x - 4.0, inset.end.y - 12.0), Vector2(8.0, 12.0))
	terminal.draw_rect(door, ink)


func version_text() -> String:
	return VERSION_PREFIX + GameVersion.VERSION


func popup_text() -> String:
	match popup:
		PopupKind.CONFIRM:
			return question % question_price if question_price != "" else question
		PopupKind.ENTER_OFFICE:
			return ENTER_OFFICE_TEXT
		PopupKind.ENTER_WORKSHOP:
			return ENTER_WORKSHOP_TEXT
		PopupKind.FINISH_TEST_FLIGHT:
			return FINISH_TEST_FLIGHT_TEXT
		PopupKind.REMOVE_CONTRACT:
			return REMOVE_CONTRACT_TEXT
		PopupKind.CANCEL_MISSION:
			return CANCEL_MISSION_TEXT
	return ARE_YOU_SURE_TEXT


# A CONFIRM popup's red warning, or "".
func popup_warning() -> String:
	return question_warning if popup == PopupKind.CONFIRM else ""


func draw_popup(view: Rect2) -> void:
	var text := popup_text()
	var warning := popup_warning()
	var size := Vector2(maxf(POPUP_SIZE.x, maxf(text_width(text, STAT_SIZE), text_width(warning, TEXT_SIZE))
		+ 2.0 * PADDING), POPUP_SIZE.y)
	var box := Rect2(view.get_center() - size / 2.0, size)
	terminal.draw_rect(box, BLACK)
	terminal.draw_rect(box, palette.ink, false, BORDER_WIDTH)
	# The question green and its price white, centred together.
	var parts := PackedStringArray([text])
	if popup == PopupKind.CONFIRM and question_price != "":
		parts = question.split("%s")
		parts.insert(1, question_price)
	var text_x := box.get_center().x - text_width(text, STAT_SIZE) / 2.0
	for i in parts.size():
		draw_text(parts[i], Vector2(text_x, box.position.y + PADDING + STAT_SIZE), STAT_SIZE, -1.0,
			HORIZONTAL_ALIGNMENT_LEFT, palette.value if parts.size() > 1 and i == 1 else palette.ink)
		text_x += text_width(parts[i], STAT_SIZE)
	if warning != "":
		draw_text(warning, Vector2(box.position.x, box.position.y + PADDING + STAT_SIZE + LINE_GAP + TEXT_SIZE),
			TEXT_SIZE, box.size.x, HORIZONTAL_ALIGNMENT_CENTER, palette.error)
	var buttons_width := POPUP_BUTTON_SIZE.x * 2.0 + POPUP_BUTTON_GAP
	var button_y := box.end.y - PADDING - POPUP_BUTTON_SIZE.y
	var x := box.get_center().x - buttons_width / 2.0
	for choice: Choice in [Choice.YES, Choice.NO]:
		var button := Rect2(Vector2(x, button_y), POPUP_BUTTON_SIZE)
		var selected := choice == selected_button
		if selected:
			terminal.draw_rect(button, palette.ink)
		else:
			terminal.draw_rect(button, palette.ink, false, LINE_WIDTH)
		var label := "YES" if choice == Choice.YES else "NO"
		draw_text(label, Vector2(button.position.x, button.get_center().y + TEXT_SIZE / 2.0), TEXT_SIZE,
			button.size.x, HORIZONTAL_ALIGNMENT_CENTER, BLACK if selected else palette.ink)
		x += POPUP_BUTTON_SIZE.x + POPUP_BUTTON_GAP


func draw_scanlines(view: Rect2) -> void:
	var y := 0.0
	while y < view.size.y:
		terminal.draw_line(Vector2(0.0, y), Vector2(view.size.x, y), SCANLINE_COLOR, 1.0)
		y += SCANLINE_SPACING


func draw_text(text: String, baseline: Vector2, font_size: int, width := -1.0,
		alignment := HORIZONTAL_ALIGNMENT_LEFT, color := PALETTE_INK) -> void:
	terminal.draw_string(FONT, baseline, text, alignment, width, font_size, palette.ink if color == PALETTE_INK else color)


# A label and its value after it on one line, green and white unless given (Office-only screens).
func draw_label_value(label: String, value: String, baseline: Vector2, font_size: int, width := -1.0,
		label_color := GREEN, value_color := WHITE) -> void:
	var spaced := label + " "
	draw_text(spaced, baseline, font_size, width, HORIZONTAL_ALIGNMENT_LEFT, label_color)
	var label_width := text_width(spaced, font_size)
	draw_text(value, baseline + Vector2(label_width, 0.0), font_size, width - label_width if width >= 0.0 else -1.0,
		HORIZONTAL_ALIGNMENT_LEFT, value_color)


func text_width(text: String, font_size: int) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
