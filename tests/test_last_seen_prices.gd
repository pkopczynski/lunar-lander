extends "res://tests/scene_test.gd"
# Last-seen prices: an open Commodity row lists every Place, this one on top with what it asks and
# pays now, the others with only what they paid when the pilot was last Docked or Landed there, and
# its Price age.

const WATER_ROW := 0
const ALLOYS_ROW := 3


func test_an_open_row_lists_every_place_this_one_on_top_with_its_role_and_last_seen_pays() -> void:
	await open_row(ALLOYS_ROW)
	# Alloys, base €3 000: the station produces them (×0.7), the Valley and the Metropolis need them
	# (×1.3), the Mine is neutral. A New career has just seen every Place.
	var expected: Array[PackedStringArray] = [
		PackedStringArray(["STATION", "PRODUCES", "€2 205", "€1 995", "NOW"]),
		PackedStringArray(["VALLEY", "NEEDS", "", "€3 705", "0 H AGO"]),
		PackedStringArray(["MINE", "", "", "€2 850", "0 H AGO"]),
		PackedStringArray(["METROPOLIS", "NEEDS", "", "€3 705", "0 H AGO"]),
	]
	check(trade().place_lines() == expected, "the open Alloys row should list every Place, got %s" % [trade().place_lines()])
	check(trade().place_bright(1) and trade().place_bright(2) and trade().place_bright(3),
		"every other Place pays more for Alloys than the station asks: each should be bright")
	await press(&"ui_up")
	await press(&"ui_up")
	await press(&"ui_up")
	await press(&"ui_accept")
	check(trade().place_lines(WATER_ROW)[0] == PackedStringArray(["STATION", "NEEDS", "€1 229", "€1 112", "NOW"]),
		"the station needs Water, got %s" % [trade().place_lines(WATER_ROW)])
	for line in [1, 2, 3]:
		check(not trade().place_bright(line, WATER_ROW),
			"%s pays less for Water than the station asks: it should be dim" % trade().place_lines(WATER_ROW)[line][0])


func test_a_place_is_recorded_while_landed_there_frozen_on_take_off_and_never_by_flying_past() -> void:
	await choose_ship()
	# Flying over the Valley records nothing: its Water stays as the New career saw it (€855).
	market().set_saturation(Location.VALLEY, Commodity.WATER, 2.0)
	place(Vector2(pad_x(), world().location.ground_y - 300.0))
	await seconds(1.0)
	# Landed at the Mine, its board is live: Water at ×2, €599 × 2 = €1 197, fading a little.
	clock().move_to(Location.MINE)
	market().set_saturation(Location.MINE, Commodity.WATER, 2.0)
	await land_on_pad()
	await press(&"ui_accept")
	await seconds(1.0)
	await lift_off()
	# After take-off the Mine's price moves on, but what the pilot saw stays.
	market().set_saturation(Location.MINE, Commodity.WATER, 1.0)
	await seconds(40.0)
	await enter_office_from_flight()
	await open_row(WATER_ROW)
	var lines := trade().place_lines()
	check(lines[1] == PackedStringArray(["VALLEY", "", "", "€855", "1 H AGO"]),
		"flying past the Valley should record nothing, its line %s" % [lines[1]])
	check(lines[2][0] == "MINE" and lines[2][1] == "PRODUCES" and lines[2][4] == "1 H AGO",
		"the Mine was seen about 42 s of world time ago: 1 H, its line %s" % [lines[2]])
	check_near(euros(lines[2][3]), 1190, 12, "the Mine should pay what it paid at take-off, ×2 Saturation")
	await seconds(60.0)
	check(trade().place_lines() == lines, "Price ages shouldn't grow while the Office shows, got %s" % [trade().place_lines()])
	market().world_time += 2 * 24 * Market.HOUR_SECONDS
	check(trade().place_lines()[2][4] == "2 D AGO", "past a day the age should read in days, got %s" % trade().place_lines()[2][4])
	await press(&"ui_cancel")
	await swap_to(ShipType.MULE)
	await open_row(WATER_ROW)
	check(trade().place_lines()[2][3] == lines[2][3], "a Ship swap should change nothing the pilot knows")


func test_the_pilots_own_trades_are_in_the_board_seen_before_leaving() -> void:
	await choose_ship()
	clock().move_to(Location.MINE)
	await land_on_pad()
	await enter_workshop()
	# The Workshop's page opens on FUEL: MARKET is two Downs below it.
	await press(&"ui_down")
	await press(&"ui_down")
	await press(&"ui_accept")
	await open_control(WATER_ROW)
	for i in 5:
		await press(&"ui_right")
	await press(&"ui_accept")
	await press(&"ui_left")
	await press(&"ui_accept")
	check(trade().aboard_text() == "ABOARD 5", "5 Water should be aboard, %s" % trade().aboard_text())
	# 5 Crates bought push the Mine's Water from €599 by 1.004⁵: €611.
	var mine_pays := trade().place_lines()[0][3]
	check(mine_pays == "€611", "the Mine should pay €611 for Water after the purchase, pays %s" % mine_pays)
	for i in 3:
		await press(&"ui_cancel")
	await lift_off()
	await enter_office_from_flight()
	await open_row(WATER_ROW)
	check_near(euros(trade().place_lines()[2][3]), 611, 1,
		"the Mine should show what it paid after the pilot's purchase")


func test_a_new_career_has_seen_every_place_at_its_start() -> void:
	await clear_saves()
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_row(ALLOYS_ROW)
	var lines := trade().place_lines()
	var places: Array[Location] = [Location.VALLEY, Location.MINE, Location.METROPOLIS]
	for i in places.size():
		check(lines[i + 1][3] == Economy.eur(market().pay(places[i], Commodity.ALLOYS)) and lines[i + 1][4] == "0 H AGO",
			"a New career should have seen %s's own scattered prices at its start, got %s" % [lines[i + 1][0], [lines[i + 1]]])


func test_continue_brings_back_what_the_pilot_last_saw_and_when() -> void:
	await choose_ship()
	clock().move_to(Location.MINE)
	market().set_saturation(Location.MINE, Commodity.WATER, 2.0)
	await land_on_pad()
	await press(&"ui_accept")
	await lift_off()
	await seconds(35.0)
	# Docking writes the Career.
	await enter_office_from_flight()
	await open_row(WATER_ROW)
	var lines := trade().place_lines()
	check(lines[2][4] == "1 H AGO", "the Mine should have been seen an hour ago, got %s" % [lines[2]])
	await frames(1)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_row(WATER_ROW)
	check(trade().place_lines() == lines, "CONTINUE should bring back every last-seen price and age, got %s, was %s"
		% [trade().place_lines(), lines])
	check(read_save().market.last_seen.MINE.pays.WATER == euros(lines[2][3]), "the save should hold the Mine's last-seen prices")


func test_a_version_3_save_has_seen_every_place_on_load() -> void:
	var pairs := {}
	for commodity in Commodity.ALL:
		pairs[commodity.name] = {"wander": 1.0, "saturation": 1.0}
	var market_data := {}
	for place in Market.places():
		market_data[Transaction.place_name(place)] = pairs.duplicate(true)
	market_data.VALLEY.ELECTRONICS.saturation = 2.0
	await plant_save(JSON.stringify({"version": 3, "economy": {"balance": 31000}, "market": market_data}))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_row(5)
	var valley := trade().place_lines()[1]
	check(valley[0] == "VALLEY" and valley[3] == Economy.eur(market().pay(Location.VALLEY, Commodity.ELECTRONICS))
		and valley[4] == "0 H AGO", "a version 3 save should see the Valley as loaded, its Saturation and all, got %s" % [valley])
	# Electronics in the Valley (needed): 7 500 × 1.3 × 2 × 0.95 = €18 525, ± 25% Wander.
	check(euros(valley[3]) > 13800, "the Valley's last-seen Electronics should carry the save's ×2 Saturation, got %s" % valley[3])


# Walks the Market's cursor down to a row's name and opens it.
func open_row(index: int) -> void:
	await open_tile(2)
	for i in index:
		await press(&"ui_down")
	await press(&"ui_accept")
	check(trade().selected_row() == index and index in trade().open_rows(), "row %d should be open" % index)


# Down from a row's name to its Crates control, opening the row first.
func open_control(index: int) -> void:
	for i in index:
		await press(&"ui_down")
	await press(&"ui_accept")
	await press(&"ui_down")
	check(trade().on_control(), "Down should reach the open row's Crates control")


# Lifts off the pad (or out of the parking spot) and climbs away for a second.
func lift_off() -> void:
	hold(&"ui_up")
	await seconds(1.0)
	release(&"ui_up")
	check(lander().state == Lander.State.FLYING, "the ship should be flying")


func enter_office_from_flight() -> void:
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing, "the Office should open")


# €1 234 as 1234.
static func euros(text: String) -> int:
	return int(text.replace("€", "").replace(" ", ""))
