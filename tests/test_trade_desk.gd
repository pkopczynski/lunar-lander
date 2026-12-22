extends "res://tests/scene_test.gd"
# The Trade desk at full comfort: holding Left/Right speeds the Crates up, any number of open rows
# with their own amounts, the list scrolling to the cursor, and the right column's LOAD, GOODS, ROOM
# and hold bar previewing the deal under the cursor.

const WATER_ROW := 0
const ORE_ROW := 1
const ALLOYS_ROW := 3


func test_holding_right_repeats_after_a_moment_then_ever_faster() -> void:
	await open_control(ORE_ROW)
	hold(&"ui_right")
	await seconds(0.3)
	check(trade().crates_text() == "< BUY +1 >", "before 0.35 s a held key should still be one Crate, got %s" % trade().crates_text())
	await seconds(0.2)
	var early := crates()
	check(early >= 2 and early <= 3, "just past 0.35 s the key should repeat every ~0.12 s, got %d" % early)
	await seconds(2.0)
	var later := crates()
	await seconds(0.5)
	var gained := crates() - later
	release(&"ui_right")
	await frames(1)
	# Past 2 s of repeats, one every 0.02 s: 25 in half a second.
	check(gained >= 22 and gained <= 26, "after 2 s the key should repeat every 0.02 s, got %d in 0.5 s" % gained)
	var stopped := crates()
	await seconds(0.5)
	check(crates() == stopped, "releasing the key should stop the repeats")


func test_holding_left_repeats_down_to_the_crates_aboard() -> void:
	hangar().load_goods(hangar().in_service, Commodity.ORE, 30)
	await open_control(ORE_ROW)
	hold(&"ui_left")
	await seconds(3.0)
	release(&"ui_left")
	await frames(1)
	check(trade().crates_text() == "< SELL -30 >", "a held Left should stop at the 30 Crates aboard, got %s" % trade().crates_text())


func test_any_number_of_rows_stay_open_each_keeping_its_own_crates() -> void:
	await open_control(WATER_ROW)
	await press(&"ui_right")
	await press(&"ui_right")
	await press(&"ui_down")
	check(trade().selected_row() == ORE_ROW and not trade().on_control(), "Down from Water's control should reach ORE's name")
	await press(&"ui_accept")
	check(trade().open_rows() == [WATER_ROW, ORE_ROW], "Return on ORE should open it beside Water, got %s" % [trade().open_rows()])
	await press(&"ui_down")
	check(trade().on_control() and trade().selected_row() == ORE_ROW, "Down should walk to ORE's Crates control")
	check(trade().crates_text() == "< 0 CRATES >", "ORE's control should start at 0, got %s" % trade().crates_text())
	await press(&"ui_right")
	await press(&"ui_down")
	await press(&"ui_down")
	check(trade().selected_row() == 3 and not trade().on_control(), "a closed row has only its name to stop on")
	for i in 4:
		await press(&"ui_up")
	check(trade().selected_row() == WATER_ROW and trade().on_control(), "Up should walk back to Water's control")
	check(trade().crates_text() == "< BUY +2 >", "Water should have kept its 2 Crates, got %s" % trade().crates_text())
	check(trade().crates_text(ORE_ROW) == "< BUY +1 >", "ORE should keep its 1 Crate, got %s" % trade().crates_text(ORE_ROW))
	await press(&"ui_up")
	await press(&"ui_accept")
	check(trade().open_rows() == [ORE_ROW], "Return on Water's name should close only Water, got %s" % [trade().open_rows()])
	await press(&"ui_accept")
	await press(&"ui_down")
	check(trade().crates_text() == "< 0 CRATES >", "closing Water should have dropped its Crates, got %s" % trade().crates_text())


func test_with_every_row_open_the_list_scrolls_to_keep_the_cursors_whole_row_in_view() -> void:
	# The game's own window: a headless run's is square, tall enough for every row open.
	var window := tree.root.size
	tree.root.size = Vector2i(1152, 648)
	await frames(1)
	await open_tile(2)
	check(trade().more_text() == "", "with every row closed nothing should lie out of view, got %s" % trade().more_text())
	for i in Commodity.ALL.size():
		await press(&"ui_accept")
		await press(&"ui_down")
		await press(&"ui_down")
	await frames(10)
	check(trade().open_rows().size() == Commodity.ALL.size(), "every row should be open, got %s" % [trade().open_rows()])
	check(trade().selected_row() == Commodity.ALL.size() - 1 and trade().on_control(),
		"the cursor should end on the last row's control")
	check(trade().more_text() == "MORE ABOVE", "at the bottom the rows above should be out of view, got %s" % trade().more_text())
	check(trade().list.cursor_in_view() and not trade().list.more_below(), "the last row should be wholly in view")
	await press(&"ui_up")
	check(trade().list.cursor_in_view() and not trade().list.more_below(),
		"the last row's name should keep its whole row in view")
	for i in 2 * Commodity.ALL.size() - 2:
		await press(&"ui_up")
		check(trade().list.cursor_in_view(), "every stop walked to should be in view")
	check(trade().selected_row() == 0 and not trade().on_control(), "Up should walk back to the top row's name")
	check(trade().more_text() == "MORE BELOW", "at the top the rows below should be out of view, got %s" % trade().more_text())
	check(trade().list.scroll == 0.0, "at the top the list should be scrolled back, got %s" % trade().list.scroll)
	for i in 5:
		await press(&"ui_down")
	check(trade().more_text() == "MORE ABOVE   MORE BELOW", "in the middle both ways should be out of view, got %s" % trade().more_text())
	tree.root.size = window


func test_opening_the_last_row_at_the_bottom_scrolls_its_whole_row_into_view() -> void:
	var window := tree.root.size
	tree.root.size = Vector2i(1152, 648)
	await frames(1)
	await open_tile(2)
	for i in Commodity.ALL.size() - 1:
		await press(&"ui_accept")
		await press(&"ui_down")
		await press(&"ui_down")
	await press(&"ui_accept")
	await frames(10)
	check(not trade().on_control() and trade().selected_row() == Commodity.ALL.size() - 1,
		"the cursor should stay on the last row's name")
	check(trade().more_text() == "MORE ABOVE", "the last row's details should have scrolled into view, got %s" % trade().more_text())
	tree.root.size = window


func test_the_right_column_shows_the_load_the_goods_and_the_room_after_the_deal_under_the_cursor() -> void:
	# A Sparrow: 8 000 kg maximum capacity. 20 Crates and 300 kg of Contract cargo leave room for 57.
	hangar().load_goods(hangar().in_service, Commodity.ORE, 20)
	var offer := known_offer(2, 300.0)
	await open_transport_offers()
	economy().put_offer(offer)
	await accept(offer)
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_control(ORE_ROW)
	check(trade().ship_lines() == PackedStringArray(["SPARROW 1", "LOAD 2 PASSENGERS  300 KG CARGO", "GOODS 20 CRATES",
		"ROOM 57 CRATES"]), "the column should show the ship's Load, Goods and Room, got %s" % [trade().ship_lines()])
	for i in 5:
		await press(&"ui_right")
	check(trade().ship_lines()[3] == "ROOM 57 CRATES, AFTER 52", "buying 5 should leave room for 52, got %s" % trade().ship_lines()[3])
	await press(&"ui_up")
	check(trade().ship_lines()[3] == "ROOM 57 CRATES, AFTER 52", "the row's name should still preview its deal, got %s" % trade().ship_lines()[3])
	await press(&"ui_up")
	check(trade().ship_lines()[3] == "ROOM 57 CRATES", "a closed row under the cursor previews nothing, got %s" % trade().ship_lines()[3])
	await press(&"ui_down")
	await press(&"ui_down")
	for i in 8:
		await press(&"ui_left")
	check(trade().ship_lines()[3] == "ROOM 57 CRATES, AFTER 60", "selling 3 should free room for 60, got %s" % trade().ship_lines()[3])


func test_an_empty_ship_has_an_empty_load() -> void:
	await open_tile(2)
	check(trade().ship_lines() == PackedStringArray(["SPARROW 1", "LOAD EMPTY", "GOODS 0 CRATES", "ROOM 80 CRATES"]),
		"an empty Sparrow should show an empty Load and room for 80, got %s" % [trade().ship_lines()])


func test_the_hold_bar_previews_the_deal_with_the_cargo_the_goods_and_the_fuel_cap() -> void:
	# A Sparrow: 10 000 kg dry, 22 000 kg Maximum weight, 8 000 kg maximum capacity, a full 4 800 kg
	# Tank, so Cargo and Goods past 7 200 kg push the fuel past the fuel cap.
	hangar().load_goods(hangar().in_service, Commodity.ORE, 20)
	var offer := known_offer(0, 400.0)
	await open_transport_offers()
	economy().put_offer(offer)
	await accept(offer)
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await open_control(ORE_ROW)
	check_bar(Vector4(0.05, 0.3, 0.3, 0.9), "with no deal the bar should show the Cargo, the Goods and the fuel cap")
	for i in 5:
		await press(&"ui_right")
	check_bar(Vector4(0.05, 0.3, 0.3625, 0.9), "five Crates bought should pulse after the Goods")
	for i in 8:
		await press(&"ui_left")
	check_bar(Vector4(0.05, 0.2625, 0.3, 0.9), "three Crates sold should pulse at the Goods' end")
	await start_over()
	hangar().in_service.fuel = 2400.0
	await open_tile(2)
	# Half a Tank leaves 22 000 - 10 000 - 2 400 = 9 600 kg, past the maximum capacity.
	check_bar(Vector4(0.0, 0.0, 0.0, 1.2), "with half a Tank the fuel cap should lie past the bar")


func check_bar(expected: Vector4, description: String) -> void:
	var bar := trade().bar()
	check(bar.is_equal_approx(expected), "%s: expected %s, got %s" % [description, expected, bar])


# The Crates the cursor's Crates control holds: above 0 to buy, below 0 to sell.
func crates() -> int:
	var text := trade().crates_text()
	if text == MarketScreen.NONE_TEXT:
		return 0
	return int(text.trim_prefix("< BUY +").trim_prefix("< SELL -").trim_suffix(" >")) * (-1 if "SELL" in text else 1)


# TRADE, Down to the row, Return to open it and Down to its Crates control.
func open_control(index: int) -> void:
	await open_tile(2)
	for i in index:
		await press(&"ui_down")
	await press(&"ui_accept")
	await press(&"ui_down")
	check(trade().on_control(), "Down should reach the open row's Crates control")

