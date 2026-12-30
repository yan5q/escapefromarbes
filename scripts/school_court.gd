extends RefCounted
class_name SchoolCourt

## The court behind SSPŠ: through the gate on Preslova, through the
## carriageway and out between the school's back wings. Plan points marked
## "school" are in the school front's frame (x along the front, z to Preslova).

const LEVEL := 0.15                        # just over the street; the Arbes yard is 1.6 m higher
const PORTAL_L := 60.3                     # the carriageway's mouth in the back wall (school x)
const PORTAL_R := 64.2
const BACK_Z := -20.5
## Walkable court, then the way round its garden (school).
const EDGE := [
	Vector2(PORTAL_L, BACK_Z), Vector2(21.0, -21.3), Vector2(20.5, -23.6), Vector2(17.0, -22.9), Vector2(11.9, -49.7), Vector2(22.0, -52.0),
	Vector2(22.0, LOW_Z), Vector2(52.0, LOW_Z), Vector2(57.0, -53.5), Vector2(64.4, -47.0), Vector2(64.4, BACK_Z),
]
const LOW_Z := -56.0                       # front of the low building opposite
const GARDEN := Rect2(28.0, -47.5, 28.0, 21.4)      # x, z, size
const LOOP := [Vector2(58.4, -24.0), Vector2(26.4, -24.2), Vector2(26.0, -49.4), Vector2(58.2, -49.2), Vector2(58.4, -24.0)]
const DOOR_BAY := 8                        # window bay of the back door, counted from the gate
const TREES := [Vector2(41.5, -38.5), Vector2(31.0, -44.5), Vector2(53.0, -31.0)]

## Walls of the school's footprint that this and the street front draw instead.
static func replaces_wall(a: Vector3, b: Vector3) -> bool:
	for w in [[ArbesStreets.SCHOOL_A, ArbesStreets.SCHOOL_B], [Vector2(-32.36, 11.3), Vector2(-47.78, -29.47)]]:
		if Vector2(a.x, a.z).distance_to(w[0]) < 0.1 and Vector2(b.x, b.z).distance_to(w[1]) < 0.1:
			return true
	return false


## Trees of the inner block, with the court's own in place of the mapped ones.
static func trees() -> Array:
	var school := ArbesStreets._school_frame(0.0)
	var back := school.affine_inverse()
	var out: Array = []
	for t in OsmCity.data().get("school_trees", []):
		var q := back * Vector3(t[0], 0, t[1])
		var roofed := q.x > 20.5 and q.x < 53.5 and q.z < LOW_Z + 1.0 and q.z > LOW_Z - 23.5
		if not roofed and not Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), PackedVector2Array(EDGE)):
			out.append(t)
	for t: Vector2 in TREES:
		var w := school * Vector3(t.x, 0, t.y)
		out.append([w.x, w.z])
	return out


static func build(root: Node3D, foot_y: float, layers: int) -> void:
	# Everything below is in the school front's frame.
	var holder := Node3D.new()
	holder.name = "SchoolCourt"
	root.add_child(holder)
	holder.transform = ArbesStreets._school_frame(foot_y)
	var body := StaticBody3D.new()
	body.set_meta("material_id", "street")
	holder.add_child(body)
	var st := SurfaceTool.new()
	_carriageway(st, holder, body)
	_back_walls(st)
	_ground(st)
	_garden(st, holder, body, layers)
	_things(st, holder, body, layers)
	ArbesStreets._place(holder, "Court", st.commit(), foot_y, 0.08, layers)
	# Floor of the court, stopping at the back wall.
	ArbesStreets._shape(body, Vector3(56.0, 0.3, 36.5), Transform3D(Basis(), Vector3(38.0, LEVEL - 0.15, BACK_Z - 18.25)))
	for i in EDGE.size() - 1:
		_solid(body, (EDGE[i] + EDGE[i + 1]) * 0.5, Vector3((EDGE[i] as Vector2).distance_to(EDGE[i + 1]) + 0.3, 7.0, 0.3), (EDGE[i + 1] - EDGE[i]).angle())


static func _solid(body: StaticBody3D, at: Vector2, size: Vector3, angle := 0.0) -> void:
	ArbesStreets._shape(body, size, Transform3D(Basis(Vector3.UP, -angle), Vector3(at.x, LEVEL + size.y * 0.5, at.y)))


static func _carriageway(st: SurfaceTool, holder: Node3D, body: StaticBody3D) -> void:
	var p := ArbesStreets.Paint.new()
	var l0 := Vector3(73.75, 0.0, 0.1)
	var r0 := Vector3(77.05, 0.0, 0.1)
	var l1 := Vector3(PORTAL_L, LEVEL, BACK_Z - 0.1)
	var r1 := Vector3(PORTAL_R, LEVEL, BACK_Z - 0.1)
	var up0 := Vector3(0, 4.7, 0)
	var up1 := Vector3(0, 3.3, 0)
	var across := (r0 - l0).normalized()
	# Setts, a worn wheel track each side.
	for i in 30:
		for k in 6:
			var c := func(a: float, b: float) -> Vector3: return l0.lerp(l1, a).lerp(r0.lerp(r1, a), b) + Vector3(0, 0.02, 0)
			var g := 0.3 + 0.08 * float((i * 7 + k * 3) % 4) / 3.0 - (0.05 if k == 1 or k == 4 else 0.0)
			p.face(Color(g, g * 0.97, g * 0.93), [c.call(i / 30.0, k / 6.0), c.call(i / 30.0, (k + 0.96) / 6.0),
				c.call((i + 0.94) / 30.0, (k + 0.96) / 6.0), c.call((i + 0.94) / 30.0, k / 6.0)], Vector3.UP)
	p.face(Color(0.16, 0.16, 0.16), [l0 + Vector3(0, 0.005, 0), r0 + Vector3(0, 0.005, 0), r1 + Vector3(0, 0.005, 0), l1 + Vector3(0, 0.005, 0)], Vector3.UP)
	for side in [[l0, l1, across], [r0, r1, -across]]:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		var dado := Vector3(0, 1.3, 0)
		p.face(ArbesStreets.OCHRE.darkened(0.2), [a, b, b + dado, a + dado], side[2])
		p.face(ArbesStreets.CREAM.darkened(0.12), [a + dado, b + dado, b + up1, a + up0], side[2])
		for t in [0.2, 0.4, 0.6, 0.8]:      # pilaster strips
			var q := a.lerp(b, t) + (side[2] as Vector3) * 0.06
			var along := (b - a).normalized() * 0.25
			var h: Vector3 = up0.lerp(up1, t)
			p.face(ArbesStreets.CREAM, [q - along, q + along, q + along + h, q - along + h], side[2])
		var mid := (a + b) * 0.5 - (side[2] as Vector3) * 0.15
		var flat := Vector2(b.x - a.x, b.z - a.z)
		ArbesStreets._shape(body, Vector3(flat.length(), 7.0, 0.3), Transform3D(Basis(Vector3.UP, -flat.angle()), Vector3(mid.x, 3.0, mid.z)))
	p.face(ArbesStreets.CREAM.darkened(0.2), [l0 + up0, r0 + up0, r1 + up1, l1 + up1], Vector3.DOWN)
	# Ramp: a slab whose top runs from the street to the court.
	var from := (l0 + r0) * 0.5
	var to := (l1 + r1) * 0.5
	var fwd := (to - from).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var basis := Basis(right, right.cross(fwd), -fwd)
	ArbesStreets._shape(body, Vector3(5.5, 0.4, from.distance_to(to) + 1.2), Transform3D(basis, (from + to) * 0.5 - basis.y * 0.2))
	for t in [0.22, 0.75]:
		var at := from.lerp(to, t) + Vector3(0, up0.lerp(up1, t).y - 0.12, 0)
		p.rect(Color(1.0, 0.82, 0.55, 0.0), at.x - 0.22, at.x + 0.22, at.y - 0.06, at.y + 0.06, at.z - 0.22, at.z + 0.22, true)
		var lamp := OmniLight3D.new()
		lamp.position = at - Vector3(0, 0.5, 0)
		lamp.light_color = Color(1.0, 0.78, 0.5)
		lamp.light_energy = 1.3
		lamp.omni_range = 8.0
		holder.add_child(lamp)
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)


## The court side is plainer than the street: cream walls, five even rows of
## white windows between flat pilasters, a tiled roof straight on the eaves.
static func _back_walls(st: SurfaceTool) -> void:
	for w in [
		[Vector2(64.6, -20.45), Vector2(21.0, -21.4), 15, Vector2(0.4, 4.3)],
		[Vector2(21.0, -21.4), Vector2(20.5, -23.6), 0, Vector2.ZERO], [Vector2(20.5, -23.6), Vector2(17.0, -22.9), 1, Vector2.ZERO],
		[Vector2(17.0, -22.9), Vector2(11.7, -49.9), 10, Vector2.ZERO], [Vector2(11.7, -49.9), Vector2(19.6, -51.5), 3, Vector2.ZERO],
		[Vector2(19.6, -51.5), Vector2(32.4, -83.0), 12, Vector2.ZERO],
	]:
		st.append_from(_court_wall((w[0] as Vector2).distance_to(w[1]), w[2], w[3]), 0, ArbesStreets._frame(w[0], w[1], LEVEL))
	# Roof of the street wing on this side, its brick chimneys and aerials.
	var p := ArbesStreets.Paint.new()
	var eave := ArbesStreets.EAVES
	p.face(ArbesStreets.TILE, [Vector3(21.0, eave, -21.9), Vector3(65.0, eave, -20.9), Vector3(65.0, eave + 7.1, -7.0), Vector3(21.0, eave + 7.1, -7.0)], Vector3(0, 1, -0.4))
	p.rect(Color(0.62, 0.16, 0.13), 21.0, 65.0, eave - 0.05, eave + 0.15, -21.9, -20.5, true)
	for c in [[56.0, 2.2], [51.0, 1.3], [47.5, 1.9], [41.0, 2.6], [27.0, 1.8]]:
		var x: float = c[0]
		p.rect(Color(0.55, 0.38, 0.29), x, x + float(c[1]), eave + 3.0, eave + 8.4, -13.4, -12.2, true)
		p.rect(Color(0.45, 0.34, 0.29), x - 0.1, x + float(c[1]) + 0.1, eave + 8.4, eave + 8.6, -13.5, -12.1, true)
	for x in [49.4, 50.2, 50.9]:
		p.rect(Color(0.5, 0.52, 0.53), x, float(x) + 0.08, eave + 5.0, eave + 11.5, -11.6, -11.5, true)
		p.rect(ArbesStreets.WHITE, x - 0.12, float(x) + 0.2, eave + 9.4, eave + 11.4, -11.75, -11.55, true)
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)


## `gap` is an opening at the foot of the wall, 3.3 m high (the carriageway).
static func _court_wall(len: float, bays: int, gap: Vector2) -> ArrayMesh:
	var p := ArbesStreets.Paint.new()
	var h := ArbesStreets.EAVES - LEVEL
	var row := h / 5.0
	var wall := Color(0.8, 0.73, 0.6)
	var light := Color(0.87, 0.81, 0.69)
	var z := 0.14
	var rng := RandomNumberGenerator.new()
	rng.seed = int(len * 100.0)
	for run in ([[0.0, gap.x], [gap.y, len]] if gap.y > 0.0 else [[0.0, len]]):
		p.rect(wall, run[0], run[1], 0.0, 3.3, -0.2, z)
		p.rect(wall.darkened(0.3), run[0], run[1], 0.0, 0.7, z, z + 0.07)
		var y := 0.8
		while y < 3.2:      # ashlar joints on the ground floor
			p.rect(light.darkened(0.04), run[0], run[1], y, y + 0.44, z, z + 0.03)
			y += 0.5
	p.rect(wall, 0.0, len, 3.3, h, -0.2, z)
	if gap.y > 0.0:
		p.rect(light, gap.x - 0.25, gap.y + 0.25, 3.3, 3.62, z, z + 0.14)
		for x in [gap.x - 0.25, gap.y]:
			p.rect(light, x, float(x) + 0.25, 0.0, 3.3, z, z + 0.12)
	for f in [1, 3, 4]:
		p.rect(light, 0.0, len, f * row - 0.32, f * row - 0.04, z, z + 0.26)
	p.rect(light, 0.0, len, h - 0.4, h, z, z + 0.36)
	if bays > 0:
		var bay := len / bays
		for i in bays + 1:      # pilasters through the middle floors
			var x := clampf(i * bay, 0.24, len - 0.24)
			p.rect(light, x - 0.24, x + 0.24, row, h - 0.4, z, z + 0.1)
		for i in bays:
			var cx := bay * (i + 0.5)
			for f in 5:
				if f == 0 and (cx < gap.y + 0.9 or i == DOOR_BAY and gap.y > 0.0):
					continue
				var lit := rng.randf() < 0.05
				ArbesStreets._window(p, cx, f * row + 1.2, minf(1.3, bay * 0.5), 2.15 if f < 4 else 1.95, z, false, lit, light)
				if f == 1 or f == 2:   # sunk panel under the sill
					p.rect(wall.darkened(0.07), cx - 0.6, cx + 0.6, f * row + 0.15, f * row + 0.85, z, z + 0.02)
	p.rect(Color(0.66, 0.52, 0.4), len - 0.3, len - 0.17, 0.2, h, z, z + 0.24)
	return p.st.commit()


static func _rect(p: ArbesStreets.Paint, col: Color, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	p.face(col, [Vector3(x0, LEVEL + y, z0), Vector3(x1, LEVEL + y, z0), Vector3(x1, LEVEL + y, z1), Vector3(x0, LEVEL + y, z1)], Vector3.UP)


## A painted line on the asphalt.
static func _line(p: ArbesStreets.Paint, a: Vector2, b: Vector2) -> void:
	var s := (b - a).orthogonal().normalized() * 0.06
	ArbesPark._flat(p, Color(0.78, 0.78, 0.76), [a - s, b - s, b + s, a + s], LEVEL + 0.03)


static func _ground(st: SurfaceTool) -> void:
	var p := ArbesStreets.Paint.new()
	ArbesPark._flat(p, Color(0.2, 0.2, 0.22), [Vector2(66.0, BACK_Z), Vector2(20.0, BACK_Z), Vector2(11.0, -50.0), Vector2(11.5, LOW_Z), Vector2(66.0, LOW_Z)], LEVEL + 0.012)
	# Cobbled lanes on three sides of the garden.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for lane in [[23.5, 28.0, -52.0, -26.0], [28.0, 56.0, -51.5, -47.5], [56.0, 64.4, -53.0, BACK_Z]]:
		var x: float = lane[0]
		while x < float(lane[1]) - 0.1:
			var z: float = lane[2]
			while z < float(lane[3]) - 0.1:
				var g := rng.randf_range(0.36, 0.46)
				_rect(p, Color(g, g * 0.97, g * 0.92), x, minf(x + 0.46, lane[1]), z, minf(z + 0.46, lane[3]), 0.02)
				z += 0.5
			x += 0.5
	# Bays: slanted along the back wing, straight in front of the low building.
	for i in 8:
		var z := -27.0 - i * 3.0
		_line(p, Vector2(23.2, z), Vector2(17.4 - i * 0.55, z - 2.4))
	_line(p, Vector2(23.2, -27.0), Vector2(23.2, -48.0))
	for i in 10:
		_line(p, Vector2(24.5 + i * 2.8, -51.7), Vector2(24.5 + i * 2.8, LOW_Z + 0.2))
	_line(p, Vector2(24.5, -51.7), Vector2(49.7, -51.7))
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)


static func _garden(st: SurfaceTool, holder: Node3D, body: StaticBody3D, layers: int) -> void:
	var p := ArbesStreets.Paint.new()
	var x0 := GARDEN.position.x
	var x1 := GARDEN.end.x
	var z0 := GARDEN.position.y
	var z1 := GARDEN.end.y
	_rect(p, ArbesPark.STONE.darkened(0.35), x0 - 0.15, x1 + 0.15, z0 - 0.15, z1 + 0.15, 0.03)
	_rect(p, ArbesPark.GRASS, x0, x1, z0, z1, 0.045)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 46:
		var q := Vector2(rng.randf_range(x0 + 1.5, x1 - 1.5), rng.randf_range(z0 + 1.5, z1 - 1.5))
		ArbesPark._flat(p, ArbesPark.SNOW.lerp(ArbesPark.GRASS, rng.randf_range(0.0, 0.5)), ArbesPark._circle(q, rng.randf_range(0.4, 1.3), 7), LEVEL + 0.05 + i * 0.0001)
	# The trodden path winding round the tree from the school's side.
	var path := [Vector2(44.0, -26.1), Vector2(46.0, -30.0), Vector2(49.0, -34.0), Vector2(48.5, -40.0), Vector2(44.0, -44.0), Vector2(37.0, -44.0), Vector2(33.0, -40.0), Vector2(33.0, -33.5), Vector2(37.5, -30.0), Vector2(44.0, -29.0)]
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var s := (b - a).orthogonal().normalized() * 0.75
		ArbesPark._flat(p, ArbesPark.GRAVEL.darkened(0.1), [a - s, b - s, b + s, a + s], LEVEL + 0.06 + i * 0.0005)
		ArbesPark._flat(p, ArbesPark.GRAVEL.darkened(0.1), ArbesPark._circle(b, 0.75, 10), LEVEL + 0.0655)
	# A six-sided bench round the big tree.
	var trunk: Vector2 = TREES[0]
	for i in 6:
		var a := trunk + Vector2.from_angle(TAU * i / 6.0) * 1.5
		var b := trunk + Vector2.from_angle(TAU * (i + 1) / 6.0) * 1.5
		ArbesPark._block(p, LEVEL, (a + b) * 0.5, (b - a).angle(), Vector3(1.75, 0.07, 0.5), Color(0.25, 0.4, 0.27) if i % 3 else Color(0.5, 0.36, 0.22), 0.42)
		ArbesPark._block(p, LEVEL, a, (b - a).angle(), Vector3(0.12, 0.42, 0.4), Color(0.3, 0.22, 0.15), 0.0)
	_solid(body, trunk, Vector3(2.9, 0.5, 2.9))
	# The children's wooden house, red bins, a flower pot.
	var hut := Vector2(47.5, -30.6)
	var boards := Color(0.66, 0.33, 0.14)
	for k in 4:
		ArbesPark._block(p, LEVEL, hut, 0.12, Vector3(2.5, 0.27, 1.9), boards.darkened(0.08 * (k % 2)), k * 0.28)
	for q in [Vector2(-1.15, -0.85), Vector2(1.15, -0.85), Vector2(1.15, 0.85), Vector2(-1.15, 0.85)]:
		ArbesPark._block(p, LEVEL, hut + (q as Vector2).rotated(0.12), 0.12, Vector3(0.14, 2.0, 0.14), boards.darkened(0.3), 0.0)
	for k in 5:
		ArbesPark._block(p, LEVEL, hut, 0.12, Vector3(3.1, 0.12, 2.5 - k * 0.5), Color(0.24, 0.2, 0.18), 2.0 + k * 0.12)
	_solid(body, hut, Vector3(2.6, 2.4, 2.0), 0.12)
	for q in [Vector2(52.6, -39.0), Vector2(44.6, -28.0)]:
		ArbesPark._block(p, LEVEL, q, 0.3, Vector3(0.45, 0.85, 0.45), Color(0.6, 0.1, 0.09), 0.0)
	ArbesPark._turned(p, Color(0.7, 0.32, 0.16), Vector3(51.0, LEVEL, -42.0), [Vector2(0.2, 0.0), Vector2(0.32, 0.4), Vector2(0.0, 0.4)], 9)
	for q in [[Vector2(36.6, -34.2), Vector2(1.0, 0.0)], [Vector2(43.5, -42.0), Vector2(-0.4, 0.9)]]:
		var face: Vector2 = (q[1] as Vector2).normalized()
		ArbesPark._bench(p, LEVEL, q[0], face)
		_solid(body, q[0], Vector3(1.9, 0.9, 0.6), face.angle() + PI * 0.5)
	for t: Vector2 in TREES:
		_solid(body, t, Vector3(0.6, 3.0, 0.6))
	# Grey picket fence all round (a gap on the school's side), a tall hedge
	# inside it towards the parked cars.
	var picket := Color(0.42, 0.43, 0.44)
	for e in [[Vector2(x0, z0), Vector2(x1, z0)], [Vector2(x0, z0), Vector2(x0, z1)], [Vector2(x1, z0), Vector2(x1, z1)],
			[Vector2(x0, z1), Vector2(42.6, z1)], [Vector2(45.2, z1), Vector2(x1, z1)]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var d := (b - a).normalized()
		for h in [0.25, 0.8]:
			ArbesPark._block(p, LEVEL, (a + b) * 0.5, d.angle(), Vector3(a.distance_to(b), 0.07, 0.04), picket.darkened(0.2), h)
		for i in int(a.distance_to(b) / 0.24):
			ArbesPark._block(p, LEVEL, a + d * (0.12 + i * 0.24), d.angle(), Vector3(0.11, 1.05, 0.03), picket, 0.0)
		_solid(body, (a + b) * 0.5, Vector3(a.distance_to(b), 1.2, 0.2), d.angle())
	for h in [[Vector2(40.0, z0 + 0.8), 19.0, 0.0], [Vector2(x0 + 0.8, -38.0), 15.0, PI * 0.5]]:
		ArbesPark._block(p, LEVEL, h[0], h[2], Vector3(h[1], 1.95, 1.0), Color(0.12, 0.2, 0.1), 0.0)
		ArbesPark._block(p, LEVEL, h[0], h[2], Vector3(float(h[1]) - 0.1, 0.05, 0.85), ArbesPark.SNOW, 1.95)
	# A small bust on a post, a lamp.
	ArbesPark._block(p, LEVEL, Vector2(52.0, -29.4), 0.0, Vector3(0.5, 1.2, 0.5), ArbesPark.STONE, 0.0)
	ArbesPark._block(p, LEVEL, Vector2(52.0, -29.4), 0.0, Vector3(0.3, 0.4, 0.3), Color(0.2, 0.27, 0.23), 1.2)
	_solid(body, Vector2(52.0, -29.4), Vector3(0.5, 1.6, 0.5))
	for q in [Vector2(46.0, -27.0), Vector2(27.2, -48.6), Vector2(57.2, -46.2)]:
		ArbesPark._lamp(p, holder, LEVEL, q, layers)
		_solid(body, q, Vector3(0.2, 3.5, 0.2))
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)


static func _things(st: SurfaceTool, holder: Node3D, body: StaticBody3D, layers: int) -> void:
	var p := ArbesStreets.Paint.new()
	# Garden wall by the gate and round the corner with the skips.
	for i in [8, 9]:
		var a: Vector2 = EDGE[i - 1] if i == 8 else EDGE[9]
		var b: Vector2 = EDGE[9] if i == 8 else EDGE[10]
		ArbesPark._block(p, LEVEL, (a + b) * 0.5, (b - a).angle(), Vector3(a.distance_to(b) + 0.3, 2.2, 0.3), Color(0.6, 0.57, 0.52), 0.0)
		ArbesPark._block(p, LEVEL, (a + b) * 0.5, (b - a).angle(), Vector3(a.distance_to(b) + 0.4, 0.12, 0.45), Color(0.72, 0.7, 0.66), 2.2)
	for s in [[Vector2(59.2, -50.2), 0.6, Color(0.72, 0.16, 0.1)], [Vector2(62.2, -47.0), 1.2, Color(0.76, 0.26, 0.1)], [Vector2(62.3, -43.4), 1.55, Color(0.66, 0.1, 0.16)]]:
		ArbesPark._block(p, LEVEL, s[0], s[1], Vector3(2.8, 1.2, 1.6), s[2], 0.1)
		ArbesPark._block(p, LEVEL, s[0], s[1], Vector3(2.5, 0.12, 1.3), Color(0.5, 0.44, 0.36), 1.24)
		_solid(body, s[0], Vector3(2.8, 1.4, 1.6), s[1])
	for k in 5:      # stacked planks along the wall
		ArbesPark._block(p, LEVEL, Vector2(63.7, -37.5), PI * 0.5, Vector3(4.0 - k * 0.3, 0.14, 0.9 - k * 0.1), Color(0.6, 0.48, 0.3).darkened(0.08 * (k % 2)), k * 0.15)
	_solid(body, Vector2(63.7, -37.5), Vector3(4.0, 0.8, 0.9), PI * 0.5)
	# Bins along the school, the back door with its steps and railing.
	for i in 6:
		var q := Vector2(57.3 - i * 1.25, -21.3)
		ArbesPark._block(p, LEVEL, q, 0.0, Vector3(1.1, 1.1, 0.8), [Color(0.12, 0.14, 0.13), Color(0.1, 0.25, 0.5), Color(0.75, 0.6, 0.1)][i % 3], 0.06)
		ArbesPark._block(p, LEVEL, q, 0.0, Vector3(1.14, 0.08, 0.86), Color(0.08, 0.09, 0.09), 1.16)
	_solid(body, Vector2(54.2, -21.3), Vector3(7.4, 1.25, 0.9))
	var door := 64.6 - 43.6 / 15.0 * (DOOR_BAY + 0.5)
	ArbesPark._block(p, LEVEL, Vector2(door, -20.95), 0.0, Vector3(1.9, 2.75, 0.16), ArbesStreets.CREAM, 0.6)
	ArbesPark._block(p, LEVEL, Vector2(door, -21.02), 0.0, Vector3(1.5, 2.5, 0.12), ArbesStreets.WOOD, 0.62)
	ArbesPark._block(p, LEVEL, Vector2(door, -21.08), 0.0, Vector3(1.1, 0.6, 0.06), Color(0.9, 0.72, 0.45, 0.0), 2.3)
	for k in 4:
		ArbesPark._block(p, LEVEL, Vector2(door - k * 0.35, -21.9), 0.0, Vector3(2.6 + (3 - k) * 0.7 - 1.0, 0.15, 1.8), Color(0.5, 0.49, 0.46), k * 0.15)
	for x in [door - 1.6, door, door + 1.4]:
		ArbesPark._block(p, LEVEL, Vector2(x, -22.75), 0.0, Vector3(0.05, 1.0, 0.05), ArbesStreets.WHITE.darkened(0.2), 0.55)
	ArbesPark._block(p, LEVEL, Vector2(door - 0.1, -22.75), 0.0, Vector3(3.05, 0.05, 0.05), ArbesStreets.WHITE.darkened(0.2), 1.52)
	_solid(body, Vector2(door - 0.3, -21.9), Vector3(3.9, 0.6, 1.9))
	NoteSpot.make(holder, Transform3D(Basis(), Vector3(door, LEVEL + 1.8, -21.05)), Vector3(1.6, 2.6, 0.3), "the back door. it says 'pull'. it lies.")
	# The low building opposite: pale walls, a wide flat roof with rooflights.
	var wall := Color(0.8, 0.76, 0.66)
	p.rect(wall, 22.0, 52.0, LEVEL, LEVEL + 5.6, LOW_Z - 22.0, LOW_Z, true)
	p.rect(wall.darkened(0.3), 22.0, 52.0, LEVEL, LEVEL + 0.6, LOW_Z, LOW_Z + 0.08)
	p.rect(Color(0.2, 0.18, 0.18), 21.7, 52.3, LEVEL + 5.6, LEVEL + 5.85, LOW_Z - 22.2, LOW_Z + 0.4, true)
	p.rect(Color(0.13, 0.12, 0.14), 21.7, 29.0, LEVEL + 5.85, LEVEL + 5.9, LOW_Z - 22.2, LOW_Z + 0.4, true)
	for r in [[35.0, 43.0, -7.0], [33.0, 46.0, -16.5]]:
		p.rect(Color(0.6, 0.66, 0.7), r[0], r[1], LEVEL + 5.85, LEVEL + 6.5, LOW_Z + float(r[2]) - 1.6, LOW_Z + float(r[2]), true)
		for k in 8:
			var rx: float = lerpf(r[0], r[1], k / 7.0)
			p.rect(ArbesStreets.WHITE.darkened(0.25), rx - 0.05, rx + 0.05, LEVEL + 5.85, LEVEL + 6.54, LOW_Z + float(r[2]) - 1.64, LOW_Z + float(r[2]) + 0.04, true)
	p.rect(Color(0.6, 0.66, 0.7), 24.5, 26.5, LEVEL + 5.9, LEVEL + 6.5, LOW_Z - 17.0, LOW_Z - 5.0, true)
	# A bright duct across the roof, solar panels.
	p.rect(Color(0.66, 0.68, 0.7), 30.0, 50.0, LEVEL + 6.0, LEVEL + 6.35, LOW_Z - 11.6, LOW_Z - 11.25, true)
	p.rect(Color(0.66, 0.68, 0.7), 30.0, 30.35, LEVEL + 6.0, LEVEL + 6.35, LOW_Z - 19.0, LOW_Z - 11.25, true)
	p.rect(Color(0.08, 0.09, 0.13), 47.5, 50.5, LEVEL + 5.9, LEVEL + 6.6, LOW_Z - 20.0, LOW_Z - 13.0, true)
	var side := ArbesStreets.Paint.new()     # its gable: three tall windows, a big brown door
	for x in [3.0, 5.7, 8.4]:
		ArbesStreets._window(side, x, 1.3, 1.6, 2.9, 0.0, false, false, wall.lightened(0.2))
	side.rect(wall.lightened(0.2), 12.6, 16.0, 0.0, 3.5, 0.0, 0.1)
	side.rect(Color(0.2, 0.12, 0.09), 12.85, 15.75, 0.0, 3.25, 0.0, 0.14)
	for x in [13.55, 14.28, 15.0]:
		side.rect(Color(0.12, 0.07, 0.05), x, float(x) + 0.05, 0.0, 3.25, 0.0, 0.17)
	st.append_from(side.st.commit(), 0, ArbesStreets._frame(Vector2(52.0, LOW_Z), Vector2(52.0, LOW_Z - 22.0), LEVEL))
	var win := ArbesStreets.Paint.new()
	for i in 9:
		if i == 4:
			win.rect(ArbesStreets.WOOD, 14.0, 16.4, 0.0, 2.8, 0.0, 0.1)
			win.rect(wall.lightened(0.3), 13.8, 16.6, 2.8, 3.0, 0.0, 0.16)
		else:
			ArbesStreets._window(win, 1.8 + i * 3.3, 1.2, 1.7, 2.7, 0.0, false, i == 6, wall.lightened(0.2))
	st.append_from(win.st.commit(), 0, Transform3D(Basis(), Vector3(22.0, LEVEL, LOW_Z)))
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)
	# Parked: the white van in its corner, three cars overnight.
	var van := ArbesStreets.Paint.new()
	var white := Color(0.88, 0.88, 0.86)
	van.poly(white, PackedVector2Array([Vector2(-2.7, 0.35), Vector2(2.6, 0.35), Vector2(2.7, 0.9), Vector2(2.35, 1.15), Vector2(1.6, 2.2), Vector2(1.3, 2.4), Vector2(-2.7, 2.4)]), -1.0, 1.0, true)
	van.poly(ArbesStreets.GLASS, PackedVector2Array([Vector2(0.75, 1.3), Vector2(2.0, 1.3), Vector2(1.5, 2.1), Vector2(0.75, 2.1)]), -1.02, 1.02, true)
	van.face(ArbesStreets.GLASS, [Vector3(2.33, 1.22, -0.85), Vector3(2.33, 1.22, 0.85), Vector3(1.68, 2.14, 0.85), Vector3(1.68, 2.14, -0.85)], Vector3(1, 0.7, 0))
	van.rect(ArbesPark.SNOW, -2.5, 1.2, 2.4, 2.46, -0.85, 0.85, true)
	for wx in [-1.75, 1.75]:
		van.poly(Color(0.05, 0.05, 0.055), StreetFacade._disc(wx, 0.36, 0.36), -1.03, 1.03, true)
	st.append_from(van.st.commit(), 0, Transform3D(Basis(Vector3.UP, 0.12), Vector3(17.6, LEVEL, -49.0)))
	_solid(body, Vector2(17.6, -49.0), Vector3(5.4, 2.4, 2.0), -0.12)
	for c in [[Vector2(28.7, -53.9), PI * 0.5, 3, true], [Vector2(48.3, -53.9), -PI * 0.5, 9, false], [Vector2(19.0, -33.6), 0.39, 6, false]]:
		var at := Vector3(c[0].x, LEVEL, c[0].y)
		st.append_from(ArbesStreets._car_mesh(ArbesStreets.CAR_COLORS[c[2]], c[3]), 0, Transform3D(Basis(Vector3.UP, c[1]), at))
		_solid(body, c[0], Vector3(4.3, 1.5, 1.75), -float(c[1]))
