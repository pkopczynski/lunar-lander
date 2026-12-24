extends "res://tests/scene_test.gd"
# Crate condition: hits and Hard landings wear down Delicate and Fragile Crates (×1 and ×2 the
# ship's Condition loss), a Crate at 0% is lost, a crash loses every Crate, damaged Crates sell for
# their price × their condition, worst first, and the condition is kept through Repair, a Ship swap
# and the Career save.

const WATER_ROW := 0
const FOOD_ROW := 2
const ELECTRONICS_ROW := 5
# The Sparrow's hull bottom is 14 px below its origin; off the pad, the Valley's ground.
const RESTING_Y := World.GROUND_TOP_Y - 14.0
const OFF_PAD := 400.0


func test_a_hard_landing_wears_delicate_and_fragile_crates_but_never_sturdy_ones() -> void:
	await type_keys("TESTER")
	await choose_ship()
	var ship := hangar().in_service
	hangar().load_goods(ship, Commodity.WATER, 4)
	hangar().load_goods(ship, Commodity.FOOD, 4)
	hangar().load_goods(ship, Commodity.ELECTRONICS, 4)
	# Sideways (32.2 − 25) / (40 − 25) × 25% = 12% off the ship: Food −12%, Electronics −24%.
	await touch_down(10.0, 32.2)
	check(lander().state == Lander.State.LANDED, "the Hard landing should land, says %s" % message())
	await back_at_the_office()
	await open_trade()
	check(trade().damaged_text(WATER_ROW) == "", "Water is Sturdy: none damaged, got %s" % trade().damaged_text(WATER_ROW))
	check(trade().damaged_text(FOOD_ROW) == "4 DAMAGED", "got %s" % trade().damaged_text(FOOD_ROW))
	check(trade().damaged_text(ELECTRONICS_ROW) == "4 DAMAGED", "got %s" % trade().damaged_text(ELECTRONICS_ROW))
	await open_row(FOOD_ROW)
	check(trade().condition_text() == "4 DAMAGED, SELL AT 88%", "got %s" % trade().condition_text())
	check_blocks([0.88, 0.88, 0.88, 0.88])
	await press(&"ui_accept")
	await open_row(ELECTRONICS_ROW)
	check(trade().condition_text() == "4 DAMAGED, SELL AT 76%", "got %s" % trade().condition_text())
	await press(&"ui_accept")
	await open_row(WATER_ROW)
	check(trade().condition_text() == "4 INTACT", "got %s" % trade().condition_text())
	check_blocks([1.0, 1.0, 1.0, 1.0])


func test_a_hit_off_the_pad_wears_delicate_and_fragile_crates_but_never_sturdy_ones() -> void:
	await choose_ship()
	var ship := hangar().in_service
	hangar().load_goods(ship, Commodity.WATER, 2)
	hangar().load_goods(ship, Commodity.FOOD, 2)
	hangar().load_goods(ship, Commodity.ELECTRONICS, 2)
	# Off the pad at 40 px/s: (40 − 15) / (120 − 15) × 50% ≈ 11.9% off the ship: Food −11.9%,
	# Electronics −23.8%.
	place(Vector2(pad_x() + OFF_PAD, RESTING_Y - 0.5), Vector2(0.0, 40.0))
	for i in 30:
		await frames(1)
		if ship.condition < 1.0:
			break
	check(lander().state == Lander.State.FLYING, "the hit should leave the ship flying, says %s" % message())
	check_near(ship.condition, 0.881, 0.005, "the ship's Condition after the hit")
	check(ship.conditions(Commodity.WATER) == [1.0, 1.0], "Water is Sturdy: no wear, got %s" % [ship.conditions(Commodity.WATER)])
	for crate in ship.conditions(Commodity.FOOD):
		check_near(crate, 0.881, 0.005, "a Delicate Food Crate wears by the ship's loss")
	for crate in ship.conditions(Commodity.ELECTRONICS):
		check_near(crate, 0.762, 0.01, "a Fragile Electronics Crate wears by twice the ship's loss")


func test_a_crate_worn_to_nothing_is_lost_without_a_transaction() -> void:
	await choose_ship()
	var ship := hangar().in_service
	hangar().load_goods(ship, Commodity.ELECTRONICS, 3, 0.4)
	hangar().load_goods(ship, Commodity.ELECTRONICS, 2)
	var rows := economy().transactions.size()
	# Off the pad at 60 px/s: (60 − 15) / (120 − 15) × 50% ≈ 21% off the ship, ≈ 43% off Electronics.
	place(Vector2(pad_x() + OFF_PAD, RESTING_Y - 0.5), Vector2(0.0, 60.0))
	for i in 30:
		await frames(1)
		if ship.condition < 1.0:
			break
	check(lander().state == Lander.State.FLYING, "the hit should leave the ship flying, says %s" % message())
	check(message() == "3 CRATES LOST", "the flight message should say 3 CRATES LOST, got '%s'" % message())
	check(ship.crates(Commodity.ELECTRONICS) == 2, "the three worn Crates should be gone, %d left" % ship.crates(Commodity.ELECTRONICS))
	check(economy().transactions.size() == rows, "a lost Crate should make no Transaction")
	check_near(lander().load_mass, 200.0, 0.01, "the lost Crates should leave the Load")
	await seconds(4.0)
	check(message() == "", "the flight message should fade, still '%s'" % message())


func test_a_crash_loses_every_crate_aboard() -> void:
	await choose_ship()
	var ship := hangar().in_service
	hangar().load_goods(ship, Commodity.ORE, 8)
	hangar().load_goods(ship, Commodity.FOOD, 4)
	await crash_in_deep_space()
	check(message() == "Crashed!\n12 CRATES LOST\nPress R for recovery", "got '%s'" % message())
	await recover()
	await open_trade()
	check(trade().rows()[1][4] == "0" and trade().rows()[FOOD_ROW][4] == "0", "the Wreck should hold no Goods")
	check_near(lander().load_mass, 0.0, 0.01, "the Load should hold no Goods")


func test_stranded_keeps_every_crate_at_its_condition() -> void:
	await choose_ship()
	var ship := hangar().in_service
	hangar().load_goods(ship, Commodity.FOOD, 2)
	hangar().load_goods(ship, Commodity.FOOD, 1, 0.5)
	place(Vector2(pad_x() + OFF_PAD, RESTING_Y - 0.5), Vector2.ZERO)
	lander().fuel = 0.0
	for i in roundi(5.0 * PHYSICS_FPS):
		if lander().state == Lander.State.STRANDED:
			break
		await frames(1)
	check(lander().state == Lander.State.STRANDED, "resting off the pad with an empty tank should be Stranded")
	await press(&"restart")
	await wait_for_terminal()
	await open_trade()
	await open_row(FOOD_ROW)
	check(trade().condition_text() == "2 INTACT   1 DAMAGED, SELL AT 50%", "Stranded should keep the Crates, got %s" % trade().condition_text())


func test_a_sale_takes_the_worst_crates_first_at_their_condition() -> void:
	var ship := hangar().in_service
	hangar().load_goods(ship, Commodity.FOOD, 1)
	hangar().load_goods(ship, Commodity.FOOD, 2, 0.4)
	hangar().load_goods(ship, Commodity.FOOD, 1, 0.62)
	await open_trade()
	await open_row(FOOD_ROW)
	check(trade().condition_text() == "1 INTACT   3 DAMAGED, SELL AT 40-62%", "got %s" % trade().condition_text())
	check_blocks([1.0, 0.62, 0.4, 0.4])
	await press(&"ui_down")
	await press(&"ui_left")
	await press(&"ui_left")
	# The station pays €2 280 for Food (neutral), then €2 271 once one is sold; both Crates at 40%.
	check(trade().total_text() == "YOU GET €1 820", "two Crates at 40%% should get €912 + €908, got %s" % trade().total_text())
	await press(&"ui_accept")
	await press(&"ui_accept")
	check(economy().balance == 20000 + 1820, "the sale should pay €1 820, balance %d" % economy().balance)
	check(trade().condition_text() == "1 INTACT   1 DAMAGED, SELL AT 62%", "the worst should be gone, got %s" % trade().condition_text())
	await press(&"ui_cancel")
	await open_bank_account()
	await press(&"ui_accept")
	var details := office().bank_account.details(0)
	check(details == PackedStringArray(["COMMODITY FOOD", "CRATES 2", "SHIP SPARROW 1", "PRICE €912 TO €908",
		"AVERAGE €910 / CRATE", "CONDITION 2 @ 40%"]), "the sale should show its Crates' condition, got %s" % [details])


func test_crate_condition_outlasts_repair_and_a_ship_swap() -> void:
	var sparrow := hangar().in_service
	hangar().load_goods(sparrow, Commodity.FOOD, 2, 0.5)
	sparrow.condition = 0.5
	await swap_to(ShipType.MULE)
	await open_hangar()
	await open_ship_page(sparrow)
	await select_action(HangarScreen.Action.REPAIR)
	await press(&"ui_accept")
	check(sparrow.condition == 1.0, "REPAIR should restore the ship, Condition %s" % sparrow.condition)
	for i in 4:
		if office().screen == Office.Screen.MAIN:
			break
		await press(&"ui_cancel")
	check(office().screen == Office.Screen.MAIN, "Escape should lead back to the main screen")
	await swap_to(ShipType.SPARROW)
	await open_trade()
	await open_row(FOOD_ROW)
	check(trade().condition_text() == "2 DAMAGED, SELL AT 50%", "the Crates should keep their condition, got %s" % trade().condition_text())


func test_continue_brings_back_each_crates_condition() -> void:
	var ship := hangar().in_service
	hangar().load_goods(ship, Commodity.ELECTRONICS, 3)
	hangar().load_goods(ship, Commodity.ELECTRONICS, 1, 0.38)
	await frames(1)
	check(int(read_save().get("version", 0)) >= 4, "the save should be version 4 or later, got %s" % read_save().get("version"))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_trade()
	check(trade().damaged_text(ELECTRONICS_ROW) == "1 DAMAGED", "got %s" % trade().damaged_text(ELECTRONICS_ROW))
	await open_row(ELECTRONICS_ROW)
	check(trade().condition_text() == "3 INTACT   1 DAMAGED, SELL AT 38%", "got %s" % trade().condition_text())


func test_a_version_3_save_keeps_its_goods_as_intact_crates() -> void:
	await plant_save(JSON.stringify({"version": 3, "economy": {"balance": 31000}, "hangar": {"ships": [
		{"type": "Sparrow", "name": "SPARROW 1", "fuel": 4000.0, "condition": 1.0, "upgrades": [],
			"goods": {"FOOD": 5, "ORE": 2}}], "in_service": 0, "last_numbers": {"Sparrow": 1}}, "market": {}}))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_trade()
	check(trade().rows()[FOOD_ROW][4] == "5" and trade().rows()[1][4] == "2", "the Goods should come back")
	await open_row(FOOD_ROW)
	check(trade().condition_text() == "5 INTACT", "a version 3 save's Crates are intact, got %s" % trade().condition_text())


# From a pad: No to the Workshop, BACK TO STATION, Yes to the Office.
func back_at_the_office() -> void:
	await decline_workshop()
	await choose_tester_option("BACK TO STATION")
	await close_tester_panel()
	await seconds(0.5)
	check(office().popup == Office.PopupKind.ENTER_OFFICE, "docking should ask ENTER THE OFFICE?")
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()


# Walks the Market's cursor to a row's name and opens it.
func open_row(index: int) -> void:
	for i in 2 * Commodity.ALL.size():
		if trade().selected_row() < index or trade().on_control():
			await press(&"ui_down")
		elif trade().selected_row() > index:
			await press(&"ui_up")
	check(trade().selected_row() == index and not trade().on_control(), "the cursor should reach row %d's name" % index)
	await press(&"ui_accept")
	check(index in trade().open_rows(), "Return should open row %d" % index)


func check_blocks(expected: Array) -> void:
	var blocks := trade().crate_blocks()
	var same := blocks.size() == expected.size()
	for i in mini(blocks.size(), expected.size()):
		same = same and absf(blocks[i] - expected[i]) < 0.005
	check(same, "the open row's blocks should be %s, got %s" % [expected, blocks])
