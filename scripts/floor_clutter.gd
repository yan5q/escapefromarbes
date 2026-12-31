extends RefCounted
class_name FloorClutter

## Small floor litter scattered with Poisson-disk sampling (Bridson, 2007):
## points keep a minimum spacing, so the mess looks naturally spread rather
## than clumped or grid-like. Points are then thinned with a weight that rises
## towards walls and corners (where junk really collects) and rejected inside
## furniture footprints and door approaches.
##
## Items are tiny low-poly meshes sharing a handful of materials, so the
## StaticBatcher folds a whole room's litter into a few draw calls.

const WALL_IN := 0.095

# Kit per room kind: [item, weight]
const KITS := {
	"generic_room": [["paper_ball", 3.0], ["can", 2.0], ["pen", 1.5], ["sticky", 1.5], ["book", 1.0],
		["cap", 1.5], ["dust", 2.0], ["pizza", 0.4], ["cable_tie", 1.0], ["sock", 0.4]],
	"kitchen": [["can", 3.0], ["cap", 3.0], ["paper_ball", 1.5], ["crumbs", 2.5], ["dust", 1.0]],
	"corridor": [["butt", 2.0], ["paper_ball", 2.5], ["dust", 2.0], ["cap", 1.0], ["leaf", 0.6],
		["can", 1.5], ["flyer", 2.0], ["sticky", 1.0], ["pen", 0.8], ["cable_tie", 0.8], ["pizza", 0.3]],
	"entrance_hall": [["leaf", 3.0], ["butt", 2.0], ["gravel", 3.0], ["flyer", 1.5], ["dust", 1.0]],
	"stairs": [["dust", 2.0], ["butt", 1.0], ["leaf", 0.6]],
	"bathroom": [["dust", 1.0], ["cap", 0.5]],
	"courtyard_exterior": [["leaf", 2.0], ["butt", 2.5], ["gravel", 3.0], ["can", 0.5]],
}
# [min spacing m, keep probability at the wall, keep probability mid-room]
const DENSITY := {
	"generic_room": [0.42, 0.8, 0.08],
	"kitchen": [0.45, 0.7, 0.06],
	"corridor": [0.45, 0.7, 0.07],
	"entrance_hall": [0.55, 0.45, 0.06],
	"stairs": [0.7, 0.3, 0.02],
	"bathroom": [0.7, 0.25, 0.0],
	"courtyard_exterior": [0.5, 0.5, 0.12],
}

static var _mats := {}
static var _meshes := {}


static func scatter(ctx: Dictionary, room: Node3D) -> int:
	var mat_id := str(ctx["mat_id"])
	if not KITS.has(mat_id):
		return 0
	var rect: Rect2 = ctx["rect"]
	if mat_id == "stairs":      # only the landing has a floor: anywhere else it would hang in the well
		var deep := minf(1.35, rect.size.y * 0.22)
		rect = Rect2(rect.position.x, rect.end.y - deep, rect.size.x, deep)
	var rng: RandomNumberGenerator = ctx["rng"]
	var dens: Array = DENSITY[mat_id]
	var inner := rect.grow(-(WALL_IN + 0.06))
	if inner.size.x < 0.4 or inner.size.y < 0.4:
		return 0
	var blockers := _footprints(room, float(ctx["floor_y"]))
	var doors := _door_zones(rect, ctx["openings"])
	var pts := poisson_disk(inner, float(dens[0]), rng)
	var kit: Array = KITS[mat_id]
	var total_w := 0.0
	for k in kit:
		total_w += float(k[1])
	var placed := 0
	for p in pts:
		var edge := minf(minf(p.x - rect.position.x, rect.end.x - p.x), minf(p.y - rect.position.y, rect.end.y - p.y))
		var corner := 0.0
		var ex := minf(p.x - rect.position.x, rect.end.x - p.x)
		var ez := minf(p.y - rect.position.y, rect.end.y - p.y)
		if ex < 0.8 and ez < 0.8:
			corner = 0.15
		var near_wall := 1.0 - smoothstep(0.2, 0.9, edge)
		var keep := lerpf(float(dens[2]), float(dens[1]), near_wall) + corner
		if rng.randf() > keep:
			continue
		if _inside_any(p, blockers) or _inside_any(p, doors):
			continue
		var pick := rng.randf() * total_w
		var item := ""
		for k in kit:
			pick -= float(k[1])
			if pick <= 0.0:
				item = str(k[0])
				break
		_spawn(item, ctx, Vector3(p.x, float(ctx["floor_y"]), p.y), rng, edge)
		placed += 1
	return placed


## Bridson's fast Poisson-disk sampling in a rectangle.
static func poisson_disk(area: Rect2, r: float, rng: RandomNumberGenerator, k: int = 20) -> PackedVector2Array:
	var cell := r / sqrt(2.0)
	var gw := int(ceil(area.size.x / cell))
	var gh := int(ceil(area.size.y / cell))
	var grid := PackedInt32Array()
	grid.resize(gw * gh)
	grid.fill(-1)
	var pts := PackedVector2Array()
	var active: Array[int] = []
	var first := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
	pts.append(first)
	active.append(0)
	grid[_gi(first, area, cell, gw)] = 0
	while not active.is_empty():
		var ai := rng.randi_range(0, active.size() - 1)
		var origin := pts[active[ai]]
		var found := false
		for attempt in k:
			var ang := rng.randf() * TAU
			var dist := r * (1.0 + rng.randf())
			var c := origin + Vector2(cos(ang), sin(ang)) * dist
			if not area.has_point(c):
				continue
			var cx := int((c.x - area.position.x) / cell)
			var cy := int((c.y - area.position.y) / cell)
			var ok := true
			for yy in range(maxi(cy - 2, 0), mini(cy + 3, gh)):
				for xx in range(maxi(cx - 2, 0), mini(cx + 3, gw)):
					var j := grid[yy * gw + xx]
					if j >= 0 and pts[j].distance_squared_to(c) < r * r:
						ok = false
						break
				if not ok:
					break
			if ok:
				pts.append(c)
				active.append(pts.size() - 1)
				grid[cy * gw + cx] = pts.size() - 1
				found = true
				break
		if not found:
			active.remove_at(ai)
	return pts


static func _gi(p: Vector2, area: Rect2, cell: float, gw: int) -> int:
	return int((p.y - area.position.y) / cell) * gw + int((p.x - area.position.x) / cell)


static func _inside_any(p: Vector2, rects: Array) -> bool:
	for r in rects:
		if (r as Rect2).has_point(p):
			return true
	return false


static func _footprints(room: Node3D, floor_y: float, taller := 0.02) -> Array:
	## XZ rects of every collision box / cylinder resting on this floor.
	var out: Array = []
	for cs in room.find_children("*", "CollisionShape3D", true, false):
		var shape := (cs as CollisionShape3D).shape
		var xf := (cs as Node3D).global_transform
		var ext := Vector3.ZERO
		if shape is BoxShape3D:
			ext = (shape as BoxShape3D).size * 0.5
		elif shape is CylinderShape3D:
			var cy := shape as CylinderShape3D
			ext = Vector3(cy.radius, cy.height * 0.5, cy.radius)
		elif shape is CapsuleShape3D:
			var ca := shape as CapsuleShape3D
			ext = Vector3(ca.radius, ca.height * 0.5, ca.radius)
		else:
			continue
		var aabb := xf * AABB(-ext, ext * 2.0)
		# Walls/floor slabs span the room: skip anything not standing on the floor
		# or as large as the room itself.
		if aabb.position.y > floor_y + 0.6 or aabb.end.y < floor_y + taller:
			continue
		if aabb.size.y < 0.05:
			continue
		# Walls: thin and long. Their colliders hug the room edge; litter may too.
		var thin := minf(aabb.size.x, aabb.size.z)
		var long := maxf(aabb.size.x, aabb.size.z)
		if thin < 0.35 and long > 1.2:
			continue
		# Anything nearly as big as the room is structure, not furniture.
		if long > 4.5:
			continue
		var r := Rect2(aabb.position.x, aabb.position.z, aabb.size.x, aabb.size.z).grow(0.12)
		out.append(r)
	return out


static func _door_zones(rect: Rect2, openings: Dictionary) -> Array:
	var out: Array = []
	for side in openings:
		for op in openings[side]:
			if str(op.get("type", "")) == "window":
				continue
			var a0 := float(op["along0"]) - 0.25
			var a1 := float(op["along1"]) + 0.25
			var depth := 1.3
			match str(side):
				"north":
					out.append(Rect2(a0, rect.position.y, a1 - a0, depth))
				"south":
					out.append(Rect2(a0, rect.end.y - depth, a1 - a0, depth))
				"west":
					out.append(Rect2(rect.position.x, a0, depth, a1 - a0))
				"east":
					out.append(Rect2(rect.end.x - depth, a0, depth, a1 - a0))
	return out


# --- Items --------------------------------------------------------------------------

static func _spawn(item: String, ctx: Dictionary, pos: Vector3, rng: RandomNumberGenerator, edge: float) -> void:
	var root: Node3D = ctx["root"]
	var layer: int = ctx["layer"]
	var yaw := rng.randf() * TAU
	match item:
		"paper_ball":
			var s := rng.randf_range(0.045, 0.07)
			_mi(root, layer, _mesh_ball(), _mat("paper", Color(0.86, 0.85, 0.8), 0.9),
				pos + Vector3(0, s * 0.8, 0), Vector3(rng.randf() * TAU, yaw, rng.randf() * TAU), Vector3(s, s * 0.85, s * 1.1))
		"can":
			var cols := [Color(0.72, 0.08, 0.06), Color(0.75, 0.76, 0.78), Color(0.1, 0.25, 0.6), Color(0.15, 0.5, 0.15)]
			var c: Color = cols[rng.randi_range(0, cols.size() - 1)]
			var m := _mat("can_%s" % c.to_html(false), c, 0.35, 0.7)
			if rng.randf() < 0.6:
				# Lying on its side, a bit crushed.
				_mi(root, layer, _mesh_cyl(), m, pos + Vector3(0, 0.032, 0), Vector3(PI * 0.5, yaw, 0),
					Vector3(0.033, 0.12, 0.03))
			else:
				_mi(root, layer, _mesh_cyl(), m, pos + Vector3(0, 0.06, 0), Vector3(0, yaw, 0), Vector3(0.033, 0.12, 0.033))
		"pen":
			var c2: Color = [Color(0.1, 0.2, 0.7), Color(0.05, 0.05, 0.05), Color(0.8, 0.1, 0.1)][rng.randi_range(0, 2)]
			_mi(root, layer, _mesh_box(), _mat("pen_%s" % c2.to_html(false), c2, 0.4), pos + Vector3(0, 0.005, 0),
				Vector3(0, yaw, 0), Vector3(0.14, 0.01, 0.01))
		"sticky":
			var c3: Color = [Color(0.98, 0.9, 0.3), Color(0.98, 0.6, 0.75), Color(0.5, 0.9, 0.95)][rng.randi_range(0, 2)]
			_mi(root, layer, _mesh_box(), _mat("sticky_%s" % c3.to_html(false), c3, 0.9), pos + Vector3(0, 0.002, 0),
				Vector3(0, yaw, 0), Vector3(0.076, 0.002, 0.076))
		"book":
			var c4 := Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.6), rng.randf_range(0.3, 0.6))
			var mb := _mat("book_%d" % int(c4.h * 8.0), Color.from_hsv(floorf(c4.h * 8.0) / 8.0, 0.5, 0.45), 0.7)
			_mi(root, layer, _mesh_box(), mb, pos + Vector3(0, 0.016, 0), Vector3(0, yaw, 0), Vector3(0.16, 0.03, 0.23))
			_mi(root, layer, _mesh_box(), _mat("pages", Color(0.9, 0.88, 0.8), 0.9), pos + Vector3(0, 0.016, 0),
				Vector3(0, yaw, 0), Vector3(0.15, 0.024, 0.225))
		"cap":
			var c5: Color = [Color(0.75, 0.6, 0.15), Color(0.7, 0.7, 0.72), Color(0.7, 0.1, 0.1)][rng.randi_range(0, 2)]
			_mi(root, layer, _mesh_cyl(), _mat("cap_%s" % c5.to_html(false), c5, 0.3, 0.7), pos + Vector3(0, 0.004, 0),
				Vector3(0, yaw, 0), Vector3(0.014, 0.008, 0.014))
		"dust":
			# Dust bunnies hug the walls; mid-room they'd have been swept up.
			if edge > 0.5:
				return
			var s2 := rng.randf_range(0.05, 0.1)
			_mi(root, layer, _mesh_ball(), _mat("dust", Color(0.42, 0.4, 0.38), 1.0, 0.0), pos + Vector3(0, s2 * 0.25, 0),
				Vector3(0, yaw, 0), Vector3(s2, s2 * 0.45, s2 * 0.8))
		"pizza":
			_mi(root, layer, _mesh_box(), _mat("cardboard_p", Color(0.62, 0.48, 0.3), 0.95), pos + Vector3(0, 0.02, 0),
				Vector3(0, yaw, 0), Vector3(0.33, 0.04, 0.33))
			_mi(root, layer, _mesh_box(), _mat("pizza_logo", Color(0.7, 0.12, 0.08), 0.9), pos + Vector3(0, 0.041, 0),
				Vector3(0, yaw, 0), Vector3(0.14, 0.002, 0.1))
		"cable_tie":
			_mi(root, layer, _mesh_box(), _mat("black_plastic", Color(0.06, 0.06, 0.07), 0.5), pos + Vector3(0, 0.003, 0),
				Vector3(0, yaw, 0), Vector3(0.18, 0.004, 0.005))
		"sock":
			var c6: Color = [Color(0.9, 0.9, 0.88), Color(0.1, 0.1, 0.12)][rng.randi_range(0, 1)]
			_mi(root, layer, _mesh_box(), _mat("sock_%s" % c6.to_html(false), c6, 1.0, 0.0), pos + Vector3(0, 0.012, 0),
				Vector3(0, yaw, 0), Vector3(0.09, 0.022, 0.22))
		"butt":
			_mi(root, layer, _mesh_cyl(), _mat("filter", Color(0.85, 0.6, 0.35), 0.9), pos + Vector3(0, 0.004, 0),
				Vector3(PI * 0.5, yaw, 0), Vector3(0.004, 0.022, 0.004))
		"crumbs":
			for i in 4:
				var o := Vector3(rng.randf_range(-0.08, 0.08), 0.004, rng.randf_range(-0.08, 0.08))
				_mi(root, layer, _mesh_box(), _mat("crumb", Color(0.7, 0.55, 0.3), 1.0, 0.0), pos + o,
					Vector3(0, rng.randf() * TAU, 0), Vector3(0.012, 0.008, 0.01))
		"leaf":
			var c7 := Color.from_hsv(rng.randf_range(0.05, 0.12), rng.randf_range(0.5, 0.8), rng.randf_range(0.25, 0.45))
			_mi(root, layer, _mesh_box(), _mat("leaf_%d" % int(c7.h * 40.0), c7, 0.8), pos + Vector3(0, 0.003, 0),
				Vector3(rng.randf_range(-0.2, 0.2), yaw, rng.randf_range(-0.2, 0.2)), Vector3(0.05, 0.003, 0.08))
		"gravel":
			for i in 3:
				var o2 := Vector3(rng.randf_range(-0.15, 0.15), 0.006, rng.randf_range(-0.15, 0.15))
				var g := rng.randf_range(0.01, 0.022)
				_mi(root, layer, _mesh_box(), _mat("gravel", Color(0.32, 0.31, 0.3), 1.0, 0.0), pos + o2,
					Vector3(rng.randf(), rng.randf() * TAU, rng.randf()), Vector3(g, g * 0.7, g))
		"flyer":
			var c8: Color = [Color(0.95, 0.85, 0.2), Color(0.9, 0.3, 0.25), Color(0.3, 0.6, 0.9)][rng.randi_range(0, 2)]
			_mi(root, layer, _mesh_box(), _mat("flyer_%s" % c8.to_html(false), c8, 0.6), pos + Vector3(0, 0.002, 0),
				Vector3(0, yaw, 0), Vector3(0.15, 0.002, 0.21))


static func _mi(root: Node3D, layer: int, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3, scl: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	root.add_child(mi)


static func _mesh_box() -> Mesh:
	if not _meshes.has("box"):
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		_meshes["box"] = b
	return _meshes["box"]


static func _mesh_cyl() -> Mesh:
	if not _meshes.has("cyl"):
		var c := CylinderMesh.new()
		c.top_radius = 1.0
		c.bottom_radius = 1.0
		c.height = 1.0
		c.radial_segments = 8
		c.rings = 1
		_meshes["cyl"] = c
	return _meshes["cyl"]


static func _mesh_ball() -> Mesh:
	## Lumpy low-poly ball (crumpled paper / dust bunny).
	if not _meshes.has("ball"):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 7
		s.rings = 4
		var arr := s.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		var bumps := {}
		for i in v.size():
			var key := v[i].snapped(Vector3.ONE * 0.01)
			if not bumps.has(key):
				bumps[key] = rng.randf_range(0.75, 1.15)
			v[i] *= float(bumps[key])
		arr[Mesh.ARRAY_VERTEX] = v
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_meshes["ball"] = am
	return _meshes["ball"]


static func _mat(key: String, col: Color, rough: float, spec: float = 0.3) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/ps1_snap.gdshader")
		m.set_shader_parameter("albedo_color", col)
		m.set_shader_parameter("roughness", rough)
		m.set_shader_parameter("specular", spec)
		m.set_shader_parameter("bump_strength", 0.0)
		_mats[key] = m
	return _mats[key]
