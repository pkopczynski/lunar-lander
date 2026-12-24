extends "res://tests/scene_test.gd"
# Confiscation takes Goods first: the Crates aboard berthed ships, then aboard the ship in service,
# highest value first, Crate by Crate, each at half what the Place where it is pays × its Crate
# condition, one lot per ship and Commodity. Only then berthed ships' upgrades and berthed ships.
#
# Prices on a flat Market (start() flattens it): the station pays ×0.95 of its Middle price, so per
# Crate MEDICINE (neutral) €6 270, ORE (consumer ×1.3) €1 482, WATER (consumer) €1 112, FOOD
# (neutral) €2 280; Confiscation pays half.

const HEADLINE := "CONFISCATION"
const PAID := "DEBT PAID. THE REST IS YOURS."
const STILL_OWE := "YOU STILL OWE %s. PAY IT WITHIN 10 H OR YOU WILL BE DECLARED BANKRUPT."

var sparrow_2: OwnedShip
var mule_1: OwnedShip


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


# Arrives (docking) once Confiscation is due and answers the question.
func dock_for_confiscation() -> void:
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS * 2.0, Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()


func notice_lines() -> PackedStringArray:
	return office().debt_notice.lines() if office().debt_notice.showing else PackedStringArray()


func test_goods_go_first_berthed_ships_then_the_ship_in_service_then_upgrades() -> void:
	await choose_ship()
	hangar().load_goods(hangar().in_service, Commodity.FOOD, 3)
	mule_1 = hangar().buy(ShipType.MULE)
	hangar().fit(mule_1, Upgrade.LANDING_PARACHUTE)
	hangar().load_goods(mule_1, Commodity.ORE, 10)
	hangar().load_goods(mule_1, Commodity.MEDICINE, 2)
	sparrow_2 = hangar().buy(ShipType.SPARROW)
	hangar().load_goods(sparrow_2, Commodity.WATER, 4)
	await see_first_notice(30000)
	await dock_for_confiscation()
	check(notice_lines() == PackedStringArray([HEADLINE,
			"2 CRATES MEDICINE +€6 270",
			"10 CRATES ORE +€7 410",
			"4 CRATES WATER +€2 224",
			"3 CRATES FOOD +€3 420",
			"LANDING PARACHUTE (MULE 1) +€29 250",
			PAID]),
		"Goods should go first, berthed ships' before the ship in service's, shows %s" % notice_lines())
	check(economy().balance == 18574, "every lot should be paid in, balance %d" % economy().balance)
	check(mule_1.crates_aboard() == 0 and sparrow_2.crates_aboard() == 0 and hangar().in_service.crates_aboard() == 0,
		"every Crate taken should be off its ship")
	check(hangar().ships.size() == 3, "no ship should be taken once the debt is paid")
	await press(&"ui_accept")
	await open_bank_account()
	var rows := office().bank_account.rows().slice(0, 5)
	check(rows == PackedStringArray([
			"CONFISCATED  LANDING PARACHUTE (MULE 1)  SHIP  €29 250",
			"CONFISCATED  3 CRATES FOOD  SHIP  €3 420",
			"CONFISCATED  4 CRATES WATER  SHIP  €2 224",
			"CONFISCATED  10 CRATES ORE  SHIP  €7 410",
			"CONFISCATED  2 CRATES MEDICINE  SHIP  €6 270"]),
		"each lot should be its own Transaction, newest first, rows %s" % rows)
	await press(&"ui_down")
	await press(&"ui_accept")
	check(office().bank_account.details(1) == PackedStringArray(["SHIP SPARROW 1", "COMMODITY FOOD", "CRATES 3",
			"PLACE STATION", "SALE PRICE €6 840", "CONFISCATION SHARE 50%", "PAYOUT €3 420"]),
		"a Goods lot shows its ship, Crates, Place and sale price, shows %s" % office().bank_account.details(1))
