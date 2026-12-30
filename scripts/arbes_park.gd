extends RefCounted
class_name ArbesPark

## The park in the middle of Arbesovo náměstí: round lawn with the fountain,
## the ring path with its benches, Jakub Arbes on his plinth between hedges,
## lamps, railings, trees round the edge. Paths follow OpenStreetMap.

const CENTRE := Vector2(35.8, 88.0)
const LAWN_R := 8.8
const RING_R := 13.6
const STATUE := Vector2(18.6, 101.6)
const EDGE := [Vector2(-13.5, 69.5), Vector2(-6.0, 66.0), Vector2(54.0, 65.4), Vector2(79.5, 64.8), Vector2(87.0, 88.4),
	Vector2(73.5, 90.8), Vector2(26.0, 119.4), Vector2(0.3, 88.8)]
const PATHS := [
	[Vector2(-17.5, 70.0), Vector2(-9.3, 71.5), Vector2(25.0, 85.6)],
	[Vector2(74.0, 92.8), Vector2(67.9, 92.0), Vector2(47.0, 90.2)],
	[Vector2(32.4, 99.0), Vector2(24.8, 115.6), Vector2(25.4, 122.0)],
	[Vector2(53.8, 63.7), Vector2(46.2, 76.8), Vector2(43.6, 80.2)],
]
## Lawns under trodden, dirty snow (it is winter): patches lerp towards SNOW.
const GRASS := Color(0.42, 0.44, 0.47)
const SNOW := Color(0.7, 0.74, 0.8)
const GRAVEL := Color(0.52, 0.45, 0.39)
const STONE := Color(0.72, 0.69, 0.62)


## Trees from the map data that don't stand on a path, the lawn or the statue,
## plus the thick belt round the edge.
static func trees() -> Array:
	var out: Array = []
	var all: Array = OsmCity.data().get("square_trees", []).duplicate()
	for q in [[2.0, 70.5], [19.0, 67.8], [35.0, 68.3], [63.0, 68.2], [71.0, 77.5], [79.0, 72.5], [81.5, 84.0], [60.0, 95.0],
			[52.0, 100.0], [44.0, 105.5], [33.5, 111.5], [17.5, 110.0], [9.5, 97.0], [3.5, 86.0], [-5.0, 76.8], [14.0, 104.5]]:
		all.append(q)
	for q in all:
		var p := Vector2(q[0], q[1])
		var ok := p.distance_to(CENTRE) > RING_R + 3.0 and p.distance_to(STATUE) > 5.5 and p.y > 64.5
		for path in PATHS:
			for i in (path as Array).size() - 1:
				if Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1]).distance_to(p) < 2.6:
					ok = false
		if ok:
			out.append(q)
	return out


static func build(root: Node3D, foot_y: float, layers: int) -> void:
	var p := ArbesStreets.Paint.new()
	var body := StaticBody3D.new()
	body.name = "ParkBody"
	root.add_child(body)
	var solid := func(at: Vector2, size: Vector3, yaw: float) -> void:
		ArbesStreets._shape(body, size, Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, foot_y + size.y * 0.5, at.y)))
	_ground(p, foot_y)
	_fountain(p, foot_y)
	solid.call(CENTRE, Vector3(5.6, 0.62, 5.6), 0.0)
	solid.call(CENTRE, Vector3(5.6, 0.62, 5.6), PI * 0.25)
	_statue(p, foot_y)
	solid.call(STATUE, Vector3(1.7, 4.0, 1.7), 0.0)
	for t in trees():
		solid.call(Vector2(t[0], t[1]), Vector3(0.5, 3.0, 0.5), 0.0)

	# Hedges either side of the statue and along the street behind it.
	var face := (CENTRE - STATUE).normalized()
	var side := Vector2(-face.y, face.x)
	for h in [[STATUE + side * 3.0, 2.6, 0.95], [STATUE - side * 3.0, 2.6, 0.95], [STATUE - face * 3.4, 9.0, 1.5],
			[STATUE - face * 3.4 + side * 10.5, 8.0, 1.3], [STATUE - face * 3.4 - side * 10.5, 8.0, 1.3]]:
		_block(p, foot_y, h[0], side.angle(), Vector3(h[1], h[2], 1.2), Color(0.12, 0.19, 0.1), 0.0)
		_block(p, foot_y, h[0], side.angle(), Vector3(float(h[1]) - 0.1, 0.07, 1.1), SNOW, h[2])
		solid.call(h[0], Vector3(h[1], h[2], 1.2), -side.angle())

	# Benches round the ring, facing the fountain, and one along the long path.
	for deg in [20.0, 62.0, 80.0, 98.0, 150.0, 172.0, 238.0, 262.0, 318.0]:
		var d := Vector2.from_angle(deg_to_rad(deg))
		if _near_path(CENTRE + d * (RING_R + 0.4)):
			continue
		_bench(p, foot_y, CENTRE + d * (RING_R + 0.4), -d)
		solid.call(CENTRE + d * (RING_R + 0.4), Vector3(1.9, 0.9, 0.6), -(d.angle() + PI * 0.5))
	# Lamps: white posts with a dark hood.
	for q in [Vector2(23.4, 80.4), Vector2(48.6, 82.0), Vector2(39.0, 103.2), Vector2(5.0, 74.2), Vector2(62.0, 94.0)]:
		_lamp(p, root, foot_y, q, layers)
		solid.call(q, Vector3(0.2, 3.5, 0.2), 0.0)
	# Bins.
	for q in [Vector2(26.0, 77.2), Vector2(50.6, 93.4)]:
		_block(p, foot_y, q, 0.0, Vector3(0.45, 0.85, 0.45), Color(0.08, 0.09, 0.08), 0.15)
		solid.call(q, Vector3(0.45, 1.0, 0.45), 0.0)
	# Low black railing along the streets, open where a path comes in.
	var cut := ArbesStreets.Cutout.new()
	for i in EDGE.size():
		_railing(cut, foot_y, body, EDGE[i], EDGE[(i + 1) % EDGE.size()])
	ArbesStreets._place(root, "Park", p.st.commit(), foot_y, 0.1, layers)
	cut.place(root, "ParkRailing", layers)

	var name_plate := ArbesStreets._label(root, "JAKUB ARBES\n1840 — 1914", Vector3.ZERO, 40, Color(0.2, 0.17, 0.13), layers)
	name_plate.transform = Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)),
		Vector3(STATUE.x + face.x * 0.63, foot_y + 1.15, STATUE.y + face.y * 0.63))
	NoteSpot.make(root, Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), Vector3(STATUE.x, foot_y + 1.6, STATUE.y)),
		Vector3(1.75, 3.2, 1.75), "jakub arbes. wrote horror stories. knew the house, probably.")
	NoteSpot.make(root, Transform3D(Basis(), Vector3(CENTRE.x, foot_y + 0.4, CENTRE.y)), Vector3(5.8, 0.8, 5.8),
		"frozen solid. there are coins in the ice.")


static func _near_path(q: Vector2) -> bool:
	for path in PATHS:
		for i in (path as Array).size() - 1:
			if Geometry2D.get_closest_point_to_segment(q, path[i], path[i + 1]).distance_to(q) < 2.8:
				return true
	return false


static func _flat(p: ArbesStreets.Paint, col: Color, pts: Array, y: float) -> void:
	var out: Array = []
	for q: Vector2 in pts:
		out.append(Vector3(q.x, y, q.y))
	p.face(col, out, Vector3.UP)


static func _circle(at: Vector2, r: float, n := 32) -> Array:
	n = mini(n, 16)
	var out: Array = []
	for i in n:
		out.append(at + Vector2.from_angle(TAU * i / n) * r)
	return out


static func _ground(p: ArbesStreets.Paint, foot_y: float) -> void:
	_flat(p, GRASS, EDGE, foot_y + 0.02)
	# Old snow in patches.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1840
	var poly := PackedVector2Array(EDGE)
	for i in 260:
		var q := Vector2(rng.randf_range(-12.0, 86.0), rng.randf_range(66.0, 118.0))
		var r := rng.randf_range(0.5, 2.3)
		if q.distance_to(CENTRE) < RING_R + r or not Geometry2D.is_point_in_polygon(q, poly):
			continue
		var pts: Array = []
		var turn := rng.randf() * TAU
		for k in 7:
			pts.append(q + Vector2.from_angle(turn + TAU * k / 7.0) * r * rng.randf_range(0.65, 1.0))
		_flat(p, SNOW.lerp(GRASS, rng.randf_range(0.0, 0.5)), pts, foot_y + 0.024 + i * 0.00002)
	for path in PATHS:
		for i in (path as Array).size() - 1:
			var a: Vector2 = path[i]
			var b: Vector2 = path[i + 1]
			var d := (b - a).normalized()
			var s := Vector2(-d.y, d.x)
			_flat(p, STONE.darkened(0.25), [a - d + s * 2.15, b + d + s * 2.15, b + d - s * 2.15, a - d - s * 2.15], foot_y + 0.034)
			_flat(p, GRAVEL, [a - d + s * 2.0, b + d + s * 2.0, b + d - s * 2.0, a - d - s * 2.0], foot_y + 0.04 + i * 0.001)
	_flat(p, STONE.darkened(0.25), _circle(CENTRE, RING_R + 0.15, 40), foot_y + 0.037)
	_flat(p, GRAVEL, _circle(CENTRE, RING_R, 40), foot_y + 0.044)
	_flat(p, STONE.darkened(0.15), _circle(CENTRE, LAWN_R + 0.15, 40), foot_y + 0.05)
	_flat(p, GRASS, _circle(CENTRE, LAWN_R, 40), foot_y + 0.056)
	for i in 26:
		var q := CENTRE + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(3.6, 7.6)
		_flat(p, SNOW.lerp(GRASS, rng.randf_range(0.1, 0.5)), _circle(q, rng.randf_range(0.3, 1.1), 7), foot_y + 0.06 + i * 0.0001)


## A turned stone piece: rings of [radius, height] joined by facets.
static func _turned(p: ArbesStreets.Paint, col: Color, at: Vector3, profile: Array, n := 24) -> void:
	n = mini(n, 8)   # PS1: round things are a handful of flat sides
	for k in profile.size() - 1:
		var lo: Vector2 = profile[k]
		var hi: Vector2 = profile[k + 1]
		for i in n:
			var d0 := Vector2.from_angle(TAU * i / n)
			var d1 := Vector2.from_angle(TAU * (i + 1) / n)
			var m := (d0 + d1).normalized()
			# Outside of the profile: to the right of its direction of travel.
			var out := Vector3(m.x * (hi.y - lo.y), lo.x - hi.x, m.y * (hi.y - lo.y))
			var pts: Array = [at + Vector3(d0.x * lo.x, lo.y, d0.y * lo.x), at + Vector3(d1.x * lo.x, lo.y, d1.y * lo.x),
				at + Vector3(d1.x * hi.x, hi.y, d1.y * hi.x)]
			if hi.x > 0.001:
				pts.append(at + Vector3(d0.x * hi.x, hi.y, d0.y * hi.x))
			if lo.x < 0.001:
				pts = [pts[0], pts[2], pts[3]]
			p.face(col, pts, out)


static func _fountain(p: ArbesStreets.Paint, foot_y: float) -> void:
	var at := Vector3(CENTRE.x, foot_y, CENTRE.y)
	_turned(p, STONE.darkened(0.12), at, [Vector2(3.15, 0.0), Vector2(3.15, 0.14), Vector2(2.95, 0.14)], 32)
	_turned(p, STONE, at, [Vector2(2.9, 0.14), Vector2(3.0, 0.32), Vector2(2.9, 0.5), Vector2(2.68, 0.6), Vector2(2.42, 0.56), Vector2(2.3, 0.44), Vector2(2.3, 0.2)], 32)
	_turned(p, SNOW, at, [Vector2(2.84, 0.56), Vector2(2.68, 0.63), Vector2(2.5, 0.6)], 32)
	_flat(p, Color(0.36, 0.47, 0.55), _circle(CENTRE, 2.32, 24), foot_y + 0.3)   # ice
	_turned(p, Color(0.2, 0.2, 0.19), at, [Vector2(0.55, 0.3), Vector2(0.55, 0.42), Vector2(0.47, 0.42), Vector2(0.47, 0.3)], 20)
	_turned(p, Color(0.62, 0.72, 0.8), at, [Vector2(0.22, 0.3), Vector2(0.1, 0.7), Vector2(0.06, 1.05), Vector2(0.0, 1.25)], 7)   # frozen jet


## Box standing on the ground (or `lift` above it); x runs along `angle` in plan.
static func _block(p: ArbesStreets.Paint, foot_y: float, at: Vector2, angle: float, size: Vector3, col: Color, lift: float) -> void:
	var ax := Vector2.from_angle(angle) * size.x * 0.5
	var az := Vector2.from_angle(angle + PI * 0.5) * size.z * 0.5
	var y0 := foot_y + lift
	var y1 := y0 + size.y
	var c := [at - ax - az, at + ax - az, at + ax + az, at - ax + az]
	_flat(p, col, c, y1)
	for i in 4:
		var a: Vector2 = c[i]
		var b: Vector2 = c[(i + 1) % 4]
		var out := (a + b) * 0.5 - at
		p.face(col, [Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)], Vector3(out.x, 0, out.y))


static func _statue(p: ArbesStreets.Paint, foot_y: float) -> void:
	var f := (CENTRE - STATUE).normalized()
	var s := Vector2(-f.y, f.x)
	var a := s.angle()
	var bronze := Color(0.2, 0.27, 0.23)
	var at := func(across: float, ahead: float) -> Vector2: return STATUE + s * across + f * ahead
	_flat(p, STONE.darkened(0.2), _circle(STATUE, 2.2, 8), foot_y + 0.045)
	_block(p, foot_y, STATUE, a, Vector3(1.7, 0.25, 1.7), STONE.darkened(0.1), 0.0)
	_block(p, foot_y, STATUE, a, Vector3(1.24, 1.55, 1.24), STONE, 0.25)
	_block(p, foot_y, STATUE, a, Vector3(1.42, 0.16, 1.42), STONE.lightened(0.1), 1.8)
	_block(p, foot_y, STATUE, a, Vector3(0.95, 0.1, 0.85), bronze.darkened(0.2), 1.96)
	# A standing man in a long coat, hat in his hand.
	for k in [-1.0, 1.0]:
		_block(p, foot_y, at.call(k * 0.15, 0.06), a, Vector3(0.2, 0.12, 0.4), bronze.darkened(0.15), 2.06)
		_block(p, foot_y, at.call(k * 0.15, 0.0), a, Vector3(0.2, 0.75, 0.24), bronze, 2.1)
		_block(p, foot_y, at.call(k * 0.4, 0.02), a, Vector3(0.16, 0.8, 0.2), bronze.lightened(0.03), 3.02)
	var c := Vector3(STATUE.x, foot_y, STATUE.y)
	_turned(p, bronze, c, [Vector2(0.4, 2.55), Vector2(0.34, 3.1), Vector2(0.38, 3.7), Vector2(0.3, 3.92), Vector2(0.1, 3.98)], 10)
	_turned(p, bronze.lightened(0.06), c, [Vector2(0.09, 3.95), Vector2(0.16, 4.05), Vector2(0.17, 4.22), Vector2(0.11, 4.36), Vector2(0.0, 4.4)], 9)
	_block(p, foot_y, at.call(0.42, 0.14), a, Vector3(0.34, 0.1, 0.3), bronze.darkened(0.2), 2.9)
	_block(p, foot_y, STATUE, a, Vector3(0.4, 0.05, 0.26), SNOW, 3.98)


static func _bench(p: ArbesStreets.Paint, foot_y: float, at: Vector2, face: Vector2) -> void:
	var a := face.angle() + PI * 0.5
	var wood := Color(0.36, 0.23, 0.13)
	for k in 3:
		_block(p, foot_y, at + face * (0.2 - k * 0.17), a, Vector3(1.9, 0.05, 0.13), wood, 0.44)
	for k in 2:
		_block(p, foot_y, at - face * (0.27 + k * 0.03), a, Vector3(1.9, 0.13, 0.05), wood, 0.58 + k * 0.18)
	var s := Vector2.from_angle(a)
	for k in [-0.75, 0.75]:
		_block(p, foot_y, at + s * k, a, Vector3(0.06, 0.44, 0.5), Color(0.06, 0.07, 0.06), 0.0)
		_block(p, foot_y, at + s * k - face * 0.31, a, Vector3(0.06, 0.92, 0.05), Color(0.06, 0.07, 0.06), 0.0)
	_block(p, foot_y, at + face * 0.05 + s * 0.3, a, Vector3(0.9, 0.04, 0.3), SNOW, 0.49)


static func _lamp(p: ArbesStreets.Paint, root: Node3D, foot_y: float, at: Vector2, layers: int) -> void:
	var c := Vector3(at.x, foot_y, at.y)
	_turned(p, Color(0.62, 0.63, 0.62), c, [Vector2(0.09, 0.0), Vector2(0.09, 0.9), Vector2(0.055, 0.95), Vector2(0.045, 3.6)], 8)
	_turned(p, Color(1.0, 0.86, 0.62, 0.0), c, [Vector2(0.1, 3.6), Vector2(0.24, 3.95), Vector2(0.05, 3.97)], 8)
	_turned(p, Color(0.08, 0.09, 0.09), c, [Vector2(0.33, 3.95), Vector2(0.3, 4.03), Vector2(0.0, 4.16)], 10)
	var l := OmniLight3D.new()
	l.position = c + Vector3(0, 3.7, 0)
	l.light_color = Color(1.0, 0.82, 0.58)
	l.light_energy = 1.7
	l.omni_range = 11.0
	l.omni_attenuation = 1.4
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	root.add_child(l)


static func _railing(cut: ArbesStreets.Cutout, foot_y: float, body: StaticBody3D, a: Vector2, b: Vector2) -> void:
	var n := int(a.distance_to(b) / 2.5)
	var step := (b - a) / n
	for i in n:
		var m := a + step * (i + 0.5)
		if _near_path(m) or _near_path(a + step * i) or _near_path(a + step * (i + 1)):
			continue
		var s0 := a + step * i
		var s1 := a + step * (i + 1)
		cut.run(ArbesStreets.Cutout.PARK, Vector3(s0.x, foot_y, s0.y), Vector3(s1.x, foot_y, s1.y), 0.9)
		ArbesStreets._shape(body, Vector3(step.length(), 0.9, 0.08), Transform3D(Basis(Vector3.UP, -step.angle()), Vector3(m.x, foot_y + 0.45, m.y)))
