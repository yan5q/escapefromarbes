extends RefCounted
class_name SchoolInside

## The bit of SSPŠ you can walk through, and its doors: the NEXT ZONE door on
## Preslova into the passage, the back door off the court, the hall behind the
## front door, which is bolted from inside, and two rooms off the left corridor,
## on its right: the servers on the ground floor, IT on the third.
## Everything is in the school front's frame (x along the front, z to Preslova).

const FLOOR := SchoolCourt.FLOOR
const CEIL := FLOOR + 3.2
const WALL := Color(0.74, 0.72, 0.62)
const DADO := Color(0.3, 0.42, 0.36)
const BROWN := Color(0.33, 0.17, 0.11)
## Corridor from the back door, the steps behind the front one, servers: x, z, size.
## The hall between them and the floors above are SchoolHall.
const BACK := SchoolCourt.DOOR_Z + 0.27        # inner face of the court wall
const CORRIDOR := Rect2(22.08, BACK, 3.1, -8.2 - BACK)
const LOBBY := Rect2(9.9, -5.0, 3.05, 4.7)
const ROOM := Rect2(7.85, -24.9, 5.2, 4.7)       # the servers and IT, in room_at's frame
const ROOM_DOOR := Vector2(-23.25, -21.95)      # z from, to
const ROOM_DOOR_H := 2.2
const ROOM_WALL := 13.2                          # the corridor's side of the wall with that door
const IT := SchoolHall.FLOORS - 1                # IT's floor
const WINDOW := Rect2(-22.64, 0.95, 1.4, 1.75)    # IT's, on the court: z and height over its floor, size
const STEPS_Z := -3.9                           # seven steps down to the front door


static func build(root: Node3D, foot_y: float, layers: int) -> void:
	var holder := Node3D.new()
	holder.name = "SchoolInside"
	root.add_child(holder)
	holder.transform = ArbesStreets._school_frame(foot_y)
	var body := StaticBody3D.new()
	body.set_meta("material_id", "corridor")
	holder.add_child(body)
	var p := ArbesStreets.Paint.new()
	_rooms(p, body)
	SchoolHall.build(p, body, holder, layers)
	_furnish(p, body)
	var mi := ArbesStreets._place(holder, "SchoolInside", p.st.commit(), foot_y, 0.15, layers)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON      # keeps the moon out
	for l in [[Vector3(23.58, CEIL - 0.3, -10.4), 0.5, 0.35], [Vector3(11.4, CEIL - 0.3, -3.0), 0.4, 0.05],
			[room_at(0) * Vector3(10.5, CEIL - 0.3, -22.5), 0.45, 0.3], [room_at(IT) * Vector3(10.5, it_floor() + 2.9, -22.2), 1.4, 0.0]]:
		var lamp := OmniLight3D.new()
		lamp.set_script(preload("res://scripts/flicker_light.gd"))
		lamp.position = l[0]
		lamp.light_color = Color(0.8, 0.95, 0.85)
		lamp.omni_range = 6.5
		lamp.set("base_energy", l[1])
		lamp.set("blackout_chance", l[2])
		holder.add_child(lamp)
	# What the game on IT's television throws at the room.
	var tv := OmniLight3D.new()
	tv.set_script(preload("res://scripts/flicker_light.gd"))
	tv.position = room_at(IT) * Vector3(10.6, it_floor() + 2.2, -24.2)
	tv.light_color = Color(0.6, 0.3, 1.0)
	tv.omni_range = 4.0
	tv.set("base_energy", 0.9)
	tv.set("amplitude", 0.3)
	tv.set("blackout_chance", 0.0)
	holder.add_child(tv)
	for at in SchoolHall.cupboards():
		_cupboard(holder, at, foot_y, layers)
	_doors(holder, foot_y, layers)
	_next_zone(holder, foot_y, layers)


## In one of the rooms (world position).
static func contains(at: Vector3) -> bool:
	var q := ArbesStreets._school_frame(0.0).affine_inverse() * Vector3(at.x, 0, at.z)
	return in_room(at) or CORRIDOR.has_point(Vector2(q.x, q.z)) or LOBBY.has_point(Vector2(q.x, q.z)) or SchoolHall.has(Vector2(q.x, q.z))


## In the servers' room or IT, whichever floor.
static func in_room(at: Vector3) -> bool:
	var q := ArbesStreets._school_frame(0.0).affine_inverse() * Vector3(at.x, 0, at.z)
	return [0, IT].any(func (k: int) -> bool:
		var r := room_at(k).affine_inverse() * q
		return ROOM.has_point(Vector2(r.x, r.z)))


## The left corridor's bay with a room you can enter on floor `k`: the second
## door downstairs, the first one on IT's floor.
static func room_bay(k: int) -> int:
	return {0: 1, IT: 0}.get(k, -1)


## From ROOM's own coordinates to the school's: turned round, its door in the
## right wall of the left corridor.
static func room_at(k: int) -> Transform3D:
	return SchoolHall._bend() * Transform3D(Basis(Vector3.UP, PI), Vector3(SchoolHall.LEFT.size.x, 0, SchoolHall.bay(room_bay(k)))) \
		* Transform3D(Basis(), Vector3(-ROOM_WALL, 0, -(ROOM_DOOR.x + ROOM_DOOR.y) * 0.5))


## Its window as an opening in the back wing's court wall (SchoolCourt._court_wall).
static func it_window() -> Rect2:
	var middle := room_at(IT) * Vector3(0, 0, WINDOW.get_center().x)
	return Rect2(SchoolCourt.BACK_B.y - middle.z - WINDOW.size.x * 0.5, it_floor() + WINDOW.position.y - SchoolCourt.LEVEL, WINDOW.size.x, WINDOW.size.y)


## The floor of IT.
static func it_floor() -> float:
	return FLOOR + SchoolHall.STOREY * IT


## Bare wires hanging off the racks, facing the server room's door.
static func wires_spot() -> Transform3D:
	return room_at(0) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(ROOM.position.x + 0.78, FLOOR + 1.25, (ROOM_DOOR.x + ROOM_DOOR.y) * 0.5))


## The shelf with the switches, seen from the middle of IT.
static func shelf_spot() -> Transform3D:
	return room_at(IT) * Transform3D(Basis(Vector3.UP, PI), Vector3(8.95, it_floor() + 1.17, ROOM.end.y - 0.2))


## A tall steel cupboard with slits to look out of; E and you are in it (Sablik.hide_in).
static func _cupboard(holder: Node3D, at: Transform3D, foot_y: float, layers: int) -> void:
	var prop := StoryProp.new()
	prop.name = "Cupboard"
	prop.set_meta("no_batch", true)
	prop.add_to_group("cupboards")
	holder.add_child(prop)
	prop.transform = at
	prop.setup("cupboard", Vector3(0.95, 2.0, 0.58), Vector3(0, 1.0, 0.29))
	prop.hint = "hide"
	var steel := Color(0.36, 0.42, 0.4)
	var p := ArbesStreets.Paint.new()
	p.rect(steel, -0.47, 0.47, 0.06, 2.0, 0.0, 0.56, true)
	p.rect(steel.darkened(0.6), -0.45, 0.45, 0.0, 0.06, 0.03, 0.52, true)
	for s in [-1.0, 1.0]:
		var a := minf(s * 0.01, s * 0.455)
		p.rect(steel.lightened(0.12), a, a + 0.445, 0.09, 1.97, 0.56, 0.58, true)
		for i in 6:
			p.rect(steel.darkened(0.7), a + 0.09, a + 0.355, 1.42 + i * 0.065, 1.445 + i * 0.065, 0.58, 0.583)
	p.rect(Color(0.12, 0.12, 0.13), 0.03, 0.05, 0.95, 1.12, 0.58, 0.61, true)
	ArbesStreets._place(prop, "Steel", p.st.commit(), foot_y, 0.2, layers)


## A slab whose top runs from one edge down to the other (steps are only drawn).
static func ramp(body: StaticBody3D, from: Vector3, to: Vector3, width: float) -> void:
	var fwd := (to - from).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var basis := Basis(right, right.cross(fwd), -fwd)
	ArbesStreets._shape(body, Vector3(width, 0.2, from.distance_to(to)), Transform3D(basis, (from + to) * 0.5 - basis.y * 0.1))


static func _solid(p: ArbesStreets.Paint, body: StaticBody3D, col: Color, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	p.rect(col, x0, x1, y0, y1, z0, z1, true)
	ArbesStreets._shape(body, Vector3(x1 - x0, y1 - y0, z1 - z0), Transform3D(Basis(), Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5))


## A wall: oil paint to shoulder height, plaster above.
static func _wall(p: ArbesStreets.Paint, body: StaticBody3D, x0: float, x1: float, z0: float, z1: float, y0 := 0.0, y1 := CEIL) -> void:
	var line := FLOOR + 1.4
	ArbesStreets._shape(body, Vector3(x1 - x0, y1 - y0, z1 - z0), Transform3D(Basis(), Vector3(x0 + x1, y0 + y1, z0 + z1) * 0.5))
	if y0 < line:
		p.rect(DADO, x0, x1, y0, minf(line, y1), z0, z1, true)
	if y1 > line:
		p.rect(WALL, x0, x1, maxf(line, y0), y1, z0, z1, true)


static func _rooms(p: ArbesStreets.Paint, body: StaticBody3D) -> void:
	var c := CORRIDOR
	var l := LOBBY
	var door0 := SchoolCourt.DOOR_X - SchoolCourt.DOOR_W * 0.5
	var door1 := SchoolCourt.DOOR_X + SchoolCourt.DOOR_W * 0.5
	var bay := ArbesStreets.SCHOOL_A.distance_to(ArbesStreets.SCHOOL_B) / ArbesStreets.SCHOOL_BAYS
	var front := bay * (ArbesStreets.DOOR_BAY + 0.5)
	var front0 := front - ArbesStreets.DOOR_HALF
	var front1 := front + ArbesStreets.DOOR_HALF
	# Corridor: the back wall round its door, both sides.
	_wall(p, body, c.position.x, door0, BACK - 0.2, BACK)
	_wall(p, body, door1, c.end.x, BACK - 0.2, BACK)
	_wall(p, body, door0, door1, BACK - 0.2, BACK, FLOOR + SchoolCourt.DOOR_H)
	_wall(p, body, c.position.x - 0.15, c.position.x, BACK - 0.2, c.end.y)
	_wall(p, body, c.end.x, c.end.x + 0.15, BACK - 0.2, c.end.y)
	# Lobby.
	_wall(p, body, l.position.x - 0.15, l.position.x, l.position.y + 0.15, l.end.y)
	_wall(p, body, l.end.x, l.end.x + 0.15, l.position.y + 0.15, l.end.y)
	_wall(p, body, l.position.x - 0.15, front0, l.end.y, -0.1)
	_wall(p, body, front1, l.end.x + 0.15, l.end.y, -0.1)
	_wall(p, body, front0, front1, l.end.y, -0.1, ArbesStreets.DOOR_TOP)
	# Floors in worn chequered lino, ceilings.
	for r: Rect2 in [CORRIDOR, Rect2(l.position, Vector2(l.size.x, STEPS_Z - l.position.y)),
			Rect2(door0, BACK - 0.3, SchoolCourt.DOOR_W, 0.3)]:
		ArbesStreets._shape(body, Vector3(r.size.x, 0.3, r.size.y), Transform3D(Basis(), Vector3(r.get_center().x, FLOOR - 0.15, r.get_center().y)))
		_lino(p, r, FLOOR)
	_lino(p, Rect2(l.position.x, STEPS_Z + 1.8, l.size.x, -STEPS_Z - 1.8 + 0.12), 0.035)
	for r: Rect2 in [CORRIDOR, LOBBY]:
		p.rect(Color(0.6, 0.6, 0.56), r.position.x - 0.15, r.end.x + 0.15, CEIL, CEIL + 0.15, r.position.y - 0.15, r.end.y + 0.15, true)
	# Down to the front door.
	for k in range(1, 7):
		p.rect(Color(0.5, 0.49, 0.46).darkened(0.08 * (k % 2)), l.position.x, l.end.x, 0.0, FLOOR - 0.15 * k, STEPS_Z + 0.3 * (k - 1), STEPS_Z + 0.3 * k, true)
	p.rect(Color(0.5, 0.49, 0.46), l.position.x, l.end.x, 0.0, FLOOR - 0.01, STEPS_Z - 0.2, STEPS_Z, true)
	ramp(body, Vector3(l.get_center().x, FLOOR, STEPS_Z), Vector3(l.get_center().x, 0.0, STEPS_Z + 2.1), l.size.x)


static func _lino(p: ArbesStreets.Paint, r: Rect2, y: float) -> void:
	var nx := maxi(1, roundi(r.size.x / 0.6))
	var nz := maxi(1, roundi(r.size.y / 0.6))
	var a := r.size.x / nx
	var b := r.size.y / nz
	for i in nx:
		for k in nz:
			var x := r.position.x + a * i
			var z := r.position.y + b * k
			p.face(Color(0.5, 0.47, 0.4) if (i + k) % 2 == 0 else Color(0.27, 0.21, 0.17),
				[Vector3(x, y, z), Vector3(x + a, y, z), Vector3(x + a, y, z + b), Vector3(x, y, z + b)], Vector3.UP)


static func _furnish(p: ArbesStreets.Paint, body: StaticBody3D) -> void:
	# Lockers down the corridor, some of them not quite shut.
	for i in 7:
		var z := -12.3 + i * 0.5
		var col := Color(0.24, 0.32, 0.42).darkened(0.12 * ((i * 5) % 3))
		p.rect(col, 22.08, 22.48, FLOOR + 0.08, FLOOR + 1.85, z, z + 0.48, true)
		p.rect(col.darkened(0.5), 22.48, 22.49, FLOOR + 1.5, FLOOR + 1.62, z + 0.12, z + 0.36, true)
		p.rect(col.lightened(0.3), 22.48, 22.51, FLOOR + 0.95, FLOOR + 1.05, z + 0.38, z + 0.42, true)
	ArbesStreets._shape(body, Vector3(0.4, 1.9, 3.5), Transform3D(Basis(), Vector3(22.28, FLOOR + 0.95, -10.55)))
	# Notices on the way in.
	p.rect(Color(0.3, 0.18, 0.11), LOBBY.position.x, LOBBY.position.x + 0.05, FLOOR + 0.9, FLOOR + 1.8, -4.4, -3.2, true)
	for k in 4:
		p.rect([Color(0.75, 0.45, 0.25), ArbesStreets.WHITE, Color(0.3, 0.5, 0.65)][k % 3], LOBBY.position.x, LOBBY.position.x + 0.056, FLOOR + 1.05, FLOOR + 1.6, -4.32 + k * 0.27, -4.1 + k * 0.27, true)
	# Tubes under the ceiling; alpha 0 glows.
	for t in [Vector2(23.58, -10.4), Vector2(11.4, -3.0)]:
		p.rect(Color(0.75, 0.75, 0.72), t.x - 0.12, t.x + 0.12, CEIL - 0.08, CEIL, t.y - 0.65, t.y + 0.65, true)
		p.rect(Color(0.75, 0.9, 0.8, 0.0), t.x - 0.04, t.x + 0.04, CEIL - 0.13, CEIL - 0.08, t.y - 0.6, t.y + 0.6, true)
	for k in [0, IT]:
		var room := StaticBody3D.new()
		room.set_meta("material_id", "corridor")
		room.transform = room_at(k)
		body.get_parent().add_child(room)
		var q := ArbesStreets.Paint.new()
		if k == 0:
			_servers(q, room)
		else:
			_it(q, room)
		p.st.append_from(q.st.commit(), 0, room.transform)


## Walls, floor and ceiling of the room behind the left corridor, on floor `f`.
static func _room(p: ArbesStreets.Paint, body: StaticBody3D, f: float, col: Color, window := false) -> void:
	var a := ROOM.position
	var b := ROOM.end
	var top := f + SchoolHall.LOW
	if window:
		var w := WINDOW
		SchoolHall._wall(p, body, col, a.x - 0.15, a.x, a.y - 0.15, w.position.x, f, top)
		SchoolHall._wall(p, body, col, a.x - 0.15, a.x, w.end.x, b.y + 0.15, f, top)
		SchoolHall._wall(p, body, col, a.x - 0.15, a.x, w.position.x, w.end.x, f, f + w.position.y)
		SchoolHall._wall(p, body, col, a.x - 0.15, a.x, w.position.x, w.end.x, f + w.end.y, top, false)
	else:
		SchoolHall._wall(p, body, col, a.x - 0.15, a.x, a.y - 0.15, b.y + 0.15, f, top)
	SchoolHall._wall(p, body, col, a.x, b.x, a.y - 0.15, a.y, f, top)
	SchoolHall._wall(p, body, col, a.x, b.x, b.y, b.y + 0.15, f, top)
	SchoolHall._box(body, a.x, b.x + 0.15, f - 0.3, f, a.y, b.y)
	_lino(p, Rect2(a, ROOM.size + Vector2(0.15, 0)), f)
	p.rect(Color(0.6, 0.6, 0.56), a.x - 0.15, b.x, top, top + 0.12, a.y - 0.15, b.y + 0.15, true)


static func _servers(p: ArbesStreets.Paint, body: StaticBody3D) -> void:
	_room(p, body, FLOOR, Color(0.5, 0.52, 0.53))
	# Racks along the wall opposite the door, lights still blinking.
	var x := ROOM.position.x + 0.7
	for i in 5:
		var z := ROOM.position.y + 0.35 + i * 0.8
		_solid(p, body, Color(0.07, 0.07, 0.08), ROOM.position.x + 0.05, x, FLOOR, FLOOR + 2.0, z, z + 0.74)
		for k in 9:
			var y := FLOOR + 0.25 + k * 0.19
			p.rect(Color(0.17, 0.18, 0.2), x, x + 0.02, y, y + 0.14, z + 0.05, z + 0.69)
			for q in 3:
				if (i * 7 + k * 3 + q) % 4 != 0:
					p.rect(Color(0.15, 0.9, 0.35, 0.0) if (i + k + q) % 5 else Color(1.0, 0.55, 0.1, 0.0), x + 0.02, x + 0.025, y + 0.06, y + 0.08, z + 0.09 + q * 0.05, z + 0.11 + q * 0.05)
	p.rect(Color(0.2, 0.2, 0.22), x - 0.35, x - 0.05, FLOOR + 2.5, FLOOR + 2.6, ROOM.position.y, ROOM.end.y, true)      # cable tray
	_solid(p, body, Color(0.42, 0.31, 0.2), 12.2, 13.0, FLOOR, FLOOR + 0.5, -24.85, -24.15)      # boxes they came in
	p.rect(Color(0.47, 0.36, 0.24), 12.35, 12.85, FLOOR + 0.5, FLOOR + 0.85, -24.75, -24.3, true)


## IT, as it is. From the door: a window on the court straight ahead; on the right a
## couch, then a desk under a shelf with a television over it, dead monitors, cables
## and everything anybody ever put down in there; on the left another desk with
## monitors that are on, more of the same, and the shelf with the switches.
static func _it(p: ArbesStreets.Paint, body: StaticBody3D) -> void:
	var f := it_floor()
	_room(p, body, f, SchoolHall.PLASTER, true)
	SchoolHall._planks(p, Rect2(ROOM.position, ROOM.size + Vector2(0.15, 0)), f + 0.004, Color(0.72, 0.5, 0.28))
	var beech := Color(0.74, 0.54, 0.33)
	var black := Color(0.04, 0.04, 0.045)
	var paper := Color(0.86, 0.86, 0.84)
	var white := ArbesStreets.WHITE
	var x0 := ROOM.position.x
	var z0 := ROOM.position.y
	_solid(p, body, beech, x0 + 0.05, 10.95, f + 0.7, f + 0.74, z0, z0 + 0.65)
	SchoolHall._box(body, x0 + 0.05, 10.95, f, f + 0.7, z0, z0 + 0.6)
	_solid(p, body, beech, x0 + 0.05, x0 + 0.7, f + 0.7, f + 0.74, z0 + 0.65, -22.9)      # and round the corner under the window
	SchoolHall._box(body, x0 + 0.05, x0 + 0.65, f, f + 0.7, z0 + 0.6, -22.9)
	for x in [x0 + 0.05, 9.4, 10.91]:
		p.rect(beech.darkened(0.12), x, float(x) + 0.04, f, f + 0.7, z0, z0 + 0.6, true)
	p.rect(beech.darkened(0.12), x0 + 0.05, x0 + 0.65, f, f + 0.7, -23.4, -22.9, true)
	# The rest of that wall: x along it, y up, z out of it. Alpha 0 glows.
	var q := ArbesStreets.Paint.new()
	q.rect(beech.darkened(0.05), 8.5, 11.1, 1.58, 1.62, 0.0, 0.3, true)
	for x in [8.7, 9.8, 10.9]:
		q.rect(black, x, float(x) + 0.03, 1.54, 1.58, 0.0, 0.26, true)
		q.rect(black, x, float(x) + 0.03, 1.32, 1.58, 0.0, 0.03, true)
	_neon(q, black, Vector2(8.85, 1.86), 2.0, 1.12)
	for m in [8.6, 9.4]:      # two monitors nobody has switched on, and one that copies the television
		q.rect(black, m, float(m) + 0.62, 1.0, 1.37, 0.0, 0.07, true)
		q.rect(Color(0.09, 0.1, 0.12), float(m) + 0.02, float(m) + 0.6, 1.03, 1.35, 0.0, 0.072)
	_neon(q, black, Vector2(10.2, 1.0), 0.66, 0.37)
	# Over the couch the whiteboard: a plan in red nobody has touched since.
	q.rect(Color(0.5, 0.5, 0.52), 11.5, 12.65, 1.18, 2.08, 0.0, 0.02, true)
	q.rect(Color(0.84, 0.85, 0.86), 11.53, 12.62, 1.21, 2.05, 0.0, 0.026)
	for i in 6:
		q.rect(Color(0.65, 0.1, 0.1), 11.63, 11.85 + 0.1 * ((i * 3) % 4), 1.86 - i * 0.1, 1.89 - i * 0.1, 0.0, 0.03)
		q.rect(Color(0.15, 0.17, 0.25), 12.2, 12.35 + 0.06 * ((i * 5) % 4), 1.92 - i * 0.11, 1.94 - i * 0.11, 0.0, 0.03)
	# Cables: down from the shelf in arcs, to a plug somewhere else.
	for i in 30:
		var at := 8.6 + fmod(i * 0.37, 2.3)
		var top := 1.0 + 0.55 * float((i * 5) % 7) / 6.0
		var sag := 0.16 * sin(i * 2.3)
		var col: Color = [black, paper, Color(0.7, 0.68, 0.6), Color(0.6, 0.12, 0.1), Color(0.7, 0.6, 0.12)][i % 5]
		for k in 5:
			var u := Vector2(at + sag * sin(PI * 0.8 * k / 5.0), lerpf(top, 0.75, k / 5.0))
			var v := Vector2(at + sag * sin(PI * 0.8 * (k + 1) / 5.0), lerpf(top, 0.75, (k + 1) / 5.0))
			var w := Vector2(0.007, 0.0)
			q.poly(col, PackedVector2Array([u, u + w, v + w, v]), 0.0, 0.02 + 0.004 * (i % 4))
	# On the shelf: a router, a row of games, a little cowboy who has seen it all.
	q.rect(black, 8.6, 8.9, 1.62, 1.67, 0.06, 0.24, true)
	for x in [8.62, 8.74, 8.86]:
		q.rect(black, x, float(x) + 0.015, 1.62, 1.84, 0.08, 0.095, true)
	for i in 9:
		q.rect([Color(0.15, 0.45, 0.15), Color(0.1, 0.2, 0.6), paper][i % 3], 10.5 + i * 0.022, 10.52 + i * 0.022, 1.62, 1.79, 0.06, 0.2, true)
	for part in [[Color(0.12, 0.14, 0.22), 0.0, 0.1, 0.045], [Color(0.45, 0.14, 0.1), 0.1, 0.2, 0.055], [Color(0.7, 0.5, 0.38), 0.2, 0.25, 0.03], [Color(0.3, 0.17, 0.08), 0.25, 0.265, 0.08], [Color(0.3, 0.17, 0.08), 0.265, 0.31, 0.035]]:
		var h: float = part[3]
		q.rect(part[0], 10.95 - h, 10.95 + h, 1.62 + float(part[1]), 1.62 + float(part[2]), 0.15 - h, 0.15 + h, true)
	# On the desk.
	for k in [[8.95, Color(0.7, 0.05, 0.08)]]:
		q.rect(k[1], float(k[0]) - 0.35, float(k[0]) + 0.35, 0.74, 0.746, 0.32, 0.6, true)
		q.rect(black, float(k[0]) - 0.22, float(k[0]) + 0.22, 0.74, 0.77, 0.38, 0.54, true)
	q.rect(Color(0.35, 0.42, 0.52), 10.05, 10.75, 0.74, 0.83, 0.04, 0.5, true)      # a server with its lid off
	q.rect(black, 10.15, 10.6, 0.83, 0.86, 0.08, 0.44, true)
	for i in 11:
		var u := 8.5 + fmod(i * 1.37, 2.2)
		var a := 0.06 + fmod(i * 0.17, 0.3)
		q.rect([paper, Color(0.85, 0.75, 0.2), paper, Color(0.35, 0.6, 0.72)][i % 4], u, u + 0.15, 0.74, 0.744 + i * 0.001, a, a + 0.21, true)
	q.rect(Color(0.92, 0.66, 0.05), 9.5, 9.8, 0.74, 0.83, 0.42, 0.6, true)      # crisps
	for c in [[Color(0.75, 0.55, 0.12), 9.4, 0.18, [Vector2(0.05, 0.0), Vector2(0.015, 0.03), Vector2(0.015, 0.1), Vector2(0.06, 0.14), Vector2(0.07, 0.22), Vector2(0.0, 0.2)]],
			[paper, 9.95, 0.52, [Vector2(0.04, 0.0), Vector2(0.042, 0.1), Vector2(0.0, 0.09)]], [paper, 9.3, 0.4, [Vector2(0.03, 0.0), Vector2(0.04, 0.11), Vector2(0.0, 0.1)]],
			[Color(0.45, 0.55, 0.6), 10.84, 0.2, [Vector2(0.05, 0.0), Vector2(0.05, 0.22), Vector2(0.015, 0.29), Vector2(0.0, 0.31)]],
			[Color(0.2, 0.4, 0.65), 10.86, 0.44, [Vector2(0.05, 0.0), Vector2(0.05, 0.22), Vector2(0.015, 0.29), Vector2(0.0, 0.31)]]]:
		ArbesPark._turned(q, c[0], Vector3(c[1], 0.74, c[2]), c[3], 8)
	p.st.append_from(q.st.commit(), 0, Transform3D(Basis(), Vector3(0, f, z0)))
	# Two white screens with their backs to the window.
	for z in [-24.05, -23.4]:
		p.rect(white, x0 + 0.25, x0 + 0.29, f + 0.88, f + 1.24, float(z) - 0.27, float(z) + 0.27, true)
		p.rect(white.darkened(0.2), x0 + 0.24, x0 + 0.3, f + 0.74, f + 0.9, float(z) - 0.04, float(z) + 0.04, true)
	# The window: out through both walls, a white frame with a cross in it. Glass stops you, not your eyes.
	var hole := WINDOW
	var y0 := f + hole.position.y
	var y1 := f + hole.end.y
	var out := x0 - 0.56      # just past the court wall's face
	p.rect(white, out, x0 + 0.1, y0 - 0.05, y0, hole.position.x - 0.06, hole.end.x + 0.06, true)
	p.rect(white, out, x0 + 0.02, y1, y1 + 0.05, hole.position.x - 0.06, hole.end.x + 0.06, true)
	for z in [hole.position.x - 0.05, hole.end.x]:
		p.rect(white, out, x0 + 0.02, y0, y1, z, float(z) + 0.05, true)
	var mid := hole.get_center().x
	p.rect(white, x0 - 0.3, x0 - 0.24, y0, y1, mid - 0.04, mid + 0.04, true)
	p.rect(white, x0 - 0.3, x0 - 0.24, y0 + 1.1, y0 + 1.17, hole.position.x, hole.end.x, true)
	SchoolHall._box(body, x0 - 0.3, x0 - 0.24, y0, y1, hole.position.x, hole.end.x)
	SchoolHall._radiator(p, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, f, mid)))
	# An aeroplane between the window and the corner.
	var frame := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(x0, f + 1.95, -23.4))
	SchoolHall._picture(p, frame, 0.9, 0.6, black, Color(0.5, 0.53, 0.57))
	for w in [[0.62, 0.05], [0.1, 0.29]]:
		SchoolHall._picture(p, frame.translated_local(Vector3(0, 0, 0.012)), w[0], w[1], Color(0.2, 0.22, 0.25), Color(0.2, 0.22, 0.25))
	FurnitureKit.place(body, "loungeSofa", Vector3(12.0, f, z0 + 0.5), Vector3(1.85, 0.94, 0.9), 0.0, {"fabric": ItemModels.mat("it_couch", Color(0.16, 0.18, 0.24), false, 0.95), "wood": ItemModels.mat("it_leg", black, false)})
	SchoolHall._box(body, 11.1, 12.9, f, f + 0.46, z0 + 0.05, z0 + 0.93)
	_it_left(p, body, f, beech, black)
	# The chair at the other desk belongs to a denim jacket. Boxes by the door.
	var cloth := ItemModels.mat("it_chair", Color(0.07, 0.07, 0.08), false, 0.9)
	for c in [[Vector3(11.55, f, -21.25), PI * 0.12]]:
		FurnitureKit.place(body, "chairDesk", c[0], Vector3(0.62, 1.05, 0.62), c[1], {"fabric": cloth, "metal": cloth, "wood": cloth})
	SchoolHall._box(body, 11.3, 11.8, f, f + 0.9, -21.5, -21.0)
	p.rect(Color(0.17, 0.23, 0.32), 11.32, 11.78, f + 0.62, f + 1.08, -21.56, -21.46, true)
	for c in [[12.6, 13.0, 0.0, 0.38, -20.65, -20.25], [12.63, 12.97, 0.38, 0.62, -20.62, -20.28]]:
		_solid(p, body, Color(0.55, 0.41, 0.26), c[0], c[1], f + float(c[2]), f + float(c[3]), c[4], c[5])
	# Shelves of hardware nobody is allowed to have.
	var z1 := ROOM.end.y
	for y in [0.35, 0.72, 1.09, 1.5, 1.88]:
		p.rect(Color(0.36, 0.37, 0.39), 8.2, 9.7, f + float(y), f + float(y) + 0.03, z1 - 0.42, z1, true)
	for x in [8.2, 9.66]:
		p.rect(Color(0.28, 0.29, 0.31), x, float(x) + 0.04, f, f + 2.0, z1 - 0.42, z1, true)
	SchoolHall._box(body, 8.2, 9.7, f, f + 2.0, z1 - 0.42, z1)
	for i in 16:
		var x := 8.28 + (i % 4) * 0.34
		var y: float = f + [0.38, 0.75, 1.53, 1.91][i / 4]
		p.rect([Color(0.13, 0.14, 0.16), Color(0.42, 0.31, 0.2), Color(0.3, 0.33, 0.38)][(i * 5) % 3], x, x + 0.28, y, y + 0.07 + 0.05 * ((i * 7) % 3), z1 - 0.38, z1 - 0.08, true)


## The desk on IT's left: x along the wall away from the door, y up, z out of the wall.
static func _it_left(p: ArbesStreets.Paint, body: StaticBody3D, f: float, beech: Color, black: Color) -> void:
	var paper := Color(0.86, 0.86, 0.84)
	SchoolHall._box(body, 9.85, 12.5, f, f + 0.74, ROOM.end.y - 0.65, ROOM.end.y)
	var q := ArbesStreets.Paint.new()
	var a := 0.55      # from the door's wall
	var b := 3.2
	q.rect(beech, a, b, 0.7, 0.74, 0.0, 0.65, true)
	for x in [a, 1.9, b - 0.04]:
		q.rect(beech.darkened(0.12), x, float(x) + 0.04, 0.0, 0.7, 0.0, 0.6, true)
	# Three monitors that are on: a terminal, a rack going red, the cameras.
	for m in 3:
		var x := 0.7 + m * 0.62
		q.rect(black, x, x + 0.58, 0.88, 1.24, 0.14, 0.18, true)
		q.rect(black, x + 0.25, x + 0.33, 0.74, 0.9, 0.1, 0.14, true)
		q.rect(black, x + 0.16, x + 0.42, 0.74, 0.755, 0.08, 0.28, true)
		q.rect([Color(0.01, 0.03, 0.02, 0.0), Color(0.02, 0.03, 0.07, 0.0), Color(0.03, 0.035, 0.04, 0.0)][m], x + 0.02, x + 0.56, 0.9, 1.22, 0.14, 0.182)
		for i in 9:
			if m == 0:      # lines of green
				q.rect(Color(0.1, 0.55, 0.2, 0.0), x + 0.04, x + 0.12 + 0.05 * ((i * 5) % 7), 1.19 - i * 0.033, 1.2 - i * 0.033, 0.14, 0.184)
			elif m == 1:      # bars
				q.rect(Color(0.7, 0.1, 0.08, 0.0) if i % 4 == 3 else Color(0.1, 0.4, 0.6, 0.0), x + 0.05 + i * 0.055, x + 0.09 + i * 0.055, 0.92, 0.98 + 0.03 * ((i * 5) % 7), 0.14, 0.184)
			elif i < 4:      # four corridors with nobody in them
				var u := Vector2(x + 0.035 + 0.265 * (i % 2), 0.915 + 0.155 * (i / 2))
				q.rect(Color(0.12, 0.15, 0.15, 0.0), u.x, u.x + 0.245, u.y, u.y + 0.14, 0.14, 0.184)
				q.rect(Color(0.3, 0.33, 0.3, 0.0), u.x + 0.09, u.x + 0.155, u.y + 0.04, u.y + 0.1, 0.14, 0.186)
	for x in [0.85, 1.75]:
		q.rect(black, x, float(x) + 0.42, 0.74, 0.765, 0.36, 0.5, true)      # keyboards
		q.rect(black, float(x) + 0.48, float(x) + 0.54, 0.74, 0.77, 0.4, 0.5, true)
	# A laptop, a pile of switches with their lights on, a coil of cable, a mug.
	q.rect(Color(0.3, 0.31, 0.33), 2.62, 2.94, 0.74, 0.76, 0.3, 0.52, true)
	q.poly(Color(0.3, 0.31, 0.33), PackedVector2Array([Vector2(2.62, 0.76), Vector2(2.94, 0.76), Vector2(2.94, 0.97), Vector2(2.62, 0.97)]), 0.28, 0.3, true)
	q.rect(Color(0.25, 0.45, 0.7, 0.0), 2.64, 2.92, 0.78, 0.95, 0.28, 0.302)
	for i in 4:
		q.rect(Color(0.12, 0.14, 0.18).lightened(0.05 * (i % 2)), 2.6, 3.05, 0.74 + i * 0.05, 0.785 + i * 0.05, 0.03, 0.24, true)
		for k in 8:
			q.rect(Color(0.15, 0.9, 0.35, 0.0) if (i + k) % 3 else Color(1.0, 0.55, 0.1, 0.0), 2.65 + k * 0.045, 2.665 + k * 0.045, 0.76 + i * 0.05, 0.767 + i * 0.05, 0.03, 0.243)
	ArbesPark._turned(q, Color(0.15, 0.3, 0.6), Vector3(3.08, 0.74, 0.48), [Vector2(0.09, 0.0), Vector2(0.11, 0.03), Vector2(0.09, 0.07), Vector2(0.04, 0.05)], 10)
	ArbesPark._turned(q, Color(0.6, 0.12, 0.1), Vector3(2.42, 0.74, 0.5), [Vector2(0.04, 0.0), Vector2(0.042, 0.1), Vector2(0.0, 0.09)], 8)
	for i in 5:
		q.rect([paper, Color(0.85, 0.75, 0.2)][i % 2], 1.36 + i * 0.05, 1.5 + i * 0.05, 0.74, 0.743 + i * 0.001, 0.35 + 0.03 * (i % 3), 0.56 + 0.03 * (i % 3), true)
	# Under it two computers, one with its side off.
	for x in [0.75, 2.2]:
		q.rect(Color(0.07, 0.07, 0.08), x, float(x) + 0.2, 0.02, 0.46, 0.08, 0.52, true)
		q.rect(Color(0.3, 0.7, 1.0, 0.0), float(x) + 0.09, float(x) + 0.11, 0.36, 0.38, 0.5, 0.523)
	q.rect(Color(0.1, 0.32, 0.16), 2.4, 2.404, 0.08, 0.4, 0.12, 0.46, true)
	# On the wall: little blue drawers full of screws, a patch panel with its spaghetti, a clock-in list.
	q.rect(Color(0.07, 0.1, 0.32), 0.7, 1.35, 1.4, 2.2, 0.0, 0.16, true)
	for i in 30:
		var at := Vector2(0.73 + 0.12 * (i % 5), 1.43 + 0.125 * (i / 5))
		q.rect(Color(0.5, 0.52, 0.56).darkened(0.1 * ((i * 7) % 4)), at.x, at.x + 0.1, at.y, at.y + 0.1, 0.0, 0.164)
	q.rect(black, 1.65, 2.55, 1.62, 1.95, 0.0, 0.1, true)
	for i in 22:
		var at := Vector2(1.7 + 0.075 * (i % 11), 1.7 + 0.13 * (i / 11))
		var col: Color = [Color(0.1, 0.25, 0.6), Color(0.65, 0.6, 0.1), Color(0.55, 0.1, 0.1), Color(0.6, 0.6, 0.58)][(i * 5) % 4]
		var down := 0.16 + 0.05 * ((i * 7) % 5)
		q.rect(Color(0.4, 0.42, 0.45), at.x, at.x + 0.04, at.y, at.y + 0.04, 0.0, 0.102)
		q.poly(col, PackedVector2Array([at + Vector2(0.015, 0.02), at + Vector2(0.027, 0.02), at + Vector2(0.077, -down), at + Vector2(0.065, -down)]), 0.0, 0.106 + 0.002 * (i % 3))
	q.rect(paper, 2.8, 3.02, 1.5, 1.82, 0.0, 0.01)
	for i in 7:
		q.rect(Color(0.3, 0.3, 0.34), 2.83, 2.99 - 0.02 * (i % 3), 1.76 - i * 0.035, 1.765 - i * 0.035, 0.0, 0.012)
	p.st.append_from(q.st.commit(), 0, Transform3D(Basis(Vector3.UP, PI), Vector3(ROOM.end.x, f, ROOM.end.y)))


## A screen with the game on it: neon rings, blocks coming at you, a white sword.
static func _neon(q: ArbesStreets.Paint, black: Color, at: Vector2, w: float, h: float) -> void:
	q.rect(black, at.x, at.x + w, at.y, at.y + h, 0.0, 0.06, true)
	q.rect(Color(0.1, 0.03, 0.3, 0.0), at.x + 0.02 * w, at.x + 0.98 * w, at.y + 0.03 * h, at.y + 0.97 * h, 0.0, 0.064)
	for ring in [[0.27, Color(0.75, 0.15, 0.8, 0.0)], [0.21, Color(0.1, 0.03, 0.3, 0.0)], [0.15, Color(0.3, 0.35, 1.0, 0.0)], [0.1, Color(0.05, 0.02, 0.15, 0.0)]]:
		q.poly(ring[1], StreetFacade._disc(at.x + 0.3 * w, at.y + 0.57 * h, float(ring[0]) * h), 0.0, 0.065 + 0.01 * (0.3 - float(ring[0])))
	q.poly(Color(0.95, 0.97, 1.0, 0.0), Transform2D(0.0, Vector2(w, h), 0.0, at) * PackedVector2Array([Vector2(0.7, 0.08), Vector2(0.745, 0.08), Vector2(0.56, 0.68), Vector2(0.54, 0.68)]), 0.0, 0.069)
	for i in 14:
		var u := at + Vector2(0.07 + fmod(i * 0.385, 0.85), 0.1 + fmod(i * 0.366, 0.8)) * Vector2(w, h)
		q.rect([Color(0.9, 0.2, 0.35, 0.0), Color(0.3, 0.7, 1.0, 0.0)][i % 2], u.x, u.x + 0.025 * w, u.y, u.y + 0.045 * h, 0.0, 0.069)


## The server room on fire: flames over the racks, smoke, a light that jumps,
## the crackle, and the school's alarm going off through every floor.
static func burn(holder: Node3D) -> Node3D:
	var fire := Node3D.new()
	fire.name = "SchoolFire"
	fire.transform = room_at(0)
	holder.add_child(fire)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.015, 0.013, 0.012)
	var racks := ROOM.position.y + 2.32      # their middle
	ItemModels.box(fire, Vector3(0.74, 2.04, 4.05), Vector3(ROOM.position.x + 0.42, FLOOR + 1.02, racks), black)
	for i in 5:
		_plume(fire, Vector3(ROOM.position.x + 0.95, FLOOR + 0.35 + 0.55 * (i % 3), ROOM.position.y + 0.65 + i * 0.8), 20, 0.9, 0.7, Color(0.62, 0.13, 0.01), true)
	_plume(fire, Vector3(ROOM.position.x + 1.3, FLOOR + 2.3, racks), 24, 4.0, 1.5, Color(0.05, 0.045, 0.045), false)
	var glow := OmniLight3D.new()
	glow.set_script(preload("res://scripts/flicker_light.gd"))
	glow.position = Vector3(ROOM.position.x + 1.5, FLOOR + 1.3, racks)
	glow.light_color = Color(1.0, 0.48, 0.16)
	glow.omni_range = 8.5
	glow.set("base_energy", 3.0)
	glow.set("amplitude", 0.35)
	glow.set("speed", 6.0)
	fire.add_child(glow)
	var ga := preload("res://scripts/game_audio.gd")      # by path: tools compile this before the autoloads exist
	for a in [[ga.fire_loop(), glow.position, 3.0, 14.0, 2.0], [ga.alarm_loop(), room_at(0).affine_inverse() * Vector3(SchoolHall.MOSAIC.x, FLOOR + 6.0, SchoolHall.MOSAIC.y), -12.0, 45.0, 14.0]]:
		var sound := AudioStreamPlayer3D.new()
		sound.stream = a[0]
		sound.position = a[1]
		sound.volume_db = a[2]
		sound.max_distance = a[3]
		sound.unit_size = a[4]
		sound.bus = "SFX"
		sound.autoplay = true
		fire.add_child(sound)
	return fire


static func _plume(parent: Node3D, at: Vector3, amount: int, life: float, size: float, col: Color, flame: bool) -> void:
	var g := GPUParticles3D.new()
	g.amount = amount
	g.lifetime = life
	g.preprocess = life
	g.position = at
	g.visibility_aabb = AABB(Vector3(-2, -1, -3), Vector3(5, 4, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.12, 0.25, 0.35) if flame else Vector3(0.9, 0.1, 2.2)
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.9 if flame else 0.05
	pm.initial_velocity_max = 1.5 if flame else 0.15
	pm.gravity = Vector3.ZERO
	pm.angle_max = 360.0
	pm.scale_min = 0.6
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0 if flame else 0.5))
	shrink.add_point(Vector2(1, 0.15 if flame else 1.0))
	var ct := CurveTexture.new()
	ct.curve = shrink
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, Color(col.lightened(0.15), 0.0))
	grad.set_color(1, Color(col.darkened(0.6), 0.0))
	grad.add_point(0.12, Color(col.lightened(0.04), 0.7))
	grad.add_point(0.6, Color(col, 0.5))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	g.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/fx/puff.png")
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if flame else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	quad.material = m
	g.draw_pass_1 = quad
	parent.add_child(g)


# --- Doors ------------------------------------------------------------------------

## Two leaves in an opening `w` wide; `at` is the middle of its sill, +z the
## side you look at them from. `leaf` draws one: x from the hinge (0) to the
## lock side, handed +1 (left) or -1 (right). They swing by the given yaws.
static func _double(parent: Node3D, id: String, at: Transform3D, w: float, h: float, leaf: Callable, yaw_l: float, yaw_r: float) -> Door:
	var door := Door.new()
	door.name = id.to_pascal_case()
	door.set_meta("no_batch", true)
	parent.add_child(door)
	door.transform = at
	door.story_id = id
	var hinges: Array[Node3D] = []
	for s in [1.0, -1.0]:
		var hinge := Node3D.new()
		hinge.name = "LeftHinge" if s > 0.0 else "RightHinge"
		hinge.position.x = -s * w * 0.5
		door.add_child(hinge)
		leaf.call(hinge, w * 0.5 - 0.005, h, s)
		var body := StaticBody3D.new()
		body.set_meta("material_id", "door_wood")
		hinge.add_child(body)
		ArbesStreets._shape(body, Vector3(w * 0.5, h, 0.08), Transform3D(Basis(), Vector3(s * w * 0.25, h * 0.5, 0)))
		hinges.append(hinge)
	door.setup(hinges[0], hinges[1], deg_to_rad(yaw_l), deg_to_rad(yaw_r))
	return door


## A panelled wooden leaf: [y from, y to] of each raised panel, 0..1.
static func _panelled(foot_y: float, layers: int, col: Color, panels: Array, panes := []) -> Callable:
	return func (hinge: Node3D, w: float, h: float, s: float) -> void:
		var p := ArbesStreets.Paint.new()
		var bar := func (c: Color, a: float, b: float, y0: float, y1: float, d: float) -> void:
			p.rect(c, minf(a * s, b * s), maxf(a * s, b * s), y0, y1, -d, d, true)
		bar.call(col, 0.0, w, 0.0, h, 0.04)
		for q in panels:
			bar.call(col.darkened(0.35), 0.13 * w, 0.87 * w, float(q[0]) * h, float(q[1]) * h, 0.045)
			bar.call(col.lightened(0.08), 0.19 * w, 0.81 * w, float(q[0]) * h + 0.05 * w, float(q[1]) * h - 0.05 * w, 0.06)
		for q in panes:
			bar.call(ArbesStreets.GLASS, 0.2 * w, 0.8 * w, float(q[0]) * h, float(q[1]) * h, 0.045)
		bar.call(Color(0.6, 0.55, 0.42), w - 0.1, w - 0.05, 1.0, 1.16, 0.075)
		ArbesStreets._place(hinge, "Leaf", p.st.commit(), foot_y, 0.2, layers)


static func _doors(holder: Node3D, foot_y: float, layers: int) -> void:
	# Off the court, into the corridor.
	var back := _double(holder, "school_back", Transform3D(Basis(Vector3.UP, PI), Vector3(SchoolCourt.DOOR_X, FLOOR, SchoolCourt.DOOR_Z)),
		SchoolCourt.DOOR_W, SchoolCourt.DOOR_H, _panelled(foot_y, layers, Color(0.8, 0.78, 0.72), [[0.06, 0.4]], [[0.45, 0.93]]), 95.0, -95.0)
	back.set_locked_state(true, "sspš. the back door. it says 'pull'. it lies.")
	# The front door wears the facade's own painting, on both sides.
	var painted := func (hinge: Node3D, w: float, h: float, s: float) -> void:
		var atlas := ArbesStreets.Atlas.new()
		var half := ArbesStreets.DOOR_HALF / 4.6
		var top := h * ArbesStreets.SCHOOL_TOP / ArbesStreets.EAVES / 4.7
		var sub := Rect2(0.5 - half if s > 0.0 else 0.5, 0, half, top)
		var x0 := 0.0 if s > 0.0 else -w
		atlas.part("door", sub, x0, x0 + w, 0.0, h, 0.04)
		atlas.xf = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
		atlas.part("door", sub, -x0 - w, -x0, 0.0, h, 0.04)
		ArbesStreets._place(hinge, "LeafAtlas", atlas.st.commit(), foot_y, 0.1, layers)
	# At the top of the steps, the glazed doors into the hall.
	var glass := func (hinge: Node3D, w: float, _h: float, s: float) -> void:
		ArbesStreets._place(hinge, "Leaf", SchoolHall.glazed(minf(0.0, s * w), maxf(0.0, s * w), SchoolHall.OAK, Color(0.45, 0.36, 0.3)).st.commit(), foot_y, 0.2, layers)
	_double(holder, "school_glass", Transform3D(Basis(), Vector3(LOBBY.get_center().x, FLOOR, LOBBY.position.y + 0.08)), 1.64, 2.3, glass, -92.0, 92.0)
	for d in [["school_servers", 0, FLOOR, "SERVERS"], ["school_it", IT, it_floor(), "IT"]]:
		var z := (ROOM_DOOR.x + ROOM_DOOR.y) * 0.5
		var turned := Basis(Vector3.UP, PI * 0.5)
		_double(holder, d[0], room_at(d[1]) * Transform3D(turned, Vector3(ROOM.end.x, d[2], z)), ROOM_DOOR.y - ROOM_DOOR.x, ROOM_DOOR_H,
			_panelled(foot_y, layers, Color(0.78, 0.75, 0.66), [[0.07, 0.4], [0.47, 0.93]]), 168.0, -168.0)      # flat to the wall: the rooms are narrow
		SchoolHall._label(holder, d[3], room_at(d[1]) * Transform3D(turned, Vector3(ROOM_WALL + 0.02, float(d[2]) + 2.42, z)), 0.0034, layers)
	var bay := ArbesStreets.SCHOOL_A.distance_to(ArbesStreets.SCHOOL_B) / ArbesStreets.SCHOOL_BAYS
	var front := _double(holder, "school_front", Transform3D(Basis(), Vector3(bay * (ArbesStreets.DOOR_BAY + 0.5), 0.04, -0.02)),
		ArbesStreets.DOOR_HALF * 2.0, ArbesStreets.DOOR_TOP - 0.05, painted, 95.0, -95.0)
	front.set_locked_state(true, "sspš. bolted from the inside.")


## The yellow archway next to the green corner house: brown carved doors, a
## glazed arch over them, the sign on its bracket.
static func _next_zone(holder: Node3D, foot_y: float, layers: int) -> void:
	var bay := ArbesStreets.SCHOOL_A.distance_to(ArbesStreets.SCHOOL_B) / ArbesStreets.SCHOOL_BAYS
	var mid := bay * (ArbesStreets.GATE_BAY + 0.5)
	var w := 3.3
	var h := 3.0
	var z := -0.1
	_double(holder, "next_zone", Transform3D(Basis(), Vector3(mid, 0.03, z)), w, h,
		_panelled(foot_y, layers, BROWN, [[0.03, 0.09], [0.12, 0.27], [0.32, 0.66], [0.75, 0.96]]), 95.0, -95.0)
	var p := ArbesStreets.Paint.new()
	var trim := BROWN.lightened(0.12)
	p.rect(trim, mid - w * 0.5, mid + w * 0.5, h + 0.04, h + 0.3, z - 0.1, z + 0.12, true)
	p.rect(trim.lightened(0.08), mid - w * 0.5, mid + w * 0.5, h + 0.24, h + 0.34, z - 0.1, z + 0.2, true)
	var grow := ArbesStreets.EAVES / ArbesStreets.SCHOOL_TOP      # the arch as _school stretches it
	var spring := 2.5 * grow
	var rise := 1.15 * grow
	var arch := func (r: float) -> PackedVector2Array:
		var pts := StreetFacade._arc(mid, spring, w * 0.5 - r, rise - r, 12)
		pts.append(Vector2(mid - w * 0.5 + r, h + 0.1))
		pts.append(Vector2(mid + w * 0.5 - r, h + 0.1))
		return pts
	p.poly(trim, arch.call(0.0), z - 0.04, z + 0.02, true)
	p.poly(ArbesStreets.GLASS.lightened(0.12), arch.call(0.12), z - 0.05, z + 0.03, true)
	p.rect(trim, mid - 0.09, mid + 0.09, h + 0.3, spring + rise - 0.05, z - 0.07, z + 0.07, true)
	# The sign, square to the wall: a black board with a gold grid.
	var sx := mid - w * 0.5 - 0.62
	var s0 := Vector3(sx, 2.35, 0.42)
	p.rect(Color(0.03, 0.03, 0.035), sx - 0.04, sx + 0.04, s0.y, s0.y + 0.95, s0.z, s0.z + 0.95, true)
	for k in 7:
		var at := 0.07 + k * 0.13
		for face in [-0.047, 0.047]:
			p.rect(Color(0.72, 0.6, 0.32), sx + face - 0.002, sx + face + 0.002, s0.y, s0.y + 0.95, s0.z + at, s0.z + at + 0.014, true)
			p.rect(Color(0.72, 0.6, 0.32), sx + face - 0.002, sx + face + 0.002, s0.y + at, s0.y + at + 0.014, s0.z, s0.z + 0.95, true)
	for y in [s0.y + 0.03, s0.y + 0.86]:
		p.rect(Color(0.08, 0.08, 0.09), sx - 0.03, sx + 0.03, y, float(y) + 0.06, 0.1, s0.z, true)
	for side in [-1.0, 1.0]:
		p.rect(Color(0.03, 0.03, 0.035), minf(sx, sx + side * 0.052), maxf(sx, sx + side * 0.052), s0.y + 0.27, s0.y + 0.69, s0.z + 0.2, s0.z + 0.75, true)
		var l := Label3D.new()
		l.text = "NEXT\nZONE"
		l.font = load("res://assets/fonts/GeistPixel-Square.ttf")
		l.font_size = 64
		l.pixel_size = 0.0031
		l.line_spacing = -10.0
		l.outline_size = 0
		l.modulate = Color(0.56, 0.58, 1.0)
		l.double_sided = false
		l.layers = layers
		l.position = Vector3(sx + side * 0.056, s0.y + 0.48, s0.z + 0.475)
		l.rotation.y = side * PI * 0.5
		holder.add_child(l)
	ArbesStreets._place(holder, "NextZone", p.st.commit(), foot_y, 0.15, layers)
	# A little light, so the doorway finds you and not the other way round.
	var glow := OmniLight3D.new()
	glow.position = Vector3(mid - 0.4, 3.0, 1.6)
	glow.light_color = Color(1.0, 0.8, 0.55)
	glow.light_energy = 0.9
	glow.omni_range = 5.5
	holder.add_child(glow)
