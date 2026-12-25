extends "res://tests/scene_test.gd"
# Bankruptcy: 5 minutes after the Confiscation notice was shown, a pilot still in debt is declared
# Bankrupt on the next arrival. The save is deleted at once, the BANKRUPTCY notice leads to the
# BANKRUPT end screen, and its TITLE SCREEN button opens the Title screen with CONTINUE dimmed, where
# NEW CAREER starts over without asking. With only the ship in service, Confiscation takes nothing.

const HEADLINE := "BANKRUPTCY"
const CAREER_OVER := "YOU STILL OWE %s. YOUR CAREER IS OVER."
# The longest loading or unloading may take before a test fails instead of waiting on.
const MAX_PHASE_SECONDS := 30.0


# Takes the balance from €20 000 to this debt with a Tester adjustment, then docks through the first
# notice and an empty Confiscation, leaving the ship flying out of the Office with Confiscation shown.
func see_confiscation(debt: int) -> void:
	if office().showing:
		await leave_office()
	economy().make_tester_adjustment(-debt - economy().balance)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS + 1.0)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	check(economy().debt_stage == Economy.DebtStage.FIRST_NOTICE, "the first notice should be shown")
	await press(&"ui_accept")
	await leave_office()
	check(await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0), "Confiscation should show")
	check(economy().debt_stage == Economy.DebtStage.CONFISCATION, "Confiscation should be shown")
	await press(&"ui_accept")
	await leave_office()


# Docks this long after the last stage was shown and answers the question; returns whether the
# Office opened on a Debt notice.
func dock_after(since_stage: float) -> bool:
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS * 3.0, since_stage)
	await dock_in_spot()
	await press(&"ui_accept")
	await wait_for_terminal()
	return office().showing and office().debt_notice.showing


func notice_lines() -> PackedStringArray:
	return office().debt_notice.lines() if office().debt_notice.showing else PackedStringArray()


# From the Confiscation notice shown, docks once Bankruptcy is due: its notice shows.
func go_bankrupt(debt := 8000) -> void:
	await see_confiscation(debt)
	check(await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0), "Bankruptcy should show")


func bankrupt_screen() -> BankruptScreen:
	return office().bankrupt_screen


func test_bankruptcy_is_due_only_5_minutes_after_the_confiscation_notice_was_shown() -> void:
	await see_confiscation(8000)
	check(not await dock_after(Economy.DEBT_STAGE_SECONDS - 1.0), "Bankruptcy shouldn't come before 5 min")
	await leave_office()
	check(await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0), "Bankruptcy should come once 5 min have passed")
	check(notice_lines() == PackedStringArray([HEADLINE, CAREER_OVER % "€8 000"]),
		"the notice should read BANKRUPTCY, shows %s" % notice_lines())


func test_the_save_is_gone_when_the_bankruptcy_notice_shows_and_nothing_writes_it_again() -> void:
	await see_confiscation(8000)
	await frames(1)
	check(save_exists(), "the Career should be saved before Bankruptcy")
	check(await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0), "Bankruptcy should show")
	check(not save_exists(), "the save should be gone as the notice shows")
	# A Career change after it (the Tester adjustment) asks for a save: none is written.
	economy().make_tester_adjustment(-1000)
	await frames(2)
	check(not save_exists(), "nothing should write the Career again")
	await press(&"ui_accept")
	await frames(2)
	check(not save_exists(), "the end screen should write nothing")


func test_understood_leads_to_the_bankrupt_screen_with_the_debt_and_the_careers_stats() -> void:
	await deliver_a_contract()
	await see_confiscation(8000)
	# 125 world hours into the Career; no world time passes in the Office.
	market().world_time = 125 * Market.HOUR_SECONDS + 1.0
	check(await dock_after(Economy.DEBT_STAGE_SECONDS + 1.0), "Bankruptcy should show")
	check(not bankrupt_screen().showing, "the end screen waits for UNDERSTOOD")
	await press(&"ui_accept")
	check(bankrupt_screen().showing, "UNDERSTOOD should lead to the end screen")
	check(not office().debt_notice.showing, "the notice should be gone")
	check(bankrupt_screen().lines() == PackedStringArray(["BANKRUPT", "DEBT €8 000", "CAREER LASTED 125 H",
			"SHIPS OWNED 1", "CONTRACTS DELIVERED 1"]),
		"the end screen should show the debt and the Career's stats, shows %s" % bankrupt_screen().lines())
	check(bankrupt_screen().button_text() == "TITLE SCREEN", "its one button reads TITLE SCREEN")
	for action: StringName in [&"ui_cancel", &"ui_up", &"ui_left"]:
		await press(action)
	check(bankrupt_screen().showing and office().showing, "only its button leaves the end screen")


func test_title_screen_has_continue_dimmed_and_new_career_starts_without_asking() -> void:
	await go_bankrupt()
	await press(&"ui_accept")
	await press(&"ui_accept")
	await wait_for_terminal()
	for i in 3:
		await frames(1)
	check(title().showing, "TITLE SCREEN should open the Title screen")
	check(not office().showing, "the Office should be closed behind the Title screen")
	check(not title().available(TitleScreen.Option.CONTINUE), "CONTINUE should be dimmed")
	check(title().selected == TitleScreen.Option.NEW_CAREER, "NEW CAREER should be selected")
	check(not save_exists(), "the Title screen should write nothing")
	await press(&"ui_accept")
	check(not title().popup, "NEW CAREER should not ask ARE YOU SURE?")
	await frames(3)
	await wait_for_terminal()
	check(office().showing and office().screen == Office.Screen.MAIN, "NEW CAREER should open the Office of a New career")
	check(economy().balance == Economy.START_BALANCE, "a New career starts with €20 000, got %s" % economy().balance)
	check(economy().debt_stage == Economy.DebtStage.NONE, "a New career has no Debt clock stage")
	check(economy().transactions.is_empty(), "a New career has no Transactions")
	check(save_exists(), "the New career should be saved")


func test_bankruptcy_fires_on_recovery_too() -> void:
	await see_confiscation(8000)
	economy().set_debt_time(Economy.DEBT_STAGE_SECONDS * 3.0, Economy.DEBT_STAGE_SECONDS + 1.0)
	await crash_in_deep_space()
	await recover()
	check(notice_lines().size() > 0 and notice_lines()[0] == HEADLINE,
		"Recovery should show the BANKRUPTCY notice, shows %s" % notice_lines())
	check(not save_exists(), "the save should be gone")


# Delivers one Contract to the Valley's pad (Tester mode's Back to pad), then docks and enters the Office.
func deliver_a_contract() -> void:
	if not tester().on:
		await type_keys("TESTER")
	var offer := known_offer(1, 0.0)
	await start_loading([offer])
	await wait_while_phase(Economy.Phase.LOADING)
	await seconds(1.0)
	place(Vector2(300, 100))
	await back_to_pad()
	check(lander().state == Lander.State.LANDED, "Back to pad should land the ship on the pad")
	await wait_while_phase(Economy.Phase.UNLOADING)
	check(economy().transactions[0].kind == Transaction.Kind.CONTRACT, "the Contract should be paid")
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()


# Waits while the delivery is in `phase`, failing a check after MAX_PHASE_SECONDS instead of hanging.
func wait_while_phase(phase: Economy.Phase) -> void:
	for i in roundi(MAX_PHASE_SECONDS * PHYSICS_FPS):
		if economy().phase != phase:
			return
		await frames(1)
	check(false, "the delivery should leave phase %s" % Economy.Phase.keys()[phase])
