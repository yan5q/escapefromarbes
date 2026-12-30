extends RefCounted
class_name ControlsCopy

## Shared keybind copy for the notebook and the pause menu.


static func lines(include_inventory: bool) -> String:
	var parts: PackedStringArray = PackedStringArray([
		"WASD  move",
		"SHIFT  sprint    CTRL  crouch",
		"SPACE  jump",
		"E  interact",
		"T  flashlight",
		"MOUSE or WASD  hands, up close    Q  let go",
	])
	# The journal only exists in the story (free roam has no quests).
	parts.append("M  map    J  notebook    P  phone" if include_inventory else "M  map")
	if include_inventory:
		parts.append("1-4 / scroll  inventory")
	parts.append("ESC  pause")
	parts.append("MOUSE  look")
	return "\n".join(parts)


static func include_inventory() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return true
	var session := tree.root.get_node_or_null("GameSession")
	if session == null:
		return true
	return not bool(session.free_roam)
