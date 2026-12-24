extends StaticBody3D
class_name LightSwitch

## Wall switch next to a room door — toggles that room's ceiling lights.

@export var click_message_on: String = ""
@export var click_message_off: String = ""

var _lights: Array = []
var _glow_meshes: Array = []
var _shell_meshes: Array = []
var _lever: Node3D
var _on: bool = false
var _base_energies: Dictionary = {}

func setup(lights: Array, glow_meshes: Array, lever: Node3D, start_on: bool = false,
		shell_meshes: Array = []) -> void:
	_lights = lights
	_glow_meshes = glow_meshes
	_shell_meshes = shell_meshes
	_lever = lever
	# Toggled at runtime: keep them out of StaticBatcher.
	for m in glow_meshes + shell_meshes:
		if m is Node:
			(m as Node).set_meta("no_batch", true)
	collision_layer = 1
	collision_mask = 0
	for light in _lights:
		if light is Light3D:
			var L := light as Light3D
			var on_e: float = L.light_energy
			if L.has_meta("on_energy"):
				on_e = float(L.get_meta("on_energy"))
			_base_energies[L.get_instance_id()] = on_e
	_set_powered(start_on, false)

func interact(_player: Node = null) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and self is Node3D:
		ga.call("play", "switch", (self as Node3D).global_position, -6.0, 1.15)
	_set_powered(not _on, true)

func _set_powered(powered: bool, animate: bool) -> void:
	_on = powered
	for light in _lights:
		if light == null or not (light is Light3D):
			continue
		var L := light as Light3D
		var base: float = float(_base_energies.get(L.get_instance_id(), L.light_energy))
		# Hidden when off: a zero-energy light still renders its shadow maps.
		L.visible = _on
		L.light_energy = base if _on else 0.0
	for mesh in _glow_meshes:
		if mesh is GeometryInstance3D:
			(mesh as GeometryInstance3D).visible = _on
	for mesh in _shell_meshes:
		if mesh is GeometryInstance3D:
			var gi := mesh as GeometryInstance3D
			var mat := gi.material_override as StandardMaterial3D
			if mat != null:
				if _on:
					mat.albedo_color = Color(1.0, 0.9, 0.65, 0.55)
					mat.emission_enabled = true
					mat.emission = Color(1.0, 0.78, 0.42)
					mat.emission_energy_multiplier = 4.0
				else:
					mat.albedo_color = Color(0.42, 0.36, 0.28, 0.92)
					mat.emission_enabled = false
					mat.emission_energy_multiplier = 0.0
	if _lever != null:
		var target := -0.35 if _on else 0.35
		if animate:
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_BACK)
			tw.set_ease(Tween.EASE_OUT)
			tw.tween_property(_lever, "rotation:x", target, 0.12)
		else:
			_lever.rotation.x = target
