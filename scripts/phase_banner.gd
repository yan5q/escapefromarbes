extends CanvasLayer
class_name PhaseBanner

## Centered pixel-font sting cards: STALK / PRESSURE / NOW / death text.

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"

var _label: Label
var _font: FontFile
var _tween: Tween


func _ready() -> void:
	layer = 28
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("phase_banner")
	_font = load(FONT_PATH) as FontFile
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.grow_vertical = Control.GROW_DIRECTION_BOTH
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.offset_left = -220.0
	_label.offset_right = 220.0
	_label.offset_top = -28.0
	_label.offset_bottom = 28.0
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate.a = 0.0
	_label.visible = false
	PixelUI.style(_label, 4, Color(0.95, 0.88, 0.74))
	add_child(_label)


func show_banner(text: String, hold: float = 0.55, fade: float = 0.35) -> void:
	if _tween:
		_tween.kill()
	_label.text = text
	_label.visible = true
	_label.modulate.a = 0.0
	_label.pivot_offset = _label.size * 0.5
	_label.scale = Vector2(1.08, 1.08)
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	_tween.tween_property(_label, "modulate:a", 1.0, fade)
	_tween.tween_property(_label, "scale", Vector2.ONE, fade + 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_interval(hold)
	_tween.tween_property(_label, "modulate:a", 0.0, fade)
	_tween.tween_callback(func (): _label.visible = false)
