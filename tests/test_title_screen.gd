extends "res://tests/scene_test.gd"
# The Title screen every start opens on: CONTINUE, NEW CAREER and its confirmation, and the house icon
# in the Office that leads back to it.


func test_without_a_save_continue_is_dimmed_and_new_career_starts_one() -> void:
	await clear_saves()
	await open_title()
	check(title().showing, "a start should open on the Title screen")
	check(not office().showing, "the Office should not show behind the Title screen")
	check(tree.paused, "the world should be paused behind the Title screen")
	check(title().title_text() == "ONE SMALL DELIVERY", "the title should read ONE SMALL DELIVERY, got %s" % title().title_text())
	check(title().buttons() == PackedStringArray(["CONTINUE", "NEW CAREER"]), "buttons %s" % title().buttons())
	check(not title().available(TitleScreen.Option.CONTINUE), "CONTINUE should be dimmed without a save")
	check(title().selected == TitleScreen.Option.NEW_CAREER, "NEW CAREER should be selected without a save")
	check(title().notice() == TitleScreen.SAVED_IN_BROWSER, "the notice should read %s, got %s" % [TitleScreen.SAVED_IN_BROWSER, title().notice()])
	check(title().version_text() == "V" + GameVersion.VERSION, "the version should show, got %s" % title().version_text())
	await press(&"ui_up")
	check(title().selected == TitleScreen.Option.NEW_CAREER, "Up should skip the dimmed CONTINUE")
	await press(&"ui_cancel")
	check(title().showing and title().popup == false, "Escape should do nothing on the Title screen")
	await press(&"ui_accept")
	check(title().popup == false, "NEW CAREER without a save should not ask")
	await wait_for_terminal()
	check(not title().showing, "NEW CAREER should leave the Title screen")
	check(office().showing and office().screen == Office.Screen.MAIN, "NEW CAREER should open the Office main screen")
	check(economy().balance == Economy.START_BALANCE and hangar().ships.size() == 1, "a New career starts with €20 000 and one ship")
	check(save_exists(), "a New career should be saved at once")


func test_with_a_save_continue_is_selected_and_new_career_asks_first() -> void:
	economy().balance = 777000
	await buy_ship(ShipType.MULE)
	await frames(1)
	await open_title()
	check(title().available(TitleScreen.Option.CONTINUE), "CONTINUE should be available with a save")
	check(title().selected == TitleScreen.Option.CONTINUE, "CONTINUE should be selected with a save")
	await press(&"ui_down")
	check(title().selected == TitleScreen.Option.NEW_CAREER, "Down should select NEW CAREER")
	await press(&"ui_accept")
	check(title().popup, "NEW CAREER with a save should ask first")
	check(title().popup_text() == "ARE YOU SURE?", "the popup should ask ARE YOU SURE?, got %s" % title().popup_text())
	check(title().popup_warning() == TitleScreen.REPLACES_CAREER, "the popup should warn %s" % TitleScreen.REPLACES_CAREER)
	check(title().popup_choice == Office.Choice.NO, "No should be selected")
	await press(&"ui_cancel")
	check(not title().popup and title().showing, "Escape should be No in the popup")
	await press(&"ui_accept")
	await press(&"ui_accept")
	check(not title().popup and title().showing, "Return on No should close the popup")
	check(save_exists(), "No should keep the save")
	await press(&"ui_accept")
	await press(&"ui_left")
	await press(&"ui_accept")
	await frames(3)
	await wait_for_terminal()
	check(office().showing and office().screen == Office.Screen.MAIN, "Yes should open the Office of a New career")
	check(economy().balance == Economy.START_BALANCE, "a New career starts with €20 000, got %s" % economy().balance)
	check(hangar().ships.size() == 1 and hangar().in_service.name == "SPARROW 1", "a New career starts with SPARROW 1 only")
	check(economy().transactions.is_empty(), "a New career has no Transactions")
	check(read_save().economy.balance == Economy.START_BALANCE, "the save should hold the New career")


func test_continue_opens_the_office_main_screen_with_the_saved_career() -> void:
	economy().balance = 700000
	await buy_ship(ShipType.HALO)
	await frames(1)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(not title().showing, "CONTINUE should leave the Title screen")
	check(office().showing and office().screen == Office.Screen.MAIN, "CONTINUE should open the Office main screen")
	check(economy().balance == 700000 - ShipType.HALO.price, "CONTINUE should bring the saved balance back, got %s" % economy().balance)


func test_up_selects_the_house_icon_down_returns_and_return_opens_the_title_screen() -> void:
	await press(&"ui_right")
	await press(&"ui_right")
	await press(&"ui_up")
	check(office().house_selected, "Up should select the house icon")
	check(office().selected_tile() == Office.TITLE_TEXT, "the house icon should be selected, got %s" % office().selected_tile())
	await press(&"ui_up")
	check(office().house_selected, "Up again should keep the house icon")
	await press(&"ui_down")
	check(office().selected_tile() == "TRANSPORT OFFERS", "Down should return to the tile left, got %s" % office().selected_tile())
	check(office().key_hint().contains("↑ TITLE"), "the main screen's key hint should show ↑ TITLE, got %s" % office().key_hint())
	await press(&"ui_up")
	await press(&"ui_accept")
	check(office().powering, "the house icon should power the Terminal off")
	await wait_for_terminal()
	check(not office().showing and title().showing, "the house icon should open the Title screen")
	check(title().selected == TitleScreen.Option.CONTINUE, "the Career is saved, so CONTINUE should be selected")
	check(tree.paused, "the world should stay paused on the Title screen")


func test_new_career_from_the_house_icon_starts_over_with_sparrow_1_and_20_000() -> void:
	economy().balance = 400000
	await buy_ship(ShipType.MULE)
	await put_in_service()
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await press(&"ui_up")
	await press(&"ui_accept")
	await wait_for_terminal()
	await press(&"ui_down")
	await press(&"ui_accept")
	await press(&"ui_left")
	await press(&"ui_accept")
	await frames(3)
	await wait_for_terminal()
	check(office().showing and office().screen == Office.Screen.MAIN, "Yes should open the Office of a New career")
	check(economy().balance == Economy.START_BALANCE, "a New career starts with €20 000, got %s" % economy().balance)
	check(hangar().ships.size() == 1 and hangar().in_service.name == "SPARROW 1", "a New career starts with SPARROW 1 in service")
	check(lander().ship_type == ShipType.SPARROW, "the Sparrow should be the ship flown")
	check(not title().showing and not title().visible, "the Title screen should not draw over a New career's Office")


func test_the_title_screen_shows_the_saved_location_and_hides_the_hud() -> void:
	clock().move_to(Location.MINE)
	clock().minutes = 13 * 60 + 0.5
	economy().balance = 400000
	await buy_ship(ShipType.MULE)
	await frames(1)
	await open_title()
	check(world().location == Location.MINE, "the Title screen should show the saved Location")
	check_near(clock().minutes, 13 * 60 + 0.5, 0.01, "the Title screen should show the saved local time")
	check(not main().get_node("UI").visible, "the HUD should hide behind the Title screen")
	var view := main().get_viewport().get_camera_2d()
	check(view != null and absf(view.get_screen_center_position().x - pad_x()) < 200.0,
		"the Title screen should look at the Location's pad, camera at %s" % (view.get_screen_center_position() if view else Vector2.INF))
	await press(&"ui_accept")
	await wait_for_terminal()
	await leave_office()
	check(main().get_node("UI").visible, "the HUD should show again in flight")
	check(main().get_viewport().get_camera_2d() == lander().camera, "the flight camera should follow the ship again")
