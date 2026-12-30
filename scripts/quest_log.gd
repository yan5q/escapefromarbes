extends CanvasLayer
class_name QuestLog

## Quest state + the journal (J). StoryDirector owns it: the main objective
## mirrors the HUD brief, side quests are started / advanced / completed from
## story beats. Saved as part of the save slot (to_dict / from_dict).
## The journal is read-only and does not pause the game, like the map.

signal changed

const SIDE_TOTAL := 5   # all five break the loop (docs/STORY.md)
## Quests that don't count toward the total (none right now).
const OPTIONAL := []
## Ink on the notebook's paper (the page itself is drawn by the pause menu).
const C_DONE := Color(0.47, 0.43, 0.36)
const HAND := "res://assets/fonts/SpecialElite-Regular.ttf"
const PAGE_W := 400.0
const C_INK := Color(0.13, 0.13, 0.2)
const C_PENCIL := Color(0.31, 0.29, 0.27)
const C_PEN := Color(0.58, 0.1, 0.09)

var chapter := 1
var chapter_title := "The night shift"
var main_step := ""
var where := ""   # how to get there from here
## id -> {title, giver, step, state ("active" | "done"), order}
var quests := {}
## Map marks the player has learned about: ["2:room_6b", ...]
var marks: Array[String] = []

var _list: VBoxContainer
var _order := 0


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("quest_log")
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
	_changed()


func state(id: String) -> String:
	return str(quests[id]["state"]) if quests.has(id) else ""


func done_count() -> int:
	var n := 0
	for id in quests:
		if quests[id]["state"] == "done" and not id in OPTIONAL:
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


func _toast(text: String) -> void:
	var t := get_tree().get_first_node_in_group("message_toast")
	if t and t.has_method("show_message"):
		t.show_message(text)


# --- Journal UI ------------------------------------------------------------------

## The pause menu's Notebook tab lays it out on its two pages.
## (J opens the pause menu on that tab; this layer never shows itself.)
func render_into(left: VBoxContainer, right: VBoxContainer) -> void:
	_list = left
	_write_now()
	_list = right
	_write_quests()


func _gap(h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	_list.add_child(g)


## A line written by hand on the page.
func _line(text: String, size: int, col: Color, indent := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", load(HAND))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(PAGE_W - indent, 0)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", int(indent))
	m.add_child(l)
	_list.add_child(m)
	return l


## A note with a hand-drawn box in front, ticked and struck out when done.
func _note(text: String, done: bool) -> void:
	var l := _line(text, 23, C_DONE if done else C_INK, 32)
	l.draw.connect(func ():
		var pen := C_DONE if done else C_INK
		l.draw_polyline(PackedVector2Array([Vector2(-31, 6), Vector2(-15, 5), Vector2(-14, 21), Vector2(-30, 22), Vector2(-31, 5)]), pen, 1.8, true)
		if done:
			l.draw_polyline(PackedVector2Array([Vector2(-28, 13), Vector2(-23, 19), Vector2(-9, 0)]), C_PEN, 2.6, true)
			var w := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
			l.draw_line(Vector2(-2, 15), Vector2(minf(w, l.size.x) + 5, 12), C_DONE, 1.8, true))


func _sentence(text: String) -> String:
	var t := text.strip_edges()
	return t.substr(0, 1).to_upper() + t.substr(1) if t != "" else t


func _clear_page() -> void:
	for c in _list.get_children():
		c.queue_free()


func _write_now() -> void:
	_clear_page()
	_line("chapter %d" % chapter, 17, C_PENCIL)
	_line(chapter_title, 32, C_INK)
	_gap(12)
	_line("now:", 20, C_PEN)
	_gap(6)
	var l := _line(_sentence(main_step) if main_step != "" else "Get home.", 26, C_INK)
	l.draw.connect(func ():      # underlined twice, in red
		var w := minf(l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x, l.size.x)
		l.draw_line(Vector2(0, l.size.y + 3), Vector2(w, l.size.y + 1), C_PEN, 2.0, true)
		l.draw_line(Vector2(6, l.size.y + 7), Vector2(w * 0.8, l.size.y + 6), C_PEN, 1.6, true))
	if where != "":
		_gap(18)
		_line(where, 19, C_PENCIL)
	_gap(26)
	_line("so i don't forget:", 17, C_PEN)
	_gap(4)
	_line(ControlsCopy.lines(true).to_lower().replace("\n", ", ").replace("    ", ", ").replace("  ", " "), 15, C_PENCIL)


func _write_quests() -> void:
	_clear_page()
	_line("things people want    %d / %d" % [done_count(), SIDE_TOTAL], 17, C_PENCIL)
	_gap(16)
	if quests.is_empty():
		_line("Nothing yet. Somebody in this building always needs something.", 20, C_DONE)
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
		_note(str(q["title"]), done)
		if not done:
			var sub := _sentence(str(q["step"]))
			if str(q["giver"]) != "":
				sub = str(q["giver"]) + ": " + sub
			_line(sub, 18, C_PENCIL, 32)
		_gap(12)
