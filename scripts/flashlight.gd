extends SpotLight3D
class_name Flashlight

## Camera-parented flashlight with sway, fear hitch, and subtle flicker.

@export var base_energy: float = 2.3
@export var beam_range: float = 12.0
@export var beam_angle: float = 36.0
@export var angle_attenuation: float = 0.8
@export var flicker_enabled: bool = true
@export var flicker_amplitude: float = 0.06
@export var flicker_speed: float = 1.6

var _time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _hitch_left: float = 0.0
var _fear: float = 0.0
var _base_rot: Vector3 = Vector3.ZERO
var _sway_yaw: float = 0.0
var _sway_pitch: float = 0.0
## Where the beam points, in the world: it follows the camera a beat late.
var _lag := Quaternion.IDENTITY
var _lag_ready := false
const LAG_FOLLOW := 11.0      # how fast it catches up (1/s)
const LAG_MAX := 14.0         # degrees it may trail at most


func _ready() -> void:
	_rng.randomize()
	_base_rot = rotation_degrees
	light_energy = base_energy
	spot_range = beam_range
	spot_angle = beam_angle
	spot_angle_attenuation = angle_attenuation
	shadow_enabled = true
	light_color = Color(0.95, 0.9, 0.78)
	spot_attenuation = 0.9
	light_specular = 0.6
	shadow_opacity = 1.0
	shadow_bias = 0.03
	shadow_normal_bias = 1.0
	light_size = 0.03
	light_volumetric_fog_energy = 2.2
	# Hit every interior visual layer (apartment/corridor/etc.).
	light_cull_mask = 0xFFFFF
	shadow_caster_mask = 0xFFFFF & ~Atmosphere.LAYER_LID


func hitch(duration: float = 0.25) -> void:
	_hitch_left = maxf(_hitch_left, duration)


func set_fear(amount: float) -> void:
	_fear = clampf(amount, 0.0, 1.0)


func set_sway(moving: bool, delta: float, bob_time: float) -> void:
	var target_yaw := 0.0
	var target_pitch := 0.0
	if moving:
		target_yaw = sin(bob_time * 0.85) * 1.8
		target_pitch = cos(bob_time * 1.1) * 1.1
	_sway_yaw = lerpf(_sway_yaw, target_yaw, 1.0 - exp(-8.0 * delta))
	_sway_pitch = lerpf(_sway_pitch, target_pitch, 1.0 - exp(-8.0 * delta))
	rotation_degrees = _base_rot + Vector3(_sway_pitch, _sway_yaw, 0.0)
	var cam := get_parent() as Node3D
	var gs := get_node_or_null("/root/GraphicsSettings")
	if cam == null or (gs != null and int(gs.call("get_value", "torch_lag")) == 0):
		_lag_ready = false
		return
	var now := cam.global_basis.get_rotation_quaternion()
	if not _lag_ready or delta > 0.25:
		_lag = now
		_lag_ready = true
	_lag = _lag.slerp(now, 1.0 - exp(-LAG_FOLLOW * delta)).normalized()
	# The trail, in the camera's own frame, capped so a fast flick can't lose the beam.
	var off := now.inverse() * _lag
	var ang := off.get_angle()
	if ang > deg_to_rad(LAG_MAX):
		off = Quaternion.IDENTITY.slerp(off, deg_to_rad(LAG_MAX) / ang)
		_lag = (now * off).normalized()
	basis = Basis(off) * basis


func _process(delta: float) -> void:
	if not visible:
		light_energy = base_energy
		_lag_ready = false
		return
	_hitch_left = maxf(_hitch_left - delta, 0.0)
	_time += delta * flicker_speed * (1.0 + _fear * 1.8)
	var amp := flicker_amplitude * (1.0 + _fear * 2.2)
	if not flicker_enabled:
		amp = 0.0
	var wobble := sin(_time * 2.3) * 0.5 + sin(_time * 5.1 + 1.7) * 0.5
	var noise := (_rng.randf() - 0.5) * 0.15
	var energy := base_energy * (1.0 + (wobble + noise) * amp)
	if _hitch_left > 0.0:
		energy *= 0.12 + 0.2 * (_hitch_left)
	light_energy = maxf(0.0, energy)
