extends "res://tests/scene_test.gd"
# The Career survives closing the tab: saved on every Career change, restored by CONTINUE.


# Reloads the page, as closing and reopening the tab does, and presses CONTINUE.
func reload_and_continue() -> void:
	await frames(1)
	await open_title()
	check(title().selected == TitleScreen.Option.CONTINUE, "CONTINUE should be selected with a save")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing and office().screen == Office.Screen.MAIN, "CONTINUE should open the Office main screen")


func test_continue_brings_back_the_balance_transactions_ships_offers_contracts_and_local_time() -> void:
	clock().move_to(Location.MINE)
	clock().minutes = 9 * 60 + 0.5
	economy().reseed(4)
	economy().balance = 500000
	var offer := known_offer(1, 0.0, 400.0)
	offer.destination = Location.MINE
	economy().put_offer(offer)
	var waiting := known_offer(0, 300.0, 800.0)
	economy().put_offer(waiting)
	var mule := await buy_ship(ShipType.MULE)
	mule.fuel = 2000.0
	mule.condition = 0.62
	hangar().in_service.condition = 0.8
	await put_in_service()
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await open_transport_offers()
	await accept(offer)
	await press(&"ui_cancel")
	var balance := office().balance_text()
	await open_bank_account()
	var bank_rows := office().bank_account.rows()
	await press(&"ui_cancel")
	await open_hangar()
	var berths := hangar_screen().rows()
	await press(&"ui_cancel")
	await open_transport_offers()
	var offer_rows := offers().rows()
	var contract_lines := offers().contract_lines()
	var times := economy().offers.map(func(listed: TransportOffer) -> float: return listed.time_left)
	var minutes := clock().minutes

	await reload_and_continue()
	check(office().balance_text() == balance, "the balance should come back, %s not %s" % [office().balance_text(), balance])
	await open_bank_account()
	check(office().bank_account.rows() == bank_rows, "the Transactions should come back, %s not %s" % [office().bank_account.rows(), bank_rows])
	await press(&"ui_cancel")
	await open_hangar()
	check(hangar_screen().rows() == berths, "the owned ships should come back, %s not %s" % [hangar_screen().rows(), berths])
	check(hangar().in_service.name == "MULE 1" and lander().ship_type == ShipType.MULE, "MULE 1 should be in service")
	check_near(hangar().in_service.fuel, 2000.0, 0.01, "MULE 1's fuel")
	check_near(owned_ship(ShipType.SPARROW).condition, 0.8, 0.0001, "SPARROW 1's Condition")
	await press(&"ui_cancel")
	await open_transport_offers()
	check(offers().rows() == offer_rows, "the offers should come back, %s not %s" % [offers().rows(), offer_rows])
	check(offers().contract_lines() == contract_lines, "the Contracts should come back, %s not %s" % [offers().contract_lines(), contract_lines])
	for i in times.size():
		check_near(economy().offers[i].time_left, times[i], 1.0, "offer %d's time left" % i)
	check(economy().contracts.size() == 1 and economy().contracts[0].destination == Location.MINE, "the Contract to the Mine should come back")
	check(world().location == Location.MINE, "the Location should come back")
	check_near(clock().minutes, minutes, 0.01, "the local time")
	await leave_office()
	check(hud().clock_text().begins_with("MINE"), "the HUD should show the Mine's local time, %s" % hud().clock_text())


func test_the_next_offer_and_the_next_ship_carry_on_their_numbers() -> void:
	economy().balance = 2000000
	await buy_ship(ShipType.MULE)
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	var mule_2 := await buy_ship(ShipType.MULE)
	await select_action(HangarScreen.Action.SELL)
	await press(&"ui_accept")
	check(not mule_2 in hangar().ships, "MULE 2 should be sold")
	var last := economy().last_offer_number
	await reload_and_continue()
	check(economy().last_offer_number == last, "the next offer number should carry on")
	var mule_3 := await buy_ship(ShipType.MULE)
	check(mule_3.name == "MULE 3", "names are never reused after a reload, got %s" % mule_3.name)


func test_upgrades_their_wear_and_the_parachute_pack_are_saved() -> void:
	economy().balance = 2000000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await buy_upgrade(Upgrade.LANDING_PARACHUTE.name)
	await buy_upgrade(Upgrade.STRONGER_ENGINE.name)
	sparrow.wear_for(150.0)
	sparrow.wear_by_wreck()
	sparrow.use_parachute()
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	var refund := sparrow.removal_refund(Upgrade.STRONGER_ENGINE)
	var thrust := sparrow.thrust()
	await buy_ship(ShipType.MULE)
	await reload_and_continue()
	var restored := hangar().in_service
	check(restored.has_fitted(Upgrade.LANDING_PARACHUTE) and restored.has_fitted(Upgrade.STRONGER_ENGINE),
		"the fitted upgrades should come back, %s" % [restored.upgrades.map(func(u: Upgrade) -> String: return u.name)])
	check_near(restored.thrust(), thrust, 0.001, "the effective thrust")
	check(restored.removal_refund(Upgrade.STRONGER_ENGINE) == refund, "the wear should come back: refund %d not %d" % [restored.removal_refund(Upgrade.STRONGER_ENGINE), refund])
	check(not restored.parachute_packed, "the used parachute should stay used")


func test_a_crash_is_saved_at_once_with_the_wreck_the_fee_and_the_failed_contracts() -> void:
	await start_loading([known_offer(1, 0.0)])
	await seconds(5.0)
	check(economy().mission_under_way(), "the Contract should be loaded")
	await crash_in_deep_space()
	await reload_and_continue()
	check(office().main_lines() == PackedStringArray(["SPARROW 1", "WRECKED"]), "the Wreck should come back, %s" % office().main_lines())
	check(lander().state == Lander.State.DOCKED and lander().is_inside_spot(), "the Wreck should be Docked at the station")
	await open_bank_account()
	var rows := office().bank_account.rows()
	check(rows[0].begins_with("RECOVERY — SPARROW 1"), "the recovery fee should be saved, rows %s" % rows)
	check(rows.size() > 1 and rows[1].begins_with("#"), "the Failed contract should be saved, rows %s" % rows)
	check(economy().transactions[1].failed, "the Contract should be a Failed contract")
	check(economy().contracts.is_empty() and economy().phase == Economy.Phase.NONE, "no Contract should be left aboard")


func test_closing_the_tab_mid_flight_is_an_abandoned_flight() -> void:
	var offer := known_offer(2, 500.0)
	await start_loading([offer])
	await seconds(6.0)
	check(economy().mission_under_way(), "the Contract should be loaded")
	var balance := economy().balance
	var fuel := lander().fuel
	await undock()
	check(lander().fuel < fuel - 1.0, "the burn should use some fuel")
	# A Career change mid-flight saves the ship as it flies: damaged, with less fuel.
	hangar().in_service.condition = 0.4
	career_save().request()
	await reload_and_continue()
	check(lander().state == Lander.State.DOCKED and lander().is_inside_spot(), "the ship should be back Docked at the station")
	check_near(hangar().in_service.condition, 1.0, 0.0001, "the ship should be undamaged")
	check_near(lander().fuel, fuel, 1.0, "the ship should have the fuel it had at undocking")
	check(not economy().mission_under_way() and economy().contracts.is_empty(), "the Contract should be cancelled")
	check_near(lander().load_mass, 0.0, 0.01, "no Load should be aboard")
	var fee := roundi(offer.reward() * 0.25)
	check(economy().balance == balance - fee, "the cancellation fee should be taken: %d not %d" % [economy().balance, balance - fee])
	var settled := economy().transactions[0]
	check(settled.cancelled and settled.abandoned and settled.payout == -fee, "the Contract should be settled as an abandoned cancellation")
	check([Transaction.ABANDONED_LABEL, ""] in settled.detail_pairs(), "its details should read ABANDONED, %s" % [settled.detail_pairs()])
	check(not [Transaction.CANCELLED_LABEL, ""] in settled.detail_pairs(), "its details should not read CANCELLED")
	check(office().main_notice() == Office.FLIGHT_ABANDONED_TEXT, "the main screen should say %s, got %s" % [Office.FLIGHT_ABANDONED_TEXT, office().main_notice()])
	check(Office.FLIGHT_ABANDONED_TEXT == "FLIGHT ABANDONED — CONTRACTS CANCELLED", "the notice's wording")
	# Settled once: the save no longer holds a flight under way.
	await frames(1)
	await reload_and_continue()
	check(economy().balance == balance - fee, "an Abandoned flight should be settled only once")
	check(office().main_notice() == "", "the notice should not come back")


func test_an_abandoned_free_flight_costs_nothing() -> void:
	var balance := economy().balance
	var count := economy().transactions.size()
	await leave_office()
	await frames(10)
	var fuel := lander().fuel
	await undock()
	await reload_and_continue()
	check(lander().state == Lander.State.DOCKED, "the ship should be back Docked at the station")
	check_near(lander().fuel, fuel, 1.0, "the ship should have the fuel it had at undocking")
	check(economy().balance == balance and economy().transactions.size() == count, "an abandoned free flight should cost nothing")
	check(office().main_notice() == "", "no Contracts were cancelled, so the main screen should say nothing")


func test_landing_or_docking_ends_the_flight_under_way() -> void:
	await leave_office()
	await frames(10)
	await undock()
	await frames(1)
	check(not read_save().get("flight_under_way", {}).is_empty(), "undocking should save a flight under way")
	lander().dock()
	await seconds(2.0)
	check(read_save().get("flight_under_way", {}).is_empty(), "docking should clear the flight under way")


func test_leaving_the_office_for_the_title_screen_is_never_an_abandoned_flight() -> void:
	var offer := known_offer(1, 0.0)
	economy().put_offer(offer)
	await open_transport_offers()
	await accept(offer)
	await press(&"ui_cancel")
	var balance := economy().balance
	await press(&"ui_up")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(title().showing, "the house icon should open the Title screen")
	await reload_and_continue()
	check(economy().contracts.size() == 1 and economy().balance == balance, "the Contract should stay, uncharged")
	check(office().main_notice() == "", "no flight was abandoned")


func test_an_older_save_without_the_marker_comes_back() -> void:
	await plant_save(JSON.stringify({"version": 1, "economy": {"balance": 31000}}))
	await reload_and_continue()
	check(economy().balance == 31000, "a version 1 save should load, balance %d" % economy().balance)
	check(office().main_notice() == "", "a version 1 save has no flight under way")


# Contracts paid twice as much before the Market (€15 000 a passenger, €6 000 a tonne): an offer
# and a Contract saved then keep what they paid.
func test_offers_and_contracts_from_an_older_save_keep_their_reward() -> void:
	var old_offer := {"number": 1, "title": "Tourist hop", "trader": "Old Trader", "passengers": 2,
		"cargo_mass": 0.0, "deadline": 120.0, "time_left": 500.0, "passenger_reward": 30000, "cargo_reward": 0,
		"destination": "VALLEY"}
	var old_contract := {"number": 2, "title": "Supplies", "trader": "Old Trader", "passengers": 0,
		"cargo_mass": 2000.0, "deadline": 120.0, "time_left": 500.0, "passenger_reward": 0, "cargo_reward": 12000,
		"destination": "VALLEY"}
	await plant_save(JSON.stringify({"version": 3, "economy": {"balance": 20000, "offers": [old_offer],
		"contracts": [old_contract], "last_offer_number": 2}}))
	await reload_and_continue()
	await open_transport_offers()
	var offer: TransportOffer = economy().offers.filter(
		func(listed: TransportOffer) -> bool: return listed.number == 1).front()
	await open_details(offer)
	var row := economy().offers.find(offer)
	check("VALUE €30 000" in offers().details(row), "the saved offer should still pay €30 000: %s" % offers().details(row))
	check("TOTAL VALUE €12 000" in offers().summary(), "the saved Contract should still pay €12 000: %s" % offers().summary())


func test_the_save_carries_a_version_and_lives_in_the_test_folder() -> void:
	await frames(1)
	check(career_save().folder == save_folder(), "tests should save to the throwaway folder, not %s" % career_save().folder)
	check(not career_save().path().begins_with("user://"), "tests must never save to the user folder")
	check(save_exists(), "a New career should be saved")
	check(int(read_save().get("version", 0)) == CareerSave.VERSION, "the save should carry version %d" % CareerSave.VERSION)


func test_a_test_flight_writes_no_save() -> void:
	economy().balance = 400000
	var mule := await buy_ship(ShipType.MULE)
	await frames(1)
	var before := FileAccess.get_file_as_string(save_path())
	await select_action(HangarScreen.Action.TEST_FLIGHT)
	await press(&"ui_accept")
	await wait_for_terminal()
	check(hangar().test_flight != null and hangar().in_service == mule, "the Mule's Test flight should be under way")
	hold(&"ui_up")
	await seconds(0.5)
	release(&"ui_up")
	await frames(1)
	check(FileAccess.get_file_as_string(save_path()) == before, "a Test flight should write no save")
