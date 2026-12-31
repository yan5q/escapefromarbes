extends RefCounted
class_name CharacterLook

## PS1 / San Andreas-style "real people" NPCs.
## Keeps the Quaternius skeleton + animations, but hides its meshes: the clothed
## body is scripts/psx_body.gd (texture: tools/make_body_textures.py) and the
## low-poly head (~300 tris) is textured with a face baked from a photo
## (tools/make_head_textures.py), plus hair / cap.
##
## Head units ("D"): 1 D = eye line -> chin, eye centre at the origin, +Y up,
## +Z = face forward. The texture layout must match make_head_textures.py.

const SHADER := "res://shaders/character_lowpoly.gdshader"
const PSX_BODY := preload("res://scripts/psx_body.gd")
const LOOK_DIR := "res://assets/characters/looks/"

const SEG := 12 ## Segments around the head (30 deg each).
const FRONT_MAX_DEG := 60.0 ## Quads fully inside this get the planar photo UVs.
const FRONT_X := 1.3
const FRONT_TOP := 1.0
const FRONT_BOTTOM := -1.6
const NECK_Y := -1.55
const CROWN_Y := 1.0

## Head profile rings: [y, half-width, front depth, back depth] in D.
const PROFILE := [
	[-1.75, 0.47, 0.42, 0.5], # tucked into the collar
	[-1.3, 0.45, 0.4, 0.52],
	[-1.0, 0.34, 0.66, 0.52], # chin
	[-0.9, 0.44, 0.76, 0.6],
	[-0.6, 0.59, 0.82, 0.76], # jaw corner
	[-0.42, 0.65, 0.84, 0.84],
	[0.0, 0.70, 0.79, 0.9],
	[0.4, 0.70, 0.82, 0.92],
	[0.74, 0.60, 0.69, 0.84],
	[0.94, 0.36, 0.42, 0.56],
]
const NOSE_RING := 5
const NOSE_Z := 1.08


static func has_look(look_id: String) -> bool:
	return _looks().has(look_id)


## outfit: see psx_body.gd; the colours are in make_body_textures.py.
static func _looks() -> Dictionary:
	return {
		# Open black windbreaker with a hood over a black tee, black trousers.
		"petr": {
			"outfit": {"sleeve": 0.565, "leg": 0.075, "hem": 0.86, "width": 1.05, "baggy": 1.04, "collar": "hood", "watch": false},
			"hair": "propeller_cap",
			"hair_color": Color8(78, 56, 40),
			"head_scale": 0.94,
		},
		# Navy waistcoat, white shirt with rolled-up sleeves, lanyard.
		"patrik": {
			"outfit": {"sleeve": 0.37, "leg": 0.075, "hem": 0.89, "width": 0.98, "baggy": 1.0, "collar": "shirt", "watch": true},
			"hair": "wavy",
			"hair_color": Color8(116, 88, 56),
			"head_scale": 0.8,
		},
		# "That's what she said" tee, black shorts, slides, silver watch.
		"mario": {
			"outfit": {"sleeve": 0.31, "leg": 0.53, "hem": 0.86, "width": 1.04, "baggy": 1.2, "collar": "", "watch": true},
			"hair": "curly_top",
			"hair_color": Color8(66, 44, 30),
			"head_scale": 0.86,
		},
		# Black three-piece suit, red tie.
		"mr_t": {
			"outfit": {"sleeve": 0.55, "leg": 0.075, "hem": 0.83, "width": 1.1, "baggy": 1.04, "collar": "shirt", "watch": false},
			"hair": "slick",
			"hair_color": Color8(26, 21, 20),
			"head_scale": 0.93,
		},
		# On his way to the shower: grey tee, red shorts, a towel round the neck, bare feet.
		"honza": {
			"outfit": {"sleeve": 0.31, "leg": 0.51, "hem": 0.86, "width": 1.1, "baggy": 1.06, "collar": "towel", "watch": false},
			"hair": "curly_top",
			"hair_color": Color8(122, 88, 48),
			"head_scale": 0.88,
		},
		# Blue suit, grey waistcoat, red tie; ears that stand out, a ring in the right one.
		"martin": {
			"outfit": {"sleeve": 0.55, "leg": 0.075, "hem": 0.83, "width": 0.98, "baggy": 1.0, "collar": "shirt", "watch": false},
			"hair": "mop",
			"hair_color": Color8(88, 62, 44),
			"head_scale": 0.86,
			"ears": 1.75,
		},
		# Pickle from IT: a big belly in a blue hoodie, brown curls, a beard and three chins.
		"it_admin": {
			"outfit": {"sleeve": 0.5, "leg": 0.075, "hem": 0.84, "width": 1.42, "belly": 0.29, "baggy": 1.8, "collar": "hood", "watch": false},
			"hair": "curly_top",
			"hair_color": Color8(84, 54, 34),
			"head_scale": 1.02,
			"chins": 3,
			"face_width": 1.16,
			"skin": Color8(182, 128, 108),
		},
		# Old: a blue jacket over a white shirt, yellow trousers, a grey crop.
		"sablik": {
			"outfit": {"sleeve": 0.55, "leg": 0.075, "hem": 0.83, "width": 0.98, "baggy": 1.0, "collar": "shirt", "watch": false},
			"hair": "slick",
			"hair_color": Color8(150, 150, 148),
			"head_scale": 0.92,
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
		else:
			mi.mesh = null   # not just hidden: the sit / sleep poses switch legs and feet back on
	if skel != null and old_head != null:
		var body := MeshInstance3D.new()
		body.name = "LookBody"
		# The better bodies come from a pack that must not be re-uploaded, so a fresh
		# clone has none (tools/make_bodies.gd) and falls back to our own.
		var kit := "_pack" if ResourceLoader.exists(LOOK_DIR + look_id + "_pack.res") else "_body"
		body.mesh = load(LOOK_DIR + look_id + "_pack.res") if kit == "_pack" \
			else PSX_BODY.build(old_head.skin, _xform_to(skel, model_root), cfg["outfit"])
		body.skin = old_head.skin
		var body_mat := _make_mat(shader, Color.WHITE, load(LOOK_DIR + look_id + kit + ".png"))
		body_mat.set_shader_parameter("vertex_jitter", 0.6)   # PS1 wobble
		body_mat.set_shader_parameter("roughness", 0.95)
		body.material_override = body_mat
		out.append(body_mat)
		skel.add_child(body)
		body.skeleton = NodePath("..")
		_build_head(model_root, skel, old_head, look_id, cfg, shader, out, body.mesh.get_meta("neck", Vector3.ZERO))
	model_root.set_meta("look_mats", out)
	return out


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
		look_id: String, cfg: Dictionary, shader: Shader, out: Array[ShaderMaterial], neck: Vector3) -> void:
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
		Vector3(center.x, lo.y - (NECK_Y + 0.55) * d, center.z))
	# Pack bodies end in a neck ring: stand the head's own ring on it.
	var bind := skel.get_bone_global_rest(bone).affine_inverse()
	var face_mesh: Mesh = _head_mesh() if neck == Vector3.ZERO else load(LOOK_DIR + "head_pack.res")
	if neck != Vector3.ZERO:
		head_root.origin = neck - (face_mesh.get_meta("neck") as Vector3) * d
		for i in old_head.skin.get_bind_count():   # the rest pose is not the bind pose
			if old_head.skin.get_bind_name(i) == &"Head":
				bind = old_head.skin.get_bind_pose(i)

	var attach := BoneAttachment3D.new()
	attach.name = "LookHeadMount"
	attach.bone_name = "Head"
	skel.add_child(attach)
	var holder := Node3D.new()
	holder.name = "LookHead"
	holder.transform = bind * skel_xf.affine_inverse() * head_root * Transform3D(Basis.from_scale(Vector3(float(cfg.get("face_width", 1.0)), 1, 1)), Vector3.ZERO)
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
	_add_mesh(holder, "LookFace", face_mesh, head_mat)

	if cfg.has("ears"):
		var ears := SurfaceTool.new()
		ears.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1.0, 1.0]:
			_ear(ears, side, float(cfg["ears"]))
		_add_mesh(holder, "LookEars", ears.commit(), head_mat)
		var ring := BoxMesh.new()
		ring.size = Vector3(0.035, 0.12, 0.05)
		var silver := _make_mat(shader, Color(0.75, 0.76, 0.8))
		out.append(silver)
		_add_mesh(holder, "LookEarring", ring, silver)
		holder.get_node("LookEarring").position = Vector3(-0.71, -0.58, 0.0)

	if cfg.has("chins"):      # fat rolls under the jaw, each rounder and further out than the last
		var skin := _make_mat(shader, cfg["skin"])
		skin.set_shader_parameter("roughness", 0.6)
		out.append(skin)
		for i in int(cfg["chins"]):
			var roll := SphereMesh.new()
			roll.radius = 1.0
			roll.height = 2.0
			roll.radial_segments = 20
			roll.rings = 12
			var chin := "LookChin%d" % i
			_add_mesh(holder, chin, roll, skin)
			var it := holder.get_node(chin) as Node3D
			it.position = Vector3(0.0, -0.98 - 0.23 * i, 0.4 + 0.07 * i)
			it.scale = Vector3(0.46 + 0.1 * i, 0.2 + 0.03 * i, 0.44 + 0.06 * i)

	var hair_mat := _make_mat(shader, Color(1, 1, 1, 1),
		null if cfg["hair"] == "propeller_cap" else load(LOOK_DIR + "hair_strands.png"), true)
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
		"wavy":
			# Chin-length waves, parted in the middle, forehead showing (Patrik).
			_add_mesh(holder, "LookHair", _hair_mesh(cfg["hair_color"], rng,
				{"front": 0.62, "side": -0.4, "back": -1.0}, 0.2, 0.09, 0.14, 90, 0.26), hair_mat)
		"curly_top":
			# Short back and sides, a mop of curls on top (Mario).
			_add_mesh(holder, "LookHair", _hair_mesh(cfg["hair_color"], rng,
				{"front": 0.55, "side": 0.12, "back": -0.6}, 0.06, 0.02, 0.1, 80, 0.17, 3), hair_mat)
		"mop":
			# Thick and tousled, a fringe over the forehead, ears free (Martin).
			_add_mesh(holder, "LookHair", _hair_mesh(cfg["hair_color"], rng,
				{"front": 0.45, "side": 0.16, "back": -0.62}, 0.13, 0.04, 0.12, 70, 0.2), hair_mat)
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
	# Slightly squared off: PS1 heads are blocks, not balls.
	var s := signf(sin(theta)) * pow(absf(sin(theta)), 0.85)
	var c := signf(cos(theta)) * pow(absf(cos(theta)), 0.85)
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
			var vv := minf((FRONT_TOP - p.y) / (FRONT_TOP - FRONT_BOTTOM), 0.995)
			var uv: Vector2
			if front:
				uv = Vector2((p.x + FRONT_X) / (2.0 * FRONT_X) * 0.5, vv)
			else:
				uv = Vector2(0.5 + clampf((deg + 180.0) / 360.0, 0.004, 0.996) * 0.5, vv)
			st.set_normal(n)
			st.set_uv(uv)
			st.add_vertex(p)
	for side in [1.0, -1.0]:
		_ear(st, side)
	return st.commit()


## A wedge standing off the head, textured with the ear painted on the side.
## `big`: how far it stands off the head, and how tall, against an ordinary one.
static func _ear(st: SurfaceTool, side: float, big := 1.0) -> void:
	var p := [Vector3(0.68, 0.1, 0.06), Vector3(0.65, -0.36, 0.06), Vector3(0.76, -0.3, -0.1),
		Vector3(0.83, 0.12, -0.12), Vector3(0.66, 0.08, -0.2), Vector3(0.62, -0.32, -0.16)]
	for f in [[0, 1, 2], [0, 2, 3], [3, 2, 5], [3, 5, 4], [0, 3, 4], [1, 5, 2]]:
		var q := []
		for i in f:
			var e: Vector3 = p[i]
			if big > 1.0:
				e = Vector3(0.64 + (e.x - 0.64) * big * 1.35, -0.12 + (e.y + 0.12) * lerpf(1.0, big, 0.6), e.z)
			q.append(e * Vector3(side, 1, 1))
		var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
		if n.dot(q[0] - Vector3(0.6 * side, -0.1, -0.06)) < 0.0:
			q.reverse()
			n = -n
		for v in q:
			var deg: float = side * (89.0 + (v.z + 0.03) * 60.0)
			st.set_normal(n)
			st.set_uv(Vector2(0.75 + deg / 720.0, (FRONT_TOP - v.y) / (FRONT_TOP - FRONT_BOTTOM)))
			st.add_vertex(v)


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
			low = lerpf(float(hairline["front"]), float(hairline["side"]), smoothstep(35.0, 85.0, a))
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
	return (base * rng.randf_range(0.75, 1.3)).srgb_to_linear()


## Triangle facing outward for the winding used by the head (a, below, below-next).
static func _tri(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color,
		c: Vector3, cc: Color) -> void:
	# Strand texture wrapped around the head; unwrapped per triangle at the nape.
	var u0 := atan2(a.x, a.z)
	for v in [[a, ca], [b, cb], [c, cc]]:
		var p: Vector3 = v[0]
		var u := u0 + angle_difference(u0, atan2(p.x, p.z))
		st.set_uv(Vector2(u / TAU * 6.0, -p.y))
		st.set_color(v[1])
		st.add_vertex(p)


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
	var strap := Color8(34, 62, 150).srgb_to_linear()
	var buckle := _surface_point(0.42, PI) + Vector3(0, 0, -0.1)
	_box(st, buckle, Vector3(0.2, 0.26, 0.06), Color8(20, 24, 40))
	for k in SEG:
		var k2 := (k + 1) % SEG
		var c := _cap_panel_color(wrapf(_seg_deg(k) + 180.0 / SEG + 180.0, -180.0, 180.0)).srgb_to_linear()
		for j in ys.size() - 1:
			var cj := strap if j == 0 and absf(wrapf(_seg_deg(k) + 180.0 / SEG + 180.0, -180.0, 180.0)) < 35.0 else c
			_tri(st, grid[k][j], cj, grid[k][j + 1], cj, grid[k2][j + 1], cj)
			_tri(st, grid[k][j], cj, grid[k2][j + 1], cj, grid[k2][j], cj)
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
		var reach := 1.0 * cos(deg_to_rad(deg) * 0.9)
		inner.append(p_in)
		outer.append(p_in + Vector3(outward.x * reach * 0.45, -0.14, outward.z * reach))
	for i in arc:
		var top_c := _cap_panel_color(180.0).srgb_to_linear()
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
