extends Control
class_name MainMenu

## Title screen, GTA IV style: full-bleed slideshow, big logo on the right, entries in a row on a solid bottom bar.
## The focused entry is bright and slides right a few pixels; nothing else.

const MAIN_SCENE := "res://scenes/Main.tscn"
## Slideshow stills (rendered from the level by tools/menu_shots.gd):
## [path, snow, pan direction, exposure]. Each holds SLIDE_HOLD s with a slow push-in,
## then crossfades into the next over SLIDE_FADE s.
const SLIDES := [
	["res://assets/ui/menu/slide_1.jpg", false, Vector2(0.012, 0.0), 1.0],    # vacuum in the corridor
	["res://assets/ui/menu/slide_2.jpg", false, Vector2(0.0, -0.008), 1.25],   # Mr. T in the doorway
	["res://assets/ui/menu/slide_4.jpg", false, Vector2(0.0, 0.006), 2.2],    # figure in the basement
	["res://assets/ui/menu/slide_5.jpg", true, Vector2(0.01, -0.006), 1.5],   # the courtyard at night
]
const SLIDE_HOLD := 7.0
const SLIDE_FADE := 1.8
const BG_SHADER := "res://shaders/menu_pixel_bg.gdshader"

const C_ON := Color(0.95, 0.93, 0.88)
const C_OFF := Color(0.42, 0.41, 0.4)
const C_SEL := PixelUI.C_ACCENT              # selected entry: the HUD accent
const C_ITEM := Color(0.78, 0.77, 0.74)       # other entries
const C_INK := Color(0.07, 0.07, 0.08)
## Layout grid (1280x720 canvas): one left margin for everything, a solid
## bottom bar with the entries in a row, the logo on the right.
const MARGIN := 40.0
const BAR_H := 78.0
const ITEM_GAP := 34.0

## [label, action] — CONTINUE is prepended in _ready when a save exists.
var ENTRIES := [
	["NEW GAME", "new"],
	["FREE ROAM", "roam"],
	["OPTIONS", "options"],
	["QUIT", "quit"],
]

var _layers: Array[TextureRect] = []   # [under, over]
var _slide_i := 0
var _slide_age := 0.0
var _under_age := 0.0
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
	if ga and ga.has_method("music_play"):
		ga.call("music_play", ga.THEME, 3.0)      # the intro had its own (Broken Tape)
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
	_update_slides(delta)


## Typed on the title screen, this opens the hidden Arbes Music Pack.
const SECRET := "arbes"
var _typed := ""


func _input(event: InputEvent) -> void:
	if _busy or _in_options:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var ch := char((event as InputEventKey).unicode).to_lower()
		if ch != "" and ch >= "a" and ch <= "z":
			_typed = (_typed + ch).right(SECRET.length())
			if _typed == SECRET:
				_typed = ""
				_open_music_pack()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):
		_set_focus(posmod(_focus + 1, _rows.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):
		_set_focus(posmod(_focus - 1, _rows.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_activate(_focus)
		get_viewport().set_input_as_handled()


# --- Slideshow ---------------------------------------------------------------------

func _set_slide(layer: TextureRect, i: int, fade: float) -> void:
	var sl: Array = SLIDES[i]
	layer.texture = load(str(sl[0]))
	var m := layer.material as ShaderMaterial
	m.set_shader_parameter("snow_amt", 1.0 if bool(sl[1]) else 0.0)
	m.set_shader_parameter("fade", fade)
	m.set_shader_parameter("exposure", float(sl[3]))
	layer.set_meta("pan", sl[2])
	layer.visible = true


func _kenburns(layer: TextureRect, age: float) -> void:
	var k := clampf(age / (SLIDE_HOLD + SLIDE_FADE * 2.0), 0.0, 1.0)
	var m := layer.material as ShaderMaterial
	m.set_shader_parameter("zoom", 1.0 + 0.07 * k)
	m.set_shader_parameter("pan", (layer.get_meta("pan", Vector2.ZERO) as Vector2) * (k - 0.5) * 2.0)


func _update_slides(delta: float) -> void:
	if _layers.is_empty():
		return
	_slide_age += delta
	_kenburns(_layers[0], _slide_age)
	if _layers[1].visible:
		# Crossfading: the over layer holds the next slide.
		_under_age += delta
		_kenburns(_layers[1], _under_age)
		var a := clampf(_under_age / SLIDE_FADE, 0.0, 1.0)
		(_layers[1].material as ShaderMaterial).set_shader_parameter("fade", a)
		if a >= 1.0:
			# Swap: the over layer becomes the base.
			_set_slide(_layers[0], _slide_i, 1.0)
			_slide_age = _under_age
			_layers[1].visible = false
	elif _slide_age >= SLIDE_HOLD + SLIDE_FADE:
		_slide_i = (_slide_i + 1) % SLIDES.size()
		_under_age = 0.0
		_set_slide(_layers[1], _slide_i, 0.0)


# --- Build -----------------------------------------------------------------------

func _build() -> void:
	for i in 2:
		var layer := TextureRect.new()
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load(BG_SHADER)
		layer.material = m
		add_child(layer)
		_layers.append(layer)
	_slide_i = 0   # always open on the vacuum
	_set_slide(_layers[0], _slide_i, 1.0)
	_layers[1].visible = false

	# Big logo on the right half, centred in the space above the bar.
	_logo = TextureRect.new()
	_logo.texture = PixelUI.tex("logo_pixel.png")
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_SCALE
	_logo.size = _logo.texture.get_size() * 3.0
	_logo.position = Vector2(1280 - MARGIN * 2.0 - _logo.size.x, (720 - BAR_H) * 0.36 - _logo.size.y * 0.5).round()
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade_behind(_logo))
	add_child(_logo)

	# Solid bottom bar with the entries in a row.
	var bar := ColorRect.new()
	bar.color = Color(0.0, 0.0, 0.0, 1.0)
	bar.position = Vector2(0, 720 - BAR_H)
	bar.size = Vector2(1280, BAR_H)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_build_list(Vector2(MARGIN, 720 - BAR_H))

	_blackout = ColorRect.new()
	_blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blackout.color = Color(0, 0, 0, 1)
	_blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blackout)


## Soft dark pool behind the logo so it reads on bright slides too.
func _shade_behind(c: Control) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.55))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 64
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.size = c.size * Vector2(1.5, 2.2)
	t.position = c.position + c.size * 0.5 - t.size * 0.5
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _build_list(at: Vector2) -> void:
	_board = HBoxContainer.new()
	(_board as HBoxContainer).add_theme_constant_override("separation", int(ITEM_GAP))
	(_board as HBoxContainer).alignment = BoxContainer.ALIGNMENT_BEGIN
	_board.position = at
	_board.size = Vector2(1280 - MARGIN * 2.0, BAR_H)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_board)
	var empty := StyleBoxEmpty.new()
	for i in ENTRIES.size():
		var row := Button.new()
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		row.size_flags_vertical = Control.SIZE_FILL
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			row.add_theme_stylebox_override(st, empty)
		var name_l := PixelUI.label(str(ENTRIES[i][0]).capitalize(), 3, C_ITEM)
		name_l.set_anchors_preset(Control.PRESET_FULL_RECT)
		name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name_l)
		_board.add_child(row)
		# Width from the real font metrics once the label has its theme.
		(func (): row.custom_minimum_size = Vector2(name_l.get_minimum_size().x, BAR_H)).call_deferred()
		row.mouse_entered.connect(func (): _set_focus(i))
		row.pressed.connect(func (): _activate(i))
		_rows.append(row)
		_names.append(name_l)
		_slide_tw.append(null)
	# Save details, right-aligned in the bar (only while Continue is focused).
	var sg := get_node_or_null("/root/SaveGame")
	if sg and str(ENTRIES[0][1]) == "continue":
		_save_info = PixelUI.label(str(sg.call("describe")), 1, C_ITEM)
		_save_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_save_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_save_info.position = Vector2(640, 720 - BAR_H)
		_save_info.size = Vector2(640 - MARGIN, BAR_H)
		add_child(_save_info)
	_set_focus(0, true)


func _set_focus(i: int, silent: bool = false) -> void:
	if not silent and i != _focus:
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("play", "switch", null, -18.0, 1.6)
	_focus = i
	for k in _rows.size():
		_names[k].add_theme_color_override("font_color", C_SEL if k == i else C_ITEM)
	if _save_info:
		_save_info.visible = str(ENTRIES[i][1]) == "continue"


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


func _open_music_pack() -> void:
	_in_options = true
	_board.visible = false
	_logo.visible = false
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "switch", null, -12.0, 0.8)
	if _save_info:
		_save_info.visible = false
	var pack := MusicPack.new()
	pack.closed.connect(func ():
		_in_options = false
		_board.visible = true
		_logo.visible = true
		_set_focus(_focus, true)
	)
	add_child(pack)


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
