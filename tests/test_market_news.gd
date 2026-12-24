extends "res://tests/scene_test.gd"
# News: every Market event's start is announced on both Market screens' NEWS panel, as its headline
# and which way prices are heading where (never by how much), with its age. A NEWS tag on the
# station's TRADE tile and the Workshop's MARKET button marks News the pilot hasn't read yet.

const ORE_ROW := 1
const MINE_LINE := 2


func test_an_event_start_shows_its_headline_and_direction_line_on_the_news_panel() -> void:
	await open_trade()
	check(trade().news_lines().is_empty(), "a New career should have no News, shows %s" % [trade().news_lines()])
	market().fire_named("CAVE-IN AT THE MINE")
	check(trade().news_lines() == [PackedStringArray(["CAVE-IN AT THE MINE",
		"ORE AND MEDICINE PRICES RISING AT THE MINE", "0 H AGO"])],
		"the cave-in should be News with its direction line, shows %s" % [trade().news_lines()])


func test_direction_lines_group_commodities_by_direction_and_place() -> void:
	await open_trade()
	var expected := {
		"SOLAR STORM": "ELECTRONICS PRICES RISING EVERYWHERE",
		"SUPPLY FREIGHTER AT THE STATION": "FOOD AND WATER PRICES FALLING AT THE STATION",
		"VALLEY IRRIGATION PROJECT": "ALLOYS AND ELECTRONICS PRICES RISING IN THE VALLEY",
		"STATION SMELTER BREAKDOWN": "ALLOYS PRICES RISING AT THE STATION, ORE PRICES FALLING AT THE STATION",
		"NEW FAB LINE IN METROPOLIS": "ELECTRONICS PRICES FALLING IN METROPOLIS",
	}
	for headline: String in expected:
		market().fire_named(headline)
		var newest := trade().news_lines()[0]
		check(newest[0] == headline and newest[1] == expected[headline],
			"%s should read %s, shows %s" % [headline, expected[headline], newest])


func test_a_rumour_has_no_direction_line() -> void:
	await open_trade()
	market().fire_named("MINERS REPORT TREMORS")
	check(trade().news_lines() == [PackedStringArray(["MINERS REPORT TREMORS", "", "0 H AGO"])],
		"a Rumour should be News without a direction line, shows %s" % [trade().news_lines()])


func test_the_panel_shows_the_newest_item_large_and_the_two_before_it_dim() -> void:
	await open_trade()
	for headline in ["RICH VEIN AT THE MINE", "BUMPER HARVEST IN THE VALLEY", "SMELTER OVERPRODUCTION",
			"FAB WORKERS THREATEN STRIKE"]:
		market().fire_named(headline)
	check(trade().news_lines() == [
		PackedStringArray(["FAB WORKERS THREATEN STRIKE", "", "0 H AGO"]),
		PackedStringArray(["SMELTER OVERPRODUCTION", "0 H AGO"]),
		PackedStringArray(["BUMPER HARVEST IN THE VALLEY", "0 H AGO"]),
	], "the panel should show the newest item whole and the two before it, shows %s" % [trade().news_lines()])


func test_news_ages_like_last_seen_prices_and_an_event_ending_adds_none() -> void:
	await choose_ship()
	market().fire_named("BUMPER HARVEST IN THE VALLEY")
	# 61 s of world time: 2 in-game hours (one per Market.HOUR_SECONDS).
	await seconds(61.0)
	market().fire_named("RICH VEIN AT THE MINE")
	# The harvest's longest run: 2 min rise, 10 min hold, 8 min fade; then past a day.
	await seconds(20 * 60.0 + 1.0)
	await press(&"office")
	await wait_for_terminal()
	await open_trade()
	var lines := trade().news_lines()
	check(lines.size() == 2, "the events ending should add no News, shows %s" % [lines])
	if lines.size() == 2:
		check(lines[0][0] == "RICH VEIN AT THE MINE" and lines[0][2] == "1 D AGO",
			"the newest item should read 1 D AGO, shows %s" % lines[0])
		check(lines[1] == PackedStringArray(["BUMPER HARVEST IN THE VALLEY", "1 D AGO"]),
			"the one before should read 1 D AGO, shows %s" % lines[1])


func test_news_keeps_the_last_eight_items_newest_first() -> void:
	var headlines := ["RICH VEIN AT THE MINE", "BUMPER HARVEST IN THE VALLEY", "SMELTER OVERPRODUCTION",
		"FAB WORKERS THREATEN STRIKE", "ICE SEAM STRUCK AT THE MINE", "NEW FAB LINE IN METROPOLIS",
		"VALLEY IRRIGATION PROJECT", "MEDICAL SHIPMENT REACHES THE MINE", "SOLAR STORM", "MINERS REPORT TREMORS"]
	for headline: String in headlines:
		market().fire_named(headline)
	var kept := market().news_headlines()
	headlines.reverse()
	check(kept == PackedStringArray(headlines.slice(0, 8)), "the last 8 items should be kept newest first, kept %s" % kept)


func test_news_never_refreshes_last_seen_prices() -> void:
	await choose_ship()
	# 91 s at the station: the Mine's board 3 in-game hours old.
	await seconds(91.0)
	market().fire_named("CAVE-IN AT THE MINE")
	await press(&"office")
	await wait_for_terminal()
	await open_trade()
	var mine := trade().place_lines(ORE_ROW)[MINE_LINE]
	check(mine[0] == "MINE" and mine[4] == "3 H AGO", "News of the Mine should leave its prices 3 H AGO, shows %s" % mine)


func test_the_trade_tile_tags_unseen_news_until_trade_opens() -> void:
	check(office().tile_tags() == PackedStringArray(["", "", "", ""]), "a New career should tag no tile")
	market().fire_named("SMELTER OVERPRODUCTION")
	check(office().tile_tags() == PackedStringArray(["", "", "NEWS", ""]),
		"News should tag TRADE, tags %s" % office().tile_tags())
	await open_trade()
	await back_to_main()
	check(office().tile_tags()[2] == "", "opening TRADE should clear its NEWS tag")


func test_the_workshop_market_button_tags_unseen_news_until_its_market_opens() -> void:
	await choose_ship()
	clock().move_to(Location.MINE)
	await land_on_pad()
	await enter_workshop()
	check(hangar_screen().tags() == PackedStringArray(["", "", ""]), "the Workshop should tag nothing without News")
	market().fire_named("CAVE-IN AT THE MINE")
	check(hangar_screen().tags() == PackedStringArray(["", "", "NEWS"]),
		"News should tag the Workshop's MARKET, tags %s" % hangar_screen().tags())
	await press(&"ui_down")
	await press(&"ui_down")
	await press(&"ui_accept")
	check(office().screen == Office.Screen.MARKET, "MARKET should open the Workshop's Market")
	check(trade().news_lines()[0][0] == "CAVE-IN AT THE MINE", "the Workshop's Market should show the News")
	await press(&"ui_cancel")
	check(hangar_screen().tags()[2] == "", "opening MARKET should clear its NEWS tag")
	check(office().tile_tags()[2] == "", "opening a Workshop's Market should clear TRADE's NEWS tag too")


func test_continue_brings_back_the_news_and_its_unseen_tag() -> void:
	market().fire_named("SMELTER OVERPRODUCTION")
	market().fire_named("MINERS REPORT TREMORS")
	await frames(2)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().tile_tags()[2] == "NEWS", "CONTINUE should bring back the unseen NEWS tag")
	await open_trade()
	check(trade().news_lines() == [PackedStringArray(["MINERS REPORT TREMORS", "", "0 H AGO"]),
		PackedStringArray(["SMELTER OVERPRODUCTION", "0 H AGO"])],
		"CONTINUE should bring back the News, shows %s" % [trade().news_lines()])
	await frames(2)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().tile_tags()[2] == "", "News read before closing should stay read after CONTINUE")


func test_a_version_4_save_loads_with_no_news() -> void:
	await plant_save(JSON.stringify({"version": 4, "economy": {"balance": 31000}}))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().tile_tags()[2] == "", "a version 4 save should tag no News")
	await open_trade()
	check(trade().news_lines().is_empty(), "a version 4 save should load with no News, shows %s" % [trade().news_lines()])
