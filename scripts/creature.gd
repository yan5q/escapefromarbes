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


## `reach`: one hand raised, claws spread against the glass.
static func build(reach: bool) -> MeshInstance3D:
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
	_tube(st, rng, BONE.darkened(0.3), 0.0, [[0, 2.3, 0.14, 0.05, 0.02], [0, 2.15, 0.22, 0.034, 0.016], [0, 2.02, 0.28, 0.016, 0.01]], 6)
	# A hole torn in the belly.
	_blob(st, Vector3(0.0, 1.36, 0.07), Vector3(0.055, 0.045, 0.03), HOLE)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Creature"
	mi.mesh = st.commit()
	mi.material_override = _skin()
	mi.layers = LAYER | 1 | 2 | 4 | 8 | 16
	mi.set_meta("no_batch", true)
	return mi


static func _ring(p: Vector3, r: float) -> Array:
	return [p.x, p.y, p.z, r, r]


## Tube through rings [x, y, z, half width, half depth]; `rough` dents it.
static func _tube(st: SurfaceTool, rng: RandomNumberGenerator, col: Color, rough: float, rings: Array, sides := SIDES) -> void:
	var pts: Array = []
	for i in rings.size():
		var c := Vector3(rings[i][0], rings[i][1], rings[i][2])
		var p: Array = rings[maxi(i - 1, 0)]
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
				st.set_uv(Vector2(float(q[2]) / sides * 2.0, v0 + q[0] * 0.22))
				st.add_vertex(pts[q[0]][q[1]])


## Blood where it feeds: muzzle, throat, down the chest, both forearms and
## hands; the rest is spattered by the skin texture.
static func _bloodied(col: Color, p: Vector3) -> Color:
	var wet := smoothstep(2.36, 2.2, p.y) * smoothstep(0.1, 0.24, p.z)                   # muzzle
	wet = maxf(wet, smoothstep(0.2, 0.04, absf(p.x)) * smoothstep(1.25, 1.7, p.y) * smoothstep(2.3, 2.1, p.y))
	wet = maxf(wet, smoothstep(0.4, 0.5, absf(p.x)) * smoothstep(1.35, 1.05, p.y))      # hanging arm
	if p.x > 0.4 and p.z > 0.15:
		wet = maxf(wet, smoothstep(1.7, 2.0, p.y))                                      # raised hand
	return col.lerp(BLOOD, wet * 0.92)


static func _blob(st: SurfaceTool, at: Vector3, r: Vector3, col: Color) -> void:
	var m := SphereMesh.new()
	m.radial_segments = 6
	m.rings = 3
	var arr := m.get_mesh_arrays()
	for i in arr[Mesh.ARRAY_INDEX]:
		st.set_color(col)
		st.set_uv(Vector2.ZERO)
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
