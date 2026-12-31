extends RefCounted
class_name SchoolCourt

## The court behind SSPŠ: through the gate on Preslova, through the
## carriageway and out between the school's back wings. Plan points marked
## "school" are in the school front's frame (x along the front, z to Preslova).

const LEVEL := 0.15                        # just over the street; the Arbes yard is 1.6 m higher
## The back wall of the street wing, from the gate's end to the corner with the
## back wing. The real wing is thicker; this keeps the passage short.
const BACK_A := Vector2(69.6, -12.6)
const BACK_B := Vector2(21.855, -13.353)
const WING_END := Vector2(BACK_B.x, -66.2)      # the back wing, square to the street, runs on behind the low building
const PORTAL_L := 55.45                    # the passage: straight in from Preslova (school x)
const PORTAL_R := 58.75
const PORTAL_Z := -12.86
const LOW_Z := -44.0                       # front of the low building opposite
## The walkable court, a closed block; the garden wall is from WALL_FROM to WALL_TO.
const EDGE := [
	Vector2(PORTAL_L, -12.75), Vector2(21.94, -13.3), Vector2(21.94, LOW_Z), Vector2(52.0, LOW_Z), Vector2(60.5, LOW_Z), Vector2(60.5, -12.7), Vector2(PORTAL_R, -12.75),
]
const WALL_FROM := 3
const WALL_TO := 5
const GARDEN := Rect2(27.5, -36.5, 25.5, 19.3)      # x, z, size
const LOOP := [Vector2(56.0, -15.4), Vector2(25.6, -15.8), Vector2(25.4, -38.3), Vector2(56.0, -38.3), Vector2(56.0, -15.4)]
## From Preslova through the open half of the iron gate and into the court.
const WAY_IN := [Vector2(57.1, 1.3), Vector2(57.1, -2.2), Vector2(56.3, -5.0), Vector2(56.3, -8.0), Vector2(57.0, -13.6), Vector2(56.6, -15.4)]
const BLUE := Color(0.1, 0.34, 0.58)
## The back door, in the corner by the back wing, up six steps.
const DOOR_BAY := 15                       # its window bay, counted from the gate
const DOOR_X := 23.345
const DOOR_Z := -13.33
const DOOR_W := 1.5
const DOOR_H := 2.4
const FLOOR := LEVEL + 0.9                 # the school's ground floor
## The bins, in a row along the garden on the gate's side (school x, z).
const BINS := [Vector2(53.75, -18.4), Vector2(53.75, -19.7), Vector2(53.75, -21.0), Vector2(53.75, -22.3), Vector2(53.75, -23.6), Vector2(53.75, -24.9)]
const TREE := Vector2(36.0, -27.0)


static func _world(q: Vector2) -> Vector2:
	var w := ArbesStreets._school_frame(0.0) * Vector3(q.x, 0, q.y)
	return Vector2(w.x, w.z)


## The mapped footprint with this court's back wall in it: no thick wing, and
## no pillar in the corner where the steps are.
static func reshape(buildings: Array) -> void:
	var a := _world(BACK_A)
	var b := _world(BACK_B)
	var c := _world(WING_END)
	for house in buildings:
		var pts: Array = house["p"]
		var i := pts.find_custom(func (q: Array) -> bool: return Vector2(q[0], q[1]).distance_to(Vector2(-32.36, 11.3)) < 0.1)
		if i < 0 or str(house.get("kind", "")) != "school":
			continue
		house["p"] = pts.slice(0, i) + [[a.x, a.y], [b.x, b.y], [c.x, c.y]] + pts.slice(i + 6)


## Walls of the school's footprint that this and the street front draw instead.
static func replaces_wall(a: Vector3, b: Vector3) -> bool:
	for w in [[ArbesStreets.SCHOOL_A, ArbesStreets.SCHOOL_B], [_world(BACK_A), _world(BACK_B)], [_world(BACK_B), _world(WING_END)]]:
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
		var roofed := q.x > 21.0 and q.x < 53.5 and q.z < LOW_Z + 1.0 and q.z > LOW_Z - 23.5
		if not roofed and not Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), PackedVector2Array(EDGE)):
			out.append(t)
	var w := _world(TREE)
	out.append([w.x, w.y])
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
	var atlas := ArbesStreets.Atlas.new()
	_back_walls(st, atlas)
	_ground(st)
	_garden(st, holder, body, layers)
	_things(st, holder, body, layers)
	ArbesStreets._place(holder, "Court", st.commit(), foot_y, 0.08, layers)
	ArbesStreets._place(holder, "CourtAtlas", atlas.st.commit(), foot_y, 0.08, layers)
	# Floor of the court, stopping at the back wall.
	ArbesStreets._shape(body, Vector3(61.0, 0.3, 39.5), Transform3D(Basis(), Vector3(40.5, LEVEL - 0.15, PORTAL_Z - 19.7)))
	_bins(holder, foot_y, layers)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(DOOR_X, FLOOR + DOOR_H + 0.35, DOOR_Z - 0.7)
	lamp.light_color = Color(1.0, 0.82, 0.55)
	lamp.light_energy = 0.9
	lamp.omni_range = 6.0
	holder.add_child(lamp)
	for i in EDGE.size() - 1:
		if i == 0:      # the back wall, open at the door
			for run in [[EDGE[0].x, DOOR_X + DOOR_W * 0.5], [DOOR_X - DOOR_W * 0.5, EDGE[1].x]]:
				var a := Vector2(run[0], remap(run[0], EDGE[0].x, EDGE[1].x, EDGE[0].y, EDGE[1].y))
				var b := Vector2(run[1], remap(run[1], EDGE[0].x, EDGE[1].x, EDGE[0].y, EDGE[1].y))
				_solid(body, (a + b) * 0.5, Vector3(a.distance_to(b), 7.0, 0.3), (b - a).angle())
			continue
		_solid(body, (EDGE[i] + EDGE[i + 1]) * 0.5, Vector3((EDGE[i] as Vector2).distance_to(EDGE[i + 1]) + 0.3, 7.0, 0.3), (EDGE[i + 1] - EDGE[i]).angle())


static func _solid(body: StaticBody3D, at: Vector2, size: Vector3, angle := 0.0) -> void:
	ArbesStreets._shape(body, size, Transform3D(Basis(Vector3.UP, -angle), Vector3(at.x, LEVEL + size.y * 0.5, at.y)))


static func _carriageway(st: SurfaceTool, holder: Node3D, body: StaticBody3D) -> void:
	var p := ArbesStreets.Paint.new()
	var l0 := Vector3(PORTAL_L, 0.0, 0.1)
	var r0 := Vector3(PORTAL_R, 0.0, 0.1)
	var l1 := Vector3(PORTAL_L, LEVEL, PORTAL_Z)
	var r1 := Vector3(PORTAL_R, LEVEL, PORTAL_Z)
	var up0 := Vector3(0, 4.7, 0)
	var up1 := Vector3(0, 3.5, 0)
	var across := (r0 - l0).normalized()
	# Setts, a worn wheel track each side.
	for i in 24:
		for k in 6:
			var c := func(a: float, b: float) -> Vector3: return l0.lerp(l1, a).lerp(r0.lerp(r1, a), b) + Vector3(0, 0.02, 0)
			var g := 0.3 + 0.08 * float((i * 7 + k * 3) % 4) / 3.0 - (0.05 if k == 1 or k == 4 else 0.0)
			p.face(Color(g, g * 0.97, g * 0.93), [c.call(i / 24.0, k / 6.0), c.call(i / 24.0, (k + 0.96) / 6.0),
				c.call((i + 0.94) / 24.0, (k + 0.96) / 6.0), c.call((i + 0.94) / 24.0, k / 6.0)], Vector3.UP)
	p.face(Color(0.16, 0.16, 0.16), [l0 + Vector3(0, 0.005, 0), r0 + Vector3(0, 0.005, 0), r1 + Vector3(0, 0.005, 0), l1 + Vector3(0, 0.005, 0)], Vector3.UP)
	for side in [[l0, l1, across], [r0, r1, -across]]:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		# NEXT ZONE painted it blue: a dado, a pale moulded band, tall panels.
		var low := Vector3(0, 0.85, 0)
		var dado := Vector3(0, 1.4, 0)
		p.face(BLUE.darkened(0.1), [a, b, b + low, a + low], side[2])
		p.face(ArbesStreets.CREAM.darkened(0.12), [a + low, b + low, b + dado, a + dado], side[2])
		p.face(BLUE.darkened(0.25), [a + dado, b + dado, b + up1, a + up0], side[2])
		var flat := Vector2(b.x - a.x, b.z - a.z)
		var mid := (a + b) * 0.5 - (side[2] as Vector3) * 0.18
		ArbesStreets._shape(body, Vector3(flat.length(), 7.0, 0.3), Transform3D(Basis(Vector3.UP, -flat.angle()), Vector3(mid.x, 3.0, mid.z)))
	p.face(ArbesStreets.CREAM.darkened(0.2), [l0 + up0, r0 + up0, r1 + up1, l1 + up1], Vector3.DOWN)
	# Ramp: a slab whose top runs from the street to the court.
	var from := (l0 + r0) * 0.5
	var to := (l1 + r1) * 0.5
	var fwd := (to - from).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var basis := Basis(right, right.cross(fwd), -fwd)
	ArbesStreets._shape(body, Vector3(5.5, 0.4, from.distance_to(to) + 1.2), Transform3D(basis, (from + to) * 0.5 - basis.y * 0.2))
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)
	_passage_trim(st, holder, body, Transform3D(basis, from), from.distance_to(to), 3.3 * absf(right.x) * 0.5)


## Pilasters, ribs, globe lamps and the iron gate, square to the passage: x
## across it (`half` to each wall), -z towards the court.
static func _passage_trim(st: SurfaceTool, holder: Node3D, body: StaticBody3D, at: Transform3D, long: float, half: float) -> void:
	var p := ArbesStreets.Paint.new()
	var cream := ArbesStreets.CREAM.darkened(0.08)
	var ceil_at := func (z: float) -> float: return lerpf(4.7, 3.5, -z / long)
	for s in [-1.0, 1.0]:
		for y in [0.85, 1.34]:      # the band's mouldings
			p.rect(cream, minf(s * half, s * (half - 0.07)), maxf(s * half, s * (half - 0.07)), y, float(y) + 0.07, -long + 1.0, -1.0, true)
		for k in 5:
			var z := -2.2 - k * 2.6
			p.rect(cream, minf(s * half, s * (half - 0.09)), maxf(s * half, s * (half - 0.09)), 0.85, ceil_at.call(z), z - 0.17, z + 0.17, true)
	var gate := -6.6
	for z in [gate - 0.15, -long + 1.3]:      # ribs, arched
		var top: float = ceil_at.call(z) + 0.05
		for corner in StreetFacade.arch_corners(-half, half, top, 0.95):
			p.poly(cream, corner, z - 0.2, z + 0.1, true)
		for s in [-1.0, 1.0]:
			p.rect(cream, minf(s * half, s * (half - 0.14)), maxf(s * half, s * (half - 0.14)), 0.0, top - 0.9, z - 0.2, z + 0.1, true)
	# The gate: a grille up in the arch, the right half shut, the left one
	# folded back against the wall.
	var iron := Color(0.05, 0.05, 0.055)
	var w := half - 0.16
	var spring: float = ceil_at.call(gate) - 0.95
	for i in 21:
		var x := lerpf(-w, w, i / 20.0)
		p.rect(iron, x - 0.012, x + 0.012, 2.42, spring + 0.93 * sqrt(1.0 - pow(x / half, 2.0)), gate + 0.12, gate + 0.145, true)
	for y in [2.42, 2.86, spring]:
		p.rect(iron, -w, w, y, float(y) + 0.06, gate + 0.11, gate + 0.16, true)
	for leaf in 2:
		var xf := Transform3D(Basis(), Vector3(w, 0, gate + 0.13)) if leaf == 0 else Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w + 0.03, 0, gate - 0.4))
		var q := ArbesStreets.Paint.new()
		for i in 11:
			var x := -w * i / 10.0 if leaf == 0 else w * i / 10.0
			q.rect(iron, x - 0.012, x + 0.012, 0.1, 2.36, -0.012, 0.012, true)
		for y in [0.18, 0.55, 1.75, 2.3]:
			q.rect(iron, -w if leaf == 0 else 0.0, 0.0 if leaf == 0 else w, y, float(y) + 0.055, -0.022, 0.022, true)
		if leaf == 0:
			q.rect(iron, -w, -w + 0.16, 1.0, 1.24, -0.04, 0.04, true)      # the lock
		st.append_from(q.st.commit(), 0, at * xf)
	ArbesStreets._shape(body, Vector3(w, 2.4, 0.08), at * Transform3D(Basis(), Vector3(w * 0.5, 1.2, gate + 0.13)))
	# Globes on brackets.
	for g in [[-1.0, -3.5], [1.0, -10.6]]:
		var x: float = g[0] * (half - 0.26)
		p.rect(iron, minf(x, g[0] * half), maxf(x, g[0] * half), 2.52, 2.56, float(g[1]) - 0.02, float(g[1]) + 0.02, true)
		ArbesPark._turned(p, Color(1.0, 0.86, 0.62, 0.0), Vector3(x, 2.56, g[1]), [Vector2(0.03, 0.0), Vector2(0.13, 0.09), Vector2(0.13, 0.17), Vector2(0.0, 0.26)], 8)
		var lamp := OmniLight3D.new()
		lamp.position = at * Vector3(x * 0.6, 2.6, g[1])
		lamp.light_color = Color(1.0, 0.78, 0.5)
		lamp.light_energy = 1.3
		lamp.omni_range = 7.5
		holder.add_child(lamp)
	st.append_from(p.st.commit(), 0, at)


## The court side is plainer than the street: cream walls, five even rows of
## white windows between flat pilasters, a tiled roof straight on the eaves.
static func _back_walls(st: SurfaceTool, atlas: ArbesStreets.Atlas) -> void:
	for w in [
		[BACK_A, BACK_B, 16, Vector2(BACK_A.x - PORTAL_R, BACK_A.x - PORTAL_L)], [BACK_B, WING_END, 18, Vector2.ZERO, SchoolInside.it_window()],
		[WING_END, Vector2(32.4, -83.0), 9, Vector2.ZERO],
	]:
		atlas.xf = ArbesStreets._frame(w[0], w[1], LEVEL)
		st.append_from(_court_wall((w[0] as Vector2).distance_to(w[1]), w[2], w[3], atlas, w[4] if w.size() > 4 else Rect2()), 0, atlas.xf)
	# Roof of the street wing on this side, its brick chimneys and aerials.
	var p := ArbesStreets.Paint.new()
	var eave := ArbesStreets.EAVES
	p.face(ArbesStreets.TILE, [Vector3(21.8, eave, -13.9), Vector3(69.6, eave, -13.1), Vector3(69.6, eave + 7.1, -7.0), Vector3(21.8, eave + 7.1, -7.0)], Vector3(0, 1, -0.4))
	p.rect(Color(0.62, 0.16, 0.13), 21.8, 69.6, eave - 0.05, eave + 0.15, -13.9, -12.5, true)
	for c in [[56.0, 2.2], [51.0, 1.3], [47.5, 1.9], [41.0, 2.6], [27.0, 1.8]]:
		var x: float = c[0]
		p.rect(Color(0.55, 0.38, 0.29), x, x + float(c[1]), eave + 3.0, eave + 8.4, -10.2, -9.0, true)
		p.rect(Color(0.45, 0.34, 0.29), x - 0.1, x + float(c[1]) + 0.1, eave + 8.4, eave + 8.6, -10.3, -8.9, true)
	for x in [49.4, 50.2, 50.9]:
		p.rect(Color(0.5, 0.52, 0.53), x, float(x) + 0.08, eave + 5.0, eave + 11.5, -8.9, -8.8, true)
		p.rect(ArbesStreets.WHITE, x - 0.12, float(x) + 0.2, eave + 9.4, eave + 11.4, -9.05, -8.85, true)
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)
	# Air conditioners between the back wing's windows.
	var ac := ArbesStreets.Paint.new()
	var bay := BACK_B.distance_to(WING_END) / 18.0
	for q in [[4, 1.5], [4, 2.45], [6, 2.3], [9, 1.7]]:
		var x := bay * float(q[0])
		var y: float = q[1]
		ac.rect(Color(0.78, 0.78, 0.75), x - 0.4, x + 0.4, y, y + 0.8, 0.2, 0.55, true)
		for fan in [0.22, 0.58]:
			ac.poly(Color(0.2, 0.2, 0.21), StreetFacade._disc(x - 0.1, y + fan, 0.16), 0.55, 0.56)
		ac.rect(Color(0.7, 0.7, 0.68), x + 0.3, x + 0.34, y + 0.8, y + 1.9, 0.16, 0.2, true)
	st.append_from(ac.st.commit(), 0, ArbesStreets._frame(BACK_B, WING_END, LEVEL))


## `gap` is an opening at the foot of the wall, 3.3 m high (the carriageway);
## `hole` a window that is really open, within one bay and storey.
static func _court_wall(len: float, bays: int, gap: Vector2, atlas: ArbesStreets.Atlas, hole := Rect2()) -> ArrayMesh:
	var p := ArbesStreets.Paint.new()
	var h := ArbesStreets.EAVES - LEVEL
	var row := h / 5.0
	var wall := Color(0.8, 0.73, 0.6)
	var light := Color(0.87, 0.81, 0.69)
	var z := 0.14
	var rng := RandomNumberGenerator.new()
	rng.seed = int(len * 100.0)
	var d0 := len / maxf(bays, 1.0) * (DOOR_BAY + 0.5) - DOOR_W * 0.5
	var d1 := d0 + DOOR_W
	if gap.y > 0.0:      # under and over the back door, and its surround
		p.rect(wall, d0, d1, 0.0, FLOOR - LEVEL, -0.2, z)
		p.rect(wall, d0, d1, FLOOR - LEVEL + DOOR_H, 3.35, -0.2, z)
		p.rect(light, d0 - 0.2, d1 + 0.2, FLOOR - LEVEL + DOOR_H, FLOOR - LEVEL + DOOR_H + 0.25, z, z + 0.12)
		for x in [d0 - 0.2, d1]:
			p.rect(light, x, float(x) + 0.2, FLOOR - LEVEL, FLOOR - LEVEL + DOOR_H, z, z + 0.1)
	for run in ([[0.0, gap.x], [gap.y, d0], [d1, len]] if gap.y > 0.0 else [[0.0, len]]):
		p.rect(wall, run[0], run[1], 0.0, 3.3, -0.2, z)
		p.rect(wall.darkened(0.3), run[0], run[1], 0.0, 0.7, z, z + 0.07)
	if hole.has_area():
		p.rect(wall, 0.0, hole.position.x, 3.3, h, -0.2, z)
		p.rect(wall, hole.end.x, len, 3.3, h, -0.2, z)
		p.rect(wall, hole.position.x, hole.end.x, 3.3, hole.position.y, -0.2, z)
		p.rect(wall, hole.position.x, hole.end.x, hole.end.y, h, -0.2, z)
	else:
		p.rect(wall, 0.0, len, 3.3, h, -0.2, z)
	if gap.y > 0.0:
		p.rect(light, gap.x - 0.25, gap.y + 0.25, 3.3, 3.62, z, z + 0.14)
		for x in [gap.x - 0.25, gap.y]:
			p.rect(light, x, float(x) + 0.25, 0.0, 3.3, z, z + 0.12)
	for f in [1, 3, 4]:
		p.rect(light, 0.0, len, f * row - 0.32, f * row - 0.04, z, z + 0.26)
	p.rect(light, 0.0, len, h - 0.4, h, z, z + 0.36)
	if bays > 0:
		# Pilasters, windows and sills are painted in the facade atlas.
		var bay := len / bays
		for i in bays:
			var cx := bay * (i + 0.5)
			for f in 5:
				if f == 0 and (cx > gap.x - 0.9 and cx < gap.y + 0.9 or i == DOOR_BAY and gap.y > 0.0):
					continue
				if f == 0:      # the ground floor's joints, between the windows
					for k in 8:
						for side in [0.0, 0.8]:
							p.rect(wall.darkened(0.3), bay * (i + side), bay * (i + side + 0.2), 0.95 + k * 0.42, 0.98 + k * 0.42, z, z + 0.009)
				var cell := Rect2(bay * i, f * row, bay, row)
				if hole.has_area() and cell.intersects(hole):      # the painting, round the hole
					var a := (hole.position - cell.position) / cell.size
					var b := (hole.end - cell.position) / cell.size
					for r: Rect2 in [Rect2(0, 0, 1, a.y), Rect2(0, b.y, 1, 1.0 - b.y), Rect2(0, a.y, a.x, b.y - a.y), Rect2(b.x, a.y, 1.0 - b.x, b.y - a.y)]:
						atlas.part("court", r, cell.position.x + r.position.x * bay, cell.position.x + r.end.x * bay, cell.position.y + r.position.y * row, cell.position.y + r.end.y * row, z + 0.005)
					continue
				atlas.quad("court", bay * i, bay * (i + 1), f * row + (0.7 if f == 0 else 0.0), (f + 1) * row - (0.4 if f == 4 else 0.0), z + 0.005, rng.randf() < 0.05)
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
	ArbesPark._flat(p, Color(0.2, 0.2, 0.22), [Vector2(61.0, -12.7), Vector2(21.7, -13.3), Vector2(21.7, -45.0), Vector2(61.0, -45.0)], LEVEL + 0.012)
	# Cobbled lanes on three sides of the garden.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for lane in [[23.5, 27.5, -39.7, -17.2], [27.5, 53.0, -39.7, -36.5], [53.0, 60.4, -43.9, -12.9]]:
		var x: float = lane[0]
		while x < float(lane[1]) - 0.1:
			var z: float = lane[2]
			while z < float(lane[3]) - 0.1:
				var g := rng.randf_range(0.36, 0.46)
				_rect(p, Color(g, g * 0.97, g * 0.92), x, minf(x + 0.46, lane[1]), z, minf(z + 0.46, lane[3]), 0.02)
				z += 0.5
			x += 0.5
	# Bays in front of the low building.
	for i in 10:
		_line(p, Vector2(24.5 + i * 2.8, LOW_Z + 4.3), Vector2(24.5 + i * 2.8, LOW_Z + 0.2))
	_line(p, Vector2(24.5, LOW_Z + 4.3), Vector2(49.7, LOW_Z + 4.3))
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)


## An oval on the ground, turned by `angle`.
static func _oval(p: ArbesStreets.Paint, col: Color, at: Vector2, half: Vector2, angle: float, y: float) -> void:
	var pts: Array = []
	for i in 14:
		pts.append(at + (Vector2.from_angle(TAU * i / 14.0) * half).rotated(angle))
	ArbesPark._flat(p, col, pts, LEVEL + y)


## Half dug up, as it is: earth with a trodden path, two lawns, weed sheets, a
## heap by its hole, the gazebo and the big tree with a bench round it.
static func _garden(st: SurfaceTool, holder: Node3D, body: StaticBody3D, layers: int) -> void:
	var p := ArbesStreets.Paint.new()
	var x0 := GARDEN.position.x
	var x1 := GARDEN.end.x
	var z0 := GARDEN.position.y
	var z1 := GARDEN.end.y
	var earth := Color(0.36, 0.29, 0.21)
	var sand := Color(0.6, 0.5, 0.37)
	var sheet := Color(0.05, 0.05, 0.055)
	_rect(p, ArbesPark.STONE.darkened(0.35), x0 - 0.15, x1 + 0.15, z0 - 0.15, z1 + 0.15, 0.03)
	_rect(p, earth, x0, x1, z0, z1, 0.045)
	var path := [Vector2(34.0, -36.5), Vector2(34.5, -33.0), Vector2(39.5, -31.4), Vector2(44.0, -30.0), Vector2(46.8, -26.5), Vector2(44.5, -21.8), Vector2(39.5, -19.6), Vector2(34.0, -19.0), Vector2(29.5, -21.0), Vector2(29.2, -27.0), Vector2(31.0, -31.5), Vector2(34.5, -33.0)]
	for i in path.size() - 1:
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var s := (b - a).orthogonal().normalized() * 0.85
		ArbesPark._flat(p, sand, [a - s, b - s, b + s, a + s], LEVEL + 0.05 + i * 0.0005)
		ArbesPark._flat(p, sand, ArbesPark._circle(b, 0.85, 10), LEVEL + 0.0565)
	_oval(p, ArbesPark.GRASS.lightened(0.06), Vector2(40.6, -25.3), Vector2(4.6, 3.6), 0.35, 0.06)
	_oval(p, ArbesPark.GRASS.lightened(0.06), Vector2(46.4, -33.0), Vector2(3.6, 2.3), 0.3, 0.06)
	_oval(p, sheet, Vector2(47.6, -20.2), Vector2(2.4, 2.3), 0.2, 0.062)
	_oval(p, sheet, Vector2(37.2, -28.6), Vector2(2.6, 1.7), -0.3, 0.063)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 34:
		var q := Vector2(rng.randf_range(x0 + 1.5, x1 - 1.5), rng.randf_range(z0 + 1.5, z1 - 1.5))
		ArbesPark._flat(p, ArbesPark.SNOW.lerp(earth, rng.randf_range(0.0, 0.5)), ArbesPark._circle(q, rng.randf_range(0.3, 0.9), 7), LEVEL + 0.066 + i * 0.0001)
	# The heap, and the hole it came out of.
	ArbesPark._turned(p, earth.lightened(0.12), Vector3(44.0, LEVEL, -26.6), [Vector2(1.5, 0.0), Vector2(0.85, 0.5), Vector2(0.0, 0.85)], 8)
	_solid(body, Vector2(44.0, -26.6), Vector3(1.7, 0.8, 1.7))
	_oval(p, Color(0.03, 0.025, 0.02), Vector2(44.6, -28.6), Vector2(0.9, 0.6), 0.2, 0.072)
	# A six-sided bench round the big tree.
	for i in 6:
		var a := TREE + Vector2.from_angle(TAU * i / 6.0) * 1.5
		var b := TREE + Vector2.from_angle(TAU * (i + 1) / 6.0) * 1.5
		ArbesPark._block(p, LEVEL, (a + b) * 0.5, (b - a).angle(), Vector3(1.75, 0.07, 0.5), Color(0.62, 0.46, 0.28), 0.42)
		ArbesPark._block(p, LEVEL, a, (b - a).angle(), Vector3(0.08, 0.42, 0.4), Color(0.2, 0.2, 0.21), 0.0)
	_solid(body, TREE, Vector3(2.9, 0.5, 2.9))
	_solid(body, TREE, Vector3(0.6, 3.0, 0.6))
	_gazebo(p, body, Vector2(32.6, -23.4), 0.12)
	# Red bins, flower pots, sacks by the hedge.
	for q in [Vector2(43.0, -19.0), Vector2(33.2, -31.4), Vector2(32.5, -31.1), Vector2(30.0, -33.6)]:
		ArbesPark._turned(p, Color(0.62, 0.13, 0.09), Vector3(q.x, LEVEL, q.y), [Vector2(0.24, 0.0), Vector2(0.27, 0.95), Vector2(0.0, 0.95)], 8)
		_solid(body, q, Vector3(0.45, 0.95, 0.45))
	for q in [[Vector2(46.3, -21.6), Color(0.7, 0.32, 0.16)], [Vector2(46.0, -25.0), Color(0.7, 0.62, 0.3)]]:
		ArbesPark._turned(p, q[1], Vector3(q[0].x, LEVEL, q[0].y), [Vector2(0.2, 0.0), Vector2(0.34, 0.45), Vector2(0.0, 0.42)], 8)
	for q in [[Vector2(49.3, -37.0), 0.3], [Vector2(48.4, -37.1), -0.2], [Vector2(48.9, -36.9), 0.9]]:
		ArbesPark._block(p, LEVEL, q[0], q[1], Vector3(0.75, 0.22, 0.45), Color(0.75, 0.76, 0.74), 0.0 if q[1] < 0.5 else 0.22)
	for q in [Vector2(47.8, -18.9), Vector2(37.5, -34.0)]:
		_weeping(p, q)
		_solid(body, q, Vector3(0.3, 2.0, 0.3))
	# Grey picket fence, open towards the cobbled lane; a tall hedge stands in
	# for it along the near half of that side.
	var cut := ArbesStreets.Cutout.new()
	for e in [[Vector2(x0, z0), Vector2(32.4, z0)], [Vector2(35.6, z0), Vector2(37.0, z0)], [Vector2(48.0, z0), Vector2(x1, z0)],
			[Vector2(x0, z0), Vector2(x0, z1)], [Vector2(x1, z0), Vector2(x1, z1)], [Vector2(x0, z1), Vector2(x1, z1)]]:
		var a: Vector2 = e[0]
		var b: Vector2 = e[1]
		var d := (b - a).normalized()
		cut.run(ArbesStreets.Cutout.PICKET, Vector3(a.x, LEVEL, a.y), Vector3(b.x, LEVEL, b.y), 1.05)
		_solid(body, (a + b) * 0.5, Vector3(a.distance_to(b), 1.2, 0.2), d.angle())
	var hedge := Vector2(42.5, z0 + 0.55)
	ArbesPark._block(p, LEVEL, hedge, 0.0, Vector3(11.0, 1.95, 1.3), Color(0.12, 0.2, 0.1), 0.0)
	ArbesPark._block(p, LEVEL, hedge, 0.0, Vector3(10.9, 0.05, 1.15), ArbesPark.SNOW, 1.95)
	_solid(body, hedge, Vector3(11.0, 2.0, 1.3))
	for q in [Vector2(53.7, -26.7), Vector2(26.9, -37.0)]:
		ArbesPark._lamp(p, holder, LEVEL, q, layers)
		_solid(body, q, Vector3(0.2, 3.5, 0.2))
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)
	cut.place(holder, "CourtFence", layers)


## Open, square, slatted to the waist, with a black pointed roof.
static func _gazebo(p: ArbesStreets.Paint, body: StaticBody3D, at: Vector2, angle: float) -> void:
	var wood := Color(0.55, 0.24, 0.12)
	var half := 1.75
	for s in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		ArbesPark._block(p, LEVEL, at + (s * half).rotated(angle), angle, Vector3(0.14, 2.3, 0.14), wood.darkened(0.2), 0.0)
	for k in 4:      # open towards the tree
		var out := Vector2.from_angle(PI * 0.5 * k)
		var mid := at + (out * half).rotated(angle)
		var turn := angle + PI * 0.5 * (k + 1)
		ArbesPark._block(p, LEVEL, mid, turn, Vector3(half * 2.0, 0.14, 0.1), wood.darkened(0.2), 2.16)
		if k == 0:
			continue
		for y in [0.12, 0.86]:
			ArbesPark._block(p, LEVEL, mid, turn, Vector3(half * 2.0, 0.08, 0.08), wood, y)
		for i in 15:
			ArbesPark._block(p, LEVEL, mid + Vector2.from_angle(turn) * lerpf(-1.6, 1.6, i / 14.0), turn, Vector3(0.12, 0.8, 0.04), wood.darkened(0.1 * (i % 2)), 0.1)
		_solid(body, mid, Vector3(half * 2.0, 1.0, 0.14), turn)
	ArbesPark._block(p, LEVEL, at, angle, Vector3(1.5, 0.06, 0.8), wood.lightened(0.15), 0.7)
	ArbesPark._block(p, LEVEL, at, angle, Vector3(0.2, 0.7, 0.2), wood.darkened(0.3), 0.0)
	_solid(body, at, Vector3(1.5, 0.76, 0.8), angle)
	var tip := Vector3(at.x, LEVEL + 3.7, at.y)
	for k in 4:
		var a := at + (Vector2.from_angle(PI * 0.25 + PI * 0.5 * k) * 3.1).rotated(angle)
		var b := at + (Vector2.from_angle(PI * 0.75 + PI * 0.5 * k) * 3.1).rotated(angle)
		var tri := [Vector3(a.x, LEVEL + 2.25, a.y), Vector3(b.x, LEVEL + 2.25, b.y), tip]
		p.face(Color(0.1, 0.1, 0.11), tri, Vector3.UP)
		p.face(wood.darkened(0.5), tri, Vector3.DOWN)


## A little weeping tree: a thin stem under a ragged umbrella.
static func _weeping(p: ArbesStreets.Paint, at: Vector2) -> void:
	ArbesPark._block(p, LEVEL, at, 0.3, Vector3(0.12, 2.0, 0.12), Color(0.24, 0.18, 0.13), 0.0)
	ArbesPark._turned(p, Color(0.13, 0.19, 0.09), Vector3(at.x, LEVEL, at.y), [Vector2(1.45, 1.05), Vector2(1.3, 1.75), Vector2(0.75, 2.25), Vector2(0.0, 2.4)], 8)
	for i in 8:
		var q := at + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * 1.3
		ArbesPark._block(p, LEVEL, q, i * 1.3, Vector3(0.3, 0.75, 0.2), Color(0.15, 0.22, 0.1).darkened(0.12 * (i % 3)), 0.75 - 0.15 * (i % 3))


static func _things(st: SurfaceTool, holder: Node3D, body: StaticBody3D, layers: int) -> void:
	var p := ArbesStreets.Paint.new()
	# Garden wall by the gate and round the corner with the skips.
	for i in range(WALL_FROM, WALL_TO):
		var a: Vector2 = EDGE[i]
		var b: Vector2 = EDGE[i + 1]
		ArbesPark._block(p, LEVEL, (a + b) * 0.5, (b - a).angle(), Vector3(a.distance_to(b) + 0.3, 2.2, 0.3), Color(0.6, 0.57, 0.52), 0.0)
		ArbesPark._block(p, LEVEL, (a + b) * 0.5, (b - a).angle(), Vector3(a.distance_to(b) + 0.4, 0.12, 0.45), Color(0.72, 0.7, 0.66), 2.2)
	for s in [[Vector2(55.0, -42.8), 0.0, Color(0.72, 0.16, 0.1)], [Vector2(59.3, -38.5), PI * 0.5, Color(0.76, 0.26, 0.1)]]:
		ArbesPark._block(p, LEVEL, s[0], s[1], Vector3(2.8, 1.2, 1.6), s[2], 0.1)
		ArbesPark._block(p, LEVEL, s[0], s[1], Vector3(2.5, 0.12, 1.3), Color(0.5, 0.44, 0.36), 1.24)
		_solid(body, s[0], Vector3(2.8, 1.4, 1.6), s[1])
	for k in 5:      # stacked planks along the wall
		ArbesPark._block(p, LEVEL, Vector2(59.8, -31.0), PI * 0.5, Vector3(4.0 - k * 0.3, 0.14, 0.9 - k * 0.1), Color(0.6, 0.48, 0.3).darkened(0.08 * (k % 2)), k * 0.15)
	_solid(body, Vector2(59.8, -31.0), Vector3(4.0, 0.8, 0.9), PI * 0.5)
	_back_steps(p, body)
	# The low building opposite: pale walls, a wide flat roof with rooflights.
	var wall := Color(0.8, 0.76, 0.66)
	p.rect(wall, 21.7, 52.0, LEVEL, LEVEL + 5.6, LOW_Z - 22.0, LOW_Z, true)
	p.rect(wall.darkened(0.3), 21.7, 52.0, LEVEL, LEVEL + 0.6, LOW_Z, LOW_Z + 0.08)
	p.rect(Color(0.2, 0.18, 0.18), 21.5, 52.3, LEVEL + 5.6, LEVEL + 5.85, LOW_Z - 22.2, LOW_Z + 0.4, true)
	p.rect(Color(0.13, 0.12, 0.14), 21.5, 24.0, LEVEL + 5.85, LEVEL + 5.9, LOW_Z - 22.2, LOW_Z + 0.4, true)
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
	for i in range(3, 12):      # from the back wing on
		if i == 7:
			win.rect(ArbesStreets.WOOD, 23.9, 26.3, 0.0, 2.8, 0.0, 0.1)
			win.rect(wall.lightened(0.3), 23.7, 26.5, 2.8, 3.0, 0.0, 0.16)
		else:
			ArbesStreets._window(win, 1.8 + i * 3.3, 1.2, 1.7, 2.7, 0.0, false, i == 6, wall.lightened(0.2))
	st.append_from(win.st.commit(), 0, Transform3D(Basis(), Vector3(12.4, LEVEL, LOW_Z)))
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)
	# Parked: the white van in its corner, two cars overnight.
	var van := ArbesStreets.Paint.new()
	var white := Color(0.88, 0.88, 0.86)
	van.poly(white, PackedVector2Array([Vector2(-2.7, 0.35), Vector2(2.6, 0.35), Vector2(2.7, 0.9), Vector2(2.35, 1.15), Vector2(1.6, 2.2), Vector2(1.3, 2.4), Vector2(-2.7, 2.4)]), -1.0, 1.0, true)
	van.poly(ArbesStreets.GLASS, PackedVector2Array([Vector2(0.75, 1.3), Vector2(2.0, 1.3), Vector2(1.5, 2.1), Vector2(0.75, 2.1)]), -1.02, 1.02, true)
	van.face(ArbesStreets.GLASS, [Vector3(2.33, 1.22, -0.85), Vector3(2.33, 1.22, 0.85), Vector3(1.68, 2.14, 0.85), Vector3(1.68, 2.14, -0.85)], Vector3(1, 0.7, 0))
	van.rect(ArbesPark.SNOW, -2.5, 1.2, 2.4, 2.46, -0.85, 0.85, true)
	for wx in [-1.75, 1.75]:
		van.poly(Color(0.05, 0.05, 0.055), StreetFacade._disc(wx, 0.36, 0.36), -1.03, 1.03, true)
	st.append_from(van.st.commit(), 0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(25.9, LEVEL, -41.0)))
	_solid(body, Vector2(25.9, -41.0), Vector3(2.0, 2.4, 5.4))
	for c in [[Vector2(28.7, LOW_Z + 2.1), PI * 0.5, 3, true], [Vector2(45.5, LOW_Z + 2.1), -PI * 0.5, 9, false]]:
		var at := Vector3(c[0].x, LEVEL, c[0].y)
		st.append_from(ArbesStreets._car_mesh(ArbesStreets.CAR_COLORS[c[2]], c[3]), 0, Transform3D(Basis(Vector3.UP, c[1]), at))
		_solid(body, c[0], Vector3(4.3, 1.5, 1.75), -float(c[1]))


## Six steps up to the back door, along the wall: you climb them towards the
## corner, and turn to the door on the landing. White pipe railings.
static func _back_steps(p: ArbesStreets.Paint, body: StaticBody3D) -> void:
	var stone := Color(0.5, 0.49, 0.46)
	var pipe := Color(0.78, 0.74, 0.64)
	var x0 := DOOR_X - 1.96                 # into the back wing's wall
	var x1 := DOOR_X + 1.09                # the landing's edge; five treads past it
	var z0 := -15.0
	var z1 := -13.3
	p.rect(stone, x0, x1, LEVEL, FLOOR, z0, z1, true)
	for k in range(1, 6):
		p.rect(stone.darkened(0.08 * (k % 2)), x1 + 0.3 * (k - 1), x1 + 0.3 * k, LEVEL, FLOOR - 0.15 * k, z0, z1, true)
	var mid := (z0 + z1) * 0.5
	ArbesStreets._shape(body, Vector3(x1 - x0, 0.3, z1 - z0), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, FLOOR - 0.15, mid)))
	SchoolInside.ramp(body, Vector3(x1, FLOOR, mid), Vector3(x1 + 1.8, LEVEL, mid), z1 - z0)
	for z in [z0 + 0.03, z1 - 0.25]:
		var lo := x1 + 1.5
		for h in [0.5, 0.92]:      # down the steps, and level along the landing's open side
			p.poly(pipe, PackedVector2Array([Vector2(x1, FLOOR + h), Vector2(lo, FLOOR - 0.75 + h), Vector2(lo, FLOOR - 0.7 + h), Vector2(x1, FLOOR + h + 0.05)]), z, float(z) + 0.05, true)
			if z < mid:
				p.rect(pipe, x0, x1, FLOOR + h, FLOOR + h + 0.05, z, float(z) + 0.05, true)
		p.rect(pipe, lo - 0.05, lo, FLOOR - 0.75, FLOOR + 0.2, z, float(z) + 0.05, true)
		p.rect(pipe, x1 - 0.05, x1, FLOOR, FLOOR + 0.95, z, float(z) + 0.05, true)
	p.rect(pipe, DOOR_X - 0.46, DOOR_X - 0.41, FLOOR, FLOOR + 0.95, z0 + 0.03, z0 + 0.08, true)
	_solid(body, Vector2((x0 + x1) * 0.5, z0 + 0.03), Vector3(x1 - x0, FLOOR - LEVEL + 0.95, 0.08))
	_solid(body, Vector2(x1 + 0.8, z0 + 0.03), Vector3(1.6, 1.3, 0.08))
	# The lamp over the door.
	p.rect(Color(1.0, 0.85, 0.6, 0.0), DOOR_X - 0.12, DOOR_X + 0.12, FLOOR + DOOR_H + 0.4, FLOOR + DOOR_H + 0.55, DOOR_Z - 0.32, DOOR_Z - 0.12, true)


## Each bin is its own prop: Petr's quest has you digging through them.
static func _bins(holder: Node3D, foot_y: float, layers: int) -> void:
	for i in BINS.size():
		var bin := StoryProp.new()
		bin.name = "SchoolBin%d" % i
		bin.set_meta("no_batch", true)
		holder.add_child(bin)
		bin.position = Vector3(BINS[i].x, LEVEL, BINS[i].y)
		bin.rotation.y = PI * 0.5      # its front to the lane
		bin.setup("school_bin", Vector3(1.1, 1.15, 0.8), Vector3(0, 0.6, 0))
		var col: Color = [Color(0.12, 0.14, 0.13), Color(0.09, 0.1, 0.1), Color(0.13, 0.12, 0.12)][i % 3]
		var p := ArbesStreets.Paint.new()
		for w in [[-0.55, 0.55, 0.34, 0.4], [-0.55, 0.55, -0.4, -0.34], [-0.55, -0.49, -0.34, 0.34], [0.49, 0.55, -0.34, 0.34]]:
			p.rect(col, w[0], w[1], 0.1, 1.1, w[2], w[3], true)
		p.rect(Color(0.1, 0.09, 0.08), -0.49, 0.49, 0.1, 0.92, -0.34, 0.34)        # what's in it
		for x in [-0.42, 0.34]:
			p.rect(Color(0.05, 0.05, 0.05), x, float(x) + 0.08, 0.0, 0.18, -0.3, 0.3, true)
		ArbesStreets._place(bin, "Bin", p.st.commit(), foot_y, 0.2, layers)
		var hinge := Node3D.new()      # the lid swings up at the back
		hinge.name = "Lid"
		hinge.position = Vector3(0, 1.1, -0.4)
		bin.add_child(hinge)
		var lid := ArbesStreets.Paint.new()
		lid.rect(col.darkened(0.25), -0.58, 0.58, 0.0, 0.07, -0.02, 0.86, true)
		lid.rect(Color(0.05, 0.05, 0.05), -0.2, 0.2, 0.02, 0.06, 0.86, 0.9, true)
		ArbesStreets._place(hinge, "LidMesh", lid.st.commit(), foot_y, 0.2, layers)
