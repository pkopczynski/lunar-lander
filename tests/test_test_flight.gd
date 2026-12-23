extends "res://tests/scene_test.gd"
# A Test flight: TEST FLIGHT on a Ship page flies that ship from the station, indestructible, and
# puts everything back afterwards; R, landing on a pad or docking asks FINISH TEST FLIGHT?.

const Hud := preload("res://hud.gd")


# From the Office's main screen: the ship's Ship page, TEST FLIGHT, Yes, and the Terminal powers off.
func start_test_flight(ship: OwnedShip) -> void:
	await open_hangar()
	await open_ship_page(ship)
	await select_action(HangarScreen.Action.TEST_FLIGHT)
	check(office().popup == Office.PopupKind.CONFIRM, "TEST FLIGHT should ask first")
	await press(&"ui_accept")
	await wait_for_terminal()


func test_a_berth_ship_flies_from_the_parking_spot_with_the_hud_label() -> void:
	var mule := hangar().buy(ShipType.MULE)
	await start_test_flight(mule)
	check(not office().showing, "the Office should close for the test flight")
	check(lander().ship == mule, "the Lander should fly the tested ship")
	check(lander().state == Lander.State.DOCKED, "the test flight should start Docked")
	check(lander().position == station().parking_spot.get_center(), "it should start in the parking spot")
	check(not lander().held, "the tested ship should be free to undock")
	check(hud().test_flight_text() == "TEST FLIGHT — R ENDS IT", "the HUD should show TEST FLIGHT — R ENDS IT, got %s"
		% hud().test_flight_text())


func test_test_flight_is_blocked_for_a_wreck_and_with_contracts() -> void:
	var mule := hangar().buy(ShipType.MULE)
	mule.condition = 0.0
	await open_hangar()
	await open_ship_page(mule)
	check("TEST FLIGHT" in hangar_screen().blocked(), "a Wreck's TEST FLIGHT should be blocked, blocked %s" % hangar_screen().blocked())
	await select_action(HangarScreen.Action.TEST_FLIGHT)
	check(office().popup == Office.PopupKind.NONE and hangar_screen().shown_reason() == HangarScreen.WRECK_REASON,
		"Return on a Wreck's TEST FLIGHT should only show its reason, shows '%s'" % hangar_screen().shown_reason())

	mule.condition = 1.0
	check(not "TEST FLIGHT" in hangar_screen().blocked(), "a sound berth ship can be test-flown")
	economy().contracts.append(known_offer(1, 0.0))
	check("TEST FLIGHT" in hangar_screen().blocked(), "TEST FLIGHT should be blocked with Contracts")
	await select_action(HangarScreen.Action.TEST_FLIGHT)
	check(hangar_screen().shown_reason() == HangarScreen.CONTRACTS_LOCK,
		"Return should show the Contracts lock, shows '%s'" % hangar_screen().shown_reason())
	check(office().popup == Office.PopupKind.NONE and office().showing, "a blocked TEST FLIGHT starts nothing")
	check(hangar_screen().label_of(HangarScreen.Action.TEST_FLIGHT) == "TEST FLIGHT", "the action reads TEST FLIGHT")


func test_a_test_flight_cant_damage_crash_or_strand_the_ship() -> void:
	var mule := hangar().buy(ShipType.MULE)
	await start_test_flight(mule)
	place(Vector2(World.WORLD_WIDTH / 4.0, World.SPACE_TOP_Y + 60.0), Vector2(0, -300))
	await seconds(1.0)
	check(lander().state == Lander.State.FLYING, "a hit far above the crash speed shouldn't crash it, says %s" % message())
	check(mule.condition == 1.0 and hud().loss_text() == "", "a hit shouldn't damage it, Condition %s" % mule.condition)

	# Resting tipped over on its side, off the pad, with an empty tank.
	lander().fuel = 0.0
	place(Vector2(pad_x() + 300.0, World.GROUND_TOP_Y - 40.0))
	lander().rotation = PI / 2.0
	await seconds(4.0)
	check(lander().state == Lander.State.FLYING,
		"tipped over with an empty tank it should neither crash nor strand, state %s" % lander().state)
	check(mule.condition == 1.0, "nothing should wear it, Condition %s" % mule.condition)


func test_r_asks_to_finish_and_yes_puts_everything_back_on_the_tested_ships_page() -> void:
	var sparrow := hangar().in_service
	var mule := hangar().buy(ShipType.MULE)
	hangar().fit(mule, Upgrade.LANDING_PARACHUTE)
	mule.condition = 0.8
	mule.fuel = 3000.0
	await start_test_flight(mule)
	place(Vector2(World.WORLD_WIDTH / 4.0, -900.0), Vector2(0.0, 150.0))
	hold(&"ui_up")
	await seconds(1.0)
	release(&"ui_up")
	await press(&"parachute")
	check(mule.fuel < 3000.0 and not mule.parachute_packed, "the test flight burns its own fuel and uses its parachute")

	await press(&"restart")
	check(office().popup == Office.PopupKind.FINISH_TEST_FLIGHT, "R should ask FINISH TEST FLIGHT?")
	check(office().popup_text() == "FINISH TEST FLIGHT?", "the question reads FINISH TEST FLIGHT?, got %s" % office().popup_text())
	check(lander().held, "the ship waits for the answer")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing and office().screen == Office.Screen.SHIP_PAGE and hangar_screen().ship == mule,
		"Yes should open the Terminal on the tested ship's page")
	check(hangar_screen().action == HangarScreen.Action.TEST_FLIGHT, "the cursor stays on TEST FLIGHT")
	check(mule.fuel == 3000.0, "the fuel goes back, got %s" % mule.fuel)
	check(mule.condition == 0.8, "the Condition goes back, got %s" % mule.condition)
	check(mule.parachute_packed, "the parachute goes back packed")
	check(mule.wear_of(Upgrade.LANDING_PARACHUTE).seconds_flown == 0.0, "a test flight wears no upgrade")
	check(hangar().in_service == sparrow and lander().ship == sparrow, "the ship in service is back")
	check(lander().state == Lander.State.DOCKED and lander().position == station().parking_spot.get_center(),
		"the ship in service is Docked in the parking spot")
	check(hud().test_flight_text() == "", "the label goes once the test flight is over")


func test_landing_or_docking_asks_to_finish_and_no_flies_on_without_the_workshop_or_o() -> void:
	var mule := hangar().buy(ShipType.MULE)
	await start_test_flight(mule)
	check(hud().office_hint_text() == "", "no O hint while Docked on a test flight")
	await press(&"office")
	await wait_for_terminal()
	check(not office().showing, "O shouldn't open the Office on a test flight")

	await land_on_pad()
	check(office().popup == Office.PopupKind.FINISH_TEST_FLIGHT,
		"landing should ask FINISH TEST FLIGHT?, not ENTER THE WORKSHOP?, popup %s" % office().popup)
	await press(&"ui_right")
	await press(&"ui_accept")
	check(office().popup == Office.PopupKind.NONE and not lander().held, "No flies on, free")
	check(lander().state == Lander.State.LANDED and lander().ship == mule, "still Landed in the tested ship")
	check(hud().office_hint_text() == "", "no O hint while Landed on a test flight")
	await press(&"office")
	await wait_for_terminal()
	check(not office().showing, "O shouldn't open the Workshop on a test flight")
	check(hud().test_flight_text() == Hud.TEST_FLIGHT_TEXT, "the label stays after No")

	await dock_in_spot()
	check(office().popup == Office.PopupKind.FINISH_TEST_FLIGHT,
		"docking should ask FINISH TEST FLIGHT?, not ENTER THE OFFICE?, popup %s" % office().popup)
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing and hangar_screen().ship == mule, "Yes after docking opens the tested ship's page")


func test_a_test_flight_of_the_ship_in_service_changes_no_money_offers_or_contracts() -> void:
	var sparrow := hangar().in_service
	var balance := economy().balance
	var transactions := economy().transactions.size()
	var offers := economy().offers.duplicate()
	var fuel := sparrow.fuel
	await start_test_flight(sparrow)
	await land_on_pad()
	check(economy().phase == Economy.Phase.NONE, "landing on a test flight delivers nothing")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing and hangar_screen().ship == sparrow, "Yes after landing opens its page")
	check(economy().balance == balance and economy().transactions.size() == transactions,
		"no Transaction: balance %s from %s" % [economy().balance, balance])
	check(economy().offers == offers and economy().contracts.is_empty(), "no offer is taken")
	check(sparrow.fuel == fuel and hangar().in_service == sparrow, "the ship in service is back as it was")
	check(lander().state == Lander.State.DOCKED, "back Docked at the station")
