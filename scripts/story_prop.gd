extends Node3D
class_name StoryProp

## Something in the world you can press E on; the StoryDirector decides what
## it means (`on_prop_interact(prop_id, prop)`). Collision is a box child.

var prop_id := ""
## Optional text next to the crosshair ("pull him up").
var hint := ""


func interact_hint() -> String:
	return hint


func setup(id: String, box_size: Vector3, box_center: Vector3) -> void:
	prop_id = id
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	cs.shape = bs
	cs.position = box_center
	body.add_child(cs)
	add_child(body)


func interact(_player: Node = null) -> void:
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("on_prop_interact"):
		story.on_prop_interact(prop_id, self)
