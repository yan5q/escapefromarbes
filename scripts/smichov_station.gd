extends RefCounted
class_name SmichovStation

## Smíchovské nádraží for the first shot of the opening: the sandstone hall with
## its long canopy, the pink wing, the bus stop at the kerb and a PID city bus.
## Front of the hall at z = 0 facing +z; x to the right as you look at it.

const SAND := Color(0.72, 0.6, 0.44)
const PINK := Color(0.62, 0.33, 0.29)
const DARK := Color(0.06, 0.065, 0.075)
const STEEL := Color(0.42, 0.44, 0.45)
const LIT := Color(0.95, 0.8, 0.52, 0.0)       # alpha 0 = glows
const RED := Color(0.86, 0.16, 0.12)
const WHITE := Color(0.88, 0.87, 0.83)
const BUS_Z := 11.35      # at the kerb under the canopy, doors to the station
const ISLAND := 16.2


static func build(parent: Node3D, foot_y: float) -> void:
	var p := ArbesStreets.Paint.new()
	_ground(p)
	_hall(p)
	_pink_wing(p)
	_square(p)
	ArbesStreets._place(parent, "Station", p.st.commit(), foot_y, 0.15, 1)
	for s in [[Vector3(4.6, 4.55, 7.12), 84], [Vector3(37.0, 4.55, 7.12), 60]]:
		ArbesStreets._label(parent, "Praha Smíchov", s[0], s[1], Color(0.95, 0.95, 0.95), 1)
	ArbesStreets._label(parent, "KADEŘNICTVÍ", Vector3(-24.5, 3.17, 0.32), 60, Color(0.75, 0.12, 0.1), 1)
	ArbesStreets._label(parent, "JÍZDENKY", Vector3(10.7, 3.1, 1.62), 56, Color(0.12, 0.08, 0.02), 1)
	for x in [-13.0, 27.0, 52.0]:
		for s in [-1.0, 1.0]:
			var l := OmniLight3D.new()
			l.position = Vector3(x + s * 1.9, 8.2, 17.6)
			l.light_color = Color(1.0, 0.72, 0.42)
			l.light_energy = 3.2
			l.omni_range = 15.0
			l.omni_attenuation = 1.3
			parent.add_child(l)


static func _ground(p: ArbesStreets.Paint) -> void:
	var flat := func(col: Color, x0: float, x1: float, z0: float, z1: float, y: float) -> void:
		p.face(col, [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)], Vector3.UP)
	flat.call(Color(0.12, 0.12, 0.13), -200.0, 200.0, -120.0, 120.0, 0.0)
	flat.call(Color(0.4, 0.38, 0.36), -60.0, 90.0, -2.0, 9.6, 0.05)
	flat.call(Color(0.6, 0.58, 0.55), -60.0, 90.0, 9.6, 9.85, 0.06)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 100:
		for k in 4:
			var x := -40.0 + i
			var z := 5.6 + k
			flat.call(Color(0.42, 0.4, 0.38).darkened(rng.randf_range(0.0, 0.25)), x, x + 0.95, z, z + 0.95, 0.056)
	# Island platform with its worn yellow edges, tram tracks in front.
	p.rect(Color(0.36, 0.35, 0.34), -60.0, 90.0, 0.0, 0.16, ISLAND, 23.0)
	p.face(Color(0.36, 0.35, 0.34), [Vector3(-60, 0.16, ISLAND), Vector3(90, 0.16, ISLAND), Vector3(90, 0.16, 23), Vector3(-60, 0.16, 23)], Vector3.UP)
	for z in [ISLAND, 22.78]:
		flat.call(Color(0.62, 0.52, 0.2), -60.0, 90.0, z, float(z) + 0.22, 0.17)
	for z in [25.0, 26.45, 29.0, 30.45]:
		flat.call(Color(0.5, 0.5, 0.5), -100.0, 120.0, z, float(z) + 0.09, 0.03)
	for i in 26:
		flat.call(Color(0.75, 0.75, 0.72), -50.0 + i * 5.0, -48.0 + i * 5.0, 12.6, 12.72, 0.03)
	for q in [Vector2(-20.0, 11.2), Vector2(3.0, 20.0), Vector2(24.0, 11.0), Vector2(-9.0, 12.0)]:   # wet patches
		var pts: Array = []
		for i in 12:
			var d := Vector2.from_angle(TAU * i / 12.0) * Vector2(2.4, 0.6)
			pts.append(Vector3(q.x + d.x, 0.175 if q.y > ISLAND else 0.06, q.y + d.y))
		p.face(Color(0.16, 0.17, 0.2), pts, Vector3.UP)


## Sandstone cladding: slabs a shade apart with thin joints.
static func _panels(p: ArbesStreets.Paint, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	p.rect(SAND.darkened(0.3), x0, x1, y0, y1, z - 0.3, z)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x1 * 10.0)
	var y := y0
	while y < y1 - 0.05:
		var x := x0
		while x < x1 - 0.05:
			p.rect(SAND.darkened(rng.randf_range(0.0, 0.2)), x + 0.015, minf(x + 1.5, x1) - 0.015, y + 0.015, minf(y + 0.75, y1) - 0.015, z, z + 0.03)
			x += 1.5
		y += 0.75


static func _hall(p: ArbesStreets.Paint) -> void:
	# The tall block on the left, then the long hall stepping down beside it.
	_panels(p, -15.0, 1.5, 0.0, 13.5, 0.0)
	p.rect(SAND.darkened(0.45), -15.1, 1.6, 13.5, 13.7, -12.0, 0.12, true)
	p.rect(SAND.darkened(0.2), 1.4, 1.5, 5.4, 13.5, -12.0, 0.0, true)
	p.rect(DARK, -14.6, -11.6, 13.7, 15.2, -5.0, -3.0, true)      # plant and aerials
	for x in [-10.6, -9.4]:
		p.rect(STEEL.darkened(0.4), x, float(x) + 0.08, 13.7, 17.2, -3.1, -3.0, true)
	# Upper hall: pillars and tall windows under a flat eaves slab.
	p.rect(DARK, 1.5, 64.0, 5.4, 9.2, -1.6, -1.0)
	p.rect(SAND, 1.5, 64.0, 8.7, 9.7, -1.4, 0.2)
	p.rect(SAND.darkened(0.45), 1.4, 64.2, 9.7, 9.85, -12.0, 0.4, true)
	p.rect(SAND.darkened(0.12), 1.5, 64.0, 5.4, 5.9, -1.4, -0.2)
	for bay in 23:
		var x := 2.6 + bay * 2.6
		p.rect(SAND, x - 0.75, x - 0.05, 5.4, 8.7, -1.4, 0.0)
		var warm := bay % 5 == 1 or bay % 7 == 3
		p.rect(Color(0.7, 0.52, 0.3, 0.0) if warm else Color(0.12, 0.15, 0.2), x, x + 1.8, 5.95, 8.65, -1.4, -0.85)
		for k in 4:
			p.rect(Color(0.3, 0.13, 0.09), x, x + 1.8, 5.95 + k * 0.68, 6.02 + k * 0.68, -0.85, -0.78)
		p.rect(Color(0.3, 0.13, 0.09), x + 0.87, x + 0.93, 5.95, 8.65, -0.85, -0.77)
	# The canopy running the whole length.
	p.rect(DARK, -3.5, 66.0, 3.62, 3.7, 0.0, 6.9, true)
	p.rect(SAND.darkened(0.45), -3.6, 66.1, 5.4, 5.46, 0.0, 7.05, true)
	_panels(p, -3.5, 66.0, 3.7, 5.4, 7.0)
	p.rect(SAND.darkened(0.15), -3.55, -3.5, 3.7, 5.4, 0.0, 7.0, true)
	for i in 14:   # strip lights under it
		p.rect(LIT, -1.0 + i * 4.8, 0.6 + i * 4.8, 3.56, 3.62, 3.2, 3.4, true)
	# Under the canopy: glazed entrances, a lit ticket kiosk, billboards.
	p.rect(SAND.darkened(0.35), 1.5, 66.0, 0.0, 3.62, -0.3, 0.0)
	for g in [[1.6, 8.0], [22.0, 36.0], [42.0, 62.0]]:
		p.rect(Color(0.5, 0.42, 0.26, 0.0), g[0], g[1], 0.3, 3.2, 0.0, 0.05)
		var gx: float = g[0]
		while gx < float(g[1]):
			p.rect(DARK, gx - 0.06, gx + 0.06, 0.0, 3.4, 0.05, 0.14)
			gx += 1.15
		for y in [0.0, 2.3, 3.2]:
			p.rect(DARK, g[0], g[1], y, float(y) + 0.15, 0.05, 0.12)
	p.rect(Color(0.75, 0.6, 0.15), 9.0, 12.4, 0.0, 1.1, 0.0, 1.5)
	p.rect(LIT, 9.1, 12.3, 1.1, 2.7, 0.0, 1.45)
	p.rect(Color(0.82, 0.66, 0.16), 9.0, 12.4, 2.7, 3.5, 0.0, 1.6)
	for b in [[13.6, 19.8, Color(0.82, 0.34, 0.08), Color(0.92, 0.8, 0.2)], [37.0, 41.0, Color(0.72, 0.1, 0.14), WHITE]]:
		p.rect(SAND.darkened(0.3), float(b[0]) - 0.4, float(b[1]) + 0.4, 0.0, 3.62, 5.9, 6.2, true)
		p.rect(Color(0.1, 0.3, 0.14), b[0], b[1], 0.7, 3.4, 6.2, 6.4)
		p.rect(b[2], float(b[0]) + 0.15, float(b[1]) - 0.15, 0.85, 3.25, 6.4, 6.42)
		p.rect(b[3], float(b[0]) + 0.5, float(b[0]) + 2.2, 1.2, 1.9, 6.42, 6.43)
		p.poly(b[3], StreetFacade._disc(float(b[1]) - 1.1, 2.2, 0.7), 6.42, 6.43)
	for i in 6:
		p.rect(SAND.darkened(0.2), -3.0 + i * 11.5, -2.55 + i * 11.5, 0.0, 3.62, 6.2, 6.65, true)
	# Blue name boards with the yellow metro mark.
	for s in [[1.0, 8.2], [34.5, 39.5]]:
		p.rect(Color(0.05, 0.14, 0.5), s[0], s[1], 4.15, 4.95, 7.03, 7.1)
	p.rect(Color(0.92, 0.75, 0.1), 0.1, 0.9, 4.15, 4.95, 7.03, 7.1)
	p.poly(DARK, PackedVector2Array([Vector2(0.25, 4.7), Vector2(0.75, 4.7), Vector2(0.5, 4.35)]), 7.1, 7.11)


static func _pink_wing(p: ArbesStreets.Paint) -> void:
	p.rect(PINK, -52.0, -15.0, 0.0, 11.4, -10.0, 0.0)
	p.rect(PINK.darkened(0.4), -52.1, -14.9, 11.4, 11.6, -10.0, 0.2, true)
	for f in 2:
		for i in 9:
			var x := -51.0 + i * 4.0
			var y := 4.9 + f * 3.2
			var on := (i * 3 + f * 5) % 7 == 2
			p.rect(WHITE.darkened(0.2), x, x + 3.0, y, y + 1.7, 0.0, 0.08)
			for k in 3:
				p.rect(LIT if on else Color(0.12, 0.15, 0.2), x + 0.08 + k * 0.98, x + 0.98 + k * 0.98, y + 0.1, y + 1.6, 0.0, 0.1)
	for i in 6:   # little shops
		var x := -50.0 + i * 5.8
		p.rect(WHITE, x, x + 4.6, 2.75, 3.6, 0.0, 0.3)
		p.rect(Color(0.8, 0.45, 0.2, 0.0) if i == 4 else Color(0.1, 0.12, 0.16), x + 0.1, x + 3.0, 0.7, 2.6, 0.0, 0.08)
		p.rect(WHITE.darkened(0.3), x + 3.2, x + 4.4, 0.0, 2.6, 0.0, 0.06)
		p.rect(Color(0.12, 0.14, 0.18), x + 3.35, x + 4.25, 0.9, 2.45, 0.06, 0.09)


static func _square(p: ArbesStreets.Paint) -> void:
	# Double-armed lamps on the island, tram wires along the tracks.
	for x in [-13.0, 27.0, 52.0]:
		p.rect(STEEL, x - 0.08, float(x) + 0.08, 0.0, 8.5, 17.5, 17.7, true)
		p.rect(STEEL, x - 2.0, float(x) + 2.0, 8.5, 8.6, 17.55, 17.65, true)
		for s in [-1.0, 1.0]:
			var hx: float = x + s * 2.0
			p.rect(DARK, hx - 0.45, hx + 0.45, 8.45, 8.65, 17.4, 17.8, true)
			p.rect(Color(1.0, 0.8, 0.5, 0.0), hx - 0.38, hx + 0.38, 8.38, 8.45, 17.45, 17.75, true)
	for z in [25.7, 29.7]:
		p.rect(DARK, -100.0, 120.0, 6.2, 6.22, z, float(z) + 0.02, true)
	# Red and white railing along the island, open at the stop.
	for seg in [[-34.0, 14], [24.0, 14]]:
		for k in int(seg[1]):
			var x: float = seg[0] + k * 1.5
			p.rect(WHITE, x, x + 0.07, 0.16, 1.15, 19.95, 20.02, true)
			for y in [0.6, 1.08]:
				p.rect(RED if k % 2 == 0 else WHITE, x, x + 1.5, y, float(y) + 0.06, 19.96, 20.01, true)
	# The stop: red post with sign and timetable, a small shelter with a bench.
	p.rect(RED, 5.0, 5.12, 0.05, 3.1, 9.2, 9.32, true)
	p.rect(WHITE, 4.7, 5.42, 2.4, 3.1, 9.23, 9.29, true)
	p.rect(Color(0.08, 0.22, 0.6), 4.77, 5.35, 2.62, 3.03, 9.22, 9.3, true)
	p.rect(WHITE, 4.8, 5.32, 1.2, 2.0, 9.23, 9.29, true)
	for x in [-32.0, -27.4]:
		p.rect(STEEL.darkened(0.3), x, float(x) + 0.08, 0.16, 2.5, 18.9, 19.0, true)
	p.rect(STEEL.darkened(0.4), -32.2, -27.1, 2.5, 2.62, 17.5, 19.2, true)
	p.rect(Color(0.36, 0.23, 0.13), -31.6, -28.0, 0.6, 0.68, 18.3, 18.75, true)
	# The red kiosk, a taxi and parked cars on the far kerb.
	p.rect(Color(0.7, 0.1, 0.1), -9.0, -7.6, 0.05, 2.3, 7.4, 8.8, true)
	p.rect(Color(0.1, 0.32, 0.18), -9.2, -7.4, 2.3, 2.5, 7.2, 9.0, true)
	for c in [[-36.0, Color(0.88, 0.7, 0.08), true], [-42.5, Color(0.38, 0.44, 0.52), true], [40.0, WHITE, false]]:
		p.st.append_from(ArbesStreets._car_mesh(c[1], c[2]), 0, Transform3D(Basis(), Vector3(c[0], 0.0, 10.9)))
	# The hill over the tracks, a few windows awake.
	p.poly(Color(0.07, 0.09, 0.08), PackedVector2Array([Vector2(-140, 0), Vector2(150, 0), Vector2(150, 16), Vector2(110, 24),
		Vector2(70, 21), Vector2(30, 27), Vector2(-20, 19), Vector2(-80, 25), Vector2(-140, 14)]), -118.0, -110.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	for i in 46:
		var hx := rng.randf_range(-120.0, 140.0)
		var hy := rng.randf_range(9.0, 18.0)
		p.rect(Color(1.0, 0.8, 0.5, 0.0), hx, hx + 0.5, hy, hy + 0.6, -110.0, -109.9)


## A 12 m low-floor PID bus, nose to +x, doors on +z, wheels on y = 0.
static func bus(parent: Node3D, foot_y: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Bus"
	parent.add_child(root)
	var p := ArbesStreets.Paint.new()
	var black := Color(0.045, 0.045, 0.05)
	var cream := Color(0.9, 0.88, 0.8)
	var pane := Color(0.62, 0.6, 0.48, 0.0)
	var w := 1.275
	p.rect(cream, -6.0, 5.95, 0.32, 2.95, -w, w, true)
	p.rect(black, -5.9, 5.6, 2.95, 3.08, -w + 0.12, w - 0.12, true)
	for s in [-1.0, 1.0]:
		# A panel on this side, standing `out` proud of the body.
		var o := func(col: Color, x0: float, x1: float, y0: float, y1: float, out: float) -> void:
			p.rect(col, x0, x1, y0, y1, minf(s * w, s * (w + out)), maxf(s * w, s * (w + out)), true)
		o.call(black, -5.8, 6.0, 0.98, 2.68, 0.012)
		for r in [[-4.2, -2.6], [0.6, 3.2]]:      # red flashes on the roof edge
			o.call(RED, r[0], r[1], 2.68, 2.95, 0.012)
		o.call(RED, -5.0, -1.9, 0.36, 1.0, 0.014)
		o.call(RED, 1.6, 4.3, 0.36, 1.0, 0.014)
		# The lit saloon behind the windows, seat backs showing dark.
		for q in [[-5.6, -4.75], [-3.1, -1.75], [-1.65, -0.3], [1.35, 2.75], [2.85, 4.2]]:
			o.call(pane, q[0], q[1], 1.12, 2.35, 0.02)
			var sx: float = float(q[0]) + 0.15
			while sx < float(q[1]) - 0.35:
				o.call(Color(0.35, 0.07, 0.07), sx, sx + 0.34, 1.12, 1.62, 0.026)
				sx += 0.62
			o.call(black, q[0], q[1], 1.98, 2.02, 0.028)
		for d in [-4.65, -0.2, 4.35]:             # doors on the kerb side only
			if s > 0.0:
				o.call(black, d, d + 1.45, 0.36, 2.6, 0.024)
				for k in 2:
					o.call(pane, d + 0.1 + k * 0.68, d + 0.67 + k * 0.68, 0.55, 2.45, 0.032)
					o.call(Color(0.8, 0.68, 0.15), d + 0.6 + k * 0.17, d + 0.63 + k * 0.17, 0.95, 1.9, 0.05)
			else:
				o.call(pane, d + 0.1, d + 1.35, 1.12, 2.35, 0.02)
		for wx in [-3.45, 3.0]:
			for ring in [[0.62, black, 0.022], [0.49, Color(0.09, 0.09, 0.095), 0.04], [0.29, Color(0.55, 0.55, 0.55), 0.05], [0.1, STEEL, 0.07]]:
				var z0: float = s * (w - 0.2)
				var z1: float = s * (w + float(ring[2]))
				p.poly(ring[1], StreetFacade._disc(wx, 0.5, ring[0]), minf(z0, z1), maxf(z0, z1), true)
		p.rect(black, 6.05, 6.35, 1.75, 2.5, s * 1.42 - 0.1, s * 1.42 + 0.1, true)     # mirror
		p.rect(black, 5.85, 6.3, 2.5, 2.58, s * 1.35 - 0.05, s * 1.35 + 0.05, true)
	# Front: windscreen, cab, headlights, red corner. Then the tail.
	p.rect(cream, 5.95, 6.05, 0.32, 1.0, -w + 0.04, w - 0.04, true)
	p.rect(black, 5.95, 6.03, 1.0, 2.98, -w + 0.04, w - 0.04, true)
	var end := func(col: Color, z0: float, z1: float, y0: float, y1: float, x: float) -> void:
		p.face(col, [Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), Vector3(x, y1, z0)], Vector3.RIGHT * signf(x))
	end.call(Color(0.2, 0.2, 0.17, 0.0), -1.1, 1.1, 1.15, 2.42, 6.04)
	end.call(Color(0.1, 0.1, 0.1), -1.0, -0.35, 1.15, 1.85, 6.05)
	end.call(black, -0.8, 0.8, 0.62, 0.82, 6.06)
	end.call(RED, 0.5, 1.2, 0.36, 0.58, 6.06)
	end.call(black, -1.05, 1.05, 1.5, 2.7, -6.01)
	for s in [-1.0, 1.0]:
		end.call(Color(1.0, 0.97, 0.85, 0.0), minf(s * 0.78, s * 1.2), maxf(s * 0.78, s * 1.2), 0.62, 0.82, 6.07)
		end.call(Color(0.9, 0.06, 0.04, 0.0), minf(s * 0.95, s * 1.2), maxf(s * 0.95, s * 1.2), 0.8, 1.25, -6.02)
	ArbesStreets._place(root, "Body", p.st.commit(), foot_y, 0.5, 1)
	var amber := Color(1.0, 0.62, 0.12)
	ArbesStreets._label(root, "125 ARBESOVO NÁM.", Vector3(6.06, 2.68, 0.0), 40, amber, 1).rotation.y = PI * 0.5
	for s in [-1.0, 1.0]:
		var dest := ArbesStreets._label(root, "125 ARBESOVO NÁM.", Vector3(3.0, 2.5, s * (w + 0.045)), 24, amber, 1)
		var pid := ArbesStreets._label(root, "pid", Vector3(-1.0, 0.66, s * (w + 0.03)), 70, RED, 1)
		for l in [dest, pid]:
			l.rotation.y = 0.0 if s > 0.0 else PI
	for s in [-0.95, 0.95]:
		var beam := SpotLight3D.new()
		beam.position = Vector3(6.1, 0.75, s)
		beam.rotation = Vector3(-0.08, -PI * 0.5, 0.0)
		beam.light_color = Color(1.0, 0.95, 0.85)
		beam.light_energy = 4.0
		beam.spot_range = 18.0
		beam.spot_angle = 28.0
		root.add_child(beam)
	var saloon := OmniLight3D.new()     # spill from the windows onto the road
	saloon.position = Vector3(0.5, 1.9, -2.6)
	saloon.light_color = Color(1.0, 0.93, 0.75)
	saloon.light_energy = 1.0
	saloon.omni_range = 6.0
	root.add_child(saloon)
	return root
