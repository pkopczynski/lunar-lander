extends "res://tests/scene_test.gd"
# Confiscation: 5 minutes after the first Debt notice was shown, the next arrival sells the pilot's
# spare assets at half price until the debt is paid: berthed ships' upgrades, highest removal refund
# first, then the berthed ships, highest sale price first. The ship in service and its upgrades stay.

const HEADLINE := "CONFISCATION"
const STILL_OWE := "YOU STILL OWE %s. PAY IT WITHIN 10 H OR YOU WILL BE DECLARED BANKRUPT."
const PAID := "DEBT PAID. THE REST IS YOURS."

var sparrow_2: OwnedShip
var mule_1: OwnedShip


# SPARROW 1 in service with SIDE THRUSTERS; berthed, SPARROW 2 with STRONGER ENGINE (refund €75 000)
# and LANDING PARACHUTE (€45 000), and MULE 1 with LANDING PARACHUTE (€58 500 on a Mule). Unflown, so
# each refund is 75% of its price. Sale prices once bare: SPARROW 2 €125 000, MULE 1 €200 000.
func build_fleet() -> void:
	await choose_ship()
	hangar().fit(hangar().in_service, Upgrade.SIDE_THRUSTERS)
	sparrow_2 = hangar().buy(ShipType.SPARROW)
	hangar().fit(sparrow_2, Upgrade.STRONGER_ENGINE)
	hangar().fit(sparrow_2, Upgrade.LANDING_PARACHUTE)
	mule_1 = hangar().buy(ShipType.MULE)
	hangar().fit(mule_1, Upgrade.LANDING_PARACHUTE)


# Takes the balance from €20 000 to this debt with a Tester adjustment, then docks once the first
# notice is due and reads it, leaving the ship flying out of the Office with the notice shown.
func see_first_notice(debt: int) -> void:
	economy().make_tester_adjustment(-debt - economy().balance)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().debt_stage == Economy.DebtStage.FIRST_NOTICE, "the first notice should be shown")
	await press(&"ui_accept")
	await leave_office()


# Docks this long after the first notice was shown and answers the question; returns whether the
# Office opened on a Debt notice.
func dock_after(since_notice: float) -> bool:
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS * 2.0, since_notice)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	return office().showing and office().debt_notice.showing


func notice_lines() -> PackedStringArray:
	return office().debt_notice.lines() if office().debt_notice.showing else PackedStringArray()


func names_in_hangar() -> Array[String]:
	var names: Array[String] = []
	for ship in hangar().ships:
		names.append(ship.name)
	return names


func upgrade_names(ship: OwnedShip) -> Array[String]:
	var names: Array[String] = []
	for upgrade in ship.upgrades:
		names.append(upgrade.name)
	return names


func test_confiscation_takes_upgrades_then_ships_at_half_price_and_keeps_the_ship_in_service() -> void:
	await build_fleet()
	await see_first_notice(300000)
	check(await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0), "Confiscation should show 5 min after the first notice")
	check(notice_lines() == PackedStringArray([HEADLINE,
			"STRONGER ENGINE (SPARROW 2) +€37 500",
			"LANDING PARACHUTE (MULE 1) +€29 250",
			"LANDING PARACHUTE (SPARROW 2) +€22 500",
			"MULE 1 +€100 000",
			"SPARROW 2 +€62 500",
			STILL_OWE % "€48 250"]),
		"the notice should list each lot in order, shows %s" % notice_lines())
	check(economy().balance == -48250, "every lot should be paid in, balance %d" % economy().balance)
	check(names_in_hangar() == ["SPARROW 1"], "only the ship in service should be left, %s" % [names_in_hangar()])
	check(upgrade_names(hangar().in_service) == ["SIDE THRUSTERS"], "the ship in service keeps its upgrades")
	await press(&"ui_accept")
	await open_bank_account()
	var rows := office().bank_account.rows().slice(0, 5)
	check(rows == PackedStringArray([
			"CONFISCATED  SPARROW 2  SHIP  €62 500",
			"CONFISCATED  MULE 1  SHIP  €100 000",
			"CONFISCATED  LANDING PARACHUTE (SPARROW 2)  SHIP  €22 500",
			"CONFISCATED  LANDING PARACHUTE (MULE 1)  SHIP  €29 250",
			"CONFISCATED  STRONGER ENGINE (SPARROW 2)  SHIP  €37 500"]),
		"each lot should be its own Transaction, newest first, rows %s" % rows)
	await press(&"ui_accept")
	check(office().bank_account.details(0) == PackedStringArray(["SHIP SPARROW 2", "SALE PRICE €125 000",
			"CONFISCATION SHARE 50%", "PAYOUT €62 500"]),
		"a confiscated ship shows its sale price and the share, shows %s" % office().bank_account.details(0))
	await press(&"ui_down")
	await press(&"ui_down")
	await press(&"ui_accept")
	check(office().bank_account.details(2) == PackedStringArray(["SHIP SPARROW 2", "UPGRADE LANDING PARACHUTE",
			"REFUND €45 000", "CONFISCATION SHARE 50%", "PAYOUT €22 500"]),
		"a confiscated upgrade shows its removal refund and the share, shows %s" % office().bank_account.details(2))


func test_confiscation_is_due_only_5_minutes_after_the_first_notice_was_shown() -> void:
	await build_fleet()
	await see_first_notice(300000)
	check(not await dock_after(Economy.DEBT_STAGE_SECONDS - 1.0), "Confiscation shouldn't come before 5 min")
	check(names_in_hangar().size() == 3, "nothing should be taken yet")
	await leave_office()
	check(await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0), "Confiscation should come once 5 min have passed")
	check(notice_lines()[0] == HEADLINE, "the notice should be Confiscation's, shows %s" % notice_lines())
	check(economy().debt_stage == Economy.DebtStage.CONFISCATION, "Confiscation should count as shown")


func test_confiscation_never_comes_without_the_first_notice_shown_on_an_earlier_arrival() -> void:
	await build_fleet()
	economy().make_tester_adjustment(-320000)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS * 3.0, Economy.DEBT_STAGE_SECONDS * 2.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(notice_lines()[0] == "DEBT NOTICE", "the first notice should come first, shows %s" % notice_lines())
	check(names_in_hangar().size() == 3, "nothing should be taken on the first notice's arrival")


func test_confiscation_stops_once_the_debt_is_paid_and_the_clock_resets() -> void:
	await build_fleet()
	await see_first_notice(50000)
	await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0)
	check(notice_lines() == PackedStringArray([HEADLINE,
			"STRONGER ENGINE (SPARROW 2) +€37 500",
			"LANDING PARACHUTE (MULE 1) +€29 250",
			PAID]),
		"Confiscation should stop once the balance reaches €0, shows %s" % notice_lines())
	check(economy().balance == 16750, "the rest is the pilot's, balance %d" % economy().balance)
	check(names_in_hangar() == ["SPARROW 1", "SPARROW 2", "MULE 1"], "no ship should be taken, %s" % [names_in_hangar()])
	check(upgrade_names(sparrow_2) == ["LANDING PARACHUTE"], "the upgrades not needed stay, %s" % [upgrade_names(sparrow_2)])
	check(economy().debt_stage == Economy.DebtStage.NONE and economy().debt_seconds == 0.0,
		"a paid debt resets the Debt clock")


func test_a_debt_left_after_confiscation_carries_on_from_its_notice() -> void:
	await build_fleet()
	await see_first_notice(300000)
	await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0)
	await press(&"ui_accept")
	await leave_office()
	check(economy().debt_stage == Economy.DebtStage.CONFISCATION and economy().stage_seconds < 1.0,
		"the clock should carry on from the Confiscation notice")
	await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0)
	check(notice_lines().is_empty() or notice_lines()[0] != HEADLINE,
		"Confiscation happens once per debt (Bankruptcy follows it), shows %s" % notice_lines())


func test_a_berthed_wreck_is_taken_and_an_asset_worth_nothing_is_skipped() -> void:
	await choose_ship()
	var wreck := hangar().buy(ShipType.SPARROW)
	hangar().fit(wreck, Upgrade.LANDING_PARACHUTE)
	# Eight wrecking crashes take the parachute's refund to €0; the ship is a Wreck.
	for i in 8:
		wreck.wear_by_wreck()
	wreck.condition = 0.0
	await see_first_notice(100000)
	await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0)
	# €125 000 less a full repair: 25% of its €310 000 value, the parachute left on it still counted.
	check(notice_lines() == PackedStringArray([HEADLINE, "SPARROW 2 +€23 750", STILL_OWE % "€76 250"]),
		"the Wreck should be taken and the €0 parachute skipped, shows %s" % notice_lines())


func test_the_stage_reached_is_saved() -> void:
	await build_fleet()
	await see_first_notice(300000)
	await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0)
	await frames(1)
	check(read_save().economy.get("debt_stage") == "CONFISCATION", "the stage should be saved, %s" % read_save().economy.get("debt_stage"))
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().debt_stage == Economy.DebtStage.CONFISCATION, "CONTINUE should bring the stage back")
	check(economy().transactions[0].label() == "CONFISCATED  SPARROW 2", "the lots should be saved with the Bank account")


# Taking a LARGER TANK off a berthed ship with a full tank sells the fuel above the smaller cap back,
# as removing it by hand does.
func test_a_confiscated_tank_sells_back_the_fuel_above_the_cap() -> void:
	await choose_ship()
	var ship := hangar().buy(ShipType.SPARROW)
	hangar().fit(ship, Upgrade.LARGER_TANK)
	ship.fuel = ship.fuel_cap()
	await see_first_notice(10000)
	await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0)
	check(notice_lines() == PackedStringArray([HEADLINE, "LARGER TANK (SPARROW 2) +€18 750", PAID]),
		"the tank should be taken, shows %s" % notice_lines())
	var rows := office().bank_account.rows()
	check(rows[0].begins_with("FUEL  STATION  -") and rows[1] == "CONFISCATED  LARGER TANK (SPARROW 2)  SHIP  €18 750",
		"the fuel above the cap should be sold back, rows %s" % rows)
	check(ship.fuel <= ship.fuel_cap() + 0.01, "the berthed ship shouldn't hold fuel above its cap")
