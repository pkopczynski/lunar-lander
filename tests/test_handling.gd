extends "res://tests/scene_test.gd"
# Handling and the fuel buy-back: a deal holds the ship while its Crates are moved, a purchase that
# pushes the fuel past the fuel cap sells the excess back, and the Workshop's FUEL screen sells fuel
# back by hand.
#
# A Sparrow: 10 000 kg dry, 22 000 kg Maximum weight, 8 000 kg maximum capacity, a full 4 800 kg
# (6 000 l) Tank, so Goods past 7 200 kg (72 Crates) push a full tank past the fuel cap.

const WATER_ROW := 0
const ALLOYS_ROW := 3


func test_a_deal_holds_the_ship_for_one_second_per_tonne_while_the_money_moves_at_once() -> void:
	economy().balance = 100000
	await open_control(ALLOYS_ROW)
	await buy(24)
	check(trade().note() == "HANDLING 3 S", "24 Crates (2 400 kg) take 2.4 s, shown as HANDLING 3 S, got '%s'" % trade().note())
	check(trade().reason() == "", "the deal is affordable, got '%s'" % trade().reason())
	var total := total_euros()
	await press(&"ui_accept")
	await press(&"ui_accept")
	check(economy().balance == 100000 - total, "the money should move at once, balance %d" % economy().balance)
	check(office().notice() == "24 ALLOYS BOUGHT: HANDLING 3 S", "the notice should say how long Handling takes, got '%s'"
		% office().notice())
	await leave_office()
	hold(&"ui_up")
	await seconds(0.5)
	release(&"ui_up")
	check(lander().state == Lander.State.DOCKED, "the ship should be held while the Crates are handled")
	check(message().contains("Handling goods…"), "the message should count Handling down, got '%s'" % message())
	await seconds(2.0)
	await undock()


func test_a_sale_is_handled_too() -> void:
	hangar().load_goods(hangar().in_service, Commodity.ALLOYS, 15)
	await open_control(ALLOYS_ROW)
	for i in 15:
		await press(&"ui_left")
	check(trade().note() == "HANDLING 2 S", "15 Crates take 1.5 s, got '%s'" % trade().note())
	await press(&"ui_accept")
	await press(&"ui_accept")
	check(office().notice() == "15 ALLOYS SOLD: HANDLING 2 S", "got '%s'" % office().notice())


func test_a_purchase_past_the_fuel_cap_sells_the_excess_fuel_back_at_the_station_price() -> void:
	economy().balance = 200000
	await open_control(WATER_ROW)
	await buy(77)
	# 77 Crates are 500 kg past 7 200 kg: 625 l sold back, pumped out in 1.25 s on top of 7.7 s.
	check(trade().note() == "SELLS 625 L FUEL   HANDLING 9 S", "got '%s'" % trade().note())
	check(trade().bar_note() == "RED: SELLS FUEL", "the hold bar should say the red part sells fuel, got '%s'" % trade().bar_note())
	check(trade().bar().z > trade().bar().w, "the Crates being bought should reach past the FUEL CAP line")
	var total := total_euros()
	await press(&"ui_accept")
	check(office().popup_text() == "BUY 77 WATER FOR %s?" % Economy.eur(total), "got '%s'" % office().popup_text())
	check(office().popup_warning() == "SELLS 625 L FUEL FOR €375", "625 l at €0.60 should warn of €375, got '%s'"
		% office().popup_warning())
	await press(&"ui_accept")
	check(economy().balance == 200000 - total + 375, "the Goods are paid and the fuel sold back, balance %d" % economy().balance)
	check(office().notice() == "77 WATER BOUGHT: HANDLING 9 S", "got '%s'" % office().notice())
	check(trade().bar_note() == "", "with no deal chosen nothing is red, got '%s'" % trade().bar_note())
	await seconds(1.5)
	check_near(hangar().in_service.fuel, 4300.0, 0.01, "500 kg should be pumped out of the tank")
	await press(&"ui_cancel")
	await open_bank_account()
	var rows := office().bank_account.rows()
	check(rows[0] == "FUEL  STATION  -625 L  SHIP  €375" and rows[1].begins_with("GOODS  STATION  BUY 77 WATER"),
		"the buy-back should be its own FUEL line after the Goods, got %s" % [rows.slice(0, 2)])
	await press(&"ui_accept")
	var details := office().bank_account.details(0)
	check(details.has("BUY-BACK 100%") and details.has("PLACE STATION"), "got %s" % [details])


func test_the_credit_limit_counts_the_fuel_sold_back() -> void:
	await open_control(WATER_ROW)
	economy().balance = 200000
	await buy(77)
	var total := total_euros()
	# The Goods are €400 past what's left of the Credit limit; the €375 buy-back leaves €25 short.
	economy().balance = total - 400 + Economy.CREDIT_LIMIT
	await frames(1)
	check(trade().reason() == "NOT ENOUGH CREDIT: €25 SHORT", "got '%s'" % trade().reason())
	check(trade().total_text() == "TOTAL %s" % Economy.eur(total), "TOTAL stays the Goods price, got %s" % trade().total_text())
	economy().balance = total - 300 + Economy.CREDIT_LIMIT
	await frames(1)
	check(trade().reason() == "", "the net cost fits the Credit limit, got '%s'" % trade().reason())
	await press(&"ui_accept")
	check(office().popup_warning() == "SELLS 625 L FUEL FOR €375   THIS LEAVES YOU AT -€19 925",
		"got '%s'" % office().popup_warning())
	await press(&"ui_accept")
	check(economy().balance == -19925, "got %d" % economy().balance)


func test_a_purchase_on_a_pad_sells_fuel_back_at_ninety_percent_of_the_station_price() -> void:
	economy().balance = 200000
	await enter_mine_workshop()
	var tank := hangar().in_service.fuel
	# Fill the tank, then buy past the cap.
	await press(&"ui_accept")
	check(office().screen == Office.Screen.FUEL, "FUEL should open the FUEL screen")
	await press(&"ui_down")
	await press(&"ui_accept")
	await press(&"ui_accept")
	await press(&"ui_accept")
	await seconds((4800.0 - tank) / Hangar.pump_step(1.0) + 0.5)
	check_near(hangar().in_service.fuel, 4800.0, 0.01, "FULL should fill the tank")
	await press(&"ui_cancel")
	await press(&"ui_down")
	await press(&"ui_down")
	await press(&"ui_accept")
	await press(&"ui_accept")
	await press(&"ui_down")
	await buy(77)
	# 625 l at 90% of €0.60: €0.54, €337.50 rounded.
	await press(&"ui_accept")
	check(office().popup_warning() == "SELLS 625 L FUEL FOR €338", "got '%s'" % office().popup_warning())
	await press(&"ui_accept")
	var fuel := economy().transactions[0]
	check(fuel.label() == "FUEL  MINE  -625 L" and fuel.payout == 338, "got %s %d" % [fuel.label(), fuel.payout])
	var details := fuel.detail_pairs()
	check(details.has(["BUY-BACK", "90%"]) and details.has(["PRICE", "€0.54 / L"]), "got %s" % [details])
	check(not "PLACE MARKUP" in str(details), "a buy-back carries no place markup, got %s" % [details])


func test_the_workshop_fuel_screen_sells_fuel_back() -> void:
	await enter_mine_workshop()
	await press(&"ui_accept")
	# A full tank: the control opens on +0 L, and Left sells back.
	await press(&"ui_left")
	check(fuel_screen().amount_text() == "< SELL BACK -1 000 L >", "Left should reach SELL BACK, got %s" % fuel_screen().amount_text())
	check(fuel_screen().lines().has("PRICE €0.54 / L") and fuel_screen().lines().has("YOU GET €540"),
		"selling back on a pad pays 90%% of the station price, got %s" % fuel_screen().lines())
	var before := hangar().in_service.fuel
	await press(&"ui_down")
	await press(&"ui_down")
	await press(&"ui_accept")
	check(office().popup_text() == "SELL 1 000 L FOR €540?", "got '%s'" % office().popup_text())
	await press(&"ui_accept")
	await seconds(2.5)
	check_near(hangar().in_service.fuel, before - 800.0, 0.01, "1 000 l should be pumped out")
	var fuel := economy().transactions[0]
	check(fuel.label() == "FUEL  MINE  -1 000 L" and fuel.payout == 540, "got %s %d" % [fuel.label(), fuel.payout])


# Right this many times on the cursor's Crates control.
func buy(crates: int) -> void:
	for i in crates:
		await press(&"ui_right")
	check(trade().crates_text() == "< BUY +%d >" % crates, "got %s" % trade().crates_text())


# The euros in TOTAL €x.
func total_euros() -> int:
	return int(trade().total_text().trim_prefix("TOTAL €").replace(" ", ""))


# TRADE, Down to the row, Return to open it and Down to its Crates control.
func open_control(index: int) -> void:
	await open_tile(2)
	for i in index:
		await press(&"ui_down")
	await press(&"ui_accept")
	await press(&"ui_down")
	check(trade().on_control(), "Down should reach the open row's Crates control")


# Landed on the Mine's pad, in its Workshop, on the Ship page (FUEL under the cursor).
func enter_mine_workshop() -> void:
	await choose_ship()
	clock().move_to(Location.MINE)
	await land_on_pad()
	await enter_workshop()
	check(hangar_screen().action == HangarScreen.Action.FUEL, "the Workshop's page should open on FUEL")
