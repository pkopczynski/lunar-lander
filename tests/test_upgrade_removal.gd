extends "res://tests/scene_test.gd"
# Removing an upgrade: the removal refund and how it falls with wear (time flown and wrecks), what
# blocks removal, the fuel sold back above a smaller tank's cap, tiers, the refund paid when a new
# upgrade REPLACES a fitted one, and a ship's sale price counting its upgrades' refunds.


# STRONGER ENGINE on a Sparrow costs €100 000; unflown, removing it refunds 75%.
func test_removing_an_unflown_upgrade_refunds_75_percent_and_the_ship_flies_without_it() -> void:
	economy().balance = 100000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await buy_upgrade("STRONGER ENGINE")
	check(upgrades_screen().rows()[1] == "STRONGER ENGINE  FITTED  X", "a fitted offer reads FITTED  X, rows %s" % upgrades_screen().rows())
	check(upgrades_screen().detail_lines().has("REFUND €75 000") and not upgrades_screen().detail_lines().has("PRICE €100 000"),
		"the details show the refund in place of the price, got %s" % upgrades_screen().detail_lines())
	await press(&"ui_accept")
	check(office().popup_text() == "REMOVE STRONGER ENGINE FOR €75 000?", "Return asks to remove it, asks %s" % office().popup_text())
	check(office().popup_warning() == "", "no fuel to sell, warns '%s'" % office().popup_warning())
	await press(&"ui_accept")
	check(economy().balance == 75000, "the refund is paid, balance %s" % economy().balance)
	check(office().notice() == "STRONGER ENGINE REMOVED FROM SPARROW 1" and not office().notice_red,
		"a white notice confirms, got '%s'" % office().notice())
	check(upgrades_screen().rows()[1] == "STRONGER ENGINE  €100 000", "it's on offer again, rows %s" % upgrades_screen().rows())
	await press(&"ui_cancel")
	check(hangar_screen().fitted_lines() == PackedStringArray([HangarScreen.NO_UPGRADES]),
		"the Ship page lists no upgrades, got %s" % hangar_screen().fitted_lines())
	var page := hangar_screen().page_lines()
	check(page.has("DRY MASS 10 000 KG") and page.has("CARGO 7 200 KG") and page.has("VALUE €250 000"),
		"dry mass, cargo and value are the bare ship's again, got %s" % page)
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await open_bank_account()
	check(office().bank_account.rows()[0] == "UPGRADE REMOVED — SPARROW 1  SHIP  €75 000",
		"the refund is the newest Transaction, rows %s" % office().bank_account.rows())
	await open_transaction(0)
	check(office().bank_account.details(0) == PackedStringArray(["SHIP SPARROW 1", "UPGRADE STRONGER ENGINE", "PAYOUT €75 000"]),
		"it shows only the ship, the upgrade and the payout, got %s" % office().bank_account.details(0))
	check(lander().ship.thrust() == ShipType.SPARROW.thrust and lander().ship.burn_rate() == ShipType.SPARROW.burn_rate,
		"the ship in service flies without it")


# Only Flying wears an upgrade: a minute docked doesn't, a minute flown takes 1 point off (74%).
func test_only_time_flying_in_service_wears_an_upgrade() -> void:
	economy().balance = 100000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await buy_upgrade("STRONGER ENGINE")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await leave_office()
	await seconds(70.0)
	place(Vector2(World.WORLD_WIDTH / 4.0, World.BORDER_Y - 600.0))
	await seconds(61.0)
	await enter_office_from_flight()
	await open_upgrades(sparrow)
	check(upgrades_screen().detail_lines().has("REFUND €74 000"), "a minute flown takes 1 point off, got %s" % upgrades_screen().detail_lines())
	await press(&"ui_cancel")
	# Half the Sparrow's €250 000 and the engine's refund.
	check(hangar_screen().actions()[HangarScreen.Action.SELL] == "SELL €199 000",
		"the sale price drifts down with flight, actions %s" % hangar_screen().actions())
	check(hangar_screen().page_lines().has("VALUE €350 000"), "VALUE stays at the price paid, got %s" % hangar_screen().page_lines())


# Docks from free flight and answers Yes to ENTER THE OFFICE?.
func enter_office_from_flight() -> void:
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	check(office().showing, "the Office should open")


# Time flown stops at the 25% floor; each wrecking crash takes 10 more points, down to 0%. Repairs
# and Ship swaps don't change it.
func test_wear_stops_at_25_percent_but_wrecks_take_it_lower() -> void:
	economy().balance = 100000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await buy_upgrade("STRONGER ENGINE")
	sparrow.wear_for(50 * 60.0)
	await press(&"ui_cancel")
	await select_action(HangarScreen.Action.UPGRADES)
	check(upgrades_screen().detail_lines().has("REFUND €25 000"), "50 minutes flown leave 25%%, got %s" % upgrades_screen().detail_lines())
	sparrow.wear_for(30 * 60.0)
	check(upgrades_screen().detail_lines().has("REFUND €25 000"), "the floor holds at 25%%, got %s" % upgrades_screen().detail_lines())
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await leave_office()
	await crash_in_deep_space()
	await recover()
	await open_upgrades(sparrow)
	check(upgrades_screen().detail_lines().has("REFUND €15 000"), "a wreck takes 10 points below the floor, got %s" % upgrades_screen().detail_lines())
	check(upgrades_screen().reason() == HangarScreen.WRECK_REASON, "a Wreck's upgrades can't be removed, reason '%s'" % upgrades_screen().reason())
	await press(&"ui_accept")
	check(office().popup == Office.PopupKind.NONE and office().notice() == HangarScreen.WRECK_REASON,
		"Return only shows the reason, notice '%s'" % office().notice())
	await press(&"ui_cancel")
	await select_action(HangarScreen.Action.REPAIR)
	await press(&"ui_accept")
	await select_action(HangarScreen.Action.UPGRADES)
	check(upgrades_screen().reason() == "" and upgrades_screen().detail_lines().has("REFUND €15 000"),
		"a repair doesn't change the refund, got %s" % upgrades_screen().detail_lines())
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	# The crash and repair left a debt, and swap_to() buys the Mule with its price added.
	economy().balance = 0
	await swap_to(ShipType.MULE)
	await swap_to(ShipType.SPARROW)
	await open_upgrades(sparrow)
	check(upgrades_screen().detail_lines().has("REFUND €15 000"), "a Ship swap doesn't change it either, got %s" % upgrades_screen().detail_lines())
	sparrow.wear_by_wreck()
	sparrow.wear_by_wreck()
	check(upgrades_screen().detail_lines().has("REFUND €0"), "wrecks take it down to 0%%, got %s" % upgrades_screen().detail_lines())


# Removal is blocked for the ship in service with Contracts, but not for a ship in a berth, nor by debt.
func test_removal_is_blocked_with_contracts_on_the_ship_in_service_but_allowed_in_debt() -> void:
	economy().balance = 150000
	var mule := hangar().buy(ShipType.MULE)
	await open_upgrades(hangar().in_service)
	await buy_upgrade("STRONGER ENGINE")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_upgrades(mule)
	await buy_upgrade("RED PAINT")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	economy().put_offer(known_offer(1, 0.0))
	await open_transport_offers()
	await accept(economy().offers.back())
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_upgrades(hangar().in_service)
	check(upgrades_screen().reason() == HangarScreen.CONTRACTS_LOCK, "the ship in service is locked, reason '%s'" % upgrades_screen().reason())
	await press(&"ui_accept")
	check(office().popup == Office.PopupKind.NONE, "Return only shows the reason")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	economy().balance = -50000
	await open_upgrades(mule)
	await select_upgrade("RED PAINT")
	await press(&"ui_accept")
	check(office().popup_text() == "REMOVE RED PAINT FOR €9 750?", "a Mule's paint costs €13 000, asks %s" % office().popup_text())
	await press(&"ui_accept")
	check(economy().balance == -40250 and mule.upgrades.is_empty() and mule.hull_color() == OwnedShip.BARE_HULL,
		"paint comes off a ship in a berth, in debt, balance %s" % economy().balance)


# LARGER TANK on a Sparrow: 9 000 L, back to 6 000 L without it; the 3 000 L above sell for €1 800.
func test_removing_the_larger_tank_sells_the_fuel_above_the_new_cap() -> void:
	economy().balance = 50000
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await buy_upgrade("LARGER TANK")
	sparrow.fuel = sparrow.tank()
	await press(&"ui_accept")
	check(office().popup_text() == "REMOVE LARGER TANK FOR €37 500?", "asks %s" % office().popup_text())
	check(office().popup_warning() == "SELLS 3 000 L FUEL", "the confirm says what fuel it sells, warns '%s'" % office().popup_warning())
	await press(&"ui_accept")
	check(economy().balance == 37500 + 1800, "the refund and the fuel are paid, balance %s" % economy().balance)
	await seconds(7.0)
	check_near(lander().fuel, 4800.0, 1.0, "the fuel above the new cap is pumped out")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_bank_account()
	var rows := office().bank_account.rows()
	check(rows[0] == "FUEL  STATION  3 000 L  SHIP  €1 800" and rows[1] == "UPGRADE REMOVED — SPARROW 1  SHIP  €37 500",
		"the fuel is its own Transaction, rows %s" % rows)


# Each tier wears on its own: tier I flies 10 minutes before tier II is fitted, then both 5 more.
func test_removing_a_tier_steps_back_to_the_tier_below_with_its_own_wear() -> void:
	var tier_1 := Upgrade.made("TEST TIER I", Upgrade.Category.FLIGHT_AIDS, 1000, 0.0, "TEST")
	var tier_2 := Upgrade.made("TEST TIER II", Upgrade.Category.FLIGHT_AIDS, 2000, 0.0, "TEST")
	tier_2.line = tier_1.line
	tier_2.tier = 2
	Upgrade.ALL.append_array([tier_1, tier_2])
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await buy_upgrade("TEST TIER I")
	sparrow.wear_for(10 * 60.0)
	await buy_upgrade("TEST TIER II")
	sparrow.wear_for(5 * 60.0)
	await select_upgrade("TEST TIER I")
	check(upgrades_screen().rows().has("TEST TIER I  FITTED"), "a tier below the fitted one isn't removable, rows %s" % upgrades_screen().rows())
	check(upgrades_screen().reason() == "REMOVE TEST TIER II FIRST", "reason '%s'" % upgrades_screen().reason())
	await press(&"ui_cancel")
	# Tier I at 60% (€600), tier II at 70% (€1 400).
	check(hangar_screen().actions()[HangarScreen.Action.SELL] == "SELL €127 000", "the sale counts every tier's refund, actions %s"
		% hangar_screen().actions())
	await select_action(HangarScreen.Action.UPGRADES)
	await select_upgrade("TEST TIER II")
	await press(&"ui_accept")
	check(office().popup_text() == "REMOVE TEST TIER II FOR €1 400?", "only tier II's step at its share, asks %s" % office().popup_text())
	await press(&"ui_accept")
	check(economy().balance == 20000 - 3000 + 1400, "balance %s" % economy().balance)
	check(office().notice() == "TEST TIER II REMOVED FROM SPARROW 1", "the notice names the tier, got '%s'" % office().notice())
	await select_upgrade("TEST TIER I")
	check(upgrades_screen().rows().has("TEST TIER I  FITTED  X") and upgrades_screen().detail_lines().has("REFUND €600"),
		"the line steps back to tier I with its wear, got %s" % upgrades_screen().detail_lines())
	Upgrade.ALL.erase(tier_1)
	Upgrade.ALL.erase(tier_2)


# A 90% Halo (repair rate 30%) with STRONGER ENGINE (€250 000, unflown): half of €650 000, plus
# €187 500, less 10% × 30% × €900 000.
func test_a_ship_sells_for_half_its_type_price_plus_its_upgrades_refunds_less_its_repair() -> void:
	economy().balance = 250000
	var halo := hangar().buy(ShipType.HALO)
	await open_upgrades(halo)
	await buy_upgrade("STRONGER ENGINE")
	halo.condition = 0.9
	await press(&"ui_cancel")
	check(hangar_screen().actions()[HangarScreen.Action.SELL] == "SELL €485 500", "actions %s" % hangar_screen().actions())
	check(hangar_screen().actions()[HangarScreen.Action.REPAIR] == "REPAIR €27 000", "the repair counts the full price paid, actions %s"
		% hangar_screen().actions())
	await select_action(HangarScreen.Action.SELL)
	await press(&"ui_accept")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_bank_account()
	await open_transaction(0)
	check(office().bank_account.details(0) == PackedStringArray(["SHIP HALO 1", "SHIP TYPE PRICE €650 000", "SALE SHARE 50%",
		"UPGRADES €187 500", "REPAIR COST -€27 000", "PAYOUT €485 500"]), "the sale's details, got %s" % office().bank_account.details(0))


# Opens the Bank account's transaction on this row (the Bank account showing).
func open_transaction(row: int) -> void:
	while office().bank_account.list.selected_index() > row:
		await press(&"ui_up")
	while office().bank_account.list.selected_index() < row:
		await press(&"ui_down")
	await press(&"ui_accept")
	await seconds(0.5)
