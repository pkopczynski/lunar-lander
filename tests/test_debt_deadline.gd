extends "res://tests/scene_test.gd"
# The debt deadline: once the first Debt notice has shown and while still in debt, the Terminal header
# shows when the next notice comes (NEXT NOTICE IN 6 H) and the HUD a small red DEBT · 6 H, in world
# hours rounded down; NOTICE DUE / DEBT · DUE once it's due. Before the first notice and after paying
# back, debt is only the red balance.


# Takes the balance from €20 000 to -€55 000, then docks with the first notice due, reads it and
# leaves the Office: warned, in debt, Docked.
func get_first_notice() -> void:
	await choose_ship()
	economy().make_tester_adjustment(-75000)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	await press(&"ui_accept")
	await leave_office()


func test_once_warned_the_hud_shows_the_hours_to_the_next_notice() -> void:
	await get_first_notice()
	await undock()
	check(hud().debt_text() == "DEBT · 9 H", "just after the notice the HUD should show 9 H (10 H rounded down), shows %s"
		% hud().debt_text())
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 200.0, 4.5 * Market.HOUR_SECONDS)
	await frames(1)
	check(hud().debt_text() == "DEBT · 5 H", "4.5 h after the notice the HUD should show 5 H, shows %s" % hud().debt_text())


func test_once_warned_the_terminal_header_shows_the_hours_to_the_next_notice() -> void:
	await get_first_notice()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 200.0, 3.5 * Market.HOUR_SECONDS)
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().balance_red(), "the balance should be red")
	check(office().deadline_text() == "NEXT NOTICE IN 6 H", "3.5 h after the notice the header should show 6 H, shows %s"
		% office().deadline_text())


func test_both_read_due_once_the_next_notice_is_due_until_it_fires() -> void:
	await get_first_notice()
	await undock()
	economy().set_debt_time(2.0 * Economy.DEBT_STAGE_SECONDS, Economy.DEBT_STAGE_SECONDS - 0.5)
	await seconds(1.0)
	check(hud().debt_text() == "DEBT · DUE", "the HUD should read DUE, shows %s" % hud().debt_text())
	# An arrival with a stage due fires it (Confiscation), so the header reads DUE only when the stage
	# falls due while the Workshop already shows: the Debt clock runs there.
	economy().set_debt_time(2.0 * Economy.DEBT_STAGE_SECONDS, Economy.DEBT_STAGE_SECONDS / 2.0)
	await land_on_pad()
	await enter_workshop()
	economy().set_debt_time(2.0 * Economy.DEBT_STAGE_SECONDS, Economy.DEBT_STAGE_SECONDS - 0.5)
	await seconds(1.0)
	check(office().deadline_text() == "NOTICE DUE", "the Workshop's header should read NOTICE DUE, shows %s"
		% office().deadline_text())


func test_before_the_first_notice_debt_is_only_the_red_balance() -> void:
	await choose_ship()
	economy().make_tester_adjustment(-75000)
	await undock()
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS / 2.0)
	await frames(1)
	check(hud().debt_text() == "", "no HUD deadline before the first notice, shows %s" % hud().debt_text())
	await land_on_pad()
	await enter_workshop()
	check(office().balance_red(), "the balance should be red")
	check(office().deadline_text() == "", "no header deadline before the first notice, shows %s" % office().deadline_text())


func test_paying_back_takes_the_deadline_away() -> void:
	await get_first_notice()
	economy().make_tester_adjustment(55000)
	await undock()
	check(hud().debt_text() == "", "no HUD deadline once paid back, shows %s" % hud().debt_text())
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(not office().balance_red(), "the balance shouldn't be red")
	check(office().deadline_text() == "", "no header deadline once paid back, shows %s" % office().deadline_text())
