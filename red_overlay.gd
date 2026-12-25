class_name RedOverlay
extends RefCounted
# A full-screen overlay over the Terminal, in red whichever palette the Terminal is in (the Office's
# or a Workshop's): a headline, a few lines (each wrapped to `text_share` of the screen's width) and
# one button under them. While it shows, the Office hands it every key (`handle_input()`); Return
# presses the button (`press()`, which each overlay overrides). The Debt notice (`DebtNotice`) and the
# BANKRUPT end screen (`BankruptScreen`) are the two; each sets its button and layout in `_init()`.
# Created, called and drawn by the Office.

const HEADLINE_SIZE := 48
const LINE_SIZE := 24
# Line gaps (Office.LINE_GAP) under the headline, and between the last line and the button.
const HEADLINE_GAPS := 2.0
const BUTTON_GAPS := 2.0

var office: Office
var showing := false
var headline := ""
var body: PackedStringArray = []
# The button's text and size, the headline's top as a share of the screen's height, and the widest the
# lines get before they wrap, as a share of its width.
var button := ""
var button_size := Vector2.ZERO
var top_share := 0.0
var text_share := 1.0


func _init(owner: Office) -> void:
	office = owner


func close() -> void:
	showing = false


# Every key is taken; Return presses the button.
func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		press()


# What the button does; each overlay's own.
func press() -> void:
	pass


# The headline, then each line, as the player reads them.
func lines() -> PackedStringArray:
	var all := PackedStringArray([headline])
	all.append_array(body)
	return all


func button_text() -> String:
	return button


func draw(view: Rect2) -> void:
	var terminal := office.terminal
	var red := Office.RED
	terminal.draw_rect(view, Office.BLACK)
	terminal.draw_rect(view.grow(-Office.MARGIN), red, false, Office.BORDER_WIDTH)
	var width := view.size.x * text_share
	var left := view.get_center().x - width / 2.0
	var y := view.size.y * top_share
	office.draw_text(headline, Vector2(left, y), HEADLINE_SIZE, width, HORIZONTAL_ALIGNMENT_CENTER, red)
	y += HEADLINE_SIZE + Office.LINE_GAP * HEADLINE_GAPS
	for line in body:
		var size := Office.FONT.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, width, LINE_SIZE)
		terminal.draw_multiline_string(Office.FONT, Vector2(left, y + LINE_SIZE), line, HORIZONTAL_ALIGNMENT_CENTER,
			width, LINE_SIZE, -1, red)
		y += size.y + Office.LINE_GAP
	var box := Rect2(Vector2(view.get_center().x - button_size.x / 2.0, y + Office.LINE_GAP * BUTTON_GAPS), button_size)
	terminal.draw_rect(box, red)
	office.draw_text(button, Vector2(box.position.x, box.get_center().y + Office.TEXT_SIZE / 2.0),
		Office.TEXT_SIZE, box.size.x, HORIZONTAL_ALIGNMENT_CENTER, Office.BLACK)
