extends Node3D
class_name LevelBuilder

## Reads room-layout JSON files (see floor0_ground.json for the schema) and
## procedurally builds walls, floor/ceiling slabs, collision, doorway gaps
## and window gaps for each building floor, stacked vertically.
##
## Setup: attach to a Node3D in your main scene, point `floor_files` at your
## data files (same file can repeat for identical floors), press play.

# --- Configuration -------------------------------------------------------

@export var floor_files: Array[String] = [
	"res://data/floor0_ground.json",
	"res://data/floor_repeat.json",   # floor 1
	"res://data/floor_repeat.json",   # floor 2
	"res://data/floor_repeat.json",   # floor 3 — top of the main building
	"res://data/floor4_top.json",     # floor 4 — podkroví: mansard corridor + offices + půda
]

## Cellar under the house: floor_repeat footprint, built at y = -floor_height.
@export var basement_file: String = "res://data/floor_basement.json"
## Cellar floor below the ground floor. One straight flight covers it, so this
## sets the stair pitch (3.6 m over the 6 m run ≈ 31°).
@export var basement_depth: float = 3.6
## Clear height of cellar rooms; the ceiling (-1.0) stays under the courtyard
## deck (-0.95). Nothing is built under the sunken street entrance.
@export var basement_height: float = 2.6
@export var cellar_door_width: float = 0.9
@export var cellar_door_height: float = 2.0
@export var floor_height: float = 4.8         # storey-to-storey spacing — tall old-Prague
@export var room_height: float = 4.8          # wall/ceiling height; must match floor_height (no inter-storey gap)
@export var wall_thickness: float = 0.18
@export var door_width: float = 1.85         # apartment double-leaf clear opening
@export var door_height: float = 2.85
@export var flush_door_width: float = 0.95   # modern single-leaf (east / kitchen wings)
@export var office_door_width: float = 2.95  # large glass office double doors
@export var office_door_height: float = 2.9
@export var corridor_door_thickness: float = 0.08
@export var corridor_door_frame_width: float = 0.16   # architrave face width
@export var corridor_door_frame_depth: float = 0.2    # how far the big frame steps out
@export var flush_door_thickness: float = 0.05
@export var flush_door_frame_width: float = 0.06
@export var flush_door_frame_depth: float = 0.08
@export var window_width: float = 1.55
@export var window_height: float = 2.45       # tall old-Prague casements
@export var window_sill: float = 0.95         # height of window bottom above floor
@export var stair_window_sill: float = 0.75   # stairwell window bottom above the mid-landing
@export var apartment_ceiling: float = 3.9    # flat ceiling line above floor (clear ≈ 3.66 m)
@export var window_reveal: float = 0.22       # deep alcove depth
@export var window_frame_t: float = 0.055     # white frame thickness
@export var window_transom_frac: float = 0.28 # top pane height fraction (T-mullion)
@export var adjacency_epsilon: float = 0.65   # meters, tolerance for matching room edges
@export var entrance_drop: float = 1.7        # how far below upper_entrance the street entrance sits
@export var courtyard_drop: float = 0.95      # courtyard deck sits below ground-floor doors
@export var grate_bar_spacing: float = 0.16
@export var grate_bar_thickness: float = 0.045
@export var courtyard_fence_height: float = 1.15
@export var courtyard_bench_depth: float = 0.55
@export var courtyard_bench_height: float = 0.48
@export var courtyard_bench_back_h: float = 0.85
@export var entrance_door_width: float = 3.8
@export var entrance_door_height: float = 4.4
@export var entrance_door_thickness: float = 0.12
## Stairwell double-door portal sized to the square door_panel_white texture
## (exit-sign lintel + two leaves). Near 1:1 so the albedo isn't stretched.
@export var stair_door_width: float = 2.45
@export var stair_door_height: float = 2.65
@export var stair_door_thickness: float = 0.07
## Lower beige dado height in the entrance hall (meters above floor).
@export var entrance_dado_height: float = 2.35
## Top fraction of door_panel_white.png that is lintel / exit sign (not leaves).
const STAIR_DOOR_LINTEL_V: float = 0.22

const PS1_SHADER: Shader = preload("res://shaders/ps1_snap.gdshader")
const DOOR_SCRIPT: Script = preload("res://scripts/door.gd")

const TEXTURE_PATHS: Dictionary = {
	"stairs": "res://assets/textures/stairs/wall_stairwell.png",
	"stairs_tread": "res://assets/textures/stairs/stairs_tread.png",
	"stairs_landing": "res://assets/textures/stairs/floor_landing.png",
	"stairs_border": "res://assets/textures/stairs/floor_border.png",
	"stairs_railing": "res://assets/textures/stairs/railing_scroll.png",
	"grate": "res://assets/textures/stairs/iron_wrought.png",
	"door_panel_white": "res://assets/textures/stairs/door_panel_white.png",
	"entrance_hall": "res://assets/textures/entrance/entrance_wall_upper.png",
	"entrance_dado": "res://assets/textures/entrance/entrance_wall_dado.png",
	"entrance_floor": "res://assets/textures/entrance/entrance_floor_tile.png",
	"entrance_floor_dark": "res://assets/textures/entrance/entrance_floor_dark.png",
	"door_wood": "res://assets/textures/entrance/entrance_door_wood.png",
	"corridor": "res://assets/textures/corridor/corridor_wall.png",
	"corridor_floor": "res://assets/textures/corridor/corridor_floor.png",
	"corridor_floor_dark": "res://assets/textures/corridor/corridor_floor_dark.png",
	"corridor_ceiling": "res://assets/textures/corridor/corridor_ceiling.png",
	"corridor_door": "res://assets/textures/corridor/corridor_door_white.png",
	"interior_door_flush": "res://assets/textures/rooms/interior_door_flush.png",
	"generic_room": "res://assets/textures/rooms/room_wall.png",
	"kitchen": "res://assets/textures/rooms/room_wall.png",
	"bathroom": "res://assets/textures/rooms/room_wall.png",
	"room_carpet": "res://assets/textures/rooms/room_carpet.png",
	"ceiling_light_housing": "res://assets/textures/rooms/ceiling_light_housing.png",
	"ceiling_light_louver": "res://assets/textures/rooms/ceiling_light_louver.png",
	"light_switch_plate": "res://assets/textures/rooms/light_switch_plate.png",
	"lantern_glass": "res://assets/textures/rooms/lantern_glass.png",
	"lantern_metal": "res://assets/textures/rooms/lantern_metal.png",
	"exterior": "res://assets/textures/exterior/exterior_wall.png",
	"window_glass": "res://assets/textures/windows/window_glass.png",
	"courtyard_deck": "res://assets/textures/courtyard/courtyard_deck.png",
	"courtyard_bench": "res://assets/textures/courtyard/courtyard_bench.png",
	"roof": "res://assets/textures/exterior/exterior_wall.png",
	"couch_grey": "res://assets/textures/furniture/couch_grey_rugged.png",
	"couch_white": "res://assets/textures/furniture/couch_white_leather.png",
	"couch_blue": "res://assets/textures/furniture/couch_blue_filthy.png",
	"desk_brown": "res://assets/textures/furniture/desk_wood_brown.png",
	"desk_black": "res://assets/textures/furniture/desk_wood_black.png",
	"chair_black": "res://assets/textures/furniture/chair_black.png",
	"cabinet_brown": "res://assets/textures/furniture/cabinet_wood_brown.png",
	"cabinet_dark": "res://assets/textures/furniture/cabinet_wood_dark.png",
	"whiteboard": "res://assets/textures/furniture/whiteboard_dirty.png",
	"cutter_blade": "res://assets/textures/furniture/cutter_blade_bloody.png",
	"cutter_handle": "res://assets/textures/furniture/cutter_handle.png",
	"macbook_silver": "res://assets/textures/furniture/macbook_silver.png",
	"macbook_screen": "res://assets/textures/furniture/macbook_screen.png",
	"poster_sablik": "res://assets/textures/furniture/poster_sablik.png",
	"cellar_floor": "res://assets/textures/exterior/exterior_wall.png",
	"cellar_wall": "res://assets/textures/exterior/exterior_wall.png",
	"cellar_ceiling": "res://assets/textures/exterior/exterior_wall.png",
	"attic": "res://assets/textures/furniture/desk_wood_brown.png",
	"mansard": "res://assets/textures/exterior/exterior_wall.png",
}

const UV_SCALES: Dictionary = {
	"stairs": Vector2(1.75, 1.75),
	"stairs_tread": Vector2(1.2, 1.0),
	"stairs_landing": Vector2(2.0, 1.5),
	"stairs_border": Vector2(3.0, 0.8),
	"stairs_railing": Vector2(1.0, 1.0),
	"grate": Vector2(1.0, 3.0),
	"door_panel_white": Vector2(1.0, 1.0),
	"entrance_hall": Vector2(0.85, 0.85),
	"entrance_dado": Vector2(1.0, 0.55),
	"entrance_floor": Vector2(1.15, 1.15),
	"entrance_floor_dark": Vector2(0.9, 0.9),
	"door_wood": Vector2(1.0, 1.0),
	"corridor": Vector2(1.2, 1.2),
	"corridor_floor": Vector2(1.2, 1.2),
	"corridor_floor_dark": Vector2(1.0, 1.0),
	"corridor_ceiling": Vector2(1.0, 1.0),
	"corridor_door": Vector2(1.0, 1.0),
	"interior_door_flush": Vector2(1.0, 1.0),
	"generic_room": Vector2(0.55, 0.55),
	"kitchen": Vector2(0.55, 0.55),
	"bathroom": Vector2(0.55, 0.55),
	"room_carpet": Vector2(1.4, 1.4),
	"ceiling_light_housing": Vector2(1.0, 1.0),
	"ceiling_light_louver": Vector2(2.0, 1.5),
	"light_switch_plate": Vector2(1.0, 1.0),
	"lantern_glass": Vector2(1.0, 1.0),
	"lantern_metal": Vector2(1.0, 1.0),
	"exterior": Vector2(1.1, 1.1),
	"window_frame": Vector2(1.0, 1.0),
	"window_glass": Vector2(0.85, 0.85),
	"window_sill": Vector2(1.0, 1.0),
	"courtyard_deck": Vector2(1.5, 1.5),
	"courtyard_bench": Vector2(1.2, 0.8),
	"roof": Vector2(0.7, 0.7),
	"couch_grey": Vector2(1.0, 1.0),
	"couch_white": Vector2(1.0, 1.0),
	"couch_blue": Vector2(0.85, 0.85),
	"desk_brown": Vector2(1.2, 1.2),
	"desk_black": Vector2(1.2, 1.2),
	"chair_black": Vector2(1.0, 1.0),
	"cabinet_brown": Vector2(1.0, 1.0),
	"cabinet_dark": Vector2(1.0, 1.0),
	"whiteboard": Vector2(1.0, 1.0),
	"cutter_blade": Vector2(1.0, 1.0),
	"cutter_handle": Vector2(1.0, 1.0),
	"macbook_silver": Vector2(1.0, 1.0),
	"macbook_screen": Vector2(1.0, 1.0),
	"poster_sablik": Vector2(1.0, 1.0),
	"cellar_floor": Vector2(1.0, 1.0),
	"cellar_wall": Vector2(0.9, 0.9),
	"cellar_ceiling": Vector2(1.0, 1.0),
}

@export var corridor_border_width: float = 0.42
@export var corridor_band_spacing: float = 3.6
@export var corridor_band_width: float = 0.24
## Shallow barrel-vault rise for the main hallway ceiling (meters).
@export var corridor_vault_rise: float = 0.62

## Visual layers — room lights only affect their own layer (stops bleed through walls).
const LAYER_WORLD := 1
const LAYER_CORRIDOR := 2
const LAYER_APARTMENT := 4
const LAYER_ENTRANCE := 8
const LAYER_STAIRS := 16
const LAYER_EXTERIOR := 32  # outer facades / roofs — moonlight only hits this (+ WORLD courtyard)

var _room_light_layer: int = LAYER_WORLD
var _cur_floor: int = 0          # storey being built (4 = mansard: copper outer walls)
var _street_windows: Array = []   # rects of the windows on the square, for StreetFacade
const ATTIC_FLOOR := 4
const ATTIC_RECT := Rect2(9.6, 35.63, 8.0, 11.17)   # půda under the pavilion roof
const PAVILION_TOP := 4.2      # side of the flat top (viewing deck) of the pavilion roof
const DECK_GATE_Z := -1.2      # gates in the deck's west/east railing (offset from centre)
const PAVILION_RISE := 6.0     # pavilion roof height above the mansard storey
var _cellar: bool = false        # building the basement: materials go damp and dark
var _has_basement: bool = false
var _tag_exterior_lit: bool = false
var _material_cache: Dictionary = {}
var _placeholder_colors: Dictionary = {
	"generic_room": Color(0.97, 0.97, 0.96),
	"corridor": Color(0.98, 0.95, 0.88),
	"corridor_floor": Color(0.96, 0.92, 0.86),
	"corridor_floor_dark": Color(0.85, 0.85, 0.88),
	"corridor_ceiling": Color(0.98, 0.98, 0.97),
	"corridor_door": Color(1.0, 1.0, 1.0),
	"interior_door_flush": Color(0.94, 0.94, 0.93),
	"kitchen": Color(0.97, 0.97, 0.96),
	"bathroom": Color(0.97, 0.97, 0.96),
	"room_carpet": Color(1.0, 1.0, 1.0),
	"ceiling_light_housing": Color(0.92, 0.9, 0.86),
	"ceiling_light_louver": Color(0.55, 0.56, 0.58),
	"light_switch_plate": Color(0.28, 0.26, 0.23),
	"lantern_glass": Color(0.85, 0.72, 0.48),
	"lantern_metal": Color(0.18, 0.17, 0.16),
	"exterior": Color(0.93, 0.91, 0.86),
	"window_frame": Color(0.96, 0.96, 0.95),
	"window_glass": Color(1.0, 1.0, 1.0),
	"window_sill": Color(0.35, 0.36, 0.38),
	"courtyard_deck": Color(0.45, 0.4, 0.35),
	"courtyard_bench": Color(0.7, 0.45, 0.28),
	"storage": Color(0.35, 0.3, 0.3),
	"stairs": Color(0.98, 0.96, 0.92),
	"stairs_tread": Color(0.9, 0.9, 0.92),
	"stairs_landing": Color(0.92, 0.92, 0.9),
	"stairs_border": Color(0.95, 0.9, 0.88),
	"stairs_railing": Color(1.0, 1.0, 1.0),
	"entrance_hall": Color(0.98, 0.97, 0.94),
	"entrance_dado": Color(0.95, 0.9, 0.82),
	"entrance_floor": Color(0.96, 0.93, 0.88),
	"entrance_floor_dark": Color(0.85, 0.85, 0.88),
	"courtyard_exterior": Color(0.15, 0.15, 0.18),
	"grate": Color(1.0, 1.0, 1.0),
	"gutter": Color(0.38, 0.4, 0.42),
	"door_wood": Color(1.0, 1.0, 1.0),
	"door_panel_white": Color(1.0, 1.0, 1.0),
	"roof": Color(0.22, 0.22, 0.24),  # dark slate (Prague tenement)
	"roof_red": Color(0.42, 0.14, 0.12),
	"plinth": Color(0.55, 0.52, 0.45),     # granite base course under the street facade
	"street_step": Color(0.36, 0.35, 0.33),  # dark red flat roof (mmj / thinkhome)
	"couch_grey": Color(0.22, 0.23, 0.25),
	"couch_white": Color(0.82, 0.8, 0.76),
	"couch_blue": Color(0.18, 0.28, 0.48),
	"desk_brown": Color(0.36, 0.22, 0.12),
	"desk_black": Color(0.12, 0.11, 0.1),
	"chair_black": Color(0.08, 0.08, 0.09),
	"cabinet_brown": Color(0.4, 0.24, 0.12),
	"cabinet_dark": Color(0.16, 0.14, 0.12),
	"whiteboard": Color(0.88, 0.87, 0.82),
	"cutter_blade": Color(0.55, 0.52, 0.5),
	"cutter_handle": Color(0.16, 0.15, 0.14),
	"macbook_silver": Color(0.72, 0.73, 0.74),
	"macbook_screen": Color(0.05, 0.06, 0.08),
	"poster_sablik": Color(1.0, 1.0, 1.0),
	"cellar_floor": Color(0.34, 0.33, 0.31),   # bare concrete, damp
	"cellar_wall": Color(0.6, 0.56, 0.48),     # old lime plaster, yellowed
	"cellar_ceiling": Color(0.46, 0.44, 0.4),
	"attic": Color(0.72, 0.64, 0.56),   # old dry planks
	"mansard": Color(0.4, 0.59, 0.52),  # weathered copper cladding
}

func _ready() -> void:
	# Keep interior height locked to storey spacing so floors meet with no gap band.
	room_height = floor_height
	var top_index: int = floor_files.size() - 1
	# Basement first, so the ground-floor stairwell knows to open its well downwards.
	if basement_file != "":
		var bdata := _load_json(basement_file)
		if not bdata.is_empty():
			_has_basement = true
			var bnode := Node3D.new()
			bnode.name = "Floor_-1_basement"
			add_child(bnode)
			_cellar = true
			_build_floor(bdata, bnode, -basement_depth, false, "", -1)
			_cellar = false
	# Floor 3 is the top full storey (its other wings get roofs); floor 4 is the
	# mansard podkroví over the street wing, reached by the same stairs.
	var collapse_from_floor: int = 3
	for i in floor_files.size():
		var path: String = floor_files[i]
		var data := _load_json(path)
		if data.is_empty():
			push_error("LevelBuilder: failed to load %s" % path)
			continue
		var floor_node := Node3D.new()
		var floor_name: String = data.get("meta", {}).get("name", path.get_file())
		floor_node.name = "Floor_%d_%s" % [i, floor_name]
		add_child(floor_node)
		var stair_break := ""
		if i == top_index and i > collapse_from_floor:
			stair_break = "top"
		# Floor 3 needs top-storey ceilings (roofs sit on it); floor 4 seals the stair box.
		var is_top_floor: bool = i >= collapse_from_floor
		_cur_floor = i
		_build_floor(data, floor_node, i * floor_height, is_top_floor, stair_break, i)
	_build_rooftops(collapse_from_floor)
	_build_world_skybox()

# --- JSON loading ----------------------------------------------------------

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("LevelBuilder: file not found: %s" % path)
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var text := f.get_as_text()
	var result: Variant = JSON.parse_string(text)
	if typeof(result) != TYPE_DICTIONARY:
		push_error("LevelBuilder: invalid JSON in %s" % path)
		return {}
	return result

# --- Floor building ----------------------------------------------------------

func _build_floor(data: Dictionary, parent: Node3D, y_offset: float, is_top_floor: bool = false,
		stair_break: String = "", floor_index: int = 0) -> void:
	var rooms: Array = data.get("rooms", [])
	var doors: Array = data.get("doors", [])
	var windows: Array = data.get("windows", [])

	var rooms_by_id: Dictionary = {}
	for r in rooms:
		rooms_by_id[r["id"]] = r

	var openings_by_id: Dictionary = {}
	var neighbors_by_id: Dictionary = {}
	for room in rooms:
		var rid: String = str(room["id"])
		neighbors_by_id[rid] = _collect_neighbors(room, rooms)
	for room2 in rooms:
		var rid_o: String = str(room2["id"])
		openings_by_id[rid_o] = _collect_openings(room2, rooms_by_id, doors, windows, neighbors_by_id[rid_o])

	for room in rooms:
		var rid2: String = str(room["id"])
		_build_room(room, openings_by_id[rid2], neighbors_by_id[rid2], openings_by_id, rooms_by_id,
			parent, y_offset, is_top_floor, stair_break, floor_index)

func _collect_openings(room: Dictionary, rooms_by_id: Dictionary, doors: Array, windows: Array,
		neighbors: Dictionary = {}) -> Dictionary:
	# Returns { "north": [opening, ...], ... } where each opening is
	# { "type": "door"/"window"/"open", "along0": float, "along1": float } in world X or Z.
	# "open" = full shared-edge passage (corridor joins / stair wells), not a door leaf.
	var openings := {"north": [], "south": [], "east": [], "west": []}

	for d in doors:
		var pair: Array = d.get("rooms", [])
		if pair.size() != 2:
			continue
		var kind: String = str(d.get("type", "door"))
		var extras: Dictionary = {}
		if d.has("width"):
			extras["width"] = float(d["width"])
		if d.has("height"):
			extras["height"] = float(d["height"])
		if bool(d.get("locked", false)):
			extras["locked"] = true
			extras["locked_message"] = str(d.get("locked_message", "It's locked."))
		var style: String = _door_style_for_pair(str(pair[0]), str(pair[1]))
		if kind == "door" and _cellar:
			# Cellar: small, plain single-leaf doors in very dark brown wood.
			extras["door_style"] = "flush"
			extras["width"] = cellar_door_width
			extras["height"] = cellar_door_height
		elif kind == "door" and style == "flush":
			extras["door_style"] = "flush"
			if not d.has("width"):
				extras["width"] = flush_door_width
		if pair[0] == room["id"] and pair[1] == "exterior":
			var ext_span := _wall_span(room, "south")
			if kind == "closed_door":
				extras["width"] = float(d.get("width", entrance_door_width))
				extras["height"] = float(d.get("height", entrance_door_height))
			openings["south"].append(_make_opening(kind, ext_span.x, ext_span.y, extras))
			continue

		var other_id: String = ""
		if pair[0] == room["id"] and rooms_by_id.has(pair[1]):
			other_id = pair[1]
		elif pair[1] == room["id"] and rooms_by_id.has(pair[0]):
			other_id = pair[0]
		else:
			continue

		var other: Dictionary = rooms_by_id[other_id]
		var side := _side_facing(room, other)
		if side == "":
			continue
		var overlap := _shared_edge_overlap(room, other, side)
		if overlap.y - overlap.x < 0.2:
			continue
		# Optional along_frac (0–1) pins the door to a bay instead of the full shared edge.
		if d.has("along_frac") and kind != "open":
			var frac_d: float = clampf(float(d["along_frac"]), 0.05, 0.95)
			var mid_d: float = lerpf(overlap.x, overlap.y, frac_d)
			var half_d: float = door_width * 0.5
			if kind == "closed_door":
				half_d = float(d.get("width", entrance_door_width)) * 0.5
			elif kind == "office_door":
				half_d = float(d.get("width", office_door_width)) * 0.5
			elif extras.has("width"):
				half_d = float(extras["width"]) * 0.5
			elif d.has("width"):
				half_d = float(d["width"]) * 0.5
			openings[side].append(_make_opening(kind, mid_d - half_d, mid_d + half_d, extras))
		else:
			openings[side].append(_make_opening(kind, overlap.x, overlap.y, extras))

	# Group windows by wall so multiple blues on one wall spread along it.
	var windows_by_side: Dictionary = {"north": [], "south": [], "east": [], "west": []}
	for w in windows:
		if w.get("room", "") != room["id"]:
			continue
		var side_w: String = w.get("wall", "")
		if windows_by_side.has(side_w):
			windows_by_side[side_w].append(w)

	for side_w in windows_by_side:
		var list: Array = windows_by_side[side_w]
		if list.is_empty():
			continue
		var span := _window_placement_span(room, side_w, list, rooms_by_id, neighbors)
		var span_len: float = span.y - span.x
		if span_len < 0.3:
			continue
		for i in list.size():
			var win: Dictionary = list[i]
			var slot_mid: float
			if win.has("along_frac"):
				slot_mid = lerpf(span.x, span.y, clampf(float(win["along_frac"]), 0.05, 0.95))
			else:
				var slot0: float = span.x + span_len * (float(i) / float(list.size()))
				var slot1: float = span.x + span_len * (float(i + 1) / float(list.size()))
				# Store the slot center as a tight span so floors stack on the same bay
				# (avoids clamp-shifts when a long wall is built in neighbor segments).
				slot_mid = (slot0 + slot1) * 0.5
			var half_w: float = float(win.get("width", window_width)) * 0.5
			var extras_w := {}
			# Stairwell north window matches the courtyard door bay below. It belongs
			# to the mid-landing (half a storey up), which would cut a normal one in two.
			if str(room["id"]) == "staircase_upper" and side_w == "north":
				half_w = door_width * 0.5
				var landing_h: float = floor_height * 0.5
				extras_w["base_h"] = landing_h
				extras_w["sill"] = landing_h + stair_window_sill
				extras_w["height"] = floor_height - 0.1 - landing_h - stair_window_sill
			extras_w["width"] = half_w * 2.0
			openings[side_w].append(_make_opening("window", slot_mid - half_w, slot_mid + half_w, extras_w))

	return openings


func _window_placement_span(room: Dictionary, side: String, window_list: Array,
		rooms_by_id: Dictionary, neighbors: Dictionary) -> Vector2:
	## Default: full wall. With faces:"courtyard", only the yard / light-well stretch
	## so long corridors don't punch windows into neighboring interior rooms.
	var full := _wall_span(room, side)
	var faces_courtyard := false
	for w in window_list:
		var faces: String = str(w.get("faces", ""))
		if faces == "courtyard" or faces == "courtyard_exterior":
			faces_courtyard = true
			break
	if not faces_courtyard:
		return full

	var span := Vector2(INF, -INF)
	var nlist: Array = neighbors.get(side, [])
	for nid_v in nlist:
		var nid: String = str(nid_v)
		if not rooms_by_id.has(nid):
			continue
		var other: Dictionary = rooms_by_id[nid]
		if str(other.get("material_id", "")) != "courtyard_exterior":
			continue
		var overlap := _shared_edge_overlap(room, other, side)
		if overlap.y - overlap.x < 0.2:
			continue
		span.x = minf(span.x, overlap.x)
		span.y = maxf(span.y, overlap.y)
	if span.y > span.x:
		return span

	# Upper light-well: no courtyard room — use exterior gaps on this facade.
	var covered: Array = []
	for nid_v2 in nlist:
		var nid2: String = str(nid_v2)
		if not rooms_by_id.has(nid2):
			continue
		var overlap2 := _shared_edge_overlap(room, rooms_by_id[nid2], side)
		if overlap2.y - overlap2.x >= 0.2:
			covered.append(overlap2)
	covered.sort_custom(func(a, b): return a.x < b.x)
	var gaps: Array = []
	var cursor: float = full.x
	for cspan in covered:
		if cspan.x - cursor > 0.3:
			gaps.append(Vector2(cursor, cspan.x))
		cursor = maxf(cursor, cspan.y)
	if full.y - cursor > 0.3:
		gaps.append(Vector2(cursor, full.y))
	if gaps.is_empty():
		return full
	# Prefer the gap that sits on the courtyard band (around z 17–24).
	var best: Vector2 = gaps[0]
	var best_score: float = -1.0
	for g in gaps:
		var mid: float = (g.x + g.y) * 0.5
		var score: float = g.y - g.x
		if mid >= 16.0 and mid <= 25.0:
			score += 100.0
		if score > best_score:
			best_score = score
			best = g
	return best

func _make_opening(type_name: String, along0: float, along1: float, extras: Dictionary = {}) -> Dictionary:
	var opening := {"type": type_name, "along0": along0, "along1": along1}
	for key in extras:
		opening[key] = extras[key]
	return opening

func _dedupe_openings(openings: Array) -> Array:
	# Both rooms on a shared wall contribute the same door — keep one.
	var unique: Array = []
	for opening in openings:
		var dup := false
		for existing in unique:
			if str(existing["type"]) != str(opening["type"]):
				continue
			if abs(float(existing["along0"]) - float(opening["along0"])) < 0.05 \
					and abs(float(existing["along1"]) - float(opening["along1"])) < 0.05:
				dup = true
				break
		if not dup:
			unique.append(opening)
	return unique

func _wall_span(room: Dictionary, side: String) -> Vector2:
	if side == "north" or side == "south":
		return Vector2(room["x"], room["x"] + room["width"])
	return Vector2(room["z"], room["z"] + room["depth"])

func _shared_edge_overlap(a: Dictionary, b: Dictionary, side: String) -> Vector2:
	# Overlap of the shared edge in world X (N/S walls) or Z (E/W walls).
	if side == "north" or side == "south":
		var x0: float = maxf(a["x"], b["x"])
		var x1: float = minf(a["x"] + a["width"], b["x"] + b["width"])
		return Vector2(x0, x1)
	var z0: float = maxf(a["z"], b["z"])
	var z1: float = minf(a["z"] + a["depth"], b["z"] + b["depth"])
	return Vector2(z0, z1)

func _side_facing(a: Dictionary, b: Dictionary) -> String:
	# Which side of room `a` touches room `b`, based on shared edges.
	var ax0: float = a["x"]
	var ax1: float = a["x"] + a["width"]
	var az0: float = a["z"]
	var az1: float = a["z"] + a["depth"]
	var bx0: float = b["x"]
	var bx1: float = b["x"] + b["width"]
	var bz0: float = b["z"]
	var bz1: float = b["z"] + b["depth"]

	if abs(az1 - bz0) < adjacency_epsilon and ax0 < bx1 and ax1 > bx0:
		return "south"
	if abs(az0 - bz1) < adjacency_epsilon and ax0 < bx1 and ax1 > bx0:
		return "north"
	if abs(ax1 - bx0) < adjacency_epsilon and az0 < bz1 and az1 > bz0:
		return "east"
	if abs(ax0 - bx1) < adjacency_epsilon and az0 < bz1 and az1 > bz0:
		return "west"
	return ""

func _collect_neighbors(room: Dictionary, rooms: Array) -> Dictionary:
	# All adjacent room ids per side (a long facade can touch several rooms).
	var neighbors := {"north": [], "south": [], "east": [], "west": []}
	for other in rooms:
		if other["id"] == room["id"]:
			continue
		var side := _side_facing(room, other)
		if side != "":
			neighbors[side].append(str(other["id"]))
	return neighbors

func _is_apartment_room(mat_id: String) -> bool:
	return mat_id == "generic_room" or mat_id == "kitchen" or mat_id == "bathroom"

func _wall_finish_id(mat_id: String, room_id: String = "") -> String:
	## Visual wall family — apartments share one white plaster finish.
	if room_id == "upper_entrance" or mat_id == "stairs":
		return "stairs"
	if _is_apartment_room(mat_id):
		return "generic_room"
	if mat_id == "corridor":
		return "corridor"
	if mat_id == "entrance_hall":
		return "entrance_hall"
	return mat_id

func _add_carpet_floor(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float) -> void:
	## Carpet as an upward-facing quad only (no textured underside).
	var mat := _material_with_world_uv("room_carpet", Vector2(w, d), 2.6)
	var y: float = floor_y + 0.01
	var x0: float = x
	var x1: float = x + w
	var z0: float = z
	var z1: float = z + d
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Winding so normal faces up (+Y). UV covers the whole room.
	_st_uv_quad(st,
		Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)

	# Invisible collision slab under the carpet.
	var body := StaticBody3D.new()
	body.position = Vector3(x + w * 0.5, floor_y - 0.05, z + d * 0.5)
	body.set_meta("material_id", "room_carpet")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(w, 0.1, d)
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


# --- Furniture ----------------------------------------------------------------

func _room_hash(room_id: String) -> int:
	var h := 0
	for i in room_id.length():
		h = (h * 33 + room_id.unicode_at(i)) % 10007
	return h


func _opening_side_of_type(openings: Dictionary, type_name: String) -> String:
	for side in ["north", "south", "east", "west"]:
		for op in openings.get(side, []):
			var t: String = str(op.get("type", ""))
			if t == type_name or (type_name == "door" and (
					t == "door" or t == "closed_door" or t == "office_door")):
				return side
	return ""


func _opening_clear_rects(room: Dictionary, openings: Dictionary,
		include_windows: bool = false) -> Array:
	## World-XZ AABBs kept empty for doors (deep aisle) and optionally windows.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var door_aisle := 1.35
	var win_aisle := 0.75
	var pad := 0.35
	var rects: Array = []
	for side in ["north", "south", "east", "west"]:
		for op in openings.get(side, []):
			var t: String = str(op.get("type", ""))
			var aisle: float
			if t == "door" or t == "closed_door" or t == "office_door":
				aisle = door_aisle if t != "office_door" else 1.6
			elif include_windows and t == "window":
				aisle = win_aisle
			else:
				continue
			var a0: float = float(op["along0"]) - pad
			var a1: float = float(op["along1"]) + pad
			match side:
				"south":
					rects.append(Rect2(a0, z + d - aisle, a1 - a0, aisle))
				"north":
					rects.append(Rect2(a0, z, a1 - a0, aisle))
				"west":
					rects.append(Rect2(x, a0, aisle, a1 - a0))
				"east":
					rects.append(Rect2(x + w - aisle, a0, aisle, a1 - a0))
	return rects


## `clears`: doors, and whatever has been placed so far (each _place adds its own).
func _furn_hits_clear(cx: float, cz: float, half_x: float, half_z: float, clears: Array) -> bool:
	var item := Rect2(cx - half_x, cz - half_z, half_x * 2.0, half_z * 2.0)
	for c in clears:
		if item.intersects(c as Rect2):
			return true
	return false


func _room_view_kind(room: Dictionary, openings: Dictionary) -> String:
	## courtyard / street / other — drives sofa layout in the main building.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var has_south_win := false
	var has_north_win := false
	var has_east_win := false
	var has_west_win := false
	for op in openings.get("south", []):
		if str(op.get("type", "")) == "window":
			has_south_win = true
	for op in openings.get("north", []):
		if str(op.get("type", "")) == "window":
			has_north_win = true
	for op in openings.get("east", []):
		if str(op.get("type", "")) == "window":
			has_east_win = true
	for op in openings.get("west", []):
		if str(op.get("type", "")) == "window":
			has_west_win = true
	# Street facade rooms
	if has_south_win and z + d > 40.0:
		return "street"
	# Courtyard: rooms immediately south of the light well looking north into it
	if has_north_win and absf(z - 23.92) < 0.2:
		return "courtyard"
	# Kitchen / west-of-yard rooms looking east into the well
	if has_east_win and absf(x + w - 6.37) < 0.2:
		return "courtyard"
	# East-of-yard apartments looking west into the well
	if has_west_win and absf(x - 20.8) < 0.2:
		return "courtyard"
	return "other"


func _build_room_furniture(parent: Node3D, room: Dictionary, openings: Dictionary,
		floor_y: float) -> void:
	var room_id: String = str(room.get("id", ""))
	var mat_id: String = str(room.get("material_id", "generic_room"))
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var h := _room_hash(room_id)
	var kind := _room_view_kind(room, openings)
	var door_side := _opening_side_of_type(openings, "door")
	var window_side := _opening_side_of_type(openings, "window")
	if door_side == "":
		door_side = "south"
	if window_side == "":
		window_side = "north" if kind == "courtyard" else ("south" if kind == "street" else "west")
	var door_clears := _opening_clear_rects(room, openings, false)
	# Cabinets also stay out of window bays (desks/couches may still use window walls).
	var cab_clears := _opening_clear_rects(room, openings, true)

	var desk_mat_id := "desk_black" if (h % 2) == 0 else "desk_brown"
	var couch_mat_id := "couch_grey"
	if kind == "street" and (h % 3) != 0:
		couch_mat_id = "couch_white"  # mostly white leather on street; occasional grey
	var cab_mat_id := "cabinet_dark" if (h % 3) == 0 else "cabinet_brown"

	var furn := Node3D.new()
	furn.name = "Furniture"
	parent.add_child(furn)
	_cur_room_center = Vector3(x + w * 0.5, floor_y, z + d * 0.5)
	if mat_id == "kitchen":
		return      # RoomFurnish: counters, fridge, table

	# Thinkhome: staged office — giant filthy blue L-sofa, big desks, whiteboard, cutter.
	if room_id == "thinkhome":
		_build_thinkhome_furniture(furn, x, z, w, d, floor_y, door_clears)
		return

	if kind == "courtyard":
		# Never put the couch on the door wall — piers are too narrow. Park it on a
		# side wall near the door end; desks stay on the window wall.
		var couch_side := "west" if (h % 2) == 0 else "east"
		_place_couch_on_side_near_door(furn, x, z, w, d, floor_y, couch_side, door_side,
			couch_mat_id, true, door_clears)
		_place_desk_pair_at_window(furn, x, z, w, d, floor_y, window_side, desk_mat_id, door_clears)
	elif kind == "street":
		# Window wall vs side wall — never furniture on the door wall.
		var couch_at_window: bool = (h % 2) == 0
		var side := "west" if (h % 4) < 2 else "east"
		if couch_at_window:
			_place_couch_at_window(furn, x, z, w, d, floor_y, window_side, couch_mat_id, false,
				door_clears)
			_place_desks_on_side(furn, x, z, w, d, floor_y, side, desk_mat_id, door_clears)
		else:
			_place_couch_on_side_near_door(furn, x, z, w, d, floor_y, side, door_side,
				couch_mat_id, false, door_clears)
			_place_desk_pair_at_window(furn, x, z, w, d, floor_y, window_side, desk_mat_id,
				door_clears)
	else:
		# Secondary rooms (filamentor / mmj / thinkhome wing): desks only, one if it is tiny.
		var n_desks := 2 + (h % 2) if minf(w, d) > 3.5 else 1
		_place_desks_scattered(furn, x, z, w, d, floor_y, n_desks, desk_mat_id, h, door_clears,
			door_side)

	# Storage cabinets — corners / solid walls only; skip door & window bays.
	var n_cabs := 1 + (h % 2)
	_place_cabinets(furn, x, z, w, d, floor_y, n_cabs, cab_mat_id, h, cab_clears + door_clears,
		door_side, window_side)


func _build_thinkhome_furniture(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, clears: Array) -> void:
	## Staged office: giant filthy blue L-sofa, oversized desks, whiteboard, bloody cutter.
	var inset := 0.42
	# Giant L-sofa along the north wall, chaise toward the west (window) side.
	var sofa_along := minf(5.1, w - 1.1)
	var sofa_depth := 1.25
	var chaise_len := 2.35
	var sofa_cx := x + inset + sofa_along * 0.5 + 0.15
	var sofa_cz := z + inset + sofa_depth * 0.5
	if not _furn_hits_clear(sofa_cx, sofa_cz, sofa_along * 0.5, sofa_depth * 0.5, clears):
		_add_extended_sofa(parent, Vector3(sofa_cx, floor_y, sofa_cz), sofa_along, sofa_depth,
			chaise_len, 0.0, "couch_blue")

	# Two large desks along the west window wall (south of the sofa chaise).
	var desk_w := minf(2.4, d * 0.32)
	var desk_d := 1.15
	var desk_x := x + inset + desk_d * 0.5
	var desk_z0 := z + d * 0.42
	var desk_z1 := z + d - 1.35 - desk_w * 0.5
	_try_add_desk(parent, desk_x, floor_y, desk_z0, desk_w, desk_d, -PI * 0.5, "desk_black", clears)
	_try_add_desk(parent, desk_x, floor_y, desk_z1, desk_w, desk_d, -PI * 0.5, "desk_brown", clears)

	# Whiteboard on the north wall, mounted above the sofa.
	var board_w := minf(4.6, w - 1.0)
	var board_h := 1.65
	var board_cx := sofa_cx
	var board_cy := floor_y + 2.25  # clears the sofa back (~1.26m)
	var board_cz := z + inset + 0.06
	_add_whiteboard(parent, Vector3(board_cx, board_cy, board_cz), board_w, board_h, 0.0)

	# Bloody cardboard cutter left on the desk by the door.
	_add_cardboard_cutter(parent, Vector3(desk_x + 0.28, floor_y + 0.75, desk_z1),
		deg_to_rad(-52.0))


func _add_extended_sofa(parent: Node3D, pos: Vector3, along: float, depth: float,
		chaise_len: float, yaw: float, mat_id: String) -> void:
	## Oversized filthy L-sofa: main run + chaise on local -X (west when yaw=0 on north wall).
	var mat := _get_material(mat_id)
	var node := Node3D.new()
	node.name = "ExtendedSofa"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var seat_h := 0.48
	var back_h := 0.78
	var arm_w := 0.2
	# Main seat
	_add_box(node, Vector3(0.0, seat_h * 0.5, 0.0),
		Vector3(along, seat_h, depth), mat, true, mat_id)
	# Tall back against local -Z (wall)
	_add_box(node, Vector3(0.0, seat_h + back_h * 0.5, -depth * 0.5 + 0.12),
		Vector3(along - arm_w * 0.3, back_h, 0.22), mat, false, mat_id)
	# Arms
	_add_box(node, Vector3(-along * 0.5 + arm_w * 0.5, seat_h * 0.55 + 0.14, 0.0),
		Vector3(arm_w, seat_h * 0.75, depth * 0.95), mat, false, mat_id)
	_add_box(node, Vector3(along * 0.5 - arm_w * 0.5, seat_h * 0.55 + 0.14, 0.0),
		Vector3(arm_w, seat_h * 0.75, depth * 0.95), mat, false, mat_id)
	# Chaise / extendable section — local -X is west when yaw=0 on the north wall.
	var chaise_cx := -along * 0.5 + chaise_len * 0.35
	_add_box(node, Vector3(chaise_cx, seat_h * 0.42, depth * 0.55),
		Vector3(chaise_len * 0.7, seat_h * 0.78, depth * 0.95), mat, true, mat_id)
	# Soft cushion slabs on the seat
	_add_box(node, Vector3(-along * 0.22, seat_h + 0.06, 0.05),
		Vector3(along * 0.38, 0.1, depth * 0.72), mat, false, mat_id)
	_add_box(node, Vector3(along * 0.22, seat_h + 0.06, 0.05),
		Vector3(along * 0.38, 0.1, depth * 0.72), mat, false, mat_id)
	_hide_box_visuals(node)
	# Kenney's long sofa has its chaise on +X; mirror it onto -X. Footprint spans
	# the main run plus the chaise poking forward.
	var total_d := depth * 0.5 + depth * 0.55 + depth * 0.95 * 0.5
	_kit(node, "loungeSofaLong", Vector3(0.0, 0.0, -depth * 0.5 + total_d * 0.5),
		Vector3(-along, seat_h + back_h, total_d), 0.0,
		{"fabric": mat, "wood": _kit_material("metal_dark")})


func _add_whiteboard(parent: Node3D, pos: Vector3, width: float, height: float,
		yaw: float) -> void:
	var board_mat := _get_material("whiteboard")
	var frame_mat := _office_frame_material()
	var node := Node3D.new()
	node.name = "Whiteboard"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var thick := 0.04
	var frame_t := 0.05
	# Board face (local +Z into room when yaw=0 on north wall — wait: north wall
	# board should face +Z into room. pos is near north wall; yaw 0 keeps +Z southward.)
	_add_box(node, Vector3(0.0, 0.0, 0.0),
		Vector3(width, height, thick), board_mat, false, "whiteboard")
	# Thin metal frame
	_add_box(node, Vector3(0.0, height * 0.5 - frame_t * 0.5, 0.0),
		Vector3(width + frame_t * 2.0, frame_t, thick + 0.02), frame_mat, false, "window_frame")
	_add_box(node, Vector3(0.0, -height * 0.5 + frame_t * 0.5, 0.0),
		Vector3(width + frame_t * 2.0, frame_t, thick + 0.02), frame_mat, false, "window_frame")
	_add_box(node, Vector3(-width * 0.5 - frame_t * 0.5, 0.0, 0.0),
		Vector3(frame_t, height, thick + 0.02), frame_mat, false, "window_frame")
	_add_box(node, Vector3(width * 0.5 + frame_t * 0.5, 0.0, 0.0),
		Vector3(frame_t, height, thick + 0.02), frame_mat, false, "window_frame")
	# Marker tray
	_add_box(node, Vector3(0.0, -height * 0.5 - 0.04, 0.04),
		Vector3(width * 0.85, 0.04, 0.08), frame_mat, false, "window_frame")


func _add_cardboard_cutter(parent: Node3D, pos: Vector3, yaw: float) -> void:
	## Oversized utility knife — plastic handle + bloody sliding blade.
	var blade_mat := _get_material("cutter_blade")
	var handle_mat := _get_material("cutter_handle")
	var node := Node3D.new()
	node.name = "BloodyCardboardCutter"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var s := 1.7  # prop scale, the highlight does the rest
	# Handle body
	_add_box(node, Vector3(-0.04 * s, 0.012 * s, 0.0),
		Vector3(0.11 * s, 0.022 * s, 0.032 * s), handle_mat, false, "cutter_handle")
	# Grip ridges
	_add_box(node, Vector3(-0.06 * s, 0.02 * s, 0.0),
		Vector3(0.05 * s, 0.01 * s, 0.028 * s), handle_mat, false, "cutter_handle")
	# Bloody blade sticking out
	_add_box(node, Vector3(0.055 * s, 0.01 * s, 0.0),
		Vector3(0.085 * s, 0.006 * s, 0.018 * s), blade_mat, false, "cutter_blade")
	# Dried blood smear under the tip
	var drip := MeshInstance3D.new()
	var drip_mesh := BoxMesh.new()
	drip_mesh.size = Vector3(0.04 * s, 0.002 * s, 0.025 * s)
	drip.mesh = drip_mesh
	drip.position = Vector3(0.09 * s, 0.001 * s, 0.01 * s)
	var drip_mat := StandardMaterial3D.new()
	drip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drip_mat.albedo_color = Color(0.35, 0.05, 0.04)
	drip.material_override = drip_mat
	node.add_child(drip)


func _build_room6b_props(parent: Node3D, room: Dictionary, openings: Dictionary,
		floor_y: float) -> void:
	## Floor-2 room_6b: desk + closed MacBook under the Sáblík poster, twin white couches.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var clears := _opening_clear_rects(room, openings, false)
	var props := Node3D.new()
	props.name = "Room6bProps"
	parent.add_child(props)

	var inset := 0.4
	# Desk against the west wall, centered under the campaign poster.
	var desk_along := 1.85  # local X after yaw — runs along the wall (Z)
	var desk_depth := 0.95
	var desk_cx := x + inset + desk_depth * 0.5
	var desk_cz := z + d * 0.42
	# Keep clear of the north door aisle if needed.
	desk_cz = clampf(desk_cz, z + 2.0 + desk_along * 0.5, z + d - 1.2 - desk_along * 0.5)
	if _furn_hits_clear(desk_cx, desk_cz, desk_depth * 0.5, desk_along * 0.5, clears):
		desk_cz = z + d * 0.55
	_add_desk(props, Vector3(desk_cx, floor_y, desk_cz), desk_along, desk_depth,
		-PI * 0.5, "desk_black")
	# Closed MacBook on the desktop, facing into the room.
	_add_macbook_pro(props, Vector3(desk_cx + 0.08, floor_y + 0.76, desk_cz), -PI * 0.5)

	# Campaign poster on the west wall, directly above the desk.
	var poster_w := 2.35
	var poster_h := poster_w * (114.0 / 300.0)
	var poster_cx := x + inset + 0.08
	var poster_cy := floor_y + 1.85
	_add_wall_poster(props, Vector3(poster_cx, poster_cy, desk_cz), poster_w, poster_h,
		PI * 0.5, "poster_sablik")

	# Two identical white couches side-by-side along the east wall, facing the desk/poster.
	var couch_along := minf(2.15, (d - 3.2) * 0.48)
	var couch_depth := 0.95
	var couch_gap := 0.08
	var couch_cx := x + w - inset - couch_depth * 0.5
	var pair_span := couch_along * 2.0 + couch_gap
	var pair_z0 := desk_cz - pair_span * 0.5 + couch_along * 0.5
	pair_z0 = clampf(pair_z0, z + 1.6 + couch_along * 0.5, z + d - 1.4 - couch_along * 0.5 - couch_gap - couch_along)
	var couch_yaw := -PI * 0.5  # face -X into the room
	_add_couch(props, Vector3(couch_cx, floor_y, pair_z0), couch_along, couch_depth,
		couch_yaw, "couch_white", false)
	_add_couch(props, Vector3(couch_cx, floor_y, pair_z0 + couch_along + couch_gap),
		couch_along, couch_depth, couch_yaw, "couch_white", false)


func _add_macbook_pro(parent: Node3D, pos: Vector3, yaw: float) -> void:
	## Closed 15" silver MacBook Pro sitting on a desk.
	var silver := _get_material("macbook_silver")
	var node := Node3D.new()
	node.name = "MacBookPro"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var base_w := 0.36
	var base_d := 0.24
	var base_t := 0.012
	var lid_t := 0.01
	# Base / keyboard deck
	_add_box(node, Vector3(0.0, base_t * 0.5, 0.0),
		Vector3(base_w, base_t, base_d), silver, false, "macbook_silver")
	# Closed lid stacked on top
	_add_box(node, Vector3(0.0, base_t + lid_t * 0.5, 0.0),
		Vector3(base_w, lid_t, base_d), silver, false, "macbook_silver")
	# Subtle Apple-logo-ish bump on lid top (no branding — just a small silver disc)
	_add_box(node, Vector3(0.0, base_t + lid_t + 0.001, -base_d * 0.05),
		Vector3(0.028, 0.002, 0.028), silver, false, "macbook_silver")


func _add_open_macbook(parent: Node3D, pos: Vector3, yaw: float, open_angle_deg: float = 110.0) -> Node3D:
	## Open MacBook with hinged lid + screen texture. Returns root; lid is child "Lid".
	var silver := _get_material("macbook_silver")
	var screen := _get_material("macbook_screen")
	var node := Node3D.new()
	node.name = "MacBookOpen"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var base_w := 0.36
	var base_d := 0.24
	var base_t := 0.012
	var lid_t := 0.01
	_add_box(node, Vector3(0.0, base_t * 0.5, 0.0),
		Vector3(base_w, base_t, base_d), silver, false, "macbook_silver")
	# Hinge at back edge of deck (−Z).
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0.0, base_t, -base_d * 0.5)
	node.add_child(lid)
	# Lid mesh extends forward (+Z) from hinge in local space when closed (angle 0).
	_add_box(lid, Vector3(0.0, lid_t * 0.5, base_d * 0.5),
		Vector3(base_w, lid_t, base_d), silver, false, "macbook_silver")
	# Inner screen on underside of lid (faces keyboard when open).
	_add_box(lid, Vector3(0.0, -0.001, base_d * 0.5),
		Vector3(base_w * 0.92, 0.002, base_d * 0.88), screen, false, "macbook_screen")
	lid.rotation.x = deg_to_rad(-open_angle_deg)
	return node


func _add_wall_poster(parent: Node3D, pos: Vector3, width: float, height: float,
		yaw: float, mat_id: String) -> void:
	## Flat poster quad — unshaded so campaign art stays readable in dark rooms.
	var tex: Texture2D = null
	if TEXTURE_PATHS.has(mat_id):
		var path: String = TEXTURE_PATHS[mat_id]
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.new()
			if img.load(abs_path) == OK:
				tex = ImageTexture.create_from_image(img)
		if tex == null and ResourceLoader.exists(path):
			tex = load(path) as Texture2D
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color.WHITE
	if tex != null:
		mat.albedo_texture = tex
	mat.render_priority = 3

	var node := Node3D.new()
	node.name = "WallPoster"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	# Thin dark backing
	var frame_mat := StandardMaterial3D.new()
	frame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frame_mat.albedo_color = Color(0.06, 0.06, 0.07)
	_add_box(node, Vector3(0.0, 0.0, -0.01),
		Vector3(width + 0.06, height + 0.06, 0.014), frame_mat, false, "")
	# Printed face (local +Z into the room) — double-sided UV quad.
	var hx := width * 0.5
	var hy := height * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-hx, -hy, 0.0)
	var b := Vector3(hx, -hy, 0.0)
	var c := Vector3(hx, hy, 0.0)
	var dpt := Vector3(-hx, hy, 0.0)
	_st_uv_quad(st, a, b, c, dpt, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	_st_uv_quad(st, b, a, dpt, c, Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)


func _place_couch_at_window(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, window_side: String, mat_id: String, convertible: bool,
		clears: Array) -> void:
	var along := minf(2.6, (w if window_side in ["south", "north"] else d) * 0.55)
	var depth := 0.95
	var inset := 0.45
	var cx := x + w * 0.5
	var cz := z + d * 0.5
	var yaw := 0.0
	var half_x := along * 0.5
	var half_z := depth * 0.5
	# Couch faces local +Z; Godot Y-rot maps +Z → (sin yaw, 0, cos yaw).
	match window_side:
		"south":
			cz = z + d - inset - depth * 0.5
			yaw = PI  # face -Z (into room)
		"north":
			cz = z + inset + depth * 0.5
			yaw = 0.0  # face +Z (into room)
		"west":
			cx = x + inset + depth * 0.5
			yaw = PI * 0.5  # face +X (into room)
			half_x = depth * 0.5
			half_z = along * 0.5
		"east":
			cx = x + w - inset - depth * 0.5
			yaw = -PI * 0.5  # face -X (into room)
			half_x = depth * 0.5
			half_z = along * 0.5
	if _furn_hits_clear(cx, cz, half_x, half_z, clears):
		return
	clears.append(Rect2(cx - half_x, cz - half_z, half_x * 2.0, half_z * 2.0))
	_add_couch(parent, Vector3(cx, floor_y, cz), along, depth, yaw, mat_id, convertible)


func _place_couch_on_side_near_door(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, side: String, door_side: String, mat_id: String, convertible: bool,
		clears: Array) -> void:
	## Couch on an east/west wall, biased toward the door end but clear of the aisle.
	var along := minf(2.3, d * 0.42)
	var depth := 1.05 if convertible else 0.9
	var inset := 0.4
	var end_pad := 1.55  # stay away from door-wall corners
	var far_pad := 0.55
	var cx: float
	var cz: float
	var yaw := 0.0
	# Position along the side wall: nearer the door end.
	var z0 := z + end_pad + along * 0.5
	var z1 := z + d - end_pad - along * 0.5
	if door_side == "south":
		cz = z1
	elif door_side == "north":
		cz = z0
	else:
		cz = z + d * 0.45
	cz = clampf(cz, z + far_pad + along * 0.5, z + d - far_pad - along * 0.5)
	match side:
		"west":
			cx = x + inset + depth * 0.5
			yaw = PI * 0.5  # face +X into room
		"east":
			cx = x + w - inset - depth * 0.5
			yaw = -PI * 0.5  # face -X into room
		_:
			return
	if _furn_hits_clear(cx, cz, depth * 0.5, along * 0.5, clears):
		# Slide toward room center along the side wall.
		cz = z + d * 0.5
		if _furn_hits_clear(cx, cz, depth * 0.5, along * 0.5, clears):
			return
	clears.append(Rect2(cx - depth * 0.5, cz - along * 0.5, depth, along))
	_add_couch(parent, Vector3(cx, floor_y, cz), along, depth, yaw, mat_id, convertible)


func _place_desk_pair_at_window(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, window_side: String, desk_mat_id: String, clears: Array) -> void:
	## Two wide desks along the window wall, one toward each side — never on a door wall.
	var desk_w := minf(1.85, w * 0.36)
	var desk_d := 0.9
	var inset := 0.35
	var side_pad := 0.35
	match window_side:
		"south":
			var dz := z + d - inset - desk_d * 0.5
			_try_add_desk(parent, x + side_pad + desk_w * 0.5, floor_y, dz,
				desk_w, desk_d, PI, desk_mat_id, clears)
			_try_add_desk(parent, x + w - side_pad - desk_w * 0.5, floor_y, dz,
				desk_w, desk_d, PI, desk_mat_id, clears)
		"north":
			var dz2 := z + inset + desk_d * 0.5
			_try_add_desk(parent, x + side_pad + desk_w * 0.5, floor_y, dz2,
				desk_w, desk_d, 0.0, desk_mat_id, clears)
			_try_add_desk(parent, x + w - side_pad - desk_w * 0.5, floor_y, dz2,
				desk_w, desk_d, 0.0, desk_mat_id, clears)
		"west":
			var dx := x + inset + desk_d * 0.5
			var along_w := minf(1.85, d * 0.36)
			_try_add_desk(parent, dx, floor_y, z + side_pad + along_w * 0.5,
				along_w, desk_d, -PI * 0.5, desk_mat_id, clears)
			_try_add_desk(parent, dx, floor_y, z + d - side_pad - along_w * 0.5,
				along_w, desk_d, -PI * 0.5, desk_mat_id, clears)
		"east":
			var dx2 := x + w - inset - desk_d * 0.5
			var along_w2 := minf(1.85, d * 0.36)
			_try_add_desk(parent, dx2, floor_y, z + side_pad + along_w2 * 0.5,
				along_w2, desk_d, PI * 0.5, desk_mat_id, clears)
			_try_add_desk(parent, dx2, floor_y, z + d - side_pad - along_w2 * 0.5,
				along_w2, desk_d, PI * 0.5, desk_mat_id, clears)


func _place_desks_on_side(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, side: String, desk_mat_id: String, clears: Array) -> void:
	## One or two desks mid-wall on an east/west side (away from door aisle).
	var desk_w := minf(1.85, d * 0.34)
	var desk_d := 0.9
	var inset := 0.35
	var cx: float
	var yaw := 0.0
	match side:
		"west":
			cx = x + inset + desk_d * 0.5
			yaw = -PI * 0.5
		"east":
			cx = x + w - inset - desk_d * 0.5
			yaw = PI * 0.5
		_:
			return
	# Prefer the half of the room farther from typical north/south doors: mid + offset.
	var cz_a := z + d * 0.38
	var cz_b := z + d * 0.62
	_try_add_desk(parent, cx, floor_y, cz_a, desk_w, desk_d, yaw, desk_mat_id, clears)
	_try_add_desk(parent, cx, floor_y, cz_b, desk_w, desk_d, yaw, desk_mat_id, clears)


func _place_desks_scattered(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, count: int, desk_mat_id: String, seed_h: int, clears: Array,
		door_side: String) -> void:
	var desk_w := minf(1.85, w * 0.4)
	var desk_d := 0.85
	var margin := 0.4
	# Prefer corners on the wall opposite the door.
	var spots: Array = []
	var yaws: Array = []
	var avoid_n := door_side == "north"
	var avoid_s := door_side == "south"
	if not avoid_n:
		spots.append(Vector3(x + margin + desk_w * 0.5, floor_y, z + margin + desk_d * 0.5))
		yaws.append(0.0)
		spots.append(Vector3(x + w - margin - desk_w * 0.5, floor_y, z + margin + desk_d * 0.5))
		yaws.append(0.0)
	if not avoid_s:
		spots.append(Vector3(x + margin + desk_w * 0.5, floor_y, z + d - margin - desk_d * 0.5))
		yaws.append(PI)
		spots.append(Vector3(x + w - margin - desk_w * 0.5, floor_y, z + d - margin - desk_d * 0.5))
		yaws.append(PI)
	# Side-wall backups if door wall ate both ends.
	if spots.is_empty() or door_side in ["east", "west"]:
		spots.append(Vector3(x + margin + desk_d * 0.5, floor_y, z + d * 0.4))
		yaws.append(-PI * 0.5)
		spots.append(Vector3(x + w - margin - desk_d * 0.5, floor_y, z + d * 0.6))
		yaws.append(PI * 0.5)
	var start: int = seed_h % maxi(spots.size(), 1)
	var placed := 0
	for i in spots.size():
		if placed >= count:
			break
		var idx: int = (start + i) % spots.size()
		var p: Vector3 = spots[idx]
		var yaw: float = float(yaws[idx])
		# Local sizes stay desk_w × desk_d; yaw orients them. Side-wall backups use
		# desk_w along the wall (local X after ±90°).
		var local_x := desk_w
		var local_z := desk_d
		if absf(absf(yaw) - PI * 0.5) < 0.1:
			local_x = minf(1.85, d * 0.34)
		if _try_add_desk(parent, p.x, floor_y, p.z, local_x, local_z, yaw, desk_mat_id, clears):
			placed += 1


func _try_add_desk(parent: Node3D, cx: float, floor_y: float, cz: float,
		desk_x: float, desk_z: float, yaw: float, desk_mat_id: String, clears: Array) -> bool:
	## desk_x/desk_z are local sizes; world footprint depends on yaw.
	var half_x: float
	var half_z: float
	if absf(yaw) < 0.1 or absf(absf(yaw) - PI) < 0.1:
		half_x = desk_x * 0.5
		half_z = desk_z * 0.5
	else:
		half_x = desk_z * 0.5
		half_z = desk_x * 0.5
	if _furn_hits_clear(cx, cz, half_x, half_z, clears):
		return false
	clears.append(Rect2(cx - half_x, cz - half_z, half_x * 2.0, half_z * 2.0))
	_add_desk(parent, Vector3(cx, floor_y, cz), desk_x, desk_z, yaw, desk_mat_id)
	return true


func _place_cabinets(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, count: int, mat_id: String, seed_h: int, clears: Array,
		door_side: String, window_side: String) -> void:
	## Park cabinets against solid wall stretches — never over door/window clear zones.
	var candidates: Array = []
	# Prefer solid walls first, then door/window walls (corners only).
	var solid: Array = []
	var busy: Array = []
	for side in ["north", "south", "east", "west"]:
		if side == door_side or side == window_side:
			busy.append(side)
		else:
			solid.append(side)
	for side in solid + busy:
		var fracs: Array = [0.18, 0.82]
		if side == door_side or side == window_side:
			fracs = [0.12, 0.88]  # extreme corners only — opening sits mid-wall
		for fi in fracs.size():
			var tall: bool = ((seed_h + int(fi) + str(side).length()) % 2) == 0
			candidates.append({
				"side": side,
				"frac": float(fracs[fi]),
				"tall": tall,
			})
	var start: int = seed_h % maxi(candidates.size(), 1)
	var placed := 0
	for i in candidates.size():
		if placed >= count:
			break
		var c: Dictionary = candidates[(start + i) % candidates.size()]
		if _try_place_cabinet(parent, x, z, w, d, floor_y, str(c["side"]), float(c["frac"]),
				bool(c["tall"]), mat_id, clears):
			placed += 1


func _try_place_cabinet(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, side: String, frac: float, tall: bool, mat_id: String,
		clears: Array) -> bool:
	var along_w: float = 0.85 if tall else (1.15 if (int(frac * 10.0) % 2) == 0 else 0.7)
	var depth: float = 0.42 if tall else 0.4
	var height: float = 2.15 if tall else (0.95 if along_w > 1.0 else 1.25)
	var inset := 0.28
	var cx: float
	var cz: float
	var yaw := 0.0
	var half_x: float
	var half_z: float
	match side:
		"south":
			cx = x + w * frac
			cz = z + d - inset - depth * 0.5
			yaw = PI
			half_x = along_w * 0.5
			half_z = depth * 0.5
		"north":
			cx = x + w * frac
			cz = z + inset + depth * 0.5
			yaw = 0.0
			half_x = along_w * 0.5
			half_z = depth * 0.5
		"west":
			cx = x + inset + depth * 0.5
			cz = z + d * frac
			yaw = PI * 0.5
			half_x = depth * 0.5
			half_z = along_w * 0.5
		"east":
			cx = x + w - inset - depth * 0.5
			cz = z + d * frac
			yaw = -PI * 0.5
			half_x = depth * 0.5
			half_z = along_w * 0.5
		_:
			return false
	# Keep clear of room bounds.
	if cx - half_x < x + 0.15 or cx + half_x > x + w - 0.15 \
			or cz - half_z < z + 0.15 or cz + half_z > z + d - 0.15:
		return false
	if _furn_hits_clear(cx, cz, half_x, half_z, clears):
		return false
	clears.append(Rect2(cx - half_x, cz - half_z, half_x * 2.0, half_z * 2.0))
	_add_cabinet(parent, Vector3(cx, floor_y, cz), along_w, depth, height, yaw, mat_id)
	return true


func _add_cabinet(parent: Node3D, pos: Vector3, along: float, depth: float, height: float,
		yaw: float, mat_id: String) -> void:
	var mat := _get_material(mat_id)
	var node := Node3D.new()
	node.name = "Cabinet"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	# Body
	_add_box(node, Vector3(0.0, height * 0.5, 0.0),
		Vector3(along, height, depth), mat, true, mat_id)
	# Slightly proud door faces (front = local +Z)
	var door_t := 0.03
	_add_box(node, Vector3(0.0, height * 0.5, depth * 0.5 - door_t * 0.5 + 0.005),
		Vector3(along * 0.92, height * 0.92, door_t), mat, false, mat_id)
	# Top crown strip on tall units
	if height > 1.6:
		_add_box(node, Vector3(0.0, height - 0.04, 0.0),
			Vector3(along * 1.04, 0.08, depth * 1.06), mat, false, mat_id)
	_hide_box_visuals(node)
	# Office storage: closed cupboards when tall, steel drawer units when low.
	var h := _room_hash(str(pos))
	if height > 1.6 and (h % 3) != 0:
		_kit(node, "bookcaseClosedDoors", Vector3.ZERO, Vector3(along, height, depth), 0.0,
			{"wood": mat, "fabric": mat, "metal": _kit_material("metal_dark")})
	else:
		var steel := _kit_material("metal").duplicate() as ShaderMaterial
		steel.set_shader_parameter("albedo_color", [Color(0.46, 0.48, 0.5), Color(0.66, 0.63, 0.55),
			Color(0.32, 0.33, 0.35)][h % 3])
		var units := maxi(1, int(round(along / 0.47)))
		var uw := along / float(units)
		for i in units:
			var u := Node3D.new()
			u.position = Vector3(-along * 0.5 + uw * (float(i) + 0.5), 0.0, 0.0)
			node.add_child(u)
			RoomFurnish.filing_cabinet(u, Vector3(uw, height, depth), 4 if height > 1.1 else 3,
				steel, _kit_material("metal_dark"))


func _fill_shelves(node: Node3D, along: float, height: float, depth: float, h: int) -> void:
	## Rows of book spines on open shelves so they never read as empty frames.
	var rng := RandomNumberGenerator.new()
	rng.seed = h
	var shelf_n := 4 if height > 1.6 else 2
	var spine := [Color(0.32, 0.12, 0.1), Color(0.14, 0.2, 0.28), Color(0.5, 0.42, 0.3),
		Color(0.18, 0.22, 0.14), Color(0.42, 0.36, 0.3), Color(0.1, 0.1, 0.11)]
	var books := MultiMesh.new()
	books.transform_format = MultiMesh.TRANSFORM_3D
	books.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	books.mesh = bm
	var xfs := []
	for si in shelf_n:
		var y0 := 0.06 + (height - 0.1) * float(si) / float(shelf_n)
		var gap := (height - 0.1) / float(shelf_n)
		var xx := -along * 0.5 + 0.06
		while xx < along * 0.5 - 0.08:
			if rng.randf() < 0.12:
				xx += rng.randf_range(0.08, 0.2)
				continue
			var bw := rng.randf_range(0.025, 0.05)
			var bh := minf(gap * rng.randf_range(0.55, 0.82), 0.32)
			var bd := depth * rng.randf_range(0.6, 0.8)
			var lean := 0.0 if rng.randf() < 0.85 else rng.randf_range(-0.25, 0.25)
			var b := Basis(Vector3(0, 0, 1), lean).scaled(Vector3(bw, bh, bd))
			xfs.append([Transform3D(b, Vector3(xx + bw * 0.5, y0 + bh * 0.5 + 0.02, 0.0)),
				(spine[rng.randi() % spine.size()] as Color).darkened(rng.randf_range(0.0, 0.3))])
			xx += bw + 0.004
	books.instance_count = xfs.size()
	for i in xfs.size():
		books.set_instance_transform(i, xfs[i][0])
		books.set_instance_color(i, xfs[i][1])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ShelfBooks"
	mmi.multimesh = books
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mmi)


# --- Ceiling lights + wall switches ----------------------------------------

const LIGHT_SWITCH_SCRIPT: Script = preload("res://scripts/light_switch.gd")
const ROOF_LADDER_SCRIPT: Script = preload("res://scripts/roof_ladder.gd")


func _build_room_ceiling_lights(parent: Node3D, room: Dictionary, openings: Dictionary,
		floor_y: float, ceiling_y: float, floor_index: int = 0) -> void:
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var area := w * d
	var root := Node3D.new()
	root.name = "RoomLights"
	parent.add_child(root)

	# Apartment plaster slab is centered at ceiling_y - 0.2 with height 0.08,
	# so its underside is at ceiling_y - 0.24. Hang fixtures fully below that.
	var ceiling_bottom: float = ceiling_y - 0.24
	var body_h := 0.11
	var air_gap := 0.06
	var fixture_y: float = ceiling_bottom - air_gap - body_h * 0.5
	var lights: Array = []
	var glows: Array = []

	# One or two institutional louvers depending on room size.
	var positions: Array = [Vector3(x + w * 0.5, fixture_y, z + d * 0.5)]
	if area > 45.0:
		positions = [
			Vector3(x + w * 0.5, fixture_y, z + d * 0.32),
			Vector3(x + w * 0.5, fixture_y, z + d * 0.68),
		]
	elif w > d * 1.25:
		positions = [
			Vector3(x + w * 0.32, fixture_y, z + d * 0.5),
			Vector3(x + w * 0.68, fixture_y, z + d * 0.5),
		]

	var fixture_len := clampf(minf(w, d) * 0.38, 1.0, 1.65)
	var fixture_wid := clampf(fixture_len * 0.36, 0.4, 0.62)
	for i in positions.size():
		var yaw := 0.0 if d >= w * 0.9 else PI * 0.5
		var built: Dictionary = _add_ceiling_light_fixture(root, positions[i], fixture_len,
			fixture_wid, body_h, yaw)
		lights.append(built["light"])
		glows.append(built["glow"])

	_add_room_light_switch(root, room, openings, floor_y, lights, glows,
		_lights_start_on(floor_index, str(room.get("id", ""))))


func _lights_start_on(floor_index: int, room_id: String) -> bool:
	## Rooms that feel lived-in / already occupied when you arrive.
	if room_id == "entrance" or room_id == "upper_entrance":
		return true
	if floor_index == 2 and room_id == "main_corridor":
		return true
	if floor_index == 2 and room_id == "room_6b":
		return true
	return false


func _fixture_material(mat_id: String) -> Material:
	## Stable (no vertex snap) material so fixtures don't z-fight the ceiling.
	var mat := _get_material(mat_id).duplicate()
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		sm.set_shader_parameter("vertex_jitter", 0.0)
		sm.render_priority = 3
	return mat


func _add_ceiling_light_fixture(parent: Node3D, pos: Vector3, length: float, width: float,
		body_h: float, yaw: float) -> Dictionary:
	var housing := _fixture_material("ceiling_light_housing")
	var louver := _fixture_material("ceiling_light_louver")
	var node := Node3D.new()
	node.name = "CeilingLight"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)

	# Housing tray — entirely in local space around origin (world Y = pos.y).
	_add_box(node, Vector3(0.0, 0.0, 0.0),
		Vector3(length, body_h, width), housing, false, "ceiling_light_housing")
	# Thin rim under the tray
	_add_box(node, Vector3(0.0, -body_h * 0.5 + 0.015, 0.0),
		Vector3(length + 0.03, 0.025, width + 0.03), housing, false, "ceiling_light_housing")
	# Chrome louver on the underside (facing the room)
	_add_box(node, Vector3(0.0, -body_h * 0.5 - 0.01, 0.0),
		Vector3(length * 0.9, 0.018, width * 0.8), louver, false, "ceiling_light_louver")

	# Warm emissive panel — only visible when the switch is on.
	var glow_mi := MeshInstance3D.new()
	glow_mi.name = "Glow"
	var glow_box := BoxMesh.new()
	glow_box.size = Vector3(length * 0.88, 0.014, width * 0.78)
	glow_mi.mesh = glow_box
	glow_mi.position = Vector3(0.0, -body_h * 0.5 - 0.025, 0.0)
	glow_mi.visible = false
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.88, 0.6, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.75, 0.4)
	glow_mat.emission_energy_multiplier = 7.0
	glow_mat.render_priority = 4
	glow_mi.material_override = glow_mat
	node.add_child(glow_mi)

	# Soft warm omni below the tray so front-faces of the room get lit.
	var light := _make_warm_omni(Vector3(0.0, -0.45, 0.0), maxf(length * 5.0, 9.0), 2.2)
	node.add_child(light)

	return {"light": light, "glow": glow_mi}


func _add_room_light_switch(parent: Node3D, room: Dictionary, openings: Dictionary,
		floor_y: float, lights: Array, glows: Array, start_on: bool = false) -> void:
	var door := _first_entry_opening(openings)
	if door.is_empty():
		for light in lights:
			if light is Light3D:
				(light as Light3D).light_energy = 0.0
				(light as Light3D).visible = false
		return
	_place_light_switch(parent, room, str(door["side"]), door["opening"] as Dictionary,
		floor_y, lights, glows, [], start_on)


func _place_light_switch(parent: Node3D, room: Dictionary, side: String, op: Dictionary,
		floor_y: float, lights: Array, glows: Array, shells: Array = [],
		start_on: bool = false) -> void:
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var a0: float = float(op["along0"])
	var a1: float = float(op["along1"])
	var mid: float = (a0 + a1) * 0.5
	# Openings often span the whole shared edge; pin to the real door leaf width.
	var leaf_w: float = door_width
	if str(op.get("type", "")) == "closed_door":
		leaf_w = float(op.get("width", stair_door_width))
	var half_leaf: float = leaf_w * 0.5
	if (a1 - a0) < leaf_w * 1.25:
		half_leaf = (a1 - a0) * 0.5
	# Right of the door when facing into the room from the opening.
	var along: float = mid + half_leaf + 0.32
	var wall_lo: float
	var wall_hi: float
	match side:
		"north", "south":
			wall_lo = x + 0.35
			wall_hi = x + w - 0.35
		_:
			wall_lo = z + 0.35
			wall_hi = z + d - 0.35
	if along > wall_hi:
		along = mid - half_leaf - 0.32
	along = clampf(along, wall_lo, wall_hi)

	# Walls are centered on the room boundary; sit clearly on the inner face.
	var inset: float = wall_thickness * 0.5 + 0.1
	var switch_h := 1.25
	var cx: float
	var cz: float
	var yaw := 0.0
	match side:
		"south":
			cx = along
			cz = z + d - inset
			yaw = PI
		"north":
			cx = along
			cz = z + inset
			yaw = 0.0
		"west":
			cx = x + inset
			cz = along
			yaw = PI * 0.5
		"east":
			cx = x + w - inset
			cz = along
			yaw = -PI * 0.5

	var plate_mat := _fixture_material("light_switch_plate")
	var body := StaticBody3D.new()
	body.name = "LightSwitch"
	body.position = Vector3(cx, floor_y + switch_h, cz)
	body.rotation.y = yaw
	body.set_script(LIGHT_SWITCH_SCRIPT)
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.28, 0.4, 0.16)
	col.shape = box
	col.position = Vector3(0.0, 0.0, 0.04)
	body.add_child(col)

	_add_box(body, Vector3(0.0, 0.0, 0.0),
		Vector3(0.2, 0.3, 0.04), plate_mat, false, "light_switch_plate")
	_add_box(body, Vector3(0.0, 0.0, 0.025),
		Vector3(0.06, 0.16, 0.02), _fixture_material("ceiling_light_louver"), false,
		"ceiling_light_louver")
	var lever := Node3D.new()
	lever.name = "Lever"
	lever.position = Vector3(0.0, 0.0, 0.04)
	body.add_child(lever)
	_add_box(lever, Vector3(0.0, 0.04, 0.02),
		Vector3(0.045, 0.1, 0.035), plate_mat, false, "light_switch_plate")

	if body.has_method("setup"):
		body.call("setup", lights, glows, lever, start_on, shells)


func _first_entry_opening(openings: Dictionary) -> Dictionary:
	## Prefer a real door; fall back to an "open" passage (e.g. kitchen).
	var open_fallback := {}
	for side in ["north", "south", "east", "west"]:
		for op in openings.get(side, []):
			var t: String = str(op.get("type", ""))
			if t == "door" or t == "closed_door":
				return {"side": side, "opening": op}
			if t == "open" and open_fallback.is_empty():
				open_fallback = {"side": side, "opening": op}
	return open_fallback


func _build_corridor_lanterns(parent: Node3D, room: Dictionary, openings: Dictionary,
		floor_y: float, ceiling_y: float, floor_index: int = 0) -> void:
	## Three hanging glass ball lanterns along the main hall + switch by stair door.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var room_id: String = str(room.get("id", ""))
	var root := Node3D.new()
	root.name = "CorridorLanterns"
	parent.add_child(root)

	var along_x := w >= d
	var lights: Array = []
	var glows: Array = []
	var shells: Array = []
	# Hang below the vault peak; three evenly spaced along the long run.
	var ball_y: float = floor_y + 3.05
	var attach_y: float = ceiling_y - 0.42
	for i in 3:
		var t := (float(i) + 0.5) / 3.0
		var pos: Vector3
		if along_x:
			pos = Vector3(x + w * t, ball_y, z + d * 0.5)
		else:
			pos = Vector3(x + w * 0.5, ball_y, z + d * t)
		var built := _add_hanging_ball_lantern(root, pos, attach_y)
		lights.append(built["light"])
		glows.append(built["glow"])
		shells.append(built["shell"])
	# Light coming back off the end walls: without it every door reveal that faces
	# away from the lanterns is a black slot. Same switch as the lanterns. It sits
	# behind the wall (no shadows here), so the wall itself gets no hot spot.
	for past in [-2.5, (w if along_x else d) + 2.5]:
		var at := Vector3(x + past, floor_y + 1.9, z + d * 0.5) if along_x \
			else Vector3(x + w * 0.5, floor_y + 1.9, z + past)
		var bounce := _make_warm_omni(at, 12.0, 0.9)
		bounce.light_specular = 0.0
		root.add_child(bounce)
		lights.append(bounce)

	var stair_door := _corridor_stair_door_opening(room_id, openings)
	if stair_door.is_empty():
		for light in lights:
			if light is Light3D:
				(light as Light3D).light_energy = 0.0
				(light as Light3D).visible = false
		return
	_place_light_switch(root, room, str(stair_door["side"]), stair_door["opening"] as Dictionary,
		floor_y, lights, glows, shells, _lights_start_on(floor_index, room_id))


func _corridor_stair_door_opening(room_id: String, openings: Dictionary) -> Dictionary:
	## Stair panel doors: prefer closed_door on the stair wall, else any closed_door.
	var preferred_side := ""
	if room_id == "main_corridor":
		preferred_side = "north"  # staircase_upper sits north of the hall
	elif room_id == "ground_lvl_corridor":
		preferred_side = "west"  # upper_entrance / stair landing to the west
	var closed_any := {}
	for side in ["north", "south", "east", "west"]:
		for op in openings.get(side, []):
			var t: String = str(op.get("type", ""))
			if t != "closed_door" and t != "door":
				continue
			var entry := {"side": side, "opening": op}
			if t == "closed_door" and (preferred_side == "" or side == preferred_side):
				return entry
			if t == "closed_door" and closed_any.is_empty():
				closed_any = entry
			elif t == "door" and side == preferred_side and closed_any.is_empty():
				# ground hall may use a regular door leaf to the landing
				closed_any = entry
	if not closed_any.is_empty():
		return closed_any
	# Last resort: any door on the preferred wall.
	if preferred_side != "":
		for op in openings.get(preferred_side, []):
			var t2: String = str(op.get("type", ""))
			if t2 == "door" or t2 == "closed_door":
				return {"side": preferred_side, "opening": op}
	return {}


func _build_upper_entrance_lantern(parent: Node3D, room: Dictionary, openings: Dictionary,
		floor_y: float, ceiling_y: float) -> void:
	## One hanging ball lantern in the upper landing + switch by the east corridor door.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var ball_y: float = floor_y + 3.05
	var attach_y: float = ceiling_y - 0.18
	var built := _add_hanging_ball_lantern(parent,
		Vector3(x + w * 0.5, ball_y, z + d * 0.45), attach_y)
	var lights: Array = [built["light"]]
	var glows: Array = [built["glow"]]
	var shells: Array = [built["shell"]]
	# Shared corridor doors are tagged CORRIDOR; this landing is STAIRS. Light both
	# (plus entrance) so the panel doors don't stay pitch black when the lamp is on.
	for light in lights:
		if light is Light3D:
			(light as Light3D).light_cull_mask = LAYER_STAIRS | LAYER_CORRIDOR | LAYER_ENTRANCE
	# Prefer the east door into ground_lvl_corridor; fall back to any closed door.
	var switch_door := {}
	for op in openings.get("east", []):
		var t: String = str(op.get("type", ""))
		if t == "closed_door" or t == "door":
			switch_door = {"side": "east", "opening": op}
			break
	if switch_door.is_empty():
		switch_door = _first_entry_opening(openings)
	if switch_door.is_empty():
		for light in lights:
			if light is Light3D:
				(light as Light3D).light_energy = 0.0
				(light as Light3D).visible = false
		return
	_place_light_switch(parent, room, str(switch_door["side"]),
		switch_door["opening"] as Dictionary, floor_y, lights, glows, shells, true)


func _build_entrance_stair_lantern(parent: Node3D, room: Dictionary, openings: Dictionary,
		floor_y: float, landing_y: float, vault_y: float) -> void:
	## One glass ball lantern over the entrance flight + switch by the street doors.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var rise: float = landing_y - floor_y
	var bottom_landing: float = d * 0.58
	var run_length: float = _entrance_run(rise)
	var z_stair_south: float = z + d - bottom_landing
	var z_stair_north: float = z_stair_south - run_length
	var x_center: float = x + w * 0.5
	var z_mid: float = (z_stair_south + z_stair_north) * 0.5
	# Sit above mid-flight, clear of heads on the upper treads.
	var ball_y: float = landing_y + 2.15
	var attach_y: float = vault_y - 0.08
	var built := _add_hanging_ball_lantern(parent, Vector3(x_center, ball_y, z_mid), attach_y)
	var lights: Array = [built["light"]]
	var glows: Array = [built["glow"]]
	var shells: Array = [built["shell"]]
	# Street facade door is on the south wall.
	var main_door := {}
	for op in openings.get("south", []):
		var t: String = str(op.get("type", ""))
		if t == "closed_door" or t == "door":
			main_door = {"side": "south", "opening": op}
			break
	if main_door.is_empty():
		# Fallback: full south span as a grand door bay.
		main_door = {
			"side": "south",
			"opening": {"type": "closed_door", "along0": x, "along1": x + w,
				"width": entrance_door_width},
		}
	_place_light_switch(parent, room, str(main_door["side"]), main_door["opening"] as Dictionary,
		floor_y, lights, glows, shells, true)


func _make_warm_omni(local_pos: Vector3, omni_range: float, on_energy: float) -> OmniLight3D:
	## Warm fill — no shadows (PS1 vertex-snap breaks shadowmaps → black).
	## Bleed is stopped by light_cull_mask matching the room's visual layer.
	var light := OmniLight3D.new()
	light.name = "WarmFill"
	light.position = local_pos
	light.light_color = Color(1.0, 0.72, 0.42)
	light.light_energy = 0.0
	light.set_meta("on_energy", on_energy)
	light.omni_range = omni_range
	light.omni_attenuation = 1.25
	# Forward+ soft shadows (world no longer vertex-snaps, so shadowmaps are clean).
	light.shadow_enabled = false  # no light shadows: softer, cleaner look (and much cheaper)
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.2
	light.shadow_blur = 1.5
	light.light_size = 0.12
	light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	light.light_volumetric_fog_energy = 1.4
	light.distance_fade_enabled = true
	light.distance_fade_begin = 24.0
	light.distance_fade_shadow = 11.0
	light.distance_fade_length = 6.0
	light.light_specular = 0.45
	# Only illuminate this room type's meshes (corridor/apartment/entrance…).
	light.light_cull_mask = _room_light_layer
	return light


func _build_christmas_lights(parent: Node3D, room: Dictionary, ceiling_y: float) -> void:
	## Cheap fairy-light string around the ceiling — always on, unshaded bulbs.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var inset: float = wall_thickness * 0.5 + 0.14
	var y_base: float = ceiling_y - 0.34
	var sag: float = 0.12
	var spacing: float = 0.32

	var root := Node3D.new()
	root.name = "ChristmasLights"
	parent.add_child(root)

	var x0: float = x + inset
	var x1: float = x + w - inset
	var z0: float = z + inset
	var z1: float = z + d - inset

	# Festive mix tilted toward violet / magenta so the string reads with the room glow.
	var colors: Array[Color] = [
		Color(0.72, 0.22, 1.0),
		Color(1.0, 0.28, 0.72),
		Color(0.42, 0.35, 1.0),
		Color(0.95, 0.55, 1.0),
		Color(1.0, 0.45, 0.35),
		Color(0.85, 0.9, 1.0),
	]

	var corners: Array[Vector3] = [
		Vector3(x0, y_base, z0),
		Vector3(x1, y_base, z0),
		Vector3(x1, y_base, z1),
		Vector3(x0, y_base, z1),
	]

	var wire_mat := StandardMaterial3D.new()
	wire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wire_mat.albedo_color = Color(0.08, 0.08, 0.09)

	var bulb_i := 0
	var bulb_positions: Array[Vector3] = []
	for edge in 4:
		var a: Vector3 = corners[edge]
		var b: Vector3 = corners[(edge + 1) % 4]
		var edge_len: float = a.distance_to(b)
		var n: int = maxi(int(round(edge_len / spacing)), 2)
		# Exclude each edge's end point so corners aren't doubled.
		for k in n:
			var t: float = float(k) / float(n)
			var pos: Vector3 = a.lerp(b, t)
			pos.y = y_base - sin(t * PI) * sag
			bulb_positions.append(pos)

	for i in bulb_positions.size():
		var pos: Vector3 = bulb_positions[i]
		var next: Vector3 = bulb_positions[(i + 1) % bulb_positions.size()]
		var mid: Vector3 = (pos + next) * 0.5
		var seg_len: float = pos.distance_to(next)
		if seg_len > 0.01:
			var wire := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.012, 0.012, seg_len)
			wire.mesh = box
			wire.position = mid
			wire.look_at_from_position(mid, next, Vector3.UP)
			wire.material_override = wire_mat
			root.add_child(wire)

		var col: Color = colors[bulb_i % colors.size()]
		bulb_i += 1
		var bulb := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.045
		sphere.height = 0.09
		sphere.radial_segments = 6
		sphere.rings = 3
		bulb.mesh = sphere
		bulb.position = pos
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 5.0
		mat.render_priority = 5
		bulb.material_override = mat
		root.add_child(bulb)

	# Soft purple wash that fills the whole apartment (always on with the string).
	var purple := Color(0.58, 0.22, 0.98)
	var magenta := Color(0.78, 0.28, 0.92)
	var cx: float = x + w * 0.5
	var cz: float = z + d * 0.5
	var fill_y: float = ceiling_y - 1.35  # mid-room height
	# Long rooms get two volumes so corners don't fall off.
	var fill_positions: Array[Vector3] = [
		Vector3(cx, fill_y, z + d * 0.32),
		Vector3(cx, fill_y, z + d * 0.68),
	]
	var fill_range: float = maxf(maxf(w, d) * 0.72, 4.2)
	for i in fill_positions.size():
		var light := OmniLight3D.new()
		light.name = "XmasPurpleFill_%d" % i
		light.position = fill_positions[i]
		light.light_color = purple if i == 0 else magenta
		light.shadow_enabled = false
		light.light_volumetric_fog_energy = 0.0
		light.light_specular = 0.08
		light.light_cull_mask = _room_light_layer
		light.set_script(preload("res://scripts/flicker_light.gd"))
		light.set("base_energy", 1.15)
		light.set("amplitude", 0.14)
		light.set("speed", 0.9)
		light.set("blackout_chance", 0.07)
		light.set("blackout_min", 0.2)
		light.set("blackout_max", 0.55)
		light.omni_range = fill_range
		light.omni_attenuation = 1.15
		root.add_child(light)

	# Corner accents — denser purple near the fairy-light string.
	for i in 4:
		var c: Vector3 = corners[i]
		var corner := OmniLight3D.new()
		corner.name = "XmasPurpleCorner_%d" % i
		corner.position = Vector3(c.x, y_base - 0.45, c.z)
		corner.light_color = purple.lerp(magenta, float(i % 2) * 0.55)
		corner.light_energy = 0.55
		corner.omni_range = 3.2
		corner.omni_attenuation = 1.4
		corner.shadow_enabled = false
		corner.light_volumetric_fog_energy = 0.0
		corner.light_specular = 0.04
		corner.light_cull_mask = _room_light_layer
		root.add_child(corner)


func _add_hanging_ball_lantern(parent: Node3D, ball_pos: Vector3, attach_y: float) -> Dictionary:
	var metal := _fixture_material("lantern_metal")
	var node := Node3D.new()
	node.name = "BallLantern"
	node.position = ball_pos
	parent.add_child(node)

	var radius := 0.22
	var chain_top_local_y: float = attach_y - ball_pos.y
	# Ceiling canopy
	_add_box(node, Vector3(0.0, chain_top_local_y + 0.03, 0.0),
		Vector3(0.16, 0.05, 0.16), metal, false, "lantern_metal")
	# Suspension rod / chain
	var chain_len: float = maxf(chain_top_local_y - radius - 0.04, 0.2)
	var chain_mid: float = chain_top_local_y - chain_len * 0.5
	_add_box(node, Vector3(0.0, chain_mid, 0.0),
		Vector3(0.025, chain_len, 0.025), metal, false, "lantern_metal")
	# Cap above the glass
	_add_box(node, Vector3(0.0, radius + 0.03, 0.0),
		Vector3(0.1, 0.04, 0.1), metal, false, "lantern_metal")

	# Frosted ball — unshaded (an omni inside a shaded sphere never lights the
	# outward faces, so PS1 glass read as black when "on").
	var shell_mi := MeshInstance3D.new()
	shell_mi.name = "GlassShell"
	var shell_mesh := SphereMesh.new()
	shell_mesh.radius = radius
	shell_mesh.height = radius * 2.0
	shell_mesh.radial_segments = 10
	shell_mesh.rings = 6
	shell_mi.mesh = shell_mesh
	var shell_mat := StandardMaterial3D.new()
	shell_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shell_mat.albedo_color = Color(0.42, 0.36, 0.28, 0.92)
	shell_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shell_mat.render_priority = 3
	shell_mi.material_override = shell_mat
	node.add_child(shell_mi)

	# Inner warm core (visible when powered)
	var glow_mi := MeshInstance3D.new()
	glow_mi.name = "Glow"
	var glow_sphere := SphereMesh.new()
	glow_sphere.radius = radius * 0.62
	glow_sphere.height = radius * 1.24
	glow_sphere.radial_segments = 8
	glow_sphere.rings = 4
	glow_mi.mesh = glow_sphere
	glow_mi.visible = false
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.88, 0.58, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.74, 0.38)
	glow_mat.emission_energy_multiplier = 8.0
	glow_mat.render_priority = 4
	glow_mi.material_override = glow_mat
	node.add_child(glow_mi)

	# Omni sits under the ball so room surfaces get front-face lighting.
	var light := _make_warm_omni(Vector3(0.0, -radius - 0.15, 0.0), 8.5, 2.0)
	node.add_child(light)

	return {"light": light, "glow": glow_mi, "shell": shell_mi}


func _add_couch(parent: Node3D, pos: Vector3, size_x: float, size_z: float, yaw: float,
		mat_id: String, convertible: bool) -> void:
	var mat := _get_material(mat_id)
	var node := Node3D.new()
	node.name = "Couch"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var seat_h := 0.42 if convertible else 0.45
	var back_h := 0.55 if convertible else 0.7
	var arm_w := 0.16
	# Seat
	_add_box(node, Vector3(0.0, seat_h * 0.5, 0.0),
		Vector3(size_x, seat_h, size_z), mat, true, mat_id)
	# Back (local -Z) — placed against the wall; sitters face local +Z into the room.
	_add_box(node, Vector3(0.0, seat_h + back_h * 0.5, -size_z * 0.5 + 0.1),
		Vector3(size_x - arm_w * 0.5, back_h, 0.18), mat, false, mat_id)
	# Arms
	_add_box(node, Vector3(-size_x * 0.5 + arm_w * 0.5, seat_h * 0.55 + 0.12, 0.0),
		Vector3(arm_w, seat_h * 0.7, size_z * 0.95), mat, false, mat_id)
	_add_box(node, Vector3(size_x * 0.5 - arm_w * 0.5, seat_h * 0.55 + 0.12, 0.0),
		Vector3(arm_w, seat_h * 0.7, size_z * 0.95), mat, false, mat_id)
	if convertible:
		# Folded bed section hint at the front
		_add_box(node, Vector3(0.0, seat_h * 0.35, size_z * 0.35),
			Vector3(size_x * 0.92, seat_h * 0.35, size_z * 0.35), mat, false, mat_id)
	_hide_box_visuals(node)
	var model := "loungeDesignSofa" if mat_id == "couch_white" else "loungeSofa"
	# Kenney sofas put the cushion at ~half their height: size them so the
	# seat lands at seat_h (sitting NPCs' hips are tuned to that).
	_kit(node, model, Vector3.ZERO, Vector3(size_x, (seat_h + 0.02) * 2.05, size_z), 0.0,
		{"fabric": mat, "wood": _kit_material("metal_dark")})


# --- Real furniture models (FurnitureKit) -------------------------------------

var _cur_room_center := Vector3.INF
var _kit_mats := {}


func _kit_material(role: String) -> Material:
	if _kit_mats.has(role):
		return _kit_mats[role]
	var m := _get_material("cabinet_dark").duplicate() as ShaderMaterial
	match role:
		"metal":
			m.set_shader_parameter("use_texture", 0.0)
			m.set_shader_parameter("albedo_color", Color(0.34, 0.35, 0.36))
			m.set_shader_parameter("roughness", 0.45)
			m.set_shader_parameter("specular", 0.55)
		"metal_dark":
			m.set_shader_parameter("use_texture", 0.0)
			m.set_shader_parameter("albedo_color", Color(0.09, 0.09, 0.1))
			m.set_shader_parameter("roughness", 0.5)
		"glass":
			m.set_shader_parameter("use_texture", 0.0)
			m.set_shader_parameter("albedo_color", Color(0.05, 0.06, 0.07))
			m.set_shader_parameter("roughness", 0.15)
			m.set_shader_parameter("specular", 0.7)
		"plastic_black":
			m = _get_material("chair_black")
		"plant":
			m.set_shader_parameter("use_texture", 0.0)
			m.set_shader_parameter("albedo_color", Color(0.16, 0.24, 0.12))
		"lamp":
			m.set_shader_parameter("use_texture", 0.0)
			m.set_shader_parameter("albedo_color", Color(0.8, 0.74, 0.6))
		"paper":
			m.set_shader_parameter("use_texture", 0.0)
			m.set_shader_parameter("albedo_color", Color(0.48, 0.38, 0.26))
	_kit_mats[role] = m
	return m


func _kit(parent: Node3D, model: String, pos: Vector3, size: Vector3, yaw: float,
		mats: Dictionary) -> Node3D:
	var full := {
		"metal": _kit_material("metal"), "metal_dark": _kit_material("metal_dark"),
		"glass": _kit_material("glass"), "plant": _kit_material("plant"),
		"lamp": _kit_material("lamp"),
	}
	full.merge(mats, true)
	var n := FurnitureKit.place(parent, model, pos, size, yaw, full)
	if n and _tag_exterior_lit:
		n.set_meta("exterior_lit", true)
	return n


func _hide_box_visuals(node: Node3D) -> void:
	## Keep the boxes (colliders + set-dressing anchors) but stop drawing them.
	for c in node.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is BoxMesh:
			(c as MeshInstance3D).visible = false


func _kit_collider(parent: Node3D, center: Vector3, size: Vector3, material_id: String) -> void:
	var body := StaticBody3D.new()
	body.position = center
	body.set_meta("material_id", material_id)
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	shape.shape = bs
	body.add_child(shape)
	parent.add_child(body)


func _add_desk(parent: Node3D, pos: Vector3, desk_x: float, desk_z: float,
		yaw: float, desk_mat_id: String) -> void:
	var desk_mat := _get_material(desk_mat_id)
	var node := Node3D.new()
	node.name = "Desk"
	node.position = pos
	node.rotation.y = yaw
	parent.add_child(node)
	var top_h := 0.74
	var top_t := 0.05
	# Desktop
	_add_box(node, Vector3(0.0, top_h - top_t * 0.5, 0.0),
		Vector3(desk_x, top_t, desk_z), desk_mat, true, desk_mat_id)
	# Simple legs
	var leg := 0.07
	var lx := desk_x * 0.5 - 0.1
	var lz := desk_z * 0.5 - 0.1
	for ox in [-lx, lx]:
		for oz in [-lz, lz]:
			_add_box(node, Vector3(ox, top_h * 0.5 - top_t * 0.5, oz),
				Vector3(leg, top_h - top_t, leg), desk_mat, false, desk_mat_id)
	# Thin drawer rail under top
	_add_box(node, Vector3(0.0, top_h - 0.14, 0.0),
		Vector3(desk_x * 0.9, 0.1, desk_z * 0.7), desk_mat, false, desk_mat_id)
	_hide_box_visuals(node)
	# Real desk: the model's long side is its local X.
	var wide := desk_x >= desk_z
	var kyaw := 0.0 if wide else PI * 0.5
	var ksize := Vector3(desk_x, top_h, desk_z) if wide else Vector3(desk_z, top_h, desk_x)
	_kit(node, "desk", Vector3.ZERO, ksize, kyaw, {"wood": desk_mat, "fabric": desk_mat})
	# Office chair on the side facing into the room (if we know where that is).
	if _cur_room_center != Vector3.INF and minf(desk_x, desk_z) < 1.3:
		var to_c := _cur_room_center - pos
		to_c.y = 0.0
		var local := to_c.rotated(Vector3.UP, -yaw)
		var dir := Vector3(0, 0, signf(local.z) if local.z != 0.0 else 1.0)
		if wide == false:
			dir = Vector3(signf(local.x) if local.x != 0.0 else 1.0, 0, 0)
		var reach := (desk_z if wide else desk_x) * 0.5 + 0.18
		var h := _room_hash(str(pos))
		var cyaw := atan2(-dir.x, -dir.z) + deg_to_rad(float(h % 50) - 25.0)
		var cpos := dir * reach + Vector3(dir.z, 0, dir.x) * (float(h % 7) - 3.0) * 0.06
		_kit(node, "chairDesk", cpos, Vector3(0.6, 0.98, 0.6), cyaw,
			{"fabric": _get_material("chair_black"), "metal": _kit_material("metal_dark")})
		_kit_collider(node, cpos + Vector3(0, 0.3, 0), Vector3(0.5, 0.6, 0.5), "chair_black")


func _owns_shared_wall(room_id: String, neighbor_id: String) -> bool:
	# Exactly one room builds each shared wall — prevents z-fight flicker.
	return neighbor_id == "" or room_id < neighbor_id


func _is_flush_interior_door_room(room_id: String) -> bool:
	## East-wing small rooms + kitchen-wing toilets/shower get modern flush doors.
	match room_id:
		"room_2", "room_3", "room_4", "room_5":
			return true
		"wc1", "wc2", "wc3", "shower":
			return true
	return false


func _door_style_for_pair(a: String, b: String) -> String:
	## Main-corridor apartment doors stay the paneled double-leaf; wing rooms get flush.
	if a == "attic" or b == "attic":
		return "flush"   # plain narrow door onto the půda
	if a == "main_corridor" or b == "main_corridor":
		return "corridor"
	if a == "ground_lvl_corridor" or b == "ground_lvl_corridor":
		return "corridor"
	if _is_flush_interior_door_room(a) or _is_flush_interior_door_room(b):
		return "flush"
	return "corridor"


func _opposite_side(side: String) -> String:
	match side:
		"north":
			return "south"
		"south":
			return "north"
		"east":
			return "west"
		"west":
			return "east"
	return side

func _opening_intersects_span(opening: Dictionary, span: Vector2) -> bool:
	return opening["along0"] < span.y - 0.01 and opening["along1"] > span.x + 0.01

# --- Room geometry ----------------------------------------------------------

func _build_room(room: Dictionary, openings: Dictionary, neighbors: Dictionary,
		openings_by_id: Dictionary, rooms_by_id: Dictionary, parent: Node3D, y_offset: float,
		is_top_floor: bool = false, stair_break: String = "", floor_index: int = 0) -> void:
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var mat_id: String = room.get("material_id", "generic_room")
	var room_id: String = str(room.get("id", ""))
	var is_open_air: bool = mat_id == "courtyard_exterior"
	var is_roof: bool = mat_id == "roof"
	var is_entrance: bool = room_id == "entrance"
	var is_upper_entrance: bool = room_id == "upper_entrance"
	var is_stairs: bool = mat_id == "stairs"

	# Street entrance / courtyard sit below the ground-floor door line.
	var floor_y: float = y_offset
	if is_entrance:
		floor_y = y_offset - entrance_drop
	elif is_open_air:
		floor_y = y_offset - courtyard_drop
	# Courtyard walls/doors stay on the ground-floor plane so openings line up;
	# only the deck + benches + fences use the sunken floor_y.
	var wall_floor_y: float = y_offset if is_open_air else floor_y
	var wall_h: float = floor_height + entrance_drop if is_entrance else floor_height
	var ceiling_y: float = y_offset + floor_height
	# Flats get a lower, human ceiling (~3.65 m clear) instead of the full 4.8 m
	# storey — the old height made every room feel like an empty gym. Windows
	# top out at sill + height = 3.4 m, so they still fit underneath.
	if _is_apartment_room(mat_id) and not is_open_air and str(room.get("material_id", "")) != "roof":
		ceiling_y = y_offset + minf(floor_height, apartment_ceiling)
	# Cellar: low ceiling everywhere but the stairwell.
	var cellar: bool = floor_index < 0
	if cellar and not is_stairs:
		ceiling_y = y_offset + basement_height
		wall_h = basement_height
	# Vault/frames must stay under the flat above — room_7 stacks on this footprint.
	var entrance_vault_y: float = ceiling_y - 0.55

	var room_node := Node3D.new()
	room_node.name = room_id
	if floor_index < ATTIC_FLOOR:   # switched off by MapZones while the player is out on the street
		room_node.add_to_group("house_back_rooms" if float(room["z"]) + float(room["depth"]) < MapZones.STREET_WING_Z
			else "house_front_rooms")
	parent.add_child(room_node)
	# Read later by SetDressing (clutter must avoid doors, radiators go under windows).
	room_node.set_meta("openings", openings)
	room_node.set_meta("mat_id", mat_id)
	room_node.set_meta("rect", Rect2(x, z, w, d))
	room_node.set_meta("floor_y", floor_y)
	room_node.set_meta("ceiling_y", ceiling_y)
	room_node.set_meta("floor_index", floor_index)

	# Flat roof decks over shorter wings — slab + low parapet only.
	if is_roof:
		_build_roof_deck(room_node, x, z, w, d, floor_y)
		return

	# Upper entrance landing shares the stairwell look (not corridor placeholders).
	if is_upper_entrance:
		mat_id = "stairs"
	var mat := _get_material(mat_id)

	# Lights only illuminate meshes on this room's visual layer (anti-bleed).
	var is_main_hall_early: bool = room_id == "main_corridor" or room_id == "ground_lvl_corridor"
	if is_entrance:
		_room_light_layer = LAYER_ENTRANCE
	elif is_stairs or is_upper_entrance:
		_room_light_layer = LAYER_STAIRS
	elif is_main_hall_early or mat_id == "corridor":
		_room_light_layer = LAYER_CORRIDOR
	elif _is_apartment_room(mat_id):
		_room_light_layer = LAYER_APARTMENT
	else:
		_room_light_layer = LAYER_WORLD

	# Stair rooms use landings instead of a solid slab (so the well stays open).
	if cellar and not is_stairs:
		# Bare concrete, top face at floor_y.
		var cf := _material_with_world_uv("cellar_floor", Vector2(w, d), 2.6)
		_add_box(room_node, Vector3(x + w / 2.0, floor_y - 0.1, z + d / 2.0),
			Vector3(w, 0.2, d), cf, true, "cellar_floor")
	elif not is_stairs:
		if is_entrance:
			# Floor only on the south approach; north part is the stair run.
			# Light hall tiles, then a dark tile band by the street doors.
			var landing_depth: float = d * 0.58
			var dark_depth: float = minf(1.45, landing_depth * 0.28)
			var light_depth: float = maxf(landing_depth - dark_depth, 0.4)
			# Scale UVs from world meters so the hall isn't a stamp-sheet of the same stain.
			var mat_floor := _material_with_world_uv("entrance_floor", Vector2(w, light_depth), 3.2)
			var mat_dark := _material_with_world_uv("entrance_floor_dark", Vector2(w, dark_depth), 2.8)
			_add_box(room_node,
				Vector3(x + w / 2.0, floor_y - 0.05, z + d - dark_depth - light_depth / 2.0),
				Vector3(w, 0.1, light_depth), mat_floor, true, "entrance_floor")
			_add_box(room_node,
				Vector3(x + w / 2.0, floor_y - 0.05, z + d - dark_depth / 2.0),
				Vector3(w, 0.1, dark_depth), mat_dark, true, "entrance_floor_dark")
		elif is_upper_entrance:
			# Pull floor back from the south so the entrance stair can land cleanly.
			var inset: float = 0.9
			var floor_d: float = d - inset
			var mat_landing := _material_with_world_uv("stairs_landing", Vector2(w, floor_d), 2.4)
			_add_box(room_node,
				Vector3(x + w / 2.0, floor_y - 0.05, z + floor_d / 2.0),
				Vector3(w, 0.1, floor_d), mat_landing, true, "stairs")
		elif mat_id == "corridor" or mat_id == "kitchen":
			_build_corridor_floor(room_node, x, z, w, d, floor_y)
		elif _is_apartment_room(mat_id):
			# Top-face only — a full box paints carpet onto the underside and
			# bleeds through the white ceiling of the room below.
			_add_carpet_floor(room_node, x, z, w, d, floor_y)
		elif is_open_air:
			_build_courtyard_yard(room_node, room, floor_y, wall_floor_y, neighbors, rooms_by_id, openings)
		else:
			_add_box(room_node, Vector3(x + w / 2.0, floor_y - 0.05, z + d / 2.0),
				Vector3(w, 0.1, d), mat, true, mat_id)

	# Ceiling on the top storey, or when a ground room has no floor above it
	# (e.g. mmjvertex / thinkhome wing). Lower floors otherwise use the slab
	# of the storey above so storeys meet with no gap or double-slab z-fight.
	# Main hallway always gets a shallow barrel vault (every storey).
	# Apartment rooms always get a white plaster ceiling — otherwise you'd see
	# the dark carpet underside of the storey above.
	var force_roof: bool = bool(room.get("has_roof", false))
	var is_main_hall: bool = (room_id == "main_corridor" or room_id == "ground_lvl_corridor") and not cellar
	if cellar:
		if not is_stairs:
			var cc := _material_with_world_uv("cellar_ceiling", Vector2(w, d), 3.0)
			_add_box(room_node, Vector3(x + w / 2.0, ceiling_y + 0.06, z + d / 2.0),
				Vector3(w, 0.12, d), cc, true, "cellar_ceiling")
	elif is_main_hall and not is_open_air:
		_build_corridor_arch_ceiling(room_node, x, z, w, d, ceiling_y)
	elif _is_apartment_room(mat_id) and not is_open_air:
		# Sit clearly under the next storey's floor slab (slab bottom ≈ ceiling_y - 0.1).
		var ceil_mat := _material_with_world_uv(mat_id, Vector2(w, d), 5.0)
		if ceil_mat is ShaderMaterial:
			(ceil_mat as ShaderMaterial).render_priority = 2
		_add_box(room_node, Vector3(x + w / 2.0, ceiling_y - 0.2, z + d / 2.0),
			Vector3(w, 0.08, d), ceil_mat, false, mat_id)
	elif (is_top_floor or force_roof) and not is_open_air and not is_stairs and not is_entrance \
			and mat_id != "attic":
		var ceil_mat: Material = mat
		var ceil_id: String = mat_id
		if mat_id == "corridor":
			# Same plaster as the walls (refs show continuous cream ceilings).
			ceil_mat = _material_with_world_uv("corridor", Vector2(w, d), 4.2)
			ceil_id = "corridor"
		if ceil_mat is ShaderMaterial:
			(ceil_mat as ShaderMaterial).render_priority = 2
		# Sit under the storey line so the wing corridors don't show sky through gaps.
		_add_box(room_node, Vector3(x + w / 2.0, ceiling_y - 0.2, z + d / 2.0),
			Vector3(w, 0.1, d), ceil_mat, true, ceil_id)

	# Walls. Shared edges: only the owning room draws that segment (anti z-fight),
	# and every neighbor on a long facade gets its own segment + openings.
	# Entrance north stays open for the stair into upper_entrance.
	# Courtyard uses wall_floor_y so doors sit on the ground-floor threshold;
	# fences still sit on the sunken deck (floor_y).
	for side in ["north", "south", "west", "east"]:
		if is_entrance and side == "north":
			continue
		var side_h: float = wall_h
		# Cellar walls shared with the stairwell run the full storey, or the
		# well would look into the void above the low cellar ceiling.
		if cellar and not is_stairs:
			for nid in neighbors.get(side, []):
				if str(rooms_by_id.get(str(nid), {}).get("material_id", "")) == "stairs":
					side_h = basement_depth - 0.05
		elif cellar and is_stairs:
			# The cellar stairwell stops under the ground floor (never pokes up
			# into it); its outside wall stops under the sunken courtyard deck.
			var inside := (neighbors.get(side, []) as Array).size() > 0
			side_h = basement_depth - (0.05 if inside else courtyard_drop + 0.02)
		_build_room_side(room_node, room, side, wall_floor_y, side_h, mat, mat_id,
			openings, neighbors, openings_by_id, rooms_by_id, floor_y)

	if is_entrance:
		_build_entrance_stairs(room_node, x, z, w, d, floor_y, y_offset)
		_build_entrance_arch_ceiling(room_node, x, z, w, d, entrance_vault_y, mat)
		_build_entrance_frames(room_node, x, z, w, d, floor_y, entrance_vault_y, ceiling_y)
		_build_entrance_stair_lantern(room_node, room, openings, floor_y, y_offset, entrance_vault_y)

	if is_upper_entrance:
		_build_upper_entrance_lantern(room_node, room, openings, floor_y, ceiling_y)

	# U-shaped switchback: left = up, right = down, mid-landing at the north end.
	# Arrival mode already builds its own ceiling inside _build_stairs.
	if is_stairs and cellar:
		_build_cellar_stairs(room_node, x, z, w, d, y_offset)
	elif is_stairs:
		_build_stairs(room_node, x, z, w, d, y_offset, stair_break, ceiling_y)

	# Living rooms / kitchens get furniture; bathrooms stay empty.
	# Floor-2 room_6b uses a custom staged layout (desk under poster + twin couches).
	if (mat_id == "generic_room" or mat_id == "kitchen") and not is_open_air and not cellar:
		if floor_index == ATTIC_FLOOR:
			# Mansard offices: half moved out — a desk, boxes, nothing else.
			# (The furniture kit up here trips a Godot render-pairing bug,
			# "softshadow_count==0 - BUG!", so these are plain boxes.)
			_build_mansard_office(room_node, x, z, w, d, floor_y)
		elif not (floor_index == 2 and room_id == "room_6b"):
			_build_room_furniture(room_node, room, openings, floor_y)

	# Floor 2 / room_6b (east of room_6): closed MacBook under poster + twin white couches.
	if floor_index == 2 and room_id == "room_6b" and not is_open_air:
		_build_room6b_props(room_node, room, openings, floor_y)

	# Ceiling louvers + door-side light switch (apartments / bathrooms / kitchens).
	if _is_apartment_room(mat_id) and not is_open_air and not cellar:
		_build_room_ceiling_lights(room_node, room, openings, floor_y, ceiling_y, floor_index)

	# Půda: no ceiling — the pavilion roof's timber underside, beams, dust, ladder.
	if mat_id == "attic":
		_build_attic_interior(room_node, x, z, w, d, floor_y)

	# Floor 3 / room_1: fairy lights strung around the ceiling perimeter.
	if floor_index == 3 and room_id == "room_1" and not is_open_air:
		_build_christmas_lights(room_node, room, ceiling_y)

	# Main hallway: three hanging ball lanterns + switch by the stair door.
	if is_main_hall and not is_open_air:
		_build_corridor_lanterns(room_node, room, openings, floor_y, ceiling_y, floor_index)

	# Tag all geometry in this room so interior lights can't light neighbors.
	_apply_visual_layer(room_node, _room_light_layer)


func _apply_visual_layer(node: Node, layers: int) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		if gi.has_meta("exterior_lit") and bool(gi.get_meta("exterior_lit")):
			gi.layers = LAYER_EXTERIOR
		else:
			gi.layers = layers
	for child in node.get_children():
		_apply_visual_layer(child, layers)


func _build_room_side(parent: Node3D, room: Dictionary, side: String, floor_y: float, wall_h: float,
		mat: Material, mat_id: String, openings: Dictionary, neighbors: Dictionary,
		openings_by_id: Dictionary, rooms_by_id: Dictionary,
		fence_floor_y: float = -99999.0) -> void:
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var room_id: String = str(room["id"])
	var nlist: Array = neighbors.get(side, [])
	var own_openings: Array = openings.get(side, [])
	var full_span := _wall_span(room, side)
	var is_courtyard: bool = mat_id == "courtyard_exterior"
	var fence_y: float = floor_y if fence_floor_y < -99990.0 else fence_floor_y

	# Neighbor spans along this facade (sorted). Long corridors often only touch
	# rooms on part of a wall — uncovered stretches must still get exterior walls.
	var covered: Array = []
	for nid_v in nlist:
		var nid: String = str(nid_v)
		if not rooms_by_id.has(nid):
			continue
		var other: Dictionary = rooms_by_id[nid]
		var span := _shared_edge_overlap(room, other, side)
		if span.y - span.x < 0.2:
			continue
		covered.append({"id": nid, "span": span})
	covered.sort_custom(func(a, b): return a["span"].x < b["span"].x)

	if covered.is_empty():
		if is_courtyard:
			_build_courtyard_fence(parent, side, x, z, w, d, fence_y, full_span)
		else:
			# True outer facade — always exterior stucco (not room/corridor/stair paint).
			_build_outer_facade(parent, side, x, z, w, d, floor_y, wall_h, mat, mat_id,
				room_id, own_openings, full_span, false)
		return

	var cursor: float = full_span.x
	for entry in covered:
		var span2: Vector2 = entry["span"]
		var nid2: String = str(entry["id"])
		var other_mat: String = str(rooms_by_id[nid2].get("material_id", ""))
		# Exterior / void segment before this neighbor.
		if span2.x - cursor > 0.05:
			var gap_span := Vector2(cursor, span2.x)
			if is_courtyard:
				_build_courtyard_fence(parent, side, x, z, w, d, fence_y, gap_span)
			else:
				var gap_segs: Array = []
				for opening in own_openings:
					if _opening_intersects_span(opening, gap_span):
						gap_segs.append(opening)
				_build_outer_facade(parent, side, x, z, w, d, floor_y, wall_h, mat, mat_id,
					room_id, gap_segs, gap_span, false)
		# Shared segment. Same finish → one owner draws (anti z-fight).
		# Different finishes → owner draws structural wall + doors; the other
		# room draws an inset interior skin so each side keeps its own texture.
		if is_courtyard and other_mat == "courtyard_exterior":
			pass  # open courtyard continuum — no fence between yard pieces
		else:
			var segs: Array = []
			for opening2 in own_openings:
				if _opening_intersects_span(opening2, span2):
					segs.append(opening2)
			var opp := _opposite_side(side)
			for opening3 in openings_by_id[nid2].get(opp, []):
				if _opening_intersects_span(opening3, span2):
					segs.append(opening3)
			segs = _dedupe_openings(segs)

			var own_finish: String = _wall_finish_id(mat_id, room_id)
			var other_finish: String = _wall_finish_id(other_mat, nid2)
			var owns: bool = _owns_shared_wall(room_id, nid2)
			var finishes_differ: bool = own_finish != other_finish
			var face_yard: bool = other_finish == "courtyard_exterior" or own_finish == "courtyard_exterior"

			if owns:
				var wall_mat_id: String = own_finish
				var add_interior_skin: bool = false
				# Courtyard-facing facades use the same exterior stucco as the street.
				if other_finish == "courtyard_exterior" or other_finish == "roof":
					wall_mat_id = "exterior"
					add_interior_skin = own_finish != "courtyard_exterior" and own_finish != "exterior" \
						and own_finish != "roof"
				elif own_finish == "courtyard_exterior" or own_finish == "roof":
					wall_mat_id = "exterior"
				elif own_finish == "stairs" or (not finishes_differ and other_finish == "stairs"):
					wall_mat_id = "stairs"
				var wall_mat: Material = _get_material(wall_mat_id)
				if wall_mat_id == mat_id:
					wall_mat = mat
				# Doors stay on the ground-floor plane; plinth fills down to the deck.
				_build_wall_edge(parent, side, x, z, w, d, floor_y, wall_h, wall_mat, segs,
					wall_mat_id, span2, 0.0, true, true, face_yard)
				if face_yard:
					_add_courtyard_wall_plinth(parent, side, x, z, w, d, floor_y - courtyard_drop,
						floor_y, segs, span2)
				if add_interior_skin:
					var skin_mat := _get_material(own_finish)
					if own_finish == mat_id:
						skin_mat = mat
					_build_wall_edge(parent, side, x, z, w, d, floor_y, wall_h, skin_mat, segs,
						own_finish, span2, wall_thickness * 0.55, false, false)
			elif finishes_differ and own_finish != "courtyard_exterior" and own_finish != "roof":
				# Interior skin only — openings stay clear, no second door set.
				var skin_mat := _get_material(own_finish)
				if own_finish == mat_id:
					skin_mat = mat
				var skin_inset: float = wall_thickness * 0.55
				_build_wall_edge(parent, side, x, z, w, d, floor_y, wall_h, skin_mat, segs,
					own_finish, span2, skin_inset, false, false)
		cursor = maxf(cursor, span2.y)
	# Trailing exterior / void segment after the last neighbor.
	if full_span.y - cursor > 0.05:
		var tail_span := Vector2(cursor, full_span.y)
		if is_courtyard:
			_build_courtyard_fence(parent, side, x, z, w, d, fence_y, tail_span)
		else:
			var tail_segs: Array = []
			for opening4 in own_openings:
				if _opening_intersects_span(opening4, tail_span):
					tail_segs.append(opening4)
			_build_outer_facade(parent, side, x, z, w, d, floor_y, wall_h, mat, mat_id,
				room_id, tail_segs, tail_span, false)


## Length on plan of the entrance flight: an ordinary house stair, about 32 degrees.
func _entrance_run(rise: float) -> float:
	return rise / tan(deg_to_rad(32.0))


func _build_entrance_stairs(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, landing_y: float) -> void:
	## Straight flight from the street door up to the upper entrance landing:
	## plain steps from wall to wall with an iron handrail on both sides.
	## Uses the same stair textures as the main switchback stairwell.
	var mat_tread := _get_material("stairs_tread")
	var mat_landing := _get_material("stairs_landing")
	var iron := _get_material("lantern_metal")
	var rise: float = landing_y - floor_y
	var run: float = _entrance_run(rise)
	var steps := 10
	var step_h: float = rise / float(steps)
	var step_d: float = run / float(steps)
	var x_center: float = x + w * 0.5
	var z_south: float = z + d - d * 0.58
	var z_north: float = z_south - run
	# Carry the landing into upper_entrance so you can actually walk off the top.
	var z_top_landing: float = z - 1.1

	for i in steps:
		var top: float = floor_y + step_h * float(i + 1)
		var step_z: float = z_south - step_d * (float(i) + 0.5)
		_add_box(parent, Vector3(x_center, (floor_y + top) * 0.5, step_z),
			Vector3(w, top - floor_y, step_d), mat_landing, false, "stairs")
		# The tread overhangs its riser a little.
		_add_box(parent, Vector3(x_center, top - 0.02, step_z + 0.02),
			Vector3(w, 0.05, step_d + 0.04), mat_tread, false, "stairs")
	_add_stair_ramp(parent, x, x + w, z_south, floor_y, z_north, landing_y, "stairs")
	# Top landing bridging into upper_entrance (full width, corridor height)
	_add_box(parent, Vector3(x_center, landing_y - 0.05, (z_north + z_top_landing) * 0.5),
		Vector3(w * 0.98, 0.1, z_north - z_top_landing), mat_landing, true, "stairs")

	# Handrails: a round bar along each wall, level for a hand's width at the ends.
	for side in [-1.0, 1.0]:
		var rx: float = x_center + side * (w * 0.5 - 0.2)
		var pts := [Vector3(rx, floor_y + 0.92, z_south + 0.35), Vector3(rx, floor_y + 0.92, z_south),
			Vector3(rx, landing_y + 0.92, z_north), Vector3(rx, landing_y + 0.92, z_north - 0.35)]
		for i in 3:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var bar := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.026
			cyl.bottom_radius = 0.026
			cyl.height = a.distance_to(b) + 0.02
			cyl.radial_segments = 8
			cyl.rings = 1
			bar.mesh = cyl
			bar.material_override = iron
			bar.position = (a + b) * 0.5
			bar.rotation.x = atan2(b.z - a.z, b.y - a.y)
			parent.add_child(bar)
		for t in [0.05, 0.5, 0.95]:
			var at: Vector3 = (pts[1] as Vector3).lerp(pts[2], t)
			_add_box(parent, at + Vector3(side * 0.09, -0.05, 0.0), Vector3(0.18, 0.025, 0.03), iron, false, "stairs")


func _build_outer_facade(parent: Node3D, side: String, x: float, z: float, w: float, d: float,
		floor_y: float, wall_h: float, room_mat: Material, mat_id: String, room_id: String,
		openings: Array, span: Vector2 = Vector2.ZERO, courtyard_windows: bool = false) -> void:
	## Street / void / attic outer face: one exterior stucco, plus interior plaster skin.
	if _cellar:
		# Underground: no facade, only the cellar wall, pulled in so it hides
		# behind the plinth / courtyard walls of the storey above.
		_build_wall_edge(parent, side, x, z, w, d, floor_y, wall_h, _get_material("cellar_wall"),
			openings, "cellar_wall", span, wall_thickness * 0.55, true, true)
		return
	var ext_id := "mansard" if _cur_floor == ATTIC_FLOOR else "exterior"
	var exterior_mat := _get_material(ext_id)
	_tag_exterior_lit = true
	_build_wall_edge(parent, side, x, z, w, d, floor_y, wall_h, exterior_mat, openings,
		ext_id, span, 0.0, true, true, courtyard_windows)
	_tag_exterior_lit = false
	var finish: String = _wall_finish_id(mat_id, room_id)
	if finish == "exterior" or finish == "courtyard_exterior" or finish == "roof":
		return
	var skin_mat: Material = room_mat if finish == mat_id else _get_material(finish)
	_build_wall_edge(parent, side, x, z, w, d, floor_y, wall_h, skin_mat, openings,
		finish, span, wall_thickness * 0.55, false, false)


func _build_wall_edge(parent: Node3D, side: String, x: float, z: float, w: float, d: float,
		floor_y: float, wall_h: float, mat: Material, openings: Array, material_id: String = "",
		span: Vector2 = Vector2.ZERO, plane_inset: float = 0.0,
		place_doors: bool = true, collide: bool = true, courtyard_windows: bool = false) -> void:
	var horizontal: bool  # true = wall runs along X (north/south)
	var axis0: float
	var axis1: float
	var wall_y: float = floor_y + wall_h / 2.0
	var fixed_x: float = 0.0
	var fixed_z: float = 0.0

	match side:
		"north":
			horizontal = true
			axis0 = x
			axis1 = x + w
			fixed_z = z + plane_inset  # inset toward room interior (+Z)
		"south":
			horizontal = true
			axis0 = x
			axis1 = x + w
			fixed_z = z + d - plane_inset
		"west":
			horizontal = false
			axis0 = z
			axis1 = z + d
			fixed_x = x + plane_inset
		"east":
			horizontal = false
			axis0 = z
			axis1 = z + d
			fixed_x = x + w - plane_inset
		_:
			return

	# Optional span limits the wall to one neighbor segment on a long facade.
	if span != Vector2.ZERO:
		axis0 = maxf(axis0, span.x)
		axis1 = minf(axis1, span.y)
	if axis1 - axis0 < 0.05:
		return

	var length: float = axis1 - axis0
	var thick: float = wall_thickness * 0.45 if plane_inset > 0.001 else wall_thickness
	if openings.is_empty():
		_add_wall_segment(parent, horizontal, axis0, axis1, wall_y, fixed_x, fixed_z,
			wall_h, mat, material_id, collide, thick)
		return

	# Resolve each opening to a gap interval centered on the shared overlap.
	var gaps: Array = []
	for opening in openings:
		var along0: float = opening["along0"]
		var along1: float = opening["along1"]
		var overlap_mid: float = (along0 + along1) * 0.5
		var overlap_len: float = along1 - along0
		var gap_width: float
		var otype: String = str(opening["type"])
		if otype == "open":
			# Full shared-edge passage (L-corridor joins, stair wells).
			gap_width = maxf(overlap_len - 0.08, 0.5)
		elif otype == "closed_door":
			gap_width = float(opening.get("width", entrance_door_width))
		elif otype == "office_door":
			gap_width = float(opening.get("width", office_door_width))
		elif otype == "door" or otype == "grate":
			gap_width = float(opening.get("width", door_width))
		else:
			gap_width = float(opening.get("width", window_width))
		gap_width = minf(gap_width, maxf(overlap_len - 0.05, 0.4))
		gap_width = minf(gap_width, length - 0.1)
		# Prefer the opening's true center; only nudge if it won't fit in this segment.
		var gap0: float = overlap_mid - gap_width * 0.5
		var gap1: float = overlap_mid + gap_width * 0.5
		if gap0 < axis0 + 0.02:
			gap0 = axis0 + 0.02
			gap1 = gap0 + gap_width
		if gap1 > axis1 - 0.02:
			gap1 = axis1 - 0.02
			gap0 = gap1 - gap_width
		if gap0 < axis0:
			gap0 = axis0
			gap1 = minf(axis1, gap0 + gap_width)
		var gap_h: float = door_height
		if otype == "closed_door":
			gap_h = float(opening.get("height", entrance_door_height))
		elif otype == "office_door":
			gap_h = float(opening.get("height", office_door_height))
		elif otype == "door" or otype == "grate":
			gap_h = float(opening.get("height", door_height))
		elif otype == "window":
			gap_h = float(opening.get("height", window_height))
		var gap_data := {
			"a": gap0,
			"b": gap1,
			"type": otype,
			"height": gap_h,
			"sill": float(opening.get("sill", window_sill)),
		}
		if bool(opening.get("locked", false)):
			gap_data["locked"] = true
			gap_data["locked_message"] = str(opening.get("locked_message", "It's locked."))
		if str(opening.get("door_style", "")) != "":
			gap_data["door_style"] = str(opening["door_style"])
		gaps.append(gap_data)

	gaps.sort_custom(func(p, q): return p["a"] < q["a"])

	# Stairwell-style iron grate: bars everywhere except a walkable door cutout.
	for gap in gaps:
		if gap["type"] == "grate":
			if place_doors:
				_build_grate_partition(parent, horizontal, axis0, axis1, floor_y, wall_h,
					fixed_x, fixed_z, gap["a"], gap["b"])
			return

	# Solid wall segments between gaps.
	var cursor: float = axis0
	for gap in gaps:
		var seg_end: float = gap["a"]
		if seg_end - cursor > 0.05:
			_add_wall_segment(parent, horizontal, cursor, seg_end, wall_y, fixed_x, fixed_z,
				wall_h, mat, material_id, collide, thick)
		cursor = maxf(cursor, gap["b"])
	if axis1 - cursor > 0.05:
		_add_wall_segment(parent, horizontal, cursor, axis1, wall_y, fixed_x, fixed_z,
			wall_h, mat, material_id, collide, thick)

	# A window right above a door (stairwell mid-landing over the yard door):
	# the door's lintel stops at the sill, and the window skips its under-wall.
	for win in gaps:
		if win["type"] != "window":
			continue
		for door in gaps:
			if door["type"] != "window" and door["a"] <= win["a"] and door["b"] >= win["b"] \
					and float(door["height"]) <= float(win["sill"]):
				door["window_above"] = win
				win["over_door"] = true

	# Lintels / sills inside each gap (open passages have no lintel — full height).
	for gap in gaps:
		if gap["type"] == "open":
			continue
		var is_doorish: bool = (
			gap["type"] == "door" or gap["type"] == "closed_door"
			or gap["type"] == "office_door" or gap["type"] == "grate"
		)
		var gap_height: float = float(gap.get("height", door_height if is_doorish else window_height))
		gap_height = minf(gap_height, wall_h - 0.1)
		var gap_bottom: float = 0.0 if is_doorish else float(gap["sill"])
		var lintel_top: float = wall_h
		if gap.has("window_above"):
			var win_above: Dictionary = gap["window_above"]
			lintel_top = float(win_above["sill"])
			var side_h: float = wall_h - lintel_top
			for pier in [Vector2(gap["a"], win_above["a"]), Vector2(win_above["b"], gap["b"])]:
				if pier.y - pier.x > 0.01:
					_add_wall_segment(parent, horizontal, pier.x, pier.y, floor_y + lintel_top + side_h * 0.5,
						fixed_x, fixed_z, side_h, mat, material_id, collide, thick)
		var above_height: float = lintel_top - gap_height - gap_bottom
		if above_height > 0.05:
			var lintel_y: float = floor_y + gap_bottom + gap_height + above_height * 0.5
			_add_wall_segment(parent, horizontal, gap["a"], gap["b"], lintel_y, fixed_x, fixed_z,
				above_height, mat, material_id, collide, thick)
		if gap_bottom > 0.05 and not gap.has("over_door"):
			var under_y: float = floor_y + gap_bottom * 0.5
			_add_wall_segment(parent, horizontal, gap["a"], gap["b"], under_y, fixed_x, fixed_z,
				gap_bottom, mat, material_id, collide, thick)
		if gap["type"] == "window" and place_doors:
			_build_window(parent, side, horizontal, gap["a"], gap["b"], floor_y, gap_bottom,
				gap_height, fixed_x, fixed_z, courtyard_windows)
		if not place_doors:
			continue
		if gap["type"] == "closed_door":
			_build_closed_door(parent, side, horizontal, gap["a"], gap["b"], floor_y, gap_height,
				fixed_x, fixed_z, material_id,
				bool(gap.get("locked", false)),
				str(gap.get("locked_message", "It's locked.")))
		elif gap["type"] == "office_door":
			_build_office_glass_door(parent, side, horizontal, gap["a"], gap["b"], floor_y,
				gap_height, fixed_x, fixed_z, material_id == "corridor",
				bool(gap.get("locked", false)),
				str(gap.get("locked_message", "It's locked.")))
		elif gap["type"] == "door":
			if str(gap.get("door_style", "")) == "flush":
				# Modern single-leaf flush door — east wing / kitchen wing rooms.
				_build_flush_interior_door(parent, side, horizontal, gap["a"], gap["b"], floor_y,
					gap_height, fixed_x, fixed_z, material_id == "corridor",
					bool(gap.get("locked", false)),
					str(gap.get("locked_message", "It's locked.")))
			else:
				# White double-leaf apartment doors with thick frame; swing into the room.
				_build_corridor_room_door(parent, side, horizontal, gap["a"], gap["b"], floor_y,
					gap_height, fixed_x, fixed_z, material_id == "corridor",
					bool(gap.get("locked", false)),
					str(gap.get("locked_message", "It's locked.")))

func _build_window(parent: Node3D, side: String, horizontal: bool, a: float, b: float,
		floor_y: float, sill_h: float, win_h: float, fixed_x: float, fixed_z: float,
		security_grille: bool = false) -> void:
	## Recessed white T-mullion window: dark sill, cutout glass, optional courtyard grille.
	if side == "south" and absf(fixed_z - StreetFacade.WALL_Z) < 0.01 and _cur_floor < ATTIC_FLOOR:
		_build_street_window(parent, a, b, floor_y + sill_h, floor_y + sill_h + win_h, fixed_z)
		return
	var width: float = b - a
	var mid: float = (a + b) * 0.5
	var y0: float = floor_y + sill_h
	var y1: float = y0 + win_h
	var y_mid: float = (y0 + y1) * 0.5
	var ft: float = window_frame_t
	# Inner clear opening — panes and mullions share this grid so nothing gaps.
	var ia: float = a + ft
	var ib: float = b - ft
	var iy0: float = y0 + ft
	var iy1: float = y1 - ft
	var iw: float = ib - ia
	var ih: float = iy1 - iy0
	var split: float = ia + iw * 0.62
	var y_bar: float = iy0 + ih * (1.0 - window_transom_frac)
	var gap: float = 0.008  # tiny air gap so glass doesn't z-fight the frame

	var mat_frame := _get_material("window_frame")
	var mat_glass := _get_material("window_glass")
	var mat_sill := _get_material("window_sill")

	var out_sign: float = -1.0 if side == "north" or side == "west" else 1.0
	var outward: float = out_sign * (wall_thickness * 0.5 + ft * 0.5)
	var glass_d: float = out_sign * (wall_thickness * 0.1)

	if horizontal:
		var z_out: float = fixed_z + outward
		var z_glass: float = fixed_z + glass_d
		# Single frame set (no chunky reveal boxes filling the opening).
		_add_box(parent, Vector3(a + ft * 0.5, y_mid, z_out),
			Vector3(ft, win_h, ft * 1.4), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(b - ft * 0.5, y_mid, z_out),
			Vector3(ft, win_h, ft * 1.4), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(mid, y0 + ft * 0.5, z_out),
			Vector3(width, ft, ft * 1.4), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(mid, y1 - ft * 0.5, z_out),
			Vector3(width, ft, ft * 1.4), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(mid, y_bar, z_out),
			Vector3(iw, ft, ft * 1.4), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(split, (iy0 + y_bar) * 0.5, z_out),
			Vector3(ft, maxf(y_bar - iy0, 0.05), ft * 1.4), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(mid, y0 - 0.03, z_out + out_sign * 0.07),
			Vector3(width + 0.06, 0.05, 0.14), mat_sill, false, "window_sill")
		_add_glass_pane(parent, mat_glass,
			Vector3((ia + split) * 0.5, (iy0 + y_bar) * 0.5, z_glass),
			Vector3(maxf(split - ia - gap * 2.0, 0.05), maxf(y_bar - iy0 - gap * 2.0, 0.05), 0.01), true)
		_add_glass_pane(parent, mat_glass,
			Vector3((split + ib) * 0.5, (iy0 + y_bar) * 0.5, z_glass),
			Vector3(maxf(ib - split - gap * 2.0, 0.05), maxf(y_bar - iy0 - gap * 2.0, 0.05), 0.01), true)
		_add_glass_pane(parent, mat_glass,
			Vector3(mid, (y_bar + iy1) * 0.5, z_glass),
			Vector3(maxf(iw - gap * 2.0, 0.05), maxf(iy1 - y_bar - gap * 2.0, 0.05), 0.01), true)
		if security_grille:
			_add_window_security_grille(parent, true, ia, ib, iy0, iy1, z_out + out_sign * 0.04)
	else:
		var x_out: float = fixed_x + outward
		var x_glass: float = fixed_x + glass_d
		_add_box(parent, Vector3(x_out, y_mid, a + ft * 0.5),
			Vector3(ft * 1.4, win_h, ft), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_out, y_mid, b - ft * 0.5),
			Vector3(ft * 1.4, win_h, ft), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_out, y0 + ft * 0.5, mid),
			Vector3(ft * 1.4, ft, width), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_out, y1 - ft * 0.5, mid),
			Vector3(ft * 1.4, ft, width), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_out, y_bar, mid),
			Vector3(ft * 1.4, ft, iw), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_out, (iy0 + y_bar) * 0.5, split),
			Vector3(ft * 1.4, maxf(y_bar - iy0, 0.05), ft), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_out + out_sign * 0.07, y0 - 0.03, mid),
			Vector3(0.14, 0.05, width + 0.06), mat_sill, false, "window_sill")
		_add_glass_pane(parent, mat_glass,
			Vector3(x_glass, (iy0 + y_bar) * 0.5, (ia + split) * 0.5),
			Vector3(0.01, maxf(y_bar - iy0 - gap * 2.0, 0.05), maxf(split - ia - gap * 2.0, 0.05)), false)
		_add_glass_pane(parent, mat_glass,
			Vector3(x_glass, (iy0 + y_bar) * 0.5, (split + ib) * 0.5),
			Vector3(0.01, maxf(y_bar - iy0 - gap * 2.0, 0.05), maxf(ib - split - gap * 2.0, 0.05)), false)
		_add_glass_pane(parent, mat_glass,
			Vector3(x_glass, (y_bar + iy1) * 0.5, mid),
			Vector3(0.01, maxf(iy1 - y_bar - gap * 2.0, 0.05), maxf(iw - gap * 2.0, 0.05)), false)
		if security_grille:
			_add_window_security_grille(parent, false, ia, ib, iy0, iy1, x_out + out_sign * 0.04)


## Window on the square: a cross of a stone-white mullion and transom with small
## panes on top; round-arched on the ground floor (barred) and the 3rd floor.
## Its rect is kept so StreetFacade can dress the wall around it.
func _build_street_window(parent: Node3D, a: float, b: float, y0: float, y1: float, z: float) -> void:
	var arched: bool = _cur_floor == 0 or _cur_floor == 3
	_street_windows.append({"floor": _cur_floor, "a": a, "b": b, "y0": y0, "y1": y1, "arched": arched})
	var frame := _get_material("window_frame")
	var glass := _get_material("window_glass")
	var ft: float = window_frame_t
	var mid: float = (a + b) * 0.5
	var w: float = b - a
	var h: float = y1 - y0
	var y_mid: float = (y0 + y1) * 0.5
	var y_bar: float = y0 + h * 0.62
	var zf: float = z + wall_thickness * 0.5 - 0.03
	for x in [a + ft * 0.5, b - ft * 0.5]:
		_add_box(parent, Vector3(x, y_mid, zf), Vector3(ft, h, 0.08), frame, false)
	for y in [y0 + ft * 0.5, y1 - ft * 0.5]:
		_add_box(parent, Vector3(mid, y, zf), Vector3(w, ft, 0.08), frame, false)
	_add_box(parent, Vector3(mid, y_mid, zf + 0.01), Vector3(0.12, h, 0.1), frame, false)
	_add_box(parent, Vector3(mid, y_bar, zf + 0.01), Vector3(w, 0.12, 0.1), frame, false)
	# Casement split below, small panes above.
	for s in [-1.0, 1.0]:
		var cx: float = mid + s * w * 0.25
		if w > 2.0:
			_add_box(parent, Vector3(cx, (y0 + y_bar) * 0.5, zf), Vector3(0.045, y_bar - y0, 0.05), frame, false)
		for k in [-1.0, 1.0]:
			_add_box(parent, Vector3(cx + k * w * 0.08, (y_bar + y1) * 0.5, zf), Vector3(0.025, y1 - y_bar, 0.03), frame, false)
		_add_box(parent, Vector3(cx, (y_bar + y1) * 0.5, zf), Vector3(w * 0.5, 0.025, 0.03), frame, false)
		for span in [Vector2(y0, y_bar), Vector2(y_bar, y1)]:
			_add_glass_pane(parent, glass, Vector3(cx, (span.x + span.y) * 0.5, z + 0.02),
				Vector3(w * 0.5 - 0.02, span.y - span.x - 0.02, 0.01), true)
	if arched:
		# The wall is boxes: fill the two top corners down to a half circle,
		# outside in the facade's stone, inside in the room's plaster.
		var was: bool = _tag_exterior_lit
		for corner in StreetFacade.arch_corners(a, b, y1, w * 0.5):
			_tag_exterior_lit = true
			var outer := StreetFacade.extrude(corner, z, z + wall_thickness * 0.5 + 0.03, StreetFacade.stucco())
			outer.set_meta("exterior_lit", true)
			parent.add_child(outer)
			_tag_exterior_lit = false
			parent.add_child(StreetFacade.extrude(corner, z - wall_thickness * 1.05, z, _get_material("generic_room")))
		_tag_exterior_lit = was
	if _cur_floor == 0:
		var n := int(w / 0.17)
		for i in n + 1:
			_add_box(parent, Vector3(lerpf(a + 0.03, b - 0.03, float(i) / n), y_mid, zf + 0.09), Vector3(0.025, h, 0.025), frame, false)
		for y in [y0 + 0.12, y_bar + 0.1, y_bar + 0.4]:
			_add_box(parent, Vector3(mid, y, zf + 0.09), Vector3(w, 0.03, 0.03), frame, false)


func _add_window_security_grille(parent: Node3D, horizontal: bool, a0: float, a1: float,
		y0: float, y1: float, fixed: float) -> void:
	## Black metal grid over courtyard-facing windows.
	var mat := _get_material("grate")
	var bar: float = 0.03
	var cols := 4
	var rows := 5
	for i in cols + 1:
		var t: float = lerpf(a0, a1, float(i) / float(cols))
		if horizontal:
			_add_box(parent, Vector3(t, (y0 + y1) * 0.5, fixed),
				Vector3(bar, y1 - y0, bar), mat, false, "grate")
		else:
			_add_box(parent, Vector3(fixed, (y0 + y1) * 0.5, t),
				Vector3(bar, y1 - y0, bar), mat, false, "grate")
	for j in rows + 1:
		var ty: float = lerpf(y0, y1, float(j) / float(rows))
		if horizontal:
			_add_box(parent, Vector3((a0 + a1) * 0.5, ty, fixed),
				Vector3(a1 - a0, bar, bar), mat, false, "grate")
		else:
			_add_box(parent, Vector3(fixed, ty, (a0 + a1) * 0.5),
				Vector3(bar, bar, a1 - a0), mat, false, "grate")


func _build_courtyard_yard(parent: Node3D, room: Dictionary, deck_y: float, ground_y: float,
		neighbors: Dictionary, rooms_by_id: Dictionary, openings: Dictionary) -> void:
	## Sunken wood deck + benches; steps climb from deck up to ground-floor doors.
	var x: float = room["x"]
	var z: float = room["z"]
	var w: float = room["width"]
	var d: float = room["depth"]
	var mat_deck := _material_with_world_uv("courtyard_deck", Vector2(w, d), 2.2)
	var mat_bench := _get_material("courtyard_bench")
	_add_box(parent,
		Vector3(x + w * 0.5, deck_y - 0.04, z + d * 0.5),
		Vector3(w, 0.08, d), mat_deck, true, "courtyard_deck")

	var bd: float = courtyard_bench_depth
	var bh: float = courtyard_bench_height
	var back_h: float = courtyard_bench_back_h
	for side in ["north", "south", "west", "east"]:
		if not _courtyard_side_wants_bench(side, neighbors, rooms_by_id):
			continue
		# Leave gaps where doors open into the yard.
		var door_spans: Array = []
		for op in openings.get(side, []):
			var ot: String = str(op.get("type", "door"))
			if ot == "door" or ot == "closed_door" or ot == "open" or ot == "grate":
				door_spans.append(Vector2(op["along0"], op["along1"]))
		var full := _wall_span(room, side)
		# Nor before the fence to the garden beside the annex: you look in over it.
		var gx: Rect2 = BackYards.GARDEN
		if side == "north" and z > gx.position.y and z < gx.end.y:
			door_spans.append(Vector2(gx.position.x, gx.end.x))
		elif side == "west" and x > gx.position.x and x < gx.end.x:
			door_spans.append(Vector2(gx.position.y, gx.end.y))
		var segments: Array = _subtract_spans(full, door_spans)
		for seg in segments:
			if seg.y - seg.x < 0.8:
				continue
			_add_courtyard_bench(parent, side, x, z, w, d, deck_y, seg.x, seg.y, bd, bh, back_h, mat_bench)
		# Stoop from sunken deck up to ground-floor door threshold.
		for op2 in openings.get(side, []):
			var ot2: String = str(op2.get("type", ""))
			if ot2 != "closed_door" and ot2 != "door":
				continue
			_add_courtyard_door_steps(parent, side, x, z, w, d, deck_y, ground_y,
				op2["along0"], op2["along1"])


func _courtyard_side_wants_bench(side: String, neighbors: Dictionary, rooms_by_id: Dictionary) -> bool:
	## Benches only against real building walls, not open yard joins or void fences.
	var nlist: Array = neighbors.get(side, [])
	if nlist.is_empty():
		return false
	for nid_v in nlist:
		var nid: String = str(nid_v)
		if not rooms_by_id.has(nid):
			continue
		var om: String = str(rooms_by_id[nid].get("material_id", ""))
		if om != "courtyard_exterior":
			return true
	return false


func _subtract_spans(full: Vector2, holes: Array) -> Array:
	var segs: Array = [full]
	for hole_v in holes:
		var hole: Vector2 = hole_v
		var next: Array = []
		for seg_v in segs:
			var seg: Vector2 = seg_v
			if hole.y <= seg.x + 0.05 or hole.x >= seg.y - 0.05:
				next.append(seg)
				continue
			if hole.x > seg.x + 0.05:
				next.append(Vector2(seg.x, hole.x))
			if hole.y < seg.y - 0.05:
				next.append(Vector2(hole.y, seg.y))
		segs = next
	return segs


func _add_courtyard_bench(parent: Node3D, side: String, x: float, z: float, w: float, d: float,
		floor_y: float, a: float, b: float, depth: float, seat_h: float, back_h: float,
		mat: Material) -> void:
	var span: float = b - a
	var mid: float = (a + b) * 0.5
	var seat_y: float = floor_y + seat_h * 0.5
	var back_y: float = floor_y + seat_h + back_h * 0.5
	match side:
		"north":
			_add_box(parent, Vector3(mid, seat_y, z + depth * 0.5),
				Vector3(span, seat_h, depth), mat, true, "courtyard_bench")
			_add_box(parent, Vector3(mid, back_y, z + 0.06),
				Vector3(span, back_h, 0.1), mat, false, "courtyard_bench")
		"south":
			_add_box(parent, Vector3(mid, seat_y, z + d - depth * 0.5),
				Vector3(span, seat_h, depth), mat, true, "courtyard_bench")
			_add_box(parent, Vector3(mid, back_y, z + d - 0.06),
				Vector3(span, back_h, 0.1), mat, false, "courtyard_bench")
		"west":
			_add_box(parent, Vector3(x + depth * 0.5, seat_y, mid),
				Vector3(depth, seat_h, span), mat, true, "courtyard_bench")
			_add_box(parent, Vector3(x + 0.06, back_y, mid),
				Vector3(0.1, back_h, span), mat, false, "courtyard_bench")
		"east":
			_add_box(parent, Vector3(x + w - depth * 0.5, seat_y, mid),
				Vector3(depth, seat_h, span), mat, true, "courtyard_bench")
			_add_box(parent, Vector3(x + w - 0.06, back_y, mid),
				Vector3(0.1, back_h, span), mat, false, "courtyard_bench")


func _add_courtyard_door_steps(parent: Node3D, side: String, x: float, z: float, w: float, d: float,
		deck_y: float, ground_y: float, a: float, b: float) -> void:
	## Stoop from sunken courtyard deck up to the ground-floor door sill.
	var mat := _get_material("stairs_tread")
	var mid: float = (a + b) * 0.5
	var step_w: float = minf(b - a + 0.2, 2.9)
	var rise: float = maxf(ground_y - deck_y, 0.2)
	var steps := maxi(int(ceil(rise / 0.18)), 3)
	var step_h: float = rise / float(steps)
	var run: float = minf(0.32, 1.35 / float(steps))
	for i in steps:
		# Step i (0 = bottom) top sits at deck_y + step_h*(i+1); last top ≈ ground_y.
		var top_y: float = deck_y + step_h * float(i + 1)
		var sh: float = step_h
		var sd: float = run * float(steps - i)
		var cy: float = top_y - sh * 0.5
		match side:
			"north":
				_add_box(parent, Vector3(mid, cy, z + sd * 0.5),
					Vector3(step_w, sh, sd), mat, true, "stairs_tread")
			"south":
				_add_box(parent, Vector3(mid, cy, z + d - sd * 0.5),
					Vector3(step_w, sh, sd), mat, true, "stairs_tread")
			"west":
				_add_box(parent, Vector3(x + sd * 0.5, cy, mid),
					Vector3(sd, sh, step_w), mat, true, "stairs_tread")
			"east":
				_add_box(parent, Vector3(x + w - sd * 0.5, cy, mid),
					Vector3(sd, sh, step_w), mat, true, "stairs_tread")


func _add_glass_pane(parent: Node3D, mat: Material, center: Vector3, size: Vector3,
		span_x: bool) -> void:
	## Flat double-sided quad (not a box — box side faces looked like white slabs).
	var hx: float
	var hy: float
	var hz: float
	if span_x:
		hx = size.x * 0.5
		hy = size.y * 0.5
		hz = 0.0
	else:
		hx = 0.0
		hy = size.y * 0.5
		hz = size.z * 0.5
	if (span_x and (size.x < 0.02 or size.y < 0.02)) or (not span_x and (size.z < 0.02 or size.y < 0.02)):
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if span_x:
		var a := Vector3(-hx, -hy, 0.0)
		var b := Vector3(hx, -hy, 0.0)
		var c := Vector3(hx, hy, 0.0)
		var d := Vector3(-hx, hy, 0.0)
		_st_uv_quad(st, a, b, c, d, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		_st_uv_quad(st, b, a, d, c, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	else:
		var a2 := Vector3(0.0, -hy, -hz)
		var b2 := Vector3(0.0, -hy, hz)
		var c2 := Vector3(0.0, hy, hz)
		var d2 := Vector3(0.0, hy, -hz)
		_st_uv_quad(st, a2, b2, c2, d2, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
		_st_uv_quad(st, b2, a2, d2, c2, Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _tag_exterior_lit:
		mi.set_meta("exterior_lit", true)
	parent.add_child(mi)


func _build_corridor_floor(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float) -> void:
	## Dark base slab (borders) + raised light field + raised cross-bands.
	## Layers must be clearly separated in Y — PS1 vertex snap turns near-coplanar
	## overlays into violent z-fighting.
	var border: float = minf(corridor_border_width, minf(w, d) * 0.22)
	# Tiny inset so neighboring corridor rooms don't share a coplanar floor edge.
	var pad: float = 0.02
	var bx: float = x + pad
	var bz: float = z + pad
	var bw: float = maxf(w - pad * 2.0, 0.3)
	var bd: float = maxf(d - pad * 2.0, 0.3)
	var field_w: float = maxf(bw - border * 2.0, 0.35)
	var field_d: float = maxf(bd - border * 2.0, 0.35)
	# Non-overlapping Y slabs (tops: base < field < band) so snap can't z-fight them.
	var h_base: float = 0.08
	var h_field: float = 0.03
	var h_band: float = 0.025
	var y_base: float = floor_y - 0.05
	var y_field: float = floor_y + 0.03
	var y_band: float = floor_y + 0.06
	var mat_field := _material_with_world_uv("corridor_floor", Vector2(field_w, field_d), 2.8)
	var mat_dark := _material_with_world_uv("corridor_floor_dark", Vector2(bw, bd), 3.0)
	if mat_field is ShaderMaterial:
		(mat_field as ShaderMaterial).render_priority = 1
	if mat_dark is ShaderMaterial:
		(mat_dark as ShaderMaterial).render_priority = 2

	# Full dark base — exposed rim becomes the wall border.
	_add_box(parent,
		Vector3(bx + bw * 0.5, y_base, bz + bd * 0.5),
		Vector3(bw, h_base, bd), mat_dark, true, "corridor")

	# Light field above the base (borders show around it).
	_add_box(parent,
		Vector3(bx + bw * 0.5, y_field, bz + bd * 0.5),
		Vector3(field_w, h_field, field_d), mat_field, false, "corridor")

	# Cross-bands above the field only.
	var long_along_x: bool = w >= d
	var span: float = field_w if long_along_x else field_d
	var band: float = corridor_band_width
	var spacing: float = maxf(corridor_band_spacing, band * 3.0)
	var origin: float = (bx + border) if long_along_x else (bz + border)
	var cursor: float = origin + spacing
	var end: float = origin + span - band
	while cursor < end:
		if long_along_x:
			_add_box(parent,
				Vector3(cursor, y_band, bz + bd * 0.5),
				Vector3(band, h_band, field_d * 0.98), mat_dark, false, "corridor")
		else:
			_add_box(parent,
				Vector3(bx + bw * 0.5, y_band, cursor),
				Vector3(field_w * 0.98, h_band, band), mat_dark, false, "corridor")
		cursor += spacing

func _office_frame_material() -> Material:
	## Dark aluminum frame — same family as window frames, darker.
	var mat := _get_material("window_frame").duplicate()
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		sm.set_shader_parameter("albedo_color", Color(0.18, 0.19, 0.21))
		sm.set_shader_parameter("use_texture", 0.0)
		sm.set_shader_parameter("vertex_jitter", 0.0)
		sm.render_priority = 1
	return mat


func _build_office_glass_door(parent: Node3D, side: String, horizontal: bool, a: float, b: float,
		floor_y: float, door_h: float, fixed_x: float, fixed_z: float,
		owner_is_corridor: bool, is_locked: bool = false,
		locked_message: String = "It's locked.") -> void:
	## Large double glass office doors — slim metal frames, window-glass panes.
	var mat_frame := _office_frame_material()
	var mat_glass := _get_material("window_glass")
	var mat_kick := _get_material("window_sill")

	var width: float = b - a
	var leaf_w: float = width * 0.5
	var mid: float = (a + b) * 0.5
	var frame_t: float = 0.055
	var thick: float = 0.06
	var mid_rail_h: float = 0.06
	var mid_rail_y: float = door_h * 0.42
	var kick_h: float = 0.16
	var gap := 0.02

	var apt_sign: float
	if owner_is_corridor:
		apt_sign = -1.0 if side == "north" or side == "west" else 1.0
	else:
		apt_sign = 1.0 if side == "north" or side == "west" else -1.0
	var left_yaw: float = deg_to_rad(-95.0) if apt_sign > 0.0 else deg_to_rad(95.0)
	var right_yaw: float = deg_to_rad(95.0) if apt_sign > 0.0 else deg_to_rad(-95.0)

	var door := Node3D.new()
	door.set_script(DOOR_SCRIPT)
	door.name = "OfficeGlassDoor"
	parent.add_child(door)

	var leaf_inset: float = apt_sign * (wall_thickness * 0.15)
	var jamb_depth: float = wall_thickness * 0.9

	# Fixed metal jamb / header on the wall plane.
	if horizontal:
		var z_jamb: float = fixed_z
		_add_box(parent, Vector3(a + frame_t * 0.5, floor_y + door_h * 0.5, z_jamb),
			Vector3(frame_t, door_h, jamb_depth), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(b - frame_t * 0.5, floor_y + door_h * 0.5, z_jamb),
			Vector3(frame_t, door_h, jamb_depth), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(mid, floor_y + door_h - frame_t * 0.5, z_jamb),
			Vector3(width, frame_t, jamb_depth), mat_frame, false, "window_frame")
	else:
		var x_jamb: float = fixed_x
		_add_box(parent, Vector3(x_jamb, floor_y + door_h * 0.5, a + frame_t * 0.5),
			Vector3(jamb_depth, door_h, frame_t), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_jamb, floor_y + door_h * 0.5, b - frame_t * 0.5),
			Vector3(jamb_depth, door_h, frame_t), mat_frame, false, "window_frame")
		_add_box(parent, Vector3(x_jamb, floor_y + door_h - frame_t * 0.5, mid),
			Vector3(jamb_depth, frame_t, width), mat_frame, false, "window_frame")

	var left_hinge := Node3D.new()
	left_hinge.name = "LeftHinge"
	var right_hinge := Node3D.new()
	right_hinge.name = "RightHinge"
	if horizontal:
		var z_leaf: float = fixed_z + leaf_inset
		left_hinge.position = Vector3(a + 0.03, floor_y, z_leaf)
		right_hinge.position = Vector3(b - 0.03, floor_y, z_leaf)
	else:
		var x_leaf: float = fixed_x + leaf_inset
		left_hinge.position = Vector3(x_leaf, floor_y, a + 0.03)
		right_hinge.position = Vector3(x_leaf, floor_y, b - 0.03)
	door.add_child(left_hinge)
	door.add_child(right_hinge)

	_add_office_glass_leaf(left_hinge, true, horizontal, leaf_w - gap, door_h, thick, frame_t,
		mid_rail_y, mid_rail_h, kick_h, mat_frame, mat_glass, mat_kick)
	_add_office_glass_leaf(right_hinge, false, horizontal, leaf_w - gap, door_h, thick, frame_t,
		mid_rail_y, mid_rail_h, kick_h, mat_frame, mat_glass, mat_kick)

	door.setup(left_hinge, right_hinge, left_yaw, right_yaw, is_locked, locked_message)


func _add_office_glass_leaf(hinge: Node3D, is_left: bool, horizontal: bool, leaf_w: float,
		door_h: float, thick: float, frame_t: float, mid_rail_y: float, mid_rail_h: float,
		kick_h: float, mat_frame: Material, mat_glass: Material, mat_kick: Material) -> void:
	## Leaf local space: hinge at origin; leaf extends +X (left) or −X (right) when
	## horizontal, else +Z / −Z. Collision on the leaf enables E-to-open.
	var sign: float = 1.0 if is_left else -1.0
	var cx: float = sign * leaf_w * 0.5
	var glass_w: float = maxf(leaf_w - frame_t * 2.0, 0.15)
	var top_glass_h: float = maxf(door_h - mid_rail_y - mid_rail_h * 0.5 - frame_t, 0.2)
	var bot_glass_h: float = maxf(mid_rail_y - mid_rail_h * 0.5 - kick_h, 0.15)
	var top_glass_cy: float = mid_rail_y + mid_rail_h * 0.5 + top_glass_h * 0.5
	var bot_glass_cy: float = kick_h + bot_glass_h * 0.5

	# Full-leaf collider so the interact ray can hit the door (walks up to Door).
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	if horizontal:
		body.position = Vector3(cx, door_h * 0.5, 0.0)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(leaf_w, door_h, maxf(thick, 0.08))
		shape.shape = box
		body.add_child(shape)
	else:
		body.position = Vector3(0.0, door_h * 0.5, cx)
		var shape_v := CollisionShape3D.new()
		var box_v := BoxShape3D.new()
		box_v.size = Vector3(maxf(thick, 0.08), door_h, leaf_w)
		shape_v.shape = box_v
		body.add_child(shape_v)
	hinge.add_child(body)

	if horizontal:
		_add_box(hinge, Vector3(sign * frame_t * 0.5, door_h * 0.5, 0.0),
			Vector3(frame_t, door_h, thick), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(sign * (leaf_w - frame_t * 0.5), door_h * 0.5, 0.0),
			Vector3(frame_t, door_h, thick), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(cx, door_h - frame_t * 0.5, 0.0),
			Vector3(leaf_w, frame_t, thick), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(cx, frame_t * 0.5, 0.0),
			Vector3(leaf_w, frame_t, thick), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(cx, mid_rail_y, 0.0),
			Vector3(glass_w, mid_rail_h, thick * 1.1), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(cx, kick_h * 0.5, 0.0),
			Vector3(glass_w, kick_h, thick * 1.05), mat_kick, false, "window_sill")
		_add_glass_pane(hinge, mat_glass,
			Vector3(cx, bot_glass_cy, 0.0),
			Vector3(glass_w * 0.94, bot_glass_h * 0.92, 0.01), true)
		_add_glass_pane(hinge, mat_glass,
			Vector3(cx, top_glass_cy, 0.0),
			Vector3(glass_w * 0.94, top_glass_h * 0.92, 0.01), true)
	else:
		_add_box(hinge, Vector3(0.0, door_h * 0.5, sign * frame_t * 0.5),
			Vector3(thick, door_h, frame_t), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(0.0, door_h * 0.5, sign * (leaf_w - frame_t * 0.5)),
			Vector3(thick, door_h, frame_t), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(0.0, door_h - frame_t * 0.5, cx),
			Vector3(thick, frame_t, leaf_w), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(0.0, frame_t * 0.5, cx),
			Vector3(thick, frame_t, leaf_w), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(0.0, mid_rail_y, cx),
			Vector3(thick * 1.1, mid_rail_h, glass_w), mat_frame, false, "window_frame")
		_add_box(hinge, Vector3(0.0, kick_h * 0.5, cx),
			Vector3(thick * 1.05, kick_h, glass_w), mat_kick, false, "window_sill")
		_add_glass_pane(hinge, mat_glass,
			Vector3(0.0, bot_glass_cy, cx),
			Vector3(0.01, bot_glass_h * 0.92, glass_w * 0.94), false)
		_add_glass_pane(hinge, mat_glass,
			Vector3(0.0, top_glass_cy, cx),
			Vector3(0.01, top_glass_h * 0.92, glass_w * 0.94), false)


func _build_flush_interior_door(parent: Node3D, side: String, horizontal: bool, a: float, b: float,
		floor_y: float, door_h: float, fixed_x: float, fixed_z: float,
		owner_is_corridor: bool, is_locked: bool = false,
		locked_message: String = "It's locked.") -> void:
	## Modern flush white single-leaf door + slim frame + silver lever (east / kitchen wings).
	var mat_leaf := _get_material("interior_door_flush").duplicate()
	if mat_leaf is ShaderMaterial:
		(mat_leaf as ShaderMaterial).set_shader_parameter("albedo_color", Color(0.96, 0.96, 0.95))
		(mat_leaf as ShaderMaterial).set_shader_parameter("vertex_jitter", 0.0)
		(mat_leaf as ShaderMaterial).render_priority = 1
	var mat_frame := _get_material("interior_door_flush").duplicate()
	if mat_frame is ShaderMaterial:
		(mat_frame as ShaderMaterial).set_shader_parameter("use_texture", 0.0)
		(mat_frame as ShaderMaterial).set_shader_parameter("albedo_color", Color(0.97, 0.97, 0.96))
		(mat_frame as ShaderMaterial).set_shader_parameter("vertex_jitter", 0.0)
		(mat_frame as ShaderMaterial).render_priority = 1
	if _cellar:
		# Old cellar door: dark brown stained wood, frame a shade darker.
		mat_leaf = _cellar_door_wood(Color(0.3, 0.19, 0.12))
		mat_frame = _cellar_door_wood(Color(0.22, 0.14, 0.09))
	var mat_metal := StandardMaterial3D.new()
	mat_metal.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat_metal.albedo_color = Color(0.72, 0.74, 0.76)
	mat_metal.metallic = 0.85
	mat_metal.roughness = 0.35
	mat_metal.render_priority = 2

	var width: float = b - a
	var thick: float = flush_door_thickness
	var frame_w: float = flush_door_frame_width
	var frame_d: float = flush_door_frame_depth
	var leaf_w: float = width - 0.02
	var leaf_h: float = door_h - 0.03
	var gap := 0.01

	var apt_sign: float
	if owner_is_corridor:
		apt_sign = -1.0 if side == "north" or side == "west" else 1.0
	else:
		apt_sign = 1.0 if side == "north" or side == "west" else -1.0
	# Single leaf hinged on the "left" side of the opening (looking from corridor).
	var open_yaw: float = deg_to_rad(-95.0) if apt_sign > 0.0 else deg_to_rad(95.0)

	var door := Node3D.new()
	door.set_script(DOOR_SCRIPT)
	door.name = "FlushInteriorDoor"
	parent.add_child(door)

	var leaf_inset: float = apt_sign * (wall_thickness * 0.12 + thick * 0.5)
	var frame_inset: float = -apt_sign * (wall_thickness * 0.45 + frame_d * 0.25)
	var jamb_depth: float = wall_thickness * 0.85

	var hinge := Node3D.new()
	hinge.name = "Hinge"
	if horizontal:
		var z_leaf: float = fixed_z + leaf_inset
		var z_frame: float = fixed_z + frame_inset
		# Slim white architrave
		_add_box(parent, Vector3(a - frame_w * 0.5, floor_y + door_h * 0.5, z_frame),
			Vector3(frame_w, door_h + frame_w, frame_d), mat_frame, false, "interior_door_flush")
		_add_box(parent, Vector3(b + frame_w * 0.5, floor_y + door_h * 0.5, z_frame),
			Vector3(frame_w, door_h + frame_w, frame_d), mat_frame, false, "interior_door_flush")
		_add_box(parent, Vector3((a + b) * 0.5, floor_y + door_h + frame_w * 0.5, z_frame),
			Vector3(width + frame_w * 2.0, frame_w, frame_d), mat_frame, false, "interior_door_flush")
		# Jambs in the reveal
		_add_box(parent, Vector3(a + 0.02, floor_y + door_h * 0.5, fixed_z),
			Vector3(0.04, door_h, jamb_depth), mat_frame, false, "interior_door_flush")
		_add_box(parent, Vector3(b - 0.02, floor_y + door_h * 0.5, fixed_z),
			Vector3(0.04, door_h, jamb_depth), mat_frame, false, "interior_door_flush")
		# Hinge at left of opening
		hinge.position = Vector3(a + gap + 0.01, floor_y, z_leaf)
		door.add_child(hinge)
		_add_uv_door_panel(hinge, Vector3(leaf_w * 0.5, leaf_h * 0.5 + 0.01, 0.0),
			Vector3(leaf_w, leaf_h, thick), mat_leaf, Rect2(0, 0, 1, 1), true,
			"interior_door_flush", true)
		# Three hinge knuckles on the corridor-facing side
		for i in 3:
			var hy: float = door_h * (0.18 + float(i) * 0.28)
			_add_box(hinge, Vector3(0.01, hy, -apt_sign * (thick * 0.55 + 0.01)),
				Vector3(0.03, 0.08, 0.025), mat_metal, false, "")
		# Silver lever handle on the free edge (right from corridor view)
		_add_flush_door_handle(hinge, Vector3(leaf_w - 0.08, door_h * 0.48, 0.0),
			horizontal, apt_sign, mat_metal)
	else:
		var x_leaf: float = fixed_x + leaf_inset
		var x_frame: float = fixed_x + frame_inset
		_add_box(parent, Vector3(x_frame, floor_y + door_h * 0.5, a - frame_w * 0.5),
			Vector3(frame_d, door_h + frame_w, frame_w), mat_frame, false, "interior_door_flush")
		_add_box(parent, Vector3(x_frame, floor_y + door_h * 0.5, b + frame_w * 0.5),
			Vector3(frame_d, door_h + frame_w, frame_w), mat_frame, false, "interior_door_flush")
		_add_box(parent, Vector3(x_frame, floor_y + door_h + frame_w * 0.5, (a + b) * 0.5),
			Vector3(frame_d, frame_w, width + frame_w * 2.0), mat_frame, false, "interior_door_flush")
		_add_box(parent, Vector3(fixed_x, floor_y + door_h * 0.5, a + 0.02),
			Vector3(jamb_depth, door_h, 0.04), mat_frame, false, "interior_door_flush")
		_add_box(parent, Vector3(fixed_x, floor_y + door_h * 0.5, b - 0.02),
			Vector3(jamb_depth, door_h, 0.04), mat_frame, false, "interior_door_flush")
		hinge.position = Vector3(x_leaf, floor_y, a + gap + 0.01)
		door.add_child(hinge)
		_add_uv_door_panel(hinge, Vector3(0.0, leaf_h * 0.5 + 0.01, leaf_w * 0.5),
			Vector3(thick, leaf_h, leaf_w), mat_leaf, Rect2(0, 0, 1, 1), false,
			"interior_door_flush", true)
		for i2 in 3:
			var hy2: float = door_h * (0.18 + float(i2) * 0.28)
			_add_box(hinge, Vector3(-apt_sign * (thick * 0.55 + 0.01), hy2, 0.01),
				Vector3(0.025, 0.08, 0.03), mat_metal, false, "")
		_add_flush_door_handle(hinge, Vector3(0.0, door_h * 0.48, leaf_w - 0.08),
			horizontal, apt_sign, mat_metal)

	door.setup(hinge, null, open_yaw, 0.0, is_locked, locked_message)


func _add_flush_door_handle(parent: Node3D, pos: Vector3, horizontal: bool, apt_sign: float,
		mat_metal: Material) -> void:
	## T-lever: round rose + horizontal bar, corridor-facing side.
	var node := Node3D.new()
	node.name = "LeverHandle"
	node.position = pos
	parent.add_child(node)
	var out: float = -apt_sign  # toward corridor
	if horizontal:
		# Rose
		_add_box(node, Vector3(0.0, 0.0, out * 0.028),
			Vector3(0.055, 0.055, 0.02), mat_metal, false, "")
		# Lever bar
		_add_box(node, Vector3(-0.05, 0.0, out * 0.045),
			Vector3(0.14, 0.022, 0.018), mat_metal, false, "")
	else:
		_add_box(node, Vector3(out * 0.028, 0.0, 0.0),
			Vector3(0.02, 0.055, 0.055), mat_metal, false, "")
		_add_box(node, Vector3(out * 0.045, 0.0, -0.05),
			Vector3(0.018, 0.022, 0.14), mat_metal, false, "")


func _build_corridor_room_door(parent: Node3D, side: String, horizontal: bool, a: float, b: float,
		floor_y: float, door_h: float, fixed_x: float, fixed_z: float,
		owner_is_corridor: bool, is_locked: bool = false,
		locked_message: String = "It's locked.") -> void:
	## Two-leaf white paneled apartment door + chunky architrave.
	## Leaves recess toward / swing into the room (never into the corridor).
	var mat := _get_material("corridor_door").duplicate() as ShaderMaterial
	mat.render_priority = 1
	var mat_frame := _material_with_world_uv("corridor_door", Vector2(1.2, 2.8), 1.4)
	if mat_frame is ShaderMaterial:
		(mat_frame as ShaderMaterial).render_priority = 1
	var mat_threshold := _get_material("door_wood")

	var width: float = b - a
	var thick: float = corridor_door_thickness
	var frame_w: float = corridor_door_frame_width
	var frame_d: float = corridor_door_frame_depth
	var leaf_w: float = width * 0.5
	var mid: float = (a + b) * 0.5
	var gap := 0.025
	var leaf_h: float = door_h - 0.04

	# +1 means the apartment lies on the +axis side of this wall ( +Z or +X ).
	var apt_sign: float
	if owner_is_corridor:
		apt_sign = -1.0 if side == "north" or side == "west" else 1.0
	else:
		apt_sign = 1.0 if side == "north" or side == "west" else -1.0

	# Swing into the apartment (away from corridor). Yaw signs are opposite the
	# old "south/east = +left" convention because leaves are hinged on the room side.
	var left_yaw: float = deg_to_rad(-95.0) if apt_sign > 0.0 else deg_to_rad(95.0)
	var right_yaw: float = deg_to_rad(95.0) if apt_sign > 0.0 else deg_to_rad(-95.0)

	var door := Node3D.new()
	door.set_script(DOOR_SCRIPT)
	door.name = "CorridorDoor"
	parent.add_child(door)

	# Atlas: left leaf = [0,0.5], right leaf = [0.5,1]. When the corridor looks at the
	# back face (apt on +axis), halves must swap AND flip so the built-in −face U
	# mirror still reads upright (handle at center, panel bevels correct).
	var left_uv := Rect2(0.0, 0.0, 0.5, 1.0)
	var right_uv := Rect2(0.5, 0.0, 0.5, 1.0)
	var uv_a: Rect2
	var uv_b: Rect2
	if apt_sign > 0.0:
		uv_a = _flip_uv_rect_h(right_uv)
		uv_b = _flip_uv_rect_h(left_uv)
	else:
		uv_a = left_uv
		uv_b = right_uv

	# Leaves sit in the room-side reveal; big frame steps out toward the corridor.
	var leaf_inset: float = apt_sign * (wall_thickness * 0.15 + thick * 0.5)
	var frame_inset: float = -apt_sign * (wall_thickness * 0.5 + frame_d * 0.35)
	var jamb_inset: float = apt_sign * 0.02

	# Moulding: a raised band round the outside of the architrave, on plinth blocks.
	var band_at: float = (fixed_z if horizontal else fixed_x) + frame_inset - apt_sign * 0.025
	for m in [
		[a - frame_w + 0.025, door_h * 0.5, 0.05, door_h + frame_w * 2.0, 0.0],
		[b + frame_w - 0.025, door_h * 0.5, 0.05, door_h + frame_w * 2.0, 0.0],
		[mid, door_h + frame_w - 0.025, width + frame_w * 2.0, 0.05, 0.0],
		[mid, door_h + frame_w + 0.02, width + frame_w * 2.0 + 0.1, 0.05, 0.04],
		[a - frame_w * 0.5, 0.13, frame_w + 0.03, 0.26, 0.012],
		[b + frame_w * 0.5, 0.13, frame_w + 0.03, 0.26, 0.012],
	]:
		var across: float = band_at - apt_sign * float(m[4]) * 0.5
		var deep: float = frame_d + float(m[4])
		_add_box(parent,
			Vector3(m[0], floor_y + m[1], across) if horizontal else Vector3(across, floor_y + m[1], m[0]),
			Vector3(m[2], m[3], deep) if horizontal else Vector3(deep, m[3], m[2]),
			mat_frame, false, "corridor_door")

	if horizontal:
		var z_leaf: float = fixed_z + leaf_inset
		var z_frame: float = fixed_z + frame_inset
		var z_jamb: float = fixed_z + jamb_inset

		# Chunky corridor-facing architrave (left / right / head).
		_add_box(parent,
			Vector3(a - frame_w * 0.5, floor_y + door_h * 0.5, z_frame),
			Vector3(frame_w, door_h + frame_w, frame_d), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(b + frame_w * 0.5, floor_y + door_h * 0.5, z_frame),
			Vector3(frame_w, door_h + frame_w, frame_d), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(mid, floor_y + door_h + frame_w * 0.5, z_frame),
			Vector3(width + frame_w * 2.0, frame_w, frame_d), mat_frame, false, "corridor_door")
		# Inner reveal / jamb depth through the wall.
		var jamb_depth: float = wall_thickness + frame_d * 0.5
		_add_box(parent,
			Vector3(a + 0.03, floor_y + door_h * 0.5, z_jamb),
			Vector3(0.06, door_h, jamb_depth), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(b - 0.03, floor_y + door_h * 0.5, z_jamb),
			Vector3(0.06, door_h, jamb_depth), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(mid, floor_y + door_h - 0.03, z_jamb),
			Vector3(width, 0.06, jamb_depth), mat_frame, false, "corridor_door")
		# Wood threshold
		_add_box(parent,
			Vector3(mid, floor_y + 0.03, fixed_z + apt_sign * 0.02),
			Vector3(width * 0.98, 0.06, wall_thickness + 0.2), mat_threshold, false, "door_wood")

		var left_hinge := Node3D.new()
		left_hinge.name = "LeftHinge"
		left_hinge.position = Vector3(a + 0.04, floor_y, z_leaf)
		door.add_child(left_hinge)
		_add_uv_door_panel(left_hinge,
			Vector3(leaf_w * 0.5 - 0.02, leaf_h * 0.5, 0.0),
			Vector3(leaf_w - gap, leaf_h, thick), mat, uv_a, true, "corridor_door", true)

		var right_hinge := Node3D.new()
		right_hinge.name = "RightHinge"
		right_hinge.position = Vector3(b - 0.04, floor_y, z_leaf)
		door.add_child(right_hinge)
		_add_uv_door_panel(right_hinge,
			Vector3(-(leaf_w * 0.5 - 0.02), leaf_h * 0.5, 0.0),
			Vector3(leaf_w - gap, leaf_h, thick), mat, uv_b, true, "corridor_door", true)

		door.setup(left_hinge, right_hinge, left_yaw, right_yaw, is_locked, locked_message)
	else:
		var x_leaf: float = fixed_x + leaf_inset
		var x_frame: float = fixed_x + frame_inset
		var x_jamb: float = fixed_x + jamb_inset

		_add_box(parent,
			Vector3(x_frame, floor_y + door_h * 0.5, a - frame_w * 0.5),
			Vector3(frame_d, door_h + frame_w, frame_w), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(x_frame, floor_y + door_h * 0.5, b + frame_w * 0.5),
			Vector3(frame_d, door_h + frame_w, frame_w), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(x_frame, floor_y + door_h + frame_w * 0.5, mid),
			Vector3(frame_d, frame_w, width + frame_w * 2.0), mat_frame, false, "corridor_door")
		var jamb_depth_v: float = wall_thickness + frame_d * 0.5
		_add_box(parent,
			Vector3(x_jamb, floor_y + door_h * 0.5, a + 0.03),
			Vector3(jamb_depth_v, door_h, 0.06), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(x_jamb, floor_y + door_h * 0.5, b - 0.03),
			Vector3(jamb_depth_v, door_h, 0.06), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(x_jamb, floor_y + door_h - 0.03, mid),
			Vector3(jamb_depth_v, 0.06, width), mat_frame, false, "corridor_door")
		_add_box(parent,
			Vector3(fixed_x + apt_sign * 0.02, floor_y + 0.03, mid),
			Vector3(wall_thickness + 0.2, 0.06, width * 0.98), mat_threshold, false, "door_wood")

		var left_hinge_v := Node3D.new()
		left_hinge_v.name = "LeftHinge"
		left_hinge_v.position = Vector3(x_leaf, floor_y, a + 0.04)
		door.add_child(left_hinge_v)
		_add_uv_door_panel(left_hinge_v,
			Vector3(0.0, leaf_h * 0.5, leaf_w * 0.5 - 0.02),
			Vector3(thick, leaf_h, leaf_w - gap), mat, uv_a, false, "corridor_door", true)

		var right_hinge_v := Node3D.new()
		right_hinge_v.name = "RightHinge"
		right_hinge_v.position = Vector3(x_leaf, floor_y, b - 0.04)
		door.add_child(right_hinge_v)
		_add_uv_door_panel(right_hinge_v,
			Vector3(0.0, leaf_h * 0.5, -(leaf_w * 0.5 - 0.02)),
			Vector3(thick, leaf_h, leaf_w - gap), mat, uv_b, false, "corridor_door", true)

		door.setup(left_hinge_v, right_hinge_v, left_yaw, right_yaw, is_locked, locked_message)

func _build_closed_door(parent: Node3D, side: String, horizontal: bool, a: float, b: float,
		floor_y: float, door_h: float, fixed_x: float, fixed_z: float,
		room_material_id: String = "", is_locked: bool = false,
		locked_message: String = "It's locked.") -> void:
	## Stairwell / upper-entrance: white panel texture (UV-split leaves + exit lintel).
	## Street entrance: dark wood double door.
	## Don't key only on material_id — corridor often owns the shared stair wall now,
	## so stair portals would incorrectly get the street/room door style.
	var width: float = b - a
	var is_street_portal: bool = room_material_id == "entrance_hall" or width >= 3.2
	if is_street_portal:
		_build_wood_entrance_door(parent, side, horizontal, a, b, floor_y, door_h, fixed_x, fixed_z,
			is_locked, locked_message)
	else:
		_build_stair_panel_door(parent, side, horizontal, a, b, floor_y, door_h, fixed_x, fixed_z,
			is_locked, locked_message)

func _build_stair_panel_door(parent: Node3D, side: String, horizontal: bool, a: float, b: float,
		floor_y: float, door_h: float, fixed_x: float, fixed_z: float,
		is_locked: bool = false, locked_message: String = "It's locked.") -> void:
	## Portal sized near-square to door_panel_white.png:
	## top STAIR_DOOR_LINTEL_V = exit sign lintel; bottom = two leaves (both open).
	var mat := _get_material("door_panel_white")
	var width: float = b - a
	var leaf_w: float = width * 0.5
	var mid: float = (a + b) * 0.5
	var thick: float = stair_door_thickness
	var inset: float = wall_thickness * 0.25
	var lintel_h: float = door_h * STAIR_DOOR_LINTEL_V
	var leaf_h: float = door_h - lintel_h
	var gap := 0.02

	var door := Node3D.new()
	door.set_script(DOOR_SCRIPT)
	door.name = "StairDoor"
	parent.add_child(door)

	# Opposite yaws so both leaves swing inward away from the center seam.
	var left_yaw: float = deg_to_rad(95.0)
	var right_yaw: float = deg_to_rad(-95.0)
	match side:
		"south", "east":
			left_yaw = deg_to_rad(95.0)
			right_yaw = deg_to_rad(-95.0)
		"north", "west":
			left_yaw = deg_to_rad(-95.0)
			right_yaw = deg_to_rad(95.0)

	var lintel_uv := Rect2(0.0, 0.0, 1.0, STAIR_DOOR_LINTEL_V)
	var left_uv := Rect2(0.0, STAIR_DOOR_LINTEL_V, 0.5, 1.0 - STAIR_DOOR_LINTEL_V)
	var right_uv := Rect2(0.5, STAIR_DOOR_LINTEL_V, 0.5, 1.0 - STAIR_DOOR_LINTEL_V)
	# South/east walls: approach views the −Z/−X face → swap+flip atlas halves.
	var uv_a := left_uv
	var uv_b := right_uv
	var lintel_face := lintel_uv
	if side == "south" or side == "east":
		uv_a = _flip_uv_rect_h(right_uv)
		uv_b = _flip_uv_rect_h(left_uv)
		lintel_face = _flip_uv_rect_h(lintel_uv)

	if horizontal:
		var z_door: float = fixed_z + inset
		_add_uv_door_panel(door,
			Vector3(mid, floor_y + leaf_h + lintel_h * 0.5, z_door),
			Vector3(width, lintel_h, thick), mat, lintel_face, true, "door_panel_white", false)
		var left_hinge := Node3D.new()
		left_hinge.name = "LeftHinge"
		left_hinge.position = Vector3(a, floor_y, z_door)
		door.add_child(left_hinge)
		_add_uv_door_panel(left_hinge,
			Vector3(leaf_w * 0.5, leaf_h * 0.5, 0.0),
			Vector3(leaf_w - gap, leaf_h, thick), mat, uv_a, true, "door_panel_white", true)
		var right_hinge := Node3D.new()
		right_hinge.name = "RightHinge"
		right_hinge.position = Vector3(b, floor_y, z_door)
		door.add_child(right_hinge)
		# Leaf extends toward center (−X from east hinge).
		_add_uv_door_panel(right_hinge,
			Vector3(-leaf_w * 0.5, leaf_h * 0.5, 0.0),
			Vector3(leaf_w - gap, leaf_h, thick), mat, uv_b, true, "door_panel_white", true)
		door.setup(left_hinge, right_hinge, left_yaw, right_yaw, is_locked, locked_message)
	else:
		var x_door: float = fixed_x + inset
		_add_uv_door_panel(door,
			Vector3(x_door, floor_y + leaf_h + lintel_h * 0.5, mid),
			Vector3(thick, lintel_h, width), mat, lintel_face, false, "door_panel_white", false)
		var left_hinge := Node3D.new()
		left_hinge.name = "LeftHinge"
		left_hinge.position = Vector3(x_door, floor_y, a)
		door.add_child(left_hinge)
		_add_uv_door_panel(left_hinge,
			Vector3(0.0, leaf_h * 0.5, leaf_w * 0.5),
			Vector3(thick, leaf_h, leaf_w - gap), mat, uv_a, false, "door_panel_white", true)
		var right_hinge := Node3D.new()
		right_hinge.name = "RightHinge"
		right_hinge.position = Vector3(x_door, floor_y, b)
		door.add_child(right_hinge)
		_add_uv_door_panel(right_hinge,
			Vector3(0.0, leaf_h * 0.5, -leaf_w * 0.5),
			Vector3(thick, leaf_h, leaf_w - gap), mat, uv_b, false, "door_panel_white", true)
		door.setup(left_hinge, right_hinge, left_yaw, right_yaw, is_locked, locked_message)

func _build_wood_entrance_door(parent: Node3D, side: String, horizontal: bool, a: float, b: float,
		floor_y: float, door_h: float, fixed_x: float, fixed_z: float,
		is_locked: bool = false, locked_message: String = "It's locked.") -> void:
	## Grand street entrance — textured dark wood leaves; both open.
	var mat := _get_material("door_wood")
	var width: float = b - a
	var leaf_w: float = width * 0.5
	var mid: float = (a + b) * 0.5
	var thick: float = entrance_door_thickness
	var inset: float = wall_thickness * 0.35
	var gap := 0.03
	var left_uv := Rect2(0.0, 0.08, 0.5, 0.92)
	var right_uv := Rect2(0.5, 0.08, 0.5, 0.92)
	var uv_a := left_uv
	var uv_b := right_uv
	if side == "south" or side == "east":
		uv_a = _flip_uv_rect_h(right_uv)
		uv_b = _flip_uv_rect_h(left_uv)

	var door := Node3D.new()
	door.set_script(DOOR_SCRIPT)
	door.name = "EntranceDoor"
	parent.add_child(door)

	var left_yaw: float = deg_to_rad(95.0)
	var right_yaw: float = deg_to_rad(-95.0)
	match side:
		"south", "east":
			left_yaw = deg_to_rad(95.0)
			right_yaw = deg_to_rad(-95.0)
		"north", "west":
			left_yaw = deg_to_rad(-95.0)
			right_yaw = deg_to_rad(95.0)

	if horizontal:
		var z_door: float = fixed_z + inset
		var left_hinge := Node3D.new()
		left_hinge.name = "LeftHinge"
		left_hinge.position = Vector3(a, floor_y, z_door)
		door.add_child(left_hinge)
		_add_uv_door_panel(left_hinge, Vector3(leaf_w * 0.5, door_h * 0.5, 0.0),
			Vector3(leaf_w - gap, door_h, thick), mat, uv_a, true, "door_wood", true)
		var right_hinge := Node3D.new()
		right_hinge.name = "RightHinge"
		right_hinge.position = Vector3(b, floor_y, z_door)
		door.add_child(right_hinge)
		_add_uv_door_panel(right_hinge, Vector3(-leaf_w * 0.5, door_h * 0.5, 0.0),
			Vector3(leaf_w - gap, door_h, thick), mat, uv_b, true, "door_wood", true)
		door.setup(left_hinge, right_hinge, left_yaw, right_yaw, is_locked, locked_message)
	else:
		var x_door: float = fixed_x + inset
		var left_hinge := Node3D.new()
		left_hinge.name = "LeftHinge"
		left_hinge.position = Vector3(x_door, floor_y, a)
		door.add_child(left_hinge)
		_add_uv_door_panel(left_hinge, Vector3(0.0, door_h * 0.5, leaf_w * 0.5),
			Vector3(thick, door_h, leaf_w - gap), mat, uv_a, false, "door_wood", true)
		var right_hinge := Node3D.new()
		right_hinge.name = "RightHinge"
		right_hinge.position = Vector3(x_door, floor_y, b)
		door.add_child(right_hinge)
		_add_uv_door_panel(right_hinge, Vector3(0.0, door_h * 0.5, -leaf_w * 0.5),
			Vector3(thick, door_h, leaf_w - gap), mat, uv_b, false, "door_wood", true)
		door.setup(left_hinge, right_hinge, left_yaw, right_yaw, is_locked, locked_message)

func _add_door_leaf_box(parent: Node3D, center: Vector3, size: Vector3, mat: Material,
		material_id: String) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = mat
	mesh_instance.position = center
	parent.add_child(mesh_instance)
	var body := StaticBody3D.new()
	body.position = center
	body.set_meta("material_id", material_id)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	parent.add_child(body)

func _flip_uv_rect_h(uv: Rect2) -> Rect2:
	## Horizontal flip within an atlas rect (negative width is fine for SurfaceTool UVs).
	return Rect2(uv.position.x + uv.size.x, uv.position.y, -uv.size.x, uv.size.y)


func _add_uv_door_panel(parent: Node3D, center: Vector3, size: Vector3, mat: Material,
		uv: Rect2, span_x: bool, material_id: String, collide: bool) -> void:
	## Thin door panel with a texture atlas rect on both faces.
	## span_x: true = leaf spans X (north/south wall); false = spans Z (east/west wall).
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var u0 := uv.position.x
	var v0 := uv.position.y
	var u1 := uv.position.x + uv.size.x
	var v1 := uv.position.y + uv.size.y

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	if span_x:
		# +Z face (viewed looking −Z): u increases with +X
		_st_uv_quad(st,
			Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
			Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))
		# −Z face (viewed looking +Z): mirror U so panels/handle read correctly
		_st_uv_quad(st,
			Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz),
			Vector2(u1, v1), Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0))
	else:
		# +X face (viewed looking −X)
		_st_uv_quad(st,
			Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz),
			Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))
		# −X face (viewed looking +X): mirror U
		_st_uv_quad(st,
			Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz),
			Vector2(u1, v1), Vector2(u0, v1), Vector2(u0, v0), Vector2(u1, v0))

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)

	if collide:
		var body := StaticBody3D.new()
		body.position = center
		body.set_meta("material_id", material_id)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		parent.add_child(body)

func _st_uv_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2) -> void:
	st.set_uv(uva); st.add_vertex(a)
	st.set_uv(uvb); st.add_vertex(b)
	st.set_uv(uvc); st.add_vertex(c)
	st.set_uv(uva); st.add_vertex(a)
	st.set_uv(uvc); st.add_vertex(c)
	st.set_uv(uvd); st.add_vertex(d)

func _add_wall_segment(parent: Node3D, horizontal: bool, a: float, b: float, center_y: float,
		fixed_x: float, fixed_z: float, height: float, mat: Material, material_id: String,
		collide: bool = true, thickness: float = -1.0) -> void:
	var mid: float = (a + b) * 0.5
	var span: float = b - a
	var thick: float = wall_thickness if thickness < 0.0 else thickness
	if material_id == "corridor" and height > 1.0:
		mat = _material_with_world_uv("corridor", Vector2(span, height), 4.2)
	elif (material_id == "generic_room" or _is_apartment_room(material_id)) and height > 1.0:
		# Large UV tiles so the fine plaster grain stays almost smooth.
		mat = _material_with_world_uv(material_id, Vector2(span, height), 5.5)
	elif material_id == "stairs" and height > 1.0:
		mat = _material_with_world_uv("stairs", Vector2(span, height), 4.0)
	elif material_id == "exterior" and height > 1.0:
		mat = _material_with_world_uv("exterior", Vector2(span, height), 4.5)
	# Entrance hall: two-tone walls (beige dado + off-white upper).
	if material_id == "entrance_hall" and height > 2.2:
		var bottom_y: float = center_y - height * 0.5
		var dado_h: float = minf(entrance_dado_height, height * 0.45)
		var upper_h: float = height - dado_h
		var mat_dado := _material_with_world_uv("entrance_dado", Vector2(span, dado_h), 4.0)
		var mat_upper := _material_with_world_uv("entrance_hall", Vector2(span, upper_h), 4.5)
		if horizontal:
			_add_box(parent, Vector3(mid, bottom_y + dado_h * 0.5, fixed_z),
				Vector3(span, dado_h, thick), mat_dado, collide, "entrance_hall")
			_add_box(parent, Vector3(mid, bottom_y + dado_h + upper_h * 0.5, fixed_z),
				Vector3(span, upper_h, thick), mat_upper, collide, "entrance_hall")
		else:
			_add_box(parent, Vector3(fixed_x, bottom_y + dado_h * 0.5, mid),
				Vector3(thick, dado_h, span), mat_dado, collide, "entrance_hall")
			_add_box(parent, Vector3(fixed_x, bottom_y + dado_h + upper_h * 0.5, mid),
				Vector3(thick, upper_h, span), mat_upper, collide, "entrance_hall")
		return
	if horizontal:
		_add_box(parent, Vector3(mid, center_y, fixed_z),
			Vector3(span, height, thick), mat, collide, material_id)
	else:
		_add_box(parent, Vector3(fixed_x, center_y, mid),
			Vector3(thick, height, span), mat, collide, material_id)

func _add_courtyard_wall_plinth(parent: Node3D, side: String, x: float, z: float, w: float, d: float,
		deck_y: float, ground_y: float, openings: Array, span: Vector2) -> void:
	## Exterior skirt from sunken deck up to ground-floor wall line (gaps at doors).
	var h: float = ground_y - deck_y
	if h < 0.05:
		return
	var axis0: float = span.x
	var axis1: float = span.y
	var holes: Array = []
	for op in openings:
		var ot: String = str(op.get("type", ""))
		# Doors sit on the ground-floor sill (the plinth top) and are reached by
		# steps, so the plinth stays solid under them — cutting it left a see-through
		# slot under the building. Only walk-through bays need a gap.
		if ot == "open" or ot == "grate":
			holes.append(Vector2(float(op["along0"]), float(op["along1"])))
	var segs: Array = _subtract_spans(Vector2(axis0, axis1), holes)
	var cy: float = deck_y + h * 0.5
	for seg_v in segs:
		var seg: Vector2 = seg_v
		if seg.y - seg.x < 0.05:
			continue
		var mid: float = (seg.x + seg.y) * 0.5
		var span_len: float = seg.y - seg.x
		var mat := _material_with_world_uv("exterior", Vector2(span_len, h), 3.5)
		match side:
			"north":
				_add_box(parent, Vector3(mid, cy, z),
					Vector3(span_len, h, wall_thickness), mat, true, "exterior")
			"south":
				_add_box(parent, Vector3(mid, cy, z + d),
					Vector3(span_len, h, wall_thickness), mat, true, "exterior")
			"west":
				_add_box(parent, Vector3(x, cy, mid),
					Vector3(wall_thickness, h, span_len), mat, true, "exterior")
			"east":
				_add_box(parent, Vector3(x + w, cy, mid),
					Vector3(wall_thickness, h, span_len), mat, true, "exterior")


func _build_courtyard_fence(parent: Node3D, side: String, x: float, z: float, w: float, d: float,
		floor_y: float, span: Vector2) -> void:
	## Short iron grate fence on courtyard outer edges (not full-height walls).
	var axis0: float = span.x
	var axis1: float = span.y
	if axis1 - axis0 < 0.05:
		return
	var horizontal: bool = side == "north" or side == "south"
	var fixed_x: float = 0.0
	var fixed_z: float = 0.0
	match side:
		"north":
			fixed_z = z
		"south":
			fixed_z = z + d
		"west":
			fixed_x = x
		"east":
			fixed_x = x + w
		_:
			return
	_build_grate_fence(parent, horizontal, axis0, axis1, floor_y, courtyard_fence_height,
		fixed_x, fixed_z)

func _build_grate_fence(parent: Node3D, horizontal: bool, axis0: float, axis1: float,
		floor_y: float, fence_h: float, fixed_x: float, fixed_z: float) -> void:
	var mat := _get_material("grate")
	var bar_t: float = grate_bar_thickness
	var spacing: float = maxf(grate_bar_spacing, bar_t * 2.0)
	var depth: float = maxf(wall_thickness * 0.55, 0.08)
	_add_collision_panel(parent, horizontal, axis0, axis1, floor_y, fence_h, fixed_x, fixed_z)
	_add_grate_bars_vertical(parent, horizontal, axis0, axis1, floor_y, fence_h,
		fixed_x, fixed_z, bar_t, spacing, depth, mat)
	for ry in [floor_y + 0.08, floor_y + fence_h * 0.5, floor_y + fence_h - 0.06]:
		_add_grate_rail(parent, horizontal, axis0, axis1, ry, fixed_x, fixed_z, bar_t, depth, mat)
	# End posts
	_add_grate_post(parent, horizontal, axis0 + bar_t * 0.8, floor_y, fence_h,
		fixed_x, fixed_z, bar_t * 1.8, depth * 1.2, mat)
	_add_grate_post(parent, horizontal, axis1 - bar_t * 0.8, floor_y, fence_h,
		fixed_x, fixed_z, bar_t * 1.8, depth * 1.2, mat)

func _build_grate_partition(parent: Node3D, horizontal: bool, axis0: float, axis1: float,
		floor_y: float, wall_h: float, fixed_x: float, fixed_z: float,
		door0: float, door1: float) -> void:
	## Old tenement stairwell mříž: vertical iron bars + rails, one door leaf open.
	var mat := _get_material("grate")
	var bar_t: float = grate_bar_thickness
	var spacing: float = maxf(grate_bar_spacing, bar_t * 2.0)
	var door_h: float = minf(door_height, wall_h - 0.15)
	var depth: float = maxf(wall_thickness * 0.55, 0.08)

	# Collision panels (invisible) — bars alone are too easy to squeeze through.
	_add_collision_panel(parent, horizontal, axis0, door0, floor_y, wall_h, fixed_x, fixed_z)
	_add_collision_panel(parent, horizontal, door1, axis1, floor_y, wall_h, fixed_x, fixed_z)
	if wall_h - door_h > 0.05:
		_add_collision_panel(parent, horizontal, door0, door1, floor_y + door_h, wall_h - door_h,
			fixed_x, fixed_z)

	_add_grate_bars_vertical(parent, horizontal, axis0, door0, floor_y, wall_h,
		fixed_x, fixed_z, bar_t, spacing, depth, mat)
	_add_grate_bars_vertical(parent, horizontal, door1, axis1, floor_y, wall_h,
		fixed_x, fixed_z, bar_t, spacing, depth, mat)
	if wall_h - door_h > 0.08:
		_add_grate_bars_vertical(parent, horizontal, door0, door1, floor_y + door_h, wall_h - door_h,
			fixed_x, fixed_z, bar_t, spacing, depth, mat)

	var rail_ys: Array = [floor_y + 0.12, floor_y + door_h * 0.5, floor_y + door_h - 0.08]
	if wall_h - door_h > 0.25:
		rail_ys.append(floor_y + door_h + (wall_h - door_h) * 0.5)
	rail_ys.append(floor_y + wall_h - 0.1)
	for ry_v in rail_ys:
		var ry: float = float(ry_v)
		if ry < floor_y or ry > floor_y + wall_h:
			continue
		if door0 - axis0 > 0.08:
			_add_grate_rail(parent, horizontal, axis0, door0, ry, fixed_x, fixed_z, bar_t, depth, mat)
		if axis1 - door1 > 0.08:
			_add_grate_rail(parent, horizontal, door1, axis1, ry, fixed_x, fixed_z, bar_t, depth, mat)
		if ry >= floor_y + door_h - 0.01:
			_add_grate_rail(parent, horizontal, door0, door1, ry, fixed_x, fixed_z, bar_t, depth, mat)

	# Door frame posts (taller boxes along the opening edges)
	_add_grate_post(parent, horizontal, door0 + bar_t * 0.8, floor_y, door_h,
		fixed_x, fixed_z, bar_t * 1.6, depth * 1.15, mat)
	_add_grate_post(parent, horizontal, door1 - bar_t * 0.8, floor_y, door_h,
		fixed_x, fixed_z, bar_t * 1.6, depth * 1.15, mat)

func _add_collision_panel(parent: Node3D, horizontal: bool, a: float, b: float,
		y0: float, height: float, fixed_x: float, fixed_z: float) -> void:
	if b - a < 0.05 or height < 0.05:
		return
	var body := StaticBody3D.new()
	body.set_meta("material_id", "grate")
	body.position = Vector3(
		(a + b) * 0.5 if horizontal else fixed_x,
		y0 + height * 0.5,
		fixed_z if horizontal else (a + b) * 0.5
	)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	if horizontal:
		box.size = Vector3(b - a, height, wall_thickness)
	else:
		box.size = Vector3(wall_thickness, height, b - a)
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)

func _add_grate_bars_vertical(parent: Node3D, horizontal: bool, a: float, b: float,
		y0: float, height: float, fixed_x: float, fixed_z: float,
		bar_t: float, spacing: float, depth: float, mat: Material) -> void:
	if b - a < bar_t or height < 0.05:
		return
	var cursor: float = a + bar_t * 0.5
	while cursor <= b - bar_t * 0.5 + 0.001:
		_add_grate_post(parent, horizontal, cursor, y0, height, fixed_x, fixed_z, bar_t, depth, mat)
		cursor += spacing

func _add_grate_rail(parent: Node3D, horizontal: bool, a: float, b: float, y: float,
		fixed_x: float, fixed_z: float, bar_t: float, depth: float, mat: Material) -> void:
	if b - a < 0.05:
		return
	if horizontal:
		_add_box(parent, Vector3((a + b) * 0.5, y, fixed_z),
			Vector3(b - a, bar_t, depth), mat, false, "grate")
	else:
		_add_box(parent, Vector3(fixed_x, y, (a + b) * 0.5),
			Vector3(depth, bar_t, b - a), mat, false, "grate")

func _add_grate_post(parent: Node3D, horizontal: bool, along: float, y0: float, height: float,
		fixed_x: float, fixed_z: float, bar_t: float, depth: float, mat: Material) -> void:
	if height < 0.05:
		return
	if horizontal:
		_add_box(parent, Vector3(along, y0 + height * 0.5, fixed_z),
			Vector3(bar_t, height, depth), mat, false, "grate")
	else:
		_add_box(parent, Vector3(fixed_x, y0 + height * 0.5, along),
			Vector3(depth, height, bar_t), mat, false, "grate")

func _seal_stairwell_ceiling(parent: Node3D, x: float, z: float, w: float, d: float,
		ceiling_y: float) -> void:
	## Close the top-floor stair well: ceiling uses the same plaster as the walls.
	var mat := _material_with_world_uv("stairs", Vector2(w, d), 4.0)
	if mat is ShaderMaterial:
		(mat as ShaderMaterial).render_priority = 2
	_add_box(parent,
		Vector3(x + w * 0.5, ceiling_y - 0.06, z + d * 0.5),
		Vector3(w, 0.14, d), mat, true, "stairs")


func _build_world_skybox() -> void:
	## Neighboring Arbesova / V Botanice massing as black primitives + star sky elsewhere.
	_build_surrounding_city()


func _build_surrounding_city() -> void:
	## The real neighbourhood: low-poly Arbesovo náměstí, Štefánikova, Preslova and
	## the inner block with SSPŠ, extruded from OpenStreetMap (see OsmCity /
	## tools/gen_osm_city.py). The playable house is slotted into the row on the
	## south side of the square; neighbours are clipped around it.
	var parent := Node3D.new()
	parent.name = "SurroundingCity"
	add_child(parent)
	_tag_exterior_lit = true

	# Ground slab first (SetDressing turns it into wet asphalt with snow).
	var lowest: float = maxf(courtyard_drop, entrance_drop)
	var ground_thick: float = 0.25
	var gy: float = -(lowest + 1.2)
	var foot_y: float = gy + ground_thick * 0.5
	var gmat := _make_silhouette_ground_material()
	var hole := _basement_bounds().grow(0.6) if _has_basement else Rect2()
	if hole.has_area():
		# The street sits ~2.8 m down, right through the cellar: leave the
		# house's footprint out of the slab (four slabs around the hole).
		var x0 := -260.0
		var z0 := -240.0
		var x1 := 300.0
		var z1 := 320.0
		_sil_ground_slab(parent, gmat, x0, z0, x1 - x0, hole.position.y - z0, gy, ground_thick)
		_sil_ground_slab(parent, gmat, x0, hole.end.y, x1 - x0, z1 - hole.end.y, gy, ground_thick)
		_sil_ground_slab(parent, gmat, x0, hole.position.y, hole.position.x - x0, hole.size.y, gy, ground_thick)
		_sil_ground_slab(parent, gmat, hole.end.x, hole.position.y, x1 - hole.end.x, hole.size.y, gy, ground_thick)
	else:
		_sil_ground_slab(parent, gmat, -260.0, -240.0, 560.0, 560.0, gy, ground_thick)

	var city := OsmCity.build(parent, foot_y, {
		"centre": Vector3(13.0, 0.0, 22.0),
		"layers": LAYER_EXTERIOR,
		"lit_ratio": 0.13,
	})
	for c in city.get_children():
		c.set_meta("no_batch", true)
	# Inner block (vnitroblok) behind the yard: snowy ground at the courtyard
	# deck level instead of a 2 m pit down to the street slab.
	var deck_top: float = -courtyard_drop - 0.03
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color(0.52, 0.55, 0.62)
	snow.roughness = 0.92
	var odata := OsmCity.data()
	var ring := PackedVector2Array()
	for q in odata.get("block", []):
		ring.append(Vector2(float(q[0]), float(q[1])))
	# Only the strip beside the house is this high: the school's court, the lane
	# and the neighbours' gardens lie lower (BackYards, SchoolCourt).
	var kept := Geometry2D.intersect_polygons(ring, BackYards.HIGH_GROUND)
	if not kept.is_empty():
		ring = kept[0]
	if ring.size() >= 3:
		var tri := Geometry2D.triangulate_polygon(ring)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in tri:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(ring[t].x, deck_top, ring[t].y))
		# Skirt down to the street slab so the edge isn't a floating sheet.
		# Not under the house: there it would hang in the cellar like a sheet.
		var edges: Array[PackedVector2Array] = []
		var h := hole.grow(-0.5)
		var house := PackedVector2Array([h.position, Vector2(h.end.x, h.position.y), h.end, Vector2(h.position.x, h.end.y)])
		for k in ring.size():
			var edge := PackedVector2Array([ring[k], ring[(k + 1) % ring.size()]])
			edges.append_array(Geometry2D.clip_polyline_with_polygon(edge, house) if hole.has_area() else [edge])
		for e in edges:
			var a := e[0]
			var b := e[1]
			for v in [Vector3(a.x, deck_top, a.y), Vector3(b.x, deck_top, b.y), Vector3(b.x, foot_y, b.y),
					Vector3(a.x, deck_top, a.y), Vector3(b.x, foot_y, b.y), Vector3(a.x, foot_y, a.y)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		var ground := MeshInstance3D.new()
		ground.name = "Vnitroblok"
		ground.mesh = st.commit()
		snow.cull_mode = BaseMaterial3D.CULL_DISABLED
		ground.material_override = snow
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.set_meta("no_batch", true)
		ground.set_meta("exterior_lit", true)
		parent.add_child(ground)
	# Footings of the wings that stand on it: their floor is a yard-drop higher.
	for f in [["west", 9.23, 0.0, 16.77, 17.03, Vector2(0.0, 17.03)], ["north", 9.23, 0.0, 16.77, 17.03, Vector2(9.23, 26.0)],
			["east", 9.23, 0.0, 16.77, 17.03, Vector2(0.0, 23.92)], ["north", 0.0, 18.59, 6.37, 5.33, Vector2(0.0, 6.37)]]:
		_add_courtyard_wall_plinth(parent, f[0], f[1], f[2], f[3], f[4], deck_top, 0.0, [], f[5])
	# The moon's shadow map only holds the outer shell (Atmosphere): a lid under
	# the roof closes the gaps the indoor ceilings used to.
	for r: Rect2 in [Rect2(0.1, 24.0, 25.8, 22.7), Rect2(18.3, 0.1, 7.6, 23.9)]:
		var lid := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(r.size.x, 0.1, r.size.y)
		lid.mesh = box
		lid.position = Vector3(r.get_center().x, 4.0 * floor_height - 0.1, r.get_center().y)
		lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		lid.name = "MoonLid"
		lid.set_meta("no_batch", true)
		lid.set_meta("exterior_lit", true)
		parent.add_child(lid)
	OsmCity.sprite_trees(parent, foot_y + SchoolCourt.LEVEL, SchoolCourt.trees(), LAYER_EXTERIOR)
	_build_front_steps(parent, foot_y)
	StreetFacade.wall_base = _get_material("exterior") as ShaderMaterial
	StreetFacade.build(parent, _street_windows, floor_height, foot_y, -entrance_drop,
		entrance_door_width, entrance_door_height, _make_copper_material())
	ArbesStreets.build(parent, foot_y, LAYER_EXTERIOR)

	_tag_exterior_lit = false
	_apply_visual_layer(parent, LAYER_EXTERIOR)
	for lid in parent.find_children("MoonLid*", "MeshInstance3D", false, false):
		(lid as MeshInstance3D).layers = Atmosphere.LAYER_LID


func _build_front_steps(parent: Node3D, street_y: float) -> void:
	## The street door sits entrance_drop below the ground floor but still above
	## the street slab: a stone landing + steps down to the pavement, a granite
	## plinth closing the gap under the facade. (The street itself, walkable up
	## to the school, is ArbesStreets.)
	var door_x: float = 13.585          # centre of the entrance room's south wall
	var front: float = 46.8
	var top: float = -entrance_drop
	var step_mat := _get_material("street_step")
	var plinth := _get_material("plinth")
	var w: float = entrance_door_width + 0.9

	# Plinth: full height beside the entrance, below the door sill in the middle.
	var pz: float = front + 0.06
	_add_box(parent, Vector3(5.525, (street_y + 0.02) * 0.5, pz),
		Vector3(11.05, 0.02 - street_y, 0.36), plinth, true, "street")
	_add_box(parent, Vector3(21.06, (street_y + 0.02) * 0.5, pz),
		Vector3(9.88, 0.02 - street_y, 0.36), plinth, true, "street")
	_add_box(parent, Vector3(13.585, (street_y + top) * 0.5, pz),
		Vector3(5.07, top - street_y, 0.36), plinth, true, "street")

	# Landing at sill height, then equal risers down to the pavement.
	var landing: float = 0.62
	var z0: float = front + 0.24
	_add_box(parent, Vector3(door_x, (street_y + top) * 0.5, z0 + landing * 0.5),
		Vector3(w, top - street_y, landing), step_mat, true, "street")
	var n: int = maxi(1, int(ceil((top - street_y) / 0.18)))
	var rise: float = (top - street_y) / float(n + 1)
	var tread: float = 0.32
	for k in n:
		var y_top: float = top - rise * float(k + 1)
		var zc: float = z0 + landing + tread * (float(k) + 0.5)
		_add_box(parent, Vector3(door_x, (street_y + y_top) * 0.5, zc),
			Vector3(w - 0.04 * float(k + 1), y_top - street_y, tread), step_mat, true, "street")


func _make_silhouette_building_material() -> Material:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.0, 0.0, 0.0)
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.disable_fog = true
	mat.render_priority = -2
	return mat


func _make_silhouette_ground_material() -> Material:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.0, 0.0, 0.0)
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.disable_fog = true
	mat.render_priority = -3
	return mat


func _basement_bounds() -> Rect2:
	var data = JSON.parse_string(FileAccess.get_file_as_string(basement_file))
	if not (data is Dictionary):
		return Rect2()
	var r := Rect2()
	for room in data.get("rooms", []):
		var rr := Rect2(float(room["x"]), float(room["z"]), float(room["width"]), float(room["depth"]))
		r = rr if not r.has_area() else r.merge(rr)
	return r


func _sil_ground_slab(parent: Node3D, mat: Material, x: float, z: float, w: float, d: float,
		y: float, thick: float) -> void:
	if w <= 0.5 or d <= 0.5:
		return
	_add_box(parent,
		Vector3(x + w * 0.5, y, z + d * 0.5),
		Vector3(w, thick, d), mat, false, "")


func _sil_box(parent: Node3D, mat: Material, x: float, z: float, w: float, d: float, h: float,
		foot_y: float = -0.5) -> void:
	## Axis-aligned black massing sitting on foot_y (no collision — backdrop only).
	_add_box(parent,
		Vector3(x + w * 0.5, foot_y + h * 0.5, z + d * 0.5),
		Vector3(w, h, d), mat, false, "")


func _sil_roof_ridge(parent: Node3D, mat: Material, x: float, z: float, w: float, d: float,
		body_h: float, rise: float, foot_y: float = -0.5) -> void:
	## Simple pitched-roof volume as a thinner box on top (silhouette only).
	var rw: float = w * 0.92
	var rd: float = d * 0.55
	_add_box(parent,
		Vector3(x + w * 0.5, foot_y + body_h + rise * 0.5, z + d * 0.5),
		Vector3(rw, rise, rd), mat, false, "")


func _sil_cylinder(parent: Node3D, mat: Material, center: Vector3, radius: float, height: float) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("exterior_lit", true)
	parent.add_child(mi)


func _sil_spire(parent: Node3D, mat: Material, base: Vector3, radius: float, height: float) -> void:
	var mi := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = radius
	cone.height = height
	cone.radial_segments = 8
	mi.mesh = cone
	mi.material_override = mat
	mi.position = Vector3(base.x, base.y + height * 0.5, base.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("exterior_lit", true)
	parent.add_child(mi)


func _build_rooftops(top_inhabited_floor: int = 3) -> void:
	## Main roofs sit on the top inhabited storey (floor 3). Floor 4 is stair-only,
	## so it gets a small cap; never roof the courtyard void.
	var parent := Node3D.new()
	parent.name = "Rooftops"
	add_child(parent)
	_tag_exterior_lit = true
	var y_eave: float = float(top_inhabited_floor + 1) * floor_height
	var y_stair_cap: float = float(floor_files.size()) * floor_height
	var slate := _make_slate_roof_material()
	var rise := 1.25

	# Courtyard light-well (keep clear).
	var yard := Rect2(6.37, 17.03, 14.43, 6.89)

	# Stair attic footprint (floor 4) — leave a hole in the main roof here.
	var stair_x := 11.05
	var stair_z := 23.92
	var stair_w := 5.07
	var stair_d := 8.71

	# Main mass only — footprints stay outside the yard.
	# North-east wing (ends at courtyard north edge).
	_add_shallow_pitch_roof(parent, 16.12, 0.0, 9.88, 17.03, y_eave, rise, true, slate)
	# East strip (starts at courtyard east edge).
	_add_shallow_pitch_roof(parent, 20.8, 7.54, 5.2, yard.position.y + yard.size.y - 7.54,
		y_eave, rise, false, slate)
	# East strip continuation south of yard (wcs / corridor).
	_add_shallow_pitch_roof(parent, 20.8, 23.92, 5.2, 8.71, y_eave, rise, false, slate)
	# South of courtyard: room_10 and room_1 only — stair box sticks up through the gap.
	_add_shallow_pitch_roof(parent, 6.37, 23.92, 4.68, 8.71, y_eave, rise, true, slate)
	_add_shallow_pitch_roof(parent, 16.12, 23.92, 4.68, 8.71, y_eave, rise, true, slate)
	# Street block: the copper mansard storey (floor 4) stands on it; its roof
	# and the pavilion over the půda are built by _build_mansard_roofs.
	_build_mansard_roofs(parent, y_eave, y_stair_cap)

	# Low cap over the stair box (it rises through the mansard's back).
	_add_shallow_pitch_roof(parent, stair_x, stair_z, stair_w, stair_d, y_stair_cap, rise * 0.7,
		true, slate)

	_build_gutters_and_drains(parent, y_eave)

	# Ground-only mmjvertex + thinkhome wing — dark red flat roof (no upper storeys).
	_add_flat_roof_pad(parent, 9.23, 0.0, 6.76, 17.03, floor_height, _make_red_roof_material())
	_tag_exterior_lit = false
	_apply_visual_layer(parent, LAYER_EXTERIOR)


func _make_copper_material() -> ShaderMaterial:
	var mat := _get_material("roof").duplicate() as ShaderMaterial
	mat.set_shader_parameter("albedo_color", Color(0.4, 0.6, 0.53))
	mat.set_shader_parameter("use_texture", 0.0)
	return mat


## The Arbes roof over the street wing, as it stands on the square: a cornice
## at the eaves, the copper mansard storey (floor 4's outer walls), a low copper
## hip roof over it, and over the půda a steep pavilion roof whose flat top is a
## small railed deck with the lantern turret (onion cap and spike) in the middle.
func _build_mansard_roofs(parent: Node3D, y_eave: float, y_top: float) -> void:
	var copper := _make_copper_material()
	var cream := _get_material("exterior")
	var wing := Rect2(0.0, 32.63, 26.0, 14.17)
	# Cornice where the stucco ends and the copper begins (street + side faces).
	_add_box(parent, Vector3(wing.get_center().x, y_eave + 0.12, wing.end.y + 0.12),
		Vector3(wing.size.x + 0.5, 0.36, 0.5), cream, false)
	_add_box(parent, Vector3(-0.12, y_eave + 0.12, wing.get_center().y),
		Vector3(0.5, 0.36, wing.size.y), cream, false)
	_add_box(parent, Vector3(wing.end.x + 0.12, y_eave + 0.12, wing.get_center().y),
		Vector3(0.5, 0.36, wing.size.y), cream, false)
	# Low copper roofs over the mansard either side of the pavilion, and over the corridor strip.
	var a := ATTIC_RECT
	_add_shallow_pitch_roof(parent, wing.position.x, wing.position.y, a.position.x - wing.position.x,
		wing.size.y, y_top, 1.1, false, copper)
	_add_shallow_pitch_roof(parent, a.end.x, wing.position.y, wing.end.x - a.end.x,
		wing.size.y, y_top, 1.1, false, copper)
	_add_shallow_pitch_roof(parent, a.position.x, wing.position.y, a.size.x,
		a.position.y - wing.position.y, y_top, 0.6, true, copper)
	# Pavilion: steep copper faces from the storey top up to the deck.
	var c := a.get_center()
	var h := PAVILION_TOP * 0.5
	var y_deck := y_top + PAVILION_RISE
	var lo := [Vector3(a.position.x, y_top, a.position.y), Vector3(a.end.x, y_top, a.position.y),
		Vector3(a.end.x, y_top, a.end.y), Vector3(a.position.x, y_top, a.end.y)]
	var hi := [Vector3(c.x - h, y_deck, c.y - h), Vector3(c.x + h, y_deck, c.y - h),
		Vector3(c.x + h, y_deck, c.y + h), Vector3(c.x - h, y_deck, c.y + h)]
	parent.add_child(_shell_mesh(lo, hi, copper, false))
	# Deck: walkable top with an iron railing (collision so nobody walks off).
	var iron := _get_material("lantern_metal")
	_add_box(parent, Vector3(c.x, y_deck - 0.06, c.y), Vector3(PAVILION_TOP, 0.12, PAVILION_TOP),
		copper, true, "roof")
	for k in 4:
		var horiz := k < 2
		var off := (h - 0.04) * (1.0 if k % 2 == 0 else -1.0)
		# West and east sides have a gate where a ladder goes down to the walkways.
		var spans: Array = [[-h, h]] if horiz else [[-h, DECK_GATE_Z - 0.45], [DECK_GATE_Z + 0.45, h]]
		for sp in spans:
			var t0: float = sp[0]
			var t1: float = sp[1]
			var mid := (t0 + t1) * 0.5
			var L := t1 - t0
			var pos := Vector3(c.x + mid, y_deck + 0.55, c.y + off) if horiz else Vector3(c.x + off, y_deck + 0.55, c.y + mid)
			var size := Vector3(L, 0.05, 0.05) if horiz else Vector3(0.05, 0.05, L)
			_add_box(parent, pos + Vector3(0, 0.5, 0), size, iron, false)     # top rail
			_add_box(parent, pos + Vector3(0, 0.05, 0), size, iron, false)    # mid rail
			_kit_collider(parent, pos + Vector3(0, 0.1, 0), Vector3(size.x, 1.3, size.z), "roof")
			var nb := maxi(1, int(L / 0.55))
			for n in nb + 1:
				var t := t0 + L * float(n) / float(nb)
				var bp := Vector3(c.x + t, y_deck + 0.53, c.y + off) if horiz else Vector3(c.x + off, y_deck + 0.53, c.y + t)
				_add_box(parent, bp, Vector3(0.04, 1.06, 0.04), iron, false)
		if not horiz:
			# Nobody walks off through the gate: an invisible bar; the ladder's
			# E spot sits just inside it.
			_kit_collider(parent, Vector3(c.x + off, y_deck + 0.65, c.y + DECK_GATE_Z),
				Vector3(0.05, 1.3, 0.9), "roof")
	_build_roof_walkways(parent, y_top, y_deck, iron)
	# Lantern turret in the middle of the deck.
	var dark := _get_material("lantern_metal")
	_sil_cylinder(parent, copper, Vector3(c.x, y_deck + 0.9, c.y), 0.45, 1.8)
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color(1.0, 0.8, 0.5)
	_sil_cylinder(parent, lit, Vector3(c.x, y_deck + 0.95, c.y), 0.38, 1.1)
	_kit_collider(parent, Vector3(c.x, y_deck + 1.0, c.y), Vector3(1.0, 2.0, 1.0), "roof")
	var onion := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6
	sm.height = 1.0
	sm.radial_segments = 12
	sm.rings = 6
	onion.mesh = sm
	onion.material_override = copper
	onion.position = Vector3(c.x, y_deck + 2.2, c.y)
	onion.set_meta("exterior_lit", true)
	parent.add_child(onion)
	_sil_spire(parent, copper, Vector3(c.x, y_deck + 2.6, c.y), 0.22, 1.6)
	_add_sphere(parent, Vector3(c.x, y_deck + 4.25, c.y), 0.1, copper, false)
	# Façade floodlight from the square, so the copper roof and the turret read
	# at night (only lights exterior meshes).
	var flood := SpotLight3D.new()
	flood.position = Vector3(c.x, 6.0, 72.0)
	flood.light_color = Color(0.82, 0.88, 1.0)
	flood.light_energy = 6.0
	flood.spot_range = 60.0
	flood.spot_angle = 14.0
	flood.spot_attenuation = 0.5
	flood.light_cull_mask = LAYER_EXTERIOR
	parent.add_child(flood)
	flood.look_at_from_position(flood.position, Vector3(c.x, y_top + 2.5, a.end.y - 2.0), Vector3.UP)
	# Lantern glow spilling onto the deck's west side (hatch, Mario's corner).
	var glow := OmniLight3D.new()
	glow.name = "DeckGlow"
	glow.light_color = Color(1.0, 0.76, 0.48)
	glow.light_energy = 1.3
	glow.omni_range = 4.2
	glow.shadow_enabled = false
	glow.position = Vector3(c.x - 0.75, y_deck + 1.4, c.y)
	parent.add_child(glow)
	# The roof hatch on the deck (way back down the půda ladder).
	var hatch: Node3D = ROOF_LADDER_SCRIPT.new()
	hatch.name = "RoofHatch"
	parent.add_child(hatch)
	hatch.call("setup", "down", Vector3(c.x - 1.05, y_deck, c.y), _attic_ladder_foot(y_eave),
		_get_material("attic"))


## Narrow walkways on the low copper roofs either side of the pavilion: from a
## ladder down the pavilion's steep face (from the deck gate), across the slope
## to the ridge, then the whole length of the ridge. Boards on short posts, a
## handrail on one side, invisible walls so nobody slides off the copper.
func _build_roof_walkways(parent: Node3D, y_top: float, y_deck: float, iron: Material) -> void:
	var a := ATTIC_RECT
	var c := a.get_center()
	var h := PAVILION_TOP * 0.5
	var wood := _get_material("attic")
	var ridge_y := y_top + 1.1
	var gz := c.y + DECK_GATE_Z
	var wing_z0 := 32.63 + 0.45
	var wing_z1 := 46.8 - 0.45
	for side in [-1.0, 1.0]:
		var edge_x := a.position.x if side < 0 else a.end.x        # pavilion foot
		var ridge_x := 4.8 if side < 0 else 21.8                  # low roof ridge
		var foot := Vector3(edge_x + side * 0.35, y_top + 0.14, gz)
		var top := Vector3(c.x + side * h, y_deck, gz)
		var lad: Node3D = ROOF_LADDER_SCRIPT.new()
		lad.name = "RoofSlopeLadder%s" % ("W" if side < 0 else "E")
		parent.add_child(lad)
		lad.call("setup", "slope", top, foot, wood, Vector3(-side, 0, 0))
		# Across the slope, up to the ridge (the gap at the ridge end joins the ridge walk).
		var cross_a := Vector3(edge_x + side * 0.1, y_top + 0.1, gz)
		var cross_b := Vector3(ridge_x - side * 0.3, ridge_y + 0.1, gz)
		_walk_segment(parent, cross_a, cross_b, wood, iron, true, true)
		_kit_collider(parent, Vector3(edge_x - side * 0.05, y_top + 0.8, gz), Vector3(0.1, 1.6, 0.8), "roof")
		# Along the ridge, both ends capped; the side facing the pavilion has a gap.
		var r0 := Vector3(ridge_x, ridge_y + 0.1, wing_z0)
		var r1 := Vector3(ridge_x, ridge_y + 0.1, wing_z1)
		_walk_segment(parent, r0, r1, wood, iron, false, false)
		var near: float = ridge_x - side * 0.32
		var far: float = ridge_x + side * 0.32
		_kit_collider(parent, Vector3(far, ridge_y + 0.75, (wing_z0 + wing_z1) * 0.5),
			Vector3(0.06, 1.3, wing_z1 - wing_z0), "roof")
		_kit_collider(parent, Vector3(near, ridge_y + 0.75, (wing_z0 + gz - 0.4) * 0.5),
			Vector3(0.06, 1.3, gz - 0.4 - wing_z0), "roof")
		_kit_collider(parent, Vector3(near, ridge_y + 0.75, (gz + 0.4 + wing_z1) * 0.5),
			Vector3(0.06, 1.3, wing_z1 - gz - 0.4), "roof")
		for zc in [wing_z0 - 0.05, wing_z1 + 0.05]:
			_kit_collider(parent, Vector3(ridge_x, ridge_y + 0.75, zc), Vector3(0.7, 1.3, 0.06), "roof")
		# Handrail on the outer side of the ridge walk.
		var n := int((wing_z1 - wing_z0) / 1.2)
		for i in n + 1:
			var z := lerpf(wing_z0, wing_z1, float(i) / float(n))
			_add_box(parent, Vector3(far, ridge_y + 0.62, z), Vector3(0.04, 0.95, 0.04), iron, false)
		_add_box(parent, Vector3(far, ridge_y + 1.1, (wing_z0 + wing_z1) * 0.5),
			Vector3(0.05, 0.05, wing_z1 - wing_z0), iron, false)


## One walkway run a→b: planks on two stringers with posts down to the roof,
## a collider following the slope, and (optionally) invisible side walls and a
## handrail on the north side.
func _walk_segment(parent: Node3D, a: Vector3, b: Vector3, wood: Material, iron: Material,
		walls: bool, rail: bool) -> void:
	var L := a.distance_to(b)
	var dir := (b - a) / L
	var basis := Basis.looking_at(dir, Vector3.UP)
	var mid := (a + b) * 0.5
	var deck := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.6, 0.05, L)
	deck.mesh = bm
	deck.material_override = wood
	deck.transform = Transform3D(basis, mid)
	parent.add_child(deck)
	var right := basis.x
	for s in [-1.0, 1.0]:
		_beam(parent, a + right * 0.27 * s - Vector3(0, 0.06, 0), b + right * 0.27 * s - Vector3(0, 0.06, 0), 0.05, iron)
	var nposts := int(L / 1.0)
	for i in nposts + 1:
		var p := a.lerp(b, float(i) / float(maxi(nposts, 1)))
		_add_box(parent, p - Vector3(0, 0.12, 0), Vector3(0.05, 0.16, 0.05), iron, false)
	var body := StaticBody3D.new()
	body.set_meta("material_id", "roof")
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.6, 0.1, L)
	cs.shape = bs
	body.add_child(cs)
	body.transform = Transform3D(basis, mid - Vector3(0, 0.03, 0))
	parent.add_child(body)
	if walls:
		for s in [-1.0, 1.0]:
			var wb := StaticBody3D.new()
			var wcs := CollisionShape3D.new()
			var wbs := BoxShape3D.new()
			wbs.size = Vector3(0.06, 1.4, L)
			wcs.shape = wbs
			wb.add_child(wcs)
			wb.transform = Transform3D(basis, mid + right * 0.33 * s + Vector3(0, 0.7, 0))
			parent.add_child(wb)
	if rail:
		var side := right if right.z < 0.0 else -right   # north side
		for i in nposts + 1:
			var p := a.lerp(b, float(i) / float(maxi(nposts, 1))) + side * 0.3
			_add_box(parent, p + Vector3(0, 0.5, 0), Vector3(0.04, 0.95, 0.04), iron, false)
		_beam(parent, a + side * 0.3 + Vector3(0, 0.98, 0), b + side * 0.3 + Vector3(0, 0.98, 0), 0.05, iron)


func _attic_ladder_foot(floor_y: float) -> Vector3:
	var c := ATTIC_RECT.get_center()
	return Vector3(c.x - 1.05, floor_y, c.y + 1.6)


## Půda: the pavilion roof seen from inside — the same pyramid as the copper
## outside, here old boards on rafters, hip rafters, a purlin ring, tie beams
## and a king post; dust in the air, glass-wool batts and rolls, junk, one bare
## bulb, and the long ladder up to the hatch in the deck.
func _build_attic_interior(parent: Node3D, x: float, z: float, w: float, d: float, floor_y: float) -> void:
	var wood := _get_material("attic")
	var beam_mat := wood.duplicate() as ShaderMaterial
	beam_mat.set_shader_parameter("albedo_color", Color(0.36, 0.27, 0.19))
	var y0 := floor_y + floor_height           # wall tops = pavilion base
	var y1 := y0 + PAVILION_RISE               # deck
	var c := Vector2(x + w * 0.5, z + d * 0.5)
	var h := PAVILION_TOP * 0.5
	var ins := 0.08
	var lo := [Vector3(x + ins, y0, z + ins), Vector3(x + w - ins, y0, z + ins),
		Vector3(x + w - ins, y0, z + d - ins), Vector3(x + ins, y0, z + d - ins)]
	var hi := [Vector3(c.x - h + ins, y1 - ins, c.y - h + ins), Vector3(c.x + h - ins, y1 - ins, c.y - h + ins),
		Vector3(c.x + h - ins, y1 - ins, c.y + h - ins), Vector3(c.x - h + ins, y1 - ins, c.y + h - ins)]
	# Board lining (the roof's shape, inside out) and the deck's underside.
	parent.add_child(_shell_mesh(lo, hi, wood, true))
	# Hatch in the deck, over the ladder.
	var foot := _attic_ladder_foot(floor_y)
	var hatch_mat := _get_material("lantern_metal")
	_add_box(parent, Vector3(foot.x, y1 - ins - 0.03, c.y), Vector3(0.85, 0.04, 0.85), hatch_mat, false)
	# Wall plates along the tops of the walls.
	for i in 4:
		var j := (i + 1) % 4
		_beam(parent, lo[i] + Vector3(0, -0.12, 0), lo[j] + Vector3(0, -0.12, 0), 0.22, beam_mat)
	# Hip rafters up the four corners, common rafters on each face.
	for i in 4:
		var j := (i + 1) % 4
		_beam(parent, lo[i], hi[i], 0.2, beam_mat)
		var n := int(lo[i].distance_to(lo[j]) / 0.95)
		for k in range(1, n):
			var t := float(k) / float(n)
			_beam(parent, lo[i].lerp(lo[j], t) + Vector3(0, 0, 0), hi[i].lerp(hi[j], t), 0.12, beam_mat)
		# Purlin ring half way up.
		_beam(parent, lo[i].lerp(hi[i], 0.5), lo[j].lerp(hi[j], 0.5), 0.16, beam_mat)
	# Tie beams across at the wall tops, and the king post to the deck.
	_beam(parent, Vector3(x, y0 - 0.12, c.y), Vector3(x + w, y0 - 0.12, c.y), 0.24, beam_mat)
	_beam(parent, Vector3(c.x, y0 - 0.12, z), Vector3(c.x, y0 - 0.12, z + d), 0.24, beam_mat)
	_beam(parent, Vector3(c.x + 0.6, y0 - 0.12, c.y), Vector3(c.x + 0.6, y1 - 0.1, c.y), 0.22, beam_mat)
	# Two posts holding the tie beam over the room.
	for px in [x + w * 0.28, x + w * 0.72]:
		_beam(parent, Vector3(px, floor_y, c.y), Vector3(px, y0 - 0.24, c.y), 0.2, beam_mat)
		_kit_collider(parent, Vector3(px, floor_y + 2.4, c.y), Vector3(0.2, 4.8, 0.2), "wood")

	# Glass wool: yellow batts piled by the walls, a few rolls, torn bits on the floor.
	var wool := wood.duplicate() as ShaderMaterial
	wool.set_shader_parameter("albedo_color", Color(0.86, 0.72, 0.36))
	wool.set_shader_parameter("use_texture", 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for pile in [Vector2(x + 0.8, z + 1.0), Vector2(x + w - 1.0, z + d - 2.2), Vector2(x + 0.9, z + d - 1.4)]:
		for k in rng.randi_range(3, 5):
			_add_rotated_box(parent, Vector3(pile.x + rng.randf_range(-0.2, 0.2),
				floor_y + 0.07 + 0.13 * k, pile.y + rng.randf_range(-0.2, 0.2)),
				Vector3(1.2, 0.12, 0.6), Vector3(0, rng.randf_range(-25, 25), 0), wool)
		_kit_collider(parent, Vector3(pile.x, floor_y + 0.35, pile.y), Vector3(1.2, 0.7, 0.7), "wood")
	for k in 3:
		var roll := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.28
		cm.bottom_radius = 0.28
		cm.height = 1.2
		cm.radial_segments = 10
		roll.mesh = cm
		roll.material_override = wool
		roll.rotation = Vector3(PI * 0.5, rng.randf_range(-0.6, 0.6), 0)
		roll.position = Vector3(x + w - 0.6, floor_y + 0.28, z + 1.0 + 0.62 * k)
		parent.add_child(roll)
	_kit_collider(parent, Vector3(x + w - 0.6, floor_y + 0.3, z + 1.6), Vector3(1.2, 0.6, 1.9), "wood")
	for k in 9:
		_add_rotated_box(parent, Vector3(x + rng.randf_range(0.5, w - 0.5), floor_y + 0.02,
			z + rng.randf_range(0.6, d - 0.6)), Vector3(rng.randf_range(0.15, 0.4), 0.03,
			rng.randf_range(0.1, 0.3)), Vector3(0, rng.randf_range(0, 180), 0), wool)
	# Junk: crates, an old trunk, a broken chair.
	var crate := beam_mat
	_add_box(parent, Vector3(x + w - 0.8, floor_y + 0.35, z + d * 0.5 + 0.3), Vector3(0.9, 0.7, 0.7), crate, true, "wood")
	_add_rotated_box(parent, Vector3(x + w - 0.85, floor_y + 0.95, z + d * 0.5 + 0.25), Vector3(0.6, 0.5, 0.5),
		Vector3(0, 14, 0), crate)
	var trunk := wood.duplicate() as ShaderMaterial
	trunk.set_shader_parameter("albedo_color", Color(0.22, 0.17, 0.14))
	_add_box(parent, Vector3(x + 1.0, floor_y + 0.3, z + d * 0.5 - 0.4), Vector3(0.6, 0.6, 1.1), trunk, true, "wood")
	_add_rotated_box(parent, Vector3(x + 2.2, floor_y + 0.25, z + 1.4), Vector3(0.45, 0.06, 0.45),
		Vector3(0, 30, 70), beam_mat)
	_add_rotated_box(parent, Vector3(x + 2.25, floor_y + 0.25, z + 1.15), Vector3(0.06, 0.5, 0.06),
		Vector3(40, 0, 0), beam_mat)

	# Dust hanging in the air.
	var dust := GPUParticles3D.new()
	dust.amount = 220
	dust.lifetime = 14.0
	dust.preprocess = 14.0
	dust.visibility_aabb = AABB(Vector3(-w * 0.5, -1.0, -d * 0.5), Vector3(w, PAVILION_RISE + floor_height + 1.0, d))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(w * 0.45, 2.6, d * 0.45)
	pm.gravity = Vector3(0, -0.01, 0)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.04
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.15
	pm.turbulence_noise_speed_random = 0.2
	dust.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.018)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.9, 0.85, 0.75, 0.35)
	q.material = dm
	dust.draw_pass_1 = q
	dust.position = Vector3(c.x, floor_y + 2.8, c.y)
	parent.add_child(dust)

	# One bare bulb on a wire from the tie beam.
	var bulb_y := y0 - 1.4
	_beam(parent, Vector3(c.x - 1.2, y0 - 0.24, c.y), Vector3(c.x - 1.2, bulb_y, c.y), 0.015, hatch_mat)
	var bulb := StandardMaterial3D.new()
	bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb.albedo_color = Color(1.0, 0.82, 0.55)
	var bm := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.06
	sp.height = 0.12
	bm.mesh = sp
	bm.material_override = bulb
	bm.position = Vector3(c.x - 1.2, bulb_y - 0.06, c.y)
	parent.add_child(bm)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(c.x - 1.2, bulb_y - 0.2, c.y)
	lamp.light_color = Color(1.0, 0.72, 0.45)
	lamp.light_energy = 2.4
	lamp.omni_range = 14.0
	lamp.omni_attenuation = 1.3
	lamp.light_cull_mask = _room_light_layer
	parent.add_child(lamp)
	var sky := OmniLight3D.new()   # what comes down from the turret's windows
	sky.position = Vector3(c.x, y1 - 1.0, c.y)
	sky.light_color = Color(0.55, 0.65, 0.9)
	sky.light_energy = 1.2
	sky.omni_range = 9.0
	sky.light_cull_mask = _room_light_layer
	parent.add_child(sky)

	# The ladder: from the floor up to the hatch in the deck.
	var ladder: Node3D = ROOF_LADDER_SCRIPT.new()
	ladder.name = "RoofLadder"
	parent.add_child(ladder)
	ladder.call("setup", "up", Vector3(foot.x, y1, c.y), foot, beam_mat)


func _build_mansard_office(parent: Node3D, x: float, z: float, w: float, d: float, floor_y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x * 100.0)
	var desk := _get_material("desk_brown")
	var box := _get_material("attic").duplicate() as ShaderMaterial
	box.set_shader_parameter("albedo_color", Color(0.62, 0.5, 0.36))
	box.set_shader_parameter("use_texture", 0.0)
	# A desk under the window.
	var dx := x + w * 0.5
	var dz := z + d - 0.75
	_add_box(parent, Vector3(dx, floor_y + 0.74, dz), Vector3(minf(1.6, w - 0.6), 0.05, 0.75), desk, true, "wood")
	for sx in [-1.0, 1.0]:
		_add_box(parent, Vector3(dx + sx * (minf(1.6, w - 0.6) * 0.5 - 0.06), floor_y + 0.36, dz),
			Vector3(0.05, 0.72, 0.7), desk, false)
	# Moving boxes stacked by the wall.
	var bx := x + 0.5
	var bz := z + 1.2 + rng.randf_range(0.0, 2.0)
	for k in rng.randi_range(2, 4):
		_add_rotated_box(parent, Vector3(bx + rng.randf_range(-0.05, 0.05), floor_y + 0.22 + 0.44 * k,
			bz + rng.randf_range(-0.05, 0.05)), Vector3(0.6, 0.44, 0.45),
			Vector3(0, rng.randf_range(-12, 12), 0), box)
	_kit_collider(parent, Vector3(bx, floor_y + 0.9, bz), Vector3(0.65, 1.8, 0.5), "wood")


## One mesh for a frustum shell (pavilion roof): four sloped faces from the
## `lo` ring up to the `hi` ring, both windings with matching normals, plus the
## top when `with_top`. Kept out of StaticBatcher (it mangled the slanted quads).
func _shell_mesh(lo: Array, hi: Array, mat: Material, with_top: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads: Array = []
	for i in 4:
		var j := (i + 1) % 4
		quads.append([lo[i], lo[j], hi[j], hi[i]])
	if with_top:
		quads.append([hi[0], hi[1], hi[2], hi[3]])
	for q in quads:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		var c: Vector3 = q[2]
		var d: Vector3 = q[3]
		var n := (b - a).cross(d - a).normalized()
		var uw := a.distance_to(b) / 1.2
		var vh := a.distance_to(d) / 1.2
		for side in [1.0, -1.0]:
			var tri: Array = [[a, Vector2(0, vh)], [b, Vector2(uw, vh)], [c, Vector2(uw, 0)],
				[a, Vector2(0, vh)], [c, Vector2(uw, 0)], [d, Vector2(0, 0)]]
			if side < 0.0:
				tri = [tri[0], tri[2], tri[1], tri[3], tri[5], tri[4]]
			for v in tri:
				st.set_normal(-n * side)   # Godot front faces wind clockwise
				st.set_uv(v[1])
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.set_meta("no_batch", true)
	if _tag_exterior_lit:
		mi.set_meta("exterior_lit", true)
	return mi


func _beam(parent: Node3D, a: Vector3, b: Vector3, t: float, mat: Material) -> void:
	var L := a.distance_to(b)
	if L < 0.01:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(t, t, L)
	mi.mesh = bm
	mi.material_override = mat
	var dir := (b - a) / L
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	mi.transform = Transform3D(Basis.looking_at(dir, up), (a + b) * 0.5)
	parent.add_child(mi)


func _make_red_roof_material() -> ShaderMaterial:
	var mat := _get_material("roof").duplicate() as ShaderMaterial
	mat.set_shader_parameter("albedo_color", Color(0.40, 0.12, 0.10))
	mat.set_shader_parameter("use_texture", 0.0)
	return mat


func _add_flat_roof_pad(parent: Node3D, x: float, z: float, w: float, d: float,
		y_top: float, mat: Material) -> void:
	## Simple flat membrane roof with a low parapet.
	var deck_h := 0.16
	var over := 0.12
	_add_box(parent,
		Vector3(x + w * 0.5, y_top + deck_h * 0.5, z + d * 0.5),
		Vector3(w + over * 2.0, deck_h, d + over * 2.0), mat, true, "roof_red")
	var ph := 0.28
	var pt := 0.12
	_add_box(parent, Vector3(x + w * 0.5, y_top + deck_h + ph * 0.5, z + pt * 0.5),
		Vector3(w + over * 2.0, ph, pt), mat, false, "roof_red")
	_add_box(parent, Vector3(x + w * 0.5, y_top + deck_h + ph * 0.5, z + d - pt * 0.5),
		Vector3(w + over * 2.0, ph, pt), mat, false, "roof_red")
	_add_box(parent, Vector3(x + pt * 0.5, y_top + deck_h + ph * 0.5, z + d * 0.5),
		Vector3(pt, ph, d), mat, false, "roof_red")
	_add_box(parent, Vector3(x + w - pt * 0.5, y_top + deck_h + ph * 0.5, z + d * 0.5),
		Vector3(pt, ph, d), mat, false, "roof_red")


func _build_gutters_and_drains(parent: Node3D, y_eave: float) -> void:
	## Galvanized eaves gutters + vertical downspouts on outer street facades.
	var metal := _make_gutter_material()
	var y_gutter: float = y_eave - 0.08
	var y_boot: float = 0.25
	var out: float = 0.14  # stand off outside the wall face

	# Building outer extents (upper-floor mass).
	var x0 := 0.0
	var x1 := 26.0
	var z0 := 0.0
	var z1 := 46.8
	# Street south is the main show facade; east/north/west get the same treatment.
	_add_gutter_run(parent, true, x0, x1, z1 + out, y_gutter, metal)           # south
	_add_gutter_run(parent, true, 16.12, x1, z0 - out, y_gutter, metal)         # north (NE wing)
	_add_gutter_run(parent, false, z0, z1, x1 + out, y_gutter, metal)           # east
	_add_gutter_run(parent, false, 18.59, 32.63, x0 - out, y_gutter, metal)     # west service
	_add_gutter_run(parent, false, 35.63, z1, x0 - out, y_gutter, metal)        # west street rooms

	# Courtyard light-well — only along real wall segments (gaps between wings stay clear).
	# North rim: open from x=6.37–16.12 (no upper floor there); walls start at room_2.
	var yard_n := 17.03
	var yard_s := 23.92
	var yard_w := 6.37
	var yard_e := 20.8
	_add_gutter_run(parent, true, 16.12, yard_e, yard_n + out, y_gutter, metal)   # north, solid wing
	_add_gutter_run(parent, true, yard_w, yard_e, yard_s - out, y_gutter, metal)  # south, full
	_add_gutter_run(parent, false, yard_n, yard_s, yard_e - out, y_gutter, metal) # east, full
	# West rim: only the kitchen face (z=18.59–23.92); north of that is an open wing gap.
	_add_gutter_run(parent, false, 18.59, yard_s, yard_w + out, y_gutter, metal)

	# Downspouts on wall piers / room joints — never centered on window bays.
	# South street windows sit mid-room (≈2.7, 8.3, 13.6, 18.5, 23.4).
	var drops: Array = [
		# Street south — only at the neighbours' walls, like the real house
		{"h": true, "along": 0.06, "fixed": z1 + out + 0.08, "outward": Vector3(0, 0, 1)},
		{"h": true, "along": 25.94, "fixed": z1 + out + 0.08, "outward": Vector3(0, 0, 1)},
		# East — no window strip; keep mid-bay spacing
		{"h": false, "along": 3.5, "fixed": x1 + out, "outward": Vector3(1, 0, 0)},
		{"h": false, "along": 12.0, "fixed": x1 + out, "outward": Vector3(1, 0, 0)},
		{"h": false, "along": 26.5, "fixed": x1 + out, "outward": Vector3(1, 0, 0)},
		{"h": false, "along": 41.5, "fixed": x1 + out, "outward": Vector3(1, 0, 0)},
		# North NE — avoid room_5 west windows; use outer corners of the wing
		{"h": true, "along": 16.4, "fixed": z0 - out, "outward": Vector3(0, 0, -1)},
		{"h": true, "along": 25.6, "fixed": z0 - out, "outward": Vector3(0, 0, -1)},
		# West street — avoid kitchen north window (~x mid of kitchen north is on z=18.59 face)
		{"h": false, "along": 19.2, "fixed": x0 - out, "outward": Vector3(-1, 0, 0)},
		{"h": false, "along": 30.5, "fixed": x0 - out, "outward": Vector3(-1, 0, 0)},
		{"h": false, "along": 42.0, "fixed": x0 - out, "outward": Vector3(-1, 0, 0)},
		# Courtyard south rim — joints between room_10 / stair / room_1
		{"h": true, "along": 11.05, "fixed": yard_s - out, "outward": Vector3(0, 0, -1)},
		{"h": true, "along": 16.12, "fixed": yard_s - out, "outward": Vector3(0, 0, -1)},
		{"h": true, "along": 20.5, "fixed": yard_s - out, "outward": Vector3(0, 0, -1)},
		# Courtyard north rim (solid wing) — edges, not mid-bay
		{"h": true, "along": 16.4, "fixed": yard_n + out, "outward": Vector3(0, 0, 1)},
		{"h": true, "along": 20.5, "fixed": yard_n + out, "outward": Vector3(0, 0, 1)},
		# Courtyard east — ends of the yard face (window bays sit mid-corridor)
		{"h": false, "along": 17.4, "fixed": yard_e - out, "outward": Vector3(-1, 0, 0)},
		{"h": false, "along": 23.5, "fixed": yard_e - out, "outward": Vector3(-1, 0, 0)},
		# Courtyard west (kitchen) — clear of the east-wall window
		{"h": false, "along": 19.0, "fixed": yard_w + out, "outward": Vector3(1, 0, 0)},
		{"h": false, "along": 23.5, "fixed": yard_w + out, "outward": Vector3(1, 0, 0)},
	]
	for drop in drops:
		var outward: Vector3 = drop.get("outward", Vector3(0, 0, 1))
		_add_downspout(parent, bool(drop["h"]), float(drop["along"]), float(drop["fixed"]),
			y_gutter, y_boot, outward, metal)


func _make_gutter_material() -> ShaderMaterial:
	var mat := _get_material("grate").duplicate() as ShaderMaterial
	mat.set_shader_parameter("albedo_color", Color(0.42, 0.44, 0.46))
	mat.set_shader_parameter("use_texture", 0.0)
	return mat


func _add_gutter_run(parent: Node3D, horizontal: bool, a0: float, a1: float, fixed: float,
		y: float, mat: Material) -> void:
	## Horizontal eaves channel along an outer wall top.
	if a1 - a0 < 0.4:
		return
	var channel_w := 0.16
	var channel_h := 0.1
	var mid: float = (a0 + a1) * 0.5
	var span: float = a1 - a0
	if horizontal:
		_add_box(parent, Vector3(mid, y, fixed),
			Vector3(span, channel_h, channel_w), mat, false, "gutter")
		# Outer lip
		_add_box(parent, Vector3(mid, y + 0.04, fixed),
			Vector3(span, 0.03, channel_w * 0.45), mat, false, "gutter")
	else:
		_add_box(parent, Vector3(fixed, y, mid),
			Vector3(channel_w, channel_h, span), mat, false, "gutter")
		_add_box(parent, Vector3(fixed, y + 0.04, mid),
			Vector3(channel_w * 0.45, 0.03, span), mat, false, "gutter")


func _add_downspout(parent: Node3D, horizontal_facade: bool, along: float, fixed: float,
		y_top: float, y_bot: float, outward: Vector3, mat: Material) -> void:
	## Vertical pipe from gutter to near street level, with a small outlet boot.
	var pipe_r := 0.055
	var h: float = y_top - y_bot
	if h < 1.0:
		return
	var ox: float = outward.x * 0.02
	var oz: float = outward.z * 0.02
	var cx: float
	var cz: float
	if horizontal_facade:
		cx = along + ox
		cz = fixed + oz
	else:
		cx = fixed + ox
		cz = along + oz
	# Main pipe
	var pipe := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = pipe_r
	cyl.bottom_radius = pipe_r
	cyl.height = h
	cyl.radial_segments = 8
	pipe.mesh = cyl
	pipe.material_override = mat
	pipe.position = Vector3(cx, y_bot + h * 0.5, cz)
	parent.add_child(pipe)
	# Elbow into the gutter
	_add_box(parent, Vector3(cx, y_top + 0.02, cz),
		Vector3(pipe_r * 2.4, 0.08, pipe_r * 2.4), mat, false, "gutter")
	# Outlet boot at the bottom
	_add_box(parent, Vector3(cx + outward.x * 0.12, y_bot + 0.08, cz + outward.z * 0.12),
		Vector3(0.18, 0.1, 0.18), mat, false, "gutter")


func _make_slate_roof_material() -> ShaderMaterial:
	var mat := _get_material("roof").duplicate() as ShaderMaterial
	mat.set_shader_parameter("albedo_color", Color(0.20, 0.20, 0.22))
	mat.set_shader_parameter("use_texture", 0.0)
	return mat


func _add_shallow_pitch_roof(parent: Node3D, x: float, z: float, w: float, d: float,
		y_eave: float, ridge_rise: float, ridge_along_x: bool, mat: Material) -> void:
	## Exact footprint quads (no oversized rotated boxes that drift over the yard).
	if w < 0.4 or d < 0.4 or ridge_rise < 0.05:
		return
	var y_r: float = y_eave + ridge_rise
	var x0 := x
	var x1 := x + w
	var z0 := z
	var z1 := z + d
	if ridge_along_x:
		var zm: float = z + d * 0.5
		# North slope (z0 → ridge) + south slope (ridge → z1), both faces.
		_add_roof_face(parent,
			Vector3(x0, y_eave, z0), Vector3(x1, y_eave, z0),
			Vector3(x1, y_r, zm), Vector3(x0, y_r, zm), mat)
		_add_roof_face(parent,
			Vector3(x0, y_eave, z1), Vector3(x1, y_eave, z1),
			Vector3(x1, y_r, zm), Vector3(x0, y_r, zm), mat)
	else:
		var xm: float = x + w * 0.5
		_add_roof_face(parent,
			Vector3(x0, y_eave, z0), Vector3(x0, y_eave, z1),
			Vector3(xm, y_r, z1), Vector3(xm, y_r, z0), mat)
		_add_roof_face(parent,
			Vector3(x1, y_eave, z0), Vector3(x1, y_eave, z1),
			Vector3(xm, y_r, z1), Vector3(xm, y_r, z0), mat)


func _add_roof_face(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		mat: Material) -> void:
	## Double-sided slanted quad tightly bound to the building footprint.
	var u: float = a.distance_to(b)
	var v: float = a.distance_to(d)
	_add_textured_quad_with_mat(parent, a, b, c, d, u, v, mat)
	_add_textured_quad_with_mat(parent, b, a, d, c, u, v, mat)


func _add_textured_quad_with_mat(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		u_span: float, v_span: float, mat: Material) -> void:
	var u_tiles: float = maxf(u_span / 1.2, 1.0)
	var v_tiles: float = maxf(v_span / 1.2, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: Vector3 = (c - a).cross(d - a)
	if n.length_squared() < 1e-8:
		return
	st.set_normal(n.normalized())
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(a)
	st.set_uv(Vector2(u_tiles, 1.0)); st.add_vertex(b)
	st.set_uv(Vector2(u_tiles, 0.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(a)
	st.set_uv(Vector2(u_tiles, 0.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(d)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)


func _add_roof_spire(parent: Node3D, base: Vector3, mat: Material) -> void:
	## Small circular pointy spire — skyline accent only.
	var drum_h := 0.7
	var drum_r := 0.42
	var cone_h := 1.9
	var drum := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = drum_r
	cyl.bottom_radius = drum_r * 1.08
	cyl.height = drum_h
	cyl.radial_segments = 10
	drum.mesh = cyl
	drum.material_override = mat
	drum.position = base + Vector3(0.0, drum_h * 0.5, 0.0)
	parent.add_child(drum)
	var tip := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = drum_r * 1.2
	cone.height = cone_h
	cone.radial_segments = 10
	tip.mesh = cone
	tip.material_override = mat
	tip.position = base + Vector3(0.0, drum_h + cone_h * 0.5, 0.0)
	parent.add_child(tip)


func _build_roof_deck(parent: Node3D, x: float, z: float, w: float, d: float, floor_y: float) -> void:
	## Legacy helper for material_id "roof" rooms.
	_add_shallow_pitch_roof(parent, x, z, w, d, floor_y, 0.9, true, _make_slate_roof_material())


func _build_stairs(parent: Node3D, x: float, z: float, w: float, d: float, y_offset: float,
		stair_break: String = "", ceiling_y: float = -1.0) -> void:
	## Classic tenement switchback inside the stair room:
	## - south landing at this floor (corridor door)
	## - west flight climbs south → north to the mid-landing  (UP)
	## - north mid-landing at half storey
	## - east flight climbs north → south to the floor above (continues UP;
	##   standing on the floor landing, that east side is the way DOWN)
	## stair_break "up": east flight collapses into a void (blocks floor above).
	## stair_break "arrival": top storey — sealed floor + ceiling, no upward flight.
	## Steps are visual only; each flight gets a smooth ramp collider so a
	## capsule CharacterBody3D can actually walk them.
	var mat_landing := _get_material("stairs_landing")
	var mat_tread := _get_material("stairs_tread")
	var mat_border := _get_material("stairs_border")
	var landing_depth: float = minf(1.35, d * 0.22)
	var well_gap: float = minf(0.45, w * 0.12)
	var flight_width: float = (w - well_gap) * 0.5
	var run_length: float = d - landing_depth * 2.0
	var steps_per_flight := 12
	var half_h: float = floor_height * 0.5
	var step_h: float = half_h / float(steps_per_flight)
	var step_d: float = run_length / float(steps_per_flight)
	var slab_h := 0.12
	var border_w := 0.14
	var x_east: float = x + w - flight_width
	var z_south: float = z + d - landing_depth

	if stair_break == "top":
		# Top storey (podkroví): the east flight from below lands on the south
		# landing; the rest of the well stays open behind a railing; ceiling over all.
		var ceil_top: float = ceiling_y if ceiling_y > 0.0 else y_offset + floor_height
		_add_box(parent,
			Vector3(x + w * 0.5, y_offset - slab_h * 0.5, z_south + landing_depth * 0.5),
			Vector3(w, slab_h, landing_depth), mat_landing, true, "stairs")
		_add_box(parent,
			Vector3(x + w * 0.5, y_offset + 0.01, z_south + border_w * 0.5),
			Vector3(w * 0.98, 0.02, border_w), mat_border, false, "stairs")
		var ceil_m := _material_with_world_uv("stairs", Vector2(w, d), 4.0)
		_add_box(parent,
			Vector3(x + w * 0.5, ceil_top - 0.08, z + d * 0.5),
			Vector3(w, 0.12, d), ceil_m, true, "stairs")
		var rail_w: float = x_east - x
		_add_stair_railing_panel(parent,
			Vector3(x + rail_w * 0.5, y_offset + 0.475, z_south), rail_w, 0.95, 0.0)
		# Keep people from stepping into the well: invisible rail collider.
		_kit_collider(parent, Vector3(x + rail_w * 0.5, y_offset + 0.6, z_south - 0.04),
			Vector3(rail_w, 1.2, 0.06), "stairs")
		return

	if stair_break == "arrival":
		# Top floor: south landing only (well stays open), high ceiling, no upward flight.
		# A full floor slab here sat right above the floor-3 collapse and felt far too low.
		var ceil_y: float = ceiling_y if ceiling_y > 0.0 else y_offset + floor_height
		_add_box(parent,
			Vector3(x + w * 0.5, y_offset - slab_h * 0.5, z_south + landing_depth * 0.5),
			Vector3(w, slab_h, landing_depth), mat_landing, true, "stairs")
		_add_box(parent,
			Vector3(x + w * 0.5, y_offset + 0.01, z_south + border_w * 0.5),
			Vector3(w * 0.98, 0.02, border_w), mat_border, false, "stairs")
		var ceil_mat := _material_with_world_uv("stairs", Vector2(w, d), 4.0)
		_add_box(parent,
			Vector3(x + w * 0.5, ceil_y - 0.08, z + d * 0.5),
			Vector3(w, 0.12, d), ceil_mat, true, "stairs")
		_add_collapsed_stair_break(parent, x_east, flight_width,
			z_south - step_d * 0.5, y_offset - step_h * 0.35,
			y_offset, z_south, step_h, step_d, mat_tread, mat_landing, false)
		return

	var collapse_up: bool = stair_break == "up"
	# Keep a short stub of the up-flight so the break reads as failed climb, not a missing mesh.
	var east_kept: int = 3 if collapse_up else steps_per_flight

	var z_north: float = z
	var x_west: float = x
	var z_mid_edge: float = z_north + landing_depth
	var x_well_w: float = x_west + flight_width
	var x_well_e: float = x_east

	# South floor landing (entry from corridor) — full width.
	# Next storey builds its own south landing; don't add a "top" copy here.
	_add_box(parent,
		Vector3(x + w * 0.5, y_offset - slab_h * 0.5, z_south + landing_depth * 0.5),
		Vector3(w, slab_h, landing_depth), mat_landing, true, "stairs")
	_add_box(parent,
		Vector3(x + w * 0.5, y_offset + 0.01, z_south + border_w * 0.5),
		Vector3(w * 0.98, 0.02, border_w), mat_border, false, "stairs")

	# Ground floor: solid floor across the whole stair room so you can walk
	# from the corridor door through to the courtyard (upper floors keep the open well).
	if y_offset < -0.01 or (y_offset < 0.01 and not _has_basement):
		_add_box(parent,
			Vector3(x + w * 0.5, y_offset - slab_h * 0.5, z + d * 0.5),
			Vector3(w, slab_h, d), mat_landing, true, "stairs")
	elif y_offset < 0.01:
		# Ground floor over the cellar: the cellar flight sits in the west half,
		# under this floor's first flight up (dead space anyway). The east half
		# stays solid, so the way from the corridor through to the courtyard is
		# untouched. You step down into it from the north landing.
		var hole_x1: float = x + flight_width
		var hole_z0: float = z + landing_depth
		var east_w: float = x + w - hole_x1
		_add_box(parent,
			Vector3(hole_x1 + east_w * 0.5, y_offset - slab_h * 0.5, hole_z0 + (z_south - hole_z0) * 0.5),
			Vector3(east_w, slab_h, z_south - hole_z0), mat_landing, true, "stairs")
		_add_box(parent,
			Vector3(x + w * 0.5, y_offset - slab_h * 0.5, z + landing_depth * 0.5),
			Vector3(w, slab_h, landing_depth), mat_landing, true, "stairs")
		_add_stair_railing(parent, hole_x1, hole_z0, y_offset, z_south, y_offset, 0.95)

	# Mid-landing at north end (half storey) — switchback turn
	_add_box(parent,
		Vector3(x + w * 0.5, y_offset + half_h - slab_h * 0.5, z_north + landing_depth * 0.5),
		Vector3(w, slab_h, landing_depth), mat_landing, true, "stairs")
	_add_box(parent,
		Vector3(x + w * 0.5, y_offset + half_h + 0.01, z_mid_edge - border_w * 0.5),
		Vector3(w * 0.98, 0.02, border_w), mat_border, false, "stairs")

	# Visual steps (no collision — capsule can't climb box risers)
	for i in steps_per_flight:
		var t: float = float(i) + 0.5
		_add_box(parent,
			Vector3(x_west + flight_width * 0.5, y_offset + step_h * t, z_south - step_d * t),
			Vector3(flight_width * 0.95, step_h, step_d), mat_tread, false, "stairs")
		if i < east_kept:
			_add_box(parent,
				Vector3(x_east + flight_width * 0.5, y_offset + half_h + step_h * t, z_mid_edge + step_d * t),
				Vector3(flight_width * 0.95, step_h, step_d), mat_tread, false, "stairs")

	# Smooth walkable ramps under each flight
	_add_stair_ramp(parent,
		x_west, x_west + flight_width,
		z_south, y_offset,
		z_mid_edge, y_offset + half_h,
		"stairs")
	if collapse_up:
		var kept_t: float = float(east_kept) / float(steps_per_flight)
		var z_break: float = z_mid_edge + run_length * kept_t
		var y_break: float = y_offset + half_h + half_h * kept_t
		_add_stair_ramp(parent,
			x_east, x_east + flight_width,
			z_mid_edge, y_offset + half_h,
			z_break, y_break,
			"stairs")
		_add_collapsed_stair_break(parent, x_east, flight_width, z_break, y_break,
			y_offset + half_h, z_mid_edge, step_h, step_d, mat_tread, mat_landing, true)
	else:
		_add_stair_ramp(parent,
			x_east, x_east + flight_width,
			z_mid_edge, y_offset + half_h,
			z_south, y_offset + floor_height,
			"stairs")

	# Ornate iron scroll railings along the open well (alpha cutout planes).
	var rail_h := 0.95
	_add_stair_railing(parent, x_well_w, z_south, y_offset, z_mid_edge, y_offset + half_h, rail_h)
	if collapse_up:
		var kept_t_r: float = float(east_kept) / float(steps_per_flight)
		var z_rail_end: float = z_mid_edge + run_length * kept_t_r
		var y_rail_end: float = y_offset + half_h + half_h * kept_t_r
		_add_stair_railing(parent, x_well_e, z_mid_edge, y_offset + half_h, z_rail_end, y_rail_end, rail_h)
	else:
		_add_stair_railing(parent, x_well_e, z_mid_edge, y_offset + half_h, z_south, y_offset + floor_height, rail_h)
	# Mid-landing well edge (flat panel facing the open stairwell)
	_add_stair_railing_panel(parent,
		Vector3(x + w * 0.5, y_offset + half_h + rail_h * 0.5, z_mid_edge),
		well_gap + 0.12, rail_h, 0.0)

func _build_cellar_stairs(parent: Node3D, x: float, z: float, w: float, d: float,
		y_floor: float) -> void:
	## One straight flight, no mid-landing, in the west half of the well right
	## under the ground floor's first flight up: it starts at the north landing
	## (where that flight is already 2.4 m up) and runs south and down, so the
	## headroom only grows. A wall on its east side closes it in, the way old
	## tenement cellar stairs are. The east half of the ground floor stays solid.
	var landing_depth: float = minf(1.35, d * 0.22)
	var well_gap: float = minf(0.45, w * 0.12)
	var flight_width: float = (w - well_gap) * 0.5
	var x0: float = x
	var z_top: float = z + landing_depth          # top step, at the ground-floor north landing
	var z_foot: float = z + d - landing_depth     # bottom step, cellar floor by the door
	var rise: float = -y_floor
	var steps := 18
	var step_h: float = rise / float(steps)
	var mat_tread := _material_with_world_uv("cellar_floor", Vector2(2.0, 1.0), 2.4)
	# Concrete floor across the whole stair room.
	var cf := _material_with_world_uv("cellar_floor", Vector2(w, d), 2.6)
	_add_box(parent, Vector3(x + w * 0.5, y_floor - 0.1, z + d * 0.5), Vector3(w, 0.2, d), cf, true, "cellar_floor")
	var step_d: float = (z_foot - z_top) / float(steps)
	# Solid stepped blocks (no gap under them), visual only; the ramp walks.
	# Step i counts from the bottom (south) up to the top (north).
	for i in steps:
		var top_y: float = y_floor + step_h * float(i + 1)
		var zc: float = z_foot - step_d * (float(i) + 0.5)
		_add_box(parent, Vector3(x0 + flight_width * 0.5, (y_floor + top_y) * 0.5, zc),
			Vector3(flight_width, top_y - y_floor, step_d), mat_tread, false, "stairs")
	_add_stair_ramp(parent, x0, x0 + flight_width, z_top, y_floor + rise, z_foot, y_floor, "stairs")
	# Enclosing wall on the well side, floor to ground floor, the length of the flight.
	var wm := _material_with_world_uv("cellar_wall", Vector2(z_foot - z_top, rise), 2.4)
	_add_box(parent, Vector3(x0 + flight_width + 0.08, y_floor + rise * 0.5, (z_foot + z_top) * 0.5),
		Vector3(0.16, rise, z_foot - z_top), wm, true, "cellar_wall")


func _add_collapsed_stair_break(parent: Node3D, x_east: float, flight_width: float,
		z_break: float, y_break: float, landing_y: float, landing_z: float,
		step_h: float, step_d: float, mat_tread: Material, mat_landing: Material,
		scatter_debris: bool) -> void:
	## Jagged torn steps + optional debris at a collapsed flight edge (visual only — you can fall).
	var cx: float = x_east + flight_width * 0.5
	_add_rotated_box(parent,
		Vector3(cx, y_break - step_h * 0.1, z_break + step_d * 0.35),
		Vector3(flight_width * 0.9, step_h * 0.85, step_d * 1.1),
		Vector3(18.0, 0.0, -7.0), mat_tread)
	_add_rotated_box(parent,
		Vector3(cx + flight_width * 0.12, y_break - step_h * 1.4, z_break + step_d * 0.9),
		Vector3(flight_width * 0.45, step_h * 0.7, step_d * 0.8),
		Vector3(38.0, 12.0, 15.0), mat_landing)
	_add_rotated_box(parent,
		Vector3(x_east + 0.06, y_break + 0.35, z_break + 0.1),
		Vector3(0.05, 0.9, 0.05),
		Vector3(25.0, 0.0, 40.0), _get_material("grate"))

	if not scatter_debris:
		return
	# Fallen treads on the mid-landing under the break.
	_add_rotated_box(parent,
		Vector3(cx - 0.35, landing_y + 0.08, landing_z + step_d * 0.8),
		Vector3(0.55, 0.1, 0.4), Vector3(0.0, 25.0, 8.0), mat_tread)
	_add_rotated_box(parent,
		Vector3(cx + 0.4, landing_y + 0.06, landing_z + step_d * 1.4),
		Vector3(0.7, 0.12, 0.35), Vector3(12.0, -15.0, -20.0), mat_tread)
	_add_rotated_box(parent,
		Vector3(cx - 0.1, landing_y + 0.05, landing_z + step_d * 0.35),
		Vector3(0.35, 0.08, 0.5), Vector3(-5.0, 40.0, 0.0), mat_landing)


func _add_rotated_box(parent: Node3D, pos: Vector3, size: Vector3, rot_deg: Vector3,
		mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)


func _add_stair_ramp(parent: Node3D, x0: float, x1: float,
		z0: float, y0: float, z1: float, y1: float, material_id: String) -> void:
	# Slanted slab whose top face is the slope from (z0,y0) → (z1,y1), with a
	# parallel underside: the space under a flight stays free (the cellar
	# stairs run under the ground floor's first flight up).
	var thickness := 0.35
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([
		Vector3(x0, y0, z0), Vector3(x1, y0, z0),
		Vector3(x0, y1, z1), Vector3(x1, y1, z1),
		Vector3(x0, y0 - thickness, z0), Vector3(x1, y0 - thickness, z0),
		Vector3(x0, y1 - thickness, z1), Vector3(x1, y1 - thickness, z1),
	])
	var body := StaticBody3D.new()
	body.set_meta("material_id", material_id)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)

# --- Mesh + collision helper ----------------------------------------------------------

func _build_entrance_frames(parent: Node3D, x: float, z: float, w: float, d: float,
		floor_y: float, vault_y: float, storey_ceiling_y: float = -1.0) -> void:
	## Architectural trim: vault end ribs, imposts, and arched street-door portal
	## with fanlight — gives the bare barrel hall a framed, old-Prague read.
	if storey_ceiling_y < 0.0:
		storey_ceiling_y = vault_y
	var mat_trim := _get_material("entrance_dado")
	var mat_wall := _get_material("entrance_hall")
	var cx: float = x + w * 0.5
	var vault_r: float = w * 0.5
	var spring_y: float = vault_y - vault_r

	# North transition into upper_entrance: fill the hollow spandrel + arch frame
	# (entrance-hall textures), so the two halls meet cleanly.
	_build_entrance_north_transition(parent, x, z, w, floor_y, vault_y, storey_ceiling_y,
		vault_r, spring_y)
	# South rib at the street-door end of the vault
	_add_arch_rib(parent, cx, z + d - 0.1, spring_y, vault_r, 0.2, 0.18, mat_trim)

	# Impost ledges where the vault springs off the side walls
	var impost_h := 0.14
	var impost_d := 0.16
	_add_box(parent,
		Vector3(x + impost_d * 0.5, spring_y, z + d * 0.5),
		Vector3(impost_d, impost_h, d * 0.98), mat_trim, false, "entrance_hall")
	_add_box(parent,
		Vector3(x + w - impost_d * 0.5, spring_y, z + d * 0.5),
		Vector3(impost_d, impost_h, d * 0.98), mat_trim, false, "entrance_hall")

	# Street-door portal (south wall): pilasters + lintel + fanlight arch
	var door_w: float = entrance_door_width
	var door_h: float = minf(entrance_door_height, (vault_y - floor_y) - door_w * 0.45)
	var z_face: float = z + d - wall_thickness * 0.15
	var pil_w := 0.28
	var pil_d := 0.22
	var a: float = cx - door_w * 0.5
	var b: float = cx + door_w * 0.5

	# Pilasters
	_add_box(parent,
		Vector3(a - pil_w * 0.5, floor_y + door_h * 0.5, z_face - pil_d * 0.5),
		Vector3(pil_w, door_h + 0.08, pil_d), mat_trim, false, "entrance_hall")
	_add_box(parent,
		Vector3(b + pil_w * 0.5, floor_y + door_h * 0.5, z_face - pil_d * 0.5),
		Vector3(pil_w, door_h + 0.08, pil_d), mat_trim, false, "entrance_hall")
	# Cap blocks on pilasters
	_add_box(parent,
		Vector3(a - pil_w * 0.5, floor_y + door_h + 0.1, z_face - pil_d * 0.5),
		Vector3(pil_w + 0.06, 0.16, pil_d + 0.04), mat_wall, false, "entrance_hall")
	_add_box(parent,
		Vector3(b + pil_w * 0.5, floor_y + door_h + 0.1, z_face - pil_d * 0.5),
		Vector3(pil_w + 0.06, 0.16, pil_d + 0.04), mat_wall, false, "entrance_hall")
	# Lintel / transom bar
	_add_box(parent,
		Vector3(cx, floor_y + door_h + 0.1, z_face - pil_d * 0.5),
		Vector3(door_w + 0.08, 0.18, pil_d), mat_trim, false, "entrance_hall")

	# Fanlight semicircle + arch casing
	var fan_r: float = door_w * 0.5
	var fan_spring: float = floor_y + door_h + 0.18
	_add_arch_rib(parent, cx, z_face - pil_d * 0.35, fan_spring, fan_r, 0.14, 0.16, mat_trim)
	_add_fanlight_disc(parent, cx, z_face - pil_d * 0.55, fan_spring, fan_r * 0.92)

	# Outer rectangular reveal around the whole portal
	var reveal_t := 0.08
	var portal_h: float = door_h + fan_r + 0.35
	_add_box(parent,
		Vector3(a - pil_w - reveal_t * 0.5, floor_y + portal_h * 0.5, z_face - 0.04),
		Vector3(reveal_t, portal_h, 0.1), mat_wall, false, "entrance_hall")
	_add_box(parent,
		Vector3(b + pil_w + reveal_t * 0.5, floor_y + portal_h * 0.5, z_face - 0.04),
		Vector3(reveal_t, portal_h, 0.1), mat_wall, false, "entrance_hall")

func _build_entrance_north_transition(parent: Node3D, x: float, z: float, w: float,
		floor_y: float, vault_y: float, storey_ceiling_y: float,
		vault_r: float, spring_y: float) -> void:
	## Closes the hollow above the vault where upper_entrance looks in, and puts a
	## proper entrance-hall frame on that threshold.
	var mat_wall := _material_with_world_uv("entrance_hall",
		Vector2(w, storey_ceiling_y - spring_y), 3.5)
	var mat_trim := _get_material("entrance_dado")
	var cx: float = x + w * 0.5
	# Wall slab straddles the room boundary — visible from upper_entrance and the vault.
	var z_out: float = z - 0.14  # into upper_entrance
	var z_in: float = z + 0.16   # into entrance hall
	var z_mid: float = (z_out + z_in) * 0.5
	var depth: float = z_in - z_out

	# Spandrel fill (rectangle corners above the semicircle) up to vault peak.
	_add_arch_spandrel_fill(parent, cx, z_mid, spring_y, vault_y, vault_r, depth, mat_wall)

	# Chunky arch casing on the upper-entrance face (the texture divider).
	_add_arch_rib(parent, cx, z_out + 0.02, spring_y, vault_r, 0.32, 0.28, mat_trim)
	# Matching inner rib on the vault side
	_add_arch_rib(parent, cx, z_in - 0.02, spring_y, vault_r, 0.22, 0.2, mat_trim)

	# Close the void between vault peak and the real storey slab above.
	var cap_h: float = storey_ceiling_y - vault_y
	if cap_h > 0.05:
		_add_box(parent,
			Vector3(cx, vault_y + cap_h * 0.5, z_mid),
			Vector3(w * 0.98, cap_h, depth + 0.1), mat_wall, false, "entrance_hall")

	# Ceiling header bar across the top of the opening (at storey ceiling).
	_add_box(parent,
		Vector3(cx, storey_ceiling_y - 0.1, z_mid),
		Vector3(w * 0.98, 0.2, depth + 0.08), mat_trim, false, "entrance_hall")

	# Side pilasters from floor up to spring — frames the passage / stair mouth
	var pil_w := 0.26
	var pil_h: float = spring_y - floor_y
	_add_box(parent,
		Vector3(x + pil_w * 0.5, floor_y + pil_h * 0.5, z_mid),
		Vector3(pil_w, pil_h, depth + 0.04), mat_trim, false, "entrance_hall")
	_add_box(parent,
		Vector3(x + w - pil_w * 0.5, floor_y + pil_h * 0.5, z_mid),
		Vector3(pil_w, pil_h, depth + 0.04), mat_trim, false, "entrance_hall")
	# Impost blocks at spring
	_add_box(parent,
		Vector3(x + pil_w * 0.5, spring_y + 0.08, z_mid),
		Vector3(pil_w + 0.1, 0.16, depth + 0.08), mat_wall, false, "entrance_hall")
	_add_box(parent,
		Vector3(x + w - pil_w * 0.5, spring_y + 0.08, z_mid),
		Vector3(pil_w + 0.1, 0.16, depth + 0.08), mat_wall, false, "entrance_hall")

func _add_arch_spandrel_fill(parent: Node3D, cx: float, z_pos: float, spring_y: float,
		ceiling_y: float, radius: float, depth: float, mat: Material) -> void:
	## Fills the hollow corners between the semicircle and the flat ceiling line.
	var segs := 18
	var hz: float = depth * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segs:
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = PI * t0
		var a1: float = PI * t1
		var x0: float = cx + radius * cos(a0)
		var x1: float = cx + radius * cos(a1)
		var y0: float = spring_y + radius * sin(a0)
		var y1: float = spring_y + radius * sin(a1)
		# Skip near-degenerate strips at the crown
		if ceiling_y - maxf(y0, y1) < 0.02:
			continue
		var a := Vector3(x0, y0, hz)
		var b := Vector3(x1, y1, hz)
		var c := Vector3(x1, ceiling_y, hz)
		var d := Vector3(x0, ceiling_y, hz)
		# Front (toward upper entrance, −Z)
		_st_quad(st,
			Vector3(x0, y0, -hz), Vector3(x0, ceiling_y, -hz),
			Vector3(x1, ceiling_y, -hz), Vector3(x1, y1, -hz))
		# Back (toward vault, +Z)
		_st_quad(st, a, b, c, d)
		# Bottom edge along arch (underside of spandrel)
		_st_quad(st,
			Vector3(x0, y0, -hz), Vector3(x1, y1, -hz),
			Vector3(x1, y1, hz), Vector3(x0, y0, hz))
		# Top edge at ceiling
		_st_quad(st,
			Vector3(x0, ceiling_y, hz), Vector3(x1, ceiling_y, hz),
			Vector3(x1, ceiling_y, -hz), Vector3(x0, ceiling_y, -hz))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.0, z_pos)
	parent.add_child(mi)

	# Simple collision slabs for the two corner pockets
	var col_h: float = maxf(ceiling_y - spring_y - radius * 0.35, 0.4)
	for side_sign in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.set_meta("material_id", "entrance_hall")
		body.position = Vector3(cx + side_sign * radius * 0.62, ceiling_y - col_h * 0.5, z_pos)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(radius * 0.55, col_h, depth)
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)

func _add_arch_rib(parent: Node3D, cx: float, z_pos: float, spring_y: float, radius: float,
		rib_width: float, rib_depth: float, mat: Material) -> void:
	## Low-poly semicircle casing made of short tangent boxes.
	var segs := 16
	for i in segs:
		var t: float = (float(i) + 0.5) / float(segs)
		var ang: float = PI * t
		var px: float = cx + radius * cos(ang)
		var py: float = spring_y + radius * sin(ang)
		var chord: float = (PI * radius) / float(segs) * 1.2
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(chord, rib_width, rib_depth)
		mi.mesh = box
		mi.material_override = mat
		mi.position = Vector3(px, py, z_pos)
		mi.rotation.z = ang - PI * 0.5
		parent.add_child(mi)

func _add_fanlight_disc(parent: Node3D, cx: float, z_pos: float, spring_y: float, radius: float) -> void:
	## Bright semicircle “glass” above the street doors.
	var mat := ShaderMaterial.new()
	mat.shader = PS1_SHADER
	mat.set_shader_parameter("albedo_color", Color(0.75, 0.82, 0.9))
	mat.set_shader_parameter("snap_resolution", 240.0)
	mat.set_shader_parameter("vertex_jitter", 0.0)
	mat.set_shader_parameter("use_texture", 0.0)

	var segs := 14
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := Vector3(cx, spring_y, z_pos)
	for i in segs:
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var a0: float = PI * t0
		var a1: float = PI * t1
		var p0 := origin + Vector3(radius * cos(a0), radius * sin(a0), 0.0)
		var p1 := origin + Vector3(radius * cos(a1), radius * sin(a1), 0.0)
		# Face into the hall (−Z)
		st.add_vertex(origin)
		st.add_vertex(p1)
		st.add_vertex(p0)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)

func _build_corridor_arch_ceiling(parent: Node3D, x: float, z: float, w: float, d: float,
		peak_y: float) -> void:
	## Shallow barrel vault for the main hallway. Spans the short axis, runs the long.
	var along_x: bool = w >= d
	var span: float = d if along_x else w
	var length: float = w if along_x else d
	var rise: float = clampf(corridor_vault_rise, 0.25, span * 0.45)
	# Sit clearly under the storey slab above so vault ≠ floor underside.
	var vault_peak: float = peak_y - 0.16
	# Circular segment: chord = span, sagitta = rise.
	var radius: float = (span * span * 0.25 + rise * rise) / (2.0 * rise)
	var half_angle: float = asin(clampf((span * 0.5) / radius, 0.0, 1.0))
	var center_y: float = vault_peak - radius
	var mid_span: float = (z + d * 0.5) if along_x else (x + w * 0.5)
	var run0: float = x if along_x else z
	var thickness: float = 0.12
	var segs := 14
	var run_segs := maxi(int(ceil(length / 3.5)), 4)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for ri in run_segs:
		var r0: float = run0 + length * (float(ri) / float(run_segs))
		var r1: float = run0 + length * (float(ri + 1) / float(run_segs))
		var v0: float = float(ri) / float(run_segs)
		var v1: float = float(ri + 1) / float(run_segs)
		for i in segs:
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var a0: float = PI * 0.5 - half_angle + 2.0 * half_angle * t0
			var a1: float = PI * 0.5 - half_angle + 2.0 * half_angle * t1
			var s0: float = mid_span + radius * cos(a0)
			var s1: float = mid_span + radius * cos(a1)
			var y0: float = center_y + radius * sin(a0)
			var y1: float = center_y + radius * sin(a1)
			var i00: Vector3
			var i10: Vector3
			var i01: Vector3
			var i11: Vector3
			if along_x:
				i00 = Vector3(r0, y0, s0)
				i10 = Vector3(r0, y1, s1)
				i01 = Vector3(r1, y0, s0)
				i11 = Vector3(r1, y1, s1)
			else:
				i00 = Vector3(s0, y0, r0)
				i10 = Vector3(s1, y1, r0)
				i01 = Vector3(s0, y0, r1)
				i11 = Vector3(s1, y1, r1)
			_st_uv_quad(st, i00, i01, i11, i10,
				Vector2(t0, v0), Vector2(t0, v1), Vector2(t1, v1), Vector2(t1, v0))
			# Outer shell (thin)
			var r_out: float = radius + thickness
			var yo0: float = center_y + r_out * sin(a0)
			var yo1: float = center_y + r_out * sin(a1)
			var so0: float = mid_span + r_out * cos(a0)
			var so1: float = mid_span + r_out * cos(a1)
			var o00: Vector3
			var o10: Vector3
			var o01: Vector3
			var o11: Vector3
			if along_x:
				o00 = Vector3(r0, yo0, so0)
				o10 = Vector3(r0, yo1, so1)
				o01 = Vector3(r1, yo0, so0)
				o11 = Vector3(r1, yo1, so1)
			else:
				o00 = Vector3(so0, yo0, r0)
				o10 = Vector3(so1, yo1, r0)
				o01 = Vector3(so0, yo0, r1)
				o11 = Vector3(so1, yo1, r1)
			_st_uv_quad(st, o00, o10, o11, o01,
				Vector2(t0, v0), Vector2(t1, v0), Vector2(t1, v1), Vector2(t0, v1))

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _material_with_world_uv("corridor", Vector2(span * 1.4, length), 4.2)
	parent.add_child(mi)

	# Collision: thin panels along the vault
	var col_segs := 8
	var run_mid: float = run0 + length * 0.5
	for i in col_segs:
		var t: float = (float(i) + 0.5) / float(col_segs)
		var ang: float = PI * 0.5 - half_angle + 2.0 * half_angle * t
		var ps: float = mid_span + radius * cos(ang)
		var py: float = center_y + radius * sin(ang)
		var body := StaticBody3D.new()
		body.set_meta("material_id", "corridor")
		if along_x:
			body.position = Vector3(run_mid, py, ps)
			body.rotation.x = -(ang - PI * 0.5)
		else:
			body.position = Vector3(ps, py, run_mid)
			body.rotation.z = ang - PI * 0.5
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var panel_w: float = (2.0 * half_angle * radius) / float(col_segs) * 1.2
		if along_x:
			box.size = Vector3(length, thickness, panel_w)
		else:
			box.size = Vector3(panel_w, thickness, length)
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)


func _build_entrance_arch_ceiling(parent: Node3D, x: float, z: float, w: float, d: float,
		peak_y: float, mat: Material) -> void:
	## Smooth semicircular barrel vault spanning east–west, running the hall depth.
	var radius: float = w * 0.5
	var cx: float = x + w * 0.5
	var spring_y: float = peak_y - radius
	var segs := 20
	var z_segs := 6
	var thickness: float = 0.14

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for zi in z_segs:
		var z0: float = z + d * (float(zi) / float(z_segs))
		var z1: float = z + d * (float(zi + 1) / float(z_segs))
		var v0: float = float(zi) / float(z_segs)
		var v1: float = float(zi + 1) / float(z_segs)
		for i in segs:
			var t0: float = float(i) / float(segs)
			var t1: float = float(i + 1) / float(segs)
			var a0: float = PI * t0
			var a1: float = PI * t1
			# Inner (room-facing) surface — normals point down into the hall
			var i00 := Vector3(cx + radius * cos(a0), spring_y + radius * sin(a0), z0)
			var i10 := Vector3(cx + radius * cos(a1), spring_y + radius * sin(a1), z0)
			var i01 := Vector3(cx + radius * cos(a0), spring_y + radius * sin(a0), z1)
			var i11 := Vector3(cx + radius * cos(a1), spring_y + radius * sin(a1), z1)
			_st_uv_quad(st, i00, i01, i11, i10,
				Vector2(t0, v0), Vector2(t0, v1), Vector2(t1, v1), Vector2(t1, v0))
			# Outer shell
			var r_out: float = radius + thickness
			var o00 := Vector3(cx + r_out * cos(a0), spring_y + r_out * sin(a0), z0)
			var o10 := Vector3(cx + r_out * cos(a1), spring_y + r_out * sin(a1), z0)
			var o01 := Vector3(cx + r_out * cos(a0), spring_y + r_out * sin(a0), z1)
			var o11 := Vector3(cx + r_out * cos(a1), spring_y + r_out * sin(a1), z1)
			_st_uv_quad(st, o00, o10, o11, o01,
				Vector2(t0, v0), Vector2(t1, v0), Vector2(t1, v1), Vector2(t0, v1))

	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	# Soft wall plaster along the vault — avoid stretched default UVs
	mi.material_override = _material_with_world_uv("entrance_hall", Vector2(w * 1.6, d), 4.5)
	parent.add_child(mi)

	# Collision: arched segments approximated as boxes along the vault
	var col_segs := 10
	for i in col_segs:
		var t: float = (float(i) + 0.5) / float(col_segs)
		var ang: float = PI * t
		var px: float = cx + radius * cos(ang)
		var py: float = spring_y + radius * sin(ang)
		# Tangent-aligned thin panel
		var body := StaticBody3D.new()
		body.set_meta("material_id", "entrance_hall")
		body.position = Vector3(px, py, z + d * 0.5)
		body.rotation.z = ang - PI * 0.5
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3((PI * radius) / float(col_segs) * 1.15, thickness, d)
		shape.shape = box
		body.add_child(shape)
		parent.add_child(body)

func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func _add_newel_with_ball(parent: Node3D, base: Vector3, post_w: float, post_h: float,
		ball_r: float, mat: Material) -> void:
	_add_box(parent,
		Vector3(base.x, base.y + post_h * 0.5, base.z),
		Vector3(post_w, post_h, post_w), mat, true, "stairs")
	# Low-poly ball finial on the newel (old Czech entrance stair look)
	_add_sphere(parent,
		Vector3(base.x, base.y + post_h + ball_r * 0.85, base.z),
		ball_r, mat, false, "stairs")

func _add_box(parent: Node3D, center: Vector3, size: Vector3, mat: Material, collide: bool, material_id: String = "") -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	mesh_instance.material_override = mat
	mesh_instance.position = center
	if _tag_exterior_lit:
		mesh_instance.set_meta("exterior_lit", true)
	parent.add_child(mesh_instance)

	if collide:
		var body := StaticBody3D.new()
		body.position = center
		if material_id != "":
			body.set_meta("material_id", material_id)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		parent.add_child(body)

func _add_sphere(parent: Node3D, center: Vector3, radius: float, mat: Material, collide: bool, material_id: String = "") -> void:
	var mesh_instance := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	mesh_instance.mesh = sphere
	mesh_instance.material_override = mat
	mesh_instance.position = center
	parent.add_child(mesh_instance)

	if collide:
		var body := StaticBody3D.new()
		body.position = center
		if material_id != "":
			body.set_meta("material_id", material_id)
		var shape := CollisionShape3D.new()
		var sphere_shape := SphereShape3D.new()
		sphere_shape.radius = radius
		shape.shape = sphere_shape
		body.add_child(shape)
		parent.add_child(body)

func _add_stair_railing(parent: Node3D, x: float, z0: float, y0: float, z1: float, y1: float,
		rail_h: float) -> void:
	## Double-sided alpha cutout plane following a flight slope (well-side banister).
	var dz: float = z1 - z0
	var dy: float = y1 - y0
	var run: float = sqrt(dz * dz + dy * dy)
	if run < 0.05:
		return
	# Parallelogram in the X=const plane: bottom edge follows the nosing.
	var bl := Vector3(x, y0 + 0.08, z0)
	var br := Vector3(x, y1 + 0.08, z1)
	var tl := bl + Vector3.UP * rail_h
	var tr := br + Vector3.UP * rail_h
	_add_textured_quad(parent, bl, br, tr, tl, run, rail_h, "stairs_railing")
	_add_textured_quad(parent, br, bl, tl, tr, run, rail_h, "stairs_railing")

func _add_stair_railing_panel(parent: Node3D, center: Vector3, width: float, height: float,
		yaw: float) -> void:
	var half_w := width * 0.5
	var half_h := height * 0.5
	var bl := center + Vector3(-half_w, -half_h, 0.0)
	var br := center + Vector3(half_w, -half_h, 0.0)
	var tr := center + Vector3(half_w, half_h, 0.0)
	var tl := center + Vector3(-half_w, half_h, 0.0)
	if absf(yaw) > 0.001:
		var basis := Basis(Vector3.UP, yaw)
		bl = center + basis * (bl - center)
		br = center + basis * (br - center)
		tr = center + basis * (tr - center)
		tl = center + basis * (tl - center)
	_add_textured_quad(parent, bl, br, tr, tl, width, height, "stairs_railing")
	_add_textured_quad(parent, br, bl, tl, tr, width, height, "stairs_railing")

func _add_textured_quad(parent: Node3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		u_span: float, v_span: float, mat_id: String) -> void:
	var mat := _get_material(mat_id)
	var u_tiles: float = maxf(u_span / 0.85, 1.0)
	var v_tiles: float = maxf(v_span / 0.95, 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal((c - a).cross(d - a).normalized())
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(a)
	st.set_uv(Vector2(u_tiles, 1.0)); st.add_vertex(b)
	st.set_uv(Vector2(u_tiles, 0.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(a)
	st.set_uv(Vector2(u_tiles, 0.0)); st.add_vertex(c)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(d)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	# Alpha cutouts cast noisy PS1-unfriendly shadows through the scrollwork.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _material_with_world_uv(mat_id: String, world_size: Vector2, meters_per_tile: float) -> Material:
	## Duplicate a cached material with UV scale matched to mesh size in meters.
	var mat := _get_material(mat_id).duplicate() as ShaderMaterial
	var mpt: float = maxf(meters_per_tile, 0.5)
	mat.set_shader_parameter("uv_scale", Vector2(
		maxf(world_size.x / mpt, 0.5),
		maxf(world_size.y / mpt, 0.5)
	))
	return mat

## While the cellar is built every surface goes through here: floors become
## concrete, walls damp lime plaster with brick showing, everything else
## (doors, treads, railings) a darker, dirtier copy of itself.
const CELLAR_FLOORS := ["corridor_floor", "corridor_floor_dark", "room_carpet", "entrance_floor",
	"entrance_floor_dark", "courtyard_deck"]
const CELLAR_WALLS := ["generic_room", "kitchen", "bathroom", "corridor", "exterior", "entrance_hall",
	"entrance_dado", "storage"]
const CELLAR_CEILINGS := ["corridor_ceiling"]

func _cellar_material(mat_id: String) -> Material:
	if mat_id in CELLAR_FLOORS:
		return _get_material("cellar_floor")
	if mat_id in CELLAR_WALLS:
		return _get_material("cellar_wall")
	if mat_id in CELLAR_CEILINGS:
		return _get_material("cellar_ceiling")
	var key := "cellar_v:" + mat_id
	if _material_cache.has(key):
		return _material_cache[key]
	_cellar = false
	var base := _get_material(mat_id)
	_cellar = true
	var m := base.duplicate() as ShaderMaterial
	if m == null:
		return base
	var c: Color = m.get_shader_parameter("albedo_color")
	m.set_shader_parameter("albedo_color", Color(c.r * 0.55, c.g * 0.53, c.b * 0.5, c.a))
	m.set_shader_parameter("grime_amount", 0.6)
	m.set_shader_parameter("grime_texture", _get_grime_texture())
	_material_cache[key] = m
	return m

func _cellar_door_wood(tint: Color) -> Material:
	var key := "cellar_door:" + tint.to_html(false)
	if _material_cache.has(key):
		return _material_cache[key]
	_cellar = false
	var m := _get_material("desk_brown").duplicate() as ShaderMaterial
	_cellar = true
	m.set_shader_parameter("albedo_color", tint)
	m.set_shader_parameter("uv_scale", Vector2(0.6, 1.4))
	m.set_shader_parameter("grime_amount", 0.35)
	m.set_shader_parameter("grime_texture", _get_grime_texture())
	m.set_shader_parameter("vertex_jitter", 0.0)
	m.render_priority = 1
	_material_cache[key] = m
	return m

func _get_material(mat_id: String) -> Material:
	if _cellar and not mat_id.begins_with("cellar_"):
		return _cellar_material(mat_id)
	if _material_cache.has(mat_id):
		return _material_cache[mat_id]
	var mat := ShaderMaterial.new()
	mat.shader = PS1_SHADER
	mat.set_shader_parameter("albedo_color", _placeholder_colors.get(mat_id, Color(0.6, 0.6, 0.6)))
	mat.set_shader_parameter("snap_resolution", 240.0)
	mat.set_shader_parameter("vertex_jitter", 0.0)
	mat.set_shader_parameter("uv_scale", UV_SCALES.get(mat_id, Vector2.ONE))
	mat.set_shader_parameter("use_texture", 0.0)
	mat.set_shader_parameter("alpha_scissor", 0.0)
	_apply_surface_props(mat, mat_id)
	if TEXTURE_PATHS.has(mat_id):
		var tex := _load_albedo_texture(TEXTURE_PATHS[mat_id])
		if tex != null:
			mat.set_shader_parameter("albedo_texture", tex)
			mat.set_shader_parameter("height_texture", tex)
			mat.set_shader_parameter("use_texture", 1.0)
			if mat_id == "stairs_railing":
				mat.set_shader_parameter("alpha_scissor", 0.45)
			elif mat_id == "window_glass":
				# Discard clear texels; only the thin rim stays.
				mat.set_shader_parameter("alpha_scissor", 0.08)
				mat.set_shader_parameter("vertex_jitter", 0.0)
				mat.set_shader_parameter("uv_scale", Vector2.ONE)
				mat.render_priority = 1
		else:
			push_warning("LevelBuilder: missing texture %s" % TEXTURE_PATHS[mat_id])
	_material_cache[mat_id] = mat
	return mat

## Per-surface roughness / specular / bump / grime (modern lighting pass).
const SURFACE_PROPS: Dictionary = {
	# id: [roughness, specular, bump, grime]
	"corridor_floor": [0.26, 0.5, 0.8, 0.12],
	"corridor_floor_dark": [0.24, 0.5, 0.8, 0.12],
	"entrance_floor": [0.3, 0.5, 0.9, 0.16],
	"entrance_floor_dark": [0.28, 0.5, 0.9, 0.16],
	"stairs_landing": [0.32, 0.45, 0.9, 0.14],
	"stairs_tread": [0.38, 0.45, 0.9, 0.14],
	"stairs_border": [0.3, 0.45, 0.6, 0.1],
	"room_carpet": [1, 0.05, 2.4, 0.17],
	"generic_room": [0.9, 0.18, 0.9, 0.19],
	"kitchen": [0.9, 0.18, 0.9, 0.19],
	"bathroom": [0.6, 0.35, 1, 0.16],
	"corridor": [0.85, 0.2, 1.6, 0.21],
	"corridor_ceiling": [0.95, 0.1, 1, 0.12],
	"entrance_hall": [0.85, 0.2, 1.6, 0.23],
	"entrance_dado": [0.55, 0.35, 1.2, 0.21],
	"stairs": [0.85, 0.2, 1.6, 0.21],
	"exterior": [0.92, 0.15, 2.2, 0.24],
	"roof": [0.8, 0.2, 1.6, 0.17],
	"courtyard_deck": [0.4, 0.45, 1.6, 0.21],
	"courtyard_bench": [0.6, 0.3, 1.6, 0.1],
	"door_wood": [0.55, 0.35, 1.4, 0.07],
	"door_panel_white": [0.45, 0.35, 0.8, 0.09],
	"corridor_door": [0.45, 0.35, 0.8, 0.09],
	"interior_door_flush": [0.5, 0.35, 0.6, 0.07],
	"desk_brown": [0.45, 0.4, 1, 0],
	"desk_black": [0.4, 0.4, 0.8, 0],
	"cabinet_brown": [0.5, 0.35, 1, 0],
	"cabinet_dark": [0.5, 0.35, 1, 0],
	"couch_white": [0.42, 0.4, 1.2, 0],
	"couch_grey": [0.95, 0.1, 2, 0],
	"couch_blue": [0.95, 0.1, 2, 0],
	"chair_black": [0.5, 0.35, 0.8, 0],
	"whiteboard": [0.18, 0.55, 0.3, 0],
	"macbook_silver": [0.3, 0.6, 0.2, 0],
	"macbook_screen": [0.08, 0.6, 0, 0],
	"window_glass": [0.05, 0.6, 0, 0],
	"window_frame": [0.5, 0.3, 0.3, 0.07],
	"window_sill": [0.45, 0.35, 0.6, 0.1],
	"lantern_metal": [0.35, 0.6, 0.4, 0],
	"ceiling_light_housing": [0.5, 0.4, 0.3, 0],
	"ceiling_light_louver": [0.2, 0.7, 0.3, 0],
	"gutter": [0.4, 0.5, 0.4, 0.1],
	"grate": [0.45, 0.5, 0.4, 0.07],
	"cellar_floor": [0.5, 0.4, 1.8, 0.55],
	"cellar_wall": [0.95, 0.12, 2.4, 0.6],
	"cellar_ceiling": [0.95, 0.1, 1.8, 0.5],
}
var _grime_tex: Texture2D


func _apply_surface_props(mat: ShaderMaterial, mat_id: String) -> void:
	var p: Array = SURFACE_PROPS.get(mat_id, [0.85, 0.25, 1.0, 0.08])
	mat.set_shader_parameter("roughness", float(p[0]))
	mat.set_shader_parameter("specular", float(p[1]))
	mat.set_shader_parameter("bump_strength", float(p[2]))
	mat.set_shader_parameter("grime_amount", float(p[3]))
	if float(p[3]) > 0.0:
		mat.set_shader_parameter("grime_texture", _get_grime_texture())
	var sp: Array = SPLAT_PROPS.get(mat_id, [])
	if not sp.is_empty():
		mat.set_shader_parameter("splat_mask", load(SPLAT_DIR + "splat_mask.png"))
		if str(sp[0]) != "":
			mat.set_shader_parameter("splat_texture", load(SPLAT_DIR + str(sp[0]) + ".png"))
			mat.set_shader_parameter("splat_amount", float(sp[1]))
			mat.set_shader_parameter("splat_scale", float(sp[2]))
			mat.set_shader_parameter("splat_up_only", 1.0 if sp.size() > 4 and bool(sp[4]) else 0.0)
		if float(sp[3]) > 0.0:
			mat.set_shader_parameter("snow_texture", load(SPLAT_DIR + "snow_ground.png"))
			mat.set_shader_parameter("snow_amount", float(sp[3]))


const SPLAT_DIR := "res://assets/textures/splat/"
## id: [layer texture ("" = none), coverage, repeats per metre, snow on top, layer on floors only]
const SPLAT_PROPS: Dictionary = {
	"exterior": ["brick", 0.16, 0.9, 0.75],
	"cellar_wall": ["brick", 0.4, 0.9, 0.0],
	"roof": ["", 0.0, 0.0, 0.95],
	"courtyard_exterior": ["cobbles", 0.92, 0.55, 0.6, true],
	"courtyard_deck": ["", 0.0, 0.0, 0.55],
	"courtyard_bench": ["", 0.0, 0.0, 0.5],
}


func _get_grime_texture() -> Texture2D:
	if _grime_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.012
		noise.fractal_octaves = 5
		noise.seed = 1337
		var nt := NoiseTexture2D.new()
		nt.width = 512
		nt.height = 512
		nt.seamless = true
		nt.generate_mipmaps = true
		nt.noise = noise
		_grime_tex = nt
	return _grime_tex


func _load_albedo_texture(path: String) -> Texture2D:
	# Cutout glass must keep source alpha — imported VRAM textures often flatten it.
	if path.ends_with("window_glass.png"):
		var glass_abs := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(glass_abs):
			var glass_img := Image.new()
			if glass_img.load(glass_abs) == OK:
				glass_img.generate_mipmaps()
				return ImageTexture.create_from_image(glass_img)
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	var abs_path := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.new()
	if img.load(abs_path) != OK:
		return null
	# Crunch toward PS1 texel density while assets are still hi-res sources.
	var target := 256
	if img.get_width() > target or img.get_height() > target:
		img.resize(target, target, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
