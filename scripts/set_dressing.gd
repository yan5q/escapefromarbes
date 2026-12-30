extends Node3D
class_name SetDressing

## Detail pass over the procedurally built level: decals (stains, damp, cracks,
## scuffs, snow), clutter (boxes, papers, plants, bottles, bins, cables),
## radiators under windows, corridor extinguishers + smoke detectors, desk
## props with glowing monitors, entrance mailboxes, lit windows in the city
## ring, streetlamps, snowfall, dust motes, moths, cigarette smoke, breath.
## Deterministic per room (seeded RNG) so the building looks the same each run.

const LAYER_WORLD := 1
const LAYER_CORRIDOR := 2
const LAYER_APARTMENT := 4
const LAYER_ENTRANCE := 8
const LAYER_STAIRS := 16
const LAYER_EXTERIOR := 32
const ALL_LAYERS := 0xFFFFF

const WORLD_SHADER := preload("res://shaders/ps1_snap.gdshader")
const DEC := "res://assets/textures/decals/"
const FX := "res://assets/textures/fx/"
const WALL_IN := 0.095 ## Half wall thickness: inner wall surface offset.
const DOOR_CLEAR := 0.7

var _level: Node3D
var _player: Node3D
var _tex: Dictionary = {}
var _mats: Dictionary = {}
var _moths: Array = [] # [{node, center, phase, speed, radius, lamp_glow}]
var _blink_mat: StandardMaterial3D
var _blink_t := 0.0
var _snow: GPUParticles3D
var _dust: GPUParticles3D
var _snow_field: GPUParticlesCollisionHeightField3D
var _time := 0.0


func _ready() -> void:
	call_deferred("_build")


func _build() -> void:
	_level = get_parent().get_node_or_null("Level") as Node3D
	_player = get_parent().get_node_or_null("Player") as Node3D
	if _level == null:
		return
	for floor_node in _level.get_children():
		if not String(floor_node.name).begins_with("Floor_"):
			continue
		for room in floor_node.get_children():
			if room is Node3D and room.has_meta("rect"):
				_dress_room(room as Node3D)
	_dress_desks(_level)
	_dress_lanterns(_level)
	var city := _level.get_node_or_null("SurroundingCity") as Node3D
	if city:
		_city_windows(city)
		_street_ground(city)
	_streetlamps()
	_snowfall()
	_dust_motes()
	_breath()
	set_process(true)
	apply_settings()
	# Let the story director finish its own scene edits, then merge static geometry.
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.get_environment("ARBES_NO_BATCH") == "":
		StaticBatcher.run(_level)
		StaticBatcher.run(self)


func apply_settings() -> void:
	## Pulled from the GraphicsSettings autoload (if present).
	var gs := get_node_or_null("/root/GraphicsSettings")
	if gs == null:
		return
	if _snow:
		var sn := int(gs.call("get_value", "snow"))
		_snow.emitting = sn > 0
		_snow.visible = sn > 0
		var amt := 8000 if sn == 1 else 22000
		if sn > 0 and _snow.amount != amt:
			_snow.amount = amt
	if _dust:
		var on := int(gs.call("get_value", "dust")) == 1
		_dust.emitting = on
		_dust.visible = on


func _process(delta: float) -> void:
	_time += delta
	# Smoke-detector LEDs: one shared material, blink every ~1.6 s.
	_blink_t += delta
	if _blink_mat:
		var on := fmod(_blink_t, 1.6) < 0.09
		_blink_mat.emission_energy_multiplier = 6.0 if on else 0.15
	for m in _moths:
		var node: Node3D = m["node"]
		var glow: Node3D = m["glow"]
		var lit := glow == null or glow.is_visible_in_tree()
		node.visible = lit
		if not lit:
			continue
		var t: float = _time * float(m["speed"]) + float(m["phase"])
		var r: float = m["radius"]
		node.position = (m["center"] as Vector3) + Vector3(
			sin(t) * r + sin(t * 3.1) * 0.06,
			sin(t * 1.7) * 0.12 + sin(t * 5.3) * 0.03,
			cos(t * 1.13) * r + cos(t * 2.7) * 0.05)
		node.rotation.y = t * 4.0
	if _player and is_instance_valid(_player):
		var cam_pos := _player.global_position + Vector3(0, 1.5, 0)
		if _snow:
			# Tall spawn volume around the player; flakes spawned under a roof are
			# swallowed by the heightfield at once, so only open sky snows.
			_snow.global_position = Vector3(cam_pos.x, cam_pos.y + 7.0, cam_pos.z)
		if _snow_field:
			_snow_field.global_position = Vector3(cam_pos.x, cam_pos.y, cam_pos.z)
		if _dust:
			_dust.global_position = cam_pos


# --- Rooms -----------------------------------------------------------------------

func _room_layer(mat_id: String) -> int:
	match mat_id:
		"entrance_hall":
			return LAYER_ENTRANCE
		"stairs":
			return LAYER_STAIRS
		"corridor":
			return LAYER_CORRIDOR
		"generic_room", "kitchen", "bathroom":
			return LAYER_APARTMENT
		"courtyard_exterior":
			return LAYER_WORLD | LAYER_EXTERIOR
	return LAYER_WORLD


## Rooms whose furniture the story relies on (couches, the cutter's desk).
## Floor spots the story builds on later (x, z, w, d in world metres): a
## collider stands there while the room is dressed so nothing lands on it.
const STORY_RESERVE := {
	"1/room_9": Rect2(0.1, 42.7, 1.7, 1.5),   # GRINDSET's trolley with the box of cans
}
const STORY_ROOMS := ["3/room_1", "2/room_6b", "2/room_5", "0/thinkhome"]


func _chapter() -> int:
	var session := get_node_or_null("/root/GameSession")
	if session and bool(session.get("free_roam")):
		return 1
	var sg := get_node_or_null("/root/SaveGame")
	if sg == null:
		return 1
	var pending: Dictionary = sg.get("pending")
	return int(pending.get("chapter", 1))


func _dress_room(room: Node3D) -> void:
	var mat_id := str(room.get_meta("mat_id", ""))
	if mat_id == "roof":
		return
	var rect: Rect2 = room.get_meta("rect")
	var floor_y: float = room.get_meta("floor_y")
	var ceil_y: float = float(room.get_meta("ceiling_y")) - 0.24
	var openings: Dictionary = room.get_meta("openings", {})
	var floor_index := int(room.get_meta("floor_index", 0))
	var main_hall := floor_index >= 0 and str(room.name) in ["main_corridor", "ground_lvl_corridor"]
	if main_hall:
		# The end wall has a window in it: a painted-on one (night outside), but listed
		# as an opening so the radiator goes under it and nothing else in front.
		openings = openings.duplicate(true)
		var mid := rect.get_center().y
		(openings["east"] as Array).append({"type": "window", "along0": mid - 0.6, "along1": mid + 0.6})
	var layer := _room_layer(mat_id)
	var rng := RandomNumberGenerator.new()
	var key := "%s/%s" % [room.get_meta("floor_index", 0), room.name]
	rng.seed = hash(key)
	# Chapter 2 is the same night, shifted: everything not nailed to the story
	# ends up somewhere else.
	if _chapter() >= 2 and not key in STORY_ROOMS:
		rng.seed = hash(key + "/again")
	var root := Node3D.new()
	root.name = "Dressing"
	room.add_child(root)
	var ctx := {"root": root, "rect": rect, "floor_y": floor_y, "ceil_y": ceil_y,
		"openings": openings, "layer": layer, "rng": rng, "mat_id": mat_id}

	if int(room.get_meta("floor_index", 0)) < 0:
		# Cellar: its own junk / water / cobweb pass, none of the office dressing.
		ctx["dresser"] = self
		CellarDressing.dress(ctx, room)
		return

	if STORY_RESERVE.has(key):
		var r: Rect2 = STORY_RESERVE[key]
		var body := StaticBody3D.new()
		body.name = "StoryReserve"
		body.add_to_group("story_reserve")
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(r.size.x, 1.2, r.size.y)
		cs.shape = bs
		body.add_child(cs)
		room.add_child(body)
		body.global_position = Vector3(r.get_center().x, floor_y + 0.6, r.get_center().y)

	if mat_id == "courtyard_exterior":
		for i in rng.randi_range(2, 4):
			_floor_decal(ctx, "snow_%d" % rng.randi_range(0, 1), rng.randf_range(2.5, 4.5), 1.0)
		if rng.randf() < 0.7:
			_wheelie_bin(ctx, _wall_spot(ctx, 0.5), true)
		FloorClutter.scatter(ctx, room)
		return

	var area := rect.size.x * rect.size.y
	# Clean look: the odd faint stain / scuff, no water damage or cracks.
	if rng.randf() < 0.3:
		_floor_decal(ctx, "stain_%d" % rng.randi_range(0, 2), rng.randf_range(0.5, 1.0), 0.35)
	if rng.randf() < 0.35:
		_wall_decal(ctx, "scuffs", Vector2(rng.randf_range(1.0, 1.8), 0.4), floor_y + 0.2, 0.35)

	_radiators(ctx)
	if main_hall:
		_hall_dressing(ctx, floor_index)
	# Real furniture first (shelves, kitchen run, bathroom fixtures...), so the
	# smaller dressing below and the floor clutter avoid it via its colliders.
	RoomFurnish.furnish(ctx, room)
	RoomFurnish.trim(ctx, room)
	match mat_id:
		"generic_room":
			for i in rng.randi_range(1, 3):
				_floor_paper(ctx)
			for i in rng.randi_range(0, 3):
				_bottle(ctx)
			if rng.randf() < 0.6:
				_wall_cable(ctx)
		"kitchen":
			for i in rng.randi_range(2, 5):
				_bottle(ctx)
		"bathroom":
			pass
		"corridor":
			if area > 12.0:
				if not main_hall:
					_extinguisher(ctx)
				_smoke_detector(ctx)
			for i in rng.randi_range(2, 3 + int(area / 15.0)):
				_floor_paper(ctx)
			for i in rng.randi_range(0, 2):
				_bottle(ctx)
		"stairs":
			pass
		"entrance_hall":
			_mailboxes(ctx)
			for i in rng.randi_range(2, 4):
				_floor_paper(ctx)
	if str(room.name) == "room_6b" or (mat_id == "kitchen" and rng.randf() < 0.5):
		_ashtray_smoke(ctx)
	# Last, so it can avoid everything placed above (via their colliders).
	FloorClutter.scatter(ctx, room)


# --- Placement helpers -------------------------------------------------------------

## Random point along a wall that keeps clear of doors / passages.
## Returns {} if no free spot was found.
func _wall_spot(ctx: Dictionary, margin: float, avoid_windows: bool = false) -> Dictionary:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var openings: Dictionary = ctx["openings"]
	for attempt in 12:
		var side: String = ["north", "south", "east", "west"][rng.randi_range(0, 3)]
		var horiz := side == "north" or side == "south"
		var a0 := rect.position.x if horiz else rect.position.y
		var a1 := rect.end.x if horiz else rect.end.y
		if a1 - a0 < margin * 2.0 + 0.2:
			continue
		var along := rng.randf_range(a0 + margin, a1 - margin)
		if _blocked(openings, side, along, margin, avoid_windows):
			continue
		return _spot_on(rect, side, along)
	return {}


func _blocked(openings: Dictionary, side: String, along: float, margin: float,
		avoid_windows: bool) -> bool:
	for op in openings.get(side, []):
		var t := str(op.get("type", ""))
		if t == "window" and not avoid_windows:
			continue
		if along > float(op["along0"]) - margin - DOOR_CLEAR and along < float(op["along1"]) + margin + DOOR_CLEAR:
			return true
	return false


func _spot_on(rect: Rect2, side: String, along: float) -> Dictionary:
	match side:
		"north":
			return {"side": side, "pos": Vector3(along, 0, rect.position.y + WALL_IN), "normal": Vector3(0, 0, 1)}
		"south":
			return {"side": side, "pos": Vector3(along, 0, rect.end.y - WALL_IN), "normal": Vector3(0, 0, -1)}
		"west":
			return {"side": side, "pos": Vector3(rect.position.x + WALL_IN, 0, along), "normal": Vector3(1, 0, 0)}
		_:
			return {"side": side, "pos": Vector3(rect.end.x - WALL_IN, 0, along), "normal": Vector3(-1, 0, 0)}


## A free corner (both adjoining walls clear of doors near the corner).
func _corner_spot(ctx: Dictionary, size: float) -> Dictionary:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var openings: Dictionary = ctx["openings"]
	var corners := [
		["north", "west", Vector3(rect.position.x, 0, rect.position.y), Vector3(1, 0, 1)],
		["north", "east", Vector3(rect.end.x, 0, rect.position.y), Vector3(-1, 0, 1)],
		["south", "west", Vector3(rect.position.x, 0, rect.end.y), Vector3(1, 0, -1)],
		["south", "east", Vector3(rect.end.x, 0, rect.end.y), Vector3(-1, 0, -1)],
	]
	var start := rng.randi_range(0, 3)
	for i in 4:
		var c: Array = corners[(start + i) % 4]
		var p: Vector3 = c[2]
		var inward: Vector3 = c[3]
		var hz := str(c[0])
		var vt := str(c[1])
		if _blocked(openings, hz, p.x + inward.x * size, size, true):
			continue
		if _blocked(openings, vt, p.z + inward.z * size, size, true):
			continue
		return {"pos": p + inward * (WALL_IN + size * 0.5 + 0.05), "inward": inward}
	return {}


func _yaw_facing(normal: Vector3) -> float:
	return atan2(normal.x, normal.z)


# --- Decals --------------------------------------------------------------------------

func _floor_decal(ctx: Dictionary, tex_name: String, size: float, alpha: float) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var d := Decal.new()
	d.texture_albedo = _texture(DEC + tex_name + ".png")
	d.size = Vector3(size, 0.6, size * rng.randf_range(0.7, 1.0))
	d.modulate = Color(1, 1, 1, alpha)
	d.cull_mask = ctx["layer"]
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.position = Vector3(
		rng.randf_range(rect.position.x + size * 0.4, rect.end.x - size * 0.4),
		float(ctx["floor_y"]),
		rng.randf_range(rect.position.y + size * 0.4, rect.end.y - size * 0.4))
	d.rotation.y = rng.randf() * TAU
	(ctx["root"] as Node3D).add_child(d)


func _wall_decal(ctx: Dictionary, tex_name: String, size: Vector2, center_y: float,
		alpha: float, from_ceiling: bool = false) -> void:
	var spot := _wall_spot(ctx, size.x * 0.5, true)
	if spot.is_empty():
		return
	var n: Vector3 = spot["normal"]
	var d := Decal.new()
	d.texture_albedo = _texture(DEC + tex_name + ".png")
	d.size = Vector3(size.x, 0.4, size.y)
	d.modulate = Color(1, 1, 1, alpha)
	d.albedo_mix = 0.75
	d.cull_mask = ctx["layer"]
	d.normal_fade = 0.3
	# Decal projects along its local -Y: aim -Y into the wall, local +Z = down.
	var y_axis := n
	var z_axis := Vector3.DOWN
	var x_axis := y_axis.cross(z_axis).normalized()
	d.basis = Basis(x_axis, y_axis, z_axis)
	var pos: Vector3 = spot["pos"]
	pos.y = center_y
	if from_ceiling:
		# Hang from the ceiling line: top edge of the decal at center_y + 0.6.
		pos.y = center_y + 0.6 - size.y * 0.5
	d.position = pos
	(ctx["root"] as Node3D).add_child(d)


# --- Clutter ---------------------------------------------------------------------------

func _corner_boxes(ctx: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var spot := _corner_spot(ctx, 0.6)
	if spot.is_empty():
		return
	var base: Vector3 = spot["pos"]
	base.y = float(ctx["floor_y"])
	var y := 0.0
	var count := rng.randi_range(1, 3)
	var body := StaticBody3D.new()
	(ctx["root"] as Node3D).add_child(body)
	for i in count:
		var size := Vector3(rng.randf_range(0.42, 0.6), rng.randf_range(0.3, 0.42), rng.randf_range(0.36, 0.5))
		if i > 0:
			size *= 0.85
		var b := _box_mesh(ctx, size, "cardboard", base + Vector3(rng.randf_range(-0.05, 0.05), y + size.y * 0.5, rng.randf_range(-0.05, 0.05)))
		b.rotation.y = rng.randf_range(-0.3, 0.3)
		# Packing tape.
		_child_box(b, Vector3(size.x * 1.002, 0.004, 0.06), Vector3(0, size.y * 0.5, 0),
			_mat_color("tape", Color(0.62, 0.5, 0.32), 0.4, 0.2), ctx["layer"])
		y += size.y
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.6, y, 0.55)
	shape.shape = bs
	shape.position = base + Vector3(0, y * 0.5, 0)
	body.add_child(shape)


func _floor_paper(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	var rng: RandomNumberGenerator = ctx["rng"]
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.21, 0.297)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	mi.material_override = _mat_tex("paper_%d" % rng.randi_range(0, 2), DEC + "paper_%d.png" % rng.randi_range(0, 2), 0.8)
	mi.position = Vector3(rng.randf_range(rect.position.x + 0.4, rect.end.x - 0.4),
		float(ctx["floor_y"]) + 0.004 + rng.randf() * 0.002,
		rng.randf_range(rect.position.y + 0.4, rect.end.y - 0.4))
	mi.rotation.y = rng.randf() * TAU
	mi.layers = ctx["layer"]
	(ctx["root"] as Node3D).add_child(mi)


func _corner_plant(ctx: Dictionary) -> void:
	var spot := _corner_spot(ctx, 0.4)
	if spot.is_empty():
		return
	var rng: RandomNumberGenerator = ctx["rng"]
	var base: Vector3 = spot["pos"]
	base.y = float(ctx["floor_y"])
	var node := Node3D.new()
	node.position = base
	(ctx["root"] as Node3D).add_child(node)
	var pot := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.12
	cyl.height = 0.3
	cyl.radial_segments = 8
	cyl.rings = 1
	pot.mesh = cyl
	pot.position.y = 0.15
	pot.material_override = _mat_color("terracotta", Color(0.55, 0.27, 0.17), 0.7)
	pot.layers = ctx["layer"]
	node.add_child(pot)
	var leaf_mat := _leaf_material()
	var h := rng.randf_range(0.6, 1.1)
	for i in 3:
		var leaves := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(h * 0.9, h)
		leaves.mesh = q
		leaves.position.y = 0.28 + h * 0.5
		leaves.rotation.y = float(i) * PI / 3.0 + rng.randf() * 0.3
		leaves.material_override = leaf_mat
		leaves.layers = ctx["layer"]
		node.add_child(leaves)


func _bottle(ctx: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var spot := _wall_spot(ctx, 0.3)
	if spot.is_empty():
		return
	var pos: Vector3 = spot["pos"] + (spot["normal"] as Vector3) * rng.randf_range(0.1, 0.45)
	pos.y = float(ctx["floor_y"])
	var col: Color = [Color(0.12, 0.32, 0.12), Color(0.36, 0.2, 0.06), Color(0.55, 0.6, 0.58)][rng.randi_range(0, 2)]
	var node := Node3D.new()
	node.position = pos
	(ctx["root"] as Node3D).add_child(node)
	var lying := rng.randf() < 0.35
	var body := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.033
	c.bottom_radius = 0.033
	c.height = 0.2
	c.radial_segments = 8
	c.rings = 1
	body.mesh = c
	var neck := MeshInstance3D.new()
	var cn := CylinderMesh.new()
	cn.top_radius = 0.013
	cn.bottom_radius = 0.03
	cn.height = 0.08
	cn.radial_segments = 6
	cn.rings = 1
	neck.mesh = cn
	var m := _mat_color("glass_%s" % col.to_html(), col, 0.08, 0.7)
	body.material_override = m
	neck.material_override = m
	body.layers = ctx["layer"]
	neck.layers = ctx["layer"]
	node.add_child(body)
	node.add_child(neck)
	if lying:
		node.rotation = Vector3(PI * 0.5, rng.randf() * TAU, 0)
		node.position.y += 0.033
		body.position.y = 0.0
		neck.position.y = 0.14
	else:
		body.position.y = 0.1
		neck.position.y = 0.24


func _bin(ctx: Dictionary) -> void:
	var spot := _wall_spot(ctx, 0.3)
	if spot.is_empty():
		return
	var pos: Vector3 = spot["pos"] + (spot["normal"] as Vector3) * 0.22
	pos.y = float(ctx["floor_y"]) + 0.2
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.17
	c.bottom_radius = 0.14
	c.height = 0.4
	c.radial_segments = 10
	c.rings = 1
	mi.mesh = c
	mi.position = pos
	mi.material_override = _mat_color("bin", Color(0.16, 0.17, 0.18), 0.45, 0.4)
	mi.layers = ctx["layer"]
	(ctx["root"] as Node3D).add_child(mi)
	# Crumpled paper sticking out.
	var ball := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.07
	s.height = 0.12
	s.radial_segments = 5
	s.rings = 3
	ball.mesh = s
	ball.position = pos + Vector3(0.04, 0.2, 0.0)
	ball.material_override = _mat_color("paper_ball", Color(0.85, 0.83, 0.78), 0.9)
	ball.layers = ctx["layer"]
	(ctx["root"] as Node3D).add_child(ball)


func _wall_cable(ctx: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var spot := _wall_spot(ctx, 1.2)
	if spot.is_empty():
		return
	var n: Vector3 = spot["normal"]
	var length := rng.randf_range(1.2, 2.4)
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(length, 0.012, 0.012)
	mi.mesh = b
	var pos: Vector3 = spot["pos"] + n * 0.03
	pos.y = float(ctx["floor_y"]) + 0.006
	mi.position = pos
	mi.rotation.y = _yaw_facing(n)
	mi.material_override = _mat_color("cable", Color(0.04, 0.04, 0.045), 0.5, 0.4)
	mi.layers = ctx["layer"]
	(ctx["root"] as Node3D).add_child(mi)


func _radiators(ctx: Dictionary) -> void:
	## Classic ribbed cast-iron radiator under every window.
	var rect: Rect2 = ctx["rect"]
	var openings: Dictionary = ctx["openings"]
	for side in openings:
		for op in openings[side]:
			if str(op.get("type", "")) != "window":
				continue
			var a0 := float(op["along0"])
			var a1 := float(op["along1"])
			var width := clampf((a1 - a0) * 0.75, 0.6, 1.4)
			var spot := _spot_on(rect, str(side), (a0 + a1) * 0.5)
			var n: Vector3 = spot["normal"]
			var node := Node3D.new()
			node.position = (spot["pos"] as Vector3) + n * 0.09 \
				+ Vector3(0, float(ctx["floor_y"]) + float(op.get("base_h", 0.0)) + 0.14, 0)
			node.rotation.y = _yaw_facing(n)
			(ctx["root"] as Node3D).add_child(node)
			var m := _mat_color("radiator", Color(0.82, 0.8, 0.74), 0.38, 0.45)
			var fins := int(width / 0.065)
			for i in fins:
				var fin := MeshInstance3D.new()
				var fb := BoxMesh.new()
				fb.size = Vector3(0.045, 0.56, 0.1)
				fin.mesh = fb
				fin.position = Vector3(-width * 0.5 + (float(i) + 0.5) * width / float(fins), 0.28, 0)
				fin.material_override = m
				fin.layers = ctx["layer"]
				node.add_child(fin)
			for y in [0.04, 0.52]:
				var pipe := MeshInstance3D.new()
				var pb := BoxMesh.new()
				pb.size = Vector3(width, 0.05, 0.05)
				pipe.mesh = pb
				pipe.position = Vector3(0, y, 0)
				pipe.material_override = m
				pipe.layers = ctx["layer"]
				node.add_child(pipe)
			# Valve.
			var valve := MeshInstance3D.new()
			var vb := BoxMesh.new()
			vb.size = Vector3(0.06, 0.08, 0.06)
			valve.mesh = vb
			valve.position = Vector3(width * 0.5 + 0.06, 0.48, 0)
			valve.material_override = _mat_color("brass", Color(0.6, 0.45, 0.2), 0.3, 0.6)
			valve.layers = ctx["layer"]
			node.add_child(valve)


## The real hallway's end wall and clutter: window, extinguisher, bin, notices by the
## doors, a doormat, and on some floors cardboard and shelf boards nobody took out.
func _hall_dressing(ctx: Dictionary, floor_index: int) -> void:
	var rect: Rect2 = ctx["rect"]
	var root: Node3D = ctx["root"]
	var fy: float = ctx["floor_y"]
	var layer: int = ctx["layer"]
	var openings: Dictionary = ctx["openings"]
	var mid := rect.get_center().y
	# Own dice, so the rest of the room keeps the layout its seed gave it.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("hall%d" % floor_index)

	var paint := _mat_color("hall_paint", Color(0.8, 0.79, 0.73), 0.45, 0.35)
	var night := _mat_color("hall_night", Color(0.012, 0.016, 0.026), 0.12, 0.6)
	var vine := _mat_color("hall_vine", Color(0.07, 0.085, 0.11), 0.35, 0.5)
	var win := Node3D.new()
	win.position = _spot_on(rect, "east", mid)["pos"] + Vector3(-0.045, fy + 1.0, 0)   # outer walls carry an extra plaster skin
	win.rotation.y = -PI * 0.5
	root.add_child(win)
	_child_box(win, Vector3(1.1, 2.0, 0.02), Vector3(0, 1.0, 0.01), night, layer)
	for x in [-0.55, 0.0, 0.55]:
		_child_box(win, Vector3(0.09, 2.08, 0.07), Vector3(x, 1.0, 0.035), paint, layer)
	for y in [0.0, 1.32, 2.0]:
		_child_box(win, Vector3(1.19, 0.09, 0.075), Vector3(0, y, 0.037), paint, layer)
	_child_box(win, Vector3(1.32, 0.05, 0.16), Vector3(0, -0.06, 0.06), paint, layer)
	_child_box(win, Vector3(1.36, 0.07, 0.11), Vector3(0, 2.09, 0.05), paint, layer)
	# Etched curls in the upper panes.
	for side in [-1.0, 1.0]:
		for i in 7:
			var t := float(i) / 6.0
			var leaf := _child_box(win, Vector3(0.02, 0.13, 0.004),
				Vector3(side * (0.28 + 0.14 * sin(t * 5.0)), 1.42 + t * 0.46, 0.022), vine, layer)
			leaf.rotation.z = side * cos(t * 5.0) * 1.1

	_extinguisher(ctx, _spot_on(rect, "east", mid + 1.0))
	_wheelie_bin(ctx, _spot_on(rect, "east", mid - 1.0), false)

	# Doors: a notice beside each; a doormat in front of one.
	var paper := _mat_color("hall_paper", Color(0.78, 0.77, 0.72), 0.8, 0.1)
	var ink := _mat_color("hall_ink", Color(0.3, 0.3, 0.32), 0.8, 0.1)
	var doors: Array = []
	for side in ["north", "south"]:
		for op in openings[side]:
			if str(op.get("type", "")) == "door":
				doors.append([side, (float(op["along0"]) + float(op["along1"])) * 0.5])
	for d in doors:
		var spot := _spot_on(rect, d[0], float(d[1]) - 1.12)
		if _blocked(openings, d[0], float(d[1]) - 1.12, -DOOR_CLEAR, false) and rng.randf() < 0.25:
			continue
		var note := Node3D.new()
		note.position = spot["pos"] + Vector3(0, fy + 1.55, 0)
		note.rotation.y = _yaw_facing(spot["normal"])
		root.add_child(note)
		_child_box(note, Vector3(0.21, 0.3, 0.008), Vector3(0, 0, 0.004), paper, layer)
		for i in 5:
			_child_box(note, Vector3(0.15 - 0.03 * (i % 2), 0.008, 0.002), Vector3(0, 0.09 - 0.04 * i, 0.009), ink, layer)
	if not doors.is_empty():
		var d: Array = doors[rng.randi_range(0, doors.size() - 1)]
		var spot := _spot_on(rect, d[0], d[1])
		var mat := Node3D.new()
		mat.name = "Doormat"
		mat.position = spot["pos"] + (spot["normal"] as Vector3) * 0.3 + Vector3(0, fy, 0)
		mat.rotation.y = _yaw_facing(spot["normal"])
		root.add_child(mat)
		_half_disc(mat, 0.46, 0.066, _mat_color("mat_rubber", Color(0.035, 0.035, 0.04), 0.7, 0.3), layer)
		_half_disc(mat, 0.34, 0.071, _mat_color("mat_coir", Color(0.42, 0.31, 0.17), 0.95, 0.05), layer)

	if floor_index % 2 == 1:
		var at := _wall_spot(ctx, 0.7, true)
		if not at.is_empty():
			_cardboard(root, at, fy, layer)
		at = _wall_spot(ctx, 0.6, true)
		if not at.is_empty():
			var white := _mat_color("hall_board", Color(0.82, 0.82, 0.8), 0.4, 0.4)
			var pile := Node3D.new()
			pile.name = "ShelfBoards"
			pile.position = at["pos"] + (at["normal"] as Vector3) * 0.32 + Vector3(0, fy + 0.03, 0)
			pile.rotation.y = _yaw_facing(at["normal"])
			root.add_child(pile)
			for i in 3:
				_child_box(pile, Vector3(0.8, 0.022, 0.42), Vector3(0.03 * i, 0.03 + 0.04 * i, 0.02 * (i % 2)), white, layer).rotation.y = 0.06 * i
			_prop_collider(pile, Vector3(0.85, 0.14, 0.45), Vector3(0, 0.07, 0))


## Flattened furniture boxes, torn at the bottom, leaning on the wall.
func _cardboard(root: Node3D, spot: Dictionary, fy: float, layer: int) -> void:
	var node := Node3D.new()
	node.name = "Cardboard"
	node.position = spot["pos"] + Vector3(0, fy + 0.03, 0)
	node.rotation.y = _yaw_facing(spot["normal"])
	root.add_child(node)
	var face := _mat_color("card_a", Color(0.5, 0.39, 0.27), 0.92, 0.08)
	var dark := _mat_color("card_b", Color(0.38, 0.29, 0.2), 0.95, 0.05)
	for c in [[-0.2, 1.75, 0.5, 0.3, face], [0.24, 1.65, 0.34, 0.2, dark], [0.05, 0.75, 0.42, 0.42, face]]:
		var h: float = c[1]
		var out: float = c[3]
		# Foot stands `out` from the wall, top edge rests on it.
		var lean := asin(out / h)
		var sheet := _child_box(node, Vector3(c[2], h, 0.07),
			Vector3(c[0], cos(lean) * h * 0.5, out * 0.5 + 0.05), c[4], layer)
		sheet.rotation.x = -lean
		for i in 3:
			var flap := _child_box(sheet, Vector3(float(c[2]) * 0.3, 0.16, 0.012),
				Vector3((i - 1) * float(c[2]) * 0.33, -h * 0.5 + 0.09, 0.045), dark if c[4] == face else face, layer)
			if i == 0 and c[4] == dark:
				_child_box(sheet, Vector3(0.1, 0.24, 0.004), Vector3(0.08, 0.25, 0.037),
					_mat_color("hall_paper", Color(0.78, 0.77, 0.72), 0.8, 0.1), layer)   # shipping label
			flap.rotation = Vector3(-0.35 - 0.1 * i, 0, 0.25 * (i - 1))
	_prop_collider(node, Vector3(0.95, 1.7, 0.36), Vector3(0, 0.85, 0.2))


func _prop_collider(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = pos
	body.add_child(shape)
	parent.add_child(body)


## Flat half circle at height y, straight edge on local z = 0, round side to +z.
func _half_disc(parent: Node3D, r: float, y: float, mat: Material, layer: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in 10:
		for a in [-1.0, PI * i / 10.0, PI * (i + 1) / 10.0]:
			st.add_vertex(Vector3(0, y, 0) if a < 0.0 else Vector3(cos(a) * r, y, sin(a) * r))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.layers = layer
	parent.add_child(mi)


func _extinguisher(ctx: Dictionary, spot: Dictionary = {}) -> void:
	if spot.is_empty():
		spot = _wall_spot(ctx, 0.4)
	if spot.is_empty():
		return
	var n: Vector3 = spot["normal"]
	var node := Node3D.new()
	node.position = (spot["pos"] as Vector3) + n * 0.1 + Vector3(0, float(ctx["floor_y"]) + 0.75, 0)
	node.rotation.y = _yaw_facing(n)
	(ctx["root"] as Node3D).add_child(node)
	var red := _mat_color("ext_red", Color(0.62, 0.05, 0.04), 0.3, 0.55)
	var black := _mat_color("ext_black", Color(0.05, 0.05, 0.05), 0.5, 0.3)
	var body := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.075
	c.bottom_radius = 0.075
	c.height = 0.48
	c.radial_segments = 10
	c.rings = 1
	body.mesh = c
	body.material_override = red
	body.layers = ctx["layer"]
	node.add_child(body)
	var head := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.06, 0.08, 0.12)
	head.mesh = hb
	head.position = Vector3(0, 0.28, 0.02)
	head.material_override = black
	head.layers = ctx["layer"]
	node.add_child(head)
	var hose := MeshInstance3D.new()
	var hs := BoxMesh.new()
	hs.size = Vector3(0.025, 0.3, 0.025)
	hose.mesh = hs
	hose.position = Vector3(0.07, 0.12, 0.05)
	hose.rotation.z = 0.25
	hose.material_override = black
	hose.layers = ctx["layer"]
	node.add_child(hose)
	# Sign above it.
	var sign := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.2, 0.2, 0.01)
	sign.mesh = sb
	sign.position = Vector3(0, 0.62, -0.07)
	sign.material_override = _mat_color("ext_sign", Color(0.75, 0.08, 0.06), 0.5, 0.3, 0.6)
	sign.layers = ctx["layer"]
	node.add_child(sign)


func _smoke_detector(ctx: Dictionary) -> void:
	var rect: Rect2 = ctx["rect"]
	var y: float = float(ctx["ceil_y"])
	var pos := Vector3(rect.get_center().x, y - 0.02, rect.get_center().y)
	var rng: RandomNumberGenerator = ctx["rng"]
	pos.x += rng.randf_range(-0.3, 0.3) * rect.size.x
	pos.z += rng.randf_range(-0.3, 0.3) * rect.size.y
	var disc := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.06
	c.bottom_radius = 0.065
	c.height = 0.035
	c.radial_segments = 10
	c.rings = 1
	disc.mesh = c
	disc.position = pos
	disc.material_override = _mat_color("detector", Color(0.9, 0.89, 0.86), 0.6)
	disc.layers = ctx["layer"]
	(ctx["root"] as Node3D).add_child(disc)
	var led := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.008
	s.height = 0.016
	s.radial_segments = 4
	s.rings = 2
	led.mesh = s
	led.position = pos + Vector3(0.03, -0.02, 0)
	if _blink_mat == null:
		_blink_mat = StandardMaterial3D.new()
		_blink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blink_mat.albedo_color = Color(1.0, 0.1, 0.05)
		_blink_mat.emission_enabled = true
		_blink_mat.emission = Color(1.0, 0.08, 0.04)
	led.material_override = _blink_mat
	(ctx["root"] as Node3D).add_child(led)


func _mailboxes(ctx: Dictionary) -> void:
	var spot := _wall_spot(ctx, 0.9)
	if spot.is_empty():
		return
	var n: Vector3 = spot["normal"]
	var node := Node3D.new()
	node.position = (spot["pos"] as Vector3) + n * 0.08 + Vector3(0, float(ctx["floor_y"]) + 1.2, 0)
	node.rotation.y = _yaw_facing(n)
	(ctx["root"] as Node3D).add_child(node)
	var rng: RandomNumberGenerator = ctx["rng"]
	var metal := _mat_color("mailbox", Color(0.32, 0.3, 0.26), 0.35, 0.6)
	var slot := _mat_color("mail_slot", Color(0.04, 0.04, 0.04), 0.6)
	var label := _mat_color("mail_label", Color(0.85, 0.83, 0.75), 0.8)
	for row in 2:
		for col in 5:
			var p := Vector3(-0.6 + col * 0.3, row * 0.34, 0)
			_child_box(node, Vector3(0.28, 0.32, 0.14), p, metal, ctx["layer"])
			_child_box(node, Vector3(0.18, 0.015, 0.01), p + Vector3(0, 0.09, 0.07), slot, ctx["layer"])
			if rng.randf() < 0.7:
				_child_box(node, Vector3(0.1, 0.035, 0.01), p + Vector3(0, -0.05, 0.072), label, ctx["layer"])


func _wheelie_bin(ctx: Dictionary, spot: Dictionary, outside: bool) -> void:
	if spot.is_empty():
		return
	var rng: RandomNumberGenerator = ctx["rng"]
	var n: Vector3 = spot["normal"]
	var node := Node3D.new()
	node.position = (spot["pos"] as Vector3) + n * 0.42 + Vector3(0, float(ctx["floor_y"]), 0)
	node.rotation.y = _yaw_facing(n) + rng.randf_range(-0.2, 0.2)
	(ctx["root"] as Node3D).add_child(node)
	var col: Color = [Color(0.1, 0.25, 0.14), Color(0.08, 0.08, 0.09), Color(0.12, 0.2, 0.42)][rng.randi_range(0, 2) if outside else 1]
	var m := _mat_color("wbin_%s" % col.to_html(), col, 0.5, 0.35)
	_child_box(node, Vector3(0.58, 0.95, 0.7), Vector3(0, 0.52, 0), m, ctx["layer"])
	_child_box(node, Vector3(0.62, 0.05, 0.76), Vector3(0, 1.02, 0.01), m, ctx["layer"])
	if outside:
		# Snow cap on the lid.
		_child_box(node, Vector3(0.56, 0.04, 0.68), Vector3(0, 1.065, 0.01),
			_mat_color("snow", Color(0.86, 0.9, 0.96), 0.7, 0.3), ctx["layer"])
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.6, 1.05, 0.72)
	shape.shape = bs
	shape.position = Vector3(0, 0.52, 0)
	body.add_child(shape)
	node.add_child(body)


func _ashtray_smoke(ctx: Dictionary) -> void:
	## Ashtray with a smouldering cigarette on the floor by a wall (or on a desk).
	var spot := _wall_spot(ctx, 0.4)
	if spot.is_empty():
		return
	var pos: Vector3 = spot["pos"] + (spot["normal"] as Vector3) * 0.35
	pos.y = float(ctx["floor_y"])
	var node := Node3D.new()
	node.position = pos
	(ctx["root"] as Node3D).add_child(node)
	var tray := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.07
	c.bottom_radius = 0.06
	c.height = 0.03
	c.radial_segments = 10
	c.rings = 1
	tray.mesh = c
	tray.position.y = 0.015
	tray.material_override = _mat_color("ashtray_glass", Color(0.3, 0.34, 0.34), 0.1, 0.6)
	tray.layers = ctx["layer"]
	node.add_child(tray)
	_child_box(node, Vector3(0.08, 0.008, 0.008), Vector3(0.03, 0.035, 0), _mat_color("cig", Color(0.92, 0.9, 0.85), 0.8), ctx["layer"])
	var tip := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.008, 0.009, 0.009)
	tip.mesh = tb
	tip.position = Vector3(0.074, 0.035, 0)
	var tip_mat := StandardMaterial3D.new()
	tip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tip_mat.albedo_color = Color(1.0, 0.4, 0.1)
	tip_mat.emission_enabled = true
	tip_mat.emission = Color(1.0, 0.35, 0.05)
	tip_mat.emission_energy_multiplier = 4.0
	tip.material_override = tip_mat
	node.add_child(tip)
	var smoke := GPUParticles3D.new()
	smoke.amount = 40
	smoke.lifetime = 5.0
	smoke.position = Vector3(0.074, 0.05, 0)
	smoke.visibility_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.5, 2))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.14
	pm.gravity = Vector3(0, 0.04, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 1.6
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.12
	pm.scale_min = 0.05
	pm.scale_max = 0.08
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(1, 1.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var grad := Gradient.new()
	grad.set_color(0, Color(0.8, 0.8, 0.82, 0.0))
	grad.set_color(1, Color(0.8, 0.8, 0.82, 0.0))
	grad.add_point(0.15, Color(0.8, 0.8, 0.82, 0.35))
	grad.add_point(0.6, Color(0.8, 0.8, 0.82, 0.15))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	smoke.process_material = pm
	smoke.draw_pass_1 = _billboard_quad(FX + "puff.png", 0.5, false, true)
	smoke.layers = ctx["layer"]
	node.add_child(smoke)


# --- Desks ------------------------------------------------------------------------------

func _dress_desks(n: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var desks: Array = []
	_find_named(n, "Desk", desks)
	for desk in desks:
		var dn := desk as Node3D
		# Story desks (MacBooks, cutter) keep their staged props untouched.
		var room := dn.get_parent()
		if room and (room.find_child("MacBook*", true, false) or room.find_child("BloodyCardboardCutter", true, false)):
			continue
		var top: MeshInstance3D = null
		for c in dn.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
				top = c
				break
		if top == null:
			continue
		var size := ((top.mesh as BoxMesh).size)
		var top_y := top.position.y + size.y * 0.5
		var layer := (top as MeshInstance3D).layers
		var long_x := size.x >= size.z
		var hw := (size.x if long_x else size.z) * 0.5
		var hd := (size.z if long_x else size.x) * 0.5
		var along := Vector3(1, 0, 0) if long_x else Vector3(0, 0, 1)
		var across := Vector3(0, 0, 1) if long_x else Vector3(1, 0, 0)
		var root := Node3D.new()
		root.name = "DeskProps"
		dn.add_child(root)
		OfficeDetail.desk(root, along, across, Vector2(hw, hd), top_y, layer, str(dn.get_path()))
		if rng.randf() < 0.6:
			_monitor(root, along * rng.randf_range(-hw * 0.3, hw * 0.3) - across * hd * 0.45 + Vector3(0, top_y, 0),
				atan2(across.x, across.z), layer, rng)
		if rng.randf() < 0.75:
			_mug(root, along * rng.randf_range(hw * 0.4, hw * 0.8) + across * rng.randf_range(-hd * 0.3, hd * 0.4) + Vector3(0, top_y, 0), layer, rng)
		if rng.randf() < 0.65:
			for i in rng.randi_range(1, 4):
				var p := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(0.21, 0.297)
				q.orientation = PlaneMesh.FACE_Y
				p.mesh = q
				p.material_override = _mat_tex("paper_desk_%d" % (i % 3), DEC + "paper_%d.png" % (i % 3), 0.8)
				p.position = along * rng.randf_range(-hw * 0.8, -hw * 0.3) + across * rng.randf_range(-hd * 0.2, hd * 0.4) + Vector3(0, top_y + 0.002 + i * 0.002, 0)
				p.rotation.y = rng.randf_range(-0.4, 0.4)
				p.layers = layer
				root.add_child(p)


func _monitor(parent: Node3D, pos: Vector3, yaw: float, layer: int, rng: RandomNumberGenerator) -> void:
	var node := Node3D.new()
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var plastic := _mat_color("monitor", Color(0.07, 0.07, 0.08), 0.45, 0.4)
	_child_box(node, Vector3(0.22, 0.015, 0.16), Vector3(0, 0.008, 0), plastic, layer)
	_child_box(node, Vector3(0.04, 0.22, 0.03), Vector3(0, 0.12, -0.02), plastic, layer)
	_child_box(node, Vector3(0.56, 0.34, 0.03), Vector3(0, 0.36, 0), plastic, layer)
	var on := rng.randf() < 0.7
	var screen := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.52, 0.3)
	screen.mesh = q
	screen.position = Vector3(0, 0.36, 0.016)
	if on:
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_texture = _texture(DEC + "screen_%d.png" % rng.randi_range(0, 2))
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		sm.emission_enabled = true
		sm.emission_texture = sm.albedo_texture
		sm.emission_energy_multiplier = 1.6
		screen.material_override = sm
		var glow := OmniLight3D.new()
		glow.light_color = Color(0.55, 0.7, 1.0)
		glow.light_energy = 0.5
		glow.omni_range = 1.8
		glow.omni_attenuation = 2.0
		glow.light_cull_mask = layer
		glow.light_volumetric_fog_energy = 0.0
		glow.position = Vector3(0, 0.36, 0.25)
		glow.distance_fade_enabled = true
		glow.distance_fade_begin = 14.0
		glow.distance_fade_length = 4.0
		node.add_child(glow)
	else:
		screen.material_override = _mat_color("screen_off", Color(0.02, 0.025, 0.03), 0.1, 0.7)
	screen.layers = layer
	node.add_child(screen)
	# Keyboard.
	_child_box(node, Vector3(0.44, 0.02, 0.14), Vector3(0, 0.01, 0.3), _mat_color("keyboard", Color(0.12, 0.12, 0.13), 0.6), layer)


func _mug(parent: Node3D, pos: Vector3, layer: int, rng: RandomNumberGenerator) -> void:
	var col: Color = [Color(0.85, 0.84, 0.8), Color(0.55, 0.12, 0.1), Color(0.15, 0.25, 0.45), Color(0.12, 0.12, 0.12)][rng.randi_range(0, 3)]
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.042
	c.bottom_radius = 0.038
	c.height = 0.1
	c.radial_segments = 10
	c.rings = 1
	mi.mesh = c
	mi.position = pos + Vector3(0, 0.05, 0)
	mi.material_override = _mat_color("mug_%s" % col.to_html(), col, 0.3, 0.5)
	mi.layers = layer
	parent.add_child(mi)
	var handle := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.02, 0.06, 0.012)
	handle.mesh = hb
	handle.position = pos + Vector3(0.05, 0.05, 0)
	handle.material_override = mi.material_override
	handle.layers = layer
	parent.add_child(handle)
	var coffee := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.037
	cc.bottom_radius = 0.037
	cc.height = 0.002
	cc.radial_segments = 10
	cc.rings = 1
	coffee.mesh = cc
	coffee.position = pos + Vector3(0, 0.088, 0)
	coffee.material_override = _mat_color("coffee", Color(0.12, 0.06, 0.03), 0.05, 0.6)
	coffee.layers = layer
	parent.add_child(coffee)


# --- Lanterns: moths -----------------------------------------------------------------------

func _dress_lanterns(n: Node) -> void:
	var lanterns: Array = []
	_find_named(n, "BallLantern", lanterns)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var moth_mat := StandardMaterial3D.new()
	moth_mat.albedo_color = Color(0.25, 0.22, 0.18)
	moth_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	moth_mat.roughness = 1.0
	for l in lanterns:
		var lantern := l as Node3D
		var glow := lantern.get_node_or_null("Glow") as Node3D
		for i in rng.randi_range(2, 4):
			var moth := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.035, 0.025)
			moth.mesh = q
			moth.material_override = moth_mat
			moth.set_meta("no_batch", true)
			lantern.add_child(moth)
			_moths.append({"node": moth, "glow": glow, "center": Vector3(0, -0.05, 0),
				"phase": rng.randf() * TAU, "speed": rng.randf_range(1.6, 3.2),
				"radius": rng.randf_range(0.28, 0.45)})


# --- Exterior ---------------------------------------------------------------------------------

func _city_windows(city: Node3D) -> void:
	## Lit / dark window grids on the faces of the black city ring that look at us.
	var center := Vector3(13.0, 0.0, 22.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.5)
	mm.mesh = q
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for c in city.get_children():
		if not (c is MeshInstance3D) or not ((c as MeshInstance3D).mesh is BoxMesh):
			continue
		var mi := c as MeshInstance3D
		var size := (mi.mesh as BoxMesh).size
		if size.y < 6.0 or size.y > 40.0 or size.x > 150.0 and size.z > 150.0:
			continue
		var p := mi.global_position
		var lo := p - size * 0.5
		var hi := p + size * 0.5
		var faces: Array = []
		if hi.x < center.x:
			faces.append([Vector3(hi.x + 0.05, 0, 0), Vector3(1, 0, 0), lo.z, hi.z, true])
		if lo.x > center.x:
			faces.append([Vector3(lo.x - 0.05, 0, 0), Vector3(-1, 0, 0), lo.z, hi.z, true])
		if hi.z < center.z:
			faces.append([Vector3(0, 0, hi.z + 0.05), Vector3(0, 0, 1), lo.x, hi.x, false])
		if lo.z > center.z:
			faces.append([Vector3(0, 0, lo.z - 0.05), Vector3(0, 0, -1), lo.x, hi.x, false])
		for f in faces:
			var n: Vector3 = f[1]
			var a0: float = f[2]
			var a1: float = f[3]
			var along_z: bool = f[4]
			var basis := Basis.looking_at(-n, Vector3.UP)
			var storey := 3.4
			var floors := int((size.y - 2.0) / storey)
			var cols := int((a1 - a0 - 2.0) / 3.2)
			for fl in floors:
				var y := lo.y + 2.2 + fl * storey
				for col in cols:
					var a := a0 + 1.6 + (float(col) + 0.5) * (a1 - a0 - 3.2) / float(cols)
					var pos: Vector3 = f[0]
					if along_z:
						pos.z = a
					else:
						pos.x = a
					pos.y = y
					var roll := rng.randf()
					var col_c: Color
					if roll < 0.22:
						col_c = Color(1.0, 0.72, 0.38) * rng.randf_range(0.7, 1.15)
					elif roll < 0.27:
						col_c = Color(0.45, 0.6, 1.0) * rng.randf_range(0.5, 0.9) # TV glow
					elif roll < 0.3:
						col_c = Color(1.0, 0.92, 0.8) * rng.randf_range(0.8, 1.1)
					else:
						col_c = Color(0.025, 0.03, 0.04)
					xforms.append(Transform3D(basis, pos))
					colors.append(col_c)
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "CityWindows"
	mmi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.layers = LAYER_EXTERIOR
	add_child(mmi)


func _street_ground(city: Node3D) -> void:
	## Swap the unlit black ground slab for wet, lit asphalt with snow patches.
	var best: MeshInstance3D = null
	var best_area := 0.0
	for c in city.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			var s := ((c as MeshInstance3D).mesh as BoxMesh).size
			if s.y < 1.0 and s.x * s.z > best_area:
				best_area = s.x * s.z
				best = c
	if best == null:
		return
	var m := ShaderMaterial.new()
	m.shader = WORLD_SHADER
	m.set_shader_parameter("albedo_color", Color(0.07, 0.07, 0.08))
	m.set_shader_parameter("roughness", 0.22)
	m.set_shader_parameter("specular", 0.5)
	m.set_shader_parameter("grime_amount", 1.0)
	m.set_shader_parameter("grime_scale", 0.08)
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.generate_mipmaps = true
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	nt.noise = noise
	m.set_shader_parameter("grime_texture", nt)
	best.material_override = m
	best.layers = LAYER_EXTERIOR | LAYER_WORLD
	_ground_y = best.global_position.y + (best.mesh as BoxMesh).size.y * 0.5
	# Snow is texture-splatted onto the asphalt (no decals: cheaper, no seams).
	m.set_shader_parameter("splat_mask", load("res://assets/textures/splat/splat_mask.png"))
	m.set_shader_parameter("snow_texture", load("res://assets/textures/splat/snow_ground.png"))
	m.set_shader_parameter("snow_amount", 0.4)
	m.set_shader_parameter("splat_mask_scale", 0.035)


var _ground_y := -2.8


func _streetlamps() -> void:
	## Sodium streetlamps on the street in front of the house and along the sides.
	var spots := [
		# Sidewalk in front of the row on Arbesovo náměstí (neighbours now sit
		# wall-to-wall on both sides, so no side lamps).
		Vector3(-14.0, 0, 51.5), Vector3(4.0, 0, 51.5), Vector3(22.0, 0, 51.5), Vector3(40.0, 0, 51.5),
		Vector3(58.0, 0, 51.5),
		# Round the corner and down Preslova, along the school's pavement.
		Vector3(-32.0, 0, 51.2), Vector3(-48.6, 0, 37.5), Vector3(-56.9, 0, 15.5), Vector3(-65.6, 0, -6.0),
		Vector3(-73.0, 0, -26.5), Vector3(-65.5, 0, -52.6), Vector3(-52.0, 0, -66.5),
	]
	var pole_mat := _mat_color("lamp_pole", Color(0.08, 0.09, 0.08), 0.45, 0.5)
	for s in spots:
		var base := Vector3(s.x, _ground_y, s.z)
		var node := Node3D.new()
		node.name = "StreetLamp"
		node.add_to_group("street_map")
		node.position = base
		add_child(node)
		# Arm leans toward the building.
		var to_house := (Vector3(13.0, 0, 22.0) - base)
		to_house.y = 0
		to_house = to_house.normalized()
		_child_box(node, Vector3(0.14, 0.5, 0.14), Vector3(0, 0.25, 0), pole_mat, LAYER_EXTERIOR | LAYER_WORLD)
		var pole := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.05
		c.bottom_radius = 0.08
		c.height = 5.6
		c.radial_segments = 8
		c.rings = 1
		pole.mesh = c
		pole.position.y = 2.8
		pole.material_override = pole_mat
		pole.layers = LAYER_EXTERIOR | LAYER_WORLD
		node.add_child(pole)
		var head_pos := to_house * 0.9 + Vector3(0, 5.55, 0)
		var arm := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(0.06, 0.06, 0.95)
		arm.mesh = ab
		arm.position = to_house * 0.45 + Vector3(0, 5.6, 0)
		arm.rotation.y = atan2(to_house.x, to_house.z)
		arm.material_override = pole_mat
		arm.layers = LAYER_EXTERIOR | LAYER_WORLD
		node.add_child(arm)
		var head := MeshInstance3D.new()
		var hb := BoxMesh.new()
		hb.size = Vector3(0.36, 0.12, 0.5)
		head.mesh = hb
		head.position = head_pos
		head.rotation.y = atan2(to_house.x, to_house.z)
		head.material_override = pole_mat
		head.layers = LAYER_EXTERIOR | LAYER_WORLD
		node.add_child(head)
		var lens := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.28, 0.02, 0.4)
		lens.mesh = lb
		lens.position = head_pos + Vector3(0, -0.07, 0)
		lens.rotation.y = head.rotation.y
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(1.0, 0.75, 0.45)
		lm.emission_enabled = true
		lm.emission = Color(1.0, 0.6, 0.28)
		lm.emission_energy_multiplier = 9.0
		lens.material_override = lm
		node.add_child(lens)
		var light := SpotLight3D.new()
		light.position = head_pos + Vector3(0, -0.1, 0)
		light.rotation_degrees = Vector3(-90, 0, 0)
		light.light_color = Color(1.0, 0.66, 0.36)
		light.light_energy = 7.0
		light.spot_range = 11.0
		light.spot_angle = 52.0
		light.spot_angle_attenuation = 0.8
		light.spot_attenuation = 1.3
		light.shadow_enabled = false
		light.shadow_bias = 0.05
		light.light_size = 0.12
		light.light_volumetric_fog_energy = 2.0
		light.light_cull_mask = ALL_LAYERS
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_shadow = 22.0
		light.distance_fade_length = 10.0
		node.add_child(light)


func _snowfall() -> void:
	_snow = GPUParticles3D.new()
	_snow.name = "Snow"
	_snow.amount = 22000
	_snow.lifetime = 12.0
	_snow.local_coords = false
	_snow.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 50, 60))
	_snow.collision_base_size = 0.02
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 14, 24)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0.1, -0.15, 0.04)
	pm.damping_min = 0.0
	pm.damping_max = 0.0
	# No turbulence: it steals the fall velocity and the flakes never reach the ground.
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_snow.process_material = pm
	var draw := _billboard_quad(FX + "flake.png", 0.07, true, false)
	_snow.draw_pass_1 = draw
	_snow.layers = LAYER_EXTERIOR | LAYER_WORLD
	add_child(_snow)
	# Roofs stop the snow: heightfield collider follows the player.
	_snow_field = GPUParticlesCollisionHeightField3D.new()
	_snow_field.size = Vector3(64, 70, 64)
	_snow_field.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_512
	_snow_field.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_ALWAYS
	_snow_field.follow_camera_enabled = false
	add_child(_snow_field)


func _dust_motes() -> void:
	## Lit dust specks around the player — only visible where light falls.
	_dust = GPUParticles3D.new()
	_dust.name = "DustMotes"
	_dust.amount = 260
	_dust.lifetime = 12.0
	_dust.preprocess = 12.0
	_dust.local_coords = false
	_dust.visibility_aabb = AABB(Vector3(-6, -3, -6), Vector3(12, 6, 12))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(4.5, 2.0, 4.5)
	pm.gravity = Vector3(0, -0.004, 0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.03
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 2.5
	pm.turbulence_influence_min = 0.01
	pm.turbulence_influence_max = 0.03
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.2, Color(1, 1, 1, 0.7))
	grad.add_point(0.8, Color(1, 1, 1, 0.7))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	_dust.process_material = pm
	_dust.draw_pass_1 = _billboard_quad(FX + "dot.png", 0.012, false, true)
	_dust.layers = ALL_LAYERS
	add_child(_dust)


## Ceilings have no colliders, so a ray up is not enough to tell.
func _indoors(at: Vector3) -> bool:
	for floor_node in _level.get_children():
		if not String(floor_node.name).begins_with("Floor_"):
			continue
		for room in floor_node.get_children():
			if room.has_meta("rect") and not str(room.get_meta("mat_id", "")) in ["courtyard_exterior", "roof"] \
					and (room.get_meta("rect") as Rect2).has_point(Vector2(at.x, at.z)) \
					and at.y > float(room.get_meta("floor_y")) - 2.0 and at.y < float(room.get_meta("ceiling_y")):
				return true
	return false


func _breath() -> void:
	## Visible breath when the player is outside: it is freezing.
	if _player == null:
		return
	var cam := _player.get_node_or_null("Head/Camera3D") as Node3D
	if cam == null:
		return
	var b := GPUParticles3D.new()
	b.name = "Breath"
	b.amount = 30
	b.lifetime = 1.7
	b.one_shot = true
	b.emitting = false
	b.explosiveness = 0.55
	b.local_coords = false
	b.position = Vector3(0, -0.2, -0.45)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 0.1, -1)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.7
	pm.inherit_velocity_ratio = 0.85   # or you walk straight through your own breath
	pm.gravity = Vector3(0, 0.22, 0)
	pm.damping_min = 0.3
	pm.damping_max = 0.5
	pm.scale_min = 0.12
	pm.scale_max = 0.3
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.3))
	sc.add_point(Vector2(1, 2.0))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var grad := Gradient.new()
	grad.set_color(0, Color(0.85, 0.88, 0.95, 0.0))
	grad.set_color(1, Color(0.85, 0.88, 0.95, 0.0))
	grad.add_point(0.15, Color(0.85, 0.88, 0.95, 0.13))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	b.process_material = pm
	var bq := _billboard_quad(FX + "puff.png", 1.0, true, true)
	(bq.material as StandardMaterial3D).albedo_color = Color(0.5, 0.53, 0.58, 1.0)
	bq.size = Vector2(0.3, 0.3)
	b.draw_pass_1 = bq
	cam.add_child(b)
	var timer := Timer.new()
	timer.wait_time = 3.4
	timer.autostart = true
	add_child(timer)
	var winded := [0.0]   # 0..1, builds while you run
	timer.timeout.connect(func ():
		if not is_instance_valid(b) or not is_instance_valid(_player):
			return
		var space := get_world_3d().direct_space_state
		var from := _player.global_position + Vector3(0, 1.8, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 30, 0))
		if space.intersect_ray(q).is_empty() and not _indoors(from):
			b.restart()
		winded[0] = move_toward(winded[0], 1.0 if _player.get("_sprinting") else 0.0, 0.34)
		timer.start(lerpf(3.4, 1.75, winded[0]))   # breathing harder after a run
	)


# --- Small factories --------------------------------------------------------------------------

func _find_named(n: Node, prefix: String, out: Array) -> void:
	if String(n.name).begins_with(prefix) and n is Node3D:
		out.append(n)
	for c in n.get_children():
		_find_named(c, prefix, out)


func _texture(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) as Texture2D
	return _tex[path]


func _mat_color(key: String, col: Color, roughness: float, specular: float = 0.3,
		emission: float = 0.0) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = WORLD_SHADER
	m.set_shader_parameter("albedo_color", col)
	m.set_shader_parameter("roughness", roughness)
	m.set_shader_parameter("specular", specular)
	m.set_shader_parameter("bump_strength", 0.0)
	if emission > 0.0:
		m.set_shader_parameter("emission_color", col)
		m.set_shader_parameter("emission_energy", emission)
	_mats[key] = m
	return m


func _mat_tex(key: String, path: String, roughness: float) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = WORLD_SHADER
	m.set_shader_parameter("albedo_color", Color(1, 1, 1))
	m.set_shader_parameter("albedo_texture", _texture(path))
	m.set_shader_parameter("height_texture", _texture(path))
	m.set_shader_parameter("use_texture", 1.0)
	m.set_shader_parameter("roughness", roughness)
	m.set_shader_parameter("bump_strength", 0.6)
	_mats[key] = m
	return m


func _leaf_material() -> StandardMaterial3D:
	if _mats.has("leaf"):
		return _mats["leaf"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = _texture(FX + "leaf.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.7
	_mats["leaf"] = m
	return m


func _billboard_quad(tex_path: String, size: float, unshaded: bool, vertex_alpha: bool) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _texture(tex_path)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = vertex_alpha
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.82, 0.86, 0.95, 0.85)
	else:
		m.albedo_color = Color(1, 1, 1, 1)
	q.material = m
	return q


func _box_mesh(ctx: Dictionary, size: Vector3, key: String, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	var col := Color(0.5, 0.36, 0.22) if key == "cardboard" else Color(0.62, 0.5, 0.32)
	mi.material_override = _mat_color(key, col, 0.85 if key == "cardboard" else 0.4, 0.2)
	mi.layers = ctx["layer"]
	(ctx["root"] as Node3D).add_child(mi)
	return mi


func _child_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, layer: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	mi.layers = layer
	parent.add_child(mi)
	return mi
