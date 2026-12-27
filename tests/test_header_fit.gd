extends "res://tests/scene_test.gd"
# The Terminal header's title never runs into the balance and the debt deadline on its right: a
# title too long for the room left drops ORBITAL FREIGHT CO. //, then its front behind an ellipsis
# (… // TRANSFER GOODS, with Tester mode's tag after it). A short title (TRADE) shows whole.

const WINDOW := Vector2i(1152, 648)


# In debt with the first notice read (as in test_debt_deadline.gd), back in the Office with a
# berthed SPARROW 2, the longest name a ship gets here, at the game's window size.
# With Tester mode, IMMUNE is on so its tag shows.
func in_debt_with_a_berthed_sparrow(with_tester := false) -> OwnedShip:
	await choose_ship()
	if with_tester:
		await choose_tester_option("IMMUNE")
		await close_tester_panel()
	var sparrow := hangar().buy(ShipType.SPARROW)
	economy().make_tester_adjustment(-75000)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	await press(&"ui_accept")
	await leave_office()
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().deadline_text() != "", "the header should show the debt deadline")
	return sparrow


func check_title_clears_the_right_block(what: String) -> void:
	await frames(1)
	check(office().drawn_title_end > 0.0, "%s: the title should be drawn" % what)
	check(office().drawn_title_end < office().drawn_right_start,
		"%s: the title (%s) should end left of the deadline: ends at %.0f, the deadline starts at %.0f"
		% [what, office().shown_header_text(), office().drawn_title_end, office().drawn_right_start])


func test_hangar_titles_stay_clear_of_the_debt_deadline() -> void:
	var window := tree.root.size
	tree.root.size = WINDOW
	var sparrow := await in_debt_with_a_berthed_sparrow()
	await open_hangar()
	await open_ship_page(sparrow)
	await check_title_clears_the_right_block("Ship page")
	await select_action(HangarScreen.Action.FUEL)
	await check_title_clears_the_right_block("FUEL")
	await press(&"ui_cancel")
	await select_action(HangarScreen.Action.UPGRADES)
	await check_title_clears_the_right_block("UPGRADES")
	await press(&"ui_cancel")
	await select_action(HangarScreen.Action.TRANSFER_GOODS)
	check(office().screen == Office.Screen.TRANSFER, "TRANSFER GOODS should open its screen")
	await check_title_clears_the_right_block("TRANSFER GOODS")
	check(office().shown_header_text() == "HANGAR // SPARROW 2 // TRANSFER GOODS",
		"TRANSFER GOODS should drop ORBITAL FREIGHT CO. //, shows %s" % office().shown_header_text())
	tree.root.size = window


func test_the_tester_tag_follows_the_shortened_title_and_stays_clear() -> void:
	var window := tree.root.size
	tree.root.size = WINDOW
	var sparrow := await in_debt_with_a_berthed_sparrow(true)
	await open_hangar()
	await open_ship_page(sparrow)
	await select_action(HangarScreen.Action.TRANSFER_GOODS)
	check(office().header_tag_text() != "", "Tester mode's tag should show")
	await check_title_clears_the_right_block("TRANSFER GOODS with the Tester tag")
	check(office().shown_header_text() == "… // TRANSFER GOODS",
		"with the tag, TRANSFER GOODS should keep only its end behind an ellipsis, shows %s" % office().shown_header_text())
	tree.root.size = window


func test_a_short_title_shows_whole() -> void:
	var window := tree.root.size
	tree.root.size = WINDOW
	await open_trade()
	await frames(1)
	check(office().shown_header_text() == "ORBITAL FREIGHT CO. // TRADE",
		"TRADE should show whole, shows %s" % office().shown_header_text())
	check(office().drawn_title_end < office().drawn_right_start, "TRADE should end left of the balance")
	tree.root.size = window
