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
# Rocks aren't physics bodies: contact is judged here, on the speed relative to the drifting rock,
# with the game's own damage limits.

enum Mode { ROPE, ROPE_AND_GUN, NO_UPGRADE }
enum Kind { CHUNK, ROCK }
enum RopeState { IDLE, FLYING, STUCK }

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

var main: Node
var lander: Lander
var hangar: Hangar
var field: Node2D
var sliders: VBoxContainer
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
	build_panel()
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
	add_slider(sliders, "rocks", "Rocks *", 0, 40, 1, 14)
	add_slider(sliders, "drift", "Rock speed", 5, 150, 5, 40)
	add_slider(sliders, "loaded", "Rocks with a Chunk % *", 0, 100, 5, 15)
	add_slider(sliders, "free", "Free Chunk in a trip % *", 0, 100, 5, 20)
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
	new_ship()
	lander.fuel = climb_fuel[type.name]
	lander.fly_from(START, Vector2(0, -START_SPEED))
	lander.camera.eased_zoom = FollowCamera.DEEP_SPACE_ZOOM
	field_seed += 1
	let_go()
	spawn_field()
	shots.clear()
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


func spawn_field() -> void:
	rng.seed = field_seed
	rocks.clear()
	for i in int(tuning.rocks):
		var at := START
		while at.distance_to(START) < 450.0:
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
	note("%s  %s: %.0f s, %.0f kg fuel, %d hits, %d snaps, haul %s (€%d)" % [how, type.name, trip_time,
		trip_fuel - lander.fuel, hits, snaps, "nothing" if haul.is_empty() else ", ".join(haul), haul_value])


func note(line: String) -> void:
	print("[%s] %s" % [MODE_NAMES[mode], line])
	results.append(line)
	if results.size() > 5:
		results.pop_front()
	log_label.text = "\n".join(results)


func say(text: String, color: Color, at: Vector2) -> void:
	flash = text
	flash_color = color
	flash_left = 1.6
	flash_at = at


# Each frame

func _physics_process(delta: float) -> void:
	for rock: Rock in rocks.duplicate():
		step_rock(rock, delta)
	if lander.state == Lander.State.FLYING:
		trip_time += delta
		step_rope(delta)
		touch_rocks()
	elif rope != RopeState.IDLE:
		let_go()
	step_shots(delta)


func step_rock(rock: Rock, delta: float) -> void:
	rock.at += rock.speed * delta
	rock.angle += rock.spin * delta
	if rope == RopeState.STUCK and rock == rope_to:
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
		if gap < nearest:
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
	if rope == RopeState.FLYING:
		rope_tip = rope_tip.move_toward(rope_to.at, (ROPE_SPEED + rope_to.speed.length()) * delta)
		if rope_tip.distance_to(rope_to.at) <= rope_to.radius:
			rope = RopeState.STUCK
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
	elif rope_to.content >= 0 and lander.position.y < World.SPACE_TOP_Y + 140.0 and absf(lander.position.x - START.x) < 250.0:
		hand_over(rope_to)


# Towed to the station's entry, where the station takes it (its passages are too narrow to tow through).
func hand_over(rock: Rock) -> void:
	bank(rock, 1000.0 * tuning.tow / Commodity.CRATE_MASS, "STATION TAKES THE ")
	rocks.erase(rock)
	let_go()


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
	if rope == RopeState.STUCK:
		var what: String = "a plain rock" if rope_to.content < 0 else CONTENTS[rope_to.content][0]
		lines.append("%s %s, %.0f kg" % ["REELING IN" if fits_aboard(rope_to) else "TOWING", what, rock_mass(rope_to)])
	lines.append("haul: %s  €%d" % ["nothing yet" if haul.is_empty() else ", ".join(haul), haul_value])
	label.text = "\n".join(lines)
	field.queue_redraw()


func draw_field() -> void:
	var on_screen := 1.0 / lander.camera.zoom.x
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
