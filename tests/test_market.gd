extends "res://tests/scene_test.gd"
# The station's TRADE tile, its MARKET and OFFERS tabs, and the Market's Commodity list.


func test_the_trade_tile_opens_the_market_tab_listing_six_commodities_at_station_prices() -> void:
	check(office().tile_labels() == PackedStringArray(["SHIPYARD", "HANGAR", "TRADE", "BANK ACCOUNT"]),
		"the third tile should read TRADE, tiles %s" % office().tile_labels())
	await open_trade()
	check(office().screen == Office.Screen.MARKET, "TRADE should open on the MARKET tab")
	check(office().header_text() == "ORBITAL FREIGHT CO. // TRADE", "the header should read TRADE, got %s" % office().header_text())
	# The station: Consumer of Water, Ore and Electronics (×1.3), Producer of Alloys (×0.7), neutral
	# otherwise; asks ×1.05 and pays ×0.95 of that, in whole euros, halves rounded up.
	var expected: Array[PackedStringArray] = [
		PackedStringArray(["WATER", "", "€1 229", "€1 112", "0"]),
		PackedStringArray(["ORE", "", "€1 638", "€1 482", "0"]),
		PackedStringArray(["FOOD", "DELICATE", "€2 520", "€2 280", "0"]),
		PackedStringArray(["ALLOYS", "", "€2 205", "€1 995", "0"]),
		PackedStringArray(["MEDICINE", "FRAGILE", "€6 930", "€6 270", "0"]),
		PackedStringArray(["ELECTRONICS", "FRAGILE", "€10 238", "€9 263", "0"]),
	]
	check(trade().rows() == expected, "the Market should list the six Commodities at station prices, got %s" % [trade().rows()])


func test_the_selected_row_is_inverted_and_its_fragility_tag_turns_black_with_coloured_text() -> void:
	await open_trade()
	check(trade().selected_row() == 0, "the Market should open with its top row selected")
	check(trade().tag_colors(4) == [Office.RED, Office.BLACK], "an unselected FRAGILE tag should be red with black text")
	check(trade().tag_colors(2) == [Office.WHITE, Office.BLACK], "an unselected DELICATE tag should be white with black text")
	for i in 4:
		await press(&"ui_down")
	check(trade().selected_row() == 4, "Down should walk to MEDICINE, got row %d" % trade().selected_row())
	check(trade().tag_colors(4) == [Office.BLACK, Office.RED], "the selected row's FRAGILE tag should be black with red text")
	for i in 3:
		await press(&"ui_down")
	check(trade().selected_row() == 5, "Down should stop on the last row, got %d" % trade().selected_row())


func test_up_from_the_top_row_reaches_the_tabs_left_and_right_switch_them_down_returns() -> void:
	await open_trade()
	await press(&"ui_down")
	await press(&"ui_up")
	check(not office().on_trade_tabs, "Up from the second row should only move up a row")
	await press(&"ui_up")
	check(office().on_trade_tabs, "Up from the top row should reach the tabs")
	await press(&"ui_right")
	check(office().screen == Office.Screen.TRANSPORT_OFFERS and office().on_trade_tabs,
		"Right on the tabs should switch to OFFERS, keeping the cursor on the tabs")
	check(office().header_text() == "ORBITAL FREIGHT CO. // TRADE", "OFFERS should stay under TRADE")
	await press(&"ui_left")
	check(office().screen == Office.Screen.MARKET, "Left on the tabs should switch back to MARKET")
	await press(&"ui_down")
	check(not office().on_trade_tabs and trade().selected_row() == 0, "Down should return into the Market's top row")
	await press(&"ui_cancel")
	check(office().screen == Office.Screen.MAIN and office().selected_tile() == "TRADE",
		"Escape on the Market should leave to the main screen with TRADE selected")


func test_the_offers_tab_reaches_back_to_the_tabs_from_either_column_and_escape_leaves() -> void:
	await open_transport_offers()
	check(office().screen == Office.Screen.TRANSPORT_OFFERS and not office().on_trade_tabs, "the offer list should have the cursor")
	await press(&"ui_up")
	check(office().on_trade_tabs, "Up from the top offer should reach the tabs")
	await press(&"ui_down")
	await press(&"ui_right")
	check(offers().focus == TransportOffersScreen.Column.CONTRACTS, "Right should still move to the Contracts column")
	for i in TransportOffersScreen.MissionRow.size():
		await press(&"ui_up")
	check(not office().on_trade_tabs, "Up through the mission rows should stay in the column")
	await press(&"ui_up")
	check(office().on_trade_tabs, "Up from the Contracts column's top row should reach the tabs")
	await press(&"ui_cancel")
	check(office().screen == Office.Screen.MAIN, "Escape on the tabs should leave to the main screen")


func test_prices_follow_role_wander_and_saturation_clamped_to_a_band_around_the_base() -> void:
	check(market().process_mode == Node.PROCESS_MODE_INHERIT, "the Market should stop when the tree pauses")
	check(market().role(Location.MINE, Commodity.WATER) == Commodity.Role.PRODUCER, "the Mine should produce Water")
	check(market().role(Location.VALLEY, Commodity.ELECTRONICS) == Commodity.Role.CONSUMER, "the Valley should need Electronics")
	check(market().role(Location.METROPOLIS, Commodity.ORE) == Commodity.Role.NEUTRAL, "the Metropolis should be neutral on Ore")
	check([market().ask(Location.MINE, Commodity.WATER), market().pay(Location.MINE, Commodity.WATER)] == [662, 599],
		"the Mine should ask €662 and pay €599 for Water (900 × 0.7)")
	market().set_wander(Location.MINE, Commodity.WATER, 1.1)
	market().set_saturation(Location.MINE, Commodity.WATER, 1.2)
	check([market().ask(Location.MINE, Commodity.WATER), market().pay(Location.MINE, Commodity.WATER)] == [873, 790],
		"wander and saturation should multiply the middle price (900 × 0.7 × 1.1 × 1.2 = 831.6)")
	market().set_wander(Location.METROPOLIS, Commodity.ELECTRONICS, 0.1)
	check(market().pay(Location.METROPOLIS, Commodity.ELECTRONICS) == 2138,
		"a middle price below 0.3× base should stop there (2 250 × 0.95)")
	market().set_wander(Market.STATION, Commodity.ELECTRONICS, 10.0)
	await open_trade()
	check(trade().rows()[5][2] == "€39 375", "a middle price above 5× base should stop there (37 500 × 1.05), got %s" % trade().rows()[5][2])


func open_trade() -> void:
	await open_tile(2)
