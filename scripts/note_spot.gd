extends StaticBody3D
class_name NoteSpot

## Something to press E on that only answers with a line (a locked door, a sign).

var message := ""


static func make(parent: Node3D, at: Transform3D, size: Vector3, text: String) -> NoteSpot:
	var spot := NoteSpot.new()
	spot.message = text
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	spot.add_child(cs)
	parent.add_child(spot)
	spot.transform = at
	return spot


func interact(_player: Node) -> void:
	for node in get_tree().get_nodes_in_group("message_toast"):
		if node.has_method("show_message"):
			node.show_message(message)
			return
