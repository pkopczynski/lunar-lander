extends "res://tests/scene_test.gd"
# The Debt clock and the first Debt notice: 5 minutes below €0 makes the notice due, and the next
# arrival (Docked, Landed or Recovery, never a Test flight's) opens the Terminal on it.

const NOTICE := ["DEBT NOTICE", "YOU OWE €55 000.",
	"PAY IT BACK WITHIN 10 H OR YOUR SPARE ASSETS WILL BE CONFISCATED."]
# The longest loading or unloading may take before a test fails instead of waiting on.
const MAX_PHASE_SECONDS := 30.0


# Takes the balance from €20 000 to -€55 000 with a Tester adjustment, as a crash past the Credit
# limit would.
func go_into_debt() -> void:
	economy().make_tester_adjustment(-75000)


func notice_lines() -> PackedStringArray:
	return office().debt_notice.lines() if office().debt_notice.showing else PackedStringArray()


func test_a_due_notice_shows_on_docking_even_after_no() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing and not office().in_workshop(), "docking with a notice due should open the Office")
	check(notice_lines() == PackedStringArray(NOTICE), "the Debt notice should show, shows %s" % notice_lines())


func test_the_notice_takes_every_key_until_understood_and_counts_as_shown() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().debt_stage == Economy.DebtStage.FIRST_NOTICE, "the notice should count as shown once it appears")
	for action: StringName in [&"ui_cancel", &"ui_right", &"ui_up", &"ui_down"]:
		await press(action)
	check(notice_lines() == PackedStringArray(NOTICE), "only Return should close the notice")
	check(office().screen == Office.Screen.MAIN and not office().house_selected and office().tile_index == 0,
		"keys shouldn't reach the Office behind the notice")
	await press(&"ui_accept")
	check(not office().debt_notice.showing, "UNDERSTOOD should close the notice")
	check(office().showing and office().screen == Office.Screen.MAIN, "the Office should be there behind it")
	await press(&"ui_right")
	check(office().tile_index == 1, "the Office should take keys again")


func test_the_debt_clock_stops_in_the_office_and_runs_in_flight_and_in_a_workshop() -> void:
	go_into_debt()
	await seconds(1.0)
	check(economy().debt_seconds == 0.0, "the Debt clock shouldn't run while the Office shows, %s" % economy().debt_seconds)
	await leave_office()
	await seconds(1.0)
	check(economy().debt_seconds > 0.9, "the Debt clock should run in flight, %s" % economy().debt_seconds)
	await land_on_pad()
	await enter_workshop()
	var before := economy().debt_seconds
	await seconds(1.0)
	check(economy().debt_seconds > before + 0.9, "the Debt clock should run in a Workshop, %s then %s" % [before, economy().debt_seconds])


func test_nothing_happens_in_flight_when_a_notice_falls_due() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS - 0.5)
	place(Vector2(pad_x(), 300.0))
	await seconds(1.5)
	check(economy().due_stage() == Economy.DebtStage.FIRST_NOTICE, "the notice should be due by now")
	check(not office().showing and office().popup == Office.PopupKind.NONE and not office().debt_notice.showing,
		"nothing should happen in flight")
	check(lander().state == Lander.State.FLYING, "the ship should fly on")


func test_a_due_notice_opens_the_workshop_after_declining_it() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await land_on_pad()
	await decline_workshop()
	await wait_for_terminal()
	check(office().showing and office().in_workshop(), "No shouldn't dodge the notice: the Workshop should open")
	check(office().palette == TerminalPalette.WORKSHOP, "it's the pad's Workshop")
	check(notice_lines() == PackedStringArray(NOTICE), "the Debt notice should show, shows %s" % notice_lines())
	await press(&"ui_accept")
	check(office().screen == Office.Screen.SHIP_PAGE, "the Workshop's page should be behind the notice")


# A debt the unloading pays off while "ENTER THE WORKSHOP?" still shows no longer has a notice due:
# No just releases the ship.
func test_a_debt_paid_while_the_workshop_question_shows_brings_no_notice() -> void:
	await start_loading([known_offer(1, 0.0)])
	for i in roundi(MAX_PHASE_SECONDS * PHYSICS_FPS):
		if economy().phase != Economy.Phase.LOADING:
			break
		await frames(1)
	check(economy().phase == Economy.Phase.DELIVERING, "loading should finish")
	economy().make_tester_adjustment(-economy().balance - 10000)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	clock().move_to(Location.VALLEY)
	lander().fuel = 1600.0
	await land_on_pad()
	check(office().popup == Office.PopupKind.ENTER_WORKSHOP, "landing should ask ENTER THE WORKSHOP?")
	for i in roundi(MAX_PHASE_SECONDS * PHYSICS_FPS):
		if economy().phase != Economy.Phase.UNLOADING:
			break
		await frames(1)
	check(economy().balance >= 0, "the Contract should pay the debt off, balance %s" % economy().balance)
	await decline_workshop()
	await wait_for_terminal()
	check(not office().showing, "No should open nothing once the debt is paid")
	check(not office().debt_notice.showing, "no Debt notice should show for a paid debt")
	check(economy().debt_stage == Economy.DebtStage.NONE, "a paid debt has no Debt clock stage")


func test_a_due_notice_shows_on_recovery() -> void:
	await choose_ship()
	economy().make_tester_adjustment(-62500)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await crash_in_deep_space()
	await recover()
	check(notice_lines() == PackedStringArray(NOTICE), "Recovery should show the Debt notice, shows %s" % notice_lines())


func test_one_notice_then_none_until_the_debt_is_paid_and_a_new_one_starts_over() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	await press(&"ui_accept")
	await leave_office()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0, 1.0)
	await dock_in_spot()
	check(office().popup == Office.PopupKind.ENTER_OFFICE, "the next arrival should only ask, popup %s" % office().popup)
	await press(&"ui_accept")
	check(not office().showing, "the first notice shows only once per debt")
	economy().make_tester_adjustment(55000)
	check(economy().debt_seconds == 0.0 and economy().debt_stage == Economy.DebtStage.NONE,
		"paying back to €0 should reset the Debt clock")
	economy().make_tester_adjustment(-55000)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(notice_lines() == PackedStringArray(NOTICE), "a new debt should start again from the first notice, shows %s" % notice_lines())


func test_a_paid_debt_brings_no_notice() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	economy().make_tester_adjustment(55000)
	await dock_in_spot()
	await press(&"ui_accept")
	check(not office().showing, "a debt paid back to €0 shouldn't bring a notice")


func test_a_test_flight_arrival_brings_no_notice() -> void:
	var sparrow := hangar().in_service
	go_into_debt()
	await open_hangar()
	await open_ship_page(sparrow)
	await select_action(HangarScreen.Action.TEST_FLIGHT)
	await press(&"ui_accept")
	await wait_for_terminal()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await land_on_pad()
	check(office().popup == Office.PopupKind.FINISH_TEST_FLIGHT, "a Test flight's landing should ask to finish it")
	await press(&"ui_right")
	await press(&"ui_accept")
	check(not office().showing and not office().debt_notice.showing, "a Test flight's landing should bring no notice")
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing and not office().debt_notice.showing, "finishing a Test flight should bring no notice")
	check(economy().debt_stage == Economy.DebtStage.NONE, "no stage should be shown on a Test flight")


func test_the_debt_clock_is_saved_and_continue_brings_it_back() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	await press(&"ui_accept")
	economy().set_debt_time(400.0, 100.0)
	economy().make_tester_adjustment(-1)
	await frames(1)
	var saved: Dictionary = read_save().economy
	check(int(read_save().version) == CareerSave.VERSION and CareerSave.VERSION == 6, "the save should be version 6")
	check(saved.get("debt_stage") == "FIRST_NOTICE", "the stage shown should be saved, %s" % saved.get("debt_stage"))
	await frames(1)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().debt_stage == Economy.DebtStage.FIRST_NOTICE, "CONTINUE should bring back the stage shown")
	check(is_equal_approx(economy().debt_seconds, 400.0) and is_equal_approx(economy().stage_seconds, 100.0),
		"CONTINUE should bring back the Debt clock, %s and %s" % [economy().debt_seconds, economy().stage_seconds])
	check(not office().debt_notice.showing, "CONTINUE isn't an arrival")


func test_a_due_notice_survives_continue() -> void:
	await choose_ship()
	go_into_debt()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS - 0.2)
	place(Vector2(pad_x(), 300.0))
	await seconds(0.5)
	await frames(1)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().due_stage() == Economy.DebtStage.FIRST_NOTICE, "a notice falling due should be saved at once")


func test_an_older_save_migrates_with_the_debt_clock_at_zero_and_no_stage() -> void:
	await plant_save(JSON.stringify({"version": 5, "economy": {"balance": -30000}}))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().balance == -30000, "the older save should load, balance %d" % economy().balance)
	check(economy().debt_seconds == 0.0 and economy().stage_seconds == 0.0 and economy().debt_stage == Economy.DebtStage.NONE,
		"an older save's Debt clock should start now, with no stage shown")
	await leave_office()
	await seconds(0.5)
	check(economy().debt_seconds > 0.4, "its debt should start counting from now, %s" % economy().debt_seconds)
