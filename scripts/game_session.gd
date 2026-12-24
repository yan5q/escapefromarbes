extends Node

## Lightweight session flags shared between the main menu and Main scene.

var free_roam: bool = false


func start_story() -> void:
	free_roam = false
	_load_main()


func start_free_roam() -> void:
	free_roam = true
	_load_main()


func _load_main() -> void:
	var loading := get_node_or_null("/root/Loading")
	if loading:
		loading.call("go", "res://scenes/Main.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/Main.tscn")
