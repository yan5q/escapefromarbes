extends Node
class_name StoryDirector

## Escape-from-Arbes story state machine. Tags doors, spawns NPCs, runs beats.

enum Phase {
	INTRO,
	IN_OFFICE_WORK,
	READY_TO_SMOKE,
	SMOKING,
	LOCKED_OUT,
	MET_PETR,
	THINKHOME_DONE,
	HAS_SCREWDRIVER,
	MR_T_PRESSURE,
	CONFRONTATION,
	BOSS,
	ENDING,
}

const FLOOR_H := 4.8
const NPC_PETR := "res://assets/characters/models/casual.glb"
const NPC_PATRIK := "res://assets/characters/models/suit.glb"
const NPC_MR_T := "res://assets/characters/models/suit.glb"
const PICKUP_SCRIPT: Script = preload("res://scripts/pickup_item.gd")
const NPC_SCRIPT: Script = preload("res://scripts/npc_silhouette.gd")
const SIT_SCRIPT: Script = preload("res://scripts/sit_spot.gd")
const OFFICE_CUTSCENE_SCRIPT: Script = preload("res://scripts/office_work_cutscene.gd")
const FLOOR_JSON := [
	"res://data/floor0_ground.json",
	"res://data/floor_repeat.json",
	"res://data/floor_repeat.json",
	"res://data/floor_repeat.json",
]

var phase: int = Phase.INTRO
var _level: Node3D
var _player: PlayerController
var _inv: Node
var _dialogue: Node
var _ending: Node

var _office_door: Door
var _main_door: Door
var _petr: Node3D
var _patrik: Node3D
var _mr_t: Node3D

var _office_prompted: bool = false
var _office_handle_broken: bool = false
var _cutter_taken: bool = false
var _smoking: bool = false
var _smoke_left: float = 0.0
var _work_timer: float = 0.0
var _work_started: bool = false
var _office_cutscene: OfficeWorkCutscene
var _office_couch: Node3D
var _thinkhome_hint_done: bool = false
var _patrik_thought_done: bool = false
var _five_am_thought: bool = false
var _mr_t_search_thought: bool = false
var _left_courtyard_brief: bool = false
var _was_in_courtyard_locked: bool = false
var _floor2_petr_hint: bool = false
var _cutter_pickup: Node3D
var _work_type_cd: float = 0.0
var _mr_t_door_toast: bool = false
var _dialogue_queue: Array[Dictionary] = []
var _dialogue_busy: bool = false
var _boss_hits: int = 0
var _boss_mouse_held: bool = false
var _boss_attack_cd: float = 0.0
var _boss_mr_t_hit_cd: float = 0.0
var _boss_player_hp: int = 3
var _boss_phase: int = 1  # 1 stalk, 2 pressure, 3 desperation
var _boss_ai: String = "stalk"  # stalk | windup | lunge | recover | pause
var _boss_ai_timer: float = 0.0
var _boss_lunge_dir: Vector3 = Vector3.ZERO
var _boss_lunge_cd: float = 0.0
var _boss_intro_done: bool = false
var _boss_finishing: bool = false
var _boss_final_window: bool = false
var _boss_taunt_cd: float = 0.0
var _boss_pressure_label: Label
var _hit_dim: ColorRect
var _hit_dim_tween: Tween
var _player_locked: bool = false
var _street_prompt_open: bool = false
var _street_prompt_armed: bool = true
var _rng := RandomNumberGenerator.new()

const BOSS_PLAYER_HIT_RANGE := 2.15
const BOSS_ATTACK_COOLDOWN := 0.65
const BOSS_HITS_NEEDED := 5
const BOSS_MR_T_HIT_RANGE := 1.55
const BOSS_MR_T_HIT_COOLDOWN := 1.75
const BOSS_PLAYER_MAX_HP := 5
const BOSS_SPEED_P1 := 2.6
const BOSS_SPEED_P2 := 3.6
const BOSS_SPEED_P3 := 4.4
const BOSS_LUNGE_SPEED := 11.0
const BOSS_WINDUP_P2 := 0.48
const BOSS_WINDUP_P3 := 0.72
const BOSS_LUNGE_CD_P2 := 2.4
const BOSS_LUNGE_CD_P3 := 1.7

# Room AABBs from JSON: {floor, id, min_x, max_x, min_z, max_z, y}
var _rooms: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("story_director")
	_rng.randomize()
	call_deferred("_boot")


func _boot() -> void:
	var main := get_tree().current_scene
	if main == null:
		return
	_level = main.get_node_or_null("SubViewportContainer/GameViewport/World/Level") as Node3D
	_player = main.get_node_or_null("SubViewportContainer/GameViewport/World/Player") as PlayerController
	_inv = main.get_node_or_null("InventoryHotbar")
	_dialogue = main.get_node_or_null("DialogueBox")
	_ending = main.get_node_or_null("EndingScreen")
	if _dialogue:
		if _dialogue.has_signal("line_finished"):
			_dialogue.line_finished.connect(_on_dialogue_line_finished)
		if _dialogue.has_signal("choice_made"):
			_dialogue.choice_made.connect(_on_choice_made)
	if _level == null or _player == null:
		push_error("StoryDirector: missing level/player")
		return

	_cache_rooms()
	if _is_free_roam():
		_boot_free_roam()
		return

	_tag_story_doors()
	_random_lock_floors()
	_setup_thinkhome_cutter()
	_setup_office_couch()
	_setup_office_cutscene()
	_spawn_npcs()
	_setup_hit_dim()
	# Arrive with keys in hand — they'll stay in the office lock once you sit.
	if _inv:
		_inv.give_item("keys", true, 0)
		_inv.set_bar_visible(true)
	await _wait_for_reveal()
	_toast("alright... back to the office. third floor, christmas lights.")
	_set_brief("go to your office — 3rd floor, christmas lights")
	set_process(true)


func _wait_for_reveal() -> void:
	## The level is prebuilt behind the loading walk: hold the opening
	## toast / objective until the player is actually inside.
	var loading := get_node_or_null("/root/Loading")
	if loading and loading.has_method("is_busy") and loading.call("is_busy"):
		await loading.revealed


func _is_free_roam() -> bool:
	var session := get_node_or_null("/root/GameSession")
	return session != null and bool(session.free_roam)


func _boot_free_roam() -> void:
	## Explore the building with no story, NPCs, or inventory — doors open
	## except the restricted wing on the ground floor.
	_apply_free_roam_doors()
	if _inv != null and _inv.has_method("set_bar_visible"):
		_inv.set_bar_visible(false)
	await _wait_for_reveal()
	_toast("free roam. restricted wing stays locked.")
	_set_brief("explore freely — restricted wing stays locked")
	set_process(false)


func _apply_free_roam_doors() -> void:
	if _level == null:
		return
	var doors: Array[Door] = []
	_collect_doors(_level, doors)
	for d in doors:
		if _is_restricted_wing_door(d):
			d.set_locked_state(true, "restricted wing. locked.")
		else:
			d.set_locked_state(false)


func _is_restricted_wing_door(door: Door) -> bool:
	## Keep the ground-floor restricted corridor / res rooms sealed.
	for room_id in ["restricted_corridor", "restricted_corridor_vert", "res1", "res2", "res3"]:
		if _door_serves_room(door, 0, room_id):
			return true
	return false


func _process(delta: float) -> void:
	if _player == null or phase == Phase.ENDING:
		return
	_update_stairwell_state()
	if _dialogue != null and _dialogue.has_method("is_open") and _dialogue.is_open():
		return

	if _smoking:
		_smoke_left -= delta
		if _smoke_left <= 0.0:
			_finish_smoke()
		return

	if _update_street_exit():
		return

	match phase:
		Phase.INTRO:
			if _player_in_room(3, "room_1") and not _office_prompted:
				_office_prompted = true
				_toast("sit on the couch. finish this ticket.")
				_set_brief("sit on the couch and finish the ticket")
		Phase.IN_OFFICE_WORK:
			_work_timer -= delta
			_work_type_cd -= delta
			if _work_type_cd <= 0.0:
				_work_type_cd = _rng.randf_range(1.8, 3.2)
				if _player.has_method("add_trauma"):
					_player.add_trauma(0.04)
			if _work_timer <= 0.0:
				# Cutscene owns pack-up / stand / _finish_work.
				if _office_cutscene and _office_cutscene.is_playing():
					_office_cutscene.notify_coding_done()
					_work_timer = 1e6
				else:
					_finish_work()
		Phase.READY_TO_SMOKE, Phase.LOCKED_OUT, Phase.MET_PETR, Phase.THINKHOME_DONE:
			_update_search_hints()
		Phase.HAS_SCREWDRIVER:
			# Waiting for player to try the screwdriver upstairs.
			pass
		Phase.MR_T_PRESSURE:
			_update_mr_t_pressure()
		Phase.BOSS:
			_update_boss(delta)


# --- Public hooks -----------------------------------------------------------

func on_sit(sit_id: String, spot: Node, player: Node) -> void:
	if _is_free_roam():
		return
	if sit_id == "office_couch" and phase == Phase.INTRO:
		_start_office_cutscene(spot as Node3D, player as PlayerController)


func _start_office_cutscene(spot: Node3D, player: PlayerController) -> void:
	if _work_started:
		return
	if _office_cutscene == null:
		_setup_office_cutscene()
	if _office_cutscene == null or _office_cutscene.is_playing():
		return
	_set_office_couch_enabled(false)
	var p := player if player else _player
	var s := spot if spot else _office_couch
	_office_cutscene.play(s, p)


func _setup_office_cutscene() -> void:
	if _office_cutscene != null and is_instance_valid(_office_cutscene):
		return
	_office_cutscene = OFFICE_CUTSCENE_SCRIPT.new() as OfficeWorkCutscene
	_office_cutscene.name = "OfficeWorkCutscene"
	add_child(_office_cutscene)
	if not _office_cutscene.coding_requested.is_connected(_begin_office_coding):
		_office_cutscene.coding_requested.connect(_begin_office_coding)
	if not _office_cutscene.finished.is_connected(_on_office_cutscene_finished):
		_office_cutscene.finished.connect(_on_office_cutscene_finished)


func _on_office_cutscene_finished() -> void:
	_finish_work()
	_set_office_couch_enabled(true)


func _set_office_couch_enabled(enabled: bool) -> void:
	if _office_couch == null:
		return
	# SitSpot collision is a child StaticBody3D.
	for c in _office_couch.get_children():
		if c is StaticBody3D:
			(c as StaticBody3D).collision_layer = 1 if enabled else 0
	if _office_couch.has_method("set_interactable"):
		_office_couch.call("set_interactable", enabled)

func on_door_interact(door: Door, _player: Node) -> bool:
	if door == null:
		return false
	if _is_free_roam():
		return false

	# Courtyard / indoor while smoking.
	if _smoking and _is_courtyard_adjacent_door(door):
		_toast("nahhh, i cant go inside with a cig")
		return true

	# Any door that serves the office — seal after handle break.
	if _is_office_door(door):
		_office_door = door
		door.set_story_id("player_office")
		door.add_to_group("office_door")
		return _handle_office_door(door)

	# Main entrance: needs keys at the end.
	if door == _main_door or door.story_id == "main_entrance":
		_main_door = door
		return _handle_main_door(door)

	return false


func is_office_sealed() -> bool:
	return _office_handle_broken


func _is_office_door(door: Door) -> bool:
	if door == null:
		return false
	if door == _office_door or door.story_id == "player_office":
		return true
	if door.is_in_group("office_door"):
		return true
	return _door_serves_room(door, 3, "room_1")


func try_use_item_on_door(door: Door, item_id: String, _player: Node) -> bool:
	if _is_free_roam():
		return false
	if _is_office_door(door) and item_id == "screwdriver" and _office_handle_broken:
		if door.is_screwdriver_lodged():
			return false
		door.lodge_screwdriver()
		_toast("ok... lodged it between the door flights. now kick.")
		_set_brief("kick the office door")
		_on_screwdriver_tried()
		return true

	if _is_office_door(door) and item_id == "keys" and _office_handle_broken:
		_toast("keys are inside, genius. thats the whole problem.")
		return true

	if (door == _main_door or door.story_id == "main_entrance") and item_id == "keys":
		door.set_locked_state(false)
		door.force_open()
		_clear_brief()
		_begin_escape_whiteout(door)
		return true

	return false


func on_door_kicked(door: Door) -> void:
	if _is_free_roam():
		return
	if not _is_office_door(door):
		return
	if _player and door:
		_cinematic_look(_door_world_pos(door))
		if _player.has_method("hitch_flashlight"):
			_player.hitch_flashlight(0.4)
		if _player.has_method("add_trauma"):
			_player.add_trauma(0.4)
	_toast("that was loud as hell...")
	_set_brief("someone heard that...")
	get_tree().create_timer(0.55).timeout.connect(_begin_hallway_confrontation, CONNECT_ONE_SHOT)


func _begin_hallway_confrontation() -> void:
	if phase == Phase.CONFRONTATION or phase == Phase.BOSS or phase == Phase.ENDING:
		return
	_spawn_mr_t_in_hallway()
	if _mr_t and _player:
		_cinematic_look(_mr_t.global_position + Vector3(0.0, 1.0, 0.0))
	get_tree().create_timer(0.35).timeout.connect(
		func (): _start_confrontation(false),
		CONNECT_ONE_SHOT
	)


func on_npc_interact(npc_id: String, npc: Node, _player: Node) -> void:
	if _is_free_roam():
		return
	match npc_id:
		"petr":
			_run_petr_dialogue(npc)
		"patrik":
			_run_patrik_dialogue(npc)
		"mr_t":
			_start_confrontation(true)


func _on_screwdriver_tried() -> void:
	## After you try the office door upstairs — sleepers lock in, Mr. T starts.
	if not _five_am_thought:
		_five_am_thought = true
		get_tree().create_timer(0.9).timeout.connect(
			func (): _toast("shit... almost 5am. Mr. T will start checking if anyone is sleeping here."),
			CONNECT_ONE_SHOT
		)
	_lock_sleeper_doors()
	if phase < Phase.MR_T_PRESSURE:
		phase = Phase.MR_T_PRESSURE
		_set_brief("get downstairs — Mr. T is searching")
	_ensure_mr_t_at_entrance()
	if not _mr_t_search_thought:
		_mr_t_search_thought = true
		get_tree().create_timer(1.6).timeout.connect(
			func (): _toast("shit, Mr. T must be already searching the building"),
			CONNECT_ONE_SHOT
		)


func on_item_picked(item_id: String) -> void:
	if _is_free_roam():
		return
	if item_id == "cutter":
		_cutter_taken = true
		_toast("okay weird... but maybe useful")
		# Keep Patrik objective; cutter is optional for the good ending.
	elif item_id == "keys" and phase == Phase.ENDING:
		_set_brief("main door — use the keys and get out")


# --- Phase helpers ----------------------------------------------------------

func _begin_office_coding() -> void:
	## Mid-cutscene: dialogue + timer while laptop is open on the lap.
	if _work_started or phase != Phase.INTRO:
		return
	phase = Phase.IN_OFFICE_WORK
	_work_started = true
	_work_timer = 12.0
	_work_type_cd = 1.2
	_set_player_locked(true)
	# Canon: leave keys in the office door lock from the inside before sitting.
	if _inv and _inv.has_item("keys"):
		_inv.remove_item("keys")
	if _inv:
		_inv.set_bar_visible(false)
	_toast("keys in the lock. from the inside.")
	_set_brief("finish the ticket")
	_queue_lines([
		{"s": "you", "t": "keys stay in the lock. from the inside. always."},
		{"s": "you", "t": "one more ticket. then a cig. then home."},
		{"s": "you", "t": "the building hums. servers. pipes. something else."},
		{"s": "you", "t": "...it compiles. somehow."},
	])


func _start_work() -> void:
	## Legacy entry — office flow now goes through the FPS cutscene.
	_begin_office_coding()


func _finish_work() -> void:
	if phase != Phase.IN_OFFICE_WORK:
		return
	if _player:
		if _player.has_method("clear_view_roll"):
			_player.clear_view_roll()
		if _player.has_method("punch_fov"):
			_player.punch_fov(6.0)
		if _player.has_method("set_bob_mul"):
			_player.set_bob_mul(1.0)
		if _player.has_method("reset_eye_height"):
			_player.reset_eye_height(0.01)
	_set_player_locked(false)
	phase = Phase.READY_TO_SMOKE
	# Cigs sit in slot 4; hotbar appears when you leave the office.
	if _inv:
		_inv.give_item("cigarettes", true, 3)
		_inv.set_bar_visible(false)
	_toast("need a cigarette. courtyard. now.")
	_set_brief("go smoke in the courtyard — select cigs, then E")
	_work_timer = 0.0
	_set_office_couch_enabled(true)

func _handle_office_door(door: Door) -> bool:
	# After the handle breaks, never reopen without the screwdriver kick path.
	if _office_handle_broken:
		if door.is_screwdriver_lodged():
			return false  # kick path in Door.interact
		# Lodge screwdriver if it's selected (don't eat E before item use).
		if _inv != null and _inv.has_method("get_selected_id"):
			var item_id: String = str(_inv.get_selected_id())
			if item_id == "screwdriver":
				return try_use_item_on_door(door, "screwdriver", null)
			if _inv.has_method("has_item") and bool(_inv.has_item("screwdriver")):
				_toast("select the screwdriver in the hotbar, then E on the door")
				return true
		door.set_locked_state(true, "handle is totally fucked.")
		if phase >= Phase.HAS_SCREWDRIVER:
			_toast("need to lodge the screwdriver and kick it.")
		elif phase >= Phase.THINKHOME_DONE:
			_toast("yeah i really need a screwdriver for this...")
		else:
			_toast("locked. and my keys are inside. perfect.")
		return true

	# Before leaving for a smoke — normal open/close.
	return false


func _handle_main_door(door: Door) -> bool:
	# After the boss: keys unlock escape. Don't swallow the interact before item use.
	if phase == Phase.ENDING:
		if _inv != null and _inv.has_method("get_selected_id"):
			var item_id: String = str(_inv.get_selected_id())
			if item_id == "keys":
				return try_use_item_on_door(door, "keys", _player)
		if _inv != null and _inv.has_method("has_item") and bool(_inv.has_item("keys")):
			_toast("select the keys, then E on the door")
			door.set_locked_state(true, "need the keys for this.")
			return true
		door.set_locked_state(true, "need the keys for this.")
		_toast("need the keys for this.")
		return true
	if phase >= Phase.BOSS:
		return false
	if _inv and _inv.has_item("keys"):
		return false
	if phase < Phase.LOCKED_OUT:
		return false
	door.set_locked_state(true, "need the keys for this.")
	_toast("need the keys for this.")
	return true


func try_use_selected_item(_player: Node) -> bool:
	if _is_free_roam():
		return false
	if _inv == null or not _inv.has_method("get_selected_id"):
		return false
	var item_id: String = str(_inv.get_selected_id())
	if item_id == "cigarettes":
		if phase != Phase.READY_TO_SMOKE or _smoking:
			return false
		if not _in_courtyard():
			return false
		_begin_smoke()
		return true
	return false


func _in_courtyard() -> bool:
	return (
		_player_in_room(0, "courtyard") or _player_in_room(0, "courtyard_west")
		or _player_in_room(0, "courtyard_spur") or _player_in_room(0, "courtyard_link")
	)


func _finish_smoke() -> void:
	if not _smoking:
		return
	_smoking = false
	_smoke_left = 0.0
	if _inv and _inv.has_method("set_cig_ember"):
		_inv.set_cig_ember(false)
	if _player:
		var ground := _player.global_position + (-_player.global_transform.basis.z) * 1.5
		ground.y = _player.global_position.y - 0.3
		_cinematic_look(ground)
		if _player.has_method("set_bob_mul"):
			_player.set_bob_mul(1.0)
		if _player.has_method("set_base_fov"):
			_player.set_base_fov(75.0)
		if _player.has_method("add_trauma"):
			_player.add_trauma(0.25)
	if _inv:
		_inv.remove_item("cigarettes")
	_toast("aight. flick the butt... time to go back.")
	phase = Phase.LOCKED_OUT
	_set_brief("go back to your office")
	get_tree().create_timer(0.8).timeout.connect(
		func (): _toast("...wait. keys are in the office. and the handle is dead. nice."),
		CONNECT_ONE_SHOT
	)


func _update_search_hints() -> void:
	if phase == Phase.READY_TO_SMOKE:
		# Auto-close + break handle once you leave the office footprint.
		if not _office_handle_broken and not _player_in_room(3, "room_1"):
			_break_office_handle()
		if _in_courtyard():
			_set_brief("select cigarettes, then E to smoke")
		return

	if phase == Phase.LOCKED_OUT:
		_update_petr_hunt_hints()

	if phase >= Phase.MET_PETR and not _thinkhome_hint_done and _player_in_room(0, "thinkhome"):
		_thinkhome_hint_done = true
		if phase >= Phase.MET_PETR:
			phase = Phase.THINKHOME_DONE
		_toast("screwdriver? nowhere. but that cardboard cutter is glowing weird as hell...")
		_set_brief("Patrik — floor 2, room 5 — ask for a screwdriver")
		if not _patrik_thought_done:
			_patrik_thought_done = true
			get_tree().create_timer(1.6).timeout.connect(
				func (): _toast("what if Patrik in the big office on 2nd has one... room 5, back there"),
				CONNECT_ONE_SHOT
			)


func _update_petr_hunt_hints() -> void:
	## After the cig: steer the player toward Petr (SablikDoSenatu / room_6b).
	if _in_courtyard():
		_was_in_courtyard_locked = true
		_set_brief("go back inside — your office is locked")
		return
	if _was_in_courtyard_locked and not _left_courtyard_brief:
		_left_courtyard_brief = true
		_set_brief("find someone still in the building")
	if not _floor2_petr_hint and _player_floor() == 2:
		_floor2_petr_hint = true
		_toast("maybe SablikDoSenatu office?")
		_set_brief("SablikDoSenatu — talk to Petr")


func _break_office_handle() -> void:
	if _office_handle_broken:
		return
	_office_handle_broken = true
	var sealed := _seal_office_doors()
	if _inv:
		_inv.set_bar_visible(true)
		_inv.select_slot(3)
	if sealed:
		_toast("kurva... handle just broke. whatever, i fix it later.")
	else:
		# Fallback: still mark sealed + toast so progression isn't softlocked.
		_toast("kurva... handle just broke. whatever, i fix it later.")
	_set_brief("courtyard — select cigs, then E to smoke")
	if _office_door and _player:
		_cinematic_look(_door_world_pos(_office_door))
		var away := _player.global_position - _door_world_pos(_office_door)
		away.y = 0.0
		if away.length_squared() > 0.01:
			_player.global_position += away.normalized() * 0.35
		if _player.has_method("add_trauma"):
			_player.add_trauma(0.35)
		if _player.has_method("punch_fov"):
			_player.punch_fov(-10.0, 0.35)
		if _player.has_method("hitch_flashlight"):
			_player.hitch_flashlight(0.35)


func _seal_office_doors() -> bool:
	## Lock + close every door that opens into floor-3 room_1.
	var floor_node := _get_floor_node(3)
	if floor_node == null:
		return false
	var doors: Array[Door] = []
	_collect_doors(floor_node, doors)
	var sealed := false
	for d in doors:
		if not _door_serves_room(d, 3, "room_1"):
			continue
		d.set_story_id("player_office")
		d.add_to_group("office_door")
		# Force closed even if our open-state drifted.
		d.set_locked_state(true, "handle is totally fucked.")
		d.force_close(true, "handle is totally fucked.")
		_office_door = d
		sealed = true
	return sealed


func _door_world_pos(door: Door) -> Vector3:
	if door != null and door.has_method("get_anchor_position"):
		return door.get_anchor_position()
	return door.global_position if door else Vector3.ZERO


func _door_serves_room(door: Door, floor_i: int, room_id: String) -> bool:
	## True if the door sits on the room's footprint edge (hinge pos, not door root).
	var bounds := _room_bounds(floor_i, room_id)
	if bounds.is_empty():
		return false
	var p := _door_world_pos(door)
	var min_x: float = bounds["min_x"]
	var max_x: float = bounds["max_x"]
	var min_z: float = bounds["min_z"]
	var max_z: float = bounds["max_z"]
	var edge := 1.8
	var in_x := p.x >= min_x - 0.8 and p.x <= max_x + 0.8
	var in_z := p.z >= min_z - 0.8 and p.z <= max_z + 0.8
	var on_west := absf(p.x - min_x) <= edge and in_z
	var on_east := absf(p.x - max_x) <= edge and in_z
	var on_north := absf(p.z - min_z) <= edge and in_x
	var on_south := absf(p.z - max_z) <= edge and in_x
	return on_west or on_east or on_north or on_south


func _room_bounds(floor_i: int, room_id: String) -> Dictionary:
	for r in _rooms:
		if int(r["floor"]) == floor_i and str(r["id"]) == room_id:
			return r
	return {}


func _find_door_for_room(floor_i: int, room_id: String) -> Door:
	var floor_node := _get_floor_node(floor_i)
	if floor_node == null:
		return null
	var candidates: Array[Door] = []
	_collect_doors(floor_node, candidates)
	var best: Door = null
	var best_d := 9999.0
	var center := _room_center(floor_i, room_id)
	for d in candidates:
		if not _door_serves_room(d, floor_i, room_id):
			continue
		var dist := _door_world_pos(d).distance_to(center)
		if dist < best_d:
			best_d = dist
			best = d
	return best


func _is_courtyard_adjacent_door(door: Door) -> bool:
	var c := _room_center(0, "courtyard")
	return _door_world_pos(door).distance_to(c) < 16.0


func _random_lock_floors() -> void:
	for fi in [1, 2]:
		var floor_node := _get_floor_node(fi)
		if floor_node == null:
			continue
		var doors: Array[Door] = []
		_collect_doors(floor_node, doors)
		for d in doors:
			# Never lock stairwell / sleeper rooms / story-critical access.
			if _is_stair_door(d, fi):
				d.set_locked_state(false)
				continue
			if fi == 2 and (_door_serves_room(d, 2, "room_6b") or _door_serves_room(d, 2, "room_5")):
				d.set_locked_state(false)
				continue
			if _rng.randf() < 0.55:
				d.set_locked_state(true, "locked. whatever.")
		# Hard guarantee: Petr + Patrik stay open after the random pass.
		if fi == 2:
			for keep_id in ["room_6b", "room_5"]:
				var keep := _find_door_for_room(2, keep_id)
				if keep:
					keep.set_locked_state(false)
			for d2 in doors:
				if _is_stair_door(d2, 2):
					d2.set_locked_state(false)


func _is_stair_door(door: Door, floor_i: int) -> bool:
	if str(door.name).contains("Stair"):
		return true
	return _door_serves_room(door, floor_i, "staircase_upper")


func _door_near_room(door: Door, floor_i: int, room_id: String) -> bool:
	return _door_serves_room(door, floor_i, room_id)


func _begin_smoke() -> void:
	if _smoking or phase == Phase.SMOKING:
		return
	_smoking = true
	phase = Phase.SMOKING
	_smoke_left = 30.0
	if _player:
		var sky := _player.global_position + Vector3(0.0, 8.0, 2.0)
		_cinematic_look(sky, 0.55, -0.55)
		if _player.has_method("set_bob_mul"):
			_player.set_bob_mul(0.45)
		if _player.has_method("set_base_fov"):
			_player.set_base_fov(70.0)
	if _inv and _inv.has_method("set_cig_ember"):
		_inv.set_cig_ember(true)
	_toast("finally... one quiet cig.")
	_set_brief("finish the cigarette")
	get_tree().create_timer(10.0).timeout.connect(
		func ():
			if _smoking:
				_toast("mm. night courtyard hits different."),
		CONNECT_ONE_SHOT
	)
	get_tree().create_timer(20.0).timeout.connect(
		func ():
			if _smoking:
				_toast("okay last drag..."),
		CONNECT_ONE_SHOT
	)


func _update_mr_t_pressure() -> void:
	_ensure_mr_t_at_entrance()
	if not _mr_t_door_toast:
		_mr_t_door_toast = true
		_toast("someone at the door...")
	if _mr_t and is_instance_valid(_mr_t) and _player and _mr_t.has_method("set_approach_scale"):
		var a := _player.global_position
		var b := _mr_t.global_position
		a.y = 0.0
		b.y = 0.0
		var dist := a.distance_to(b)
		var t := clampf(1.0 - (dist - 4.0) / 16.0, 0.0, 1.0)
		_mr_t.call("set_approach_scale", lerpf(0.55, 1.0, t))
	# Confront when close to Mr. T or the street doors — not the whole entrance hall
	# (that was locking the player the moment they stepped into the room).
	if _player_near_mr_t() or _player_near_main_door():
		_start_confrontation(true)
		return


func _player_near_main_door() -> bool:
	if _player == null:
		return false
	if _main_door == null:
		_main_door = _find_entrance_door()
	if _main_door == null:
		return false
	var a := _player.global_position
	var b := _door_world_pos(_main_door)
	a.y = 0.0
	b.y = 0.0
	return a.distance_to(b) < 2.8


func _start_confrontation(from_below: bool) -> void:
	if phase == Phase.CONFRONTATION or phase == Phase.BOSS or phase == Phase.ENDING:
		return
	phase = Phase.CONFRONTATION
	_set_brief("talk to Mr. T")
	if _mr_t == null or not is_instance_valid(_mr_t):
		if from_below:
			_spawn_mr_t_at_entrance()
		else:
			_spawn_mr_t_in_hallway()
	if _player and _player.has_method("look_release"):
		_player.look_release()
	_set_player_locked(true)
	var lead := "still here. at this hour."
	if from_below:
		lead = "sneaking out... are we?"
	_queue_lines([
		{"s": "Mr. T", "t": lead},
		{"s": "you", "t": "sir — i can explain—"},
	])
	_dialogue_queue.append({"s": "__CHOICE__", "t": ""})


func _ensure_mr_t_at_entrance() -> void:
	if _mr_t != null and is_instance_valid(_mr_t):
		return
	_spawn_mr_t_at_entrance()


func _player_near_mr_t() -> bool:
	if _mr_t == null or not is_instance_valid(_mr_t) or _player == null:
		return false
	var a := _player.global_position
	var b := _mr_t.global_position
	a.y = 0.0
	b.y = 0.0
	return a.distance_to(b) < 4.5


func _spawn_mr_t_at_entrance() -> void:
	if _mr_t != null and is_instance_valid(_mr_t):
		_mr_t.queue_free()
	_mr_t = NPC_SCRIPT.new()
	_mr_t.name = "NPC_mr_t"
	# Just inside the street doors of the entrance hall (not past the door plane).
	var c := _room_center(0, "entrance")
	_mr_t.position = Vector3(c.x, -entrance_drop_y(), c.z + 3.2)
	# entrance floor is sunken; if bounds y is 0, use street drop.
	if absf(_mr_t.position.y) < 0.01:
		_mr_t.position.y = -1.7
	_level.add_child(_mr_t)
	if _mr_t.has_method("setup"):
		_mr_t.call("setup", "mr_t", NPC_MR_T, 1.8, "Mr. T")
	if _mr_t.has_method("set_interactable"):
		_mr_t.call("set_interactable", false)
	if _mr_t.has_method("set_approach_scale"):
		_mr_t.call("set_approach_scale", 0.55)
	if _mr_t.has_method("set_idle_mode"):
		_mr_t.call("set_idle_mode", "stalk")
	if _player and _mr_t.has_method("face_toward"):
		_mr_t.call("face_toward", _player.global_position)


func _spawn_mr_t_in_hallway() -> void:
	## Appear just outside the office door in the floor-3 main corridor.
	if _mr_t != null and is_instance_valid(_mr_t):
		_mr_t.queue_free()
	_mr_t = NPC_SCRIPT.new()
	_mr_t.name = "NPC_mr_t"
	var hinge := Vector3.ZERO
	if _office_door != null:
		hinge = _door_world_pos(_office_door)
	else:
		hinge = _room_center(3, "room_1")
	var hall := _room_center(3, "main_corridor")
	var toward := hall - hinge
	toward.y = 0.0
	if toward.length_squared() < 0.01:
		toward = Vector3(0.0, 0.0, 1.0)
	toward = toward.normalized()
	_mr_t.position = hinge + toward * 2.6
	_mr_t.position.y = 3.0 * FLOOR_H
	_level.add_child(_mr_t)
	if _mr_t.has_method("setup"):
		_mr_t.call("setup", "mr_t", NPC_MR_T, 1.8, "Mr. T")
	if _mr_t.has_method("set_interactable"):
		_mr_t.call("set_interactable", false)
	if _mr_t.has_method("set_idle_mode"):
		_mr_t.call("set_idle_mode", "stalk")
	if _player and _mr_t.has_method("face_toward"):
		_mr_t.call("face_toward", _player.global_position)


func _face_player_toward_mr_t() -> void:
	if _player == null or _mr_t == null or not is_instance_valid(_mr_t):
		return
	if _player.has_method("face_toward"):
		_player.face_toward(_mr_t.global_position)
	else:
		var dir := _mr_t.global_position - _player.global_position
		dir.y = 0.0
		if dir.length_squared() > 0.0001:
			dir = dir.normalized()
			_player.rotation.y = atan2(-dir.x, -dir.z)


func entrance_drop_y() -> float:
	return 1.7


func _update_boss(delta: float) -> void:
	if _boss_finishing or not _boss_intro_done:
		return
	if _dialogue != null and _dialogue.has_method("is_open") and _dialogue.is_open():
		return
	if _mr_t == null or not is_instance_valid(_mr_t) or _player == null:
		return

	_boss_attack_cd = maxf(_boss_attack_cd - delta, 0.0)
	_boss_mr_t_hit_cd = maxf(_boss_mr_t_hit_cd - delta, 0.0)
	_boss_lunge_cd = maxf(_boss_lunge_cd - delta, 0.0)
	_boss_taunt_cd = maxf(_boss_taunt_cd - delta, 0.0)

	_update_boss_ai(delta)
	_update_boss_pressure_ui()

	var can_hit := _player_can_hit_mr_t()
	# Phase 3: finishing blow only during the open window after the big windup.
	if _boss_phase >= 3 and _boss_hits >= 4:
		can_hit = can_hit and _boss_final_window
	_set_crosshair_hit_ready(can_hit)
	_set_crosshair_danger(_boss_ai == "windup" or _boss_ai == "lunge")

	var swing := false
	if Input.is_action_just_pressed("interact"):
		swing = true
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if not _boss_mouse_held:
			swing = true
		_boss_mouse_held = true
	else:
		_boss_mouse_held = false

	if swing:
		_try_boss_player_swing(can_hit)

	# Contact / lunge damage.
	if _boss_mr_t_hit_cd <= 0.0 and _distance_to_mr_t() <= BOSS_MR_T_HIT_RANGE:
		if _boss_ai == "lunge" or _boss_ai == "stalk" or _boss_ai == "recover":
			_boss_take_hit_from_mr_t(_boss_ai == "lunge")


func _try_boss_player_swing(can_hit: bool) -> void:
	if _boss_attack_cd > 0.0:
		return
	if _inv and _inv.has_method("punch_held_swing"):
		_inv.call("punch_held_swing", 1.0 if can_hit else 0.45)
	if _player and _player.has_method("punch_fov"):
		_player.punch_fov(6.0 if can_hit else 3.0, 0.18)
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.18 if can_hit else 0.08)
	# TODO: swing SFX
	if not can_hit:
		return
	_boss_attack_cd = BOSS_ATTACK_COOLDOWN
	_boss_hits += 1
	if _player and _player.has_method("hit_stop"):
		_player.hit_stop(0.05, 40.0)
	_apply_boss_hit_feedback()
	_sync_boss_phase_from_hits()
	if _boss_hits >= BOSS_HITS_NEEDED:
		_finish_boss()


func _apply_boss_hit_feedback() -> void:
	if _mr_t and _mr_t.has_method("flash_hit"):
		_mr_t.call("flash_hit", 1.0)
	# Knock Mr. T back a step.
	if _mr_t and _player:
		var away := _mr_t.global_position - _player.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			away = away.normalized()
			_mr_t.global_position += away * 0.55
	_flash_hit_dim(Color(0.55, 0.12, 0.08, 0.35), 0.28)
	_update_boss_pressure_ui()


func _sync_boss_phase_from_hits() -> void:
	var next := 1
	if _boss_hits >= 4:
		next = 3
	elif _boss_hits >= 2:
		next = 2
	if next == _boss_phase:
		return
	_enter_boss_phase(next)


func _enter_boss_phase(p: int) -> void:
	_boss_phase = p
	match p:
		1:
			_show_phase_banner("STALK")
			_set_brief("Mr. T — stalk him. wait for red. swing.")
			_apply_mr_t_threat_tint(Color(0.85, 0.82, 0.78, 1.0))
			if _mr_t and _mr_t.has_method("set_idle_mode"):
				_mr_t.call("set_idle_mode", "stalk")
			if _player and _player.has_method("set_flashlight_fear"):
				_player.set_flashlight_fear(0.25)
		2:
			_show_phase_banner("PRESSURE")
			_set_brief("he's faster — watch the windup, then sidestep")
			_apply_mr_t_threat_tint(Color(0.92, 0.45, 0.38, 1.0))
			_boss_lunge_cd = 0.8
			_boss_ai = "stalk"
			_boss_ai_timer = 0.0
			if _player and _player.has_method("add_trauma"):
				_player.add_trauma(0.35)
			if _player and _player.has_method("punch_fov"):
				_player.punch_fov(-6.0, 0.4)
			if _player and _player.has_method("set_flashlight_fear"):
				_player.set_flashlight_fear(0.55)
			# TODO: phase stinger SFX
		3:
			_set_brief("finish it — wait for the opening")
			_apply_mr_t_threat_tint(Color(0.95, 0.22, 0.18, 1.0))
			_boss_final_window = false
			_boss_ai = "pause"
			_boss_ai_timer = 0.9
			if _mr_t and _mr_t.has_method("stop_idle_breath"):
				_mr_t.call("stop_idle_breath")
			if _player and _player.has_method("add_trauma"):
				_player.add_trauma(0.45)
			if _player and _player.has_method("set_base_fov"):
				_player.set_base_fov(68.0)
			if _player and _player.has_method("set_flashlight_fear"):
				_player.set_flashlight_fear(0.85)
			_toast("almost five...")
			_queue_phase3_taunt()


func _queue_phase3_taunt() -> void:
	# Non-blocking toast line; keep combat live after the pause timer.
	get_tree().create_timer(0.35).timeout.connect(
		func ():
			if phase == Phase.BOSS and _boss_phase >= 3:
				_toast("Mr. T: you should have gone home."),
		CONNECT_ONE_SHOT
	)


func _update_boss_ai(delta: float) -> void:
	match _boss_ai:
		"pause":
			_boss_ai_timer -= delta
			if _boss_ai_timer <= 0.0:
				_boss_ai = "windup"
				_boss_ai_timer = BOSS_WINDUP_P3
				_boss_final_window = false
				if _mr_t and _mr_t.has_method("pulse_telegraph"):
					_mr_t.call("pulse_telegraph", BOSS_WINDUP_P3)
				if _player and _mr_t:
					_cinematic_look(_mr_t.global_position + Vector3(0.0, 1.0, 0.0), 0.4)
		"windup":
			_boss_ai_timer -= delta
			if _boss_ai_timer <= 0.0:
				_start_boss_lunge()
		"lunge":
			_boss_ai_timer -= delta
			_step_boss_lunge(delta)
			if _boss_ai_timer <= 0.0 or _distance_to_mr_t() < 0.55:
				_boss_ai = "recover"
				_boss_ai_timer = 0.55
				_boss_lunge_cd = BOSS_LUNGE_CD_P2 if _boss_phase < 3 else BOSS_LUNGE_CD_P3
				if _boss_phase >= 3:
					_boss_final_window = true
					_boss_ai_timer = 1.1
					_show_phase_banner("NOW")
					_set_brief("NOW — swing")
		"recover":
			_boss_ai_timer -= delta
			if _boss_ai_timer <= 0.0:
				_boss_ai = "stalk"
				if _boss_phase >= 3:
					# After the open window closes, wind up again.
					_boss_final_window = false
					_boss_lunge_cd = 0.35
				if _mr_t and _mr_t.has_method("start_idle_breath"):
					_mr_t.call("start_idle_breath")
		_:
			# stalk
			_chase_mr_t(delta, _boss_chase_speed())
			_maybe_start_windup()
			if _boss_taunt_cd <= 0.0 and _boss_phase == 1 and _rng.randf() < 0.002:
				_boss_taunt_cd = 8.0
				_toast("footsteps. close.")


func _maybe_start_windup() -> void:
	if _boss_phase < 2:
		return
	if _boss_lunge_cd > 0.0:
		return
	if _distance_to_mr_t() > 7.5 or _distance_to_mr_t() < 1.8:
		return
	_boss_ai = "windup"
	_boss_ai_timer = BOSS_WINDUP_P2 if _boss_phase == 2 else BOSS_WINDUP_P3
	if _player and _mr_t:
		_cinematic_look(_mr_t.global_position + Vector3(0.0, 1.0, 0.0), 0.4)
	if _mr_t and _mr_t.has_method("stop_idle_breath"):
		_mr_t.call("stop_idle_breath")
	if _mr_t and _mr_t.has_method("pulse_telegraph"):
		_mr_t.call("pulse_telegraph", _boss_ai_timer)


func _start_boss_lunge() -> void:
	_boss_ai = "lunge"
	_boss_ai_timer = 0.28
	_boss_lunge_dir = Vector3.ZERO
	if _player and _mr_t:
		var dir := _player.global_position - _mr_t.global_position
		dir.y = 0.0
		if dir.length_squared() > 0.01:
			_boss_lunge_dir = dir.normalized()
			if _mr_t.has_method("face_direction"):
				_mr_t.call("face_direction", _boss_lunge_dir)
		if _mr_t.has_method("play_lunge"):
			_mr_t.call("play_lunge")
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.22)
	if _player and _player.has_method("punch_fov"):
		_player.punch_fov(12.0)
	if _player and _player.has_method("hitch_flashlight"):
		_player.hitch_flashlight(0.35)
	# TODO: lunge whoosh SFX


func _step_boss_lunge(delta: float) -> void:
	if _mr_t == null or _boss_lunge_dir.length_squared() < 0.01:
		return
	_mr_t.global_position += _boss_lunge_dir * BOSS_LUNGE_SPEED * delta
	if _mr_t.has_method("face_direction"):
		_mr_t.call("face_direction", _boss_lunge_dir)
	if _mr_t.has_method("play_locomotion"):
		_mr_t.call("play_locomotion", BOSS_LUNGE_SPEED)


func _boss_chase_speed() -> float:
	match _boss_phase:
		2:
			return BOSS_SPEED_P2
		3:
			return BOSS_SPEED_P3
		_:
			return BOSS_SPEED_P1


func _chase_mr_t(delta: float, speed: float = BOSS_SPEED_P1) -> void:
	var from := _mr_t.global_position
	var to := _player.global_position
	var dir := to - from
	dir.y = 0.0
	var dist := dir.length()
	if dist < 0.35:
		if _mr_t.has_method("play_locomotion"):
			_mr_t.call("play_locomotion", 0.0)
		return
	dir /= dist
	var step := minf(speed * delta, dist - 0.3)
	_mr_t.global_position = from + dir * step
	if _mr_t.has_method("face_direction"):
		_mr_t.call("face_direction", dir)
	if _mr_t.has_method("play_locomotion"):
		_mr_t.call("play_locomotion", speed)


func _distance_to_mr_t() -> float:
	if _mr_t == null or _player == null:
		return 999.0
	var a := _player.global_position
	var b := _mr_t.global_position
	a.y = 0.0
	b.y = 0.0
	return a.distance_to(b)


func _player_can_hit_mr_t() -> bool:
	if _distance_to_mr_t() > BOSS_PLAYER_HIT_RANGE:
		return false
	var to_t := _mr_t.global_position - _player.global_position
	to_t.y = 0.0
	if to_t.length_squared() < 0.01:
		return true
	to_t = to_t.normalized()
	var forward := -_player.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	return forward.dot(to_t) > 0.35


func _boss_take_hit_from_mr_t(from_lunge: bool = false) -> void:
	_boss_mr_t_hit_cd = BOSS_MR_T_HIT_COOLDOWN * (0.7 if from_lunge else 1.0)
	_boss_player_hp -= 1
	_sync_health_ui(true)
	_flash_hit_dim(Color(0.08, 0.0, 0.0, 0.78 if from_lunge else 0.65), 0.9)
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.55 if from_lunge else 0.4)
	if _player and _player.has_method("punch_fov"):
		_player.punch_fov(10.0, 0.25)
	if _player and _mr_t:
		var away := _player.global_position - _mr_t.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			_player.global_position += away.normalized() * (0.55 if from_lunge else 0.35)
	# TODO: player hurt SFX
	if _boss_player_hp <= 0:
		_set_crosshair_danger(false)
		_set_crosshair_hit_ready(false)
		if _boss_pressure_label:
			_boss_pressure_label.visible = false
		_play_death_ending()
		return


func _sync_health_ui(flash: bool = false) -> void:
	if _inv == null:
		return
	if _inv.has_method("set_health"):
		_inv.call("set_health", _boss_player_hp, BOSS_PLAYER_MAX_HP)
	if _inv.has_method("set_health_visible"):
		_inv.call("set_health_visible", phase == Phase.BOSS and _boss_player_hp > 0 and not _boss_finishing)
	if flash and _inv.has_method("flash_health_hit"):
		_inv.call("flash_health_hit")


func _setup_hit_dim() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 35
	layer.name = "HitDimLayer"
	add_child(layer)
	_hit_dim = ColorRect.new()
	_hit_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hit_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_dim.color = Color(0.05, 0.0, 0.0, 0.0)
	layer.add_child(_hit_dim)

	_boss_pressure_label = Label.new()
	_boss_pressure_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_boss_pressure_label.offset_left = 18.0
	_boss_pressure_label.offset_top = 78.0
	_boss_pressure_label.offset_right = 280.0
	_boss_pressure_label.offset_bottom = 100.0
	_boss_pressure_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_pressure_label.visible = false
	var font := load("res://assets/fonts/GeistPixel-Square.ttf") as FontFile
	if font:
		_boss_pressure_label.add_theme_font_override("font", font)
	_boss_pressure_label.add_theme_font_size_override("font_size", 12)
	_boss_pressure_label.add_theme_color_override("font_color", Color(0.72, 0.42, 0.36, 0.85))
	_boss_pressure_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	_boss_pressure_label.add_theme_constant_override("outline_size", 3)
	layer.add_child(_boss_pressure_label)


func _flash_hit_dim(color: Color = Color(0.08, 0.0, 0.0, 0.72), fade: float = 0.85) -> void:
	if _hit_dim == null:
		return
	if _hit_dim_tween != null:
		_hit_dim_tween.kill()
	_hit_dim.color = color
	_hit_dim_tween = create_tween()
	_hit_dim_tween.tween_property(_hit_dim, "color:a", 0.0, fade).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_crosshair_hit_ready(ready: bool) -> void:
	var cross := get_tree().get_first_node_in_group("crosshair")
	if cross != null and cross.has_method("set_hit_ready"):
		cross.set_hit_ready(ready)


func _set_crosshair_danger(active: bool) -> void:
	var cross := get_tree().get_first_node_in_group("crosshair")
	if cross != null and cross.has_method("set_danger"):
		cross.set_danger(active)


func _apply_mr_t_threat_tint(tint: Color) -> void:
	if _mr_t and _mr_t.has_method("set_threat_tint"):
		_mr_t.call("set_threat_tint", tint)


func _update_boss_pressure_ui() -> void:
	if _boss_pressure_label == null:
		return
	var show := phase == Phase.BOSS and _boss_intro_done and not _boss_finishing
	_boss_pressure_label.visible = show
	if show:
		_boss_pressure_label.text = "pressure  %d / %d" % [_boss_hits, BOSS_HITS_NEEDED]


func _cleanup_boss_arena() -> void:
	_set_crosshair_danger(false)
	_set_crosshair_hit_ready(false)
	if _boss_pressure_label:
		_boss_pressure_label.visible = false
	if _player and _player.has_method("set_base_fov"):
		_player.set_base_fov(75.0)
	if _player and _player.has_method("reset_camera_fx"):
		_player.reset_camera_fx()
	Engine.time_scale = 1.0


func _finish_boss() -> void:
	if phase == Phase.ENDING or _boss_finishing:
		return
	_boss_finishing = true
	_boss_hits = BOSS_HITS_NEEDED
	_set_crosshair_hit_ready(false)
	_set_crosshair_danger(false)
	_sync_health_ui()
	_update_boss_pressure_ui()
	_set_player_locked(true)
	if _player and _mr_t:
		_face_player_toward_mr_t()
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.7)
	if _player and _player.has_method("punch_fov"):
		_player.punch_fov(14.0, 0.5)
	_flash_hit_dim(Color(0.7, 0.15, 0.1, 0.55), 0.6)
	# Slow-mo crumple.
	Engine.time_scale = 0.35
	if _mr_t and _mr_t.has_method("play_crumple"):
		_mr_t.call("play_crumple")
	elif _mr_t:
		_mr_t.visible = false
	# Real-time wait despite slow-mo: use process-aware timer scaled.
	await get_tree().create_timer(0.55, true, true).timeout
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.35).timeout

	var key_pos := Vector3.ZERO
	if _mr_t and is_instance_valid(_mr_t):
		key_pos = _mr_t.global_position
	elif _player:
		key_pos = _player.global_position + (-_player.global_transform.basis.z) * 1.2
	key_pos.y = (_player.global_position.y if _player else key_pos.y)

	if _dialogue:
		_dialogue.show_line("you", "...")
		await _dialogue.line_finished
		_dialogue.close()

	_spawn_boss_keys(key_pos)
	_cleanup_boss_arena()
	phase = Phase.ENDING
	_set_brief("take the keys — escape through the main door")
	_set_player_locked(false)
	if _inv and _inv.has_method("set_bar_visible"):
		_inv.set_bar_visible(true)
	if _office_door:
		_office_door.set_locked_state(false)
		_office_door.force_open()
	for d in get_tree().get_nodes_in_group("office_door"):
		if d is Door:
			(d as Door).set_locked_state(false)
			(d as Door).force_open()
	if _main_door:
		_main_door.set_locked_state(true, "need the keys for this.")
	_toast("grab the keys. main door. get out.")
	# TODO: victory / silence SFX


func _spawn_boss_keys(at: Vector3) -> void:
	if _level == null:
		# Fallback: give directly.
		if _inv:
			_inv.give_item("keys", true)
		return
	var pickup: Node3D = PICKUP_SCRIPT.new()
	pickup.name = "BossKeys"
	pickup.position = at + Vector3(0.0, 0.05, 0.0)
	_level.add_child(pickup)
	if pickup.has_method("setup"):
		pickup.call("setup", "keys", "the keys. finally.", true)
	if pickup.has_method("play_drop_bounce"):
		pickup.play_drop_bounce()
	if _player:
		_cinematic_look(at + Vector3(0.0, 0.2, 0.0))


func _begin_escape_whiteout(door: Door) -> void:
	phase = Phase.ENDING
	_set_player_locked(true)
	_cleanup_boss_arena()
	if _inv and _inv.has_method("set_bar_visible"):
		_inv.set_bar_visible(false)
	_set_crosshair_hit_ready(false)
	_set_crosshair_danger(false)

	# Look out through the open door into the coming light.
	if _player and door:
		var look_at := _door_world_pos(door)
		# Bias look slightly outward (south courtyard / street side).
		look_at.z += 2.5
		look_at.y = _player.global_position.y + 1.2
		if _player.has_method("face_toward"):
			_player.face_toward(look_at)
	if _player and _player.has_method("punch_fov"):
		_player.punch_fov(10.0, 0.8)
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.2)

	_spawn_door_morning_light(door)
	_toast("cold air.")

	if _ending and _ending.has_method("play_from_white"):
		_ending.play_from_white(PackedStringArray([
			"you walk out onto the street.",
			"cold air. almost morning.",
			"behind you, arbes is still dark.",
			"you dont look back.",
			"",
			"escape from arbes — good ending",
		]))
	else:
		_play_good_ending()


func _spawn_door_morning_light(door: Door) -> void:
	if _level == null or door == null:
		return
	var light := OmniLight3D.new()
	light.name = "EscapeMorningLight"
	light.light_color = Color(1.0, 0.96, 0.88)
	light.light_energy = 0.0
	light.omni_range = 14.0
	light.omni_attenuation = 0.85
	light.shadow_enabled = false
	var pos := _door_world_pos(door)
	pos.y += 1.6
	pos.z += 1.8
	_level.add_child(light)
	light.global_position = pos
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(light, "light_energy", 3.2, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _play_good_ending() -> void:
	phase = Phase.ENDING
	_clear_brief()
	_cleanup_boss_arena()
	_set_player_locked(true)
	if _ending:
		if _ending.has_method("play_from_white"):
			_ending.play_from_white(PackedStringArray([
				"you walk out onto the street.",
				"cold air. almost morning.",
				"behind you, arbes is still dark.",
				"you dont look back.",
				"",
				"escape from arbes — good ending",
			]))
		else:
			_ending.play(true, PackedStringArray([
				"you walk out onto the street.",
				"cold air. almost morning.",
				"behind you, arbes is still dark.",
				"you dont look back.",
				"",
				"escape from arbes — good ending",
			]))


# --- Walking out the front door ----------------------------------------------

const STREET_DOOR := Vector2(13.585, 46.8)   # (x, z) of the street door
const STREET_LEAVE_DIST := 5.0


## Out on Arbesovo náměstí, more than a few metres from the door: offer to
## just go home. Re-arms once you come back to the steps. True while the
## prompt owns the frame.
func _update_street_exit() -> bool:
	if _street_prompt_open:
		return true
	if _is_free_roam() or _player == null or _dialogue == null:
		return false
	if phase >= Phase.CONFRONTATION or _smoking or _dialogue_busy:
		return false
	var p := _player.global_position
	var outside := p.z > STREET_DOOR.y + 0.6
	var dist := Vector2(p.x, p.z).distance_to(STREET_DOOR)
	if not outside:
		_street_prompt_armed = true   # only re-ask after you've been back inside
		return false
	if not _street_prompt_armed or dist < STREET_LEAVE_DIST:
		return false
	_street_prompt_armed = false
	_street_prompt_open = true
	_set_player_locked(true)
	_dialogue.show_confirm("you",
		"the square is empty. tram stop's right there.\nfuck it. just go home?",
		"walk_away", "go home", "stay")
	return true


func _play_walk_away_ending() -> void:
	phase = Phase.ENDING
	_clear_brief()
	_set_player_locked(true)
	_toast("fuck it.")
	await get_tree().create_timer(0.6).timeout
	if _ending:
		_ending.play(true, PackedStringArray([
			"you walk down the steps and don't look back.",
			"the 9 shows up like it was waiting for you.",
			"the ticket can wait. arbes can wait.",
			"you sleep for eleven hours.",
			"nobody ever finds out what happened that night.",
			"not even you.",
			"",
			"escape from arbes — fuck it ending",
			"(there's more to this night. not the true ending.)",
		]), "GOOD ENDING?")


func _play_bad_ending() -> void:
	phase = Phase.ENDING
	_clear_brief()
	_set_crosshair_hit_ready(false)
	_set_player_locked(true)
	Engine.time_scale = 1.0

	if _mr_t and is_instance_valid(_mr_t) and _main_door:
		var door_pos := _door_world_pos(_main_door)
		door_pos.y = _mr_t.global_position.y
		_cinematic_look(_mr_t.global_position + Vector3(0.0, 1.2, 0.0), 0.8)
		var tw := create_tween()
		tw.tween_property(_mr_t, "global_position", door_pos, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
	elif _mr_t and is_instance_valid(_mr_t):
		_cinematic_look(_mr_t.global_position + Vector3(0.0, 1.2, 0.0))

	_flash_hit_dim(Color(0.05, 0.0, 0.0, 0.85), 1.0)
	await get_tree().create_timer(0.45).timeout
	if _player and _player.has_method("reset_camera_fx"):
		_player.reset_camera_fx()
	Engine.time_scale = 1.0

	if _ending:
		_ending.play(false, PackedStringArray([
			"Mr. T walks you to the door.",
			"\"you know the rules.\"",
			"you leave without your stuff.",
			"tomorrow someone else sits at your desk.",
			"",
			"escape from arbes — bad ending",
		]))


func _play_death_ending() -> void:
	phase = Phase.ENDING
	_clear_brief()
	_set_crosshair_hit_ready(false)
	_sync_health_ui()
	_set_player_locked(true)
	Engine.time_scale = 1.0
	_flash_hit_dim(Color(0.08, 0.0, 0.0, 0.95), 0.3)
	if _player and _player.has_method("punch_fov"):
		_player.punch_fov(-20.0, 0.35)
	if _mr_t and _player:
		_cinematic_look(_mr_t.global_position + Vector3(0.0, 1.0, 0.0))
	_show_phase_banner("you died")
	await get_tree().create_timer(0.8).timeout
	if _player and _player.has_method("reset_camera_fx"):
		_player.reset_camera_fx()
	Engine.time_scale = 1.0
	if _ending:
		_ending.play(false, PackedStringArray([
			"the hallway goes quiet.",
			"your ears ring.",
			"mr. t stands over you.",
			"\"you should have just gone home.\"",
			"",
			"escape from arbes — you died",
		]))


# --- Dialogue ---------------------------------------------------------------

func _run_petr_dialogue(npc: Node) -> void:
	if phase < Phase.LOCKED_OUT:
		_toast("he's deep in it. not now.")
		return
	if phase >= Phase.MET_PETR:
		_toast("Petr: still coding. still stuck. still no keys.")
		return
	npc.set_interactable(false)
	_queue_lines([
		{"s": "you", "t": "petr. main door keys — you got them?"},
		{"s": "Petr", "t": "...can't you see i'm in the zone."},
		{"s": "you", "t": "the keys."},
		{"s": "Petr", "t": "funny. last guy who asked walked out with them. left me here."},
		{"s": "you", "t": "mine are locked in. third floor. office."},
		{"s": "Petr", "t": "screwdriver opens that. try thinkhome. someone left tools."},
		{"s": "you", "t": "...okay."},
	])
	_dialogue_queue.append({"s": "__SET_PETR__", "t": ""})


func _run_patrik_dialogue(npc: Node) -> void:
	if phase < Phase.MET_PETR:
		_toast("someone sleeping. leave him.")
		return
	if phase < Phase.THINKHOME_DONE:
		_toast("thinkhome first... petr said screwdriver")
		return
	if phase >= Phase.HAS_SCREWDRIVER:
		_toast("Patrik: go. before five.")
		return
	npc.set_interactable(false)
	_queue_lines([
		{"s": "you", "t": "patrik. wake up."},
		{"s": "Patrik", "t": "...mmnh. what."},
		{"s": "you", "t": "keys. i locked mine inside the office."},
		{"s": "Patrik", "t": "hah. no. not mine. but — your office?"},
		{"s": "you", "t": "yeah."},
		{"s": "Patrik", "t": "screwdriver. jam it between the flights. kick hard."},
		{"s": "you", "t": "thanks—"},
		{"s": "Patrik", "t": "go. almost five. Mr. T walks the halls. he doesn't like sleepers."},
		{"s": "you", "t": "..."},
	])
	_dialogue_queue.append({"s": "__SET_PATRIK__", "t": ""})


func _queue_lines(lines: Array) -> void:
	for line in lines:
		_dialogue_queue.append(line)
	_pump_dialogue()


func _pump_dialogue() -> void:
	if _dialogue_busy:
		return
	if _dialogue_queue.is_empty():
		return
	if _dialogue == null:
		_dialogue_queue.clear()
		_dialogue_busy = false
		# Don't leave the player frozen if dialogue UI is missing.
		if phase != Phase.IN_OFFICE_WORK and phase != Phase.BOSS:
			_set_player_locked(false)
		return
	_dialogue_busy = true
	var line: Dictionary = _dialogue_queue.pop_front()
	var speaker := str(line.get("s", ""))
	if speaker == "__SET_PETR__":
		if _dialogue and _dialogue.has_method("close"):
			_dialogue.close()
		phase = Phase.MET_PETR
		_dialogue_busy = false
		if _petr and _petr.has_method("set_interactable"):
			_petr.call("set_interactable", true)
		_set_player_locked(false)
		_toast("thinkhome... screwdriver... okay")
		_set_brief("thinkhome — look for a screwdriver")
		_pump_dialogue()
		return
	if speaker == "__SET_PATRIK__":
		if _dialogue and _dialogue.has_method("close"):
			_dialogue.close()
		if _inv:
			_inv.set_bar_visible(true)
			_inv.give_item("screwdriver", true)
		phase = Phase.HAS_SCREWDRIVER
		_dialogue_busy = false
		_set_player_locked(false)
		_set_brief("your office — select screwdriver, E on the door, then kick")
		_pump_dialogue()
		return
	if speaker == "__CHOICE__":
		_dialogue_busy = false
		_show_confront_choices()
		return
	_dialogue.show_line(speaker, str(line.get("t", "")))


func _on_dialogue_line_finished() -> void:
	_dialogue_busy = false
	if _dialogue_queue.is_empty():
		if _dialogue and _dialogue.has_method("close"):
			_dialogue.close()
		if phase == Phase.IN_OFFICE_WORK and _work_timer > 0.0:
			# Keep locked during remaining silent work time.
			pass
		elif phase != Phase.CONFRONTATION and phase != Phase.BOSS:
			_set_player_locked(false)
		return
	_pump_dialogue()


func _show_confront_choices() -> void:
	if _dialogue == null:
		return
	var choices: Array = [
		{"id": "apologize", "label": "apologize"},
	]
	if _cutter_taken and _inv and _inv.has_item("cutter"):
		choices.append({"id": "attack", "label": "attack"})
		_set_brief("choose — apologize, or attack")
	else:
		_set_brief("choose — apologize")
	_dialogue.show_choices("Mr. T", "so. what now?", choices)


func _on_choice_made(choice_id: String) -> void:
	if _street_prompt_open:
		_street_prompt_open = false
		if _dialogue:
			_dialogue.close()
		if choice_id == "walk_away":
			_play_walk_away_ending()
		else:
			_set_player_locked(false)
		return
	if phase != Phase.CONFRONTATION:
		return   # stray choice outside the Mr. T standoff — ignore
	if choice_id == "cancel":
		_show_confront_choices()
		return
	if _dialogue:
		_dialogue.close()
	if choice_id == "apologize":
		_run_apologize_ending()
		return
	if choice_id == "attack":
		_run_attack_boss()


func _run_apologize_ending() -> void:
	_dialogue_busy = true
	if _dialogue:
		_dialogue.show_line("you", "i only needed to finish. then the door... broke.")
		await _dialogue.line_finished
		_dialogue.show_line("Mr. T", "a project. at this hour. you know the rules.")
		await _dialogue.line_finished
		_dialogue.show_line("Mr. T", "go home. and don't come back.")
		await _dialogue.line_finished
		_dialogue.close()
	_dialogue_busy = false
	_play_bad_ending()


func _run_attack_boss() -> void:
	_dialogue_busy = true
	if _dialogue:
		_dialogue.show_line("you", "...")
		await _dialogue.line_finished
		_dialogue.show_line("you", "no.")
		await _dialogue.line_finished
		_dialogue.close()
	_dialogue_busy = false

	phase = Phase.BOSS
	_boss_intro_done = false
	_boss_finishing = false
	_boss_hits = 0
	_boss_phase = 1
	_boss_ai = "stalk"
	_boss_ai_timer = 0.0
	_boss_lunge_cd = 999.0
	_boss_final_window = false
	_boss_attack_cd = 0.5
	_boss_mr_t_hit_cd = 1.2
	_boss_player_hp = BOSS_PLAYER_MAX_HP
	_boss_mouse_held = true
	_boss_taunt_cd = 4.0

	_set_player_locked(true)
	_face_player_toward_mr_t()
	if _inv:
		_inv.set_bar_visible(true)
	if _inv and _inv.has_item("cutter"):
		var idx: int = -1
		if _inv.has_method("get_items"):
			idx = _inv.call("get_items").find("cutter")
		if idx >= 0 and _inv.has_method("select_slot"):
			_inv.call("select_slot", idx)
	_sync_health_ui()
	_update_boss_pressure_ui()

	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.3)
	if _player and _player.has_method("punch_fov"):
		_player.punch_fov(-8.0, 0.6)
	await get_tree().create_timer(0.45).timeout

	if _dialogue:
		_dialogue.show_line("Mr. T", "then we do this the hard way.")
		await _dialogue.line_finished
		_dialogue.close()

	_apply_mr_t_threat_tint(Color(0.85, 0.82, 0.78, 1.0))
	if _mr_t and _mr_t.has_method("start_idle_breath"):
		_mr_t.call("start_idle_breath")
	_enter_boss_phase(1)
	_boss_lunge_cd = 999.0  # no lunges in phase 1
	_boss_intro_done = true
	_set_player_locked(false)
	_set_brief("Mr. T — get close, wait for red, swing")
	# TODO: boss music / tension bed


# --- World setup ------------------------------------------------------------

func _cache_rooms() -> void:
	## Use JSON footprints — mesh AABBs fail for open-air courtyard / thin rooms.
	_rooms.clear()
	for fi in FLOOR_JSON.size():
		var path: String = FLOOR_JSON[fi]
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		var data: Variant = JSON.parse_string(f.get_as_text())
		if typeof(data) != TYPE_DICTIONARY:
			continue
		for room_v in data.get("rooms", []):
			var room: Dictionary = room_v
			var rid := str(room.get("id", ""))
			var x := float(room.get("x", 0.0))
			var z := float(room.get("z", 0.0))
			var w := float(room.get("width", 1.0))
			var d := float(room.get("depth", 1.0))
			_rooms.append({
				"floor": fi,
				"id": rid,
				"node": _get_room_node(fi, rid),
				"min_x": x,
				"max_x": x + w,
				"min_z": z,
				"max_z": z + d,
				"y": fi * FLOOR_H,
			})


func _setup_office_couch() -> void:
	var room := _get_room_node(3, "room_1")
	if room == null:
		return
	var couch: Node3D = room.find_child("Couch", true, false) as Node3D
	if couch == null:
		var spot: Node3D = SIT_SCRIPT.new()
		spot.name = "OfficeCouchSit"
		var c := _room_center(3, "room_1")
		spot.position = Vector3(c.x, 3.0 * FLOOR_H, c.z)
		_level.add_child(spot)
		if spot.has_method("setup"):
			spot.call("setup", "office_couch", Vector3(1.8, 0.9, 1.0))
		_office_couch = spot
		return
	# Put SitSpot on the couch itself so the seat collider's parent chain finds interact().
	couch.set_script(SIT_SCRIPT)
	couch.set("story_id", "office_couch")
	if couch.has_method("setup"):
		couch.call("setup", "office_couch", Vector3(1.8, 0.9, 1.0))
	# Ensure _ready-style collision exists even if script applied after enter tree.
	if couch.has_method("_ensure_collision"):
		couch.call("_ensure_collision", Vector3(1.8, 0.9, 1.0))
	_office_couch = couch


func _tag_story_doors() -> void:
	_office_door = _find_door_for_room(3, "room_1")
	if _office_door:
		_office_door.set_story_id("player_office")
		_office_door.add_to_group("office_door")
	_main_door = _find_entrance_door()
	if _main_door:
		_main_door.set_story_id("main_entrance")


func _collect_doors(node: Node, out: Array[Door]) -> void:
	if node is Door:
		out.append(node as Door)
	for c in node.get_children():
		_collect_doors(c, out)


func _find_entrance_door() -> Door:
	var entrance := _get_room_node(0, "entrance")
	if entrance == null:
		return null
	var doors: Array[Door] = []
	_collect_doors(entrance, doors)
	for d in doors:
		if str(d.name).contains("Entrance") or _door_world_pos(d).z > 40.0:
			return d
	if doors.size() > 0:
		return doors[0]
	return null


func _lock_sleeper_doors() -> void:
	for pair in [[2, "room_6b"], [2, "room_5"]]:
		var d := _find_door_for_room(int(pair[0]), str(pair[1]))
		if d:
			d.force_close(true, "they locked themselves in. smart.")
	if _petr and _petr.has_method("set_interactable"):
		_petr.call("set_interactable", false)
	if _patrik and _patrik.has_method("set_interactable"):
		_patrik.call("set_interactable", false)

func _setup_thinkhome_cutter() -> void:
	var room := _get_room_node(0, "thinkhome")
	if room == null:
		return
	var existing := room.find_child("BloodyCardboardCutter", true, false)
	if existing != null:
		var pickup: Node3D = PICKUP_SCRIPT.new()
		pickup.name = "CutterPickup"
		pickup.position = existing.position
		pickup.rotation = existing.rotation
		for c in existing.get_children():
			existing.remove_child(c)
			pickup.add_child(c)
		existing.queue_free()
		room.add_child(pickup)
		_cutter_pickup = pickup
		if pickup.has_method("setup"):
			pickup.call("setup", "cutter", "cardboard cutter. bit bloody. ok.", true)
	else:
		var pickup2: Node3D = PICKUP_SCRIPT.new()
		pickup2.name = "CutterPickup"
		var center := _room_center(0, "thinkhome")
		_level.add_child(pickup2)
		_cutter_pickup = pickup2
		pickup2.global_position = center + Vector3(0.4, 0.05, 0.2)
		if pickup2.has_method("setup"):
			pickup2.call("setup", "cutter", "cardboard cutter. bit bloody. ok.", true)


func _spawn_npcs() -> void:
	_petr = _spawn_npc("petr", 2, "room_6b", NPC_PETR, 1.9, "Petr", Vector3(0.6, 0, -1.2))
	_patrik = _spawn_npc("patrik", 2, "room_5", NPC_PATRIK, 1.55, "Patrik", Vector3(-0.4, 0, 0.3))
	_seat_petr_on_couch()
	_lay_patrik_on_floor()


func _seat_petr_on_couch() -> void:
	## Petr sits on the white couches in room_6b (facing the desk / poster).
	## Sit_Idle places hips ~0.5m above the root — root stays on the room floor.
	if _petr == null:
		return
	var room := _get_room_node(2, "room_6b")
	var couch: Node3D = null
	if room:
		couch = room.find_child("Couch", true, false) as Node3D
	if couch == null:
		if _petr.has_method("set_idle_mode"):
			_petr.set_idle_mode("sit")
		return
	# XZ on the cushion; Y snapped to floor so the sit clip lands on the seat.
	var seat_local := Vector3(0.0, 0.0, 0.3)
	_petr.global_position = couch.to_global(seat_local)
	_petr.global_position.y = 2.0 * FLOOR_H
	if _petr.has_method("face_direction"):
		_petr.face_direction(couch.global_transform.basis.z)
	if _petr.has_method("set_idle_mode"):
		_petr.set_idle_mode("sit")


func _lay_patrik_on_floor() -> void:
	## Patrik is out cold on the floor of room_5.
	if _patrik == null:
		return
	var center := _room_center(2, "room_5")
	_patrik.position = center + Vector3(-0.35, 0.0, 0.55)
	_patrik.position.y = 2.0 * FLOOR_H
	# Face vaguely toward the door / room center axis.
	if _patrik.has_method("face_direction"):
		_patrik.face_direction(Vector3(-0.4, 0.0, 1.0))
	if _patrik.has_method("set_idle_mode"):
		_patrik.set_idle_mode("sleep")


func _spawn_npc(id: String, floor_i: int, room_id: String, tex: String, height: float,
		label: String, offset: Vector3, keep_texture: bool = false) -> Node3D:
	var npc: Node3D = NPC_SCRIPT.new()
	npc.name = "NPC_%s" % id
	var center := _room_center(floor_i, room_id)
	npc.position = center + offset
	npc.position.y = float(floor_i) * FLOOR_H
	_level.add_child(npc)
	if npc.has_method("setup"):
		npc.call("setup", id, tex, height, label, keep_texture)
	return npc


# --- Queries ----------------------------------------------------------------

func _get_floor_node(floor_i: int) -> Node3D:
	if _level == null:
		return null
	for c in _level.get_children():
		if str(c.name).begins_with("Floor_%d_" % floor_i):
			return c as Node3D
	return null


func _get_room_node(floor_i: int, room_id: String) -> Node3D:
	var f := _get_floor_node(floor_i)
	if f == null:
		return null
	return f.get_node_or_null(room_id) as Node3D


func _room_center(floor_i: int, room_id: String) -> Vector3:
	for r in _rooms:
		if int(r["floor"]) == floor_i and str(r["id"]) == room_id:
			return Vector3(
				(float(r["min_x"]) + float(r["max_x"])) * 0.5,
				float(r["y"]),
				(float(r["min_z"]) + float(r["max_z"])) * 0.5
			)
	# Fallback from JSON-ish known coords if AABB failed.
	match room_id:
		"room_1":
			return Vector3(18.46, floor_i * FLOOR_H, 28.27)
		"room_5":
			return Vector3(21.06, floor_i * FLOOR_H, 3.77)
		"room_6b":
			return Vector3(23.4, floor_i * FLOOR_H, 41.86)
		"thinkhome":
			return Vector3(10.0, 0.0, 8.0)
		"courtyard":
			return Vector3(10.0, 0.0, 20.0)
	return Vector3(13.0, floor_i * FLOOR_H, 30.0)


func _player_in_room(floor_i: int, room_id: String) -> bool:
	if _player == null:
		return false
	if _player_floor() != floor_i:
		return false
	var p := _player.global_position
	for r in _rooms:
		if int(r["floor"]) != floor_i or str(r["id"]) != room_id:
			continue
		if p.x >= float(r["min_x"]) - 0.2 and p.x <= float(r["max_x"]) + 0.2 \
				and p.z >= float(r["min_z"]) - 0.2 and p.z <= float(r["max_z"]) + 0.2:
			return true
	return false


func _player_floor() -> int:
	if _player == null:
		return 0
	# Courtyard / street sit below y=0 — never treat them as negative floors.
	var y := _player.global_position.y
	if y < 2.0:
		return 0
	return int(floor((y + 0.35) / FLOOR_H))


func _set_player_locked(locked: bool) -> void:
	_player_locked = locked
	if _player:
		_player.set_story_locked(locked)


func _toast(text: String) -> void:
	var toast := get_tree().get_first_node_in_group("message_toast")
	if toast != null and toast.has_method("show_message"):
		toast.show_message(text)


func _set_brief(text: String) -> void:
	var toast := get_tree().get_first_node_in_group("message_toast")
	if toast != null and toast.has_method("set_brief"):
		toast.set_brief(text)
	_pulse_brief_target(text)


func _clear_brief() -> void:
	var toast := get_tree().get_first_node_in_group("message_toast")
	if toast != null and toast.has_method("clear_brief"):
		toast.clear_brief()


func _cinematic_look(pos: Vector3, duration: float = 0.55, pitch: float = 0.0) -> void:
	if _player and _player.has_method("look_toward"):
		_player.look_toward(pos, duration, pitch)


func _show_phase_banner(text: String) -> void:
	var banner := get_tree().get_first_node_in_group("phase_banner")
	if banner != null and banner.has_method("show_banner"):
		banner.show_banner(text)


func _pulse_brief_target(brief_text: String) -> void:
	var t := brief_text.to_lower()
	if "thinkhome" in t or "cutter" in t:
		if _cutter_pickup and is_instance_valid(_cutter_pickup) and _cutter_pickup.has_method("pulse_objective"):
			_cutter_pickup.pulse_objective()
	elif "office" in t or "screwdriver" in t:
		if _office_door and _office_door.has_method("pulse_objective"):
			_office_door.pulse_objective()
	elif "mr. t" in t or "mr t" in t:
		if _mr_t and is_instance_valid(_mr_t) and _mr_t.has_method("pulse_objective"):
			_mr_t.pulse_objective()


func _update_stairwell_state() -> void:
	if _player == null:
		return
	var in_stairs := false
	var fi := _player_floor()
	for rid in ["staircase", "staircase_upper", "stairs"]:
		if _player_in_room(fi, rid):
			in_stairs = true
			break
	# Between floor slabs (climbing) — not mid-room standing height.
	if not in_stairs and fi >= 0:
		var y := _player.global_position.y
		var nearest := roundf(y / FLOOR_H) * FLOOR_H
		if absf(y - nearest) > 0.7 and absf(y - nearest) < FLOOR_H - 0.5:
			in_stairs = true
	if _player.has_method("set_in_stairwell"):
		_player.set_in_stairwell(in_stairs)
