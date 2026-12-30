extends RefCounted
class_name SchoolCourt

## The court behind SSPŠ: through the gate on Preslova, up the sloping
## carriageway and out between the school's back wings. Plan points marked
## "school" are in the school front's frame (x along the front, z to Preslova).

const LEVEL := 1.795                       # above the street: the block's inner ground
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
const TREES := [Vector2(41.5, -38.5), Vector2(31.0, -44.5), Vector2(53.0, -31.0)]
## The school's wing on Preslova, where the carriageway runs below the court's level.
const STREET_WING := [Vector2(-60.0, 45.0), Vector2(-28.0, 20.0), Vector2(-32.1, 11.4), Vector2(-47.9, -29.6), Vector2(-60.0, -46.0),
	Vector2(-85.0, -46.0), Vector2(-85.0, -20.0)]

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
		if not Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), PackedVector2Array(EDGE)):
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


static func _back_walls(st: SurfaceTool) -> void:
	var tall := (ArbesStreets.EAVES - LEVEL) / ArbesStreets.SCHOOL_TOP
	var stretch := Transform3D(Basis.from_scale(Vector3(1.0, tall, 1.0)), Vector3.ZERO)
	# Back of the street wing: the bay over the carriageway, then the rest.
	var bay := Vector2(59.9, BACK_Z)
	st.append_from(ArbesStreets._wing_mesh(38.9, 14, [2, 6, 10], false), 0, ArbesStreets._frame(bay, Vector2(21.0, -21.4), LEVEL) * stretch)
	st.append_from(ArbesStreets._wing_mesh(27.4, 10, [3, 7], false), 0, ArbesStreets._frame(Vector2(17.0, -22.9), Vector2(11.7, -49.9), LEVEL) * stretch)
	var p := ArbesStreets.Paint.new()
	var eave := 13.2 * tall
	var top := ArbesStreets.EAVES - LEVEL
	p.rect(ArbesStreets.OCHRE, 0.0, 0.42, 0.0, 3.3, -0.2, 0.14)
	p.rect(ArbesStreets.OCHRE, 4.28, 4.72, 0.0, 3.3, -0.2, 0.14)
	p.rect(ArbesStreets.OCHRE, 0.0, 4.72, 3.25, 4.65 * tall, -0.2, 0.14)
	p.rect(ArbesStreets.YELLOW, 0.0, 4.72, 4.65 * tall, eave, -0.2, 0.14)
	p.rect(ArbesStreets.MANSARD, 0.0, 4.72, eave, top, -0.2, 0.1)
	p.rect(ArbesStreets.CREAM, 0.0, 4.72, 4.62 * tall, 4.62 * tall + 0.3, 0.14, 0.38)
	for s in [0.2, 4.28]:                  # stone frame of the mouth
		p.rect(ArbesStreets.CREAM, s, float(s) + 0.24, 0.0, 3.3, 0.14, 0.24)
	p.rect(ArbesStreets.CREAM, 0.2, 4.52, 3.25, 3.55, 0.14, 0.28)
	for y in [5.6, 10.0]:
		for x in [1.3, 3.4]:
			ArbesStreets._window(p, x, float(y) * tall, 1.2, 2.5, 0.14, false, y > 9.0 and x > 2.0, ArbesStreets.CREAM)
	st.append_from(p.st.commit(), 0, ArbesStreets._frame(Vector2(64.6, -20.4), bay, LEVEL))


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
	# Hexagonal stone ring, a bench by it.
	var ring := Vector2(41.0, -34.4)
	for i in 6:
		var a := ring + Vector2.from_angle(TAU * i / 6.0) * 1.6
		var b := ring + Vector2.from_angle(TAU * (i + 1) / 6.0) * 1.6
		ArbesPark._block(p, LEVEL, (a + b) * 0.5, (b - a).angle(), Vector3(1.75, 0.45, 0.45), ArbesPark.STONE.darkened(0.06 * (i % 3)), 0.0)
	ArbesPark._flat(p, Color(0.12, 0.1, 0.09), ArbesPark._circle(ring, 1.4, 6), LEVEL + 0.12)
	_solid(body, ring, Vector3(3.0, 0.5, 3.0))
	for q in [[Vector2(36.6, -34.2), Vector2(1.0, 0.0)], [Vector2(43.5, -42.0), Vector2(-0.4, 0.9)]]:
		var face: Vector2 = (q[1] as Vector2).normalized()
		ArbesPark._bench(p, LEVEL, q[0], face)
		_solid(body, q[0], Vector3(1.9, 0.9, 0.6), face.angle() + PI * 0.5)
	for t: Vector2 in TREES:
		_solid(body, t, Vector3(0.6, 3.0, 0.6))
	# Greenhouse: white frame, dull glass, a ridge roof.
	var gx := 49.2
	var gz := -45.9
	for x in 8:
		for z in [gz, gz + 2.8]:
			p.rect(ArbesStreets.WHITE, gx + x * 0.86, gx + x * 0.86 + 0.06, LEVEL, LEVEL + 1.7, float(z) - 0.03, float(z) + 0.03, true)
	var glass := Color(0.4, 0.47, 0.5)
	for z in [[gz, Vector3.FORWARD], [gz + 2.8, Vector3.BACK]]:
		p.face(glass, [Vector3(gx, LEVEL, z[0]), Vector3(gx + 6.1, LEVEL, z[0]), Vector3(gx + 6.1, LEVEL + 1.7, z[0]), Vector3(gx, LEVEL + 1.7, z[0])], z[1])
	for x in [[gx, Vector3.LEFT], [gx + 6.1, Vector3.RIGHT]]:
		p.face(glass, [Vector3(x[0], LEVEL, gz), Vector3(x[0], LEVEL, gz + 2.8), Vector3(x[0], LEVEL + 1.7, gz + 2.8), Vector3(x[0], LEVEL + 2.5, gz + 1.4), Vector3(x[0], LEVEL + 1.7, gz)], x[1])
	for i in 8:
		for s in [[gz, gz + 1.4], [gz + 2.8, gz + 1.4]]:
			var a := Vector3(gx + i * 0.76, LEVEL + 1.7, s[0])
			var b := Vector3(gx + i * 0.76, LEVEL + 2.5, s[1])
			p.face(glass.lightened(0.15), [a, a + Vector3(0.68, 0, 0), b + Vector3(0.68, 0, 0), b], Vector3.UP)
			p.face(ArbesStreets.WHITE, [a + Vector3(0.68, 0, 0), a + Vector3(0.76, 0, 0), b + Vector3(0.76, 0, 0), b + Vector3(0.68, 0, 0)], Vector3.UP)
	_solid(body, Vector2(gx + 3.05, gz + 1.4), Vector3(6.2, 2.5, 2.9))
	# Hedge and picket fence towards the parked cars, open towards the school.
	for e in [[Vector2(x0, z0), Vector2(x1, z0)], [Vector2(x0, z0), Vector2(x0, z1)]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var d := (b - a).normalized()
		var inward := Vector2(0, 1) if absf(d.x) > 0.5 else Vector2(1, 0)
		for y in [0.3, 0.85]:
			ArbesPark._block(p, LEVEL, (a + b) * 0.5, d.angle(), Vector3(a.distance_to(b), 0.06, 0.04), Color(0.3, 0.24, 0.18), y)
		for i in int(a.distance_to(b) / 0.28):
			ArbesPark._block(p, LEVEL, a + d * (0.14 + i * 0.28), d.angle(), Vector3(0.1, 1.08, 0.03), Color(0.36, 0.29, 0.21), 0.0)
		var m := (a + b) * 0.5 + inward * 0.75
		var l := a.distance_to(b) - (7.5 if inward.y > 0.5 else 1.0)
		if inward.y > 0.5:
			m.x -= 3.2
		ArbesPark._block(p, LEVEL, m, d.angle(), Vector3(l, 1.25, 0.9), Color(0.11, 0.18, 0.1), 0.0)
		ArbesPark._block(p, LEVEL, m, d.angle(), Vector3(l - 0.1, 0.06, 0.8), ArbesPark.SNOW, 1.25)
		_solid(body, (a + b) * 0.5, Vector3(a.distance_to(b), 1.2, 0.2), d.angle())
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
	var door := 39.06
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
	# The low building opposite: pale walls, a flat roof with rooflights.
	var wall := Color(0.8, 0.76, 0.66)
	p.rect(wall, 22.0, 52.0, LEVEL, LEVEL + 5.6, LOW_Z - 3.4, LOW_Z, true)
	p.rect(wall.darkened(0.3), 22.0, 52.0, LEVEL, LEVEL + 0.6, LOW_Z, LOW_Z + 0.08)
	p.rect(Color(0.36, 0.29, 0.27), 21.7, 52.3, LEVEL + 5.6, LEVEL + 5.85, LOW_Z - 3.6, LOW_Z + 0.4, true)
	for x in [27.0, 39.0]:
		p.rect(Color(0.6, 0.66, 0.7), x, float(x) + 7.0, LEVEL + 5.85, LEVEL + 6.4, LOW_Z - 2.4, LOW_Z - 1.0, true)
	var win := ArbesStreets.Paint.new()
	for i in 9:
		if i == 4:
			win.rect(ArbesStreets.WOOD, 14.0, 16.4, 0.0, 2.8, 0.0, 0.1)
			win.rect(wall.lightened(0.3), 13.8, 16.6, 2.8, 3.0, 0.0, 0.16)
		else:
			ArbesStreets._window(win, 1.8 + i * 3.3, 1.2, 1.7, 2.4, 0.0, true, i == 6, ArbesStreets.CREAM)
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
	for c in [[Vector2(28.7, -53.9), PI * 0.5, 3, true], [Vector2(37.1, -53.9), -PI * 0.5, 10, false], [Vector2(19.0, -33.6), 0.39, 6, false]]:
		var at := Vector3(c[0].x, LEVEL, c[0].y)
		st.append_from(ArbesStreets._car_mesh(ArbesStreets.CAR_COLORS[c[2]], c[3]), 0, Transform3D(Basis(Vector3.UP, c[1]), at))
		_solid(body, c[0], Vector3(4.3, 1.5, 1.75), -float(c[1]))
