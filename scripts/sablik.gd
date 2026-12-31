extends Node
class_name Sablik

## Sablík, in the school at night: taller than you, yellow trousers, a blue jacket, a
## cigarette, and he never stops talking, so you hear him before you see him.
## He can't be hurt, only waited out. Two brains, kept apart: the director (_process,
## _enter, _near) knows where you are and only ever gives him a rough area; he acts on
## what he sees (_sees) and hears (_hears). The rules, always the same: he never
## goes into a room off the corridor, never opens a cupboard he didn't see you get
## into (he does stop and listen at them), every now and then he has to stop and light another,
## crouching is silent, and after a while he goes away. Close to him the smoke gets in
## your eyes and throat. Caught: he walks you out to the courtyard, talking.

enum { AWAY, PATROL, INVESTIGATE, CHASE, SEARCH, LIGHT_UP, RETREAT }

const HEIGHT := 2.2
const SPEED := {AWAY: 0.0, PATROL: 1.5, INVESTIGATE: 2.1, CHASE: 2.75, SEARCH: 1.7, LIGHT_UP: 0.0, RETREAT: 2.2}      # you: walk 2.4, sprint 3.6
const FIRST := 6.0                       # seconds from IT's no to his first round
const BREAK := Vector2(60.0, 120.0)
const LOSES_YOU := 5.0
const SEARCHES := Vector2(15.0, 25.0)
const PATROLS := 60.0
const CIGARETTE := 16.0                  # seconds of running one lasts
const LIGHTS_UP := 3.5
const SIGHT := 20.0
const CATCH := 1.15
const SMOKE_FROM := 9.0                  # metres: it stings from here, at its worst from 2.5
const OUTSIDE := Vector3(28.6, 0.0, -14.2)      # in the court, below the back door's steps
const VOICE := preload("res://scripts/game_audio.gd")
## Placeholders until the real lines come: one string, one breath.
const LINES: Array[String] = [
	"active students. that's what we need. active. students.",
	"are you active? you look active. are you a student? it doesn't matter.",
	"an active student is never late, because an active student never leaves.",
	"i said to them, activity. and they said, what activity. and i said, exactly.",
	"we had a meeting about the meeting. very active. forty people. thirty-nine chairs.",
	"you know what a school is? a school is a corridor with students in it. active ones.",
	"no, no, no, wait, i'm not finished. i'm never finished. where was i. students.",
	"one more cigarette and then the point. there is a point. it's an active point.",
	"don't run. well, run. running is an activity.",
	"sign here. sign anywhere. it's a list. it's a list of active students.",
]

var story: Node
var npc: Node3D
var state := AWAY
var _break := FIRST
var _t := 0.0                # seconds in this state
var _for := 0.0              # how long a search lasts, rolled each time
var _lost := 0.0
var _smoked := 0.0
var _stand := 0.0
var _met := false            # his entrance is over
var _know := Vector3.ZERO    # where he last saw or heard you
var _path := PackedVector3Array()
var _repath := 0.0
var _step_t := 0.0
var _busy := false
var _hint_t := 0.0
var _frame: Transform3D
var _ways := AStar3D.new()
var _ids := {}
var _mouth: AudioStreamPlayer3D
var _cig: Node3D
var _syllable := 0.0
var _line := ""
var _said := 0.0
var _words: Label
var _smoke := 0.0            # in your eyes, 0..1
var _cough := 0.0
var _throat: AudioStreamPlayer
var _pace := 0.0
var _pause := 0.0            # stands and looks about
var _face_to := Vector3.INF  # at what, if anything
var _heading := Vector3.ZERO # which way you were going when he last saw you
var _been := {}              # way point -> when he was last there
var _pull_t := 0.0
var _checks: Array[Node3D] = []      # cupboards to listen at in this search
var _cup: Node3D             # the one you are in
var _cup_seen := false
var _cup_t := 0.0
var _cup_light := false
var _cup_e := true           # E was down a frame ago
var _slats: Control


func setup(school: Transform3D) -> void:
	_frame = school
	_build_ways()
	npc = preload("res://scripts/npc_silhouette.gd").new()
	npc.name = "NPC_sablik"
	story._level.add_child(npc)
	npc.setup("sablik", "res://assets/characters/models/casual.glb", HEIGHT)
	npc.set_interactable(false)
	npc.set("_greeted", true)      # he doesn't wave
	_mouth = AudioStreamPlayer3D.new()
	_mouth.stream = VOICE._make_blip(VOICE.VOICES["Sablík"])
	_mouth.bus = "SFX"
	_mouth.unit_size = 5.0
	_mouth.max_distance = 45.0
	npc.add_child(_mouth)
	_mouth.position.y = HEIGHT * 0.88
	_build_cigarette()
	_throat = AudioStreamPlayer.new()
	_throat.stream = VOICE.cough()
	_throat.bus = "SFX"
	add_child(_throat)
	var layer := CanvasLayer.new()
	layer.layer = 17
	add_child(layer)
	_build_slats(layer)
	_words = PixelUI.label("", 2, Color(0.95, 0.85, 0.4))
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_words.offset_top = -190
	_words.offset_bottom = -150
	layer.add_child(_words)
	_away(FIRST)


## A cigarette with a glowing end that lights his face, and smoke that hangs where he was.
func _build_cigarette() -> void:
	_cig = Node3D.new()
	npc.add_child(_cig)
	ItemModels.segment(_cig, Vector3.ZERO, Vector3(0.02, -0.01, 0.1), 0.008, 0.008, ItemModels.mat("cig", Color(0.85, 0.83, 0.78), false))
	var tip := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.011
	ball.height = 0.022
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.42, 0.1)
	ball.material = glow
	tip.mesh = ball
	tip.position = Vector3(0.02, -0.01, 0.105)
	tip.layers = 31
	_cig.add_child(tip)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.5, 0.2)
	lamp.light_energy = 0.25
	lamp.omni_range = 1.3
	lamp.position = Vector3(0.02, 0.0, 0.2)
	_cig.add_child(lamp)
	SchoolInside._plume(_cig, Vector3(0.02, 0.0, 0.11), 28, 6.0, 0.34, Color(0.17, 0.17, 0.18), false)
	((_cig.get_child(-1) as GPUParticles3D).process_material as ParticleProcessMaterial).emission_box_extents = Vector3.ONE * 0.02


# --- Where he can walk -------------------------------------------------------------

func _point(at: Vector3) -> int:
	var key := Vector3i((at * 10.0).round())
	if not _ids.has(key):
		_ids[key] = _ids.size()
		_ways.add_point(_ids[key], _frame * at)
	return _ids[key]


## Joins the corners with points every metre or so.
func _way(corners: Array) -> void:
	for i in corners.size() - 1:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[i + 1]
		var n := maxi(1, ceili(a.distance_to(b)))
		for j in n:
			_ways.connect_points(_point(a.lerp(b, float(j) / n)), _point(a.lerp(b, float(j + 1) / n)))


## Down the middle of every corridor and flight, in the school's frame.
func _build_ways() -> void:
	var bend := SchoolHall._bend()
	var back := SchoolInside.CORRIDOR.get_center().x
	for k in SchoolHall.FLOORS + 1:
		var f := SchoolHall.BASE + SchoolHall.STOREY * k
		var mouth := Vector3(SchoolHall.LEFT.get_center().x, f, -13.4)
		_way([mouth, bend * Vector3(1.45, f, -2.0), bend * Vector3(1.45, f, 1.5 - SchoolHall.FAR)])
		if k == SchoolHall.FLOORS:      # the fourth floor's lobby
			_way([Vector3(15.4, f, -11.5), mouth])
			continue
		var hall := Vector3(12.8, f, -7.6)
		var foot := Vector3(12.5, f, -11.2)
		_way([hall, foot])
		_way([hall, Vector3(mouth.x, f, -9.0), mouth])
		_way([hall, Vector3(15.4, f, -6.8), Vector3(17.6, f, -6.6), Vector3(back, f, -6.6), Vector3(SchoolHall._ahead(k).end.x - 1.8, f, -6.6)])
		if k == 0:
			_way([Vector3(back, f, -6.6), Vector3(back, f, -11.8)])
		var h := SchoolHall.STOREY / 3.0
		if k < SchoolHall.FLOORS - 1:
			_way([foot, Vector3(10.4, f, -11.7), Vector3(9.3, f, -11.7), Vector3(6.3, f + h, -11.7), Vector3(5.1, f + h, -11.7), Vector3(5.1, f + h, -10.5),
				Vector3(5.1, f + h * 2.0, -7.5), Vector3(5.1, f + h * 2.0, -6.25), Vector3(6.3, f + h * 2.0, -6.25), Vector3(9.3, f + h * 3.0, -6.25), Vector3(10.6, f + h * 3.0, -6.25), Vector3(12.8, f + h * 3.0, -7.6)])
		else:
			h = SchoolHall.STOREY * 0.5
			_way([Vector3(mouth.x, f, -9.0), Vector3(16.9, f, -9.6), Vector3(21.4, f + h, -9.6), Vector3(22.2, f + h, -9.6), Vector3(22.2, f + h, -11.5),
				Vector3(21.4, f + h, -11.5), Vector3(16.9, f + h * 2.0, -11.5), Vector3(15.4, f + h * 2.0, -11.5)])


func _route(from: Vector3, to: Vector3) -> PackedVector3Array:
	return _ways.get_point_path(_ways.get_closest_point(from), _ways.get_closest_point(to))


# --- The director ------------------------------------------------------------------

func _process(delta: float) -> void:
	var p: CharacterBody3D = story._player
	if p == null:
		return
	_choke(delta)
	if _busy:
		return
	if _cup:
		_in_cupboard(delta)
	var inside := SchoolInside.contains(p.global_position)
	if not story._school_errand() or not inside:
		if state != AWAY:
			_away(FIRST)
		return
	if not bool(story._side.get("it_asked", false)):      # the first way up is yours: only a hint of him
		_hint_t += delta
		if _hint_t > 14.0 and _hint_t - delta <= 14.0:
			story._toast("cigarette smoke. in a school. ...is somebody talking up there?")
		return
	var held: bool = (story._player_locked and _cup == null) or story._scene_lock or HandGame.running(story)
	if state == AWAY:
		if not held:
			_break -= delta
			if _break <= 0.0 and not _enter():
				_break = 2.0
		return
	_talk(delta)
	if held:      # never while your hands are full
		npc.play_locomotion(0.0)
		return
	_t += delta
	_sense(delta)
	_think(delta)
	_walk(delta)
	if state == CHASE and _cup == null and _stand <= 0.0 and npc.global_position.distance_to(p.global_position) < CATCH and not SchoolInside.in_room(p.global_position):
		_caught()


func _go(next: int) -> void:
	state = next
	_t = 0.0
	_pause = 0.0
	_repath = 0.0
	_path.clear()


func _away(pause: float) -> void:
	_go(AWAY)
	_break = pause
	npc.visible = false
	_cig.visible = false
	_words.text = ""


## He comes from somewhere you can't see, never from between you and where you have to go.
func _enter() -> bool:
	var at: Vector3 = story._player.global_position
	var ahead := _route(at, _goal())
	var spots: Array[Vector3] = []
	for id in _ways.get_point_ids():
		var q := _ways.get_point_position(id)
		if not ahead.has(q) and _hidden(q):
			var far := _length(_route(at, q))
			if far > 16.0 and far < 40.0 and q.distance_to(at) > 7.0:      # not right under your feet either
				spots.append(q)
	if spots.is_empty():
		return false
	npc.global_position = spots.pick_random()
	npc.visible = true
	_cig.visible = true
	_smoked = 0.0
	_go(PATROL)
	return true


## Where Petr's switch sends you next.
func _goal() -> Vector3:
	var k := 0
	if story._has_switch():
		return _frame * Vector3(12.8, SchoolHall.BASE, -7.6)
	if bool(story._side.get("servers_burnt", false)):
		k = SchoolInside.IT
	return _frame * (SchoolHall._bend() * Vector3(1.45, SchoolHall.BASE + SchoolHall.STOREY * k, SchoolHall.bay(SchoolInside.room_bay(k))))


static func _length(way: PackedVector3Array) -> float:
	var out := 0.0
	for i in way.size() - 1:
		out += way[i].distance_to(way[i + 1])
	return out


func _clear(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [story._player.get_rid()]
	return story._player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _hidden(at: Vector3) -> bool:
	var eye: Vector3 = story._player.camera.global_position
	return not _clear(eye, at + Vector3.UP * 1.0) and not _clear(eye, at + Vector3.UP * HEIGHT * 0.95)


## A spot to walk to, some way off `at`.
func _near(at: Vector3, least: float, most: float) -> Vector3:
	var spots: Array[Vector3] = []
	for id in _ways.get_point_ids():
		var q := _ways.get_point_position(id)
		if q.distance_to(at) > least and q.distance_to(at) < most:
			spots.append(q)
	return spots.pick_random() if not spots.is_empty() else npc.global_position


# --- Him ---------------------------------------------------------------------------

func _sees() -> bool:
	var p: CharacterBody3D = story._player
	var to := p.global_position - npc.global_position
	var far := to.length()
	if _cup or SchoolInside.in_room(p.global_position) or far > SIGHT * (0.5 if p.get("_is_crouching") else 1.0):
		return false
	to.y = 0.0
	if far > 2.5 and to.normalized().dot(npc.global_basis.z.normalized()) < 0.35:
		return false
	return _clear(npc.global_position + Vector3.UP * HEIGHT * 0.9, p.camera.global_position)


## Running carries, walking hardly, crouching not at all; less through a floor, and
## less under the fire alarm.
func _hears() -> bool:
	var p: CharacterBody3D = story._player
	var pace := Vector2(p.velocity.x, p.velocity.z).length()
	var carries := 0.0 if _cup or p.get("_is_crouching") or pace < 1.0 else (15.0 if pace > 3.0 else 5.0)
	if absf(p.global_position.y - npc.global_position.y) > 2.5:
		carries *= 0.5
	if bool(story._side.get("servers_burnt", false)):
		carries *= 0.6
	return not SchoolInside.in_room(p.global_position) and p.global_position.distance_to(npc.global_position) < carries


func _sense(delta: float) -> void:
	if state == LIGHT_UP:
		return
	if state == RETREAT and npc.global_position.distance_to(story._player.global_position) > 4.0:      # done with you
		return
	var seen := _sees()
	var heard := _hears()
	if seen or heard:
		_know = story._player.global_position
	if seen:
		_heading = story._player.velocity
	elif state == CHASE and _lost < 1.2 and _cup == null:      # round the corner after you, not to where you were
		_know += _heading * delta
	_lost = 0.0 if seen else _lost + delta
	if state == CHASE:
		return
	if seen:
		_go(CHASE)
		if not _met:
			_entrance()
	elif heard and state != INVESTIGATE:
		_go(INVESTIGATE)


## The first time he sees you he only stands there, grinning, and lets you look.
func _entrance() -> void:
	_met = true
	_stand = 1.8
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("scare", -6.0)
	story._player.add_trauma(0.45)
	story._toast("—who is THAT. ...he's seen me.")


func _think(delta: float) -> void:
	match state:
		PATROL:
			if _t > PATROLS:
				_go(RETREAT)
			elif _path.is_empty() and _pause <= 0.0:
				_path = _route(npc.global_position, _round(story._player.global_position, 5.0, 24.0))
		INVESTIGATE:
			_head_for(_know, delta)
			if _path.is_empty():
				_search()
		CHASE:
			_smoked += delta
			if _cup and _cup_seen:      # he watched you climb in
				_know = _cup.global_transform * Vector3(0, 0, 1.0)
				_lost = 0.0
				if npc.global_position.distance_to(_know) < 1.3:
					leave_cupboard()
					_caught()
					return
			_head_for(_know, delta)
			if _lost > LOSES_YOU:
				_search()
			elif _smoked > CIGARETTE:
				_smoked = 0.0
				_go(LIGHT_UP)
				_sound("switch", 2.0, 1.6)
		LIGHT_UP:
			if _t > LIGHTS_UP:
				_lost = 0.0
				_go(CHASE)
		SEARCH:
			if _t > _for:
				_go(RETREAT)
			elif _path.is_empty() and _pause <= 0.0:
				_look_next()
		RETREAT:
			if _path.is_empty() and _t < 40.0:
				_path = _route(npc.global_position, _near(story._player.global_position, 18.0, 60.0))
			if _hidden(npc.global_position) and _length(_route(npc.global_position, story._player.global_position)) > 14.0:
				_away(randf_range(BREAK.x, BREAK.y))


## A search starts the way you were running, then the cupboards round there, then anywhere near.
func _search() -> void:
	_go(SEARCH)
	_for = randf_range(SEARCHES.x, SEARCHES.y)
	_checks.assign(get_tree().get_nodes_in_group("cupboards").filter(func (c: Node3D) -> bool:
		return absf(c.global_position.y - _know.y) < 1.0 and c.global_position.distance_to(_know) < 14.0))
	_checks.sort_custom(func (a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(_know) < b.global_position.distance_to(_know))
	if _heading.length() > 1.0:
		_path = _route(npc.global_position, _know + _heading.normalized() * 6.0)


func _look_next() -> void:
	if _checks.is_empty():
		_path = _route(npc.global_position, _round(_know, 4.0, 14.0))
		return
	var cupboard: Node3D = _checks[0]
	if npc.global_position.distance_to(cupboard.global_position) > 1.9:
		var front := cupboard.global_transform * Vector3(0, 0, 1.0)
		_path = _route(npc.global_position, front)
		_path.append(front)
		return
	_checks.pop_front()
	_pause = 2.4
	_face_to = cupboard.global_position
	_sound("thud", 2.0, 1.25)      # a knuckle on the door


## Where to go next on his round: somewhere he hasn't been for a while, and
## rather onwards than back the way he came.
func _round(at: Vector3, least: float, most: float) -> Vector3:
	var best := npc.global_position
	var score := -INF
	for i in 14:
		var q := _near(at, least, most)
		var way := _route(npc.global_position, q)
		var fresh := minf(_t_now() - float(_been.get(_ways.get_closest_point(q), -90.0)), 90.0) / 90.0
		var onwards := 0.0
		if way.size() > 2:
			onwards = (way[2] - npc.global_position).normalized().dot(npc.global_basis.z.normalized())
		var mark := fresh + 0.45 * onwards + randf() * 0.3 - maxf(_length(way) - 30.0, 0.0) * 0.03
		if mark > score:
			score = mark
			best = q
	return best


static func _t_now() -> float:
	return Time.get_ticks_msec() * 0.001 * Engine.time_scale


func _head_for(at: Vector3, delta: float) -> void:
	_repath -= delta
	if _repath > 0.0:
		return
	_repath = 0.3
	_path = _route(npc.global_position, at)
	# Not back to the point he has just passed.
	if _path.size() > 1 and npc.global_position.distance_to(_path[1]) < _path[0].distance_to(_path[1]):
		_path.remove_at(0)
	# On your level with nothing in between: straight at you.
	var me := npc.global_position
	if _lost <= 0.0 and me.distance_to(at) < 5.0 and absf(me.y - at.y) < 0.4 and _clear(me + Vector3.UP * 0.5, at + Vector3.UP * 0.5):
		_path = PackedVector3Array([Vector3(at.x, me.y, at.z)])


func _walk(delta: float) -> void:
	_stand -= delta
	_pause -= delta
	if _stand > 0.0 or state == LIGHT_UP:
		_pace = 0.0
		npc.play_locomotion(0.0)
		npc.steer(story._player.global_position - npc.global_position, delta)
		return
	if _pause > 0.0:      # looks at something, or left and right
		_pace = 0.0
		npc.play_locomotion(0.0)
		if _face_to != Vector3.INF:
			npc.steer(_face_to - npc.global_position, delta)
		else:
			npc.rotation.y += cos(_pause * 3.4) * 1.5 * delta
		return
	_face_to = Vector3.INF
	_pull_t -= delta
	if _pull_t <= 0.0:
		_pull_t = 0.12
		_pull()
	_pace = move_toward(_pace, SPEED[state], 3.5 * delta)
	var before := npc.global_position
	var left := _pace * delta
	var walking := not _path.is_empty()
	while left > 0.0 and not _path.is_empty():
		var to := _path[0] - npc.global_position
		if to.length() <= left:
			left -= to.length()
			npc.global_position = _path[0]
			_been[_ways.get_closest_point(_path[0])] = _t_now()
			_path.remove_at(0)
		else:
			npc.global_position += to.normalized() * left
			left = 0.0
	if walking and _path.is_empty() and state in [PATROL, SEARCH]:
		_pause = randf_range(0.7, 1.9)
	var gone := npc.global_position - before
	npc.play_locomotion(_pace if gone.length() > 0.0001 else 0.0)
	npc.steer(gone, delta)
	_step_t += gone.length()
	if _step_t > 0.95:
		_step_t = 0.0
		_sound("step", 5.0, 0.72)


## Cuts the corners: straight to the farthest point ahead he could walk to in a line.
func _pull() -> void:
	for i in range(mini(9, _path.size() - 1), 0, -1):
		if _walkable(npc.global_position, _path[i]):
			_path = _path.slice(i)
			return


func _walkable(a: Vector3, b: Vector3) -> bool:
	if absf(a.y - b.y) > 0.05:
		return false
	var side := (b - a).cross(Vector3.UP).normalized() * 0.34
	for s in [-1.0, 0.0, 1.0]:
		for y in [0.45, 0.95, 1.5]:
			if not _clear(a + side * s + Vector3.UP * y, b + side * s + Vector3.UP * y):
				return false
	var n := ceili(a.distance_to(b) / 0.7)
	for i in n:      # and a floor all the way
		var at := a.lerp(b, float(i) / n)
		if _clear(at + Vector3.UP * 0.3, at + Vector3.DOWN * 0.4):
			return false
	return true


# --- Hiding ------------------------------------------------------------------------

## Into a cupboard, and look out through the slits. If he saw you get in, it's no good.
func hide_in(cupboard: Node3D) -> void:
	if _cup or _busy or story._player_locked or story._scene_lock or _cup_t > 0.0:
		return
	var p: CharacterBody3D = story._player
	_cup = cupboard
	_cup_t = 0.0
	_cup_e = true
	_cup_seen = state == CHASE and _lost < 0.8
	story._set_player_locked(true)
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	p.global_position = cupboard.global_transform * Vector3(0, 0.05, 0.3)
	p.rotation.y = cupboard.global_rotation.y + PI
	_cup_light = p.flashlight.visible
	p.flashlight.visible = false
	(cupboard.get_node("Steel") as Node3D).visible = false      # you're inside it
	_slats.visible = true
	_creak()
	if _cup_seen:
		story._toast("...he saw me. he SAW me.")
	else:
		story._toast("don't breathe. [E] to get out.")


func _in_cupboard(delta: float) -> void:
	var p: CharacterBody3D = story._player
	_cup_t += delta
	var out := _cup.global_rotation.y + PI
	p.rotation.y = out + clampf(angle_difference(out, p.rotation.y), -0.7, 0.7)
	var e := Input.is_action_pressed("interact")
	if e and not _cup_e and _cup_t > 0.4 and not story._scene_lock:
		leave_cupboard()
	_cup_e = e


func leave_cupboard() -> void:
	var p: CharacterBody3D = story._player
	p.global_position = _cup.global_transform * Vector3(0, 0.05, 1.0)
	p.set_physics_process(true)
	p.flashlight.visible = _cup_light
	(_cup.get_node("Steel") as Node3D).visible = true
	_slats.visible = false
	_cup = null
	story._set_player_locked(false)
	_creak()
	# The same E would put you straight back in.
	_cup_t = 1.0
	get_tree().create_timer(0.3).timeout.connect(func () -> void: _cup_t = 0.0)


func _creak() -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "creak", story._player.global_position, -2.0, 1.3)


## Dark, with six slits to see through.
func _build_slats(layer: CanvasLayer) -> void:
	_slats = Control.new()
	_slats.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slats.visible = false
	layer.add_child(_slats)
	var edges := [0.0, 0.2, 0.28, 0.33, 0.41, 0.46, 0.54, 0.59, 0.67, 0.72, 0.8, 1.0]      # dark, slit, dark, slit...
	for i in range(0, edges.size() - 1, 2):
		_shade(0.0, 1.0, edges[i], edges[i + 1])
	_shade(0.0, 0.14, 0.0, 1.0)
	_shade(0.86, 1.0, 0.0, 1.0)


func _shade(x0: float, x1: float, y0: float, y1: float) -> void:
	var r := ColorRect.new()
	r.color = Color(0.012, 0.014, 0.014)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_left = x0
	r.anchor_right = x1
	r.anchor_top = y0
	r.anchor_bottom = y1
	_slats.add_child(r)


func _sound(set_name: String, db: float, pitch: float) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", set_name, npc.global_position, db, pitch)


## On and on: a syllable, a syllable, no full stops. The words show once he is close.
func _talk(delta: float) -> void:
	var head: Vector3 = npc.head_position()
	var fwd := npc.global_basis.z.normalized()
	_cig.global_position = head + fwd * 0.14 - Vector3.UP * 0.165
	_said -= delta
	if _said <= 0.0:
		var last := _line
		while _line == last:
			_line = LINES.pick_random()
		_said = _line.length() * 0.065
	_syllable -= delta
	if _syllable <= 0.0:
		_syllable = randf_range(0.09, 0.19)
		_mouth.pitch_scale = randf_range(0.85, 1.15)
		_mouth.volume_db = -4.0 if absf(story._player.global_position.y - npc.global_position.y) > 2.5 else 4.0
		_mouth.play()
	var far: float = npc.global_position.distance_to(story._player.global_position)
	_words.text = _line
	_words.modulate.a = clampf((13.0 - far) / 5.0, 0.0, 1.0)


## His smoke: the picture swims and doubles, and you cough, worse the closer he is.
func _choke(delta: float) -> void:
	var p: CharacterBody3D = story._player
	var near := 0.0
	if state != AWAY and not SchoolInside.in_room(p.global_position) and absf(p.global_position.y - npc.global_position.y) < 2.5:
		near = clampf(remap(p.global_position.distance_to(npc.global_position), SMOKE_FROM, 2.5, 0.0, 1.0), 0.0, 1.0)
	if near <= 0.0 and _smoke <= 0.0:
		return
	_smoke = move_toward(_smoke, near, delta * (0.8 if near > _smoke else 0.35))      # and it takes a while to clear
	var tape: ShaderMaterial = story._tape()
	if tape:
		tape.set_shader_parameter("smoke", _smoke)
	_cough -= delta
	if _smoke < 0.2 or _cough > 0.0 or _cup:      # in there you hold it
		return
	_cough = lerpf(5.5, 2.2, _smoke) * randf_range(0.8, 1.2)
	_throat.volume_db = lerpf(-10.0, 0.0, _smoke)
	_throat.pitch_scale = randf_range(0.92, 1.08)
	_throat.play()
	for i in 3:      # each bark jerks your head
		p.add_trauma(0.12 + 0.2 * _smoke)
		await get_tree().create_timer(0.27).timeout


## A hand on your shoulder. He walks you out, and he talks the whole way.
func _caught() -> void:
	_busy = true
	var p: CharacterBody3D = story._player
	story._set_player_locked(true)
	npc.play_locomotion(0.0)
	npc.face_toward(p.global_position)
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("scare", 0.0)
	p.add_trauma(0.7)
	var face: Vector3 = npc.head_position()
	p.look_toward(face, 0.15, atan2(face.y - p.camera.global_position.y, 1.0))
	p.zoom_to(face, 0.35, 0.5)
	var t := 0.0
	while t < 2.6:
		await get_tree().process_frame
		var d := get_process_delta_time()
		t += d
		_talk(d)
	p.focus_release()
	story._flash_hit_dim(Color(0.0, 0.0, 0.0, 1.0), 1.6)
	p.global_position = _frame * (OUTSIDE + Vector3.UP * (SchoolCourt.LEVEL + 0.05))
	p.velocity = Vector3.ZERO
	_away(BREAK.x)
	story._toast("he walked me out. he talked the whole way. the back door's still open, though.")
	await get_tree().create_timer(1.2).timeout
	story._set_player_locked(false)
	_busy = false
