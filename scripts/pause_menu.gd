extends CanvasLayer
class_name PauseMenu

## Pause screen, GTA IV style: black, a row of tabs across the top
## (Map · Journal · Phone · Controls · Options · Game), thin rules above and below the
## content, logo bottom left, key hints bottom right.
## Esc opens it on the Map, M on the Map, J on the Journal, P on the Phone; pressing the same
## key again (or Esc) resumes. PROCESS_MODE_ALWAYS + _input so it works while
## the tree is paused and even if the game SubViewport would eat the keys.

signal resumed
signal quit_requested

const TITLE_SCENE := "res://scenes/MainMenu.tscn"
const C_SEL := PixelUI.C_ACCENT
const C_TAB := Color(0.62, 0.61, 0.6)
const C_TEXT := Color(0.9, 0.89, 0.86)
const C_DIM := Color(0.5, 0.49, 0.47)
const C_RULE := Color(1, 1, 1, 0.22)
const C_INK := Color(0.07, 0.07, 0.08)
## Layout on the 1280x720 canvas.
const TAB_Y := 100.0
const RULE_TOP := 140.0
const RULE_BOT := 586.0
const MARGIN := 40.0
const FOOT_Y := (RULE_BOT + 720.0) * 0.5   # footer centre line: logo, hints, badge

var _paused := false
var _tab := 0
var _tabs: Array = []          # [id, title] (Journal only in the story)
var _tab_labels: Array[Label] = []
var _pages := {}               # id -> Control
var _root: Control
var _map_view: Control
var _journal_pages: Array[VBoxContainer] = []      # left and right page
var _phone_screen: VBoxContainer
var _phone_clock: Label
var _game_rows: Array[Label] = []
var _game_actions: Array[String] = []
var _game_focus := 0
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 70
	add_to_group("pause_menu")
	# The scene's old layout is replaced wholesale by the one built here.
	for c in get_children():
		c.queue_free()
	_tabs = [["map", "Map"]]
	if ControlsCopy.include_inventory():
		_tabs.append(["journal", "Notebook"])
		_tabs.append(["phone", "Phone"])
	_tabs.append_array([["display", "Display"], ["graphics", "Graphics"],
			["controls", "Controls"], ["game", "Game"]])
	_build()
	_root.visible = false


# --- Input -------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	var loading := get_node_or_null("/root/Loading")
	if loading and loading.has_method("is_busy") and loading.call("is_busy"):
		return   # the game waits behind the loading walk
	var hotkey := ""
	if event.is_action_pressed("pause"):
		hotkey = "pause"
	elif event.is_action_pressed("map"):
		hotkey = "map"
	elif event.is_action_pressed("journal") and _tab_index("journal") >= 0:
		hotkey = "journal"
	elif event.is_action_pressed("phone") and _tab_index("phone") >= 0:
		hotkey = "phone"
	if hotkey != "" and hotkey != "pause" and not _paused:
		for n in get_tree().get_nodes_in_group("key_capture"):
			if n.is_capturing_keys():
				return   # the player is typing on the laptop: M / J / P are letters
	if hotkey != "":
		if not _paused:
			if get_tree().paused:
				return   # something else (a cutscene) holds the pause
			pause(_tab_index("map" if hotkey == "pause" else hotkey))
		elif hotkey == "pause" or _tabs[_tab][0] == hotkey:
			resume()
		else:
			_set_tab(_tab_index(hotkey))
		get_viewport().set_input_as_handled()
		return
	if not _paused:
		return
	var handled := true
	var on_setting := _setting_focused()
	if (event.is_action_pressed("ui_right") and not on_setting) or _key(event, KEY_E):
		_set_tab(posmod(_tab + 1, _tabs.size()))
	elif (event.is_action_pressed("ui_left") and not on_setting) or _key(event, KEY_Q):
		_set_tab(posmod(_tab - 1, _tabs.size()))
	elif _cur() == "phone" and (event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")):
		var ph := get_tree().get_first_node_in_group("phone") as Phone
		if ph:
			ph.switch_chat(_phone_screen, 1 if event.is_action_pressed("ui_down") else -1)
	elif event.is_action_pressed("ui_down") and _cur() == "game":
		_set_game_focus(posmod(_game_focus + 1, _game_rows.size()))
	elif event.is_action_pressed("ui_up") and _cur() == "game":
		_set_game_focus(posmod(_game_focus - 1, _game_rows.size()))
	elif event.is_action_pressed("ui_accept") and _cur() == "game":
		_game_action(_game_actions[_game_focus])
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()


func _setting_focused() -> bool:
	var fo := get_viewport().gui_get_focus_owner()
	return fo != null and _root.is_ancestor_of(fo) and (fo is HSlider or fo.has_meta("setting_key"))


func _key(event: InputEvent, k: Key) -> bool:
	return event is InputEventKey and event.is_pressed() and not event.is_echo() \
			and (event as InputEventKey).keycode == k


func _tab_index(id: String) -> int:
	for i in _tabs.size():
		if _tabs[i][0] == id:
			return i
	return -1


func _cur() -> String:
	return str(_tabs[_tab][0])


# --- Open / close ------------------------------------------------------------

func toggle() -> void:
	if _paused:
		resume()
	else:
		pause()


func is_paused() -> bool:
	return _paused


func pause(tab: int = 0) -> void:
	if _paused:
		return
	_paused = true
	get_tree().paused = true
	_root.visible = true
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_game_input_enabled(false)
	_set_tab(maxi(tab, 0), true)
	_set_game_focus(0)
	if _tween:
		_tween.kill()
	_root.modulate.a = 0.0
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_root, "modulate:a", 1.0, 0.18)


func resume() -> void:
	# Always clear the pause state, even if out of sync, so the player can
	# never get stuck behind a visible pause screen.
	_paused = false
	if get_tree().paused:
		get_tree().paused = false
	_root.visible = false
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_game_input_enabled(true)
	if _tween:
		_tween.kill()
		_tween = null
	resumed.emit()


func _set_game_input_enabled(enabled: bool) -> void:
	var main := get_tree().current_scene
	if main == null:
		return
	if main.has_node("SubViewportContainer"):
		var container: SubViewportContainer = main.get_node("SubViewportContainer")
		container.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if main.has_node("SubViewportContainer/GameViewport"):
		var vp: SubViewport = main.get_node("SubViewportContainer/GameViewport")
		vp.gui_disable_input = not enabled


# --- Tabs ----------------------------------------------------------------------

func _set_tab(i: int, silent := false) -> void:
	if i < 0:
		return
	if not silent and i != _tab:
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("play", "switch", null, -16.0, 1.5)
	_tab = i
	for k in _tab_labels.size():
		_tab_labels[k].add_theme_color_override("font_color", C_SEL if k == i else C_TAB)
	for id in _pages:
		(_pages[id] as Control).visible = id == _cur()
	_align_pages()
	var fo := get_viewport().gui_get_focus_owner()
	if fo:
		fo.release_focus()
	var page: Control = _pages[_cur()]
	if page.has_meta("settings"):
		(page.get_meta("settings") as SettingsMenu).focus_first.call_deferred()
	match _cur():
		"map":
			_map_view.queue_redraw()
		"journal":
			var ql := get_tree().get_first_node_in_group("quest_log")
			if ql and ql.has_method("render_into"):
				ql.call("render_into", _journal_pages[0], _journal_pages[1])
		"phone":
			var ph := get_tree().get_first_node_in_group("phone") as Phone
			if ph:
				_phone_clock.text = ph.clock()
				ph.render_into(_phone_screen)


func _process(_dt: float) -> void:
	if _paused and _cur() == "map":
		_map_view.queue_redraw()


# --- Build ---------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_root)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bg)

	# Tabs, centred as one row.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.position = Vector2(0, TAB_Y - 26)
	row.size = Vector2(1280, 52)
	_root.add_child(row)
	for i in _tabs.size():
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, empty)
		var l := PixelUI.label(str(_tabs[i][1]), 4, C_TAB)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
		row.add_child(b)
		(func (): b.custom_minimum_size = Vector2(l.get_minimum_size().x, 52)).call_deferred()
		b.pressed.connect(func (): _set_tab(i))
		_tab_labels.append(l)

	_rule(RULE_TOP)
	_rule(RULE_BOT)

	var area := Rect2(MARGIN, RULE_TOP + 1, 1280 - MARGIN * 2.0, RULE_BOT - RULE_TOP - 2)
	_pages["map"] = _build_map(area)
	_pages["journal"] = _build_journal(area)
	_pages["phone"] = _build_phone(area)
	_pages["controls"] = _build_controls(area)
	_pages["display"] = _build_settings(area, ["DISPLAY", "AUDIO"])
	_pages["graphics"] = _build_settings(area, ["RENDERING", "LIGHTING", "EFFECTS"])
	_pages["game"] = _build_game(area)

	# Footer: logo bottom-left, hints + badge bottom-right.
	var logo := TextureRect.new()
	logo.texture = PixelUI.tex("logo_pixel.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_SCALE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.size = logo.texture.get_size() * 1.5
	logo.position = Vector2(MARGIN, FOOT_Y - logo.size.y * 0.5).round()
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(logo)

	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 28)
	hints.alignment = BoxContainer.ALIGNMENT_END
	hints.position = Vector2(400, FOOT_Y - 12)
	hints.size = Vector2(1280 - MARGIN - 400, 24)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for h in [["Q / E", "TABS"], ["ARROWS", "CHANGE"], ["ESC", "BACK"]]:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 8)
		pair.add_child(PixelUI.label(h[0], 2, C_SEL))
		pair.add_child(PixelUI.label(h[1], 2, C_TEXT))
		hints.add_child(pair)
	_root.add_child(hints)


## Text pages start at the left edge of the first tab, like the reference.
var _text_nodes: Array[Control] = []


func _align_pages() -> void:
	await get_tree().process_frame   # the tab row lays itself out first
	var x: float = (_tab_labels[0].get_parent() as Control).global_position.x - MARGIN
	for n in _text_nodes:
		n.position.x = x


func _rule(y: float) -> void:
	var r := ColorRect.new()
	r.color = C_RULE
	r.position = Vector2(0, y)
	r.size = Vector2(1280, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(r)


func _page(area: Rect2) -> Control:
	var p := Control.new()
	p.position = area.position
	p.size = area.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(p)
	return p


## The pencil sketch of your floor, drawn by BuildingMap at a reduced scale.
func _build_map(area: Rect2) -> Control:
	var p := _page(area)
	_map_view = Control.new()
	var k := 0.66
	_map_view.size = Vector2(1280, 720)
	_map_view.scale = Vector2(k, k)
	_map_view.position = ((area.size - Vector2(1280, 720) * k) * 0.5).round()
	_map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_view.draw.connect(func ():
		var bm := get_tree().get_first_node_in_group("building_map")
		if bm and bm.has_method("render_on"):
			bm.call("render_on", _map_view))
	p.add_child(_map_view)
	return p


func _build_journal(area: Rect2) -> Control:
	var p := _page(area)
	# Your notebook lying open: what you are doing now on the left page, what
	# people want from you on the right. `book` lines up with the tabs.
	var book := Control.new()
	book.position = Vector2(200, 0)
	book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(book)
	_text_nodes.append(book)
	var spread := Vector2(980, area.size.y - 28)
	var paper := Control.new()
	paper.position = Vector2(0, 14)
	paper.size = spread
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.draw.connect(_draw_notebook.bind(paper))
	book.add_child(paper)
	for i in 2:
		var scroll := ScrollContainer.new()
		scroll.position = Vector2(44 + i * spread.x * 0.5, 44)
		scroll.size = Vector2(spread.x * 0.5 - 76, spread.y - 70)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		book.add_child(scroll)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 0)
		scroll.add_child(box)
		_journal_pages.append(box)
	return p


func _draw_notebook(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	var mid := w * 0.5
	# Worn oxblood cover, then a few sheets under the open pages.
	c.draw_rect(Rect2(0, 0, w, h), Color(0.2, 0.075, 0.07))
	c.draw_rect(Rect2(3, 3, w - 6, h - 6), Color(0.27, 0.1, 0.09), false, 2.0)
	for i in 3:
		c.draw_rect(Rect2(10 + i * 2, 9 + i, w - 20 - i * 4, h - 18 - i * 2), Color(0.5, 0.46, 0.37).lightened(i * 0.07))
	var page := Rect2(16, 12, w - 32, h - 24)
	c.draw_rect(page, Color(0.74, 0.69, 0.57))
	var y := page.position.y + 58.0
	while y < page.end.y - 14.0:
		c.draw_line(Vector2(page.position.x + 14, y), Vector2(page.end.x - 14, y), Color(0.33, 0.4, 0.46, 0.16), 1.0)
		y += 27.0
	# The pages roll into the spine; edges have yellowed.
	for i in 34:
		var a := 0.34 * pow(1.0 - i / 34.0, 2.2)
		c.draw_rect(Rect2(mid - i - 1, page.position.y, 1, page.size.y), Color(0.12, 0.08, 0.05, a))
		c.draw_rect(Rect2(mid + i, page.position.y, 1, page.size.y), Color(0.12, 0.08, 0.05, a * 0.75))
	for i in 22:
		var a := 0.13 * (1.0 - i / 22.0)
		c.draw_rect(page.grow(-i), Color(0.3, 0.18, 0.06, a), false, 1.0)
	# A coffee ring, and the ribbon.
	c.draw_arc(Vector2(mid - 78, h - 74), 34, 0.3, 5.6, 40, Color(0.35, 0.2, 0.1, 0.17), 4.0, true)
	c.draw_rect(Rect2(mid + 24, 0, 10, h + 12), Color(0.45, 0.1, 0.1))
	c.draw_rect(Rect2(mid + 24, 0, 3, h + 12), Color(0.55, 0.16, 0.15))


## Your phone, held upright, with Signal open.
func _build_phone(area: Rect2) -> Control:
	var p := _page(area)
	var body := Panel.new()
	body.size = Vector2(286, area.size.y - 12)
	body.position = Vector2((area.size.x - body.size.x) * 0.5, 6).round()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shell := Phone._round(Color(0.05, 0.05, 0.06), 34)
	shell.border_color = Color(0.32, 0.33, 0.36)
	shell.set_border_width_all(3)
	body.add_theme_stylebox_override("panel", shell)
	p.add_child(body)
	body.draw.connect(func ():
		var w := body.size.x
		var h := body.size.y
		body.draw_style_box(Phone._round(Color(0.105, 0.105, 0.12), 26), Rect2(10, 10, w - 20, h - 20))
		body.draw_circle(Vector2(w * 0.5, 25), 6.0, Color.BLACK)      # camera
		body.draw_style_box(Phone._round(Color(0.8, 0.8, 0.8), 2), Rect2(w * 0.5 - 45, h - 19, 90, 4))
		for i in 4:      # one bar of signal, battery nearly gone
			body.draw_rect(Rect2(w - 78 + i * 6, 30 - (4 + i * 2), 4, 4 + i * 2), Color(1, 1, 1, 0.9 if i == 0 else 0.25))
		body.draw_rect(Rect2(w - 48, 20, 20, 10), Color(1, 1, 1, 0.7), false, 1.0)
		body.draw_rect(Rect2(w - 46, 22, 4, 6), Color(0.85, 0.25, 0.2)))
	_phone_clock = PixelUI.label("", 2, C_TEXT)
	_phone_clock.position = Vector2(30, 15)
	body.add_child(_phone_clock)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(24, 44)
	scroll.size = Vector2(body.size.x - 48, body.size.y - 72)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	body.add_child(scroll)
	_phone_screen = VBoxContainer.new()
	_phone_screen.custom_minimum_size.x = scroll.size.x
	_phone_screen.add_theme_constant_override("separation", 8)
	scroll.add_child(_phone_screen)
	return p


func _build_controls(area: Rect2) -> Control:
	var p := _page(area)
	var l := PixelUI.label(ControlsCopy.lines(ControlsCopy.include_inventory()), 3, C_TEXT)
	l.position = Vector2(200, 36)
	p.add_child(l)
	_text_nodes.append(l)
	return p


## Settings rows live right in the tab: no extra overlay to open.
func _build_settings(area: Rect2, tabs: Array) -> Control:
	var p := _page(area)
	var sm := SettingsMenu.embedded(tabs, Vector2(784, area.size.y - 24))
	sm.position = Vector2(200, 12)
	p.add_child(sm)
	_text_nodes.append(sm)
	p.set_meta("settings", sm)
	return p


func _build_game(area: Rect2) -> Control:
	var p := _page(area)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	box.position = Vector2(200, 36)
	p.add_child(box)
	_text_nodes.append(box)
	for e in [["Resume", "resume"], ["Quit to title", "title"], ["Quit game", "quit"]]:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, empty)
		var l := PixelUI.label(e[0], 3, C_TEXT)
		b.add_child(l)
		b.custom_minimum_size = Vector2(360, 34)
		var idx := _game_rows.size()
		b.mouse_entered.connect(func (): _set_game_focus(idx))
		b.pressed.connect(func (): _game_action(e[1]))
		box.add_child(b)
		_game_rows.append(l)
		_game_actions.append(e[1])
	return p


func _set_game_focus(i: int) -> void:
	_game_focus = i
	for k in _game_rows.size():
		_game_rows[k].add_theme_color_override("font_color", C_SEL if k == i else C_TEXT)


func _game_action(a: String) -> void:
	match a:
		"resume":
			resume()
		"title":
			resume()
			get_tree().change_scene_to_file(TITLE_SCENE)
		"quit":
			quit_requested.emit()
			get_tree().quit()
