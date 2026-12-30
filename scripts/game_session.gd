extends Node

## Lightweight session flags shared between the main menu and Main scene.

const MENU_SCENE := "res://scenes/MainMenu.tscn"

var free_roam: bool = false


func start_story() -> void:
	free_roam = false
	_set_pending({})
	_load_main(true)   # a new night opens with the full tram cinematic


## Story from the save slot: StoryDirector picks the data up on boot.
func continue_story() -> void:
	var sg := get_node_or_null("/root/SaveGame")
	var data: Dictionary = sg.call("read") if sg else {}
	if data.is_empty():
		start_story()
		return
	free_roam = false
	_set_pending(data)
	_load_main()


func start_free_roam() -> void:
	free_roam = true
	_set_pending({})
	_load_main()


func back_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _set_pending(data: Dictionary) -> void:
	var sg := get_node_or_null("/root/SaveGame")
	if sg:
		sg.set("pending", data)


func _load_main(cinematic: bool = false) -> void:
	var loading := get_node_or_null("/root/Loading")
	if loading:
		loading.call("go", "res://scenes/Main.tscn", cinematic)
	else:
		get_tree().change_scene_to_file("res://scenes/Main.tscn")
