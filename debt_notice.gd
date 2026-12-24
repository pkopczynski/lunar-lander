class_name DebtNotice
extends RefCounted
# The Debt notice: a full-screen overlay over the Terminal, in red whichever palette the Terminal is
# in (the Office's or a Workshop's), with a headline, a few lines and one UNDERSTOOD button. While it
# shows it takes every key; Return (on the one button) closes it and calls what comes after. The
# Office opens it on an arrival with a Debt clock stage due (`open_stage()`), creates it, and calls
# it while it shows: the first notice, Confiscation with a line per lot taken and whether the debt
# is paid, and Bankruptcy, whose UNDERSTOOD opens the Office's BANKRUPT end screen
# (`Office.end_career()`). `open()` takes any headline, lines and what comes after.

const BUTTON_TEXT := "UNDERSTOOD"
const FIRST_NOTICE_HEADLINE := "DEBT NOTICE"
const OWE_TEXT := "YOU OWE %s."
const FIRST_NOTICE_TEXT := "PAY IT BACK WITHIN %d H OR YOUR SPARE ASSETS WILL BE CONFISCATED."
const CONFISCATION_HEADLINE := "CONFISCATION"
const LOT_TEXT := "%s +%s"
const PAID_TEXT := "DEBT PAID. THE REST IS YOURS."
const STILL_OWE_TEXT := "YOU STILL OWE %s. PAY IT WITHIN %d H OR YOU WILL BE DECLARED BANKRUPT."
const BANKRUPTCY_HEADLINE := "BANKRUPTCY"
const CAREER_OVER_TEXT := "YOU STILL OWE %s. YOUR CAREER IS OVER."
const HEADLINE_SIZE := 48
const LINE_SIZE := 24
const BUTTON_SIZE := Vector2(220, 48)
# The widest the lines get before they wrap, as a share of the screen's width.
const TEXT_SHARE := 0.7

var office: Office
var economy: Economy
var showing := false
var headline := ""
var body: PackedStringArray = []
# Called once UNDERSTOOD is pressed; may be empty.
var after := Callable()


func _init(owner: Office, owner_economy: Economy) -> void:
	office = owner
	economy = owner_economy


# The notice for a Debt clock stage, worded from the balance now (after any lots the stage took).
# Times are world hours: one per Market.HOUR_SECONDS of real time.
func open_stage(stage: Economy.DebtStage, lots: Array[Transaction] = []) -> void:
	match stage:
		Economy.DebtStage.FIRST_NOTICE:
			open(FIRST_NOTICE_HEADLINE, PackedStringArray([OWE_TEXT % Economy.eur(-economy.balance),
				FIRST_NOTICE_TEXT % stage_hours()]))
		Economy.DebtStage.CONFISCATION:
			var lines := PackedStringArray()
			for lot in lots:
				lines.append(LOT_TEXT % [lot.lot(), Economy.eur(lot.payout)])
			lines.append(PAID_TEXT if economy.balance >= 0
				else STILL_OWE_TEXT % [Economy.eur(-economy.balance), stage_hours()])
			open(CONFISCATION_HEADLINE, lines)
		Economy.DebtStage.BANKRUPTCY:
			open(BANKRUPTCY_HEADLINE, PackedStringArray([CAREER_OVER_TEXT % Economy.eur(-economy.balance)]),
				office.end_career)


func open(headline_text: String, lines_text: PackedStringArray, after_call := Callable()) -> void:
	headline = headline_text
	body = lines_text
	after = after_call
	showing = true


func close() -> void:
	showing = false


# The in-game hours between one stage and the next: 10 H for 5 real minutes.
static func stage_hours() -> int:
	return floori(Economy.DEBT_STAGE_SECONDS / Market.HOUR_SECONDS)


# Every key is taken; Return presses UNDERSTOOD.
func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		showing = false
		if after.is_valid():
			after.call()


# The headline, then each line, as the player reads them.
func lines() -> PackedStringArray:
	var all := PackedStringArray([headline])
	all.append_array(body)
	return all


func draw(view: Rect2) -> void:
	var terminal := office.terminal
	var red := Office.RED
	terminal.draw_rect(view, Office.BLACK)
	var frame := view.grow(-Office.MARGIN)
	terminal.draw_rect(frame, red, false, Office.BORDER_WIDTH)
	var width := view.size.x * TEXT_SHARE
	var left := view.get_center().x - width / 2.0
	var y := view.size.y * 0.3
	office.draw_text(headline, Vector2(left, y), HEADLINE_SIZE, width, HORIZONTAL_ALIGNMENT_CENTER, red)
	y += HEADLINE_SIZE + Office.LINE_GAP * 2.0
	for line in body:
		var size := Office.FONT.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, width, LINE_SIZE)
		terminal.draw_multiline_string(Office.FONT, Vector2(left, y + LINE_SIZE), line, HORIZONTAL_ALIGNMENT_CENTER,
			width, LINE_SIZE, -1, red)
		y += size.y + Office.LINE_GAP
	var button := Rect2(Vector2(view.get_center().x - BUTTON_SIZE.x / 2.0, y + Office.LINE_GAP * 2.0), BUTTON_SIZE)
	terminal.draw_rect(button, red)
	office.draw_text(BUTTON_TEXT, Vector2(button.position.x, button.get_center().y + Office.TEXT_SIZE / 2.0),
		Office.TEXT_SIZE, button.size.x, HORIZONTAL_ALIGNMENT_CENTER, Office.BLACK)
