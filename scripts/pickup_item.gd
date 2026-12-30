extends Node3D
class_name PickupItem

## World pickup that feeds the inventory hotbar.

@export var item_id: String = ""
@export var pickup_message: String = ""
@export var glow: bool = false
## Set = it stays put for now, and E says this instead.
var not_yet := ""
## Something to do before it is yours (a HandGame); returns whether you did it.
var first: Callable

var _body: StaticBody3D
var _taken: bool = false
var _base_y: float = 0.0
var _inspecting: bool = false


func _ready() -> void:
	add_to_group("pickups")
	_ensure_collision()


func setup(id: String, message: String = "", do_glow: bool = false) -> void:
	item_id = id
	pickup_message = message
	glow = do_glow
	_ensure_model()
	QuestHighlight.apply(self, glow)


func play_drop_bounce() -> void:
	_base_y = position.y
	var start := position.y + 0.55
	position.y = start
	var tw := create_tween()
	tw.tween_property(self, "position:y", _base_y - 0.04, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", _base_y + 0.08, 0.12)
	tw.tween_property(self, "position:y", _base_y, 0.14)


func pulse_objective() -> void:
	scale = Vector3.ONE * 1.15
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.45)


func interact(_player: Node = null) -> void:
	if _taken or item_id == "" or _inspecting:
		return
	if not_yet != "":
		_toast(not_yet)
		return
	var inv := get_tree().get_first_node_in_group("inventory")
	if inv == null or not inv.has_method("give_item"):
		return
	_inspecting = true
	if first.is_valid():
		if not await first.call():
			_inspecting = false
			return
		first = Callable()
	if inv.has_method("play_inspect"):
		inv.call("play_inspect", item_id)
	# Brief inspect beat before grant.
	await get_tree().create_timer(0.32).timeout
	if not is_instance_valid(self) or _taken:
		return
	if not inv.call("give_item", item_id, true):
		_inspecting = false
		return
	_taken = true
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "pickup", null, -6.0)
	var msg := pickup_message
	if msg == "":
		msg = "picked up %s" % item_id
	_toast(msg)
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("on_item_picked"):
		story.on_item_picked(item_id)
	visible = false
	if _body:
		_body.collision_layer = 0
	queue_free()


func _ensure_collision() -> void:
	if _body != null:
		return
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 0.25, 0.45)
	shape.shape = box
	shape.position.y = 0.12
	_body.add_child(shape)
	add_child(_body)


## The item itself, lying down, unless whoever spawned it brought a model.
func _ensure_model() -> void:
	if item_id == "" or not find_children("*", "MeshInstance3D", true, false).is_empty():
		return
	var model := ItemModels.build(item_id, "world", false)
	match item_id:
		"keys":
			model.rotation.x = -PI * 0.5
			model.scale = Vector3.ONE * 1.5
		"vacuum":   # same model as the hotbar icon, at real size (~0.5 m canister)
			model.scale = Vector3.ONE * 3.0
			model.position.y = 0.22
		_:
			model.scale = Vector3.ONE * 1.4
	model.position.y += 0.015
	add_child(model)


## "E  take the keys", next to the crosshair.
func interact_hint() -> String:
	return "" if _taken or not_yet != "" else "take the " + str({"energy": "can"}.get(item_id, item_id))


func _toast(text: String) -> void:
	var toast := get_tree().get_first_node_in_group("message_toast")
	if toast != null and toast.has_method("show_message"):
		toast.show_message(text)
