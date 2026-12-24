class_name BankruptScreen
extends RefCounted
# The BANKRUPT end screen: the game's one game over. After the BANKRUPTCY Debt notice's UNDERSTOOD,
# the Office shows it over the whole Terminal, in red whichever palette the Terminal is in: BANKRUPT,
# the debt, and the Career stats the game already holds (the world time the Career lasted, from the
# Market's `world_time`; the ships owned; the Contracts delivered, counted from the Bank account).
# Nothing is tracked for it. It takes every key; its one button, TITLE SCREEN (Return), powers the
# Terminal off and opens the Title screen, where CONTINUE is dimmed (the save is gone). The stats are
# read when it opens (`open()`), so they don't change behind it. Created and drawn by the Office.

const HEADLINE := "BANKRUPT"
const BUTTON_TEXT := "TITLE SCREEN"
const DEBT_TEXT := "DEBT %s"
const LASTED_TEXT := "CAREER LASTED %d H"
const SHIPS_TEXT := "SHIPS OWNED %d"
const CONTRACTS_TEXT := "CONTRACTS DELIVERED %d"
const BUTTON_SIZE := Vector2(260, 48)

var office: Office
var showing := false
var body: PackedStringArray = []


func _init(owner: Office) -> void:
	office = owner


func open() -> void:
	var delivered := 0
	for transaction in office.economy.transactions:
		if transaction.kind == Transaction.Kind.CONTRACT and not transaction.cancelled and not transaction.failed \
				and not transaction.wrong_destination():
			delivered += 1
	body = PackedStringArray([DEBT_TEXT % Economy.eur(maxi(-office.economy.balance, 0)),
		LASTED_TEXT % floori(office.market.world_time / Market.HOUR_SECONDS),
		SHIPS_TEXT % office.hangar.ships.size(),
		CONTRACTS_TEXT % delivered])
	showing = true


func close() -> void:
	showing = false


# Every key is taken; Return presses TITLE SCREEN.
func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		office.power_off(office.title.open)


# The headline, then each line, as the player reads them.
func lines() -> PackedStringArray:
	var all := PackedStringArray([HEADLINE])
	all.append_array(body)
	return all


func button_text() -> String:
	return BUTTON_TEXT


func draw(view: Rect2) -> void:
	var terminal := office.terminal
	var red := Office.RED
	terminal.draw_rect(view, Office.BLACK)
	terminal.draw_rect(view.grow(-Office.MARGIN), red, false, Office.BORDER_WIDTH)
	var y := view.size.y * 0.25
	office.draw_text(HEADLINE, Vector2(0.0, y), DebtNotice.HEADLINE_SIZE, view.size.x, HORIZONTAL_ALIGNMENT_CENTER, red)
	y += DebtNotice.HEADLINE_SIZE + Office.LINE_GAP * 2.0
	for line in body:
		y += DebtNotice.LINE_SIZE + Office.LINE_GAP
		office.draw_text(line, Vector2(0.0, y), DebtNotice.LINE_SIZE, view.size.x, HORIZONTAL_ALIGNMENT_CENTER, red)
	var button := Rect2(Vector2(view.get_center().x - BUTTON_SIZE.x / 2.0, y + Office.LINE_GAP * 3.0), BUTTON_SIZE)
	terminal.draw_rect(button, red)
	office.draw_text(BUTTON_TEXT, Vector2(button.position.x, button.get_center().y + Office.TEXT_SIZE / 2.0),
		Office.TEXT_SIZE, button.size.x, HORIZONTAL_ALIGNMENT_CENTER, Office.BLACK)
