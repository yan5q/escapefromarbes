extends SkeletonModifier3D
class_name SleepPose

## Out cold on the floor, the way a body lands: one arm thrown up beside the head,
## the other across the belly, a knee fallen out. The breath stops for far too long
## and comes back with a gasp. And while you are not looking, the sleeping face
## turns towards you.

## Bone → [child it points at, direction]. x: his left, y: up, z: to his feet.
const LIMBS := [
	["UpperArm.L", "LowerArm.L", Vector3(0.8, -0.5, -0.45)], ["LowerArm.L", "Wrist.L", Vector3(0.1, -0.06, -1.0)],
	["UpperArm.R", "LowerArm.R", Vector3(-0.62, -0.5, 0.75)], ["LowerArm.R", "Wrist.R", Vector3(0.85, 0.62, 0.3)],
	["UpperLeg.L", "LowerLeg.L", Vector3(0.14, -0.14, 1.0)], ["LowerLeg.L", "Foot.L", Vector3(0.05, -0.08, 1.0)],
	["UpperLeg.R", "LowerLeg.R", Vector3(-0.75, 0.05, 0.75)], ["LowerLeg.R", "Foot.R", Vector3(0.7, -0.3, 0.85)],
]
const TURN := 1.25      # rad the head rolls either way
const WATCH := 6.0      # metres

var body: Node3D        # the NPC: its axes are the ones above
var _roll := 0.75
var _t := 0.0
var _hold := 0.0        # seconds without breath still to go
var _gasp := 0.0
var _breath := 0.0
var _until_stop := 3
var _twitch := 0.0
var _twitch_wait := 6.0


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or body == null:
		return
	var dt := get_process_delta_time()
	_breathe(dt)
	var to_sk := (sk.global_basis.orthonormalized().inverse() * body.global_basis.orthonormalized())
	var chest := sk.find_bone("Chest")
	if chest >= 0:
		_turn(sk, chest, to_sk, Basis(Vector3.RIGHT, -0.05 * _breath - 0.2 * _gasp))
	for l in LIMBS:
		var dir: Vector3 = l[2]
		if str(l[0]) == "LowerArm.R":      # the hand rides on the belly
			dir.y += 0.12 * _breath
		elif str(l[0]).ends_with("Arm.L"):
			dir.x += 0.35 * _twitch
		elif str(l[0]) == "LowerLeg.R":
			dir.x += 0.2 * _gasp
		_aim(sk, l[0], l[1], (to_sk * dir).normalized())
	_follow(dt)
	for part in [["Neck", 0.4], ["Head", 0.6]]:
		var b := sk.find_bone(part[0])
		if b >= 0:
			_turn(sk, b, to_sk, Basis(Vector3.BACK, -_roll * float(part[1])) * Basis(Vector3.RIGHT, -0.16 * _gasp))


## In, out, in, out... and then nothing, for up to seven seconds.
func _breathe(dt: float) -> void:
	_gasp = move_toward(_gasp, 0.0, dt * 1.6)
	_twitch = move_toward(_twitch, 0.0, dt * 5.0)
	_twitch_wait -= dt
	if _twitch_wait <= 0.0:
		_twitch_wait = randf_range(5.0, 14.0)
		_twitch = 1.0
	if _hold > 0.0:
		_hold -= dt
		if _hold <= 0.0:
			_gasp = 1.0
			_t = 0.0
		return
	_t += dt
	_breath = 0.5 - 0.5 * cos(_t * TAU / 4.2)
	if _t >= 4.2:
		_t = 0.0
		_until_stop -= 1
		if _until_stop <= 0:
			_until_stop = randi_range(2, 5)
			_hold = randf_range(3.5, 7.0)


## Only ever while the camera is off him.
func _follow(dt: float) -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return
	var to := body.global_position - body.global_basis.z.normalized() * 1.1 - cam.global_position
	if to.length() > WATCH or (-cam.global_basis.z).dot(to.normalized()) > 0.55:
		return
	var side := body.global_basis.x.normalized().dot(-to)
	_roll = move_toward(_roll, clampf(side * 1.2, -TURN, TURN), dt * 0.9)


func _turn(sk: Skeleton3D, bone: int, to_sk: Basis, rot: Basis) -> void:
	var g := sk.get_bone_global_pose(bone)
	g.basis = to_sk * rot * to_sk.inverse() * g.basis
	sk.set_bone_global_pose(bone, g)


## Point `bone` at `dir`, taking the child along (the feet hang off the root, not the shins).
func _aim(sk: Skeleton3D, bone_name: String, child_name: String, dir: Vector3) -> void:
	var bone := sk.find_bone(bone_name)
	var child := sk.find_bone(child_name)
	if bone < 0 or child < 0:
		return
	var g := sk.get_bone_global_pose(bone)
	var c := sk.get_bone_global_pose(child)
	var arm := c.origin - g.origin
	if child_name.begins_with("Foot"):      # as long as the shin really is, not where the idle stance left it
		arm = arm.normalized() * (sk.get_bone_global_rest(child).origin - sk.get_bone_global_rest(bone).origin).length()
	var turn := Basis(Quaternion(arm.normalized(), dir))
	g.basis = turn * g.basis
	sk.set_bone_global_pose(bone, g)
	if child_name.begins_with("Foot"):
		c.basis = turn * c.basis
		c.origin = g.origin + turn * arm
		sk.set_bone_global_pose(child, c)
