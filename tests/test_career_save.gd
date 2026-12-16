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


func test_a_delivery_under_way_comes_back_with_its_load_aboard() -> void:
	var offer := known_offer(2, 500.0)
	await start_loading([offer])
	await seconds(6.0)
	check(economy().mission_under_way(), "the Contract should be loaded")
	var mass := lander().total_mass()
	hold(&"ui_up")
	await seconds(0.5)
	release(&"ui_up")
	check(lander().state == Lander.State.FLYING, "Up should undock")
	await reload_and_continue()
	check(economy().mission_under_way(), "the delivery should still be under way")
	check_near(lander().load_mass, offer.load_mass(), 0.01, "the Load aboard")
	check(lander().total_mass() <= mass + 0.01, "the ship should weigh no more than at undocking")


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
