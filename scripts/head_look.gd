class_name HeadLook
extends SkeletonModifier3D
## Turns an NPC's neck + head towards the player's camera when they're close,
## on top of whatever animation is playing (runs after the AnimationPlayer).
## Smoothed, clamped, and it lets go when the player walks behind them.

@export var max_yaw_deg := 65.0
@export var max_pitch_deg := 25.0
@export var range_m := 6.0
@export var speed := 4.0
var facing_node: Node3D  ## whose +Z is "forward" (the NPC)

var looking := true
var _yaw := 0.0
var _pitch := 0.0
var _neck := -1
var _head := -1
var _nod_t := 9.0


## A quick "yeah" nod on top of the look (talking / acknowledging).
func nod() -> void:
	_nod_t = 0.0


func _ready() -> void:
	var sk := get_skeleton()
	if sk:
		_neck = sk.find_bone("Neck")
		_head = sk.find_bone("Head")


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _head < 0:
		return
	var dt := get_process_delta_time()
	var want_yaw := 0.0
	var want_pitch := 0.0
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	# Facing = the NPC node's +Z (model roots face +Z), in world space.
	var facing := facing_node.global_basis.z if facing_node else sk.global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	if looking and cam and facing.length() > 0.5:
		var head_g := sk.global_transform * sk.get_bone_global_pose(_head)
		var to := cam.global_position - head_g.origin
		var flat := Vector3(to.x, 0.0, to.z)
		if to.length() < range_m and flat.length() > 0.2:
			var yaw := facing.signed_angle_to(flat.normalized(), Vector3.UP)
			if absf(yaw) < deg_to_rad(110.0):
				want_yaw = clampf(yaw, -deg_to_rad(max_yaw_deg), deg_to_rad(max_yaw_deg))
				want_pitch = clampf(atan2(to.y, flat.length()), -deg_to_rad(max_pitch_deg),
					deg_to_rad(max_pitch_deg))
	var k := 1.0 - exp(-speed * dt)
	_yaw = lerpf(_yaw, want_yaw, k)
	_pitch = lerpf(_pitch, want_pitch, k)
	var pitch := _pitch
	if _nod_t < 0.9:
		_nod_t += dt
		pitch -= sin(_nod_t * TAU * 1.6) * 0.22 * (1.0 - _nod_t / 0.9)
	if absf(_yaw) < 0.001 and absf(pitch) < 0.001:
		return
	# World-space turn -> skeleton space.
	var right := facing.cross(Vector3.UP).normalized()
	var bsk := sk.global_basis.orthonormalized()
	var inv := bsk.inverse()
	if _neck >= 0:
		_turn(sk, _neck, inv * (Basis(Vector3.UP, _yaw * 0.4) * Basis(right, pitch * 0.35)) * bsk)
	_turn(sk, _head, inv * (Basis(Vector3.UP, _yaw * 0.6) * Basis(right, pitch * 0.65)) * bsk)


func _turn(sk: Skeleton3D, bone: int, rot: Basis) -> void:
	var g := sk.get_bone_global_pose(bone)
	g.basis = rot * g.basis
	sk.set_bone_global_pose(bone, g)
