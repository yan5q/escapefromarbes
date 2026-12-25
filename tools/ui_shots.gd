extends SceneTree

## UI screenshots: main menu, loading screen stages, in-game HUD.
## godot --path . --script tools/ui_shots.gd -- <out_dir>

var out := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else "user://"
	_run.call_deferred()


func _snap(name: String) -> void:
	RenderingServer.force_draw()
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out + "/" + name + ".png")
	print("saved ", name)


func _run() -> void:
	await process_frame
	change_scene_to_file("res://scenes/MainMenu.tscn")
	for i in 240:
		await process_frame
	await _snap("menu")
	var menu := current_scene
	menu.call("_set_focus", 2)
	for i in 10:
		await process_frame
	await _snap("menu_focus")
	menu.call("_open_options")
	for i in 30:
		await process_frame
	await _snap("options")
	for c in menu.get_children():
		if c is SettingsMenu:
			c.call("_show_tab", "RENDERING")
	for i in 10:
		await process_frame
	await _snap("options_render")
	for c in menu.get_children():
		if c is SettingsMenu:
			c.queue_free()
	menu.set("_in_options", false)
	menu.get("_board").visible = true
	menu.get("_logo").visible = true
	var loading := root.get_node("Loading")
	loading.call("go", "res://scenes/Main.tscn")
	var fr := 0
	while loading.call("is_busy") and fr < 3000:
		await process_frame
		fr += 1
		if fr in [40, 200, 380, 600]:
			await _snap("loading_%d" % fr)
	for i in 30:
		await process_frame
	var hb := current_scene.find_child("InventoryHotbar", true, false)
	if hb == null:
		for n in current_scene.get_children():
			if n is InventoryHotbar:
				hb = n
	if hb:
		for id in ["keys", "cigarettes", "cutter"]:
			hb.call("give_item", id, false)
		hb.call("select_slot", 1)
	var toast := get_first_node_in_group("message_toast")
	if toast:
		toast.call("set_brief", "go to your office — 3rd floor, christmas lights")
		toast.call("show_message", "Picked up: keys")
	for i in 60:
		await process_frame
	await _snap("hud")
	quit()
