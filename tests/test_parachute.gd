extends "res://tests/scene_test.gd"
# The LANDING PARACHUTE: SPACE opens it in the air at a safe speed, its drag holds the fall to its
# terminal speed, it tears when opened too fast or out of the air, collapses above the air, SPACE again
# cuts it away, and any opening uses the pack until a Parachute repack on the Ship page.


# Fits the parachute to the ship in service (paid for by the test) and leaves the Office.
func fit_parachute(type: ShipType = ShipType.SPARROW) -> OwnedShip:
	await swap_to(type)
	var ship := hangar().in_service
	economy().balance += Upgrade.LANDING_PARACHUTE.price(type)
	await open_upgrades(ship)
	await buy_upgrade("LANDING PARACHUTE")
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await leave_office()
	return ship


# High in the air over the Valley's open ground, falling.
func drop(speed: float) -> void:
	place(Vector2(World.WORLD_WIDTH / 4.0, -900.0), Vector2(0.0, speed))
	await frames(1)


func test_an_open_parachute_holds_the_fall_to_about_70_px_per_second() -> void:
	await fit_parachute()
	await drop(150.0)
	await press(&"parachute")
	await seconds(6.0)
	check(lander().state == Lander.State.FLYING, "still falling, state %s" % lander().state)
	# A full Sparrow with a parachute weighs about the reference mass.
	check_near(lander().velocity.y, 70.0, 3.0, "the fall settles at the terminal speed")


func test_a_heavier_ship_falls_faster_under_its_parachute() -> void:
	await fit_parachute()
	lander().load_mass = 5000.0
	await drop(150.0)
	await press(&"parachute")
	await seconds(6.0)
	check_near(lander().velocity.y, 87.0, 3.0, "5 t aboard settles at about 87 px/s, above the landing limit")


func test_opening_too_fast_tears_it_and_uses_the_pack() -> void:
	var ship := await fit_parachute()
	await drop(320.0)
	await press(&"parachute")
	check(not lander().parachute_open, "opened above 300 px/s it tears")
	check(not ship.parachute_packed, "a torn parachute is used")
	await frames(30)
	check(lander().velocity.y > 320.0, "a torn parachute doesn't slow the fall, %s" % lander().velocity.y)


func test_opening_out_of_the_air_tears_it() -> void:
	var ship := await fit_parachute()
	place(Vector2(World.WORLD_WIDTH / 4.0, World.BORDER_Y + 50.0), Vector2(0.0, 100.0))
	await frames(1)
	await press(&"parachute")
	check(not lander().parachute_open, "too little air to open it")
	check(not ship.parachute_packed, "the pack is used all the same")


func test_it_collapses_above_the_air() -> void:
	await fit_parachute()
	await drop(100.0)
	await press(&"parachute")
	check(lander().parachute_open, "it opens in the air at 100 px/s")
	lander().position.y = World.BORDER_Y + 50.0
	await frames(2)
	check(not lander().parachute_open, "it collapses above the air")


func test_space_again_cuts_it_away_and_a_used_parachute_does_nothing() -> void:
	var ship := await fit_parachute()
	await drop(100.0)
	await press(&"parachute")
	await seconds(2.0)
	await press(&"parachute")
	check(not lander().parachute_open, "SPACE again cuts it away")
	check(not ship.parachute_packed, "it's used")
	await press(&"parachute")
	check(not lander().parachute_open, "a used parachute doesn't open")
	await seconds(3.0)
	check(lander().velocity.y > 150.0, "the fall speeds up again, %s" % lander().velocity.y)


func test_without_a_parachute_space_does_nothing() -> void:
	await choose_ship()
	await drop(100.0)
	await press(&"parachute")
	check(not lander().parachute_open, "no parachute fitted")
	await seconds(3.0)
	check(lander().velocity.y > 150.0, "the fall isn't slowed, %s" % lander().velocity.y)


func test_landing_closes_it_and_it_stays_used() -> void:
	var ship := await fit_parachute()
	await drop(100.0)
	await press(&"parachute")
	await land_on_pad()
	check(not lander().parachute_open, "landing closes the parachute")
	check(not ship.parachute_packed, "it stays used after landing")


# Uses the ship's parachute in flight, docks, enters the Office and opens its Ship page.
func use_and_open_ship_page(ship: OwnedShip) -> void:
	await drop(100.0)
	await press(&"parachute")
	await press(&"parachute")
	check(not ship.parachute_packed, "the parachute should be used")
	await dock_in_spot()
	await press(&"ui_left")
	await press(&"ui_accept")
	await wait_for_terminal()
	await open_hangar()
	await open_ship_page(ship)


func test_a_used_parachute_is_repacked_on_the_ship_page_for_10_percent_of_its_price() -> void:
	var ship := await fit_parachute()
	economy().balance = 10000
	await use_and_open_ship_page(ship)
	check(hangar_screen().page_lines().has("PARACHUTE USED"), "the Ship page shows USED, got %s" % hangar_screen().page_lines())
	check(hangar_screen().label_of(HangarScreen.Action.REPACK_PARACHUTE) == "REPACK PARACHUTE €6 000",
		"a Sparrow's repack costs €6 000, actions %s" % hangar_screen().actions())
	await select_action(HangarScreen.Action.REPACK_PARACHUTE)
	check(office().popup_text() == "REPACK SPARROW 1'S PARACHUTE FOR €6 000?", "it asks first, asks %s" % office().popup_text())
	await press(&"ui_accept")
	check(ship.parachute_packed, "Yes repacks it")
	check(economy().balance == 4000, "the repack costs €6 000, balance %s" % economy().balance)
	check(office().notice() == "SPARROW 1'S PARACHUTE REPACKED", "a notice confirms, got '%s'" % office().notice())
	check(hangar_screen().page_lines().has("PARACHUTE PACKED"), "the Ship page shows PACKED, got %s" % hangar_screen().page_lines())
	check(hangar_screen().action_reason(HangarScreen.Action.REPACK_PARACHUTE) == HangarScreen.ALREADY_PACKED,
		"a packed parachute can't be repacked, reasons %s" % hangar_screen().reasons())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await open_bank_account()
	check(office().bank_account.rows()[0] == "PARACHUTE REPACK — SPARROW 1  SHIP  -€6 000",
		"the repack is a Transaction, rows %s" % office().bank_account.rows())
	await leave_office()
	await drop(100.0)
	await press(&"parachute")
	check(lander().parachute_open, "a repacked parachute opens again")


func test_the_repack_price_follows_the_ship_type() -> void:
	for pair: Array in [[ShipType.MULE, "REPACK PARACHUTE €7 800"], [ShipType.HALO, "REPACK PARACHUTE €15 000"]]:
		economy().balance = pair[0].price
		var ship := await buy_ship(pair[0])
		hangar().fit(ship, Upgrade.LANDING_PARACHUTE)
		ship.use_parachute()
		check(hangar_screen().label_of(HangarScreen.Action.REPACK_PARACHUTE) == pair[1],
			"%s's repack, actions %s" % [ship.name, hangar_screen().actions()])
		while office().screen != Office.Screen.MAIN:
			await press(&"ui_cancel")


func test_repack_is_allowed_with_contracts_but_blocked_for_a_wreck_or_without_the_money() -> void:
	var ship := await fit_parachute()
	await use_and_open_ship_page(ship)
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	economy().put_offer(known_offer(1, 0.0))
	await open_transport_offers()
	await accept(economy().offers.back())
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	economy().balance = 6000
	await open_hangar()
	await open_ship_page(ship)
	check(hangar_screen().action_reason(HangarScreen.Action.REPACK_PARACHUTE) == "",
		"Contracts don't block a repack, reasons %s" % hangar_screen().reasons())
	economy().balance = 5000
	check(hangar_screen().action_reason(HangarScreen.Action.REPACK_PARACHUTE) == ShipyardScreen.NOT_ENOUGH_MONEY % "€1 000",
		"a repack needs the money, reasons %s" % hangar_screen().reasons())
	ship.condition = 0.0
	check(hangar_screen().action_reason(HangarScreen.Action.REPACK_PARACHUTE) == HangarScreen.WRECK_REASON,
		"a Wreck can't be repacked, reasons %s" % hangar_screen().reasons())


func test_repack_shows_only_with_a_parachute_and_never_in_a_workshop() -> void:
	await open_hangar()
	await open_ship_page(hangar().in_service)
	check(not hangar_screen().shown_actions().has(HangarScreen.Action.REPACK_PARACHUTE),
		"no parachute, no repack, actions %s" % hangar_screen().actions())
	check(hangar_screen().page_lines().has("PARACHUTE –"), "the Ship page shows – without one, got %s" % hangar_screen().page_lines())
	check(hangar_screen().rows()[0].contains("  –  "), "so does the Hangar, rows %s" % hangar_screen().rows())
	while office().screen != Office.Screen.MAIN:
		await press(&"ui_cancel")
	await leave_office()
	hangar().fit(hangar().in_service, Upgrade.LANDING_PARACHUTE)
	await land_on_pad()
	await enter_workshop()
	check(not hangar_screen().shown_actions().has(HangarScreen.Action.REPACK_PARACHUTE),
		"the Workshop doesn't repack, actions %s" % hangar_screen().actions())


func test_packed_or_used_shows_on_the_hud_and_in_the_hangar() -> void:
	check(hud().parachute_text() == "", "no parachute line without one, got '%s'" % hud().parachute_text())
	var ship := await fit_parachute()
	check(hud().parachute_text() == "PARACHUTE PACKED", "got '%s'" % hud().parachute_text())
	await use_and_open_ship_page(ship)
	check(hud().parachute_text() == "PARACHUTE USED", "got '%s'" % hud().parachute_text())
	await press(&"ui_cancel")
	check(hangar_screen().rows()[0].contains("  USED  "), "the Hangar shows USED, rows %s" % hangar_screen().rows())


# Removing a used parachute refunds the same as a packed one, and fitting one again comes packed.
func test_a_parachute_fitted_again_comes_packed() -> void:
	var ship := await fit_parachute()
	ship.use_parachute()
	var refund := ship.removal_refund(Upgrade.LANDING_PARACHUTE)
	check(refund == 45000, "an unflown parachute refunds 75%% whether used or not, got %s" % refund)
	hangar().remove(ship, Upgrade.LANDING_PARACHUTE)
	hangar().fit(ship, Upgrade.LANDING_PARACHUTE)
	check(ship.parachute_packed, "a parachute fitted again comes packed")


# SPACE is also one of Godot's default ui_accept keys; only Return asks to enter the Workshop again.
func test_space_while_landed_doesnt_ask_to_enter_the_workshop() -> void:
	await fit_parachute()
	await land_on_pad()
	await decline_workshop()
	await press_key(KEY_SPACE)
	check(office().popup == Office.PopupKind.NONE, "SPACE shouldn't ask ENTER THE WORKSHOP?, popup %s" % office().popup)
	check(hud().parachute_text() == "PARACHUTE PACKED", "nor open the parachute on the pad, got '%s'" % hud().parachute_text())


# Opens the parachute high over open ground and lets the ship settle hanging under it.
func hang_under_canopy() -> OwnedShip:
	var ship := await fit_parachute()
	await drop(100.0)
	await press(&"parachute")
	await seconds(5.0)
	check(lander().parachute.state == Parachute.State.OPEN, "the canopy should be open, state %s" % lander().parachute.state)
	return ship


func test_deployment_takes_about_0_6_seconds_before_full_drag() -> void:
	await fit_parachute()
	await drop(150.0)
	await press(&"parachute")
	await seconds(0.3)
	check(lander().parachute.state == Parachute.State.DEPLOYING, "still unfurling at 0.3 s, state %s" % lander().parachute.state)
	check(lander().parachute.fill() > 0.3 and lander().parachute.fill() < 0.7, "about half filled, %s" % lander().parachute.fill())
	await seconds(0.4)
	check(lander().parachute.state == Parachute.State.OPEN, "fully open after 0.7 s, state %s" % lander().parachute.state)


func test_a_swinging_ship_settles_back_hanging_upright() -> void:
	await hang_under_canopy()
	lander().spin = 2.0
	var widest := 0.0
	for i in 60:
		await frames(1)
		widest = maxf(widest, absf(lander().rotation))
	check(widest > deg_to_rad(10.0), "a push should swing it, widest %s°" % rad_to_deg(widest))
	await seconds(5.0)
	check(absf(lander().rotation) < deg_to_rad(3.0) and absf(lander().spin) < 0.1,
		"the line and the air settle it upright, rotation %s°, spin %s" % [rad_to_deg(lander().rotation), lander().spin])


func test_holding_left_tilts_the_hanging_ship_and_it_swings_back_when_released() -> void:
	await hang_under_canopy()
	await hold(&"ui_left")
	await seconds(1.5)
	check(lander().rotation < -deg_to_rad(5.0) and lander().rotation > -deg_to_rad(45.0),
		"Left tilts it a little against the line, rotation %s°" % rad_to_deg(lander().rotation))
	await release(&"ui_left")
	await seconds(5.0)
	check(absf(lander().rotation) < deg_to_rad(3.0), "it swings back to hanging, rotation %s°" % rad_to_deg(lander().rotation))


func test_thrusting_gently_up_into_the_canopy_drapes_it_and_it_fills_again_as_the_ship_falls() -> void:
	await hang_under_canopy()
	# Hovering, the ship lets the light canopy settle gently onto it.
	for i in 900:
		if lander().parachute.state != Parachute.State.OPEN:
			break
		if lander().velocity.y > 0.0:
			await hold(&"ui_up")
		else:
			await release(&"ui_up")
		await frames(1)
	await release(&"ui_up")
	check(lander().parachute.state == Parachute.State.DRAPED_ON_HULL,
		"rising gently into it drapes it over the hull, state %s" % lander().parachute.state)
	for i in 600:
		if lander().parachute.state == Parachute.State.OPEN:
			break
		await frames(1)
	check(lander().parachute.state == Parachute.State.OPEN, "it fills again as the ship falls away, state %s" % lander().parachute.state)
	await seconds(5.0)
	check_near(lander().velocity.y, 70.0, 3.0, "and holds the fall again")


func test_hitting_the_canopy_hard_tears_it() -> void:
	await hang_under_canopy()
	lander().velocity = Vector2(0.0, -200.0)
	for i in 120:
		if lander().parachute.state != Parachute.State.OPEN:
			break
		await frames(1)
	check(not lander().parachute_open, "a hard hit tears it, state %s" % lander().parachute.state)
	await seconds(5.0)
	check(lander().velocity.y > 90.0, "a torn canopy holds nothing, %s" % lander().velocity.y)


# Near the ground, a canopy coming down slowly drapes over it; it never holds the ship, and a taut
# line drags it off.
func test_a_slow_canopy_drapes_on_the_ground_and_never_holds_the_ship() -> void:
	await fit_parachute()
	var ground_y: float = world().location.ground_y
	place(Vector2(World.WORLD_WIDTH / 4.0, ground_y - 40.0))
	await press(&"parachute")
	var chute: Parachute = lander().parachute
	chute.canopy = Vector2(lander().position.x + 10.0, ground_y + 1.0)
	chute.canopy_velocity = Vector2(0.0, 40.0)
	await frames(2)
	check(chute.state == Parachute.State.DRAPED_ON_SOLID, "a slow canopy drapes on the ground, state %s" % chute.state)
	lander().velocity = Vector2(0.0, -150.0)
	for i in 120:
		if chute.state != Parachute.State.DRAPED_ON_SOLID:
			break
		await frames(1)
	check(chute.state == Parachute.State.OPEN, "the taut line drags it off and it fills again, state %s" % chute.state)
	check(lander().velocity.y < -50.0, "a draped canopy never held the ship back, %s" % lander().velocity.y)


func test_a_canopy_hitting_the_ground_fast_tears() -> void:
	await fit_parachute()
	var ground_y: float = world().location.ground_y
	place(Vector2(World.WORLD_WIDTH / 4.0, ground_y - 40.0))
	await press(&"parachute")
	var chute: Parachute = lander().parachute
	chute.canopy = Vector2(lander().position.x + 60.0, ground_y + 1.0)
	chute.canopy_velocity = Vector2(0.0, 200.0)
	await frames(2)
	check(not lander().parachute_open, "a fast canopy tears on the ground, state %s" % chute.state)


# Solids stop the canopy: dragged sideways along the ground by a taut line, it slides over it and
# never sinks in.
func test_a_canopy_dragged_along_the_ground_never_goes_into_it() -> void:
	await fit_parachute()
	var ground_y: float = world().location.ground_y
	place(Vector2(World.WORLD_WIDTH / 4.0, ground_y - 40.0))
	await press(&"parachute")
	var chute: Parachute = lander().parachute
	chute.canopy = Vector2(lander().position.x - 10.0, ground_y + 1.0)
	chute.canopy_velocity = Vector2(0.0, 40.0)
	await frames(2)
	check(chute.state == Parachute.State.DRAPED_ON_SOLID, "it drapes on the ground, state %s" % chute.state)
	var start_x := chute.canopy.x
	var deepest := -INF
	for i in 60:
		lander().velocity = Vector2(150.0, -10.0)
		await frames(1)
		deepest = maxf(deepest, chute.canopy.y - ground_y)
	check(deepest <= 1.0, "the canopy's skirt never goes into the ground, deepest %s px" % deepest)
	check(chute.canopy.x > start_x + 50.0, "the taut line drags it along, moved %s px" % (chute.canopy.x - start_x))


# The canopy is drawn after the ship but before the Foreground and the near clouds, which pass in
# front of both, and doesn't take the ship's state colour.
func test_the_canopy_is_drawn_between_the_ship_and_the_foreground() -> void:
	var chute: Parachute = lander().parachute
	check(not chute.top_level, "a top-level canopy would be drawn over everything")
	check(chute.get_parent() == world() and chute.get_index() > lander().get_index()
		and chute.get_index() < world().foreground.get_index(),
		"drawn after the ship and before the Foreground, index %s" % chute.get_index())


# Landing with the canopy out lets it sag and fade on the ground, drawn without errors.
func test_landing_with_the_canopy_out_lets_it_sag_without_errors() -> void:
	await fit_parachute()
	place(Vector2(pad_x(), world().location.ground_y - 200.0), Vector2(0.0, 30.0))
	await press(&"parachute")
	await seconds(0.8)
	check(lander().parachute_open, "the canopy is out")
	# Back to pad (the Tester panel's) lands it as it is, the canopy still out.
	lander().reset_to_pad()
	await seconds(2.0)
	check(not lander().parachute_open, "landing released the canopy")


# The canopy turns smoothly: through Deployment and a sudden sideways shove, its lean never jumps
# more than a few degrees from one frame to the next.
func test_the_canopy_turns_smoothly() -> void:
	await fit_parachute()
	await drop(120.0)
	await press(&"parachute")
	var chute: Parachute = lander().parachute
	var last := chute.lean
	var widest := 0.0
	for i in 240:
		if i == 120:
			lander().velocity += Vector2(150.0, 0.0)
		await frames(1)
		widest = maxf(widest, absf(last.angle_to(chute.lean)))
		last = chute.lean
	check(widest < deg_to_rad(6.0), "the lean turns at most 6° a frame, widest %s°" % rad_to_deg(widest))


# Draping doesn't snap: the canopy's drawn shape folds onto the hull over a few frames.
func test_draping_on_the_hull_folds_the_canopy_over_a_few_frames() -> void:
	await fit_parachute()
	await drop(120.0)
	await press(&"parachute")
	await seconds(1.0)
	var chute: Parachute = lander().parachute
	chute.canopy = lander().anchor_point() + Vector2(0.0, 3.0)
	lander().velocity = Vector2.ZERO
	chute.canopy_velocity = Vector2(0.0, 20.0)
	chute.against_hull = false
	await hold_still(2)
	check(chute.state == Parachute.State.DRAPED_ON_HULL, "it drapes, state %s" % chute.state)
	check(chute.drape > 0.0 and chute.drape < 1.0, "it's still folding, %s of the way" % chute.drape)
	await hold_still(roundi(Parachute.DRAPE_TIME * 60.0))
	check(is_equal_approx(chute.drape, 1.0), "then it lies on the hull, %s" % chute.drape)


# Holds the ship still in the air for some frames, as a hover would.
func hold_still(count: int) -> void:
	for i in count:
		lander().velocity = Vector2.ZERO
		await frames(1)
