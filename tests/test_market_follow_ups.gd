extends "res://tests/scene_test.gd"
# Rumours and Follow-ups: an event may lead to a Follow-up, rolled once its delay from the event's
# start is up, apart from the event timer. A Follow-up on a pair its parent still moves takes over
# from the price there, without a jump; one on a pair an unrelated event holds is skipped. A Rumour
# moves no prices, and a Follow-up that doesn't fire is never News. Read on the Market screens.
#
# Chances are placeholders, so each test sets the one it rolls to a sure 1 or a sure 0
# (`set_chance()`) and puts it back at its end (`restore_chances()`).

const WATER_ROW := 0
const ORE_ROW := 1
const MEDICINE_ROW := 4

# The chances a test changed, by the headline of the entry they lead from.
var changed_chances := {}


func test_every_follow_up_names_an_entry_of_the_event_pool() -> void:
	for entry in EventPool.ALL:
		if entry.follow_up:
			check(EventPool.named(entry.follow_up.entry) != null,
				"%s should lead to an entry of the Event pool, names %s" % [entry.headline, entry.follow_up.entry])


func test_a_follow_up_fires_once_its_delay_from_its_parents_start_is_up() -> void:
	set_chance("MINERS REPORT TREMORS", 1.0)
	await open_workshop_market(Location.MINE)
	market().fire_named("MINERS REPORT TREMORS")
	var draw := market().next_draw
	await seconds(4 * 60.0 - 1.0)
	flatten_market()
	check(market().news_headlines() == PackedStringArray(["MINERS REPORT TREMORS"]),
		"the cave-in should wait for its 4 minutes, News %s" % market().news_headlines())
	# The Mine produces Ore: 1 200 × 0.7 × 1.05 = €882, unmoved by the Rumour.
	check(shown_ask(ORE_ROW) == 882, "a Rumour should move no prices, Ore asks €%d" % shown_ask(ORE_ROW))
	await seconds(2.0)
	check(trade().news_lines()[0] == PackedStringArray(["CAVE-IN AT THE MINE",
		"ORE AND MEDICINE PRICES RISING AT THE MINE", "0 H AGO"]),
		"4 minutes after the tremors, the cave-in should be News, shows %s" % [trade().news_lines()])
	await seconds(2 * 60.0)
	flatten_market()
	check_near(shown_ask(ORE_ROW), 2646, 2, "the cave-in should take Ore at the Mine to its ×3 peak (882 × 3)")
	check(market().next_draw == draw, "a Follow-up should leave the event timer alone")
	restore_chances()


func test_a_follow_up_that_fails_its_roll_is_never_news() -> void:
	set_chance("MINERS REPORT TREMORS", 0.0)
	await open_workshop_market(Location.MINE)
	market().fire_named("MINERS REPORT TREMORS")
	await seconds(6 * 60.0)
	flatten_market()
	check(market().news_headlines() == PackedStringArray(["MINERS REPORT TREMORS"]),
		"a Rumour that comes to nothing should get no further News, got %s" % market().news_headlines())
	check(shown_ask(ORE_ROW) == 882, "no cave-in should move Ore at the Mine, asks €%d" % shown_ask(ORE_ROW))
	restore_chances()


func test_a_follow_up_on_a_pair_an_unrelated_event_holds_is_skipped() -> void:
	set_chance("MINERS REPORT TREMORS", 1.0)
	await open_workshop_market(Location.MINE)
	market().fire_named("MINERS REPORT TREMORS")
	market().fire_named("RICH VEIN AT THE MINE")
	await seconds(4 * 60.0 + 1.0)
	flatten_market()
	check(market().news_headlines() == PackedStringArray(["RICH VEIN AT THE MINE", "MINERS REPORT TREMORS"]),
		"the cave-in would move Ore at the Mine, held by the rich vein: no News, got %s" % market().news_headlines())
	# The rich vein alone: 840 × 0.4 is under 0.3 × 1 200 = 360, asked at × 1.05 = €378; Medicine at the
	# Mine unmoved: 6 600 × 1.3 × 1.05 = €9 009.
	check_near(shown_ask(ORE_ROW), 378, 1, "only the rich vein should move Ore at the Mine")
	check(shown_ask(MEDICINE_ROW) == 9009, "the skipped cave-in should move no Medicine, asks €%d" % shown_ask(MEDICINE_ROW))
	restore_chances()


func test_a_follow_up_on_its_parents_pair_takes_over_from_the_price_there() -> void:
	set_chance("CAVE-IN AT THE MINE", 1.0)
	await open_workshop_market(Location.MINE)
	market().fire_named("CAVE-IN AT THE MINE")
	await seconds(12 * 60.0 - 1.0)
	flatten_market()
	var before := shown_ask(ORE_ROW)
	await seconds(2.0)
	flatten_market()
	check(market().news_headlines()[0] == "MINE REOPENS", "12 minutes after the cave-in the mine should reopen, News %s"
		% market().news_headlines())
	# Two seconds of the cave-in's fade and the reopening's rise move Ore a little; starting the reopening
	# afresh from ×1 alone would drop it to €882.
	check_near(shown_ask(ORE_ROW), before, 40, "the reopening should take Ore over from where the cave-in left it, without a jump")
	await seconds(2 * 60.0)
	flatten_market()
	# The reopening alone at its ×0.5 peak: 882 × 0.5 = €441, the cave-in no longer moving Ore.
	check_near(shown_ask(ORE_ROW), 441, 1, "two minutes on, the reopening alone should hold Ore at ×0.5")
	check(shown_ask(MEDICINE_ROW) > 9009, "the cave-in should still move Medicine at the Mine, asks €%d" % shown_ask(MEDICINE_ROW))
	restore_chances()


func test_continue_brings_back_a_pending_follow_up() -> void:
	set_chance("MINERS REPORT TREMORS", 1.0)
	market().fire_named("MINERS REPORT TREMORS")
	await choose_ship()
	await seconds(60.0)
	await save_and_continue()
	await leave_office()
	await seconds(3 * 60.0 + 1.0)
	check(market().news_headlines()[0] == "CAVE-IN AT THE MINE",
		"the cave-in should still come 4 minutes after the tremors, News %s" % market().news_headlines())
	restore_chances()


func test_continue_brings_back_a_follow_up_that_took_over() -> void:
	set_chance("CAVE-IN AT THE MINE", 1.0)
	await open_workshop_market(Location.MINE)
	market().fire_named("CAVE-IN AT THE MINE")
	await seconds(12 * 60.0 + 30.0)
	flatten_market()
	var before := shown_ask(ORE_ROW)
	await save_and_continue()
	await open_workshop_market(Location.MINE)
	flatten_market()
	check_near(shown_ask(ORE_ROW), before, 40, "CONTINUE should bring Ore back where the reopening had it")
	await seconds(2 * 60.0)
	flatten_market()
	check_near(shown_ask(ORE_ROW), 441, 1, "after CONTINUE the reopening alone should take Ore to ×0.5")
	restore_chances()


# Writes the Career with the market as it is, reloads the page and presses CONTINUE: the ship in
# service is Docked at the station after, the Office showing.
func save_and_continue() -> void:
	flatten_market()
	market().changed.emit()
	await frames(1)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()


func set_chance(headline: String, chance: float) -> void:
	var follow_up := EventPool.named(headline).follow_up
	if not changed_chances.has(headline):
		changed_chances[headline] = follow_up.chance
	follow_up.chance = chance


func restore_chances() -> void:
	for headline: String in changed_chances:
		EventPool.named(headline).follow_up.chance = changed_chances[headline]
	changed_chances.clear()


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
