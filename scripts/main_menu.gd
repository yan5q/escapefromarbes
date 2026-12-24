extends Control
class_name MainMenu

## Title screen: the building's lobby tenant board. A black felt letter board
## in an aluminium frame lists the menu as if they were firms in the house —
## NEW GAME is on the 3rd floor, OPTIONS lives in the cellar, QUIT is the exit.
## Behind it the courtyard photo is crushed to dithered pixels with snow.

const MAIN_SCENE := "res://scenes/Main.tscn"
const BG_PATH := "res://assets/textures/exterior/courtyard_night_ref.jpg"
const BG_SHADER := "res://shaders/menu_pixel_bg.gdshader"

const C_LETTER := Color(0.93, 0.91, 0.86)
const C_LETTER_DIM := Color(0.6, 0.58, 0.55)
const C_TAG := Color(0.62, 0.6, 0.56)
const C_ARROW := Color(0.86, 0.22, 0.16)
const BOARD_W := 520.0
const ROW_H := 42.0

## [label, tag, action]
const ENTRIES := [
	["NEW GAME", "3. PATRO", "new"],
	["FREE ROAM", "DVŮR", "roam"],
	["OPTIONS", "SKLEP", "options"],
	["QUIT", "VÝCHOD", "quit"],
]

var _bg: TextureRect
var _bg_mat: ShaderMaterial
var _logo: TextureRect
var _board: Control
var _rows: Array[Button] = []
var _arrows: Array[Label] = []
var _names: Array[Label] = []
var _tags: Array[Label] = []
var _blackout: ColorRect
var _busy := false
var _in_options := false
var _focus := 0
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build()
	_play_intro()


func _process(delta: float) -> void:
	_t += delta
	if _bg_mat:
		_bg_mat.set_shader_parameter("drift", sin(_t * 0.03) * 0.025)
	# Arrow bobs one art pixel, like a loose plastic letter.
	for i in _arrows.size():
		_arrows[i].position.x = 0.0 + (2.0 if (i == _focus and fmod(_t, 1.0) < 0.5) else 0.0)


func _input(event: InputEvent) -> void:
	if _busy or _in_options:
		return
	if event.is_action_pressed("ui_down"):
		_set_focus(posmod(_focus + 1, _rows.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		_set_focus(posmod(_focus - 1, _rows.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_activate(_focus)
		get_viewport().set_input_as_handled()


# --- Build -----------------------------------------------------------------------

func _build() -> void:
	_bg = TextureRect.new()
	_bg.texture = load(BG_PATH)
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_mat = ShaderMaterial.new()
	_bg_mat.shader = load(BG_SHADER)
	_bg.material = _bg_mat
	add_child(_bg)

	# Left wash so the board reads against the photo.
	var wash := ColorRect.new()
	wash.color = Color(0.01, 0.012, 0.02, 0.45)
	wash.position = Vector2.ZERO
	wash.size = Vector2(640, 720)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)

	_logo = TextureRect.new()
	_logo.texture = PixelUI.tex("logo_pixel.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.size = _logo.texture.get_size() * 3.0
	_logo.position = Vector2(60, 48)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)

	_build_board(Vector2(60, 48 + _logo.size.y + 26))

	var foot := PixelUI.label("W/S VYBRAT   ENTER POTVRDIT   ESC ZPĚT", 2, Color(0.5, 0.48, 0.44))
	foot.position = Vector2(60, 720 - 40)
	add_child(foot)
	var ver := PixelUI.label("V0.2", 2, Color(0.4, 0.38, 0.35))
	ver.position = Vector2(1280 - 100, 18)
	add_child(ver)

	_blackout = ColorRect.new()
	_blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout.color = Color(0, 0, 0, 1)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blackout)


func _build_board(at: Vector2) -> void:
	var rows_h := ROW_H * ENTRIES.size()
	var h := 18.0 + 44.0 + rows_h + 20.0
	_board = Control.new()
	_board.position = at
	_board.size = Vector2(BOARD_W, h)
	add_child(_board)
	# Shadow under the board.
	var sh := ColorRect.new()
	sh.color = Color(0, 0, 0, 0.45)
	sh.position = Vector2(9, 9)
	sh.size = _board.size
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(sh)
	var felt := TextureRect.new()
	felt.texture = PixelUI.tex("board_felt.png")
	felt.stretch_mode = TextureRect.STRETCH_TILE
	felt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	felt.position = Vector2(12, 12)
	felt.size = _board.size - Vector2(24, 24)
	felt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(felt)
	var frame := PixelUI.patch("board_frame.png", 15)
	frame.draw_center = false
	frame.size = _board.size
	_board.add_child(frame)

	var head := PixelUI.label("ARBES · NÁJEMNÍCI", 2, C_TAG)
	head.position = Vector2(34, 30)
	_board.add_child(head)
	var floor_lbl := PixelUI.label("PATRO", 2, C_TAG)
	floor_lbl.position = Vector2(BOARD_W - 34 - 60, 30)
	floor_lbl.size = Vector2(60, 20)
	floor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_board.add_child(floor_lbl)

	for i in ENTRIES.size():
		var e: Array = ENTRIES[i]
		var row := Button.new()
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		row.position = Vector2(24, 18 + 44 + i * ROW_H)
		row.size = Vector2(BOARD_W - 48, ROW_H)
		var empty := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "focus", "disabled"]:
			row.add_theme_stylebox_override(s, empty)
		_board.add_child(row)
		var arrow := PixelUI.label("►", 3, C_ARROW)
		arrow.position = Vector2(0, 6)
		row.add_child(arrow)
		var name_l := PixelUI.label(str(e[0]), 3, C_LETTER_DIM)
		name_l.position = Vector2(30, 6)
		row.add_child(name_l)
		var tag := PixelUI.label(str(e[1]), 2, C_TAG)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tag.size = Vector2(160, 20)
		tag.position = Vector2(row.size.x - 170, 13)
		row.add_child(tag)
		row.mouse_entered.connect(func (): _set_focus(i))
		row.pressed.connect(func (): _activate(i))
		_rows.append(row)
		_arrows.append(arrow)
		_names.append(name_l)
		_tags.append(tag)
	_set_focus(0, true)


func _set_focus(i: int, silent: bool = false) -> void:
	if not silent and i != _focus:
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("play", "switch", null, -18.0, 1.6)
	_focus = i
	for k in _rows.size():
		var on := k == i
		_arrows[k].visible = on
		_names[k].add_theme_color_override("font_color", C_LETTER if on else C_LETTER_DIM)
		_tags[k].add_theme_color_override("font_color", C_LETTER if on else C_TAG)


func _activate(i: int) -> void:
	if _busy or _in_options:
		return
	match str(ENTRIES[i][2]):
		"new":
			_start(false)
		"roam":
			_start(true)
		"options":
			_open_options()
		"quit":
			_quit()


# --- Flow ------------------------------------------------------------------------

func _play_intro() -> void:
	_board.modulate.a = 0.0
	_logo.modulate.a = 0.0
	for r in _rows:
		r.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_blackout, "color:a", 0.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func (): _blackout.visible = false)
	tw.parallel().tween_property(_logo, "modulate:a", 1.0, 0.6).set_delay(0.2)
	tw.parallel().tween_property(_board, "modulate:a", 1.0, 0.4).set_delay(0.4)
	# Letters pop onto the board row by row.
	for k in _rows.size():
		tw.tween_property(_rows[k], "modulate:a", 1.0, 0.0).set_delay(0.09)


func _start(free_roam: bool) -> void:
	_busy = true
	_blackout.visible = true
	_blackout.color = Color(0, 0, 0, 0)
	var tw := create_tween()
	tw.tween_property(_blackout, "color:a", 1.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(func ():
		var session := get_node_or_null("/root/GameSession")
		if session:
			if free_roam:
				session.start_free_roam()
			else:
				session.start_story()
			return
		get_tree().change_scene_to_file(MAIN_SCENE)
	)


func _quit() -> void:
	_busy = true
	_blackout.visible = true
	_blackout.color = Color(0, 0, 0, 0)
	var tw := create_tween()
	tw.tween_property(_blackout, "color:a", 1.0, 0.4)
	tw.tween_callback(func (): get_tree().quit())


func _open_options() -> void:
	_in_options = true
	var menu := SettingsMenu.new()
	menu.closed.connect(func ():
		_in_options = false
	)
	add_child(menu)
