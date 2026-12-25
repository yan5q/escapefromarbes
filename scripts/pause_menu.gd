extends CanvasLayer
class_name PauseMenu

## Esc toggles pause. PROCESS_MODE_ALWAYS + _input so it works even when the
## game tree is paused and even if the SubViewport would otherwise eat Esc.

signal resumed
signal quit_requested

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"

@onready var root_control: Control = $Root
@onready var content: Control = $Root/Margin
@onready var logo: TextureRect = $Root/Margin/Layout/TopBlock/Logo
@onready var status_label: Label = $Root/Margin/Layout/TopBlock/StatusLabel
@onready var hint_label: Label = $Root/Margin/Layout/BottomBlock/HintLabel
@onready var controls_label: Label = $Root/ControlsLabel
@onready var resume_button: Button = $Root/Margin/Layout/MenuBlock/ResumeButton
@onready var quit_button: Button = $Root/Margin/Layout/MenuBlock/QuitButton

var _paused: bool = false
var _settings_btn: Button
var _settings: SettingsMenu
var _font: FontFile
var _tween: Tween
var _resume_base := "CONTINUE"
var _quit_base := "ABANDON"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("pause_menu")
	root_control.visible = false
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load(FONT_PATH) as FontFile
	_apply_theme()
	_refresh_controls_hint()
	_settings_btn = Button.new()
	_settings_btn.name = "SettingsButton"
	resume_button.get_parent().add_child(_settings_btn)
	resume_button.get_parent().move_child(_settings_btn, quit_button.get_index())
	_settings_btn.custom_minimum_size = resume_button.custom_minimum_size
	_style_menu_button(_settings_btn, Color(0.78, 0.74, 0.64, 1.0), Color(0.95, 0.9, 0.78, 1.0))
	_settings_btn.pressed.connect(_open_settings)
	_settings_btn.focus_entered.connect(_refresh_button_labels)
	_settings_btn.focus_exited.connect(_refresh_button_labels)
	resume_button.pressed.connect(resume)
	quit_button.pressed.connect(_on_quit_pressed)
	resume_button.focus_entered.connect(_refresh_button_labels)
	resume_button.focus_exited.connect(_refresh_button_labels)
	quit_button.focus_entered.connect(_refresh_button_labels)
	quit_button.focus_exited.connect(_refresh_button_labels)
	_refresh_button_labels()

func _open_settings() -> void:
	if _settings != null:
		return
	_settings = SettingsMenu.new()
	_settings.closed.connect(func ():
		_settings = null
		_settings_btn.grab_focus()
	)
	root_control.add_child(_settings)


func _input(event: InputEvent) -> void:
	var loading := get_node_or_null("/root/Loading")
	if loading and loading.has_method("is_busy") and loading.call("is_busy"):
		return   # the game waits behind the loading walk
	if not event.is_action_pressed("pause"):
		return
	if _settings != null:
		return  # the settings overlay handles Esc itself
	toggle()
	get_viewport().set_input_as_handled()

func toggle() -> void:
	if _paused:
		resume()
	else:
		pause()

func is_paused() -> bool:
	return _paused

func pause() -> void:
	if _paused:
		return
	_paused = true
	get_tree().paused = true
	root_control.visible = true
	root_control.mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_game_input_enabled(false)
	_play_open()
	_refresh_controls_hint()
	resume_button.grab_focus()
	_refresh_button_labels()

func resume() -> void:
	if _settings != null:
		_settings.queue_free()
		_settings = null
	# Always clear overlay/pause state — even if we got out of sync — so the
	# player can never get stuck behind a visible pause root.
	_paused = false
	if get_tree().paused:
		get_tree().paused = false
	root_control.visible = false
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_game_input_enabled(true)
	if _tween != null:
		_tween.kill()
		_tween = null
	if content != null:
		content.modulate.a = 1.0
	if controls_label != null:
		controls_label.modulate.a = 1.0
	resumed.emit()

func _set_game_input_enabled(enabled: bool) -> void:
	var main := get_tree().current_scene
	if main == null:
		return
	if main.has_node("SubViewportContainer"):
		var container: SubViewportContainer = main.get_node("SubViewportContainer")
		container.mouse_filter = (
			Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		)
	if main.has_node("SubViewportContainer/GameViewport"):
		var vp: SubViewport = main.get_node("SubViewportContainer/GameViewport")
		vp.gui_disable_input = not enabled

func _on_quit_pressed() -> void:
	quit_requested.emit()
	get_tree().quit()

func _play_open() -> void:
	if _tween != null:
		_tween.kill()
	content.modulate.a = 0.0
	controls_label.modulate.a = 0.0
	logo.modulate.a = 0.0
	logo.pivot_offset = logo.custom_minimum_size * 0.5
	logo.scale = Vector2(0.97, 0.97)
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	_tween.tween_property(content, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(controls_label, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(logo, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(logo, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _apply_theme() -> void:
	_style_label(status_label, 14, Color(0.58, 0.54, 0.46, 1.0))
	_style_label(hint_label, 12, Color(0.36, 0.34, 0.3, 1.0))
	_style_label(controls_label, 11, Color(0.36, 0.34, 0.3, 1.0))
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_menu_button(resume_button, Color(0.86, 0.82, 0.72, 1.0), Color(1.0, 0.96, 0.86, 1.0))
	_style_menu_button(quit_button, Color(0.5, 0.42, 0.38, 1.0), Color(0.82, 0.55, 0.48, 1.0))


func _refresh_controls_hint() -> void:
	controls_label.text = ControlsCopy.lines(ControlsCopy.include_inventory())
	hint_label.text = "[ ESC ]  resume"

func _style_label(label: Label, _size: int, color: Color) -> void:
	PixelUI.style(label, 2, color)

func _style_menu_button(button: Button, idle: Color, hover: Color) -> void:
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", empty)
	button.add_theme_stylebox_override("pressed", empty)
	button.add_theme_stylebox_override("focus", empty)
	PixelUI.style(button, 3, idle)
	button.add_theme_color_override("font_hover_color", hover)
	button.add_theme_color_override("font_pressed_color", hover.darkened(0.12))
	button.add_theme_color_override("font_focus_color", hover)

func _refresh_button_labels() -> void:
	resume_button.text = _focused_label(resume_button, _resume_base)
	quit_button.text = _focused_label(quit_button, _quit_base)
	if _settings_btn:
		_settings_btn.text = _focused_label(_settings_btn, "SETTINGS")

func _focused_label(button: Button, base: String) -> String:
	if button.has_focus():
		return "►  %s" % base
	return "   %s" % base
