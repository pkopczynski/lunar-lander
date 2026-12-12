extends SceneTree
# PROTOTYPE: throwaway. Saves screenshots of prototype_market_screens.tscn to the given folder:
# Godot --path . -s prototype_market_capture.gd -- <out dir>

var out := ""
var p: Control


func _initialize() -> void:
	run.call_deferred()


func shot(name: String) -> void:
	p.queue_redraw()
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func key(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	p.screen_input(e) if p.popup.is_empty() else p.popup_input(e)


func reset(v: int) -> void:
	p.variant = v
	p.row = 0
	p.amount = 0
	p.opened = {}
	p.amounts = {}
	p.list_scroll = 0.0


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_size(Vector2i(1152, 648))
	change_scene_to_file("res://prototype_market_screens.tscn")
	await process_frame
	await process_frame
	p = current_scene
	p.open_market(p.Screen.TRADE)
	p.hard_landing()
	p.notice_left = 0.0
	for v in 3:
		var name: String = p.VARIANTS[v]
		reset(v)
		# Open ORE and choose a buy of several Crates.
		for i in 2:
			key("ui_down")
		key("ui_accept")
		for i in 7:
			key("ui_right")
		await shot("%s_1_buy_ore" % name)
		# Also open ELECTRONICS (damaged Crates) and sell some.
		for i in 2:
			key("ui_down")
		key("ui_accept")
		for i in 3:
			key("ui_left")
		await shot("%s_2_sell_electronics" % name)
		# Then FOOD at the top, with ORE and ELECTRONICS still open (scrolls back up).
		for i in 4:
			key("ui_up")
		key("ui_accept")
		await shot("%s_3_three_open" % name)
	# B4: the row's name and its control are separate stops.
	reset(3)
	p.on_control = false
	for i in 2:
		key("ui_down")
	key("ui_accept")
	await shot("B4_1_ore_open_name_selected")
	key("ui_down")
	for i in 7:
		key("ui_right")
	await shot("B4_2_ore_control_buy")
	key("ui_down")
	key("ui_down")
	key("ui_accept")
	key("ui_down")
	for i in 3:
		key("ui_left")
	await shot("B4_3_electronics_sell")
	key("ui_up")
	await shot("B4_4_electronics_name_return_closes")
	key("ui_accept")
	await shot("B4_5_electronics_closed")
	# One Workshop view.
	p.move_place()
	p.move_place()
	p.open_market(p.Screen.MARKET)
	reset(3)
	p.on_control = false
	for i in 4:
		key("ui_down")
	key("ui_accept")
	key("ui_down")
	for i in 2:
		key("ui_left")
	await shot("B4_6_mine_workshop")
	print("saved to ", out)
	quit()
