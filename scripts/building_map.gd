extends CanvasLayer
## M toggles a pencil sketch of the floor you are standing on: room outlines,
## door gaps and hand-written names of the offices. Read-only, no interaction.
## Drawn straight from the floor JSON, so it follows layout edits for free.

const FLOOR_FILES := [
	"res://data/floor0_ground.json",
	"res://data/floor_repeat.json",
	"res://data/floor_repeat.json",
	"res://data/floor_repeat.json",
	"res://data/floor4_top.json",
]
const FLOOR_TITLES := ["PŘÍZEMÍ", "1. PATRO", "2. PATRO", "3. PATRO", "PŮDA"]
const FLOOR_H := 4.8
const BUILD_W := 26.0     # x extent (m)
const BUILD_D := 46.8     # z extent (m); the street facade is at z = BUILD_D
const PX := 20.0          # screen px per metre

## [floor, room id] -> [name, small note]. Floor -1 means any floor.
const NAMES := {
	"2:room_6b": ["SABI DO SENÁTU", "PETRŮV KANCL"],
	"2:room_5": ["DURGO AQUA", "PATRIK"],
	"3:room_1": ["TVŮJ KANCL", ""],
	"0:thinkhome": ["THINKHOME", ""],
	"0:mmjvertex": ["MMJ VERTEX", ""],
	"0:filamentor": ["FILAMENTOR", ""],
	"0:entrance": ["VCHOD", ""],
	"0:courtyard": ["DVŮR", ""],
}
const KIND_NAMES := {
	"kitchen": "KUCHYŇKA",
	"bathroom": "WC",
	"stairs": "SCHODY",
	"generic_room": "KANCL",
}

const C_PAPER := Color(0.87, 0.83, 0.73)
const C_GRID := Color(0.36, 0.45, 0.6, 0.13)
const C_PENCIL := Color(0.16, 0.15, 0.17, 0.9)
const C_SOFT := Color(0.16, 0.15, 0.17, 0.35)
const C_RED := Color(0.72, 0.16, 0.12)

var _canvas: Control
var _floors: Array = []   # per floor: {"rooms": [...], "doors": [...]}
var _shown_floor := -99
var _basement: Dictionary = {"rooms": {}, "doors": []}
const BASEMENT_FILE := "res://data/floor_basement.json"


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("building_map")
	_load_floors()
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.draw.connect(_draw_map)
	add_child(_canvas)
	visible = false


func _load_floors() -> void:
	var cache := {}
	for path in FLOOR_FILES:
		if not cache.has(path):
			var data: Variant = {}
			if FileAccess.file_exists(path):
				data = JSON.parse_string(FileAccess.get_file_as_string(path))
			cache[path] = data if typeof(data) == TYPE_DICTIONARY else {}
		var d: Dictionary = cache[path]
		var rooms := {}
		for r in d.get("rooms", []):
			rooms[str(r.get("id", ""))] = r
		_floors.append({"rooms": rooms, "doors": d.get("doors", [])})
	if FileAccess.file_exists(BASEMENT_FILE):
		var bd: Variant = JSON.parse_string(FileAccess.get_file_as_string(BASEMENT_FILE))
		if typeof(bd) == TYPE_DICTIONARY:
			var brooms := {}
			for r in bd.get("rooms", []):
				brooms[str(r.get("id", ""))] = r
			_basement = {"rooms": brooms, "doors": bd.get("doors", [])}


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		visible = false
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("map"):
		return
	var loading := get_node_or_null("/root/Loading")
	if loading and loading.has_method("is_busy") and loading.call("is_busy"):
		return
	if get_tree().paused and not visible:
		return
	visible = not visible
	if visible:
		for q in get_tree().get_nodes_in_group("quest_log"):
			(q as CanvasLayer).visible = false
		_shown_floor = -99
		_canvas.queue_redraw()
	get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	if not visible:
		return
	if get_tree().paused:
		visible = false   # the pause menu wins
		return
	_canvas.queue_redraw()   # cheap: a few dozen lines, keeps the "you" dot live


func _player() -> Node3D:
	return get_tree().get_first_node_in_group("player") as Node3D


func _player_floor(p: Node3D) -> int:
	if p == null:
		return 0
	var y := p.global_position.y
	if y < -3.3:
		return -1   # cellar (the street and sunken entrance stay above -2.8)
	if y < 2.0:
		return 0
	return clampi(int(floor((y + 0.35) / FLOOR_H)), 0, _floors.size() - 1)


# --- drawing ---------------------------------------------------------------

var _origin := Vector2.ZERO


## World (x, z) -> screen. North-up view rotated so the street is on the right.
func _to_screen(x: float, z: float) -> Vector2:
	return _origin + Vector2(z * PX, (BUILD_W - x) * PX)


func _draw_map() -> void:
	var c := _canvas
	var vp := c.size
	var map_size := Vector2(BUILD_D * PX, BUILD_W * PX)
	_origin = ((vp - map_size) * 0.5).floor() + Vector2(0, 14)
	var paper := Rect2(_origin - Vector2(48, 62), map_size + Vector2(96, 104))

	c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.6))
	c.draw_rect(Rect2(paper.position + Vector2(6, 6), paper.size), Color(0, 0, 0, 0.35))
	c.draw_rect(paper, C_PAPER)
	var gx := paper.position.x + 6.0
	while gx < paper.end.x:
		c.draw_line(Vector2(gx, paper.position.y), Vector2(gx, paper.end.y), C_GRID, 1.0)
		gx += PX
	var gy := paper.position.y + 6.0
	while gy < paper.end.y:
		c.draw_line(Vector2(paper.position.x, gy), Vector2(paper.end.x, gy), C_GRID, 1.0)
		gy += PX

	var player := _player()
	var fi := _player_floor(player)
	_shown_floor = fi
	var fl: Dictionary = _basement if fi < 0 else (_floors[fi] if fi < _floors.size() else {"rooms": {}, "doors": []})
	var rooms: Dictionary = fl["rooms"]

	# House outline, faint, so empty parts of upper floors still read as the house.
	_sketch_rect(Rect2(_to_screen(BUILD_W, 0), map_size), C_SOFT, 1.0, 7)

	# Fills first, then walls on top, then door gaps, then names.
	for id in rooms:
		var r: Dictionary = rooms[id]
		var rect := _room_rect(r)
		var kind := str(r.get("material_id", ""))
		if kind == "courtyard_exterior":
			_hatch(rect, Color(0.16, 0.15, 0.17, 0.12), 9.0)
		elif kind == "storage":
			_hatch(rect, Color(0.16, 0.15, 0.17, 0.3), 5.0)
		elif kind == "corridor" or kind == "entrance_hall":
			c.draw_rect(rect, Color(1, 1, 1, 0.16))
	for id in rooms:
		var r: Dictionary = rooms[id]
		if str(r.get("material_id", "")) == "courtyard_exterior":
			continue
		_sketch_rect(_room_rect(r), C_PENCIL, 2.0, id.hash())
	for door in fl["doors"]:
		_door_gap(door, rooms)
	for id in rooms:
		_room_name(fi, id, rooms[id])
	var other_floors := _draw_marks(fi, rooms)

	# Header, street labels, key hint.
	var f := PixelUI.font()
	var title: String = _floor_title(fi)
	c.draw_string(f, paper.position + Vector2(18, 38), title,
			HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(2), C_PENCIL)
	c.draw_string(f, paper.position + Vector2(paper.size.x - 150, 34), "M  ZAVŘÍT",
			HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(1), C_SOFT)
	# Places you've learned about on other floors: say where to go.
	if not other_floors.is_empty():
		var names: PackedStringArray = []
		for of in other_floors:
			names.append(_floor_title(of))
		c.draw_string(f, paper.position + Vector2(18, 60), "→ " + ", ".join(names),
				HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(1), C_RED)
	_vertical_text(Vector2(paper.end.x - 18, _origin.y + map_size.y * 0.5),
			"ARBESOVO NÁMĚSTÍ", 1)
	_vertical_text(Vector2(paper.position.x + 26, _origin.y + map_size.y * 0.5),
			"VNITROBLOK", -1)

	if player != null:
		_you(player)


func _room_rect(r: Dictionary) -> Rect2:
	var x := float(r.get("x", 0))
	var z := float(r.get("z", 0))
	var w := float(r.get("width", 1))
	var d := float(r.get("depth", 1))
	var a := _to_screen(x + w, z)
	var b := _to_screen(x, z + d)
	return Rect2(a, b - a)


func _floor_title(fi: int) -> String:
	if fi < 0:
		return "SKLEP"
	return FLOOR_TITLES[fi] if fi < FLOOR_TITLES.size() else "PATRO"


## Red pencil ring around rooms the story pointed you to (QuestLog marks).
## Returns the other floors that have marks, for the header.
func _draw_marks(fi: int, rooms: Dictionary) -> Array[int]:
	var others: Array[int] = []
	var ql := get_tree().get_first_node_in_group("quest_log")
	if ql == null:
		return others
	for key in ql.get("marks"):
		var parts := str(key).split(":")
		if parts.size() != 2:
			continue
		var mf := int(parts[0])
		if mf != fi:
			if not mf in others:
				others.append(mf)
			continue
		if not rooms.has(parts[1]):
			continue
		var rect := _room_rect(rooms[parts[1]])
		var ctr := rect.get_center()
		var rad := rect.size * 0.5 + Vector2(10, 10)
		var pts := PackedVector2Array()
		var seed_v := float(str(key).hash() % 997)
		# A hand-drawn loop: a bit wobbly, overshooting where it closes.
		for i in 46:
			var a := -0.4 + TAU * 1.08 * float(i) / 45.0
			var wob := 1.0 + sin(a * 3.0 + seed_v) * 0.04
			pts.append(ctr + Vector2(cos(a) * rad.x, sin(a) * rad.y) * wob)
		_canvas.draw_polyline(pts, C_RED, 2.5)
	return others


## Hand-drawn rectangle: each edge is a slightly wobbly pencil stroke with a
## faint second pass, deterministic per room so it does not shimmer.
func _sketch_rect(rect: Rect2, col: Color, width: float, seed_v: int) -> void:
	var p := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end,
			Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		_stroke(p[i], p[(i + 1) % 4], col, width, seed_v + i * 31)


func _stroke(a: Vector2, b: Vector2, col: Color, width: float, seed_v: int) -> void:
	var len := a.distance_to(b)
	if len < 1.0:
		return
	var dir := (b - a) / len
	var nrm := Vector2(-dir.y, dir.x)
	var steps := maxi(2, int(len / 18.0))
	var pts := PackedVector2Array()
	var ghost := PackedVector2Array()
	for s in steps + 1:
		var t := float(s) / steps
		var h := sin(float(seed_v) * 0.37 + t * 9.1) * 0.7 + sin(float(seed_v) * 1.9 + t * 23.0) * 0.35
		# Pencil overshoots the corners a little.
		var q := a.lerp(b, t) + dir * (lerpf(-2.0, 2.0, t)) + nrm * h
		pts.append(q)
		ghost.append(q + nrm * (1.2 + h * 0.5))
	_canvas.draw_polyline(ghost, Color(col, col.a * 0.3), 1.0)
	_canvas.draw_polyline(pts, col, width)


func _hatch(rect: Rect2, col: Color, gap: float) -> void:
	var t := -rect.size.y
	while t < rect.size.x:
		var a := Vector2(t, rect.size.y)
		var b := Vector2(t + rect.size.y, 0)
		# clip the 45° line to the rect
		if a.x < 0:
			a = Vector2(0, rect.size.y + a.x)
		if b.x > rect.size.x:
			b = Vector2(rect.size.x, b.x - rect.size.x)
		_canvas.draw_line(rect.position + a, rect.position + b, col, 1.0)
		t += gap


## Paints paper over the shared wall where a door is, so it reads as a gap.
func _door_gap(door: Dictionary, rooms: Dictionary) -> void:
	var ids: Array = door.get("rooms", [])
	if ids.size() < 2 or not rooms.has(ids[0]) or not rooms.has(ids[1]):
		return
	var a := _room_rect(rooms[ids[0]])
	var b := _room_rect(rooms[ids[1]])
	var eps := 3.0
	var open := str(door.get("type", "")) == "open"
	var dw := float(door.get("width", 1.1)) * PX
	var frac := float(door.get("along_frac", 0.5))
	var lo: float
	var hi: float
	var gap := Rect2()
	if absf(a.end.x - b.position.x) < eps or absf(b.end.x - a.position.x) < eps:
		var x := a.end.x if absf(a.end.x - b.position.x) < eps else a.position.x
		lo = maxf(a.position.y, b.position.y)
		hi = minf(a.end.y, b.end.y)
		if hi - lo < 4.0:
			return
		var m := lerpf(lo, hi, frac)
		var half := (hi - lo) * 0.5 - 3.0 if open else minf(dw, hi - lo - 6.0) * 0.5
		if open:
			m = (lo + hi) * 0.5
		gap = Rect2(x - 4, m - half, 8, half * 2)
	elif absf(a.end.y - b.position.y) < eps or absf(b.end.y - a.position.y) < eps:
		var y := a.end.y if absf(a.end.y - b.position.y) < eps else a.position.y
		lo = maxf(a.position.x, b.position.x)
		hi = minf(a.end.x, b.end.x)
		if hi - lo < 4.0:
			return
		var m := lerpf(lo, hi, frac)
		var half := (hi - lo) * 0.5 - 3.0 if open else minf(dw, hi - lo - 6.0) * 0.5
		if open:
			m = (lo + hi) * 0.5
		gap = Rect2(m - half, y - 4, half * 2, 8)
	else:
		return
	_canvas.draw_rect(gap, C_PAPER)
	if not open:
		# little door-leaf tick
		if gap.size.x > gap.size.y:
			_canvas.draw_line(Vector2(gap.position.x, gap.get_center().y),
					Vector2(gap.position.x + 3, gap.get_center().y - 7), C_SOFT, 1.0)
		else:
			_canvas.draw_line(Vector2(gap.get_center().x, gap.position.y),
					Vector2(gap.get_center().x + 7, gap.position.y + 3), C_SOFT, 1.0)


func _room_name(fi: int, id: String, r: Dictionary) -> void:
	var key := "%d:%s" % [fi, id]
	var name := ""
	var note := ""
	if NAMES.has(key):
		name = NAMES[key][0]
		note = NAMES[key][1]
	else:
		name = KIND_NAMES.get(str(r.get("material_id", "")), "")
		if fi < 0 and name != "" and name != "SCHODY":
			name = "SKLEP"   # cellar compartments, whatever they are upstairs
	if name == "":
		return
	var rect := _room_rect(r).grow(-4)
	var special := NAMES.has(key)
	var col := C_RED if special and note != "" else C_PENCIL
	var scale := 2 if special else 1
	var lines := _fit(name, rect.size.x, scale)
	if lines.is_empty() and scale == 2:
		scale = 1
		lines = _fit(name, rect.size.x, scale)
	if lines.is_empty():
		return
	var f := PixelUI.font()
	var fs := PixelUI.size(scale)
	var lh := float(fs + scale * 3)
	var block_h := lh * lines.size() + (12.0 if note != "" else 0.0)
	if block_h > rect.size.y:
		return
	var y := rect.get_center().y - block_h * 0.5 + fs
	for line in lines:
		var w := f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_canvas.draw_string(f, Vector2(rect.get_center().x - w * 0.5, y).round(), line,
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		y += lh
	if note != "":
		var nw := f.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(1)).x
		_canvas.draw_string(f, Vector2(rect.get_center().x - nw * 0.5, y + 1).round(), note,
				HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(1), C_SOFT)


## Greedy word wrap; empty when a single word does not fit.
func _fit(text: String, max_w: float, scale: int) -> PackedStringArray:
	var f := PixelUI.font()
	var fs := PixelUI.size(scale)
	var out := PackedStringArray()
	var cur := ""
	for word in text.split(" "):
		var cand := word if cur == "" else cur + " " + word
		if f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= max_w:
			cur = cand
		elif cur != "" and f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= max_w:
			out.append(cur)
			cur = word
		else:
			return PackedStringArray()
	if cur != "":
		out.append(cur)
	return out


func _vertical_text(center: Vector2, text: String, dir: int) -> void:
	var f := PixelUI.font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(1)).x
	_canvas.draw_set_transform(center, PI * 0.5 * dir)
	_canvas.draw_string(f, Vector2(-w * 0.5, 4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(1), C_SOFT)
	_canvas.draw_set_transform(Vector2.ZERO, 0.0)


func _you(p: Node3D) -> void:
	var pos := _to_screen(p.global_position.x, p.global_position.z)
	var fwd := -p.global_transform.basis.z
	var d := Vector2(fwd.z, -fwd.x)
	if d.length() < 0.01:
		d = Vector2.RIGHT
	d = d.normalized()
	var n := Vector2(-d.y, d.x)
	var tri := PackedVector2Array([pos + d * 9, pos - d * 5 + n * 6, pos - d * 5 - n * 6])
	_canvas.draw_colored_polygon(tri, C_RED)
	var f := PixelUI.font()
	_canvas.draw_string(f, (pos + Vector2(9, -8)).round(), "TY",
			HORIZONTAL_ALIGNMENT_LEFT, -1, PixelUI.size(1), C_RED)
