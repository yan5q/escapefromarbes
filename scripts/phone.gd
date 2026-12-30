extends Node
class_name Phone

## The player's phone: it chimes and shows a P for a moment, the Signal chats wait
## in the pause menu (P).
## Mum and Petr make it an ordinary night; the unknown number is a person who
## can see you. Never say who: the finale does.

const MUM := "mum"
const NOBODY := "Unknown"

## Phase name → [seconds after it starts, sender, text, clock].
const TEXTS := {
	"INTRO": [25.0, MUM, "still at work?? its 4 in the morning", "4:12"],
	"READY_TO_SMOKE": [9.0, MUM, "text me when you lock up. love you", "4:26"],
	"LOCKED_OUT": [16.0, NOBODY, "you should quit smoking", "4:38"],
	"MET_PETR": [22.0, "petr", "did you just knock on my door?", "4:44"],
	"HAS_SCREWDRIVER": [14.0, NOBODY, "3rd floor. purple lights. nice office", "4:47"],
	"HAS_KEYS": [8.0, NOBODY, "leaving already?", "4:47"],
	"CH2_WAKE": [18.0, MUM, "still at work?? its 4 in the morning", "4:47"],
	"CH2_MET_PETR": [45.0, NOBODY, "you did all this yesterday", "4:47"],
	"CH2_CLOCK_FOUND": [12.0, NOBODY, "dont touch the clock", "4:47"],
}

var story: Node
var inbox: Array = []          # phase names, oldest first (StoryDirector saves it)
var unread: Array = []         # those of them not looked at yet
var _phase := -1
var _wait := 0.0
var _chime: AudioStreamPlayer
var _cue: HBoxContainer
var _cue_left := 0.0
const CUE_SECONDS := 9.0


func _ready() -> void:
	add_to_group("phone")
	_chime = AudioStreamPlayer.new()
	_chime.stream = _make_chime()
	_chime.volume_db = -16.0
	add_child(_chime)
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_cue = HBoxContainer.new()
	_cue.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_cue.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_cue.offset_left = -28.0
	_cue.offset_right = -28.0
	_cue.offset_top = 24.0
	_cue.add_theme_constant_override("separation", 10)
	_cue.visible = false
	layer.add_child(_cue)
	var key := PanelContainer.new()
	var cap := _round(Color(0.08, 0.08, 0.09, 0.85), 5)
	cap.border_color = PixelUI.C_TEXT
	cap.set_border_width_all(2)
	cap.content_margin_left = 9
	cap.content_margin_right = 9
	key.add_theme_stylebox_override("panel", cap)
	key.add_child(_text("P", 2, PixelUI.C_TEXT))
	_cue.add_child(key)
	_cue.add_child(_text("new message", 2, PixelUI.C_TEXT))


func _process(delta: float) -> void:
	if story == null:
		return
	_cue_left = _cue_left - delta if not unread.is_empty() else 0.0
	_cue.visible = _cue_left > 0.0 and not story._player_locked
	_cue.modulate.a = clampf(_cue_left, 0.0, 1.0)
	if story.phase != _phase:
		_phase = story.phase
		_wait = 0.0 if inbox.has(_name()) else float(TEXTS.get(_name(), [0.0])[0])
	# Never over a scene, a conversation or the cigarette.
	if _wait <= 0.0 or story._player_locked or story._scene_lock or story._smoking:
		return
	_wait -= delta
	if _wait <= 0.0:
		inbox.append(_name())
		unread.append(_name())
		_chime.play()
		_cue_left = CUE_SECONDS


func _name() -> String:
	return str(story.Phase.find_key(_phase))


const C_BUBBLE := Color(0.2, 0.2, 0.22)
const C_SIGNAL := Color(0.23, 0.46, 0.94)
const AVATARS := {MUM: Color(0.55, 0.3, 0.42), "petr": Color(0.28, 0.48, 0.4), NOBODY: Color(0.3, 0.3, 0.33)}
var _open_chat := ""


## Senders, whoever wrote last first.
func chats() -> Array:
	var out: Array = []
	for i in range(inbox.size() - 1, -1, -1):
		var who: String = TEXTS[inbox[i]][1]
		if not out.has(who):
			out.append(who)
	return out


func clock() -> String:
	return "4:12" if inbox.is_empty() else str(TEXTS[inbox[-1]][3])


## Up / down in the menu: the next chat.
func switch_chat(screen: VBoxContainer, by: int) -> void:
	var all := chats()
	if not all.is_empty():
		render_into(screen, all[posmod(all.find(_open_chat) + by, all.size())])


## The Signal app: everyone who wrote in a row on top, the open chat below.
func render_into(screen: VBoxContainer, chat := "") -> void:
	for c in screen.get_children():
		screen.remove_child(c)
		c.queue_free()
	var all := chats()
	_open_chat = chat if chat != "" else (all[0] if not all.is_empty() else "")
	var fresh := unread.duplicate()
	unread = unread.filter(func(k): return TEXTS[k][1] != _open_chat)
	screen.add_child(_text("Signal", 3, PixelUI.C_TEXT))
	if all.is_empty():
		screen.add_child(_text("no messages", 2, PixelUI.C_DIM))
		return
	var people := HBoxContainer.new()
	people.add_theme_constant_override("separation", 12)
	screen.add_child(people)
	for who: String in all:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(44, 44)
		b.text = "?" if who == NOBODY else who.left(1).to_upper()
		b.add_theme_font_override("font", PixelUI.font())
		b.add_theme_font_size_override("font_size", PixelUI.size(3))
		for st in ["normal", "hover", "pressed"]:
			var face := _round(AVATARS[who], 22)
			face.border_color = Color.WHITE if who == _open_chat else C_SIGNAL
			face.set_border_width_all(2 if who == _open_chat or unread.any(func(k): return TEXTS[k][1] == who) else 0)
			b.add_theme_stylebox_override(st, face)
		b.pressed.connect(func(): render_into(screen, who))
		people.add_child(b)
	screen.add_child(_text(_open_chat, 2, PixelUI.C_TEXT))
	if _open_chat == NOBODY:
		screen.add_child(_text("no groups in common", 1, PixelUI.C_DIM))
	for k in inbox:
		var t: Array = TEXTS[k]
		if t[1] != _open_chat:
			continue
		var bubble := PanelContainer.new()
		var st := _round(C_BUBBLE, 12)
		st.set_content_margin_all(9)
		if fresh.has(k):
			st.border_color = C_SIGNAL
			st.set_border_width_all(2)
		bubble.add_theme_stylebox_override("panel", st)
		bubble.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var rows := VBoxContainer.new()
		rows.add_theme_constant_override("separation", 2)
		bubble.add_child(rows)
		var l := _text(t[2], 2, PixelUI.C_TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = screen.custom_minimum_size.x - 40.0
		rows.add_child(l)
		var when := _text(t[3], 1, PixelUI.C_DIM)
		when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rows.add_child(when)
		screen.add_child(bubble)
	_scroll_down(screen)


## The newest text is the last one: show that end, once the bubbles have their size.
func _scroll_down(screen: Control) -> void:
	for i in 2:
		await get_tree().process_frame
	var scroll := screen.get_parent() as ScrollContainer
	if scroll:
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)


static func _text(s: String, scale: int, col: Color) -> Label:
	var l := PixelUI.label(s, scale, col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _round(col: Color, radius: int) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = col
	st.set_corner_radius_all(radius)
	return st


## A soft two-note chime, ringing out.
static func _make_chime() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.8)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		for q in [[0.0, 784.0], [0.13, 1174.7]]:
			var u: float = t - q[0]
			if u >= 0.0:
				v += (sin(TAU * q[1] * u) + 0.25 * sin(TAU * q[1] * 4.0 * u) * exp(-u * 30.0)) * minf(u / 0.003, 1.0) * exp(-u * 9.0)
		v *= clampf((0.8 - t) / 0.05, 0.0, 1.0)
		data.encode_s16(i * 2, int(clampf(v * 0.45, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s
