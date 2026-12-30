extends Control

## Boot intro, studio-ident style: "arbes productions" over a pixelated night
## photo → the game logo → "best played with headphones" → main menu.
## Any key / click skips the current card, Esc skips straight to the menu.
## Slow fades on the same worn VHS tape as the game (post_grade.gdshader), which
## tears as each card comes on; a low swell under the ident, a deep hit on the logo.

const FONT_PATH := "res://assets/fonts/GeistPixel-Square.ttf"
const LOGO := "res://assets/ui/pixel/logo_pixel.png"
## Local-only (a real person's photo, gitignored). Without it the ident is text only.
const PHOTO := "res://assets/ui/intro/arbes_productions.png"
const MENU := "res://scenes/MainMenu.tscn"
const BG := Color(0.1, 0.11, 0.135)      # blank tape is never black
const INK := Color(0.92, 0.9, 0.85)
const VIEW := Vector2(1280, 720)

var _font: Font
var _skip_card := false
var _leaving := false
var _cards: Array[Control] = []
var _tape: ShaderMaterial
var _counter: Label
var _played := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = load(FONT_PATH) as Font
	# Everything is drawn into a viewport, so the tape shader can play it back.
	_tape = get_node("/root/GraphicsSettings").call("tape_material")
	var screen := SubViewportContainer.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.stretch = true
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.material = _tape
	add_child(screen)
	var view := SubViewport.new()
	view.disable_3d = true
	screen.add_child(view)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.add_child(bg)
	_cards = [_ident_card(), _logo_card(), _headphones_card()]
	for c in _cards:
		c.modulate.a = 0.0
		view.add_child(c)
	_counter = _label("", 24, Color(INK, 0.8))      # the recorder's own display
	_counter.position = Vector2(56, 44)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	view.add_child(_counter)
	_run()


# --- Cards -------------------------------------------------------------------

func _ident_card() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var y := VIEW.y * 0.5
	if ResourceLoader.exists(PHOTO):
		var holder := Control.new()            # clips the slow push-in
		var tex := load(PHOTO) as Texture2D
		var side := 440.0                      # height; width follows the photo
		holder.size = Vector2(side * tex.get_width() / tex.get_height(), side)
		holder.position = Vector2((VIEW.x - holder.size.x) * 0.5, (VIEW.y - side) * 0.5 - 40.0)
		holder.clip_contents = true
		root.add_child(holder)
		var photo := TextureRect.new()
		photo.name = "Photo"
		photo.texture = tex
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_SCALE
		photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		photo.size = holder.size
		photo.pivot_offset = holder.size * 0.5
		holder.add_child(photo)
		y = holder.position.y + side + 26.0
	var title := _label("arbes productions", 30, INK)
	title.position = Vector2(0, y)
	title.size = Vector2(VIEW.x, 40)
	root.add_child(title)
	var sub := _label("presents", 14, Color(0.5, 0.49, 0.47))
	sub.position = Vector2(0, y + 44.0)
	sub.size = Vector2(VIEW.x, 20)
	root.add_child(sub)
	return root


func _logo_card() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var logo := TextureRect.new()
	logo.name = "Logo"
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_SCALE
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.size = logo.texture.get_size() * 4.0
	logo.position = (VIEW - logo.size) * 0.5
	logo.pivot_offset = logo.size * 0.5
	root.add_child(logo)
	return root


func _headphones_card() -> Control:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	var icon := HeadphonesIcon.new()
	icon.custom_minimum_size = Vector2(96, 96)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(icon)
	box.add_child(_label("best played with headphones", 26, INK))
	box.add_child(_label("sound matters here. turn it up. a little.", 15, Color(0.55, 0.54, 0.52)))
	return box


func _label(text: String, size_px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", col)
	return l


func _process(delta: float) -> void:
	_played += delta
	_counter.text = "PLAY   SP  0:00:%02d" % int(_played)


## The tape tears, then settles.
func _tear(amount: float, duration: float) -> void:
	var set_it := func(v: float) -> void: _tape.set_shader_parameter("glitch", v)
	create_tween().tween_method(set_it, amount, 0.0, duration)


# --- Sequence ----------------------------------------------------------------

func _run() -> void:
	_tear(1.0, 0.9)      # the tape starts
	await _wait(0.5)
	# 1. Ident: slow fade, slow push-in on the photo, low swell underneath.
	var ga := get_node_or_null("/root/GameAudio")
	if ga and ga.has_method("music_start"):
		ga.call("music_start", 4.0)
	else:
		_play(_swell(), -6.0)
	var photo := _cards[0].find_child("Photo", true, false) as Control
	if photo:
		var push := create_tween()
		push.tween_property(photo, "scale", Vector2.ONE * 1.08, 5.5).from(Vector2.ONE).set_trans(Tween.TRANS_SINE)
	await _show(_cards[0], 1.4, 2.6, 1.1)
	await _wait(0.35)
	# 2. Logo: a deep hit as it lands.
	_play(_hit(), -3.0)
	var logo := _cards[1].find_child("Logo", true, false) as Control
	if logo:
		var land := create_tween()
		land.tween_property(logo, "scale", Vector2.ONE, 0.9).from(Vector2.ONE * 1.04).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	await _show(_cards[1], 0.5, 2.4, 0.9)
	await _wait(0.25)
	# 3. Headphones.
	await _show(_cards[2], 0.7, 2.4, 0.7)
	_leave()


## Fade a card in, hold, fade out. A skip press cuts the hold and fades out fast.
func _show(card: Control, fade_in: float, hold: float, fade_out: float) -> void:
	if _leaving:
		return
	_skip_card = false
	_tear(0.45, 0.5)
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 1.0, fade_in)
	var t := 0.0
	while t < fade_in + hold and not _skip_card and not _leaving:
		await get_tree().process_frame
		t += get_process_delta_time()
	tw.kill()
	if _leaving:
		return
	var out := create_tween()
	out.tween_property(card, "modulate:a", 0.0, 0.3 if _skip_card else fade_out)
	await out.finished


func _wait(sec: float) -> void:
	if not _leaving:
		await get_tree().create_timer(sec).timeout


func _unhandled_input(event: InputEvent) -> void:
	if not ((event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton) and event.is_pressed()):
		return
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE:
		_leave()
	else:
		_skip_card = true


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(0, 0, 0, 1), 0.5)
	await tw.finished
	get_tree().change_scene_to_file(MENU)


# --- Sound -------------------------------------------------------------------

func _play(stream: AudioStream, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	p.play()


## A dark minor pad that breathes in and out over ~5 s.
func _swell() -> AudioStreamWAV:
	var rate := 22050
	var dur := 5.5
	var freqs := [55.0, 65.4, 82.4, 110.0, 130.8]
	return _synth(rate, dur, func (t: float) -> float:
		var v := 0.0
		for i in freqs.size():
			var f: float = freqs[i] * (1.0 + 0.003 * sin(t * 0.7 + i))
			v += sin(TAU * f * t) * (0.3 if i < 2 else 0.16)
		var env := smoothstep(0.0, 2.2, t) * (1.0 - smoothstep(dur - 1.8, dur, t))
		return tanh(v * 1.2) * env * 0.6)


## Sub boom + filtered noise tail for the logo landing.
func _hit() -> AudioStreamWAV:
	var rate := 22050
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var state := [0.0]
	return _synth(rate, 2.4, func (t: float) -> float:
		state[0] += (rng.randf_range(-1.0, 1.0) - state[0]) * 0.08
		var boom := sin(TAU * (48.0 - 14.0 * t) * t) * exp(-t * 2.4)
		var air: float = state[0] * 2.2 * exp(-t * 3.5)
		return tanh((boom + air) * 1.4) * minf(t / 0.004, 1.0) * 0.8)


func _synth(rate: int, dur: float, f: Callable) -> AudioStreamWAV:
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / rate), -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	return s


## A plain line-drawn pair of headphones.
class HeadphonesIcon extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var col := Color(0.92, 0.9, 0.85)
		var r := size.x * 0.36
		draw_arc(c + Vector2(0, 6), r, PI * 1.02, PI * 1.98, 32, col, 5.0, true)
		for sx in [-1.0, 1.0]:
			draw_rect(Rect2(c.x + sx * r - 11.0, c.y + 4.0, 22.0, 34.0), col, true)
			draw_rect(Rect2(c.x + sx * (r - 14.0) - 3.0, c.y + 9.0, 6.0, 24.0), col.darkened(0.45), true)
