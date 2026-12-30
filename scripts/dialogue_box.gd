extends CanvasLayer
class_name DialogueBox

## Atmospheric dialogue + choice UI. Typewriter text, live 3D bust portraits,
## slide/fade motion. Blocks player input while open.

signal line_finished
signal choice_made(choice_id: String)
signal closed

const FONT_PIXEL := "res://assets/fonts/GeistPixel-Square.ttf"
const FONT_ELITE := "res://assets/fonts/SpecialElite-Regular.ttf"
const GRAIN_SHADER := "res://shaders/menu_grain.gdshader"

const PORTRAIT_MODELS := {
	"Petr": "res://assets/characters/models/casual.glb",
	"Patrik": "res://assets/characters/models/suit.glb",
	"Mr. T": "res://assets/characters/models/suit.glb",
}

const PORTRAIT_LOOKS := {
	"Petr": "petr",
	"Patrik": "patrik",
	"Mr. T": "mr_t",
}

const PORTRAIT_TINTS := {
	"Petr": Color(0.92, 0.86, 0.7, 1.0),
	"Patrik": Color(0.82, 0.82, 0.8, 1.0),
	"Mr. T": Color(0.95, 0.62, 0.55, 1.0),
}

const CHAR_DELAY := 0.028
const PUNCT_DELAY := 0.12
const PANEL_SLIDE := 28.0
const CHAR_SHADER := "res://shaders/character_ps1.gdshader"
const HIDE_NAME_HINTS := [
	"knife", "crossbow", "throwable", "spellbook", "wand", "staff",
	"axe", "shield", "mug", "cape", "hat", "hood", "quiver", "sword",
]

var _root: Control
var _dim: ColorRect
var _grain: ColorRect
var _panel: PanelContainer
var _portrait_wrap: Control
var _portrait_viewport: SubViewport
var _portrait_container: SubViewportContainer
var _portrait_world: Node3D
var _portrait_model: Node3D
var _portrait_cam: Camera3D
var _portrait_light: OmniLight3D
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
var _portrait_tween: Tween
var _current_speaker: String = ""
var _current_portrait_speaker: String = ""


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
	if _hint.visible and _awaiting_advance and not _typing:
		_hint_blink += delta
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
	_hint.text = "E  continue"
	_hint.modulate.a = 0.55
	_set_speaker(speaker)
	_start_typewriter(text)
	_set_portrait(speaker)
	_open_ui(false)


func show_choices(speaker: String, text: String, choices: Array) -> void:
	_choices.clear()
	for c in choices:
		_choices.append(c)
	_choice_mode = true
	_confirm_mode = false
	_pending_choice = ""
	_set_speaker(speaker)
	_start_typewriter(text)
	_hint.visible = false
	_set_portrait(speaker)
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
	_set_portrait("")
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
	if _portrait_tween:
		_portrait_tween.kill()
		_portrait_tween = null
	_ui_tween = create_tween()
	_ui_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ui_tween.set_parallel(true)
	_ui_tween.tween_property(_dim, "modulate:a", 0.0, 0.22)
	_ui_tween.tween_property(_grain, "modulate:a", 0.0, 0.22)
	_ui_tween.tween_property(_panel, "modulate:a", 0.0, 0.22)
	_ui_tween.tween_property(_panel, "offset_top", _panel_rest_top + PANEL_SLIDE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_ui_tween.tween_property(_panel, "offset_bottom", _panel_rest_bottom + PANEL_SLIDE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_ui_tween.tween_property(_portrait_wrap, "modulate:a", 0.0, 0.18)
	_ui_tween.chain().tween_callback(_finish_close)


func _finish_close() -> void:
	# A new show_line may have reopened during the out animation.
	if _open:
		return
	_root.visible = false
	_clear_portrait_model()
	_portrait_wrap.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if _choice_mode:
		return
	if event.is_action_pressed("interact") or (
		event is InputEventKey and event.pressed and not event.echo
		and event.physical_keycode == KEY_SPACE
	):
		if _typing:
			_complete_typewriter()
			get_viewport().set_input_as_handled()
			return
		if _awaiting_advance:
			_awaiting_advance = false
			line_finished.emit()
			get_viewport().set_input_as_handled()


func _open_ui(force_reopen: bool) -> void:
	var was_open := _open and _root.visible and _panel.modulate.a > 0.5
	_open = true
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Cancel any in-flight close so the next line isn't wiped by _finish_close.
	_kill_ui_tween()
	if was_open and not force_reopen:
		# Soft punch when swapping lines without full reopen.
		_panel.modulate.a = 1.0
		_dim.modulate.a = 1.0
		_grain.modulate.a = 1.0
		_panel.offset_top = _panel_rest_top
		_panel.offset_bottom = _panel_rest_bottom
		_ui_tween = create_tween()
		_ui_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_panel.modulate = Color(1.08, 1.05, 0.98, 1.0)
		_ui_tween.tween_property(_panel, "modulate", Color(1, 1, 1, 1), 0.18)
		return
	_dim.modulate.a = 0.0
	_grain.modulate.a = 0.0
	_panel.modulate.a = 0.0
	_panel.offset_top = _panel_rest_top + PANEL_SLIDE
	_panel.offset_bottom = _panel_rest_bottom + PANEL_SLIDE
	_ui_tween = create_tween()
	_ui_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_ui_tween.set_parallel(true)
	_ui_tween.tween_property(_dim, "modulate:a", 1.0, 0.28)
	_ui_tween.tween_property(_grain, "modulate:a", 1.0, 0.35)
	_ui_tween.tween_property(_panel, "modulate:a", 1.0, 0.28)
	_ui_tween.tween_property(_panel, "offset_top", _panel_rest_top, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ui_tween.tween_property(_panel, "offset_bottom", _panel_rest_bottom, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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


func _set_portrait(speaker: String) -> void:
	var path: String = str(PORTRAIT_MODELS.get(speaker, ""))
	if path == "" or not ResourceLoader.exists(path):
		_hide_portrait()
		return
	_ensure_portrait_world()
	if speaker != _current_portrait_speaker:
		_spawn_portrait_model(path, speaker)
	else:
		_tint_portrait_model(speaker)
	_portrait_wrap.visible = true
	_portrait_wrap.modulate.a = 0.0
	_portrait_wrap.scale = Vector2(0.92, 0.92)
	if _portrait_tween:
		_portrait_tween.kill()
	_portrait_tween = create_tween()
	_portrait_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_portrait_tween.set_parallel(true)
	_portrait_tween.tween_property(_portrait_wrap, "modulate:a", 1.0, 0.35)
	_portrait_tween.tween_property(_portrait_wrap, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_portrait_tween.chain().tween_callback(_start_portrait_breath)


func _hide_portrait() -> void:
	if _portrait_tween:
		_portrait_tween.kill()
		_portrait_tween = null
	_portrait_wrap.visible = false
	_clear_portrait_model()


func _ensure_portrait_world() -> void:
	if _portrait_viewport != null:
		return
	_portrait_container = SubViewportContainer.new()
	_portrait_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_container.stretch = true
	_portrait_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_wrap.add_child(_portrait_container)

	_portrait_viewport = SubViewport.new()
	_portrait_viewport.transparent_bg = true
	_portrait_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_portrait_viewport.size = Vector2i(280, 360)
	_portrait_viewport.own_world_3d = true
	_portrait_container.add_child(_portrait_viewport)

	_portrait_world = Node3D.new()
	_portrait_world.name = "PortraitWorld"
	_portrait_viewport.add_child(_portrait_world)

	_portrait_cam = Camera3D.new()
	_portrait_cam.fov = 28.0
	_portrait_cam.current = true
	_portrait_cam.position = Vector3(0.0, 1.45, 2.15)
	_portrait_world.add_child(_portrait_cam)
	_portrait_cam.look_at(Vector3(0.0, 1.35, 0.0), Vector3.UP)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.92, 0.82, 1.0)
	key.light_energy = 1.35
	key.rotation_degrees = Vector3(-35.0, 40.0, 0.0)
	_portrait_world.add_child(key)

	_portrait_light = OmniLight3D.new()
	_portrait_light.light_color = Color(0.85, 0.7, 0.55, 1.0)
	_portrait_light.light_energy = 1.8
	_portrait_light.omni_range = 4.0
	_portrait_light.position = Vector3(-0.6, 1.6, 1.4)
	_portrait_world.add_child(_portrait_light)


func _spawn_portrait_model(path: String, speaker: String) -> void:
	_clear_portrait_model()
	_current_portrait_speaker = speaker
	var packed := load(path)
	if not (packed is PackedScene):
		return
	_portrait_model = (packed as PackedScene).instantiate() as Node3D
	_portrait_model.name = "PortraitModel"
	_portrait_model.scale = Vector3.ONE * 0.95
	_portrait_model.rotation_degrees.y = 18.0
	_portrait_world.add_child(_portrait_model)
	_hide_fantasy_props(_portrait_model)
	_tint_portrait_model(speaker)
	var anim := _find_anim(_portrait_model)
	if anim:
		for clip in ["Idle", "Idle_Neutral", "CharacterArmature|Idle", "Unarmed_Idle"]:
			if anim.has_animation(clip):
				var a := anim.get_animation(clip)
				if a:
					a.loop_mode = Animation.LOOP_LINEAR
				anim.play(clip)
				break
			# Godot may import as library/clip
			for existing in anim.get_animation_list():
				var c := str(existing)
				if c.ends_with("/Idle") or c.ends_with("|Idle") or c.ends_with("/Idle_Neutral"):
					var a2 := anim.get_animation(c)
					if a2:
						a2.loop_mode = Animation.LOOP_LINEAR
					anim.play(c)
					return


func _tint_portrait_model(speaker: String) -> void:
	if _portrait_model == null:
		return
	var tint: Color = PORTRAIT_TINTS.get(speaker, Color(0.9, 0.85, 0.75, 1.0))
	_apply_portrait_materials(_portrait_model, tint)


func _apply_portrait_materials(n: Node, tint: Color) -> void:
	if n == _portrait_model:
		var look_id: String = str(PORTRAIT_LOOKS.get(_current_portrait_speaker, ""))
		if CharacterLook.has_look(look_id):
			CharacterLook.apply(_portrait_model, look_id)
			return
	var shader := load(CHAR_SHADER) as Shader
	if n is MeshInstance3D and shader:
		var mi := n as MeshInstance3D
		var count := mi.mesh.get_surface_count() if mi.mesh else 0
		for si in count:
			var mat := ShaderMaterial.new()
			mat.shader = shader
			mat.set_shader_parameter("albedo_color", Color(0, 0, 0, 1))
			mat.set_shader_parameter("use_texture", 0.0)
			mat.set_shader_parameter("tint", Color(1, 1, 1, 1))
			mi.set_surface_override_material(si, mat)
	for c in n.get_children():
		_apply_portrait_materials(c, tint)


func _clear_portrait_model() -> void:
	if _portrait_model and is_instance_valid(_portrait_model):
		_portrait_model.queue_free()
	_portrait_model = null
	_current_portrait_speaker = ""


func _hide_fantasy_props(n: Node) -> void:
	var lname := String(n.name).to_lower()
	for hint in HIDE_NAME_HINTS:
		if hint in lname:
			if n is Node3D:
				(n as Node3D).visible = false
			break
	for c in n.get_children():
		_hide_fantasy_props(c)


func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var found := _find_anim(c)
		if found:
			return found
	return null


func _start_portrait_breath() -> void:
	if not _portrait_wrap.visible or not _open:
		return
	if _portrait_tween:
		_portrait_tween.kill()
	_portrait_tween = create_tween()
	_portrait_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_portrait_tween.set_loops()
	_portrait_tween.tween_property(_portrait_wrap, "scale", Vector2(1.015, 1.015), 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_portrait_tween.tween_property(_portrait_wrap, "scale", Vector2.ONE, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_typewriter(text: String) -> void:
	_full_text = text
	_typed_len = 0
	_type_accum = 0.0
	_body.text = ""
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
		_body.text = _full_text.substr(0, _typed_len)
		_babble(ch)
	if _typed_len >= _full_text.length():
		_typing = false
		_body.text = _full_text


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
	_body.text = _full_text
	_type_accum = 0.0


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_dim = ColorRect.new()
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.015, 0.015, 0.02, 0.55)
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

	# Portrait sits above the panel, left-aligned (live 3D bust).
	_portrait_wrap = Control.new()
	_portrait_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_portrait_wrap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_portrait_wrap.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_portrait_wrap.offset_left = -340.0
	_portrait_wrap.offset_right = -200.0
	_portrait_wrap.offset_top = -390.0
	_portrait_wrap.offset_bottom = -210.0
	_portrait_wrap.pivot_offset = Vector2(70, 180)
	_portrait_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_wrap.visible = false
	_portrait_wrap.clip_contents = true
	_root.add_child(_portrait_wrap)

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
	# Defer focus until buttons exist next frame.
	var i := 0
	for entry in _choices:
		var btn := Button.new()
		btn.text = "›  %s" % str(entry.get("label", "?"))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.flat = true
		_style_button(btn)
		var id := str(entry.get("id", ""))
		btn.pressed.connect(_on_choice_pressed.bind(id))
		_choice_row.add_child(btn)
		if animate:
			btn.modulate.a = 0.0
			btn.offset_left = -12.0
			var tw := create_tween()
			tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tw.tween_interval(0.08 + i * 0.07)
			tw.tween_property(btn, "modulate:a", 1.0, 0.22)
		i += 1
	if _choice_row.get_child_count() > 0:
		(_choice_row.get_child(0) as Button).call_deferred("grab_focus")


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
	if not _confirm_mode:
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
