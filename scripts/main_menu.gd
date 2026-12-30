extends Control
class_name MainMenu

## Title screen: logo and a plain text list over the dithered courtyard photo.
## The focused entry is bright and slides right a few pixels; nothing else.

const MAIN_SCENE := "res://scenes/Main.tscn"
const BG_PATH := "res://assets/textures/exterior/courtyard_night_ref.jpg"
const BG_SHADER := "res://shaders/menu_pixel_bg.gdshader"

const C_ON := Color(0.95, 0.93, 0.88)
const C_OFF := Color(0.42, 0.41, 0.4)
const ROW_H := 40.0
const SLIDE := 10.0

## [label, action] — CONTINUE is prepended in _ready when a save exists.
var ENTRIES := [
	["NEW GAME", "new"],
	["FREE ROAM", "roam"],
	["OPTIONS", "options"],
	["QUIT", "quit"],
]

var _bg: TextureRect
var _bg_mat: ShaderMaterial
var _logo: TextureRect
var _board: Control
var _rows: Array[Button] = []
var _names: Array[Label] = []
var _slide_tw: Array = []
var _blackout: ColorRect
var _busy := false
var _in_options := false
var _focus := 0
var _t := 0.0
var _save_info: Label


func _ready() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga and ga.has_method("music_start"):
		ga.call("music_start")
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sg := get_node_or_null("/root/SaveGame")
	if sg and sg.call("has_save"):
		ENTRIES.push_front(["CONTINUE", "continue"])
	_build()
	_play_intro()


func _process(delta: float) -> void:
	_t += delta
	if _bg_mat:
		_bg_mat.set_shader_parameter("drift", sin(_t * 0.03) * 0.025)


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

	# Soft left-to-right shade so the text reads; no hard panel edge.
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.88))
	grad.set_color(1, Color(0, 0, 0, 0.0))
	grad.add_point(0.5, Color(0, 0, 0, 0.62))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 4
	var wash := TextureRect.new()
	wash.texture = gt
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wash.position = Vector2.ZERO
	wash.size = Vector2(900, 720)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)

	_logo = TextureRect.new()
	_logo.texture = PixelUI.tex("logo_pixel.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.size = _logo.texture.get_size() * 3.0
	_logo.position = Vector2(84, 150)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)

	_build_list(Vector2(96, _logo.position.y + _logo.size.y + 56))

	var ver := PixelUI.label("V0.2", 1, Color(0.42, 0.41, 0.4))
	ver.position = Vector2(1280 - 48, 720 - 26)
	add_child(ver)

	_blackout = ColorRect.new()
	_blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout.color = Color(0, 0, 0, 1)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blackout)


func _build_list(at: Vector2) -> void:
	_board = Control.new()
	_board.position = at
	_board.size = Vector2(420, ROW_H * ENTRIES.size())
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	var empty := StyleBoxEmpty.new()
	for i in ENTRIES.size():
		var row := Button.new()
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		row.position = Vector2(-12, i * ROW_H)
		row.size = Vector2(360, ROW_H)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			row.add_theme_stylebox_override(st, empty)
		_board.add_child(row)
		var name_l := PixelUI.label(str(ENTRIES[i][0]), 3, C_OFF)
		name_l.position = Vector2(12, 5)
		row.add_child(name_l)
		row.mouse_entered.connect(func (): _set_focus(i))
		row.pressed.connect(func (): _activate(i))
		_rows.append(row)
		_names.append(name_l)
		_slide_tw.append(null)
		if str(ENTRIES[i][1]) == "continue":
			# Where the save is: small, dim, beside the entry.
			var sg := get_node_or_null("/root/SaveGame")
			_save_info = PixelUI.label(str(sg.call("describe")) if sg else "", 1, C_OFF)
			_save_info.position = Vector2(12, ROW_H - 6)
			row.add_child(_save_info)
	if _save_info:
		# Push the rest of the list down to make room for the caption.
		for k in range(1, _rows.size()):
			_rows[k].position.y += 14
	_set_focus(0, true)


func _set_focus(i: int, silent: bool = false) -> void:
	if not silent and i != _focus:
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("play", "switch", null, -18.0, 1.6)
	_focus = i
	for k in _rows.size():
		var on := k == i
		var l := _names[k]
		l.add_theme_color_override("font_color", C_ON if on else C_OFF)
		var target := 12.0 + (SLIDE if on else 0.0)
		if _slide_tw[k]:
			(_slide_tw[k] as Tween).kill()
		if silent:
			l.position.x = target
		else:
			var tw := create_tween()
			tw.tween_property(l, "position:x", target, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_slide_tw[k] = tw


func _activate(i: int) -> void:
	if _busy or _in_options:
		return
	match str(ENTRIES[i][1]):
		"continue":
			_start(false, true)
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
	tw.parallel().tween_property(_board, "modulate:a", 1.0, 0.01).set_delay(0.4)
	for k in _rows.size():
		tw.parallel().tween_property(_rows[k], "modulate:a", 1.0, 0.35).set_delay(0.45 + k * 0.07)


func _start(free_roam: bool, resume: bool = false) -> void:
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
			elif resume:
				session.continue_story()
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
	_board.visible = false
	_logo.visible = false
	var menu := SettingsMenu.new()
	menu.closed.connect(func ():
		_in_options = false
		_board.visible = true
		_logo.visible = true
	)
	add_child(menu)
