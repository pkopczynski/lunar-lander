extends "res://tests/scene_test.gd"
# Prices moving on their own: every Place and Commodity pair's Wander within its Volatility band, and
# the pilot's Saturation fading back, both in world time (stopped while the Office shows).

# The role factors and the Volatility bands, from the spec's numbers.
const ROLE_FACTORS := {Commodity.Role.PRODUCER: 0.7, Commodity.Role.NEUTRAL: 1.0, Commodity.Role.CONSUMER: 1.3}
const BANDS := {Commodity.Volatility.STEADY: 0.05, Commodity.Volatility.MODERATE: 0.12, Commodity.Volatility.SWINGY: 0.25}


func test_a_new_career_starts_every_price_at_a_random_point_in_its_band() -> void:
	# A New career as a player starts one, without the test base's flat market.
	await clear_saves()
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check_every_price_in_its_band("a New career")
	var unmoved := 0
	for place in Market.places():
		for commodity in Commodity.ALL:
			if market().ask(place, commodity) == flat_ask(place, commodity):
				unmoved += 1
	check(unmoved < 6, "a New career should start most prices off their middle, %d of 24 weren't" % unmoved)


func test_every_thirty_seconds_every_price_takes_a_step_and_stays_in_its_band() -> void:
	market().reseed(7)
	await choose_ship()
	await seconds(25.0)
	var moved := moved_prices()
	check(moved.is_empty(), "no price should move before 30 s of world time, %s did" % [moved])
	await seconds(10.0)
	moved = moved_prices()
	check(moved.size() > 18, "after 30 s of world time nearly every price should have moved, only %s did" % [moved])
	check(Location.MINE in moved.map(func(at: Array) -> Location: return at[0]),
		"prices should move at every Place, the Mine's too, moved %s" % [moved])
	check_every_price_in_its_band("one step")


func test_a_price_at_the_edge_of_its_band_drifts_back_and_never_leaves_it() -> void:
	market().reseed(11)
	for place in Market.places():
		for commodity in Commodity.ALL:
			market().set_wander(place, commodity, 1.0 + BANDS[commodity.volatility])
	var top := market().ask(Location.VALLEY, Commodity.MEDICINE)
	await choose_ship()
	await seconds(10 * 30.0 + 5.0)
	check_every_price_in_its_band("ten steps")
	var below_top := 0
	for place in Market.places():
		for commodity in Commodity.ALL:
			var band: float = BANDS[commodity.volatility]
			var middle := commodity.base_price * float(ROLE_FACTORS[market().role(place, commodity)])
			if market().ask(place, commodity) < roundi(middle * (1.0 + band) * 1.05):
				below_top += 1
	check(below_top > 18, "after ten steps most prices should have drifted back from the top of their band, %d of 24 did" % below_top)
	check(market().ask(Location.VALLEY, Commodity.MEDICINE) < top,
		"Medicine in the Valley should have come down from €%d, asks €%d" % [top, market().ask(Location.VALLEY, Commodity.MEDICINE)])


func test_the_pilots_saturation_fades_by_half_every_six_minutes() -> void:
	# Alloys at the station ask €2 205 flat; a Saturation of ×2 doubles it.
	market().set_saturation(Market.STATION, Commodity.ALLOYS, 2.0)
	market().set_saturation(Location.MINE, Commodity.WATER, 0.5)
	await choose_ship()
	await seconds(6 * 60.0)
	flatten_market()
	check_near(market().ask(Market.STATION, Commodity.ALLOYS), 3118, 2,
		"after 6 minutes a ×2 Saturation should have faded to ×1.41 (2 205 × 1.414)")
	check_near(market().ask(Location.MINE, Commodity.WATER), 468, 2,
		"after 6 minutes a ×0.5 Saturation should have faded to ×0.71 (662 × 0.707)")
	await seconds(6 * 60.0)
	flatten_market()
	check_near(market().ask(Market.STATION, Commodity.ALLOYS), 2622, 2,
		"after 12 minutes it should have faded to ×1.19 (2 205 × 1.189)")

func test_prices_stand_still_while_the_office_shows_and_move_in_a_workshop() -> void:
	market().set_saturation(Market.STATION, Commodity.ALLOYS, 2.0)
	check(office().showing, "a New career should open on the Office")
	await seconds(2 * 60.0)
	check(moved_prices() == [[Market.STATION, Commodity.ALLOYS]] and market().ask(Market.STATION, Commodity.ALLOYS) == 4410,
		"no price should move while the Office shows, moved %s, Alloys ask €%d" % [moved_prices(), market().ask(Market.STATION, Commodity.ALLOYS)])
	await choose_ship()
	await land_on_pad()
	await enter_workshop()
	var alloys := market().ask(Market.STATION, Commodity.ALLOYS)
	await seconds(35.0)
	check(moved_prices().size() > 18, "prices should keep moving while a Workshop shows, only %s moved" % [moved_prices()])
	flatten_market()
	check(market().ask(Market.STATION, Commodity.ALLOYS) < alloys,
		"the Saturation should keep fading while a Workshop shows: Alloys at the station ask €%d, were €%d"
		% [market().ask(Market.STATION, Commodity.ALLOYS), alloys])


func test_prices_stand_still_on_the_title_screen() -> void:
	market().set_saturation(Market.STATION, Commodity.ALLOYS, 2.0)
	market().changed.emit()
	await frames(1)
	await open_title()
	check(title().showing, "a reload with a save should show the Title screen")
	var asks := all_asks()
	await seconds(2 * 60.0)
	check(all_asks() == asks, "no price should move on the Title screen")


func test_continue_brings_back_every_price_and_the_time_to_the_next_step() -> void:
	market().reseed(3)
	await choose_ship()
	await seconds(50.0)
	# Docking at the station writes the Career with the market as it is.
	await dock_in_spot()
	await press(&"ui_accept")
	await frames(1)
	var asks := all_asks()
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(all_asks() == asks, "CONTINUE should bring back every price as it was saved")
	await leave_office()
	await seconds(12.0)
	check(all_asks() != asks, "the next step should come 60 s into world time, as before the reload")


func test_a_version_3_save_keeps_its_saturation_and_scatters_its_unmoved_wander() -> void:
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
	check(economy().balance == 31000, "a version 3 save should load, balance %d" % economy().balance)
	# Electronics in the Valley (needed): 7 500 × 1.3 × 2 × 1.05 = €20 475, ± 25% Wander.
	var electronics := market().ask(Location.VALLEY, Commodity.ELECTRONICS)
	check(electronics >= 15356 and electronics <= 25594 and electronics != 20475,
		"the save's Saturation should stay, under a scattered Wander, got €%d" % electronics)
	market().set_saturation(Location.VALLEY, Commodity.ELECTRONICS, 1.0)
	check_every_price_in_its_band("migrating a version 3 save")
	check(moved_prices().size() > 18, "each pair's Wander should start at a random point in its band, only %s moved" % [moved_prices()])

# Every Place's ask for every Commodity, Place by Place.
func all_asks() -> Array[int]:
	var asks: Array[int] = []
	for place in Market.places():
		for commodity in Commodity.ALL:
			asks.append(market().ask(place, commodity))
	return asks

# Every Place and Commodity pair, [place, commodity], whose ask isn't its flat price.
func moved_prices() -> Array:
	var moved := []
	for place in Market.places():
		for commodity in Commodity.ALL:
			if market().ask(place, commodity) != flat_ask(place, commodity):
				moved.append([place, commodity])
	return moved


# Every Place's ask for every Commodity lies within its Volatility band around the flat price.
func check_every_price_in_its_band(when: String) -> void:
	for place in Market.places():
		for commodity in Commodity.ALL:
			var band: float = BANDS[commodity.volatility]
			var middle := commodity.base_price * float(ROLE_FACTORS[market().role(place, commodity)])
			var ask := market().ask(place, commodity)
			check(ask >= floori(middle * (1.0 - band) * 1.05) and ask <= ceili(middle * (1.0 + band) * 1.05),
				"after %s, %s at %s should ask within ±%d%% of €%d, got €%d" % [when, commodity.name,
				Transaction.place_name(place), roundi(band * 100), roundi(middle * 1.05), ask])


# What a Place asks for a Commodity with no Wander or Saturation.
func flat_ask(place: Location, commodity: Commodity) -> int:
	return roundi(commodity.base_price * float(ROLE_FACTORS[market().role(place, commodity)]) * 1.05)
