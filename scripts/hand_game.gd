class_name HandGame
extends Node3D

## A few seconds of doing something with your hands. The camera leans in, the mouse
## (or WASD / arrows) moves the hand across a small board, LMB or E presses, Q leaves.
## Board space: X right, Y up the picture, Z towards the eye, metres.
##   if await HandGame.play(story, "tape", box, xform): ...

signal finished(won: bool)

## Turns a board to lie on top of something: its Y points away from the prop's front.
const FLAT := Basis(Vector3.RIGHT, -PI * 0.5)
const CODE := "0447"
const TAPE := 0.24      # half the length of the tape
const PORTS := 8
const TURNS := 4.0
const SWINGS := 7

## kind -> [camera offset, half size of the board, what to do]
const KINDS := {
	"tape": [Vector3(0, -0.3, 0.52), Vector2(0.29, 0.13), "hold, and pull along the tape"],
	"plug": [Vector3(0, -0.06, 0.55), Vector2(0.24, 0.16), "the one that blinks"],
	"keypad": [Vector3(0, -0.03, 0.34), Vector2(0.07, 0.1), "four digits. there's only one number in this building."],
	"drawer": [Vector3(0, -0.2, 0.5), Vector2(0.17, 0.16), "hold, and move the junk aside"],
	"trash": [Vector3(0, -0.2, 0.55), Vector2(0.19, 0.17), "hold, and move the trash aside"],
	"pick": [Vector3(0.1, 0.1, 0.36), Vector2(0.12, 0.08), "hold to turn. if it sticks, let go and feel for another spot."],
	"burn": [Vector3(0, 0.02, 0.55), Vector2(0.21, 0.14), "hold the lighter under the wires until they catch"],
	"cord": [Vector3(0, -0.34, 0.5), Vector2(0.14, 0.14), "wind the cord in. round and round."],
	"pry": [Vector3(0.16, 0.14, 0.46), Vector2(0.11, 0.08), "wedge it in. left, right."],
}

var story: Node
var kind := ""
var prop: Node3D
var cursor := Vector2.ZERO
var held := false
var live := false
var progress := 0.0      # 0..1, whatever the job is

var _cam: Camera3D
var _hand: Node3D
var _hud: Label
var _idle := 0.0
var _idle_at := 0.0
var _half := Vector2.ONE
var _sound_t := 0.0
var _cut: MeshInstance3D
var _rope: Array[MeshInstance3D] = []
var _port := 0
var _blink: MeshInstance3D
var _typed := ""
var _tries := 0
var _display: Label3D
var _grabbed: Node3D
var _grab_off := Vector2.ZERO
var _angle := 0.0
var _side := 0
var _sweet := 0.0


## Runs one and says whether it was finished (false = walked away from it).
static func play(for_story: Node, what: String, on_prop: Node3D, at: Transform3D) -> bool:
	if running(for_story):
		return false
	var g := HandGame.new()
	g.story = for_story
	g.kind = what
	g.prop = on_prop
	g.add_to_group("hand_game")
	for_story._level.add_child(g)
	g.global_transform = at.orthonormalized()
	for_story._set_player_locked(true)
	g._begin()
	var won: bool = await g.finished
	for_story._set_player_locked(false)
	return won


static func running(n: Node) -> bool:
	return n.get_tree().get_first_node_in_group("hand_game") != null


func _begin() -> void:
	QuestHighlight.apply(prop, false)
	_half = KINDS[kind][1]
	call("_build_" + kind)
	var eye: Camera3D = story._player.camera
	_cam = Camera3D.new()
	_cam.fov = eye.fov
	_cam.near = 0.02
	_cam.cull_mask = eye.cull_mask
	_cam.attributes = eye.attributes
	add_child(_cam)
	_cam.global_transform = eye.global_transform
	_cam.make_current()
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.9, 0.76)
	lamp.light_energy = 0.2
	lamp.omni_range = 1.3
	lamp.position = (KINDS[kind][0] as Vector3) * 0.8 + Vector3(-0.15, 0.1, 0)
	add_child(lamp)
	var toast := get_tree().get_first_node_in_group("message_toast")
	if toast:
		toast.call("clear_messages")
	var layer := CanvasLayer.new()
	layer.layer = 16
	add_child(layer)
	_hud = PixelUI.label(str(KINDS[kind][2]), 2, Color.WHITE)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hud.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud.offset_top = -132
	_hud.modulate.a = 0.0
	layer.add_child(_hud)
	var off: Vector3 = KINDS[kind][0]
	var tw := create_tween().set_parallel()
	tw.tween_property(_cam, "transform", Transform3D(Basis.looking_at(-off, Vector3.UP), off), 0.45) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_cam, "fov", 45.0, 0.45)
	await tw.finished
	live = true


func _end(won: bool) -> void:
	if not live:
		return
	live = false
	_hud.visible = false
	if won:
		await get_tree().create_timer(0.55).timeout
	var eye: Camera3D = story._player.camera
	var tw := create_tween().set_parallel()
	tw.tween_property(_cam, "global_transform", eye.global_transform, 0.35).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_cam, "fov", eye.fov, 0.35)
	await tw.finished
	eye.make_current()
	remove_from_group("hand_game")
	finished.emit(won)
	queue_free()


func _input(event: InputEvent) -> void:
	# Pause and the flashlight work as always; everything else belongs to the hand.
	if event.is_action("pause") or event.is_action("toggle_flashlight"):
		return
	if event is InputEventMouseMotion:
		if live:
			var k: float = story._player.mouse_sensitivity * 0.4 * _half.x / 0.24
			_move(Vector2(event.relative.x, -event.relative.y) * k)
	elif event is InputEventKey or event is InputEventMouseButton:
		var press: bool = event.is_action("interact") or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
		if press and not event.is_echo():
			var was := held
			held = event.pressed and live
			if held and not was:
				_press()
			elif was and not held:
				_grabbed = null
		elif live and event.pressed and not event.is_echo():
			if (event is InputEventKey and event.physical_keycode == KEY_Q) or \
					(event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT):
				_end(false)
			elif kind == "keypad" and event is InputEventKey:
				var ch := char(event.unicode)
				var n: int = event.physical_keycode - KEY_0   # the number row on a Czech keyboard too
				if event.physical_keycode >= KEY_KP_0 and event.physical_keycode <= KEY_KP_9:
					n = event.physical_keycode - KEY_KP_0
				if ch.is_valid_int() or (n >= 0 and n <= 9):
					_digit(ch if ch.is_valid_int() else str(n))
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_sound_t -= delta
	# Nothing to read unless you are getting nowhere.
	_idle = 0.0 if progress > _idle_at else _idle + delta
	_idle_at = progress
	_hud.modulate.a = move_toward(_hud.modulate.a, 1.0 if _idle > 9.0 else 0.0, delta * 2.0)
	if live:
		var dir := Vector2.ZERO
		for a in [["move_left", "ui_left", Vector2.LEFT], ["move_right", "ui_right", Vector2.RIGHT],
				["move_forward", "ui_up", Vector2.DOWN], ["move_back", "ui_down", Vector2.UP]]:
			if Input.is_action_pressed(a[0]) or Input.is_action_pressed(a[1]):
				dir += a[2]   # board Y points up
		if dir != Vector2.ZERO:
			_move(dir.normalized() * _half.x * 1.7 * delta)
		call("_tick_" + kind, delta)


func _move(d: Vector2) -> void:
	var from := cursor
	cursor = (cursor + d).clamp(-_half, _half)
	if kind == "cord" and minf(from.length(), cursor.length()) > 0.025:
		_angle += from.angle_to(cursor)


func _press() -> void:
	match kind:
		"plug":
			_push_plug()
		"keypad":
			_digit(_key_at(cursor))
		"drawer", "trash":
			_grab()


func _sound(id: String, db: float, pitch: float, every := 0.0) -> void:
	if _sound_t > 0.0 and every > 0.0:
		return
	_sound_t = every
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", id, self, db, pitch)


static func _m(key: String, col: Color, rough := 0.7, metal := 0.0) -> Material:
	return ItemModels.mat("hand_" + key, col, false, rough, metal)


static func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	return m


func _hand_with(item: Node3D) -> void:
	_hand = Node3D.new()
	add_child(_hand)
	_hand.add_child(item)


## A cable through a, sagging past c, to b.
func _lay_rope(a: Vector3, c: Vector3, b: Vector3) -> void:
	if _rope.is_empty():
		for i in 12:
			_rope.append(ItemModels.box(self, Vector3(0.009, 0.009, 1.0), Vector3.ZERO,
				_m("cable", Color(0.12, 0.35, 0.65)) if kind == "plug" else _m("reel_black", Color(0.05, 0.05, 0.055), 0.8)))
	var last := a
	for i in _rope.size():
		var t := (i + 1.0) / _rope.size()
		var p := a.lerp(c, t).lerp(c.lerp(b, t), t)
		var d := p - last
		if d.length() > 0.0005:
			_rope[i].transform = Transform3D(Basis.looking_at(d, Vector3(0.1, 0.13, 1.0)) * Basis.from_scale(Vector3(1, 1, d.length() * 1.1)), (p + last) * 0.5)
		last = p


# --- The box of cans: cut the tape, the flaps spring open ---------------------

func _build_tape() -> void:
	var knife := ItemModels.build("cutter", "world", false)
	# Tip (-X) down on the tape, handle up and to the right, the flat of the blade along the cut.
	var grip := Vector3(0.68, -0.22, 0.6).normalized()
	var flat := (Vector3.UP - grip * grip.y).normalized()
	knife.basis = Basis(grip, flat.cross(grip), flat)
	knife.position = knife.basis * Vector3(0.108, -0.004, 0)   # the tip is where the hand is
	_hand_with(knife)
	cursor = Vector2(-TAPE + 0.02, 0.07)
	_cut = ItemModels.box(self, Vector3(1, 0.007, 0.002), Vector3(0, 0, 0.004), _m("cut", Color(0.02, 0.015, 0.01)))
	_cut.visible = false


func _tick_tape(delta: float) -> void:
	var head := lerpf(-TAPE, TAPE, progress)
	var on_line := absf(cursor.y) < 0.03
	if held and on_line and absf(cursor.x - head) < 0.07:
		# The tape holds the blade back, so it can't be done in one flick.
		cursor.x = minf(cursor.x, head + 0.42 * delta)
		cursor.y = move_toward(cursor.y, 0.0, delta * 0.2)
		if cursor.x > head:
			progress = inverse_lerp(-TAPE, TAPE, cursor.x)
			_sound("cloth", -10.0, 2.2, 0.13)
			_cut.visible = true
			_cut.scale.x = maxf(cursor.x + TAPE, 0.001)
			_cut.position.x = (cursor.x - TAPE) * 0.5
	_hand.position = Vector3(cursor.x, cursor.y, 0.0 if held else 0.03)
	if progress > 0.985:
		_cut.visible = false
		_hand.visible = false
		_sound("cloth", -3.0, 0.7)
		_sound("latch", -8.0, 0.8)
		open_box(prop, true)
		_end(true)


## The two flaps swing out (at once on a loaded save).
static func open_box(box: Node3D, animate: bool) -> void:
	if box == null or box.has_meta("open"):
		return
	box.set_meta("open", true)
	(box.get_node("Tape") as Node3D).visible = false
	for f in [["FlapBack", -2.0], ["FlapFront", 2.15]]:
		var flap := box.get_node(str(f[0])) as Node3D
		if animate:
			flap.create_tween().tween_property(flap, "rotation:x", f[1], 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			flap.rotation.x = f[1]


# --- Petr's internet: the port with the blinking light -------------------------

func port_pos(i: int) -> Vector2:
	return Vector2(-0.17 + i * 0.05, 0.06)


func _build_plug() -> void:
	_port = 1 + absi(int(story._seed)) % (PORTS - 2)
	for i in PORTS:
		var p := port_pos(i)
		var led := ItemModels.box(self, Vector3(0.012, 0.008, 0.004), Vector3(p.x, p.y + 0.028, 0.0),
			_glow(Color(1.0, 0.6, 0.1) if i == _port else Color(0.08, 0.35, 0.14)))
		ItemModels.box(self, Vector3(0.02, 0.016, 0.003), Vector3(p.x, p.y, 0.0), _m("hole", Color(0.01, 0.01, 0.012)))
		if i == _port:
			_blink = led
	var plug := Node3D.new()
	ItemModels.box(plug, Vector3(0.018, 0.014, 0.03), Vector3(0, 0, 0.012), _m("plug", Color(0.75, 0.8, 0.85), 0.3))
	ItemModels.box(plug, Vector3(0.014, 0.012, 0.03), Vector3(0, 0, 0.04), _m("cable", Color(0.12, 0.35, 0.65)))
	_hand_with(plug)
	cursor = Vector2(0.05, -0.1)
	var loose := prop.get_node_or_null("LooseCable") as Node3D
	if loose:
		loose.visible = false
		tree_exiting.connect(func (): loose.visible = true)


func _tick_plug(_delta: float) -> void:
	_blink.visible = fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.3
	_hand.position = Vector3(cursor.x, cursor.y, 0.03)
	_lay_rope(Vector3(0.14, -0.34, 0.0), Vector3(cursor.x + 0.03, cursor.y - 0.2, 0.2), _hand.position + Vector3(0, 0, 0.05))


func _push_plug() -> void:
	for i in PORTS:
		if cursor.distance_to(port_pos(i)) > 0.022:
			continue
		if i == _port:
			cursor = port_pos(i)
			_hand.position = Vector3(cursor.x, cursor.y, 0.004)
			_lay_rope(Vector3(0.14, -0.34, 0.0), Vector3(cursor.x + 0.03, -0.14, 0.2), _hand.position + Vector3(0, 0, 0.05))
			_blink.visible = true
			_blink.material_override = _glow(Color(0.2, 1.0, 0.35))
			_sound("latch", -4.0, 1.5)
			progress = 1.0
			_end(true)
		else:
			_sound("switch", -6.0, 0.6)
			story._toast("no light. wrong port.")
		return
	_sound("switch", -12.0, 0.8)


# --- GRINDSET's keypad -----------------------------------------------------------

const KEYS := "123456789*0#"

static func key_pos(i: int) -> Vector2:
	return Vector2(-0.036 + 0.036 * (i % 3), 0.036 - 0.036 * floorf(i / 3.0))


## The keys are part of the pad on the wall, not only of the close-up.
static func build_keys(pad: Node3D) -> void:
	for i in KEYS.length():
		var p := key_pos(i)
		ItemModels.box(pad, Vector3(0.028, 0.028, 0.01), Vector3(p.x, p.y, 0.018), _m("key", Color(0.32, 0.33, 0.35), 0.5))
		var l := Label3D.new()
		l.text = KEYS[i]
		l.font_size = 32
		l.pixel_size = 0.0006
		l.modulate = Color(0.95, 0.93, 0.85)
		l.position = Vector3(p.x, p.y, 0.0245)
		pad.add_child(l)


func _build_keypad() -> void:
	_display = Label3D.new()
	_display.font_size = 40
	_display.pixel_size = 0.0006
	_display.modulate = Color(1.0, 0.45, 0.2)
	_display.position = Vector3(-0.012, 0.076, 0.004)
	add_child(_display)
	var frame := Node3D.new()   # around the key you are on
	for r in [[Vector3(0.034, 0.003, 0.003), Vector3(0, 0.0165, 0)], [Vector3(0.034, 0.003, 0.003), Vector3(0, -0.0165, 0)],
			[Vector3(0.003, 0.034, 0.003), Vector3(0.0165, 0, 0)], [Vector3(0.003, 0.034, 0.003), Vector3(-0.0165, 0, 0)]]:
		ItemModels.box(frame, r[0], r[1], _glow(Color(1.0, 0.72, 0.36)))
	_hand_with(frame)


func _key_at(at: Vector2) -> String:
	var best := 0
	for i in KEYS.length():
		if at.distance_to(key_pos(i)) < at.distance_to(key_pos(best)):
			best = i
	return KEYS[best]


func _tick_keypad(_delta: float) -> void:
	var p := key_pos(KEYS.find(_key_at(cursor)))
	_hand.position = Vector3(p.x, p.y, 0.006 if held else 0.01)
	_display.text = _typed.rpad(4, "_")


func _digit(ch: String) -> void:
	_sound("switch", -8.0, 1.6)
	if not ch.is_valid_int():
		_typed = ""
		return
	_typed += ch
	_display.text = _typed.rpad(4, "_")
	if _typed.length() < 4:
		return
	if _typed == CODE:
		progress = 1.0
		_display.modulate = Color(0.2, 1.0, 0.35)
		_sound("latch", -4.0, 1.3)
		_end(true)
		return
	_typed = ""
	_tries += 1
	_sound("metal", -12.0, 0.6)
	story._toast("red. what time is it in here? always?" if _tries == 1 else "it's always 4:47 in this building. 0-4-4-7.")


# --- Patrik's drawer: the screwdriver is under everything else ------------------

func _build_drawer() -> void:
	cursor = Vector2(0.1, -0.13)
	var dot := ItemModels.cyl(self, 0.006, 0.006, 0.002, 12, Vector3.ZERO, _glow(Color(1.0, 0.72, 0.36)), Vector3(PI * 0.5, 0, 0))
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	remove_child(dot)
	_hand_with(dot)


## Receipts, gum, a stapler: piled on the screwdriver when the drawer first opens.
static func fill_drawer(tray: Node3D) -> void:
	_pile(tray, "junk", [
		[Vector3(0.11, 0.004, 0.15), Color(0.5, 0.48, 0.43), Vector2(-0.09, 0.02), 0.3],
		[Vector3(0.1, 0.004, 0.14), Color(0.42, 0.44, 0.37), Vector2(0.08, -0.02), -0.4],
		[Vector3(0.13, 0.03, 0.035), Color(0.12, 0.13, 0.16), Vector2(-0.02, 0.01), 0.7],
		[Vector3(0.07, 0.015, 0.025), Color(0.2, 0.5, 0.42), Vector2(0.1, 0.03), 1.1],
		[Vector3(0.1, 0.012, 0.07), Color(0.5, 0.2, 0.16), Vector2(-0.11, -0.03), -0.2],
	])


## Size, colour, where on the board, turn; the last one lies on top.
static func _pile(tray: Node3D, key: String, specs: Array) -> void:
	for i in specs.size():
		var j := ItemModels.box(tray, specs[i][0], Vector3(specs[i][2].x, -0.02 + i * 0.006, 0.03 - specs[i][2].y),
			_m("%s%d" % [key, i], specs[i][1]), Vector3(0, specs[i][3], 0))
		j.name = "Junk%d" % i


func junk() -> Array:
	return prop.find_children("Junk*", "MeshInstance3D", true, false)


## Where a thing in the tray is on the board.
func at_board(n: Node3D) -> Vector2:
	var p := to_local(n.global_position)
	return Vector2(p.x, p.y)


func _grab() -> void:
	var pieces := junk()
	pieces.reverse()   # top of the pile first
	for j in pieces:
		if at_board(j).distance_to(cursor) < 0.065:
			_grabbed = j
			_grab_off = at_board(j) - cursor
			_sound("cloth", -8.0, 1.3)
			return
	if absf(cursor.y) > 0.05 or absf(cursor.x) > 0.16:
		return
	if junk().all(func (j: Node3D) -> bool: return absf(at_board(j).y) > 0.06):
		progress = 1.0
		_sound("metal", -10.0, 1.4)
		_end(true)
	else:
		story._toast("it's under all this.")


func _tick_drawer(_delta: float) -> void:
	_hand.position = Vector3(cursor.x, cursor.y, 0.075)
	if _grabbed:
		var to := (cursor + _grab_off).clamp(-_half, _half)
		var at := to_local(_grabbed.global_position)
		_grabbed.global_position = to_global(Vector3(to.x, to.y, at.z))


# --- SSPŠ's bins: the paper clip is at the bottom ----------------------------------

func _build_trash() -> void:
	_build_drawer()


func _tick_trash(delta: float) -> void:
	_tick_drawer(delta)


## A pizza box, homework, a crushed can, a banana skin, a cup.
static func fill_bin(tray: Node3D) -> void:
	_pile(tray, "trash", [
		[Vector3(0.15, 0.004, 0.19), Color(0.62, 0.62, 0.58), Vector2(0.05, 0.0), 0.5],
		[Vector3(0.14, 0.004, 0.18), Color(0.55, 0.58, 0.64), Vector2(-0.09, 0.02), -0.3],
		[Vector3(0.07, 0.04, 0.1), Color(0.5, 0.1, 0.09), Vector2(0.11, 0.03), 0.9],
		[Vector3(0.05, 0.02, 0.14), Color(0.6, 0.5, 0.12), Vector2(-0.12, -0.04), 1.2],
		[Vector3(0.2, 0.03, 0.2), Color(0.42, 0.31, 0.2), Vector2(0.0, 0.01), 0.15],
	])


# --- SSPŠ's back door: feel for the spot where the clip turns the lock ---------------

const GIVE := 0.012      # this close to the spot it goes all the way round

func _build_pick() -> void:
	var brass := _m("lock", Color(0.55, 0.45, 0.24), 0.35, 0.7)
	var flat := Vector3(PI * 0.5, 0, 0)
	ItemModels.box(self, Vector3(0.09, 0.2, 0.006), Vector3(0, 0.02, -0.006), _m("lock_plate", Color(0.3, 0.29, 0.28), 0.5, 0.5))
	ItemModels.cyl(self, 0.034, 0.034, 0.012, 18, Vector3.ZERO, brass, flat)
	_cut = ItemModels.cyl(self, 0.024, 0.024, 0.008, 18, Vector3(0, 0, 0.007), _m("lock_core", Color(0.7, 0.6, 0.36), 0.3, 0.8), flat)
	ItemModels.box(_cut, Vector3(0.006, 0.002, 0.026), Vector3(0, 0.005, 0), _m("hole", Color(0.01, 0.01, 0.012)))
	var clip := ItemModels.build("clip", "world", false)
	clip.rotation.y = -PI * 0.5      # its straight end into the keyhole
	clip.position.z = 0.055
	_hand_with(clip)
	_sweet = [-0.085, -0.05, 0.045, 0.08][absi(int(story._seed)) % 4]


func _tick_pick(delta: float) -> void:
	# The further from the spot, the sooner it sticks.
	var limit := clampf(1.0 - (absf(cursor.x - _sweet) - GIVE) / 0.1, 0.1, 1.0)
	if held:
		var before := progress
		progress = minf(progress + delta * 1.1, limit) if progress <= limit else limit
		if limit < 1.0 and progress >= limit:
			_sound("metal", -20.0, 1.9, 0.22)
			_hand.position = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.0012
		elif progress > before:
			_sound("switch", -16.0, 1.0 + progress, 0.14)
	else:
		progress = move_toward(progress, 0.0, delta * 3.0)
		_hand.position = Vector3.ZERO
	_hand.rotation = Vector3(-cursor.y * 2.0, cursor.x * 5.0, 0)
	_cut.rotation = Vector3(PI * 0.5, 0, 0)
	_cut.rotate_z(-progress * PI * 0.5)
	if progress > 0.99:
		_sound("latch", -3.0, 0.9)
		_end(true)


# --- SSPŠ's servers: a lighter under three bundles of bare wire ---------------------

const WIRES := [Vector2(-0.13, 0.03), Vector2(0.01, -0.02), Vector2(0.14, 0.05)]
var _heat := [0.0, 0.0, 0.0]
var _flames: Array[Node3D] = []

func _build_burn() -> void:
	for i in WIRES.size():
		var w: Vector2 = WIRES[i]
		for k in 5:
			var tip := Vector3(w.x - 0.02 + k * 0.01, w.y + 0.004 * (k % 2), 0.01)
			ItemModels.segment(self, tip, tip + Vector3((k - 2) * 0.012, 0.2, -0.02), 0.005, 0.005,
				_m("wire%d" % (k % 3), [Color(0.6, 0.12, 0.1), Color(0.12, 0.35, 0.65), Color(0.6, 0.5, 0.12)][k % 3]))
		_flames.append(_flame(self, Vector3(w.x, w.y, 0.02), 0.03))
	var lighter := Node3D.new()      # the hand is where its flame is
	ItemModels.box(lighter, Vector3(0.022, 0.06, 0.012), Vector3(0, -0.06, 0), _m("lighter", Color(0.6, 0.1, 0.08), 0.3))
	ItemModels.box(lighter, Vector3(0.022, 0.012, 0.012), Vector3(0, -0.024, 0), _m("lighter_top", Color(0.7, 0.7, 0.72), 0.3, 0.8))
	_blink = _flame(lighter, Vector3(0, -0.018, 0), 0.02)
	_hand_with(lighter)
	cursor = Vector2(0.0, -0.12)


## A little cone of fire standing on `at`.
func _flame(parent: Node3D, at: Vector3, h: float) -> MeshInstance3D:
	var f := ItemModels.cyl(parent, 0.0, h * 0.28, h, 6, at + Vector3(0, h * 0.5, 0), _glow(Color(1.0, 0.55, 0.12)))
	f.visible = false
	return f


func _tick_burn(delta: float) -> void:
	_hand.position = Vector3(cursor.x, cursor.y, 0.035)
	if held and not _blink.visible:
		_sound("switch", -10.0, 1.8)
	_blink.visible = held
	_blink.scale.y = randf_range(0.8, 1.2)
	progress = 0.0
	for i in WIRES.size():
		if held and _heat[i] < 1.0 and cursor.distance_to(WIRES[i]) < 0.032:
			_heat[i] = minf(_heat[i] + delta * 1.2, 1.0)
			_sound("cloth", -16.0, 2.4, 0.2)
		_flames[i].visible = _heat[i] > 0.15
		_flames[i].scale = Vector3.ONE * _heat[i] * randf_range(1.6, 2.2)
		progress += _heat[i] / WIRES.size()
	if progress > 0.99:
		_sound("thud", -4.0, 0.6)
		_end(true)


# --- The vacuum: wind the cord in first -------------------------------------------

func _build_cord() -> void:
	var yellow := _m("reel", Color(0.9, 0.7, 0.1), 0.45)
	var black := _m("reel_black", Color(0.05, 0.05, 0.055), 0.8)
	var flat := Vector3(PI * 0.5, 0, 0)
	ItemModels.cyl(self, 0.085, 0.085, 0.012, 20, Vector3(0, 0, -0.022), yellow, flat)
	_cut = ItemModels.cyl(self, 0.075, 0.075, 0.024, 20, Vector3(0, 0, -0.008), black, flat)   # the cord on the reel
	var crank := Node3D.new()
	ItemModels.cyl(crank, 0.03, 0.03, 0.03, 14, Vector3.ZERO, yellow, flat)
	ItemModels.box(crank, Vector3(0.08, 0.018, 0.008), Vector3(0.036, 0, 0.018), yellow)
	ItemModels.cyl(crank, 0.01, 0.01, 0.04, 10, Vector3(0.07, 0, 0.036), black, flat)
	_hand_with(crank)
	cursor = Vector2(0.07, 0)


func _tick_cord(_delta: float) -> void:
	var before := progress
	progress = clampf(absf(_angle) / (TAU * TURNS), progress, 1.0)
	if progress > before:
		_sound("switch", -16.0, 1.2 + progress, 0.16)
	_hand.rotation.z = cursor.angle()
	var r := lerpf(0.45, 1.0, progress)
	_cut.scale = Vector3(r, 1, r)
	var out := 1.0 - progress
	_lay_rope(Vector3(0.07 * r, -0.03, -0.01), Vector3(0.3, -0.1, -0.25), Vector3(0.1 + 0.2 * out, -0.06 - 0.32 * out, -0.02 - 0.34 * out))
	if progress >= 1.0:
		_sound("latch", -6.0, 1.0)
		_end(true)


# --- The office door: rock the screwdriver into the gap -----------------------------

func _build_pry() -> void:
	var tool := ItemModels.build("screwdriver", "world", false)
	tool.rotation.y = -PI * 0.5   # tip into the door
	tool.position.z = 0.17
	_hand_with(tool)
	cursor = Vector2.ZERO


func _tick_pry(_delta: float) -> void:
	var side := int(signf(cursor.x)) if absf(cursor.x) > 0.06 else 0
	if side != 0 and side != _side:
		_side = side
		progress += 1.0 / SWINGS
		_sound("creak", -8.0, 1.2 + progress * 0.5)
		if story._player.has_method("add_trauma"):
			story._player.add_trauma(0.05)
	_hand.rotation.y = cursor.x * 6.0
	_hand.position.z = -0.075 * progress
	if progress > 0.99:
		_sound("latch", -3.0, 0.7)
		_end(true)
