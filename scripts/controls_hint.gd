extends CanvasLayer

## Bottom-right keybinds tooltip at session start.

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"

const FADE_IN := 0.4
const HOLD := 8.0
const FADE_OUT := 0.55
const START_DELAY := 0.85

var _root: Control
var _label: Control
var _font: FontFile
var _tween: Tween
var _shown: bool = false
var _done: bool = false


func _ready() -> void:
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("controls_hint")
	_font = load(FONT_PATH) as FontFile

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Keycap rows: [ KEY ] action, right-aligned, top-right corner.
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -360.0
	box.offset_right = -22.0
	box.offset_top = 20.0
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for line in ControlsCopy.lines(ControlsCopy.include_inventory()).split("\n"):
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_END
		row.add_theme_constant_override("separation", 7)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var toks: Array = []
		for t in line.split("  "):
			if t.strip_edges() != "":
				toks.append(t.strip_edges())
		for i in range(0, toks.size() - 1, 2):
			if i > 0:
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(10, 0)
				row.add_child(gap)
			row.add_child(_keycap(str(toks[i])))
			var act := Label.new()
			act.text = str(toks[i + 1])
			_style_label(act, 11, Color(0.6, 0.56, 0.48, 0.95))
			row.add_child(act)
		box.add_child(row)
	_label = box
	_label.modulate.a = 0.0
	_label.visible = false
	_root.add_child(_label)

	_start_sequence()


func _process(_delta: float) -> void:
	if _done:
		return
	if _should_hide():
		_dismiss_for_session()


func _start_sequence() -> void:
	await get_tree().create_timer(START_DELAY).timeout
	if _done or not is_inside_tree():
		return
	if _should_hide():
		_done = true
		return
	_shown = true
	_label.visible = true
	_label.modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_label, "modulate:a", 1.0, FADE_IN)
	_tween.tween_interval(HOLD)
	_tween.tween_property(_label, "modulate:a", 0.0, FADE_OUT)
	_tween.tween_callback(_finish)


func _should_hide() -> bool:
	if get_tree().paused:
		return true
	var main := get_tree().current_scene
	if main == null:
		return false
	var dialogue := main.get_node_or_null("DialogueBox")
	if dialogue != null and dialogue.has_method("is_open") and dialogue.is_open():
		return true
	var ending := main.get_node_or_null("EndingScreen")
	if ending != null and ending.has_method("is_active") and ending.is_active():
		return true
	return false


func _dismiss_for_session() -> void:
	_done = true
	_shown = false
	if _tween != null:
		_tween.kill()
		_tween = null
	if _label != null:
		_label.modulate.a = 0.0
		_label.visible = false


func _finish() -> void:
	_done = true
	_shown = false
	_label.visible = false
	_tween = null


func _keycap(text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_stylebox_override("panel", PixelUI.stylebox("keycap.png", 8, Vector2(8, 4)))
	cap.add_child(PixelUI.label(text, 2, PixelUI.C_ACCENT))
	return cap


func _style_label(label: Label, _size: int, color: Color) -> void:
	PixelUI.style(label, 2, color)
