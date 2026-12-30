extends CanvasLayer
class_name DialogueBox

## Dialogue + choice UI. The camera turns to whoever is talking and zooms in,
## then the panel pops up and the line is typed out with their voice.
## While it's open it owns the input: E skips / continues, choices take the
## mouse or up / down + Enter, T still works the flashlight, everything else is
## swallowed.

signal line_finished
signal choice_made(choice_id: String)
signal closed

const FONT_PIXEL := "res://assets/fonts/GeistPixel-Square.ttf"
const FONT_ELITE := "res://assets/fonts/SpecialElite-Regular.ttf"
const GRAIN_SHADER := "res://shaders/menu_grain.gdshader"

const CHAR_DELAY := 0.042
const PUNCT_DELAY := 0.2
const POP_TIME := 0.45

var _root: Control
var _dim: ColorRect
var _grain: ColorRect
var _panel: PanelContainer
var _speaker: Label
var _body: Label
var _hint: Label
var _choice_row: VBoxContainer
var _font_pixel: FontFile
var _font_elite: FontFile

var _open: bool = false
var _awaiting_advance: bool = false
var _choice_mode: bool = false
var _confirm_mode: bool = false
var _final: bool = false
var _pending_choice: String = ""
var _choices: Array[Dictionary] = []

var _full_text: String = ""
var _typed_len: int = 0
var _typing: bool = false
var _type_accum: float = 0.0
var _hint_blink: float = 0.0
var _panel_rest_top: float = -210.0
var _panel_rest_bottom: float = -36.0
var _ui_tween: Tween
var _current_speaker: String = ""
var _focused: Node3D   # the NPC the camera is on


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("dialogue_box")
	_font_pixel = load(FONT_PIXEL) as FontFile
	_font_elite = load(FONT_ELITE) as FontFile
	_build_ui()
	_root.visible = false
	set_process(true)


func _process(delta: float) -> void:
	if not _open:
		return
	if _typing:
		_advance_typewriter(delta)
	# Coming back from the pause menu captures the mouse again.
	if not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _hint.visible and _awaiting_advance and not _typing:
		_hint_blink += delta
		_hint.text = "E  continue"
		_hint.modulate.a = 0.35 + 0.65 * (0.5 + 0.5 * sin(_hint_blink * 4.2))
	elif _hint.visible:
		_hint.modulate.a = 0.55


func is_open() -> bool:
	return _open


func show_line(speaker: String, text: String) -> void:
	_choice_mode = false
	_confirm_mode = false
	_pending_choice = ""
	_choice_row.visible = false
	_hint.visible = true
	_hint.text = "E  skip"
	_hint.modulate.a = 0.55
	_set_speaker(speaker)
	_start_typewriter(text)
	focus(speaker)
	if _focused and _focused.display_name == speaker:
		_focused.react("talk")
	_open_ui(false)


## Turn the camera to `speaker`. Anyone who isn't an NPC in the level ("you",
## the couch) leaves it where it is.
func focus(speaker: String) -> void:
	for n in get_tree().get_nodes_in_group("story_npc"):
		if n.display_name != speaker or not n.is_visible_in_tree() or n == _focused:
			continue
		var player := get_tree().get_first_node_in_group("player") as PlayerController
		if player == null:
			return
		_focused = n
		n.turn_toward(player.global_position)
		player.focus_on(n.head_position())
		return


## `final`: picking one asks "there's no taking it back" first.
func show_choices(speaker: String, text: String, choices: Array, final := false) -> void:
	_choices.clear()
	for c in choices:
		_choices.append(c)
	_choice_mode = true
	_confirm_mode = false
	_final = final
	_pending_choice = ""
	_set_speaker(speaker)
	_start_typewriter(text)
	_hint.visible = false
	focus(speaker)
	_rebuild_choices(true)
	_choice_row.visible = true
	_open_ui(false)
	_awaiting_advance = false


func show_confirm(title: String, body: String, choice_id: String,
		yes_label: String = "do it", no_label: String = "go back") -> void:
	_confirm_mode = true
	_choice_mode = true
	_pending_choice = choice_id
	_set_speaker(title)
	_start_typewriter(body)
	_hint.visible = false
	_choices = [
		{"id": "confirm_%s" % choice_id, "label": yes_label},
		{"id": "cancel", "label": no_label},
	]
	_rebuild_choices(true)
	_choice_row.visible = true
	_open_ui(false)
	_awaiting_advance = false


func close() -> void:
	if not _open and not _root.visible:
		return
	_awaiting_advance = false
	_choice_mode = false
	_confirm_mode = false
	_typing = false
	_open = false
	# Buttons stay on screen while the panel fades out: make sure a second
	# click / Space on the still-focused button can't fire another choice.
	for c in _choice_row.get_children():
		if c is Button:
			(c as Button).disabled = true
			(c as Button).release_focus()
	_kill_ui_tween()
	if _focused:
		_focused = null
		var player := get_tree().get_first_node_in_group("player") as PlayerController
		if player:
			player.focus_release()
	_ui_tween = create_tween()
	_ui_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ui_tween.set_parallel(true)
	_ui_tween.tween_property(_dim, "modulate:a", 0.0, 0.22)
	_ui_tween.tween_property(_grain, "modulate:a", 0.0, 0.22)
	_ui_tween.tween_property(_panel, "modulate:a", 0.0, 0.22)
	_ui_tween.tween_property(_panel, "scale", Vector2(0.92, 0.92), 0.22)
	_ui_tween.chain().tween_callback(_finish_close)


func _finish_close() -> void:
	# A new show_line may have reopened during the out animation.
	if _open:
		return
	_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


## _input, not _unhandled_input: the player lives in a SubViewport that gets the
## keys before any _unhandled_input here, so E would talk to the NPC again.
func _input(event: InputEvent) -> void:
	if not _open or get_tree().paused or event is InputEventMouseMotion:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		return
	if event.is_action("toggle_flashlight"):
		return
	if _choice_mode and event is InputEventKey \
			and event.physical_keycode in [KEY_UP, KEY_DOWN, KEY_ENTER, KEY_KP_ENTER]:
		return
	get_viewport().set_input_as_handled()
	if not event.is_action_pressed("interact"):
		return
	if _typing:
		_complete_typewriter()
	elif _awaiting_advance and not _choice_mode:
		_awaiting_advance = false
		line_finished.emit()


func _open_ui(force_reopen: bool) -> void:
	var was_open := _open and _root.visible and _panel.modulate.a > 0.5
	_open = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Cancel any in-flight close so the next line isn't wiped by _finish_close.
	_kill_ui_tween()
	_panel.offset_top = _panel_rest_top
	_panel.offset_bottom = _panel_rest_bottom
	if was_open and not force_reopen:
		# Soft punch when swapping lines without full reopen.
		_panel.modulate.a = 1.0
		_dim.modulate.a = 1.0
		_grain.modulate.a = 1.0
		_panel.scale = Vector2.ONE
		_ui_tween = create_tween()
		_ui_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_panel.modulate = Color(1.08, 1.05, 0.98, 1.0)
		_ui_tween.tween_property(_panel, "modulate", Color(1, 1, 1, 1), 0.18)
		return
	_dim.modulate.a = 0.0
	_grain.modulate.a = 0.0
	_panel.modulate.a = 0.0
	# Pops up from its bottom edge; the typing waits until it's there.
	_panel.pivot_offset = Vector2(_panel.size.x * 0.5, _panel.size.y)
	_panel.scale = Vector2(0.7, 0.7)
	_type_accum = -POP_TIME
	_ui_tween = create_tween()
	_ui_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ui_tween.set_parallel(true)
	_ui_tween.tween_property(_dim, "modulate:a", 1.0, 0.28)
	_ui_tween.tween_property(_grain, "modulate:a", 1.0, 0.35)
	_ui_tween.tween_property(_panel, "modulate:a", 1.0, 0.28)
	_ui_tween.tween_property(_panel, "scale", Vector2.ONE, POP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_speaker(speaker: String) -> void:
	_current_speaker = speaker
	_speaker.text = speaker.to_upper() if speaker != "" else ""
	var color := Color(0.72, 0.66, 0.55, 1.0)
	match speaker:
		"you":
			_speaker.text = "YOU"
			color = Color(0.62, 0.58, 0.5, 1.0)
		"Petr":
			color = Color(0.78, 0.72, 0.52, 1.0)
		"Patrik":
			color = Color(0.7, 0.68, 0.62, 1.0)
		"Mr. T":
			color = Color(0.82, 0.42, 0.36, 1.0)
		_:
			if speaker.to_lower().begins_with("this will") or speaker.to_lower().begins_with("once"):
				color = Color(0.55, 0.5, 0.44, 1.0)
	_speaker.add_theme_color_override("font_color", color)


func _start_typewriter(text: String) -> void:
	_full_text = text
	_typed_len = 0
	_type_accum = 0.0
	_body.text = text
	_body.visible_characters = 0
	_typing = text != ""
	_awaiting_advance = text != ""
	if text == "":
		_awaiting_advance = true


func _advance_typewriter(delta: float) -> void:
	_type_accum += delta
	while _typing and _typed_len < _full_text.length():
		var ch := _full_text[_typed_len]
		var need := CHAR_DELAY
		if ch in ".,?!;:—…":
			need = PUNCT_DELAY
		elif ch == " ":
			need = CHAR_DELAY * 0.45
		if _type_accum < need:
			break
		_type_accum -= need
		_typed_len += 1
		_body.visible_characters = _typed_len
		_babble(ch)
	if _typed_len >= _full_text.length():
		_typing = false
		_body.visible_characters = -1


var _babble_n := 0


## Undertale-style talking: a soft blip every third letter, pitched per speaker.
func _babble(ch: String) -> void:
	if ch == " " or ch in ".,?!;:—…-'\"()":
		return
	_babble_n += 1
	if _babble_n % 3 != 1:
		return
	var ga := get_node_or_null("/root/GameAudio")
	if ga and ga.has_method("blip"):
		ga.call("blip", _current_speaker)


func _complete_typewriter() -> void:
	_typing = false
	_typed_len = _full_text.length()
	_body.visible_characters = -1
	_type_accum = 0.0


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.015, 0.015, 0.02, 0.15)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.modulate.a = 0.0
	_root.add_child(_dim)

	_grain = ColorRect.new()
	_grain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grain.modulate.a = 0.0
	var grain_sh := load(GRAIN_SHADER) as Shader
	if grain_sh:
		var gmat := ShaderMaterial.new()
		gmat.shader = grain_sh
		gmat.set_shader_parameter("strength", 0.07)
		gmat.set_shader_parameter("speed", 1.6)
		_grain.material = gmat
		_grain.color = Color(1, 1, 1, 1)
	else:
		_grain.color = Color(0, 0, 0, 0)
	_root.add_child(_grain)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_left = -360.0
	_panel.offset_right = 360.0
	_panel.offset_top = _panel_rest_top
	_panel.offset_bottom = _panel_rest_bottom
	var sb := PixelUI.stylebox("panel.png", 8, Vector2(22, 16))
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)

	_speaker = Label.new()
	_style_label(_speaker, 13, Color(0.72, 0.66, 0.55, 1.0), true)
	head.add_child(_speaker)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.42, 0.36, 0.28, 0.35)
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Speakers sit above a hairline rule.
	col.add_child(rule)

	_body = Label.new()
	_body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(680, 48)
	_style_label(_body, 17, Color(0.88, 0.84, 0.74, 1.0), false)
	col.add_child(_body)

	_choice_row = VBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 2)
	_choice_row.visible = false
	col.add_child(_choice_row)

	_hint = Label.new()
	_style_label(_hint, 11, Color(0.45, 0.42, 0.36, 1.0), false)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_hint)


func _rebuild_choices(animate: bool = false) -> void:
	for c in _choice_row.get_children():
		c.queue_free()
	var i := 0
	for entry in _choices:
		var btn := Button.new()
		btn.text = "›  %s" % str(entry.get("label", "?"))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.flat = true
		_style_button(btn)
		var id := str(entry.get("id", ""))
		btn.pressed.connect(_on_choice_pressed.bind(id))
		btn.mouse_entered.connect(btn.grab_focus)   # one highlight for mouse and keys
		_choice_row.add_child(btn)
		if i == 0:   # not get_child(0): the old buttons are only freed at the end of the frame
			btn.grab_focus.call_deferred()
		if animate:
			btn.modulate.a = 0.0
			btn.offset_left = -12.0
			var tw := create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_interval(0.08 + i * 0.07)
			tw.tween_property(btn, "modulate:a", 1.0, 0.22)
		i += 1


func _on_choice_pressed(choice_id: String) -> void:
	if not _open or not _choice_mode:
		return   # stale press on a closing panel
	if _typing:
		_complete_typewriter()
		return
	if _confirm_mode and choice_id == "cancel":
		choice_made.emit("cancel")
		return
	if _confirm_mode and choice_id.begins_with("confirm_"):
		choice_made.emit(_pending_choice)
		return
	if _final and not _confirm_mode:
		show_confirm(
			"once you choose",
			"there's no taking it back.",
			choice_id
		)
		return
	choice_made.emit(choice_id)


func _style_label(label: Label, size: int, color: Color, _elite: bool) -> void:
	PixelUI.style(label, 2, color)
	if size < 12:
		label.self_modulate = Color(1, 1, 1, 0.85)


func _style_button(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", empty)
	button.add_theme_stylebox_override("pressed", empty)
	button.add_theme_stylebox_override("focus", empty)
	PixelUI.style(button, 2, Color(0.62, 0.58, 0.5, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.98, 0.9, 0.72, 1.0))
	button.add_theme_color_override("font_focus_color", Color(0.98, 0.9, 0.72, 1.0))
	button.add_theme_color_override("font_pressed_color", PixelUI.C_ACCENT)
	button.focus_entered.connect(func (): button.text = button.text.replace("›", "►"))
	button.focus_exited.connect(func (): button.text = button.text.replace("►", "›"))


func _kill_ui_tween() -> void:
	if _ui_tween:
		_ui_tween.kill()
		_ui_tween = null
