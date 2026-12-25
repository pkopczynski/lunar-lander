class_name BankruptScreen
extends RedOverlay
# The BANKRUPT end screen: the game's one game over. After the BANKRUPTCY Debt notice's UNDERSTOOD,
# the Office shows it as a `RedOverlay` over the whole Terminal: BANKRUPT,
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
# The headline's top, as a share of the screen's height.
const TOP_SHARE := 0.25


func _init(owner: Office) -> void:
	super(owner)
	headline = HEADLINE
	button = BUTTON_TEXT
	button_size = BUTTON_SIZE
	top_share = TOP_SHARE


func open() -> void:
	var delivered := office.economy.transactions.filter(func(transaction: Transaction) -> bool:
		return transaction.delivered()).size()
	body = PackedStringArray([DEBT_TEXT % Economy.eur(maxi(-office.economy.balance, 0)),
		LASTED_TEXT % floori(office.market.world_time / Market.HOUR_SECONDS),
		SHIPS_TEXT % office.hangar.ships.size(),
		CONTRACTS_TEXT % delivered])
	showing = true


# TITLE SCREEN: the Terminal powers off and the Title screen opens.
func press() -> void:
	office.power_off(office.title.open)
