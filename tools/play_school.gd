extends SceneTree

## Plays the school mission straight away: chapter 2, Petr's internet quest just taken,
## you at the house door. Give it its own HOME to keep your real save:
##   HOME=/tmp/arbes_play godot --path . --script tools/play_school.gd
## With `-- it` at the end you start inside, outside IT's door.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for i in 3:
		await process_frame
	var inside := "it" in OS.get_cmdline_user_args()
	root.get_node("SaveGame").pending = {
		"chapter": 2, "phase": 16, "label": "4:47", "seed": 4242, "brief": "", "inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [13.585, -1.6, 44.0], "yaw": PI}, "flags": {"side": {"school_open": true}} if inside else {},
		"quests": {"quests": {"internet": {"title": "Petr's internet", "giver": "Petr", "step": "-", "state": "active", "order": 1}}, "marks": [], "order": 1}}
	change_scene_to_file("res://scenes/Main.tscn")
	if not inside:
		return
	for i in 90:
		await process_frame
	var story := get_first_node_in_group("story_director")
	var school := (story._school_doors["next_zone"].get_parent() as Node3D).global_transform
	var door := school * SchoolInside.room_at(SchoolInside.IT) * Vector3(15.0, SchoolInside.it_floor() + 0.05, -22.6)
	story._player.global_position = door
	story._player.look_toward(school * SchoolInside.room_at(SchoolInside.IT) * Vector3(10.0, SchoolInside.it_floor() + 1.5, -22.6), 0.1)
