extends CanvasLayer

## One line of talk at a time, low on the screen. What to do is in the notebook (J).

@export var display_seconds: float = 3.8
@export var fade_seconds: float = 0.35
const READ := 1.7        # the least a line gets when another one waits
const WAITING := 2       # lines that may wait; older ones give way


const BOTTOM := -132.0

var _root: Control
var _label: Label
var _label_tween: Tween
var _busy_until := 0.0
var _queue: Array[String] = []


func _ready() -> void:
	layer = 20
	add_to_group("message_toast")

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)


func _process(delta: float) -> void:
	_busy_until -= delta
	if _busy_until <= 0.0 and not _queue.is_empty():
		_show(_queue.pop_front())


func show_message(text: String) -> void:
	if _root == null or text == "" or text in _queue or (is_instance_valid(_label) and _label.text == text):
		return
	if _busy_until <= 0.0 and _queue.is_empty():
		_show(text)
		return
	_queue.append(text)
	if _queue.size() > WAITING:
		_queue.pop_front()


## Quiet, please (a close-up starts).
func clear_messages() -> void:
	_queue.clear()
	_busy_until = 0.0
	if _label_tween:
		_label_tween.kill()
	if is_instance_valid(_label):
		_label.queue_free()


func _show(text: String) -> void:
	if _label_tween:
		_label_tween.kill()
	if is_instance_valid(_label):
		_label.queue_free()
	var label := _make_toast_label(text)
	_label = label
	_root.add_child(label)
	var tween := create_tween()
	_label_tween = tween
	tween.tween_property(label, "modulate:a", 1.0, fade_seconds)
	# Things you say to yourself are written in lower case: they are typed out.
	var typing := 0.0
	if text[0] == text[0].to_lower():
		typing = text.length() * 0.028
		label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		label.visible_characters = 0
		tween.parallel().tween_method(_say.bind(label), 0, text.length(), typing)
	_busy_until = maxf(typing, fade_seconds) + READ
	tween.tween_interval(display_seconds)
	tween.tween_property(label, "modulate:a", 0.0, fade_seconds)
	tween.tween_callback(label.queue_free)


func _say(shown: int, label: Label) -> void:
	label.visible_characters = shown


func _make_toast_label(text: String) -> Label:
	var label := PixelUI.label(text, 2, PixelUI.C_TEXT)
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.offset_left = 0.0
	label.offset_right = 0.0
	label.offset_top = BOTTOM
	label.offset_bottom = BOTTOM
	label.modulate.a = 0.0
	return label
