extends "res://tests/scene_test.gd"
# Buying and selling Goods at the station's Market: the open row, the Crates control, deals priced
# Crate by Crate, the Bank account, the Credit limit, Goods in the Load and in the Career save.

const ALLOYS_ROW := 3


func test_return_on_a_name_opens_its_row_with_the_crates_aboard_and_the_crates_control() -> void:
	await open_trade()
	await walk_to_row(ALLOYS_ROW)
	await press(&"ui_accept")
	check(trade().open_rows() == [ALLOYS_ROW], "Return on ALLOYS should open its row")
	check(office().key_hint() == "UP DOWN MOVE   RETURN CLOSE   ESC BACK", "got hint %s" % office().key_hint())
	check(trade().aboard_text() == "ABOARD 0", "the open row should read ABOARD 0, got %s" % trade().aboard_text())
	check(trade().crates_text() == "< 0 CRATES >", "the Crates control should start at 0, got %s" % trade().crates_text())
	await press(&"ui_down")
	check(trade().on_control(), "Down from an open row's name should reach its Crates control")
	check(office().key_hint() == "← → CRATES   UP DOWN MOVE   RETURN DEAL   ESC BACK", "got hint %s" % office().key_hint())
	await press(&"ui_right")
	check(trade().crates_text() == "< BUY +1 >", "Right should buy one Crate, got %s" % trade().crates_text())
	# The station produces Alloys: 3 000 × 0.7 = 2 100, asked at × 1.05.
	check(trade().total_text() == "TOTAL €2 205", "one Crate of Alloys should total €2 205, got %s" % trade().total_text())
	await press(&"ui_left")
	await press(&"ui_left")
	check(trade().crates_text() == "< 0 CRATES >", "Left should stop at the Crates aboard (none), got %s" % trade().crates_text())
	await press(&"ui_up")
	check(not trade().on_control() and trade().selected_row() == ALLOYS_ROW, "Up should go back to the row's name")
	await press(&"ui_accept")
	check(trade().open_rows().is_empty(), "Return on the name again should close the row")


func test_a_purchase_asks_first_is_priced_crate_by_crate_and_puts_the_crates_aboard() -> void:
	await open_alloys_control()
	for i in 3:
		await press(&"ui_right")
	# Each Crate pushes the Middle price up by ×1.004 before the next: 2 100, 2 108.4, 2 116.83,
	# asked at ×1.05 and rounded: €2 205 + €2 214 + €2 223.
	check(trade().total_text() == "TOTAL €6 642", "three Crates should total €6 642, got %s" % trade().total_text())
	await press(&"ui_accept")
	check(office().popup == Office.PopupKind.CONFIRM and office().popup_text() == "BUY 3 ALLOYS FOR €6 642?",
		"Return on the control should ask BUY 3 ALLOYS FOR €6 642?, got %s" % office().popup_text())
	check(office().popup_warning() == "", "a purchase that stays above €0 should warn of nothing")
	var mass := lander().total_mass()
	await press(&"ui_accept")
	check(economy().balance == 20000 - 6642, "Yes should pay €6 642 at once, balance %d" % economy().balance)
	check(trade().aboard_text() == "ABOARD 3" and trade().rows()[ALLOYS_ROW][4] == "3",
		"the three Crates should be aboard, got %s and %s" % [trade().aboard_text(), trade().rows()[ALLOYS_ROW][4]])
	check(trade().crates_text() == "< 0 CRATES >", "the control should go back to 0 after the deal")
	check_near(lander().total_mass() - mass, 300.0, 0.01, "three 100 kg Crates should add to the ship's mass")
	# The Saturation stays: 2 100 × 1.004³ = 2 125.28, asked at ×1.05.
	check(trade().rows()[ALLOYS_ROW][2] == "€2 232", "the ask should have risen to €2 232, got %s" % trade().rows()[ALLOYS_ROW][2])
	await press(&"ui_cancel")
	await open_bank_account()
	check(office().bank_account.rows()[0] == "GOODS  STATION  BUY 3 ALLOYS  SHIP  -€6 642",
		"the deal should be one Bank account line, got %s" % office().bank_account.rows()[0])
	await press(&"ui_accept")
	var details := office().bank_account.details(0)
	check(details == PackedStringArray(["COMMODITY ALLOYS", "CRATES 3", "SHIP SPARROW 1", "PRICE €2 205 TO €2 223",
		"AVERAGE €2 214 / CRATE"]), "the line should open to its deal, got %s" % [details])


func test_a_sale_pays_crate_by_crate_and_takes_the_crates_off() -> void:
	hangar().load_goods(hangar().in_service, Commodity.ALLOYS, 5)
	await open_alloys_control()
	check(trade().aboard_text() == "ABOARD 5", "five Crates should be aboard, got %s" % trade().aboard_text())
	for i in 7:
		await press(&"ui_left")
	check(trade().crates_text() == "< SELL -5 >", "Left should stop at the five Crates aboard, got %s" % trade().crates_text())
	for i in 3:
		await press(&"ui_right")
	# Each Crate sold divides the Middle price by 1.004 before the next: 2 100, 2 091.63, paid at ×0.95
	# and rounded: €1 995 + €1 987.
	check(trade().total_text() == "YOU GET €3 982", "two Crates should get €3 982, got %s" % trade().total_text())
	await press(&"ui_accept")
	check(office().popup_text() == "SELL 2 ALLOYS FOR €3 982?", "Return should ask SELL 2 ALLOYS FOR €3 982?, got %s" % office().popup_text())
	await press(&"ui_accept")
	check(economy().balance == 20000 + 3982, "Yes should pay €3 982 in, balance %d" % economy().balance)
	check(trade().aboard_text() == "ABOARD 3", "three Crates should be left, got %s" % trade().aboard_text())
	await press(&"ui_cancel")
	await open_bank_account()
	check(office().bank_account.rows()[0] == "GOODS  STATION  SELL 2 ALLOYS  SHIP  €3 982",
		"the sale should be one Bank account line, got %s" % office().bank_account.rows()[0])


func test_a_purchase_may_go_down_to_the_credit_limit_and_no_further() -> void:
	check_credit_text_at(20000, "")
	check_credit_text_at(19999, "CREDIT €39 999")
	economy().balance = -15000
	await open_alloys_control()
	check(trade().credit_text() == "CREDIT €5 000", "€5 000 of the Credit limit should be left, got %s" % trade().credit_text())
	for i in 3:
		await press(&"ui_right")
	check(trade().reason() == "NOT ENOUGH CREDIT: €1 642 SHORT",
		"€6 642 is €1 642 past the Credit limit, got %s" % trade().reason())
	await press(&"ui_accept")
	check(office().popup == Office.PopupKind.NONE, "a deal past the Credit limit should be refused, not asked")
	check(office().notice() == "NOT ENOUGH CREDIT: €1 642 SHORT" and office().notice_red, "Return should show the reason in red")
	await press(&"ui_left")
	check(trade().reason() == "", "two Crates (€4 419) fit in the Credit limit, got %s" % trade().reason())
	await press(&"ui_accept")
	check(office().popup_text() == "BUY 2 ALLOYS FOR €4 419?" and office().popup_warning() == "THIS LEAVES YOU AT -€19 419",
		"the confirm should warn of the debt, got %s / %s" % [office().popup_text(), office().popup_warning()])
	await press(&"ui_accept")
	check(economy().balance == -19419, "Yes should take the balance into debt, got %d" % economy().balance)
	check(trade().credit_text() == "CREDIT €581", "€581 of the Credit limit should be left, got %s" % trade().credit_text())


func test_selling_works_deep_in_debt() -> void:
	hangar().load_goods(hangar().in_service, Commodity.ALLOYS, 1)
	economy().balance = -30000
	await open_alloys_control()
	check(trade().credit_text() == "CREDIT €0", "no credit should be left past the limit, got %s" % trade().credit_text())
	await press(&"ui_left")
	check(trade().reason() == "", "a sale should never be refused, got %s" % trade().reason())
	await press(&"ui_accept")
	check(office().popup_warning() == "", "a sale should warn of nothing")
	await press(&"ui_accept")
	check(economy().balance == -30000 + 1995, "the sale should pay €1 995, balance %d" % economy().balance)


func test_goods_count_in_the_load_the_fuel_cap_and_the_room_beside_contract_cargo() -> void:
	# A Sparrow: 10 000 kg dry, 22 000 kg Maximum weight, 8 000 kg maximum capacity, a 4 800 kg Tank.
	hangar().load_goods(hangar().in_service, Commodity.ORE, 75)
	check_near(lander().total_mass(), 10000.0 + 4800.0 + 7500.0, 0.01, "75 Crates should weigh 7 500 kg in the ship's mass")
	await open_transport_offers()
	# 22 000 - 10 000 - 7 500 leaves 4 500 kg (5 625 l) of fuel, and no cargo beside a full Tank.
	check(offers().red_summary_lines() == PackedStringArray(["CARGO 0/0 KG", "FUEL LIMITED: 5 625/6 000 L"]),
		"the Goods should limit the fuel and the full-Tank cargo, got %s" % offers().red_summary_lines())
	var too_big := known_offer(0, 600.0)
	var fits := known_offer(0, 300.0)
	economy().put_offer(too_big)
	economy().put_offer(fits)
	check(reason_for(too_big) == "OVERLOADED", "600 kg of cargo can't join 7 500 kg of Goods in 8 000 kg, got %s" % reason_for(too_big))
	check(reason_for(fits) == "", "300 kg of cargo fits beside the Goods, got %s" % reason_for(fits))
	await accept(fits)
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_alloys_control()
	for i in 5:
		await press(&"ui_right")
	check(trade().crates_text() == "< BUY +2 >", "the Room beside 75 Crates and a 300 kg Contract is 2 Crates, got %s" % trade().crates_text())


func test_goods_stay_aboard_through_unloading_at_the_wrong_pad_and_a_free_flight() -> void:
	hangar().load_goods(hangar().in_service, Commodity.WATER, 10)
	var offer := known_offer(1, 500.0)
	offer.destination = Location.MINE
	await type_keys("TESTER")
	await start_loading([offer])
	while economy().phase == Economy.Phase.LOADING:
		await frames(1)
	check_near(lander().load_mass, 1000.0 + 80.0 + 500.0, 0.01, "the Load should be the Goods and the Contract load")
	clock().move_to(Location.VALLEY)
	place(Vector2(pad_x(), World.GROUND_BOTTOM_Y - 400.0))
	await back_to_pad()
	await decline_workshop()
	while economy().phase == Economy.Phase.UNLOADING:
		await frames(1)
	check(economy().transactions[0].wrong_destination(), "the Contract should have been unloaded at the wrong pad")
	check_near(lander().load_mass, 1000.0, 0.01, "Unloading should take off only the Contract load, not the Goods")
	await choose_tester_option("BACK TO STATION")
	await close_tester_panel()
	await seconds(0.5)
	check(office().popup == Office.PopupKind.ENTER_OFFICE, "docking should ask ENTER THE OFFICE?")
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_transport_offers()
	await press(&"ui_right")
	check(offers().start_text() == "START", "without Contracts the button should start a free flight")
	await press(&"ui_accept")
	await wait_for_terminal()
	await undock()
	await seconds(1.0)
	check_near(lander().load_mass, 1000.0, 0.01, "the Goods should fly a free flight")


func test_goods_stay_aboard_when_a_mission_is_cancelled_and_after_recovery_when_stranded() -> void:
	hangar().load_goods(hangar().in_service, Commodity.WATER, 10)
	await start_loading([known_offer(1, 0.0)])
	while economy().phase == Economy.Phase.LOADING:
		await frames(1)
	await undock()
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_transport_offers()
	await press(&"ui_right")
	check(offers().start_text() == "CANCEL MISSION", "the button should read CANCEL MISSION")
	await press(&"ui_accept")
	await press(&"ui_left")
	await press(&"ui_accept")
	check(economy().phase == Economy.Phase.NONE, "Yes should cancel the mission")
	check_near(lander().load_mass, 1000.0, 0.01, "cancelling should take off only the Contract load")
	await leave_office()
	await undock()
	place(Vector2(pad_x() + 500.0, world().location.ground_y - hull_bottom() - 4.0), Vector2(0, 10))
	lander().fuel = 0.0
	for i in roundi(5.0 * PHYSICS_FPS):
		if lander().state == Lander.State.STRANDED:
			break
		await frames(1)
	check(lander().state == Lander.State.STRANDED, "resting off the pad with an empty tank should be Stranded")
	await press(&"restart")
	await wait_for_terminal()
	check(office().showing, "R should recover the ship to the Office")
	await open_trade()
	check(trade().rows()[0][4] == "10", "the ten Crates of Water should come back with the ship, got %s" % trade().rows()[0][4])


func test_continue_brings_back_the_goods_aboard_and_the_market_they_moved() -> void:
	await open_alloys_control()
	for i in 3:
		await press(&"ui_right")
	await press(&"ui_accept")
	await press(&"ui_accept")
	check(trade().rows()[ALLOYS_ROW] == PackedStringArray(["ALLOYS", "", "€2 232", "€2 019", "3"]),
		"three Alloys should be aboard at a risen price, got %s" % trade().rows()[ALLOYS_ROW])
	await frames(1)
	check(int(read_save().get("version", 0)) == CareerSave.VERSION, "the save should be the current version, got %s" % read_save().get("version"))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_trade()
	check(trade().rows()[ALLOYS_ROW] == PackedStringArray(["ALLOYS", "", "€2 232", "€2 019", "3"]),
		"CONTINUE should bring back the Crates and the Saturation, got %s" % trade().rows()[ALLOYS_ROW])
	check_near(lander().load_mass, 300.0, 0.01, "the restored Goods should be in the Load")
	await press(&"ui_cancel")
	await open_bank_account()
	await press(&"ui_accept")
	check(office().bank_account.rows()[0] == "GOODS  STATION  BUY 3 ALLOYS  SHIP  -€6 642"
		and office().bank_account.details(0)[3] == "PRICE €2 205 TO €2 223",
		"the deal's line should come back, got %s / %s" % [office().bank_account.rows()[0], office().bank_account.details(0)])


func test_an_older_save_continues_with_empty_holds_and_a_fresh_market() -> void:
	await plant_save(JSON.stringify({"version": 2, "economy": {"balance": 31000}, "hangar": {"ships": [
		{"type": "Sparrow", "name": "SPARROW 1", "fuel": 4000.0, "condition": 1.0, "upgrades": []}],
		"in_service": 0, "last_numbers": {"Sparrow": 1}}}))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().balance == 31000, "a version 2 save should load, balance %d" % economy().balance)
	await open_trade()
	# A fresh Market: each price at a random point in its band (Alloys at the station: €2 205 ± 12%).
	var alloys := market().ask(Market.STATION, Commodity.ALLOYS)
	check(trade().rows()[ALLOYS_ROW][4] == "0" and alloys >= 1940 and alloys <= 2470 and alloys != 2205,
		"an older save should have an empty hold and a fresh Market, got %s" % trade().rows()[ALLOYS_ROW])
	check_near(lander().load_mass, 0.0, 0.01, "an empty hold should weigh nothing")


func check_credit_text_at(balance: int, expected: String) -> void:
	economy().balance = balance
	check(trade().credit_text() == expected, "at %d the Credit line should read '%s', got '%s'" % [balance, expected, trade().credit_text()])


# TRADE, Down to ALLOYS, Return to open it and Down to its Crates control.
func open_alloys_control() -> void:
	await open_trade()
	await walk_to_row(ALLOYS_ROW)
	await press(&"ui_accept")
	await press(&"ui_down")
	check(trade().on_control(), "Down should reach the open row's Crates control")


func open_trade() -> void:
	await open_tile(2)


func walk_to_row(index: int) -> void:
	for i in index:
		await press(&"ui_down")
	check(trade().selected_row() == index, "Down should reach row %d" % index)
