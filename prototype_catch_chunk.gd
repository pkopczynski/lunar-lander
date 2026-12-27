extends Node
# PROTOTYPE, throwaway. Answers "How catching a Chunk feels, with and without a gun" (issue 247).
# Runs the real main scene (real flight physics, saving off) and adds Asteroid fields to the sides of
# deep space. Never merge.
#
#   Play:     Godot --path . res://prototype_catch_chunk.tscn
#   Measure:  Godot --headless --fixed-fps 60 --path . res://prototype_catch_chunk.tscn -- --measure
#
# Rocks aren't physics bodies: contact is judged here, on the speed relative to the drifting rock,
# with the game's own damage limits.

enum Mode { CATCH, GUN, NO_UPGRADE }
enum Kind { CHUNK, ROCK }

const MODE_NAMES: Array[String] = ["CATCH ONLY", "SHOOT, THEN CATCH", "NO UPGRADE"]
const LEFT_FIELD := Rect2(150, -3900, 650, 1800)
const RIGHT_FIELD := Rect2(1200, -3900, 650, 1800)
# This far from the middle counts as leaving the direct route.
const ROUTE_HALF_WIDTH := 180.0
const START := Vector2(1000, World.BORDER_Y - 160)
const START_SPEED := 170.0
const BIG_RADIUS := 52.0
const MEDIUM_RADIUS := 28.0
const SHOT_SPEED := 450.0
const SHOT_LIFE := 1.3
const SHOT_COOLDOWN := 0.25
const CHUNK_COLOR := Color(1.0, 0.7, 0.25)
const ROCK_COLOR := Color(0.45, 0.47, 0.52)

class Rock:
	var kind: Kind
	var at: Vector2
	var speed: Vector2
	var spin: float
	var angle := 0.0
	var radius: float
	var outline: PackedVector2Array
	var area: Rect2
	var overlapping := false

class Shot:
	var at: Vector2
	var speed: Vector2
	var left := SHOT_LIFE

# Fuel left on reaching START after a climb from the pad with a full tank, by ship type; from --measure.
var climb_fuel := {"Sparrow": 3596.0, "Mule": 8820.0, "Halo": 5965.0}

var tuning := {}
var mode := Mode.CATCH
var type := ShipType.SPARROW
var jets := false
var ring := true
var field_seed := 1

var main: Node
var lander: Lander
var hangar: Hangar
var field: Node2D
var label: Label
var log_label: Label
var mode_buttons: Array[Button] = []
var ship_buttons: Array[Button] = []
var rocks: Array[Rock] = []
var shots: Array[Shot] = []
var rng := RandomNumberGenerator.new()
var cooldown := 0.0
var flash := ""
var flash_color := Color.WHITE
var flash_left := 0.0
var flash_at := Vector2.ZERO
var ended := false
var measuring := false

# The trip so far, and the detour under way.
var trip_time := 0.0
var trip_fuel := 0.0
var caught := 0
var hits := 0
var out := false
var detour := {}
var results: Array[String] = []


func _ready() -> void:
	measuring = "--measure" in OS.get_cmdline_user_args()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	(main.get_node("CareerSave") as CareerSave).folder = ""
	add_child(main)
	lander = main.get_node("Lander")
	hangar = main.get_node("Hangar")
	(main.get_node("TitleScreen") as TitleScreen).close()
	get_tree().paused = false
	var office: Office = main.get_node("Office")
	lander.docked_at_station.disconnect(office.ask_to_enter)
	lander.landed_on_pad.disconnect(office.arrive_on_pad)
	lander.recovery_requested.disconnect(office.recover)
	lander.recovery_requested.connect(restart)
	office.process_mode = Node.PROCESS_MODE_DISABLED
	lander.docked_at_station.connect(func() -> void: finish("DOCKED"))
	lander.crashed.connect(func() -> void: finish("CRASHED"))
	field = Node2D.new()
	field.draw.connect(draw_field)
	main.add_child(field)
	build_panel()
	if measuring:
		measure()
	else:
		restart()


# Panel

func build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(12, 12)
	box.custom_minimum_size.x = 270
	box.add_theme_constant_override("separation", 2)
	layer.add_child(box)
	mode_buttons = add_row(box, ["1 Catch", "2 Gun", "3 No upgrade"], func(i: int) -> void: set_mode(i))
	ship_buttons = add_row(box, ["4 Sparrow", "5 Mule", "6 Halo"], func(i: int) -> void: set_ship(i))
	add_slider(box, "catch", "Catch speed", 10, 100, 5, 40)
	add_slider(box, "drift", "Drift speed", 0, 80, 5, 20)
	add_slider(box, "spin", "Spin (deg/s)", 0, 180, 10, 40)
	add_slider(box, "chunks", "Chunks per side *", 1, 16, 1, 5)
	add_slider(box, "rocks", "Rocks per side *", 0, 12, 1, 4)
	add_slider(box, "crates", "Crates in a Chunk", 1, 20, 1, 5)
	add_slider(box, "burst", "Burst speed (gun)", 0, 100, 5, 30)
	add_slider(box, "zoom", "Zoom near a Chunk", 1, 2, 0.1, 1)
	add_check(box, "Green/red ring (catch speed)", true, func(on: bool) -> void: ring = on)
	add_check(box, "Side + reverse jets (A, D, DOWN) *", false, func(on: bool) -> void:
		jets = on
		restart())
	var hint := small_label(box)
	hint.text = "* from the next try\nENTER new try   T same field again   F shoot   H hide panel"
	label = small_label(box)
	log_label = small_label(box)
	log_label.modulate = Color(0.7, 1.0, 0.7)
	box.name = "Box"


func small_label(box: Control) -> Label:
	var made := Label.new()
	made.add_theme_font_size_override("font_size", 12)
	box.add_child(made)
	return made


func add_row(box: Control, names: Array, chosen: Callable) -> Array[Button]:
	var row := HBoxContainer.new()
	box.add_child(row)
	var made: Array[Button] = []
	for i in names.size():
		var button := Button.new()
		button.text = names[i]
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(chosen.bind(i))
		row.add_child(button)
		made.append(button)
	return made


func add_slider(box: Control, key: String, title: String, low: float, high: float, step: float, value: float) -> void:
	tuning[key] = value
	var row := HBoxContainer.new()
	box.add_child(row)
	var text := small_label(row)
	text.custom_minimum_size.x = 165
	text.text = "%s: %s" % [title, value]
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = value
	slider.custom_minimum_size.x = 100
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(now: float) -> void:
		# Drift and spin change the rocks already flying.
		var before: float = tuning[key]
		if before > 0.0 and key in ["drift", "spin"]:
			for rock in rocks:
				if key == "drift":
					rock.speed *= now / before
				else:
					rock.spin *= now / before
		tuning[key] = now
		text.text = "%s: %s" % [title, now])
	row.add_child(slider)


func add_check(box: Control, title: String, on: bool, changed: Callable) -> void:
	var check := CheckBox.new()
	check.text = title
	check.button_pressed = on
	check.focus_mode = Control.FOCUS_NONE
	check.add_theme_font_size_override("font_size", 12)
	check.toggled.connect(changed)
	box.add_child(check)


func set_mode(to: int) -> void:
	mode = to as Mode
	restart()


func set_ship(index: int) -> void:
	type = ShipType.ALL[index]
	restart()


func _input(event: InputEvent) -> void:
	if measuring or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).physical_keycode:
		KEY_1, KEY_2, KEY_3:
			set_mode(event.physical_keycode - KEY_1)
		KEY_4, KEY_5, KEY_6:
			set_ship(event.physical_keycode - KEY_4)
		KEY_ENTER:
			restart()
		KEY_T:
			field_seed -= 1
			restart()
		KEY_H:
			var box: Control = label.get_parent()
			box.visible = not box.visible


# A try

func new_ship() -> void:
	var ship := OwnedShip.new(type, 1)
	if jets:
		ship.refit([Upgrade.SIDE_THRUSTERS, Upgrade.REVERSE_THRUST])
	hangar.ships = [ship]
	hangar.put_in_service(ship)


func restart() -> void:
	new_ship()
	if climb_fuel[type.name] > 0.0:
		lander.fuel = climb_fuel[type.name]
	lander.fly_from(START, Vector2(0, -START_SPEED))
	lander.camera.eased_zoom = FollowCamera.DEEP_SPACE_ZOOM
	field_seed += 1
	spawn_fields()
	shots.clear()
	trip_time = 0.0
	trip_fuel = lander.fuel
	caught = 0
	hits = 0
	out = false
	detour = {}
	ended = false
	flash_left = 0.0
	for i in 3:
		mode_buttons[i].set_pressed_no_signal(i == mode)
		ship_buttons[i].set_pressed_no_signal(ShipType.ALL[i] == type)


func spawn_fields() -> void:
	rng.seed = field_seed
	rocks.clear()
	for area: Rect2 in [LEFT_FIELD, RIGHT_FIELD]:
		# With the gun, the Chunks are inside the big rocks.
		if mode != Mode.GUN:
			for i in int(tuning.chunks):
				add_rock(Kind.CHUNK, random_in(area), drift(), rng.randf_range(10, 13), area)
		for i in int(tuning.rocks):
			var big := mode == Mode.GUN or rng.randf() < 0.5
			add_rock(Kind.ROCK, random_in(area), drift() * 0.6, BIG_RADIUS if big else MEDIUM_RADIUS, area)


func random_in(area: Rect2) -> Vector2:
	return area.position + Vector2(rng.randf(), rng.randf()) * area.size


func drift() -> Vector2:
	return Vector2.from_angle(rng.randf() * TAU) * tuning.drift * rng.randf_range(0.5, 1.5)


func add_rock(kind: Kind, at: Vector2, speed: Vector2, radius: float, area: Rect2) -> void:
	var rock := Rock.new()
	rock.kind = kind
	rock.at = at
	rock.speed = speed
	rock.radius = radius
	rock.area = area
	rock.spin = deg_to_rad(tuning.spin) * rng.randf_range(0.5, 1.5) * (1.0 if rng.randf() < 0.5 else -1.0)
	if kind == Kind.ROCK:
		rock.spin *= 0.3
	var points := 7 if kind == Kind.CHUNK else 11
	for i in points:
		rock.outline.append(Vector2.from_angle(TAU * i / points) * radius * rng.randf_range(0.8, 1.08))
	rocks.append(rock)


func finish(how: String) -> void:
	if ended or measuring:
		return
	ended = true
	end_detour()
	note("%s  %s: %.0f s, %.0f kg fuel, %d caught, %d hits" % [how, type.name, trip_time, trip_fuel - lander.fuel, caught, hits])


func note(line: String) -> void:
	print("[%s] %s" % [MODE_NAMES[mode], line])
	results.append(line)
	if results.size() > 7:
		results.pop_front()
	log_label.text = "\n".join(results)


func say(text: String, color: Color, at: Vector2) -> void:
	flash = text
	flash_color = color
	flash_left = 1.6
	flash_at = at


# Each frame

func _physics_process(delta: float) -> void:
	if measuring:
		return
	var flying := lander.state == Lander.State.FLYING
	for rock in rocks:
		step_rock(rock, delta)
	if flying:
		trip_time += delta
		track_detour()
		touch_rocks()
	step_shots(delta)


func step_rock(rock: Rock, delta: float) -> void:
	rock.at += rock.speed * delta
	rock.angle += rock.spin * delta
	# Turned back at the field's edge, so the direct route stays clear.
	if (rock.at.x < rock.area.position.x and rock.speed.x < 0.0) or (rock.at.x > rock.area.end.x and rock.speed.x > 0.0):
		rock.speed.x *= -1.0
	if (rock.at.y < rock.area.position.y and rock.speed.y < 0.0) or (rock.at.y > rock.area.end.y and rock.speed.y > 0.0):
		rock.speed.y *= -1.0


func track_detour() -> void:
	var off_route := absf(lander.position.x - START.x) > ROUTE_HALF_WIDTH and lander.position.y > World.SPACE_TOP_Y
	if off_route and not out:
		out = true
		detour = {"time": trip_time, "fuel": lander.fuel, "caught": caught, "hits": hits}
	elif not off_route and out:
		end_detour()


func end_detour() -> void:
	if not out:
		return
	out = false
	note("detour: %.0f s, %.0f kg fuel, %d caught, %d hits" % [trip_time - detour.time,
		detour.fuel - lander.fuel, caught - detour.caught, hits - detour.hits])


# The hull's point nearest a rock's centre; the centre itself when it's inside the hull.
func nearest_on_hull(at: Vector2) -> Vector2:
	var local := lander.to_local(at)
	var outline := lander.hull.polygon
	if Geometry2D.is_point_in_polygon(local, outline):
		return at
	var best := Vector2.INF
	for i in outline.size():
		var point := Geometry2D.get_closest_point_to_segment(local, outline[i], outline[(i + 1) % outline.size()])
		if best == Vector2.INF or point.distance_squared_to(local) < best.distance_squared_to(local):
			best = point
	return lander.to_global(best)


func chunk_mass() -> float:
	return tuning.crates * Commodity.CRATE_MASS


# Crates that still fit, by capacity and by the Maximum weight with the fuel now aboard.
func room() -> int:
	return floori(minf(lander.ship.capacity_left(), lander.ship.maximum_weight() - lander.total_mass()) / Commodity.CRATE_MASS)


func touch_rocks() -> void:
	for rock: Rock in rocks.duplicate():
		if rock.at.distance_to(lander.position) > rock.radius + 60.0:
			rock.overlapping = false
			continue
		var point := nearest_on_hull(rock.at)
		var gap := rock.at.distance_to(point) - rock.radius
		if gap > 0.0:
			# Judged again only once clear, so a bounce can't turn into a catch.
			if gap > 3.0:
				rock.overlapping = false
			continue
		var relative := lander.velocity - rock.speed
		var fits := room() >= int(tuning.crates)
		if rock.kind == Kind.CHUNK and mode != Mode.NO_UPGRADE and not rock.overlapping \
				and relative.length() <= tuning.catch and fits:
			take(rock, relative.length())
			continue
		if rock.kind == Kind.CHUNK and mode != Mode.NO_UPGRADE and not fits and not rock.overlapping:
			say("NO ROOM", Color.ORANGE, rock.at)
		if not hit(rock, relative):
			return


func take(rock: Rock, speed: float) -> void:
	var ship_mass := lander.total_mass()
	lander.velocity = (lander.velocity * ship_mass + rock.speed * chunk_mass()) / (ship_mass + chunk_mass())
	hangar.load_goods(lander.ship, Commodity.ORE, int(tuning.crates))
	caught += 1
	rocks.erase(rock)
	say("+%d ORE  (%.0f px/s)" % [int(tuning.crates), speed], Color(0.4, 1.0, 0.5), rock.at)


# A bounce off a rock with the game's damage rule. Returns whether the ship survived.
func hit(rock: Rock, relative: Vector2) -> bool:
	var normal := (lander.position - rock.at).normalized()
	var closing := -relative.dot(normal)
	var overlap := rock.radius - rock.at.distance_to(nearest_on_hull(rock.at))
	if overlap > 0.0:
		rock.at -= normal * overlap
	var was := rock.overlapping
	rock.overlapping = true
	if closing <= 0.0:
		return true
	var ship_mass := lander.total_mass()
	var rock_mass := chunk_mass() if rock.kind == Kind.CHUNK else rock.radius * rock.radius * 12.0
	var impulse := (1.0 + Lander.BOUNCE_SHARE) * closing / (1.0 / ship_mass + 1.0 / rock_mass)
	lander.velocity += normal * impulse / ship_mass
	rock.speed -= normal * impulse / rock_mass
	# Knocked rocks calm down enough to stay catchable.
	rock.speed = rock.speed.limit_length(120.0)
	if was or closing < Lander.NO_DAMAGE_SPEED:
		if not was:
			say("BUMP (%.0f px/s)" % relative.length(), Color.ORANGE, rock.at)
		return true
	hits += 1
	say("HIT (%.0f px/s)" % relative.length(), Color(1.0, 0.35, 0.3), rock.at)
	if closing > Lander.CRASH_SPEED:
		lander.crash()
		return false
	return lander.wear(Lander.MAX_HIT_DAMAGE * inverse_lerp(Lander.NO_DAMAGE_SPEED, Lander.CRASH_SPEED, closing))


func step_shots(delta: float) -> void:
	cooldown -= delta
	if mode == Mode.GUN and lander.state == Lander.State.FLYING and cooldown <= 0.0 and Input.is_physical_key_pressed(KEY_F):
		cooldown = SHOT_COOLDOWN
		var shot := Shot.new()
		var nose := Vector2.UP.rotated(lander.rotation)
		shot.at = lander.anchor_point() + nose * 4.0
		shot.speed = lander.velocity + nose * SHOT_SPEED
		shots.append(shot)
	for shot: Shot in shots.duplicate():
		shot.at += shot.speed * delta
		shot.left -= delta
		if shot.left <= 0.0:
			shots.erase(shot)
			continue
		for rock in rocks:
			if rock.at.distance_to(shot.at) < rock.radius + 3.0:
				shots.erase(shot)
				split(rock)
				break


# Big rocks split into medium ones, medium ones into Chunks; a Chunk that is shot is lost.
func split(rock: Rock) -> void:
	rocks.erase(rock)
	if rock.kind == Kind.CHUNK:
		say("CHUNK LOST", Color(1.0, 0.35, 0.3), rock.at)
		return
	var big := rock.radius > 40.0
	var away := Vector2.from_angle(rng.randf() * TAU)
	for side: float in [-1.0, 1.0]:
		var speed: Vector2 = rock.speed + away * side * tuning.burst * rng.randf_range(0.6, 1.2)
		add_rock(Kind.ROCK if big else Kind.CHUNK, rock.at + away * side * rock.radius * 0.5, speed,
			MEDIUM_RADIUS if big else rng.randf_range(10, 13), rock.area)


func nearest_chunk() -> Rock:
	var best: Rock = null
	for rock in rocks:
		if rock.kind == Kind.CHUNK and (best == null \
				or rock.at.distance_squared_to(lander.position) < best.at.distance_squared_to(lander.position)):
			best = rock
	return best


func _process(delta: float) -> void:
	if measuring:
		return
	flash_left -= delta
	var chunk := nearest_chunk()
	if chunk and tuning.zoom > 1.0 and lander.in_deep_space:
		var near := 1.0 - smoothstep(150.0, 450.0, chunk.at.distance_to(lander.position))
		lander.camera.zoom *= lerpf(1.0, tuning.zoom, near)
		lander.camera.fit_side_limits()
	var lines := PackedStringArray()
	lines.append("\n%s   %s   field %d" % [MODE_NAMES[mode], type.name, field_seed])
	lines.append("speed %.0f   time %.0f s   fuel %.0f kg" % [lander.velocity.length(), trip_time, lander.fuel])
	lines.append("mass %.0f kg   push %.0f px/s²   Condition %.0f%%" % [lander.total_mass(),
		lander.ship.thrust() * Lander.REFERENCE_MASS / lander.total_mass(), lander.ship.condition * 100.0])
	lines.append("caught %d   Ore %d Crates   room %d" % [caught, lander.ship.crates(Commodity.ORE), room()])
	if chunk:
		lines.append("nearest Chunk: %.0f px, relative %.0f px/s" % [chunk.at.distance_to(lander.position),
			(lander.velocity - chunk.speed).length()])
	if out:
		lines.append("DETOUR: %.0f s, %.0f kg" % [trip_time - detour.time, detour.fuel - lander.fuel])
	label.text = "\n".join(lines) + "\n"
	field.queue_redraw()


func draw_field() -> void:
	var on_screen := 1.0 / lander.camera.zoom.x
	for rock in rocks:
		field.draw_set_transform(rock.at, rock.angle)
		field.draw_colored_polygon(rock.outline, CHUNK_COLOR if rock.kind == Kind.CHUNK else ROCK_COLOR)
	field.draw_set_transform(Vector2.ZERO)
	var chunk := nearest_chunk()
	if ring and chunk and mode != Mode.NO_UPGRADE and chunk.at.distance_to(lander.position) < 450.0:
		var slow: bool = (lander.velocity - chunk.speed).length() <= tuning.catch
		field.draw_arc(chunk.at, chunk.radius + 10.0, 0, TAU, 32, Color(0.4, 1.0, 0.5) if slow else Color(1.0, 0.35, 0.3), 2.0 * on_screen)
	for shot in shots:
		field.draw_circle(shot.at, 3.0, Color(0.6, 0.95, 1.0))
	if flash_left > 0.0:
		field.draw_set_transform(flash_at, 0.0, Vector2.ONE * on_screen)
		field.draw_string(ThemeDB.fallback_font, Vector2(16, -16), flash, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			Color(flash_color, minf(flash_left, 1.0)))
		field.draw_set_transform(Vector2.ZERO)


# --measure: an autopilot on the real controls. Climbs from the pad, then flies to the station's
# entry directly or by way of Chunks (matching each one's drift), and prints time and fuel.

const ENTRY := Vector2(1000, World.SPACE_TOP_Y + 80)

func measure() -> void:
	await get_tree().physics_frame
	print("ship, climb fuel left / tank")
	var only := ShipType.ALL.filter(func(one: ShipType) -> bool: return "--ship=" + one.name in OS.get_cmdline_user_args())
	if only.is_empty():
		only = ShipType.ALL
	for each: ShipType in only:
		type = each
		climb_fuel[type.name] = await climb()
		print("%s: %.0f / %.0f kg" % [type.name, climb_fuel[type.name], type.tank])
	print("ship, cruise, stops, crates each: time s, fuel kg, extra s, extra kg, fuel left")
	for each: ShipType in only:
		type = each
		for cruise: float in [100.0, 170.0]:
			var direct := await trip([], cruise, 0)
			print("%s %d direct: %.1f s, %.0f kg, left %.0f" % [type.name, cruise, direct.time, direct.fuel, direct.left])
			for plan: Array in [[1, 0], [1, 5], [3, 5], [3, 15]]:
				var stops := []
				for i in plan[0]:
					stops.append([Vector2(300, -2700 - i * 350), Vector2(20, 0).rotated(i * 2.0)])
				var went := await trip(stops, cruise, plan[1])
				print("%s %d, %d stop(s) x %d Crates: %.1f s, %.0f kg, +%.1f s, +%.0f kg, left %.0f%s" % [type.name, cruise,
					plan[0], plan[1], went.time, went.fuel, went.time - direct.time, went.fuel - direct.fuel, went.left,
					"" if went.arrived else "  DID NOT ARRIVE"])
	get_tree().quit()


func climb() -> float:
	new_ship()
	lander.reset_to_pad()
	for frame in 3600:
		var left := lander.position.y - World.BORDER_Y
		var enough := lander.velocity.y < 0.0 and lander.velocity.y ** 2 - 2.0 * Lander.GRAVITY * maxf(left, 0.0) > START_SPEED ** 2
		press(&"ui_up", not enough and lander.position.y > World.BORDER_Y)
		await get_tree().physics_frame
		if lander.position.y <= START.y:
			press(&"ui_up", false)
			return lander.fuel
	return -1.0


func trip(stops: Array, cruise: float, crates: int) -> Dictionary:
	new_ship()
	lander.fuel = climb_fuel[type.name]
	lander.fly_from(START, Vector2(0, -START_SPEED))
	var time := 0.0
	var arrived := true
	for stop: Array in stops + [[ENTRY, Vector2.ZERO]]:
		var last: bool = stop[0] == ENTRY
		var target: Vector2 = stop[0]
		var there := false
		for frame in 60 * 45:
			var speed := lander.velocity - (stop[1] as Vector2)
			if lander.position.distance_to(target) < 30.0 and speed.length() < 40.0:
				there = true
				break
			steer(target, stop[1], cruise)
			await get_tree().physics_frame
			target += (stop[1] as Vector2) / 60.0
			time += 1.0 / 60.0
		arrived = arrived and there
		if not last and crates > 0:
			hangar.load_goods(lander.ship, Commodity.ORE, crates)
	for action: StringName in [&"ui_up", &"ui_left", &"ui_right"]:
		press(action, false)
	return {"time": time, "fuel": climb_fuel[type.name] - lander.fuel, "left": lander.fuel, "arrived": arrived}


# Turns toward the change of velocity wanted and burns when facing it.
func steer(target: Vector2, target_speed: Vector2, cruise: float) -> void:
	var to := target - lander.position
	var push := lander.ship.thrust() * Lander.REFERENCE_MASS / lander.total_mass()
	# The speed it can still stop from, after the time it takes to flip over.
	var brake := push * 0.7
	var flip := PI / lander.ship.turn_rate() + 0.2
	var stopping := brake * (sqrt(flip * flip + 2.0 * to.length() / brake) - flip)
	var wanted := target_speed + to.normalized() * clampf(stopping, 12.0, cruise)
	var change := wanted - lander.velocity
	var off := angle_difference(lander.rotation, change.angle() + PI / 2.0)
	var turning := change.length() > 12.0 and absf(off) > 0.06
	press(&"ui_right", turning and off > 0.0)
	press(&"ui_left", turning and off < 0.0)
	press(&"ui_up", change.length() > 12.0 and absf(off) < 0.25)


func press(action: StringName, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)
