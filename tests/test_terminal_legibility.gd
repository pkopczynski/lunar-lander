extends "res://tests/scene_test.gd"
# What makes the Terminal's lists and labels readable: labels and column heads bright enough to read
# against the black screen in both palettes, and a chevron beside every row that opens (right while
# closed, down while open), with the open row's details indented between margins under it.

# WCAG's AA contrast ratio for normal text: the least a label must reach against black.
const READABLE_CONTRAST := 4.5


func test_the_market_heads_and_labels_read_clearly_at_the_station() -> void:
	await open_trade()
	check_readable(trade().label_color(), "the station Market's heads and labels")


func test_the_market_heads_and_labels_read_clearly_in_a_workshop() -> void:
	await choose_ship()
	clock().move_to(Location.MINE)
	await land_on_pad()
	await enter_workshop()
	await move_cursor(func() -> int: return hangar_screen().action, HangarScreen.Action.MARKET, "MARKET")
	await press(&"ui_accept")
	check(office().screen == Office.Screen.MARKET and office().palette == TerminalPalette.WORKSHOP,
		"MARKET should open in the Workshop's palette")
	check_readable(trade().label_color(), "the Workshop Market's heads and labels")


func test_market_rows_show_a_chevron_that_turns_down_when_open() -> void:
	await open_trade()
	await frames(2)
	check_closed_chevrons(trade().list, Commodity.ALL.size(), "Market")
	await press(&"ui_accept")
	await frames(2)
	check_open_row(trade().list, 0, "Market")
	await press(&"ui_accept")
	await frames(2)
	check(trade().list.drawn_chevron(0) == ExpandableList.Chevron.CLOSED,
		"Return again should turn the Market row's chevron back to the right")


func test_bank_account_rows_show_a_chevron_and_open_indented() -> void:
	await swap_to(ShipType.MULE)
	await open_bank_account()
	await frames(2)
	var list := office().bank_account.list
	check_closed_chevrons(list, economy().transactions.size(), "Bank account")
	await press(&"ui_accept")
	await frames(2)
	check_open_row(list, 0, "Bank account")


func test_transport_offers_show_a_chevron_and_open_indented() -> void:
	await open_transport_offers()
	await frames(2)
	check_closed_chevrons(offers().list, economy().offers.size(), "Transport offers")
	await press(&"ui_accept")
	await frames(2)
	check_open_row(offers().list, 0, "Transport offers")


func check_readable(color: Color, what: String) -> void:
	var ratio := contrast_on_black(color)
	check(ratio >= READABLE_CONTRAST, "%s should read against black at %.1f:1 or more, reach %.2f:1"
		% [what, READABLE_CONTRAST, ratio])


func check_closed_chevrons(list: ExpandableList, count: int, what: String) -> void:
	check(count > 0, "the %s list should have rows" % what)
	var drawn := 0
	for row in count:
		if list.drawn_row(row).has_area():
			drawn += 1
			check(list.drawn_chevron(row) == ExpandableList.Chevron.CLOSED,
				"%s row %d should show a chevron pointing right while closed" % [what, row])
	check(drawn > 0, "the %s list should draw its rows' chevrons" % what)


# The row's chevron points down, and its details start under the row's name, past the chevron, and
# end short of the row's right edge.
func check_open_row(list: ExpandableList, row: int, what: String) -> void:
	check(list.drawn_chevron(row) == ExpandableList.Chevron.OPEN,
		"the open %s row's chevron should point down" % what)
	var name_x := list.drawn_name_x(row)
	var details := list.drawn_details(row)
	var box := list.drawn_row(row)
	check(details.has_area(), "the open %s row's details should be drawn" % what)
	check(name_x - box.position.x >= ExpandableList.CHEVRON_SIZE + ExpandableList.CHEVRON_GAP,
		"the open %s row's name (x %.0f) should start past its chevron" % [what, name_x])
	check(details.position.x >= name_x - 0.5,
		"the open %s row's details (x %.0f) should be indented under its name (x %.0f), past the chevron"
		% [what, details.position.x, name_x])
	check(details.end.x < box.end.x - ExpandableList.DETAILS_MARGIN + 0.5,
		"the open %s row's details (to x %.0f) should keep a margin from the row's right edge (x %.0f)"
		% [what, details.end.x, box.end.x])


# WCAG's contrast ratio of a colour, drawn over black at its alpha, against black.
static func contrast_on_black(color: Color) -> float:
	var shown := Color(color.r * color.a, color.g * color.a, color.b * color.a)
	var linear := func(c: float) -> float: return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)
	var luminance: float = 0.2126 * linear.call(shown.r) + 0.7152 * linear.call(shown.g) + 0.0722 * linear.call(shown.b)
	return (luminance + 0.05) / 0.05
