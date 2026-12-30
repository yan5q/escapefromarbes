extends CanvasLayer

## Lower-screen toast stack + upper-left objective brief.

@export var display_seconds: float = 3.8
@export var fade_seconds: float = 0.35
@export var max_stack: int = 3

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"
const FONT_TYPE := "res://assets/fonts/GeistPixel-Square.ttf"
const C_ACCENT := PixelUI.C_ACCENT

# Primary (newest) sits here; older entries shift downward.
const SLOT_BOTTOM := -36.0
const SLOT_HEIGHT := 52.0
const SLOT_GAP := 8.0

var _root: Control
var _font: FontFile
var _entries: Array[Dictionary] = []  # {label, tween, life}
var _brief_tag: Control   # small accent marker left of the objective
var _brief: Label
var _brief_hint: Label
var _brief_text: String = ""
var _font_type: Font
var _brief_rule: ColorRect
var _brief_box: PanelContainer
var _brief_tween: Tween
const BRIEF_HOLD := 5.0
const BRIEF_REST_ALPHA := 0.55


func _ready() -> void:
	layer = 20
	add_to_group("message_toast")
	_font = load(FONT_PATH) as FontFile
	_font_type = load(FONT_TYPE) as Font

	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Objective: pixel panel top-left with an amber "OBJECTIVE" tab.
	_brief_box = PanelContainer.new()
	_brief_box.position = Vector2(22, 18)
	_brief_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Minimal: no backing panel, just a small line of text with a drop shadow.
	_brief_box.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_brief_box.visible = false
	_root.add_child(_brief_box)
	var col := HBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brief_box.add_child(col)

	# Marker instead of an "OBJECTIVE" eyebrow: a small accent square on the
	# first line, like the objective lines in most third/first-person games.
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 9)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(pad)
	var mark := ColorRect.new()
	mark.color = PixelUI.C_ACCENT
	mark.custom_minimum_size = Vector2(6, 6)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(mark)
	_brief_tag = pad
	_brief_tag.modulate.a = 0.0
	_brief_tag.visible = false

	_brief = PixelUI.label("", 2, PixelUI.C_TEXT)
	_brief.custom_minimum_size = Vector2(0, 0)
	_brief.autowrap_mode = TextServer.AUTOWRAP_OFF
	_brief.modulate.a = 0.0
	_brief.visible = false
	col.add_child(_brief)
	# Where to read it again. A child, so it fades and hides with the objective.
	_brief_hint = PixelUI.label("J  notebook", 1, PixelUI.C_DIM)
	_brief.add_child(_brief_hint)
	_brief_rule = null


func _process(_delta: float) -> void:
	if _brief_box and _brief:
		_brief_box.visible = _brief.visible


func show_message(text: String) -> void:
	if _root == null:
		return
	# Demote existing toasts: push down, shrink, dim.
	for i in _entries.size():
		_demote_entry(_entries[i], i + 1)
	while _entries.size() >= max_stack:
		var old: Dictionary = _entries.pop_back()
		_kill_entry(old)

	var label := _make_toast_label(text, 0)
	_root.add_child(label)
	label.modulate.a = 0.0

	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 1.0, fade_seconds)
	# Things you say to yourself are written in lower case: they are typed out.
	# Notices ("New quest: ...") just appear.
	if text != "" and text[0] == text[0].to_lower():
		label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
		label.visible_characters = 0
		tween.parallel().tween_method(_say.bind(label), 0, text.length(), text.length() * 0.028)
	tween.tween_interval(display_seconds)
	tween.tween_property(label, "modulate:a", 0.0, fade_seconds)
	tween.tween_callback(func (): _remove_label(label))

	_entries.push_front({"label": label, "tween": tween, "rank": 0})


func _say(shown: int, label: Label) -> void:
	label.visible_characters = shown


func set_brief(text: String) -> void:
	if _brief == null:
		return
	var cleaned := text.strip_edges()
	if cleaned == _brief_text and _brief.visible:
		return
	_brief_text = cleaned
	_brief.text = _wrap(cleaned.substr(0, 1).to_upper() + cleaned.substr(1), 64)
	_brief_box.reset_size()
	_brief_hint.position = Vector2(0.0, _brief.get_minimum_size().y + 4.0)
	_brief.visible = cleaned != ""
	if _brief_tag:
		_brief_tag.visible = cleaned != ""
	if cleaned == "":
		_brief.modulate.a = 0.0
		if _brief_tag:
			_brief_tag.modulate.a = 0.0
		return
	# A new objective shows on a panel for a few seconds, then recedes to a
	# small dim line with no backing so it doesn't sit on top of the view.
	if _brief_tween:
		_brief_tween.kill()
	_brief.modulate.a = 0.0
	_brief_box.self_modulate.a = 0.0
	if _brief_tag:
		_brief_tag.modulate.a = 0.0
	_brief_tween = create_tween()
	_brief_tween.set_parallel(true)
	_brief_tween.tween_property(_brief_box, "self_modulate:a", 1.0, 0.35)
	_brief_tween.tween_property(_brief, "modulate:a", 0.9, 0.45)
	if _brief_tag:
		_brief_tween.tween_property(_brief_tag, "modulate:a", 1.0, 0.45)
	# New objective slides in a few pixels from the left.
	_brief_box.position.x = 14.0
	_brief_tween.tween_property(_brief_box, "position:x", 22.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_brief_tween.chain().tween_interval(BRIEF_HOLD)
	_brief_tween.chain().tween_property(_brief_box, "self_modulate:a", 0.0, 1.2)
	_brief_tween.parallel().tween_property(_brief, "modulate:a", BRIEF_REST_ALPHA, 1.2)
	if _brief_tag:
		_brief_tween.parallel().tween_property(_brief_tag, "modulate:a", 0.75, 1.2)


static func _wrap(t: String, n: int) -> String:
	var out := ""
	var line := ""
	for w in t.split(" "):
		if line.length() + w.length() + 1 > n and line != "":
			out += line + "\n"
			line = w
		else:
			line = w if line == "" else line + " " + w
	return out + line


func clear_brief() -> void:
	if _brief == null:
		return
	_brief_text = ""
	if not _brief.visible or _brief.modulate.a <= 0.01:
		_brief.visible = false
		_brief.text = ""
		if _brief_tag:
			_brief_tag.visible = false
			_brief_tag.modulate.a = 0.0
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_brief, "modulate:a", 0.0, 0.35)
	if _brief_tag:
		tw.tween_property(_brief_tag, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(func ():
		_brief.visible = false
		_brief.text = ""
		if _brief_tag:
			_brief_tag.visible = false
	)


func _make_toast_label(text: String, rank: int) -> Label:
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	_apply_rank_style(label, rank, false)
	return label


func _demote_entry(entry: Dictionary, new_rank: int) -> void:
	entry["rank"] = new_rank
	var label: Label = entry.get("label") as Label
	if label == null or not is_instance_valid(label):
		return
	_apply_rank_style(label, new_rank, true)


func _apply_rank_style(label: Label, rank: int, animate: bool) -> void:
	# rank 0 = newest (primary), higher = older / lower on screen. Floating
	# text with just the pixel drop shadow — no panel, so it doesn't box off
	# a chunk of the view.
	var dim := clampf(1.0 - rank * 0.3, 0.3, 1.0)
	PixelUI.style(label, 2, PixelUI.C_TEXT)
	label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var bottom := SLOT_BOTTOM - 96.0 - rank * 30.0
	if animate:
		label.self_modulate = Color(dim, dim, dim, 0.9)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(label, "offset_bottom", bottom, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(label, "offset_top", bottom, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		label.offset_left = 0.0
		label.offset_right = 0.0
		label.offset_top = bottom
		label.offset_bottom = bottom
		label.self_modulate = Color(1, 1, 1, 0.9)
		if rank == 0:
			label.modulate.a = 0.0


func _style_label(label: Label, size: int, color: Color) -> void:
	PixelUI.style(label, 2 if size < 26 else 3, color)


func _remove_label(label: Label) -> void:
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		if entry.get("label") == label:
			_entries.remove_at(i)
			break
	if is_instance_valid(label):
		label.queue_free()
	# Re-pack remaining so gaps close.
	for i in _entries.size():
		_demote_entry(_entries[i], i)


func _kill_entry(entry: Dictionary) -> void:
	var tween: Tween = entry.get("tween") as Tween
	if tween != null:
		tween.kill()
	var label: Label = entry.get("label") as Label
	if label != null and is_instance_valid(label):
		label.queue_free()
