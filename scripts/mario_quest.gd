extends Node
class_name MarioQuest

## Mario: peak party guy, 2nd floor, room 9. One of chapter 2's five required
## quests ("mario"): he follows you up the stairs to the půda and the ladder,
## you take his photo on his phone up on the deck, keep an eye on him while he
## climbs the turret for a second one, then he slips down the copper and hangs
## on by one hand: E hauls him back. Back down in his office he posts it.
## Owned by the StoryDirector, which forwards interactions here and saves
## `step` in its side-quest flags.

const OFFICE_FLOOR := 2
const OFFICE_ROOM := "room_9"
const FLOOR_H := 4.8
## Deck layout (offsets from its centre): it's 3.2 m square with the turret in
## the middle, so everything happens along the west side, by the hatch.
const DECK_HALF := LevelBuilder.PAVILION_TOP * 0.5
const MARIO_DECK := Vector3(-1.55, 0.0, 1.55)   # SW corner, the square behind him
const PHOTO_SPOT := Vector3(-1.75, 0.05, -0.3)  # west side by the hatch, looking south
const CLIMB_BASE := Vector3(-0.62, 0.0, 0.0)    # west face of the turret
const CLIMB_TOP := Vector3(-0.32, 2.62, 0.0)    # up on the onion
## Following: he walks your trail (breadcrumbs), this far behind you.
const FOLLOW_GAP := 1.9
const CRUMB := 0.4
const STEP := 0.2      # every flight in the house rises by this
const MODEL := "res://assets/characters/models/casual.glb"
## Steps a save can come back to; anything in between restarts from "roof".
const SAFE_STEPS := ["", "roof", "down", "done"]

var story: Node          # StoryDirector
var npc: Node3D
var step := ""           # "" roof deck tower top hang down done
var _deck := Vector3.ZERO
var _hatch: Node3D
var _grab: Node3D
var _busy := false
var _climb_k := 0.0
var _nag_t := 0.0
var _nag_i := 0
var _party_lights: Array[OmniLight3D] = []
## House music from the speaker: loud in the office, muffled at its door, gone
## further off (tools/gen_party_music.py).
var _music: AudioStreamPlayer3D
var _headless := DisplayServer.get_name() == "headless"
const MUSIC_DB := -5.0
const MUSIC_NEAR := 10.0    # metres past the office walls where it still leaks out
var _party_t := 0.0
var _following := false
var _pace := 0.0   # m/s, eased
var _trail: Array[Vector3] = []
var _lift := 0.0      # up onto the step: the trail runs along the smooth ramp under them


func setup(director: Node) -> void:
	story = director
	npc = story._spawn_npc("mario", OFFICE_FLOOR, OFFICE_ROOM, MODEL, 1.84, "Mario", Vector3(0.4, 0, 1.2))
	_hatch = story._level.find_child("RoofHatch", true, false) as Node3D
	if _hatch and _hatch.has_method("deck_center"):
		_deck = _hatch.call("deck_center")
	_dress_office()
	_to_office()


# --- The office: a party that never stopped -------------------------------------

## In the office: the full thing. Just outside its walls on the same floor:
## quiet and muffled through the door. Anywhere else: nothing.
func _music_tick(delta: float, player: Node3D) -> void:
	if _music == null or _music.stream == null:
		return
	var target := -80.0
	var cutoff := 20500.0
	if story._player_in_room(OFFICE_FLOOR, OFFICE_ROOM):
		target = MUSIC_DB
	elif story._player_floor() == OFFICE_FLOOR:
		var gap := _office_gap(player.global_position)
		if gap < MUSIC_NEAR:
			# Through the door and the walls: the kick and the bass carry.
			target = MUSIC_DB - 8.0 - 22.0 * gap / MUSIC_NEAR
			cutoff = 1400.0
	_music.volume_db = move_toward(_music.volume_db, target, delta * 40.0)
	_music.attenuation_filter_cutoff_hz = cutoff
	_music.attenuation_filter_db = -24.0 if cutoff < 20000.0 else 0.0
	_music.stream_paused = _music.volume_db <= -79.0
	# play() from _dress_office can be dropped (the loading screen holds the
	# scene disabled while the level is built): start it whenever it should
	# be heard and isn't.
	if not _music.stream_paused and not _music.playing and not _headless:
		_music.play()


## How far the point is from the office's floor rectangle (0 inside).
func _office_gap(p: Vector3) -> float:
	for r in story._rooms:
		if int(r["floor"]) == OFFICE_FLOOR and str(r["id"]) == OFFICE_ROOM:
			var dx := maxf(maxf(float(r["min_x"]) - p.x, p.x - float(r["max_x"])), 0.0)
			var dz := maxf(maxf(float(r["min_z"]) - p.z, p.z - float(r["max_z"])), 0.0)
			return sqrt(dx * dx + dz * dz)
	return INF

func _dress_office() -> void:
	var c: Vector3 = story._room_center(OFFICE_FLOOR, OFFICE_ROOM)
	c.y = OFFICE_FLOOR * FLOOR_H
	var root := Node3D.new()
	root.name = "MarioParty"
	story._level.add_child(root)
	# Speaker on the floor, a crate of empties, a few bottles standing about.
	var black := _mat(Color(0.06, 0.06, 0.07))
	_box(root, c + Vector3(-1.9, 0.45, 3.6), Vector3(0.5, 0.9, 0.45), black)
	_box(root, c + Vector3(-1.9, 0.62, 3.37), Vector3(0.34, 0.34, 0.02), _mat(Color(0.14, 0.14, 0.16)))
	_box(root, c + Vector3(-1.9, 0.25, 3.37), Vector3(0.22, 0.22, 0.02), _mat(Color(0.14, 0.14, 0.16)))
	var crate := _mat(Color(0.55, 0.12, 0.1))
	_box(root, c + Vector3(1.6, 0.15, 3.9), Vector3(0.4, 0.3, 0.3), crate)
	var glass := _mat(Color(0.2, 0.45, 0.18))
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	for i in 9:
		var p := c + Vector3(rng.randf_range(-1.8, 1.8), 0.13, rng.randf_range(-3.5, 4.2))
		if i < 4:
			p = c + Vector3(1.48 + 0.09 * i, 0.43, 3.85 + 0.05 * (i % 2))
		_cyl(root, p, 0.035, 0.26, glass)
	_music = AudioStreamPlayer3D.new()
	_music.name = "PartyMusic"
	var wav := load("res://assets/audio/music/mario_party.wav") as AudioStreamWAV
	if wav:
		wav = wav.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
		_music.stream = wav
	_music.bus = "SFX"
	_music.position = c + Vector3(-1.9, 0.6, 3.5)
	_music.unit_size = 6.0
	_music.max_distance = 0.0   # no hard cut-off: _music_tick sets the level
	_music.volume_db = -80.0
	_music.attenuation_filter_db = 0.0
	root.add_child(_music)
	if wav and not _headless:
		_music.play()
	# Coloured party lights that slowly cycle; they're the room's only light.
	for i in 3:
		var l := OmniLight3D.new()
		l.omni_range = 5.0
		l.light_energy = 2.2
		l.shadow_enabled = false
		l.position = c + Vector3(-1.2 + 1.2 * i, 2.6, 1.5 - 1.5 * i)
		root.add_child(l)
		_party_lights.append(l)


func _process(delta: float) -> void:
	_party_t += delta
	for i in _party_lights.size():
		var h := fmod(_party_t * 0.08 + float(i) / 3.0, 1.0)
		_party_lights[i].light_color = Color.from_hsv(h, 0.75, 1.0)
	if story == null or npc == null or story._player == null:
		return
	var player: Node3D = story._player
	_music_tick(delta, player)
	match step:
		"roof":
			if _following:
				_follow_tick(delta, player)
			elif npc.visible and npc.global_position.distance_to(player.global_position) < 3.0 \
					and not story._dialogue_busy and not _busy:
				_start_following(player)   # after a reload: he picks up where you are
		"tower":
			_climb_tick(delta)
		"hang":
			_nag_t -= delta
			if _nag_t <= 0.0:
				_nag_t = 3.2
				var lines := ["Mario: BRO.", "Mario: BRO. HAND.", "Mario: phone's fine btw. PULL.",
					"Mario: i can see the tram stop from here. not ideal."]
				story._toast(lines[_nag_i % lines.size()])
				_nag_i += 1


# --- Story hooks ----------------------------------------------------------------

func interact() -> void:
	if _busy or story._dialogue_busy:
		return
	if story.chapter < 2:
		_busy = true
		await story._say([
			{"s": "Mario", "t": "AYYY. night shift? same. kind of."},
			{"s": "you", "t": "is this... a party?"},
			{"s": "Mario", "t": "it was. it still is. it's 4:47, it's basically early."},
		])
		_busy = false
		return
	match step:
		"":
			await _offer()
		"roof":
			story._toast("Mario: roof, bro. top floor, the půda, there's a ladder. lead the way.")
		"deck":
			await _photo_one()
		"down":
			await _finish()
		"done":
			if story.wants_clock_tip():
				_busy = true
				await story._mario_clock_tip()
				_busy = false
			else:
				story._toast("Mario: you're in the post bro. both slides.")


func grab() -> void:
	if step == "hang" and not _busy:
		await _haul_up()


func ladder_blocked(mode: String) -> String:
	# _busy: he's still coming up through the hatch.
	if mode in ["down", "slope"] and (_busy or step in ["deck", "tower", "top", "hang"]):
		return "not without mario."
	return ""


func on_climb(mode: String) -> void:
	if mode == "up" and step == "roof":
		await _join_on_deck()


func active() -> bool:
	return step != "" and step != "done"


func brief() -> String:
	match step:
		"roof":
			return "roof with mario — top floor, the půda, ladder up"
		"deck":
			return "take mario's photo — E on him"
		"tower":
			return "keep your eyes on mario while he climbs"
		"top":
			return "hold still — photo"
		"hang":
			return "grab mario — E on the railing"
		"down":
			return "back down to mario's office — 2nd floor, room 9"
	return ""


func restore(side: Dictionary) -> void:
	var saved := str(side.get("mario", ""))
	step = saved if saved in SAFE_STEPS else "roof"
	_to_office()


## Mid-roof steps never reach a save (checkpoints only at the safe ones).
func _save() -> void:
	story._side["mario"] = step


# --- Beats ----------------------------------------------------------------------

func _offer() -> void:
	_busy = true
	await story._say([
		{"s": "you", "t": "mario. petr says turn it down."},
		{"s": "Mario", "t": "AYYY. petr says that every night. you're awake, right?"},
		{"s": "you", "t": "unfortunately."},
		{"s": "Mario", "t": "perfect. i need content. the roof. sunrise is like... any minute now."},
		{"s": "you", "t": "it's been 4:47 for a while."},
		{"s": "Mario", "t": "so we're early. there's a ladder in the půda, top floor. you take the pic, on my phone. two minutes."},
		{"s": "Mario", "t": "lead the way. i'm right behind you."},
	])
	story._give_quest("mario")
	step = "roof"
	_start_following(story._player)
	_save()
	_brief()
	story._mark(4, "attic")
	story._checkpoint()
	_busy = false


## You come out of the hatch; a few seconds later so does he.
func _join_on_deck() -> void:
	_busy = true
	_stop_following()
	await story.get_tree().create_timer(1.2).timeout
	var under: Vector3 = _hatch.get("_top") if _hatch else _deck
	var stand := _deck + MARIO_DECK
	npc.global_position = under + Vector3(0, -1.7, 0)
	npc.call("set_idle_mode", "climb")
	_set_npc_visible(true)
	_creak(under)
	var tw := create_tween()
	tw.tween_property(npc, "global_position", under + Vector3(0, 0.02, 0), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(npc, "global_position", stand, 0.6)
	await tw.finished
	npc.call("set_idle_mode", "party")
	npc.call("face_toward", story._player.global_position)
	await story._say([
		{"s": "Mario", "t": "OKAY. look at this. LOOK at it."},
		{"s": "Mario", "t": "the whole square. the tram. nobody's awake but us."},
		{"s": "Mario", "t": "here, my phone. get the square in it."},
	])
	step = "deck"
	_brief()
	_busy = false


func _photo_one() -> void:
	_busy = true
	# Step back into the corner to get him and the square in frame.
	story._set_player_locked(true)
	var pt := create_tween()
	pt.tween_property(story._player, "global_position", _deck + PHOTO_SPOT, 0.5)
	await pt.finished
	npc.call("face_toward", story._player.global_position)
	npc.call("set_idle_mode", "pose")
	await _snap(npc.global_position + Vector3(0, 1.45, 0))
	npc.call("set_idle_mode", "party")
	await story._say([
		{"s": "Mario", "t": "let me see. ...okay that's hard. that's so hard."},
		{"s": "Mario", "t": "one more. on the tower. watch me, yeah? don't look away, i need a witness."},
	])
	step = "tower"
	_climb_k = 0.0
	_nag_t = 2.0
	_brief()
	npc.call("set_idle_mode", "climb")
	_busy = false


## Climbs only while you're watching him; looks back and nags if you aren't.
func _climb_tick(delta: float) -> void:
	if _busy:
		return
	var base := _deck + CLIMB_BASE
	var top := _deck + CLIMB_TOP
	if _watched():
		_climb_k = minf(1.0, _climb_k + delta / 5.5)
		_nag_t = 2.5
	else:
		_nag_t -= delta
		if _nag_t <= 0.0:
			_nag_t = 3.5
			story._toast(["Mario: you watching? WATCH me.", "Mario: bro. eyes up here.",
				"Mario: i'm not doing this without a witness."][_nag_i % 3])
			_nag_i += 1
	# Up the drum, then a scramble over the onion's shoulder.
	var k := _climb_k
	var pos := base.lerp(Vector3(base.x, _deck.y + 1.95, base.z), minf(1.0, k / 0.7))
	if k > 0.7:
		pos = Vector3(base.x, _deck.y + 1.95, base.z).lerp(top, (k - 0.7) / 0.3)
	pos.y += sin(k * 40.0) * 0.03
	npc.global_position = pos
	npc.call("face_direction", Vector3(1, 0, 0))
	if k >= 1.0:
		_on_top()


func _watched() -> bool:
	var cam: Camera3D = story._player.get_viewport().get_camera_3d()
	if cam == null:
		return false
	var head := npc.global_position + Vector3(0, 1.3, 0)
	var to := head - cam.global_position
	if to.length() > 9.0:
		return false
	return (-cam.global_transform.basis.z).dot(to.normalized()) > 0.9


func _on_top() -> void:
	step = "top"
	_brief()
	_busy = true
	npc.call("face_toward", story._player.global_position)
	npc.call("set_idle_mode", "pose")
	story._toast("Mario: NOW. take it.")
	await story.get_tree().create_timer(0.8).timeout
	await _snap(npc.global_position + Vector3(0, 1.3, 0))
	story._toast("Mario: let me see, let me s—")
	await story.get_tree().create_timer(0.7).timeout
	await _slip()
	_busy = false


func _slip() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	# Down the steep south face of the pavilion (towards the square), face to
	# the copper, one hand on the deck edge under the railing.
	var out := Vector3(0, 0, 1)
	var run := LevelBuilder.ATTIC_RECT.size.y * 0.5 - DECK_HALF
	var rise := LevelBuilder.PAVILION_RISE
	var down := (out * run - Vector3.UP * rise).normalized()
	var hand := _deck + Vector3(-0.6, 0.25, DECK_HALF + 0.05)
	var up := -down
	var into := -(out * rise + Vector3.UP * run).normalized()   # towards the roof
	var hang := hand + down * 2.05 - into * 0.12
	npc.call("set_idle_mode", "hang")
	var tw := create_tween()
	tw.tween_property(npc, "global_position", npc.global_position + Vector3(0, 0.25, 0.35), 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_property(npc, "global_position", hang + Vector3(0, 0.3, 0), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(npc, "global_position", hang, 0.12)
	await tw.finished
	npc.global_basis = Basis(up.cross(into).normalized(), up, into.normalized())
	if ga:
		ga.call("play", "metal", hang + Vector3(0, 1.9, 0), 0.0, 0.7)
		if ga.has_method("scare"):
			ga.call("scare")
	if story._player.has_method("add_trauma"):
		story._player.add_trauma(0.6)
	story._cinematic_look(hand + Vector3(0, -0.3, 0), 0.3)
	story._toast("Mario: AAAAA— okay. okay. i'm holding. i'm HOLDING.")
	# What you press E on: the railing above his hand.
	_grab = StoryProp.new()
	_grab.name = "MarioGrab"
	story._level.add_child(_grab)
	_grab.global_position = Vector3(hand.x, _deck.y + 1.15, _deck.z + DECK_HALF)
	_grab.setup("mario_grab", Vector3(1.4, 0.6, 0.9), Vector3.ZERO)
	_grab.hint = "pull him up"
	step = "hang"
	_nag_t = 3.0
	_brief()


func _haul_up() -> void:
	_busy = true
	story._set_player_locked(true)
	if is_instance_valid(_grab):
		_grab.queue_free()
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "cloth", npc, 0.0, 0.9)
	var tw := create_tween()
	tw.tween_property(npc, "global_position", _deck + Vector3(-0.6, -0.6, DECK_HALF + 0.4), 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func (): npc.rotation = Vector3.ZERO)
	tw.tween_property(npc, "global_position", _deck + Vector3(-0.6, 0.0, 1.2), 0.45).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	if ga:
		ga.call("play", "thud", npc, -2.0, 0.9)
	npc.call("set_idle_mode", "none")
	npc.call("face_toward", story._player.global_position)
	story._set_player_locked(false)
	await story._say([
		{"s": "Mario", "t": "..."},
		{"s": "Mario", "t": "okay. we never talk about this."},
		{"s": "you", "t": "you were hanging off a roof."},
		{"s": "Mario", "t": "and the phone survived. priorities. down, now. my legs are jelly."},
	])
	# Down the hatch first; he's back in his office before you are.
	var under: Vector3 = _hatch.get("_top") if _hatch else _deck
	var tw2 := create_tween()
	tw2.tween_property(npc, "global_position", under + Vector3(0, 0.02, 0), 0.6)
	tw2.tween_property(npc, "global_position", under + Vector3(0, -1.8, 0), 0.8).set_trans(Tween.TRANS_SINE)
	await tw2.finished
	_creak(under)
	step = "down"
	_save()
	_to_office()
	_brief()
	story._mark(OFFICE_FLOOR, OFFICE_ROOM)
	_busy = false


func _finish() -> void:
	_busy = true
	await story._say([
		{"s": "Mario", "t": "POSTED. look. the tower one."},
		{"s": "Mario", "t": "my hand's not even in it. you'd never know."},
		{"s": "Mario", "t": "...why does it say 4:47. it said 4:47 when we went up."},
		{"s": "you", "t": "don't."},
		{"s": "Mario", "t": "whatever. legendary night. you're in the story, bro."},
	])
	step = "done"
	_save()
	# One of the five: completes, moves the objective on, saves (and if it was
	# the last one, Petr gets mentioned).
	story._side_done("mario")
	_busy = false


# --- The photo: phone viewfinder, flash, the shot in the corner ---------------------

func _snap(target: Vector3) -> void:
	story._set_player_locked(true)
	story._cinematic_look(target, 0.45)
	await story.get_tree().create_timer(0.5).timeout
	var layer := CanvasLayer.new()
	layer.layer = 65
	story.add_child(layer)
	var vf := _viewfinder()
	layer.add_child(vf)
	var ga := get_node_or_null("/root/GameAudio")
	for n in ["3", "2", "1"]:
		(vf.get_node("Count") as Label).text = n
		if ga:
			ga.call("play", "switch", null, -14.0, 2.2)
		await story.get_tree().create_timer(0.45).timeout
	# Hide the frame for the capture itself.
	vf.visible = false
	await story.get_tree().process_frame
	await story.get_tree().process_frame
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		img = story._player.get_viewport().get_texture().get_image()
	if ga:
		ga.call("play", "switch", null, -2.0, 1.5)
		ga.call("play", "latch", null, -6.0, 2.4)
	# The phone's flash: a blink of light on him, not just on the screen.
	var torch := OmniLight3D.new()
	torch.light_energy = 6.0
	torch.omni_range = 6.0
	story._level.add_child(torch)
	torch.global_position = story._player.global_position + Vector3(0, 1.5, 0)
	story.get_tree().create_timer(0.12).timeout.connect(torch.queue_free)
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(flash)
	var ft := create_tween()
	ft.tween_property(flash, "color:a", 0.0, 0.35)
	await ft.finished
	vf.queue_free()
	_show_shot(layer, img)
	story._set_player_locked(false)


func _viewfinder() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp_size: Vector2 = story.get_viewport().get_visible_rect().size
	var h := vp_size.y * 0.84
	var w := h * 9.0 / 16.0
	var frame := Rect2((vp_size - Vector2(w, h)) * 0.5, Vector2(w, h))
	# Darken everything outside the phone screen.
	for r in [Rect2(0, 0, frame.position.x, vp_size.y), Rect2(frame.end.x, 0, vp_size.x - frame.end.x, vp_size.y),
			Rect2(frame.position.x, 0, w, frame.position.y), Rect2(frame.position.x, frame.end.y, w, vp_size.y - frame.end.y)]:
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.6)
		shade.position = r.position
		shade.size = r.size
		root.add_child(shade)
	var border := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.border_color = Color(0.06, 0.06, 0.07)
	sb.set_border_width_all(10)
	sb.set_corner_radius_all(26)
	border.add_theme_stylebox_override("panel", sb)
	border.position = frame.position - Vector2(10, 10)
	border.size = frame.size + Vector2(20, 20)
	root.add_child(border)
	# Shutter button and the countdown, the only UI on the screen.
	var shutter := Panel.new()
	var ss := StyleBoxFlat.new()
	ss.bg_color = Color(1, 1, 1, 0.85)
	ss.set_corner_radius_all(30)
	shutter.add_theme_stylebox_override("panel", ss)
	shutter.size = Vector2(56, 56)
	shutter.position = Vector2(frame.get_center().x - 28, frame.end.y - 80)
	root.add_child(shutter)
	var count := Label.new()
	count.name = "Count"
	count.add_theme_font_override("font", PixelUI.font())
	count.add_theme_font_size_override("font_size", PixelUI.size(4))
	count.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.position = Vector2(frame.position.x, frame.position.y + 30)
	count.size = Vector2(w, 60)
	root.add_child(count)
	return root


## The shot as a little print, bottom left, for a few seconds.
func _show_shot(layer: CanvasLayer, img: Image) -> void:
	if img == null or img.is_empty():
		layer.queue_free()
		return
	var src := Vector2(img.get_size())
	var cw := src.y * 9.0 / 16.0
	var crop := img.get_region(Rect2i(int((src.x - cw) * 0.5), 0, int(cw), int(src.y)))
	crop.resize(135, 240, Image.INTERPOLATE_BILINEAR)
	var card := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.94, 0.92)
	card.add_theme_stylebox_override("panel", sb)
	card.size = Vector2(151, 256)
	card.position = Vector2(-180, story.get_viewport().get_visible_rect().size.y - 340)
	card.rotation_degrees = -4.0
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(crop)
	tr.position = Vector2(8, 8)
	tr.size = Vector2(135, 240)
	card.add_child(tr)
	layer.add_child(card)
	var tw := create_tween()
	tw.tween_property(card, "position:x", 40.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(card, "modulate:a", 0.0, 0.5)
	tw.tween_callback(layer.queue_free)


# --- Helpers ----------------------------------------------------------------------

# --- Following you: he walks the path you walked ----------------------------------

func _start_following(player: Node3D) -> void:
	_following = true
	_pace = 0.0
	_lift = 0.0
	_trail.clear()
	_trail.append(player.global_position)
	npc.call("set_idle_mode", "none")
	# No bumping into you on the stairs.
	if npc.has_method("set_interactable"):
		npc.call("set_interactable", false)


func _stop_following() -> void:
	_following = false
	_trail.clear()
	npc.call("play_locomotion", 0.0)


func _follow_tick(delta: float, player: Node3D) -> void:
	var pp := player.global_position
	if pp.distance_to(_trail[_trail.size() - 1]) > CRUMB:
		_trail.append(pp)
	var pos := npc.global_position - Vector3.UP * _lift
	# Once he stops he waits for a real gap, so he doesn't stutter at your heels.
	var gap := FOLLOW_GAP + (0.7 if _pace == 0.0 else 0.0)
	var close := pos.distance_to(pp) < gap and absf(pos.y - pp.y) < 1.2
	if close or _trail.size() < 2:
		_pace = 0.0
		npc.call("play_locomotion", 0.0)
		npc.call("steer", pp - pos, delta)
		# Idle next to you: E talks to him again.
		if npc.has_method("set_interactable"):
			npc.call("set_interactable", true)
		return
	if npc.has_method("set_interactable"):
		npc.call("set_interactable", false)
	# Hurry when he's fallen behind.
	_pace = move_toward(_pace, 5.2 if _trail.size() > 18 else (3.9 if _trail.size() > 10 else 2.6), 7.0 * delta)
	var speed := _pace
	var step_len := speed * delta
	while step_len > 0.0 and _trail.size() > 1:
		var target := _trail[0]
		var to := target - pos
		var d := to.length()
		if d <= step_len:
			pos = target
			step_len -= d
			_trail.remove_at(0)
		else:
			pos += to / d * step_len
			step_len = 0.0
	var dir := pos + Vector3.UP * _lift - npc.global_position
	var on_stairs := absf(dir.y) > 0.25 * Vector2(dir.x, dir.z).length()
	_lift = move_toward(_lift, ceilf((pos.y - 0.04) / STEP) * STEP - pos.y if on_stairs else 0.0, 1.4 * delta)
	npc.global_position = pos + Vector3.UP * _lift
	npc.call("play_locomotion", speed)
	npc.call("steer", dir, delta)


func _to_office() -> void:
	if npc == null:
		return
	var c: Vector3 = story._room_center(OFFICE_FLOOR, OFFICE_ROOM)
	npc.global_position = Vector3(c.x + 0.4, OFFICE_FLOOR * FLOOR_H, c.z + 1.2)
	npc.call("face_direction", Vector3(0, 0, -1))
	npc.call("set_idle_mode", "party")
	_following = false
	_trail.clear()
	_set_npc_visible(true)


func _set_npc_visible(on: bool) -> void:
	npc.visible = on
	if npc.has_method("set_interactable"):
		npc.call("set_interactable", on)


func _brief() -> void:
	var b := brief()
	if b != "":
		story._set_brief(b)


func _creak(at: Vector3) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "creak", at, -10.0, 0.95)


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.8
	return m


func _box(parent: Node3D, at: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = at


func _cyl(parent: Node3D, at: Vector3, r: float, h: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.6
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 8
	mi.mesh = cm
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = at
