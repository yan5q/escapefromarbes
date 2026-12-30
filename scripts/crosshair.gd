extends CanvasLayer

## Small horror HUD crosshair — breathes, spreads with motion, tightens on interact.

@export var arm_length: float = 4.5
@export var arm_thickness: float = 1.5
@export var base_gap: float = 2.5
@export var move_spread: float = 5.0
@export var interact_tighten: float = 1.8
@export var idle_breathe: float = 0.6
@export var color_idle: Color = Color(0.78, 0.74, 0.66, 0.55)
@export var color_interact: Color = Color(0.92, 0.86, 0.72, 0.92)
@export var color_flash: Color = Color(0.88, 0.9, 0.82, 0.7)
@export var color_hit: Color = Color(0.92, 0.22, 0.18, 0.95)

var _draw_root: Control
var _gap: float = 2.5
var _alpha_mul: float = 1.0
var _color: Color = Color(0.78, 0.74, 0.66, 0.55)
var _time: float = 0.0
var _focus: float = 0.0
var _spread: float = 0.0
var _hit_ready: float = 0.0
var _want_hit: bool = false
var _danger: float = 0.0
var _want_danger: bool = false
var _hint: HBoxContainer
var _hint_text: Label


func _ready() -> void:
	layer = 15
	add_to_group("crosshair")
	_draw_root = Control.new()
	_draw_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_root.draw.connect(_on_draw)
	add_child(_draw_root)
	# "E  climb up" under the crosshair, for things that say what E does.
	_hint = HBoxContainer.new()
	_hint.add_theme_constant_override("separation", 10)
	_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(PixelUI.label("E", 2, PixelUI.C_ACCENT))
	_hint_text = PixelUI.label("", 2, PixelUI.C_TEXT)
	_hint.add_child(_hint_text)
	_hint.visible = false
	add_child(_hint)


func set_hit_ready(ready: bool) -> void:
	_want_hit = ready


func set_danger(active: bool) -> void:
	_want_danger = active


func _process(delta: float) -> void:
	# Not across the face of whoever is talking.
	var dlg := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	visible = (dlg == null or not dlg.is_open()) and not HandGame.running(self)
	if not visible:
		return
	_time += delta
	var player := get_tree().get_first_node_in_group("player") as PlayerController
	var target_spread := 0.0
	var want_focus := 0.0
	var flash_on := false
	if player != null and not get_tree().paused:
		var spd := player.horizontal_speed()
		target_spread = clampf(spd / maxf(player.sprint_speed, 0.01), 0.0, 1.0)
		if player.can_interact():
			want_focus = 1.0
		flash_on = player.is_flashlight_on()
	# No hint while a scene holds you: E does nothing then.
	var hint := ""
	if player != null and want_focus > 0.0 and not player.is_story_locked():
		hint = player.interact_hint()
	_hint.visible = hint != ""
	if hint != "":
		_hint_text.text = hint
		_hint.reset_size()
		_hint.position = (_draw_root.size - _hint.size) * 0.5 + Vector2(0, 34)
	_spread = lerpf(_spread, target_spread, 1.0 - exp(-10.0 * delta))
	_focus = lerpf(_focus, want_focus, 1.0 - exp(-14.0 * delta))
	_hit_ready = lerpf(_hit_ready, 1.0 if _want_hit else 0.0, 1.0 - exp(-16.0 * delta))
	_danger = lerpf(_danger, 1.0 if _want_danger else 0.0, 1.0 - exp(-12.0 * delta))

	var breathe := 1.0 + sin(_time * 1.35) * idle_breathe * (1.0 - _focus * 0.7) * (1.0 - _hit_ready * 0.5)
	_gap = (base_gap + _spread * move_spread - _focus * interact_tighten - _hit_ready * 1.4 + _danger * 3.5) * breathe
	_gap = maxf(_gap, 0.8)

	var base_col := color_idle.lerp(color_flash, 0.35 if flash_on else 0.0)
	_color = base_col.lerp(color_interact, _focus)
	_color = _color.lerp(color_hit, maxf(_hit_ready, _danger * 0.85))
	_alpha_mul = lerpf(0.85, 1.15, maxf(_focus, maxf(_hit_ready, _danger))) * (0.92 + 0.08 * sin(_time * (2.1 + _danger * 6.0)))
	_draw_root.queue_redraw()

func _on_draw() -> void:
	var c := _draw_root.size * 0.5
	var col := _color
	col.a *= _alpha_mul
	var shadow := Color(0.02, 0.02, 0.03, col.a * 0.65)
	var gap := _gap
	var arm := arm_length + _focus * 0.8 + _hit_ready * 1.1
	var t := arm_thickness + _hit_ready * 0.4

	# Soft shadow offset for readability on bright plaster.
	_draw_arm(c + Vector2(1, 1), gap, arm, t, shadow)
	_draw_arm(c, gap, arm, t, col)

	# Tiny center tick — denser when focused on an interactable.
	var dot := 1.0 + _focus * 0.8 + _hit_ready * 1.0
	_draw_root.draw_rect(Rect2(c - Vector2(dot, dot) * 0.5 + Vector2(1, 1), Vector2(dot, dot)), shadow)
	_draw_root.draw_rect(Rect2(c - Vector2(dot, dot) * 0.5, Vector2(dot, dot)), col)

func _draw_arm(center: Vector2, gap: float, arm: float, thickness: float, col: Color) -> void:
	# Four short bars with a hollow center — classic FPS, kept tiny.
	var ht := thickness * 0.5
	# Right
	_draw_root.draw_rect(Rect2(center.x + gap, center.y - ht, arm, thickness), col)
	# Left
	_draw_root.draw_rect(Rect2(center.x - gap - arm, center.y - ht, arm, thickness), col)
	# Down
	_draw_root.draw_rect(Rect2(center.x - ht, center.y + gap, thickness, arm), col)
	# Up
	_draw_root.draw_rect(Rect2(center.x - ht, center.y - gap - arm, thickness, arm), col)
