extends Control
class_name SettingsMenu

## Full settings overlay, generated from GraphicsSettings.DEFS. Usable from the
## main menu and from the pause menu (runs while the tree is paused).
## Mouse: click a value to step forward, right-click to step back.
## Keys / pad: up-down to move, left-right to change, Esc to close.

signal closed

const FONT_PIXEL := "res://assets/fonts/GeistPixel-Square.ttf"
const FONT_MONO := "res://assets/fonts/GeistMono-Regular.ttf"
const C_TEXT := Color(0.7, 0.69, 0.66)
const C_HOT := Color(0.96, 0.94, 0.89)
const C_DIM := Color(0.44, 0.43, 0.41)
const C_ACCENT := PixelUI.C_ACCENT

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
var _root: Control
var _page_title: Label
var _tab_bars: Dictionary = {}
var _tab_tweens: Dictionary = {}

const LEFT_X := 96.0
const PAGE_X := 400.0
const PAGE_W := 784.0
const ROW_H := 38.0

## Embedded mode (the pause menu's Display / Graphics tabs): only the rows of
## these GraphicsSettings tabs, one scrolling page with section headings, no
## scrim, title, tab list or footer. The host owns Esc and tab switching.
var embed_tabs: Array = []
var embed_size := Vector2(PAGE_W, 400)


static func embedded(tabs: Array, area: Vector2) -> SettingsMenu:
	var m := SettingsMenu.new()
	m.embed_tabs = tabs
	m.embed_size = area
	return m


func focus_first() -> void:
	for key in _value_widgets:
		var w: Dictionary = _value_widgets[key]
		var c: Control = w["button"] if w["kind"] == "choice" else w["slider"]
		c.grab_focus()
		return


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gs = get_node_or_null("/root/GraphicsSettings")
	_font_pixel = load(FONT_PIXEL) as Font
	_font_mono = load(FONT_MONO) as Font
	if not embed_tabs.is_empty():
		_build_embedded()
		if _gs:
			_gs.changed.connect(_on_setting_changed)
		return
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
	if not is_visible_in_tree():
		return
	if not embed_tabs.is_empty():
		# Embedded: only left / right on a focused choice; the host does the rest.
		var fo := get_viewport().gui_get_focus_owner()
		if fo is Button and fo.has_meta("setting_key") and is_ancestor_of(fo):
			if event.is_action_pressed("ui_left"):
				_step(str(fo.get_meta("setting_key")), -1)
				get_viewport().set_input_as_handled()
			elif event.is_action_pressed("ui_right"):
				_step(str(fo.get_meta("setting_key")), 1)
				get_viewport().set_input_as_handled()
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

func _build_embedded() -> void:
	size = embed_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(embed_size.x, embed_size.y - 44)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	scroll.add_child(page)
	for t in embed_tabs:
		if embed_tabs.size() > 1:
			var head := PixelUI.label(str(t).capitalize(), 2, C_DIM)
			head.custom_minimum_size = Vector2(0, 40)
			head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			page.add_child(head)
		if _gs:
			for d in _gs.DEFS:
				if d["tab"] == t:
					_add_row(page, d)
	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.position = Vector2(0, embed_size.y - 34)
	_hint.size = Vector2(embed_size.x, 30)
	PixelUI.style(_hint, 2, C_DIM)
	add_child(_hint)


func _build() -> void:
	# Full-screen layout, same language as the title screen: tabs as a text list
	# on the left, the page on the right, no floating card.
	var scrim := ColorRect.new()
	scrim.color = Color(0.0, 0.0, 0.01, 0.72)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0, 0, 0.75))
	grad.set_color(1, Color(0, 0, 0, 0.2))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 4
	var wash := TextureRect.new()
	wash.texture = gt
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var title := PixelUI.label("SETTINGS", 4, C_HOT)
	title.position = Vector2(LEFT_X, 84)
	_root.add_child(title)

	# Tabs: vertical list like the main menu.
	var y := 170.0
	for t in GraphicsSettings_TABS():
		var b := _flat_button(str(t), 15)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.position = Vector2(LEFT_X, y)
		b.size = Vector2(230, 36)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_show_tab.bind(str(t)))
		_root.add_child(b)
		_tab_buttons[t] = b
		var bar := ColorRect.new()
		bar.color = C_ACCENT
		bar.size = Vector2(3, 18)
		bar.position = Vector2(LEFT_X - 18, y + 9)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(bar)
		_tab_bars[t] = bar
		y += 40.0

	# Page column.
	_page_title = PixelUI.label("", 3, C_HOT)
	_page_title.position = Vector2(PAGE_X, 92)
	_root.add_child(_page_title)
	var rule := ColorRect.new()
	rule.color = Color(1, 1, 1, 0.1)
	rule.position = Vector2(PAGE_X, 140)
	rule.size = Vector2(PAGE_W, 1)
	_root.add_child(rule)

	for t in GraphicsSettings_TABS():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 0)
		page.position = Vector2(PAGE_X, 150)
		page.size = Vector2(PAGE_W, 0)
		_root.add_child(page)
		_pages[t] = page
	if _gs:
		for d in _gs.DEFS:
			_add_row(_pages[d["tab"]], d)

	_hint = Label.new()
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.position = Vector2(PAGE_X, 562)
	_hint.size = Vector2(PAGE_W, 40)
	PixelUI.style(_hint, 2, C_DIM)
	_root.add_child(_hint)

	# Footer: a hairline, key prompts as keycaps on the left, actions on the right.
	var rule2 := ColorRect.new()
	rule2.color = Color(1, 1, 1, 0.08)
	rule2.position = Vector2(LEFT_X, 630)
	rule2.size = Vector2(PAGE_X + PAGE_W - LEFT_X, 1)
	_root.add_child(rule2)
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 8)
	keys.position = Vector2(LEFT_X, 648)
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(keys)
	for pair in [["←→", "CHANGE"], ["Q", ""], ["E", "TAB"], ["ESC", "BACK"]]:
		keys.add_child(_keycap(str(pair[0])))
		if str(pair[1]) != "":
			var kl := PixelUI.label(str(pair[1]), 2, C_DIM)
			kl.custom_minimum_size = Vector2(0, 28)
			kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			keys.add_child(kl)
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(14, 0)
			keys.add_child(sp)
	_reset_btn = _flat_button("RESET", 16)
	_reset_btn.focus_mode = Control.FOCUS_NONE
	_reset_btn.pressed.connect(func (): if _gs: _gs.reset_defaults())
	_reset_btn.position = Vector2(PAGE_X + PAGE_W - 200, 646)
	_reset_btn.size = Vector2(90, 30)
	_root.add_child(_reset_btn)
	_back_btn = _flat_button("BACK", 16)
	_back_btn.focus_mode = Control.FOCUS_NONE
	_back_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_back_btn.pressed.connect(close)
	_back_btn.position = Vector2(PAGE_X + PAGE_W - 90, 646)
	_back_btn.size = Vector2(90, 30)
	_root.add_child(_back_btn)


func _keycap(text: String) -> Label:
	# Plain key name in the accent colour: no keycap backing behind it.
	var l := PixelUI.label(text, 2, PixelUI.C_ACCENT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _row_box(on: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06) if on else Color(0, 0, 0, 0)
	sb.border_color = Color(1, 1, 1, 0.05)
	sb.border_width_bottom = 1
	if on:
		sb.border_width_left = 3
		sb.border_color = C_ACCENT
		sb.border_width_bottom = 0
	sb.content_margin_left = 16
	sb.content_margin_right = 14
	return sb


func _add_row(page: VBoxContainer, d: Dictionary) -> void:
	var key: String = d["key"]
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PAGE_W, ROW_H)
	panel.add_theme_stylebox_override("panel", _row_box(false))
	page.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	var label := PixelUI.label(str(d["label"]), 2, C_TEXT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var hint := str(d.get("hint", ""))
	if d["kind"] == "choice":
		var b := _flat_button("", 15)
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.custom_minimum_size = Vector2(300, 0)
		b.set_meta("setting_key", key)
		b.pressed.connect(_step.bind(key, 1))
		b.gui_input.connect(func (ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				_step(key, -1)
		)
		b.focus_entered.connect(_on_row_focus.bind(panel, label, hint, true))
		b.focus_exited.connect(_on_row_focus.bind(panel, label, hint, false))
		b.mouse_entered.connect(func (): b.grab_focus())
		row.add_child(b)
		_value_widgets[key] = {"kind": "choice", "button": b, "label": label}
	else:
		var s := HSlider.new()
		s.min_value = float(d["min"])
		s.max_value = float(d["max"])
		s.step = float(d["step"])
		s.custom_minimum_size = Vector2(220, 0)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_style_slider(s)
		var val := PixelUI.label("", 2, C_TEXT)
		val.custom_minimum_size = Vector2(64, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		s.value_changed.connect(func (v: float):
			if _gs:
				_gs.set_value(key, v)
			_refresh_value(key)
		)
		s.focus_entered.connect(_on_row_focus.bind(panel, label, hint, true))
		s.focus_exited.connect(_on_row_focus.bind(panel, label, hint, false))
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
		(w["button"] as Button).text = "<   %s   >" % txt
	else:
		var s: HSlider = w["slider"]
		s.set_value_no_signal(float(v))
		var shown := float(v) * float(d.get("fmt_mul", 1.0))
		var fmt := str(d.get("fmt", "%.2f"))
		(w["value"] as Label).text = fmt % (int(round(shown)) if fmt.contains("%d") else shown)


func _on_row_focus(panel: PanelContainer, label: Label, hint: String, on: bool) -> void:
	label.add_theme_color_override("font_color", C_HOT if on else C_TEXT)
	panel.add_theme_stylebox_override("panel", _row_box(on))
	if on:
		_hint.text = hint.substr(0, 1).to_upper() + hint.substr(1)


func _show_tab(t: String) -> void:
	_current_tab = t
	for k in _pages:
		(_pages[k] as Control).visible = k == t
	for k in _tab_buttons:
		var b: Button = _tab_buttons[k]
		var on: bool = k == t
		b.add_theme_color_override("font_color", C_HOT if on else C_DIM)
		(_tab_bars[k] as ColorRect).visible = on
		if _tab_tweens.has(k) and _tab_tweens[k]:
			(_tab_tweens[k] as Tween).kill()
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(b, "position:x", LEFT_X + (10.0 if on else 0.0), 0.12)
		_tab_tweens[k] = tw
	if _page_title:
		_page_title.text = t
	_hint.text = ""
	# Focus the first value on this page.
	var page: VBoxContainer = _pages[t]
	for panel in page.get_children():
		for row in panel.get_children():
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
	if _root:
		_root.position.x = 14.0
		tw.parallel().tween_property(_root, "position:x", 0.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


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
	track.bg_color = Color(1, 1, 1, 0.14)
	track.content_margin_top = 1
	track.content_margin_bottom = 1
	var fill := StyleBoxFlat.new()
	fill.bg_color = C_ACCENT.darkened(0.15)
	fill.content_margin_top = 1
	fill.content_margin_bottom = 1
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var g := GradientTexture2D.new()
	g.width = 8
	g.height = 14
	var grad := Gradient.new()
	grad.set_color(0, C_HOT)
	grad.set_color(1, C_HOT)
	g.gradient = grad
	s.add_theme_icon_override("grabber", g)
	s.add_theme_icon_override("grabber_highlight", g)
