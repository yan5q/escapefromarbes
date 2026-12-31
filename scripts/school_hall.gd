extends RefCounted
class_name SchoolHall

## The entrance hall of SSPŠ and the same hall on the three floors above it, joined
## by one staircase of three flights round an open well. On every floor there is
## the mosaic, and two corridors: one ahead as you come off the stairs, one to
## the left. In the school front's frame, like SchoolInside.

const BASE := SchoolCourt.FLOOR
const STOREY := 4.5
const FLOORS := 4
const LOW := 3.2                                 # ceiling of the corridors
const HALL := Rect2(9.3, -12.9, 7.1, 7.9)        # x, z, size
const BAY := Rect2(3.9, -12.9, 5.4, 7.9)         # the staircase, behind the pillars
const AHEAD := Rect2(16.4, -8.2, 33.6, 3.2)
const LEFT := Rect2(13.2, -14.2, 2.9, 1.3)        # its mouth, by the hall's right wall; the rest runs straight on (_bend)
const FAR := 40.0
const BAYS := 9
const HIDE_BAYS := [2, 6]                         # a tall cupboard past the doors of these: you fit in
const SHORT := 28.5                              # where the corridor ahead ends on the ground floor
const ATTIC := 2.8                               # ceiling of the fourth floor, under the eaves
const SHAFT := Rect2(16.4, -12.35, 6.6, 3.6)     # the stairs from the third floor to the fourth
const LOBBY_4 := Rect2(10.0, -12.9, 6.4, 4.6)
const TURN_X := 6.3                              # the flights' far end: landings beyond it
const TURN_Z := Vector2(-10.5, -7.5)             # the well, between the first flight and the last
const MOSAIC := Vector2(12.85, -8.95)
const PLASTER := Color(0.88, 0.85, 0.78)
const PINK := Color(0.76, 0.66, 0.59)
const SKIRT := Color(0.62, 0.48, 0.34)
const OAK := Color(0.56, 0.34, 0.17)
const IRON := Color(0.05, 0.05, 0.055)
const STONE := Color(0.4, 0.39, 0.37)
const INK := Color(0.1, 0.1, 0.1)
const PALE := Color(0.8, 0.74, 0.62)
const YELLOW := Color(0.92, 0.85, 0.42)          # the upper floors
const PEACH := Color(0.92, 0.7, 0.47)
const LILAC := Color(0.72, 0.55, 0.52)
const ROOM := Color(0.86, 0.84, 0.77)


static func has(q: Vector2) -> bool:
	var far := _bend().affine_inverse() * Vector3(q.x, 0, q.y)
	return [HALL, BAY, AHEAD, LEFT, SHAFT].any(func (r: Rect2) -> bool: return r.has_point(q)) or Rect2(0, -FAR, LEFT.size.x, FAR).has_point(Vector2(far.x, far.z))


## The corridor ahead on floor `k`.
static func _ahead(k: int) -> Rect2:
	return Rect2(AHEAD.position, Vector2(SHORT - AHEAD.position.x, AHEAD.size.y)) if k == 0 else AHEAD


## The cupboards you can hide in: at their foot, facing out into the corridor.
static func cupboards() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k in FLOORS + 1:
		var f := BASE + STOREY * k
		for i in HIDE_BAYS:
			out.append(_bend() * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(LEFT.size.x, f, bay(i) - 2.0)))
		if k < FLOORS:
			for x in [21.95, 37.9]:
				if x < _ahead(k).end.x:
					out.append(Transform3D(south_wall(), Vector3(x, f, AHEAD.end.y)))
	return out


## Middle of the left corridor's bay `i`, in _bend's frame.
static func bay(i: int) -> float:
	return -2.9 - 4.0 * i


## Frame of the left corridor: x from its left wall, -z onwards, along the back wing.
static func _bend() -> Transform3D:
	var d := SchoolCourt.WING_END - SchoolCourt.BACK_B
	return Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3(LEFT.end.x, 0, LEFT.position.y)).translated_local(Vector3(-LEFT.size.x, 0, 0))


static func build(p: ArbesStreets.Paint, body: StaticBody3D, holder: Node3D, layers: int) -> void:
	var bend := _bend()
	var past := StaticBody3D.new()
	past.set_meta("material_id", "corridor")
	past.transform = bend
	holder.add_child(past)
	var q := ArbesStreets.Paint.new()
	for k in FLOORS:
		var f := BASE + STOREY * k
		_shell(p, body, k, f)
		_trim(p, body, k, f)
		_floor(p, k, f)
		if k < FLOORS - 1:
			_stairs(p, body, f)
		_furnish(p, body, k, f)
		_corridors(p, body, holder, layers, k, f)
		for l in [[Vector3(MOSAIC.x, f + 2.9, MOSAIC.y), 1.5, 8.5, Color(1.0, 0.86, 0.66), 0.02], [Vector3(6.0, f + 3.4, -9.0), 0.6, 6.5, Color(1.0, 0.9, 0.7), 0.05],
				[Vector3(23.0, f + 2.4, -6.6), 0.5, 8.0, Color(1.0, 0.92, 0.74), 0.2],
				] + ([[Vector3(38.5, f + 2.4, -6.6), 0.5, 8.0, Color(1.0, 0.92, 0.74), 0.3]] if k > 0 else []):
			_lamp(holder, l[0], l[1], l[2], l[3], l[4])
	var top := BASE + STOREY * (FLOORS - 1)
	_attic(p, body, top)
	for l in [Vector3(19.0, top + 6.3, -10.5), Vector3(13.5, top + STOREY + 2.3, -10.6)]:
		_lamp(holder, l, 0.6, 7.0, Color(1.0, 0.92, 0.74), 0.1)
	for k in FLOORS + 1:
		var f := BASE + STOREY * k
		_far(q, past, holder, layers, k, f)
		for z in [-6.0, -18.0, -31.0]:
			_lamp(holder, bend * Vector3(1.45, f + 2.3, z), 0.5, 8.0, Color(1.0, 0.92, 0.74), 0.25)
	p.st.append_from(q.st.commit(), 0, bend)


static func _lamp(holder: Node3D, at: Vector3, energy: float, reach: float, col: Color, blackout: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.set_script(preload("res://scripts/flicker_light.gd"))
	lamp.position = at
	lamp.set("base_energy", energy)
	lamp.omni_range = reach
	lamp.light_color = col
	lamp.set("blackout_chance", blackout)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 22.0
	lamp.distance_fade_length = 6.0
	holder.add_child(lamp)


# --- Shell ------------------------------------------------------------------------

static func _box(body: StaticBody3D, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	ArbesStreets._shape(body, Vector3(x1 - x0, y1 - y0, z1 - z0), Transform3D(Basis(), Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5))


static func _wall(p: ArbesStreets.Paint, body: StaticBody3D, col: Color, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, skirt := true, foot_col := SKIRT) -> void:
	_box(body, x0, x1, y0, y1, z0, z1)
	var foot := y0 + 0.35 if skirt else y0
	if skirt:
		p.rect(foot_col, x0, x1, y0, foot, z0, z1, true)
	p.rect(col, x0, x1, foot, y1, z0, z1, true)


## A corridor wall: brown tile at the foot, beige paint to the shoulder, white above.
static func _halved(p: ArbesStreets.Paint, body: StaticBody3D, x0: float, x1: float, z0: float, z1: float, f: float, top: float) -> void:
	_box(body, x0, x1, f, top, z0, z1)
	p.rect(Color(0.27, 0.15, 0.11), x0, x1, f, f + 0.12, z0, z1, true)
	p.rect(PEACH.darkened(0.12), x0, x1, f + 0.12, f + 1.4, z0, z1, true)
	p.rect(ROOM, x0, x1, f + 1.4, top, z0, z1, true)


## A moulded field with nicked corners: x across, z out of the wall.
static func _field(p: ArbesStreets.Paint, at: Transform3D, w: float, h: float, edge: Color, fill: Color, d := 0.03) -> void:
	var q := ArbesStreets.Paint.new()
	for g in [[0.0, edge, d], [0.09, fill, d + 0.008]]:
		var x: float = w * 0.5 - g[0]
		var y0: float = g[0]
		var y1: float = h - g[0]
		var n := 0.16
		q.poly(g[1], PackedVector2Array([Vector2(-x + n, y0), Vector2(x - n, y0), Vector2(x - n, y0 + n), Vector2(x, y0 + n), Vector2(x, y1 - n), Vector2(x - n, y1 - n), Vector2(x - n, y1),
			Vector2(-x + n, y1), Vector2(-x + n, y1 - n), Vector2(-x, y1 - n), Vector2(-x, y0 + n), Vector2(-x + n, y0 + n)]), 0.0, g[2])
	p.st.append_from(q.st.commit(), 0, at)


static func _shell(p: ArbesStreets.Paint, body: StaticBody3D, k: int, f: float) -> void:
	var t := f + STOREY
	var low := f + LOW
	var x0 := BAY.position.x
	var x1 := HALL.end.x
	var z0 := HALL.position.y
	var z1 := HALL.end.y
	var back := PLASTER if k == 0 else YELLOW
	var wall := PINK if k == 0 else YELLOW
	var skirt := SKIRT if k == 0 else LILAC
	var mid := HALL.position.x
	# The hall and the stairs behind its pillars are one room.
	_wall(p, body, back, x0 - 0.15, mid, z0 - 0.15, z0, f, t, k == 0)
	_wall(p, body, back, mid, LEFT.position.x, z0 - 0.15, z0, f, t, true, skirt)
	_wall(p, body, back, LEFT.end.x, x1 + 0.15, z0 - 0.15, z0, f, t, true, skirt)
	_wall(p, body, back, LEFT.position.x, LEFT.end.x, z0 - 0.15, z0, low, t, false)
	_wall(p, body, back, x0 - 0.15, x0, z0, z1, f, t, k == 0)
	_wall(p, body, wall, x0 - 0.15, mid, z1, z1 + 0.15, f, t, k == 0)
	if k == 0:      # open to the front door's steps
		var l := SchoolInside.LOBBY
		_wall(p, body, wall, mid, l.position.x, z1, z1 + 0.15, f, t)
		_wall(p, body, wall, l.end.x, x1 + 0.15, z1, z1 + 0.15, f, t)
		_wall(p, body, wall, l.position.x, l.end.x, z1, z1 + 0.15, low, t, false)
	else:
		_wall(p, body, wall, mid, x1 + 0.15, z1, z1 + 0.15, f, t, true, skirt)
	if k < FLOORS - 1:
		_wall(p, body, wall, x1, x1 + 0.15, z0, AHEAD.position.y, f, t, true, skirt)
	else:      # open to the stairs to the fourth floor
		_wall(p, body, wall, x1, x1 + 0.15, z0, SHAFT.position.y, f, t, true, skirt)
		_wall(p, body, wall, x1, x1 + 0.15, SHAFT.end.y, AHEAD.position.y, f, t, true, skirt)
		_wall(p, body, wall, x1, x1 + 0.15, SHAFT.position.y, SHAFT.end.y, low, t, false)
	_wall(p, body, wall, x1, x1 + 0.15, AHEAD.position.y, z1, low, t, false)
	_mouth(p, body, f, low)
	# The one ahead; downstairs the way to the back door branches off it.
	var ahead := _ahead(k)
	var gaps := [[x1 + 0.15, ahead.end.x]]
	if k == 0:
		gaps = [[x1 + 0.15, SchoolInside.CORRIDOR.position.x], [SchoolInside.CORRIDOR.end.x, ahead.end.x]]
	for run in gaps:
		_halved(p, body, run[0], run[1], AHEAD.position.y - 0.15, AHEAD.position.y, f, low)
	_halved(p, body, x1 + 0.15, ahead.end.x, z1, z1 + 0.15, f, low)
	_halved(p, body, ahead.end.x, ahead.end.x + 0.15, ahead.position.y - 0.15, z1 + 0.15, f, low)
	# Slabs and ceilings. The well stays open above the ground floor.
	for r: Rect2 in [HALL, ahead] + ([BAY] if k == 0 else []):
		_box(body, r.position.x, r.end.x, f - 0.3, f, r.position.y, r.end.y)
		if r == HALL:
			p.rect(PLASTER, r.position.x, r.end.x, f - 0.3, f - 0.01, r.position.y, r.end.y, true)
	for r: Rect2 in [ahead]:
		p.rect(PLASTER.darkened(0.08), r.position.x - 0.15, r.end.x + 0.15, low, low + 0.12, r.position.y - 0.15, r.end.y + 0.15, true)
	if k == FLOORS - 1:
		p.rect(PLASTER, x0 - 0.15, x1 + 0.15, t - 0.3, t - 0.1, z0 - 0.15, z1 + 0.15, true)
		p.rect(PLASTER, LEFT.position.x, LEFT.end.x, t - 0.3, t - 0.1, z0 - 0.15, z0, true)


static func _pillar(p: ArbesStreets.Paint, body: StaticBody3D, k: int, f: float, x: float, z: float, half: float) -> void:
	var white := ArbesStreets.WHITE
	var shaft := white if k == 0 else PEACH
	var flute := white.darkened(0.3) if k == 0 else white
	_box(body, x - 0.25, x + 0.25, f, f + 3.7, z - half, z + half)
	p.rect(SKIRT.lightened(0.25) if k == 0 else LILAC, x - 0.28, x + 0.28, f, f + 0.4, z - half - 0.03, z + half + 0.03, true)
	p.rect(shaft, x - 0.25, x + 0.25, f + 0.4, f + 3.7, z - half, z + half, true)
	for i in 4:      # flutes, on the hall's side and the stairs'
		var c: float = z + (i - 1.5) * half * 0.42
		p.rect(flute, x - 0.256, x + 0.256, f + 1.1, f + 2.55, c - half * 0.1, c + half * 0.1, true)
	for i in 4:      # and across
		var c := x + (i - 1.5) * 0.105
		p.rect(flute, c - 0.025, c + 0.025, f + 1.1, f + 2.55, z - half - 0.006, z + half + 0.006, true)
	for q in [[2.68, 0.06, 0.07], [2.78, 0.03, 0.5], [3.3, 0.09, 0.12], [3.42, 0.14, 0.28]]:      # capital
		p.rect(white, x - 0.25 - q[1], x + 0.25 + q[1], f + q[0], f + q[0] + q[2], z - half - q[1], z + half + q[1], true)
	for s in [-0.11, 0.11]:
		p.rect(white.darkened(0.25), x + 0.28, x + 0.31, f + 2.85, f + 3.2, z + s * half * 4.0 - 0.03, z + s * half * 4.0 + 0.03, true)


## Fluted pillars, the entablature over them and round the hall, a coffered ceiling.
static func _trim(p: ArbesStreets.Paint, body: StaticBody3D, k: int, f: float) -> void:
	var white := ArbesStreets.WHITE
	var shaft := white if k == 0 else PEACH
	var flute := white.darkened(0.3) if k == 0 else white
	var x := HALL.position.x
	var x1 := HALL.end.x
	var z0 := HALL.position.y
	var z1 := HALL.end.y
	for z in [z0 + 0.12, TURN_Z.x, TURN_Z.y, z1 - 0.12]:
		_pillar(p, body, k, f, x, z, 0.25 if z > z0 + 0.2 and z < z1 - 0.2 else 0.12)
	# At the turns of the stairs too, floor to floor, with pilasters on the wall behind.
	for z in [TURN_Z.x + 0.27, TURN_Z.y - 0.27]:
		_pillar(p, body, k, f, TURN_X + 0.27, z, 0.25)
		_box(body, TURN_X + 0.02, TURN_X + 0.52, f + 3.7, f + STOREY, z - 0.25, z + 0.25)
		p.rect(shaft, TURN_X + 0.02, TURN_X + 0.52, f + 3.7, f + STOREY, z - 0.25, z + 0.25, true)
	for z in [TURN_Z.x, TURN_Z.y]:
		var wx := BAY.position.x
		p.rect(shaft, wx, wx + 0.1, f, f + STOREY, z - 0.22, z + 0.22, true)
		for i in 3:
			p.rect(flute, wx, wx + 0.106, f + 1.9, f + 3.9, z - 0.15 + i * 0.12, z - 0.09 + i * 0.12, true)
	# Entablature: on the pillars, then round the walls.
	for q in [[3.65, 4.2, 0.22], [3.72, 3.78, 0.27], [4.02, 4.1, 0.3], [4.1, 4.2, 0.36]]:
		var d: float = q[2]
		p.rect(white, x - d, x + d, f + q[0], f + q[1], z0, z1, true)
		p.rect(white, x, x1, f + q[0], f + q[1], z0, z0 + d - 0.1, true)
		p.rect(white, x, x1, f + q[0], f + q[1], z1 - d + 0.1, z1, true)
		p.rect(white, x1 - d + 0.1, x1, f + q[0], f + q[1], z0, z1, true)
	for c in [11.5, 14.2]:
		p.rect(white, c - 0.16, c + 0.16, f + 3.98, f + 4.2, z0, z1, true)
		p.rect(white, c - 0.24, c + 0.24, f + 4.1, f + 4.2, z0, z1, true)
	for c in [-10.6, -7.3]:
		p.rect(white, x, x1, f + 3.98, f + 4.2, c - 0.16, c + 0.16, true)
		p.rect(white, x, x1, f + 4.1, f + 4.2, c - 0.24, c + 0.24, true)
	# Pilasters on the other walls.
	for q in [[x1 - 0.1, x1, -8.62, -8.22], [x1 - 0.1, x1, -12.88, -12.5], [12.72, 13.17, z0, z0 + 0.1], [13.0, 13.4, z1 - 0.1, z1]]:
		p.rect(shaft, q[0], q[1], f + 0.35, f + 3.66, q[2], q[3], true)
	# The chandelier.
	var brass := Color(0.55, 0.42, 0.2)
	var at := Vector3(MOSAIC.x, f + 3.25, MOSAIC.y)
	p.rect(brass, at.x - 0.02, at.x + 0.02, at.y, f + 4.2, at.z - 0.02, at.z + 0.02, true)
	if k > 0:      # upstairs a dark crown over one glass bowl
		var dark := Color(0.2, 0.13, 0.08)
		ArbesPark._turned(p, Color(1.0, 0.92, 0.74, 0.0), at - Vector3(0, 0.3, 0), [Vector2(0.0, 0.0), Vector2(0.16, 0.05), Vector2(0.25, 0.2), Vector2(0.0, 0.2)], 8)
		ArbesPark._turned(p, dark, at - Vector3(0, 0.1, 0), [Vector2(0.29, 0.0), Vector2(0.29, 0.1), Vector2(0.14, 0.28), Vector2(0.0, 0.3)], 8)
		for i in 6:
			var d := Vector2.from_angle(TAU * i / 6.0) * 0.36
			ArbesPark._turned(p, dark, at + Vector3(d.x, -0.12, d.y), [Vector2(0.03, 0.0), Vector2(0.055, 0.1), Vector2(0.05, 0.24), Vector2(0.0, 0.24)], 8)
			ArbesPark._turned(p, Color(1.0, 0.92, 0.74, 0.0), at + Vector3(d.x, 0.12, d.y), [Vector2(0.02, 0.0), Vector2(0.035, 0.05), Vector2(0.0, 0.1)], 6)
		return
	ArbesPark._turned(p, brass, at - Vector3(0, 0.1, 0), [Vector2(0.03, 0.0), Vector2(0.24, 0.12), Vector2(0.26, 0.2), Vector2(0.0, 0.24)], 8)
	for i in 5:
		var d := Vector2.from_angle(TAU * i / 5.0) * 0.5
		ArbesPark._block(p, at.y, Vector2(at.x, at.z) + d * 0.5, d.angle(), Vector3(0.5, 0.03, 0.03), brass, 0.02)
		ArbesPark._turned(p, Color(1.0, 0.9, 0.72, 0.0), at + Vector3(d.x, 0.04, d.y), [Vector2(0.04, 0.0), Vector2(0.13, 0.1), Vector2(0.12, 0.2), Vector2(0.0, 0.22)], 8)


# --- Floor ------------------------------------------------------------------------

static func _rect(p: ArbesStreets.Paint, col: Color, r: Rect2, y: float) -> void:
	ArbesPark._flat(p, col, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], y)


## Terrazzo with a brown border and a white mosaic line, the medallion in the middle.
static func _floor(p: ArbesStreets.Paint, k: int, f: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for r: Rect2 in [HALL] + ([BAY] if k == 0 else []):
		_rect(p, Color(0.27, 0.15, 0.11), r, f)
		_rect(p, PALE, r.grow(-0.32), f + 0.003)
		var inner := r.grow(-0.37)
		var nx := roundi(inner.size.x / 0.24)
		var nz := roundi(inner.size.y / 0.24)
		var cell := inner.size / Vector2(nx, nz)
		for i in nx:
			for j in nz:
				var g := rng.randf_range(0.42, 0.47)
				_rect(p, Color(g * 1.1, g * 0.94, g * 0.76), Rect2(inner.position + cell * Vector2(i, j), cell), f + 0.006)
	_mosaic(p, MOSAIC, f + 0.01)
	_diamonds(p, _ahead(k), f)
	_diamonds(p, LEFT, f)


## Yellow and brown tiles laid on their corners, a brown border.
static func _diamonds(p: ArbesStreets.Paint, r: Rect2, f: float) -> void:
	_rect(p, Color(0.3, 0.17, 0.12), r, f)
	var inner := r.grow(-0.3)
	var nx := roundi(inner.size.x / 0.62)
	var nz := roundi(inner.size.y / 0.62)
	var half := inner.size / Vector2(nx, nz) * 0.5
	var edge := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	for i in nx + 1:
		for j in nz + 1:
			var c := inner.position + half * 2.0 * Vector2(i, j)
			var tile := PackedVector2Array([c - Vector2(half.x, 0), c - Vector2(0, half.y), c + Vector2(half.x, 0), c + Vector2(0, half.y)])
			for part in Geometry2D.intersect_polygons(tile, edge):
				ArbesPark._flat(p, Color(0.78, 0.53, 0.2).darkened(0.08 * ((i * 3 + j) % 3)), Array(part), f + 0.004)


## Part of a flat ring, angles in turns.
static func _ring(p: ArbesStreets.Paint, col: Color, at: Vector2, r0: float, r1: float, a0: float, a1: float, y: float) -> void:
	var n := maxi(1, ceili((a1 - a0) * 40.0))
	for i in n:
		var u := Vector2.from_angle(TAU * lerpf(a0, a1, float(i) / n))
		var v := Vector2.from_angle(TAU * lerpf(a0, a1, float(i + 1) / n))
		ArbesPark._flat(p, col, [at + u * r0, at + u * r1, at + v * r1, at + v * r0], y)


## A pointed leaf from `at` along `angle`.
static func _leaf(p: ArbesStreets.Paint, col: Color, at: Vector2, angle: float, long: float, wide: float, y: float) -> void:
	var d := Vector2.from_angle(angle)
	var s := d.orthogonal() * wide * 0.5
	ArbesPark._flat(p, col, [at, at + d * long * 0.55 + s, at + d * long, at + d * long * 0.55 - s], y)


## Twelve points with a clover on each, a Greek key, a wreath, four palmettes.
static func _mosaic(p: ArbesStreets.Paint, at: Vector2, y: float) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		for pass_ in [[INK, 0.035, 0.0], [PALE, 0.0, 0.003]]:
			var g: float = pass_[1]
			var c := func (r: float, half: float) -> Vector2: return at + Vector2.from_angle(a) * r + Vector2.from_angle(a).orthogonal() * half
			ArbesPark._flat(p, pass_[0], [c.call(1.1, -0.27 - g), c.call(1.1, 0.27 + g), c.call(1.24, 0.1 + g), c.call(1.24, -0.1 - g)], y + pass_[2])
			ArbesPark._flat(p, pass_[0], [c.call(1.24, -0.1 - g), c.call(1.24, 0.1 + g), c.call(1.5, 0.015 + g), c.call(1.5, -0.015 - g)], y + pass_[2])
			for s in [-1.25, 0.0, 1.25]:
				_leaf(p, pass_[0], c.call(1.46 - g, 0.0), a + s, 0.17 + g * 2.0, 0.09 + g * 2.0, y + 0.001 + pass_[2])
	_ring(p, INK, at, 0.0, 1.17, 0.0, 1.0, y + 0.006)
	_ring(p, PALE, at, 0.0, 1.14, 0.0, 1.0, y + 0.009)
	for i in 20:      # the key: a base line, a post, a hook turning back
		for q in [[0.0, 1.0, 0.0, 0.16], [0.0, 0.2, 0.0, 1.0], [0.0, 0.75, 0.82, 1.0], [0.57, 0.75, 0.38, 1.0], [0.38, 0.75, 0.38, 0.55]]:
			_ring(p, INK, at, lerpf(0.88, 1.1, q[2]), lerpf(0.88, 1.1, q[3]), (i + q[0]) / 20.0, (i + q[1]) / 20.0, y + 0.012)
	_ring(p, INK, at, 0.83, 0.85, 0.0, 1.0, y + 0.012)
	for i in 18:
		var a := TAU * i / 18.0
		_leaf(p, Color(0.16, 0.2, 0.14), at + Vector2.from_angle(a) * (0.7 if i % 2 else 0.77), a + (0.9 if i % 2 else 2.3), 0.13, 0.09, y + 0.012)
		_ring(p, INK, at, 0.73, 0.745, i / 18.0, (i + 0.7) / 18.0, y + 0.012)
	_ring(p, INK, at, 0.0, 0.63, 0.0, 1.0, y + 0.012)
	_ring(p, Color(0.66, 0.54, 0.4), at, 0.0, 0.605, 0.0, 1.0, y + 0.015)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var d := Vector2.from_angle(a)
		_leaf(p, INK, at + d * 0.1, a, 0.44, 0.13, y + 0.018)
		for s in [-1.0, 1.0]:
			_leaf(p, INK, at + d * 0.16, a + s * 0.55, 0.3, 0.1, y + 0.018)
			_leaf(p, INK, at + d * 0.12, a + s * 1.1, 0.17, 0.08, y + 0.018)
		ArbesPark._flat(p, INK, ArbesPark._circle(at + d.rotated(PI * 0.25) * 0.06, 0.05, 8), y + 0.021)
	ArbesPark._flat(p, PALE, ArbesPark._circle(at, 0.035, 8), y + 0.024)


# --- Stairs -----------------------------------------------------------------------

## Ten steps up from `a`, `w` wide, with a smooth plastered underside.
static func _flight(p: ArbesStreets.Paint, body: StaticBody3D, a: Vector3, b: Vector3, w: float) -> void:
	var q := ArbesStreets.Paint.new()
	var n := roundi((b.y - a.y) / 0.15)
	q.poly(PLASTER, PackedVector2Array([Vector2(0, -0.32), Vector2(0.3, 0.15) * n - Vector2(0, 0.32), Vector2(0.3, 0.15) * n - Vector2(0, 0.17), Vector2(0, -0.17)]), -w * 0.5, w * 0.5, true)
	for i in n:
		q.rect(STONE.darkened(0.12 * (i % 2)), 0.3 * i, 0.3 * (i + 1), 0.15 * i - 0.17, 0.15 * (i + 1), -w * 0.5, w * 0.5, true)
	var flat := Vector2(b.x - a.x, b.z - a.z)
	p.st.append_from(q.st.commit(), 0, Transform3D(Basis(Vector3.UP, -flat.angle()), a))
	SchoolInside.ramp(body, a, b, w)


## Wrought iron under an oak rail, from a to b (points on the treads).
static func _rail(p: ArbesStreets.Paint, body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var long := flat.length()
	var rise := (b.y - a.y) / long
	var q := ArbesStreets.Paint.new()
	var bar := func (col: Color, x0: float, x1: float, y0: float, y1: float, half: float) -> void:
		q.poly(col, PackedVector2Array([Vector2(x0, y0 + rise * x0), Vector2(x1, y0 + rise * x1), Vector2(x1, y1 + rise * x1), Vector2(x0, y1 + rise * x0)]), -half, half, true)
	bar.call(OAK.lightened(0.15), 0.0, long, 0.93, 1.0, 0.035)
	for y in [0.12, 0.8]:
		bar.call(IRON, 0.0, long, y, y + 0.025, 0.012)
	var n := roundi(long / 0.25)
	for i in n:
		var x := long * (i + 0.5) / n
		var half := long / n * 0.5
		bar.call(IRON, x - half - 0.01, x - half + 0.01, 0.0, 0.93, 0.01)
		for y in [0.3, 0.6]:      # scrolls, as rings
			for s in 8:
				var u := Vector2.from_angle(TAU * s / 8.0)
				var v := Vector2.from_angle(TAU * (s + 1) / 8.0)
				var c := Vector2(x, y + rise * x)
				q.poly(IRON, PackedVector2Array([c + u * 0.085, c + u * 0.108, c + v * 0.108, c + v * 0.085]), -0.008, 0.008, true)
	var yaw := Basis(Vector3.UP, -flat.angle())
	p.st.append_from(q.st.commit(), 0, Transform3D(yaw, a))
	ArbesStreets._shape(body, Vector3(a.distance_to(b), 1.0, 0.08), Transform3D(yaw * Basis(Vector3.BACK, atan(rise)), (a + b) * 0.5 + Vector3(0, 0.55, 0)))


## Away from the hall, along the far wall, and back to the hall a floor up.
static func _stairs(p: ArbesStreets.Paint, body: StaticBody3D, f: float) -> void:
	var x0 := BAY.position.x
	var x1 := BAY.end.x
	var z0 := BAY.position.y
	var z1 := BAY.end.y
	var w := TURN_Z.x - z0
	_flight(p, body, Vector3(x1, f, z0 + w * 0.5), Vector3(TURN_X, f + 1.5, z0 + w * 0.5), w)
	_flight(p, body, Vector3((x0 + TURN_X) * 0.5, f + 1.5, TURN_Z.x), Vector3((x0 + TURN_X) * 0.5, f + 3.0, TURN_Z.y), TURN_X - x0)
	_flight(p, body, Vector3(TURN_X, f + 3.0, (TURN_Z.y + z1) * 0.5), Vector3(x1, f + 4.5, (TURN_Z.y + z1) * 0.5), z1 - TURN_Z.y)
	for l in [[f + 1.5, z0, TURN_Z.x], [f + 3.0, TURN_Z.y, z1]]:
		SchoolInside._solid(p, body, PLASTER, x0, TURN_X, l[0] - 0.3, l[0] - 0.02, l[1], l[2])
		_box(body, x0, TURN_X, l[0] - 0.1, l[0], l[1], l[2])
		p.rect(STONE, x0, TURN_X, l[0] - 0.02, l[0], l[1], l[2], true)
		for i in 16:      # hazard tape at both ends of the edge
			var z: float = l[1] + 0.06 + 0.07 * i if i < 8 else l[2] - 0.13 - 0.07 * (i - 8)
			p.rect(Color(0.85, 0.7, 0.05) if i % 2 else INK, TURN_X - 0.08, TURN_X + 0.006, l[0] - 0.05, l[0] + 0.004, z, z + 0.07, true)
	_rail(p, body, Vector3(x1 - 0.25, f + 0.125, TURN_Z.x), Vector3(TURN_X, f + 1.5, TURN_Z.x))
	_rail(p, body, Vector3(TURN_X, f + 1.5, TURN_Z.x), Vector3(TURN_X, f + 3.0, TURN_Z.y))
	_rail(p, body, Vector3(TURN_X, f + 3.0, TURN_Z.y), Vector3(x1 - 0.25, f + 4.375, TURN_Z.y))


# --- What stands about --------------------------------------------------------------

## One glazed leaf from x0 to x1: a panel at the foot, leaded glass with an amber border.
static func glazed(x0: float, x1: float, col: Color, pane: Color) -> ArbesStreets.Paint:
	var r := ArbesStreets.Paint.new()
	var m := (x0 + x1) * 0.5
	var h := (x1 - x0) * 0.5
	r.rect(col, x0, x1, 0.0, 2.3, -0.035, 0.035, true)
	r.rect(col.darkened(0.3), m - h * 0.7, m + h * 0.7, 0.12, 0.72, -0.045, 0.045, true)
	r.rect(col.lightened(0.08), m - h * 0.5, m + h * 0.5, 0.2, 0.64, -0.055, 0.055, true)
	r.rect(Color(0.62, 0.38, 0.1), m - h * 0.72, m + h * 0.72, 0.85, 2.16, -0.042, 0.042, true)      # amber border
	r.rect(pane, m - h * 0.42, m + h * 0.42, 0.98, 1.86, -0.048, 0.048, true)
	for y in [0.96, 1.4, 1.86]:
		r.rect(col, x0, x1, y, y + 0.035, -0.052, 0.052, true)
	for c in [-0.42, 0.42]:
		r.rect(col, m + h * c - 0.014, m + h * c + 0.014, 0.85, 2.16, -0.05, 0.05, true)
	return r


## The brown glazed doors, `w` wide, one pair of leaves folded open: x across, z through.
static func _screen(p: ArbesStreets.Paint, body: StaticBody3D, at: Transform3D, w: float, col: Color, pane: Color, leaves := true) -> void:
	var q := ArbesStreets.Paint.new()
	var half := w * 0.5
	var gap := 0.82
	q.rect(col, -half, half, 2.3, 2.5, -0.09, 0.09, true)
	q.rect(col.lightened(0.1), -half, half, 2.46, 2.52, -0.13, 0.13, true)
	q.rect(col, -half, half, LOW - 0.1, LOW, -0.07, 0.07, true)
	for i in 5:
		var x := lerpf(-half + 0.05, half - 0.05, i / 4.0)
		q.rect(col, x - 0.05, x + 0.05, 2.5, LOW, -0.07, 0.07, true)
	q.rect(pane, -half, half, 2.5, LOW - 0.1, -0.02, 0.02, true)
	for s in [-1.0, 1.0]:
		var leaf := func (x0: float, x1: float, turn: Transform3D) -> void:
			q.st.append_from(glazed(x0, x1, col, pane).st.commit(), 0, turn)
		leaf.call(minf(s * gap, s * half), maxf(s * gap, s * half), Transform3D.IDENTITY)
		if leaves:
			leaf.call(0.0, gap, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(s * gap, 0, 0)))
		var mid: float = s * (gap + half) * 0.5
		ArbesStreets._shape(body, Vector3(half - gap, LOW, 0.12), at * Transform3D(Basis(), Vector3(mid, LOW * 0.5, 0)))
		if leaves:
			ArbesStreets._shape(body, Vector3(0.08, 2.3, gap), at * Transform3D(Basis(), Vector3(s * gap, 1.15, gap * 0.5)))
	p.st.append_from(q.st.commit(), 0, at)


## A shut door against a wall: x across, z out of the wall.
static func _door(p: ArbesStreets.Paint, at: Transform3D, w: float, col: Color, leaves: int) -> void:
	var q := ArbesStreets.Paint.new()
	q.rect(col.darkened(0.25), -w * 0.5 - 0.1, w * 0.5 + 0.1, 0.0, 2.32, 0.0, 0.07)
	for i in leaves:
		var x0 := -w * 0.5 + w / leaves * i
		var x1 := x0 + w / leaves
		q.rect(col, x0 + 0.01, x1 - 0.01, 0.0, 2.2, 0.0, 0.09)
		for y in [[0.15, 0.85], [1.05, 2.05]]:
			q.rect(col.darkened(0.2), x0 + 0.12, x1 - 0.12, y[0], y[1], 0.0, 0.096)
	q.rect(Color(0.7, 0.68, 0.6), w * 0.5 - 0.14, w * 0.5 - 0.04, 1.0, 1.04, 0.0, 0.15)
	q.rect(ArbesStreets.WHITE, -0.12, 0.12, 2.38, 2.5, 0.0, 0.02)      # its number
	p.st.append_from(q.st.commit(), 0, at)


## A tall window onto the night, with a sill.
static func _window(p: ArbesStreets.Paint, at: Transform3D, w: float, h: float) -> void:
	var q := ArbesStreets.Paint.new()
	q.rect(ArbesStreets.WHITE, -w * 0.5 - 0.1, w * 0.5 + 0.1, -0.1, h + 0.1, 0.0, 0.05)
	q.rect(Color(0.04, 0.06, 0.1, 0.0), -w * 0.5, w * 0.5, 0.0, h, 0.0, 0.055)
	q.rect(ArbesStreets.WHITE, -0.04, 0.04, 0.0, h, 0.0, 0.08)
	q.rect(ArbesStreets.WHITE, -w * 0.5, w * 0.5, h * 0.62, h * 0.62 + 0.07, 0.0, 0.08)
	q.rect(ArbesStreets.WHITE, -w * 0.5 - 0.15, w * 0.5 + 0.15, -0.14, -0.08, 0.0, 0.24)
	p.st.append_from(q.st.commit(), 0, at)


static func _plant(p: ArbesStreets.Paint, at: Vector3, size: float) -> void:
	ArbesPark._turned(p, Color(0.5, 0.25, 0.14), at, [Vector2(0.16, 0.0) * size, Vector2(0.22, 0.34) * size, Vector2(0.0, 0.32) * size], 8)
	for i in 9:
		var d := Vector2.from_angle(TAU * i * 0.382)
		var out := Vector3(d.x, 0, d.y) * (0.22 + 0.05 * (i % 3)) * size
		var side := Vector3(-d.y, 0, d.x) * 0.06 * size
		var root := at + Vector3(0, 0.3 * size, 0)
		var up := Vector3(0, (0.5 + 0.13 * (i % 4)) * size, 0)
		for n in [Vector3.UP, Vector3.DOWN]:
			p.face(Color(0.1, 0.24, 0.1).lightened(0.05 * (i % 3)), [root, root + out * 0.6 + up * 0.7 + side, root + out * 1.5 + up, root + out * 0.6 + up * 0.7 - side], n)


static func _furnish(p: ArbesStreets.Paint, body: StaticBody3D, k: int, f: float) -> void:
	var z0 := HALL.position.y
	var z1 := HALL.end.y
	var x0 := BAY.position.x
	var x1 := HALL.end.x
	var white := ArbesStreets.WHITE
	var south := Basis(Vector3.UP, PI)            # faces that look away from the street
	var west := Basis(Vector3.UP, -PI * 0.5)
	# Downstairs the corridor ahead begins behind brown doors.
	if k == 0:
		_screen(p, body, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x1 + 0.08, f, AHEAD.get_center().y)), AHEAD.size.y, OAK, Color(0.45, 0.4, 0.28))
	# The windows up the stairs, plants on the sill.
	_window(p, Transform3D(Basis(), Vector3(7.7, f + 2.1, z0)), 1.3, 1.95)
	for x in [7.4, 8.0]:
		_plant(p, Vector3(x, f + 2.02, z0 + 0.13), 0.42)
	# White doors to the yard side, the mosaic in front of them.
	_window(p, Transform3D(Basis(), Vector3(10.75, f + 0.95, z0)), 1.25, 2.3)
	p.rect(white, 10.05, 11.45, f, f + 0.9, z0, z0 + 0.06)
	for x in [10.2, 10.85]:
		p.rect(white.darkened(0.15), x, float(x) + 0.5, f + 0.15, f + 0.75, z0, z0 + 0.07)
	# On the first landing a board, a floor up the school's television.
	if k == 1:
		_field(p, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, f + 1.95, -11.7)), 1.9, 2.1, PEACH, ROOM)
		p.rect(INK, x0, x0 + 0.08, f + 2.55, f + 3.4, -12.45, -10.95, true)
		p.rect(Color(0.06, 0.06, 0.2, 0.0), x0, x0 + 0.085, f + 2.59, f + 3.36, -12.41, -10.99, true)
		p.rect(white, x0, x0 + 0.09, f + 2.91, f + 3.04, -11.75, -11.65, true)
	elif k < FLOORS - 1:
		_field(p, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, f + 1.95, -11.7)), 1.6, 2.1, PEACH, ROOM)
		p.rect(Color(0.12, 0.32, 0.24), x0, x0 + 0.05, f + 2.5, f + 3.4, -12.15, -11.25, true)
		for i in 9:
			var z := -12.1 + 0.28 * (i % 3) + 0.04 * (i % 2)
			var y := f + 2.45 + 0.29 * (i / 3)
			p.rect([white, white, Color(0.3, 0.5, 0.7), Color(0.75, 0.4, 0.3)][(i * 3 + k) % 4], x0, x0 + 0.056, y, y + 0.24, z, z + 0.2, true)
	# Tube lamp on the stairs.
	p.rect(Color(1.0, 0.95, 0.8, 0.0), x0, x0 + 0.07, f + 3.55, f + 3.63, -9.6, -8.4, true)
	if k > 0:
		# The trophy cabinet, "the life of our school", a red-framed panel over the stairs.
		var wall := Transform3D(south, Vector3(0, f, z1))
		_field(p, wall.translated_local(Vector3(-14.95, 0.4, 0)), 2.5, 3.1, PEACH, ROOM)
		_trophies(p, wall.translated_local(Vector3(-14.95, 0, 0.03)), k)
		_box(body, 14.15, 15.75, f, f + 2.5, z1 - 0.2, z1)
		p.rect(ROOM, 14.8, 15.1, f + 2.85, f + 3.12, z1 - 0.14, z1, true)      # loudspeaker
		p.poly(INK, StreetFacade._disc(14.95, f + 2.985, 0.1), z1 - 0.15, z1, true)
		_field(p, wall.translated_local(Vector3(-11.3, 0.5, 0)), 2.5, 3.0, PEACH, ROOM)
		_field(p, wall.translated_local(Vector3(-11.3, 1.25, 0.03)), 1.15, 1.65, Color(0.06, 0.1, 0.32), Color(0.1, 0.17, 0.42))
		for i in 24:
			var x := 10.88 + 0.145 * (i % 6)
			var y := f + 1.5 + 0.3 * (i / 6)
			p.rect([Color(0.7, 0.72, 0.6), Color(0.35, 0.55, 0.7), Color(0.75, 0.45, 0.3), Color(0.4, 0.6, 0.35)][(i * 5 + k) % 4], x, x + 0.11, y, y + 0.2, z1 - 0.08, z1, true)
		_field(p, wall.translated_local(Vector3(-7.9, 0.35, 0)), 1.25, 1.9, Color(0.32, 0.07, 0.06), ROOM)
		for i in 4:
			p.rect([ArbesStreets.WHITE, ArbesStreets.WHITE, Color(0.3, 0.6, 0.75), Color(0.8, 0.5, 0.2)][i], 7.68, 8.12, f + 1.72 - i * 0.32, f + 1.94 - i * 0.32, z1 - 0.05, z1, true)
		# A framed notice at the corridor's mouth, Erasmus posters and extinguishers.
		p.rect(OAK, x1 - 0.03, x1, f + 1.25, f + 2.0, -8.72, -8.28 + 0.02, true)
		p.rect(white, x1 - 0.036, x1, f + 1.3, f + 1.95, -8.68, -8.31, true)
		if k < FLOORS - 1:
			p.rect(ArbesStreets.WHITE, x1 - 0.04, x1, f + 1.45, f + 3.15, -11.6, -10.1, true)
			for i in 4:
				var z := -11.5 + 0.7 * (i % 2)
				var y := f + 1.75 + 0.68 * (i / 2)
				p.rect([Color(0.15, 0.25, 0.5), Color(0.6, 0.12, 0.12), Color(0.3, 0.5, 0.65), Color(0.7, 0.55, 0.15)][(i + k) % 4], x1 - 0.05, x1, y + 0.25, y + 0.58, z, z + 0.6, true)
				p.rect(Color(0.35, 0.42, 0.45), x1 - 0.05, x1, y, y + 0.25, z, z + 0.6, true)
			for z in [-11.2, -10.6]:
				p.rect(Color(0.6, 0.05, 0.04), x1 - 0.16, x1 - 0.02, f + 0.55, f + 1.05, z, float(z) + 0.15, true)
				p.rect(INK, x1 - 0.13, x1 - 0.05, f + 1.05, f + 1.15, z + 0.04, float(z) + 0.11, true)
		# Plants under the window: the tall one, and the small fry round it.
		for q in [[11.9, 0.5, 1.9], [11.35, 0.35, 0.9], [10.4, 0.3, 0.6], [12.4, 0.35, 0.7]]:
			_plant(p, Vector3(q[0], f, z0 + q[1]), q[2])
		_box(body, 11.1, 12.4, f, f + 1.2, z0, z0 + 0.8)
		# Rails along the open well; upstairs there is nowhere further up.
		_rail(p, body, Vector3(9.3, f, TURN_Z.x + 0.2), Vector3(9.3, f, TURN_Z.y - 0.2))
		if k == FLOORS - 1:
			_rail(p, body, Vector3(9.3, f, z0 + 0.2), Vector3(9.3, f, TURN_Z.x - 0.2))
		return
	_screen(p, body, Transform3D(Basis(), Vector3(11.425, f, z1 + 0.08)), SchoolInside.LOBBY.size.x, OAK, Color(0.45, 0.36, 0.3), false)      # its leaves are SchoolInside's
	# Under the stairs: plastered off, door 1 at the end, a bench below the flag.
	p.poly(PLASTER, PackedVector2Array([Vector2(TURN_X, f), Vector2(9.05, f), Vector2(9.05, f + 0.05), Vector2(TURN_X, f + 1.25)]), TURN_Z.x - 0.04, TURN_Z.x + 0.04, true)
	_box(body, TURN_X, 9.05, f, f + 0.9, TURN_Z.x - 0.04, TURN_Z.x + 0.04)
	var under := ArbesStreets.Paint.new()
	under.poly(PLASTER, PackedVector2Array([Vector2(0, 0), Vector2(3.0, 0), Vector2(3.0, 2.75), Vector2(0, 1.25)]), -0.04, 0.04, true)
	p.st.append_from(under.st.commit(), 0, Transform3D(west, Vector3(TURN_X, f, TURN_Z.x)))
	_box(body, TURN_X - 0.04, TURN_X + 0.04, f, f + 1.3, TURN_Z.x, TURN_Z.y)
	_box(body, TURN_X - 0.04, TURN_X + 0.04, f + 1.3, f + 2.2, TURN_Z.x + 1.6, TURN_Z.y)
	_wall(p, body, PLASTER, x0, TURN_X + 0.04, TURN_Z.y - 0.08, TURN_Z.y, f, f + 2.72)
	_door(p, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, f, -6.25)), 1.5, OAK, 2)
	_door(p, Transform3D(south, Vector3(5.4, f, z1)), 0.95, OAK, 1)
	SchoolInside._solid(p, body, OAK.lightened(0.2), 6.36, 6.8, f + 0.42, f + 0.48, -9.9, -7.9)
	p.rect(OAK, 6.34, 6.4, f, f + 1.2, -9.9, -7.9, true)
	for i in 12:
		p.rect(OAK.darkened(0.35), 6.4, 6.41, f + 0.55, f + 1.1, -9.84 + i * 0.165, -9.77 + i * 0.165, true)
	p.rect(Color(0.05, 0.07, 0.17), 6.36, 6.375, f + 2.3, f + 3.75, -8.55, -7.75, true)            # the flag
	var shield := ArbesStreets.Paint.new()
	shield.poly(white, PackedVector2Array([Vector2(-0.18, 0.1), Vector2(0, -0.25), Vector2(0.18, 0.1), Vector2(0.18, 0.28), Vector2(-0.18, 0.28)]), 0.0, 0.01)
	shield.poly(Color(0.05, 0.07, 0.17), PackedVector2Array([Vector2(-0.12, 0.08), Vector2(0, -0.17), Vector2(0.12, 0.08), Vector2(0.12, 0.22), Vector2(-0.12, 0.22)]), 0.0, 0.014)
	p.st.append_from(shield.st.commit(), 0, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(6.376, f + 3.1, -8.15)))
	# The motorbike in its glass case.
	var oak := OAK.lightened(0.12)
	SchoolInside._solid(p, body, oak, 7.0, 9.0, f, f + 0.45, -6.0, -5.2)
	_box(body, 7.0, 9.0, f + 0.45, f + 1.75, -6.0, -5.2)
	for x in [7.0, 8.96]:
		for z in [-6.0, -5.24]:
			p.rect(oak, x, float(x) + 0.04, f + 0.45, f + 1.75, z, float(z) + 0.04, true)
		p.rect(oak, x, float(x) + 0.04, f + 1.71, f + 1.75, -6.0, -5.2, true)
	for z in [-6.0, -5.24]:
		p.rect(oak, 7.0, 9.0, f + 1.71, f + 1.75, z, float(z) + 0.04, true)
	var red := Color(0.36, 0.09, 0.07)
	for x in [7.45, 8.55]:
		p.poly(IRON, StreetFacade._disc(x, f + 0.8, 0.33), -5.65, -5.56, true)
		p.poly(Color(0.55, 0.55, 0.56), StreetFacade._disc(x, f + 0.8, 0.24), -5.66, -5.55, true)
		p.poly(IRON, StreetFacade._disc(x, f + 0.8, 0.2), -5.665, -5.545, true)
	p.poly(red, PackedVector2Array([Vector2(7.7, f + 1.12), Vector2(8.3, f + 1.12), Vector2(8.38, f + 1.32), Vector2(7.85, f + 1.36)]), -5.72, -5.49, true)
	p.rect(IRON, 7.35, 7.85, f + 1.17, f + 1.26, -5.7, -5.51, true)
	p.rect(Color(0.4, 0.4, 0.41), 7.8, 8.2, f + 0.68, f + 1.1, -5.7, -5.52, true)
	p.poly(red, PackedVector2Array([Vector2(8.33, f + 1.36), Vector2(8.41, f + 1.36), Vector2(8.6, f + 0.8), Vector2(8.52, f + 0.8)]), -5.68, -5.53, true)
	p.rect(IRON, 8.3, 8.36, f + 1.38, f + 1.42, -5.94, -5.28, true)
	# The porter: door 5 under the clock, a desk with the attendance book.
	_field(p, Transform3D(south, Vector3(14.7, f + 0.02, z1)), 2.45, 3.6, white, PINK.lightened(0.12))
	p.rect(white, 13.6, 15.8, f + 2.3, f + 2.38, z1 - 0.045, z1, true)
	_door(p, Transform3D(south, Vector3(15.1, f, z1 - 0.03)), 0.85, white.darkened(0.06), 1)
	for x in [14.62, 15.52]:      # its black frame
		p.rect(IRON, x, float(x) + 0.06, f, f + 2.26, z1 - 0.14, z1, true)
	p.rect(IRON, 14.62, 15.58, f + 2.2, f + 2.26, z1 - 0.14, z1, true)
	p.rect(Color(0.65, 0.08, 0.06), 15.24, 15.42, f + 1.8, f + 2.05, z1 - 0.135, z1, true)
	_plant(p, Vector3(14.12, f + 1.45, z1 - 0.22), 0.7)
	p.poly(IRON, StreetFacade._disc(15.0, f + 3.1, 0.3), z1 - 0.08, z1, true)
	p.poly(white, StreetFacade._disc(15.0, f + 3.1, 0.275), z1 - 0.09, z1, true)
	for hand in [[2.2, 0.15], [0.9, 0.23]]:
		var d := Vector2.from_angle(hand[0])
		var s := d.orthogonal() * 0.012
		var c := Vector2(15.0, f + 3.1)
		p.poly(INK, PackedVector2Array([c - s, c + d * hand[1] - s, c + d * hand[1] + s, c + s]), z1 - 0.1, z1 - 0.09, true)
	for x in [15.98, 16.2]:      # extinguishers
		p.rect(Color(0.6, 0.05, 0.04), x, float(x) + 0.13, f + 0.75, f + 1.2, z1 - 0.15, z1 - 0.02, true)
		p.rect(INK, float(x) + 0.03, float(x) + 0.1, f + 1.2, f + 1.29, z1 - 0.12, z1 - 0.05, true)
	var beech := Color(0.55, 0.45, 0.34)
	# An L: one arm out from the pilaster, the other across, a chair behind.
	beech = Color(0.52, 0.31, 0.18)
	for d in [[13.45, 14.05, -6.75, z1 - 0.1], [14.05, 15.05, -6.75, -6.15]]:
		SchoolInside._solid(p, body, beech.lightened(0.08), d[0], d[1], f + 0.74, f + 0.78, d[2], d[3])
	SchoolInside._solid(p, body, beech, 13.47, 13.5, f + 0.05, f + 0.74, -6.73, z1 - 0.12)
	SchoolInside._solid(p, body, beech, 13.5, 15.03, f + 0.2, f + 0.74, -6.73, -6.7)
	p.rect(beech, 15.0, 15.03, f, f + 0.74, -6.73, -6.17, true)
	p.rect(white, 13.6, 13.95, f + 0.78, f + 0.8, -5.9, -5.45, true)
	p.rect(Color(0.75, 0.5, 0.25), 14.2, 14.45, f + 0.78, f + 0.79, -6.6, -6.28, true)
	p.rect(Color(0.25, 0.65, 0.5), 14.6, 14.84, f + 0.78, f + 0.79, -6.6, -6.28, true)
	_plant(p, Vector3(13.72, f + 0.78, -6.5), 0.45)
	p.rect(INK, 14.25, 14.7, f + 0.42, f + 0.5, -5.95, -5.55, true)
	p.rect(INK, 14.27, 14.68, f + 0.55, f + 1.15, -5.55, -5.49, true)
	p.rect(INK, 14.45, 14.5, f, f + 0.42, -5.78, -5.73, true)
	# The memorial over the piano.
	var bronze := Color(0.5, 0.33, 0.15)
	p.rect(bronze.darkened(0.3), x1 - 0.06, x1, f + 1.75, f + 3.15, -11.5, -9.7, true)
	p.rect(bronze, x1 - 0.08, x1, f + 1.8, f + 3.1, -11.45, -9.75, true)
	p.rect(bronze.lightened(0.15), x1 - 0.1, x1, f + 1.95, f + 2.85, -10.95, -10.25, true)
	for i in 5:
		p.rect(bronze.darkened(0.25), x1 - 0.12, x1, f + 2.0 + 0.1 * (i % 3), f + 2.35 + 0.1 * (i % 3), -10.9 + i * 0.13, -10.82 + i * 0.13, true)
	for i in 9:
		for z in [-11.38, -10.18]:
			p.rect(bronze.darkened(0.35), x1 - 0.084, x1, f + 1.9 + i * 0.12, f + 1.93 + i * 0.12, z, float(z) + 0.36, true)
	var black := Color(0.035, 0.03, 0.03)
	SchoolInside._solid(p, body, black, x1 - 0.42, x1 - 0.02, f, f + 1.25, -11.4, -9.9)
	p.rect(black.lightened(0.05), x1 - 0.46, x1 - 0.02, f + 1.25, f + 1.29, -11.44, -9.86, true)
	SchoolInside._solid(p, body, black.lightened(0.03), x1 - 0.72, x1 - 0.42, f + 0.62, f + 0.74, -11.4, -9.9)
	p.rect(white, x1 - 0.7, x1 - 0.5, f + 0.74, f + 0.755, -11.3, -10.0, true)
	for i in 18:
		if i % 7 != 2 and i % 7 != 6:
			p.rect(black, x1 - 0.6, x1 - 0.48, f + 0.755, f + 0.77, -11.26 + i * 0.07, -11.22 + i * 0.07, true)
	for z in [-11.38, -9.98]:
		p.rect(black, x1 - 0.7, x1 - 0.62, f, f + 0.62, z, float(z) + 0.07, true)
	ArbesPark._turned(p, black, Vector3(x1 - 1.15, f, -10.65), [Vector2(0.16, 0.0), Vector2(0.03, 0.1), Vector2(0.03, 0.46), Vector2(0.18, 0.48), Vector2(0.18, 0.54), Vector2(0.0, 0.54)], 8)
	ArbesStreets._shape(body, Vector3(0.34, 0.54, 0.34), Transform3D(Basis(), Vector3(x1 - 1.15, f + 0.27, -10.65)))
	SchoolInside._solid(p, body, Color(0.07, 0.07, 0.08), x1 - 0.5, x1 - 0.1, f, f + 0.55, -9.6, -9.2)
	_plant(p, Vector3(x1 - 0.32, f + 0.3, -9.4), 1.0)
	# The notice board on its feet, papers on it.
	SchoolInside._solid(p, body, Color(0.5, 0.36, 0.23), 11.65, 12.65, f + 0.2, f + 2.0, z0 + 0.2, z0 + 0.26)
	p.rect(Color(0.62, 0.48, 0.33), 11.7, 12.6, f + 0.3, f + 1.94, z0 + 0.26, z0 + 0.27)
	for i in 6:
		p.rect([white, Color(0.2, 0.3, 0.5), white][i % 3], 11.8 + 0.27 * (i % 3), 12.0 + 0.27 * (i % 3), f + 1.5 - 0.36 * (i / 3), f + 1.78 - 0.36 * (i / 3), z0 + 0.27, z0 + 0.28)
	# A mat at the foot of the stairs.
	_rect(p, Color(0.06, 0.055, 0.055), Rect2(9.75, -12.3, 1.7, 1.6), f + 0.012)


static func south_wall() -> Basis:
	return Basis(Vector3.UP, PI)


## The white cabinet of cups: x across, z out of the wall.
static func _trophies(p: ArbesStreets.Paint, at: Transform3D, k: int) -> void:
	var q := ArbesStreets.Paint.new()
	var white := ArbesStreets.WHITE.darkened(0.06)
	q.rect(white, -0.8, 0.8, 0.0, 2.5, 0.0, 0.1)
	q.rect(white.lightened(0.1), -0.86, 0.86, 2.4, 2.52, 0.0, 0.2)
	for s in [-1.0, 1.0]:
		var c: float = s * 0.36
		q.rect(white.darkened(0.15), c - 0.27, c + 0.27, 0.15, 0.72, 0.0, 0.115)
		for shelf in 3:
			var y := 0.88 + shelf * 0.5
			q.rect(Color(0.3, 0.31, 0.32), c - 0.28, c + 0.28, y, y + 0.43, 0.0, 0.105)
			for i in 3:
				var x := c - 0.17 + i * 0.17
				var h := 0.2 + 0.05 * ((i * 2 + shelf + k + int(s)) % 4)
				var cup := Color(0.72, 0.56, 0.2) if (i + shelf + k) % 3 else Color(0.62, 0.63, 0.65)
				q.rect(Color(0.25, 0.08, 0.06), x - 0.035, x + 0.035, y, y + 0.05, 0.0, 0.14)
				q.rect(cup, x - 0.01, x + 0.01, y + 0.05, y + h * 0.5, 0.0, 0.13)
				q.poly(cup, PackedVector2Array([Vector2(x - 0.025, y + h * 0.5), Vector2(x + 0.025, y + h * 0.5), Vector2(x + 0.06, y + h), Vector2(x - 0.06, y + h)]), 0.0, 0.14)
	q.rect(white.lightened(0.1), -0.03, 0.03, 0.1, 2.4, 0.0, 0.16)
	p.st.append_from(q.st.commit(), 0, at)


## A row of blue lockers, four doors high, in a grey frame: `x0` is the wall, `x1` the doors.
static func _lockers(p: ArbesStreets.Paint, body: StaticBody3D, x0: float, x1: float, z0: float, n: int, f: float) -> void:
	var grey := Color(0.5, 0.53, 0.56)
	var out := signf(x1 - x0)
	var slab := func (col: Color, y0: float, y1: float, za: float, zb: float, d: float) -> void:
		var face := x1 + out * d
		p.rect(col, minf(x0, face), maxf(x0, face), f + y0, f + y1, za, zb, true)
	_box(body, minf(x0, x1), maxf(x0, x1), f, f + 1.9, z0, z0 + n * 0.5)
	slab.call(grey, 0.0, 1.92, z0, z0 + n * 0.5, 0.0)
	for i in n:
		var z := z0 + i * 0.5
		slab.call(INK, 1.83, 1.87, z + 0.08, z + 0.42, 0.003)      # vents
		for j in 4:
			var y := 0.06 + j * 0.44
			slab.call(Color(0.1, 0.27, 0.62).darkened(0.08 * ((i * 5 + j) % 3)), y, y + 0.41, z + 0.03, z + 0.47, 0.008)
			slab.call(ArbesStreets.WHITE, y + 0.33, y + 0.38, z + 0.36, z + 0.44, 0.011)      # its number
			slab.call(INK, y + 0.27, y + 0.29, z + 0.18, z + 0.3, 0.012)


## An arch across a corridor: x across, `half` its half width.
static func _arch(p: ArbesStreets.Paint, at: Transform3D, half: float) -> void:
	var q := ArbesStreets.Paint.new()
	var white := ArbesStreets.WHITE
	for corner in StreetFacade.arch_corners(-half + 0.14, half - 0.14, LOW, 0.55):
		q.poly(white, corner, -0.2, 0.2, true)
	for s in [-1.0, 1.0]:
		var a := minf(s * half, s * (half - 0.14))
		var b := maxf(s * half, s * (half - 0.14))
		q.rect(white, a, b, 1.4, LOW, -0.2, 0.2, true)
		q.rect(PEACH.darkened(0.12), a, b, 0.12, 1.4, -0.2, 0.2, true)
		q.rect(Color(0.27, 0.15, 0.11), a, b, 0.0, 0.12, -0.2, 0.2, true)
	p.st.append_from(q.st.commit(), 0, at)


## "BISTRO!" on the lintel downstairs, a silver duct in front of it.
static func _bistro(p: ArbesStreets.Paint, holder: Node3D, x: float, f: float, layers: int) -> void:
	var b := AHEAD
	p.rect(ArbesStreets.WHITE, x - 0.2, x + 0.2, f + 2.35, f + LOW, b.position.y, b.end.y, true)
	p.rect(Color(0.75, 0.55, 0.22), x - 0.215, x - 0.2, f + 2.5, f + 2.72, -7.2, -6.0, true)
	var sign_ := Label3D.new()
	sign_.text = "BISTRO!"
	sign_.font = load("res://assets/fonts/GeistPixel-Square.ttf")
	sign_.font_size = 96
	sign_.pixel_size = 0.0034
	sign_.modulate = INK
	sign_.outline_size = 0
	sign_.layers = layers
	sign_.position = Vector3(x - 0.225, f + 2.62, -6.6)
	sign_.rotation = Vector3(0, -PI * 0.5, 0.05)
	holder.add_child(sign_)
	var tin := Color(0.6, 0.62, 0.64)
	var q := ArbesStreets.Paint.new()
	ArbesPark._turned(q, tin, Vector3.ZERO, [Vector2(0.14, 0.0), Vector2(0.14, b.size.y - 0.18)], 8)
	for i in 6:
		ArbesPark._turned(q, tin.darkened(0.3), Vector3(0, 0.3 + i * 0.48, 0), [Vector2(0.147, 0.0), Vector2(0.147, 0.03)], 8)
	p.st.append_from(q.st.commit(), 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x - 0.6, f + 2.98, b.position.y)))
	ArbesPark._turned(p, tin, Vector3(x - 0.6, f + 1.95, b.end.y - 0.16), [Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.14, 1.17), Vector2(0.0, 1.17)], 8)


## A slatted bench 1.8 m long, its back to the wall at `x`.
static func _bench(p: ArbesStreets.Paint, body: StaticBody3D, x: float, z: float, f: float) -> void:
	_box(body, x - 0.42, x, f, f + 0.46, z, z + 1.8)
	for j in 3:
		p.rect(Color(0.62, 0.42, 0.24), x - 0.42 + j * 0.14, x - 0.3 + j * 0.14, f + 0.42, f + 0.46, z, z + 1.8, true)
	for lz in [z + 0.1, z + 1.66]:
		p.rect(IRON, x - 0.4, x - 0.02, f + 0.36, f + 0.42, lz, lz + 0.04, true)
		for lx in [x - 0.4, x - 0.06]:
			p.rect(IRON, lx, lx + 0.04, f, f + 0.36, lz, lz + 0.04, true)


## A white glass globe on a rod.
static func _globe(p: ArbesStreets.Paint, x: float, z: float, f: float) -> void:
	p.rect(IRON, x - 0.01, x + 0.01, f + 2.6, f + LOW, z - 0.01, z + 0.01, true)
	ArbesPark._turned(p, Color(1.0, 0.92, 0.74, 0.0), Vector3(x, f + 2.35, z), [Vector2(0.0, 0.0), Vector2(0.12, 0.08), Vector2(0.13, 0.17), Vector2(0.03, 0.27)], 8)


## A cast-iron radiator, 1.1 m along x, out of the wall.
static func _radiator(p: ArbesStreets.Paint, at: Transform3D) -> void:
	var q := ArbesStreets.Paint.new()
	for j in 9:
		q.rect(ROOM, -0.52 + j * 0.12, -0.44 + j * 0.12, 0.15, 0.72, 0.02, 0.14, true)
	p.st.append_from(q.st.commit(), 0, at)


## A framed picture, `at` its middle.
static func _picture(p: ArbesStreets.Paint, at: Transform3D, w: float, h: float, frame: Color, col: Color) -> void:
	var q := ArbesStreets.Paint.new()
	q.rect(frame, -w * 0.5, w * 0.5, -h * 0.5, h * 0.5, 0.0, 0.02, true)
	q.rect(col, -w * 0.5 + 0.04, w * 0.5 - 0.04, -h * 0.5 + 0.04, h * 0.5 - 0.04, 0.0, 0.026)
	p.st.append_from(q.st.commit(), 0, at)


static func _label(holder: Node3D, text: String, at: Transform3D, pixel: float, layers: int) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = load("res://assets/fonts/GeistPixel-Square.ttf")
	l.font_size = 48
	l.pixel_size = pixel
	l.modulate = Color(0.12, 0.12, 0.14)
	l.outline_size = 0
	l.layers = layers
	l.visibility_range_end = 18.0
	l.transform = at
	holder.add_child(l)


## Boards laid along z.
static func _planks(p: ArbesStreets.Paint, r: Rect2, f: float, wood := Color(0.56, 0.35, 0.17)) -> void:
	_rect(p, Color(0.24, 0.13, 0.06), r, f)
	var n := roundi(r.size.x / 0.2)
	var w := r.size.x / n
	for i in n:
		var z := r.position.y - 0.45 * (i % 4)
		while z < r.end.y:
			var a := maxf(z, r.position.y)
			var b := minf(z + 1.8, r.end.y)
			if b > a:
				_rect(p, wood.darkened(0.07 * (posmod(roundi(z * 7.0) + i * 3, 4))), Rect2(r.position.x + w * i + 0.004, a, w - 0.008, b - a - 0.008), f + 0.004)
			z += 1.8


## The left corridor in its own frame (_bend): windows on the left, classrooms on
## the right. Downstairs lockers stand along both walls; the fourth floor is
## boarded, with benches. Every bay is 4 m, its window and its door in the middle.
static func _far(p: ArbesStreets.Paint, body: StaticBody3D, holder: Node3D, layers: int, k: int, f: float) -> void:
	var w := LEFT.size.x
	var attic := k == FLOORS
	var h := ATTIC if attic else LOW
	var low := f + h
	_halved(p, body, -0.15, 0.0, -FAR - 0.15, 0.0, f, low)
	var room := SchoolInside.room_bay(k)      # the bay with the servers, or IT
	if room < 0:
		_halved(p, body, w, w + 0.15, -FAR - 0.15, 0.0, f, low)
	else:
		var c := bay(room)
		var half := (SchoolInside.ROOM_DOOR.y - SchoolInside.ROOM_DOOR.x) * 0.5
		_halved(p, body, w, w + 0.15, -FAR - 0.15, c - half, f, low)
		_halved(p, body, w, w + 0.15, c + half, 0.0, f, low)
		_wall(p, body, ROOM, w, w + 0.15, c - half, c + half, f + SchoolInside.ROOM_DOOR_H, low, false)
	_halved(p, body, 0.0, w, -FAR - 0.15, -FAR, f, low)
	_box(body, 0.0, w, f - 0.3, f, -FAR, 0.0)
	p.rect(PLASTER.darkened(0.08), -0.15, w + 0.15, low, low + 0.12, -FAR - 0.15, 0.0, true)
	# A hair above the mouth's floor, a sill over the seam.
	var r := Rect2(0.0, -FAR, w, FAR)
	if attic:
		_planks(p, r, f + 0.005)
	else:
		_diamonds(p, r, f + 0.005)
	_rect(p, Color(0.27, 0.15, 0.11), Rect2(0.0, -0.3, w, 0.6), f + 0.012)
	var right := Basis(Vector3.UP, -PI * 0.5)      # faces that look away from the right wall
	var left := Basis(Vector3.UP, PI * 0.5)
	var cream := Color(0.78, 0.75, 0.66)
	if k == 0:
		_screen(p, body, Transform3D(Basis(Vector3.UP, PI), Vector3(w * 0.5, f, -0.5)), w, ArbesStreets.WHITE, Color(0.3, 0.36, 0.42))
	for i in BAYS:
		var z := bay(i)
		var pier := z - 2.0
		if i % 2 == 0:
			_globe(p, w * 0.5, z, f - LOW + h)
		var door := k > 0 or i == 0 or i % 2 == 1
		if door and i != room:
			_door(p, Transform3D(right, Vector3(w, f, z)), 0.95, cream if k > 0 else IRON.lightened(0.12), 1)
			_label(holder, "%d%02d" % [k, i + 1], _bend() * Transform3D(right, Vector3(w - 0.03, f + 2.44, z)), 0.0018, layers)
		if k == 0:
			_arch(p, Transform3D(Basis(), Vector3(w * 0.5, f, pier)), w * 0.5)
			var bench := i % 3 == 1      # a gap in the lockers, a white bench in it
			_window(p, Transform3D(left, Vector3(0.0, f + (0.95 if bench else 2.05), z)), 1.3, 2.0 if bench else 0.95)
			if bench:
				SchoolInside._solid(p, body, ArbesStreets.WHITE, 0.0, 0.4, f + 0.4, f + 0.45, z - 0.98, z + 0.98)
			else:
				_lockers(p, body, 0.0, 0.4, z - 1.0, 4, f)
			_lockers(p, body, 0.0, 0.4, pier - 1.0, 4, f)
			if not i in HIDE_BAYS:
				_lockers(p, body, w, w - 0.4, pier - 1.0, 4, f)
			if not door:
				_lockers(p, body, w, w - 0.4, z - 1.0, 4, f)
			continue
		_window(p, Transform3D(left, Vector3(0.0, f + 0.95, z)), 1.3, h - 1.1)
		if attic:
			_bench(p, body, 0.42, z - 0.9, f)
		else:
			_radiator(p, Transform3D(left, Vector3(0.0, f, z)))
		_picture(p, Transform3D(left, Vector3(0.0, f + 1.75, pier)), 0.5, 0.65, [INK, OAK.darkened(0.3)][i % 2], [Color(0.5, 0.52, 0.5), Color(0.35, 0.5, 0.62), Color(0.3, 0.42, 0.3)][(i + k) % 3])
		if i in HIDE_BAYS:
			continue
		if (i + k) % 3 == 0:      # a blue board full of paper
			var q := ArbesStreets.Paint.new()
			q.rect(Color(0.05, 0.16, 0.5), -0.75, 0.75, 1.3, 2.25, 0.0, 0.03, true)
			for j in 6:
				var x := -0.66 + 0.46 * (j % 3)
				var y := 1.38 + 0.42 * (j / 3)
				q.rect([ArbesStreets.WHITE, Color(0.7, 0.5, 0.35), ArbesStreets.WHITE, Color(0.4, 0.6, 0.7)][j % 4], x, x + 0.3, y, y + 0.34, 0.0, 0.036)
			p.st.append_from(q.st.commit(), 0, Transform3D(right, Vector3(w, f, pier)))
		else:
			_picture(p, Transform3D(right, Vector3(w, f + 1.75, pier)), 0.9 if i % 2 else 0.6, 0.6, OAK, Color(0.62, 0.62, 0.56))
	_door(p, Transform3D(Basis(), Vector3(w * 0.5, f, -FAR)), 1.4, ROOM, 2)


## The corridor ahead: arches, classrooms on both sides, portraits between them.
static func _corridors(p: ArbesStreets.Paint, body: StaticBody3D, holder: Node3D, layers: int, k: int, f: float) -> void:
	var cream := Color(0.74, 0.68, 0.5)
	var b := _ahead(k)
	var along := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, f, b.get_center().y))      # x across the corridor
	for i in 8:
		var x := 18.75 + i * 4.0
		if k == 0 and i == 1:
			x = 21.8      # clear of the way to the back door
		if x > b.end.x or (k == 0 and i == 2):      # BISTRO! hangs on that one
			continue
		_arch(p, along.translated_local(Vector3(0, 0, -x)), b.size.y * 0.5)
	if k == 0:
		_bistro(p, holder, 26.75, f, layers)
	else:      # sorted waste at the far end
		for i in 3:
			var at := Vector3(b.end.x - 1.4 + i * 0.5, f, b.end.y - 0.26)
			ArbesPark._turned(p, Color(0.3, 0.12, 0.09), at, [Vector2(0.15, 0.0), Vector2(0.21, 0.62)], 8)
			ArbesPark._turned(p, [INK, Color(0.15, 0.35, 0.5), Color(0.7, 0.6, 0.15)][i], at + Vector3(0, 0.55, 0), [Vector2(0.225, 0.0), Vector2(0.23, 0.12), Vector2(0.0, 0.08)], 8)
		_box(body, b.end.x - 1.62, b.end.x - 0.18, f, f + 0.65, b.end.y - 0.5, b.end.y)
	for i in 7:
		var x := 20.75 + i * 4.0
		if x > b.end.x - 1.0:
			break
		if i % 2 == 0:
			_door(p, Transform3D(south_wall(), Vector3(x, f, b.end.y)), 1.2, cream, 2)
			_globe(p, x, -6.6, f)
		else:
			for j in 6:      # class photographs
				_picture(p, Transform3D(south_wall(), Vector3(x - 1.04 + j * 0.42, f + 1.68, b.end.y)), 0.32, 0.36, Color(0.45, 0.14, 0.07), Color(0.45, 0.42, 0.36))
		if k == 0 and i == 1:
			continue      # the way to the back door
		if i % 2:
			_door(p, Transform3D(Basis(), Vector3(x, f, b.position.y)), 0.95, cream, 1)
		else:
			_radiator(p, Transform3D(Basis(), Vector3(x, f, b.position.y)))
			for j in 2:      # great men of industry
				_picture(p, Transform3D(Basis(), Vector3(x - 0.45 + j * 0.9, f + 1.85, b.position.y)), 0.6, 0.95, INK, [Color(0.62, 0.62, 0.6), Color(0.3, 0.32, 0.36)][(i / 2 + j + k) % 2])
	_door(p, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(b.end.x, f, b.get_center().y)), 1.3, cream, 2)


## From the third floor's hall to the fourth: a flight away from it, a landing,
## a flight back; up there a small lobby and the left corridor again.
static func _attic(p: ArbesStreets.Paint, body: StaticBody3D, f: float) -> void:
	var g := f + STOREY
	var low := g + ATTIC
	var s := SHAFT
	var x0 := s.position.x
	var x1 := s.end.x
	var z0 := s.position.y
	var z1 := s.end.y
	var mid := s.get_center().y
	var foot := x0 + 0.5
	var turn := foot + 4.5
	var half := f + STOREY * 0.5
	_box(body, x0, turn, f - 0.3, f, z0, z1)
	_diamonds(p, Rect2(x0, z0, turn - x0, z1 - z0), f)
	_wall(p, body, YELLOW, x0 + 0.15, x1 + 0.15, z0 - 0.15, z0, f, low, false)
	_wall(p, body, YELLOW, x0 + 0.15, x1 + 0.15, z1, z1 + 0.15, f, low, false)
	_wall(p, body, YELLOW, x1, x1 + 0.15, z0, z1, f, low, false)
	p.rect(PLASTER, x0, x1 + 0.15, low, low + 0.1, z0 - 0.15, z1 + 0.15, true)
	var w := mid - 0.1 - z0
	_flight(p, body, Vector3(foot, f, z1 - w * 0.5), Vector3(turn, half, z1 - w * 0.5), w)
	_flight(p, body, Vector3(turn, half, z0 + w * 0.5), Vector3(foot, g, z0 + w * 0.5), w)
	SchoolInside._solid(p, body, STONE, turn, x1, half - 0.3, half, z0, z1)
	SchoolInside._solid(p, body, STONE, x0, foot, g - 0.3, g, z0, mid - 0.1)
	_rail(p, body, Vector3(foot, f + 0.125, mid + 0.08), Vector3(turn, half, mid + 0.08))
	_rail(p, body, Vector3(turn, half, mid - 0.08), Vector3(foot, g - 0.125, mid - 0.08))
	# Plastered off where the upper flight comes down too low to stand under.
	var shut := foot + 1.7
	_wall(p, body, YELLOW, shut, shut + 0.1, z0, mid + 0.05, f, f + 3.25, false)
	p.poly(YELLOW, PackedVector2Array([Vector2(shut, f), Vector2(turn, f), Vector2(turn, half - 0.3), Vector2(shut, half - 0.3 + (turn - shut) * 0.5)]), mid - 0.05, mid + 0.05, true)
	_window(p, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x1, half + 1.0, mid)), 1.3, 1.7)
	# The lobby.
	var l := LOBBY_4
	var end := HALL.end.x
	_box(body, l.position.x, l.end.x, g - 0.3, g, l.position.y, l.end.y)
	_planks(p, l, g)
	p.rect(PLASTER, l.position.x - 0.15, end + 0.15, low, low + 0.1, l.position.y - 0.15, l.end.y + 0.15, true)
	_halved(p, body, l.position.x - 0.15, l.position.x, l.position.y - 0.15, l.end.y + 0.15, g, low)
	_halved(p, body, l.position.x, end + 0.15, l.end.y, l.end.y + 0.15, g, low)
	_halved(p, body, l.position.x, LEFT.position.x, l.position.y - 0.15, l.position.y, g, low)
	_halved(p, body, LEFT.end.x, end + 0.15, l.position.y - 0.15, l.position.y, g, low)
	_halved(p, body, end, end + 0.15, l.position.y, z0, g, low)
	_halved(p, body, end, end + 0.15, mid - 0.1, l.end.y, g, low)
	_door(p, Transform3D(south_wall(), Vector3(12.2, g, l.end.y)), 1.2, ROOM, 2)
	_bench(p, body, l.position.x + 0.42, -11.4, g)
	_mouth(p, body, g, low)
	_planks(p, LEFT, g)


## The first metre of the left corridor, through the hall's thick wall.
static func _mouth(p: ArbesStreets.Paint, body: StaticBody3D, f: float, low: float) -> void:
	var a := LEFT
	_halved(p, body, a.position.x - 0.15, a.position.x, a.position.y - 0.05, a.end.y - 0.15, f, low)
	_halved(p, body, a.end.x, a.end.x + 0.15, a.position.y - 0.05, a.end.y - 0.15, f, low)
	_box(body, a.position.x, a.end.x, f - 0.3, f, a.position.y, a.end.y)
	p.rect(PLASTER.darkened(0.08), a.position.x - 0.15, a.end.x + 0.15, low + 0.004, low + 0.12, a.position.y - 0.15, a.end.y - 0.02, true)
