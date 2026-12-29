extends CanvasLayer

## One save slot (user://save.json): autosaves at story checkpoints and the
## manual save on the office couch both write here. The main menu offers
## CONTINUE when it exists; GameSession hands the data to StoryDirector.

const PATH := "user://save.json"
const VERSION := 1

signal saved

## Data waiting to be applied by the next Main boot (set by GameSession).
var pending: Dictionary = {}

var _badge: Control
var _mark: ColorRect
var _label: Label
var _tw: Tween


func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_badge()


func has_save() -> bool:
	return not read().is_empty()


func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	if int(data.get("version", 0)) != VERSION:
		return {}
	return data


func write(data: Dictionary, show_badge: bool = true) -> bool:
	var out := data.duplicate(true)
	out["version"] = VERSION
	out["time"] = Time.get_unix_time_from_system()
	# Write to a temp file first so a crash mid-write can't eat the old save.
	var tmp := PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("SaveGame: cannot write %s" % tmp)
		return false
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	var dir := DirAccess.open("user://")
	if dir == null or dir.rename(tmp.get_file(), PATH.get_file()) != OK:
		push_warning("SaveGame: rename failed")
		return false
	if show_badge:
		_flash_badge()
	saved.emit()
	return true


func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func take_pending() -> Dictionary:
	var d := pending
	pending = {}
	return d


## "Chapter 1 — Locked out — 12 min ago" for the menu.
func describe(data: Dictionary = {}) -> String:
	var d := data if not data.is_empty() else read()
	if d.is_empty():
		return ""
	var parts: Array[String] = []
	parts.append("Chapter %d" % int(d.get("chapter", 1)))
	var where := str(d.get("label", ""))
	if where != "":
		parts.append(where)
	var age := Time.get_unix_time_from_system() - float(d.get("time", 0.0))
	parts.append(_age_text(age))
	return "  —  ".join(parts)


func _age_text(sec: float) -> String:
	if sec < 90.0:
		return "just now"
	if sec < 3600.0:
		return "%d min ago" % int(sec / 60.0)
	if sec < 86400.0 * 2.0:
		return "%d h ago" % int(sec / 3600.0)
	return "%d days ago" % int(sec / 86400.0)


# --- "Saving" badge (bottom left) -------------------------------------------------

func _build_badge() -> void:
	_badge = HBoxContainer.new()
	# Bottom right, just above the FPS counter, clear of the hotbar.
	_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_badge.offset_right = -12
	_badge.offset_bottom = -30
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_constant_override("separation", 10)
	_badge.modulate.a = 0.0
	add_child(_badge)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 7)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_child(pad)
	_mark = ColorRect.new()
	_mark.custom_minimum_size = Vector2(6, 6)
	_mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_mark.color = PixelUI.C_ACCENT
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_mark)
	_label = PixelUI.label("Saving", 2, PixelUI.C_TEXT)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override("outline_size", 4)
	_badge.add_child(_label)


func _flash_badge() -> void:
	if _tw:
		_tw.kill()
	_label.text = "Saving"
	_badge.modulate.a = 0.0
	_tw = create_tween()
	_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tw.tween_property(_badge, "modulate:a", 1.0, 0.25)
	# Marker blinks while "saving" — the write is instant, the beat is for the player.
	for i in 3:
		_tw.tween_property(_mark, "modulate:a", 0.2, 0.22)
		_tw.tween_property(_mark, "modulate:a", 1.0, 0.22)
	_tw.tween_callback(func (): _label.text = "Saved")
	_tw.tween_interval(1.1)
	_tw.tween_property(_badge, "modulate:a", 0.0, 0.6)
