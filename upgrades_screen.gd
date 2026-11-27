class_name UpgradesScreen
extends RefCounted
# The Terminal's UPGRADES screen for one owned ship (`HANGAR // SPARROW 1 // UPGRADES`), opened by
# UPGRADES on its Ship page (only in the Office, never in a Workshop).
#
# On the left, the Upgrade offers that fit the ship's type, in `Upgrade.ALL`'s order, under their
# category headings (FLIGHT AIDS, CAPACITY, PAINT) and display-only sub-headings (FUEL SYSTEM),
# each with its price for the ship's type, or FITTED (dim) once fitted. On the right, the chosen
# offer: its name, effect, CONTROL (when it has one), DRY MASS change, the CARGO change it causes
# (`7 200 -> 4 500 KG`, the full-Tank cargo; left out when it doesn't change), REPLACES, UNLOCKS
# (when it has one), PRICE, and why it can't be bought in red.
#
# Up/Down move between offers (headings are skipped); Return asks `BUY STRONGER ENGINE FOR
# €100 000?`, with a red `IT REPLACES …` line when it would remove a fitted upgrade, then the
# Economy charges it (one Transaction) and the Hangar fits it, and a notice confirms
# (`STRONGER ENGINE FITTED TO SPARROW 1`). An offer is blocked (dimmed, its reason in red; Return
# only shows the reason) when already fitted, for a Wreck, for the ship in service with Contracts,
# before the tier below it in its line, and when the balance would drop below €0 (its price red).
# Escape goes back to the Ship page. The Office creates it and calls it while the screen shows.

const BUY_QUESTION := "BUY %s FOR %s?"
const REPLACES_WARNING := "IT REPLACES %s"
const FITTED_NOTICE := "%s FITTED TO %s"
const FITTED_TEXT := "FITTED"
const ALREADY_FITTED := "ALREADY FITTED"
const NEEDS_TIER := "NEEDS %s FIRST"
const NOT_ENOUGH_MONEY := ShipyardScreen.NOT_ENOUGH_MONEY

const ROW_HEIGHT := 26.0
const HEADING_HEIGHT := 30.0
const SUB_HEADING_INSET := 12.0
const LIST_GAP := 40.0
const STATUS_LABEL_WIDTH := HangarScreen.STATUS_LABEL_WIDTH

var office: Office
var hangar: Hangar
var economy: Economy
var ship: OwnedShip
# The offer under the cursor, an index into offers().
var index := 0


func _init(owner: Office, owner_hangar: Hangar, owner_economy: Economy) -> void:
	office = owner
	hangar = owner_hangar
	economy = owner_economy


func open(owned: OwnedShip) -> void:
	ship = owned
	index = 0


# Returns whether it used the event.
func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_up"):
		index = maxi(index - 1, 0)
	elif event.is_action_pressed("ui_down"):
		index = mini(index + 1, offers().size() - 1)
	elif event.is_action_pressed("ui_accept"):
		buy()
	elif event.is_action_pressed("ui_cancel"):
		office.open_ship_page(ship, HangarScreen.Action.UPGRADES)
	else:
		return false
	return true


func buy() -> void:
	var upgrade := selected()
	var reason := reason_for(upgrade)
	if reason != "":
		office.show_notice(reason, true)
		return
	var owned := ship
	var replaced := replaced_names(upgrade)
	office.ask(BUY_QUESTION % [upgrade.name, "%s"], Economy.eur(upgrade.price(owned.ship_type)), func() -> void:
		economy.pay_for_upgrade(owned, upgrade)
		hangar.fit(owned, upgrade)
		office.show_notice(FITTED_NOTICE % [upgrade.name, owned.name]),
		REPLACES_WARNING % ", ".join(replaced) if not replaced.is_empty() else "")


# Observable state

# The offers that fit the ship's type, top to bottom.
func offers() -> Array[Upgrade]:
	return Upgrade.ALL.filter(func(upgrade: Upgrade) -> bool: return upgrade.fits_type(ship.ship_type))


func selected() -> Upgrade:
	return offers()[index]


# The list, top to bottom: category headings and sub-headings on their own, then each offer with
# its price or FITTED, split by two spaces: CAPACITY, LARGER TANK  €50 000, FUEL SYSTEM, …
func rows() -> PackedStringArray:
	var texts := PackedStringArray()
	for entry: Variant in entries():
		if entry is Upgrade:
			texts.append("%s  %s" % [entry.name, price_text(entry)])
		else:
			texts.append(entry)
	return texts


# The headings (Strings) and offers (Upgrades) in list order.
func entries() -> Array:
	var list := []
	var category := ""
	var sub_heading := ""
	for upgrade in offers():
		if upgrade.category_name() != category:
			category = upgrade.category_name()
			sub_heading = ""
			list.append(category)
		if upgrade.sub_heading != sub_heading:
			sub_heading = upgrade.sub_heading
			if sub_heading != "":
				list.append(sub_heading)
		list.append(upgrade)
	return list


func price_text(upgrade: Upgrade) -> String:
	return FITTED_TEXT if ship.has_fitted(upgrade) else Economy.eur(upgrade.price(ship.ship_type))


# The chosen offer, as label and value lines: STRONGER ENGINE, THRUST ×1.25   BURN ×1.25,
# DRY MASS +400 KG, CARGO 7 200 -> 6 800 KG, PRICE €100 000, then its red reason if it's blocked.
func detail_lines() -> PackedStringArray:
	var upgrade := selected()
	var texts := PackedStringArray([upgrade.name, upgrade.effect])
	for pair: Array in detail_pairs(upgrade):
		texts.append("%s %s" % pair)
	if reason() != "":
		texts.append(reason())
	return texts


func detail_pairs(upgrade: Upgrade) -> Array[Array]:
	var pairs: Array[Array] = []
	if upgrade.control != "":
		pairs.append(["CONTROL", upgrade.control])
	var change := upgrade.dry_mass_change(ship.ship_type)
	pairs.append(["DRY MASS", ("+" if change >= 0.0 else "-") + Office.kg(absf(change))])
	var after := ship.with_upgrade(upgrade)
	if not ship.has_fitted(upgrade) and roundf(after.full_tank_cargo()) != roundf(ship.full_tank_cargo()):
		pairs.append(["CARGO", "%s -> %s" % [Office.kg(ship.full_tank_cargo()).trim_suffix(" KG"),
			Office.kg(after.full_tank_cargo())]])
	if not upgrade.replaces.is_empty():
		pairs.append(["REPLACES", ", ".join(upgrade.replaces)])
	if upgrade.unlocks != "":
		pairs.append(["UNLOCKS", upgrade.unlocks])
	pairs.append(["PRICE", Economy.eur(upgrade.price(ship.ship_type))])
	return pairs


# Why the chosen offer can't be bought, or "".
func reason() -> String:
	return reason_for(selected())


func reason_for(upgrade: Upgrade) -> String:
	if ship.has_fitted(upgrade):
		return ALREADY_FITTED
	if ship.is_wreck():
		return HangarScreen.WRECK_REASON
	if ship == hangar.in_service and not economy.contracts.is_empty():
		return HangarScreen.CONTRACTS_LOCK
	var below := upgrade.previous_tier()
	if below and not ship.has_fitted(below):
		return NEEDS_TIER % below.name
	var short := economy.shortfall(upgrade.price(ship.ship_type))
	if short > 0:
		return NOT_ENOUGH_MONEY % Economy.eur(short)
	return ""


# The fitted upgrades buying this one would remove: what it replaces, not the tier below it.
func replaced_names(upgrade: Upgrade) -> PackedStringArray:
	var names := PackedStringArray()
	for fitted in ship.upgrades:
		if fitted.name in upgrade.replaces:
			names.append(fitted.name)
	return names


# Drawing

# The list on the left, the chosen offer on the right.
func draw(area: Rect2) -> void:
	var half := area.size.x / 2.0
	draw_list(Rect2(area.position, Vector2(half - LIST_GAP / 2.0, area.size.y)))
	draw_detail(Rect2(area.position + Vector2(half + LIST_GAP / 2.0, 0.0), Vector2(half - LIST_GAP / 2.0, area.size.y)))


func draw_list(area: Rect2) -> void:
	var palette := office.palette
	var y := area.position.y
	var at := 0
	for entry: Variant in entries():
		if not entry is Upgrade:
			var heading: String = entry
			var sub := offers().any(func(upgrade: Upgrade) -> bool: return upgrade.sub_heading == heading)
			if sub:
				office.draw_text(heading, Vector2(area.position.x + SUB_HEADING_INSET, y + ROW_HEIGHT - 8.0),
					Office.TEXT_SIZE, -1.0, HORIZONTAL_ALIGNMENT_LEFT, palette.dim_ink)
				y += ROW_HEIGHT
			else:
				office.draw_text(heading, Vector2(area.position.x, y + HEADING_HEIGHT - 10.0), Office.TEXT_SIZE, -1.0,
					HORIZONTAL_ALIGNMENT_LEFT, palette.value)
				office.terminal.draw_line(Vector2(area.position.x, y + HEADING_HEIGHT - 4.0),
					Vector2(area.end.x, y + HEADING_HEIGHT - 4.0), palette.dim_ink, 1.0)
				y += HEADING_HEIGHT
			continue
		var upgrade: Upgrade = entry
		var rect := Rect2(area.position.x, y, area.size.x, ROW_HEIGHT - 2.0)
		var selected_row := at == index and office.popup == Office.PopupKind.NONE
		var fitted := ship.has_fitted(upgrade)
		var blocked := reason_for(upgrade) != ""
		var lit := palette.dim_ink if blocked else palette.ink
		if selected_row:
			office.terminal.draw_rect(rect, lit)
		var baseline := Vector2(rect.position.x + HangarScreen.ROW_PADDING, rect.get_center().y + Office.TEXT_SIZE / 2.0)
		var width := rect.size.x - 2.0 * HangarScreen.ROW_PADDING
		office.draw_text(upgrade.name, baseline, Office.TEXT_SIZE, width, HORIZONTAL_ALIGNMENT_LEFT,
			Office.BLACK if selected_row else lit)
		var short := not fitted and economy.shortfall(upgrade.price(ship.ship_type)) > 0
		var price_color := Office.BLACK if selected_row else palette.dim_ink if fitted \
			else (palette.dim_error if blocked else palette.error) if short else palette.dim_value if blocked else palette.value
		office.draw_text(price_text(upgrade), baseline, Office.TEXT_SIZE, width, HORIZONTAL_ALIGNMENT_RIGHT, price_color)
		y += ROW_HEIGHT
		at += 1


func draw_detail(area: Rect2) -> void:
	var palette := office.palette
	var upgrade := selected()
	var y := area.position.y + Office.STAT_SIZE
	office.draw_text(upgrade.name, Vector2(area.position.x, y), Office.STAT_SIZE, area.size.x)
	y += Office.LINE_GAP + Office.TEXT_SIZE
	office.draw_text(upgrade.effect, Vector2(area.position.x, y), Office.TEXT_SIZE, area.size.x,
		HORIZONTAL_ALIGNMENT_LEFT, palette.value)
	y += Office.LINE_GAP
	for pair: Array in detail_pairs(upgrade):
		y += Office.TEXT_SIZE + Office.LINE_GAP
		office.draw_text(pair[0], Vector2(area.position.x, y), Office.TEXT_SIZE, STATUS_LABEL_WIDTH)
		office.draw_text(pair[1], Vector2(area.position.x + STATUS_LABEL_WIDTH, y), Office.TEXT_SIZE,
			area.size.x - STATUS_LABEL_WIDTH, HORIZONTAL_ALIGNMENT_LEFT, palette.value)
	var why := reason()
	if why != "":
		y += 2.0 * (Office.TEXT_SIZE + Office.LINE_GAP)
		office.draw_text(why, Vector2(area.position.x, y), Office.TEXT_SIZE, area.size.x, HORIZONTAL_ALIGNMENT_LEFT,
			palette.error)
