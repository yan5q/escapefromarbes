extends Node3D
class_name SitSpot

## Interactable sit target (couch). Story listens via story_id.

@export var story_id: String = "office_couch"
@export var prompt: String = "sit down"

var _body: StaticBody3D


func _ready() -> void:
	add_to_group("sit_spots")
	_ensure_collision()


func setup(id: String, size: Vector3 = Vector3(1.6, 0.8, 0.9)) -> void:
	story_id = id
	add_to_group("sit_spots")
	_ensure_collision(size)


func interact_hint() -> String:
	return prompt


func interact(player: Node = null) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "cloth", null, -9.0, 0.85)
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("on_sit"):
		story.on_sit(story_id, self, player)


func _ensure_collision(size: Vector3 = Vector3(1.6, 0.8, 0.9)) -> void:
	if _body != null:
		return
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position.y = size.y * 0.5
	_body.add_child(shape)
	add_child(_body)
