extends Node

## Swaps a head material's face texture for a closed-eyes version now and then.

var material: ShaderMaterial
var open_tex: Texture2D
var closed_tex: Texture2D
var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _closed_left := 0.0


func _ready() -> void:
	_rng.randomize()
	_wait = _rng.randf_range(1.0, 4.0)


func _process(delta: float) -> void:
	if material == null or closed_tex == null:
		return
	if _closed_left > 0.0:
		_closed_left -= delta
		if _closed_left <= 0.0:
			material.set_shader_parameter("albedo_texture", open_tex)
			_wait = _rng.randf_range(2.0, 6.0)
			# Occasional double blink.
			if _rng.randf() < 0.15:
				_wait = 0.18
		return
	_wait -= delta
	if _wait <= 0.0:
		material.set_shader_parameter("albedo_texture", closed_tex)
		_closed_left = 0.11
