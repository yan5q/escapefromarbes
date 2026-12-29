class_name CellarDressing
extends RefCounted
## The cellar (floor -1): no lights, no office furniture. Old furniture dumped
## and toppled in the corridors (always a way through, sometimes only over the
## top: a low pile across the whole corridor you have to jump), junk in the
## compartments, puddles, damp and cracks, cobwebs in the ceiling corners,
## pipes along the corridor ceilings. Deterministic per room (seeded rng).

const DEC := "res://assets/textures/decals/"
## The master clock (StoryDirector builds it): its corner of room_5 stays clear.
const CLOCK_ROOM := "room_5"
const CLOCK_POS := Vector3(21.0, 0.0, 0.42)     # x, (floor), z: against the north wall
const CLOCK_KEEP_CLEAR := Rect2(19.4, 0.0, 3.2, 2.4)
const KIT := {
	# model: [size, wood|metal|fabric]
	"bookcaseClosed": [Vector3(0.9, 1.9, 0.4), "wood"],
	"bookcaseOpenLow": [Vector3(0.95, 0.85, 0.34), "wood"],
	"sideTableDrawers": [Vector3(0.55, 0.62, 0.42), "wood"],
	"kitchenCabinet": [Vector3(0.6, 0.9, 0.62), "wood"],
	"chair": [Vector3(0.48, 0.9, 0.5), "wood"],
	"chairDesk": [Vector3(0.6, 0.95, 0.6), "fabric"],
	"table": [Vector3(1.2, 0.76, 0.7), "wood"],
	"desk": [Vector3(1.3, 0.76, 0.65), "wood"],
	"loungeChair": [Vector3(0.85, 0.85, 0.82), "fabric"],
	"loungeSofa": [Vector3(1.8, 0.8, 0.85), "fabric"],
	"bedSingle": [Vector3(0.95, 0.55, 2.0), "fabric"],
	"washer": [Vector3(0.6, 0.85, 0.6), "metal"],
	"kitchenFridgeSmall": [Vector3(0.55, 0.85, 0.55), "metal"],
	"cardboardBoxClosed": [Vector3(0.55, 0.42, 0.42), "card"],
	"cardboardBoxOpen": [Vector3(0.5, 0.38, 0.4), "card"],
	"trashcan": [Vector3(0.36, 0.55, 0.36), "metal"],
	"televisionVintage": [Vector3(0.6, 0.5, 0.5), "wood"],
	"radio": [Vector3(0.4, 0.25, 0.2), "wood"],
}
## Low, wide things that end up lying across a corridor (jump over them).
const BARRIERS := ["bookcaseClosed", "loungeSofa", "bedSingle", "table", "desk"]
## Stuff pushed against the corridor walls.
const SIDE_JUNK := ["bookcaseOpenLow", "sideTableDrawers", "kitchenCabinet", "chair", "chairDesk",
	"washer", "kitchenFridgeSmall", "cardboardBoxClosed", "cardboardBoxOpen", "trashcan",
	"televisionVintage", "loungeChair"]

static var _mats := {}
static var _web_tex: Texture2D


static func dress(ctx: Dictionary, room: Node3D) -> void:
	var mat_id := str(ctx["mat_id"])
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var ceil_y: float = float(room.get_meta("ceiling_y"))
	ctx["ceil_real"] = ceil_y
	ctx["doors"] = RoomFurnish._door_rects(rect, ctx["openings"], 1.3)
	ctx["placed"] = []   # Rect2 footprints already taken (xz)
	if str(room.name) == CLOCK_ROOM:
		(ctx["placed"] as Array).append(CLOCK_KEEP_CLEAR)

	if mat_id == "stairs":
		_webs(ctx, 2, true)
		_decals(ctx, 0.5)
		return
	if mat_id == "corridor":
		_corridor(ctx)
		_pipes(ctx)
	elif mat_id != "storage":
		_compartment(ctx)
	_puddles(ctx, rng.randi_range(1, 2) if mat_id == "corridor" else rng.randi_range(0, 2))
	_decals(ctx, 1.0)
	_webs(ctx, rng.randi_range(2, 5), false)


# --- Corridors ------------------------------------------------------------------

static func _corridor(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var along_x := rect.size.x >= rect.size.y
	var length := rect.size.x if along_x else rect.size.y
	var width := rect.size.y if along_x else rect.size.x
	var start := (rect.position.x if along_x else rect.position.y) + 1.4
	var stop := (rect.end.x if along_x else rect.end.y) - 1.4
	var t := start + rng.randf_range(0.0, 1.0)
	var last_barrier := -99.0
	var side := 1 if rng.randf() < 0.5 else -1
	while t < stop:
		var barrier_ok := length > 7.0 and t - last_barrier > 5.0 and width < 5.5
		if barrier_ok and rng.randf() < 0.32:
			if _barrier(ctx, along_x, t, width):
				last_barrier = t
				t += rng.randf_range(2.4, 3.4)
				continue
		# Against a wall, leaving at least 1 m of corridor free.
		var free := width - 1.05
		if free > 0.35:
			_side_item(ctx, along_x, t, side, minf(free, 0.9))
			side = -side if rng.randf() < 0.7 else side
		t += rng.randf_range(1.0, 2.2)


## Something big lying across the whole corridor at 0.55–0.75 m: walk-blocking
## (the step-up only takes 0.45 m), jumpable (Space clears ~0.85 m).
static func _barrier(ctx: Dictionary, along_x: bool, t: float, width: float) -> bool:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var c := Vector2(t, rect.get_center().y) if along_x else Vector2(rect.get_center().x, t)
	var foot := Rect2(c - (Vector2(0.4, width) if along_x else Vector2(width, 0.4)) * 0.5,
		Vector2(0.8, width) if along_x else Vector2(width, 0.8))
	if _hits(ctx, foot.grow(0.1)):
		return false
	var model: String = BARRIERS[rng.randi() % BARRIERS.size()]
	var span := width - 0.06
	var h := rng.randf_range(0.6, 0.72)
	var depth := rng.randf_range(0.45, 0.6)
	# Upright pieces: their width (local X) spans the corridor.
	var yaw := PI * 0.5 if along_x else 0.0
	match model:
		"bookcaseClosed":
			# Fallen flat: its 1.9 m height now spans the corridor (local Z),
			# only 0.4 m high, so boxes on top make it a real hurdle.
			var length := minf(span, 1.9)
			_kit(ctx, model, Vector3(c.x, 0, c.y), Vector3(0.9, length, 0.4), PI * 0.5 - yaw, Vector3.ZERO, true)
			if span > 1.95:
				_kit(ctx, "cardboardBoxClosed", Vector3(c.x, 0, c.y) + _along(along_x, 0.0, span * 0.5 - 0.32),
					Vector3(0.55, 0.68, 0.5), yaw, Vector3.ZERO, false)
			_kit(ctx, "cardboardBoxOpen", Vector3(c.x, 0.4, c.y) + _along(along_x, 0.0, rng.randf_range(-0.4, 0.4)),
				Vector3(0.5, 0.3, 0.4), yaw + rng.randf_range(-0.3, 0.3), Vector3.ZERO, false)
			h = 0.7
		_:
			_kit(ctx, model, Vector3(c.x, 0, c.y), Vector3(span, h, depth), yaw, Vector3.ZERO, false)
	# One collider over the full width so nothing slips past the ends.
	var col_size := Vector3(width, h, depth) if not along_x else Vector3(depth, h, width)
	_collider(ctx, Vector3(c.x, float(ctx["floor_y"]) + h * 0.5, c.y), col_size)
	(ctx["placed"] as Array).append(foot)
	return true


static func _side_item(ctx: Dictionary, along_x: bool, t: float, side: int, max_depth: float) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	for attempt in 4:
		var model: String = SIDE_JUNK[rng.randi() % SIDE_JUNK.size()]
		var sz: Vector3 = KIT[model][0]
		if sz.z > max_depth:
			continue
		var tipped := rng.randf() < 0.3 and sz.y < 1.0 and sz.y <= max_depth
		var foot_d := sz.y if tipped else sz.z
		var inset := 0.12 + foot_d * 0.5
		var c: Vector2
		var yaw: float
		if along_x:
			c = Vector2(t, rect.position.y + inset if side < 0 else rect.end.y - inset)
			yaw = 0.0 if side < 0 else PI
		else:
			c = Vector2(rect.position.x + inset if side < 0 else rect.end.x - inset, t)
			yaw = PI * 0.5 if side < 0 else -PI * 0.5
		yaw += rng.randf_range(-0.35, 0.35)
		var ext := Vector2(sz.x, foot_d) if along_x else Vector2(foot_d, sz.x)
		var foot := Rect2(c - ext * 0.5, ext)
		if _hits(ctx, foot.grow(0.05)) or _in_door(ctx, foot):
			continue
		var tilt := Vector3(-PI * 0.5, 0, 0) if tipped else Vector3.ZERO
		_kit(ctx, model, Vector3(c.x, 0, c.y), sz, yaw, tilt, tipped)
		var h := sz.z if tipped else sz.y
		_collider(ctx, Vector3(c.x, float(ctx["floor_y"]) + h * 0.5, c.y), Vector3(ext.x, h, ext.y))
		(ctx["placed"] as Array).append(foot)
		# Boxes come in stacks.
		if model.begins_with("cardboard") and not tipped and rng.randf() < 0.6:
			_kit(ctx, "cardboardBoxClosed", Vector3(c.x, sz.y, c.y), Vector3(0.48, 0.36, 0.38),
				yaw + rng.randf_range(-0.4, 0.4), Vector3.ZERO, false)
		return


# --- Compartments (the "rooms") ------------------------------------------------------

static func _compartment(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var area := rect.size.x * rect.size.y
	var n := clampi(int(area / 5.0), 2, 9)
	for i in n:
		for attempt in 6:
			var model: String = KIT.keys()[rng.randi() % KIT.size()]
			var sz: Vector3 = KIT[model][0]
			if sz.x > rect.size.x - 0.4 or sz.z > rect.size.y - 0.4:
				continue
			var tipped := rng.randf() < 0.25 and sz.y < 1.2
			var yaw := rng.randf() * TAU
			var r := maxf(sz.x, sz.y if tipped else sz.z) * 0.5
			var c := Vector2(rng.randf_range(rect.position.x + r + 0.1, rect.end.x - r - 0.1),
				rng.randf_range(rect.position.y + r + 0.1, rect.end.y - r - 0.1))
			var foot := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
			if _hits(ctx, foot) or _in_door(ctx, foot):
				continue
			var tilt := Vector3(-PI * 0.5, 0, 0) if tipped else Vector3.ZERO
			_kit(ctx, model, Vector3(c.x, 0, c.y), sz, yaw, tilt, tipped)
			var h := sz.z if tipped else sz.y
			_collider(ctx, Vector3(c.x, float(ctx["floor_y"]) + h * 0.5, c.y), Vector3(r * 1.4, h, r * 1.4))
			(ctx["placed"] as Array).append(foot)
			break


# --- Water, damp, cobwebs, pipes ---------------------------------------------------------

static func _puddles(ctx: Dictionary, count: int) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	for i in count:
		var s := rng.randf_range(0.9, 2.2)
		var c := Vector3(rng.randf_range(rect.position.x + s * 0.4, rect.end.x - s * 0.4),
			float(ctx["floor_y"]) + 0.006,
			rng.randf_range(rect.position.y + s * 0.4, rect.end.y - s * 0.4))
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(s, s * rng.randf_range(0.6, 1.0))
		mi.mesh = pm
		mi.position = c
		mi.rotation.y = rng.randf() * TAU
		mi.material_override = _water_mat(rng.randi_range(0, 1))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = int(ctx["layer"])
		(ctx["root"] as Node3D).add_child(mi)


static func _decals(ctx: Dictionary, amount: float) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var area := (ctx["rect"] as Rect2).get_area()
	var sd = ctx["dresser"]
	for i in int(ceil(area / 10.0 * amount)):
		sd._floor_decal(ctx, "stain_%d" % rng.randi_range(0, 2), rng.randf_range(0.8, 2.0), 0.75)
	for i in int(ceil(area / 14.0 * amount)):
		sd._wall_decal(ctx, "stain_%d" % rng.randi_range(0, 2), Vector2(rng.randf_range(1.0, 2.2), 1.4),
			float(ctx["ceil_real"]) - 0.6, 0.8, true)
	for i in int(ceil(area / 18.0 * amount)):
		sd._wall_decal(ctx, "crack_%d" % rng.randi_range(0, 2), Vector2(0.9, 1.0),
			float(ctx["floor_y"]) + rng.randf_range(0.6, 1.8), 0.85)


## Cobweb sheets across ceiling corners (and the odd one low between junk).
static func _webs(ctx: Dictionary, count: int, tall: bool) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var top: float = float(ctx["ceil_real"]) if not tall else float(ctx["floor_y"]) + 3.4
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in count:
		var k: Vector2 = corners[rng.randi() % 4]
		var inward := (rect.get_center() - k).normalized()
		var s := rng.randf_range(0.55, 1.1)
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(s * 1.4, s)
		mi.mesh = q
		mi.material_override = _web_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = int(ctx["layer"])
		# Diagonal across the corner, hanging from the ceiling line, tilted down.
		var p := k + inward * s * 0.42
		mi.position = Vector3(p.x, top - s * 0.32, p.y)
		mi.rotation = Vector3(rng.randf_range(-0.5, -0.25), atan2(inward.x, inward.y), rng.randf_range(-0.2, 0.2))
		(ctx["root"] as Node3D).add_child(mi)


static func _pipes(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var along_x := rect.size.x >= rect.size.y
	var y: float = float(ctx["ceil_real"]) - rng.randf_range(0.16, 0.28)
	var mat := _m("pipe", Color(0.26, 0.24, 0.22), 0.55, 0.45)
	for j in rng.randi_range(1, 2):
		var r := rng.randf_range(0.04, 0.08)
		var off := 0.18 + j * 0.22
		var len := (rect.size.x if along_x else rect.size.y) - 0.2
		var mi := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = r
		cy.bottom_radius = r
		cy.height = len
		cy.radial_segments = 8
		mi.mesh = cy
		mi.material_override = mat
		mi.layers = int(ctx["layer"])
		if along_x:
			mi.position = Vector3(rect.get_center().x, y - j * 0.05, rect.position.y + off)
			mi.rotation.z = PI * 0.5
		else:
			mi.position = Vector3(rect.position.x + off, y - j * 0.05, rect.get_center().y)
			mi.rotation.x = PI * 0.5
		(ctx["root"] as Node3D).add_child(mi)


# --- Helpers ---------------------------------------------------------------------------

## Place a kit model at floor level. `tilt` rotates it over (toppled furniture);
## the pivot is lifted so a toppled piece rests on the floor, not in it.
static func _kit(ctx: Dictionary, model: String, pos: Vector3, size: Vector3, yaw: float,
		tilt: Vector3, tipped: bool) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var pivot := Node3D.new()
	pivot.position = Vector3(pos.x, float(ctx["floor_y"]) + pos.y, pos.z)
	pivot.rotation.y = yaw
	(ctx["root"] as Node3D).add_child(pivot)
	var holder := Node3D.new()
	pivot.add_child(holder)
	if tipped:
		# Fallen flat on its face: +90° about X turns the model's height into
		# local +Z and its depth into the new height; lift it onto the floor and
		# centre the length on the pivot.
		holder.rotation = Vector3(PI * 0.5, 0, 0)
		holder.position = Vector3(0, size.z * 0.5, -size.y * 0.5)
	var kind: String = KIT[model][1] if KIT.has(model) else "wood"
	var mats := {
		"wood": _m("c_wood_%d" % (rng.randi() % 3), [Color(0.42, 0.3, 0.2), Color(0.3, 0.22, 0.15), Color(0.5, 0.42, 0.32)][rng.randi() % 3],
			0.85, 0.15, "res://assets/textures/furniture/desk_wood_brown.png"),
		"fabric": _m("c_fab_%d" % (rng.randi() % 3), [Color(0.36, 0.3, 0.24), Color(0.28, 0.3, 0.26), Color(0.4, 0.26, 0.22)][rng.randi() % 3],
			0.97, 0.05, "res://assets/textures/furniture/couch_grey_rugged.png"),
		"metal": _m("c_metal", Color(0.4, 0.38, 0.34), 0.6, 0.35),
		"metal_dark": _m("c_metal_d", Color(0.12, 0.11, 0.1), 0.6, 0.3),
		"glass": _m("c_glass", Color(0.06, 0.07, 0.07), 0.3, 0.5),
		"lamp": _m("c_lamp", Color(0.5, 0.46, 0.38), 0.9, 0.1),
		"plant": _m("c_plant", Color(0.2, 0.18, 0.12), 0.9, 0.1),
	}
	if kind == "card":
		mats["wood"] = _m("c_card", Color(0.42, 0.32, 0.2), 0.95, 0.05)
		mats["fabric"] = mats["wood"]
	elif kind == "metal":
		mats["wood"] = mats["metal"]
	elif kind == "fabric":
		pass
	var mi := FurnitureKit.place(holder, model, Vector3.ZERO, size, 0.0, mats)
	if mi:
		(mi as GeometryInstance3D).layers = int(ctx["layer"])


static func _collider(ctx: Dictionary, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	body.set_meta("material_id", "cellar_floor")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	(ctx["root"] as Node3D).add_child(body)


static func _along(along_x: bool, a: float, across: float) -> Vector3:
	return Vector3(a, 0, across) if along_x else Vector3(across, 0, a)


static func _hits(ctx: Dictionary, r: Rect2) -> bool:
	for p in ctx["placed"]:
		if (p as Rect2).intersects(r):
			return true
	return false


static func _in_door(ctx: Dictionary, r: Rect2) -> bool:
	for d in ctx["doors"]:
		if (d as Rect2).intersects(r):
			return true
	return false


static func _m(key: String, col: Color, rough: float, spec: float, tex: String = "") -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := RoomFurnish._m("cellar_" + key, col, tex, rough, spec)
	m.set_shader_parameter("grime_amount", 0.5)
	_mats[key] = m
	return m


static func _water_mat(i: int) -> Material:
	var key := "water_%d" % i
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	var tex := load(DEC + "water_%d.png" % i) as Texture2D
	m.albedo_texture = tex
	m.albedo_color = Color(0.05, 0.06, 0.07, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.03
	m.metallic = 0.2
	m.metallic_specular = 1.0
	m.render_priority = 2
	_mats[key] = m
	return m


static func _web_mat() -> Material:
	if _mats.has("web"):
		return _mats["web"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _web_texture()
	m.albedo_color = Color(0.85, 0.84, 0.8, 0.75)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.3
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 1.0
	_mats["web"] = m
	return m


## A corner web drawn once: spokes fanning from the top-left corner, sagging
## rings between them, a few broken strands. 128 px, nearest-filtered.
static func _web_texture() -> Texture2D:
	if _web_tex:
		return _web_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var spokes := 9
	var angles: Array[float] = []
	for i in spokes:
		angles.append(lerpf(0.04, PI * 0.5 - 0.04, float(i) / float(spokes - 1)) + rng.randf_range(-0.04, 0.04))
	var line := func (a: Vector2, b: Vector2, alpha: float) -> void:
		var steps := int(a.distance_to(b) * 1.5) + 1
		for s in steps + 1:
			var p := a.lerp(b, float(s) / float(steps))
			var x := int(p.x)
			var y := int(p.y)
			if x >= 0 and y >= 0 and x < n and y < n:
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(1, 1, 1, maxf(c.a, alpha)))
	for a in angles:
		var len := rng.randf_range(0.85, 1.0) * n * 1.3
		line.call(Vector2.ZERO, Vector2(cos(a), sin(a)) * len, 0.9)
	var r := 10.0
	while r < n * 1.25:
		for i in spokes - 1:
			if rng.randf() < 0.12:
				continue   # broken strand
			var a0: float = angles[i]
			var a1: float = angles[i + 1]
			var p0 := Vector2(cos(a0), sin(a0)) * r
			var p1 := Vector2(cos(a1), sin(a1)) * r
			# Sag towards the corner a little.
			var mid := (p0 + p1) * 0.5 * 0.93
			line.call(p0, mid, 0.7)
			line.call(mid, p1, 0.7)
		r += rng.randf_range(7.0, 12.0)
	_web_tex = ImageTexture.create_from_image(img)
	return _web_tex
