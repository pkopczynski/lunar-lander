extends "res://tests/scene_test.gd"
# Goods stay with their ship: a Ship swap leaves them in the berth, a ship holding Goods can't be
# sold, and a berthed ship's TRANSFER GOODS moves Crates between it and the ship in service.
#
# A Sparrow: 10 000 kg dry, 22 000 kg Maximum weight, 8 000 kg maximum capacity (80 Crates), a full
# 4 800 kg (6 000 l) Tank, so Goods past 7 200 kg (72 Crates) push a full tank past the fuel cap.

const FOOD_ROW := 2
const ORE_ROW := 1
const GOODS_FIRST := "SELL OR TRANSFER ITS GOODS FIRST"


func test_a_ship_swap_leaves_the_goods_in_the_berth_and_the_market_deals_with_the_new_ship() -> void:
	var sparrow := hangar().in_service
	hangar().load_goods(sparrow, Commodity.ORE, 12)
	await swap_to(ShipType.MULE)
	check(sparrow.crates(Commodity.ORE) == 12, "the Ore should stay aboard SPARROW 1 in its berth, got %d" % sparrow.crates(Commodity.ORE))
	await open_tile(2)
	check(trade().rows()[ORE_ROW][4] == "0", "the Market should show the Mule's hold, got %s" % [trade().rows()[ORE_ROW]])
	await press(&"ui_cancel")
	await open_hangar()
	await open_ship_page(sparrow)
	check(hangar_screen().page_lines().has("GOODS 12 CRATES"), "SPARROW 1's page should show its Goods, got %s"
		% hangar_screen().page_lines())
	check(hangar_screen().action_reason(HangarScreen.Action.PUT_IN_SERVICE) == "",
		"Goods should never lock the Ship swap, got '%s'" % hangar_screen().action_reason(HangarScreen.Action.PUT_IN_SERVICE))
	await put_in_service()
	check(hangar().in_service == sparrow and sparrow.crates(Commodity.ORE) == 12, "the Ore should come back into service with SPARROW 1")


func test_a_ship_holding_goods_cant_be_sold() -> void:
	economy().balance += ShipType.MULE.price
	var mule := await buy_ship(ShipType.MULE)
	hangar().load_goods(mule, Commodity.ORE, 3)
	await press(&"ui_cancel")
	await open_ship_page(mule)
	check(hangar_screen().action_reason(HangarScreen.Action.SELL) == GOODS_FIRST,
		"SELL should be blocked while MULE 1 holds Goods, got '%s'" % hangar_screen().action_reason(HangarScreen.Action.SELL))
	await select_action(HangarScreen.Action.SELL)
	check(office().popup == Office.PopupKind.NONE and office().notice() == GOODS_FIRST and office().notice_red,
		"Return on SELL should only show the reason, got '%s'" % office().notice())
	check(mule in hangar().ships, "MULE 1 should not be sold")


func test_transfer_goods_shows_only_on_a_berthed_ships_page() -> void:
	await open_hangar()
	await open_ship_page(hangar().in_service)
	check(not HangarScreen.Action.TRANSFER_GOODS in hangar_screen().shown_actions(),
		"the ship in service's page should have no TRANSFER GOODS, got %s" % hangar_screen().actions())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	economy().balance += ShipType.MULE.price
	await buy_ship(ShipType.MULE)
	check(hangar_screen().actions().has("TRANSFER GOODS"), "a berthed ship's page should have TRANSFER GOODS, got %s"
		% hangar_screen().actions())


func test_a_transfer_moves_crates_with_their_condition_for_free_and_holds_the_ship_for_handling() -> void:
	var sparrow := hangar().in_service
	hangar().load_goods(sparrow, Commodity.FOOD, 18)
	hangar().load_goods(sparrow, Commodity.FOOD, 2, 0.4)
	var mule := await open_mule_transfer()
	check(office().screen_title() == "HANGAR // MULE 1 // TRANSFER GOODS", "got %s" % office().screen_title())
	await move_to_row(FOOD_ROW)
	check(transfer().row_texts(FOOD_ROW) == PackedStringArray(["FOOD", "20", "0"]), "got %s" % transfer().row_texts(FOOD_ROW))
	for i in 5:
		await press(&"ui_right")
	check(transfer().crates_text() == "< 5 TO MULE 1 >", "Right should move Crates to MULE 1, got %s" % transfer().crates_text())
	check(transfer().note() == "HANDLING 1 S", "5 Crates take 0.5 s, got '%s'" % transfer().note())
	var balance := economy().balance
	var lines := economy().transactions.size()
	await press(&"ui_accept")
	check(office().popup_text() == "MOVE 5 FOOD TO MULE 1?" and office().popup_warning() == "",
		"a transfer should ask first, free, got '%s' '%s'" % [office().popup_text(), office().popup_warning()])
	await press(&"ui_accept")
	check(office().notice() == "5 FOOD MOVED TO MULE 1: HANDLING 1 S", "got '%s'" % office().notice())
	check(economy().balance == balance and economy().transactions.size() == lines, "a transfer should be free, no Transaction")
	check(sparrow.crates(Commodity.FOOD) == 15 and mule.crates(Commodity.FOOD) == 5,
		"5 Food should move, got %d and %d" % [sparrow.crates(Commodity.FOOD), mule.crates(Commodity.FOOD)])
	check(mule.damaged_crates(Commodity.FOOD) == ([0.4, 0.4] as Array[float]) and sparrow.damaged_crates(Commodity.FOOD).is_empty(),
		"the Crates should keep their condition, the worst moving first, got %s" % [mule.damaged_crates(Commodity.FOOD)])
	check(transfer().row_texts(FOOD_ROW) == PackedStringArray(["FOOD", "15", "5"]) and transfer().crates_text() == "< 0 CRATES >",
		"the row should show the new holds, got %s %s" % [transfer().row_texts(FOOD_ROW), transfer().crates_text()])
	check(hangar().handling_left > 0.0, "the ship in service should be held for Handling")
	await frames(1)
	await open_title()
	await press(&"ui_accept")
	await wait_for_terminal()
	var restored := owned_ship(ShipType.MULE)
	check(restored.crates(Commodity.FOOD) == 5 and restored.damaged_crates(Commodity.FOOD) == ([0.4, 0.4] as Array[float]),
		"CONTINUE should bring back the moved Crates, got %d %s" % [restored.crates(Commodity.FOOD), restored.damaged_crates(Commodity.FOOD)])
	check(hangar().in_service.crates(Commodity.FOOD) == 15, "and those left aboard the ship in service")


func test_a_transfer_is_limited_by_the_receiving_ships_room_and_sells_fuel_past_its_cap() -> void:
	var sparrow := hangar().in_service
	sparrow.fuel = 4800.0
	var mule := await open_mule_transfer()
	hangar().load_goods(mule, Commodity.ORE, 100)
	await move_to_row(ORE_ROW)
	for i in 90:
		await press(&"ui_left")
	check(transfer().crates_text() == "< 80 TO SPARROW 1 >", "the Sparrow's Room is 80 Crates, got %s" % transfer().crates_text())
	# 80 Crates are 800 kg past 7 200 kg: 1 000 l sold back, pumped out in 2 s on top of 8 s.
	check(transfer().note() == "SELLS 1 000 L FUEL   HANDLING 10 S", "got '%s'" % transfer().note())
	var balance := economy().balance
	await press(&"ui_accept")
	check(office().popup_text() == "MOVE 80 ORE TO SPARROW 1?", "got '%s'" % office().popup_text())
	check(office().popup_warning() == "SELLS 1 000 L FUEL FOR €600", "got '%s'" % office().popup_warning())
	await press(&"ui_accept")
	check(economy().balance == balance + 600, "only the fuel sold back should be paid, balance %d" % economy().balance)
	check(economy().transactions[0].label() == "FUEL  STATION  -1 000 L", "got %s" % economy().transactions[0].label())
	check(sparrow.crates(Commodity.ORE) == 80 and mule.crates(Commodity.ORE) == 20, "80 Ore should move")
	await seconds(2.5)
	check_near(sparrow.fuel, 4000.0, 0.01, "800 kg should be pumped out of the Sparrow")
	for i in 90:
		await press(&"ui_right")
	check(transfer().crates_text() == "< 80 TO MULE 1 >", "Right stops at every Crate aboard the Sparrow, got %s" % transfer().crates_text())


func test_a_transfer_is_allowed_with_contracts_whose_cargo_counts_in_the_room() -> void:
	var offer := known_offer(0, 500.0)
	economy().put_offer(offer)
	await open_transport_offers()
	await accept(offer)
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	var mule := await open_mule_transfer()
	check(hangar_screen().action_reason(HangarScreen.Action.PUT_IN_SERVICE) == HangarScreen.CONTRACTS_LOCK,
		"Contracts should still lock the Ship swap")
	check(office().screen == Office.Screen.TRANSFER, "Contracts should not block TRANSFER GOODS")
	hangar().load_goods(mule, Commodity.ORE, 100)
	await move_to_row(ORE_ROW)
	for i in 90:
		await press(&"ui_left")
	check(transfer().crates_text() == "< 75 TO SPARROW 1 >", "500 kg of Cargo leaves room for 75 Crates, got %s" % transfer().crates_text())


func test_a_wreck_cant_take_part_in_a_transfer() -> void:
	economy().balance += ShipType.MULE.price
	var mule := await buy_ship(ShipType.MULE)
	mule.condition = 0.0
	await frames(1)
	check(hangar_screen().action_reason(HangarScreen.Action.TRANSFER_GOODS) == HangarScreen.WRECK_REASON,
		"a wrecked berthed ship can't transfer, got '%s'" % hangar_screen().action_reason(HangarScreen.Action.TRANSFER_GOODS))
	mule.condition = 1.0
	hangar().in_service.condition = 0.0
	await frames(1)
	check(hangar_screen().action_reason(HangarScreen.Action.TRANSFER_GOODS) == HangarScreen.WRECK_IN_SERVICE_REASON,
		"a wrecked ship in service can't transfer, got '%s'" % hangar_screen().action_reason(HangarScreen.Action.TRANSFER_GOODS))
	await select_action(HangarScreen.Action.TRANSFER_GOODS)
	check(office().screen == Office.Screen.SHIP_PAGE and office().notice() == HangarScreen.WRECK_IN_SERVICE_REASON,
		"Return should only show the reason, got '%s'" % office().notice())


# Buys a Mule from the main screen and opens its TRANSFER GOODS screen. Returns the Mule.
func open_mule_transfer() -> OwnedShip:
	economy().balance += ShipType.MULE.price
	var mule := await buy_ship(ShipType.MULE)
	await select_action(HangarScreen.Action.TRANSFER_GOODS)
	check(office().screen == Office.Screen.TRANSFER, "TRANSFER GOODS should open its screen, screen %s" % office().screen)
	return mule


func move_to_row(index: int) -> void:
	while transfer().row > index:
		await press(&"ui_up")
	while transfer().row < index:
		await press(&"ui_down")


func transfer() -> TransferScreen:
	return office().transfer_screen
