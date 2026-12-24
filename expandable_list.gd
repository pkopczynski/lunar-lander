class_name ExpandableList
extends RefCounted
# A Terminal list whose rows open to show details, several at once, and one cursor that
# walks a flat list: each row, followed by its button when the row is open and has one.
# Open rows and the cursor are kept by item, not index, so they stay with their item as
# rows above come and go; items that leave the list drop out. The caller gives the current
# items, whether an open item's button can be selected, and each item's heights.
# It also keeps what the list's drawing shares: details grow open and shrink closed over OPEN_TIME, the
# list scrolls to keep the cursor in view, drawn ▲/▼ markers and chevrons (Silkscreen has no arrow
# glyphs) show when content lies above or below and whether a row is open.
#
# A Terminal list whose rows open to show details, several at once: the set of open items and one
# cursor walking each row and, under an open row, its button when it can be selected, all kept by
# item as rows come and go; plus what drawing such a list shares: the details' opening animation,
# scrolling to keep the cursor in view, the ▲/▼ markers, the chevron before each row's name (right
# while closed, down while open), the open details' box (indented under the name, short of the row's
# right edge) and clipping helpers (Godot's drawing has no clip). The caller gives it the items,
# whether an open item's button can be selected, and their heights, starts each drawing with
# begin_draw() and draws each row's chevron and details through it; tests read it directly, what was
# last drawn included (`drawn_chevron()`, `drawn_name_x()`, `drawn_details()`, `drawn_row()`). The
# Transport offers list, the Bank account's transactions and the Market's Commodity rows use it.

# Opening and closing animation: seconds the details take to grow open or shrink closed, and
# its ease (below 1 eases out).
const OPEN_TIME := 0.15
const OPEN_EASE := 0.5
# ▲/▼ markers: triangle size, and their gap from the list's right edge.
const MARKER_SIZE := Vector2(10, 7)
const MARKER_GAP := 8.0
# The chevron beside each row's name (right while closed, down while open), drawn as a stroke since
# Silkscreen has no arrow glyphs: its box's side, the gap before the name, and its stroke's width.
const CHEVRON_SIZE := 10.0
const CHEVRON_GAP := 8.0
const CHEVRON_WIDTH := 2.0
# Silkscreen's capitals' height, as a share of the font size: the chevron centres on them.
const CAP_SHARE := 0.6
# An open row's details start where the row's name starts, past the chevron, and keep this far from
# the row's right edge, so they read as belonging to their row.
const DETAILS_MARGIN := 16.0

# Which way a row's chevron points, as last drawn: NONE when the row wasn't drawn.
enum Chevron { NONE, CLOSED, OPEN }

# Pixels the list is scrolled down, as of the last follow().
var scroll := 0.0
# Whether follow() keeps an open item's whole row and details in view while the cursor is on it, as
# far as the view's height allows (the Market's rows), rather than only the stop under the cursor.
var keep_open_items_whole := false
# items() gives the current items; has_button(item) whether an open item's button can be
# selected; measure(item) gives Vector2(row height, details height when fully open); an open
# item's button takes the bottom button_height of its details.
var _items: Callable
var _has_button: Callable
var _measure: Callable
var _button_height: float
var _expanded: Array[Object] = []
# The cursor's item and row, and whether it's on that row's button instead. The row is kept
# so that when the item leaves, the cursor stays at its place.
var _item: Object
var _row := 0
var _on_button := false
# The content and view heights and the cursor's span (top, bottom) in content pixels, as of
# the last follow().
var _content_height := 0.0
var _view_height := 0.0
var _cursor := Vector2.ZERO
# How far each item's details are open, in seconds of OPEN_TIME: rising while open, falling
# after it closes until it's gone.
var _opened: Dictionary[Object, float] = {}
# What the last drawing showed, per item: its row's box, where its name starts, its chevron and
# (while open) its details' box, for tests to read; begin_draw() clears them.
var _drawn_rows: Dictionary[Object, Rect2] = {}
var _drawn_names: Dictionary[Object, float] = {}
var _drawn_chevrons: Dictionary[Object, Chevron] = {}
var _drawn_details: Dictionary[Object, Rect2] = {}


func _init(items: Callable, has_button: Callable, measure: Callable, button_height: float) -> void:
	_items = items
	_has_button = has_button
	_measure = measure
	_button_height = button_height


# Follows the cursor's item and drops open items that left; moving, opening and following
# call it themselves.
func sync() -> void:
	var items: Array = _items.call()
	_expanded.assign(_expanded.filter(func(item: Object) -> bool: return item in items))
	for item: Object in _opened.keys():
		if not item in items:
			_opened.erase(item)
	_item = selected()
	_row = selected_index()
	_on_button = on_button()


func selected() -> Object:
	var items: Array = _items.call()
	var row := selected_index()
	return items[row] if row >= 0 and row < items.size() else null


func selected_index() -> int:
	var items: Array = _items.call()
	var row := items.find(_item) if _item != null else -1
	return row if row != -1 else clampi(_row, 0, items.size() - 1)


func on_button() -> bool:
	return _on_button and _has_open_button(selected())


# The open rows, top to bottom.
func expanded_rows() -> Array[int]:
	var open: Array[int] = []
	var items: Array = _items.call()
	for i in items.size():
		if items[i] in _expanded:
			open.append(i)
	return open


func move(step: int) -> void:
	sync()
	var items: Array = _items.call()
	var stops: Array[Array] = []
	for item: Object in items:
		stops.append([item, false])
		if _has_open_button(item):
			stops.append([item, true])
	if stops.is_empty():
		return
	var at := clampi(stops.find([_item, _on_button]) + step, 0, stops.size() - 1)
	_item = stops[at][0]
	_on_button = stops[at][1]
	_row = items.find(_item)


# Return on a row opens or closes it; the cursor stays on the row.
func toggle() -> void:
	sync()
	if _item == null:
		return
	if _item in _expanded:
		_expanded.erase(_item)
	else:
		_expanded.append(_item)
		_opened[_item] = _opened.get(_item, 0.0)
	_on_button = false


# Escape on an open row or its button closes it and puts the cursor on the row. Returns
# whether anything closed.
func close_selected() -> bool:
	sync()
	if not _item in _expanded:
		return false
	_expanded.erase(_item)
	_on_button = false
	return true


func tick(delta: float) -> void:
	for item: Object in _opened.keys():
		if item in _expanded:
			_opened[item] = minf(_opened[item] + delta, OPEN_TIME)
		elif _opened[item] > delta:
			_opened[item] -= delta
		else:
			_opened.erase(item)


# How far the item's details are drawn open: 0 closed, 1 fully open. A closed item's details
# shrink back the way they grew.
func open_share(item: Object) -> float:
	return ease(clampf(_opened.get(item, 0.0) / OPEN_TIME, 0.0, 1.0), OPEN_EASE)


# Scrolls just enough to keep the cursor in a view_height tall view. On an open item with no
# button to stop on (or with keep_open_items_whole), the details are kept in view with the row, as
# far as the view's height allows, the stop under the cursor first.
func follow(view_height: float) -> void:
	sync()
	var top := 0.0
	_cursor = Vector2.ZERO
	var kept := Vector2.ZERO
	for item: Object in _items.call():
		var heights: Vector2 = _measure.call(item)
		var bottom := top + heights.x + heights.y * open_share(item)
		if item == _item:
			_cursor = Vector2(bottom - _button_height, bottom) if _on_button else Vector2(top, top + heights.x)
			kept = _cursor
			if item in _expanded and (keep_open_items_whole or not _has_button.call(item)):
				var start := maxf(top, _cursor.y - view_height)
				kept = Vector2(start, minf(bottom, start + view_height))
		top = bottom
	_content_height = top
	_view_height = view_height
	scroll = clampf(scroll, kept.y - view_height, kept.x)
	scroll = clampf(scroll, 0.0, maxf(_content_height - view_height, 0.0))


func more_above() -> bool:
	return scroll > 0.0


func more_below() -> bool:
	return scroll + _view_height < _content_height


# Whether the row or button under the cursor lies wholly in the view.
func cursor_in_view() -> bool:
	return _cursor.x >= scroll and _cursor.y <= scroll + _view_height


# Starts drawing the list in a view_height tall view: follows the cursor and forgets what the last
# drawing showed.
func begin_draw(view_height: float) -> void:
	follow(view_height)
	_drawn_rows.clear()
	_drawn_names.clear()
	_drawn_chevrons.clear()
	_drawn_details.clear()


# Draws the item's chevron at the left of its row's text, on the capitals of a line of text_size
# text at `at` (x, baseline): a stroke pointing right while closed and down while open, unless it lies
# outside clip. Returns the x where the row's name starts, past the chevron.
func draw_chevron(canvas: CanvasItem, item: Object, row: Rect2, at: Vector2, text_size: int, clip: Rect2,
		color: Color) -> float:
	var name_x := at.x + CHEVRON_SIZE + CHEVRON_GAP
	var center := Vector2(at.x + CHEVRON_SIZE / 2.0, at.y - text_size * CAP_SHARE / 2.0)
	var half := CHEVRON_SIZE / 2.0
	var open := item in _expanded
	var points := PackedVector2Array([center + Vector2(-half, -half / 2.0), center + Vector2(0.0, half / 2.0),
		center + Vector2(half, -half / 2.0)]) if open else PackedVector2Array([center + Vector2(-half / 2.0, -half),
		center + Vector2(half / 2.0, 0.0), center + Vector2(-half / 2.0, half)])
	if clip.encloses(Rect2(center - Vector2(half, half), Vector2(CHEVRON_SIZE, CHEVRON_SIZE))):
		canvas.draw_polyline(points, color, CHEVRON_WIDTH)
		_drawn_rows[item] = row
		_drawn_names[item] = name_x
		_drawn_chevrons[item] = Chevron.OPEN if open else Chevron.CLOSED
	return name_x


# An open item's details box under its row: from where its name starts (name_x, past the chevron) to
# DETAILS_MARGIN short of the row box's right edge, at top, height tall.
func details_box(item: Object, row: Rect2, name_x: float, top: float, height: float) -> Rect2:
	var box := Rect2(name_x, top, row.end.x - DETAILS_MARGIN - name_x, height)
	_drawn_details[item] = box
	return box


func drawn_row(row: int) -> Rect2:
	return _drawn_rows.get(_item_at(row), Rect2())


func drawn_name_x(row: int) -> float:
	return _drawn_names.get(_item_at(row), 0.0)


func drawn_chevron(row: int) -> Chevron:
	return _drawn_chevrons.get(_item_at(row), Chevron.NONE)


func drawn_details(row: int) -> Rect2:
	return _drawn_details.get(_item_at(row), Rect2())


# ▲ at the top and ▼ at the bottom, just right of the list's area, where content lies beyond.
func draw_markers(canvas: CanvasItem, area: Rect2, color: Color) -> void:
	var x := area.end.x + MARKER_GAP
	var half := MARKER_SIZE.x / 2.0
	if more_above():
		var top := area.position.y
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x + half, top), Vector2(x + MARKER_SIZE.x, top + MARKER_SIZE.y),
			Vector2(x, top + MARKER_SIZE.y)]), color)
	if more_below():
		var bottom := area.end.y
		canvas.draw_colored_polygon(PackedVector2Array([Vector2(x, bottom - MARKER_SIZE.y),
			Vector2(x + MARKER_SIZE.x, bottom - MARKER_SIZE.y), Vector2(x + half, bottom)]), color)


# Draws a filled rect cut to the clip area; drawing has no clipping of its own.
static func draw_clipped_rect(canvas: CanvasItem, rect: Rect2, clip: Rect2, color: Color) -> void:
	var visible := rect.intersection(clip)
	if visible.has_area():
		canvas.draw_rect(visible, color)


# Whether a line of text at this baseline lies wholly in the clip area; lines that don't are skipped.
static func line_fits(baseline_y: float, font_size: int, clip: Rect2) -> bool:
	return baseline_y - font_size >= clip.position.y and baseline_y <= clip.end.y


func _item_at(row: int) -> Object:
	var items: Array = _items.call()
	return items[row] if row >= 0 and row < items.size() else null


func _has_open_button(item: Object) -> bool:
	return item != null and item in _expanded and _has_button.call(item)
