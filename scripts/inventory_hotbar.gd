extends CanvasLayer
class_name InventoryHotbar

## Lucid Blocks–style circular hotbar (bottom-left). Keys 1–4 + mouse wheel.
## Selection eases smoothly; name tag fades in above the active slot.

signal selection_changed(item_id: String)
signal item_used(item_id: String)

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"
const SLOT_TEX := "res://assets/ui/inventory/inv_slot.png"
const SELECT_TEX := "res://assets/ui/inventory/inv_slot_selected.png"

const ITEM_DEFS := {
	"cigarettes": {
		"name": "CIGARETTES",
		"icon": "res://assets/ui/inventory/item_cigarettes.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_cigarettes_held.png",
		"held_size": 240.0,
	},
	"cutter": {
		"name": "CARDBOARD CUTTER",
		"icon": "res://assets/ui/inventory/item_cutter.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_cutter_held.png",
		"held_size": 240.0,
	},
	"screwdriver": {
		"name": "SCREWDRIVER",
		"icon": "res://assets/ui/inventory/item_screwdriver.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_screwdriver_held.png",
		"held_size": 240.0,
	},
	"clip": {
		"name": "PAPER CLIP",
		"icon": "res://assets/ui/inventory/item_clip.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_clip_held.png",
		"held_size": 240.0,
	},
	"switch": {
		"name": "NETWORK SWITCH",
		"icon": "res://assets/ui/inventory/item_switch.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_switch_held.png",
		"held_size": 240.0,
	},
	"energy": {
		"name": "ENERGY DRINK",
		"icon": "res://assets/ui/inventory/item_energy.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_energy_held.png",
		"held_size": 240.0,
	},
	"vacuum": {
		"name": "VACUUM",
		"icon": "res://assets/ui/inventory/item_vacuum.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_vacuum_held.png",
		"held_size": 240.0,
	},
	"keys": {
		"name": "KEYS",
		"icon": "res://assets/ui/inventory/item_keys.png",
		"held": true,
		"held_tex": "res://assets/ui/inventory/item_keys_held.png",
		"held_size": 230.0,
	},
}

const SLOT_COUNT := 4
const SLOT_SIZE := 60.0
const SLOT_GAP := 4.0
const FONT_TYPE := "res://assets/fonts/GeistPixel-Square.ttf"
const FONT_MONO := "res://assets/fonts/GeistMono-Regular.ttf"
# Shared HUD palette (matches the menus).
const C_TEXT := Color(0.86, 0.82, 0.72)
const C_DIM := Color(0.48, 0.45, 0.39)
const C_ACCENT := PixelUI.C_ACCENT
const C_FILL := Color(0.03, 0.033, 0.04, 0.62)
const C_LINE := Color(0.86, 0.8, 0.66, 0.22)
# Icons: 3D models rendered tiny and scaled up exactly 2x with nearest
# filtering, so they read as crisp pixel sprites.
const ICON_PX := 28
const ICON_SCALE := 2

var _root: Control
var _bar: Control
var _held: TextureRect
var _name_label: Label
var _health_row: HBoxContainer
var _health_pips: Array[ColorRect] = []
var _slots: Array[Control] = []
var _icons: Array[TextureRect] = []
var _select_ring: TextureRect
var _font: FontFile
var _font_type: Font
var _font_mono: Font
var _vm = null  # 3D viewmodel hook (unused: held items are 2D sprites)
var _icon_vps: Array[SubViewport] = []
var _icon_pivots: Array[Node3D] = []
var _slot_draw: Array[Control] = []
var _tex_slot: Texture2D
var _tex_sel: Texture2D
var _slot_lift: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _spin: float = 0.0
var _held_textures: Dictionary = {}  # item_id -> Texture2D (black keyed)

## Sparse item ids in slot order (empty string = vacant).
var _items: Array[String] = ["", "", "", ""]
var _selected: int = 0
var _visual_selected: float = 0.0
var _visible_bar: bool = false
var _enabled: bool = true
var _name_alpha: float = 0.0
var _select_pulse: float = 0.0
var _hp: int = 0
var _hp_max: int = 0
var _health_visible: bool = false
var _health_hit_flash: float = 0.0
var _held_alpha: float = 0.0
var _held_bob: float = 0.0
var _held_item_id: String = ""
var _held_base_size: float = 210.0
var _held_base_left: float = -210.0
var _held_base_top: float = -210.0
var _held_base_right: float = 0.0
var _held_base_bottom: float = 0.0
var _held_light: Color = Color(0.28, 0.28, 0.32, 1.0)
var _held_light_target: Color = Color(0.28, 0.28, 0.32, 1.0)
var _light_sample_left: float = 0.0
var _light_cache_left: float = 0.0
var _cached_lights: Array = []
var _held_draw: float = 1.0  # 0 = just selected (off-screen), 1 = settled
var _held_draw_vel: float = 0.0
var _swing_punch: float = 0.0
var _smear: float = 0.0
var _cig_ember: float = 0.0
var _key_jingle: float = 0.0
var _inspect_boost: float = 0.0


func _ready() -> void:
	layer = 18
	add_to_group("inventory")
	_font = load(FONT_PATH) as FontFile
	_font_type = load(FONT_TYPE) as Font
	_font_mono = load(FONT_MONO) as Font
	_build_ui()
	set_bar_visible(false)
	set_process(true)


func _process(delta: float) -> void:
	visible = not HandGame.running(self)
	_ensure_viewmodel()
	_spin += delta
	if _visible_bar:
		for i in SLOT_COUNT:
			var target := 1.0 if i == _selected else 0.0
			_slot_lift[i] = lerpf(_slot_lift[i], target, 1.0 - exp(-12.0 * delta))
			_slot_draw[i].queue_redraw()
			_update_icon(i, delta)
		_visual_selected = lerpf(_visual_selected, float(_selected), 1.0 - exp(-14.0 * delta))
		_select_pulse = move_toward(_select_pulse, 0.0, delta * 2.8)
		_name_alpha = lerpf(_name_alpha, 1.0, 1.0 - exp(-10.0 * delta))
		_health_hit_flash = move_toward(_health_hit_flash, 0.0, delta * 2.2)
		_layout_selection()
		_layout_health()
		if _name_label:
			_name_label.modulate.a = _name_alpha
	_update_held_item(delta)


func _unhandled_input(event: InputEvent) -> void:
	if not _visible_bar or not _enabled or get_tree().paused:
		return
	var dlg := get_tree().get_first_node_in_group("dialogue_box")
	if dlg != null and dlg.has_method("is_open") and dlg.is_open():
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_relative(-1)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_relative(1)
			get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1:
				select_slot(0)
				get_viewport().set_input_as_handled()
			KEY_2:
				select_slot(1)
				get_viewport().set_input_as_handled()
			KEY_3:
				select_slot(2)
				get_viewport().set_input_as_handled()
			KEY_4:
				select_slot(3)
				get_viewport().set_input_as_handled()


func has_item(item_id: String) -> bool:
	return _items.has(item_id)


func get_selected_id() -> String:
	if _selected < 0 or _selected >= _items.size():
		return ""
	return _items[_selected]


func get_items() -> Array[String]:
	return _items.duplicate()


func is_bar_visible() -> bool:
	return _visible_bar


func set_input_enabled(enabled: bool) -> void:
	_enabled = enabled


func set_bar_visible(show_bar: bool) -> void:
	_visible_bar = show_bar
	if _bar:
		_bar.visible = show_bar
	if show_bar:
		_name_alpha = 0.0
		_refresh_name()
		_layout_selection()
		_layout_health()
	elif _health_row:
		_health_row.visible = false
	# Held view can stay up even if the hotbar is hidden (e.g. mid-dialogue).
	_refresh_held_item()


func set_health(current: int, maximum: int = -1) -> void:
	if maximum > 0:
		_hp_max = maximum
	_hp = clampi(current, 0, maxi(_hp_max, 0))
	_rebuild_health_pips()
	_layout_health()


func set_health_visible(show_health: bool) -> void:
	_health_visible = show_health
	_layout_health()


func flash_health_hit() -> void:
	_health_hit_flash = 1.0


func punch_held_swing(amount: float = 1.0) -> void:
	if _vm != null and is_instance_valid(_vm):
		_vm.swing(amount)
	_swing_punch = maxf(_swing_punch, clampf(amount, 0.0, 1.5))
	if amount >= 0.9:
		_smear = 1.0


func play_inspect(item_id: String) -> void:
	# Pocket flash for pickup ceremony before grant selects the item.
	_inspect_boost = 1.0
	if _vm != null and is_instance_valid(_vm):
		_vm.inspect()
	if item_id != "" and _held_item_id == "":
		pass


func set_cig_ember(active: bool) -> void:
	_cig_ember = 1.0 if active else 0.0
	if _vm != null and is_instance_valid(_vm):
		_vm.set_ember(active)


func clear() -> void:
	for i in SLOT_COUNT:
		_items[i] = ""
		_set_slot_icon(i, "")
	_selected = 0
	_visual_selected = 0.0
	_refresh_name()
	_refresh_held_item()
	selection_changed.emit("")


func give_item(item_id: String, auto_select: bool = true, preferred_slot: int = -1) -> bool:
	if not ITEM_DEFS.has(item_id):
		push_warning("Unknown item: %s" % item_id)
		return false
	if has_item(item_id):
		if auto_select:
			select_slot(_items.find(item_id))
		return true
	var slot := preferred_slot
	if slot < 0 or slot >= SLOT_COUNT or _items[slot] != "":
		slot = _first_empty()
	if slot < 0:
		return false
	_items[slot] = item_id
	_set_slot_icon(slot, item_id)
	if auto_select or _items[_selected] == "":
		select_slot(slot)
	else:
		_refresh_held_item()
	return true


func remove_item(item_id: String) -> void:
	var idx := _items.find(item_id)
	if idx < 0:
		return
	_items[idx] = ""
	_set_slot_icon(idx, "")
	if _selected == idx:
		_refresh_name()
		_refresh_held_item()
		selection_changed.emit(get_selected_id())
	else:
		_refresh_held_item()


func select_slot(index: int) -> void:
	if index < 0 or index >= SLOT_COUNT:
		return
	if _selected == index:
		_select_pulse = 1.0
		_refresh_name()
		_refresh_held_item()
		return
	_selected = index
	_select_pulse = 1.0
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "cloth", null, -20.0, 1.3)
	_name_alpha = 0.0
	_refresh_name()
	_refresh_held_item()
	selection_changed.emit(get_selected_id())


func select_relative(delta_slots: int) -> void:
	select_slot(posmod(_selected + delta_slots, SLOT_COUNT))


func use_selected() -> String:
	var id := get_selected_id()
	if id == "":
		return ""
	item_used.emit(id)
	return id


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = true
	add_child(_root)

	# 2D held overlay: only a fallback when there is no 3D viewmodel.
	_held = TextureRect.new()
	_held.name = "HeldItem"
	_held.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_held.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_held.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	_held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held.anchor_left = 1.0
	_held.anchor_top = 1.0
	_held.anchor_right = 1.0
	_held.anchor_bottom = 1.0
	_held.modulate.a = 0.0
	_held.visible = false
	_root.add_child(_held)

	# Bottom-left strip: name line, then the four cells.
	var bar_w := SLOT_COUNT * SLOT_SIZE + (SLOT_COUNT - 1) * SLOT_GAP
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.anchor_left = 0.0
	_bar.anchor_top = 1.0
	_bar.anchor_right = 0.0
	_bar.anchor_bottom = 1.0
	_bar.offset_left = 22.0
	_bar.offset_right = 22.0 + bar_w
	_bar.offset_top = -24.0 - SLOT_SIZE - 58.0
	_bar.offset_bottom = -24.0
	_root.add_child(_bar)

	_health_row = HBoxContainer.new()
	_health_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_row.add_theme_constant_override("separation", 3)
	_health_row.visible = false
	_bar.add_child(_health_row)

	for i in SLOT_COUNT:
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		slot.size = Vector2(SLOT_SIZE, SLOT_SIZE)
		slot.position = Vector2(i * (SLOT_SIZE + SLOT_GAP), 58.0)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.add_child(slot)

		# Frame + number + brackets are drawn; the icon is a live 3D render.
		var frame := Control.new()
		frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		frame.draw.connect(_draw_slot.bind(i, frame))
		slot.add_child(frame)
		_slot_draw.append(frame)

		var vp := SubViewport.new()
		vp.size = Vector2i(ICON_PX, ICON_PX)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		slot.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 30.0
		cam.position = Vector3(0, 0.02, 0.5)
		vp.add_child(cam)
		var key := DirectionalLight3D.new()
		key.rotation_degrees = Vector3(-40, 35, 0)
		key.light_color = Color(1.0, 0.9, 0.78)
		key.light_energy = 1.5
		vp.add_child(key)
		var back := DirectionalLight3D.new()
		back.rotation_degrees = Vector3(-10, 200, 0)
		back.light_color = Color(0.55, 0.65, 0.9)
		back.light_energy = 0.9
		vp.add_child(back)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.35, 0.33, 0.32)
		e.ambient_light_energy = 0.6
		e.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.environment = e
		vp.add_child(env)
		var pivot := Node3D.new()
		vp.add_child(pivot)
		_icon_vps.append(vp)
		_icon_pivots.append(pivot)

		var icon := TextureRect.new()
		icon.texture = vp.get_texture()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		var px := float(ICON_PX * ICON_SCALE)
		icon.size = Vector2(px, px)
		icon.position = Vector2((SLOT_SIZE - px) * 0.5, (SLOT_SIZE - px) * 0.5)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var om := ShaderMaterial.new()
		om.shader = load("res://shaders/icon_outline.gdshader")
		icon.material = om
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = false
		slot.add_child(icon)

		_slots.append(slot)
		_icons.append(icon)

	# Unused by the new frame but kept for API stability.
	_select_ring = TextureRect.new()
	_select_ring.visible = false
	_bar.add_child(_select_ring)

	# Item name: dark pixel tag above the active slot (Lucid Blocks).
	_name_label = PixelUI.label("", 2, PixelUI.C_TEXT)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_name_label.modulate.a = 0.0
	_name_label.add_theme_stylebox_override("normal", PixelUI.stylebox("panel.png", 8, Vector2(10, 6)))
	_bar.add_child(_name_label)


func _draw_slot(i: int, c: Control) -> void:
	## Lucid Blocks-style round pixel slot (pre-scaled x2 sprites), number in
	## the bottom-left corner in the outlined bitmap font.
	var sel := _slot_lift[i]
	var filled := _items[i] != ""
	var lift := roundf(-4.0 * sel / 2.0) * 2.0
	if _tex_slot == null:
		_tex_slot = PixelUI.tex("slot.png")
		_tex_sel = PixelUI.tex("slot_sel.png")
	var at := Vector2(0, lift)
	c.draw_texture(_tex_slot, at, Color(1, 1, 1, 1.0 - sel))
	if sel > 0.01:
		c.draw_texture(_tex_sel, at, Color(1, 1, 1, sel))
	var f := PixelUI.font()
	if f:
		var num_col := PixelUI.C_ACCENT if sel > 0.5 else (PixelUI.C_TEXT if filled else PixelUI.C_DIM)
		c.draw_string(f, at + Vector2(0, c.size.y - 2), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1,
			PixelUI.size(2), num_col)
	if i < _icons.size():
		_icons[i].position.y = (SLOT_SIZE - ICON_PX * ICON_SCALE) * 0.5 + lift


func _update_icon(i: int, delta: float) -> void:
	if i >= _icon_pivots.size():
		return
	var pivot := _icon_pivots[i]
	var sel := _slot_lift[i]
	# Resting 3/4 view; the selected item turns slowly.
	var rest := Vector3(deg_to_rad(18), deg_to_rad(-35), deg_to_rad(-20))
	pivot.rotation.x = rest.x
	pivot.rotation.z = rest.z
	if sel > 0.5:
		pivot.rotation.y += delta * 0.9
	else:
		pivot.rotation.y = lerp_angle(pivot.rotation.y, rest.y, 1.0 - exp(-6.0 * delta))
	var s := 1.0 + sel * 0.08
	pivot.scale = Vector3.ONE * float(pivot.get_meta("fit", 1.0)) * s


func _layout_selection() -> void:
	if _name_label:
		_name_label.reset_size()
		var nx := _selected * (SLOT_SIZE + SLOT_GAP) + SLOT_SIZE * 0.5 - _name_label.size.x * 0.5
		nx = roundf(clampf(nx, -8.0, maxf(0.0, _bar.size.x + 120.0 - _name_label.size.x)) / 2.0) * 2.0
		_name_label.position = Vector2(nx, 58.0 - _name_label.size.y - 8.0)


func _layout_health() -> void:
	if _health_row == null:
		return
	var show_row := _visible_bar and _health_visible and _hp_max > 0
	_health_row.visible = show_row
	if not show_row:
		return
	_health_row.position = Vector2(0.0, 12.0)
	var flash := _health_hit_flash
	var low := _hp <= maxi(ceili(float(_hp_max) * 0.34), 1)
	for i in _health_pips.size():
		var pip := _health_pips[i]
		if i < _hp:
			var base := Color(0.82, 0.25, 0.2) if low else C_TEXT
			pip.color = base.lerp(Color(1.0, 0.45, 0.35), flash)
		else:
			pip.color = Color(0.86, 0.8, 0.66, 0.12)


func _rebuild_health_pips() -> void:
	if _health_row == null:
		return
	for child in _health_row.get_children():
		_health_row.remove_child(child)
		child.free()
	_health_pips.clear()
	# Thin segmented bar the width of the strip.
	var bar_w := SLOT_COUNT * SLOT_SIZE + (SLOT_COUNT - 1) * SLOT_GAP
	var seg_w := floorf((bar_w - (maxi(_hp_max, 1) - 1) * 3.0) / maxf(float(_hp_max), 1.0))
	for i in _hp_max:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(seg_w, 4.0)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip.color = C_TEXT
		_health_row.add_child(pip)
		_health_pips.append(pip)


func _set_slot_icon(index: int, item_id: String) -> void:
	var icon := _icons[index]
	var pivot := _icon_pivots[index]
	for c in pivot.get_children():
		c.queue_free()
	if item_id == "" or not ITEM_DEFS.has(item_id):
		icon.visible = false
		_icon_vps[index].render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var model := ItemModels.build(item_id, "icon", false)
	pivot.add_child(model)
	# Fit the model's bounds into the camera view.
	var aabb := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := _rel_xform(m, model)
		var bb := xf * m.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	var size := maxf(aabb.get_longest_axis_size(), 0.01)
	model.position = -aabb.get_center()
	pivot.set_meta("fit", 0.235 / size)
	_icon_vps[index].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	icon.visible = true


func _rel_xform(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func _refresh_name() -> void:
	if _name_label == null:
		return
	var id := get_selected_id()
	if id == "" or not ITEM_DEFS.has(id):
		_name_label.text = ""
		return
	_name_label.text = str(ITEM_DEFS[id]["name"])
	_layout_selection()


func _ensure_viewmodel() -> void:
	# Held items stay 2D photo sprites (Lucid Blocks look); no 3D viewmodel.
	pass


func _refresh_held_item() -> void:
	if _held == null:
		return
	var id := get_selected_id()
	var def: Dictionary = ITEM_DEFS.get(id, {})
	if _vm != null and is_instance_valid(_vm):
		# 3D viewmodel: every item is held.
		_vm.set_item(id if id != "" and has_item(id) else "")
		_held_item_id = id
		_held.visible = false
		return
	var want_held := id != "" and bool(def.get("held", false)) and has_item(id)
	if not want_held:
		if _held_item_id != "":
			_held_item_id = ""
			_held_draw = 0.0
			_held_draw_vel = 0.0
		return
	if _held_item_id != id:
		_held_item_id = id
		_held.texture = _get_held_texture(id)
		_held_draw = 0.0
		_held_draw_vel = 0.0
		_held_bob = 0.0
		if id == "keys":
			_key_jingle = 1.0
	_held_base_size = float(def.get("held_size", 200.0))
	# Flush to the screen corner — no inset gap.
	_held_base_left = -_held_base_size
	_held_base_top = -_held_base_size
	_held_base_right = 0.0
	_held_base_bottom = 0.0
	_held.offset_left = _held_base_left
	_held.offset_top = _held_base_top
	_held.offset_right = _held_base_right
	_held.offset_bottom = _held_base_bottom
	_held.pivot_offset = Vector2(_held_base_size, _held_base_size)
	_held.visible = true


func _update_held_item(delta: float) -> void:
	if _held == null:
		return
	if _vm != null and is_instance_valid(_vm):
		var show := get_selected_id() != ""
		var dlg3 := get_tree().get_first_node_in_group("dialogue_box")
		if dlg3 != null and dlg3.has_method("is_open") and dlg3.is_open():
			show = false
		_vm.set_shown(show)
		_held.visible = false
		return
	var want := _held_item_id != "" and _held.texture != null
	# Hide held view during pause / dialogue so it doesn't sit over UI.
	if get_tree().paused:
		want = false
	var dlg := get_tree().get_first_node_in_group("dialogue_box")
	if dlg != null and dlg.has_method("is_open") and dlg.is_open():
		want = false
	var target_a := 1.0 if want else 0.0
	_held_alpha = lerpf(_held_alpha, target_a, 1.0 - exp(-10.0 * delta))
	_held.visible = _held_alpha > 0.01
	if not _held.visible:
		_held.scale = Vector2.ONE
		_held.rotation = 0.0
		return

	# Springy draw-in from below-right when selecting a held item.
	if want:
		var target_draw := 1.0
		var stretch := target_draw - _held_draw
		_held_draw_vel += stretch * 52.0 * delta
		_held_draw_vel *= exp(-10.5 * delta)
		_held_draw = clampf(_held_draw + _held_draw_vel * delta, 0.0, 1.35)
		if _held_draw > 1.0 and absf(_held_draw_vel) < 0.4:
			_held_draw = lerpf(_held_draw, 1.0, 1.0 - exp(-14.0 * delta))
	else:
		_held_draw = move_toward(_held_draw, 0.0, delta * 4.0)

	var draw_t := clampf(_held_draw, 0.0, 1.0)
	# Ease-out cubic for the slide, with a tiny overshoot from the spring.
	var ease_t := 1.0 - pow(1.0 - draw_t, 3.0)
	var slide_x := (1.0 - ease_t) * 42.0
	var slide_y := (1.0 - ease_t) * 64.0
	var scale_mul := lerpf(0.78, 1.0, ease_t) + maxf(_held_draw - 1.0, 0.0) * 0.08

	# Tiny idle sway once settled.
	_held_bob += delta
	var settle := smoothstep(0.55, 1.0, ease_t)
	var bob_y := sin(_held_bob * 1.7) * 2.2 * settle
	var bob_x := sin(_held_bob * 1.1) * 1.2 * settle
	_swing_punch = move_toward(_swing_punch, 0.0, delta * 5.5)
	_smear = move_toward(_smear, 0.0, delta * 14.0)
	_key_jingle = move_toward(_key_jingle, 0.0, delta * 1.6)
	_inspect_boost = move_toward(_inspect_boost, 0.0, delta * 2.2)
	var swing := _swing_punch
	var smear := _smear
	# Arc the cutter forward-right on swing; smear stretches on connect.
	bob_x += swing * 28.0 + smear * 40.0
	bob_y -= swing * 18.0 + smear * 10.0
	scale_mul += swing * 0.12 + smear * 0.45 + _inspect_boost * 0.08
	_held.rotation = -swing * 0.55 - smear * 0.85

	# Keys: higher settle + jingle bob.
	if _held_item_id == "keys":
		bob_y -= 10.0 + sin(_held_bob * 9.0) * 3.0 * _key_jingle
		bob_x += sin(_held_bob * 14.0) * 2.5 * _key_jingle
		_held.rotation = sin(_held_bob * 11.0) * 0.08 * _key_jingle

	# Cigarettes: rise toward center + warm ember while smoking.
	if _held_item_id == "cigarettes" and _cig_ember > 0.01:
		bob_y -= 36.0 * _cig_ember
		bob_x -= 18.0 * _cig_ember
		scale_mul += 0.06 * _cig_ember

	_held.offset_left = _held_base_left + bob_x + slide_x
	_held.offset_top = _held_base_top + bob_y + slide_y
	_held.offset_right = _held_base_right + bob_x + slide_x
	_held.offset_bottom = _held_base_bottom + bob_y + slide_y
	_held.pivot_offset = Vector2(_held_base_size, _held_base_size)
	_held.scale = Vector2(scale_mul, scale_mul * (1.0 + smear * 0.35))

	# Match local lighting so the hand doesn't read as a fullbright overlay.
	_light_sample_left -= delta
	if _light_sample_left <= 0.0:
		_light_sample_left = 0.1
		_held_light_target = _sample_held_light()
	_held_light = _held_light.lerp(_held_light_target, 1.0 - exp(-5.5 * delta))
	var a := _held_alpha * clampf(0.35 + ease_t * 0.65, 0.0, 1.0)
	var warm := 0.0
	if _held_item_id == "cigarettes" and _cig_ember > 0.01:
		warm = _cig_ember * 0.55
	_held.modulate = Color(
		lerpf(_held_light.r, 1.0, warm),
		lerpf(_held_light.g, 0.55, warm),
		lerpf(_held_light.b, 0.25, warm),
		a
	)


func _sample_held_light() -> Color:
	## Approximate how lit the player's hands would be from nearby lights + flashlight.
	# Night ambient — readable but clearly in the dark.
	var rgb := Vector3(0.08, 0.085, 0.11)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return _clamp_held_light(rgb)

	var sample_pos := player.global_position + Vector3(0.0, 1.15, 0.0)

	# Pocket flashlight sits on the camera — washes the held item directly.
	if player.has_method("is_flashlight_on") and bool(player.call("is_flashlight_on")):
		var fl := player.get_node_or_null("Head/Camera3D/Flashlight") as SpotLight3D
		var c := Color(0.95, 0.9, 0.78)
		var e := 0.62
		if fl != null:
			c = fl.light_color
			e = clampf(fl.light_energy * 0.42, 0.4, 0.78)
		rgb += Vector3(c.r, c.g, c.b) * e

	_refresh_light_cache()
	for node in _cached_lights:
		if not is_instance_valid(node):
			continue
		var light := node as Light3D
		if light == null or not light.is_visible_in_tree() or light.light_energy < 0.02:
			continue
		# Skip the player's own flashlight — already handled above.
		if light is SpotLight3D and light.get_parent() != null:
			var gp := light.get_parent()
			if gp != null and str(gp.name) == "Camera3D":
				continue

		if light is OmniLight3D:
			var omni := light as OmniLight3D
			var d := sample_pos.distance_to(omni.global_position)
			var rng := maxf(omni.omni_range, 0.05)
			if d >= rng:
				continue
			var t := 1.0 - d / rng
			t = pow(t, maxf(omni.omni_attenuation, 0.6))
			var w := omni.light_energy * t * 0.38
			var lc := omni.light_color
			rgb += Vector3(lc.r, lc.g, lc.b) * w
		elif light is SpotLight3D:
			var spot := light as SpotLight3D
			var to_sample := sample_pos - spot.global_position
			var d := to_sample.length()
			var rng := maxf(spot.spot_range, 0.05)
			if d >= rng or d < 0.001:
				continue
			var fwd := -spot.global_transform.basis.z
			var ang := rad_to_deg(acos(clampf(to_sample.normalized().dot(fwd), -1.0, 1.0)))
			if ang > spot.spot_angle * 1.05:
				continue
			var t := 1.0 - d / rng
			t *= 1.0 - clampf(ang / maxf(spot.spot_angle, 1.0), 0.0, 1.0) * 0.65
			var w := spot.light_energy * t * 0.32
			var lc2 := spot.light_color
			rgb += Vector3(lc2.r, lc2.g, lc2.b) * w
		elif light is DirectionalLight3D:
			# Weak moon bleed — keeps courtyard hands cool, not black.
			var w := light.light_energy * 0.22
			var lc3 := light.light_color
			rgb += Vector3(lc3.r, lc3.g, lc3.b) * w

	return _clamp_held_light(rgb)


func _clamp_held_light(rgb: Vector3) -> Color:
	# Never fullbright (glowing sticker) and never pure black (unreadable).
	var mx := maxf(rgb.x, maxf(rgb.y, rgb.z))
	if mx > 0.78:
		rgb *= 0.78 / mx
	rgb.x = clampf(rgb.x, 0.11, 0.78)
	rgb.y = clampf(rgb.y, 0.11, 0.78)
	rgb.z = clampf(rgb.z, 0.12, 0.8)
	return Color(rgb.x, rgb.y, rgb.z)


func _refresh_light_cache() -> void:
	_light_cache_left -= 0.1
	if _light_cache_left > 0.0 and not _cached_lights.is_empty():
		return
	_light_cache_left = 1.25
	_cached_lights.clear()
	var scene := get_tree().current_scene
	if scene == null:
		return
	_collect_lights(scene, _cached_lights)


func _collect_lights(node: Node, out: Array) -> void:
	if node is Light3D:
		out.append(node)
	for child in node.get_children():
		_collect_lights(child, out)


func _get_held_texture(item_id: String) -> Texture2D:
	if _held_textures.has(item_id):
		return _held_textures[item_id] as Texture2D
	var def: Dictionary = ITEM_DEFS.get(item_id, {})
	# Prefer a dedicated first-person held sprite (hand + item).
	var path := str(def.get("held_tex", ""))
	var use_black_key := false
	if path == "" or not FileAccess.file_exists(path):
		path = str(def.get("icon", ""))
		use_black_key = true
	if path == "" or not FileAccess.file_exists(path):
		return null
	var src: Texture2D = null
	if ResourceLoader.exists(path):
		src = load(path)
	if src == null:
		var disk := Image.load_from_file(ProjectSettings.globalize_path(path))
		if disk != null:
			src = ImageTexture.create_from_image(disk)
	if src == null:
		return null
	if not use_black_key:
		_held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_held_textures[item_id] = src
		return src
	var img: Image = src.get_image()
	if img == null:
		_held_textures[item_id] = src
		return src
	# Inventory icons sit on pure black — key that out for the held overlay.
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b < 0.12:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	_held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_held_textures[item_id] = tex
	return tex


func _first_empty() -> int:
	for i in SLOT_COUNT:
		if _items[i] == "":
			return i
	return -1


func _count_filled() -> int:
	var n := 0
	for id in _items:
		if id != "":
			n += 1
	return n


func _nearest_filled(from: int) -> int:
	var best := -1
	var best_d := 999
	for i in SLOT_COUNT:
		if _items[i] == "":
			continue
		var d: int = mini(absi(i - from), SLOT_COUNT - absi(i - from))
		if d < best_d:
			best_d = d
			best = i
	return best
