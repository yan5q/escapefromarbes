extends RefCounted

## PS1-style clothed body for CharacterLook: boxy tubes on the Quaternius
## skeleton (bind pose = T-pose, +Z front, +X the character's left), wrapped in
## one clothing atlas (rects in 256ths) from tools/make_body_textures.py.
## R_* must match the rects in that script.

const R_FRONT := Rect2(0, 0, 96, 128)
const R_BACK := Rect2(96, 0, 96, 128)
const R_SLEEVE := Rect2(192, 0, 64, 128)     # v = shoulder -> wrist
const R_LEG_L := Rect2(0, 128, 64, 128)      # v = hip -> ankle, u 0.5 = front
const R_LEG_R := Rect2(64, 128, 64, 128)
const R_SHOE := Rect2(128, 128, 64, 64)
const R_COLLAR := Rect2(128, 192, 64, 64)
const R_SKIN := Rect2(192, 128, 64, 64)
const R_WATCH := Rect2(192, 192, 16, 16)
const R_HAND := Rect2(208, 192, 48, 64)      # v = wrist -> fingertips

## Cross-section, counter-clockwise from the right-hand side through the front.
const BOXY: Array[Vector2] = [
	Vector2(-1, 0), Vector2(-1, 0.55), Vector2(-0.7, 1), Vector2(0.7, 1), Vector2(1, 0.55),
	Vector2(1, 0), Vector2(1, -0.55), Vector2(0.7, -1), Vector2(-0.7, -1), Vector2(-1, -0.55),
]
const HEX: Array[Vector2] = [
	Vector2(0, -1), Vector2(-0.87, -0.5), Vector2(-0.87, 0.5), Vector2(0, 1),
	Vector2(0.87, 0.5), Vector2(0.87, -0.5),
]
const OCT: Array[Vector2] = [   # limbs, from the back round to the front
	Vector2(0, -1), Vector2(-0.71, -0.71), Vector2(-1, 0), Vector2(-0.71, 0.71),
	Vector2(0, 1), Vector2(0.71, 0.71), Vector2(1, 0), Vector2(0.71, -0.71),
]
const QUAD: Array[Vector2] = [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]
const SHOULDER_Y := 1.427

var _st := SurfaceTool.new()
var _bind := {}   # bone name -> bind index
var _inv: Transform3D


## `outfit`: sleeve / leg (how far the cloth goes: metres along the arm, height
## of the trouser hem), hem (bottom of the top), width, belly (metres it
## sticks out, may be left out), collar, watch.
static func build(skin: Skin, to_model: Transform3D, outfit: Dictionary) -> ArrayMesh:
	return new()._build(skin, to_model, outfit)


func _build(skin: Skin, to_model: Transform3D, o: Dictionary) -> ArrayMesh:
	for i in skin.get_bind_count():
		_bind[String(skin.get_bind_name(i)).replace("_", ".")] = i
	_inv = to_model.affine_inverse()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_torso(float(o["hem"]), float(o["width"]), float(o.get("belly", 0.0)))
	for side in [1.0, -1.0]:
		_arm(side, float(o["sleeve"]), float(o["width"]))
		_leg(side, float(o["leg"]), float(o["baggy"]))
		_shoe(side)
	match str(o["collar"]):
		"hood":
			_hood()
		"shirt":
			_shirt_collar()
		"towel":
			_towel()
	if bool(o["watch"]):
		_tube([_x_ring(1.0, 0.525, 0.044), _x_ring(1.0, 0.552, 0.044)], HEX, R_WATCH, false)
	_st.generate_normals()
	return _st.commit()


# --- Parts --------------------------------------------------------------------

func _torso(hem: float, width: float, belly := 0.0) -> void:
	# [y, half width, front, back]
	var rows := [
		[hem, 0.168, 0.112, 0.112], [1.0, 0.156, 0.104, 0.098], [1.12, 0.156, 0.106, 0.094],
		[1.26, 0.174, 0.116, 0.104], [1.36, 0.182, 0.112, 0.108], [1.42, 0.165, 0.092, 0.096],
		[1.46, 0.118, 0.074, 0.08], [1.49, 0.072, 0.058, 0.064], [1.496, 0.03, 0.025, 0.025],
	]
	if belly > 0.0:      # a ball from under the belt to the chest, with rings enough to be one
		for y in [0.9, 0.95, 1.05, 1.08, 1.18, 1.22, 1.3]:
			rows.append([y, 0.16, 0.107, 0.097])
		rows.sort_custom(func (p: Array, q: Array) -> bool: return p[0] < q[0])
	for row in rows:
		var out := belly * sqrt(maxf(1.0 - pow((float(row[0]) - 1.02) / 0.36, 2.0), 0.0))
		row[1] += out * 0.4
		row[2] += out
		row[3] += out * 0.3
	var span := 1.49 - hem
	var cloth := width * maxf(1.0, (0.17 + 0.4 * belly) / 0.185)      # the atlas has to reach round it
	for r in rows.size() - 1:
		var a: Array = rows[r]
		var b: Array = rows[r + 1]
		var ring_a := _torso_ring(a, width)
		var ring_b := _torso_ring(b, width)
		for i in BOXY.size():
			var j := (i + 1) % BOXY.size()
			var front := i < 5
			var rect := R_FRONT if front else R_BACK
			var va := (1.49 - float(a[0])) / span
			var vb := (1.49 - float(b[0])) / span
			_quad([ring_a[i], ring_a[j], ring_b[j], ring_b[i]],
				[Vector2(_flat_u(ring_a, i, front, cloth), va), Vector2(_flat_u(ring_a, j, front, cloth), va),
				Vector2(_flat_u(ring_b, j, front, cloth), vb), Vector2(_flat_u(ring_b, i, front, cloth), vb)], rect,
				Vector3(0, (float(a[0]) + float(b[0])) * 0.5, 0.045))


## Flat projection, so prints and lapels stay straight where the shoulders narrow.
func _flat_u(ring: Array, i: int, front: bool, width: float) -> float:
	var x: float = ring[i][0].x / (0.44 * width)
	if i == 0 or i == 5:   # the side seam takes the last strip of cloth
		x += signf(x) * 0.08
	return 0.5 + (x if front else -x)


func _torso_ring(row: Array, width: float) -> Array:
	var y: float = row[0]
	var out := []
	for p in BOXY:
		var depth: float = row[2] if p.y > 0.0 else row[3]
		var pos := Vector3(p.x * float(row[1]) * width, y, 0.045 + p.y * depth)
		var w := _spine(y)
		if y < 0.95:   # the hem gives way to the thighs when sitting
			w = {"Hips": 0.6, ("UpperLeg.L" if p.x > 0.0 else "UpperLeg.R"): 0.4}
		out.append([pos, w])
	return out


func _spine(y: float) -> Dictionary:
	var chain := [["Hips", 0.92], ["Abdomen", 1.07], ["Torso", 1.25], ["Chest", 1.39]]
	for i in chain.size() - 1:
		var lo: float = chain[i][1]
		var hi: float = chain[i + 1][1]
		if y < hi:
			var t := clampf((y - lo) / (hi - lo), 0.0, 1.0)
			return {chain[i][0]: 1.0 - t, chain[i + 1][0]: t}
	return {"Chest": 1.0}


## Ring of an arm: `x` metres out from the spine.
func _x_ring(side: float, x: float, r: float, flat := 1.0) -> Dictionary:
	var s := ".L" if side > 0.0 else ".R"
	var w := {"UpperArm" + s: 1.0}
	if x < 0.24:   # a soft shoulder: one hard joint folds up into a point
		var t := smoothstep(0.09, 0.24, x)
		w = {"Chest": 1.0 - t, "UpperArm" + s: t}
	elif x > 0.7:
		w = {"Middle2" + s: 1.0} if _bind.has("Middle2" + s) else {"Wrist" + s: 1.0}
	elif x > 0.565:
		w = {"Wrist" + s: 1.0}
	elif x > 0.29:
		var t := smoothstep(0.29, 0.38, x)
		w = {"UpperArm" + s: 1.0 - t, "LowerArm" + s: t}
	var z := lerpf(0.058, 0.087, smoothstep(0.334, 0.568, x))
	return {"c": Vector3(x * side, SHOULDER_Y, z), "u": Vector3(0, -1, 0) * r * flat,
		"v": Vector3(0, 0, 1) * r, "w": w, "t": clampf((x - 0.1) / 0.46, 0.0, 1.0)}


func _arm(side: float, sleeve: float, width: float) -> void:
	var cloth := []
	for k in [[0.1, 0.028], [0.14, 0.041], [0.17, 0.048], [0.2, 0.052], [0.26, 0.055], [0.334, 0.05], [0.44, 0.048], [0.56, 0.042]]:
		if float(k[0]) < sleeve - 0.02:
			cloth.append(_x_ring(side, k[0], float(k[1]) * width))
	cloth.append(_x_ring(side, sleeve, 0.043 if sleeve > 0.5 else 0.058))
	_tube(cloth, OCT, R_SLEEVE, false)
	# Bare arm from inside the sleeve, then a mitten hand with a thumb.
	var skin := []
	for k in [[0.18, 0.046, 1.0], [0.3, 0.043, 1.0], [0.4, 0.042, 1.0], [0.56, 0.029, 1.0]]:
		if skin.is_empty() and float(k[0]) > sleeve:   # starts just inside the cuff
			skin.append(_x_ring(side, sleeve - 0.03, 0.04 if sleeve < 0.5 else 0.03))
		if float(k[0]) > sleeve:
			skin.append(_x_ring(side, k[0], k[1], k[2]))
	_tube(skin, OCT, R_SKIN, false)
	var hand := []
	for k in [[0.55, 0.029, 0.9], [0.6, 0.042, 0.42], [0.65, 0.045, 0.36], [0.69, 0.041, 0.3]]:
		var ring := _x_ring(side, k[0], k[1], k[2])
		ring["t"] = inverse_lerp(0.55, 0.69, k[0])
		hand.append(ring)
	_tube(hand, HEX, R_HAND, true)
	var s := ".L" if side > 0.0 else ".R"
	# [bone, tip, z]; the thumb side is +z.
	for f in [["Index1", 0.765, 0.031], ["Middle1", 0.782, 0.0105], ["Ring1", 0.77, -0.0105], ["Pinky1", 0.745, -0.031]]:
		var finger := []
		for k in [[0.675, 0.0098], [0.715, 0.0098], [f[1], 0.007]]:
			finger.append({"c": Vector3(float(k[0]) * side, SHOULDER_Y, 0.087 + float(f[2])), "u": Vector3(0, -1, 0) * float(k[1]),
				"v": Vector3(0, 0, 1) * float(k[1]), "w": {"Wrist" + s: 1.0} if float(k[0]) < 0.7 else {f[0] + s: 1.0}, "t": 0.95})
		_tube(finger, QUAD, R_HAND, true)
	var thumb := []
	for k in [[0.585, 0.11, 0.016], [0.63, 0.142, 0.015], [0.675, 0.16, 0.009]]:
		thumb.append({"c": Vector3(float(k[0]) * side, 1.418, k[1]), "u": Vector3(0, -1, 0) * float(k[2]),
			"v": Vector3(0, 0, 1) * float(k[2]), "w": {"Wrist" + s: 1.0}, "t": 0.9})
	_tube(thumb, HEX, R_SKIN, true)


func _leg_ring(side: float, y: float, r: float) -> Dictionary:
	var s := ".L" if side > 0.0 else ".R"
	var w := {}
	if y > 0.8:
		var t := smoothstep(0.98, 0.84, y)
		w = {"Hips": 1.0 - t, "UpperLeg" + s: t}
	else:
		var t := smoothstep(0.6, 0.46, y)
		w = {"UpperLeg" + s: 1.0 - t, "LowerLeg" + s: t}
	var x := lerpf(0.121, 0.086, smoothstep(0.6, 0.95, y))
	var z := 0.045 + 0.03 * (1.0 - clampf(absf(y - 0.52) / 0.4, 0.0, 1.0))
	return {"c": Vector3(x * side, y, z), "u": Vector3(r, 0, 0), "v": Vector3(0, 0, r * 1.12),
		"w": w, "t": clampf((0.98 - y) / 0.9, 0.0, 1.0)}


func _leg(side: float, hem: float, baggy: float) -> void:
	var cloth := []
	for k in [[0.98, 0.084], [0.87, 0.087], [0.72, 0.077], [0.6, 0.067], [0.52, 0.063], [0.44, 0.063], [0.28, 0.057]]:
		if float(k[0]) > hem + 0.02:
			cloth.append(_leg_ring(side, k[0], float(k[1]) * baggy))
	var last := _leg_ring(side, hem, (0.056 if hem < 0.4 else 0.076) * baggy)
	if hem > 0.4:   # shorts hang from the thigh
		last["w"] = {"UpperLeg.L" if side > 0.0 else "UpperLeg.R": 1.0}
	cloth.append(last)
	_tube(cloth, OCT, R_LEG_L if side > 0.0 else R_LEG_R, false)
	var bare := []
	for k in [[0.7, 0.062], [0.56, 0.054], [0.49, 0.05], [0.36, 0.055], [0.2, 0.04], [0.06, 0.035]]:
		if float(k[0]) < hem + 0.16:
			bare.append(_leg_ring(side, k[0], k[1]))
	_tube(bare, OCT, R_SKIN, false)


func _shoe(side: float) -> void:
	var s := ".L" if side > 0.0 else ".R"
	var rings := []
	# [z, half width, height]
	var rows := [[-0.02, 0.034, 0.08], [0.03, 0.042, 0.115], [0.1, 0.044, 0.098], [0.19, 0.049, 0.062], [0.25, 0.038, 0.045], [0.28, 0.018, 0.032]]
	for k in rows:
		var h: float = k[2]
		rings.append({"c": Vector3(0.121 * side, h * 0.5, k[0]), "u": Vector3(k[1], 0, 0), "v": Vector3(0, h * 0.5, 0),
			"w": {"Foot" + s: 1.0}, "t": inverse_lerp(-0.02, 0.28, k[0])})
	_tube(rings, BOXY, R_SHOE, true, true)


## A hood lying on the shoulders: thick at the back, thin where it meets the zip.
func _hood() -> void:
	var rings := []
	for i in 9:
		var a := lerpf(-150.0, 150.0, i / 8.0)
		var k := cos(deg_to_rad(a) * 0.55)   # 1 at the nape
		var dir := Vector3(sin(deg_to_rad(a)), 0, -cos(deg_to_rad(a)))
		var r := lerpf(0.016, 0.044, k)
		rings.append({"c": Vector3(0, 1.462 + 0.03 * k, 0.045) + Vector3(dir.x * 0.105, 0, dir.z * 0.09),
			"u": dir * r, "v": Vector3(0, r * 1.1, 0), "w": {"Chest": 1.0}, "t": i / 8.0})
	_tube(rings, HEX, R_COLLAR, true)


## A towel round the neck, both ends hanging down the chest.
func _towel() -> void:
	var rings := []
	var spine := [[0.115, 1.12, 0.178], [0.112, 1.24, 0.182], [0.108, 1.36, 0.176], [0.1, 1.45, 0.135], [0.092, 1.49, 0.06], [0.06, 1.5, -0.03]]
	for i in 12:
		var left := i < 6
		var s: Array = spine[i if left else 11 - i]
		var flat := smoothstep(1.4, 1.49, float(s[1]))      # over the shoulder it lies down
		rings.append({"c": Vector3(float(s[0]) * (1.0 if left else -1.0), s[1], s[2]), "u": Vector3(0.05, 0, 0),
			"v": Vector3(0, 0.014 * flat, 0.012 * (1.0 - flat)), "w": {"Chest": 1.0} if float(s[1]) > 1.3 else {"Torso": 1.0}, "t": i / 11.0})
	_tube(rings, BOXY, R_COLLAR, true, true)


## Two flared points around the neck, open at the front.
func _shirt_collar() -> void:
	var rows := [[], []]
	for i in 9:
		var a := deg_to_rad(lerpf(-162.0, 162.0, i / 8.0))
		var dir := Vector3(sin(a), 0, -cos(a))
		var at_front := absf(i - 4.0) / 4.0
		rows[0].append([Vector3(dir.x * 0.06, 1.53 - 0.012 * at_front, 0.045 + dir.z * 0.06), {"Chest": 0.5, "Neck": 0.5}])
		rows[1].append([Vector3(dir.x * 0.096, 1.472 - 0.03 * at_front * at_front, 0.045 + dir.z * (0.088 + 0.012 * at_front)), {"Chest": 1.0}])
	for i in 8:
		var uv := [Vector2(i / 8.0, 1), Vector2((i + 1) / 8.0, 1), Vector2((i + 1) / 8.0, 0), Vector2(i / 8.0, 0)]
		var q := [rows[1][i], rows[1][i + 1], rows[0][i + 1], rows[0][i]]
		var neck := Vector3(0, 1.5, 0.045)
		_quad(q, uv, R_COLLAR, neck)
		_quad(q, uv, R_COLLAR, 2.0 * (q[0][0] as Vector3) - neck)   # and its inside


# --- Mesh helpers ---------------------------------------------------------------

## Skin a tube over rings {c, u, v, w, t}. `cap` closes the far end.
func _tube(rings: Array, shape: Array[Vector2], rect: Rect2, cap: bool, cap_start := false) -> void:
	var n := shape.size()
	var pts := []
	for r in rings:
		var row := []
		for p in shape:
			row.append([r["c"] + r["u"] * p.x + r["v"] * p.y, r["w"]])
		pts.append(row)
	for k in rings.size() - 1:
		for i in n:
			var j := (i + 1) % n
			var u0 := float(i) / n
			var u1 := float(i + 1) / n
			_quad([pts[k + 1][i], pts[k + 1][j], pts[k][j], pts[k][i]],
				[Vector2(u0, rings[k + 1]["t"]), Vector2(u1, rings[k + 1]["t"]), Vector2(u1, rings[k]["t"]), Vector2(u0, rings[k]["t"])],
				rect, (rings[k]["c"] + rings[k + 1]["c"]) * 0.5)
	for end in ([rings.size() - 1] if cap else []) + ([0] if cap_start else []):
		var mid := [rings[end]["c"], rings[end]["w"]]
		var uv := Vector2(0.5, rings[end]["t"])
		var inner: Vector3 = rings[1 if end == 0 else end - 1]["c"]
		for i in n:
			_quad([pts[end][i], pts[end][(i + 1) % n], mid, mid], [uv, uv, uv, uv], rect, inner)


## Four [position, weights] corners; `inside` is a point behind the surface, so a
## part can't come out inverted whichever way its corners run.
func _quad(c: Array, uv: Array, rect: Rect2, inside: Vector3) -> void:
	_tri([c[0], c[1], c[2]], [uv[0], uv[1], uv[2]], rect, inside)
	if c[2] != c[3]:
		_tri([c[0], c[2], c[3]], [uv[0], uv[2], uv[3]], rect, inside)


func _tri(c: Array, uv: Array, rect: Rect2, inside: Vector3) -> void:
	var a: Vector3 = c[0][0]
	var out := ((c[2][0] as Vector3) - a).cross((c[1][0] as Vector3) - a)
	var order := [0, 1, 2] if out.dot(a - inside) >= 0.0 else [0, 2, 1]
	for i in order:
		var names: Array = c[i][1].keys()
		var bones := PackedInt32Array([0, 0, 0, 0])
		var weights := PackedFloat32Array([0, 0, 0, 0])
		for k in names.size():
			bones[k] = int(_bind[names[k]])
			weights[k] = float(c[i][1][names[k]])
		_st.set_bones(bones)
		_st.set_weights(weights)
		var q: Vector2 = uv[i]
		# Half a pixel in, so neighbours in the atlas don't bleed.
		_st.set_uv((rect.position + Vector2(0.5, 0.5) + q.clampf(0.0, 1.0) * (rect.size - Vector2.ONE)) / 256.0)
		_st.add_vertex(_inv * (c[i][0] as Vector3))
