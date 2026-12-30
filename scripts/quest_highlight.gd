class_name QuestHighlight
extends Node3D

## "This is the thing": glowing edges on an item's meshes, a small glint above it
## that shows across a dark room (walls still hide it) and a little warm light.
## The StoryDirector turns it on only for the current step (_sync_guidance).

const NAME := "QuestHighlight"

var _glint: MeshInstance3D
var _light: OmniLight3D
var _t := 0.0


static func apply(node: Node3D, on: bool, lift := 0.18) -> void:
	if node == null or not is_instance_valid(node):
		return
	var now := node.get_node_or_null(NAME) as QuestHighlight
	if on == (now != null):
		return
	if now:
		node.remove_child(now)
		now.queue_free()
	for g in node.find_children("*", "GeometryInstance3D", true, false):
		if not g is Label3D:
			(g as GeometryInstance3D).material_overlay = _overlay() if on else null
	if on:
		var h := QuestHighlight.new()
		h.name = NAME
		h.position.y = lift
		node.add_child(h)


static var _shared: ShaderMaterial

static func _overlay() -> ShaderMaterial:
	if _shared == null:
		_shared = ShaderMaterial.new()
		_shared.shader = preload("res://shaders/quest_highlight.gdshader")
	return _shared


func _ready() -> void:
	_glint = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	_glint.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = preload("res://assets/textures/fx/dot.png")
	m.albedo_color = Color(1.0, 0.72, 0.36)
	m.disable_fog = true
	_glint.material_override = m
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glint)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.68, 0.34)
	_light.omni_range = 1.4
	_light.light_volumetric_fog_energy = 0.0
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 10.0
	add_child(_light)


func _process(delta: float) -> void:
	_t += delta
	var breath := 0.6 + 0.4 * sin(_t * 2.6)
	_light.light_energy = 0.45 * breath
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Up close the item speaks for itself; from afar the glint keeps its size on screen.
	var d := cam.global_position.distance_to(global_position)
	_glint.scale = Vector3.ONE * clampf(d / 4.0, 0.4, 2.5) * (0.75 + 0.35 * breath)
	(_glint.material_override as StandardMaterial3D).albedo_color.a = smoothstep(0.9, 2.2, d)
