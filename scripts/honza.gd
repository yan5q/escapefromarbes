extends Node
class_name Honza

## Honza from the 2nd floor: bare feet, a towel, and somewhere to be. The first night,
## on your way up with the screwdriver, he comes running up the stairs behind you,
## shoves you out of the way, laughs all the way up, and locks himself in the 3rd-floor shower.

const FLOOR_H := 4.8
const MODEL := "res://assets/characters/models/casual.glb"
const LAUGH := preload("res://assets/audio/horror/honza_laugh.ogg")
const SPEED := 7.0
const SHOVE_AT := 1.0
const STAIRWELL := Vector3(13.55, 0.0, 28.2)
## Your 2nd-floor corridor → up the stairs → the shower. y: metres above the 2nd floor.
const WAY: Array[Vector3] = [
	Vector3(6.5, 0.0, 34.1), Vector3(12.6, 0.0, 34.1), Vector3(12.3, 0.0, 31.9), Vector3(12.3, 2.4, 24.6), Vector3(14.8, 2.4, 24.6),
	Vector3(14.8, 4.8, 31.9), Vector3(13.4, 4.8, 34.1), Vector3(5.0, 4.8, 34.1), Vector3(5.0, 4.8, 26.26), Vector3(1.8, 4.8, 26.26),
]

static var _water_wav: AudioStreamWAV

var story: Node
var npc: Node3D
var _next := 0        # 0: not yet
var _step_t := 0.0
var _shoved := false
var _mouth: AudioStreamPlayer3D
var _shower_door: Door


func _process(delta: float) -> void:
	var p: Node3D = story._player
	if p == null:
		return
	if _next > 0:
		_run_tick(delta, p)
	elif npc == null and story.phase == story.Phase.HAS_SCREWDRIVER and not bool(story._side.get("honza", false)) \
			and not story._player_locked and _on_first_flight(p.global_position):
		start()


func _on_first_flight(at: Vector3) -> bool:
	var up := at.y - 2.0 * FLOOR_H
	return up > 0.5 and up < 2.6 and at.x > 11.0 and at.x < 16.2 and at.z > 23.9 and at.z < 31.5


func start() -> void:
	story._side["honza"] = true
	npc = story._spawn_npc("honza", 2, "main_corridor", MODEL, 1.82, "Honza", Vector3.ZERO)
	npc.set_interactable(false)
	npc.global_position = _point(0)
	_next = 1
	if _water_wav == null:
		_water_wav = _make_water()
	_mouth = AudioStreamPlayer3D.new()
	_mouth.bus = "SFX"
	_mouth.unit_size = 12.0
	_mouth.max_distance = 60.0
	_mouth.max_db = 6.0
	_mouth.volume_db = 6.0
	npc.add_child(_mouth)
	_mouth.position.y = 1.6


func _point(i: int) -> Vector3:
	return WAY[i] + Vector3.UP * 2.0 * FLOOR_H


func _run_tick(delta: float, p: Node3D) -> void:
	var before := npc.global_position
	var left := SPEED * delta
	while left > 0.0 and _next < WAY.size():
		var to := _point(_next) - npc.global_position
		if to.length() <= left:
			left -= to.length()
			npc.global_position = _point(_next)
			_next += 1
		else:
			npc.global_position += to.normalized() * left
			left = 0.0
	npc.play_locomotion(SPEED)
	var dir := npc.global_position - before
	if Vector2(dir.x, dir.z).length() > 0.001:
		npc.rotation.y = lerp_angle(npc.rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-12.0 * delta))
	var was := int(_step_t)
	_step_t += delta * 4.6
	if int(_step_t) != was:      # bare feet: a slap, not a step
		_play("step", npc.global_position, 4.0, 1.45)
	_open_way(dir)
	if not _shoved and npc.global_position.distance_to(p.global_position) < SHOVE_AT:
		_shove(p, dir)
	if _next >= WAY.size():
		_into_shower()


## Any shut door on the way: he does not slow down for it.
func _open_way(dir: Vector3) -> void:
	var from := npc.global_position + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 2.4)
	q.exclude = [story._player.get_rid()]
	var n: Node = story._player.get_world_3d().direct_space_state.intersect_ray(q).get("collider")
	while n and not n is Door:
		n = n.get_parent()
	if n:
		if _next == WAY.size() - 1:
			_shower_door = n
		if not (n as Door).is_open():
			(n as Door).force_open()


func _shove(p: CharacterBody3D, dir: Vector3) -> void:
	_shoved = true
	var ahead := Vector3(dir.x, 0.0, dir.z).normalized()
	var side := p.global_position - STAIRWELL      # to the outer wall, never over the open side
	side.y = 0.0
	side -= ahead * side.dot(ahead)
	if side.length() < 0.05:
		side = ahead.cross(Vector3.UP)
	side = side.normalized()
	_play("thud", p.global_position + Vector3.UP, 6.0, 0.9)
	_play("cloth", p.global_position + Vector3.UP, 4.0, 1.0)
	_mouth.stream = LAUGH      # all the way up the stairs
	_mouth.play()
	story._toast("HAHAHA! out of the way! hot water!")
	p.add_trauma(0.75)
	p.set_view_roll(9.0 if side.dot(p.global_basis.x) < 0.0 else -9.0, 0.12)
	story._set_player_locked(true)
	# Into the wall, never through it.
	for i in 14:
		p.velocity = side * 3.4
		p.move_and_slide()
		await get_tree().physics_frame
	p.velocity = Vector3.ZERO
	# Your eyes go after him up the stairs; he does not even slow down.
	p.clear_view_roll(0.4)
	for i in 4:
		p.look_toward(npc.global_position + (npc.global_basis.z * SPEED * 0.2) + Vector3.UP * 1.3, 0.22)
		await get_tree().create_timer(0.2).timeout
	story._set_player_locked(false)
	await get_tree().create_timer(3.2).timeout
	story._toast("...honza. barefoot. of course.")


## The door slams, the water runs, he is still laughing in there.
func _into_shower() -> void:
	_next = 0
	var at := npc.global_position + Vector3.UP * 1.6
	npc.visible = false
	npc.process_mode = Node.PROCESS_MODE_DISABLED
	if _shower_door:
		_shower_door.force_close(true, "OCCUPIED! HAHAHA!")
		_play("door_close", at, 8.0, 1.0)
	for s in [[LAUGH, 0.0], [_water_wav, -6.0]]:
		var a := AudioStreamPlayer3D.new()
		a.stream = s[0]
		a.volume_db = s[1]
		a.bus = "SFX"
		a.unit_size = 3.0
		a.max_distance = 16.0
		a.attenuation_filter_cutoff_hz = 1800.0      # through a door
		add_child(a)
		a.global_position = at
		a.play()


func _play(set_name: String, at: Vector3, db: float, pitch: float) -> void:
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", set_name, at, db, pitch)


static func _make_water() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rate := 16000
	var n := rate * 3
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	for i in n:
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.45
		data.encode_s16(i * 2, int(low * 0.5 * 32767.0))
	var out := _wav(data, rate)
	out.loop_mode = AudioStreamWAV.LOOP_FORWARD
	out.loop_end = n
	return out


static func _wav(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = rate
	out.data = data
	return out
