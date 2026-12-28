extends Node
# PROTOTYPE, throwaway. Round 2 of "How catching a Chunk feels, with and without a gun" (issue 247).
# Runs the real main scene (real flight physics, saving off). Never merge.
#
#   Play:  Godot --path . res://prototype_catch_chunk.tscn
#
# Round 1 (touch a Chunk slowly to catch it, and the --measure autopilot) is the commit before this one.
# Round 2: rocks cross deep space from side to side and are mainly obstacles. A few hold a Chunk; free
# Chunks are rarer still. A sticky rope (SPACE) aims itself at the nearest thing, then reels a small
# Chunk aboard or tows what's too big. The gun (F) breaks rocks open. Both are upgrades.
#
# Round 3 (issue 257): handing a towed Chunk over at a gate on the station's front. Three gate shapes,
# two ways to hand over, and what the station's walls do to the tow and the rope. Starts with a tow.
# Decided: the bay grabs the tow, takes only free Chunks, and pushes any rock back out.
#
# Round 4: rocks against rocks. They pass through, bounce, or bounce and break when they meet hard (M);
# C sends two at each other near the ship. Decided: bounce, and break above 130 px/s; the sliders
# start at the base values chosen (15 rocks, 50 px/s, 5% hold a Chunk, 5% of trips have a free one).
#
# Rocks aren't physics bodies: contact is judged here, on the speed relative to the drifting rock,
# with the game's own damage limits.

enum Mode { ROPE, ROPE_AND_GUN, NO_UPGRADE }
enum Kind { CHUNK, ROCK }
enum RopeState { IDLE, FLYING, STUCK }
enum Gate { BAY, FIELD, THROUGH }
enum Tow { NOTHING, CHUNK, LOADED_ROCK, PLAIN_ROCK }
enum Meet { PASS, BOUNCE, BREAK }
enum Plain { PUSHED_OUT, TAKEN_FREE, SCRAP }

const GATE_NAMES: Array[String] = ["BAY", "CATCH FIELD", "FLY-THROUGH"]
const TOW_NAMES: Array[String] = ["none", "Chunk", "loaded rock", "plain rock"]
const FRONT_Y := World.SPACE_TOP_Y
const GATE_DEPTHS: Array[float] = [150.0, 130.0, 200.0]
const BEAM := 14.0
const CLAMP_TIME := 0.8
const SCRAP_PAY := 200
const TOW_START := Vector2(1000, FRONT_Y + 750.0)

const MODE_NAMES: Array[String] = ["ROPE", "ROPE + GUN", "NO UPGRADES"]
const START := Vector2(1000, World.BORDER_Y - 160)
const START_SPEED := 170.0
# Rocks come in and leave past the sides, and turn back well short of the station and the Border.
const LEFT_EDGE := -600.0
const RIGHT_EDGE := World.WORLD_WIDTH + 600.0
const TOP_EDGE := World.SPACE_TOP_Y + 150.0
const BOTTOM_EDGE := World.BORDER_Y - 250.0
const EDGE_BAND := 250.0
const BIG_RADIUS := 52.0
const MEDIUM_RADIUS := 28.0
const SMALL_RADIUS := 13.0
const SMALL_CHUNK := 11.0
const LARGE_CHUNK := 24.0
const SHOT_SPEED := 450.0
const SHOT_LIFE := 1.3
const SHOT_COOLDOWN := 0.25
const ROPE_SPEED := 600.0
const TOW_LENGTH := 60.0
const ROCK_COLOR := Color(0.45, 0.47, 0.52)
# What a Chunk holds: name, weight in the draw, made-up euros per Crate, colour.
const CONTENTS := [
	["WATER", 20, 900, Color(0.4, 0.7, 1.0)],
	["ORE", 25, 1200, Color(1.0, 0.6, 0.25)],
	["LEAD", 18, 2500, Color(0.6, 0.65, 0.85)],
	["SILVER", 14, 8000, Color(0.9, 0.95, 1.0)],
	["GOLD", 9, 20000, Color(1.0, 0.85, 0.2)],
	["ALIEN TECH", 6, 40000, Color(0.4, 1.0, 0.6)],
	["ARTIFACT ?", 8, 0, Color(0.9, 0.4, 1.0)],
]

class Rock:
	var kind: Kind
	var at: Vector2
	var speed: Vector2
	var spin: float
	var angle := 0.0
	var radius: float
	var outline: PackedVector2Array
	var overlapping := false
	# Index into CONTENTS; -1 for a plain rock.
	var content := -1
	# Once roped, the station's walls stop it and the field's edges no longer turn it back.
	var handled := false
	# Share of its worth left after knocks against the station.
	var worth := 1.0

class Shot:
	var at: Vector2
	var speed: Vector2
	var left := SHOT_LIFE

# Fuel left on reaching START after a climb from the pad with a full tank, measured in round 1.
var climb_fuel := {"Sparrow": 3596.0, "Mule": 8820.0, "Halo": 5965.0}

var tuning := {}
var mode := Mode.ROPE
var type := ShipType.SPARROW
var jets := false
var only_chunks := false
var glint := true
var field_seed := 1
var gate := Gate.BAY
var gate_grabs := true
var plain := Plain.PUSHED_OUT
var start_tow := Tow.NOTHING
var chips := true
var station_wall := PackedVector2Array()
var walls: Array[PackedVector2Array] = []
var gate_buttons: Array[Button] = []
var hand_buttons: Array[Button] = []
var tow_buttons: Array[Button] = []
var clamped: Rock
var clamp_left := 0.0
var wall_time := 0.0
var gate_time := 0.0
var knocks := 0
var meet := Meet.BREAK
var meet_buttons: Array[Button] = []
var meetings := 0
var breaks := 0
var freed := 0

var main: Node
var lander: Lander
var hangar: Hangar
var field: Node2D
var sliders: VBoxContainer
var gate_sliders: VBoxContainer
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

var rope := RopeState.IDLE
var rope_to: Rock
var rope_tip := Vector2.ZERO
var rope_length := 0.0

var trip_time := 0.0
var trip_fuel := 0.0
var haul: Array[String] = []
var haul_value := 0
var hits := 0
var snaps := 0
var results: Array[String] = []


func _ready() -> void:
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
	station_wall = (main.get_node("Station").get_child(0) as CollisionPolygon2D).polygon
	build_panel()
	build_gate_panel()
	sliders.hide()
	restart()


# Panel

func build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(12, 12)
	box.add_theme_constant_override("separation", 2)
	layer.add_child(box)
	mode_buttons = add_row(box, ["1 Rope", "2 Rope + gun", "3 No upgrades"], func(i: int) -> void: set_mode(i))
	ship_buttons = add_row(box, ["4 Sparrow", "5 Mule", "6 Halo"], func(i: int) -> void: set_ship(i))
	var hint := small_label(box)
	hint.text = "SPACE rope / let go   F shoot   N Chunk nearby\nENTER new try   T same field again   H sliders"
	sliders = VBoxContainer.new()
	sliders.add_theme_constant_override("separation", 2)
	box.add_child(sliders)
	add_slider(sliders, "rocks", "Rocks *", 0, 40, 1, 15)
	add_slider(sliders, "drift", "Rock speed", 5, 150, 5, 50)
	add_slider(sliders, "loaded", "Rocks with a Chunk % *", 0, 100, 5, 5)
	add_slider(sliders, "free", "Free Chunk in a trip % *", 0, 100, 5, 5)
	add_slider(sliders, "large", "Chunks too big to fit % *", 0, 100, 5, 30)
	add_slider(sliders, "range", "Rope range", 60, 400, 20, 180)
	add_slider(sliders, "reel", "Reel speed", 10, 200, 10, 60)
	add_slider(sliders, "snap", "Rope snaps above", 20, 300, 10, 120)
	add_slider(sliders, "crates", "Crates in a small Chunk", 1, 20, 1, 5)
	add_slider(sliders, "tow", "Large Chunk (tonnes)", 1, 15, 1, 4)
	add_check(sliders, "Rope aims at Chunks only", false, func(on: bool) -> void: only_chunks = on)
	add_check(sliders, "Rocks show what's inside", true, func(on: bool) -> void: glint = on)
	add_check(sliders, "Side + reverse jets (A, D, DOWN)", false, func(on: bool) -> void:
		jets = on
		restart())
	small_label(sliders).text = "* from the next try"
	label = small_label(box)
	log_label = small_label(box)
	log_label.modulate = Color(0.7, 1.0, 0.7)


func build_gate_panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 12
	box.offset_bottom = -12
	box.add_theme_constant_override("separation", 2)
	layer.add_child(box)
	small_label(box).text = "GATE (G next shape, B hand-over, J sliders)"
	gate_buttons = add_row(box, ["Bay", "Catch field", "Fly-through"], func(i: int) -> void: set_gate(i))
	hand_buttons = add_row(box, ["You let go", "Gate grabs"], func(i: int) -> void: set_grabs(i == 1))
	small_label(box).text = "ROCKS MEETING (M next, C send two at each other)"
	meet_buttons = add_row(box, ["Pass through", "Bounce", "Bounce + break"], func(i: int) -> void: set_meet(i))
	set_meet(meet)
	small_label(box).text = "START WITH A TOW (7 8 9 0)"
	tow_buttons = add_row(box, ["7 Chunk", "8 Loaded rock", "9 Plain rock", "0 None"], func(i: int) -> void: set_tow((i + 1) % 4))
	gate_sliders = VBoxContainer.new()
	gate_sliders.add_theme_constant_override("separation", 2)
	box.add_child(gate_sliders)
	add_slider(gate_sliders, "gate_x", "Gate, px from the entry", -800, 800, 50, 350)
	add_slider(gate_sliders, "gate_width", "Gate width", 100, 320, 20, 180)
	add_slider(gate_sliders, "gentle", "Gentle: up to px/s", 10, 120, 5, 40)
	add_slider(gate_sliders, "break", "Tow breaks above px/s", 30, 300, 10, 120)
	add_slider(gate_sliders, "wall_grace", "Rope lasts on a wall, s", 0, 2, 0.1, 0.2)
	add_slider(gate_sliders, "rock_break", "Rocks break above px/s", 20, 200, 10, 130)
	add_slider(gate_sliders, "rock_bounce", "Rocks' bounce %", 0, 100, 5, 60)
	add_check(gate_sliders, "Knocks chip worth off a Chunk", true, func(on: bool) -> void: chips = on)
	add_row(gate_sliders, ["Plain rock: out", "taken, €0", "scrap €%d" % SCRAP_PAY], func(i: int) -> void:
		plain = i as Plain
		var row := gate_sliders.get_child(gate_sliders.get_child_count() - 1)
		for n in 3:
			(row.get_child(n) as Button).set_pressed_no_signal(n == i))
	(gate_sliders.get_child(-1).get_child(0) as Button).set_pressed_no_signal(true)
	gate_sliders.hide()


# Applies at once, to the rocks already out there.
func set_meet(to: int) -> void:
	meet = to as Meet
	print("RULE now %s, at %.0f s" % [["pass", "bounce", "break"][meet], trip_time])
	for i in 3:
		meet_buttons[i].set_pressed_no_signal(i == meet)


func set_gate(to: int) -> void:
	gate = to as Gate
	restart()


func set_grabs(on: bool) -> void:
	gate_grabs = on
	restart()


func set_tow(to: int) -> void:
	start_tow = to as Tow
	restart()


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
		if key == "drift":
			for rock in rocks:
				rock.speed *= now / tuning.drift
		tuning[key] = now
		text.text = "%s: %s" % [title, now]
		if key in ["gate_x", "gate_width"]:
			build_gate())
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
	if not (event is InputEventKey) or not event.pressed or event.echo:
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
			sliders.visible = not sliders.visible
		KEY_G:
			set_gate((gate + 1) % 3)
		KEY_B:
			set_grabs(not gate_grabs)
		KEY_M:
			set_meet((meet + 1) % 3)
		KEY_C:
			send_pair()
		KEY_J:
			gate_sliders.visible = not gate_sliders.visible
		KEY_7, KEY_8, KEY_9:
			set_tow(event.physical_keycode - KEY_7 + 1)
		KEY_0:
			set_tow(Tow.NOTHING)
		KEY_N:
			bring_chunk()
		KEY_SPACE:
			use_rope()


func new_ship() -> void:
	var ship := OwnedShip.new(type, 1)
	if jets:
		ship.refit([Upgrade.SIDE_THRUSTERS, Upgrade.REVERSE_THRUST])
	hangar.ships = [ship]
	hangar.put_in_service(ship)


func restart() -> void:
	if not ended and trip_time > 3.0:
		finish("RESTARTED")
	build_gate()
	new_ship()
	lander.fuel = climb_fuel[type.name]
	if start_tow == Tow.NOTHING:
		lander.fly_from(START, Vector2(0, -START_SPEED))
	else:
		lander.fly_from(TOW_START, Vector2(0, -60.0))
	lander.camera.eased_zoom = FollowCamera.DEEP_SPACE_ZOOM
	field_seed += 1
	let_go()
	spawn_field()
	if start_tow != Tow.NOTHING:
		attach_tow()
	shots.clear()
	clamped = null
	gate_time = 0.0
	knocks = 0
	meetings = 0
	breaks = 0
	freed = 0
	trip_time = 0.0
	trip_fuel = lander.fuel
	haul.clear()
	haul_value = 0
	hits = 0
	snaps = 0
	ended = false
	flash_left = 0.0
	for i in 3:
		mode_buttons[i].set_pressed_no_signal(i == mode)
		ship_buttons[i].set_pressed_no_signal(ShipType.ALL[i] == type)
		gate_buttons[i].set_pressed_no_signal(i == gate)
	for i in 2:
		hand_buttons[i].set_pressed_no_signal((i == 1) == gate_grabs)
	for i in 4:
		tow_buttons[i].set_pressed_no_signal((i + 1) % 4 == start_tow)


func spawn_field() -> void:
	rng.seed = field_seed
	rocks.clear()
	for i in int(tuning.rocks):
		var at := START
		while at.distance_to(START) < 450.0 or at.distance_to(TOW_START) < 350.0:
			at = Vector2(rng.randf_range(LEFT_EDGE, RIGHT_EDGE), rng.randf_range(TOP_EDGE, BOTTOM_EDGE))
		add_drifter(at)
	if rng.randf() * 100.0 < tuning.free:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var at := Vector2(START.x + side * rng.randf_range(350, 900), rng.randf_range(TOP_EDGE + 200, BOTTOM_EDGE - 300))
		add_chunk(at, crossing(-side) * 0.5, draw_content())


# A rock on its way across; now and then one holds a Chunk.
func add_drifter(at: Vector2, heading := 0.0) -> void:
	if heading == 0.0:
		heading = -1.0 if rng.randf() < 0.5 else 1.0
	var roll := rng.randf()
	var radius := BIG_RADIUS if roll < 0.35 else (MEDIUM_RADIUS if roll < 0.8 else SMALL_RADIUS)
	radius *= rng.randf_range(0.85, 1.15)
	var rock := add_rock(Kind.ROCK, at, crossing(heading), radius)
	if radius > 20.0 and rng.randf() * 100.0 < tuning.loaded:
		rock.content = draw_content()


func crossing(heading: float) -> Vector2:
	return Vector2(heading, rng.randf_range(-0.35, 0.35)).normalized() * tuning.drift * rng.randf_range(0.5, 1.6)


func draw_content() -> int:
	var total := 0
	for row: Array in CONTENTS:
		total += row[1]
	var pick := rng.randi() % total
	for i in CONTENTS.size():
		pick -= CONTENTS[i][1]
		if pick < 0:
			return i
	return 0


func add_chunk(at: Vector2, speed: Vector2, content: int) -> Rock:
	var chunk := add_rock(Kind.CHUNK, at, speed, LARGE_CHUNK if rng.randf() * 100.0 < tuning.large else SMALL_CHUNK)
	chunk.content = content
	return chunk


func add_rock(kind: Kind, at: Vector2, speed: Vector2, radius: float) -> Rock:
	var rock := Rock.new()
	rock.kind = kind
	rock.at = at
	rock.speed = speed
	rock.radius = radius
	rock.spin = rng.randf_range(-0.6, 0.6)
	var points := 7 if kind == Kind.CHUNK else 11
	for i in points:
		rock.outline.append(Vector2.from_angle(TAU * i / points) * radius * rng.randf_range(0.8, 1.08))
	rocks.append(rock)
	return rock


# For trying the rope without waiting for a rare find: a Chunk drifting past just out of range.
func bring_chunk() -> void:
	var side := 1.0 if lander.position.x < START.x else -1.0
	add_chunk(lander.position + Vector2(side * 260.0, -60.0) + lander.velocity, lander.velocity * 0.3 + crossing(-side) * 0.5, draw_content())


func finish(how: String) -> void:
	if ended:
		return
	ended = true
	let_go()
	note("%s  %s: %.0f s, %.0f kg fuel, %d hits, %d snaps, %d knocks, haul %s (€%d)" % [setup(how), type.name, trip_time,
		trip_fuel - lander.fuel, hits, snaps, knocks, "nothing" if haul.is_empty() else ", ".join(haul), haul_value])


func note(line: String) -> void:
	print("[%s] %s" % [MODE_NAMES[mode], line])
	results.append(line)
	if results.size() > 5:
		results.pop_front()
	log_label.text = "\n".join(results)


func setup(how: String) -> String:
	return "%s [%s, %s, tow %s, rocks %s: met %d broke %d freed %d]" % [how, GATE_NAMES[gate], "grabs" if gate_grabs else "let go",
		TOW_NAMES[start_tow], ["pass", "bounce", "break"][meet], meetings, breaks, freed]


func say(text: String, color: Color, at: Vector2) -> void:
	flash = text
	flash_color = color
	flash_left = 1.6
	flash_at = at


# Each frame

func _physics_process(delta: float) -> void:
	for rock: Rock in rocks.duplicate():
		step_rock(rock, delta)
	if meet != Meet.PASS:
		meet_rocks()
	if lander.state == Lander.State.FLYING:
		trip_time += delta
		step_rope(delta)
		touch_rocks()
	elif rope != RopeState.IDLE:
		let_go()
	step_shots(delta)
	step_gate(delta)


# The gate

func gate_zone() -> Rect2:
	var depth := GATE_DEPTHS[gate]
	var left: float = START.x + tuning.gate_x - tuning.gate_width / 2.0
	return Rect2(left, FRONT_Y - depth if gate == Gate.BAY else FRONT_Y, tuning.gate_width, depth)


# Cuts the bay out of the station's outline, or hangs the fly-through's beam under its front.
func build_gate() -> void:
	var station: Station = main.get_node("Station")
	while station.get_child_count() > 2:
		var old := station.get_child(2)
		station.remove_child(old)
		old.queue_free()
	var zone := gate_zone()
	var outline := station_wall
	if gate == Gate.BAY:
		outline = Geometry2D.clip_polygons(station_wall, Station.rect_polygon(zone.grow_side(SIDE_BOTTOM, 50.0)))[0]
	(station.get_child(0) as CollisionPolygon2D).polygon = outline
	(station.get_child(1) as Polygon2D).polygon = outline
	walls = [outline]
	if gate == Gate.THROUGH:
		var beam := Station.rect_polygon(Rect2(zone.position.x, zone.end.y, zone.size.x, BEAM))
		walls.append(beam)
		var shape := CollisionPolygon2D.new()
		shape.polygon = beam
		station.add_child(shape)
		var visual := Polygon2D.new()
		visual.polygon = beam
		visual.color = Station.WALL_COLOR
		station.add_child(visual)


func attach_tow() -> void:
	var radius: float = {Tow.CHUNK: LARGE_CHUNK, Tow.LOADED_ROCK: MEDIUM_RADIUS, Tow.PLAIN_ROCK: MEDIUM_RADIUS}[start_tow]
	var kind := Kind.CHUNK if start_tow == Tow.CHUNK else Kind.ROCK
	var rock := add_rock(kind, lander.position + Vector2(0, TOW_LENGTH + radius), lander.velocity, radius)
	if start_tow != Tow.PLAIN_ROCK:
		rock.content = 4
	rock.handled = true
	rope = RopeState.STUCK
	rope_to = rock
	rope_tip = rock.at
	rope_length = TOW_LENGTH + radius


func step_gate(delta: float) -> void:
	var zone := gate_zone()
	if lander.state == Lander.State.FLYING and rope == RopeState.STUCK and lander.position.y < FRONT_Y + 500.0:
		gate_time += delta
	if clamped:
		clamped.at = clamped.at.lerp(zone.get_center(), 1.0 - exp(-5.0 * delta))
		clamp_left -= delta
		if clamp_left <= 0.0:
			var done := clamped
			clamped = null
			rocks.erase(done)
			hand_over(done)
		return
	for rock in rocks:
		if not rock.handled or not zone.has_point(rock.at) or rock.speed.length() > tuning.gentle:
			continue
		var roped := rope != RopeState.IDLE and rock == rope_to
		if roped and not gate_grabs:
			continue
		if rock.kind == Kind.ROCK and (rock.content >= 0 or plain == Plain.PUSHED_OUT):
			if roped:
				let_go()
			# The way out: down, or on through the side it's nearer.
			var out := Vector2.DOWN
			if gate == Gate.THROUGH:
				out = Vector2(signf(rock.at.x - zone.get_center().x + 0.01), 0)
			rock.speed = out * (tuning.gentle + 20.0)
			say("NOTHING IN THAT" if rock.content < 0 else "BREAK IT OPEN FIRST", Color.ORANGE, rock.at)
			continue
		if roped:
			let_go()
		clamped = rock
		clamp_left = CLAMP_TIME
		rock.speed = Vector2.ZERO
		rock.spin = 0.0
		return


func nearest_on_outline(at: Vector2, outline: PackedVector2Array) -> Vector2:
	var best := Vector2.INF
	for i in outline.size():
		var point := Geometry2D.get_closest_point_to_segment(at, outline[i], outline[(i + 1) % outline.size()])
		if best == Vector2.INF or point.distance_squared_to(at) < best.distance_squared_to(at):
			best = point
	return best


# The station against something that has been on the rope: a circle against its walls.
func knock_station(rock: Rock) -> void:
	if rock.at.y > FRONT_Y + 300.0:
		return
	for wall in walls:
		var point := nearest_on_outline(rock.at, wall)
		var inside := Geometry2D.is_point_in_polygon(rock.at, wall)
		if not inside and rock.at.distance_to(point) >= rock.radius:
			continue
		var normal := (point - rock.at if inside else rock.at - point).normalized()
		rock.at = point + normal * rock.radius
		var closing := -rock.speed.dot(normal)
		if closing <= 0.0:
			continue
		var along := rock.speed + normal * closing
		rock.speed = along * Lander.SURFACE_SPEED_KEPT + normal * closing * Lander.BOUNCE_SHARE
		if closing > tuning.break:
			knocks += 1
			say("BROKE ON THE STATION (%.0f px/s)" % closing, Color(1.0, 0.35, 0.3), rock.at)
			if rock.kind == Kind.CHUNK:
				rocks.erase(rock)
				note("%s at %.0f px/s" % [setup("CHUNK BROKE"), closing])
			else:
				split(rock)
			return
		if closing > Lander.NO_DAMAGE_SPEED:
			knocks += 1
			if chips and rock.content >= 0:
				var loss := 0.5 * inverse_lerp(Lander.NO_DAMAGE_SPEED, tuning.break, closing)
				rock.worth = maxf(rock.worth - loss, 0.0)
				say("CHUNK −%.0f%%" % (loss * 100.0), Color.ORANGE, rock.at)
			else:
				say("KNOCK (%.0f px/s)" % closing, Color.ORANGE, rock.at)


func rope_on_wall() -> bool:
	for wall in walls:
		if not Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([lander.position, rope_tip]), wall).is_empty():
			return true
	return false


func step_rock(rock: Rock, delta: float) -> void:
	rock.at += rock.speed * delta
	rock.angle += rock.spin * delta
	if rock.handled:
		if rock != clamped:
			knock_station(rock)
		if rock.at.y > World.BORDER_Y:
			rocks.erase(rock)
		return
	# Curves back before the station and the Border, and leaves past the sides; another comes in.
	if rock.at.y < TOP_EDGE + EDGE_BAND:
		rock.speed.y += 25.0 * delta
	elif rock.at.y > BOTTOM_EDGE - EDGE_BAND:
		rock.speed.y -= 25.0 * delta
	if rock.at.y < TOP_EDGE:
		rock.speed.y = absf(rock.speed.y)
	elif rock.at.y > BOTTOM_EDGE:
		rock.speed.y = -absf(rock.speed.y)
	if (rock.at.x < LEFT_EDGE and rock.speed.x < 0.0) or (rock.at.x > RIGHT_EDGE and rock.speed.x > 0.0):
		rocks.erase(rock)
		if rocks.filter(func(one: Rock) -> bool: return one.kind == Kind.ROCK).size() < int(tuning.rocks):
			var heading := 1.0 if rng.randf() < 0.5 else -1.0
			add_drifter(Vector2(LEFT_EDGE if heading > 0.0 else RIGHT_EDGE, rng.randf_range(TOP_EDGE + 100, BOTTOM_EDGE - 100)), heading)


# Rocks against rocks: circles, sharing momentum by mass.
func meet_rocks() -> void:
	var broken: Array[Rock] = []
	for i in rocks.size():
		var a := rocks[i]
		for j in range(i + 1, rocks.size()):
			var b := rocks[j]
			var reach := a.radius + b.radius
			if absf(a.at.x - b.at.x) >= reach or a.at.distance_squared_to(b.at) >= reach * reach:
				continue
			if a == clamped or b == clamped:
				continue
			var normal := (b.at - a.at).normalized() if a.at != b.at else Vector2.RIGHT
			var mass_a := rock_mass(a)
			var mass_b := rock_mass(b)
			var overlap := reach - a.at.distance_to(b.at)
			a.at -= normal * overlap * mass_b / (mass_a + mass_b)
			b.at += normal * overlap * mass_a / (mass_a + mass_b)
			var closing := (a.speed - b.speed).dot(normal)
			if closing <= 0.0:
				continue
			var impulse: float = (1.0 + tuning.rock_bounce / 100.0) * closing / (1.0 / mass_a + 1.0 / mass_b)
			a.speed -= normal * impulse / mass_a
			b.speed += normal * impulse / mass_b
			var graze := (b.speed - a.speed).dot(normal.orthogonal()) * 0.01
			a.spin = clampf(a.spin + graze, -2.0, 2.0)
			b.spin = clampf(b.spin + graze, -2.0, 2.0)
			if closing < 5.0:
				continue
			meetings += 1
			if meet == Meet.BREAK and closing > tuning.rock_break:
				# The lighter one breaks, or both when they're alike. Free Chunks only bounce.
				if a.kind == Kind.ROCK and mass_a < mass_b * 1.5 and a not in broken:
					broken.append(a)
				if b.kind == Kind.ROCK and mass_b < mass_a * 1.5 and b not in broken:
					broken.append(b)
	for rock in broken:
		breaks += 1
		if rock.content >= 0 and rock.radius <= 40.0:
			freed += 1
		split(rock)


# Two rocks, one with a Chunk inside, meeting ahead of the ship in about 2 s.
func send_pair() -> void:
	var middle := lander.position + lander.velocity * 2.0 + Vector2(0, -200)
	for side: float in [-1.0, 1.0]:
		var rock := add_rock(Kind.ROCK, middle + Vector2(side * 140.0, side * 8.0), Vector2(-side * 50.0, 0), MEDIUM_RADIUS)
		if side > 0.0:
			rock.content = draw_content()


# The rope

func rock_mass(rock: Rock) -> float:
	if rock.kind == Kind.ROCK:
		return rock.radius * rock.radius * 12.0
	return tuning.tow * 1000.0 if rock.radius > 20.0 else tuning.crates * Commodity.CRATE_MASS


func fits_aboard(rock: Rock) -> bool:
	return rock.kind == Kind.CHUNK and rock.radius < 20.0 and room() >= int(tuning.crates)


# What the rope would stick to now: the nearest thing in range, measured to its edge.
func rope_target() -> Rock:
	if mode == Mode.NO_UPGRADE:
		return null
	var best: Rock = null
	var nearest: float = tuning.range
	for rock in rocks:
		if only_chunks and rock.content < 0:
			continue
		var gap := rock.at.distance_to(lander.position) - rock.radius
		if gap < nearest and rock != clamped:
			nearest = gap
			best = rock
	return best


func use_rope() -> void:
	if rope != RopeState.IDLE:
		let_go()
		return
	if lander.state != Lander.State.FLYING or mode == Mode.NO_UPGRADE:
		return
	rope_to = rope_target()
	if rope_to == null:
		say("NOTHING IN RANGE", Color.ORANGE, lander.position)
		return
	rope = RopeState.FLYING
	rope_tip = lander.position


func let_go() -> void:
	rope = RopeState.IDLE
	rope_to = null


func snap(why: String) -> void:
	snaps += 1
	say(why, Color(1.0, 0.35, 0.3), lander.position)
	let_go()


func step_rope(delta: float) -> void:
	if rope == RopeState.IDLE:
		return
	if rope_to not in rocks:
		let_go()
		return
	wall_time = wall_time + delta if rope_on_wall() else 0.0
	if wall_time > (tuning.wall_grace if rope == RopeState.STUCK else 0.0):
		snap("ROPE CUT ON THE STATION")
		return
	if rope == RopeState.FLYING:
		rope_tip = rope_tip.move_toward(rope_to.at, (ROPE_SPEED + rope_to.speed.length()) * delta)
		if rope_tip.distance_to(rope_to.at) <= rope_to.radius:
			rope = RopeState.STUCK
			rope_to.handled = true
			rope_length = lander.position.distance_to(rope_to.at)
		elif rope_tip.distance_to(lander.position) > tuning.range * 1.6:
			snap("MISSED")
		return
	rope_tip = rope_to.at
	if lander.position.y > World.BORDER_Y - 40.0:
		snap("ROPE CUT AT THE BORDER")
		return
	var aboard := fits_aboard(rope_to)
	var shortest := 0.0 if aboard else TOW_LENGTH + rope_to.radius
	rope_length = maxf(rope_length - tuning.reel * delta, shortest) if rope_length > shortest else shortest
	var line := rope_to.at - lander.position
	var along := line.normalized()
	# Never pays out: only pulls when taut. The pull is shared by mass, so a heavy rock drags the ship.
	var over := line.length() - rope_length
	if over > 0.0:
		var parting := (rope_to.speed - lander.velocity).dot(along)
		if parting > tuning.snap:
			snap("ROPE SNAPPED (%.0f px/s)" % parting)
			return
		var change := maxf(parting + minf(over * 6.0, tuning.reel), 0.0)
		var ship_mass := lander.total_mass()
		var other := rock_mass(rope_to)
		var pull := change / (1.0 / ship_mass + 1.0 / other)
		lander.velocity += along * pull / ship_mass
		rope_to.speed -= along * pull / other
	# The winch brakes a tow as it nears its shortest, so it doesn't coast on into the ship.
	if not aboard and line.length() < shortest + 50.0:
		var closing := (lander.velocity - rope_to.speed).dot(along)
		if closing > 0.0:
			var total := lander.total_mass() + rock_mass(rope_to)
			var slowed := closing * (1.0 - exp(-6.0 * delta))
			lander.velocity -= along * slowed * rock_mass(rope_to) / total
			rope_to.speed += along * slowed * lander.total_mass() / total
	# A small Chunk on the rope loses its sideways swing, so it comes in instead of orbiting.
	if aboard:
		var swing := rope_to.speed - lander.velocity
		swing -= along * swing.dot(along)
		rope_to.speed -= swing * (1.0 - exp(-2.0 * delta))
		if rope_to.at.distance_to(nearest_on_hull(rope_to.at)) <= rope_to.radius + 4.0:
			take(rope_to)


# The gate has it.
func hand_over(rock: Rock) -> void:
	if rock.content < 0:
		var paid := SCRAP_PAY if plain == Plain.SCRAP else 0
		haul_value += paid
		say("ROCK TAKEN  €%d" % paid, Color.WHITE, gate_zone().get_center())
	else:
		bank(rock, 1000.0 * tuning.tow / Commodity.CRATE_MASS * rock.worth, "GATE TAKES ")
	note("%s  %s: %.0f s near the station, %.0f kg fuel, %d hits, %d snaps, %d knocks, worth left %.0f%%" % [setup("HANDED OVER"),
		type.name, gate_time, trip_fuel - lander.fuel, hits, snaps, knocks, rock.worth * 100.0])


func take(rock: Rock) -> void:
	var ship_mass := lander.total_mass()
	var added := rock_mass(rock)
	lander.velocity = (lander.velocity * ship_mass + rock.speed * added) / (ship_mass + added)
	# Every content weighs the same here, so ORE stands in for all of them.
	hangar.load_goods(lander.ship, Commodity.ORE, int(tuning.crates))
	bank(rock, tuning.crates, "+")
	rocks.erase(rock)
	let_go()


func bank(rock: Rock, crates: float, prefix: String) -> void:
	var row: Array = CONTENTS[rock.content]
	var text: String = row[0]
	var value := int(row[2] * crates)
	if row[2] == 0:
		text = "ARTIFACT (good)" if rng.randf() < 0.5 else "ARTIFACT (cursed)"
	haul.append(text)
	haul_value += value
	say("%s%s  €%d" % [prefix, text, value], row[3], lander.position)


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


# Crates that still fit, by capacity and by the Maximum weight with the fuel now aboard.
func room() -> int:
	return floori(minf(lander.ship.capacity_left(), lander.ship.maximum_weight() - lander.total_mass()) / Commodity.CRATE_MASS)


func touch_rocks() -> void:
	for rock: Rock in rocks.duplicate():
		if rock.at.distance_to(lander.position) > rock.radius + 60.0:
			rock.overlapping = false
			continue
		var gap := rock.at.distance_to(nearest_on_hull(rock.at)) - rock.radius
		if gap > 0.0:
			if gap > 3.0:
				rock.overlapping = false
			continue
		# A small Chunk being reeled in comes aboard; everything else is a solid lump.
		if rope == RopeState.STUCK and rock == rope_to and fits_aboard(rock):
			continue
		if not hit(rock, lander.velocity - rock.speed):
			return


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
	var other := rock_mass(rock)
	var impulse := (1.0 + Lander.BOUNCE_SHARE) * closing / (1.0 / ship_mass + 1.0 / other)
	lander.velocity += normal * impulse / ship_mass
	rock.speed -= normal * impulse / other
	rock.speed = rock.speed.limit_length(200.0)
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
	if mode == Mode.ROPE_AND_GUN and lander.state == Lander.State.FLYING and cooldown <= 0.0 and Input.is_physical_key_pressed(KEY_F):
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


# Big rocks split into medium ones and those into small ones, which a last shot clears. A Chunk inside
# goes to one half and comes free when its medium rock breaks. A Chunk that is shot is lost.
func split(rock: Rock) -> void:
	rocks.erase(rock)
	if rock.kind == Kind.CHUNK:
		say("%s LOST" % CONTENTS[rock.content][0], Color(1.0, 0.35, 0.3), rock.at)
		return
	if rock.radius < 20.0:
		return
	var big := rock.radius > 40.0
	var away := Vector2.from_angle(rng.randf() * TAU)
	for side: float in [-1.0, 1.0]:
		var speed: Vector2 = rock.speed + away * side * 30.0 * rng.randf_range(0.6, 1.2)
		var half := add_rock(Kind.ROCK, rock.at + away * side * rock.radius * 0.6, speed, MEDIUM_RADIUS if big else SMALL_RADIUS)
		if big and side > 0.0:
			half.content = rock.content
	if not big and rock.content >= 0:
		add_chunk(rock.at, rock.speed, rock.content)
		say(CONTENTS[rock.content][0], CONTENTS[rock.content][3], rock.at)


func _process(delta: float) -> void:
	flash_left -= delta
	var lines := PackedStringArray()
	lines.append("%s   %s   field %d" % [MODE_NAMES[mode], type.name, field_seed])
	lines.append("speed %.0f   time %.0f s   fuel %.0f kg" % [lander.velocity.length(), trip_time, lander.fuel])
	lines.append("ship %.0f kg   Condition %.0f%%   room %d Crates" % [lander.total_mass(), lander.ship.condition * 100.0, room()])
	lines.append("rocks out %d   met %d   broke %d   Chunks freed %d" % [rocks.size(), meetings, breaks, freed])
	if rope == RopeState.STUCK:
		var what: String = "a plain rock" if rope_to.content < 0 else CONTENTS[rope_to.content][0]
		lines.append("%s %s, %.0f kg" % ["REELING IN" if fits_aboard(rope_to) else "TOWING", what, rock_mass(rope_to)])
		lines.append("tow's speed %.0f (gentle: up to %.0f)   worth left %.0f%%" % [rope_to.speed.length(), tuning.gentle, rope_to.worth * 100.0])
	lines.append("haul: %s  €%d" % ["nothing yet" if haul.is_empty() else ", ".join(haul), haul_value])
	label.text = "\n".join(lines)
	field.queue_redraw()


# Cyan while empty; green when what's in it is slow enough, red when it's too fast.
func draw_gate(on_screen: float) -> void:
	var zone := gate_zone()
	var color := Station.SPOT_COLOR
	for rock in rocks:
		if rock.handled and zone.has_point(rock.at):
			color = Color(0.4, 1.0, 0.5) if rock.speed.length() <= tuning.gentle else Color(1.0, 0.35, 0.3)
	field.draw_rect(zone, Color(color, 0.12))
	field.draw_rect(zone, color, false, 2.0 * on_screen)
	if gate == Gate.THROUGH:
		# Struts behind the ship; only the beam is solid.
		for x: float in [zone.position.x + 4.0, zone.end.x - 4.0]:
			field.draw_line(Vector2(x, zone.position.y), Vector2(x, zone.end.y), Color(Station.WALL_COLOR, 0.6), 5.0)


func draw_field() -> void:
	var on_screen := 1.0 / lander.camera.zoom.x
	draw_gate(on_screen)
	for rock in rocks:
		field.draw_set_transform(rock.at, rock.angle)
		field.draw_colored_polygon(rock.outline, CONTENTS[rock.content][3] if rock.kind == Kind.CHUNK else ROCK_COLOR)
		if rock.kind == Kind.ROCK and rock.content >= 0 and glint:
			for i in 3:
				field.draw_circle(Vector2.from_angle(i * 2.1) * rock.radius * 0.5, rock.radius * 0.12, CONTENTS[rock.content][3])
	field.draw_set_transform(Vector2.ZERO)
	if rope == RopeState.IDLE:
		var target := rope_target()
		if target and lander.state == Lander.State.FLYING:
			field.draw_arc(target.at, target.radius + 10.0, 0, TAU, 32, Color(0.4, 1.0, 0.5, 0.8), 2.0 * on_screen)
	else:
		field.draw_line(lander.position, rope_tip, Color(0.95, 0.9, 0.7), 2.0 * on_screen)
		field.draw_circle(rope_tip, 3.0 * on_screen, Color(0.95, 0.9, 0.7))
	for shot in shots:
		field.draw_circle(shot.at, 3.0, Color(0.6, 0.95, 1.0))
	if flash_left > 0.0:
		field.draw_set_transform(flash_at, 0.0, Vector2.ONE * on_screen)
		field.draw_string(ThemeDB.fallback_font, Vector2(16, -16), flash, HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			Color(flash_color, minf(flash_left, 1.0)))
		field.draw_set_transform(Vector2.ZERO)
