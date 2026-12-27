class_name DebtNotice
extends RedOverlay
# The Debt notice: a `RedOverlay` with one UNDERSTOOD button. While it shows it takes every key;
# Return (on the one button) closes it and calls what comes after. The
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
const BUTTON_SIZE := Vector2(220, 48)
# The headline's top, as a share of the screen's height.
const TOP_SHARE := 0.3
# The widest the lines get before they wrap, as a share of the screen's width.
const TEXT_SHARE := 0.7

var economy: Economy
# Called once UNDERSTOOD is pressed; may be empty.
var after := Callable()


func _init(owner: Office, owner_economy: Economy) -> void:
	super(owner)
	economy = owner_economy
	button = BUTTON_TEXT
	button_size = BUTTON_SIZE
	top_share = TOP_SHARE
	text_share = TEXT_SHARE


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


# The in-game hours between one stage and the next: 10 H for 5 real minutes.
static func stage_hours() -> int:
	return floori(Economy.DEBT_STAGE_SECONDS / Market.HOUR_SECONDS)


# UNDERSTOOD: the notice closes and what comes after is called.
func press() -> void:
	showing = false
	if after.is_valid():
		after.call()
