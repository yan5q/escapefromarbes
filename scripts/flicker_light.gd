extends Light3D
class_name FlickerLight

## Subtle intensity jitter; optional occasional full blackouts (christmas strings).

@export var base_energy: float = 0.35
@export var amplitude: float = 0.08
@export var speed: float = 1.2
@export var blackout_chance: float = 0.0  # per-second chance while not blacked out
@export var blackout_min: float = 0.2
@export var blackout_max: float = 0.55

var _time: float = 0.0
var _phase: float = 0.0
var _rng := RandomNumberGenerator.new()
var _blackout_left: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_phase = _rng.randf() * TAU
	light_energy = base_energy


func _process(delta: float) -> void:
	if _blackout_left > 0.0:
		_blackout_left -= delta
		light_energy = 0.0
		return
	if blackout_chance > 0.0 and _rng.randf() < blackout_chance * delta:
		_blackout_left = _rng.randf_range(blackout_min, blackout_max)
		light_energy = 0.0
		return
	_time += delta * speed
	var wobble := sin(_time * 1.7 + _phase) * 0.6 + sin(_time * 3.9 + _phase * 0.5) * 0.4
	light_energy = maxf(0.0, base_energy * (1.0 + wobble * amplitude))
