extends "res://tests/scene_test.gd"
# Every pad's Workshop has a MARKET: the same Market screen as the station's, in orange and without
# tabs, priced at that pad, its deals moving only that pad's prices and naming it in the Bank account.

const WATER_ROW := 0
const ORE_ROW := 1
const FOOD_ROW := 2


func test_the_ship_page_shows_market_under_fuel_and_repair_opening_the_orange_market_without_tabs() -> void:
	await open_workshop_market(Location.MINE)
	check(office().screen == Office.Screen.MARKET, "MARKET should open the Market, screen %s" % office().screen)
	check(office().header_text() == "MINE PAD // WORKSHOP // MARKET", "the header, got %s" % office().header_text())
	check(office().palette == TerminalPalette.WORKSHOP, "the Workshop's Market should be orange")
	await press(&"ui_up")
	check(not office().on_trade_tabs, "a Workshop's Market has no tabs for Up to reach")
	check(office().key_hint() == "UP DOWN MOVE   RETURN OPEN   ESC BACK", "got hint %s" % office().key_hint())
	await press(&"ui_cancel")
	check(office().showing and office().screen == Office.Screen.SHIP_PAGE, "Escape should go back to the Ship page")
	check(hangar_screen().action == HangarScreen.Action.MARKET, "the cursor should be back on MARKET")
	check(office().header_text() == "MINE PAD // WORKSHOP", "the header, got %s" % office().header_text())
	check(lander().held, "the ship should stay held while the Workshop shows")


func test_each_pad_shows_its_own_prices_from_its_roles() -> void:
	await open_workshop_market(Location.MINE)
	# The Mine produces Water: 900 × 0.7 = 630, asked at × 1.05 and paid at × 0.95.
	var water := trade().rows()[WATER_ROW]
	check(water[2] == "€662" and water[3] == "€599", "Mine Water should ask €662 and pay €599, got %s" % [water])
	# The Mine needs Food: 2 400 × 1.3 = 3 120.
	var food := trade().rows()[FOOD_ROW]
	check(food[2] == "€3 276" and food[3] == "€2 964", "Mine Food should ask €3 276 and pay €2 964, got %s" % [food])
	await start_over()
	await open_workshop_market(Location.VALLEY)
	# The Valley produces Food: 2 400 × 0.7 = 1 680.
	food = trade().rows()[FOOD_ROW]
	check(food[2] == "€1 764" and food[3] == "€1 596", "Valley Food should ask €1 764 and pay €1 596, got %s" % [food])


func test_a_sale_on_a_pad_moves_only_that_pads_prices_and_names_it_in_the_bank_account() -> void:
	hangar().load_goods(hangar().in_service, Commodity.ORE, 12)
	var station_ore := market().ask(Market.STATION, Commodity.ORE)
	var valley_ore := market().ask(Location.VALLEY, Commodity.ORE)
	await open_workshop_market(Location.MINE)
	await walk_to_row(ORE_ROW)
	await press(&"ui_accept")
	await press(&"ui_down")
	for i in 12:
		await press(&"ui_left")
	check(trade().crates_text() == "< SELL -12 >", "got %s" % trade().crates_text())
	await press(&"ui_accept")
	check(office().popup_text().begins_with("SELL 12 ORE FOR "), "the confirm, got %s" % office().popup_text())
	await press(&"ui_accept")
	check(trade().aboard_text() == "ABOARD 0", "the Ore should be sold, got %s" % trade().aboard_text())
	# The Mine produces Ore: 1 200 × 0.7 = 840, paid at × 0.95 = €798 before the sale pushed it down.
	check(trade().rows()[ORE_ROW][3] != "€798", "the Mine's Ore price should have moved, got %s" % trade().rows()[ORE_ROW][3])
	check(market().ask(Market.STATION, Commodity.ORE) == station_ore, "the station's Ore price shouldn't move")
	check(market().ask(Location.VALLEY, Commodity.ORE) == valley_ore, "the Valley's Ore price shouldn't move")
	var line := economy().transactions[0].label()
	check(line == "GOODS  MINE  SELL 12 ORE", "the Bank account line should name the Mine, got %s" % line)


func test_trading_works_while_unloading_on_the_pad() -> void:
	await start_loading([known_offer(1, 0.0)])
	for i in roundi(10.0 * PHYSICS_FPS):
		if economy().phase != Economy.Phase.LOADING:
			break
		await frames(1)
	await open_workshop_market(Location.VALLEY)
	check(economy().phase == Economy.Phase.UNLOADING, "the ship should still be unloading")
	await walk_to_row(FOOD_ROW)
	await press(&"ui_accept")
	await press(&"ui_down")
	await press(&"ui_right")
	await press(&"ui_accept")
	check(office().popup_text() == "BUY 1 FOOD FOR €1 764?", "the confirm, got %s" % office().popup_text())
	await press(&"ui_accept")
	check(economy().phase == Economy.Phase.UNLOADING, "the deal should be done during unloading")
	check(trade().aboard_text() == "ABOARD 1", "the Crate should be aboard, got %s" % trade().aboard_text())


# Lands the ship in service (a Sparrow unless one's chosen) on that location's pad, enters the
# Workshop and opens its MARKET.
func test_the_workshop_list_scrolls_in_the_whole_body_it_draws_in_not_the_trade_tabs_area() -> void:
	# The game's own 648 px high window: the body is 440 px, the list's view 370 px in a Workshop (no
	# tabs) and 332 px under the station's TRADE tabs. With Water and Ore open (28 + 8 × 30 + 6 = 274
	# px each), Ore's control keeps Ore's whole row in view: its bottom at 548 px, so the list
	# scrolls 548 − 370 = 178 px in a Workshop and 548 − 332 = 216 px at the station.
	var window := tree.root.size
	tree.root.size = Vector2i(1152, 648)
	await frames(1)
	await open_trade()
	await open_water_and_ore_control()
	check_near(trade().list.scroll, 216.0, 0.5, "under the station's tabs the list should scroll")
	await start_over()
	await open_workshop_market(Location.MINE)
	await open_water_and_ore_control()
	check_near(trade().list.scroll, 178.0, 0.5, "the Workshop's list has the whole body: it should scroll only")
	tree.root.size = window


# On the Market's top row: opens Water, then Ore, and moves to Ore's Crates control.
func open_water_and_ore_control() -> void:
	await press(&"ui_accept")
	await press(&"ui_down")
	await press(&"ui_down")
	await press(&"ui_accept")
	await frames(30)
	await press(&"ui_down")
	await frames(5)
	check(trade().open_rows() == [WATER_ROW, ORE_ROW] and trade().on_control() and trade().selected_row() == ORE_ROW,
		"Water and Ore should be open with the cursor on Ore's control")


func open_workshop_market(at: Location) -> void:
	if office().showing:
		await choose_ship()
	if clock().location != at:
		clock().move_to(at)
	await land_on_pad()
	await enter_workshop()
	check(hangar_screen().actions() == PackedStringArray(["FUEL", "REPAIR €0", "MARKET"]),
		"the Workshop's page should list MARKET under FUEL and REPAIR, shows %s" % hangar_screen().actions())
	# The page opens on FUEL: MARKET is two Downs below it.
	await press(&"ui_down")
	await press(&"ui_down")
	check(hangar_screen().action == HangarScreen.Action.MARKET, "Down twice from FUEL should reach MARKET")
	await press(&"ui_accept")


func walk_to_row(index: int) -> void:
	for i in index:
		await press(&"ui_down")
	check(trade().selected_row() == index, "Down should reach row %d" % index)
