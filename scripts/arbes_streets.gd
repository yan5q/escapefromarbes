extends RefCounted
class_name ArbesStreets

## The walk from the house to SSPŠ: pavement and parked cars on Arbesovo
## náměstí, round the green corner house into Preslova, and the school's street
## front, modelled after the real one (17 bays, red mansard, pediment, tiles).
## The footprints around come from OsmCity; coordinates are the game's (x, z).

const SCHOOL_A := Vector2(-75.46, -40.91)    # school front, V Botanice end
const SCHOOL_B := Vector2(-46.36, 31.12)     # ... and the corner-house end
const SCHOOL_BAYS := 17
## Eaves above the pavement, the same for the house, its row and the school.
const EAVES := 22.0
const SCHOOL_TOP := 17.1       # eaves as drawn in _school, stretched to EAVES
const DOOR_BAY := 2
const GATE_BAY := 12            # in line with the court's lane
const CAR_COLORS := [
	Color(0.85, 0.85, 0.84), Color(0.55, 0.57, 0.6), Color(0.62, 0.07, 0.06), Color(0.08, 0.2, 0.48), Color(0.1, 0.1, 0.11),
	Color(0.88, 0.62, 0.08), Color(0.1, 0.34, 0.2), Color(0.82, 0.32, 0.06), Color(0.3, 0.55, 0.72), Color(0.34, 0.07, 0.13),
	Color(0.28, 0.3, 0.33),
]
## Where the player can walk: the street in front of the row, the corner,
## Preslova as far as the school door, and in the park the two paths and the
## ring. Everything else is behind invisible walls, though the streets go on.
const WALK_STREET := [
	Vector2(26.0, 46.6), Vector2(66.0, 46.85), Vector2(66.0, 63.0), Vector2(-34.0, 63.0), Vector2(-53.68, 54.27), Vector2(-62.21, 41.59),
	Vector2(-85.0, -23.2), Vector2(-74.34, -38.13), SCHOOL_DOOR_L, SCHOOL_DOOR_R, GATE_L, GATE_R, Vector2(-46.63, 31.24), Vector2(-39.85, 44.88), Vector2(-35.72, 47.27),
	Vector2(-15.0, 46.95), Vector2(0.0, 46.6),
]
const WALK_PATHS := [
	[Vector2(-28.0, 57.0), Vector2(-17.5, 70.0), Vector2(-9.3, 71.5), Vector2(25.0, 85.6)],
	[Vector2(54.8, 60.0), Vector2(46.2, 76.8), Vector2(43.0, 81.0)],
]
const WALK_RING := 14.7
## The school gate (into SchoolCourt) and the house door: no wall across these.
## A step in front of the wall, or merging drops them as points on a straight line.
const GATE_L := Vector2(-54.97, 10.62)
const GATE_R := Vector2(-53.73, 13.67)
## The school's own door on Preslova, the same way.
const SCHOOL_DOOR_L := Vector2(-72.03, -31.62)
const SCHOOL_DOOR_R := Vector2(-70.89, -28.79)
## Its opening, as painted in the facade atlas: half width, height (real metres).
const DOOR_HALF := 1.26
const DOOR_TOP := 3.15
## Real neighbours' colours, by the first corner of their footprint.
const TINTS := {
	Vector2(-0.35, 46.8): Color(0.5, 0.46, 0.43),       # grey-brown, left of the house
	Vector2(-14.99, 46.94): Color(0.78, 0.74, 0.62),    # cream
	Vector2(-34.2, 14.15): Color(0.62, 0.74, 0.66),     # pale green corner house
	Vector2(26.35, 27.02): Color(0.56, 0.46, 0.43),     # brown-pink, right of the house
	Vector2(38.62, 32.03): Color(0.7, 0.5, 0.5),        # pink
	Vector2(62.42, 35.45): Color(0.76, 0.72, 0.6),
	Vector2(-95.42, 9.51): Color(0.74, 0.68, 0.56),     # Preslova, across from the school
	Vector2(-62.21, 41.59): Color(0.8, 0.77, 0.68),     # corner house with the turret
	Vector2(12.63, -43.49): Color(0.82, 0.74, 0.56),    # SSPŠ
}

const YELLOW := Color(0.86, 0.75, 0.54)
const OCHRE := Color(0.74, 0.6, 0.39)
const CREAM := Color(0.93, 0.88, 0.74)
const MANSARD := Color(0.47, 0.17, 0.17)
const TILE := Color(0.72, 0.38, 0.25)
const WHITE := Color(0.9, 0.9, 0.88)
const GLASS := Color(0.13, 0.16, 0.21)
const WOOD := Color(0.24, 0.13, 0.09)


static func tint_for(first: Array) -> Variant:
	for k in TINTS:
		if (k as Vector2).distance_to(Vector2(first[0], first[1])) < 0.1:
			return TINTS[k]
	return null


## One coloured mesh; shapes are outlines in (x, y) pulled along z.
class Paint:
	var st := SurfaceTool.new()

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func poly(col: Color, pts: PackedVector2Array, z0: float, z1: float, back := false) -> void:
		st.set_color(col)
		StreetFacade._extrude_into(st, pts, z0, z1, back)

	func rect(col: Color, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, back := false) -> void:
		poly(col, PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), z0, z1, back)

	## Flat face through a, b, c(, d) whose normal looks towards `up`.
	func face(col: Color, pts: Array, up: Vector3) -> void:
		st.set_color(col)
		var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
		if n.dot(up) < 0.0:
			n = -n
		for i in range(1, pts.size() - 1):
			StreetFacade._tri(st, pts[0], pts[i], pts[i + 1], n)


## Flat facade quads textured from facade_atlas.png (tools/make_facade_atlas.py):
## one quad per bay and storey, windows and trim painted in. `xf` places the
## quads; set it before handing the Atlas to a builder that works locally.
class Atlas:
	const COLS := 4
	const ROWS := 4
	## name: [column, row, width m, height m] as drawn by the generator.
	const CELLS := {
		"ground": [0, 0, 4.6, 4.7], "first": [1, 0, 4.6, 4.3], "second": [2, 0, 4.6, 4.2], "dormer": [3, 0, 4.6, 3.9],
		"door": [0, 1, 4.6, 4.7], "mid_first": [1, 1, 4.6, 4.3], "mid_second": [2, 1, 4.6, 4.2], "attic": [3, 1, 4.6, 3.9],
		"wing_ground": [0, 2, 3.0, 4.65], "wing_blind_ground": [1, 2, 3.0, 4.65], "wing_blind": [2, 2, 3.0, 4.4], "mansard": [3, 2, 4.6, 3.9],
		"back": [0, 3, 2.5, 3.7], "back_bars": [1, 3, 2.5, 3.7], "court": [2, 3, 2.9, 4.37], "wing_upper": [3, 3, 3.0, 4.4],
	}
	var st := SurfaceTool.new()
	var xf := Transform3D.IDENTITY
	var count := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## A cell over x0..x1, y0..y1 at depth z, facing +z. Narrower than the cell,
	## it is cropped round its middle; wider, stretched. Heights always stretch.
	func quad(cell: String, x0: float, x1: float, y0: float, y1: float, z: float, lit := false, tint := Color.WHITE) -> void:
		part(cell, Rect2(0, 0, 1, 1), x0, x1, y0, y1, z, lit, tint)

	## The same with only `sub` of the cell on it (0..1, from the bottom left).
	func part(cell: String, sub: Rect2, x0: float, x1: float, y0: float, y1: float, z: float, lit := false, tint := Color.WHITE) -> void:
		var c: Array = CELLS[cell]
		var wm: float = c[2]
		var crop := minf((x1 - x0) / sub.size.x, wm) / wm
		var left := float(c[0]) + 0.5 - crop * 0.5
		var u0 := (left + crop * sub.position.x) / COLS
		var u1 := (left + crop * sub.end.x) / COLS
		var v0 := (float(c[1]) + 1.0 - sub.end.y) / ROWS          # top
		var v1 := (float(c[1]) + 1.0 - sub.position.y) / ROWS
		var n := (xf.basis * Vector3.BACK).normalized()
		var pts := [xf * Vector3(x0, y0, z), xf * Vector3(x1, y0, z), xf * Vector3(x1, y1, z), xf * Vector3(x0, y1, z)]
		var uvs := [Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)]
		var col := Color(tint.r, tint.g, tint.b, 0.0 if lit else 1.0)
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_color(col)
			st.set_normal(n)
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])
		count += 1

	## Every bay of a wall `len` long, one storey.
	func row(cell: String, len: float, bays: int, y0: float, y1: float, z: float, rng: RandomNumberGenerator, lit_odds := 0.07) -> void:
		var bay := len / bays
		for i in bays:
			quad(cell, bay * i, bay * (i + 1), y0, y1, z, rng.randf() < lit_odds)


## Railings and fences as one see-through quad per run (px_fences.png rows,
## 4 m per tile, see tools/make_street_textures.py). World coordinates.
class Cutout:
	const PARK := 0
	const PICKET := 1
	const GARDEN := 2
	const KERB := 3
	var st := SurfaceTool.new()
	var count := 0

	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func run(kind: int, a: Vector3, b: Vector3, h: float) -> void:
		var u := a.distance_to(b) / 4.0
		var v0 := kind / 4.0
		var v1 := (kind + 1) / 4.0
		var n := (b - a).cross(Vector3.UP).normalized()
		var pts := [a, b, b + Vector3.UP * h, a + Vector3.UP * h]
		var uvs := [Vector2(0, v1), Vector2(u, v1), Vector2(u, v0), Vector2(0, v0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])
		count += 1

	func place(parent: Node3D, name: String, layers: int) -> void:
		if count == 0:
			return
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/exterior/px_fences.png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.9
		m.albedo_color = Color(0.55, 0.55, 0.6)
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = layers
		mi.set_meta("no_batch", true)
		parent.add_child(mi)


## Meshes that get the pixel-art tiles (see _place).
const PX_WALLS := ["SchoolInside", "Neighbours", "Front", "SchoolSide", "SchoolYard", "BackYards", "Court"]
const PX_GROUND := ["Paving"]


static func _place(parent: Node3D, name: String, mesh: Mesh, foot_y: float, gloss: float, layers: int) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/street_props.gdshader")
	mat.set_shader_parameter("foot_y", foot_y)
	mat.set_shader_parameter("gloss", gloss)
	# Plaster grain: full on walls and ground, a hint on glossy things (cars).
	mat.set_shader_parameter("grain_texture", load("res://assets/textures/exterior/exterior_wall.png"))
	mat.set_shader_parameter("grain", 1.0 if gloss < 0.3 else 0.25)
	# Pixel tiles: plaster on the fronts and back walls, setts on the pavements.
	if name in PX_WALLS:
		mat.set_shader_parameter("wall_px", load("res://assets/textures/exterior/px_plaster.png"))
		mat.set_shader_parameter("use_wall_px", 1.0)
	if name in PX_GROUND:
		mat.set_shader_parameter("ground_px", load("res://assets/textures/exterior/px_setts.png"))
		mat.set_shader_parameter("use_ground_px", 1.0)
	if name.ends_with("Atlas"):
		mat.set_shader_parameter("atlas", load("res://assets/textures/exterior/facade_atlas.png"))
		mat.set_shader_parameter("use_atlas", 1.0)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = layers
	mi.set_meta("no_batch", true)
	mi.set_meta("exterior_lit", true)
	parent.add_child(mi)
	return mi


static func build(parent: Node3D, foot_y: float, layers: int) -> void:
	var root := Node3D.new()
	root.name = "ArbesStreets"
	root.set_meta("foot_y", foot_y)
	parent.add_child(root)
	_ground(root, foot_y)
	_paving(root, foot_y, layers)
	_cars(root, foot_y, layers)
	_fronts(root, foot_y, layers)
	_furniture(root, foot_y, layers)
	ArbesPark.build(root, foot_y, layers)
	_school(root, foot_y, layers)
	_school_side(root, foot_y, layers)
	_school_yard(root, foot_y, layers)
	SchoolCourt.build(root, foot_y, layers)
	SchoolInside.build(root, foot_y, layers)
	Traffic.add_to(root, foot_y, layers)
	# The school also shows over the courtyard wall, so it stays on indoors.
	for n in root.get_children():
		if n is Node3D and not str(n.name).begins_with("School") and not n is Traffic:
			n.add_to_group("street_map")
	BackYards.build(root, foot_y, layers)      # after the loop: always on, seen from the courtyard


# --- Walkable ground ----------------------------------------------------------

static func _shape(body: StaticBody3D, size: Vector3, at: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = at
	body.add_child(cs)


static func _ground(root: Node3D, foot_y: float) -> void:
	var floor_body := StaticBody3D.new()
	floor_body.name = "StreetFloor"
	floor_body.set_meta("material_id", "street")
	root.add_child(floor_body)
	# Two slabs, so nothing cuts through the cellar under the house.
	_shape(floor_body, Vector3(188.0, 0.5, 80.0), Transform3D(Basis(), Vector3(-1.0, foot_y - 0.25, 85.8)))
	_shape(floor_body, Vector3(66.0, 0.5, 98.0), Transform3D(Basis(), Vector3(-63.0, foot_y - 0.25, -3.0)))
	var fence := StaticBody3D.new()
	fence.name = "StreetFence"
	root.add_child(fence)
	for ring: PackedVector2Array in _walkable():
		for i in ring.size():
			var a := ring[i]
			var b := ring[(i + 1) % ring.size()]
			var mid := (a + b) * 0.5
			if mid.distance_to((GATE_L + GATE_R) * 0.5) < 0.5 or mid.distance_to((SCHOOL_DOOR_L + SCHOOL_DOOR_R) * 0.5) < 0.5 or mid.distance_to(Vector2(13.0, 46.6)) < 0.5:
				continue
			_shape(fence, Vector3(a.distance_to(b) + 0.3, 7.0, 0.4),
				Transform3D(Basis(Vector3.UP, -(b - a).angle()), Vector3(mid.x, foot_y + 3.5, mid.y)))


## Outline of the walkable area, then the island of lawn between the paths.
static func _walkable() -> Array:
	var area := PackedVector2Array(WALK_STREET)
	var ring := PackedVector2Array(ArbesPark._circle(ArbesPark.CENTRE, WALK_RING, 24))
	var ribbons: Array = []
	for path in WALK_PATHS:
		ribbons.append(Geometry2D.offset_polyline(PackedVector2Array(path), 2.4)[0])
	area = Geometry2D.merge_polygons(area, ribbons[0])[0]
	area = Geometry2D.merge_polygons(area, ring)[0]
	return Geometry2D.merge_polygons(area, ribbons[1])


static func _school_frame(foot_y: float) -> Transform3D:
	## x along the front (left to right seen from Preslova), z out to the street.
	var u := (SCHOOL_B - SCHOOL_A).normalized()
	return Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(-u.y, 0, u.x)),
		Vector3(SCHOOL_A.x, foot_y, SCHOOL_A.y))


static func _paving(root: Node3D, foot_y: float, layers: int) -> void:
	var p := Paint.new()
	var slab := func(col: Color, x0: float, x1: float, z0: float, z1: float, y: float, at: Transform3D) -> void:
		p.face(col, [at * Vector3(x0, y, z0), at * Vector3(x1, y, z0), at * Vector3(x1, y, z1), at * Vector3(x0, y, z1)], Vector3.UP)
	var here := Transform3D(Basis(), Vector3(0, foot_y, 0))
	var grey := Color(0.42, 0.41, 0.4)
	var kerb := Color(0.62, 0.61, 0.58)
	var line := Color(0.75, 0.75, 0.73)
	# Pavement along the row on the square, its kerb, and the parking bays.
	slab.call(grey, -35.0, 78.0, 46.9, 51.0, 0.028, here)
	# The setts themselves are the pixel texture (px_setts.png).
	slab.call(kerb, -33.0, 78.0, 51.0, 51.2, 0.035, here)
	var x := -27.0
	while x < 76.0:
		slab.call(line, x, x + 0.1, 51.2, 53.5, 0.035, here)
		x += 5.6
	x = -27.0
	while x < 76.0:
		slab.call(line, x, x + 1.0, 53.5, 53.6, 0.035, here)
		slab.call(line, x, x + 1.0, 57.4, 57.5, 0.035, here)
		x += 2.0
	# Round the corner house.
	p.face(grey, [Vector3(-35.0, foot_y + 0.03, 46.9), Vector3(-35.0, foot_y + 0.03, 51.0),
		Vector3(-42.6, foot_y + 0.03, 47.2), Vector3(-39.8, foot_y + 0.03, 44.8)], Vector3.UP)
	p.face(grey, [Vector3(-39.8, foot_y + 0.03, 44.8), Vector3(-42.6, foot_y + 0.03, 47.2),
		Vector3(-49.8, foot_y + 0.03, 32.5), Vector3(-46.3, foot_y + 0.03, 31.1)], Vector3.UP)
	# Prague chequer along the school.
	var at := _school_frame(foot_y)
	var len := SCHOOL_A.distance_to(SCHOOL_B)
	var n := int(len / 0.8)
	for i in n:
		for k in 4:
			slab.call(Color(0.6, 0.59, 0.56) if (i + k) % 2 == 0 else Color(0.27, 0.27, 0.28),
				i * 0.8, (i + 1) * 0.8, 0.1 + k * 0.8, 0.9 + k * 0.8, 0.03, at)
	slab.call(kerb, 0.0, len, 3.3, 3.5, 0.035, at)
	# Pavement under the blank gable, on V Botanice.
	p.face(grey, [at * Vector3(0, 0.028, 3.3), at * Vector3(0, 0.028, 0), at * Vector3(-4.5, 0.028, -16.2),
		at * Vector3(-10.2, 0.028, -15.0), at * Vector3(-3.6, 0.028, 0.5)], Vector3.UP)
	# Zebras: over Preslova at both ends, and over V Botanice.
	for z in [[Vector2(-42.5, 47.4), Vector2(-51.7, 52.7)], [Vector2(-77.2, -35.6), Vector2(-85.0, -29.2)],
			[Vector2(-77.35, -44.79), Vector2(-83.06, -53.59)]]:
		var a: Vector2 = z[0]
		var b: Vector2 = z[1]
		var dir := (b - a).normalized()
		var zb := Transform3D(Basis(Vector3(dir.x, 0, dir.y), Vector3.UP, Vector3(-dir.y, 0, dir.x)), Vector3(a.x, foot_y, a.y))
		var t := 0.6
		while t < a.distance_to(b) - 0.6:
			slab.call(WHITE, t, t + 0.5, -1.6, 1.6, 0.04, zb)
			t += 1.0
	# Lane lines: Preslova, and V Botanice with its cycle lane.
	var t0 := 1.0
	while t0 < 92.0:
		slab.call(line, t0, t0 + 2.0, 6.85, 6.97, 0.035, at)
		t0 += 5.0
	var bot := Transform3D(at.basis * Basis(Vector3(-0.461, 0, -0.887), Vector3.UP, Vector3(0.887, 0, -0.461)), at * Vector3(-9.8, 0, 1.6))
	t0 = 9.0
	while t0 < 84.0:
		slab.call(line, t0, t0 + 2.4, -0.06, 0.06, 0.035, bot)
		slab.call(line, t0, t0 + 0.8, 2.2, 2.3, 0.035, bot)
		slab.call(line, t0 + 2.4, t0 + 3.2, 2.2, 2.3, 0.035, bot)
		t0 += 4.8
	slab.call(WHITE, 6.6, 7.1, 0.2, 5.2, 0.035, bot)
	_place(root, "Paving", p.st.commit(), foot_y, 0.25, layers)


# --- Parked cars ----------------------------------------------------------------

## A small low-poly car, 4.3 m, nose to +x, wheels on y = 0.
## A car as the PS1 would have it: two boxes and four black blocks for wheels.
static func _car_mesh(body: Color, estate: bool, lights := false) -> ArrayMesh:
	var p := Paint.new()
	var black := Color(0.05, 0.05, 0.055)
	var glass := Color(0.1, 0.12, 0.16)
	var tail := -1.95 if estate else -1.4
	p.rect(body, -2.15, 2.15, 0.3, 0.95, -0.86, 0.86, true)
	# Cabin: one dark box with a body-colour lid.
	p.rect(glass, tail, 0.75, 0.95, 1.38, -0.76, 0.76, true)
	p.rect(body, tail, 0.75, 1.38, 1.46, -0.78, 0.78, true)
	p.rect(Color(0.8, 0.83, 0.88), tail + 0.1, 0.5, 1.46, 1.51, -0.62, 0.62, true)
	for s in [-1.0, 1.0]:
		var z0: float = minf(s * 0.5, s * 0.82)
		p.rect(Color(1.0, 0.95, 0.8, 0.0) if lights else Color(0.85, 0.86, 0.85), 2.15, 2.17, 0.62, 0.76, z0, z0 + 0.32, true)
		p.rect(Color(0.8, 0.05, 0.04, 0.0) if lights else Color(0.45, 0.04, 0.04), -2.17, -2.15, 0.68, 0.84, z0, z0 + 0.32, true)
		for wx in [-1.32, 1.32]:
			var w0: float = minf(s * 0.66, s * 0.9)
			p.rect(black, wx - 0.33, wx + 0.33, 0.0, 0.6, w0, w0 + 0.24, true)
	return p.st.commit()


static func _cars(root: Node3D, foot_y: float, layers: int) -> void:
	var white := Color(0.85, 0.85, 0.84)
	var silver := Color(0.55, 0.57, 0.6)
	var navy := Color(0.08, 0.1, 0.17)
	var coal := Color(0.1, 0.1, 0.11)
	var red := Color(0.5, 0.07, 0.06)
	# [x, z, yaw°, colour, estate]. House side: parallel; square side: at an angle.
	# The stretch in front of the house door stays free.
	var spots := [
		[-24.2, 52.45, 180, navy, true], [-13.0, 52.45, 180, silver, false], [-7.4, 52.4, 180, coal, false],
		[-1.8, 52.45, 180, white, true], [4.3, 52.5, 180, white, false], [20.8, 52.45, 180, coal, true],
		[26.4, 52.4, 180, white, false], [32.0, 52.5, 0, red, false], [37.6, 52.45, 180, navy, false],
		[-27.5, 59.7, 122, silver, true], [-24.5, 59.8, 120, silver, true], [-21.5, 59.7, 121, white, true],
		[-11.0, 59.7, 119, navy, false], [-8.0, 59.8, 121, coal, true], [-5.0, 59.7, 120, silver, true],
		[9.0, 59.8, 121, navy, true], [12.0, 59.7, 119, white, false], [21.0, 59.7, 120, red, false],
		[24.0, 59.8, 121, coal, false], [30.0, 59.7, 120, silver, false], [36.0, 59.7, 122, white, true],
		[43.2, 52.45, 180, silver, false], [54.4, 52.4, 180, coal, true], [60.0, 52.5, 180, white, false], [71.2, 52.45, 180, navy, true],
		[42.0, 59.8, 121, coal, false], [58.0, 59.7, 120, silver, true], [64.0, 59.8, 122, white, false], [67.0, 59.7, 120, red, true],
	]
	# V Botanice, along the kerb below the yard wall.
	var school := _school_frame(foot_y)
	for c in [[-20.0, coal, false], [-26.0, red, false], [-38.0, silver, true], [-44.5, navy, false]]:
		var at := school * Vector3(-9.8 + (float(c[0]) - 1.6) * 0.528 + 3.9, 0.0, float(c[0]) - 2.05)
		spots.append([at.x, at.z, 49.8, c[1], c[2]])
	for i in spots.size():
		spots[i][3] = CAR_COLORS[(i * 5 + 3) % CAR_COLORS.size()]
	var cache := {}
	var st := SurfaceTool.new()
	var body := StaticBody3D.new()
	body.name = "ParkedCars"
	root.add_child(body)
	for s in spots:
		var key := str(s[3], s[4])
		if not cache.has(key):
			cache[key] = _car_mesh(s[3], s[4])
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(s[2])), Vector3(s[0], foot_y, s[1]))
		st.append_from(cache[key], 0, at)
		_shape(body, Vector3(4.3, 1.5, 1.75), at * Transform3D(Basis(), Vector3(0, 0.75, 0)))
	_place(root, "Cars", st.commit(), foot_y, 0.55, layers)


# --- The neighbours -------------------------------------------------------------

static func _frame(a: Vector2, b: Vector2, foot_y: float) -> Transform3D:
	## x from a to b (left to right seen from the street), z out to the street.
	var u := (b - a).normalized()
	return Transform3D(Basis(Vector3(u.x, 0, u.y), Vector3.UP, Vector3(-u.y, 0, u.x)), Vector3(a.x, foot_y, a.y))


static func _label(parent: Node3D, text: String, at: Vector3, size: int, col: Color, layers: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = at
	l.font_size = size
	l.pixel_size = 0.005
	l.outline_size = 0
	l.modulate = col
	l.double_sided = false
	l.layers = layers
	parent.add_child(l)
	return l


## Fronts of the row, the green corner house, and what you face down the street.
static func _fronts(root: Node3D, foot_y: float, layers: int) -> void:
	var grey := Color(0.5, 0.46, 0.43)
	var red_roof := Color(0.5, 0.24, 0.19)
	var green := Color(0.66, 0.78, 0.69)
	var teal := Color(0.2, 0.5, 0.45)
	var st := SurfaceTool.new()
	for f in [
		{"a": Vector2(-14.99, 46.94), "b": Vector2(-0.35, 46.8), "bays": 5, "wall": grey, "trim": grey.lightened(0.22),
			"ground": grey.darkened(0.12), "door": 2, "gables": 3, "roof": red_roof, "arch_top": true},
		{"a": Vector2(-24.03, 46.97), "b": Vector2(-14.99, 46.94), "bays": 4, "wall": Color(0.82, 0.78, 0.66),
			"trim": Color(0.92, 0.89, 0.8), "ground": Color(0.72, 0.67, 0.54), "door": 1, "gables": 1, "roof": TILE},
		{"a": Vector2(-35.72, 47.27), "b": Vector2(-24.03, 46.97), "bays": 4, "wall": green, "trim": CREAM, "ground": teal,
			"door": 3, "shops": true, "roof": red_roof, "arch_top": true},
		{"a": Vector2(-39.85, 44.88), "b": Vector2(-35.72, 47.27), "bays": 1, "wall": green, "trim": CREAM, "ground": teal,
			"shops": true, "roof": red_roof, "arch_top": true},
		{"a": SCHOOL_B, "b": Vector2(-39.85, 44.88), "bays": 5, "wall": green, "trim": CREAM, "ground": teal,
			"shops": true, "roof": red_roof, "arch_top": true},
		{"a": Vector2(26.35, 46.59), "b": Vector2(39.77, 46.51), "bays": 5, "wall": Color(0.46, 0.39, 0.37),
			"trim": Color(0.62, 0.55, 0.52), "ground": Color(0.74, 0.68, 0.45), "door": 3, "shops": true, "gables": 2, "roof": red_roof, "arch_top": true},
		{"a": Vector2(39.77, 46.51), "b": Vector2(54.85, 46.48), "bays": 6, "wall": Color(0.8, 0.7, 0.7), "trim": WHITE,
			"ground": Color(0.66, 0.36, 0.46), "shops": true, "roof": Color(0.6, 0.22, 0.22)},
		{"a": Vector2(54.85, 46.48), "b": Vector2(76.4, 46.39), "bays": 8, "wall": Color(0.8, 0.77, 0.58), "trim": WHITE,
			"ground": Color(0.6, 0.56, 0.44), "shops": true, "gables": 1, "roof": TILE},
		{"a": Vector2(-62.21, 41.59), "b": Vector2(-85.92, -25.78), "bays": 18, "wall": Color(0.76, 0.7, 0.58), "trim": CREAM,
			"ground": Color(0.6, 0.54, 0.44), "door": 8, "gables": 1, "roof": TILE},
		{"a": Vector2(-53.68, 54.27), "b": Vector2(-62.21, 41.59), "bays": 4, "wall": Color(0.82, 0.79, 0.7), "trim": CREAM,
			"ground": Color(0.66, 0.62, 0.53), "gables": 1, "roof": Color(0.36, 0.25, 0.21), "arch_top": true},
		{"a": Vector2(-72.0, 67.45), "b": Vector2(-54.22, 56.78), "bays": 6, "wall": Color(0.82, 0.79, 0.7), "trim": CREAM,
			"ground": Color(0.66, 0.62, 0.53), "gables": 1, "roof": Color(0.36, 0.25, 0.21), "arch_top": true},
	]:
		st.append_from(_front_mesh(f), 0, _frame(f["a"], f["b"], foot_y))
	# The turret that closes the view down the street.
	var t := Paint.new()
	var stone := Color(0.82, 0.79, 0.7)
	for r in [[1.9, 0.0, EAVES + 2.6, stone], [2.15, EAVES + 2.6, EAVES + 3.0, CREAM], [1.7, EAVES + 3.0, EAVES + 4.4, Color(0.42, 0.52, 0.5)],
			[1.2, EAVES + 4.4, EAVES + 5.4, stone], [1.35, EAVES + 5.4, EAVES + 6.4, Color(0.42, 0.52, 0.5)],
			[0.7, EAVES + 6.4, EAVES + 7.2, Color(0.42, 0.52, 0.5)], [0.07, EAVES + 7.2, EAVES + 10.0, Color(0.3, 0.3, 0.3)]]:
		t.poly(r[3], StreetFacade._disc(0.0, 0.0, r[0]), -float(r[2]), -float(r[1]), true)
	# Discs are pulled along z: tip the stack upright.
	st.append_from(t.st.commit(), 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-54.6, foot_y, 55.4)))
	_place(root, "Neighbours", st.commit(), foot_y, 0.05, layers)
	var signs := Node3D.new()
	signs.name = "Signs"
	root.add_child(signs)
	signs.position.y = foot_y
	_label(signs, "KVĚTINÁŘSTVÍ", Vector3(-31.0, 4.15, 47.62), 72, Color(0.75, 0.75, 0.68), layers)
	_label(signs, "U SV. FILIPA A JAKUBA", Vector3(31.8, 4.15, 47.02), 72, Color(0.3, 0.12, 0.08), layers)
	_label(signs, "ARBESOVO NÁMĚSTÍ", Vector3(-1.5, 3.55, 47.32), 26, Color(0.8, 0.8, 0.78), layers)
	var pr := _label(signs, "PRESLOVA", Vector3.ZERO, 26, Color(0.8, 0.8, 0.78), layers)
	pr.transform = _frame(SCHOOL_B, Vector2(-39.85, 44.88), 0.0) * Transform3D(Basis(), Vector3(14.6, 3.55, 0.52))


static func _front_mesh(o: Dictionary) -> ArrayMesh:
	var p := Paint.new()
	var len: float = (o["a"] as Vector2).distance_to(o["b"])
	var bays: int = o["bays"]
	var bay := len / bays
	var wall: Color = o["wall"]
	var trim: Color = o["trim"]
	var ground: Color = o["ground"]
	var n := 5
	var s := EAVES / n
	var z := 0.14
	var shops: bool = o.get("shops", false)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(len * 1000.0)
	p.rect(ground, 0.0, len, 0.0, s, -0.1, z)
	p.rect(ground.darkened(0.3), 0.0, len, 0.0, 0.55, z, z + 0.08)
	p.rect(wall, 0.0, len, s, EAVES, -0.1, z)
	if not shops:
		var y := 0.6
		while y + 0.4 < s - 0.2:
			p.rect(ground.lightened(0.08), 0.0, len, y, y + 0.42, z, z + 0.035)
			y += 0.5
	for c in [[s, 0.3, 0.26], [s * 4.0, 0.22, 0.18], [EAVES, 0.4, 0.5]]:
		p.rect(trim, 0.0, len, float(c[0]) - float(c[1]), c[0], z, z + float(c[2]))
	var dx := 0.2
	while dx < len - 0.2:   # brackets under the eaves
		p.rect(trim, dx, dx + 0.18, EAVES - 0.75, EAVES - 0.4, z, z + 0.34)
		dx += 0.75
	for e in [0.0, len - 0.45]:   # corner strips
		p.rect(trim, e, float(e) + 0.45, s, EAVES - 0.4, z, z + 0.09)
	var w := minf(bay * 0.46, 1.5)
	for i in bays:
		var cx := bay * (i + 0.5)
		if i == int(o.get("door", -1)):
			var dw := minf(bay * 0.62, 2.2)
			for g in [[0.28, trim, 0.12], [0.0, WOOD, 0.15]]:
				var arch := StreetFacade._arc(cx, 2.5, dw * 0.5 + float(g[0]), 0.9 + float(g[0]), 10)
				arch.append(Vector2(cx - dw * 0.5 - float(g[0]), 0.0))
				arch.append(Vector2(cx + dw * 0.5 + float(g[0]), 0.0))
				p.poly(g[1], arch, z, z + float(g[2]))
			p.rect(WOOD.darkened(0.5), cx - 0.02, cx + 0.02, 0.05, 2.5, z, z + 0.17)
			p.rect(WOOD.lightened(0.12), cx - dw * 0.5, cx + dw * 0.5, 2.44, 2.56, z, z + 0.2)
		elif shops:
			# Shop window: frame, one big pane, a sign board over it.
			var hw := bay * 0.4
			p.rect(ground.darkened(0.45), cx - hw, cx + hw, 0.55, 3.55, z, z + 0.1)
			p.rect(GLASS, cx - hw + 0.12, cx + hw - 0.12, 0.8, 3.1, z, z + 0.13)
			p.rect(ground.darkened(0.45), cx - 0.03, cx + 0.03, 0.8, 3.1, z, z + 0.15)
			p.rect(ground.darkened(0.2), cx - hw - 0.1, cx + hw + 0.1, 3.75, 4.05, z, z + 0.16)
		else:
			_window(p, cx, 1.3, w, 2.1, z + 0.03, false, rng.randf() < 0.05, trim)
		for f in range(1, n):
			var arched: bool = f == n - 1 and o.get("arch_top", false)
			_window(p, cx, f * s + 1.0, w, 2.3, z, arched, rng.randf() < 0.1, trim)
			if not arched:
				p.rect(trim, cx - w * 0.5 - 0.3, cx + w * 0.5 + 0.3, f * s + 3.55, f * s + 3.7, z, z + 0.3)
				if f == 2:   # little pediments on the main floor
					p.poly(trim, PackedVector2Array([Vector2(cx - w * 0.5 - 0.3, f * s + 3.7), Vector2(cx + w * 0.5 + 0.3, f * s + 3.7),
						Vector2(cx, f * s + 4.15)]), z, z + 0.24)
	# Roof behind the eaves, stepped or pointed gables standing on them.
	var roof: Color = o["roof"]
	var up := Vector3(0, 5.6, -4.5)
	var l := Vector3(0, EAVES, 0.5)
	var r := Vector3(len, EAVES, 0.5)
	p.face(roof, [l, r, r + up, l + up], Vector3.UP)
	p.face(roof, [l + up, r + up, r + up + Vector3(0, -5.6, -5.0), l + up + Vector3(0, -5.6, -5.0)], Vector3.UP)
	for e in [[l, Vector3.LEFT], [r, Vector3.RIGHT]]:
		p.face(wall, [e[0], (e[0] as Vector3) + up, (e[0] as Vector3) + up + Vector3(0, -5.6, -5.0)], e[1])
	var gables: int = o.get("gables", 0)
	for g in gables:
		var gx := len * (g + 0.5) / gables
		var big := gables == 1 or (gables == 3 and g == 1)
		var gw := 2.6 if big else 1.4
		var gh := 4.4 if big else 2.8
		p.poly(wall, PackedVector2Array([Vector2(gx - gw, EAVES), Vector2(gx + gw, EAVES), Vector2(gx + gw, EAVES + gh * 0.3),
			Vector2(gx + gw * 0.66, EAVES + gh * 0.3), Vector2(gx + gw * 0.66, EAVES + gh * 0.62), Vector2(gx + gw * 0.36, EAVES + gh * 0.62),
			Vector2(gx, EAVES + gh), Vector2(gx - gw * 0.36, EAVES + gh * 0.62), Vector2(gx - gw * 0.66, EAVES + gh * 0.62),
			Vector2(gx - gw * 0.66, EAVES + gh * 0.3), Vector2(gx - gw, EAVES + gh * 0.3)]), -0.3, 0.3, true)
		p.rect(trim, gx - gw - 0.08, gx + gw + 0.08, EAVES + gh * 0.3 - 0.12, EAVES + gh * 0.3 + 0.04, 0.0, 0.42)
		p.rect(GLASS, gx - 0.35, gx + 0.35, EAVES + gh * 0.36, EAVES + gh * 0.58, 0.0, 0.33)
	# Chimneys and a rainpipe at the seam.
	for k in 2:
		var chx := len * (0.2 + 0.6 * k)
		p.rect(Color(0.5, 0.42, 0.38), chx, chx + 1.1, EAVES + 4.0, EAVES + 7.0, -5.0, -4.3, true)
	p.rect(Color(0.3, 0.33, 0.32), len - 0.1, len + 0.02, 0.2, EAVES, z + 0.05, z + 0.2)
	return p.st.commit()


# --- Things standing on the pavement ----------------------------------------------

static func _furniture(root: Node3D, foot_y: float, layers: int) -> void:
	var st := SurfaceTool.new()
	var body := StaticBody3D.new()
	body.name = "StreetFurniture"
	root.add_child(body)
	var steel := Color(0.45, 0.46, 0.47)
	var black := Color(0.07, 0.07, 0.08)
	var blue := Color(0.08, 0.22, 0.6)
	var red := Color(0.62, 0.08, 0.08)
	var signs := Node3D.new()
	signs.name = "RoadSigns"
	root.add_child(signs)
	var put := func(p: Paint, at: Transform3D, size: Vector3) -> void:
		st.append_from(p.st.commit(), 0, at)
		if size != Vector3.ZERO:
			_shape(body, size, at * Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)))
	var at := func(x: float, z: float, yaw: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, foot_y, z))
	# Parking signs: blue P on a pole.
	for s in [[8.6, 50.6, 90.0], [-20.5, 50.6, 90.0], [27.5, 50.6, 90.0]]:
		var p := Paint.new()
		p.rect(steel, -0.03, 0.03, 0.0, 3.1, -0.03, 0.03, true)
		p.rect(WHITE, -0.33, 0.33, 2.32, 3.0, 0.03, 0.05, true)
		p.rect(blue, -0.3, 0.3, 2.35, 2.97, 0.03, 0.06, true)
		p.rect(WHITE, -0.3, 0.3, 2.02, 2.28, 0.03, 0.05, true)
		var xf: Transform3D = at.call(s[0], s[1], s[2])
		put.call(p, xf, Vector3(0.12, 3.0, 0.12))
		var l := _label(signs, "P", Vector3.ZERO, 96, Color(0.85, 0.85, 0.85), layers)
		l.transform = xf * Transform3D(Basis(), Vector3(0, 2.67, 0.07))
	# Parking meter, concrete litter bins with a steel lid.
	var meter := Paint.new()
	meter.rect(black, -0.2, 0.2, 0.0, 1.45, -0.15, 0.15, true)
	meter.poly(black, PackedVector2Array([Vector2(-0.3, 1.45), Vector2(0.3, 1.45), Vector2(0.3, 1.52), Vector2(-0.3, 1.62)]), -0.2, 0.2, true)
	meter.rect(blue, -0.13, 0.13, 0.95, 1.35, 0.15, 0.16)
	put.call(meter, at.call(9.6, 50.2, 0.0), Vector3(0.4, 1.5, 0.3))
	for b in [[2.6, 50.2, 0.0], [-17.0, 50.2, 0.0], [-45.9, 38.9, 25.0], [-61.1, 2.1, 22.0]]:
		var p := Paint.new()
		p.rect(Color(0.5, 0.45, 0.38), -0.3, 0.3, 0.0, 0.85, -0.3, 0.3, true)
		p.rect(steel, -0.22, 0.22, 0.85, 1.0, -0.22, 0.22, true)
		p.rect(steel.lightened(0.2), -0.36, 0.36, 1.0, 1.06, -0.36, 0.36, true)
		put.call(p, at.call(b[0], b[1], b[2]), Vector3(0.6, 1.0, 0.6))
	# Banners: white ones on the house, LUQY on the grey neighbour.
	for b in [[9.9, 6.9, 4.0, WHITE.darkened(0.08), ""], [17.3, 6.9, 4.0, WHITE.darkened(0.08), ""], [-2.2, 5.0, 3.4, black, "L\nU\nQ\nY"]]:
		var p := Paint.new()
		var y0: float = b[1]
		var y1: float = y0 + float(b[2])
		p.rect(steel, -0.03, 1.2, y1, y1 + 0.05, -0.02, 0.02, true)
		p.rect(steel, -0.03, 1.2, y0 - 0.05, y0, -0.02, 0.02, true)
		p.rect(b[3], 0.25, 1.15, y0, y1, -0.012, 0.012, true)
		var xf: Transform3D = at.call(b[0], 46.95, -90.0)
		put.call(p, xf, Vector3.ZERO)
		if b[4] != "":
			for side in [0.0, PI]:
				var l := _label(signs, b[4], Vector3.ZERO, 110, Color(0.85, 0.85, 0.85), layers)
				l.transform = xf * Transform3D(Basis(Vector3.UP, side), Vector3(0.7, (y0 + y1) * 0.5, 0.02 if side == 0.0 else -0.02))
	# Zebra signs, bollards at the corner.
	for z in [[-40.4, 47.5, 60.0], [-75.6, -33.1, 200.0]]:
		var p := Paint.new()
		p.rect(steel, -0.03, 0.03, 0.0, 3.0, -0.03, 0.03, true)
		p.rect(blue, -0.32, 0.32, 2.3, 2.94, 0.03, 0.05, true)
		p.poly(WHITE, PackedVector2Array([Vector2(-0.24, 2.4), Vector2(0.24, 2.4), Vector2(0.0, 2.84)]), 0.05, 0.06)
		p.rect(black, -0.05, 0.05, 2.45, 2.68, 0.06, 0.065)
		put.call(p, at.call(z[0], z[1], z[2]), Vector3(0.12, 3.0, 0.12))
	for k in 5:
		var q := Vector2(-38.4, 49.4).lerp(Vector2(-43.6, 45.2), k / 4.0)
		var p := Paint.new()
		p.rect(black, -0.06, 0.06, 0.0, 0.9, -0.06, 0.06, true)
		p.rect(WHITE, -0.065, 0.065, 0.7, 0.8, -0.065, 0.065, true)
		put.call(p, at.call(q.x, q.y, 40.0), Vector3(0.14, 0.95, 0.14))
	# By the school: the railing at the kerb, bike stands, a notice case, yard wall.
	var school := _school_frame(foot_y)
	var bay := SCHOOL_A.distance_to(SCHOOL_B) / SCHOOL_BAYS
	var door_x := bay * (DOOR_BAY + 0.5)
	var kerb := Cutout.new()
	kerb.run(Cutout.KERB, school * Vector3(door_x + 0.5 - 3.2, 0, 3.15), school * Vector3(door_x + 0.5 + 3.2, 0, 3.15), 1.05)
	kerb.place(root, "KerbRailing", layers)
	_shape(body, Vector3(6.4, 1.05, 0.1), school * Transform3D(Basis(), Vector3(door_x + 0.5, 0.525, 3.15)))
	for k in 4:
		var p := Paint.new()
		for s in [-0.4, 0.36]:
			p.rect(steel, s, float(s) + 0.04, 0.0, 0.8, -0.02, 0.02, true)
		p.rect(steel, -0.4, 0.4, 0.76, 0.8, -0.02, 0.02, true)
		put.call(p, school * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(bay * 4.0 + k * 0.9, 0, 0.9)), Vector3(0.8, 0.8, 0.1))
	var board := Paint.new()
	board.rect(black, -0.75, 0.75, 1.0, 2.1, 0.0, 0.1)
	board.rect(Color(0.75, 0.72, 0.62), -0.68, 0.68, 1.07, 2.03, 0.1, 0.11)
	for k in 6:
		board.rect([WHITE, Color(0.8, 0.75, 0.35), Color(0.5, 0.65, 0.75)][k % 3], -0.6 + (k % 3) * 0.42, -0.26 + (k % 3) * 0.42,
			1.13 + (k / 3) * 0.45, 1.5 + (k / 3) * 0.45, 0.11, 0.115)
	put.call(board, school * Transform3D(Basis(), Vector3(door_x + 2.55, 0, 0.22)), Vector3.ZERO)
	NoteSpot.make(root, school * Transform3D(Basis(), Vector3(door_x + 2.55, 1.55, 0.25)), Vector3(1.5, 1.1, 0.2),
		"timetables. a lost cat. 'maturita: 144 days'.")
	var red_man := Paint.new()   # no-stopping sign at the school crossing
	red_man.rect(steel, -0.03, 0.03, 0.0, 2.9, -0.03, 0.03, true)
	red_man.poly(red, StreetFacade._disc(0.0, 2.6, 0.32), 0.03, 0.05, true)
	red_man.poly(blue, StreetFacade._disc(0.0, 2.6, 0.24), 0.05, 0.06)
	put.call(red_man, school * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(bay * 9.0, 0, 3.1)), Vector3(0.12, 2.9, 0.12))
	_place(root, "Furniture", st.commit(), foot_y, 0.3, layers)


# --- SSPŠ -----------------------------------------------------------------------

static func _window(p: Paint, cx: float, y0: float, w: float, h: float, z: float, arched: bool, lit: bool, frame: Color) -> void:
	var a := cx - w * 0.5
	var b := cx + w * 0.5
	var glass := Color(0.95, 0.72, 0.42, 0.0) if lit else GLASS
	var spring := y0 + h - w * 0.5
	var shape := func(g: float) -> PackedVector2Array:
		if not arched:
			return PackedVector2Array([Vector2(a - g, y0), Vector2(b + g, y0), Vector2(b + g, y0 + h + g), Vector2(a - g, y0 + h + g)])
		var pts := StreetFacade._arc(cx, spring, w * 0.5 + g, w * 0.5 + g, 10)
		pts.append(Vector2(a - g, y0))
		pts.append(Vector2(b + g, y0))
		return pts
	p.poly(frame, shape.call(0.2), z, z + 0.1)
	p.poly(WHITE, shape.call(0.0), z, z + 0.12)
	# Four panes on the white sash.
	var bar := y0 + h * 0.62
	for s in [-1.0, 1.0]:
		var x0: float = minf(cx + s * 0.05, cx + s * (w * 0.5 - 0.08))
		var x1: float = maxf(cx + s * 0.05, cx + s * (w * 0.5 - 0.08))
		p.rect(glass, x0, x1, y0 + 0.08, bar - 0.04, z, z + 0.135)
		var top := y0 + h - 0.08
		if arched:
			var half := PackedVector2Array([Vector2(cx + s * 0.05, bar + 0.04), Vector2(cx + s * (w * 0.5 - 0.08), bar + 0.04)])
			for i in 5:
				var t := (PI * 0.5 - 0.1) * i / 4.0
				half.append(Vector2(cx + s * cos(t) * (w * 0.5 - 0.08), maxf(spring, bar + 0.05) + sin(t) * (top - maxf(spring, bar + 0.05))))
			half.append(Vector2(cx + s * 0.05, top))
			p.poly(glass, half, z, z + 0.135)
		else:
			p.rect(glass, x0, x1, bar + 0.04, top, z, z + 0.135)
	p.rect(frame, a - 0.28, b + 0.28, y0 - 0.16, y0, z, z + 0.24)


static func _school(root: Node3D, foot_y: float, layers: int) -> void:
	var p := Paint.new()
	var len := SCHOOL_A.distance_to(SCHOOL_B)
	var bay := len / SCHOOL_BAYS
	var c0 := bay * 6.0            # the middle block with the pediment
	var c1 := bay * 11.0
	var eave := 13.2
	var top := SCHOOL_TOP
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	# Walls: ochre rusticated ground floor, yellow above, the middle a bit forward.
	for part in [[0.0, c0, 0.12], [c0, c1, 0.42], [c1, len, 0.12]]:
		var x0: float = part[0]
		var x1: float = part[1]
		var z: float = part[2]
		# The ground floor is open where the gate goes through to the court.
		var gate0 := bay * (GATE_BAY + 0.5) - 1.65
		var gate1 := gate0 + 3.3
		var door0 := bay * (DOOR_BAY + 0.5) - DOOR_HALF
		var door1 := door0 + DOOR_HALF * 2.0
		if x0 == 0.0:
			p.rect(OCHRE, door0, door1, DOOR_TOP * SCHOOL_TOP / EAVES, 4.7, -0.1, z)
		for run in ([[x0, gate0], [gate1, x1]] if x1 > gate1 else [[x0, door0], [door1, x1]] if x0 == 0.0 else [[x0, x1]]):
			p.rect(OCHRE, run[0], run[1], 0.0, 4.7, -0.1, z)
		if x1 > gate1:
			p.rect(OCHRE, gate0, gate1, 3.65, 4.7, -0.1, z)
			for corner in StreetFacade.arch_corners(gate0, gate1, 3.65, 1.15):
				p.poly(OCHRE, corner, -0.1, z)
		p.rect(YELLOW, x0, x1, 4.7, eave, -0.1, z)
		p.rect(CREAM, x0, x1, 4.65, 4.95, z, z + 0.2)
		p.rect(CREAM, x0, x1, eave - 0.45, eave - 0.15, z, z + 0.25)
		p.rect(MANSARD, x0 - (0.1 if x0 == 0.0 else 0.0), x1, eave - 0.15, eave + 0.12, z, z + 0.55)
	p.rect(MANSARD, 0.0, c0, eave, top, -0.1, 0.1)
	p.rect(MANSARD, c1, len, eave, top, -0.1, 0.1)
	p.rect(YELLOW, c0 + 0.2, c1 - 0.2, eave, top, -0.1, 0.4)
	# Every bay is a flat quad per storey from the facade atlas: windows, sills,
	# wedge stones, cornices and pilasters are painted, not modelled.
	var atlas := Atlas.new()
	atlas.xf = Transform3D(Basis.from_scale(Vector3(1.0, EAVES / SCHOOL_TOP, 1.0)), Vector3.ZERO)
	for i in SCHOOL_BAYS:
		var cx := bay * (i + 0.5)
		var bx0 := bay * i
		var bx1 := bay * (i + 1)
		var mid := i >= 6 and i < 11
		var z := (0.42 if mid else 0.12) + 0.005
		if i == GATE_BAY:
			var band := StreetFacade._arc(cx, 2.5, 2.0, 1.5, 6)
			var inner := StreetFacade._arc(cx, 2.5, 1.65, 1.15, 6)
			inner.reverse()
			band.append_array(inner)
			p.poly(CREAM, band, z, z + 0.14)
			for s in [-2.0, 1.65]:
				p.rect(CREAM, cx + s, cx + s + 0.35, 0.0, 2.5, z, z + 0.14)
		elif i == DOOR_BAY:
			# Round the opening; the leaves themselves are a Door (SchoolInside).
			var h := DOOR_TOP * SCHOOL_TOP / EAVES
			var side := 0.5 - DOOR_HALF / bay
			atlas.part("door", Rect2(0, 0, side, h / 4.7), bx0, cx - DOOR_HALF, 0.0, h, z)
			atlas.part("door", Rect2(1.0 - side, 0, side, h / 4.7), cx + DOOR_HALF, bx1, 0.0, h, z)
			atlas.part("door", Rect2(0, h / 4.7, 1, 1.0 - h / 4.7), bx0, bx1, h, 4.7, z)
		else:
			atlas.quad("ground", bx0, bx1, 0.0, 4.7, z, rng.randf() < 0.06)
		atlas.quad("mid_first" if mid else "first", bx0, bx1, 4.7, 9.0, z, rng.randf() < 0.08)
		atlas.quad("mid_second" if mid else "second", bx0, bx1, 9.0, eave, z, rng.randf() < 0.06)
		if mid:
			atlas.quad("attic", bx0, bx1, eave, top, 0.405)
		else:
			atlas.quad("dormer", bx0, bx1, eave + 0.12, top, 0.105, rng.randf() < 0.04)
	# Pediment and its cross roof.
	var cm := (c0 + c1) * 0.5
	var ped := PackedVector2Array([Vector2(c0, top), Vector2(c1, top), Vector2(cm, top + 4.6)])
	p.poly(YELLOW, ped, 0.0, 0.42)
	p.rect(CREAM, c0, c1, top - 0.1, top + 0.18, 0.0, 0.75)
	p.poly(GLASS, StreetFacade._disc(cm, top + 1.9, 0.38), 0.42, 0.46)
	for s in [-1.0, 1.0]:
		var ex: float = cm + s * ((c1 - c0) * 0.5 + 0.5)
		p.poly(MANSARD, PackedVector2Array([Vector2(ex, top - 0.05), Vector2(ex, top + 0.35), Vector2(cm, top + 5.1), Vector2(cm, top + 4.6)]), -0.1, 0.85)
		p.face(MANSARD, [Vector3(ex, top + 0.35, 0.8), Vector3(cm, top + 5.1, 0.8), Vector3(cm, top + 5.1, -7.0), Vector3(ex, top + 0.35, -7.0)], Vector3.UP)
	# Tiled roof, hipped at both ends.
	var ridge := top + 5.4
	var f0 := Vector3(-0.1, top, 0.35)
	var f1 := Vector3(len, top, 0.35)
	var b0 := Vector3(-4.5, top, -16.2)   # the gable stands askew, along V Botanice
	var b1 := Vector3(len, top, -14.0)
	var r0 := Vector3(7.0, ridge, -7.0)
	var r1 := Vector3(len - 7.0, ridge, -7.0)
	p.face(TILE, [f0, f1, r1, r0], Vector3.UP)
	p.face(TILE, [b0, b1, r1, r0], Vector3.UP)
	p.face(TILE.darkened(0.1), [f0, b0, r0], Vector3.UP)
	p.face(TILE.darkened(0.1), [f1, b1, r1], Vector3.UP)
	# Roof windows on the left slope (a hair above the tiles).
	var up := (r0 - Vector3(7.0, top, 0.35))
	for i in 4:
		for k in 2:
			var sx := 9.0 + i * 4.4 + k * 1.1
			var q0 := Vector3(sx, top, 0.35) + up * 0.3 + Vector3(0, 0.06, 0.05)
			var q1 := Vector3(sx, top, 0.35) + up * 0.52 + Vector3(0, 0.06, 0.05)
			p.face(Color(0.3, 0.38, 0.46), [q0, q0 + Vector3(0.95, 0, 0), q1 + Vector3(0.95, 0, 0), q1], Vector3.UP)
	# Chimneys along the ridge, rainpipes at the block joints and the ends.
	for chx in [8.5, 21.0, 52.0, 63.0, 70.0]:
		p.rect(Color(0.55, 0.42, 0.36), chx, chx + 1.6, ridge - 1.4, ridge + 1.3, -9.0, -8.2, true)
		p.rect(CREAM.darkened(0.3), chx - 0.1, chx + 1.7, ridge + 1.3, ridge + 1.45, -9.1, -8.1, true)
	for px in [0.15, c0 - 0.2, c1 + 0.1, len - 0.25]:
		p.rect(Color(0.36, 0.3, 0.27), px, px + 0.12, 0.3, eave, 0.12, 0.3)
	# Czech and EU flags either side of the middle block.
	for f in [[c0 + 0.1, true], [c1 - 0.1, false]]:
		var fx: float = f[0]
		p.rect(Color(0.5, 0.5, 0.5), fx - 0.03, fx + 0.03, 7.0, 9.6, 0.95, 1.01, true)
		p.rect(Color(0.5, 0.5, 0.5), fx - 0.03, fx + 0.03, 7.0, 7.06, 0.4, 1.0)
		if f[1]:
			p.rect(WHITE, fx + 0.03, fx + 0.75, 8.55, 9.55, 0.96, 1.0, true)
			p.rect(Color(0.65, 0.08, 0.1), fx + 0.03, fx + 0.75, 8.05, 8.55, 0.96, 1.0, true)
			p.rect(Color(0.07, 0.16, 0.42), fx + 0.03, fx + 0.3, 8.05, 9.55, 0.955, 1.005, true)
		else:
			p.rect(Color(0.05, 0.12, 0.45), fx + 0.03, fx + 0.75, 8.05, 9.55, 0.96, 1.0, true)
	var holder := Node3D.new()
	holder.name = "SchoolFront"
	root.add_child(holder)
	holder.transform = _school_frame(foot_y)
	var grow := EAVES / SCHOOL_TOP
	var tall := SurfaceTool.new()
	tall.append_from(p.st.commit(), 0, Transform3D(Basis.from_scale(Vector3(1.0, grow, 1.0)), Vector3.ZERO))
	_place(holder, "Front", tall.commit(), foot_y, 0.05, layers)
	_place(holder, "FrontAtlas", atlas.st.commit(), foot_y, 0.05, layers)
	# Lettering: over the door, and in the paving as on the real pavement.
	var door_x := bay * (DOOR_BAY + 0.5)
	for t in [["SSPŠ", Vector3(door_x, 0.05, 1.7), -90.0, 160, WHITE],
			["SMÍCHOVSKÁ STŘEDNÍ PRŮMYSLOVÁ ŠKOLA", Vector3(door_x, 4.3 * grow, 0.2), 0.0, 64, Color(0.2, 0.12, 0.08)]]:
		var l := Label3D.new()
		l.text = t[0]
		l.position = t[1]
		l.rotation_degrees.x = t[2]
		l.font_size = t[3]
		l.pixel_size = 0.005
		l.outline_size = 0
		l.modulate = (t[4] as Color).darkened(0.35)
		l.double_sided = false
		l.layers = layers
		holder.add_child(l)


## The school seen from V Botanice: the blank gable under its red mansard, the
## long wing set back behind the yard wall, the end block. Plan points are in the
## school front's frame (x along the front, z towards Preslova).
static func _school_side(root: Node3D, foot_y: float, layers: int) -> void:
	var base := _school_frame(foot_y)
	var tall := Basis.from_scale(Vector3(1.0, EAVES / SCHOOL_TOP, 1.0))
	var st := SurfaceTool.new()
	var wall := func(a: Vector2, b: Vector2, scaled: bool) -> Transform3D:
		var wa := base * Vector3(a.x, 0, a.y)
		var wb := base * Vector3(b.x, 0, b.y)
		var at := _frame(Vector2(wa.x, wa.z), Vector2(wb.x, wb.z), foot_y)
		return at * Transform3D(tall, Vector3.ZERO) if scaled else at
	var gable_back := Vector2(-4.5, -16.2)
	st.append_from(_gable_mesh(gable_back.length()), 0, wall.call(gable_back, Vector2.ZERO, true))
	# The wing: windows with blind panels between them on the two lower floors.
	var w0 := Vector2(-4.1, -64.5)
	var w1 := Vector2(1.9, -16.0)
	var atlas := Atlas.new()
	atlas.xf = wall.call(w0, w1, true)
	st.append_from(_wing_mesh(w0.distance_to(w1), 17, [2, 4, 7, 9, 12, 14], true, atlas), 0, atlas.xf)
	var e0 := Vector2(-17.1, -61.9)
	var e1 := Vector2(-20.1, -72.4)
	atlas.xf = wall.call(e0, w0, true)
	st.append_from(_wing_mesh(e0.distance_to(w0), 3, [], false, atlas), 0, atlas.xf)
	atlas.xf = wall.call(e1, e0, true)
	st.append_from(_wing_mesh(e1.distance_to(e0), 3, [1], false, atlas), 0, atlas.xf)

	# The end block's hipped roof, and the annex with a terrace in front of it.
	var hip := Paint.new()
	var top := SCHOOL_TOP
	var r0 := Vector3(-13.3, top + 4.2, -67.8)
	var r1 := Vector3(2.0, top + 4.2, -71.0)
	var c0 := Vector3(-17.3, top, -61.6)
	var c1 := Vector3(-20.4, top, -72.6)
	hip.face(TILE, [c0, Vector3(0.0, top, -65.1), r1, r0], Vector3.UP)
	hip.face(TILE, [c1, Vector3(-3.0, top, -76.1), r1, r0], Vector3.UP)
	hip.face(TILE.darkened(0.1), [c0, c1, r0], Vector3.UP)
	for q in [Vector3(-13.0, 0, -66.6), Vector3(-7.0, 0, -68.6)]:
		hip.rect(Color(0.52, 0.36, 0.29), q.x, q.x + 1.3, top + 2.4, top + 5.4, q.z - 0.7, q.z, true)
	st.append_from(hip.st.commit(), 0, base * Transform3D(tall, Vector3.ZERO))
	var annex := Paint.new()
	annex.rect(YELLOW, 1.6, 9.6, 0.0, 8.9, 0.0, 4.4)
	annex.rect(OCHRE.darkened(0.2), 1.5, 9.7, 0.0, 0.7, 0.0, 4.5)
	annex.rect(CREAM, 1.5, 9.7, 8.5, 8.75, 0.0, 4.55)
	annex.face(Color(0.5, 0.48, 0.45), [Vector3(1.6, 8.92, 0), Vector3(9.6, 8.92, 0), Vector3(9.6, 8.92, 4.4), Vector3(1.6, 8.92, 4.4)], Vector3.UP)
	for e in [[1.55, 9.65, 4.2, 4.5], [1.55, 1.85, 0.1, 4.2], [9.35, 9.65, 0.1, 4.2]]:   # parapet with its red capping
		annex.rect(YELLOW, e[0], e[1], 8.9, 9.7, e[2], e[3], true)
		annex.rect(MANSARD, float(e[0]) - 0.06, float(e[1]) + 0.06, 9.7, 9.82, float(e[2]) - 0.06, float(e[3]) + 0.06, true)
	for x in [3.7, 7.4]:
		for y in [1.5, 5.6]:
			_window(annex, x, y, 1.25, 2.1, 4.4, false, false, CREAM)
	st.append_from(annex.st.commit(), 0, wall.call(e1, e0, true))

	var body := StaticBody3D.new()
	body.name = "SchoolCorner"
	root.add_child(body)
	# Traffic lights at the crossing, blinking amber at night.
	for s in [[-3.6, 3.9, -70.0], [-15.6, 3.6, 110.0]]:
		var t := Paint.new()
		t.rect(Color(0.45, 0.46, 0.47), -0.05, 0.05, 0.0, 3.4, -0.05, 0.05, true)
		t.rect(Color(0.05, 0.05, 0.055), -0.17, 0.17, 2.35, 3.35, 0.05, 0.3, true)
		for k in 3:
			var on := k == 1
			t.poly(Color(1.0, 0.6, 0.12, 0.0) if on else Color(0.12, 0.12, 0.12), StreetFacade._disc(0.0, 2.55 + k * 0.3, 0.11), 0.3, 0.32)
		var at := base * Transform3D(Basis(Vector3.UP, deg_to_rad(s[2])), Vector3(s[0], 0, s[1]))
		st.append_from(t.st.commit(), 0, at)
		_shape(body, Vector3(0.14, 3.0, 0.14), at * Transform3D(Basis(), Vector3(0, 1.5, 0)))
	# Young trees on the strip of lawn under the yard wall.
	var trees: Array = []
	for q in [Vector2(-10.8, -26.0), Vector2(-13.6, -35.0), Vector2(-17.6, -45.0), Vector2(-21.5, -55.0),
			Vector2(-14.2, -40.5), Vector2(-20.5, -50.0), Vector2(-25.5, -60.0), Vector2(-28.5, -68.0)]:
		var at := base * Vector3(q.x, 0, q.y)
		trees.append([at.x, at.z])
		_shape(body, Vector3(0.4, 3.0, 0.4), Transform3D(Basis(), at + Vector3(0, 1.5, 0)))
	OsmCity.sprite_trees(root, foot_y, trees, layers)
	_place(root, "SchoolSide", st.commit(), foot_y, 0.05, layers)
	_place(root, "SchoolSideAtlas", atlas.st.commit(), foot_y, 0.05, layers)


## Heights below are the school's own (eaves at SCHOOL_TOP), stretched by the caller.
static func _gable_mesh(len: float) -> ArrayMesh:
	var p := Paint.new()
	var wall := YELLOW.lightened(0.05)
	var eave := 13.2
	p.rect(wall, 0.0, len, 0.0, eave, -0.1, 0.14)
	p.rect(OCHRE.darkened(0.1), 0.0, len, 0.0, 0.7, 0.14, 0.2)
	# Weathered plaster: old patches, a hair in front of the wall.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 26:
		var x := rng.randf_range(0.3, len - 4.5)
		var y := rng.randf_range(1.2, eave - 1.6)
		p.rect(wall.darkened(rng.randf_range(0.02, 0.09)), x, x + rng.randf_range(1.2, 4.0), y, y + rng.randf_range(0.2, 1.1), 0.14, 0.142 + k * 0.0004)
	# Leftover wires and hooks from an old billboard.
	for y in [5.2, 8.6]:
		p.rect(wall.darkened(0.45), 4.0, 11.5, y, float(y) + 0.03, 0.15, 0.18)
	for x in [4.0, 11.5]:
		p.rect(wall.darkened(0.45), x, float(x) + 0.03, 5.2, 8.6, 0.15, 0.18)
	# Sheet-metal mansard with standing seams.
	p.rect(MANSARD, -0.05, len + 0.1, eave, SCHOOL_TOP, -0.1, 0.22)
	p.rect(MANSARD.darkened(0.25), -0.1, len + 0.15, eave - 0.12, eave + 0.05, 0.0, 0.4)
	var sx := 0.3
	while sx < len:
		p.rect(MANSARD.lightened(0.08), sx, sx + 0.06, eave + 0.05, SCHOOL_TOP, 0.22, 0.28)
		sx += 0.75
	p.rect(Color(0.72, 0.68, 0.58), len - 0.5, len - 0.38, 0.3, eave, 0.14, 0.3)   # rainpipe
	p.rect(WHITE, len - 1.6, len - 1.2, 4.6, 4.8, 0.14, 0.5)                          # camera
	return p.st.commit()


static func _wing_mesh(len: float, bays: int, blind: Array, long: bool, atlas: Atlas) -> ArrayMesh:
	var p := Paint.new()
	var bay := len / bays
	var eave := 13.2
	var z := 0.14
	var rng := RandomNumberGenerator.new()
	rng.seed = bays * 31
	# Flat walls; the bays come from the facade atlas, the belts stay solid.
	p.rect(OCHRE, 0.0, len, 0.0, 4.65, -0.1, z)
	p.rect(YELLOW.lightened(0.05), 0.0, len, 4.65, eave, -0.1, z)
	p.rect(OCHRE.lightened(0.15), 0.0, len, 4.4, 4.62, z, z + 0.42)
	for y in [4.62, 9.05, eave - 0.45]:
		p.rect(CREAM, 0.0, len, y, float(y) + 0.26, z, z + 0.24)
	p.rect(MANSARD, 0.0, len, eave, SCHOOL_TOP, -0.1, 0.1)
	p.rect(MANSARD.darkened(0.2), 0.0, len, eave - 0.15, eave + 0.1, z, z + 0.4)
	p.rect(MANSARD.darkened(0.1), 0.0, len, SCHOOL_TOP - 0.15, SCHOOL_TOP + 0.05, 0.1, 0.4)
	for i in bays:
		var x0 := bay * i
		var x1 := bay * (i + 1)
		var q := z + 0.005
		atlas.quad("wing_blind_ground" if i % 3 == 1 else "wing_ground", x0, x1, 0.0, 4.4, q, i % 3 != 1 and rng.randf() < 0.08)
		atlas.quad("wing_blind" if i in blind else "wing_upper", x0, x1, 4.88, 9.05, q, not i in blind and rng.randf() < 0.08)
		atlas.quad("wing_upper", x0, x1, 9.31, eave - 0.45, q, rng.randf() < 0.08)
		atlas.quad("dormer", x0, x1, eave + 0.1, SCHOOL_TOP - 0.15, 0.105, rng.randf() < 0.06)
	for x in [bay * 6.0, bay * 12.0]:
		if x < len - 1.0:
			p.rect(Color(0.45, 0.3, 0.26), x - 0.06, float(x) + 0.06, 0.3, eave, z, z + 0.45)
	if not long:
		return p.st.commit()
	# Tiled roof over the whole wing, roof hatches, chimneys in groups.
	var top := SCHOOL_TOP
	var ridge := Vector3(0, 4.2, -7.0)
	var l := Vector3(-3.0, top, 0.35)
	var r := Vector3(len + 6.0, top, 0.35)
	p.face(TILE, [l, r, r + ridge, l + ridge], Vector3.UP)
	p.face(TILE, [l + ridge, r + ridge, r + Vector3(0, 0, -14.0), l + Vector3(0, 0, -14.0)], Vector3.UP)
	p.rect(TILE.darkened(0.2), -3.0, len + 6.0, top + 4.15, top + 4.4, -6.85, -6.45, true)
	for x in [6.0, 13.0, 27.0, 35.0, 44.0]:
		var q0 := Vector3(x, top, 0.35) + ridge * 0.35 + Vector3(0, 0.05, 0.03)
		var q1 := Vector3(x, top, 0.35) + ridge * 0.45 + Vector3(0, 0.05, 0.03)
		p.face(Color(0.3, 0.38, 0.46), [q0, q0 + Vector3(0.7, 0, 0), q1 + Vector3(0.7, 0, 0), q1], Vector3.UP)
	for group in [[3.0, 3], [11.5, 5], [22.0, 4], [31.0, 5], [41.5, 3]]:
		var x: float = group[0]
		for k in int(group[1]):
			var w := 0.75 + 0.5 * float((k * 7 + int(x)) % 3)
			p.rect(Color(0.52, 0.36, 0.29), x, x + w, top + 2.2, top + 5.6, -5.9, -5.1, true)
			p.rect(Color(0.42, 0.33, 0.29), x - 0.06, x + w + 0.06, top + 5.6, top + 5.72, -5.96, -5.04, true)
			for c in int(w / 0.4):
				p.rect(Color(0.6, 0.32, 0.22), x + 0.1 + c * 0.4, x + 0.3 + c * 0.4, top + 5.72, top + 6.0, -5.6, -5.4, true)
			x += w + 0.35
	return p.st.commit()


## The yard between the wing and V Botanice: wall and gate, the red sports
## court, the shed. x runs along the wall towards the gable, -z is inside.
static func _school_yard(root: Node3D, foot_y: float, layers: int) -> void:
	var base := _school_frame(foot_y)
	var wa := base * Vector3(-16.6, 0, -61.0)
	var wb := base * Vector3(-4.7, 0, -16.4)
	var at := _frame(Vector2(wa.x, wa.z), Vector2(wb.x, wb.z), foot_y)
	var yl := Vector2(wa.x, wa.z).distance_to(Vector2(wb.x, wb.z))
	var gate := yl - 6.4
	var p := Paint.new()
	var flat := func(col: Color, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
		p.face(col, [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)], Vector3.UP)
	var wall := OCHRE.lightened(0.22)
	for part in [[0.0, gate], [gate + 3.6, yl]]:
		p.rect(wall, part[0], part[1], 0.0, 3.0, -0.2, 0.15, true)
		p.rect(OCHRE.darkened(0.25), part[0], part[1], 0.0, 0.45, 0.15, 0.2)
		p.rect(CREAM.darkened(0.1), float(part[0]) - 0.05, float(part[1]) + 0.05, 3.0, 3.14, -0.32, 0.28, true)
	var px := 0.0
	while px < gate - 1.0:
		p.rect(wall.lightened(0.1), px, px + 0.5, 0.0, 3.0, 0.15, 0.25)
		p.rect(wall.darkened(0.08), px + 0.9, px + 4.1, 0.75, 2.6, 0.15, 0.17)
		px += 4.6
	for gx in [gate - 0.6, gate + 3.6]:
		p.rect(wall, gx, float(gx) + 0.6, 0.0, 3.5, -0.3, 0.3, true)
		p.rect(CREAM.darkened(0.1), float(gx) - 0.08, float(gx) + 0.68, 3.5, 3.64, -0.38, 0.38, true)
	# Barred gate, so the yard shows through, and its paved drive.
	var iron := Color(0.2, 0.21, 0.22)
	for y in [0.15, 1.3, 2.5]:
		p.rect(iron, gate, gate + 3.6, y, float(y) + 0.08, -0.04, 0.04, true)
	for k in 25:
		p.rect(iron, gate + 0.03 + k * 0.147, gate + 0.06 + k * 0.147, 0.15, 2.75, -0.015, 0.015, true)
	p.rect(iron, gate + 1.75, gate + 1.85, 0.05, 2.8, -0.05, 0.05, true)
	for i in 9:
		for k in 14:
			flat.call(Color(0.46, 0.45, 0.43).darkened(0.12 * ((i + k) % 3)), gate - 0.4 + i * 0.5, gate + 0.08 + i * 0.5, 0.3 + k * 0.5, 0.78 + k * 0.5, 0.034)
	# Yard: asphalt, then the red court with its lines.
	flat.call(Color(0.2, 0.2, 0.21), 0.2, yl, -6.2, -0.2, 0.024)
	flat.call(Color(0.2, 0.2, 0.21), 0.2, 28.0, -9.2, -6.2, 0.024)
	flat.call(Color(0.55, 0.17, 0.17), 2.0, 26.0, -8.4, -1.0, 0.04)
	var ln := Color(0.85, 0.82, 0.78)
	for q in [[2.4, 25.6, -1.45, -1.37], [2.4, 25.6, -8.03, -7.95], [2.4, 2.48, -8.0, -1.4], [25.52, 25.6, -8.0, -1.4], [13.96, 14.04, -8.0, -1.4],
			[2.4, 6.4, -6.1, -6.02], [2.4, 6.4, -3.4, -3.32], [6.36, 6.44, -6.1, -3.32], [21.6, 25.6, -6.1, -6.02], [21.6, 25.6, -3.4, -3.32], [21.56, 21.64, -6.1, -3.32]]:
		flat.call(ln, q[0], q[1], q[2], q[3], 0.05)
	for ring in [[1.3, ln, 0.046], [1.22, Color(0.55, 0.17, 0.17), 0.054]]:
		var pts: Array = []
		for i in 20:
			var d := Vector2.from_angle(TAU * i / 20.0) * float(ring[0])
			pts.append(Vector3(14.0 + d.x, ring[2], -4.7 + d.y))
		p.face(ring[1], pts, Vector3.UP)
	var steel := Color(0.45, 0.46, 0.47)
	for s in [-1.0, 1.0]:   # hoops
		var hx: float = 14.0 + s * 11.9
		p.rect(steel, hx - 0.06, hx + 0.06, 0.0, 3.3, -4.76, -4.64, true)
		p.rect(WHITE, hx - s * 0.5 - 0.03, hx - s * 0.5 + 0.03, 2.8, 3.8, -5.55, -3.85, true)
		p.rect(steel, minf(hx, hx - s * 0.5), maxf(hx, hx - s * 0.5), 3.2, 3.28, -4.74, -4.66, true)
		p.rect(Color(0.8, 0.3, 0.1), hx - s * 0.75 - 0.22, hx - s * 0.75 + 0.22, 3.02, 3.06, -4.92, -4.48, true)
	px = 1.6
	while px <= 26.6:   # ball fence standing over the wall
		p.rect(steel, px - 0.03, px + 0.03, 0.0, 4.6, -0.68, -0.62, true)
		px += 5.0
	for y in [3.5, 4.05, 4.55]:
		p.rect(steel, 1.6, 26.6, y, float(y) + 0.03, -0.66, -0.64, true)
	# Shed with a corrugated roof, a skip and pallets behind it.
	p.rect(wall.darkened(0.15), 27.6, 37.0, 0.0, 2.3, -3.2, -0.5, true)
	for i in 24:
		p.rect(Color(0.5, 0.52, 0.54).darkened(0.15 * (i % 2)), 27.4 + i * 0.4, 27.8 + i * 0.4, 2.3, 2.42 + 0.04 * (i % 2), -3.5, -0.35, true)
	p.rect(Color(0.75, 0.45, 0.08), 29.0, 32.6, 0.15, 1.35, -5.8, -4.0, true)
	for k in 4:
		p.rect(Color(0.4, 0.29, 0.17), 34.0, 35.2, k * 0.16, k * 0.16 + 0.11, -5.4, -4.4, true)
	var st := SurfaceTool.new()
	st.append_from(p.st.commit(), 0, at)
	st.append_from(_car_mesh(CAR_COLORS[8], true), 0, at * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(gate - 1.9, 0, -3.4)))
	_place(root, "SchoolYard", st.commit(), foot_y, 0.1, layers)
	NoteSpot.make(root, at * Transform3D(Basis(), Vector3(gate + 1.8, 1.4, 0.1)), Vector3(3.6, 2.8, 0.4),
		"the school yard. bolted from the inside.")
