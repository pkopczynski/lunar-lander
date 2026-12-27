class_name TitleScreen
extends CanvasLayer
# The Title screen every start opens on, and the Office's house icon leads back to: ONE SMALL
# DELIVERY over the paused flight scenery of the Career's Location at its local time (its own camera,
# `TitleCamera`, looks at the Location's pad; the HUD hides), CONTINUE and NEW CAREER, the dim notice
# under them (`notice()`: `SAVED_IN_BROWSER`, or why a save couldn't be continued) and the version
# dimly bottom right.
#
# With no save CONTINUE is dimmed and skipped, and NEW CAREER is selected (so too with a corrupt save,
# set aside, or a newer version's, which NEW CAREER never replaces: that Career isn't saved); with one, CONTINUE is
# selected and opens the Office main screen with the Career the CareerSave restored. NEW CAREER with a
# save asks "ARE YOU SURE?" with `REPLACES_CAREER` (No selected); Yes deletes the save and loads a
# fresh main scene (`start_over()`), which skips the Title screen (`starts_new_career`) and opens its
# Office at once, as NEW CAREER on a fresh start without a save does here: the Career is saved at once.
# After Bankruptcy (the BANKRUPT end screen's TITLE SCREEN) the save is gone: CONTINUE is dimmed and
# NEW CAREER starts a fresh main scene at once, without asking.
# Up/Down move, Return selects, Escape does nothing (No in the popup).
#
# While it shows the tree is paused and the Economy, the Hangar and the Tester are disabled too (they
# run while paused), so no time passes; it takes every key first (`_input`), so nothing behind it
# reacts. Attached to `TitleScreen`, layer 15, process mode Always; must stay below `CareerSave` in
# `main.tscn` (it reads whether a save exists once the Career is restored).

enum Option { CONTINUE, NEW_CAREER }

const TITLE := "ONE SMALL DELIVERY"
const BUTTON_LABELS: Array[String] = ["CONTINUE", "NEW CAREER"]
const SAVED_IN_BROWSER := "PROGRESS IS SAVED IN THIS BROWSER"
const SAVE_UNREADABLE := "SAVE COULD NOT BE READ — NEW CAREER STARTED"
const SAVED_BY_NEWER := "SAVED BY A NEWER VERSION — RELOAD THE PAGE"
const REPLACES_CAREER := "THIS REPLACES YOUR CAREER"

const TITLE_SIZE := 56
const BUTTON_SIZE := Vector2(320, 52)
const BUTTON_GAP := 18.0
# The title's baseline and the buttons' top, as shares of the view's height.
const TITLE_SHARE := 0.3
const BUTTONS_SHARE := 0.45
# Darkens the scenery behind the text.
const SHADE := Color(0.0, 0.0, 0.0, 0.45)
# How far above the pad's top the camera looks, in px, so the ground sits low in the view.
const CAMERA_LIFT := 140.0

var showing := false
var selected := Option.NEW_CAREER
var popup := false
var popup_choice := Office.Choice.NO
# Set on a fresh scene before it's ready: a New career starts at once, without the Title screen.
var starts_new_career := false
# No Career has started in this scene yet, so NEW CAREER can start one here without a reload.
var fresh := true
# The process modes of the nodes it stops while showing.
var stopped: Dictionary[Node, Node.ProcessMode] = {}

@onready var screen: Control = $Screen
@onready var office: Office = $"../Office"
@onready var career_save: CareerSave = $"../CareerSave"
@onready var economy: Economy = $"../Economy"
@onready var hangar: Hangar = $"../Hangar"
@onready var tester: Tester = $"../Tester"
@onready var lander: Lander = $"../Lander"
@onready var ui: CanvasLayer = $"../UI"
@onready var camera: Camera2D = $"../TitleCamera"
@onready var clock: PlanetClock = $"../PlanetClock"


func _ready() -> void:
	screen.draw.connect(draw_screen)
	visible = false
	if starts_new_career:
		start_new_career()
	else:
		open()


func open() -> void:
	showing = true
	visible = true
	popup = false
	selected = Option.CONTINUE if available(Option.CONTINUE) else Option.NEW_CAREER
	get_tree().paused = true
	for node: Node in [economy, hangar, tester]:
		stopped[node] = node.process_mode
		node.process_mode = Node.PROCESS_MODE_DISABLED
	ui.visible = false
	var pad := clock.location.pad_top()
	camera.position = Vector2(pad.x, pad.y - CAMERA_LIFT)
	camera.zoom = Vector2.ONE * FollowCamera.SURFACE_ZOOM
	camera.make_current()
	screen.queue_redraw()


# Leaves the tree paused: the Office opens next and keeps it so.
func close() -> void:
	showing = false
	visible = false
	popup = false
	for node: Node in stopped:
		node.process_mode = stopped[node]
	stopped.clear()
	ui.visible = true
	lander.camera.make_current()
	fresh = false


func _input(event: InputEvent) -> void:
	if not showing:
		return
	get_viewport().set_input_as_handled()
	if popup:
		handle_popup_input(event)
	elif event.is_action_pressed("ui_up") and available(Option.CONTINUE):
		selected = Option.CONTINUE
	elif event.is_action_pressed("ui_down"):
		selected = Option.NEW_CAREER
	elif event.is_action_pressed("ui_accept"):
		choose(selected)
	screen.queue_redraw()


func handle_popup_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		popup_choice = Office.Choice.YES
	elif event.is_action_pressed("ui_right"):
		popup_choice = Office.Choice.NO
	elif event.is_action_pressed("ui_cancel"):
		popup = false
	elif event.is_action_pressed("ui_accept"):
		popup = false
		if popup_choice == Office.Choice.YES:
			start_over()


func choose(button: Option) -> void:
	if button == Option.CONTINUE:
		close()
		office.open()
	elif career_save.has_save():
		popup = true
		popup_choice = Office.Choice.NO
	elif fresh:
		start_new_career()
	else:
		start_over()


# A New career in this scene, which holds a fresh start's Career: saved at once, and the Office opens.
func start_new_career() -> void:
	if showing:
		close()
	fresh = false
	career_save.save_now()
	office.open()


# A New career over a Career that has started: the save is deleted and a fresh main scene, saving to
# the same folder, starts it.
func start_over() -> void:
	career_save.delete()
	var scene: Node = (load(get_tree().current_scene.scene_file_path) as PackedScene).instantiate()
	(scene.get_node("CareerSave") as CareerSave).folder = career_save.folder
	(scene.get_node("TitleScreen") as TitleScreen).starts_new_career = true
	get_tree().change_scene_to_node(scene)


# Observable state

func available(button: Option) -> bool:
	return button != Option.CONTINUE or career_save.has_save()


func title_text() -> String:
	return TITLE


func buttons() -> PackedStringArray:
	return PackedStringArray(BUTTON_LABELS)


# SAVED_BY_NEWER while a newer version's save is kept, SAVE_UNREADABLE once a corrupt save was set
# aside until a New career is saved, SAVED_IN_BROWSER otherwise.
func notice() -> String:
	if career_save.newer:
		return SAVED_BY_NEWER
	if career_save.corrupt and not career_save.has_save():
		return SAVE_UNREADABLE
	return SAVED_IN_BROWSER


func version_text() -> String:
	return Office.VERSION_PREFIX + GameVersion.VERSION


func popup_text() -> String:
	return Office.ARE_YOU_SURE_TEXT if popup else ""


func popup_warning() -> String:
	return REPLACES_CAREER if popup else ""


# Drawing, in the Office's green

func draw_screen() -> void:
	var view := Rect2(Vector2.ZERO, screen.size)
	screen.draw_rect(view, SHADE)
	draw_text(TITLE, Vector2(0.0, view.size.y * TITLE_SHARE), TITLE_SIZE, view.size.x, Office.GREEN)
	var top := view.size.y * BUTTONS_SHARE
	for button: Option in [Option.CONTINUE, Option.NEW_CAREER]:
		var box := Rect2(Vector2(view.get_center().x - BUTTON_SIZE.x / 2.0, top), BUTTON_SIZE)
		var lit := Office.GREEN if available(button) else Office.DIM_GREEN
		var chosen := button == selected
		if chosen:
			screen.draw_rect(box, lit)
		else:
			screen.draw_rect(box, lit, false, Office.LINE_WIDTH)
		draw_text(BUTTON_LABELS[button], Vector2(box.position.x, box.get_center().y + Office.STAT_SIZE / 2.0),
			Office.STAT_SIZE, box.size.x, Office.BLACK if chosen else lit)
		top += BUTTON_SIZE.y + BUTTON_GAP
	draw_text(notice(), Vector2(0.0, top + Office.LINE_GAP + Office.TEXT_SIZE), Office.TEXT_SIZE, view.size.x, Office.DIM_GREEN)
	var inner := view.grow(-Office.MARGIN - Office.PADDING)
	screen.draw_string(Office.FONT, Vector2(inner.position.x, inner.end.y), version_text(), HORIZONTAL_ALIGNMENT_RIGHT,
		inner.size.x, Office.HINT_SIZE, Office.DIM_GREEN)
	if popup:
		draw_popup(view)


func draw_popup(view: Rect2) -> void:
	var box := Rect2(view.get_center() - Office.POPUP_SIZE / 2.0, Office.POPUP_SIZE)
	screen.draw_rect(box, Office.BLACK)
	screen.draw_rect(box, Office.GREEN, false, Office.BORDER_WIDTH)
	draw_text(popup_text(), Vector2(box.position.x, box.position.y + Office.PADDING + Office.STAT_SIZE), Office.STAT_SIZE,
		box.size.x, Office.GREEN)
	draw_text(popup_warning(), Vector2(box.position.x, box.position.y + Office.PADDING + Office.STAT_SIZE
		+ Office.LINE_GAP + Office.TEXT_SIZE), Office.TEXT_SIZE, box.size.x, Office.RED)
	var x := box.get_center().x - Office.POPUP_BUTTON_SIZE.x - Office.POPUP_BUTTON_GAP / 2.0
	var y := box.end.y - Office.PADDING - Office.POPUP_BUTTON_SIZE.y
	for choice: Office.Choice in [Office.Choice.YES, Office.Choice.NO]:
		var button := Rect2(Vector2(x, y), Office.POPUP_BUTTON_SIZE)
		var chosen := choice == popup_choice
		if chosen:
			screen.draw_rect(button, Office.GREEN)
		else:
			screen.draw_rect(button, Office.GREEN, false, Office.LINE_WIDTH)
		draw_text("YES" if choice == Office.Choice.YES else "NO", Vector2(x, button.get_center().y + Office.TEXT_SIZE / 2.0),
			Office.TEXT_SIZE, button.size.x, Office.BLACK if chosen else Office.GREEN)
		x += Office.POPUP_BUTTON_SIZE.x + Office.POPUP_BUTTON_GAP


func draw_text(text: String, baseline: Vector2, font_size: int, width: float, color: Color) -> void:
	screen.draw_string(Office.FONT, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)
