class_name RoomFurnish
extends RefCounted
## Fills rooms with real furniture (FurnitureKit) so they stop reading as empty
## boxes: shelves, armchair + lamp corners, TV stands, coat racks, rugs and
## coffee tables in living rooms; a counter run, fridge and table in kitchens;
## toilet / sink / mirror in bathrooms. Every piece backs onto a wall, keeps
## clear of doors (and windows, if tall) and of everything already standing,
## and gets a box collider so later passes avoid it too.

const SHADER := preload("res://shaders/ps1_snap.gdshader")
const WALL_IN := 0.1
## The room rect runs through wall centres; the plaster face is this far in.
const WALL_FACE := 0.095

# name: [size (w, h, d), tall]
const ITEMS := {
	"bookcaseOpen": [Vector3(0.9, 1.9, 0.34), true],
	"bookcaseClosedDoors": [Vector3(0.9, 1.95, 0.42), true],
	"bookcaseOpenLow": [Vector3(0.95, 0.85, 0.34), false],
	"sideTableDrawers": [Vector3(0.55, 0.62, 0.42), false],
	"cabinetTelevision": [Vector3(1.25, 0.5, 0.45), false],
	"loungeChair": [Vector3(0.85, 0.85, 0.82), false],
	"lampSquareFloor": [Vector3(0.32, 1.6, 0.32), true],
	"lampRoundFloor": [Vector3(0.36, 1.55, 0.36), true],
	"pottedPlant": [Vector3(0.48, 1.05, 0.48), false],
	"coatRackStanding": [Vector3(0.5, 1.8, 0.5), true],
	"trashcan": [Vector3(0.3, 0.46, 0.3), false],
	"cardboardBoxClosed": [Vector3(0.55, 0.42, 0.42), false],
	"cardboardBoxOpen": [Vector3(0.5, 0.38, 0.4), false],
	"kitchenFridgeLarge": [Vector3(0.82, 1.85, 0.7), true],
	"kitchenCabinet": [Vector3(0.6, 0.9, 0.62), false],
	"kitchenSink": [Vector3(0.6, 0.9, 0.62), false],
	"kitchenStove": [Vector3(0.6, 0.9, 0.62), false],
	"kitchenCabinetDrawer": [Vector3(0.6, 0.9, 0.62), false],
	"toilet": [Vector3(0.42, 0.8, 0.68), false],
	"bathroomSink": [Vector3(0.58, 0.9, 0.46), false],
	"washer": [Vector3(0.6, 0.85, 0.6), false],
	"shower": [Vector3(0.95, 2.1, 0.95), true],
	"bench": [Vector3(1.2, 0.46, 0.4), false],
	"_file_tall": [Vector3(0.47, 1.32, 0.62), true],
	"_file_low": [Vector3(0.47, 0.72, 0.6), false],
	"_printer": [Vector3(0.8, 0.72, 0.55), false],
	"_cooler": [Vector3(0.36, 1.25, 0.36), true],
	"_chair_slot": [Vector3(0.62, 1.0, 0.62), false],
}

static var _mats := {}


static func furnish(ctx: Dictionary, room: Node3D) -> void:
	var mat_id := str(ctx["mat_id"])
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	if rect.size.x < 1.6 or rect.size.y < 1.6:
		return
	var st := {
		"ctx": ctx, "rng": rng, "rect": rect, "fy": float(ctx["floor_y"]),
		"blocks": FloorClutter._footprints(room, float(ctx["floor_y"])),
		"doors": _door_rects(rect, ctx["openings"], 1.15),
		"windows": _window_rects(rect, ctx["openings"]),
		"room": room,
	}
	match mat_id:
		"generic_room":
			_living(st)
		"kitchen":
			_kitchen(st)
		"bathroom":
			_bathroom(st)
		"corridor":
			_corridor(st)


# --- Room recipes -------------------------------------------------------------

static func _living(st: Dictionary) -> void:
	## It's an office building: filing cabinets, closed cupboards, a printer,
	## a water cooler, plants, coat racks, boxes and bins. No bookcases / TVs.
	var rng: RandomNumberGenerator = st["rng"]
	var rect: Rect2 = st["rect"]
	var area := rect.size.x * rect.size.y
	var steel := _office_steel(rng)
	# Coffee table in front of a couch (break-room corner).
	var couch := (st["room"] as Node).find_child("Couch*", true, false) as Node3D
	if couch and rng.randf() < 0.6:
		var fwd := couch.global_basis.z.normalized()
		_try_at(st, "tableCoffee", couch.global_position + fwd * 1.05,
			Vector3(1.0, 0.42, 0.55), couch.global_rotation.y, {"wood": _wood(rng)}, false)
	# Filing cabinets — the backbone of any office. Often a row of two or three.
	var n_files := 1 + int(area > 25.0) + int(area > 40.0)
	for i in n_files:
		var tall := rng.randf() < 0.6
		var row := 1 + (rng.randi() % 3)
		_filing_row(st, tall, row, steel)
	if rng.randf() < 0.7 and area > 16.0:      # a tiny office has no room for a wardrobe
		_wall_item(st, "bookcaseClosedDoors", {"wood": steel if rng.randf() < 0.5 else _wood(rng),
			"metal": _m("handle", Color(0.15, 0.15, 0.16), "", 0.4, 0.5)}, 1.0)
	if rng.randf() < 0.55:
		_printer_station(st, steel)
	if area > 30.0 and rng.randf() < 0.45:
		_water_cooler(st)
	if rng.randf() < 0.6:
		_corner_item(st, "pottedPlant", {"wood": _m("pot", Color(0.42, 0.27, 0.2), "", 0.8)})
	if rng.randf() < 0.5:
		_near_door(st, "coatRackStanding", {"wood": _wood(rng)})
	for i in rng.randi_range(1, 3):
		_box_stack(st)
	_wall_item(st, "trashcan", {}, 0.8)


static func _kitchen(st: Dictionary) -> void:
	var rng: RandomNumberGenerator = st["rng"]
	var front := _m("kitchen_front", Color(0.78, 0.76, 0.7), "", 0.55)
	var top := _m("kitchen_top", Color(0.2, 0.19, 0.18), "", 0.35)
	var mats := {"wood": front, "fabric": top, "metal": _m("steel", Color(0.55, 0.56, 0.57), "", 0.3, 0.6)}
	# Counter run on the first wall with a free stretch (the west one has no door or window).
	var run := ["kitchenFridgeLarge", "kitchenCabinet", "kitchenSink", "kitchenCabinetDrawer",
		"kitchenStove", "kitchenCabinet"]
	var lens := run.map(func(n): return (ITEMS[n][0] as Vector3).x)
	var total: float = lens.reduce(func(x, y): return x + y, 0.0)
	var placed := false
	for side: String in ["west", "east", "south", "north"]:
		var start := 0.2
		while not placed and start + total + 0.2 < _wall_len(st, side):
			var mids := []
			var acc := start
			for l: float in lens:
				mids.append(acc + l * 0.5)
				acc += l
			if range(run.size()).all(func(i): return _free(st, run[i], side, mids[i])):
				for i in run.size():
					var m2 := mats.duplicate()
					if i == 0:
						m2["wood"] = _m("fridge", Color(0.86, 0.86, 0.84), "", 0.3, 0.5)
					_place_on_wall(st, run[i], side, mids[i], m2)
				_kitchen_top(st, side, mids, front)
				placed = true
			start += 0.15
		if placed:
			break
	if not placed:
		_wall_item(st, "kitchenFridgeLarge", {"wood": _m("fridge", Color(0.86, 0.86, 0.84), "", 0.3, 0.5)}, 1.0)
	# Small table with chairs in the open middle.
	var rect: Rect2 = st["rect"]
	var c := Vector3(rect.get_center().x, st["fy"], rect.get_center().y)
	var wood := _wood(rng)
	if _try_at(st, "table", c, Vector3(1.2, 0.75, 0.8), 0.0, {"wood": wood}, true):
		for dx in [-0.42, 0.42]:
			for dz in [-0.62, 0.62]:
				if rng.randf() < 0.75:
					var yaw := 0.0 if dz < 0 else PI
					_try_at(st, "chair", c + Vector3(dx, 0, dz), Vector3(0.42, 0.9, 0.42),
						yaw + rng.randf_range(-0.3, 0.3), {"wood": wood}, false, true)
	_wall_item(st, "trashcan", {}, 0.9)


## Above the counters: wall cupboards with a warm strip light under them, a
## microwave, a kettle, mugs nobody washed.
static func _kitchen_top(st: Dictionary, side: String, mids: Array, front: Material) -> void:
	var f := _wall_frame(st, "kitchenCabinet", side, (float(mids[1]) + float(mids[-1])) * 0.5)
	var node := Node3D.new()
	node.position = f[0]
	node.rotation.y = f[1]
	(st["ctx"]["root"] as Node3D).add_child(node)
	var dark := _m("printer_dark", Color(0.12, 0.12, 0.13), "", 0.5, 0.3)
	var steel := _m("steel", Color(0.55, 0.56, 0.57), "", 0.3, 0.6)
	for i in 5:
		var x := (i - 2) * 0.6
		_part(node, Vector3(x, 1.8, -0.14), Vector3(0.59, 0.62, 0.32), front)
		_part(node, Vector3(x + 0.2, 1.58, 0.03), Vector3(0.02, 0.12, 0.02), dark)
	_part(node, Vector3(0, 1.475, -0.08), Vector3(1.6, 0.02, 0.06), _m("strip_light", Color(1.0, 0.86, 0.62), "", 0.9, 0.0, 1.6))
	_part(node, Vector3(1.2, 1.05, -0.1), Vector3(0.48, 0.28, 0.34), dark)
	_part(node, Vector3(1.14, 1.05, 0.075), Vector3(0.3, 0.2, 0.01), steel)
	_part(node, Vector3(-1.25, 1.0, -0.08), Vector3(0.15, 0.2, 0.15), steel)
	for i in 3:
		_part(node, Vector3(-0.95 + i * 0.13, 0.945, 0.05 * (i % 2)), Vector3(0.075, 0.09, 0.075),
			_m("mug_%d" % i, [Color(0.6, 0.2, 0.15), Color(0.8, 0.78, 0.7), Color(0.2, 0.3, 0.4)][i], "", 0.4, 0.4))
	_layer(node, st)
	var l := OmniLight3D.new()
	l.name = "KitchenLight"
	l.position = Vector3(0, 1.4, 0.25)
	l.light_color = Color(1.0, 0.78, 0.5)
	l.light_energy = 0.7
	l.omni_range = 3.4
	l.light_cull_mask = int(st["ctx"]["layer"])
	node.add_child(l)


static func _bathroom(st: Dictionary) -> void:
	var rng: RandomNumberGenerator = st["rng"]
	var porcelain := _m("porcelain", Color(0.9, 0.9, 0.88), "", 0.2, 0.6)
	var mats := {"wood": porcelain, "fabric": porcelain, "metal": _m("chrome", Color(0.6, 0.62, 0.64), "", 0.2, 0.8)}
	var room_name := str((st["room"] as Node).name)
	if room_name == "shower":
		_corner_item(st, "shower", {"wood": porcelain, "fabric": porcelain,
			"glass": _m("shower_glass", Color(0.3, 0.36, 0.38), "", 0.1, 0.8)})
		_wall_item(st, "washer", {"wood": porcelain, "fabric": porcelain}, 0.7)
	else:
		_wall_item(st, "toilet", mats, 1.0, true)
	var sink := _wall_item(st, "bathroomSink", mats, 1.0)
	if sink:
		# Mirror above the sink.
		var mirror := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.5, 0.65)
		mirror.mesh = q
		mirror.position = Vector3(0, 1.55, -0.21)
		mirror.material_override = _m("mirror", Color(0.55, 0.6, 0.62), "", 0.04, 1.0)
		sink.add_child(mirror)
		_layer(sink, st)
	if rng.randf() < 0.6:
		_wall_item(st, "trashcan", {}, 1.0)


static func _corridor(st: Dictionary) -> void:
	## Office corridors collect junk too: boxes waiting for months, a dead
	## office chair, spare filing cabinets, bins, a plant.
	var rng: RandomNumberGenerator = st["rng"]
	var rect: Rect2 = st["rect"]
	if minf(rect.size.x, rect.size.y) < 1.5:
		return
	var length := maxf(rect.size.x, rect.size.y)
	var n := clampi(int(length / 5.0), 1, 6)
	for i in n:
		var r := rng.randf()
		if r < 0.4:
			_box_stack(st)
		elif r < 0.55:
			_filing_row(st, rng.randf() < 0.5, 1, _office_steel(rng))
		elif r < 0.7:
			_wall_item(st, "trashcan", {}, 1.0)
		elif r < 0.82:
			_corner_item(st, "pottedPlant", {"wood": _m("pot", Color(0.42, 0.27, 0.2), "", 0.8)})
		else:
			# Abandoned office chair, skewed off the wall.
			var c := _wall_item(st, "_chair_slot", {}, 1.0)
			if c:
				c.queue_free()
	if rng.randf() < 0.3:
		_near_door(st, "coatRackStanding", {"wood": _wood(rng)})


# --- Placement ----------------------------------------------------------------

static func _wall_len(st: Dictionary, side: String) -> float:
	var rect: Rect2 = st["rect"]
	return rect.size.x if side in ["north", "south"] else rect.size.y


static func _wall_frame(st: Dictionary, n: String, side: String, along: float) -> Array:
	## -> [centre (world), yaw, footprint rect]; `along` from the wall's start.
	var rect: Rect2 = st["rect"]
	var sz: Vector3 = ITEMS[n][0]
	var half_d := sz.z * 0.5 + WALL_IN
	var c := Vector2.ZERO
	var yaw := 0.0
	match side:
		"north":
			c = Vector2(rect.position.x + along, rect.position.y + half_d)
			yaw = 0.0
		"south":
			c = Vector2(rect.position.x + along, rect.end.y - half_d)
			yaw = PI
		"west":
			c = Vector2(rect.position.x + half_d, rect.position.y + along)
			yaw = PI * 0.5
		"east":
			c = Vector2(rect.end.x - half_d, rect.position.y + along)
			yaw = -PI * 0.5
	var ext := Vector2(sz.x, sz.z) if side in ["north", "south"] else Vector2(sz.z, sz.x)
	return [Vector3(c.x, st["fy"], c.y), yaw, Rect2(c - ext * 0.5, ext)]


static func _free(st: Dictionary, n: String, side: String, along: float) -> bool:
	var f := _wall_frame(st, n, side, along)
	var r: Rect2 = f[2]
	var rect: Rect2 = st["rect"]
	if not rect.grow(-0.02).encloses(r):
		return false
	for b in st["blocks"]:
		if (b as Rect2).intersects(r):
			return false
	for d in st["doors"]:
		if (d as Rect2).intersects(r):
			return false
	if bool(ITEMS[n][1]) or n.begins_with("kitchen") or n == "bathroomSink":
		for w in st["windows"]:
			if (w as Rect2).intersects(r):
				return false
	return true


static func _place_on_wall(st: Dictionary, n: String, side: String, along: float, mats: Dictionary) -> Node3D:
	var f := _wall_frame(st, n, side, along)
	return _spawn(st, n, f[0], f[1], mats, f[2])


static func _wall_item(st: Dictionary, n: String, mats: Dictionary, chance: float,
		short_wall := false) -> Node3D:
	var rng: RandomNumberGenerator = st["rng"]
	if rng.randf() > chance:
		return null
	var sz: Vector3 = ITEMS[n][0]
	var sides := ["north", "south", "east", "west"]
	for attempt in 24:
		var side: String = sides[rng.randi() % 4]
		var L := _wall_len(st, side)
		if short_wall and L > minf(_wall_len(st, "north"), _wall_len(st, "east")) + 0.01:
			if attempt < 12:
				continue
		if L < sz.x + 0.3:
			continue
		var a := rng.randf_range(sz.x * 0.5 + 0.12, L - sz.x * 0.5 - 0.12)
		if _free(st, n, side, a):
			return _place_on_wall(st, n, side, a, mats)
	return null


static func _corner_item(st: Dictionary, n: String, mats: Dictionary) -> Node3D:
	var rng: RandomNumberGenerator = st["rng"]
	var sz: Vector3 = ITEMS[n][0]
	var opts := []
	for side in ["north", "south", "east", "west"]:
		var L := _wall_len(st, side)
		opts.append([side, sz.x * 0.5 + 0.08])
		opts.append([side, L - sz.x * 0.5 - 0.08])
	opts.shuffle()
	for o in opts:
		if _free(st, n, o[0], o[1]):
			var node := _place_on_wall(st, n, o[0], o[1], mats)
			# Turn corner pieces a little towards the room.
			if node and n == "loungeChair":
				node.rotation.y += deg_to_rad(rng.randf_range(15.0, 35.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
			return node
	return null


static func _near_door(st: Dictionary, n: String, mats: Dictionary) -> Node3D:
	## Just beside a door, on the door wall.
	var ops: Dictionary = st["ctx"]["openings"]
	var rect: Rect2 = st["rect"]
	var sz: Vector3 = ITEMS[n][0]
	for side in ops:
		for op in ops[side]:
			if str(op.get("type", "")) == "window":
				continue
			var base := rect.position.x if side in ["north", "south"] else rect.position.y
			for a in [float(op["along1"]) - base + sz.x * 0.5 + 0.35, float(op["along0"]) - base - sz.x * 0.5 - 0.35]:
				# Door zones block this spot by design; test against furniture only.
				var f := _wall_frame(st, n, str(side), a)
				var r: Rect2 = f[2]
				if not rect.grow(-0.02).encloses(r):
					continue
				var hit := false
				for b in st["blocks"]:
					if (b as Rect2).intersects(r):
						hit = true
						break
				if not hit:
					return _spawn(st, n, f[0], f[1], mats, r)
	return null


static func _try_at(st: Dictionary, n: String, pos: Vector3, size: Vector3, yaw: float,
		mats: Dictionary, solid: bool, ignore_blocks := false) -> Node3D:
	var ext := Vector2(absf(size.x * cos(yaw)) + absf(size.z * sin(yaw)),
		absf(size.x * sin(yaw)) + absf(size.z * cos(yaw)))
	var r := Rect2(Vector2(pos.x, pos.z) - ext * 0.5, ext)
	var rect: Rect2 = st["rect"]
	if not rect.grow(-0.05).encloses(r):
		return null
	if not ignore_blocks:
		for b in st["blocks"]:
			if (b as Rect2).intersects(r):
				return null
	for d in st["doors"]:
		if (d as Rect2).intersects(r):
			return null
	var node := FurnitureKit.place(st["ctx"]["root"], n, Vector3(pos.x, st["fy"], pos.z), size, yaw, _std_mats(st, mats))
	if node == null:
		return null
	_layer(node, st)
	(st["blocks"] as Array).append(r.grow(0.08))
	if solid:
		_collider(st, Vector3(pos.x, st["fy"] + size.y * 0.5, pos.z), size, yaw)
	return node


static func _spawn(st: Dictionary, n: String, pos: Vector3, yaw: float, mats: Dictionary, r: Rect2) -> Node3D:
	var sz: Vector3 = ITEMS[n][0]
	if n == "_chair_slot":
		var rng: RandomNumberGenerator = st["rng"]
		var ch := FurnitureKit.place(st["ctx"]["root"], "chairDesk", pos, Vector3(0.6, 0.98, 0.6),
			yaw + rng.randf_range(-2.4, 2.4), _std_mats(st, {"fabric": _m("chair_fab", Color(0.1, 0.1, 0.11), "", 0.8),
			"metal": _m("metal_dark", Color(0.09, 0.09, 0.1), "", 0.5)}))
		if ch:
			_layer(ch, st)
		(st["blocks"] as Array).append(r.grow(0.1))
		_collider(st, pos + Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.5), yaw)
		return null
	var node := FurnitureKit.place(st["ctx"]["root"], n, pos, sz, yaw, _std_mats(st, mats))
	if node == null:
		return null
	_layer(node, st)
	(st["blocks"] as Array).append(r.grow(0.1))
	_collider(st, pos + Vector3(0, sz.y * 0.5, 0), sz * Vector3(0.92, 1.0, 0.92), yaw)
	if n == "bookcaseOpen" or n == "bookcaseOpenLow":
		_books(node, sz, st)
	return node


static func _office_steel(rng: RandomNumberGenerator) -> Material:
	var cols := [Color(0.46, 0.48, 0.5), Color(0.68, 0.65, 0.57), Color(0.3, 0.31, 0.33), Color(0.62, 0.62, 0.6)]
	var c: Color = cols[rng.randi() % cols.size()]
	return _m("steel_%s" % c.to_html(false), c, "", 0.45, 0.45)


static func _filing_row(st: Dictionary, tall: bool, count: int, mat: Material) -> void:
	var rng: RandomNumberGenerator = st["rng"]
	var n := "_file_tall" if tall else "_file_low"
	var sz: Vector3 = ITEMS[n][0]
	var w := sz.x * count
	for attempt in 24:
		var side: String = ["north", "south", "east", "west"][rng.randi() % 4]
		var L := _wall_len(st, side)
		if L < w + 0.4:
			continue
		var a0 := rng.randf_range(0.15, L - w - 0.15)
		var ok := true
		for i in count:
			if not _free(st, n, side, a0 + sz.x * (float(i) + 0.5)):
				ok = false
				break
		if not ok:
			continue
		for i in count:
			var f := _wall_frame(st, n, side, a0 + sz.x * (float(i) + 0.5))
			var node := Node3D.new()
			node.position = f[0]
			node.rotation.y = f[1]
			(st["ctx"]["root"] as Node3D).add_child(node)
			filing_cabinet(node, sz, 4 if tall else 2, mat, _m("handle", Color(0.15, 0.15, 0.16), "", 0.4, 0.5))
			_layer(node, st)
			(st["blocks"] as Array).append((f[2] as Rect2).grow(0.06))
			_collider(st, (f[0] as Vector3) + Vector3(0, sz.y * 0.5, 0), sz * Vector3(0.95, 1, 0.95), f[1])
			# Odd drawer left open, papers on top.
			if rng.randf() < 0.35:
				_box(st["ctx"], (f[0] as Vector3) + Vector3(0, sz.y + 0.01, 0), Vector3(0.22, 0.02, 0.3),
					_m("paper", Color(0.86, 0.85, 0.8), "", 0.9), f[1] + rng.randf_range(-0.4, 0.4))
		return


## Low-poly steel filing cabinet: body, drawer fronts with gaps, bar handles and
## label slots. Front = local +Z, base at y = 0. Usable from LevelBuilder too.
static func filing_cabinet(parent: Node3D, size: Vector3, drawers: int, body: Material,
		handle: Material) -> void:
	var hw := size.x * 0.5
	var hd := size.z * 0.5
	_part(parent, Vector3(0, size.y * 0.5, -0.01), Vector3(size.x, size.y, size.z - 0.02), body)
	var plinth := 0.05
	var dh := (size.y - plinth - 0.03) / float(drawers)
	for i in drawers:
		var y := plinth + dh * (float(i) + 0.5)
		_part(parent, Vector3(0, y, hd - 0.005), Vector3(size.x - 0.03, dh - 0.018, 0.022), body)
		_part(parent, Vector3(0, y + dh * 0.12, hd + 0.022), Vector3(size.x * 0.42, 0.022, 0.03), handle)
		_part(parent, Vector3(0, y + dh * 0.32, hd + 0.008), Vector3(size.x * 0.22, 0.04, 0.006),
			_m("label", Color(0.82, 0.8, 0.72), "", 0.8))
	_part(parent, Vector3(0, plinth * 0.5, hd - 0.04), Vector3(size.x - 0.02, plinth, 0.02),
		_m("plinth", Color(0.08, 0.08, 0.09), "", 0.6))
	if hw < 0:
		pass


static func _part(parent: Node3D, c: Vector3, s: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	mi.mesh = b
	mi.material_override = m
	mi.position = c
	parent.add_child(mi)


static func _printer_station(st: Dictionary, steel: Material) -> void:
	## Low drawer unit with a beige office printer and a paper stack.
	var rng: RandomNumberGenerator = st["rng"]
	var n := "_printer"
	var sz: Vector3 = ITEMS[n][0]
	for attempt in 20:
		var side: String = ["north", "south", "east", "west"][rng.randi() % 4]
		var L := _wall_len(st, side)
		if L < sz.x + 0.4:
			continue
		var a := rng.randf_range(sz.x * 0.5 + 0.15, L - sz.x * 0.5 - 0.15)
		if not _free(st, n, side, a):
			continue
		var f := _wall_frame(st, n, side, a)
		var node := Node3D.new()
		node.position = f[0]
		node.rotation.y = f[1]
		(st["ctx"]["root"] as Node3D).add_child(node)
		filing_cabinet(node, sz, 2, steel, _m("handle", Color(0.15, 0.15, 0.16), "", 0.4, 0.5))
		var shell := _m("printer", Color(0.78, 0.76, 0.7), "", 0.5, 0.3)
		var dark := _m("printer_dark", Color(0.12, 0.12, 0.13), "", 0.5, 0.3)
		_part(node, Vector3(0, sz.y + 0.13, -0.02), Vector3(0.5, 0.26, 0.42), shell)
		_part(node, Vector3(0, sz.y + 0.27, -0.06), Vector3(0.46, 0.03, 0.3), dark)
		_part(node, Vector3(0, sz.y + 0.07, 0.21), Vector3(0.36, 0.015, 0.12), dark)
		_part(node, Vector3(0.16, sz.y + 0.2, 0.19), Vector3(0.1, 0.06, 0.02), dark)
		_part(node, Vector3(-0.08, sz.y + 0.085, 0.23), Vector3(0.24, 0.012, 0.16),
			_m("paper", Color(0.86, 0.85, 0.8), "", 0.9))
		_layer(node, st)
		(st["blocks"] as Array).append((f[2] as Rect2).grow(0.08))
		_collider(st, (f[0] as Vector3) + Vector3(0, sz.y * 0.5, 0), sz, f[1])
		return


static func _water_cooler(st: Dictionary) -> void:
	var rng: RandomNumberGenerator = st["rng"]
	var n := "_cooler"
	var sz: Vector3 = ITEMS[n][0]
	for attempt in 20:
		var side: String = ["north", "south", "east", "west"][rng.randi() % 4]
		var L := _wall_len(st, side)
		var a := rng.randf_range(0.4, L - 0.4)
		if not _free(st, n, side, a):
			continue
		var f := _wall_frame(st, n, side, a)
		var node := Node3D.new()
		node.position = f[0]
		node.rotation.y = f[1]
		(st["ctx"]["root"] as Node3D).add_child(node)
		var white := _m("cooler", Color(0.86, 0.85, 0.82), "", 0.4, 0.3)
		_part(node, Vector3(0, 0.45, 0), Vector3(0.32, 0.9, 0.32), white)
		_part(node, Vector3(0, 0.62, 0.17), Vector3(0.1, 0.06, 0.03), _m("tap", Color(0.2, 0.3, 0.6), "", 0.3, 0.5))
		var bottle := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.1
		cyl.bottom_radius = 0.14
		cyl.height = 0.38
		cyl.radial_segments = 10
		bottle.mesh = cyl
		bottle.position = Vector3(0, 1.08, 0)
		bottle.material_override = _m("bottle", Color(0.35, 0.5, 0.62), "", 0.1, 0.8)
		node.add_child(bottle)
		_layer(node, st)
		(st["blocks"] as Array).append((f[2] as Rect2).grow(0.08))
		_collider(st, (f[0] as Vector3) + Vector3(0, 0.6, 0), Vector3(0.34, 1.2, 0.34), f[1])
		return


static func _box_stack(st: Dictionary) -> void:
	var rng: RandomNumberGenerator = st["rng"]
	var card := {"wood": _m("cardboard", Color(0.56, 0.43, 0.29), "", 0.9),
		"fabric": _m("tape", Color(0.62, 0.52, 0.36), "", 0.5)}
	var base := _corner_item(st, "cardboardBoxClosed", card)
	if base == null:
		base = _wall_item(st, "cardboardBoxClosed", card, 1.0)
	if base == null:
		return
	var h := 0.42
	for i in rng.randi_range(0, 2):
		var sc := rng.randf_range(0.75, 0.95)
		var b := FurnitureKit.place(base, "cardboardBoxClosed" if rng.randf() < 0.7 else "cardboardBoxOpen",
			Vector3(rng.randf_range(-0.05, 0.05), h, rng.randf_range(-0.04, 0.04)),
			Vector3(0.55, 0.42, 0.42) * sc, rng.randf_range(-0.35, 0.35), _std_mats(st, card))
		h += 0.42 * sc
		if b:
			_layer(b, st)


static func _rug(st: Dictionary, pos: Vector3, yaw: float) -> void:
	var rng: RandomNumberGenerator = st["rng"]
	var cols := [Color(0.36, 0.14, 0.12), Color(0.16, 0.2, 0.3), Color(0.38, 0.32, 0.24), Color(0.2, 0.22, 0.18)]
	var col: Color = cols[rng.randi() % cols.size()]
	var m := _m("rug_%s" % col.to_html(false), col, "res://assets/textures/furniture/couch_grey_rugged.png", 0.95)
	var size := Vector3(2.1, 0.012, 1.45)
	var ext := Vector2(absf(size.x * cos(yaw)) + absf(size.z * sin(yaw)), absf(size.x * sin(yaw)) + absf(size.z * cos(yaw)))
	var r := Rect2(Vector2(pos.x, pos.z) - ext * 0.5, ext)
	if not (st["rect"] as Rect2).grow(-0.15).encloses(r):
		return
	for d in st["doors"]:
		if (d as Rect2).intersects(r):
			return
	var rug := FurnitureKit.place(st["ctx"]["root"], "rugRectangle", Vector3(pos.x, st["fy"] + 0.004, pos.z),
		size, yaw, {"fabric": m, "wood": m})
	if rug:
		rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_layer(rug, st)


static func _books(node: Node3D, sz: Vector3, st: Dictionary) -> void:
	var rng: RandomNumberGenerator = st["rng"]
	var shelves := 4 if sz.y > 1.2 else 2
	var spine := [Color(0.32, 0.12, 0.1), Color(0.14, 0.2, 0.28), Color(0.5, 0.42, 0.3),
		Color(0.18, 0.22, 0.14), Color(0.42, 0.36, 0.3), Color(0.1, 0.1, 0.11), Color(0.55, 0.5, 0.42)]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	mm.mesh = bm
	var xfs := []
	var gap := (sz.y - 0.08) / float(shelves)
	for si in shelves:
		var y0 := 0.05 + gap * float(si)
		var x := -sz.x * 0.5 + 0.07
		while x < sz.x * 0.5 - 0.09:
			if rng.randf() < 0.1:
				x += rng.randf_range(0.1, 0.25)
				continue
			var bw := rng.randf_range(0.025, 0.05)
			var bh := minf(gap * rng.randf_range(0.5, 0.78), 0.3)
			var bd := sz.z * rng.randf_range(0.55, 0.75)
			var lean := 0.0 if rng.randf() < 0.88 else rng.randf_range(-0.3, 0.3)
			var b := Basis(Vector3(0, 0, 1), lean).scaled(Vector3(bw, bh, bd))
			xfs.append([Transform3D(b, Vector3(x + bw * 0.5, y0 + bh * 0.5 + 0.025, 0.02)),
				(spine[rng.randi() % spine.size()] as Color).darkened(rng.randf_range(0.0, 0.35))])
			x += bw + 0.004
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i][0])
		mm.set_instance_color(i, xfs[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Books"
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.layers = int(st["ctx"]["layer"])
	node.add_child(mmi)


# --- Helpers ------------------------------------------------------------------

static func _collider(st: Dictionary, center: Vector3, size: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.position = center
	body.rotation.y = yaw
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	(st["ctx"]["root"] as Node3D).add_child(body)


static func _layer(n: Node, st: Dictionary) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers = int(st["ctx"]["layer"])
	for c in n.get_children():
		_layer(c, st)


static func _door_rects(rect: Rect2, openings: Dictionary, depth: float) -> Array:
	var out: Array = []
	for side in openings:
		for op in openings[side]:
			if str(op.get("type", "")) == "window":
				continue
			var a0 := float(op["along0"]) - 0.3
			var a1 := float(op["along1"]) + 0.3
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


static func _window_rects(rect: Rect2, openings: Dictionary) -> Array:
	var out: Array = []
	for side in openings:
		for op in openings[side]:
			if str(op.get("type", "")) != "window":
				continue
			var a0 := float(op["along0"]) - 0.1
			var a1 := float(op["along1"]) + 0.1
			match str(side):
				"north":
					out.append(Rect2(a0, rect.position.y, a1 - a0, 0.8))
				"south":
					out.append(Rect2(a0, rect.end.y - 0.8, a1 - a0, 0.8))
				"west":
					out.append(Rect2(rect.position.x, a0, 0.8, a1 - a0))
				"east":
					out.append(Rect2(rect.end.x - 0.8, a0, 0.8, a1 - a0))
	return out


static func _std_mats(_st: Dictionary, mats: Dictionary) -> Dictionary:
	var full := {
		"metal": _m("metal", Color(0.34, 0.35, 0.36), "", 0.45, 0.55),
		"metal_dark": _m("metal_dark", Color(0.09, 0.09, 0.1), "", 0.5),
		"glass": _m("glass", Color(0.05, 0.06, 0.07), "", 0.12, 0.75),
		"plant": _m("plant", Color(0.16, 0.25, 0.12), "", 0.8),
		"lamp": _m("lampshade", Color(0.86, 0.8, 0.64), "", 0.9, 0.2, 0.35),
		"fabric": _m("fabric_grey", Color(0.8, 0.8, 0.8), "res://assets/textures/furniture/couch_grey_rugged.png", 0.95),
		"wood": _m("wood_brown", Color(1, 1, 1), "res://assets/textures/furniture/desk_wood_brown.png", 0.7),
	}
	full.merge(mats, true)
	return full


static func _wood(rng: RandomNumberGenerator) -> Material:
	var opts := [["wood_brown", "res://assets/textures/furniture/desk_wood_brown.png"],
		["wood_dark", "res://assets/textures/furniture/cabinet_wood_dark.png"],
		["wood_black", "res://assets/textures/furniture/desk_wood_black.png"]]
	var o: Array = opts[rng.randi() % opts.size()]
	return _m(o[0], Color(1, 1, 1), o[1], 0.7)


static func _fabric(rng: RandomNumberGenerator) -> Material:
	var cols := [Color(0.55, 0.22, 0.18), Color(0.3, 0.38, 0.32), Color(0.62, 0.56, 0.46), Color(0.32, 0.34, 0.44)]
	var c: Color = cols[rng.randi() % cols.size()]
	return _m("fab_%s" % c.to_html(false), c, "res://assets/textures/furniture/couch_white_leather.png", 0.9)


static func _m(key: String, col: Color, tex: String, rough: float, spec := 0.25, glow := 0.0) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_color", col)
	m.set_shader_parameter("roughness", rough)
	m.set_shader_parameter("specular", spec)
	m.set_shader_parameter("vertex_jitter", 0.0)
	m.set_shader_parameter("uv_scale", Vector2(1.2, 1.2))
	if tex != "" and ResourceLoader.exists(tex):
		var t := load(tex) as Texture2D
		m.set_shader_parameter("albedo_texture", t)
		m.set_shader_parameter("height_texture", t)
		m.set_shader_parameter("use_texture", 1.0)
		m.set_shader_parameter("bump_strength", 0.6)
	else:
		m.set_shader_parameter("use_texture", 0.0)
	if glow > 0.0:
		m.set_shader_parameter("emission_color", col)
		m.set_shader_parameter("emission_energy", glow)
	_mats[key] = m
	return m


# --- Trim: skirting, cornice, pictures, curtains ------------------------------
## Rooms read as Roblox boxes mostly because walls meet floor and ceiling with
## nothing in between. A skirting board, a ceiling cornice, a few framed
## pictures and curtains give the eye a human scale reference.

static func trim(ctx: Dictionary, room: Node3D) -> void:
	var mat_id := str(ctx["mat_id"])
	if not mat_id in ["generic_room", "kitchen", "corridor", "bathroom"]:
		return
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var fy := float(ctx["floor_y"])
	var cy := float(ctx["ceil_y"])
	var openings: Dictionary = ctx["openings"]
	var skirt_col := Color(0.86, 0.84, 0.78) if mat_id != "corridor" else Color(0.22, 0.17, 0.13)
	var skirt := _m("skirting_%s" % skirt_col.to_html(false), skirt_col, "", 0.5, 0.3)
	var cornice := _m("cornice", Color(0.9, 0.88, 0.83), "", 0.7, 0.2)
	for side in ["north", "south", "east", "west"]:
		var horiz: bool = side in ["north", "south"]
		var a0 := rect.position.x if horiz else rect.position.y
		var a1 := rect.end.x if horiz else rect.end.y
		var cuts: Array = []
		for op in openings.get(side, []):
			if str(op.get("type", "")) != "window":
				cuts.append(Vector2(float(op["along0"]) - 0.08, float(op["along1"]) + 0.08))
		for seg in _subtract(Vector2(a0, a1), cuts):
			if seg.y - seg.x < 0.08:
				continue
			_wall_strip(ctx, side, seg, fy + 0.06, Vector2(0.12, 0.022), skirt)
		if mat_id != "bathroom":
			_wall_strip(ctx, side, Vector2(a0, a1), cy - 0.05, Vector2(0.1, 0.07), cornice)
	if mat_id == "generic_room" or mat_id == "corridor":
		var n := rng.randi_range(1, 3) if mat_id == "generic_room" else rng.randi_range(0, 2)
		var st := {"ctx": ctx, "rng": rng, "rect": rect, "fy": fy,
			"blocks": FloorClutter._footprints(room, fy), "tall": FloorClutter._footprints(room, fy, 1.1),
			"doors": _door_rects(rect, openings, 0.9), "windows": _window_rects(rect, openings)}
		for i in n:
			_picture(st, mat_id == "corridor")
		if mat_id == "generic_room":
			OfficeDetail.room(st, room)
	if mat_id == "generic_room" or mat_id == "kitchen":
		for side in openings:
			for op in openings[side]:
				if str(op.get("type", "")) == "window" and rng.randf() < 0.92:
					_curtains(ctx, str(side), Vector2(float(op["along0"]), float(op["along1"])), rng)


static func _subtract(span: Vector2, cuts: Array) -> Array:
	var segs: Array = [span]
	for c in cuts:
		var out: Array = []
		for s in segs:
			var cut := c as Vector2
			if cut.y <= s.x or cut.x >= s.y:
				out.append(s)
				continue
			if cut.x > s.x:
				out.append(Vector2(s.x, cut.x))
			if cut.y < s.y:
				out.append(Vector2(cut.y, s.y))
		segs = out
	return segs


static func _wall_point(rect: Rect2, side: String, along: float, inset: float) -> Vector2:
	inset += WALL_FACE
	match side:
		"north":
			return Vector2(along, rect.position.y + inset)
		"south":
			return Vector2(along, rect.end.y - inset)
		"west":
			return Vector2(rect.position.x + inset, along)
		_:
			return Vector2(rect.end.x - inset, along)


static func _box(ctx: Dictionary, center: Vector3, size: Vector3, mat: Material, yaw := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = center
	mi.rotation.y = yaw
	mi.layers = int(ctx["layer"])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(ctx["root"] as Node3D).add_child(mi)
	return mi


static func _wall_strip(ctx: Dictionary, side: String, seg: Vector2, y: float, hd: Vector2, mat: Material) -> void:
	var rect: Rect2 = ctx["rect"]
	var len := seg.y - seg.x
	var mid := (seg.x + seg.y) * 0.5
	var p := _wall_point(rect, side, mid, hd.y * 0.5 + 0.005)
	var horiz := side in ["north", "south"]
	var size := Vector3(len, hd.x, hd.y) if horiz else Vector3(hd.y, hd.x, len)
	_box(ctx, Vector3(p.x, y, p.y), size, mat)


static func _picture(st: Dictionary, small: bool) -> void:
	var ctx: Dictionary = st["ctx"]
	var rng: RandomNumberGenerator = st["rng"]
	var rect: Rect2 = st["rect"]
	var w := rng.randf_range(0.4, 0.75) if not small else rng.randf_range(0.3, 0.45)
	var h := w * rng.randf_range(0.7, 1.35)
	for attempt in 16:
		var side: String = ["north", "south", "east", "west"][rng.randi() % 4]
		var horiz := side in ["north", "south"]
		var a0 := rect.position.x if horiz else rect.position.y
		var L := rect.size.x if horiz else rect.size.y
		if L < w + 0.8:
			continue
		var along := a0 + rng.randf_range(w * 0.5 + 0.35, L - w * 0.5 - 0.35)
		var p := _wall_point(rect, side, along, 0.35)
		var probe := Rect2(p - Vector2(w * 0.5 + 0.2, w * 0.5 + 0.2), Vector2(w + 0.4, w + 0.4))
		var bad := false
		for r in st["doors"] + st["windows"]:
			if (r as Rect2).intersects(probe):
				bad = true
		# Tall furniture in front? (low pieces like couches are fine)
		for b in st["tall"]:
			if (b as Rect2).intersects(probe):
				bad = true
		if bad:
			continue
		st["windows"].append(probe)   # nothing else goes here
		var wp := _wall_point(rect, side, along, 0.025)
		var y := float(st["fy"]) + rng.randf_range(1.45, 1.7)
		var yaw := 0.0
		match side:
			"south":
				yaw = PI
			"west":
				yaw = PI * 0.5
			"east":
				yaw = -PI * 0.5
		var frame_col: Color = [Color(0.12, 0.09, 0.07), Color(0.55, 0.42, 0.22), Color(0.85, 0.84, 0.8), Color(0.05, 0.05, 0.05)][rng.randi() % 4]
		var frame := _m("frame_%s" % frame_col.to_html(false), frame_col, "", 0.5, 0.35)
		var root := Node3D.new()
		root.position = Vector3(wp.x, y, wp.y)
		root.rotation.y = yaw
		(ctx["root"] as Node3D).add_child(root)
		var fb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(w, h, 0.03)
		fb.mesh = bm
		fb.material_override = frame
		root.add_child(fb)
		# Canvas: a few soft colour blocks — reads as a photo / print at a glance.
		var canvas := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(w - 0.07, h - 0.07)
		canvas.mesh = q
		canvas.position = Vector3(0, 0, 0.0155)
		canvas.material_override = _canvas_mat(rng)
		root.add_child(canvas)
		_layer_tree(root, int(ctx["layer"]))
		return


static func _canvas_mat(rng: RandomNumberGenerator) -> Material:
	var key := "canvas_%d" % (rng.randi() % 6)
	if _mats.has(key):
		return _mats[key]
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	var pal: Array = [
		[Color(0.55, 0.62, 0.68), Color(0.36, 0.42, 0.3), Color(0.2, 0.24, 0.18)],   # landscape
		[Color(0.72, 0.6, 0.42), Color(0.45, 0.3, 0.2), Color(0.15, 0.1, 0.08)],     # sepia photo
		[Color(0.85, 0.8, 0.7), Color(0.7, 0.2, 0.15), Color(0.1, 0.1, 0.12)],       # poster
		[Color(0.3, 0.38, 0.55), Color(0.62, 0.66, 0.7), Color(0.18, 0.2, 0.28)],    # sea
		[Color(0.8, 0.78, 0.72), Color(0.3, 0.3, 0.3), Color(0.55, 0.52, 0.46)],     # b/w print
		[Color(0.42, 0.5, 0.34), Color(0.7, 0.62, 0.36), Color(0.25, 0.2, 0.14)],    # field
	][int(key.get_slice("_", 1))]
	var horizon := rng.randf_range(0.35, 0.6)
	for y in 32:
		for x in 32:
			var t := float(y) / 31.0
			var c: Color = (pal[0] as Color).lerp(pal[1], smoothstep(horizon - 0.1, horizon + 0.05, t))
			c = c.lerp(pal[2], smoothstep(0.75, 1.0, t) * 0.6)
			var n := sin(float(x) * 0.7 + float(y) * 0.3) * 0.03 + rng.randf_range(-0.03, 0.03)
			img.set_pixel(x, y, Color(c.r + n, c.g + n, c.b + n))
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.6
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_mats[key] = m
	return m


static func _curtains(ctx: Dictionary, side: String, span: Vector2, rng: RandomNumberGenerator) -> void:
	var rect: Rect2 = ctx["rect"]
	var fy := float(ctx["floor_y"])
	var cy := float(ctx["ceil_y"])
	# Cream office curtains everywhere (two slightly different shades).
	var col := Color(0.9, 0.85, 0.72) if rng.randf() < 0.6 else Color(0.86, 0.8, 0.66)
	var cloth := _m("curtain_%s" % col.to_html(false), col, "", 0.95, 0.1)
	var rod := _m("rod", Color(0.12, 0.1, 0.08), "", 0.4, 0.4)
	var top := cy - 0.18
	var bottom := fy + 0.04
	var h := top - bottom
	var horiz := side in ["north", "south"]
	# Rod across the window plus overhang.
	var mid := (span.x + span.y) * 0.5
	var rlen := span.y - span.x + 0.6
	var rp := _wall_point(rect, side, mid, 0.13)
	_box(ctx, Vector3(rp.x, top + 0.04, rp.y), Vector3(rlen, 0.025, 0.025) if horiz else Vector3(0.025, 0.025, rlen), rod)
	# Two gathered panels, each a row of thin slats at alternating depth = folds.
	for s in [-1.0, 1.0]:
		var edge := span.x - 0.25 if s < 0 else span.y + 0.25
		var pw := rng.randf_range(0.35, 0.55)
		var folds := 5
		for f in folds:
			var a := 0.0
			if s < 0:
				a = edge + (float(f) + 0.5) * pw / float(folds)
			else:
				a = edge - (float(f) + 0.5) * pw / float(folds)
			var depth := 0.1 + (0.035 if f % 2 == 0 else 0.0)
			var p := _wall_point(rect, side, a, depth)
			var fw := pw / float(folds) * 1.25
			var size := Vector3(fw, h, 0.02) if horiz else Vector3(0.02, h, fw)
			_box(ctx, Vector3(p.x, bottom + h * 0.5, p.y), size, cloth)


static func _layer_tree(n: Node, layer: int) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers = layer
	for c in n.get_children():
		_layer_tree(c, layer)
