extends CanvasLayer
class_name EndingScreen

## Ending title card. Good ending can wash in from a white door-light fade.

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"

var _root: Control
var _bg: ColorRect
var _whiteout: ColorRect
var _title: Label
var _scroll: Label
var _font: FontFile
var _active: bool = false
var _hint: Label
var _can_leave: bool = false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("ending_screen")
	_font = load(FONT_PATH) as FontFile
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.visible = false
	add_child(_root)

	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0, 0, 0, 1)
	_root.add_child(_bg)

	_title = Label.new()
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_title.grow_vertical = Control.GROW_DIRECTION_BOTH
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.offset_left = -280.0
	_title.offset_right = 280.0
	_title.offset_top = -40.0
	_title.offset_bottom = 40.0
	_style(_title, 28, Color(0.9, 0.86, 0.78, 1.0))
	_root.add_child(_title)

	_scroll = Label.new()
	_scroll.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_scroll.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_scroll.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_scroll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scroll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll.offset_left = -320.0
	_scroll.offset_right = 320.0
	_scroll.offset_top = -180.0
	_scroll.offset_bottom = -48.0
	_style(_scroll, 15, Color(0.65, 0.6, 0.52, 1.0))
	_root.add_child(_scroll)

	# Sits above title/scroll so door-light can wash the whole frame.
	_whiteout = ColorRect.new()
	_whiteout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_whiteout.color = Color(1, 1, 1, 0)
	_whiteout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_whiteout)

	_hint = Label.new()
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -40.0
	_hint.offset_bottom = -16.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.text = "Press any key to return to the menu"
	_style(_hint, 13, Color(0.55, 0.52, 0.47, 1.0))
	_hint.modulate.a = 0.0
	_root.add_child(_hint)


func _input(event: InputEvent) -> void:
	if not _can_leave:
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	_can_leave = false
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_root, "modulate", Color(0, 0, 0, 1), 0.5)
	tw.tween_callback(func ():
		var session := get_node_or_null("/root/GameSession")
		if session:
			session.call("back_to_menu")
		else:
			get_tree().paused = false
			get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	)


## The way out appears once the title has landed.
func _arm_leave(after: float) -> void:
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(after)
	tw.tween_callback(func (): _can_leave = true)
	tw.tween_property(_hint, "modulate:a", 1.0, 0.8)


func is_active() -> bool:
	return _active


func play(good: bool, lines: PackedStringArray, title: String = "") -> void:
	_active = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	_bg.color = Color(0, 0, 0, 1)
	_whiteout.color = Color(1, 1, 1, 0)
	_title.text = title if title != "" else ("GOOD ENDING" if good else "BAD ENDING")
	_title.modulate.a = 0.0
	_scroll.text = "\n".join(lines)
	_scroll.modulate.a = 0.0
	_scroll.position.y = 40.0

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_title, "modulate:a", 1.0, 1.2)
	tw.tween_interval(1.4)
	tw.tween_property(_title, "modulate:a", 0.55, 0.8)
	tw.parallel().tween_property(_scroll, "modulate:a", 1.0, 1.0)
	tw.tween_property(_scroll, "position:y", -120.0, 14.0).set_trans(Tween.TRANS_LINEAR)
	_arm_leave(4.0)


## Door opens into morning light: wash to white, then fade into the good ending.
func play_from_white(lines: PackedStringArray) -> void:
	_active = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Keep the world running while white fills, so the open door stays visible.
	get_tree().paused = false
	_bg.color = Color(0, 0, 0, 0)
	_whiteout.color = Color(1.0, 0.98, 0.94, 0.0)
	_title.text = "GOOD ENDING"
	_title.modulate.a = 0.0
	_scroll.text = "\n".join(lines)
	_scroll.modulate.a = 0.0
	_scroll.position.y = 40.0

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	# 1) Morning light floods in over the open door.
	tw.tween_property(_whiteout, "color:a", 1.0, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func ():
		get_tree().paused = true
		_bg.color = Color(0, 0, 0, 1)
	)
	tw.tween_interval(0.55)
	# 2) White dissolves into the black ending card.
	tw.tween_property(_whiteout, "color:a", 0.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(_title, "modulate:a", 1.0, 2.0).set_delay(0.6)
	tw.tween_interval(1.2)
	tw.tween_property(_title, "modulate:a", 0.55, 0.8)
	tw.parallel().tween_property(_scroll, "modulate:a", 1.0, 1.0)
	tw.tween_property(_scroll, "position:y", -120.0, 14.0).set_trans(Tween.TRANS_LINEAR)
	_arm_leave(9.0)


func _style(label: Label, size: int, color: Color) -> void:
	if _font:
		label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 4)
