extends "res://tests/scene_test.gd"
# Upgrades: the UPGRADES screen of a Ship page, buying an Upgrade offer, what a fitted upgrade
# changes on the ship and in flight, REPLACES, the blocked offers, and value with upgrades. Removing
# them is in test_upgrade_removal.gd.


func test_the_upgrades_screen_lists_offers_by_category_priced_for_the_ship_type() -> void:
	await open_upgrades(hangar().in_service)
	check(office().screen_title() == "HANGAR // SPARROW 1 // UPGRADES", "title, got %s" % office().screen_title())
	var expected := PackedStringArray(["FLIGHT AIDS", "STRONGER ENGINE  €100 000", "LANDING PARACHUTE  €60 000",
		"SIDE THRUSTERS  €75 000", "REVERSE THRUST  €60 000", "CAPACITY", "LARGER TANK  €50 000",
		"FUEL SYSTEM", "FUEL-EFFICIENT ENGINE  €75 000", "MODERN FUEL SYSTEM  €150 000", "PAINT", "RED PAINT  €10 000",
		"BLUE PAINT  €10 000", "YELLOW PAINT  €10 000"])
	check(upgrades_screen().rows() == expected, "the Sparrow's offers, got %s" % upgrades_screen().rows())
	await press(&"ui_cancel")
	check(office().screen == Office.Screen.SHIP_PAGE and hangar_screen().action == HangarScreen.Action.UPGRADES,
		"Escape should go back to the Ship page on UPGRADES")
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	var halo := hangar().buy(ShipType.HALO)
	await open_upgrades(halo)
	check(upgrades_screen().rows()[1] == "STRONGER ENGINE  €250 000", "a Halo's upgrades cost ×2.5, got %s" % upgrades_screen().rows())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	var mule := hangar().buy(ShipType.MULE)
	await open_upgrades(mule)
	check(upgrades_screen().rows()[6] == "LARGER TANK  €65 000", "a Mule's upgrades cost ×1.3, got %s" % upgrades_screen().rows())


# STRONGER ENGINE on a Sparrow: €100 000, +4% dry mass (400 kg), thrust and burn ×1.25.
func test_buying_an_upgrade_charges_it_fits_it_and_the_ship_flies_with_it() -> void:
	economy().balance = 200000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await select_upgrade("STRONGER ENGINE")
	var expected_detail := PackedStringArray(["STRONGER ENGINE", "THRUST ×1.25   BURN ×1.25", "DRY MASS +400 KG",
		"CARGO 7 200 -> 6 800 KG", "PRICE €100 000"])
	check(upgrades_screen().detail_lines() == expected_detail, "the offer's detail, got %s" % upgrades_screen().detail_lines())
	await press(&"ui_accept")
	check(office().popup_text() == "BUY STRONGER ENGINE FOR €100 000?", "Return should ask first, asks %s" % office().popup_text())
	check(office().popup_warning() == "", "nothing is replaced, warns '%s'" % office().popup_warning())
	await press(&"ui_accept")
	check(economy().balance == 100000, "the upgrade should cost €100 000, balance %s" % economy().balance)
	check(office().notice() == "STRONGER ENGINE FITTED TO SPARROW 1", "a notice should confirm, got '%s'" % office().notice())
	check(upgrades_screen().rows()[1] == "STRONGER ENGINE  FITTED  X", "the offer should read FITTED  X, rows %s" % upgrades_screen().rows())
	await press(&"ui_accept")
	check(office().popup_text() == "REMOVE STRONGER ENGINE FOR €75 000?",
		"Return on a fitted upgrade offers to remove it rather than buy it again, asks %s" % office().popup_text())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	var page := hangar_screen().page_lines()
	check(page.has("STRONGER ENGINE") and not page.has(HangarScreen.NO_UPGRADES), "the Ship page lists it, got %s" % page)
	check(page.has("DRY MASS 10 400 KG") and page.has("CARGO 6 800 KG") and page.has("VALUE €350 000"),
		"dry mass, cargo and value follow the upgrade, got %s" % page)
	await press(&"ui_cancel")
	check(hangar_screen().rows()[0].ends_with("  1"), "the Hangar counts one upgrade, got %s" % hangar_screen().rows()[0])
	await press(&"ui_cancel")
	await open_bank_account()
	check(office().bank_account.rows()[0] == "UPGRADE — SPARROW 1  SHIP  -€100 000",
		"the upgrade should be the newest Transaction, rows %s" % office().bank_account.rows())
	await press(&"ui_cancel")
	await leave_office()
	var upgraded := await thrust_burst()
	await start_over()
	await choose_ship()
	var bare := await thrust_burst()
	# Thrust ×1.25 over 15 200 kg instead of 14 800 kg; burn ×1.25 grows with the weight.
	check_near(upgraded.x / bare.x, 1.25 * 14800.0 / 15200.0, 0.01, "thrust ×1.25 at the heavier weight")
	check_near(upgraded.y / bare.y, 1.25 * 15200.0 / 14800.0, 0.01, "burn ×1.25 at the heavier weight")


# Half a second of full thrust from rest in deep space, with a full tank: x the speed gained, y the
# fuel burnt.
func thrust_burst() -> Vector2:
	var ship := lander()
	place(Vector2(World.WORLD_WIDTH / 4.0, World.BORDER_Y - 600.0))
	var fuel := ship.fuel
	hold(&"ui_up")
	await seconds(0.5)
	release(&"ui_up")
	return Vector2(ship.velocity.length(), fuel - ship.fuel)


# A Mule's upgrades cost ×1.3: FUEL-EFFICIENT ENGINE €97 500 (unflown, it refunds 75%: €73 125),
# MODERN FUEL SYSTEM €195 000.
func test_modern_fuel_system_replaces_the_fuel_efficient_engine_for_its_removal_refund() -> void:
	var mule := hangar().buy(ShipType.MULE)
	economy().balance = 300000
	await open_upgrades(mule)
	await buy_upgrade("FUEL-EFFICIENT ENGINE")
	check(economy().balance == 202500, "€97 500 for a Mule, balance %s" % economy().balance)
	var value_with_one := mule.value()
	check(value_with_one == 497500, "its value counts the upgrade, value %s" % value_with_one)
	await select_upgrade("MODERN FUEL SYSTEM")
	check(upgrades_screen().detail_lines().has("REPLACES FUEL-EFFICIENT ENGINE"),
		"the offer should say what it replaces, got %s" % upgrades_screen().detail_lines())
	await press(&"ui_accept")
	check(office().popup_text() == "BUY MODERN FUEL SYSTEM FOR €195 000?", "asks %s" % office().popup_text())
	check(office().popup_warning() == "IT REPLACES FUEL-EFFICIENT ENGINE: REFUND €73 125", "warns '%s'" % office().popup_warning())
	await press(&"ui_accept")
	check(economy().balance == 80625, "the replaced engine's removal refund is paid, balance %s" % economy().balance)
	check(upgrades_screen().rows().has("FUEL-EFFICIENT ENGINE  €97 500") and upgrades_screen().rows().has("MODERN FUEL SYSTEM  FITTED  X"),
		"the replaced engine is on offer again, rows %s" % upgrades_screen().rows())
	check(mule.value() == 595000, "value counts only the fitted system, value %s" % mule.value())
	await press(&"ui_cancel")
	check(hangar_screen().fitted_lines() == PackedStringArray(["MODERN FUEL SYSTEM"]),
		"only the new system is fitted, got %s" % hangar_screen().fitted_lines())
	# Half the Mule's €400 000 and the system's unflown refund, 75% of €195 000.
	check(hangar_screen().label_of(HangarScreen.Action.SELL) == "SELL €346 250",
		"the sale price counts the fitted upgrade's removal refund, actions %s" % hangar_screen().actions())


# LARGER TANK on a Sparrow: 6 000 L → 9 000 L, +300 kg dry mass.
func test_a_larger_tank_raises_the_fuel_cap_and_lowers_the_full_tank_cargo() -> void:
	economy().balance = 60000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await select_upgrade("LARGER TANK")
	check(upgrades_screen().detail_lines().has("CARGO 7 200 -> 4 500 KG"),
		"a bigger tank and more dry mass leave less cargo, got %s" % upgrades_screen().detail_lines())
	await press(&"ui_accept")
	await press(&"ui_accept")
	await press(&"ui_cancel")
	check(hangar_screen().page_lines().has("FUEL 6 000 / 9 000 L"), "the tank holds 9 000 L, got %s" % hangar_screen().page_lines())
	await select_action(HangarScreen.Action.FUEL)
	check(fuel_screen().lines()[1] == "FUEL CAP 9 000 L (7 200 KG)", "the fuel cap follows the tank, got %s" % fuel_screen().lines())
	await press(&"ui_down")
	await press(&"ui_accept")
	await press(&"ui_accept")
	check(office().popup_text() == "BUY 3 000 L FOR €1 800?", "FULL fills the bigger tank, asks %s" % office().popup_text())


func test_upgrades_are_blocked_with_contracts_on_the_ship_in_service_but_not_in_a_berth() -> void:
	economy().balance = 500000
	var mule := hangar().buy(ShipType.MULE)
	economy().put_offer(known_offer(1, 0.0))
	await open_transport_offers()
	await accept(economy().offers.back())
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_upgrades(hangar().in_service)
	check(upgrades_screen().reason() == HangarScreen.CONTRACTS_LOCK, "the ship in service is locked, reason '%s'" % upgrades_screen().reason())
	check(upgrades_screen().detail_lines()[-1] == HangarScreen.CONTRACTS_LOCK, "the detail shows the reason in red")
	await press(&"ui_accept")
	check(office().popup == Office.PopupKind.NONE and office().notice() == HangarScreen.CONTRACTS_LOCK,
		"Return only shows the reason, notice '%s'" % office().notice())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await open_ship_page(mule)
	await select_action(HangarScreen.Action.UPGRADES)
	await buy_upgrade("LARGER TANK")
	check(mule.has_fitted(Upgrade.LARGER_TANK), "a ship in a berth can be upgraded with Contracts")


func test_upgrades_are_blocked_for_a_wreck_and_when_the_balance_would_go_below_zero() -> void:
	economy().balance = 60000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	check(upgrades_screen().reason() == "NOT ENOUGH MONEY: €40 000 SHORT", "€60 000 can't buy €100 000, reason '%s'" % upgrades_screen().reason())
	await press(&"ui_accept")
	check(office().popup == Office.PopupKind.NONE and economy().balance == 60000, "an unaffordable upgrade isn't bought")
	await select_upgrade("LARGER TANK")
	check(upgrades_screen().reason() == "", "€60 000 buys a €50 000 tank, reason '%s'" % upgrades_screen().reason())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	var halo := hangar().buy(ShipType.HALO)
	halo.condition = 0.0
	await open_upgrades(halo)
	check(upgrades_screen().reason() == HangarScreen.WRECK_REASON, "a Wreck can't be upgraded, reason '%s'" % upgrades_screen().reason())


func test_paint_colours_the_hull_and_replaces_any_other_paint() -> void:
	economy().balance = 30000
	var body: Polygon2D = lander().get_node("Body")
	var bare := body.color
	await open_upgrades(hangar().in_service)
	await buy_upgrade("RED PAINT")
	check(body.color != bare and body.color.r > body.color.b, "red paint shows on the ship at once, colour %s" % body.color)
	await select_upgrade("BLUE PAINT")
	check(upgrades_screen().detail_lines().has("DRY MASS +0 KG"), "paint weighs nothing, got %s" % upgrades_screen().detail_lines())
	await press(&"ui_accept")
	check(office().popup_warning() == "IT REPLACES RED PAINT: REFUND €7 500", "warns '%s'" % office().popup_warning())
	await press(&"ui_accept")
	check(body.color.b > body.color.r, "blue paint replaces red, colour %s" % body.color)
	check(hangar().in_service.upgrades.size() == 1 and economy().balance == 17500,
		"one paint at a time, each €10 000, the red one refunded €7 500, balance %s" % economy().balance)


# A crashed Mule with STRONGER ENGINE (€130 000) is worth €530 000: its repair is 100% × 15% of that.
func test_a_wreck_keeps_its_upgrades_and_its_repair_counts_them() -> void:
	economy().balance = 130000
	await swap_to(ShipType.MULE)
	var mule := hangar().in_service
	await open_upgrades(mule)
	await buy_upgrade("STRONGER ENGINE")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await leave_office()
	await crash_in_deep_space()
	await recover()
	check(mule.has_fitted(Upgrade.STRONGER_ENGINE), "a Wreck keeps its upgrades")
	await open_hangar()
	await open_ship_page(mule)
	check(hangar_screen().label_of(HangarScreen.Action.REPAIR) == "REPAIR €79 500",
		"the repair counts the upgrade's value, actions %s" % hangar_screen().actions())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await open_bank_account()
	var row := office().bank_account.rows().find("UPGRADE — MULE 1  SHIP  -€130 000")
	check(row >= 0, "the upgrade is a Transaction, rows %s" % office().bank_account.rows())
	while office().bank_account.list.selected_index() > row:
		await press(&"ui_up")
	while office().bank_account.list.selected_index() < row:
		await press(&"ui_down")
	await press(&"ui_accept")
	await seconds(0.5)
	var details := office().bank_account.details(row)
	check(details.has("UPGRADE STRONGER ENGINE") and details.has("BASE PRICE €100 000") and details.has("SHIP TYPE FACTOR ×1.3"),
		"the upgrade's details show its base price and the Mule's factor, shows %s" % details)


func test_tiers_of_a_line_are_bought_in_order_each_priced_per_step() -> void:
	var tier_1 := Upgrade.made("TEST TIER I", Upgrade.Category.FLIGHT_AIDS, 1000, 0.0, "TEST")
	var tier_2 := Upgrade.made("TEST TIER II", Upgrade.Category.FLIGHT_AIDS, 2000, 0.0, "TEST")
	tier_2.line = tier_1.line
	tier_2.tier = 2
	Upgrade.ALL.append_array([tier_1, tier_2])
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await select_upgrade("TEST TIER II")
	check(upgrades_screen().reason() == "NEEDS TEST TIER I FIRST", "tier II needs tier I, reason '%s'" % upgrades_screen().reason())
	await select_upgrade("TEST TIER I")
	await press(&"ui_accept")
	await press(&"ui_accept")
	await select_upgrade("TEST TIER II")
	await press(&"ui_accept")
	check(office().popup_text() == "BUY TEST TIER II FOR €2 000?" and office().popup_warning() == "",
		"tier II costs its step and replaces nothing it names, asks %s" % office().popup_text())
	await press(&"ui_accept")
	check(upgrades_screen().rows().has("TEST TIER I  FITTED") and upgrades_screen().rows().has("TEST TIER II  FITTED  X"),
		"a lower tier counts as fitted, rows %s" % upgrades_screen().rows())
	check(sparrow.upgrades.size() == 1 and sparrow.value() == ShipType.SPARROW.price + 3000,
		"one tier per line, its value counting every tier, value %s" % sparrow.value())
	Upgrade.ALL.erase(tier_1)
	Upgrade.ALL.erase(tier_2)


func test_upgrades_never_take_dry_mass_below_70_percent_of_the_ship_types() -> void:
	var lighter := Upgrade.made("TEST LIGHT FRAME", Upgrade.Category.CAPACITY, 1000, -0.5, "TEST")
	Upgrade.ALL.append(lighter)
	await open_upgrades(hangar().in_service)
	await buy_upgrade("TEST LIGHT FRAME")
	await press(&"ui_cancel")
	check(hangar_screen().page_lines().has("DRY MASS 7 000 KG"), "the floor is 70%% of 10 000 kg, got %s" % hangar_screen().page_lines())
	Upgrade.ALL.erase(lighter)
