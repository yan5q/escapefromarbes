extends Node3D
class_name PickupItem

## World pickup that feeds the inventory hotbar.

@export var item_id: String = ""
@export var pickup_message: String = ""
@export var glow: bool = false

var _body: StaticBody3D
var _glow_mesh: MeshInstance3D
var _taken: bool = false
var _base_y: float = 0.0
var _t: float = 0.0
var _glow_boost: float = 1.0
var _inspecting: bool = false
var _base_set: bool = false


func _ready() -> void:
	add_to_group("pickups")
	_ensure_collision()
	if glow:
		_ensure_glow()
	set_process(true)


func setup(id: String, message: String = "", do_glow: bool = false) -> void:
	item_id = id
	pickup_message = message
	glow = do_glow
	if glow:
		_ensure_glow()
	set_process(true)


func play_drop_bounce() -> void:
	_base_y = position.y
	_base_set = true
	var start := position.y + 0.55
	position.y = start
	var tw := create_tween()
	tw.tween_property(self, "position:y", _base_y - 0.04, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "position:y", _base_y + 0.08, 0.12)
	tw.tween_property(self, "position:y", _base_y, 0.14)
	_glow_boost = 2.2
	tw.tween_property(self, "_glow_boost", 1.0, 0.8)


func pulse_objective() -> void:
	_glow_boost = 2.4
	var tw := create_tween()
	tw.tween_property(self, "_glow_boost", 1.0, 0.9)
	if glow:
		_ensure_glow()
		scale = Vector3.ONE * 1.15
		tw.parallel().tween_property(self, "scale", Vector3.ONE, 0.45)


func _process(delta: float) -> void:
	if _taken:
		return
	_t += delta
	# Rest height is read on the first frame, not in _ready: spawners often
	# add_child() first and set the position afterwards.
	if not _base_set:
		_base_y = position.y
		_base_set = true
	if glow or _glow_boost > 1.05:
		position.y = _base_y + sin(_t * 2.4) * 0.03
		if _glow_mesh:
			var mat := _glow_mesh.material_override as StandardMaterial3D
			if mat:
				mat.emission_energy_multiplier = (1.4 + sin(_t * 3.0) * 0.6) * _glow_boost


func interact(_player: Node = null) -> void:
	if _taken or item_id == "" or _inspecting:
		return
	var inv := get_tree().get_first_node_in_group("inventory")
	if inv == null or not inv.has_method("give_item"):
		return
	_inspecting = true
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


func _ensure_glow() -> void:
	if _glow_mesh != null:
		return
	_glow_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	_glow_mesh.mesh = sphere
	_glow_mesh.position.y = 0.15
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.55, 0.2, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.12)
	mat.emission_energy_multiplier = 1.6
	_glow_mesh.material_override = mat
	add_child(_glow_mesh)


func _toast(text: String) -> void:
	var toast := get_tree().get_first_node_in_group("message_toast")
	if toast != null and toast.has_method("show_message"):
		toast.show_message(text)
