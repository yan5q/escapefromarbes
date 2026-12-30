extends RefCounted
class_name BackYards

## What stands round the tiny Arbes courtyard: the neighbour's strip of garden
## beside the low annex, the garden walls, the tall white back wings with their
## glass lifts and the shed with the rusty roof (world x, z). The garden strip
## is walkable from the courtyard; everything past its walls is scenery.

## The house's own ground: its yard and the strip beside the annex.
const STRIP_X := 4.6
const STRIP_Z := -3.2
const HIGH_GROUND := [Vector2(STRIP_X, STRIP_Z), Vector2(32.0, STRIP_Z), Vector2(32.0, 19.0), Vector2(STRIP_X, 19.0)]
## The walkable garden: from the garden walls to the annex (x 9.23) and down
## to the kitchen (z 18.59). The courtyard opens onto it, no fence between.
const GARDEN := Rect2(STRIP_X, STRIP_Z, 9.23 - STRIP_X, 18.59 - STRIP_Z)
## Raised beds along the annex (z from, z to) and the cross rails' gates.
const BEDS := [[-2.4, 1.6], [3.0, 7.6], [9.2, 13.6]]
const RAILS_Z := [2.0, 8.2, 14.2]
const GATE := Vector2(6.1, 7.5)
## Walls you can't hop: the garden walls are waist high on the garden side.
const FENCE_H := 3.2


## True where a courtyard edge (a→b) borders the garden: no fence there.
static func opens_onto_garden(a: Vector2, b: Vector2) -> bool:
	return GARDEN.grow(0.05).has_point((a + b) * 0.5)
const PLASTER := Color(0.67, 0.66, 0.64)
const TRIM := Color(0.62, 0.6, 0.56)
const STEEL := Color(0.36, 0.38, 0.4)
const WALL := Color(0.5, 0.49, 0.46)      # grey concrete block


static func build(root: Node3D, foot_y: float, layers: int) -> void:
	var y := foot_y + SchoolCourt.LEVEL
	var h := ArbesStreets.EAVES - SchoolCourt.LEVEL
	var st := SurfaceTool.new()
	# Backs of the row, then the two wings standing out from it, faces left to right.
	for f in [
		[Vector2(-11.6, 19.0), Vector2(-15.0, 19.0), 1], [Vector2(-15.1, 19.0), Vector2(-17.0, 19.0), 1],
		[Vector2(-20.4, 19.0), Vector2(-21.9, 19.0), 1], [Vector2(-30.94, 24.56), Vector2(-34.2, 14.15), 3],
		[Vector2(-21.9, 19.0), Vector2(-21.9, 26.05), 2], [Vector2(-21.9, 26.05), Vector2(-29.63, 26.28), 2], [Vector2(-29.63, 26.28), Vector2(-30.94, 24.56), 1],
		[Vector2(-2.4, 19.0), Vector2(-2.4, 8.5), 3], [Vector2(-2.4, 8.5), Vector2(-11.6, 8.5), 3], [Vector2(-11.6, 8.5), Vector2(-11.6, 19.0), 3],
		[Vector2(-17.0, 19.0), Vector2(-17.0, 13.0), 1], [Vector2(-17.0, 13.0), Vector2(-20.4, 13.0), 1], [Vector2(-20.4, 13.0), Vector2(-20.4, 19.0), 1],
	]:
		st.append_from(_back((f[0] as Vector2).distance_to(f[1]), h, f[2]), 0, ArbesStreets._frame(f[0], f[1], y))
	var p := ArbesStreets.Paint.new()
	_hip(p, Rect2(-11.6, 8.5, 9.2, 10.5), y + h, 3.4)
	_hip(p, Rect2(-20.4, 13.0, 3.4, 6.0), y + h, 2.2)
	_lift(p, Rect2(-2.35, 9.4, 1.9, 2.3), y, h - 1.0)
	_lift(p, Rect2(-17.0, 14.6, 1.6, 2.2), y, h - 2.0)
	_shed(p, y)
	var sprites: Array = []
	_gardens(p, y, foot_y + 1.795, sprites)
	_annex_roof(p)
	st.append_from(p.st.commit(), 0, Transform3D.IDENTITY)
	ArbesStreets._place(root, "BackYards", st.commit(), foot_y, 0.05, layers)
	OsmCity.plant_sprites(root, sprites, layers)
	_garden_body(root, foot_y + 1.795)
	# The one bulb of the courtyard, over the stairwell door.
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(13.6, 3.3, 23.2)
	bulb.light_color = Color(1.0, 0.8, 0.55)
	bulb.light_energy = 0.4
	bulb.omni_range = 7.0
	bulb.omni_attenuation = 1.2
	root.add_child(bulb)
	var glass := ArbesStreets.Paint.new()
	glass.rect(Color(1.0, 0.82, 0.55, 0.0), 13.48, 13.72, 3.2, 3.42, 23.5, 23.72, true)
	glass.rect(Color(0.07, 0.07, 0.07), 13.42, 13.78, 3.42, 3.48, 23.44, 23.8, true)
	ArbesStreets._place(root, "YardBulb", glass.st.commit(), foot_y, 0.05, layers)


## Floor, walls and obstacles of the garden strip; `high` is its ground.
static func _garden_body(root: Node3D, high: float) -> void:
	var body := StaticBody3D.new()
	body.name = "GardenStrip"
	body.set_meta("material_id", "courtyard_exterior")
	root.add_child(body)
	var g := GARDEN
	var mid := g.get_center()
	ArbesStreets._shape(body, Vector3(g.size.x, 0.3, g.size.y), Transform3D(Basis(), Vector3(mid.x, high - 0.15, mid.y)))
	var wall := func(a: Vector2, b: Vector2) -> void:
		var c := (a + b) * 0.5
		var size := Vector3(maxf(absf(b.x - a.x), 0.3), FENCE_H, maxf(absf(b.y - a.y), 0.3))
		ArbesStreets._shape(body, size, Transform3D(Basis(), Vector3(c.x, high + FENCE_H * 0.5, c.y)))
	wall.call(Vector2(g.position.x - 0.05, g.position.y), Vector2(g.position.x - 0.05, g.end.y))   # garden wall
	wall.call(Vector2(g.position.x, g.position.y - 0.05), Vector2(g.end.x, g.position.y - 0.05))   # back wall
	wall.call(Vector2(g.end.x + 0.1, g.position.y), Vector2(g.end.x + 0.1, 17.03))                  # the annex
	# Raised beds: knee high, not something to walk over.
	for bed in BEDS:
		ArbesStreets._shape(body, Vector3(1.2, 1.0, float(bed[1]) - float(bed[0])),
			Transform3D(Basis(), Vector3(8.45, high + 0.5, (float(bed[0]) + float(bed[1])) * 0.5)))
	# Cross rails, through their gates only.
	for z in RAILS_Z:
		wall.call(Vector2(g.position.x, z), Vector2(GATE.x, z))
		wall.call(Vector2(GATE.y, z), Vector2(g.end.x, z))
	# Shrubs and the little conifers along the wall.
	for i in 11:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.45
		cyl.height = 1.6
		cs.shape = cyl
		cs.position = Vector3(5.3, high + 0.8, -2.3 + i * 1.5)
		body.add_child(cs)


## Plain rear wall: patched plaster, small windows, bars on the lowest ones.
static func _back(len: float, h: float, bays: int) -> ArrayMesh:
	var p := ArbesStreets.Paint.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(len * 977.0) + bays
	p.rect(PLASTER, 0.0, len, 0.0, h, -0.1, 0.14)
	p.rect(PLASTER.darkened(0.35), 0.0, len, 0.0, 0.8, 0.14, 0.18)
	for i in int(len * 1.6):
		var x := rng.randf_range(0.0, maxf(len - 1.6, 0.1))
		var y := rng.randf_range(0.8, h - 2.0)
		p.rect(PLASTER.darkened(rng.randf_range(0.03, 0.14)), x, minf(x + rng.randf_range(0.5, 1.6), len), y, y + rng.randf_range(0.3, 1.8), 0.14, 0.143 + i * 0.0003)
	p.rect(TRIM, 0.0, len, h - 0.25, h, 0.14, 0.4)
	p.rect(STEEL.darkened(0.3), len - 0.28, len - 0.16, 0.2, h, 0.14, 0.27)
	var bay := len / bays
	for i in bays:
		var cx := bay * (i + 0.5)
		var w := minf(1.1, bay * 0.55)
		var f := 0
		while f * 3.7 + 3.2 < h:
			var y := f * 3.7 + 1.15
			ArbesStreets._window(p, cx, y, w, 1.75, 0.14, false, rng.randf() < 0.14, TRIM)
			if f == 0:
				for k in 6:
					var bx := cx - w * 0.5 + w * k / 5.0
					p.rect(Color(0.08, 0.08, 0.08), bx - 0.015, bx + 0.015, y, y + 1.75, 0.3, 0.33)
			f += 1
	return p.st.commit()


static func _hip(p: ArbesStreets.Paint, r: Rect2, y: float, rise: float) -> void:
	var a := Vector3(r.position.x - 0.3, y, r.position.y - 0.3)
	var b := Vector3(r.end.x + 0.3, y, r.position.y - 0.3)
	var c := Vector3(r.end.x + 0.3, y, r.end.y)
	var d := Vector3(r.position.x - 0.3, y, r.end.y)
	var m := r.get_center().x
	var r0 := Vector3(m, y + rise, r.position.y + r.size.x * 0.45)
	var r1 := Vector3(m, y + rise, r.end.y)
	p.face(ArbesStreets.TILE, [a, b, r0], Vector3.UP)
	p.face(ArbesStreets.TILE, [b, c, r1, r0], Vector3.UP)
	p.face(ArbesStreets.TILE.darkened(0.08), [d, a, r0, r1], Vector3.UP)


## A lift added to the back of a house: steel frame, dull glass.
static func _lift(p: ArbesStreets.Paint, r: Rect2, y: float, h: float) -> void:
	p.rect(Color(0.36, 0.43, 0.45), r.position.x + 0.05, r.end.x - 0.05, y, y + h, r.position.y + 0.05, r.end.y - 0.05, true)
	for x in [r.position.x, r.end.x - 0.12]:
		for z in [r.position.y, r.end.y - 0.12]:
			p.rect(STEEL, x, float(x) + 0.12, y, y + h, z, float(z) + 0.12, true)
	var k := 0
	while k * 1.85 < h:
		var ry := y + k * 1.85
		p.rect(STEEL, r.position.x, r.end.x, ry, ry + 0.1, r.position.y, r.end.y, true)
		k += 1
	p.rect(STEEL.darkened(0.3), r.position.x - 0.1, r.end.x + 0.1, y + h, y + h + 0.15, r.position.y - 0.1, r.end.y + 0.1, true)


static func _shed(p: ArbesStreets.Paint, y: float) -> void:
	p.rect(PLASTER.darkened(0.08), -11.2, -3.4, y, y + 2.5, 3.8, 8.4, true)
	for i in 13:     # sheets of the roof, some rusted through to brown
		var x := -11.4 + i * 0.63
		var col := Color(0.44, 0.24, 0.14) if i % 4 == 1 or i % 5 == 3 else Color(0.5, 0.52, 0.52)
		p.face(col, [Vector3(x, y + 2.55, 3.5), Vector3(x + 0.6, y + 2.55, 3.5), Vector3(x + 0.6, y + 3.35, 8.5), Vector3(x, y + 3.35, 8.5)], Vector3.UP)
	p.face(PLASTER.darkened(0.12), [Vector3(-3.4, y + 2.5, 3.8), Vector3(-3.4, y + 2.5, 8.4), Vector3(-3.4, y + 3.3, 8.4)], Vector3.RIGHT)
	p.rect(Color(0.16, 0.2, 0.22), -5.2, -4.1, y, y + 2.1, 3.72, 3.8, true)
	p.rect(Color(0.05, 0.38, 0.3), -4.0, -3.3, y, y + 1.7, 3.55, 3.75, true)      # tarpaulin
	p.rect(TRIM, -9.4, -8.2, y + 0.9, y + 2.0, 3.74, 3.8, true)
	p.rect(ArbesStreets.GLASS, -9.3, -8.3, y + 1.0, y + 1.9, 3.7, 3.8, true)


static func _gardens(p: ArbesStreets.Paint, low: float, high: float, sprites: Array) -> void:
	# Trodden snow and rubble dust on the low ground round the school's court.
	ArbesPark._flat(p, Color(0.4, 0.4, 0.42), [Vector2(-33.0, 12.0), Vector2(-30.0, 27.0), Vector2(6.4, 27.0), Vector2(STRIP_X, 18.6), Vector2(STRIP_X, STRIP_Z), Vector2(32.0, STRIP_Z), Vector2(32.0, -46.0), Vector2(-16.0, -46.0)], low + 0.002)
	# The neat strip beside the annex, up on the yard's level.
	ArbesPark._flat(p, ArbesPark.GRASS, [Vector2(STRIP_X, STRIP_Z), Vector2(9.2, STRIP_Z), Vector2(9.2, 17.0), Vector2(6.3, 18.5), Vector2(STRIP_X, 18.5)], high + 0.02)
	ArbesPark._flat(p, Color(0.45, 0.44, 0.42), [Vector2(STRIP_X, 14.4), Vector2(9.2, 14.4), Vector2(9.2, 17.0), Vector2(6.3, 18.5), Vector2(STRIP_X, 18.5)], high + 0.03)
	# The neighbour's wild garden below its wall.
	ArbesPark._flat(p, ArbesPark.GRASS.darkened(0.25), [Vector2(-5.2, -5.5), Vector2(STRIP_X, STRIP_Z), Vector2(STRIP_X, 18.5), Vector2(-2.4, 18.9), Vector2(-7.4, 1.2)], low + 0.015)
	var rng := RandomNumberGenerator.new()
	rng.seed = 70
	for i in 34:
		var up := i % 3 == 0
		var q := Vector2(rng.randf_range(5.8, 7.4), rng.randf_range(-3.0, 13.4)) if up else Vector2(rng.randf_range(0.3, 3.8), rng.randf_range(8.6, 17.5))
		ArbesPark._flat(p, ArbesPark.SNOW.lerp(ArbesPark.GRASS, rng.randf_range(0.0, 0.4)), ArbesPark._circle(q, rng.randf_range(0.3, 0.7 if up else 1.1), 7), (high if up else low) + 0.034 + i * 0.0003)
	# The neighbour's walled car park, two white cars in it for the night.
	ArbesPark._flat(p, Color(0.34, 0.33, 0.32), [Vector2(-7.2, 1.6), Vector2(-4.5, -8.0), Vector2(STRIP_X, STRIP_Z), Vector2(STRIP_X, 7.6), Vector2(-3.4, 7.6), Vector2(-3.4, 3.4)], low + 0.045)
	for c in [[Vector2(-0.6, 2.6), 1.2], [Vector2(2.6, 3.0), 1.45]]:
		p.st.append_from(ArbesStreets._car_mesh(ArbesStreets.WHITE, false), 0, Transform3D(Basis(Vector3.UP, c[1]), Vector3(c[0].x, low + 0.05, c[0].y)))
	ArbesPark._block(p, low, Vector2(0.6, 7.7), 0.0, Vector3(8.0, 1.9, 0.25), WALL, 0.0)
	# Garden walls: these two also hold the strip up, the third is the lane's.
	for w in [[Vector2(STRIP_X, 18.5), Vector2(STRIP_X, STRIP_Z), high + 0.75], [Vector2(STRIP_X, STRIP_Z), Vector2(21.6, STRIP_Z), high + 0.6],
			[Vector2(-4.5, -8.1), Vector2(STRIP_X, STRIP_Z), low + 1.6]]:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var mid := (a + b) * 0.5
		var h: float = float(w[2]) - low
		ArbesPark._block(p, low, mid, (b - a).angle(), Vector3(a.distance_to(b), h, 0.28), WALL, 0.0)
		ArbesPark._block(p, low, mid, (b - a).angle(), Vector3(a.distance_to(b) + 0.1, 0.1, 0.42), WALL.lightened(0.2), h)
		for i in int(a.distance_to(b) / 3.6) + 1:
			var post := a + (b - a).normalized() * i * 3.6
			ArbesPark._block(p, low, post, (b - a).angle(), Vector3(0.42, h + 0.45, 0.42), WALL.lightened(0.1), 0.0)
			ArbesPark._block(p, low, post, (b - a).angle(), Vector3(0.54, 0.1, 0.54), WALL.lightened(0.25), h + 0.45)
	# Low green rails across the strip.
	var iron := Color(0.07, 0.14, 0.09)
	for z in RAILS_Z:
		for k in 15:
			var x := STRIP_X + 0.3 + k * 0.29
			if x > GATE.x - 0.05 and x < GATE.y + 0.05:
				continue
			ArbesPark._block(p, high, Vector2(x, z), 0.0, Vector3(0.03, 0.8, 0.03), iron, 0.0)
		for x in [GATE.x, GATE.y]:     # gate posts
			ArbesPark._block(p, high, Vector2(x, z), 0.0, Vector3(0.07, 0.95, 0.07), iron, 0.0)
		for h in [0.25, 0.75]:
			for run in [Vector2(STRIP_X + 0.2, GATE.x), Vector2(GATE.y, 9.1)]:
				ArbesPark._block(p, high, Vector2((run.x + run.y) * 0.5, z), 0.0, Vector3(run.y - run.x, 0.04, 0.04), iron, h)
	_plants(p, high, sprites)
	# Bare bushes and rubbish under the walls.
	for i in 14:
		var q: Vector2 = [Vector2(3.0, 15.5), Vector2(0.8, 13.5), Vector2(3.0, 10.5)][i % 3]
		q += Vector2(rng.randf_range(-0.7, 0.5), rng.randf_range(-1.6, 1.6))
		sprites.append([q.x, low, q.y, rng.randf_range(1.6, 2.6), 2 if i % 4 else 1])
	# The lane behind: a heap of bricks, planks, skips.
	for i in 90:
		var q := Vector2(rng.randf_range(1.0, 13.0), rng.randf_range(-8.2, -5.6))
		ArbesPark._block(p, low, q, rng.randf() * PI, Vector3(rng.randf_range(0.3, 0.9), rng.randf_range(0.15, 0.7), rng.randf_range(0.2, 0.5)), Color(0.55, 0.42, 0.3).darkened(rng.randf_range(0.0, 0.4)), 0.0)
	for s in [[Vector2(-1.6, -9.6), 0.5, Color(0.72, 0.16, 0.1)], [Vector2(1.6, -10.6), 0.15, Color(0.78, 0.28, 0.1)], [Vector2(4.8, -11.0), -0.2, Color(0.66, 0.1, 0.16)]]:
		ArbesPark._block(p, low, s[0], s[1], Vector3(2.6, 1.2, 1.5), s[2], 0.1)


## The garden before ThinkHome: beds along the annex, clipped shrubs, little
## conifers, tufts of grass and ivy over the wall.
static func _plants(p: ArbesStreets.Paint, y: float, sprites: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40
	# Raised beds of old boards under the windows: dead stalks and snow now.
	for bed in BEDS:
		var z0: float = bed[0]
		var z1: float = bed[1]
		var mid := Vector2(8.45, (z0 + z1) * 0.5)
		ArbesPark._block(p, y, mid, 0.0, Vector3(1.2, 0.34, z1 - z0), Color(0.33, 0.23, 0.15), 0.0)
		ArbesPark._block(p, y, mid, 0.0, Vector3(1.04, 0.05, z1 - z0 - 0.16), ArbesPark.SNOW.darkened(0.1), 0.32)
		var z := z0 + 0.5
		while z < z1 - 0.3:
			sprites.append([8.45 + rng.randf_range(-0.25, 0.25), y + 0.36, z, rng.randf_range(0.45, 0.75), 3])
			z += rng.randf_range(0.6, 1.0)
	# Shrubs and small conifers along the wall.
	for i in 11:
		var x := 5.25 + rng.randf_range(-0.12, 0.2)
		var z := -2.3 + i * 1.5
		if i % 3 == 1:
			sprites.append([x, y, z, rng.randf_range(1.9, 2.6), 0])
		else:
			sprites.append([x, y, z, rng.randf_range(1.3, 1.7), 1])
	# Dead grass standing out of the snow.
	for i in 26:
		sprites.append([rng.randf_range(5.9, 7.6), y, rng.randf_range(-2.8, 13.8), rng.randf_range(0.35, 0.6), 3])
	# Ivy hanging over the garden wall (evergreen, almost black at night).
	for i in 46:
		var z := rng.randf_range(5.5, 16.5)
		var h := rng.randf_range(0.0, 0.75)
		ArbesPark._block(p, y, Vector2(STRIP_X + 0.17, z), 0.0, Vector3(0.07, rng.randf_range(0.15, 0.4), rng.randf_range(0.2, 0.5)), Color(0.1, 0.16, 0.12).darkened(rng.randf_range(0.0, 0.3)), h)


## Dusty red sheeting on the low annex (ThinkHome, MMJ Vertex), snow in patches.
static func _annex_roof(p: ArbesStreets.Paint) -> void:
	var red := Color(0.52, 0.27, 0.25)
	var y := 4.98      # just over the level's own flat roof, inside its parapet
	for i in 9:
		var z := 0.14 + i * 1.86
		p.face(red.darkened(0.05 * (i % 3)), [Vector3(9.36, y, z), Vector3(15.86, y, z), Vector3(15.86, y, z + 1.82), Vector3(9.36, y, z + 1.82)], Vector3.UP)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 16:
		var q := Vector2(rng.randf_range(10.4, 14.9), rng.randf_range(1.2, 15.8))
		ArbesPark._flat(p, ArbesPark.SNOW.lerp(red, rng.randf_range(0.0, 0.4)), ArbesPark._circle(q, rng.randf_range(0.3, 1.0), 7), y + 0.01 + i * 0.0005)
