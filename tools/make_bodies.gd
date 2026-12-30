extends SceneTree

## Refits bodies from the "Characters PSX" pack (Elbolilloduro) onto the
## Quaternius skeleton: A-pose -> T-pose bind, bones renamed, head cut off and
## replaced by one shared head that wears our face textures.
## Output: assets/characters/looks/<id>_pack.res and head_pack.res, plus
## <out>/<id>_pack.json (x, y, z, u, v, part per corner) for
## tools/make_body_textures.py. Needs the pack's .fbx files imported as res://m/.
## Its license forbids re-uploading the models, so the results are not in git.
## godot --headless --path . --script tools/make_bodies.gd -- <out_dir>

const LOOKS := "res://assets/characters/looks/"
const SOURCES := {   # source model, game model, torso width, torso depth
	"petr": ["Character_Male_37", "casual", 0.92, 1.0],
	"patrik": ["Character_Male_45", "suit", 0.92, 1.0],
	"mario": ["Character_Male_54", "casual", 0.95, 1.0],
	"mr_t": ["Character_Male_40", "suit", 1.0, 1.08],
}
const HEAD := "Character_Male_43"
const HEAD_EYE := 0.104   # eye line above the head bone, metres
const HEAD_D := 0.127     # eye line -> chin
const EAR_DEG := 104.0
const PART_TORSO := 0
const PART_ARM := 1
const PART_HAND := 2
const PART_LEG := 3
const PART_FOOT := 4
const NECK_Y := 1.5
const SPINE_Z := 0.045
const FOREARM := 0.29   # longer than the rig's 0.234, whose arms are cartoonishly short


func _init() -> void:
	var out_dir: String = OS.get_cmdline_user_args()[0]
	for id in SOURCES:
		_bake(id, out_dir)
	_bake_head()
	quit()


func _bake(id: String, out_dir: String) -> void:
	var src: Array = SOURCES[id]
	var scene := (load("res://m/%s.fbx" % src[0]) as PackedScene).instantiate()
	var skel := CharacterLook._find_skeleton(scene)
	var to_model := CharacterLook._xform_to(skel, scene)
	var mi := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var per := bones.size() / verts.size()

	var joint := {}
	for b in skel.get_bone_count():
		joint[_short(skel.get_bone_name(b))] = to_model * skel.get_bone_global_rest(b).origin
	var names := []
	var rest := []
	for i in mi.skin.get_bind_count():
		var b := skel.find_bone(mi.skin.get_bind_name(i))
		if b < 0:
			b = mi.skin.get_bind_bone(i)
		names.append(_short(skel.get_bone_name(b)))
		rest.append(to_model * skel.get_bone_global_rest(b) * mi.skin.get_bind_pose(i))
	# Vertices as the pack poses them, and where its floor is.
	var posed := PackedVector3Array()
	var floor_y := INF
	for v in verts.size():
		var p := Vector3.ZERO
		for j in per:
			p += (rest[bones[v * per + j]] * verts[v]) * weights[v * per + j]
		posed.append(p)
		floor_y = minf(floor_y, p.y)

	var maps := _bone_maps(joint, floor_y, float(src[2]), float(src[3]))
	var game := (load("res://assets/characters/models/%s.glb" % src[1]) as PackedScene).instantiate()
	var head := game.find_children("*_Head", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var game_skel := CharacterLook._find_skeleton(game)
	var inv := CharacterLook._xform_to(game_skel, game).affine_inverse()
	var bind := {}
	for i in head.skin.get_bind_count():
		var n := String(head.skin.get_bind_name(i))
		bind[(n if n != "" else game_skel.get_bone_name(head.skin.get_bind_bone(i))).replace("_", ".")] = i

	var fitted := PackedVector3Array()
	var skinning := []
	var head_w := PackedFloat32Array()
	for v in verts.size():
		var p := Vector3.ZERO
		var w := {}
		var hw := 0.0
		for j in per:
			var weight := weights[v * per + j]
			if weight <= 0.0:
				continue
			var n: String = names[bones[v * per + j]]
			if n.begins_with("Head"):
				hw += weight
			p += (maps[n][1] * posed[v]) * weight
			w[maps[n][0]] = float(w.get(maps[n][0], 0.0)) + weight
		fitted.append(p)
		skinning.append(w)
		head_w.append(hw)

	var is_head := _head_islands(idx, head_w)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dump := []
	var skin_uv := Vector2.ZERO
	var edges := {}
	for t in range(0, idx.size(), 3):
		if is_head[idx[t]]:
			continue
		var part := 0
		var votes := {}
		for v in [idx[t], idx[t + 1], idx[t + 2]]:
			for n in skinning[v]:
				votes[_part(n)] = float(votes.get(_part(n), 0.0)) + skinning[v][n]
		for n in votes:
			if votes[n] > votes.get(part, 0.0):
				part = n
		for k in 3:
			var v := idx[t + k]
			_skin(st, skinning[v], bind)
			st.set_uv(uvs[v])
			st.add_vertex(inv * fitted[v])
			dump.append_array([fitted[v].x, fitted[v].y, fitted[v].z, uvs[v].x, uvs[v].y, part])
			var a := fitted[v].snapped(Vector3.ONE * 0.0005)
			var b := fitted[idx[t + (k + 1) % 3]].snapped(Vector3.ONE * 0.0005)
			if edges.has([b, a]):
				edges.erase([b, a])
			else:
				edges[[a, b]] = [v, idx[t + (k + 1) % 3]]
		if part == PART_HAND:
			skin_uv = (uvs[idx[t]] + uvs[idx[t + 1]] + uvs[idx[t + 2]]) / 3.0
	var neck := _close_neck(st, edges, skin_uv, skinning, bind, inv)
	if id == "mr_t":
		_tie_knot(st, fitted, uvs, bind["Chest"], inv)
	if id == "petr":
		_hood(st, bind["Chest"], inv)
	st.generate_normals()
	st.index()
	var mesh := st.commit()
	mesh.set_meta("neck", neck)   # CharacterLook sets the head's own neck ring on it
	ResourceSaver.save(mesh, LOOKS + id + "_pack.res", ResourceSaver.FLAG_COMPRESS)
	FileAccess.open(out_dir.path_join(id + "_pack.json"), FileAccess.WRITE).store_string(JSON.stringify(dump))
	print(id, ": ", dump.size() / 18, " triangles, neck ", neck)
	scene.free()
	game.free()


## Which vertices belong to the head's own UV islands (face, neck, ears): cutting
## along those seams leaves a clean neckline.
func _head_islands(idx: PackedInt32Array, head_w: PackedFloat32Array) -> Array:
	var root := range(head_w.size())
	var find := func(v: int) -> int:
		while root[v] != v:
			root[v] = root[root[v]]
			v = root[v]
		return v
	for t in range(0, idx.size(), 3):
		root[find.call(idx[t + 1])] = find.call(idx[t])
		root[find.call(idx[t + 2])] = find.call(idx[t])
	var sum := {}
	for v in head_w.size():
		var r: int = find.call(v)
		sum[r] = (sum.get(r, Vector2.ZERO) as Vector2) + Vector2(head_w[v], 1.0)
	var out := []
	for v in head_w.size():
		var s: Vector2 = sum[find.call(v)]
		out.append(s.x / s.y > 0.5)
	return out


## Bones and weights of the next vertex, the four strongest of {game bone: weight}.
func _skin(st: SurfaceTool, w: Dictionary, bind: Dictionary) -> void:
	var best := w.keys()
	best.sort_custom(func(a, b): return w[a] > w[b])
	best.resize(mini(best.size(), 4))
	var total := 0.0
	for n in best:
		total += w[n]
	var bi := PackedInt32Array([0, 0, 0, 0])
	var bw := PackedFloat32Array([0, 0, 0, 0])
	for k in best.size():
		bi[k] = bind[best[k]]
		bw[k] = w[best[k]] / total
	st.set_bones(bi)
	st.set_weights(bw)


func _part(bone: String) -> int:
	if bone.begins_with("UpperArm") or bone.begins_with("LowerArm"):
		return PART_ARM
	if bone.begins_with("Wrist"):
		return PART_HAND
	if bone.begins_with("UpperLeg") or bone.begins_with("LowerLeg"):
		return PART_LEG
	return PART_FOOT if bone.begins_with("Foot") else PART_TORSO


## Skin across the open top of the neck, sunk so the head hides it. Returns the ring's centre.
func _close_neck(st: SurfaceTool, edges: Dictionary, uv: Vector2, skinning: Array, bind: Dictionary,
		inv: Transform3D) -> Vector3:
	var rim := []
	var top := 0
	var mid := Vector3.ZERO
	for e in edges:
		if minf(e[0].y, e[1].y) > 1.38 and Vector2(e[0].x, e[0].z - SPINE_Z).length() < 0.17:
			rim.append(e)
			if e[0].y > 1.47:
				mid += e[0]
				top += 1
	mid /= top
	var reach := 0.0
	for e in rim:
		reach += Vector2(e[0].x - mid.x, e[0].z - mid.z).length() / rim.size()
	st.set_smooth_group(-1)
	print("  neck ring: ", rim.size(), " edges, radius ", snappedf(reach, 0.001))
	st.set_uv(uv)
	for e in rim:
		# The rim keeps the collar's own weights, or the two part when the body moves.
		var tri := [[e[1], skinning[edges[e][1]]], [e[0], skinning[edges[e][0]]], [mid - Vector3(0, 0.08, 0.02), {"Neck": 1.0}]]
		for c in tri + [tri[2], tri[1], tri[0]]:   # both sides: a hole must not show from any angle
			_skin(st, c[1], bind)
			st.add_vertex(inv * (c[0] as Vector3))
	st.set_smooth_group(0)
	return mid


## The source shirt is open at the throat: a knot closes it. Coloured from the tie below.
func _tie_knot(st: SurfaceTool, fitted: PackedVector3Array, uvs: PackedVector2Array, chest: int, inv: Transform3D) -> void:
	var tie := 0
	for v in fitted.size():
		if fitted[v].z > SPINE_Z and fitted[v].distance_to(Vector3(0, 1.4, 0.16)) < fitted[tie].distance_to(Vector3(0, 1.4, 0.16)):
			tie = v
	var c := []
	for r in [[1.5, 0.024, 0.15], [1.5, 0.024, 0.18], [1.445, 0.014, 0.216], [1.445, 0.014, 0.19]]:
		c.append(Vector3(-r[1], r[0], r[2]))
		c.append(Vector3(r[1], r[0], r[2]))
	st.set_bones(PackedInt32Array([chest, 0, 0, 0]))
	st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
	st.set_uv(uvs[tie])
	st.set_smooth_group(-1)
	var mid := Vector3(0, 1.47, 0.18)
	for f in [[2, 3, 5, 4], [0, 1, 3, 2], [4, 5, 7, 6], [0, 2, 4, 6], [1, 3, 5, 7]]:
		for t in [[f[0], f[1], f[2]], [f[0], f[2], f[3]]]:
			var tri := [c[t[0]], c[t[1]], c[t[2]]]
			if ((tri[2] - tri[0]) as Vector3).cross(tri[1] - tri[0]).dot(tri[0] - mid) < 0.0:
				tri.reverse()
			for p in tri:
				st.add_vertex(inv * (p as Vector3))
	st.set_smooth_group(0)


## A hood lying on the shoulders, thin where it meets the zip. Cut from the jacket's back.
func _hood(st: SurfaceTool, chest: int, inv: Transform3D) -> void:
	st.set_bones(PackedInt32Array([chest, 0, 0, 0]))
	st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
	for i in 10:
		for k in 6:
			for c in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]:
				var a := deg_to_rad(lerpf(-150.0, 150.0, (i + c[0]) / 10.0))
				var b: float = TAU * (k + c[1]) / 6.0
				var nape := cos(a * 0.55)
				var dir := Vector3(sin(a), 0, -cos(a))
				var r := lerpf(0.012, 0.044, nape)
				var p := Vector3(dir.x * 0.105, 1.475 + 0.03 * nape, SPINE_Z + dir.z * 0.095)
				p += dir * cos(b) * r + Vector3(0, sin(b) * r * 1.1, 0)
				st.set_uv(Vector2(lerpf(0.52, 0.68, (i + c[0]) / 10.0), lerpf(0.34, 0.52, (k + c[1]) / 6.0)))
				st.add_vertex(inv * p)


## One bald head for everybody, in CharacterLook's head units, unwrapped onto its
## face atlas (front half planar, sides and back cylindrical).
func _bake_head() -> void:
	var scene := (load("res://m/%s.fbx" % HEAD) as PackedScene).instantiate()
	var skel := CharacterLook._find_skeleton(scene)
	var mi := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	var to_model := CharacterLook._xform_to(skel, scene)
	var pos := []
	var head_w := PackedFloat32Array()
	var origin: Vector3 = to_model * skel.get_bone_global_rest(skel.find_bone("mixamorig_Head")).origin
	for v in verts.size():
		var p := Vector3.ZERO
		var hw := 0.0
		for j in per:
			var i := bones[v * per + j]
			var b := skel.find_bone(mi.skin.get_bind_name(i))
			b = b if b >= 0 else mi.skin.get_bind_bone(i)
			p += (to_model * skel.get_bone_global_rest(b) * mi.skin.get_bind_pose(i) * verts[v]) * weights[v * per + j]
			if skel.get_bone_name(b).contains("Head"):
				hw += weights[v * per + j]
		pos.append(p - origin)
		head_w.append(hw)
	var is_head := _head_islands(idx, head_w)
	var back := INF
	var front := -INF
	for v in pos.size():
		if is_head[v] and pos[v].y > HEAD_EYE:
			back = minf(back, pos[v].z)
			front = maxf(front, pos[v].z)
	for v in pos.size():
		var p: Vector3 = pos[v]
		pos[v] = Vector3(p.x, p.y - HEAD_EYE, p.z - lerpf(back, front, 0.52)) / HEAD_D
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := {}
	for t in range(0, idx.size(), 3):
		if not is_head[idx[t]]:
			continue
		var tri := [pos[idx[t]], pos[idx[t + 1]], pos[idx[t + 2]]]
		_head_tri(st, tri)
		for k in 3:
			var a := (tri[k] as Vector3).snapped(Vector3.ONE * 0.003)
			var b := (tri[(k + 1) % 3] as Vector3).snapped(Vector3.ONE * 0.003)
			if edges.has([b, a]):
				edges.erase([b, a])
			else:
				edges[[a, b]] = true
	# Run the neck on down inside the body's, so no gap opens when the head turns.
	var neck := Vector3.ZERO
	var count := 0
	for e in edges:
		if e[0].y < -0.5 and e[1].y < -0.5:
			neck += e[0]
			count += 1
			var lo := []
			for p in e:
				lo.append(Vector3(p.x * 0.9, p.y - 1.0, p.z * 0.9 - 0.25))
			_head_tri(st, [e[1], e[0], lo[0]])
			_head_tri(st, [e[1], lo[0], lo[1]])
	st.generate_normals()
	st.index()
	var mesh := st.commit()
	mesh.set_meta("neck", neck / count)
	print("head neck ring ", neck / count, " edges ", count)
	ResourceSaver.save(mesh, LOOKS + "head_pack.res", ResourceSaver.FLAG_COMPRESS)
	print("head: ", mesh.get_aabb(), " ", mesh.surface_get_array_index_len(0) / 3, " triangles")
	for ring in CharacterLook.PROFILE:   # how far the hair shells are from this skull
		var w := 0.0
		var f := -INF
		var b := INF
		for v in pos.size():
			if is_head[v] and absf(pos[v].y - ring[0]) < 0.12:
				w = maxf(w, absf(pos[v].x))
				f = maxf(f, pos[v].z)
				b = minf(b, pos[v].z)
		print("  y %.2f  hair fits %.2f %.2f %.2f  skull %.2f %.2f %.2f" % [ring[0], ring[1], ring[2], ring[3], w, f, -b])
	scene.free()


func _head_tri(st: SurfaceTool, tri: Array) -> void:
	var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
	var mid_deg := rad_to_deg(atan2(mid.x, mid.z))
	for p: Vector3 in tri:
		var v := clampf((CharacterLook.FRONT_TOP - p.y) / (CharacterLook.FRONT_TOP - CharacterLook.FRONT_BOTTOM), 0.005, 0.995)
		# Beyond +-0.62 the photos show background.
		var u := (clampf(p.x, -0.62, 0.62) + CharacterLook.FRONT_X) / (4.0 * CharacterLook.FRONT_X)
		if absf(mid_deg) > 58.0:
			var deg := mid_deg + wrapf(rad_to_deg(atan2(p.x, p.z)) - mid_deg, -180.0, 180.0)
			# The painted ear sits at 89 degrees, this skull's further back.
			var turn := absf(deg)
			turn = remap(turn, 58.0, EAR_DEG, 58.0, 89.0) if turn < EAR_DEG else remap(turn, EAR_DEG, 180.0, 89.0, 180.0)
			deg = turn * signf(deg)
			u = 0.5 + clampf((deg + 180.0) / 360.0, 0.004, 0.996) * 0.5
		st.set_uv(Vector2(u, v))
		st.add_vertex(p)


func _short(bone: String) -> String:
	return bone.trim_prefix("mixamorig_").trim_prefix("mixamorig:")


## Pack bone -> [game bone, transform from the pack's pose to the game's bind pose].
func _bone_maps(j: Dictionary, floor_y: float, width: float, depth: float) -> Dictionary:
	var mid: Vector3 = j["Hips"]
	var s := NECK_Y / ((j["Neck"] as Vector3).y - floor_y)
	# The pack leans its spine back a little; the game's is upright.
	var lean := ((j["Neck"] as Vector3).z - mid.z) / ((j["Neck"] as Vector3).y - mid.y)
	var shear := Basis(Vector3(s * width, 0, 0), Vector3(0, s, -lean * s * depth), Vector3(0, 0, s * depth))
	var torso := Transform3D(shear, Vector3.ZERO)
	torso.origin = Vector3(0, NECK_Y, SPINE_Z) - shear * (j["Neck"] as Vector3)
	var out := {"Hips": ["Hips", torso], "Spine": ["Abdomen", torso], "Spine1": ["Torso", torso],
		"Spine2": ["Chest", torso], "Neck": ["Neck", torso], "Head": ["Neck", torso], "HeadTop_End": ["Neck", torso]}
	for side in ["Left", "Right"]:
		var x := 1.0 if side == "Left" else -1.0
		var e := ".L" if side == "Left" else ".R"
		var shoulder := Vector3(0.153 * x, 1.43, 0.06)
		var elbow := Vector3(0.334 * x, 1.43, 0.058)
		var wrist := Vector3((0.334 + FOREARM) * x, 1.43, 0.087)
		var hip := Vector3(0.105 * x, 0.955, SPINE_Z)
		var knee := Vector3(0.121 * x, 0.53, 0.08)
		var ankle: Vector3 = Vector3(0.121 * x, ((j[side + "Foot"] as Vector3).y - floor_y) * s, 0.035)
		out[side + "Shoulder"] = ["Shoulder" + e, torso]
		out[side + "Arm"] = ["UpperArm" + e, _segment(j[side + "Arm"], j[side + "ForeArm"], shoulder, elbow, s)]
		out[side + "ForeArm"] = ["LowerArm" + e, _segment(j[side + "ForeArm"], j[side + "Hand"], elbow, wrist, s)]
		var hand_dir: Vector3 = ((j.get(side + "HandMiddle1", j[side + "HandIndex1"]) as Vector3) - j[side + "Hand"]).normalized()
		var hand := _segment(j[side + "Hand"], (j[side + "Hand"] as Vector3) + hand_dir, wrist, wrist + Vector3(s * x, 0, 0), s)
		out[side + "UpLeg"] = ["UpperLeg" + e, _segment(j[side + "UpLeg"], j[side + "Leg"], hip, knee, s)]
		out[side + "Leg"] = ["LowerLeg" + e, _segment(j[side + "Leg"], j[side + "Foot"], knee, ankle, s)]
		var foot := Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)
		foot.origin = ankle - foot.basis * (j[side + "Foot"] as Vector3)
		for n in j:
			if n.begins_with(side + "Hand"):
				out[n] = ["Wrist" + e, hand]
			elif n.begins_with(side + "Foot") or n.begins_with(side + "Toe"):
				out[n] = ["Foot" + e, foot]
	return out


## Turns bone a->b onto c->d, stretched along its length and scaled by `s` across.
func _segment(a: Vector3, b: Vector3, c: Vector3, d: Vector3, s: float) -> Transform3D:
	var from := (b - a).normalized()
	var stretch := c.distance_to(d) / a.distance_to(b) / s - 1.0
	var along := Basis(Vector3.RIGHT + from * from.x * stretch, Vector3.UP + from * from.y * stretch,
		Vector3.BACK + from * from.z * stretch)
	var m := Basis(Quaternion(from, (d - c).normalized())) * along * s
	return Transform3D(m, c - m * a)
