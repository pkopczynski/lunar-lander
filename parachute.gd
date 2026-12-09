class_name Parachute
extends Node2D
# The LANDING PARACHUTE's canopy once it's out: a light body of its own in still air, joined to an
# anchor on the top of the hull (`Lander.anchor_point()`) by one shroud line of `LINE_LENGTH`
# that is taut or slack (ADR 0010). Drag acts on the canopy, never on the ship: a taut line pulls the
# ship at the anchor, through its centre of mass (`Lander.apply_impulse_at()`), so the ship hangs and
# swings under it, and while it's out the air and the line damp the ship's spin. The Lander steps it
# every Flying frame after gravity and thrust (`step()`) and decides when it's deployed and
# released; it knows nothing of packs or the Hangar.
#
# The canopy is a dome (`dome()`: a half-ellipse on its skirt, bulging along `lean`) whose skirt's
# middle is `canopy`. `lean` turns smoothly (`LEAN_SMOOTHING`) toward the line while it's taut, and
# against the canopy's motion while it's slack; the dome is the canopy's shape for hits as well as
# for drawing.
#
# States (`state`): NONE (nothing out), DEPLOYING (Deployment: unfurling for `DEPLOY_TIME`, its drag
# ramping from 0 to full, `fill()`), OPEN, DRAPED_ON_HULL and DRAPED_ON_SOLID. A free canopy
# (DEPLOYING or OPEN) whose dome newly meets the hull, or a solid the hull can hit (never decor), is
# torn when its closing speed is above `TEAR_SPEED`, and draped otherwise: a draped canopy gives no
# drag. Draped on the hull, it rides on it until the ship falls away from it at `REFILL_SPEED`, then
# fills again (OPEN, no new Deployment). Solids stop the canopy whatever its state: every step it's
# pushed back out of any it entered (`push_out_of_solids()`), keeping only its motion along the
# surface. Draped on a solid, it lies still and never holds the ship: once the line is taut it's
# dragged along the surface after the anchor, with no pull on the ship, and fills again once clear
# of every solid. It collapses above the air (`Lander.PARACHUTE_MIN_AIR`). Draping and filling
# again morph its drawn shape over `DRAPE_TIME` (`drape`).
#
# `release(how)` ends it: what's left is only drawn for `REMNANT_TIME` (a cut-away or collapsed
# canopy floats off, a torn one falls away as shreds, one on a ship that stopped flying sags and
# fades), with no physics. Its own state is plain data the tests read and set (`canopy`,
# `canopy_velocity`). It's the `Parachute` node right below `Lander` in `main.tscn`, at the origin,
# so it draws in world coordinates, after the ship and before the Foreground and near clouds, and
# isn't tinted with the ship's state colour.

enum State { NONE, DEPLOYING, OPEN, DRAPED_ON_HULL, DRAPED_ON_SOLID }
# What release() leaves to draw while it fades.
enum Remnant { NONE, FLOATING, SHREDS, SAGGING }

# The canopy's mass (air carried along included) and weight as shares of the reference mass. Its
# drag holds a ship at the reference mass, in full gravity, to TERMINAL_SPEED, the canopy's own weight
# counted; heavier ships fall faster.
const MASS_SHARE := 0.1
const WEIGHT_SHARE := 0.02
const TERMINAL_SPEED := 70.0
const DRAG := Lander.GRAVITY * (1.0 + WEIGHT_SHARE) / (TERMINAL_SPEED * TERMINAL_SPEED)
const LINE_LENGTH := 70.0
const DEPLOY_TIME := 0.6
# While it's out, the air and the line damp the ship's spin by this much per second.
const SWING_DAMPING := 0.8
# A free canopy hitting the hull or a solid faster than this tears; slower, it drapes. Draped on the
# hull, it fills again once the ship falls away from it faster than REFILL_SPEED.
const TEAR_SPEED := 100.0
const REFILL_SPEED := 30.0
# The lean follows its target at this rate (per second, exponential); the canopy's motion sets the
# target while the line is slack only above LEAN_MIN_SPEED.
const LEAN_SMOOTHING := 6.0
const LEAN_MIN_SPEED := 10.0
# Pushing the canopy back out of a solid: steps of this size, at most this many.
const PUSH_STEP := 1.5
const PUSH_STEPS := 24

const CANOPY_RADIUS := Vector2(40.0, 22.0)
const CANOPY_SEGMENTS := 12
const CANOPY_COLOR := Color(0.9, 0.35, 0.25)
const SHROUD_COLOR := Color(0.95, 0.95, 1.0)
# Deployment: a narrow streamer that flaps as it widens into the canopy.
const STREAMER_WIDTH := 0.15
const STREAMER_LENGTH := 2.0
const FLAP_HZ := 9.0
const FLAP_SHARE := 0.25
# Draped over the hull: the hull's outline this deep below its top, a little outside it. Draped on
# a solid: the dome flattened to DRAPED_HEIGHT. Either shape morphs in (and back out) over DRAPE_TIME.
const DRAPE_DEPTH := 14.0
const DRAPE_GAP := 2.0
const DRAPED_HEIGHT := 0.25
const DRAPE_TIME := 0.25
# Wider than any hull, for clipping its top.
const DRAPE_REACH := 1000.0
# A shape too thin to fill is drawn as a line this wide.
const THIN_WIDTH := 2.0
# What's left after release(): drawn for REMNANT_TIME, fading out.
const REMNANT_TIME := 1.5
# A floating canopy soon stops with the air and rises; a sagging one sinks to the solid below it,
# flattening to SAG_HEIGHT and less as it fades.
const FLOAT_RISE := 30.0
const FLOAT_EASE := 200.0
const SAG_REACH := 300.0
const SAG_FALL := 40.0
const SAG_HEIGHT := 0.6
const SHRED_COUNT := 6
const SHRED_SIZE := 7.0
const SHRED_SPREAD := 60.0

var state := State.NONE
# The middle of the canopy's skirt, where the line meets it, and its velocity (world, px/s).
var canopy := Vector2.ZERO
var canopy_velocity := Vector2.ZERO
var deploy_time := 0.0
# Whether the line was taut on the last step, and whether the canopy was already against the hull
# or a solid (so lying there isn't a new hit).
var taut := false
var against_hull := false
var against_solid := false
# The way the dome bulges (up along the line when taut), turning smoothly.
var lean := Vector2.UP
# 0 open → 1 draped, morphing the drawn shape; whether the last drape was over the hull.
var drape := 0.0
var draped_on_hull := false
var remnant := Remnant.NONE
var remnant_left := 0.0
var remnant_at := Vector2.ZERO
var remnant_velocity := Vector2.ZERO
var remnant_lean := Vector2.UP
var shreds: Array[Vector2] = []
var sag_floor := 0.0
var dome_shape := ConvexPolygonShape2D.new()

@onready var lander: Lander = $"../Lander"


# Anything out: unfurling, open or draped.
func is_out() -> bool:
	return state != State.NONE


func is_draped() -> bool:
	return state == State.DRAPED_ON_HULL or state == State.DRAPED_ON_SOLID


# How much of its drag the canopy has: 0 → 1 through Deployment, 1 open, 0 draped.
func fill() -> float:
	match state:
		State.DEPLOYING:
			return clampf(deploy_time / DEPLOY_TIME, 0.0, 1.0)
		State.OPEN:
			return 1.0
	return 0.0


# Deployment starts: the pack bursts at the anchor, moving with the ship.
func deploy() -> void:
	state = State.DEPLOYING
	deploy_time = 0.0
	canopy = lander.anchor_point()
	canopy_velocity = lander.velocity
	taut = false
	against_hull = true
	against_solid = false
	lean = Vector2.UP.rotated(lander.rotation)
	drape = 0.0
	remnant = Remnant.NONE
	queue_redraw()


# Ends it, leaving what's drawn as it fades. Tearing at the opening releases nothing that was out.
func release(how: Remnant) -> void:
	if not is_out():
		lean = Vector2.UP.rotated(lander.rotation)
	if is_out() or how == Remnant.SHREDS:
		start_remnant(how, canopy if is_out() else lander.anchor_point())
	state = State.NONE
	taut = false


# One Flying frame, after the ship's gravity and thrust: the canopy's own motion, its hits, the line
# and the solids.
func step(delta: float) -> void:
	if not is_out():
		return
	var air := lander.gravity_share()
	if air < Lander.PARACHUTE_MIN_AIR:
		release(Remnant.FLOATING)
		return
	lander.spin *= exp(-SWING_DAMPING * delta)
	if state == State.DEPLOYING:
		deploy_time += delta
		if deploy_time >= DEPLOY_TIME:
			state = State.OPEN
	drape = move_toward(drape, 1.0 if is_draped() else 0.0, delta / DRAPE_TIME)
	queue_redraw()
	match state:
		State.DRAPED_ON_HULL:
			ride_on_hull()
		State.DRAPED_ON_SOLID:
			drag_along_solid(delta)
		_:
			fly(air, delta)


# A free canopy: its weight, its drag against still air, its hits, then the line and the solids.
func fly(air: float, delta: float) -> void:
	canopy_velocity.y += Lander.GRAVITY * WEIGHT_SHARE / MASS_SHARE * air * delta
	var speed := canopy_velocity.length()
	var slowing := minf(DRAG * air * fill() / MASS_SHARE * speed * speed * delta, speed)
	if speed > 0.0:
		canopy_velocity -= canopy_velocity / speed * slowing
	canopy += canopy_velocity * delta
	if hit():
		return
	pull()
	turn_lean(line_direction() if taut else -canopy_velocity, delta)
	push_out_of_solids()


# Draped over the hull, it moves with the ship until the ship falls away from it.
func ride_on_hull() -> void:
	canopy = lander.anchor_point()
	lean = Vector2.UP.rotated(lander.rotation)
	if lander.velocity.y > REFILL_SPEED:
		state = State.OPEN
		canopy_velocity = Vector2.ZERO
		against_hull = true
	else:
		canopy_velocity = lander.velocity


# Draped on a solid, it lies still; once the line is taut it's dragged after the anchor along the
# surface, never pulling the ship, and it's free again once clear of every solid.
func drag_along_solid(delta: float) -> void:
	canopy_velocity = Vector2.ZERO
	var anchor := lander.anchor_point()
	if canopy.distance_to(anchor) < LINE_LENGTH:
		return
	var along := (canopy - anchor).normalized()
	var to := anchor + along * LINE_LENGTH
	canopy_velocity = (to - canopy) / delta
	canopy = to
	turn_lean(along, delta)
	if not push_out_of_solids():
		state = State.OPEN
		against_solid = false


# A new hit on the hull or a solid: torn above TEAR_SPEED, draped below it. Returns whether it hit.
func hit() -> bool:
	var centre := lander.to_global(lander.centre_of_mass)
	var outline := lander.global_transform * lander.hull.polygon
	var on_hull := not Geometry2D.intersect_polygons(dome(), outline).is_empty()
	var was_against_hull := against_hull
	against_hull = on_hull
	var closing := (canopy_velocity - lander.point_velocity(centre, canopy)).dot((centre - canopy).normalized())
	# A new hit, or the hull pushing into it (as when it opens on a climbing ship).
	var pushed := closing > 0.0 and Geometry2D.is_point_in_polygon(canopy, outline)
	if on_hull and (not was_against_hull or pushed):
		if closing > TEAR_SPEED:
			release(Remnant.SHREDS)
		else:
			state = State.DRAPED_ON_HULL
			draped_on_hull = true
			taut = false
			ride_on_hull()
		return true
	var normal := solid_normal()
	var was_against_solid := against_solid
	against_solid = normal != Vector2.ZERO
	if against_solid and not was_against_solid:
		if -canopy_velocity.dot(normal) > TEAR_SPEED:
			release(Remnant.SHREDS)
		else:
			state = State.DRAPED_ON_SOLID
			draped_on_hull = false
			taut = false
			canopy_velocity = Vector2.ZERO
			push_out_of_solids()
		return true
	return false


# The canopy's dome in world coordinates: a half-ellipse on its skirt, bulging along `lean`.
func dome(at := canopy, up := lean, size := Vector2.ONE) -> PackedVector2Array:
	var across := Vector2(-up.y, up.x)
	var points := PackedVector2Array()
	for i in CANOPY_SEGMENTS + 1:
		var angle := PI * i / CANOPY_SEGMENTS
		points.append(at - across * cos(angle) * CANOPY_RADIUS.x * size.x + up * sin(angle) * CANOPY_RADIUS.y * size.y)
	return points


# The dome's shape query against the solids the hull can hit (never decor).
func solid_query() -> PhysicsShapeQueryParameters2D:
	var local := PackedVector2Array()
	for point in dome():
		local.append(point - canopy)
	dome_shape.points = local
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = dome_shape
	query.transform = Transform2D(0.0, canopy)
	query.collision_mask = lander.collision_mask
	query.exclude = [lander.get_rid()]
	return query


# The surface normal of a solid the dome touches, or zero.
func solid_normal() -> Vector2:
	var info := lander.get_world_2d().direct_space_state.get_rest_info(solid_query())
	if info.is_empty():
		return Vector2.ZERO
	var normal: Vector2 = info.get("normal", Vector2.UP)
	return normal if normal != Vector2.ZERO else Vector2.UP


# Moves the canopy back out of any solid along its surface's normal, dropping its motion into it.
# Returns whether it was touching one.
func push_out_of_solids() -> bool:
	var normal := solid_normal()
	if normal == Vector2.ZERO:
		return false
	canopy_velocity -= normal * minf(canopy_velocity.dot(normal), 0.0)
	for i in PUSH_STEPS:
		var next := solid_normal()
		if next == Vector2.ZERO:
			break
		canopy += next * PUSH_STEP
	return true


# Up along the line, from the anchor to the canopy.
func line_direction() -> Vector2:
	var offset := canopy - lander.anchor_point()
	return offset.normalized() if offset.length() > 0.0 else lean


# Turns the lean smoothly toward a direction (left as it is for a near-zero one).
func turn_lean(toward: Vector2, delta: float) -> void:
	if toward.length() < LEAN_MIN_SPEED and not taut:
		return
	lean = lean.slerp(toward.normalized(), 1.0 - exp(-LEAN_SMOOTHING * delta)).normalized()


# The line: once the canopy is a line's length from the anchor, it can't move further away. The
# impulse that stops it is shared between the canopy and the ship by their masses (the ship's turn
# about its centre of mass included), so a taut line pulls the ship.
func pull() -> void:
	var anchor := lander.anchor_point()
	var offset := canopy - anchor
	var distance := offset.length()
	taut = distance >= LINE_LENGTH
	if not taut:
		return
	var along := offset / distance
	var centre := lander.to_global(lander.centre_of_mass)
	var arm := anchor - centre
	var ship_mass := lander.total_mass() / Lander.REFERENCE_MASS
	var parting := (canopy_velocity - lander.point_velocity(centre, anchor)).dot(along)
	if parting > 0.0:
		var weight := 1.0 / MASS_SHARE + 1.0 / ship_mass + pow(arm.cross(along), 2.0) / (ship_mass * lander.inertia)
		var impulse := parting / weight
		canopy_velocity -= along * impulse / MASS_SHARE
		lander.apply_impulse_at(along * impulse / ship_mass, arm)
	canopy = anchor + along * LINE_LENGTH


# Remnants fade on their own, Flying or not.
func _process(delta: float) -> void:
	if remnant == Remnant.NONE:
		return
	remnant_left -= delta
	if remnant_left <= 0.0:
		remnant = Remnant.NONE
	match remnant:
		Remnant.FLOATING:
			remnant_velocity = remnant_velocity.move_toward(Vector2(0.0, -FLOAT_RISE), FLOAT_EASE * delta)
		Remnant.SAGGING:
			remnant_velocity = Vector2(0.0, SAG_FALL if remnant_at.y < sag_floor else 0.0)
		Remnant.SHREDS:
			remnant_velocity.y += Lander.GRAVITY * delta
	remnant_at += remnant_velocity * delta
	queue_redraw()


func start_remnant(how: Remnant, at: Vector2) -> void:
	remnant = how
	remnant_left = REMNANT_TIME
	remnant_at = at
	remnant_lean = lean
	remnant_velocity = canopy_velocity if is_out() else lander.velocity
	if how == Remnant.SAGGING:
		remnant_velocity = Vector2.ZERO
		var ray := PhysicsRayQueryParameters2D.create(at, at + Vector2(0.0, SAG_REACH), lander.collision_mask, [lander.get_rid()])
		var below := lander.get_world_2d().direct_space_state.intersect_ray(ray)
		sag_floor = below.position.y if below else at.y + SAG_REACH
	shreds.clear()
	for i in SHRED_COUNT:
		var angle := TAU * i / SHRED_COUNT
		shreds.append(Vector2(cos(angle), sin(angle)) * SHRED_SPREAD * (0.3 + 0.1 * i))
	queue_redraw()


# Drawing, in world coordinates

func _draw() -> void:
	draw_remnant()
	if not is_out():
		return
	var anchor := lander.anchor_point()
	var opened := fill() if state == State.DEPLOYING else 1.0
	var flap := 1.0 + FLAP_SHARE * sin(deploy_time * TAU * FLAP_HZ) * (1.0 - opened)
	var size := Vector2(lerpf(STREAMER_WIDTH, 1.0, opened) * flap, lerpf(STREAMER_LENGTH, 1.0, opened))
	var shape := dome(canopy, lean, size)
	if drape > 0.0:
		var draped := draped_outline() if draped_on_hull else dome(canopy, lean, Vector2(1.0, DRAPED_HEIGHT))
		shape = morph(shape, draped, drape)
	fill_shape(shape, CANOPY_COLOR)
	if state == State.DRAPED_ON_HULL and drape >= 1.0:
		return
	for share in [0.0, 1.0 / 3.0, 2.0 / 3.0, 1.0]:
		draw_line(anchor, shape[roundi(share * (shape.size() - 1))], SHROUD_COLOR, 1.0)


# Each point of `from` moved `weight` of the way to its match in `to` (resampled to as many points).
func morph(from: PackedVector2Array, to: PackedVector2Array, weight: float) -> PackedVector2Array:
	var matched := resample(to, from.size())
	var points := PackedVector2Array()
	for i in from.size():
		points.append(from[i].lerp(matched[i], weight))
	return points


# A polyline as `count` points spread evenly along its length.
static func resample(line: PackedVector2Array, count: int) -> PackedVector2Array:
	if line.size() < 2:
		var single := PackedVector2Array()
		single.resize(count)
		single.fill(line[0] if line.size() == 1 else Vector2.ZERO)
		return single
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var points := PackedVector2Array()
	var segment := 0
	var walked := 0.0
	for i in count:
		var wanted := total * i / (count - 1)
		while segment < line.size() - 2 and walked + line[segment].distance_to(line[segment + 1]) < wanted:
			walked += line[segment].distance_to(line[segment + 1])
			segment += 1
		var length := line[segment].distance_to(line[segment + 1])
		points.append(line[segment].lerp(line[segment + 1], clampf((wanted - walked) / length, 0.0, 1.0) if length > 0.0 else 0.0))
	return points


# Filled if it triangulates, else (too thin or folded) a line along it.
func fill_shape(points: PackedVector2Array, color: Color) -> void:
	if points.size() >= 3 and not Geometry2D.triangulate_polygon(points).is_empty():
		draw_colored_polygon(points, color)
	elif points.size() >= 2:
		draw_polyline(points, color, THIN_WIDTH)


# The hull's outline down to DRAPE_DEPTH below its top, left to right over the top, just outside it,
# as the draped canopy lies over it.
func draped_outline() -> PackedVector2Array:
	var hull := lander.hull.polygon
	var top := lander.anchor.y
	var band := PackedVector2Array([Vector2(-DRAPE_REACH, top - 1.0), Vector2(DRAPE_REACH, top - 1.0),
		Vector2(DRAPE_REACH, top + DRAPE_DEPTH), Vector2(-DRAPE_REACH, top + DRAPE_DEPTH)])
	var centre := lander.centre_of_mass
	var cover: Array[Vector2] = []
	for piece in Geometry2D.intersect_polygons(hull, band):
		for point in piece:
			cover.append(point)
	cover.sort_custom(func(a: Vector2, b: Vector2) -> bool: return (a - centre).angle() < (b - centre).angle())
	var outline := PackedVector2Array()
	for point in cover:
		outline.append(lander.to_global(point + (point - centre).normalized() * DRAPE_GAP))
	return outline


func draw_remnant() -> void:
	if remnant == Remnant.NONE:
		return
	var alpha := clampf(remnant_left / REMNANT_TIME, 0.0, 1.0)
	match remnant:
		Remnant.FLOATING:
			fill_shape(dome(remnant_at, remnant_lean), Color(CANOPY_COLOR, alpha))
		Remnant.SAGGING:
			fill_shape(dome(remnant_at, remnant_lean, Vector2(1.0, alpha * SAG_HEIGHT)), Color(CANOPY_COLOR, alpha))
		Remnant.SHREDS:
			var spread := 1.0 - alpha
			for offset in shreds:
				var at := remnant_at + offset * spread
				fill_shape(PackedVector2Array([at, at + Vector2(SHRED_SIZE, SHRED_SIZE * 0.4),
					at + Vector2(SHRED_SIZE * 0.3, SHRED_SIZE)]), Color(CANOPY_COLOR, alpha))
