extends Control
class_name SettingsMenu

## Full settings overlay, generated from GraphicsSettings.DEFS. Usable from the
## main menu and from the pause menu (runs while the tree is paused).
## Mouse: click a value to step forward, right-click to step back.
## Keys / pad: up-down to move, left-right to change, Esc to close.

signal closed

const FONT_PIXEL := "res://assets/fonts/GeistPixel-Square.ttf"
const FONT_MONO := "res://assets/fonts/GeistMono-Regular.ttf"
const C_TEXT := Color(0.78, 0.74, 0.64)
const C_HOT := Color(1.0, 0.95, 0.84)
const C_DIM := Color(0.45, 0.42, 0.37)
const C_ACCENT := Color(0.86, 0.66, 0.4)

var _gs: Node
var _font_pixel: Font
var _font_mono: Font
var _tab_buttons: Dictionary = {}
var _pages: Dictionary = {}
var _value_widgets: Dictionary = {}  # key -> {kind, button|slider, label, row_label}
var _hint: Label
var _current_tab := ""
var _back_btn: Button
var _reset_btn: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gs = get_node_or_null("/root/GraphicsSettings")
	_font_pixel = load(FONT_PIXEL) as Font
	_font_mono = load(FONT_MONO) as Font
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	if _gs:
		_gs.changed.connect(_on_setting_changed)
	_show_tab(GraphicsSettings_TABS()[0])
	_play_open()


func GraphicsSettings_TABS() -> Array:
	return _gs.TABS if _gs else []


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
		return
	# Left / right on a focused value changes it.
	var f := get_viewport().gui_get_focus_owner()
	if f is Button and f.has_meta("setting_key"):
		if event.is_action_pressed("ui_left"):
			_step(str(f.get_meta("setting_key")), -1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_right"):
			_step(str(f.get_meta("setting_key")), 1)
			get_viewport().set_input_as_handled()
	# Q / E or page keys flip tabs.
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_Q or k == KEY_PAGEUP:
			_cycle_tab(-1)
			get_viewport().set_input_as_handled()
		elif k == KEY_E or k == KEY_PAGEDOWN:
			_cycle_tab(1)
			get_viewport().set_input_as_handled()


func close() -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 0.0, 0.16)
	tw.tween_callback(func ():
		closed.emit()
		queue_free()
	)


# --- Construction -------------------------------------------------------------------

func _build() -> void:
	var scrim := ColorRect.new()
	scrim.color = Color(0.0, 0.0, 0.01, 0.78)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(860, 600)
	card.add_theme_stylebox_override("panel", PixelUI.stylebox("panel.png", 8, Vector2(8, 8)))
	card.self_modulate = Color(1, 1, 1, 1)
	center.add_child(card)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 34)
	margin.add_theme_constant_override("margin_top", 26)
	margin.add_theme_constant_override("margin_bottom", 22)
	card.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	var title := Label.new()
	title.text = "SETTINGS"
	_style_label(title, _font_pixel, 24, C_HOT)
	vb.add_child(title)

	var rule := ColorRect.new()
	rule.color = Color(0.72, 0.66, 0.52, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 26)
	vb.add_child(tabs)
	for t in GraphicsSettings_TABS():
		var b := _flat_button(str(t), 15)
		b.pressed.connect(_show_tab.bind(str(t)))
		tabs.add_child(b)
		_tab_buttons[t] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pages)

	for t in GraphicsSettings_TABS():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 6)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pages.add_child(page)
		_pages[t] = page
	if _gs:
		for d in _gs.DEFS:
			_add_row(_pages[d["tab"]], d)

	var rule2 := ColorRect.new()
	rule2.color = Color(0.72, 0.66, 0.52, 0.18)
	rule2.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule2)

	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 34)
	_style_label(_hint, _font_mono, 12, C_DIM)
	vb.add_child(_hint)

	var foot := HBoxContainer.new()
	vb.add_child(foot)
	var keys := Label.new()
	keys.text = "←/→ change   Q/E tab   ESC back"
	_style_label(keys, _font_mono, 11, C_DIM)
	foot.add_child(keys)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)
	_reset_btn = _flat_button("RESET", 16)
	_reset_btn.pressed.connect(func (): if _gs: _gs.reset_defaults())
	foot.add_child(_reset_btn)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(28, 0)
	foot.add_child(gap)
	_back_btn = _flat_button("BACK", 16)
	_back_btn.pressed.connect(close)
	foot.add_child(_back_btn)


func _add_row(page: VBoxContainer, d: Dictionary) -> void:
	var key: String = d["key"]
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 30)
	page.add_child(row)
	var label := Label.new()
	label.text = str(d["label"])
	label.custom_minimum_size = Vector2(360, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(label, _font_pixel, 15, C_TEXT)
	row.add_child(label)

	var hint := str(d.get("hint", ""))
	if d["kind"] == "choice":
		var b := _flat_button("", 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(320, 0)
		b.set_meta("setting_key", key)
		b.pressed.connect(_step.bind(key, 1))
		b.gui_input.connect(func (ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				_step(key, -1)
		)
		b.focus_entered.connect(_on_row_focus.bind(label, hint, true))
		b.focus_exited.connect(_on_row_focus.bind(label, hint, false))
		b.mouse_entered.connect(func (): b.grab_focus())
		row.add_child(b)
		_value_widgets[key] = {"kind": "choice", "button": b, "label": label}
	else:
		var s := HSlider.new()
		s.min_value = float(d["min"])
		s.max_value = float(d["max"])
		s.step = float(d["step"])
		s.custom_minimum_size = Vector2(240, 0)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_slider(s)
		var val := Label.new()
		val.custom_minimum_size = Vector2(70, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_style_label(val, _font_mono, 13, C_TEXT)
		s.value_changed.connect(func (v: float):
			if _gs:
				_gs.set_value(key, v)
			_refresh_value(key)
		)
		s.focus_entered.connect(_on_row_focus.bind(label, hint, true))
		s.focus_exited.connect(_on_row_focus.bind(label, hint, false))
		s.mouse_entered.connect(func (): s.grab_focus())
		row.add_child(s)
		row.add_child(val)
		_value_widgets[key] = {"kind": "slider", "slider": s, "value": val, "label": label}
	_refresh_value(key)


# --- Behaviour --------------------------------------------------------------------------

func _allowed_options(key: String) -> Array:
	var d: Dictionary = _gs.def_of(key)
	var idx: Array = []
	for i in (d["options"] as Array).size():
		if key == "upscaler" and i >= 3 and not _gs.metal_available():
			continue
		idx.append(i)
	return idx


func _step(key: String, dir: int) -> void:
	if _gs == null:
		return
	var allowed := _allowed_options(key)
	var cur := int(_gs.get_value(key))
	var pos := allowed.find(cur)
	if pos < 0:
		pos = 0
	pos = wrapi(pos + dir, 0, allowed.size())
	_gs.set_value(key, allowed[pos])
	_refresh_value(key)


func _on_setting_changed(key: String) -> void:
	if is_inside_tree():
		_refresh_value(key)


func _refresh_value(key: String) -> void:
	if _gs == null or not _value_widgets.has(key):
		return
	var w: Dictionary = _value_widgets[key]
	var d: Dictionary = _gs.def_of(key)
	var v = _gs.get_value(key)
	if w["kind"] == "choice":
		var opts: Array = d["options"]
		var txt := str(opts[clampi(int(v), 0, opts.size() - 1)])
		(w["button"] as Button).text = "‹  %s  ›" % txt
	else:
		var s: HSlider = w["slider"]
		s.set_value_no_signal(float(v))
		var shown := float(v) * float(d.get("fmt_mul", 1.0))
		var fmt := str(d.get("fmt", "%.2f"))
		(w["value"] as Label).text = fmt % (int(round(shown)) if fmt.contains("%d") else shown)


func _on_row_focus(label: Label, hint: String, on: bool) -> void:
	label.add_theme_color_override("font_color", C_HOT if on else C_TEXT)
	if on:
		_hint.text = hint


func _show_tab(t: String) -> void:
	_current_tab = t
	for k in _pages:
		(_pages[k] as Control).visible = k == t
	for k in _tab_buttons:
		var b: Button = _tab_buttons[k]
		b.add_theme_color_override("font_color", C_ACCENT if k == t else C_DIM)
	_hint.text = ""
	# Focus the first value on this page.
	var page: VBoxContainer = _pages[t]
	for row in page.get_children():
		for c in row.get_children():
			if c is Button or c is HSlider:
				(c as Control).grab_focus.call_deferred()
				return


func _cycle_tab(dir: int) -> void:
	var tabs := GraphicsSettings_TABS()
	var i := tabs.find(_current_tab)
	_show_tab(str(tabs[wrapi(i + dir, 0, tabs.size())]))


func _play_open() -> void:
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# --- Styling ----------------------------------------------------------------------------

func _style_label(l: Label, _font: Font, size: int, col: Color) -> void:
	PixelUI.style(l, 3 if size >= 22 else 2, col)


func _flat_button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, empty)
	PixelUI.style(b, 3 if size >= 22 else 2, C_TEXT)
	b.add_theme_color_override("font_hover_color", C_HOT)
	b.add_theme_color_override("font_focus_color", C_HOT)
	b.add_theme_color_override("font_pressed_color", C_ACCENT)
	return b


func _style_slider(s: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.72, 0.66, 0.52, 0.22)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var fill := StyleBoxFlat.new()
	fill.bg_color = C_ACCENT.darkened(0.15)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var g := GradientTexture2D.new()
	g.width = 10
	g.height = 16
	var grad := Gradient.new()
	grad.set_color(0, C_HOT)
	grad.set_color(1, C_HOT)
	g.gradient = grad
	s.add_theme_icon_override("grabber", g)
	s.add_theme_icon_override("grabber_highlight", g)
