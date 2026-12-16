extends "res://tests/scene_test.gd"
# The payout float in the Workshop's Terminal: unloading that finishes while the Workshop shows
# puts a green +€x above the header's balance, which pulses, holds, then counts into the balance.


# One passenger, on time, to the Valley: €30 000 for the passenger and €12 000 for the cargo.
const PAID := 42000
# The float's pulse and hold, then its transfer: when it starts counting, and when it's gone.
const COUNTING_AT := Office.PAYOUT_PULSE_TIME + Office.PAYOUT_HOLD_TIME
const GONE_AT := COUNTING_AT + Office.PAYOUT_TRANSFER_TIME


# Flies one passenger for the Valley down onto the pad at `at` (another pad pays €0) and lands.
func land_with_contract(at := Location.VALLEY) -> void:
	await start_loading([known_offer(1, 0.0)])
	while economy().phase == Economy.Phase.LOADING:
		await frames(1)
	clock().move_to(at)
	lander().fuel = 1600.0
	await land_on_pad()


func unloaded() -> void:
	while economy().phase == Economy.Phase.UNLOADING:
		await frames(1)


# Lands with the Contract, enters the Workshop, and waits for unloading to finish behind it.
func unload_in_workshop(at := Location.VALLEY) -> void:
	await land_with_contract(at)
	await enter_workshop()
	await unloaded()


# The header's balance and the float's remainder always add up to the real balance.
func check_adds_up(when: String) -> void:
	check(office().balance_text() == Economy.eur(economy().balance - office().payout_left()),
		"%s, the header %s and the float %s should add up to %s" % [when, office().balance_text(),
			office().payout_text(), Economy.eur(economy().balance)])


func test_unloading_behind_the_workshop_shows_the_payout_above_the_balance_and_credits_it_at_once() -> void:
	var before := economy().balance
	await unload_in_workshop()
	check(office().payout_text() == "+€42 000", "the float should show the paid total, shows %s" % office().payout_text())
	check(economy().balance == before + PAID, "the real balance should be credited at once")
	check(office().balance_text() == Economy.eur(before), "the header should still show the old balance, shows %s"
		% office().balance_text())


func test_the_float_pulses_and_holds_the_whole_amount_then_counts_into_the_balance() -> void:
	var before := economy().balance
	await unload_in_workshop()
	await seconds(COUNTING_AT - 0.05)
	check(office().payout_text() == "+€42 000", "the float should hold the whole amount, shows %s" % office().payout_text())
	check(office().balance_text() == Economy.eur(before), "the header shouldn't move yet, shows %s" % office().balance_text())
	await seconds(Office.PAYOUT_TRANSFER_TIME / 2.0)
	check(office().payout_left() > 0 and office().payout_left() < PAID,
		"partway through, the float should be counting down, holds %s" % office().payout_left())
	check_adds_up("partway through")
	await seconds(Office.PAYOUT_TRANSFER_TIME / 2.0 + 0.1)
	check(office().payout_text() == "", "the float should be gone, shows %s" % office().payout_text())
	check(office().balance_text() == Economy.eur(before + PAID), "the header should show the real balance, shows %s"
		% office().balance_text())


func test_fuel_bought_during_the_transfer_shows_at_once_and_the_end_still_adds_up() -> void:
	var before := economy().balance
	await unload_in_workshop()
	await seconds(COUNTING_AT + 0.1)
	await press(&"ui_accept")
	check(office().screen == Office.Screen.FUEL and office().payout_left() > 0,
		"the FUEL screen shouldn't interrupt the float, shows %s" % office().payout_text())
	await press(&"ui_down")
	await press(&"ui_down")
	await press(&"ui_accept")
	check(office().popup_text() == "BUY 1 000 L FOR €900?", "€0.90 / L at the Valley, got %s" % office().popup_text())
	await press(&"ui_accept")
	check(economy().balance == before + PAID - 900, "the fuel should be paid from the real balance")
	check(office().payout_left() > 0, "the float should still be counting")
	check_adds_up("right after buying fuel")
	await seconds(GONE_AT)
	check(office().balance_text() == Economy.eur(before + PAID - 900), "the end should be the real balance, shows %s"
		% office().balance_text())


func test_a_0_euro_payout_pulses_and_fades_without_counting() -> void:
	var before := economy().balance
	await unload_in_workshop(Location.MINE)
	check(office().payout_text() == "+€0", "a wrong pad pays +€0, shows %s" % office().payout_text())
	await seconds(GONE_AT / 2.0)
	check(office().payout_text() == "+€0", "+€0 should stay, shows %s" % office().payout_text())
	check(office().balance_text() == Economy.eur(before), "the header shouldn't change, shows %s" % office().balance_text())
	await seconds(GONE_AT / 2.0 + 0.1)
	check(office().payout_text() == "", "the float should be gone, shows %s" % office().payout_text())


func test_leaving_the_workshop_mid_transfer_takes_the_float_away() -> void:
	var before := economy().balance
	await unload_in_workshop()
	await seconds(COUNTING_AT + 0.3)
	await press(&"ui_cancel")
	await wait_for_terminal()
	check(office().payout_text() == "", "the float should go with the Workshop, shows %s" % office().payout_text())
	await press(&"office")
	await wait_for_terminal()
	check(office().showing and office().in_workshop(), "O should open the Workshop again")
	check(office().payout_text() == "", "no float should come back, shows %s" % office().payout_text())
	check(office().balance_text() == Economy.eur(before + PAID), "the header should show the real balance, shows %s"
		% office().balance_text())


func test_unloading_over_the_workshop_question_floats_only_over_the_ship() -> void:
	await land_with_contract()
	await unloaded()
	check(office().popup == Office.PopupKind.ENTER_WORKSHOP, "the question should still be up")
	check(office().payout_text() == "", "no Terminal float behind the question, shows %s" % office().payout_text())
	check(hud().payout == "+€42 000", "the HUD should float the payout, shows %s" % hud().payout)
	await enter_workshop()
	check(office().payout_text() == "", "entering afterwards shows no float, shows %s" % office().payout_text())


func test_unloading_in_the_flight_view_floats_only_over_the_ship() -> void:
	await land_with_contract()
	await decline_workshop()
	await unloaded()
	check(office().payout_text() == "", "no Terminal float in the flight view, shows %s" % office().payout_text())
	check(hud().payout == "+€42 000", "the HUD should float the payout, shows %s" % hud().payout)
