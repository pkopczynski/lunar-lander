extends "res://tests/scene_test.gd"
# SIDE THRUSTERS and REVERSE THRUST: A and D push the ship sideways at 10% of the main thrust, burning
# 30% of the main burn, without turning it; DOWN pushes it out of its nose at 20%, burning 50%. Either
# costs more fuel for the same push than the main engine, even braking. Neither works during the
# Border disturbance, on an empty tank or on a ship without them.

const STILL_IN_DEEP_SPACE := Vector2(World.WORLD_WIDTH / 4.0, World.BORDER_Y - 600.0)


# Puts a Sparrow with these upgrades in service, Flying at rest in deep space, with a full tank.
func fly_with(upgrades: Array[Upgrade]) -> OwnedShip:
	await choose_ship()
	var ship := hangar().in_service
	for upgrade in upgrades:
		hangar().fit(ship, upgrade)
	ship.fuel = ship.tank()
	place(STILL_IN_DEEP_SPACE)
	await frames(1)
	return ship


# Holds an action for a second from rest in deep space: the velocity gained and the fuel burned.
func fire_for_a_second(action: StringName) -> Dictionary:
	place(STILL_IN_DEEP_SPACE)
	lander().fuel = lander().ship.tank()
	await frames(1)
	var fuel_before := lander().fuel
	hold(action)
	await seconds(1.0)
	release(action)
	await frames(1)
	return {"velocity": lander().velocity, "burned": fuel_before - lander().fuel}


func test_a_pushes_the_ship_right_at_10_percent_of_the_main_thrust_without_turning_it() -> void:
	await fly_with([Upgrade.SIDE_THRUSTERS])
	var main := await fire_for_a_second(&"ui_up")
	var side := await fire_for_a_second(&"side_thrust_left")
	var main_push: float = -main.velocity.y
	check_near(side.velocity.x, 0.1 * main_push, 0.01 * main_push, "A pushes right at 10% of the main thrust")
	check_near(side.velocity.y, 0.0, 0.5, "and not up or down")
	check_near(lander().rotation, 0.0, 0.001, "the nose doesn't turn")
	check_near(side.burned, 0.3 * main.burned, 0.03 * main.burned, "burning 30% of the main burn")


func test_d_pushes_the_ship_left_across_its_own_hull_when_turned() -> void:
	await fly_with([Upgrade.SIDE_THRUSTERS])
	var upright := await fire_for_a_second(&"side_thrust_right")
	check(upright.velocity.x < -10.0, "D pushes an upright ship left, %s" % upright.velocity)
	place(STILL_IN_DEEP_SPACE)
	lander().rotation = PI / 2.0
	await frames(1)
	hold(&"side_thrust_right")
	await seconds(1.0)
	release(&"side_thrust_right")
	# Nose turned to the right: the ship's left is up.
	check(lander().velocity.y < -10.0 and absf(lander().velocity.x) < 0.5,
		"D pushes toward the ship's own left, %s" % lander().velocity)
	check_near(lander().rotation, PI / 2.0, 0.001, "the nose stays where it was")


func test_down_pushes_the_ship_out_of_its_nose_at_20_percent_of_the_main_thrust() -> void:
	await fly_with([Upgrade.REVERSE_THRUST])
	var main := await fire_for_a_second(&"ui_up")
	var reverse := await fire_for_a_second(&"reverse_thrust")
	var main_push: float = -main.velocity.y
	check_near(reverse.velocity.y, 0.2 * main_push, 0.01 * main_push, "DOWN pushes the ship back at 20% of the main thrust")
	check_near(reverse.velocity.x, 0.0, 0.5, "straight out of the nose")
	check_near(reverse.burned, 0.5 * main.burned, 0.03 * main.burned, "burning half the main burn")


func test_a_ship_may_fit_both() -> void:
	await fly_with([Upgrade.SIDE_THRUSTERS, Upgrade.REVERSE_THRUST])
	hold(&"side_thrust_left")
	hold(&"reverse_thrust")
	await seconds(1.0)
	release(&"side_thrust_left")
	release(&"reverse_thrust")
	check(lander().velocity.x > 10.0 and lander().velocity.y > 10.0,
		"A and DOWN together push right and down, %s" % lander().velocity)


func test_a_ship_without_them_ignores_a_d_and_down() -> void:
	await fly_with([])
	for action: StringName in [&"side_thrust_left", &"side_thrust_right", &"reverse_thrust"]:
		var fired := await fire_for_a_second(action)
		check(fired.velocity == Vector2.ZERO and fired.burned == 0.0, "%s does nothing, %s" % [action, fired])


func test_neither_fires_on_an_empty_tank() -> void:
	await fly_with([Upgrade.SIDE_THRUSTERS, Upgrade.REVERSE_THRUST])
	lander().fuel = 0.0
	hold(&"side_thrust_left")
	hold(&"reverse_thrust")
	await seconds(1.0)
	release(&"side_thrust_left")
	release(&"reverse_thrust")
	check(lander().velocity == Vector2.ZERO, "no push on an empty tank, %s" % lander().velocity)


func test_neither_fires_during_the_border_disturbance() -> void:
	await fly_with([Upgrade.SIDE_THRUSTERS, Upgrade.REVERSE_THRUST])
	lander().rng.seed = 3
	place(Vector2(World.WORLD_WIDTH / 4.0, World.BORDER_Y + 5.0), Vector2(0.0, -300.0))
	hold(&"side_thrust_left")
	hold(&"reverse_thrust")
	await frames(2)
	check(lander().disturb_left > 0.0, "the crossing disturbs the ship")
	var fuel_before := lander().fuel
	while lander().disturb_left > 0.0:
		await frames(1)
	check(lander().fuel == fuel_before, "no burn while disturbed, %s kg burned" % (fuel_before - lander().fuel))
	await frames(10)
	release(&"side_thrust_left")
	release(&"reverse_thrust")
	check(lander().fuel < fuel_before, "they fire again once it's over")


# An outline's bounding box.
func extent(outline: PackedVector2Array) -> Rect2:
	return Office.outline_bounds(outline)


func test_each_jet_shows_a_flame_on_its_side_of_the_hull_while_firing() -> void:
	for type: ShipType in [ShipType.SPARROW, ShipType.MULE, ShipType.HALO]:
		await start_over()
		await choose_ship(type)
		var ship := hangar().in_service
		hangar().fit(ship, Upgrade.SIDE_THRUSTERS)
		hangar().fit(ship, Upgrade.REVERSE_THRUST)
		place(STILL_IN_DEEP_SPACE)
		var hull := extent(type.hull)
		var flames := {&"side_thrust_left": lander().left_jet_flame, &"side_thrust_right": lander().right_jet_flame,
			&"reverse_thrust": lander().nose_jet_flame}
		for action: StringName in flames:
			hold(action)
			await frames(2)
			for other: StringName in flames:
				check(flames[other].visible == (other == action), "%s: %s firing, %s flame shown: %s" % [
					type.name, action, other, flames[other].visible])
			release(action)
			await frames(2)
			check(not flames[action].visible, "%s: the %s flame goes out" % [type.name, action])
		var left := extent(lander().left_jet_flame.polygon)
		var right := extent(lander().right_jet_flame.polygon)
		var nose := extent(lander().nose_jet_flame.polygon)
		check(left.end.x <= hull.position.x + 1.0 and left.size.x > 0.0, "%s: the left jet's flame is left of the hull" % type.name)
		check(right.position.x >= hull.end.x - 1.0 and right.size.x > 0.0, "%s: the right jet's flame is right of it" % type.name)
		check(nose.end.y <= hull.position.y + 1.0 and nose.size.y > 0.0, "%s: the nose jet's flame is above it" % type.name)


func test_both_are_offered_with_their_control_and_weight() -> void:
	economy().balance = 0
	var sparrow := hangar().in_service
	await open_upgrades(sparrow)
	await select_upgrade("SIDE THRUSTERS")
	check(upgrades_screen().detail_lines() == PackedStringArray(["SIDE THRUSTERS", "SIDEWAYS THRUST ×0.1   BURN ×0.3",
		"CONTROL A PUSHES RIGHT, D LEFT", "DRY MASS +300 KG", "CARGO 7 200 -> 6 900 KG", "PRICE €75 000",
		"NOT ENOUGH MONEY: €75 000 SHORT"]), "SIDE THRUSTERS' offer, got %s" % upgrades_screen().detail_lines())
	await select_upgrade("REVERSE THRUST")
	check(upgrades_screen().detail_lines().has("CONTROL DOWN"), "REVERSE THRUST's CONTROL, got %s" % upgrades_screen().detail_lines())
	check(upgrades_screen().detail_lines().has("DRY MASS +300 KG"), "it weighs 3%% of the Sparrow, got %s" % upgrades_screen().detail_lines())
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	await press(&"ui_cancel")
	var halo := hangar().buy(ShipType.HALO)
	await open_upgrades(halo)
	check(upgrades_screen().rows().has("SIDE THRUSTERS  €187 500") and upgrades_screen().rows().has("REVERSE THRUST  €150 000"),
		"every Ship type is offered both, at its multiplier, got %s" % upgrades_screen().rows())


# Flying at speed in deep space, fires until the ship is stopped along `along`: the fuel it burned.
func fuel_to_stop(action: StringName, nose: float, moving: Vector2, along: Vector2) -> float:
	place(STILL_IN_DEEP_SPACE, moving)
	lander().rotation = nose
	lander().fuel = lander().ship.tank()
	await frames(1)
	var fuel_before := lander().fuel
	hold(action)
	while lander().velocity.dot(along) > 0.0:
		await frames(1)
	release(action)
	return fuel_before - lander().fuel


func test_stopping_with_a_jet_costs_more_fuel_than_turning_round_and_braking_on_the_main_engine() -> void:
	await fly_with([Upgrade.SIDE_THRUSTERS, Upgrade.REVERSE_THRUST])
	# Climbing: the main engine brakes nose down, reverse thrust nose up.
	var main_up := await fuel_to_stop(&"ui_up", PI, Vector2(0.0, -100.0), Vector2.UP)
	var reverse := await fuel_to_stop(&"reverse_thrust", 0.0, Vector2(0.0, -100.0), Vector2.UP)
	check(reverse > main_up, "reverse thrust burns %s kg to stop, the main engine %s" % [reverse, main_up])
	# Drifting right: the main engine brakes nose left, the right jet (D) nose up.
	var main_side := await fuel_to_stop(&"ui_up", -PI / 2.0, Vector2(100.0, 0.0), Vector2.RIGHT)
	var side := await fuel_to_stop(&"side_thrust_right", 0.0, Vector2(100.0, 0.0), Vector2.RIGHT)
	check(side > main_side, "the side jet burns %s kg to stop, the main engine %s" % [side, main_side])


func test_a_jet_flies_the_ship_off_the_dock_like_the_main_engine() -> void:
	await choose_ship()
	var ship := hangar().in_service
	hangar().fit(ship, Upgrade.SIDE_THRUSTERS)
	hangar().fit(ship, Upgrade.REVERSE_THRUST)
	check(lander().state == Lander.State.DOCKED, "the ship starts Docked")
	hold(&"side_thrust_left")
	await seconds(0.5)
	release(&"side_thrust_left")
	check(lander().state == Lander.State.FLYING and lander().velocity.x > 1.0,
		"A flies it off the dock, state %s, velocity %s" % [lander().state, lander().velocity])
	await start_over()
	await choose_ship()
	hangar().fit(hangar().in_service, Upgrade.REVERSE_THRUST)
	hold(&"reverse_thrust")
	await seconds(0.5)
	release(&"reverse_thrust")
	check(lander().state == Lander.State.FLYING and lander().velocity.y > 1.0,
		"DOWN backs it out of the dock, state %s, velocity %s" % [lander().state, lander().velocity])


func test_a_jet_doesnt_lift_off_while_fuel_is_pumped() -> void:
	await choose_ship()
	hangar().fit(hangar().in_service, Upgrade.SIDE_THRUSTERS)
	lander().pump_time_left = 5.0
	hold(&"side_thrust_left")
	await seconds(0.5)
	release(&"side_thrust_left")
	check(lander().state == Lander.State.DOCKED, "the ship stays Docked while pumping, state %s" % lander().state)


func test_on_the_pad_only_the_main_engine_lifts_off() -> void:
	await choose_ship()
	var ship := hangar().in_service
	hangar().fit(ship, Upgrade.SIDE_THRUSTERS)
	hangar().fit(ship, Upgrade.REVERSE_THRUST)
	lander().reset_to_pad()
	await frames(1)
	await press(&"ui_accept")
	check(lander().state == Lander.State.LANDED, "the ship is Landed, state %s" % lander().state)
	var fuel_before := lander().fuel
	for action: StringName in [&"reverse_thrust", &"side_thrust_left", &"side_thrust_right"]:
		hold(action)
		await seconds(0.5)
		release(action)
		await frames(1)
		check(lander().state == Lander.State.LANDED and message() == "Landed!",
			"%s leaves it Landed, state %s, message %s" % [action, lander().state, message()])
	check(lander().fuel == fuel_before, "and burns nothing, %s kg burned" % (fuel_before - lander().fuel))
	check(office().popup != Office.PopupKind.ENTER_WORKSHOP, "nor asks to enter the Workshop again")
