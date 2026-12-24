extends SceneTree

## Dev tool: boots Main.tscn, gives every inventory item and screenshots the
## HUD + first-person viewmodel for each one.
##   godot --path . --script tools/hud_preview.gd -- <out_dir> [view] [flash]

const VIEWS := {
	"petr": [Vector3(21.6, 9.6, 46.2), Vector3(24.5, 10.3, 39.0)],
	"corridor": [Vector3(1.2, 9.6, 34.8), Vector3(26.0, 10.6, 34.8)],
	"courtyard": [Vector3(7.5, 0.3, 20.5), Vector3(20.0, 2.0, 20.0)],
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var view: String = args[1] if args.size() > 1 else "petr"
	var flash: bool = args.size() > 2 and args[2] == "flash"
	var gs := Node.new()
	gs.set_script(load("res://scripts/graphics_settings.gd"))
	gs.name = "GraphicsSettings"
	root.add_child(gs)
	change_scene_to_file("res://scenes/Main.tscn")
	for i in 120:
		await process_frame
	var main := current_scene
	# Keep the HUD, drop dialogue / banners that would cover it.
	for n in main.get_children():
		if n is CanvasLayer and (n.name.contains("Dialogue") or n.name.contains("Banner") or n.name.contains("Ending")):
			(n as CanvasLayer).visible = false
	for sw in main.find_children("*", "LightSwitch", true, false):
		if sw.has_method("set_on"):
			sw.call("set_on", true)
	var player := main.get_node("SubViewportContainer/GameViewport/World/Player") as Node3D
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	var head := player.get_node("Head") as Node3D
	(player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = flash
	var v: Array = VIEWS[view]
	player.global_position = v[0]
	var eye: Vector3 = v[0] + Vector3(0, 1.56, 0)
	var to: Vector3 = v[1] - eye
	player.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	var inv := root.get_tree().get_first_node_in_group("inventory")
	inv.call("set_bar_visible", true)
	inv.call("set_health", 4, 5)
	inv.call("set_health_visible", true)
	for id in ["cutter", "keys", "cigarettes", "screwdriver"]:
		inv.call("give_item", id, false)
	var mt := root.get_tree().get_first_node_in_group("message_toast")
	if mt:
		mt.call("set_brief", "go to your office — 3rd floor, christmas lights")
	for i in 4:
		inv.call("select_slot", i)
		for k in 90:
			await process_frame
		root.get_texture().get_image().save_png(out_dir.path_join("hud_%d.png" % i))
		print("saved hud_%d" % i)
	if mt:
		mt.call("show_message", "picked up: keys")
	inv.call("set_cig_ember", true)
	inv.call("select_slot", 2)
	for k in 70:
		await process_frame
	root.get_texture().get_image().save_png(out_dir.path_join("hud_smoke.png"))
	quit()
