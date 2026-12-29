extends CanvasLayer
class_name QuestLog

## Quest state + the journal (J). StoryDirector owns it: the main objective
## mirrors the HUD brief, side quests are started / advanced / completed from
## story beats. Saved as part of the save slot (to_dict / from_dict).
## The journal is read-only and does not pause the game, like the map.

signal changed

const SIDE_TOTAL := 4   # all four break the loop (docs/STORY.md)
const C_DONE := Color(0.5, 0.48, 0.45)

var chapter := 1
var chapter_title := "The night shift"
var main_step := ""
## id -> {title, giver, step, state ("active" | "done"), order}
var quests := {}
## Map marks the player has learned about: ["2:room_6b", ...]
var marks: Array[String] = []

var _root: Control
var _list: VBoxContainer
var _order := 0


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("quest_log")
	_build()
	visible = false


# --- State -----------------------------------------------------------------------

func set_main_step(text: String) -> void:
	main_step = text
	_changed()


func start(id: String, title: String, giver: String, step: String, quiet := false) -> void:
	if quests.has(id):
		return
	_order += 1
	quests[id] = {"title": title, "giver": giver, "step": step, "state": "active", "order": _order}
	if not quiet:
		_toast("New side quest: " + title)
	_changed()


func update(id: String, step: String) -> void:
	if not quests.has(id) or quests[id]["state"] == "done":
		return
	quests[id]["step"] = step
	_changed()


func complete(id: String) -> void:
	if not quests.has(id) or quests[id]["state"] == "done":
		return
	quests[id]["state"] = "done"
	_toast("Side quest done: " + str(quests[id]["title"]))
	_changed()


func state(id: String) -> String:
	return str(quests[id]["state"]) if quests.has(id) else ""


func done_count() -> int:
	var n := 0
	for id in quests:
		if quests[id]["state"] == "done":
			n += 1
	return n


func add_mark(floor_i: int, room_id: String) -> void:
	var key := "%d:%s" % [floor_i, room_id]
	if key in marks:
		return
	marks.append(key)
	_changed()


func clear_marks() -> void:
	if marks.is_empty():
		return
	marks.clear()
	_changed()


func to_dict() -> Dictionary:
	return {"quests": quests.duplicate(true), "marks": marks.duplicate(), "order": _order}


func from_dict(d: Dictionary) -> void:
	quests = (d.get("quests", {}) as Dictionary).duplicate(true)
	marks.clear()
	for m in d.get("marks", []):
		marks.append(str(m))
	_order = int(d.get("order", quests.size()))
	_changed()


func _changed() -> void:
	changed.emit()
	if visible:
		_refresh()


func _toast(text: String) -> void:
	var t := get_tree().get_first_node_in_group("message_toast")
	if t and t.has_method("show_message"):
		t.show_message(text)


# --- Journal UI ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("pause") or event.is_action_pressed("journal")):
		visible = false
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("journal"):
		return
	var loading := get_node_or_null("/root/Loading")
	if loading and loading.has_method("is_busy") and loading.call("is_busy"):
		return
	if get_tree().paused:
		return
	# One overlay at a time: the map closes when the journal opens.
	for m in get_tree().get_nodes_in_group("building_map"):
		(m as CanvasLayer).visible = false
	_refresh()
	visible = true
	get_viewport().set_input_as_handled()


func _process(_dt: float) -> void:
	if visible and get_tree().paused:
		visible = false   # the pause menu wins


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var wash := ColorRect.new()
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.color = Color(0.02, 0.02, 0.03, 0.93)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(wash)
	_list = VBoxContainer.new()
	_list.position = Vector2(96, 72)
	_list.custom_minimum_size = Vector2(720, 0)
	_list.add_theme_constant_override("separation", 0)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_list)
	var foot := HBoxContainer.new()
	# Bottom right, clear of the hotbar (bottom left) and the FPS line.
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	foot.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	foot.offset_right = -96
	foot.offset_bottom = -48
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(PixelUI.label("J", 2, PixelUI.C_ACCENT))
	foot.add_child(PixelUI.label("close", 2, PixelUI.C_DIM))
	_root.add_child(foot)


func _gap(h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	_list.add_child(g)


func _line(text: String, scale: int, col: Color, indent: float = 0.0) -> Label:
	var l := PixelUI.label(text, scale, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(720 - indent, 0)
	if indent > 0.0:
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", int(indent))
		m.add_child(l)
		_list.add_child(m)
	else:
		_list.add_child(l)
	return l


func _marker_row(text: String, col: Color, mark_col: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 10)
	var mark := ColorRect.new()
	mark.custom_minimum_size = Vector2(6, 6)
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mark.color = mark_col
	pad.add_child(mark)
	row.add_child(pad)
	var l := PixelUI.label(text, 3, col)
	row.add_child(l)
	_list.add_child(row)


func _sentence(text: String) -> String:
	var t := text.strip_edges()
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	_line("Chapter %d" % chapter, 2, PixelUI.C_DIM)
	_gap(4)
	_line(chapter_title, 5, PixelUI.C_TEXT)
	_gap(36)

	_line("Current", 2, PixelUI.C_DIM)
	_gap(8)
	_marker_row(_sentence(main_step) if main_step != "" else "Get home", PixelUI.C_TEXT, PixelUI.C_ACCENT)
	_gap(36)

	_line("Side quests   %d / %d" % [done_count(), SIDE_TOTAL], 2, PixelUI.C_DIM)
	_gap(8)
	if quests.is_empty():
		_line("Nothing yet. Somebody in this building always needs something.", 2, C_DONE)
		return
	var ids := quests.keys()
	# Active first (in the order they were picked up), finished below.
	ids.sort_custom(func (a, b):
		var da: bool = quests[a]["state"] == "done"
		var db: bool = quests[b]["state"] == "done"
		if da != db:
			return not da
		return int(quests[a]["order"]) < int(quests[b]["order"]))
	for id in ids:
		var q: Dictionary = quests[id]
		var done: bool = q["state"] == "done"
		_marker_row(str(q["title"]), C_DONE if done else PixelUI.C_TEXT,
				Color(0, 0, 0, 0) if done else PixelUI.C_ACCENT)
		var sub := "Done" if done else _sentence(str(q["step"]))
		if str(q["giver"]) != "":
			sub = str(q["giver"]) + "  —  " + sub
		_line(sub, 2, C_DONE if done else PixelUI.C_DIM, 18)
		_gap(18)
