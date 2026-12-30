extends RefCounted
class_name Creature

## The thing that haunts the house until the finale: deer skull, antlers, a pale
## starved body, arms down to the knees. One low-poly mesh, feet at the origin,
## 2.4 m to the skull, facing +Z.

const BONE := Color(0.36, 0.3, 0.23)
const FLESH := Color(0.2, 0.14, 0.11)
const BLOOD := Color(0.2, 0.008, 0.007)
const DARK := Color(0.12, 0.07, 0.05)
const HOLE := Color(0.015, 0.01, 0.01)
const SIDES := 8
## A render layer of its own, so a scare can light it and leave the room dark.
const LAYER := 1 << 10
const GUT := Color(0.62, 0.2, 0.17)
const MEAT := Color(0.5, 0.04, 0.03)
const GORE := "res://assets/textures/creature/gore"      # tools/gen_gore_texture.py

## Bones of the torn one: [parent, joint]. The other one only ever stands.
enum B { HIPS, CHEST, HEAD, JAW, ARM_L, FORE_L, ARM_R, FORE_R, LEG_L, SHIN_L, LEG_R, SHIN_R, GUTS }
const RIG := [
	[-1, Vector3(0, 1.05, 0)], [B.HIPS, Vector3(0, 1.12, 0)], [B.CHEST, Vector3(0, 2.1, 0.05)], [B.HEAD, Vector3(0.03, 2.3, 0.13)],
	[B.CHEST, Vector3(0.24, 1.95, -0.01)], [B.ARM_L, Vector3(0.55, 1.24, 0.06)], [B.CHEST, Vector3(-0.24, 1.95, -0.01)], [B.ARM_R, Vector3(-0.55, 1.24, 0.06)],
	[B.HIPS, Vector3(0.1, 1.06, 0.01)], [B.LEG_L, Vector3(0.16, 0.6, 0.09)], [B.HIPS, Vector3(-0.1, 1.06, 0.01)], [B.LEG_R, Vector3(-0.16, 0.6, 0.09)],
	[B.CHEST, Vector3(0, 1.32, 0.09)],
]

static var _jaw := false       # drawing the jaw: goes with that bone whatever its place
static var _gory := false      # building the torn one: painted flesh instead of flat colours


## `reach`: one hand raised, claws spread against the glass.
## `torn`: the one that chases you: opened from the ribs down, everything hanging out.
static func build(reach: bool, torn := false) -> MeshInstance3D:
	_gory = torn
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	# Torso: pelvis, wasted belly, wide ribcage, neck stretched forward.
	_tube(st, rng, FLESH, 0.05, [[0, 1.02, 0, 0.1, 0.08], [0, 1.14, 0, 0.145, 0.1], [0, 1.3, 0.02, 0.095, 0.07], [0, 1.45, 0.0, 0.11, 0.085],
		[0, 1.6, 0.0, 0.17, 0.13], [0, 1.78, -0.02, 0.21, 0.155], [0, 1.94, -0.03, 0.225, 0.135], [0, 2.05, 0.0, 0.13, 0.1],
		[0, 2.14, 0.07, 0.07, 0.07], [0, 2.27, 0.13, 0.06, 0.06]])
	for s: float in [-1.0, 1.0]:
		for k in 6:       # ribs standing out of the skin
			var y := 1.52 + k * 0.075
			var w := 0.15 + 0.018 * k
			_tube(st, rng, BONE, 0.0, [[0.02 * s, y - 0.05, 0.125 + 0.005 * k, 0.012, 0.012], [w * 0.65 * s, y - 0.01, 0.115 + 0.004 * k, 0.015, 0.015],
				[w * 1.04 * s, y + 0.04, 0.02, 0.013, 0.013], [w * 0.8 * s, y + 0.07, -0.1, 0.008, 0.008]], 4)
		_tube(st, rng, BONE, 0.0, [[0.02 * s, 1.99, 0.1, 0.018, 0.018], [0.2 * s, 2.03, 0.05, 0.02, 0.02]], 4)      # collarbone
		# Legs, bent the wrong way a little.
		_tube(st, rng, FLESH, 0.07, [[0.07 * s, 1.16, 0, 0.08, 0.08], [0.12 * s, 1.0, 0.03, 0.095, 0.095], [0.15 * s, 0.8, 0.07, 0.07, 0.075], [0.16 * s, 0.6, 0.1, 0.048, 0.052],
			[0.16 * s, 0.45, 0.02, 0.055, 0.06], [0.15 * s, 0.25, -0.05, 0.035, 0.04], [0.15 * s, 0.08, -0.05, 0.03, 0.035], [0.16 * s, 0.035, 0.08, 0.045, 0.025], [0.17 * s, 0.02, 0.2, 0.035, 0.012]])
		# Arms and hands.
		var arm: Array
		var wrist: Vector3
		var along: Vector3
		if reach and s > 0.0:
			wrist = Vector3(0.44, 2.02, 0.3)
			along = Vector3(0.05, 1.0, 0.0).normalized()
			arm = [[0.17, 1.97, -0.02, 0.09, 0.09], [0.32, 1.92, 0.0, 0.07, 0.07], [0.46, 1.74, 0.06, 0.05, 0.055], [0.54, 1.58, 0.12, 0.042, 0.045], [0.52, 1.74, 0.21, 0.048, 0.048], [wrist.x, wrist.y, wrist.z, 0.026, 0.028]]
		else:
			wrist = Vector3(0.53 * s, 0.86, 0.2)
			along = Vector3(-0.12 * s, -1.0, 0.25).normalized()
			arm = [[0.17 * s, 1.97, -0.02, 0.09, 0.09], [0.33 * s, 1.92, -0.01, 0.07, 0.07], [0.44 * s, 1.68, 0.0, 0.05, 0.055], [0.52 * s, 1.4, 0.0, 0.04, 0.045], [0.56 * s, 1.22, 0.07, 0.048, 0.05], [wrist.x, wrist.y, wrist.z, 0.026, 0.028]]
		_tube(st, rng, FLESH, 0.06, arm)
		var palm := wrist + along * 0.1
		_tube(st, rng, FLESH, 0.04, [_ring(wrist, 0.028), [palm.x, palm.y, palm.z, 0.05, 0.022], _ring(palm + along * 0.03, 0.03)])
		for k in 4:
			var out := (Vector3.RIGHT * (k - 1.5) * 0.32 + along).normalized()
			var a := palm + Vector3.RIGHT * (k - 1.5) * 0.025
			var b := a + out * 0.13
			var c := b + (out + Vector3(0, 0, 0.45)).normalized() * 0.1
			_tube(st, rng, FLESH, 0.0, [_ring(a, 0.016), _ring(b, 0.014), _ring(c, 0.011)], 5)
			_tube(st, rng, DARK, 0.0, [_ring(c, 0.012), _ring(c + (out + Vector3(0, 0, 0.8)).normalized() * 0.09, 0.001)], 4)
		# Antlers: a beam sweeping out and up, tines off it.
		_tube(st, rng, BONE.darkened(0.25), 0.04, [[0.05 * s, 2.44, 0.13, 0.03, 0.03], [0.18 * s, 2.5, 0.08, 0.027, 0.027], [0.35 * s, 2.52, 0.08, 0.026, 0.026], [0.47 * s, 2.62, 0.12, 0.03, 0.02], [0.5 * s, 2.8, 0.16, 0.004, 0.004]], 5)
		for t in [[0.2, 2.5, 0.27, 2.68, 0.16], [0.34, 2.52, 0.37, 2.74, 0.1], [0.43, 2.58, 0.58, 2.68, 0.18], [0.12, 2.48, 0.13, 2.58, 0.27]]:
			_tube(st, rng, BONE.darkened(0.2), 0.0, [[t[0] * s, t[1], 0.09, 0.019, 0.019], [t[2] * s, t[3], t[4], 0.003, 0.003]], 4)
		# Empty sockets, nostrils.
		_blob(st, Vector3(0.062 * s, 2.36, 0.235), Vector3(0.026, 0.034, 0.03), HOLE)
		_blob(st, Vector3(0.018 * s, 2.115, 0.4), Vector3(0.01, 0.022, 0.014), HOLE)
	# Deer skull hanging forward, jaw open.
	_tube(st, rng, BONE, 0.03, [[0, 2.4, 0.04, 0.05, 0.05], [0, 2.44, 0.13, 0.095, 0.075], [0, 2.38, 0.22, 0.088, 0.07], [0, 2.28, 0.3, 0.056, 0.05], [0, 2.17, 0.365, 0.042, 0.036], [0, 2.09, 0.4, 0.034, 0.024], [0, 2.07, 0.405, 0.004, 0.004]])
	_jaw = true
	_tube(st, rng, BONE.darkened(0.3), 0.0, [[0, 2.3, 0.14, 0.05, 0.02], [0, 2.15, 0.22, 0.034, 0.016], [0, 2.02, 0.28, 0.016, 0.01]], 6)
	_jaw = false
	# A hole torn in the belly.
	if torn:
		_torn(st, rng)
	else:
		_blob(st, Vector3(0.0, 1.36, 0.07), Vector3(0.055, 0.045, 0.03), HOLE)
	st.generate_normals()
	if torn:
		st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "Creature"
	mi.mesh = st.commit()
	mi.material_override = _gore() if torn else _skin()
	if torn:
		_rig(mi)
	mi.layers = LAYER | 1 | 2 | 4 | 8 | 16
	mi.set_meta("no_batch", true)
	return mi


## Belly open from hip to rib, guts to the knees, meat off the arms, jaw hanging by
## one side with the tongue out.
static func _torn(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	_blob(st, Vector3(0.0, 1.34, 0.075), Vector3(0.1, 0.15, 0.035), HOLE)
	for s: float in [-1.0, 1.0]:      # the skin peeled back either side
		_tube(st, rng, MEAT, 0.12, [[0.05 * s, 1.5, 0.1, 0.02, 0.012], [0.13 * s, 1.4, 0.16, 0.05, 0.012], [0.14 * s, 1.26, 0.17, 0.045, 0.012], [0.08 * s, 1.17, 0.11, 0.015, 0.01]], 5)
	for k in 6:      # loops of gut, some down to the shins
		var x := -0.075 + k * 0.03
		var low := 1.12 - rng.randf_range(0.12, 0.72)
		var out := 0.12 + rng.randf_range(0.0, 0.07)
		var rings := [[x, 1.36, 0.08, 0.024, 0.024]]
		for i in 6:
			var t := (i + 1) / 6.0
			rings.append([x + sin(t * 9.0 + k) * 0.035, lerpf(1.3, low, t), out + cos(t * 7.0 + k * 2.0) * 0.025, 0.027 + 0.007 * sin(i * 2.4), 0.027 + 0.007 * sin(i * 2.4)])
		if k % 2 == 0:      # and back up
			rings.append([x + 0.05, low - 0.02, out, 0.025, 0.025])
			rings.append([x + 0.075, lerpf(low, 1.3, 0.5), out + 0.01, 0.024, 0.024])
			rings.append([x + 0.05, 1.28, 0.09, 0.02, 0.02])
		_tube(st, rng, GUT, 0.1, rings, 6)
	for q in [[0.46, 1.68, 0.03, 0.42], [-0.5, 1.45, 0.02, 0.5], [0.53, 1.32, 0.06, 0.3], [-0.19, 1.75, 0.13, 0.34], [0.15, 0.85, 0.08, 0.38], [-0.3, 1.9, 0.02, 0.3]]:
		_tube(st, rng, MEAT, 0.15, [[q[0], q[1], q[2], 0.05, 0.02], [q[0] + 0.02, q[1] - q[3] * 0.5, q[2] + 0.03, 0.03, 0.012], [q[0], q[1] - q[3], q[2] + 0.02, 0.006, 0.004]], 4)
	_blob(st, Vector3(-0.07, 1.86, 0.12), Vector3(0.075, 0.1, 0.05), MEAT)       # no skin left on the chest
	_blob(st, Vector3(0.05, 2.33, 0.21), Vector3(0.05, 0.03, 0.04), MEAT)
	_jaw = true
	_tube(st, rng, BONE.darkened(0.3), 0.0, [[0.05, 2.28, 0.13, 0.045, 0.02], [0.08, 2.04, 0.2, 0.034, 0.016], [0.07, 1.86, 0.24, 0.016, 0.01]], 6)
	_tube(st, rng, MEAT, 0.08, [[0.0, 2.2, 0.2, 0.026, 0.014], [0.02, 1.98, 0.29, 0.022, 0.01], [0.03, 1.74, 0.27, 0.006, 0.004]], 5)
	_jaw = false
	# Teeth, all of them too long.
	for s: float in [-1.0, 1.0]:
		for k in 6:
			var y := 2.24 - k * 0.03
			var z := 0.33 + k * 0.014
			_tube(st, rng, BONE, 0.0, [[(0.045 - k * 0.004) * s, y, z, 0.009, 0.009], [(0.05 - k * 0.004) * s, y - 0.075 - 0.02 * (k % 2), z - 0.03, 0.001, 0.001]], 4)
			_jaw = true
			_tube(st, rng, BONE, 0.0, [[0.075 + (0.036 - k * 0.003) * s, 2.16 - k * 0.045, 0.18 + k * 0.012, 0.008, 0.008], [0.075 + (0.04 - k * 0.003) * s, 2.18 - k * 0.045, 0.25 + k * 0.012, 0.001, 0.001]], 4)
			_jaw = false
		# Strings of cheek still holding the jaw.
		_tube(st, rng, MEAT, 0.2, [[0.07 * s, 2.32, 0.24, 0.03, 0.01], [0.04 + 0.06 * s, 2.2, 0.24, 0.01, 0.006], [0.07 + 0.04 * s, 2.08, 0.2, 0.024, 0.01]], 4)
		# Shin and forearm bones through the skin.
		_tube(st, rng, BONE, 0.1, [[0.55 * s, 1.27, 0.06, 0.02, 0.02], [0.62 * s, 1.17, 0.13, 0.016, 0.016], [0.65 * s, 1.13, 0.17, 0.002, 0.002]], 5)
	# One eye is out, on its string.
	_tube(st, rng, MEAT, 0.1, [[-0.062, 2.35, 0.255, 0.012, 0.012], [-0.085, 2.26, 0.31, 0.006, 0.006], [-0.08, 2.17, 0.325, 0.007, 0.007]], 4)
	_blob(st, Vector3(-0.08, 2.145, 0.33), Vector3(0.026, 0.026, 0.026), GUT)
	_blob(st, Vector3(-0.08, 2.143, 0.35), Vector3(0.011, 0.011, 0.01), HOLE)
	# Half the scalp slid back, the backbone standing out behind.
	_tube(st, rng, MEAT, 0.12, [[0.02, 2.47, 0.2, 0.05, 0.02], [0.03, 2.5, 0.12, 0.075, 0.025], [0.05, 2.42, 0.02, 0.07, 0.03], [0.09, 2.22, -0.03, 0.04, 0.012], [0.1, 2.05, -0.06, 0.008, 0.005]], 6)
	for k in 9:
		_blob(st, Vector3(0.0, 1.2 + k * 0.1, -0.1 - 0.075 * sin(k * 0.36)), Vector3(0.03, 0.03, 0.04), BONE)


## Which bones a point hangs on, by where it is.
static func _weigh(st: SurfaceTool, col: Color, p: Vector3) -> void:
	if not _gory:
		return
	var left := p.x > 0.0
	var a := B.CHEST
	var b := B.CHEST
	var t := 0.0
	if _jaw:
		a = B.JAW
	elif col == GUT and p.y < 2.0:
		b = B.GUTS
		t = smoothstep(1.36, 1.2, p.y)
	elif p.y > 2.08:
		b = B.HEAD
		t = smoothstep(2.08, 2.2, p.y)
	elif absf(p.x) > 0.3 or (absf(p.x) > 0.21 and p.y > 1.3):
		b = B.ARM_L if left else B.ARM_R
		t = smoothstep(0.21, 0.32, absf(p.x))
		if t >= 1.0:
			a = b
			b = B.FORE_L if left else B.FORE_R
			t = smoothstep(1.32, 1.17, p.y)
	elif p.y < 1.2:
		a = B.HIPS
		b = B.LEG_L if left else B.LEG_R
		t = smoothstep(1.14, 0.96, p.y)
		if t >= 1.0:
			a = b
			b = B.SHIN_L if left else B.SHIN_R
			t = smoothstep(0.68, 0.53, p.y)
	st.set_bones(PackedInt32Array([a, b, 0, 0]))
	st.set_weights(PackedFloat32Array([1.0 - t, t, 0.0, 0.0]))


static func _rig(mi: MeshInstance3D) -> void:
	var sk := Skeleton3D.new()
	sk.name = "Rig"
	var skin := Skin.new()
	for i in RIG.size():
		sk.add_bone(B.keys()[i])
		var up: int = RIG[i][0]
		if up >= 0:
			sk.set_bone_parent(i, up)
		sk.set_bone_rest(i, Transform3D(Basis(), RIG[i][1] - (RIG[up][1] if up >= 0 else Vector3.ZERO)))
		skin.add_bind(i, Transform3D(Basis(), -(RIG[i][1] as Vector3)))
	sk.reset_bone_poses()
	mi.add_child(sk)
	mi.skin = skin
	mi.skeleton = NodePath("Rig")
	mi.extra_cull_margin = 1.5      # arms reach well outside the standing box


## One moment of the torn one. `step`: footfalls so far (a whole number is a foot
## landing); `run` 0 stands, 1 sprints; `jaw` 0..1 open; `wide`: arms thrown out.
## Returns how far to lower the body so the lowest foot is on the ground.
static func pose(mi: MeshInstance3D, step: float, run: float, jaw := 0.0, wide := 0.0) -> float:
	var sk := mi.get_node("Rig") as Skeleton3D
	var ph := step * PI
	var shake := 0.05 * jaw
	var turn := func(bone: int, x: float, y := 0.0, z := 0.0) -> void:
		sk.set_bone_pose_rotation(bone, Quaternion.from_euler(Vector3(x, y, z)))
	turn.call(B.HIPS, 0.12 * run, 0.22 * cos(ph) * run, 0.06 * sin(ph) * run)
	turn.call(B.CHEST, (0.42 + 0.07 * cos(ph * 2.0)) * run - 0.18 * wide, -0.4 * cos(ph) * run, -0.1 * sin(ph) * run)
	# The head stays on you while everything under it is thrown about.
	turn.call(B.HEAD, -0.5 * run - 0.3 * wide + randf_range(-shake, shake), 0.18 * cos(ph) * run + randf_range(-shake, shake), 0.2 * sin(ph * 0.5) * run + randf_range(-shake, shake))
	turn.call(B.JAW, 0.75 * jaw, 0.0, 0.12 * jaw)
	turn.call(B.GUTS, (0.35 + 0.45 * sin(ph * 2.0 - 0.9)) * run, 0.0, 0.4 * sin(ph - 0.8) * run)
	var lowest := INF
	for s: float in [1.0, -1.0]:
		var swing := cos(ph) * s      # 1: this leg is out in front, landing
		var lift := maxf(0.0, sin(ph) * -s)      # on its way forward again
		var leg := B.LEG_L if s > 0.0 else B.LEG_R
		turn.call(leg, (-0.2 - 0.75 * swing - 0.35 * lift) * run, 0.0, 0.05 * s * run)
		turn.call(leg + 1, (0.2 + 1.5 * lift) * run)
		# Arms out for you, clawing, one after the other.
		var arm := B.ARM_L if s > 0.0 else B.ARM_R
		turn.call(arm, (-1.15 + 0.75 * swing) * run - 0.35 * wide, 0.0, (0.12 * run + 0.75 * wide) * s)
		turn.call(arm + 1, (-0.55 - 0.35 * swing) * run - 0.7 * wide)
		for sole in [Vector3(0.15 * s, 0.0, -0.05), Vector3(0.17 * s, 0.0, 0.2)]:
			lowest = minf(lowest, (sk.get_bone_global_pose(leg + 1) * (sole - (RIG[leg + 1][1] as Vector3))).y)
	return -lowest


static func _ring(p: Vector3, r: float) -> Array:
	return [p.x, p.y, p.z, r, r]


## Tube through rings [x, y, z, half width, half depth]; `rough` dents it.
static func _tube(st: SurfaceTool, rng: RandomNumberGenerator, col: Color, rough: float, rings: Array, sides := SIDES) -> void:
	var pts: Array = []
	var at := [0.0]      # metres along the tube
	for i in rings.size():
		var c := Vector3(rings[i][0], rings[i][1], rings[i][2])
		var p: Array = rings[maxi(i - 1, 0)]
		if i > 0:
			at.append(at[-1] + c.distance_to(Vector3(p[0], p[1], p[2])))
		var n: Array = rings[mini(i + 1, rings.size() - 1)]
		var dir := (Vector3(n[0], n[1], n[2]) - Vector3(p[0], p[1], p[2])).normalized()
		var fwd := Vector3.BACK if absf(dir.z) < 0.9 else Vector3.UP
		var side := dir.cross(fwd).normalized()
		fwd = side.cross(dir).normalized()
		var row := PackedVector3Array()
		for k in sides:
			var a := TAU * k / sides
			var dent := 1.0 + rng.randf_range(-rough, rough) * 2.0
			row.append(c + (side * cos(a) * float(rings[i][3]) + fwd * sin(a) * float(rings[i][4])) * dent)
		pts.append(row)
	var v0 := rng.randf()
	for i in rings.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			for q in [[i, k, k], [i + 1, k, k], [i, k2, k + 1], [i, k2, k + 1], [i + 1, k, k], [i + 1, k2, k + 1]]:
				st.set_color(_bloodied(col, pts[q[0]][q[1]]))
				st.set_uv(_strip(col, float(q[2]) / sides, v0 + float(at[q[0]]) * 0.75) if _gory \
					else Vector2(float(q[2]) / sides * 2.0, v0 + q[0] * 0.22))
				_weigh(st, col, pts[q[0]][q[1]])
				st.add_vertex(pts[q[0]][q[1]])


## Blood where it feeds: muzzle, throat, down the chest, both forearms and
## hands; the rest is spattered by the skin texture.
static func _bloodied(col: Color, p: Vector3) -> Color:
	var wet := smoothstep(2.36, 2.2, p.y) * smoothstep(0.1, 0.24, p.z)                   # muzzle
	wet = maxf(wet, smoothstep(0.2, 0.04, absf(p.x)) * smoothstep(1.25, 1.7, p.y) * smoothstep(2.3, 2.1, p.y))
	wet = maxf(wet, smoothstep(0.4, 0.5, absf(p.x)) * smoothstep(1.35, 1.05, p.y))      # hanging arm
	if p.x > 0.4 and p.z > 0.15:
		wet = maxf(wet, smoothstep(1.7, 2.0, p.y))                                      # raised hand
	if _gory:
		return col if col == HOLE else Color(0.92, 0.86, 0.84).lerp(Color(0.62, 0.2, 0.17), wet * 0.6)
	return col.lerp(BLOOD, wet * 0.92)


## Which strip of the gore texture, there and back round the tube so it has no seam.
static func _strip(col: Color, around: float, v: float) -> Vector2:
	var strip := 0.0 if col == FLESH else (1.0 if col == GUT else (3.0 if col == MEAT else 2.0))
	return Vector2((strip + 0.02 + 0.96 * (1.0 - absf(around * 2.0 - 1.0))) * 0.25, v)


static func _gore() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(GORE + ".png")
	mat.normal_enabled = true
	mat.normal_texture = load(GORE + "_normal.png")
	mat.normal_scale = 1.4
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.45     # wet
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _blob(st: SurfaceTool, at: Vector3, r: Vector3, col: Color) -> void:
	var m := SphereMesh.new()
	m.radial_segments = 6
	m.rings = 3
	var arr := m.get_mesh_arrays()
	for i in arr[Mesh.ARRAY_INDEX]:
		st.set_color(Color(0.92, 0.86, 0.84) if _gory and col != HOLE else col)
		var uv: Vector2 = arr[Mesh.ARRAY_TEX_UV][i]
		st.set_uv(_strip(col, uv.x, at.y + uv.y * 0.2) if _gory else Vector2.ZERO)
		_weigh(st, col, at)
		st.add_vertex(at + (arr[Mesh.ARRAY_VERTEX][i] as Vector3) * 2.0 * r)


## Skin with dark, stringy streaks and runs of blood down it, in fat pixels.
static func _skin() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = 24
	noise.frequency = 0.09
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var n := noise.get_noise_2d(x * 2.4, y * 0.55) + 0.5 * noise.get_noise_2d(x * 1.1 + 90.0, y * 1.1)
			var c := Color.WHITE.lerp(Color(0.2, 0.11, 0.08), smoothstep(-0.05, 0.4, n))
			var run := noise.get_noise_2d(x * 1.9 + 300.0, y * 0.3)      # blood, in long runs
			img.set_pixel(x, y, c.lerp(Color(0.95, 0.05, 0.04), smoothstep(0.0, 0.18, run)))
	img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.42     # wet
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
