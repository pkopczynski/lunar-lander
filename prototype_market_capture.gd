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


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	DisplayServer.window_set_size(Vector2i(1152, 648))
	change_scene_to_file("res://prototype_market_screens.tscn")
	await process_frame
	await process_frame
	p = current_scene
	p.fire_news()
	await shot("00_station_main_news_marker")
	p.open_market(p.Screen.TRADE)
	for v in 3:
		p.variant = v
		p.row = 0
		p.amount = 0
		p.b_open = false
		p.b_button = -1
		await shot("%d%s_station_market" % [v + 1, p.VARIANTS[v]])
		# Move to ORE (A, B) or the second row (C) and choose 5 Crates.
		if v == 1:
			p.row = 2
			key("ui_accept")
			key("ui_right")
			for i in 5:
				key("ui_right")
		else:
			p.row = 1
			for i in 5:
				key("ui_right")
		await shot("%d%s_station_deal" % [v + 1, p.VARIANTS[v]])
	p.variant = 0
	p.row = 4
	p.amount = 0
	for i in 4:
		key("ui_left")
	await shot("1A_sell_damaged_electronics")
	p.row = 3
	p.amount = 0
	for i in 12:
		key("ui_right")
	key("ui_accept")
	await shot("1A_confirm_fuel_warning")
	key("ui_accept")
	await shot("1A_handling")
	p.screen = p.Screen.MAIN
	p.tile = 3
	key("ui_accept")
	await shot("05_bank_after_deal")
	p.screen = p.Screen.MAIN
	p.tab = 1
	p.open_market(p.Screen.TRADE)
	p.tab = 1
	p.on_tabs = true
	await shot("06_station_offers_tab")
	p.move_place()
	p.move_place()
	p.fire_news()
	await shot("07_mine_workshop_page_news")
	p.open_market(p.Screen.MARKET)
	p.hard_landing()
	p.notice_left = 0.0
	for v in 3:
		p.variant = v
		p.row = 4 if v == 1 else 0
		p.amount = 0
		p.b_open = v == 1
		p.b_button = -1
		p.c_target = 3
		await shot("%d%s_mine_workshop_market" % [v + 1, p.VARIANTS[v]])
	print("saved to ", out)
	quit()
