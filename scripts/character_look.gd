extends RefCounted
class_name CharacterLook

## PS1 / San Andreas-style "real people" NPCs.
## Keeps the Quaternius body (skeleton + animations), recolours it per character,
## hides its cartoon head and bolts on a low-poly head (~300 tris) textured with
## a face baked from a photo (tools/make_head_textures.py), plus hair / cap.
##
## Head units ("D"): 1 D = eye line -> chin, eye centre at the origin, +Y up,
## +Z = face forward. The texture layout must match make_head_textures.py.

const SHADER := "res://shaders/character_lowpoly.gdshader"
const LOOK_DIR := "res://assets/characters/looks/"

const SEG := 16 ## Segments around the head (22.5 deg each).
const FRONT_MAX_DEG := 67.5 ## Quads fully inside this get the planar photo UVs.
const FRONT_X := 1.3
const FRONT_TOP := 1.0
const FRONT_BOTTOM := -1.6
const NECK_Y := -1.55
const CROWN_Y := 1.0

## Head profile rings: [y, half-width, front depth, back depth] in D.
const PROFILE := [
	[-1.9, 0.5, 0.5, 0.54], # tucked into the collar, hides the body's neck stub
	[-1.55, 0.5, 0.5, 0.54],
	[-1.05, 0.45, 0.45, 0.52],
	[-0.96, 0.44, 0.76, 0.58],
	[-0.55, 0.56, 0.86, 0.78],
	[-0.22, 0.62, 0.90, 0.84],
	[0.05, 0.64, 0.82, 0.88],
	[0.38, 0.63, 0.84, 0.92],
	[0.72, 0.55, 0.70, 0.86],
	[0.93, 0.34, 0.42, 0.58],
]
const NOSE_RING := 5
const NOSE_Z := 1.06


static func has_look(look_id: String) -> bool:
	return _looks().has(look_id)


static func _looks() -> Dictionary:
	return {
		"petr": {
			"skin": Color8(226, 172, 156),
			"body": {
				"LightBrown": Color8(24, 24, 27), # tee -> black
				"LightBlue": Color8(44, 48, 60), # jeans
				"White": Color8(214, 214, 208), # sneaker
				"Red_Dark": Color8(30, 30, 34), # sneaker trim
			},
			"hair": "propeller_cap",
			"hair_color": Color8(78, 56, 40),
			"head_scale": 0.94,
		},
		"patrik": {
			"skin": Color8(168, 120, 104),
			"body": {
				"Suit": Color8(20, 20, 23), # black waistcoat + trousers
				"White": Color8(226, 226, 222), # white shirt
				"Tie": Color8(120, 122, 128), # grey tie
				"Black": Color8(40, 30, 26), # shoes
				"Sleeve": Color8(226, 226, 222), # jacket sleeves -> shirt sleeves
			},
			# Waistcoat: re-skin the jacket's arm triangles as shirt sleeves.
			"sleeves_from": "Suit",
			"hair": "curly",
			"hair_color": Color8(92, 62, 36),
			"head_scale": 0.8,
		},
		"mario": {
			"skin": Color8(196, 146, 122),
			"body": {
				"LightBrown": Color8(16, 16, 18), # black tee
				"LightBlue": Color8(22, 22, 24), # black shorts
				"Shin": Color8(196, 146, 122), # bare legs under the shorts
				"White": Color8(200, 200, 196), # grey slides
				"Red_Dark": Color8(176, 176, 172),
			},
			"shorts_from": "LightBlue",
			"hair": "curly_top",
			"hair_color": Color8(38, 20, 8),
			"head_scale": 0.86,
		},
		"mr_t": {
			"skin": Color8(213, 173, 150),
			"body": {
				"Suit": Color8(38, 38, 44), # charcoal suit
				"White": Color8(222, 220, 214), # shirt
				"Tie": Color8(120, 18, 26), # burgundy tie
				"Black": Color8(18, 16, 16), # oxfords
			},
			"hair": "slick",
			"hair_color": Color8(34, 28, 26),
			"head_scale": 0.93,
		},
	}


## Applies the look once; returns every material created (for tint FX).
static func apply(model_root: Node3D, look_id: String) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var looks := _looks()
	if model_root == null or not looks.has(look_id):
		return out
	if model_root.has_meta("look_mats"):
		for m in model_root.get_meta("look_mats"):
			out.append(m)
		return out
	var cfg: Dictionary = looks[look_id]
	var shader := load(SHADER) as Shader
	var skel := _find_skeleton(model_root)
	var old_head: MeshInstance3D = null
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model_root, meshes)
	for mi in meshes:
		if String(mi.name).ends_with("_Head"):
			old_head = mi
			mi.visible = false
			continue
		if cfg.has("sleeves_from"):
			_split_sleeves(mi, str(cfg["sleeves_from"]))
		if cfg.has("shorts_from"):
			# Trousers cut at the knee: shin triangles become a bare-leg surface.
			_split_sleeves(mi, str(cfg["shorts_from"]), ["LowerLeg", "Foot"], "Shin")
		if skel != null:
			_slim(mi, skel)
		_recolor_body(mi, cfg, shader, out)
	if skel != null and old_head != null:
		_build_head(model_root, skel, old_head, look_id, cfg, shader, out)
	model_root.set_meta("look_mats", out)
	return out


# --- Body ---------------------------------------------------------------------

static func _recolor_body(mi: MeshInstance3D, cfg: Dictionary, shader: Shader,
		out: Array[ShaderMaterial]) -> void:
	if mi.mesh == null:
		return
	var body: Dictionary = cfg["body"]
	for si in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(si)
		var mname := src.resource_name if src else ""
		var col: Color = Color8(60, 60, 64)
		if mname.begins_with("Skin"):
			col = cfg["skin"]
			if mname == "Skin_Darker":
				col = col.darkened(0.12)
		elif body.has("%s:%s" % [String(mi.name).get_slice("_", 1), mname]):
			col = body["%s:%s" % [String(mi.name).get_slice("_", 1), mname]]   # per-mesh, e.g. "Feet:Black"
		elif body.has(mname):
			col = body[mname]
		var mat := _make_mat(shader, col)
		mi.set_surface_override_material(si, mat)
		out.append(mat)


## Splits triangles of `mat_name` that are mostly weighted to arm bones into a
## separate "Sleeve" surface (same vertex data, partitioned index buffer).
static func _split_sleeves(mi: MeshInstance3D, mat_name: String,
		hints: Array = ["Arm", "Wrist"], new_name: String = "Sleeve") -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mi.skin == null:
		return
	var target := -1
	for si in mesh.get_surface_count():
		var m := mesh.surface_get_material(si)
		if m and m.resource_name == mat_name:
			target = si
	if target < 0:
		return
	var arrays := mesh.surface_get_arrays(target)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var vcount: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	if bones.is_empty() or indices.is_empty() or vcount == 0:
		return
	var per := bones.size() / vcount
	var arm_bind := {}
	for b in mi.skin.get_bind_count():
		var bname := String(mi.skin.get_bind_name(b))
		if bname == "":
			var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
			if skel:
				bname = skel.get_bone_name(mi.skin.get_bind_bone(b))
		for h in hints:
			if str(h) in bname:
				arm_bind[b] = true
	var arm_w := PackedFloat32Array()
	arm_w.resize(vcount)
	for v in vcount:
		var w := 0.0
		for j in per:
			if arm_bind.has(bones[v * per + j]):
				w += weights[v * per + j]
		arm_w[v] = w
	var body_idx := PackedInt32Array()
	var sleeve_idx := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		var a := indices[t]
		var b := indices[t + 1]
		var c := indices[t + 2]
		var dst := sleeve_idx if (arm_w[a] + arm_w[b] + arm_w[c]) / 3.0 > 0.5 else body_idx
		dst.append(a)
		dst.append(b)
		dst.append(c)
	if sleeve_idx.is_empty():
		return
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var fmt := mesh.surface_get_format(si)
		var mat := mesh.surface_get_material(si)
		if si == target:
			arr[Mesh.ARRAY_INDEX] = body_idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
		out.surface_set_material(out.get_surface_count() - 1, mat)
		if si == target:
			var sarr := arr.duplicate()
			sarr[Mesh.ARRAY_INDEX] = sleeve_idx
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sarr, [], {}, fmt)
			var sleeve := StandardMaterial3D.new()
			sleeve.resource_name = new_name
			out.surface_set_material(out.get_surface_count() - 1, sleeve)
	mi.mesh = out


## The stock Quaternius outfits are cut very boxy (chunky torso, pillar legs,
## clown shoes) and read as clothes several sizes too big next to the slimmer
## photo heads. Pull every vertex towards its bones' axes in bind pose, so the
## skinning and animations stay intact.
## Radial factor per bone ("point" = shrink towards the joint instead).
const SLIM := {
	"Hips": 0.84, "Abdomen": 0.82, "Torso": 0.82, "Chest": 0.84, "Shoulder": 0.86,
	"UpperArm": 0.8, "LowerArm": 0.82, "UpperLeg": 0.8, "LowerLeg": 0.82,
}
const SLIM_POINT := {"Wrist": 0.88, "Index": 0.88, "Middle": 0.88, "Ring": 0.88, "Pinky": 0.88,
	"Thumb": 0.88, "Foot": 0.8}


static func _slim_rule(bone_name: String) -> Array:
	var base := bone_name.get_slice(".", 0).rstrip("0123456789")
	if SLIM.has(base):
		return ["axis", float(SLIM[base])]
	if SLIM_POINT.has(base):
		return ["point", float(SLIM_POINT[base])]
	return ["none", 1.0]


static func _slim(mi: MeshInstance3D, skel: Skeleton3D) -> void:
	var mesh := mi.mesh as ArrayMesh
	if mesh == null or mi.skin == null:
		return
	# Bone axes in skeleton (= mesh) space, from rest pose.
	var seg_a := {}
	var seg_b := {}
	for b in skel.get_bone_count():
		var o := skel.get_bone_global_rest(b).origin
		var end := o
		var kids := skel.get_bone_children(b)
		var best := -1
		for k in kids:
			var kn := skel.get_bone_name(k)
			# Prefer the limb continuation (not the shoulder / finger branches).
			if best < 0 or kn.begins_with("Lower") or kn.begins_with("Abdomen") or kn.begins_with("Torso") \
					or kn.begins_with("Chest") or kn.begins_with("Neck") or kn.begins_with("Wrist"):
				best = k
		if best >= 0:
			end = skel.get_bone_global_rest(best).origin
		else:
			var parent := skel.get_bone_parent(b)
			var plen := 0.25
			if parent >= 0:
				plen = skel.get_bone_global_rest(parent).origin.distance_to(o)
			end = o + skel.get_bone_global_rest(b).basis.y.normalized() * plen
		seg_a[b] = o
		seg_b[b] = end
	var bind_bone := PackedInt32Array()
	bind_bone.resize(mi.skin.get_bind_count())
	for i in mi.skin.get_bind_count():
		var bn := String(mi.skin.get_bind_name(i))
		bind_bone[i] = skel.find_bone(bn) if bn != "" else mi.skin.get_bind_bone(i)
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(si)
		var fmt := mesh.surface_get_format(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		if not bones.is_empty() and verts.size() > 0:
			var per := bones.size() / verts.size()
			for v in verts.size():
				var p := verts[v]
				var acc := Vector3.ZERO
				var wsum := 0.0
				for j in per:
					var w := weights[v * per + j]
					if w <= 0.0:
						continue
					var bi := bones[v * per + j]
					var bone := bind_bone[bi] if bi < bind_bone.size() else -1
					var q := p
					if bone >= 0:
						var rule := _slim_rule(skel.get_bone_name(bone))
						var a: Vector3 = seg_a[bone]
						var bb: Vector3 = seg_b[bone]
						if rule[0] == "axis":
							var ab := bb - a
							var t := 0.0
							if ab.length_squared() > 1e-8:
								t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
							var c := a + ab * t
							q = c + (p - c) * float(rule[1])
						elif rule[0] == "point":
							var f := float(rule[1])
							q = a + (p - a) * f
							if skel.get_bone_name(bone).begins_with("Foot"):
								q.y = p.y  # keep soles on the ground
					acc += q * w
					wsum += w
				if wsum > 0.0:
					verts[v] = acc / wsum
			arr[Mesh.ARRAY_VERTEX] = verts
		var mat := mesh.surface_get_material(si)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	mi.mesh = out


static func _make_mat(shader: Shader, col: Color, tex: Texture2D = null,
		vcol: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_color", col)
	mat.set_shader_parameter("tint", Color(1, 1, 1, 1))
	if tex:
		mat.set_shader_parameter("albedo_texture", tex)
		mat.set_shader_parameter("use_texture", 1.0)
	mat.set_shader_parameter("use_vertex_color", 1.0 if vcol else 0.0)
	return mat


# --- Head placement -----------------------------------------------------------

static func _build_head(model_root: Node3D, skel: Skeleton3D, old_head: MeshInstance3D,
		look_id: String, cfg: Dictionary, shader: Shader, out: Array[ShaderMaterial]) -> void:
	var bone := skel.find_bone("Head")
	if bone < 0:
		return
	# Bind-pose bounds of the old head's skin, in model-root space.
	var skel_xf := _xform_to(skel, model_root)
	var aabb := _surface_bounds(old_head.mesh, "Skin")
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for i in 8:
		var p: Vector3 = skel_xf * aabb.get_endpoint(i)
		lo = lo.min(p)
		hi = hi.max(p)
	var height := hi.y - lo.y
	var d := height / (CROWN_Y - NECK_Y) * float(cfg.get("head_scale", 1.0))
	var center := (lo + hi) * 0.5
	var head_root := Transform3D(Basis.from_scale(Vector3.ONE * d),
		Vector3(center.x, lo.y - NECK_Y * d, center.z))

	var attach := BoneAttachment3D.new()
	attach.name = "LookHeadMount"
	attach.bone_name = "Head"
	skel.add_child(attach)
	var holder := Node3D.new()
	holder.name = "LookHead"
	holder.transform = skel.get_bone_global_rest(bone).affine_inverse() \
		* skel_xf.affine_inverse() * head_root
	attach.add_child(holder)

	var tex := load(LOOK_DIR + look_id + "_head.png") as Texture2D
	var head_mat := _make_mat(shader, Color(1, 1, 1, 1), tex)
	head_mat.set_shader_parameter("roughness", 0.6)
	out.append(head_mat)
	var blink_path := LOOK_DIR + look_id + "_head_blink.png"
	if ResourceLoader.exists(blink_path):
		var blinker := Node.new()
		blinker.name = "Blinker"
		blinker.set_script(load("res://scripts/blinker.gd"))
		blinker.set("material", head_mat)
		blinker.set("open_tex", tex)
		blinker.set("closed_tex", load(blink_path))
		holder.add_child(blinker)
	_add_mesh(holder, "LookFace", _head_mesh(), head_mat)

	var hair_mat := _make_mat(shader, Color(1, 1, 1, 1), null, true)
	out.append(hair_mat)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(look_id)
	match str(cfg.get("hair", "")):
		"propeller_cap":
			_add_mesh(holder, "LookCap", _cap_mesh(), hair_mat)
			var prop := Node3D.new()
			prop.name = "LookPropeller"
			prop.set_script(load("res://scripts/propeller_spin.gd"))
			prop.position = Vector3(0.0, CROWN_Y + 0.16, -0.04)
			holder.add_child(prop)
			_add_mesh(prop, "LookBlades", _propeller_mesh(), hair_mat)
		"curly":
			_add_mesh(holder, "LookHair", _hair_mesh(cfg["hair_color"], rng,
				{"front": 0.36, "side": -0.3, "back": -0.95}, 0.2, 0.1, 0.18, 110, 0.24), hair_mat)
		"curly_top":
			# Short back and sides, a mop of curls on top (Mario).
			_add_mesh(holder, "LookHair", _hair_mesh(cfg["hair_color"], rng,
				{"front": 0.55, "side": 0.12, "back": -0.6}, 0.06, 0.02, 0.1, 80, 0.17, 3), hair_mat)
		"slick":
			_add_mesh(holder, "LookHair", _hair_mesh(cfg["hair_color"], rng,
				{"front": 0.62, "side": 0.25, "back": -0.5}, 0.07, 0.015, 0.06), hair_mat)


static func _add_mesh(parent: Node3D, mesh_name: String, mesh: Mesh, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)


# --- Head mesh ----------------------------------------------------------------

static func _ring_point(ring: Array, theta: float) -> Vector3:
	var s := sin(theta)
	var c := cos(theta)
	var depth: float = ring[2] if c > 0.0 else ring[3]
	return Vector3(float(ring[1]) * s, float(ring[0]), depth * c)


## Head surface radius at any height / angle (used to wrap hair around it).
static func _surface_point(y: float, theta: float) -> Vector3:
	if y >= float(PROFILE[PROFILE.size() - 1][0]):
		var top: Array = PROFILE[PROFILE.size() - 1]
		var t := clampf((y - float(top[0])) / (CROWN_Y - float(top[0])), 0.0, 1.0)
		var p := _ring_point(top, theta)
		var k := sqrt(maxf(0.0, 1.0 - t * t))
		return Vector3(p.x * k, y, lerpf(p.z * k, -0.08, t))
	for i in PROFILE.size() - 1:
		var a: Array = PROFILE[i]
		var b: Array = PROFILE[i + 1]
		if y <= float(b[0]):
			var t := clampf((y - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
			return _ring_point(a, theta).lerp(_ring_point(b, theta), t)
	return _ring_point(PROFILE[0], theta)


static func _head_mesh() -> ArrayMesh:
	var rings := PROFILE.size()
	var pos: Array = []
	for r in rings:
		var row: Array = []
		for k in SEG:
			var th := TAU * float(k) / float(SEG)
			var p := _ring_point(PROFILE[r], th)
			if r == NOSE_RING and k == 0:
				p.z = NOSE_Z
			row.append(p)
		pos.append(row)
	var crown := Vector3(0.0, CROWN_Y, -0.08)

	# Smooth normals: accumulate face normals per grid vertex.
	var nrm: Array = []
	for r in rings:
		var row: Array = []
		row.resize(SEG)
		row.fill(Vector3.ZERO)
		nrm.append(row)
	var crown_n := Vector3.ZERO
	var tris: Array = [] # [[r,k], [r,k], [r,k]] ; r == rings -> crown
	for r in rings - 1:
		for k in SEG:
			var k2 := (k + 1) % SEG
			tris.append([[r, k], [r + 1, k], [r + 1, k2]])
			tris.append([[r, k], [r + 1, k2], [r, k2]])
	for k in SEG:
		tris.append([[rings - 1, k], [rings, 0], [rings - 1, (k + 1) % SEG]])
	for t in tris:
		var ps: Array = []
		for v in t:
			ps.append(crown if v[0] == rings else pos[v[0]][v[1]])
		var fn: Vector3 = (ps[2] - ps[0]).cross(ps[1] - ps[0])
		for v in t:
			if v[0] == rings:
				crown_n += fn
			else:
				nrm[v[0]][v[1]] += fn

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		var degs: Array = []
		var front := true
		for v in t:
			if v[0] == rings:
				continue
			var d := _seg_deg(v[1])
			degs.append(d)
			if absf(d) > FRONT_MAX_DEG + 0.01:
				front = false
		# Unwrap the back seam so a triangle never spans the whole texture.
		var has_pos := false
		var has_neg := false
		for d in degs:
			if d > 90.0:
				has_pos = true
			if d < -90.0:
				has_neg = true
		var avg := 0.0
		for i in degs.size():
			if has_pos and has_neg and degs[i] < 0.0:
				degs[i] += 360.0
			avg += degs[i]
		avg /= maxf(1.0, float(degs.size()))
		var di := 0
		for v in t:
			var p: Vector3
			var n: Vector3
			var deg: float
			if v[0] == rings:
				p = crown
				n = crown_n.normalized()
				deg = avg
			else:
				p = pos[v[0]][v[1]]
				n = (nrm[v[0]][v[1]] as Vector3).normalized()
				deg = degs[di]
				di += 1
			var vv := (FRONT_TOP - p.y) / (FRONT_TOP - FRONT_BOTTOM)
			var uv: Vector2
			if front:
				uv = Vector2((p.x + FRONT_X) / (2.0 * FRONT_X) * 0.5, vv)
			else:
				uv = Vector2(0.5 + clampf((deg + 180.0) / 360.0, 0.004, 0.996) * 0.5, vv)
			st.set_normal(n)
			st.set_uv(uv)
			st.add_vertex(p)
	return st.commit()


static func _seg_deg(k: int) -> float:
	var d := 360.0 * float(k) / float(SEG)
	return d - 360.0 if d > 180.0 else d


# --- Hair ---------------------------------------------------------------------

## Lumpy shell over the scalp. hairline: front/side/back lower edge (y, in D).
static func _hair_mesh(base: Color, rng: RandomNumberGenerator, hairline: Dictionary,
		thickness: float, noise: float, top_boost: float, tufts: int = 0,
		tuft_size: float = 0.0, tuft_min_row: int = 1) -> ArrayMesh:
	var rows := 6
	var grid: Array = []
	var cols: Array = []
	for k in SEG:
		var th := TAU * float(k) / float(SEG)
		var a := absf(_seg_deg(k))
		var low: float
		if a <= 90.0:
			low = lerpf(float(hairline["front"]), float(hairline["side"]), a / 90.0)
		else:
			low = lerpf(float(hairline["side"]), float(hairline["back"]), smoothstep(90.0, 150.0, a))
		low += rng.randf_range(-0.06, 0.06)
		var col_pts: Array = []
		var col_c: Array = []
		for j in rows:
			var t := float(j) / float(rows - 1)
			var y := lerpf(low, CROWN_Y - 0.04, t)
			var sp := _surface_point(y, th)
			var outward := Vector3(sp.x, 0.0, sp.z).normalized()
			# Bottom row sits on the skin so the shell closes; above it, volume.
			var thick := 0.0 if j == 0 else thickness + top_boost * t * t + rng.randf_range(-noise, noise)
			var p := sp + outward * thick + Vector3(0, thick * 0.6 * t, 0)
			if j == 0:
				p = sp + outward * 0.015
			col_pts.append(p)
			col_c.append(_hair_shade(base, rng))
		grid.append(col_pts)
		cols.append(col_c)
	var top := Vector3(0.0, CROWN_Y + thickness + top_boost * 0.9, -0.05)
	var top_c := _hair_shade(base, rng)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in SEG:
		var k2 := (k + 1) % SEG
		for j in rows - 1:
			_tri(st, grid[k][j], cols[k][j], grid[k][j + 1], cols[k][j + 1], grid[k2][j + 1], cols[k2][j + 1])
			_tri(st, grid[k][j], cols[k][j], grid[k2][j + 1], cols[k2][j + 1], grid[k2][j], cols[k2][j])
		_tri(st, grid[k][rows - 1], cols[k][rows - 1], top, top_c, grid[k2][rows - 1], cols[k2][rows - 1])
	# Curl tufts: little pyramids poking out of the shell -> messy silhouette.
	for i in tufts:
		var k := rng.randi_range(0, SEG - 1)
		var j := rng.randi_range(tuft_min_row, rows - 1)
		var k2 := (k + 1) % SEG
		var j2 := mini(j + 1, rows - 1)
		var w := rng.randf_range(0.2, 0.8)
		var base_p: Vector3 = (grid[k][j] as Vector3).lerp(grid[k2][j], w)
		if j2 != j:
			base_p = base_p.lerp((grid[k][j2] as Vector3).lerp(grid[k2][j2], w), rng.randf())
		var out_dir := Vector3(base_p.x, maxf(0.0, base_p.y - 0.2) * 0.8, base_p.z).normalized()
		var sz := tuft_size * rng.randf_range(0.6, 1.2)
		# Fringe tufts at the front hang down instead of out.
		if j == 1 and absf(_seg_deg(k)) < 60.0:
			out_dir = (out_dir + Vector3(0, -1.2, 0)).normalized()
		# Blunt "curl" blob: square base, square top ring, flat cap.
		var side := out_dir.cross(Vector3.UP)
		if side.length_squared() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized() * sz * 0.6
		var up := out_dir.cross(side).normalized() * sz * 0.6
		var lift := out_dir * sz * 0.7 + Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.02, 0.04), rng.randf_range(-0.04, 0.04))
		var c_top := _hair_shade(base, rng).lightened(0.06)
		var c_base := _hair_shade(base, rng)
		var lo := [base_p - side - up, base_p + side - up, base_p + side + up, base_p - side + up]
		var hi_r := []
		for q in 4:
			hi_r.append(base_p + lift + ((lo[q] as Vector3) - base_p) * 0.55)
		for q in 4:
			var q2 := (q + 1) % 4
			_tri(st, lo[q], c_base, hi_r[q], c_top, hi_r[q2], c_top)
			_tri(st, lo[q], c_base, hi_r[q2], c_top, lo[q2], c_base)
		_tri(st, hi_r[0], c_top, hi_r[3], c_top, hi_r[2], c_top)
		_tri(st, hi_r[0], c_top, hi_r[2], c_top, hi_r[1], c_top)
	st.generate_normals()
	return st.commit()


static func _hair_shade(base: Color, rng: RandomNumberGenerator) -> Color:
	return base.lightened(rng.randf_range(0.0, 0.28)).darkened(rng.randf_range(0.0, 0.3)).srgb_to_linear()


## Triangle facing outward for the winding used by the head (a, below, below-next).
static func _tri(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color,
		c: Vector3, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


# --- Propeller cap (Petr) -----------------------------------------------------

static func _cap_panel_color(deg: float) -> Color:
	var a := absf(deg)
	if a <= 45.0:
		return Color8(236, 198, 38) # yellow front
	if a >= 135.0:
		return Color8(30, 132, 62) # green back
	return Color8(200, 32, 42) if deg > 0.0 else Color8(36, 70, 170) # red L / blue R


static func _cap_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ys := [0.3, 0.55, 0.78, 0.93]
	var grow := [0.07, 0.08, 0.08, 0.08]
	var grid: Array = []
	for k in SEG:
		var th := TAU * float(k) / float(SEG)
		var col_pts: Array = []
		for j in ys.size():
			var sp := _surface_point(float(ys[j]), th)
			var outward := Vector3(sp.x, 0.0, sp.z).normalized()
			col_pts.append(sp + outward * float(grow[j]) + Vector3(0, 0.05 * j, 0))
		grid.append(col_pts)
	var top := Vector3(0.0, CROWN_Y + 0.14, -0.04)
	for k in SEG:
		var k2 := (k + 1) % SEG
		var c := _cap_panel_color(_seg_deg(k) + 11.25).srgb_to_linear()
		for j in ys.size() - 1:
			_tri(st, grid[k][j], c, grid[k][j + 1], c, grid[k2][j + 1], c)
			_tri(st, grid[k][j], c, grid[k2][j + 1], c, grid[k2][j], c)
		_tri(st, grid[k][ys.size() - 1], c, top, c, grid[k2][ys.size() - 1], c)
	# Brim: forward arc at the cap's lower edge, both faces (green underside).
	var arc := 5
	var inner: Array = []
	var outer: Array = []
	for i in arc + 1:
		var deg := lerpf(-70.0, 70.0, float(i) / float(arc))
		var th := deg_to_rad(deg)
		var sp := _surface_point(0.3, th)
		var outward := Vector3(sp.x, 0.0, sp.z).normalized()
		var p_in := sp + outward * 0.07
		var reach := 1.0 * cos(th * 0.9)
		inner.append(p_in)
		outer.append(p_in + Vector3(outward.x * reach * 0.45, -0.14, outward.z * reach))
	for i in arc:
		var deg := lerpf(-70.0, 70.0, (float(i) + 0.5) / float(arc))
		var top_c := _cap_panel_color(deg).srgb_to_linear()
		var under := Color8(24, 104, 50).srgb_to_linear()
		_tri(st, inner[i], top_c, outer[i], top_c, outer[i + 1], top_c)
		_tri(st, inner[i], top_c, outer[i + 1], top_c, inner[i + 1], top_c)
		_tri(st, inner[i], under, outer[i + 1], under, outer[i], under)
		_tri(st, inner[i], under, inner[i + 1], under, outer[i + 1], under)
	st.generate_normals()
	return st.commit()


static func _propeller_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.0, 0), Vector3(0.05, 0.12, 0.05), Color8(236, 198, 38)) # stem
	_box(st, Vector3(0, 0.08, 0), Vector3(0.1, 0.06, 0.1), Color8(236, 198, 38)) # knob
	_box(st, Vector3(0.36, 0.08, 0), Vector3(0.62, 0.02, 0.13), Color8(26, 30, 72)) # blade
	_box(st, Vector3(-0.36, 0.08, 0), Vector3(0.62, 0.02, 0.13), Color8(26, 30, 72)) # blade
	st.generate_normals()
	return st.commit()


static func _box(st: SurfaceTool, c: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var lc := col.srgb_to_linear()
	var v := [
		c + Vector3(-h.x, -h.y, -h.z), c + Vector3(h.x, -h.y, -h.z),
		c + Vector3(h.x, h.y, -h.z), c + Vector3(-h.x, h.y, -h.z),
		c + Vector3(-h.x, -h.y, h.z), c + Vector3(h.x, -h.y, h.z),
		c + Vector3(h.x, h.y, h.z), c + Vector3(-h.x, h.y, h.z),
	]
	# Clockwise seen from outside = front face in Godot.
	var faces := [[4, 7, 6, 5], [1, 2, 3, 0], [0, 3, 7, 4], [5, 6, 2, 1], [3, 2, 6, 7], [0, 4, 5, 1]]
	for f in faces:
		_tri(st, v[f[0]], lc, v[f[1]], lc, v[f[2]], lc)
		_tri(st, v[f[0]], lc, v[f[2]], lc, v[f[3]], lc)


# --- Helpers ------------------------------------------------------------------

static func _surface_bounds(mesh: Mesh, mat_name: String) -> AABB:
	if mesh == null:
		return AABB()
	for si in mesh.get_surface_count():
		var m := mesh.surface_get_material(si)
		if m and m.resource_name == mat_name:
			var verts: PackedVector3Array = mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			var box := AABB(verts[0], Vector3.ZERO)
			for p in verts:
				box = box.expand(p)
			return box
	return mesh.get_aabb()


static func _xform_to(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


static func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null


static func _collect_meshes(n: Node, acc: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		acc.append(n as MeshInstance3D)
	for c in n.get_children():
		_collect_meshes(c, acc)
