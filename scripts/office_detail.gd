class_name OfficeDetail

## What makes the rooms read as real offices at 4 am: night light falling in
## through the windows, door casings, and the things people leave on walls and
## desks. Called from RoomFurnish.trim (rooms) and SetDressing (desks); has its
## own dice, so it never moves the furniture.

const DOOR_H := 2.85      # LevelBuilder.door_height
const MOON := Color(0.6, 0.7, 0.95)
const STREET := Color(1.0, 0.66, 0.34)
const NOTES := [
	"SPRINT 41\n- login bug\n- login bug (again)\n- sleep?",
	"days without\nincident:  0",
	"do NOT unplug\nthe grey one",
	"mon  standup\ntue  standup\nwed  why",
	"who has my\ncharger  -P.",
]


## `st` is RoomFurnish's working state; its "windows" list also holds whatever
## already hangs on the walls.
static func room(st: Dictionary, node: Node3D) -> void:
	var ctx: Dictionary = st["ctx"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("detail%d/%s" % [int(node.get_meta("floor_index", 0)), node.name])
	var openings: Dictionary = ctx["openings"]
	for side in openings:
		for op in openings[side]:
			var span := Vector2(float(op["along0"]), float(op["along1"]))
			if str(op.get("type", "")) == "window":
				_window_light(ctx, str(side), span)
			elif str(op.get("type", "")) == "door":
				_casing(ctx, str(side), span, float(op.get("height", DOOR_H)))
	if str(ctx["mat_id"]) != "generic_room":
		return
	if rng.randf() < 0.7:
		_clock(_hang(st, rng, 0.34, 2.15))
	if rng.randf() < 0.55:
		_whiteboard(_hang(st, rng, 1.3, 1.55), rng)
	if rng.randf() < 0.6:
		_binder_shelf(_hang(st, rng, 1.0, 1.75), rng)
	if rng.randf() < 0.45:
		_corkboard(_hang(st, rng, 0.9, 1.55), rng)
	for i in 3:
		var at := _hang(st, rng, 0.1, 0.3)
		if at:
			_part(at, Vector3(0.085, 0.085, 0.012), Vector3(0, 0, 0.006), _white())
			_part(at, Vector3(0.045, 0.045, 0.002), Vector3(0, 0, 0.0125), _mat("socket", Color(0.6, 0.59, 0.55)))
	_layers(ctx["root"], int(ctx["layer"]))


## A free stretch of wall `w` wide, as a node facing the room; null if none.
static func _hang(st: Dictionary, rng: RandomNumberGenerator, w: float, y: float) -> Node3D:
	var rect: Rect2 = st["rect"]
	for attempt in 14:
		var side: String = ["north", "south", "east", "west"][rng.randi() % 4]
		var horiz := side in ["north", "south"]
		var a0 := rect.position.x if horiz else rect.position.y
		var length := rect.size.x if horiz else rect.size.y
		if length < w + 0.8:
			continue
		var along := a0 + rng.randf_range(w * 0.5 + 0.3, length - w * 0.5 - 0.3)
		var p := RoomFurnish._wall_point(rect, side, along, 0.2)
		var half := Vector2(w * 0.5 + 0.12, 0.2) if horiz else Vector2(0.2, w * 0.5 + 0.12)
		var probe := Rect2(p - half, half * 2.0)
		var hit := func (r: Rect2) -> bool: return r.intersects(probe)
		if st["doors"].any(hit) or st["windows"].any(hit) or st["blocks"].any(hit):
			continue
		st["windows"].append(probe)
		var wp := RoomFurnish._wall_point(rect, side, along, 0.0)
		var node := Node3D.new()
		node.position = Vector3(wp.x, float(st["fy"]) + y, wp.y)
		node.rotation.y = {"north": 0.0, "south": PI, "west": PI * 0.5, "east": -PI * 0.5}[side]
		(st["ctx"]["root"] as Node3D).add_child(node)
		return node
	return null


# --- Light and joinery ----------------------------------------------------------

## The window's shape on the carpet, fading into the room, and a faint fill.
static func _window_light(ctx: Dictionary, side: String, span: Vector2) -> void:
	var rect: Rect2 = ctx["rect"]
	var fy := float(ctx["floor_y"])
	var col := STREET if side == "south" else MOON
	var deep := (rect.size.y if side in ["north", "south"] else rect.size.x) - 0.5
	var reach := minf(2.9, deep)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := span.y - span.x
	var at := func (u: float, v: float) -> Vector3:
		var p := RoomFurnish._wall_point(rect, side, lerpf(span.x, span.y, u) + v * 0.35, 0.3 + v * (reach - 0.3))
		var r := rect.grow(-0.12)
		return Vector3(clampf(p.x, r.position.x, r.end.x), fy + 0.012, clampf(p.y, r.position.y, r.end.y))
	# Panes: two beside the mullion, a row above the transom; in strips, so the
	# light can die away with distance.
	var gap := 0.05 / maxf(w, 0.3)
	for u in [Vector2(0.2, 0.62 - gap), Vector2(0.62 + gap, 0.82)]:
		for v in [Vector2(0.0, 0.66), Vector2(0.72, 1.0)]:
			for k in 4:
				var v0 := lerpf(v.x, v.y, k / 4.0)
				var v1 := lerpf(v.x, v.y, (k + 1) / 4.0)
				for c in [[u.x, v0], [u.y, v0], [u.y, v1], [u.x, v0], [u.y, v1], [u.x, v1]]:
					im.surface_set_color(Color(col, 0.15 * pow(1.0 - c[1], 1.2)))
					im.surface_add_vertex(at.call(c[0], c[1]))
	im.surface_end()
	var patch := MeshInstance3D.new()
	patch.name = "WindowLight"
	patch.mesh = im
	patch.material_override = _light_mat()
	patch.layers = int(ctx["layer"])
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(ctx["root"] as Node3D).add_child(patch)
	var in_room := RoomFurnish._wall_point(rect, side, (span.x + span.y) * 0.5, 1.0)
	_omni(ctx["root"], Vector3(in_room.x, fy + 1.7, in_room.y), col, 0.3, 4.6, int(ctx["layer"]))


static func _omni(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float, layer: int) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.light_specular = 0.2
	l.light_volumetric_fog_energy = 0.3
	l.light_cull_mask = layer
	l.distance_fade_enabled = true
	l.distance_fade_begin = 12.0
	l.distance_fade_length = 5.0
	l.position = pos
	parent.add_child(l)


static func _casing(ctx: Dictionary, side: String, span: Vector2, h: float) -> void:
	var rect: Rect2 = ctx["rect"]
	var fy := float(ctx["floor_y"])
	var horiz := side in ["north", "south"]
	var mat := _mat("casing", Color(0.84, 0.82, 0.76), 0.45)
	for part in [[span.x - 0.045, fy + h * 0.5, 0.09, h], [span.y + 0.045, fy + h * 0.5, 0.09, h],
			[(span.x + span.y) * 0.5, fy + h + 0.045, span.y - span.x + 0.2, 0.09]]:
		var p := RoomFurnish._wall_point(rect, side, part[0], 0.016)
		RoomFurnish._box(ctx, Vector3(p.x, part[1], p.y),
			Vector3(part[2], part[3], 0.032) if horiz else Vector3(0.032, part[3], part[2]), mat)


# --- On the walls ---------------------------------------------------------------

static func _clock(at: Node3D) -> void:
	if at == null:
		return
	for ring in [[0.16, 0.03, _mat("clock_rim", Color(0.06, 0.06, 0.065), 0.4)], [0.143, 0.034, _white()]]:
		var disc := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = ring[0]
		c.bottom_radius = ring[0]
		c.height = ring[1]
		c.radial_segments = 20
		c.rings = 0
		disc.mesh = c
		disc.material_override = ring[2]
		disc.rotation.x = PI * 0.5
		disc.position.z = float(ring[1]) * 0.5
		at.add_child(disc)
	var ink := _mat("clock_rim", Color(0.06, 0.06, 0.065), 0.4)
	for i in 12:
		var a := TAU * i / 12.0
		_part(at, Vector3(0.008, 0.022, 0.002), Vector3(sin(a), cos(a), 0) * 0.122 + Vector3(0, 0, 0.0355), ink).rotation.z = -a
	for hand in [[TAU * 4.1 / 12.0, 0.075, 0.012], [TAU * 7.0 / 60.0, 0.108, 0.008]]:   # 4:07
		var dir := Vector3(sin(hand[0]), cos(hand[0]), 0)
		_part(at, Vector3(hand[2], hand[1], 0.002), dir * float(hand[1]) * 0.45 + Vector3(0, 0, 0.037), ink).rotation.z = -float(hand[0])


static func _whiteboard(at: Node3D, rng: RandomNumberGenerator) -> void:
	if at == null:
		return
	var alu := _mat("alu", Color(0.55, 0.56, 0.58), 0.35, 0.6)
	_part(at, Vector3(1.26, 0.86, 0.02), Vector3(0, 0, 0.01), alu)
	_part(at, Vector3(1.2, 0.8, 0.004), Vector3(0, 0, 0.022), _mat("board", Color(0.86, 0.87, 0.86), 0.18, 0.55))
	_part(at, Vector3(0.5, 0.015, 0.06), Vector3(0.2, -0.43, 0.04), alu)
	var pens := [Color(0.6, 0.08, 0.07), Color(0.07, 0.16, 0.5), Color(0.05, 0.05, 0.06)]
	for i in 3:
		_part(at, Vector3(0.11, 0.014, 0.014), Vector3(0.05 + 0.14 * i, -0.416, 0.045), _mat("pen%d" % i, pens[i]))
	var t := Label3D.new()
	t.text = NOTES[rng.randi() % NOTES.size()]
	t.font_size = 48
	t.pixel_size = 0.0019
	t.outline_size = 0
	t.modulate = pens[rng.randi() % 3]
	t.shaded = true
	t.double_sided = false
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.position = Vector3(-0.5, 0.06, 0.026)
	t.rotation.z = rng.randf_range(-0.02, 0.05)
	at.add_child(t)


static func _corkboard(at: Node3D, rng: RandomNumberGenerator) -> void:
	if at == null:
		return
	_part(at, Vector3(0.88, 0.62, 0.02), Vector3(0, 0, 0.01), _mat("cork_rim", Color(0.4, 0.28, 0.16)))
	_part(at, Vector3(0.82, 0.56, 0.004), Vector3(0, 0, 0.022), _mat("cork", Color(0.5, 0.36, 0.22), 0.95))
	var papers := [Color(0.85, 0.84, 0.78), Color(0.85, 0.77, 0.36), Color(0.62, 0.74, 0.78), Color(0.82, 0.55, 0.5)]
	for i in 6:
		var c := i % papers.size()
		var p := Vector3(-0.29 + 0.29 * (i % 3) + rng.randf_range(-0.03, 0.03), 0.13 - 0.26 * (i / 3) + rng.randf_range(-0.02, 0.02), 0.026 + i * 0.0005)
		_part(at, Vector3(0.15, 0.2, 0.002) if c == 0 else Vector3(0.1, 0.1, 0.002), p, _mat("note%d" % c, papers[c], 0.9)).rotation.z = rng.randf_range(-0.12, 0.12)
		_part(at, Vector3(0.012, 0.012, 0.012), p + Vector3(0, 0.04, 0.005), _mat("pin", Color(0.6, 0.08, 0.07), 0.4))


static func _binder_shelf(at: Node3D, rng: RandomNumberGenerator) -> void:
	if at == null:
		return
	_part(at, Vector3(0.96, 0.025, 0.27), Vector3(0, 0, 0.135), _mat("shelf", Color(0.36, 0.25, 0.16), 0.5))
	for x in [-0.38, 0.38]:
		_part(at, Vector3(0.02, 0.14, 0.2), Vector3(x, -0.08, 0.1), _mat("bracket", Color(0.12, 0.12, 0.13), 0.4))
	_binders(at, Vector3(-0.42, 0.0125, 0.14), rng.randi_range(5, 9), rng)


static func _binders(parent: Node3D, from: Vector3, count: int, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.07, 0.07, 0.08), Color(0.1, 0.16, 0.34), Color(0.36, 0.08, 0.07), Color(0.3, 0.31, 0.32), Color(0.1, 0.23, 0.15)]
	var x := from.x
	for i in count:
		var w := rng.randf_range(0.05, 0.08)
		var c := rng.randi() % cols.size()
		var b := _part(parent, Vector3(w - 0.004, 0.31, 0.24), Vector3(x + w * 0.5, from.y + 0.155, from.z), _mat("binder%d" % c, cols[c], 0.55))
		_part(parent, Vector3(w * 0.6, 0.1, 0.002), b.position + Vector3(0, 0.05, 0.121), _white())
		x += w


# --- On the desks ---------------------------------------------------------------

## `along` runs with the desk's long side, `across` towards whoever sits there.
static func desk(root: Node3D, along: Vector3, across: Vector3, half: Vector2, top_y: float, layer: int, seed_key: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_key)
	var node := Node3D.new()
	node.basis = Basis(along, Vector3.UP, along.cross(Vector3.UP))
	if node.basis.z.dot(across) < 0.0:
		node.basis = Basis(-along, Vector3.UP, across)
	node.position.y = top_y
	root.add_child(node)
	var black := _mat("bracket", Color(0.12, 0.12, 0.13), 0.4)
	if rng.randf() < 0.5:
		_lamp(node, Vector3(-half.x * 0.82, 0, -half.y * 0.5), rng.randf() < 0.4, layer)
	if rng.randf() < 0.5:   # desk phone, receiver across it
		var p := Vector3(half.x * 0.72, 0, -half.y * 0.45)
		_part(node, Vector3(0.18, 0.04, 0.2), p + Vector3(0, 0.02, 0), black)
		_part(node, Vector3(0.05, 0.035, 0.21), p + Vector3(-0.055, 0.055, 0), black)
		_part(node, Vector3(0.08, 0.004, 0.09), p + Vector3(0.035, 0.042, 0.03), _mat("socket", Color(0.6, 0.59, 0.55)))
	elif half.x > 0.6:
		_binders(node, Vector3(half.x * 0.5, 0, -half.y * 0.55), rng.randi_range(2, 3), rng)
	if rng.randf() < 0.6:   # the machine under the desk, its light still on
		var p := Vector3(half.x * 0.62, 0.23 - top_y, -half.y * 0.2)
		_part(node, Vector3(0.19, 0.43, 0.42), p, black)
		_part(node, Vector3(0.012, 0.012, 0.004), p + Vector3(0.05, 0.16, 0.212),
			RoomFurnish._m("pc_led", Color(0.2, 0.9, 0.45), "", 0.5, 0.2, 2.0))
	_layers(node, layer)


static func _lamp(node: Node3D, p: Vector3, on: bool, layer: int) -> void:
	var metal := _mat("lamp", Color(0.09, 0.13, 0.12), 0.35, 0.5)
	_part(node, Vector3(0.15, 0.02, 0.15), p + Vector3(0, 0.01, 0), metal)
	_part(node, Vector3(0.016, 0.36, 0.016), p + Vector3(-0.0, 0.19, 0.0), metal).rotation.z = 0.12
	_part(node, Vector3(0.24, 0.014, 0.014), p + Vector3(0.09, 0.385, 0.02), metal).rotation.z = 0.15
	var shade := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.035
	c.bottom_radius = 0.085
	c.height = 0.11
	c.radial_segments = 10
	c.rings = 0
	shade.mesh = c
	shade.material_override = metal
	shade.position = p + Vector3(0.2, 0.37, 0.02)
	node.add_child(shade)
	if on:
		_part(node, Vector3(0.09, 0.006, 0.09), p + Vector3(0.2, 0.314, 0.02), RoomFurnish._m("lamp_on", Color(1.0, 0.78, 0.45), "", 0.5, 0.2, 5.0))
		_omni(node, p + Vector3(0.22, 0.27, 0.06), Color(1.0, 0.7, 0.38), 0.9, 2.8, layer)


# --- Small things ---------------------------------------------------------------

static func _mat(key: String, col: Color, rough := 0.7, spec := 0.25) -> ShaderMaterial:
	return RoomFurnish._m("od_" + key, col, "", rough, spec)


static func _white() -> ShaderMaterial:
	return _mat("white", Color(0.82, 0.81, 0.77), 0.5)


static func _part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func _layers(n: Node, layer: int) -> void:
	for v in n.find_children("*", "VisualInstance3D", true, false):
		if not v is Light3D:
			(v as VisualInstance3D).layers = layer


static var _light: StandardMaterial3D

static func _light_mat() -> StandardMaterial3D:
	if _light == null:
		_light = StandardMaterial3D.new()
		_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_light.vertex_color_use_as_albedo = true
		_light.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _light
