extends "res://tests/scene_test.gd"
# Market events: an entry from the Event pool pushes particular Commodities at particular Places up or
# down, rising over 2 minutes, holding at its peak for 6 to 10, then fading back over 8, in world time
# (stopped while the Office shows). Read on the Market screens, as a player reads them.

const WATER_ROW := 0
const ORE_ROW := 1
const FOOD_ROW := 2
const ALLOYS_ROW := 3
const MEDICINE_ROW := 4


func test_an_event_rises_to_its_peak_over_two_minutes() -> void:
	await open_workshop_market(Location.MINE)
	market().fire_named("CAVE-IN AT THE MINE")
	# The Mine produces Ore: 1 200 × 0.7 = 840, asked at × 1.05 = €882 before the event moves it.
	check_near(shown_ask(ORE_ROW), 882, 1, "the event should start at ×1")
	await seconds(60.0)
	flatten_market()
	# Halfway up from ×1 to ×3: ×2, 840 × 2 × 1.05.
	check_near(shown_ask(ORE_ROW), 1764, 2, "a minute in, Ore at the Mine should be halfway to its ×3 peak")
	await seconds(60.0)
	flatten_market()
	check_near(shown_ask(ORE_ROW), 2646, 2, "two minutes in, Ore at the Mine should be at its ×3 peak (840 × 3 × 1.05)")
	# The Mine needs Medicine: 6 600 × 1.3 × 2.5 × 1.05.
	check_near(shown_ask(MEDICINE_ROW), 22523, 2, "Medicine at the Mine should be at its ×2.5 peak")


func test_an_event_holds_its_peak_six_to_ten_minutes_then_fades_back_over_eight_and_ends() -> void:
	await open_workshop_market(Location.VALLEY)
	market().fire_named("BUMPER HARVEST IN THE VALLEY")
	# Food in the Valley (produced): 2 400 × 0.7 × 0.5 × 1.05 = €882 at the peak, €1 764 at ×1.
	await seconds(2 * 60.0 + 6 * 60.0 - 1.0)
	flatten_market()
	check_near(shown_ask(FOOD_ROW), 882, 1, "the peak should hold for at least 6 minutes")
	# The fade starts somewhere up to 10 minutes into the hold.
	var held := 6 * 60.0 - 1.0
	while shown_ask(FOOD_ROW) <= 883 and held < 10 * 60.0 + 2.0:
		await seconds(1.0)
		held += 1.0
		flatten_market()
	check(held >= 6 * 60.0 and held <= 10 * 60.0 + 1.0, "the peak should hold 6 to 10 minutes, held %d s" % held)
	await seconds(4 * 60.0)
	flatten_market()
	# Halfway back from ×0.5 to ×1: ×0.75, 1 680 × 0.75 × 1.05 = €1 323.
	check_near(shown_ask(FOOD_ROW), 1323, 4, "4 minutes into the fade the price should be halfway back")
	await seconds(4 * 60.0 + 1.0)
	flatten_market()
	check(shown_ask(FOOD_ROW) == 1764, "after an 8-minute fade the price should be back at €1 764, shows €%d" % shown_ask(FOOD_ROW))
	check(market().event_headlines().is_empty(), "the event should have ended, under way %s" % market().event_headlines())


func test_an_event_keeps_its_price_within_three_tenths_and_five_times_its_base() -> void:
	await open_workshop_market(Location.MINE)
	market().fire_named("FEVER AT THE MINE")
	market().fire_named("ICE SEAM STRUCK AT THE MINE")
	await seconds(2 * 60.0)
	flatten_market()
	# Medicine at the Mine: 6 600 × 1.3 × 4 is past 5 × 6 600 = 33 000, asked at × 1.05.
	check_near(shown_ask(MEDICINE_ROW), 34650, 1, "Medicine at the Mine should stop at 5× its base")
	# Water at the Mine: 900 × 0.7 × 0.4 is under 0.3 × 900 = 270, asked at × 1.05.
	check_near(shown_ask(WATER_ROW), 284, 1, "Water at the Mine should stop at 0.3× its base")


func test_an_event_stands_still_while_the_office_shows() -> void:
	check(office().showing, "a New career should open on the Office")
	market().fire_named("SMELTER OVERPRODUCTION")
	await open_trade()
	await seconds(60.0)
	# Alloys at the station (produced): 3 000 × 0.7 × 1.05.
	check(shown_ask(ALLOYS_ROW) == 2205, "no event should move while the Office shows, Alloys ask €%d" % shown_ask(ALLOYS_ROW))
	await choose_ship()
	await seconds(60.0)
	await press(&"office")
	await wait_for_terminal()
	await open_trade()
	flatten_market()
	# A minute of flying: halfway from ×1 to ×0.5, 2 100 × 0.75 × 1.05 = €1 654.
	check_near(shown_ask(ALLOYS_ROW), 1654, 15, "a minute in the world should take Alloys halfway down")


func test_the_draw_skips_entries_moving_a_busy_pair_and_never_repeats_the_last_entry() -> void:
	market().reseed(5)
	market().fire_named("RICH VEIN AT THE MINE")
	var busy := EventPool.named("RICH VEIN AT THE MINE").pairs()
	var last: EventPool.Entry = null
	for i in 40:
		var drawn := market().fire_next()
		check(drawn != null, "draw %d should find an entry" % i)
		if drawn == null:
			return
		check(drawn.drawable(), "the draw should never pick a Follow-up-only entry, picked %s" % drawn.headline)
		check(drawn != last, "the draw should never pick %s twice in a row" % drawn.headline)
		for at in drawn.pairs():
			check(not at in busy, "%s moves a pair an event under way already moves" % drawn.headline)
		busy.append_array(drawn.pairs())
		last = drawn
	check(market().event_headlines().size() == 41, "every draw should start an event, under way %s" % market().event_headlines())
	var moving := Array(market().event_headlines()).filter(
		func(headline: String) -> bool: return not EventPool.named(headline).is_rumour())
	check(moving.size() >= 6, "the draws should have moved prices with several events, only %s" % [moving])


func test_the_tester_panel_next_market_event_row_fires_a_draw_at_once() -> void:
	await choose_ship()
	await choose_tester_option("NEXT MARKET EVENT")
	var headlines := market().event_headlines()
	check(headlines.size() == 1, "NEXT MARKET EVENT should start one event, under way %s" % headlines)
	if headlines.size() == 1:
		var entry := EventPool.named(headlines[0])
		check(entry != null and entry.drawable(), "it should be a drawable entry, got %s" % headlines[0])
	check(tester().available("NEXT MARKET EVENT"), "the row should always be available")
	await press(&"ui_accept")
	headlines = market().event_headlines()
	check(headlines.size() == 2 and headlines[0] != headlines[1], "pressing it again should draw a different entry, under way %s" % headlines)
	await close_tester_panel()


func test_continue_brings_back_an_event_mid_rise_and_the_last_entry_drawn() -> void:
	market().reseed(9)
	market().fire_named("CAVE-IN AT THE MINE")
	var drawn := market().fire_next()
	await choose_ship()
	await seconds(60.0)
	# Docking at the station writes the Career with the market as it is.
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	flatten_market()
	market().changed.emit()
	await open_trade()
	var asks := trade().rows()
	var headlines := market().event_headlines()
	await frames(1)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(market().event_headlines() == headlines, "CONTINUE should bring back the events under way %s, got %s"
		% [headlines, market().event_headlines()])
	await open_trade()
	check(trade().rows() == asks, "CONTINUE should bring back the station's prices with the events in them")
	check(market().last_drawn == drawn, "CONTINUE should bring back the last entry drawn, %s" % drawn.headline)
	await open_workshop_market(Location.MINE)
	await seconds(60.0)
	flatten_market()
	check_near(shown_ask(ORE_ROW), 2646, 2, "the cave-in should carry on its rise to its ×3 peak after CONTINUE")


func test_a_version_4_save_loads_with_no_events() -> void:
	await plant_save(JSON.stringify({"version": 4, "economy": {"balance": 31000}}))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().balance == 31000, "a version 4 save should load, balance %d" % economy().balance)
	check(market().event_headlines().is_empty(), "no event should be under way, got %s" % market().event_headlines())
	check(market().last_drawn == null, "no entry should have been drawn")
	market().changed.emit()
	await frames(2)
	check(int(read_save().version) == CareerSave.VERSION, "the Career should be saved as the current version, got %s" % read_save().version)


# What the Market screen shows a row asking, in euros.
func shown_ask(row: int) -> int:
	return int(trade().rows()[row][2].replace("€", "").replace(" ", ""))


# Lands the ship in service on that location's pad, enters the Workshop and opens its MARKET.
func open_workshop_market(at: Location) -> void:
	if office().showing:
		await choose_ship()
	if clock().location != at:
		clock().move_to(at)
	await land_on_pad()
	await enter_workshop()
	await press(&"ui_down")
	await press(&"ui_down")
	check(hangar_screen().action == HangarScreen.Action.MARKET, "Down twice from FUEL should reach MARKET")
	await press(&"ui_accept")
	check(office().screen == Office.Screen.MARKET, "MARKET should open the Workshop's Market")
