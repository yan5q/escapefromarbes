extends Control
class_name MusicPack

## The hidden Arbes Music Pack: type "arbes" on the title screen. A plain list of the
## game's music (GameAudio.MUSIC_PACK); Enter / click plays one right there in the menu,
## Esc goes back and the chosen track keeps playing.

signal closed

const C_SEL := PixelUI.C_ACCENT
const C_ITEM := Color(0.78, 0.77, 0.74)
const C_DIM := Color(0.5, 0.49, 0.47)
const LEFT := 96.0
const TOP := 150.0
const ROW_H := 74.0
const CREDIT := "Made with Paprika from recorded instruments.\nSalamander Grand Piano V3 by Alexander Holm, licensed under CC-BY 3.0.\nVSCO 2 Community Edition by Versilian Studios (CC0)."

var _rows: Array[Button] = []
var _names: Array[Label] = []
var _lines: Array[Label] = []
var _focus := 0
var _time: Label
var _ga: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ga = get_node_or_null("/root/GameAudio")
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var title := PixelUI.label("Arbes Music Pack", 4, PixelUI.C_TEXT)
	title.position = Vector2(LEFT, 64)
	add_child(title)

	var pack: Array = _ga.MUSIC_PACK if _ga else []
	var empty := StyleBoxEmpty.new()
	for i in pack.size():
		var row := Button.new()
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			row.add_theme_stylebox_override(st, empty)
		row.position = Vector2(LEFT, TOP + i * ROW_H)
		row.size = Vector2(1280 - LEFT * 2.0, ROW_H - 8.0)
		var name_l := PixelUI.label("%02d  %s" % [i + 1, str(pack[i][0])], 3, C_ITEM)
		name_l.position = Vector2.ZERO
		row.add_child(name_l)
		var line := PixelUI.label(str(pack[i][2]), 1, C_DIM)
		line.position = Vector2(62, 38)
		row.add_child(line)
		add_child(row)
		row.mouse_entered.connect(func (): _set_focus(i))
		row.pressed.connect(func (): _play(i))
		_rows.append(row)
		_names.append(name_l)
		_lines.append(line)

	_time = PixelUI.label("", 2, C_DIM)
	_time.position = Vector2(LEFT, TOP + pack.size() * ROW_H + 18.0)
	add_child(_time)

	var credit := PixelUI.label(CREDIT, 1, C_DIM)
	credit.position = Vector2(LEFT, 720 - 120)
	add_child(credit)
	var back := PixelUI.label("Enter  play      Esc  back", 1, C_DIM)
	back.position = Vector2(1280 - LEFT - 260, 64 + 14)
	add_child(back)

	# Open on whatever is playing now.
	var now := str(_ga.call("music_track")) if _ga else ""
	for i in pack.size():
		if str(pack[i][1]) == now:
			_focus = i
	_set_focus(_focus, true)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)


func _process(_delta: float) -> void:
	if _ga == null:
		return
	var p: Vector2 = _ga.call("music_progress")
	var now := str(_ga.call("music_track"))
	var title := ""
	for e in _ga.MUSIC_PACK:
		if str(e[1]) == now:
			title = str(e[0])
	_time.text = "Now playing  %s   %s / %s" % [title, _clock(p.x), _clock(p.y)] if p.y > 0.0 else ""
	for i in _names.size():
		var on := str(_ga.MUSIC_PACK[i][1]) == now
		_names[i].text = ("%02d  %s" % [i + 1, str(_ga.MUSIC_PACK[i][0])]) + ("   <" if on else "")


func _clock(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("ui_down"):
		_set_focus(posmod(_focus + 1, _rows.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		_set_focus(posmod(_focus - 1, _rows.size()))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_play(_focus)
		get_viewport().set_input_as_handled()


func _set_focus(i: int, silent := false) -> void:
	if not silent and i != _focus and _ga:
		_ga.call("play", "switch", null, -18.0, 1.6)
	_focus = i
	for k in _rows.size():
		_names[k].add_theme_color_override("font_color", C_SEL if k == i else C_ITEM)


func _play(i: int) -> void:
	_set_focus(i, true)
	if _ga:
		_ga.call("music_play", str(_ga.MUSIC_PACK[i][1]))


func close() -> void:
	set_process_input(false)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(self, "modulate:a", 0.0, 0.16)
	tw.tween_callback(func ():
		closed.emit()
		queue_free()
	)
