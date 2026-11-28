class_name UpgradesScreen
extends RefCounted
# The Terminal's UPGRADES screen for one owned ship (`HANGAR // SPARROW 1 // UPGRADES`), opened by
# UPGRADES on its Ship page (only in the Office, never in a Workshop).
#
# On the left, the Upgrade offers that fit the ship's type, in `Upgrade.ALL`'s order, under their
# category headings (FLIGHT AIDS, CAPACITY, PAINT) and display-only sub-headings (FUEL SYSTEM),
# each with its price for the ship's type, or `FITTED  X` (dim) once fitted (`FITTED` for a tier below
# the fitted one). On the right, the chosen offer: its name, effect, CONTROL (when it has one), DRY
# MASS change, the CARGO change it causes (`7 200 -> 4 500 KG`, the full-Tank cargo; left out when it
# doesn't change), REPLACES, UNLOCKS (when it has one), PRICE (REFUND, its removal refund, once
# fitted), and why it can't be bought or removed in red.
#
# Up/Down move between offers (headings are skipped); Return asks `BUY STRONGER ENGINE FOR
# €100 000?`, with a red `IT REPLACES … : REFUND €x` line when it would replace a fitted upgrade, then
# the Economy charges it and pays the replaced one's removal refund (a Transaction each) and the
# Hangar fits it, and a notice confirms (`STRONGER ENGINE FITTED TO SPARROW 1`). On a fitted upgrade
# Return asks `REMOVE STRONGER ENGINE FOR €75 000?` (a red `SELLS 3 000 L FUEL` when the tank holds
# more than the fuel cap without it), then the Economy pays the refund and that fuel, the Hangar pumps
# the fuel out and removes the upgrade, and a notice confirms (`… REMOVED FROM SPARROW 1`). An offer is
# blocked (dimmed, its reason in red; Return only shows the reason) for a tier below the fitted one,
# for a Wreck, for the ship in service with Contracts, before the tier below it in its line, and, for
# buying only, when the balance would drop below €0 (its price red).
# Escape goes back to the Ship page. The Office creates it and calls it while the screen shows.

const BUY_QUESTION := "BUY %s FOR %s?"
const REPLACES_WARNING := "IT REPLACES %s: REFUND %s"
const FITTED_NOTICE := "%s FITTED TO %s"
const REMOVE_QUESTION := "REMOVE %s FOR %s?"
const SELLS_FUEL_WARNING := "SELLS %s FUEL"
const REMOVED_NOTICE := "%s REMOVED FROM %s"
const FITTED_TEXT := "FITTED"
const REMOVABLE_TEXT := "FITTED  X"
const REMOVE_TIER_FIRST := "REMOVE %s FIRST"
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
		if ship.has_fitted(selected()):
			remove()
		else:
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
	var replaced := ship.replaced_by(upgrade)
	var refund := ship.replaced_refund(upgrade)
	var names := PackedStringArray(replaced.map(func(fitted: Upgrade) -> String: return fitted.name))
	office.ask(BUY_QUESTION % [upgrade.name, "%s"], Economy.eur(upgrade.price(owned.ship_type)), func() -> void:
		economy.pay_for_upgrade(owned, upgrade)
		for fitted in replaced:
			economy.get_refund_for_replaced(owned, fitted)
		hangar.fit(owned, upgrade)
		office.show_notice(FITTED_NOTICE % [upgrade.name, owned.name]),
		REPLACES_WARNING % [", ".join(names), Economy.eur(refund)] if not replaced.is_empty() else "")


# Removing the chosen fitted upgrade: its removal refund, and any fuel above the new fuel cap sold
# back at the station's price and pumped out, each its own Transaction.
func remove() -> void:
	var upgrade := selected()
	var reason := reason_for(upgrade)
	if reason != "":
		office.show_notice(reason, true)
		return
	var owned := ship
	var excess := hangar.fuel_above_cap_without(owned, upgrade)
	office.ask(REMOVE_QUESTION % [upgrade.name, "%s"], Economy.eur(owned.removal_refund(upgrade)), func() -> void:
		economy.get_refund_for_upgrade(owned, upgrade)
		if excess > 0.0:
			economy.pay_for_fuel(owned, -excess)
			hangar.refuel(owned, -excess)
		hangar.remove(owned, upgrade)
		office.show_notice(REMOVED_NOTICE % [upgrade.name, owned.name]),
		SELLS_FUEL_WARNING % Office.litres(excess) if excess > 0.0 else "")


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


# The price, FITTED  X for a removable fitted upgrade (the top tier of its line), FITTED for a tier below it.
func price_text(upgrade: Upgrade) -> String:
	if ship.is_removable(upgrade):
		return REMOVABLE_TEXT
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
	if ship.is_removable(upgrade):
		pairs.append(["REFUND", Economy.eur(ship.removal_refund(upgrade))])
	else:
		pairs.append(["PRICE", Economy.eur(upgrade.price(ship.ship_type))])
	return pairs


# Why the chosen offer can't be bought (or, fitted, removed), or "".
func reason() -> String:
	return reason_for(selected())


# Removal is never blocked by money; a tier below the fitted one waits for that to be removed first.
func reason_for(upgrade: Upgrade) -> String:
	if ship.has_fitted(upgrade) and not ship.is_removable(upgrade):
		return REMOVE_TIER_FIRST % ship.fitted_tier_of(upgrade).name
	if ship.is_wreck():
		return HangarScreen.WRECK_REASON
	if ship == hangar.in_service and not economy.contracts.is_empty():
		return HangarScreen.CONTRACTS_LOCK
	if ship.has_fitted(upgrade):
		return ""
	var below := upgrade.previous_tier()
	if below and not ship.has_fitted(below):
		return NEEDS_TIER % below.name
	var short := economy.shortfall(upgrade.price(ship.ship_type))
	if short > 0:
		return NOT_ENOUGH_MONEY % Economy.eur(short)
	return ""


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
			if not heading in Upgrade.CATEGORY_NAMES.values():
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
		office.draw_text(price_text(upgrade), baseline, Office.TEXT_SIZE, width, HORIZONTAL_ALIGNMENT_RIGHT,
			Office.BLACK if selected_row else price_color(upgrade, fitted, blocked))
		y += ROW_HEIGHT
		at += 1


# An unselected row's price: dim once fitted, red when the balance can't pay it, dimmed when blocked.
func price_color(upgrade: Upgrade, fitted: bool, blocked: bool) -> Color:
	var palette := office.palette
	if fitted:
		return palette.dim_ink
	if economy.shortfall(upgrade.price(ship.ship_type)) > 0:
		return palette.dim_error if blocked else palette.error
	return palette.dim_value if blocked else palette.value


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
