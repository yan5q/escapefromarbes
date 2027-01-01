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
	# Chapter 1 ending without Mr. T: the keys, the main door, the loop.
	KEYS_INSIDE,
	HAS_KEYS,
	LOOP_RESET,
	# Chapter 2: the same night again.
	CH2_WAKE,
	CH2_MET_PETR,
	CH2_CLOCK_FOUND,
}

const FLOOR_H := 4.8
const NPC_PETR := "res://assets/characters/models/casual.glb"
const NPC_PATRIK := "res://assets/characters/models/suit.glb"
const NPC_MR_T := "res://assets/characters/models/suit.glb"
const PICKUP_SCRIPT: Script = preload("res://scripts/pickup_item.gd")
const NPC_SCRIPT: Script = preload("res://scripts/npc_silhouette.gd")
const MARIO_SCRIPT: Script = preload("res://scripts/mario_quest.gd")
const SIT_SCRIPT: Script = preload("res://scripts/sit_spot.gd")
const OFFICE_CUTSCENE_SCRIPT: Script = preload("res://scripts/office_work_cutscene.gd")
const BASEMENT_JSON := "res://data/floor_basement.json"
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
var _mario: Node   # MarioQuest: the roof-pics quest and its NPC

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
var _patrik_told: bool = false   # he said which drawer
var _five_am_thought: bool = false
var _mr_t_search_thought: bool = false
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
var _seed: int = 0
var _brief_text: String = ""
var _save_prompt_open: bool = false
var _petr_prompt_open: bool = false
var _quests: QuestLog
var _stuck_t: float = 0.0
var _hint_level: int = 0

const HINT_AFTER := [60.0, 150.0]   # seconds without progress → hint 1, hint 2
## Per checkpoint-ish phase: [vague thought, concrete thought, map mark [floor, room]].
const HINTS := {
	Phase.INTRO: [
		"office. third floor. the one with the christmas lights.",
		"stairs by the entrance, all the way up. M if i forgot the way.",
		[3, "room_1"]],
	Phase.READY_TO_SMOKE: [
		"cig. courtyard. out the back on the ground floor.",
		"ground floor, east hall, the door with the steps. cigs in slot 4, then E.",
		[0, "courtyard"]],
	Phase.LOCKED_OUT: [
		"talk to petr about it. he's the arbes expert.",
		"petr's always on the 2nd floor at night. sablík do senátu. it's on the map.",
		[2, "room_6b"]],
	Phase.MET_PETR: [
		"patrik has a screwdriver. durgo aqua, petr said.",
		"patrik. 2nd floor, room 5, durgo aqua. asleep on the floor.",
		[2, "room_5"]],
	Phase.THINKHOME_DONE: [
		"no screwdriver here. patrik always has stuff. or ask petr again.",
		"patrik. 2nd floor, room 5, durgo aqua. asleep on the floor. his grey drawers are by the desk.",
		[2, "room_5"]],
	Phase.HAS_SCREWDRIVER: [
		"got the screwdriver. back to the office.",
		"3rd floor. E on the office door to jam the screwdriver in, E again to kick.",
		[3, "room_1"]],
	Phase.KEYS_INSIDE: [
		"door's open. keys. in there somewhere.",
		"my keys. on the low table by the couch, in my office. 3rd floor.",
		[3, "room_1"]],
	Phase.HAS_KEYS: [
		"keys. main door. home.",
		"ground floor, the entrance hall, all the way south. E on the door.",
		[0, "entrance"]],
	Phase.CH2_WAKE: [
		"this already happened. petr. maybe he noticed something.",
		"petr. 2nd floor, sablík do senátu. same couch as last time.",
		[2, "room_6b"]],
	Phase.CH2_MET_PETR: [
		"petr's list. it's all in the notebook (J).",
		"stuck? ask petr. he knows this building better than anyone.",
		[2, "room_6b"]],
	Phase.CH2_CLOCK_FOUND: [
		"the master clock. basement. stairs go down under the first flight.",
		"ground floor stairwell, the steps down by the courtyard door. then the far end of the cellar. T for the flashlight.",
		[-1, "room_5"]],
}
## What Petr says when you come back and ask "what now?".
const PETR_ADVICE := {
	Phase.MET_PETR: ["patrik. durgo aqua, room five, down the hall. wake him up, he hoards tools.", [2, "room_5"]],
	Phase.THINKHOME_DONE: ["no screwdriver? patrik. room five, down the hall. out cold, but he hoards tools.", [2, "room_5"]],
	Phase.HAS_SCREWDRIVER: ["wedge it by the handle and kick. these doors are older than both of us.", [3, "room_1"]],
	Phase.CH2_WAKE: ["wait, when did you even get here?", []],
	Phase.CH2_CLOCK_FOUND: ["the master clock. basement, under the first flight, then the far end under durgo aqua. there's a lever.", [-1, "room_5"]],
}

var chapter := 1
const CHAPTER_TITLES := {1: "The night shift", 2: "Again"}
## Chapter 2's quests. All five are required; characters hand them out.
const SIDE_QUESTS := [
	["internet", "Petr's internet", "Petr",
		"his switch in the basement is dead. sspš's it department has spare ones. out the main door, right, round the corner, down preslova."],
	["vacuum", "The vacuum", "Petr",
		"find the building's yellow vacuum and bring it to petr (2nd floor, sablík do senátu)."],
	["startup", "Energy drinks", "Patrik",
		"GRINDSET office, 1st floor, west end. keypad on the door. cut open the box of cans, take one."],
	["patrik", "Wake Patrik", "Patrik",
		"bring the can back to patrik in durgo aqua (2nd floor, room 5). E on him."],
	["mario", "Roof pics", "Mario",
		"mario's coming with you: up to the top floor, the půda door opposite the stairs, the ladder to the roof. photos on his phone."],
]
## Checkpoint phases → the place name the menu shows under CONTINUE.
const SAVE_LABELS := {
	Phase.READY_TO_SMOKE: "Smoke break",
	Phase.LOCKED_OUT: "Locked out",
	Phase.MET_PETR: "Sablík do senátu",
	Phase.THINKHOME_DONE: "Durgo Aqua",
	Phase.HAS_SCREWDRIVER: "Screwdriver",
	Phase.HAS_KEYS: "Keys",
	Phase.CH2_WAKE: "Again",
	Phase.CH2_MET_PETR: "Sablík do senátu",
	Phase.CH2_CLOCK_FOUND: "The master clock",
	Phase.MR_T_PRESSURE: "4:48",
}

const BOSS_PLAYER_HIT_RANGE := 2.15
const BOSS_ATTACK_COOLDOWN := 0.65
const BOSS_HITS_NEEDED := 5
const BOSS_MR_T_HIT_RANGE := 1.55
const BOSS_MR_T_HIT_COOLDOWN := 1.75
const BOSS_PLAYER_MAX_HP := 5
# The player sprints at 3.6 m/s: he is a bit slower, his lunge is what catches you.
const BOSS_SPEED_P1 := 1.8
const BOSS_SPEED_P2 := 2.5
const BOSS_SPEED_P3 := 3.0
const BOSS_LUNGE_SPEED := 8.0
const BOSS_WINDUP_P2 := 0.55
const BOSS_WINDUP_P3 := 0.72
const BOSS_LUNGE_CD_P2 := 2.4
const BOSS_LUNGE_CD_P3 := 1.7

# Room AABBs from JSON: {floor, id, min_x, max_x, min_z, max_z, y}
var _rooms: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("story_director")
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
		_rng.randomize()
		_boot_free_roam()
		return

	# Continue from the save slot: same seed → same randomly locked doors.
	var save: Dictionary = {}
	var sg := get_node_or_null("/root/SaveGame")
	if sg:
		save = sg.call("take_pending")
	_seed = int(save.get("seed", 0)) if not save.is_empty() else randi()
	_rng.seed = _seed
	chapter = clampi(int(save.get("chapter", 1)), 1, 2) if not save.is_empty() else 1
	_quests = QuestLog.new()
	_quests.name = "QuestLog"
	_quests.chapter = chapter
	_quests.chapter_title = str(CHAPTER_TITLES.get(chapter, ""))
	main.add_child(_quests)

	_tag_story_doors()
	_random_lock_floors()
	_dress_basement_doors()
	_setup_thinkhome_cutter()
	_setup_office_couch()
	_setup_office_cutscene()
	_spawn_npcs()
	_setup_hit_dim()
	_setup_clocks()
	_setup_side_quests()
	_creature = Creature.build(chapter == 1, chapter >= 2)
	_creature.position = CREATURE_PARKED
	_level.add_child(_creature)
	_unease = Unease.new()
	_unease.name = "Unease"
	_unease.story = self
	add_child(_unease)
	_dread = CellarDread.new()
	_dread.name = "CellarDread"
	_dread.story = self
	add_child(_dread)
	_phone = Phone.new()
	_phone.name = "Phone"
	_phone.story = self
	add_child(_phone)
	if chapter >= 2:
		_apply_chapter_two_world()
		if bool(save.get("fresh", false)):
			_start_chapter_two(save)
			return
	if not save.is_empty() and _restore(save):
		await _wait_for_reveal()
		if chapter >= 2:
			_refresh_side_brief()   # recomputed: the saved text can lag behind the quests
		elif str(save.get("brief", "")) != "":
			_set_brief(str(save.get("brief", "")))
		_toast("...where was i.")
		set_process(true)
		return
	# Arrive with keys in hand — they go on the table once you sit.
	if _inv:
		_inv.give_item("keys", true, 0)
		_inv.set_bar_visible(true)
	await _wait_for_reveal()
	_toast("alright... back to the office. third floor, christmas lights.")
	_set_brief("go to your office — the one with christmas lights")
	_toast("everything i have to do is in my notebook. (J)")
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
	if _player == null or phase == Phase.ENDING or phase == Phase.LOOP_RESET:
		return
	_update_stairwell_state()
	_sync_guidance(delta)
	if chapter >= 2 and str(_side.get("clock", "")) == "":
		_update_flicker(delta)
		_update_torch_flicker(delta)
		_update_cellar_scares()
	if _dialogue != null and _dialogue.has_method("is_open") and _dialogue.is_open():
		return

	if _smoking:
		_smoke_left -= delta
		if _smoke_left <= 0.0:
			_finish_smoke()
		return

	if _update_street_exit():
		return

	_update_stuck_hints(delta)

	match phase:
		Phase.INTRO:
			if _player_in_room(3, "room_1") and not _office_prompted:
				_office_prompted = true
				_toast("sit on the couch. finish this ticket.")
				_set_brief("sit on the couch and finish the ticket")
		Phase.IN_OFFICE_WORK:
			# In the couch cutscene the player types the work; the timer is only
			# for the legacy path without it.
			if not (_office_cutscene and _office_cutscene.is_playing()):
				_work_timer -= delta
			_work_type_cd -= delta
			if _work_type_cd <= 0.0:
				_work_type_cd = _rng.randf_range(1.8, 3.2)
				if _player.has_method("add_trauma"):
					_player.add_trauma(0.04)
			if _work_timer <= 0.0:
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
		return
	if sit_id == "office_couch" and SAVE_LABELS.has(phase):
		_offer_couch_save()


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
	_office_cutscene.add_to_group("key_capture")
	add_child(_office_cutscene)
	if not _office_cutscene.coding_requested.is_connected(_begin_office_coding):
		_office_cutscene.coding_requested.connect(_begin_office_coding)
	if not _office_cutscene.typing_finished.is_connected(_on_office_typing_finished):
		_office_cutscene.typing_finished.connect(_on_office_typing_finished)
	if not _office_cutscene.finished.is_connected(_on_office_cutscene_finished):
		_office_cutscene.finished.connect(_on_office_cutscene_finished)


## The opening lines are read → type; the closing line is read → pack up.
func _step_office_coding() -> void:
	if _office_cutscene == null or not _office_cutscene.is_playing():
		return
	if _office_cutscene.is_typing_done():
		_office_cutscene.notify_coding_done()
	else:
		_set_brief("finish the ticket — mash your keyboard")
		_office_cutscene.start_typing()


func _on_office_typing_finished() -> void:
	_set_brief("finish the ticket")
	_queue_lines([{"s": "you", "t": "...it compiles. somehow."}])
	if _dialogue == null:
		_step_office_coding()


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

## Doors teach E until the office door is kicked in; after that you know.
## (Free roam has no such moment, so there they always say it.)
func door_hint(door: Door) -> String:
	var plain := "close" if door.is_open() else "open"
	if _is_free_roam():
		return plain
	if chapter > 1 or phase > Phase.HAS_SCREWDRIVER:
		return ""
	if _office_handle_broken and _is_office_door(door):
		if door.is_screwdriver_lodged():
			return "kick it"
		if _inv != null and _inv.has_item("screwdriver"):
			return "jam the screwdriver in"
	return plain


## Put an item you carry in your hand, so E just works without picking it in
## the hotbar first. False if you don't have it.
func _equip(item_id: String) -> bool:
	if _inv == null or not _inv.has_item(item_id):
		return false
	if str(_inv.get_selected_id()) != item_id:
		_inv.select_slot(_inv.get_items().find(item_id))
	return true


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

	if door.story_id == "startup":
		return _handle_startup_door(door)
	if door.story_id == "school_it" and not door.is_open():
		_burst_into_it()
		return false
	if door.story_id == "school_back" or door.story_id == "school_front":
		return _handle_school_door(door)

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
		_pry_door(door)
		return true

	if _is_office_door(door) and item_id == "keys" and _office_handle_broken:
		_toast("keys are inside, genius. thats the whole problem.")
		return true

	if (door == _main_door or door.story_id == "main_entrance") and item_id == "keys" \
			and phase == Phase.HAS_KEYS and chapter == 1:
		_begin_loop_reset(door)
		return true
	if (door == _main_door or door.story_id == "main_entrance") and item_id == "keys" \
			and phase == Phase.ENDING:
		door.set_locked_state(false)
		door.force_open()
		_clear_brief()
		_begin_escape_whiteout(door)
		return true

	return false


func _pry_door(door: Door) -> void:
	# Straight at the gap between the two leaves, from the side you stand on.
	var at := door.get_anchor_position()
	var to := _player.global_position - at
	var out := Vector3(signf(to.x), 0, 0) if absf(to.x) > absf(to.z) else Vector3(0, 0, signf(to.z))
	at.y = _player.global_position.y + 1.1
	if not await HandGame.play(self, "pry", null, Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at + out * 0.05)):
		return
	door.lodge_screwdriver()
	_set_brief("kick the office door — E")
	_on_screwdriver_tried()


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
	# The lock is gone with the handle: from now on it's just a door.
	_office_handle_broken = false
	for d in get_tree().get_nodes_in_group("office_door"):
		if d is Door:
			(d as Door).set_locked_state(false)
	if phase == Phase.HAS_SCREWDRIVER:
		phase = Phase.KEYS_INSIDE
		_place_office_keys(true)
		_set_brief("grab your keys — on the table by the couch")
		get_tree().create_timer(2.2).timeout.connect(
			func (): _toast("...nobody came. nobody's even awake."),
			CONNECT_ONE_SHOT
		)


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
		"mario":
			if _mario:
				_mario.call("interact")
		"martin":
			_talk_to_martin()
		"it_admin", "it_junior":
			_talk_to_it()
		"mr_t":
			_start_confrontation(true)


func _on_screwdriver_tried() -> void:
	## Mr. T isn't in the building at night (he's the finale). Just the clocks.
	if not _five_am_thought:
		_five_am_thought = true
		get_tree().create_timer(0.9).timeout.connect(
			func (): _toast("4:47. every clock in this building says 4:47. has for hours."),
			CONNECT_ONE_SHOT
		)


func on_item_picked(item_id: String) -> void:
	if item_id == "vacuum":
		_side["vac_taken"] = true
		if _quests:
			_quests.update("vacuum", "got it. bring it to petr (2nd floor, sablík do senátu).")
		if _quests and _quests.state("vacuum") == "active":
			_refresh_side_brief.call_deferred()   # the item lands in the inventory after this call
		return
	if _is_free_roam():
		return
	if item_id == "screwdriver":
		phase = Phase.HAS_SCREWDRIVER
		if _inv:
			_inv.set_bar_visible(true)
		_set_brief("back to your office — wedge the screwdriver in the door, then kick")
		_checkpoint()
	elif item_id == "cutter":
		_cutter_taken = true
		# Keep Patrik objective; cutter is optional for the good ending.
	elif item_id == "keys" and phase == Phase.ENDING:
		_set_brief("main door — use the keys and get out")
	elif item_id == "keys" and phase == Phase.KEYS_INSIDE:
		phase = Phase.HAS_KEYS
		_toast("there you are. okay. home.")
		_set_brief("go home — keys, main door")
		_checkpoint()


# --- Phase helpers ----------------------------------------------------------

func _begin_office_coding() -> void:
	## Mid-cutscene: dialogue, then the player types (_step_office_coding).
	if _work_started or phase != Phase.INTRO:
		return
	phase = Phase.IN_OFFICE_WORK
	_work_started = true
	_work_timer = 12.0
	_work_type_cd = 1.2
	_set_player_locked(true)
	# Canon: the keys go on the table by the couch, and that is where they stay.
	if _inv and _inv.has_item("keys"):
		_inv.remove_item("keys")
	if _inv:
		_inv.set_bar_visible(false)
	_place_office_keys(false)
	_set_brief("finish the ticket")
	_queue_lines([
		{"s": "you", "t": "keys on the table. always. or i lose them."},
		{"s": "you", "t": "one more ticket. then a cig. then home."},
		{"s": "you", "t": "the building hums. servers. pipes. something else."},
	])
	if _dialogue == null:
		_step_office_coding()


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
	_set_brief("go smoke — courtyard, out the back")
	_work_timer = 0.0
	_set_office_couch_enabled(true)
	_checkpoint()

func _handle_office_door(door: Door) -> bool:
	# After the handle breaks, never reopen without the screwdriver kick path.
	if _office_handle_broken:
		if door.is_screwdriver_lodged():
			return false  # kick path in Door.interact
		if _equip("screwdriver"):
			return try_use_item_on_door(door, "screwdriver", null)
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
	if chapter >= 2 and phase == Phase.ENDING and _inv and _inv.has_item("keys"):
		door.set_locked_state(false)
		door.force_open()
		_clear_brief()
		_begin_escape_whiteout(door)
		return true
	if _school_errand():
		if door.locked:
			_toast("...it opens. now it opens.")
			door.set_locked_state(false)
		return false
	if chapter >= 2:
		door.set_locked_state(true, "it doesn't budge. not locked. just... doesn't.")
		_toast("it doesn't budge. not locked. just... doesn't.")
		return true
	if phase == Phase.HAS_KEYS:
		if _equip("keys"):
			return try_use_item_on_door(door, "keys", _player)
		door.set_locked_state(true, "locked. keys.")
		_toast("locked. keys.")
		return true
	# After the boss: keys unlock escape. Don't swallow the interact before item use.
	if phase == Phase.ENDING:
		if _equip("keys"):
			return try_use_item_on_door(door, "keys", _player)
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


func try_use_selected_item(_who: Node) -> bool:
	if _is_free_roam():
		return false
	if phase != Phase.READY_TO_SMOKE or _smoking or not _in_courtyard():
		return false
	# Aiming at a door (or anything else)? Then E is for that, not for the cig.
	if _player != null and _player.can_interact():
		return false
	if not _equip("cigarettes"):
		return false
	_begin_smoke()
	return true


func _in_courtyard() -> bool:
	return _player_in_room(0, "courtyard")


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
	_checkpoint()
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
			_set_brief("E to smoke")
		return

	if phase == Phase.LOCKED_OUT:
		_update_petr_hunt_hints()

	if phase >= Phase.MET_PETR and not _thinkhome_hint_done and _player_in_room(0, "thinkhome"):
		_thinkhome_hint_done = true
		if phase >= Phase.MET_PETR:
			phase = Phase.THINKHOME_DONE
		_toast("no screwdriver. just that cutter on the desk. is that... blood?")
		_set_brief("ask patrik for a screwdriver — durgo aqua, room 5")
		_mark(2, "room_5")
		_checkpoint()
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
	if _was_in_courtyard_locked:
		_was_in_courtyard_locked = false
		_set_brief("talk to petr — sablík do senátu" if _floor2_petr_hint else "find someone who's still here — try the 2nd floor")
	if not _floor2_petr_hint and _player_floor() == 2:
		_floor2_petr_hint = true
		_toast("maybe SablikDoSenatu office?")
		_set_brief("talk to petr — sablík do senátu")
		_mark(2, "room_6b")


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
	_set_brief("go smoke — courtyard, out the back")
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
			# Mario's office: the music draws you there, the door must open.
			if fi == MarioQuest.OFFICE_FLOOR and _door_serves_room(d, fi, MarioQuest.OFFICE_ROOM):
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
		if fi == MarioQuest.OFFICE_FLOOR:
			var mario := _find_door_for_room(fi, MarioQuest.OFFICE_ROOM)
			if mario:
				mario.set_locked_state(false)


## Cellar: nobody has closed these properly in years. Some compartment doors
## hang open, a few are rusted shut; the stairwell door never locks.
func _dress_basement_doors() -> void:
	var floor_node := _get_floor_node(-1)
	if floor_node == null:
		return
	var doors: Array[Door] = []
	_collect_doors(floor_node, doors)
	for d in doors:
		if _is_stair_door(d, -1) or _door_serves_room(d, -1, CellarDressing.CLOCK_ROOM):
			d.set_locked_state(false)
			if not d.is_open():
				d.force_open()
			continue
		var r := _rng.randf()
		if r < 0.4:
			d.force_open()
		elif r < 0.62:
			d.set_locked_state(true, "rusted shut.")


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
	get_tree().create_timer(15.0).timeout.connect(_yard_knock, CONNECT_ONE_SHOT)
	get_tree().create_timer(24.0).timeout.connect(
		func ():
			if _smoking:
				_toast("okay last drag..."),
		CONNECT_ONE_SHOT
	)


func _update_mr_t_pressure() -> void:
	if _dread.chasing:
		return
	_ensure_mr_t_at_entrance()
	if not _mr_t_door_toast:
		_mr_t_door_toast = true
		_toast("someone at the door...")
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
	if chapter >= 2:
		_queue_lines([
			{"s": "Mr. T", "t": "you. what are you doing here at this hour?"},
			{"s": "you", "t": "leaving. it's morning. finally."},
			{"s": "Mr. T", "t": "the startup's door is wide open. somebody cut a box open. and the basement light's on."},
			{"s": "Mr. T", "t": "nobody leaves before i've done my round."},
		])
	else:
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
		_mr_t.call("set_approach_scale", 1.0)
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
			_mr_t.call("steer", _player.global_position - _mr_t.global_position, delta)
			if _boss_ai_timer <= 0.0:
				_start_boss_lunge()
		"lunge":
			_boss_ai_timer -= delta
			_step_boss_lunge(delta)
			if _boss_ai_timer <= 0.0 or _distance_to_mr_t() < 0.55:
				_boss_ai = "recover"
				_mr_t.call("play_locomotion", 0.0)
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
	_mr_t.call("steer", dir, delta)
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

	await _say([{"s": "you", "t": "..."}])

	if chapter < 2:
		_spawn_boss_keys(key_pos)
	_cleanup_boss_arena()
	phase = Phase.ENDING
	_set_brief("take the keys — escape through the main door" if chapter < 2 else "main door. get out.")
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
	_toast("grab the keys. main door. get out." if chapter < 2 else "4:48. the door's yours. go.")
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
		_ending.play_from_white(_escape_lines())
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
			_ending.play_from_white(_escape_lines())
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
	if chapter != 1 or phase >= Phase.CONFRONTATION or _smoking or _dialogue_busy:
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


## Hit by a car out on the street (Traffic).
func killed_by_car() -> void:
	phase = Phase.ENDING
	_clear_brief()
	_set_player_locked(true)
	_flash_hit_dim(Color(0.08, 0.0, 0.0, 0.95), 0.3)
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "thud", null, 4.0, 0.7)
	_show_phase_banner("you died")
	await get_tree().create_timer(0.8).timeout
	if _player and _player.has_method("reset_camera_fx"):
		_player.reset_camera_fx()
	if _ending:
		_ending.play(false, PackedStringArray([
			"headlights. a horn.",
			"then snow, very close to your face.",
			"the car doesn't stop.",
			"nobody does, at four in the morning.",
			"",
			"escape from arbes — you died",
		]), "YOU DIED")


# --- Dialogue ---------------------------------------------------------------

func _run_petr_dialogue(npc: Node) -> void:
	if chapter >= 2:
		if phase == Phase.CH2_WAKE:
			_run_petr_chapter_two(npc)
		elif phase >= Phase.CH2_MET_PETR and _petr_hand_in():
			pass
		else:
			_ask_petr()
		return
	if phase < Phase.LOCKED_OUT:
		_toast("he's deep in it. not now.")
		return
	if phase >= Phase.MET_PETR:
		_ask_petr()
		return
	npc.set_interactable(false)
	_queue_lines([
		{"s": "you", "t": "petr. main door keys — you got them?"},
		{"s": "Petr", "t": "...dude. i'm in the zone."},
		{"s": "you", "t": "the keys."},
		{"s": "Petr", "t": "mine? no. i'm not leaving before this deploys. what happened to yours?"},
		{"s": "you", "t": "mine are locked in. third floor. office."},
		{"s": "Petr", "t": "screwdriver opens that. patrik has one. durgo aqua, room five, down the hall."},
		{"s": "you", "t": "...okay."},
		{"s": "Petr", "t": "screwdriver opens that. patrik has one. durgo aqua, room five, down the hall."},
		{"s": "you", "t": "...you just said that."},
		{"s": "Petr", "t": "did i."},
	])
	_dialogue_queue.append({"s": "__SET_PETR__", "t": ""})


func _run_patrik_dialogue(npc: Node) -> void:
	if chapter >= 2:
		_patrik_chapter_two()
		return
	if phase < Phase.MET_PETR:
		_toast("someone sleeping. leave him.")
		return
	# Straight to Patrik without ThinkHome is fine: he has the screwdriver either way.
	if phase >= Phase.HAS_SCREWDRIVER:
		_toast("Patrik: go. before five.")
		return
	if _patrik_told:
		_toast("Patrik: ...drawers. grey. top one. zzz.")
		return
	npc.set_interactable(false)
	_queue_lines([
		{"s": "you", "t": "patrik. wake up."},
		{"s": "Patrik", "t": "...mmnh. what."},
		{"s": "you", "t": "keys. i locked mine inside the office."},
		{"s": "Patrik", "t": "hah. no. not mine. but — your office?"},
		{"s": "you", "t": "yeah."},
		{"s": "Patrik", "t": "screwdriver. jam it between the flights. kick hard."},
		{"s": "you", "t": "you have one?"},
		{"s": "Patrik", "t": "grey drawers, by my desk. top one. put it back."},
		{"s": "Patrik", "t": "go. what time is it... 4:47? huh. it's been quarter to five for an unhealthy amount of time."},
		{"s": "you", "t": "..."},
	])
	_dialogue_queue.append({"s": "__SET_PATRIK__", "t": ""})


## Camera on whoever the scene is with, even when "you" speak first.
func _focus_partner(lines: Array) -> void:
	for l in lines:
		if str(l["s"]) != "you":
			_dialogue.focus(str(l["s"]))
			return


func _queue_lines(lines: Array) -> void:
	if _dialogue:
		_focus_partner(lines)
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
		_toast("patrik... durgo aqua... screwdriver. okay.")
		_set_brief("ask patrik for a screwdriver — durgo aqua, 2nd floor, room 5")
		_mark(2, "room_5")
		_checkpoint()
		_pump_dialogue()
		return
	if speaker == "__SET_PATRIK__":
		if _dialogue and _dialogue.has_method("close"):
			_dialogue.close()
		_patrik_told = true
		phase = Phase.THINKHOME_DONE
		_thinkhome_hint_done = true
		_dialogue_busy = false
		if _patrik and _patrik.has_method("set_interactable"):
			_patrik.call("set_interactable", true)
		_set_player_locked(false)
		_set_brief("get the screwdriver — patrik's grey drawers, the top one")
		_checkpoint()
		_pump_dialogue()
		return
	if speaker == "__SET_PETR2__":
		if _dialogue and _dialogue.has_method("close"):
			_dialogue.close()
		phase = Phase.CH2_MET_PETR
		_dialogue_busy = false
		if _petr and _petr.has_method("set_interactable"):
			_petr.call("set_interactable", true)
		_set_player_locked(false)
		for qid in ["internet", "vacuum"]:
			_give_quest(qid)
		_side["mario_told"] = true
		_refresh_side_brief()
		_checkpoint()
		_pump_dialogue()
		return
	if speaker == "__CHOICE__":
		_dialogue_busy = false
		_show_confront_choices()
		return
	_set_player_locked(true)
	_dialogue.show_line(speaker, str(line.get("t", "")))


func _on_dialogue_line_finished() -> void:
	if _scene_lock:
		return   # an await-driven scene (_say / clock / loop) steps itself
	_dialogue_busy = false
	if _dialogue_queue.is_empty():
		if _dialogue and _dialogue.has_method("close"):
			_dialogue.close()
		if phase == Phase.IN_OFFICE_WORK and _work_timer > 0.0:
			# Stay locked; the laptop takes over.
			_step_office_coding()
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
	if chapter >= 2:
		choices.append({"id": "run", "label": "run for the door"})
	if chapter >= 2 or (_cutter_taken and _inv and _inv.has_item("cutter")):
		choices.append({"id": "attack", "label": "attack"})
		_set_brief("choose — apologize, or attack")
	else:
		_set_brief("choose — apologize")
	_dialogue.show_choices("Mr. T", "so. what now?", choices, true)


func _on_choice_made(choice_id: String) -> void:
	if _force_prompt_open:
		_force_prompt_open = false
		if _dialogue:
			_dialogue.close()
		_set_player_locked(false)
		if choice_id == "force_clock":
			_run_clock_hold(_master_clock, false)
		return
	if _petr_prompt_open:
		_petr_prompt_open = false
		if _dialogue:
			_dialogue.close()
		if choice_id == "petr_ask":
			var adv: Array = PETR_ADVICE.get(phase, ["go. before five. i mean it.", []])
			if phase == Phase.CH2_MET_PETR:
				adv = _side_advice()
			if (adv[1] as Array).size() == 2:
				_mark(int(adv[1][0]), str(adv[1][1]))
			_stuck_t = 0.0
			_queue_lines([
				{"s": "you", "t": "petr. what now?"},
				{"s": "Petr", "t": str(adv[0])},
			])
		else:
			_set_player_locked(false)
		return
	if _save_prompt_open:
		_save_prompt_open = false
		if _dialogue:
			_dialogue.close()
		_set_player_locked(false)
		if choice_id == "save":
			if _checkpoint():
				_toast("saved. couch remembers.")
		return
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
		return
	if choice_id == "run":
		_run_past_mr_t()


func _run_apologize_ending() -> void:
	await _say([
		{"s": "you", "t": "i only needed to finish. then the door... broke."},
		{"s": "Mr. T", "t": "a project. at this hour. you know the rules."},
		{"s": "Mr. T", "t": "go home. and don't come back."},
	])
	_play_bad_ending()


func _run_attack_boss() -> void:
	if _inv and not _inv.has_item("cutter"):
		# Chapter 2: you never picked it up this night... but it's in your pocket.
		_inv.give_item("cutter", true)
		_toast("the cutter's in my pocket. it came back with me.")
	await _say([{"s": "you", "t": "..."}, {"s": "you", "t": "no."}])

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

	await _say([{"s": "Mr. T", "t": "then we do this the hard way."}])
	_set_player_locked(true)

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
	for fi in range(-1, FLOOR_JSON.size()):
		var path: String = BASEMENT_JSON if fi < 0 else FLOOR_JSON[fi]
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
				"y": -3.6 if fi < 0 else fi * FLOOR_H,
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
	_mario = MARIO_SCRIPT.new()
	_mario.name = "MarioQuest"
	add_child(_mario)
	_mario.call("setup", self)
	var honza := Honza.new()
	honza.name = "Honza"
	honza.story = self
	add_child(honza)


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
			return Vector3(19.89, floor_i * FLOOR_H, 3.77)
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
	if y < -3.3:
		return -1   # cellar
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
	if text != _brief_text:
		# New objective = progress: forget the hint ladder and stale map rings.
		_stuck_t = 0.0
		_hint_level = 0
		if _quests:
			_quests.clear_marks()
	_brief_text = text
	if _quests:
		_quests.set_main_step(text)
	_pulse_brief_target(text)


func _clear_brief() -> void:
	_brief_text = ""
	if _quests:
		_quests.set_main_step("")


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


# --- Save / load -------------------------------------------------------------

func _offer_couch_save() -> void:
	if _dialogue == null or not _dialogue.has_method("show_confirm"):
		return
	if _dialogue.has_method("is_open") and _dialogue.is_open():
		return
	_save_prompt_open = true
	_set_player_locked(true)
	_dialogue.show_confirm("couch", "sit for a sec and save?", "save", "save", "not now")


## Write the save slot. Only at checkpoint phases: everything else is mid-beat.
func _checkpoint() -> bool:
	if _is_free_roam() or not SAVE_LABELS.has(phase):
		return false
	var sg := get_node_or_null("/root/SaveGame")
	if sg == null:
		return false
	return bool(sg.call("write", _snapshot()))


func _save_label() -> String:
	var n := _quests.done_count() if _quests else 0
	if phase == Phase.CH2_MET_PETR and n > 0:
		return "Petr's list %d/%d" % [n, QuestLog.SIDE_TOTAL]
	return str(SAVE_LABELS.get(phase, ""))


func _snapshot() -> Dictionary:
	var items: Array = []
	var selected := 0
	if _inv:
		items = Array(_inv.get_items())
		selected = items.find(str(_inv.get_selected_id())) if str(_inv.get_selected_id()) != "" else 0
	var p := _player.global_position if _player else Vector3.ZERO
	return {
		"chapter": chapter,
		"phase": phase,
		"label": _save_label(),
		"seed": _seed,
		"brief": _brief_text,
		"inventory": items,
		"selected": maxi(selected, 0),
		"player": {"pos": [p.x, p.y, p.z], "yaw": _player.rotation.y if _player else 0.0},
		"flags": {
			"cutter_taken": _cutter_taken,
			"thinkhome_hint_done": _thinkhome_hint_done,
			"patrik_thought_done": _patrik_thought_done,
			"patrik_told": _patrik_told,
			"floor2_petr_hint": _floor2_petr_hint,
			"was_in_courtyard_locked": _was_in_courtyard_locked,
			"side": _side.duplicate(),
			"scared": _scared.keys(),
			"phone": _phone.inbox.duplicate(),
		},
		"quests": _quests.to_dict() if _quests else {},
	}


## Fast-forward a fresh level to a saved checkpoint. Returns false if the save
## doesn't name a checkpoint phase (caller then starts a new game).
func _restore(data: Dictionary) -> bool:
	var ph := int(data.get("phase", -1))
	if not SAVE_LABELS.has(ph):
		return false
	phase = ph
	# The work cutscene is behind us.
	_office_prompted = true
	_work_started = true
	_set_office_couch_enabled(true)

	var flags: Dictionary = data.get("flags", {})
	_cutter_taken = bool(flags.get("cutter_taken", false))
	_thinkhome_hint_done = bool(flags.get("thinkhome_hint_done", false)) or ph >= Phase.THINKHOME_DONE
	_patrik_thought_done = bool(flags.get("patrik_thought_done", false))
	_patrik_told = bool(flags.get("patrik_told", false))
	if ph >= Phase.HAS_SCREWDRIVER or chapter >= 2:
		_open_drawer(false)
	if chapter == 1 and ph < Phase.HAS_KEYS:
		_place_office_keys(false)
	_floor2_petr_hint = bool(flags.get("floor2_petr_hint", false))
	_was_in_courtyard_locked = bool(flags.get("was_in_courtyard_locked", false))
	if _cutter_taken and is_instance_valid(_cutter_pickup):
		_cutter_pickup.queue_free()
		_cutter_pickup = null

	# After the smoke the office handle is dead and the door sealed — until
	# it's kicked in (chapter 1 keys phase) or the night starts over.
	if chapter == 1 and ph >= Phase.LOCKED_OUT and ph < Phase.KEYS_INSIDE:
		_office_handle_broken = true
		_seal_office_doors()
	elif chapter == 1 and ph >= Phase.KEYS_INSIDE:
		for d in get_tree().get_nodes_in_group("office_door"):
			if d is Door:
				(d as Door).force_open()

	if _inv:
		_inv.clear()
		var items: Array = data.get("inventory", [])
		for i in items.size():
			var id := str(items[i])
			if id != "":
				_inv.give_item(id, false, i)
		_inv.select_slot(int(data.get("selected", 0)))
		_inv.set_bar_visible(ph >= Phase.LOCKED_OUT)

	if _quests:
		_quests.from_dict(data.get("quests", {}))
	_side = (flags.get("side", {}) as Dictionary).duplicate()
	_phone.inbox = (flags.get("phone", []) as Array).duplicate()
	for k in flags.get("scared", []):
		_scared[k] = true
	_apply_side_state()
	if chapter >= 2 and ph == Phase.MR_T_PRESSURE:
		_apply_morning(false)
	# Same objective as before → _set_brief keeps the restored map rings.
	_brief_text = str(data.get("brief", ""))

	var pl: Dictionary = data.get("player", {})
	var pos: Array = pl.get("pos", [])
	if _player and pos.size() == 3:
		_player.global_position = Vector3(float(pos[0]), float(pos[1]) + 0.05, float(pos[2]))
		_player.rotation.y = float(pl.get("yaw", 0.0))
		_player.velocity = Vector3.ZERO
		if _player.has_method("_cache_spawn"):
			_player.call("_cache_spawn")

	return true


# --- Hints / Petr as guide ------------------------------------------------------

## Too long without progress → a thought nudges you. First vague, then
## concrete with a ring on the map (M). Never during scripted beats.
func _update_stuck_hints(delta: float) -> void:
	if not HINTS.has(phase) or _hint_level >= HINT_AFTER.size():
		return
	if _player_locked:
		return
	_stuck_t += delta
	if _stuck_t < float(HINT_AFTER[_hint_level]):
		return
	var h: Array = HINTS[phase]
	_toast(str(h[_hint_level]))
	if _hint_level == 1 and (h[2] as Array).size() == 2:
		_mark(int(h[2][0]), str(h[2][1]))
	_hint_level += 1


var _guide_t := 0.0

## Twice a second: light up what the current step needs (and nothing else), put
## the prompt by the crosshair, say how to get there and ring it on the map.
## Reads only the story's state, so it is right after a load as well.
func _sync_guidance(delta: float) -> void:
	_guide_t -= delta
	if _guide_t > 0.0 or _is_free_roam() or _level == null or HandGame.running(self):
		return
	_guide_t = 0.4
	var st := func (id: String) -> String: return _quests.state(id) if _quests else ""
	var keys := _level.get_node_or_null("OfficeKeys") as Node3D
	var net := _level.get_node_or_null("NetBox") as StoryProp
	var pad := _level.get_node_or_null("StartupKeypad") as Node3D
	var plug: bool = _school_errand() and not bool(_side.get("net_fixed", false))
	var can: bool = st.call("startup") == "active" and not bool(_side.get("energy_taken", false))
	var inside: bool = bool(_side.get("startup_open", false))
	var drawer: bool = chapter == 1 and _patrik_told and phase == Phase.THINKHOME_DONE
	var opened: bool = _drawer != null and _drawer.has_meta("open")
	QuestHighlight.apply(keys, phase == Phase.KEYS_INSIDE)
	QuestHighlight.apply(net, plug and _has_switch(), 0.45)
	var burnt: bool = bool(_side.get("servers_burnt", false))
	var burn: bool = plug and bool(_side.get("it_asked", false)) and not burnt
	var grab: bool = plug and burnt and not _has_switch()
	QuestHighlight.apply(_wires, burn, 0.4)
	QuestHighlight.apply(_it_switch, grab, 0.25)
	_wires.hint = "set it on fire" if burn else ""
	_it_switch.hint = "take the switch" if grab else ""
	QuestHighlight.apply(pad, can and not inside)
	QuestHighlight.apply(_can_box, can and inside, 0.5)
	if is_instance_valid(_vac_pickup):
		QuestHighlight.apply(_vac_pickup, st.call("vacuum") == "active", 0.75)
	QuestHighlight.apply(_drawer, drawer and not opened, 0.8)
	if _tray:
		QuestHighlight.apply(_tray.get_node_or_null("Screwdriver") as Node3D, drawer)
	for d in _school_doors:
		_school_doors[d].hint = _school_door_hint(d) if _school_errand() else ""
	for bin: StoryProp in get_tree().get_nodes_in_group("school_bins"):
		var dig := plug and not bin.has_meta("dug") and not _has_clip() and not bool(_side.get("school_open", false))
		QuestHighlight.apply(bin, dig and bool(_side.get("school_tried", false)), 1.35)
		bin.hint = "dig through it" if dig else ""
	if net:
		net.hint = ("put the switch in" if _has_switch() else "look inside") if plug else ""
	if _drawer:
		_drawer.hint = ("look through the drawer" if opened else "open the top drawer") if drawer else ""
	if _can_spot:
		_can_spot.hint = ("take a can" if _can_box.has_meta("open") else "cut the box open") if can else ""
	if _startup_door:
		_startup_door.hint = "try a code" if can and not inside else ""
	if _office_door:
		_office_door.hint = "wedge the screwdriver in" if phase == Phase.HAS_SCREWDRIVER else ""
	if _main_door:
		_main_door.hint = "unlock it" if phase == Phase.HAS_KEYS and _inv and _inv.has_item("keys") else ""
		if plug and not _main_door.is_open():
			_main_door.hint = "open"

	var target := _guide_target()
	if _quests:
		_quests.where = _where_words(target)
	if target.size() == 2 and _brief_text != "":
		_mark(int(target[0]), str(target[1]))


## [floor, room] of the current step, or [] when there is nowhere to send you.
func _guide_target() -> Array:
	if phase == Phase.MR_T_PRESSURE or phase == Phase.ENDING:
		return [3, "room_1"] if _dread.chasing else [0, "entrance"]
	if phase == Phase.CH2_MET_PETR:
		return _side_step()[1]
	return (HINTS[phase][2] as Array) if HINTS.has(phase) else []


func _where_words(target: Array) -> String:
	if target.size() != 2 or _player == null:
		return ""
	var errand := phase == Phase.CH2_MET_PETR and target == SCHOOL_MARK
	if errand and SchoolInside.contains(_player.global_position):
		return "in here. the stairs and both corridors start in the hall with the mosaic."
	if errand and MapZones.outside(_player):
		return "sspš, the red one on the map (M)."
	if errand:
		return "out the main door, right along the row, round the corner, down preslova."
	if MapZones.outside(_player):
		return "back at arbes. it's on the map (M)."
	if _player_in_room(int(target[0]), str(target[1])):
		return "right here."
	var up := int(target[0]) - _player_floor()
	if up == 0:
		return "on this floor. circled on the map (M)."
	return "%d floor%s %s. it's circled on the map (M)." % [absi(up), "" if absi(up) == 1 else "s", "up" if up > 0 else "down"]


func _mark(floor_i: int, room_id: String) -> void:
	if _quests:
		_quests.add_mark(floor_i, room_id)


func _ask_petr() -> void:
	if _dialogue == null or not _dialogue.has_method("show_choices"):
		return
	if _dialogue.has_method("is_open") and _dialogue.is_open():
		return
	_petr_prompt_open = true
	_set_player_locked(true)
	_dialogue.show_choices("Petr", "yo. what's up?", [
		{"id": "petr_ask", "label": "what now?"},
		{"id": "petr_bye", "label": "nothing"},
	])


# --- Chapter 1 ending: the keys, the main door, 4:47 ----------------------------

const MAIN_SCENE := "res://scenes/Main.tscn"


## They lie on the low table by the couch from the moment you sit down to work;
## you only get to take them once the door is kicked in.
func _place_office_keys(ready: bool) -> void:
	var pickup := _level.get_node_or_null("OfficeKeys") as PickupItem
	if pickup == null:
		pickup = PICKUP_SCRIPT.new()
		pickup.name = "OfficeKeys"
		_level.add_child(pickup)
		var at := _room_center(3, "room_1") + Vector3(0, 0.03, 0)
		var room := _get_room_node(3, "room_1")
		var couch := room.find_child("Couch*", true, false) as Node3D if room else null
		if couch:   # RoomFurnish puts the table (0.42 high) 1.05 m in front of it
			at = couch.global_position + couch.global_basis.z.normalized() * 1.0 + couch.global_basis.x.normalized() * 0.22 + Vector3(0, 0.425, 0)
		pickup.global_position = at
		pickup.rotation.y = 0.6
		pickup.setup("keys", "my keys. right where i left them.")
	pickup.not_yet = "" if ready else "they stay here. i'm only going for a cig."


func _begin_loop_reset(door: Door) -> void:
	phase = Phase.LOOP_RESET
	_set_player_locked(true)
	_clear_brief()
	if _inv and _inv.has_method("set_bar_visible"):
		_inv.set_bar_visible(false)
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "latch", door, -2.0, 0.9)
	_toast("it turns. finally.")
	if door:
		var look := _door_world_pos(door)
		look.y = _player.global_position.y + 1.4
		_cinematic_look(look, 0.6)
	await get_tree().create_timer(1.3).timeout
	if _dialogue:
		_dialogue_busy = true
		_scene_lock = true
		_dialogue.show_line("you", "...what time is it.")
		await _dialogue.line_finished
		_dialogue.close()
		_dialogue_busy = false
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.35)
	_flash_hit_dim(Color(0.95, 0.93, 0.88, 0.9), 1.2)

	# Chapter 2 starts fresh: same night, new seed, only the keys in your pocket.
	var data := {
		"chapter": 2,
		"phase": Phase.CH2_WAKE,
		"label": str(SAVE_LABELS[Phase.CH2_WAKE]),
		"seed": randi(),
		"fresh": true,
		"brief": "",
		"inventory": ["keys", "", "", ""],
		"selected": 0,
		"flags": {},
		"quests": {},
	}
	var sg := get_node_or_null("/root/SaveGame")
	if sg:
		sg.call("write", data, false)
		sg.set("pending", data)
	var loading := get_node_or_null("/root/Loading")
	if loading and loading.has_method("cut"):
		loading.call("cut", MAIN_SCENE, PackedStringArray(["4:47", "", "chapter 2", "again"]))
	else:
		get_tree().change_scene_to_file(MAIN_SCENE)


# --- Chapter 2 ---------------------------------------------------------------------

var _flicker: Array = []


func _apply_chapter_two_world() -> void:
	## Same building, more wrong: the street door won't open, lights stutter.
	if _main_door:
		_main_door.force_close(true, "it doesn't budge. not locked. just... doesn't.")
	get_tree().create_timer(1.5).timeout.connect(_collect_flicker_lights, CONNECT_ONE_SHOT)


func _start_chapter_two(_save: Dictionary) -> void:
	phase = Phase.CH2_WAKE
	_office_prompted = true
	_work_started = true
	_set_office_couch_enabled(true)
	if _inv:
		_inv.clear()
		_inv.give_item("keys", false, 0)
		_inv.select_slot(0)
		_inv.set_bar_visible(true)
	_place_player_by_couch()
	_set_player_locked(true)
	await _wait_for_reveal()
	_set_player_locked(false)
	set_process(true)
	_toast("...the couch?")
	await get_tree().create_timer(2.6).timeout
	_toast("the ticket's open again. same line. same bug.")
	await get_tree().create_timer(3.0).timeout
	_toast("and it's dark again. it was getting light.")
	_refresh_side_brief()
	_checkpoint()


func _place_player_by_couch() -> void:
	if _player == null:
		return
	var p := _room_center(3, "room_1")
	var face := Vector3(0, 0, 1)
	if _office_couch and is_instance_valid(_office_couch):
		face = _office_couch.global_transform.basis.z
		face.y = 0.0
		face = face.normalized()
		p = _office_couch.global_position + face * 1.1
	p.y = 3.0 * FLOOR_H + 0.05
	_player.global_position = p
	_player.rotation.y = atan2(-face.x, -face.z)
	_player.velocity = Vector3.ZERO
	if _player.has_method("_cache_spawn"):
		_player.call("_cache_spawn")


func _run_petr_chapter_two(npc: Node) -> void:
	npc.set_interactable(false)
	_queue_lines([
		{"s": "you", "t": "petr."},
		{"s": "Petr", "t": "oh hey. what are you doing here? when did you even come in?"},
		{"s": "you", "t": "...we talked an hour ago. you sent me to patrik for a screwdriver."},
		{"s": "Petr", "t": "did i? man, i've been glued to this couch all night. must've been half asleep."},
		{"s": "you", "t": "what time is it?"},
		{"s": "Petr", "t": "4:47. says the laptop, says the wall, says everything. timeservers must be down."},
		{"s": "Petr", "t": "listen, since you're up. my net's dead. the switch in the basement burned out. sspš, the school round the corner on preslova, their it department has a shelf full of them. get me one."},
		{"s": "Petr", "t": "and the building's vacuum walked off again. yellow one. i do the floors at two, can't do floors without it."},
		{"s": "you", "t": "...anything else?"},
		{"s": "Petr", "t": "nah. bring stuff back here, i'm not going anywhere."},
		{"s": "Petr", "t": "oh — check on patrik next door, durgo aqua. he's been mumbling in his sleep for an hour."},
		{"s": "Petr", "t": "and that idiot mario in room nine's blasting his music again. i can feel the bass through the floor."},
		{"s": "Petr", "t": "go over there and tell him. he'll rope you into something, he always does."},
	])
	_dialogue_queue.append({"s": "__SET_PETR2__", "t": ""})


func _collect_flicker_lights() -> void:
	_flicker.clear()
	for fi in [0, 1, 2, 3]:
		var fnode := _get_floor_node(fi)
		if fnode == null:
			continue
		for l in fnode.find_children("*", "Light3D", true, false):
			if (l is OmniLight3D or l is SpotLight3D) and _rng.randf() < 0.22:
				_flicker.append({"l": l, "e": (l as Light3D).light_energy,
					"t": _rng.randf_range(1.0, 12.0), "burst": 0.0})


func _update_flicker(delta: float) -> void:
	for f in _flicker:
		var l := f["l"] as Light3D
		if not is_instance_valid(l):
			continue
		if float(f["burst"]) > 0.0:
			f["burst"] = float(f["burst"]) - delta
			l.light_energy = float(f["e"]) * (0.06 if randf() < 0.45 else 1.0)
			if float(f["burst"]) <= 0.0:
				l.light_energy = float(f["e"])
		else:
			f["t"] = float(f["t"]) - delta
			if float(f["t"]) <= 0.0:
				f["e"] = l.light_energy
				f["burst"] = randf_range(0.2, 1.1)
				f["t"] = randf_range(4.0, 16.0)


# --- Clocks ------------------------------------------------------------------------

var _master_clock: Node3D
var _mclock_hands: Array = []   # [hour pivot, minute pivot]
var _wall_hands: Array = []
const HOUR_DEG := (4.0 + 47.0 / 60.0) * 30.0
const MINUTE_DEG := 47.0 * 6.0


func _setup_clocks() -> void:
	_build_master_clock()
	# Your office: a wall clock stuck like all the others.
	_build_wall_clock(Vector3(16.12 + 0.14, 3.0 * FLOOR_H + 2.4, 27.2), Vector3(1, 0, 0))


func _clock_mat(key: String, col: Color, rough: float, spec: float, tex := "") -> ShaderMaterial:
	return RoomFurnish._m("clock_" + key, col, tex, rough, spec)


func _box_mesh(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _disc_mesh(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 24
	mi.mesh = cm
	mi.position = pos
	mi.rotation.x = PI * 0.5   # axis along local z: the disc faces +z
	mi.material_override = mat
	parent.add_child(mi)
	return mi


## A face at `center` (facing +z of `parent`) stuck at 4:47. Returns the pivots.
func _clock_face(parent: Node3D, center: Vector3, r: float) -> Array:
	var face := _clock_mat("face", Color(0.86, 0.83, 0.74), 0.6, 0.2)
	var dark := _clock_mat("ink", Color(0.06, 0.05, 0.05), 0.5, 0.3)
	_disc_mesh(parent, r, 0.03, center, face)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var tick := _box_mesh(parent, Vector3(r * 0.05, r * (0.16 if i % 3 == 0 else 0.1), 0.006),
			center + Vector3(sin(a) * r * 0.82, cos(a) * r * 0.82, 0.016), dark)
		tick.rotation.z = -a
	var hp := Node3D.new()
	hp.position = center + Vector3(0, 0, 0.02)
	parent.add_child(hp)
	_box_mesh(hp, Vector3(r * 0.08, r * 0.52, 0.008), Vector3(0, r * 0.26, 0), dark)
	hp.rotation.z = -deg_to_rad(HOUR_DEG)
	var mp := Node3D.new()
	mp.position = center + Vector3(0, 0, 0.028)
	parent.add_child(mp)
	_box_mesh(mp, Vector3(r * 0.05, r * 0.8, 0.008), Vector3(0, r * 0.4, 0), dark)
	mp.rotation.z = -deg_to_rad(MINUTE_DEG)
	return [hp, mp]


func _build_wall_clock(pos: Vector3, facing: Vector3) -> void:
	var root := Node3D.new()
	root.name = "WallClock"
	_level.add_child(root)
	root.global_position = pos
	root.rotation.y = atan2(facing.x, facing.z)
	_disc_mesh(root, 0.2, 0.05, Vector3(0, 0, -0.01), _clock_mat("rim", Color(0.12, 0.11, 0.1), 0.5, 0.3))
	_wall_hands = _clock_face(root, Vector3(0, 0, 0.012), 0.175)


func _build_master_clock() -> void:
	var room := _get_room_node(-1, CellarDressing.CLOCK_ROOM)
	if room == null:
		return
	var floor_y := float(room.get_meta("floor_y", -3.6))
	var prop: Node3D = StoryProp.new()
	prop.name = "MasterClock"
	_level.add_child(prop)
	prop.global_position = Vector3(CellarDressing.CLOCK_POS.x, floor_y, CellarDressing.CLOCK_POS.z)
	prop.call("setup", "master_clock", Vector3(1.2, 2.3, 0.6), Vector3(0, 1.15, 0))
	_master_clock = prop
	var wood := _clock_mat("wood", Color(0.3, 0.19, 0.11), 0.7, 0.2, "res://assets/textures/furniture/desk_wood_brown.png")
	var brass := _clock_mat("brass", Color(0.6, 0.46, 0.2), 0.35, 0.7)
	var glass := _clock_mat("glass", Color(0.04, 0.05, 0.05), 0.15, 0.8)
	_box_mesh(prop, Vector3(1.22, 0.14, 0.58), Vector3(0, 0.07, 0), wood)          # plinth
	_box_mesh(prop, Vector3(1.08, 2.1, 0.48), Vector3(0, 1.19, 0), wood)          # body
	_box_mesh(prop, Vector3(1.26, 0.16, 0.6), Vector3(0, 2.32, 0), wood)          # crown
	_box_mesh(prop, Vector3(0.52, 0.86, 0.02), Vector3(0, 0.78, 0.245), glass)    # pendulum window
	_box_mesh(prop, Vector3(0.025, 0.55, 0.012), Vector3(0, 0.88, 0.25), brass)   # rod
	_disc_mesh(prop, 0.1, 0.02, Vector3(0, 0.56, 0.255), brass)                   # bob
	_disc_mesh(prop, 0.39, 0.03, Vector3(0, 1.66, 0.245), brass)                  # bezel
	_box_mesh(prop, Vector3(0.34, 0.07, 0.012), Vector3(0, 1.2, 0.248), brass)    # maker's plate
	var lever := _box_mesh(prop, Vector3(0.05, 0.4, 0.05), Vector3(0.6, 1.25, 0.08), brass)
	lever.rotation.z = 0.35
	_mclock_hands = _clock_face(prop, Vector3(0, 1.66, 0.262), 0.35)


func on_prop_interact(prop_id: String, prop: Node) -> void:
	if _is_free_roam():
		return
	if prop_id == "cupboard":
		if _sablik:
			_sablik.hide_in(prop)
		return
	if prop_id != "master_clock":
		on_prop_side(prop_id, prop)
		return
	if _dialogue_busy or (_dialogue and _dialogue.has_method("is_open") and _dialogue.is_open()):
		return
	if chapter < 2 or phase < Phase.CH2_CLOCK_FOUND:
		_toast("an old clock cabinet. ARBES 1931. stopped at 4:47.")
		return
	if phase != Phase.CH2_CLOCK_FOUND:
		_toast("4:48. it's holding.")
		return
	_run_clock_hold(prop as Node3D, true)


# --- Side quests (chapter 2) -------------------------------------------------------

const STARTUP_ROOM := [1, "room_9"]
const NET_ROOMS := ["room_9", "room_8", "room_6", "room_10", "room_4", "room_3", "room_2", "room_1"]
const VAC_ROOMS := [
	[1, "room_2"], [1, "room_3"], [1, "room_4"], [1, "room_7"], [1, "room_8"], [1, "room_10"],
	[2, "room_2"], [2, "room_3"], [2, "room_4"], [2, "room_7"], [2, "room_8"], [2, "room_10"],
	[3, "room_2"], [3, "room_3"], [3, "room_6"], [3, "room_8"], [3, "room_10"],
]   # floors 1–3 only: nobody vacuums the basement
const FLOOR_WORDS := {-1: "the basement", 0: "the ground floor", 1: "the 1st floor", 2: "the 2nd floor", 3: "the 3rd floor"}

var _scene_lock := false
var _side := {}            # school_bolted, school_tried, school_open, school_unbolted, it_asked, servers_burnt, martin_met, net_fixed, vac_taken, vac_given, startup_open, energy_taken, patrik_awake
var _net_room := ""        # in the basement
var _vac_spot: Array = []  # [floor, room]
var _net_led: MeshInstance3D
var _net_light: OmniLight3D
var _net_switch: Node3D
var _vac_pickup: Node3D
var _startup_door: Door
var _can_spot: StoryProp   # the trolley you press E on
var _can_box: Node3D       # the box on it


func _setup_side_quests() -> void:
	var srng := RandomNumberGenerator.new()
	srng.seed = hash("%d/side" % _seed)
	_net_room = str(NET_ROOMS[srng.randi() % NET_ROOMS.size()])
	_vac_spot = VAC_ROOMS[srng.randi() % VAC_ROOMS.size()]
	# Dressing runs after us; drop its placeholder colliders once it's done.
	get_tree().create_timer(1.0).timeout.connect(func ():
		for n in get_tree().get_nodes_in_group("story_reserve"):
			n.queue_free(), CONNECT_ONE_SHOT)
	_setup_school()
	_build_net_box()
	_build_drawers()
	_setup_startup()
	if chapter >= 2:
		_spawn_vacuum()


func _apply_side_state() -> void:
	if bool(_side.get("net_fixed", false)):
		_set_net_led(true)
	elif bool(_side.get("servers_burnt", false)):
		_set_school_burning()
	_it_switch.visible = not bool(_side.get("net_fixed", false)) and not _has_switch()
	for k in [["school_open", "school_back"], ["school_unbolted", "school_front"]]:
		if bool(_side.get(k[0], false)):
			_school_doors[k[1]].set_locked_state(false)
	if bool(_side.get("vac_taken", false)) and is_instance_valid(_vac_pickup):
		_vac_pickup.queue_free()
		_vac_pickup = null
	if bool(_side.get("startup_open", false)) and _startup_door:
		_startup_door.set_locked_state(false)
		_startup_door.force_open()
	if bool(_side.get("energy_taken", false)):
		HandGame.open_box(_can_box, false)
	if bool(_side.get("patrik_awake", false)):
		_set_patrik_awake()
	if _mario:
		_mario.call("restore", _side)


func _side_done(id: String) -> void:
	if _quests == null:
		return
	_quests.complete(id)
	_refresh_side_brief()
	_checkpoint()
	if _quests.done_count() >= QuestLog.SIDE_TOTAL:
		_all_unstuck()


## The HUD objective while chapter 2's quests are open: always the next real
## step, so it moves on as soon as something changes (can taken, Patrik woken,
## cable plugged, vacuum found) instead of sticking to whoever spoke last.
## The only place that decides it, whatever order the player does things in.
func _side_brief() -> String:
	return str(_side_step()[0])


## [objective text, [floor, room]]
func _side_step() -> Array:
	var st := func (id: String) -> String: return _quests.state(id) if _quests else ""
	var has_can: bool = _inv != null and _inv.has_item("energy")
	if _mario and bool(_mario.call("active")):
		return [str(_mario.call("brief")), [2, "room_9"] if str(_side.get("mario", "")) == "down" else []]
	match phase:
		Phase.CH2_CLOCK_FOUND:
			return ["the master clock — basement, far end", [-1, CellarDressing.CLOCK_ROOM]]
		Phase.MR_T_PRESSURE:
			if _dread.chasing:
				return ["RUN. my office, 3rd floor", [3, "room_1"]]
			return ["4:48 — get out. main door, ground floor", [0, "entrance"]]
	if phase == Phase.CH2_MET_PETR and _quests and _quests.done_count() >= QuestLog.SIDE_TOTAL:
		return ["the clocks — ask mario, room 9", [2, "room_9"]]
	if st.call("patrik") == "active" and has_can:
		return ["wake patrik — 2nd floor, room 5: E on him", [2, "room_5"]]
	if st.call("startup") == "active" and not bool(_side.get("energy_taken", false)):
		return ["cut the box of cans open — GRINDSET, trolley by the left wall" if bool(_side.get("startup_open", false)) else "get an energy drink — GRINDSET, keypad on the door", STARTUP_ROOM]
	if phase == Phase.CH2_WAKE:
		return ["something's wrong — find petr", [2, "room_6b"]]
	if st.call("internet") == "active":
		if bool(_side.get("net_fixed", false)):
			return ["tell petr his net's back — sablík do senátu", [2, "room_6b"]]
		return [_school_step(), [-1, _net_room] if _has_switch() else SCHOOL_MARK]
	if st.call("vacuum") == "active":
		if _inv != null and _inv.has_item("vacuum"):
			return ["bring the vacuum to petr — sablík do senátu", [2, "room_6b"]]
		return ["find the yellow vacuum — %s" % _vac_where(), _vac_spot]
	if st.call("patrik") == "":
		return ["check on patrik — durgo aqua, room 5", [2, "room_5"]]
	if st.call("mario") == "":
		return ["mario's blasting music — room 9", [2, "room_9"]]
	if st.call("patrik") == "active":
		return ["wake patrik — he needs an energy drink", STARTUP_ROOM]
	return ["", []]


func _refresh_side_brief() -> void:
	if chapter < 2 or _quests == null:
		return
	if _school_errand() and not bool(_side.get("net_fixed", false)):
		_quests.update("internet", _school_step())
	var b := _side_brief()
	if b != "":
		_set_brief(b)


func _all_unstuck() -> void:
	await get_tree().create_timer(2.2).timeout
	if phase != Phase.CH2_MET_PETR or _dialogue_busy:
		return   # already telling him, or haven't met him yet
	_toast("that's petr's whole list. back to him.")
	_mark(2, "room_6b")
	_checkpoint()


## Await-driven dialogue: one line after another, player held still.
func _say(lines: Array) -> void:
	if _dialogue == null:
		return
	_scene_lock = true
	_dialogue_busy = true
	_set_player_locked(true)
	_focus_partner(lines)
	for l in lines:
		_dialogue.show_line(str(l["s"]), str(l["t"]))
		await _dialogue.line_finished
	_dialogue.close()
	_dialogue_busy = false
	_scene_lock = false
	_set_player_locked(false)


func _side_advice() -> Array:
	var st := func (id: String) -> String: return _quests.state(id) if _quests else ""
	if st.call("internet") == "active" and not bool(_side.get("net_fixed", false)):
		if _has_switch():
			return ["you got one? it goes in the box in the basement. grey one, red light.", [-1, _net_room]]
		if bool(_side.get("servers_burnt", false)):
			return ["why do i smell smoke. ...did you get the switch?", SCHOOL_MARK]
		if bool(_side.get("it_asked", false)):
			return ["they told you to fuck off? yeah. that's it for you. they only ever leave that room when the servers go down.", SCHOOL_MARK]
		if bool(_side.get("school_tried", false)) and not bool(_side.get("school_open", false)):
			return ["the back door? that lock's older than the school. bend a paper clip. it's a school, their bins are full of them.", SCHOOL_MARK]
		return ["a switch. sspš, round the corner on preslova, third floor, it department. front door's bolted at night. go through NEXT ZONE, that gets you in their courtyard.", SCHOOL_MARK]
	if st.call("vacuum") == "active" and not bool(_side.get("vac_taken", false)):
		return ["the vacuum. somebody heard it bumping around on %s. don't ask me why." % _vac_where(),
			[int(_vac_spot[0]), str(_vac_spot[1])]]
	if st.call("patrik") == "":
		return ["go check on patrik. durgo aqua, next door. he keeps mumbling something.", [2, "room_5"]]
	if st.call("mario") == "":
		return ["that idiot mario. room nine, blasting music all night. go over there and make him turn it down.", [2, "room_9"]]
	if st.call("mario") == "active":
		return ["mario dragged you onto the roof? classic. just don't let him climb anything.", [2, "room_9"]]
	if st.call("startup") == "active" and not bool(_side.get("energy_taken", false)):
		return ["GRINDSET. 1st floor, west end. keypad. their codes are always something dumb.", [1, "room_9"]]
	if st.call("patrik") == "active":
		if _inv and _inv.has_item("energy"):
			return ["you've got a can? crack it right under his nose.", [2, "room_5"]]
		return ["patrik. room five, next door. good luck waking him.", [2, "room_5"]]
	if _quests and _quests.done_count() >= QuestLog.SIDE_TOTAL and phase == Phase.CH2_MET_PETR:
		return ["that's everything, thanks. the clocks? timeservers, i'm telling you. ask mario if you don't believe me, he knows this building.", [2, "room_9"]]
	return ["that's everything i needed. thanks.", []]


func _give_quest(id: String) -> void:
	if _quests == null:
		return
	for q in SIDE_QUESTS:
		if str(q[0]) == id:
			_quests.start(id, str(q[1]), str(q[2]), str(q[3]))
			if id == "vacuum" and bool(_side.get("vac_taken", false)):
				_quests.update("vacuum", "got it already. bring it to petr (2nd floor, sablík do senátu).")
			elif id == "vacuum":
				_quests.update("vacuum", "find the yellow vacuum — %s. bring it to petr (2nd floor)." % _vac_where())


func _vac_where() -> String:
	return "%s, room %s. the light's on in there" % [FLOOR_WORDS.get(int(_vac_spot[0]), "some floor"), str(_vac_spot[1]).trim_prefix("room_")]


# Internet: the switch in the cellar is dead and SSPŠ's IT has spares. The front
# door is bolted, so: through NEXT ZONE into the court, a paper clip out of the
# bins, the back door. IT (third floor) tells you to fuck off; with their server
# room (ground floor) on fire they leave, and the switch goes into the cellar box.
# (Doors, bins and rooms: SchoolInside, SchoolCourt.)

const SCHOOL_MARK := [0, "entrance"]       # the house plan has no school: it rings the way out
const BIN_JUNK := ["pizza boxes. all pizza boxes.", "somebody's homework. a D. fair.", "wet. why is it wet.",
	"energy drink cans. so that's where they go.", "a whole keyboard. no clip."]
var _school_doors := {}      # story id -> Door
var _wires: StoryProp        # in the server room
var _it_switch: StoryProp    # on IT's shelf
var _it_people: Array[Node3D] = []
var _sablik: Sablik          # walks the corridors once IT has said no
var _fire: Node3D


func _setup_school() -> void:
	for d: Door in get_tree().get_nodes_in_group("level_doors"):
		if d.story_id in ["school_back", "school_front", "next_zone"]:
			_school_doors[d.story_id] = d
	for b in _level.find_children("SchoolBin*", "", true, false):
		b.add_to_group("school_bins")
	var school := (_school_doors["school_back"] as Door).get_parent() as Node3D
	_wires = _school_prop(school, "ServerWires", "server_wires", SchoolInside.wires_spot(), Vector3(0.7, 0.6, 0.12))
	for i in 14:      # what you hold the lighter to
		ItemModels.segment(_wires, Vector3(-0.26 + i * 0.04, 0.25, -0.03), Vector3(-0.28 + i * 0.043, -0.12 - 0.05 * (i % 4), 0.02), 0.012, 0.012,
			ItemModels.mat("wire%d" % (i % 3), [Color(0.6, 0.12, 0.1), Color(0.12, 0.35, 0.65), Color(0.6, 0.5, 0.12)][i % 3], false))
	_it_switch = _school_prop(school, "ItSwitch", "it_switch", SchoolInside.shelf_spot(), Vector3(0.5, 0.3, 0.45))
	_it_switch.add_child(ItemModels.build("switch", "world", false))
	if chapter >= 2:
		_spawn_it(school)
		_spawn_martin(school)
		_sablik = Sablik.new()
		_sablik.name = "Sablik"
		_sablik.story = self
		add_child(_sablik)
		_sablik.setup(school.global_transform)


## The street door only gives while Petr's cable is out (and until you've told him).
func _school_errand() -> bool:
	return chapter >= 2 and phase == Phase.CH2_MET_PETR and _quests != null and _quests.state("internet") == "active"


func _school_prop(school: Node3D, node: String, id: String, at: Transform3D, size: Vector3) -> StoryProp:
	var prop := StoryProp.new()
	prop.name = node
	school.add_child(prop)
	prop.transform = at
	prop.setup(id, size, Vector3.ZERO)
	return prop


## The two of them, up there at 4:47, not working: one in a VR headset swinging at
## nothing at the television, the other on the couch.
func _spawn_it(school: Node3D) -> void:
	for d in [["it_admin", NPC_PATRIK, 1.84, "Pickle", Vector3(9.85, 0, -22.9), "vr", Vector3.FORWARD], ["it_junior", NPC_PATRIK, 1.72, "Junior admin", Vector3(12.15, 0, -24.3), "sit", Vector3.BACK]]:
		var npc: Node3D = NPC_SCRIPT.new()
		npc.name = "NPC_%s" % d[0]
		_level.add_child(npc)
		npc.call("setup", d[0], d[1], d[2], d[3], true)
		var room := school.global_transform * SchoolInside.room_at(SchoolInside.IT)
		npc.global_position = room * ((d[4] as Vector3) + Vector3(0, SchoolInside.it_floor(), 0))
		npc.call("face_direction", room.basis * (d[6] as Vector3))
		if d[5] != "":
			npc.call("set_idle_mode", d[5])
		_it_people.append(npc)
	var admin := _it_people[0]
	admin.set("_greeted", true)
	admin.call("set_head_look", false)      # can't see you
	var swing := Timer.new()
	swing.wait_time = 1.15
	swing.autostart = true
	admin.add_child(swing)
	swing.timeout.connect(func () -> void:
		if admin.visible and not _dialogue_busy:
			admin.call("_one_shot", admin.ANIM_LUNGE))
	_wear_headset(admin)


func _wear_headset(who: Node3D) -> void:
	var skel := who.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var black := ItemModels.mat("vr", Color(0.03, 0.03, 0.035), false, 0.95, 0.0, 0.05)
	var gear := {}
	for bone in ["Head", "Middle1.R", "Middle1.L"]:
		var mount := BoneAttachment3D.new()
		skel.add_child(mount)
		mount.bone_name = bone
		var it := Node3D.new()
		it.name = "Vr"
		mount.add_child(it)
		gear[bone] = it
		if bone == "Head":
			ItemModels.box(it, Vector3(0.21, 0.12, 0.12), Vector3(0, 0, 0.15), black)
			ItemModels.box(it, Vector3(0.24, 0.04, 0.3), Vector3(0, 0.02, 0.0), black)
			ItemModels.box(it, Vector3(0.03, 0.02, 0.005), Vector3(0.06, 0.0, 0.212), ItemModels.mat("vr_led", Color(0.7, 0.85, 1.0), false))
		else:
			ItemModels.box(it, Vector3(0.035, 0.035, 0.13), Vector3(0, 0, 0.03), black)
	# Straight on them as they stand; after that it goes where the bones go.
	await get_tree().create_timer(0.3).timeout
	for bone in gear:
		gear[bone].global_basis = Basis(Vector3.UP, who.rotation.y)
	gear["Head"].global_position = (who.call("head_position") as Vector3) - Vector3.UP * 0.035


## IT's door opens and both of them scream.
func _burst_into_it() -> void:
	if not _it_people[0].visible or _scene_lock or _dialogue_busy:
		return
	for i in 2:
		var npc := _it_people[i]
		var mouth := AudioStreamPlayer3D.new()
		mouth.stream = preload("res://scripts/game_audio.gd").yell([230.0, 410.0][i])
		mouth.bus = "SFX"
		mouth.unit_size = 6.0
		mouth.volume_db = 4.0
		npc.add_child(mouth)
		mouth.position.y = 1.5
		mouth.finished.connect(mouth.queue_free)
		mouth.play()
		npc.call("react", "startle")
	_player.add_trauma(0.5)
	if _school_errand() and not bool(_side.get("it_asked", false)):
		await _step_into_it()
		await _talk_to_it()
		_it_people[0].call("turn_toward", _it_people[0].global_position + (_it_room().basis * Vector3.FORWARD))      # back to the game
	else:
		_toast("Pickle: AAAH! THE DOOR! FUCK OFF!")


func _it_room() -> Transform3D:
	return (_it_switch.get_parent() as Node3D).global_transform * SchoolInside.room_at(SchoolInside.IT)


## Two steps past the door: from outside, the wall hides the one on the couch.
func _step_into_it() -> void:
	var room := _it_room()
	var y := _player.global_position.y
	_set_player_locked(true)
	_player.set_physics_process(false)
	var both := (_it_people[0].call("head_position") as Vector3).lerp(_it_people[1].call("head_position"), 0.5)
	_player.look_toward(both, 0.5)
	await get_tree().create_timer(0.45).timeout      # the door swings open
	var way := [Vector3(14.0, 0, -22.6), Vector3(12.95, 0, -22.5), Vector3(12.3, 0, -21.85)]
	if SchoolInside.in_room(_player.global_position):
		way = [way[2]]
	var walk := create_tween()
	var from := _player.global_position
	for q: Vector3 in way:
		var to := room * q
		to.y = y
		walk.tween_property(_player, "global_position", to, maxf(from.distance_to(to) / 2.4, 0.05))
		from = to
	await walk.finished
	_player.velocity = Vector3.ZERO
	_player.set_physics_process(true)
	_player.look_toward(both, 0.25)


## In SSPŠ's court with a bottle, looking for people for Sablík's campaign.
const MARTIN_LINES := ["leaflets. that's all i'm asking. two hundred letterboxes, tops.",
	"we have a slogan, we have a candidate, we have a bottle. what we don't have is people.",
	"room 6b, second floor at arbes. sablík do senátu. tell them martin sent you."]
var _martin: Node3D
var _martin_line := 0


func _spawn_martin(school: Node3D) -> void:
	_martin = NPC_SCRIPT.new()
	_martin.name = "NPC_martin"
	_level.add_child(_martin)
	_martin.call("setup", "martin", NPC_PATRIK, 1.86, "Martin")
	_martin.global_position = school.global_transform * Vector3(48.5, SchoolCourt.LEVEL, -16.3)
	_martin.call("face_direction", school.global_basis * Vector3(0.6, 0, 1.0))
	var skel := _martin.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var hand := BoneAttachment3D.new()
	hand.name = "Bottle"
	skel.add_child(hand)
	hand.bone_name = "Middle1.R"
	var bottle := ItemModels.build("bozkov", "world", false)
	hand.add_child(bottle)
	# Upright in the hand as he stands; after that it goes where the hand goes.
	await get_tree().create_timer(0.3).timeout
	bottle.global_basis = Basis(Vector3.UP, _martin.rotation.y)


func _talk_to_martin() -> void:
	if _scene_lock or _dialogue_busy:
		return
	if bool(_side.get("martin_met", false)):
		await _say([{"s": "Martin", "t": MARTIN_LINES[_martin_line % MARTIN_LINES.size()]}])
		_martin_line += 1
		return
	await _say([
		{"s": "Martin", "t": "evening! or morning. martin. you look like somebody with free weekends."},
		{"s": "you", "t": "it's 4:47. why are you standing in a school courtyard in a suit?"},
		{"s": "Martin", "t": "campaign. sablík do senátu. we need people."},
		{"s": "you", "t": "and the blue božkov?"},
		{"s": "Martin", "t": "campaign budget."},
		{"s": "Martin", "t": "leaflets, signatures, somebody to hold the ladder for the posters. no experience, no pay, great team."},
		{"s": "you", "t": "petr's sitting in your office right now."},
		{"s": "Martin", "t": "exactly. petr sits. i need people who stand."},
		{"s": "you", "t": "i'll think about it."},
		{"s": "Martin", "t": "that's what everybody says. second floor, room 6b. bring a friend."},
	])
	_side["martin_met"] = true
	_checkpoint()


func _talk_to_it() -> void:
	if _scene_lock or _dialogue_busy:
		return
	if not _school_errand():
		await _say([{"s": "Pickle", "t": "it's closed. we're always closed."}])
		return
	if bool(_side.get("it_asked", false)):
		await _say([{"s": "Pickle", "t": "still here? fuck off."}])
		return
	await _say([
		{"s": "Pickle", "t": "AAAAAAH! WHO OPENED THE DOOR?!"},
		{"s": "Junior admin", "t": "AAAH! PICKLE! THE DOOR! CLOSE THE DOOR!"},
		{"s": "Pickle", "t": "I'M IN THE MIDDLE OF A SONG! FUCK OFF!"},
		{"s": "you", "t": "isn't this the it department? aren't you supposed to be working?"},
		{"s": "Junior admin", "t": "we are. we're testing it. the headset."},
		{"s": "you", "t": "i need a network switch. the one at arbes is dead."},
		{"s": "Junior admin", "t": "we have, like, forty."},
		{"s": "Pickle", "t": "shut up. they're inventory. inventory stays on the shelf. and you FUCK OFF. i lost my combo."},
		{"s": "Pickle", "t": "and stay away from the server room. ground floor, left corridor, second door on the right. if anything happens to it we both have to run."},
	])
	_side["it_asked"] = true
	_toast("...ground floor. left. second door on the right. thanks.")
	_refresh_side_brief()
	_checkpoint()


func _burn_servers() -> void:
	if bool(_side.get("servers_burnt", false)):
		_toast("yeah. that's not going out.")
		return
	if not _school_errand() or not bool(_side.get("it_asked", false)):
		_toast("sspš's servers. humming. somebody should really tidy these wires.")
		return
	if _scene_lock or HandGame.running(self):
		return
	if not await HandGame.play(self, "burn", _wires, _wires.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.07))):
		return
	_side["servers_burnt"] = true
	_set_school_burning()
	if _player.has_method("add_trauma"):
		_player.add_trauma(0.4)
	_toast("oh. that went fast. ...and there's the alarm.")
	_refresh_side_brief()
	_checkpoint()


## The servers on fire, and nobody left upstairs to say no.
func _set_school_burning() -> void:
	if _fire == null:
		_fire = SchoolInside.burn(_wires.get_parent())
	_wires.visible = false
	for npc in _it_people:
		npc.visible = false
		npc.call("set_interactable", false)


func _take_switch() -> void:
	if _has_switch() or not _it_switch.visible:
		return
	if not _school_errand():
		_toast("switches. a whole shelf of them.")
	elif not bool(_side.get("servers_burnt", false)):
		_toast("Pickle: hands. off. the shelf.")
	elif not _inv.give_item("switch", true):
		_toast("hands full.")
	else:
		_it_switch.visible = false
		_toast("eight ports. nobody said no this time.")
		_refresh_side_brief()
		_checkpoint()


func _has_switch() -> bool:
	return _inv != null and _inv.has_item("switch")


func _has_clip() -> bool:
	return _inv != null and _inv.has_item("clip")


func _school_step() -> String:
	if _has_switch():
		return "put the switch in the network box — arbes, basement, red light"
	if bool(_side.get("servers_burnt", false)):
		return "it ran for it — back up to the third floor, take a switch off their shelf"
	if bool(_side.get("it_asked", false)):
		return "burn sspš's servers down — ground floor, left corridor, second door on the right"
	if bool(_side.get("school_open", false)):
		return "ask sspš's it department for a switch — third floor, left corridor, first door on the right"
	if _has_clip():
		return "pick sspš's back door with the paper clip — the steps in the corner of the courtyard"
	if bool(_side.get("school_tried", false)):
		return "sspš's back door needs something thin and bent — dig through the bins in the courtyard"
	if bool(_side.get("school_bolted", false)):
		return "sspš is bolted from the inside — try the back, through the NEXT ZONE door on preslova"
	return "petr needs a switch from sspš, the school on preslova — get in, find the it department"


func _school_door_hint(id: String) -> String:
	var door: Door = _school_doors[id]
	if not door.locked:
		return "" if door.is_open() else "open"
	if id == "school_front":
		return "unbolt it" if SchoolInside.contains(_player.global_position) else "open"
	return "pick the lock" if _has_clip() else "open"


func _handle_school_door(door: Door) -> bool:
	if not door.locked:
		return false
	if door.story_id == "school_front" and SchoolInside.contains(_player.global_position):
		_side["school_unbolted"] = true
		door.set_locked_state(false)
		_toast("a bolt. on the inside. that's it, that's the security.")
		return false
	if not _school_errand():
		return false
	if door.story_id == "school_front":
		_side["school_bolted"] = true
		_refresh_side_brief()
		return false
	if _has_clip():
		_pick_school(door)
		return true
	_side["school_tried"] = true
	_refresh_side_brief()
	door.locked_message = "locked. old lock, though. something thin and bent would do it. a paper clip."
	return false


func _pick_school(door: Door) -> void:
	if _scene_lock or HandGame.running(self):
		return
	# At the lock, from the side you stand on.
	var side := signf(door.to_local(_player.global_position).z)
	var out := door.global_basis.z.normalized() * side
	var at := door.global_position + Vector3(0, 0.84, 0) + out * 0.07
	if not await HandGame.play(self, "pick", null, Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at)):
		return
	_inv.remove_item("clip")
	_side["school_open"] = true
	door.set_locked_state(false)
	door.force_open()
	_toast("...it turned. the clip's done for. so am i, if anybody asks.")
	_refresh_side_brief()
	_checkpoint()


## Which bin has it is rolled per night, but never the first one you try.
func _dig_bin(bin: Node3D) -> void:
	if not _school_errand() or bool(_side.get("school_open", false)) or bool(_side.get("net_fixed", false)):
		_toast("sspš's bins. no thanks.")
		return
	if _has_clip():
		_toast("got a clip already. i'm done with bins.")
		return
	if _scene_lock or HandGame.running(self):
		return
	if bin.has_meta("dug"):
		_toast("been through that one.")
		return
	var dug := get_tree().get_nodes_in_group("school_bins").filter(func (b: Node) -> bool: return b.has_meta("dug")).size()
	(bin.get_node("Lid") as Node3D).create_tween().tween_property(bin.get_node("Lid"), "rotation:x", -1.9, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "creak", bin, -8.0, 1.3)
	if dug < 1 + absi(_seed) % 3:
		bin.set_meta("dug", true)
		_toast(BIN_JUNK[dug])
		return
	var tray := bin.get_node_or_null("Tray") as Node3D
	if tray == null:
		tray = Node3D.new()
		tray.name = "Tray"
		tray.position.y = 0.98
		bin.add_child(tray)
		var clip := Node3D.new()
		clip.name = "Clip"
		clip.position = Vector3(0, -0.045, 0.0)
		clip.add_child(ItemModels.build("clip", "world", false))
		clip.get_child(0).rotation = Vector3(-PI * 0.5, 0.5, 0)
		tray.add_child(clip)
		HandGame.fill_bin(tray)
	if not await HandGame.play(self, "trash", bin, tray.global_transform * Transform3D(HandGame.FLAT, Vector3(0, -0.02, 0))):
		return
	if not _inv.give_item("clip", true):
		_toast("hands full.")
		return
	bin.set_meta("dug", true)
	tray.get_node("Clip").queue_free()
	_toast("a paper clip. holding somebody's detention slip together.")
	_refresh_side_brief()
	_checkpoint()


func _build_net_box() -> void:
	var b := _room_bounds(-1, _net_room)
	if b.is_empty():
		return
	var door := _find_door_for_room(-1, _net_room)
	var fy := -3.6
	# Mount on the wall opposite the door.
	var cx := (float(b["min_x"]) + float(b["max_x"])) * 0.5
	var cz := (float(b["min_z"]) + float(b["max_z"])) * 0.5
	var pos := Vector3(cx, fy + 1.45, float(b["min_z"]) + 0.2)
	var face := Vector3(0, 0, 1)
	if door:
		door.set_locked_state(false)
		if not door.is_open():
			door.force_open()
		var dp := _door_world_pos(door)
		var dx := dp.x - cx
		var dz := dp.z - cz
		if absf(dz) >= absf(dx):
			if dz < 0.0:
				pos = Vector3(cx, fy + 1.45, float(b["max_z"]) - 0.2)
				face = Vector3(0, 0, -1)
		else:
			if dx < 0.0:
				pos = Vector3(float(b["max_x"]) - 0.2, fy + 1.45, cz)
				face = Vector3(-1, 0, 0)
			else:
				pos = Vector3(float(b["min_x"]) + 0.2, fy + 1.45, cz)
				face = Vector3(1, 0, 0)
	var prop: Node3D = StoryProp.new()
	prop.name = "NetBox"
	_level.add_child(prop)
	prop.global_position = pos
	prop.rotation.y = atan2(face.x, face.z)
	prop.call("setup", "net_box", Vector3(0.62, 0.7, 0.3), Vector3(0, 0, 0))
	var steel := _clock_mat("netbox", Color(0.34, 0.35, 0.36), 0.45, 0.5)
	var dark := _clock_mat("netbox_dark", Color(0.05, 0.05, 0.06), 0.6, 0.3)
	_box_mesh(prop, Vector3(0.56, 0.62, 0.24), Vector3(0, 0, 0), steel)
	_box_mesh(prop, Vector3(0.46, 0.2, 0.02), Vector3(0, 0.12, 0.125), dark)       # patch panel
	# The new switch, once it's in; until then the panel is an empty slot.
	_net_switch = Node3D.new()
	_net_switch.visible = false
	prop.add_child(_net_switch)
	_box_mesh(_net_switch, Vector3(0.44, 0.12, 0.02), Vector3(0, 0.12, 0.134), _clock_mat("netbox_switch", Color(0.2, 0.25, 0.34), 0.45, 0.4))
	for i in 8:
		_box_mesh(_net_switch, Vector3(0.03, 0.025, 0.004), Vector3(-0.17 + i * 0.05, 0.12, 0.145), steel)
	# The pulled cable hangs loose under the box.
	var cable := _box_mesh(prop, Vector3(0.018, 0.55, 0.018), Vector3(0.12, -0.5, 0.1),
		_clock_mat("cable", Color(0.12, 0.35, 0.65), 0.6, 0.2))
	cable.rotation.z = 0.25
	cable.name = "LooseCable"
	_net_led = _box_mesh(prop, Vector3(0.03, 0.03, 0.012), Vector3(0.2, -0.2, 0.125), StandardMaterial3D.new())
	_net_light = OmniLight3D.new()
	_net_light.position = Vector3(0.2, -0.2, 0.25)
	_net_light.omni_range = 2.6
	_net_light.light_energy = 0.7
	_net_light.shadow_enabled = false
	prop.add_child(_net_light)
	_set_net_led(false)


func _plug_net() -> void:
	var box := _level.get_node("NetBox") as Node3D
	if not _has_switch():
		_toast("the switch in here is burnt black. petr needs a new one.")
		return
	_net_switch.visible = true
	if not await HandGame.play(self, "plug", box, box.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0.15))):
		_net_switch.visible = false
		return
	_inv.remove_item("switch")
	_side["net_fixed"] = true
	_set_net_led(true)
	if _fire:      # somebody put it out
		_fire.queue_free()
		_fire = null
	_toast("new switch, old cable. ...green.")
	_quests.update("internet", "the new switch is in. tell petr (2nd floor, sablík do senátu).")
	_refresh_side_brief()
	_checkpoint()


func _set_net_led(ok: bool) -> void:
	if _net_led == null:
		return
	_net_switch.visible = ok
	if ok:   # the cable runs down from the panel again
		var cable := _level.get_node("NetBox/LooseCable") as Node3D
		cable.position = Vector3(0.03, -0.15, 0.15)
		cable.rotation.z = 0.0
	var col := Color(0.2, 1.0, 0.35) if ok else Color(1.0, 0.08, 0.05)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 4.0
	_net_led.material_override = m
	if _net_light:
		_net_light.light_color = col
	var cable := _net_led.get_parent().get_node_or_null("LooseCable") as Node3D
	if cable and ok:
		cable.position = Vector3(0.12, 0.12, 0.15)
		cable.rotation = Vector3.ZERO
		(cable as MeshInstance3D).mesh.size = Vector3(0.018, 0.018, 0.04)


# Vacuum: wandered off on its own.

func _spawn_vacuum() -> void:
	var fi := int(_vac_spot[0])
	var rid := str(_vac_spot[1])
	if _room_bounds(fi, rid).is_empty():
		return
	var door := _find_door_for_room(fi, rid)
	if door:
		door.set_locked_state(false)
	var p: PickupItem = PICKUP_SCRIPT.new()
	p.name = "VacuumPickup"
	_level.add_child(p)
	p.global_position = _room_center(fi, rid)
	p.global_position.y = fi * FLOOR_H
	p.call("setup", "vacuum", "...it's warm. like it's been running all night.", false)
	p.first = _wind_cord.bind(p)
	_vac_pickup = p
	# Once the furniture stands: by a wall, in plain view from the door, light on.
	get_tree().create_timer(1.4).timeout.connect(func ():
		if is_instance_valid(p):
			_park_vacuum(p, fi, rid, door), CONNECT_ONE_SHOT)


func _wind_cord(p: Node3D) -> bool:
	var ahead := p.global_position - _player.global_position
	ahead.y = 0.0
	ahead = ahead.normalized() if ahead.length() > 0.01 else Vector3.FORWARD
	return await HandGame.play(self, "cord", p,
		Transform3D(Basis(ahead.cross(Vector3.UP), ahead, Vector3.UP), p.global_position + Vector3(0, 0.49, 0)))


func _park_vacuum(p: Node3D, fi: int, rid: String, door: Door) -> void:
	var b := _room_bounds(fi, rid)
	var room := b["node"] as Node3D
	if room:
		for sw in room.find_children("*", "LightSwitch", true, false):
			(sw as LightSwitch)._set_powered(true, false)
	if door and not door.is_open():
		door.force_open()
	var fy := fi * FLOOR_H
	var from := _door_world_pos(door) if door else _room_center(fi, rid)
	var mid := _room_center(fi, rid)
	from = Vector3(from.x, fy + 1.5, from.z) + (Vector3(mid.x, 0, mid.z) - Vector3(from.x, 0, from.z)).normalized() * 0.6
	var space := _player.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.85, 0.7, 0.85)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	var skip: Array[RID] = [_player.get_rid(), (p as PickupItem)._body.get_rid()]
	q.exclude = skip
	var best := INF
	const IN := 0.6
	for t in 24:
		for wall in 4:
			var x0 := float(b["min_x"]) + IN
			var x1 := float(b["max_x"]) - IN
			var z0 := float(b["min_z"]) + IN
			var z1 := float(b["max_z"]) - IN
			var k := t / 23.0
			var at: Vector3 = [Vector3(lerpf(x0, x1, k), fy, z0), Vector3(lerpf(x0, x1, k), fy, z1),
				Vector3(x0, fy, lerpf(z0, z1, k)), Vector3(x1, fy, lerpf(z0, z1, k))][wall]
			var score := absf(at.distance_to(Vector3(from.x, fy, from.z)) - 2.5)
			if score >= best or at.distance_to(Vector3(from.x, fy, from.z)) < 1.3:
				continue
			q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.45, 0))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			var ray := PhysicsRayQueryParameters3D.create(from, at + Vector3(0, 0.35, 0))
			ray.exclude = skip
			if not space.intersect_ray(ray).is_empty():
				continue
			best = score
			p.global_position = at
			p.rotation.y = [0.0, PI, PI * 0.5, -PI * 0.5][wall] + 0.35


# Patrik's drawers: grey steel, by the desk at the east wall of his office.

var _drawer: StoryProp
var _tray: Node3D

func _build_drawers() -> void:
	_drawer = StoryProp.new()
	_drawer.name = "PatrikDrawers"
	_level.add_child(_drawer)
	var b := _room_bounds(2, "room_5")
	_drawer.global_position = Vector3(float(b["max_x"]) - 0.36, 2.0 * FLOOR_H, 2.9)
	_drawer.rotation.y = -PI * 0.5
	_drawer.setup("patrik_drawer", Vector3(0.46, 0.62, 0.5), Vector3(0, 0.31, 0))
	var steel := _clock_mat("drawer_steel", Color(0.4, 0.42, 0.44), 0.45, 0.4)
	var dark := _clock_mat("drawer_dark", Color(0.08, 0.08, 0.09), 0.5, 0.4)
	_box_mesh(_drawer, Vector3(0.46, 0.62, 0.48), Vector3(0, 0.31, -0.01), steel)
	_tray = Node3D.new()
	_tray.position = Vector3(0, 0.5, 0)
	_drawer.add_child(_tray)
	for i in 3:
		var front: Node3D = _tray if i == 0 else _drawer
		var y := 0.0 if i == 0 else 0.5 - 0.195 * i
		_box_mesh(front, Vector3(0.43, 0.175, 0.02), Vector3(0, y, 0.24), steel)
		_box_mesh(front, Vector3(0.18, 0.02, 0.03), Vector3(0, y + 0.03, 0.262), dark)
		_box_mesh(front, Vector3(0.43, 0.006, 0.004), Vector3(0, y - 0.095, 0.244), dark)
	# The box behind the top front; it hides in the cabinet until pulled.
	_box_mesh(_tray, Vector3(0.4, 0.01, 0.4), Vector3(0, -0.06, 0.03), dark)
	for x in [-0.2, 0.2]:
		_box_mesh(_tray, Vector3(0.01, 0.12, 0.4), Vector3(x, -0.005, 0.03), steel)


func _open_drawer(with_item: bool) -> void:
	if _drawer == null or _drawer.has_meta("open"):
		return
	_drawer.set_meta("open", true)
	if with_item:
		var item := Node3D.new()
		item.name = "Screwdriver"
		item.position = Vector3(0, -0.04, 0.03)
		item.add_child(ItemModels.build("screwdriver", "world", false))
		_tray.add_child(item)
		HandGame.fill_drawer(_tray)
		var ga := get_node_or_null("/root/GameAudio")
		if ga:
			ga.call("play", "metal", _drawer, -10.0, 1.3)
	create_tween().tween_property(_tray, "position:z", 0.34, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _use_drawer() -> void:
	if chapter != 1 or not _patrik_told or phase != Phase.THINKHOME_DONE:
		if phase >= Phase.HAS_SCREWDRIVER:
			_toast("receipts. gum. a second, smaller screwdriver.")
		else:
			_toast("patrik's drawers. i should ask him first." if phase >= Phase.MET_PETR else "patrik's drawers. not mine.")
		return
	if _scene_lock or HandGame.running(self):
		return
	if not _drawer.has_meta("open"):
		_open_drawer(true)
		_set_player_locked(true)
		await get_tree().create_timer(0.5).timeout
	if not await HandGame.play(self, "drawer", _drawer, _tray.global_transform * Transform3D(HandGame.FLAT, Vector3(0, -0.04, 0.03))):
		return
	if _inv and not _inv.give_item("screwdriver", true):
		_toast("hands full.")
		return
	_tray.get_node("Screwdriver").queue_free()
	_toast("screwdriver. thanks, patrik.")
	on_item_picked("screwdriver")


# Startup: locked office, keypad, a taped box of energy drinks.

func _setup_startup() -> void:
	_startup_door = _find_door_for_room(int(STARTUP_ROOM[0]), str(STARTUP_ROOM[1]))
	if _startup_door == null:
		return
	_startup_door.set_story_id("startup")
	_startup_door.set_locked_state(true, "")
	if _startup_door.is_open():
		_startup_door.force_close(true, "")
	# Keypad on the corridor side, right of the door.
	var dp := _door_world_pos(_startup_door)
	var pad := Node3D.new()
	pad.name = "StartupKeypad"
	_level.add_child(pad)
	pad.global_position = Vector3(dp.x + 1.6, FLOOR_H + 1.35, 35.63 - 0.13)
	pad.rotation.y = PI
	_box_mesh(pad, Vector3(0.13, 0.21, 0.03), Vector3.ZERO, _clock_mat("pad", Color(0.1, 0.1, 0.11), 0.4, 0.5))
	HandGame.build_keys(pad)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(1.0, 0.2, 0.1)
	lm.emission_enabled = true
	lm.emission = Color(1.0, 0.2, 0.1)
	lm.emission_energy_multiplier = 3.0
	var led := _box_mesh(pad, Vector3(0.02, 0.02, 0.01), Vector3(0.05, 0.076, 0.018), lm)
	led.name = "PadLed"
	# A sign so it reads as theirs.
	var sign := Label3D.new()
	sign.text = "GRINDSET s.r.o.\nauthorized personnel"
	sign.font_size = 26
	sign.pixel_size = 0.0022
	sign.modulate = Color(0.85, 0.82, 0.75)
	sign.position = Vector3(0, 0.32, 0.02)
	pad.add_child(sign)
	# Tonight's delivery, still taped shut, on a trolley against the west wall.
	var fp := StoryProp.new()
	fp.name = "StartupBox"
	_level.add_child(fp)
	fp.global_position = Vector3(0.48, FLOOR_H, 43.4)
	fp.rotation.y = PI * 0.5
	fp.call("setup", "startup_box", Vector3(0.75, 0.96, 0.55), Vector3(0, 0.48, 0))
	_can_box = _build_can_box(fp)
	_can_spot = fp


## Trolley, a cardboard box of 24 cans and the knife somebody left next to it. Front = +Z.
func _build_can_box(on: Node3D) -> Node3D:
	const TOP := 0.66
	const W := 0.5
	const D := 0.36
	const H := 0.26
	var steel := _clock_mat("trolley", Color(0.3, 0.31, 0.33), 0.4, 0.5)
	for y in [0.16, TOP - 0.012]:
		_box_mesh(on, Vector3(0.74, 0.024, 0.5), Vector3(0, y, 0), steel)
	for x in [-0.35, 0.35]:
		for z in [-0.23, 0.23]:
			_box_mesh(on, Vector3(0.025, TOP, 0.025), Vector3(x, TOP * 0.5, z), steel)
	var card := _clock_mat("card", Color(0.5, 0.36, 0.22), 0.95, 0.05)
	var dark := _clock_mat("card_in", Color(0.28, 0.2, 0.12), 0.95, 0.05)
	_box_mesh(on, Vector3(0.46, 0.24, 0.34), Vector3(-0.06, 0.292, 0), card)   # the next one, below
	var box := Node3D.new()
	box.name = "CanBox"
	box.position = Vector3(-0.08, TOP, 0)
	on.add_child(box)
	_box_mesh(box, Vector3(W, 0.02, D), Vector3(0, 0.06, 0), dark)
	for z in [-D * 0.5, D * 0.5]:
		_box_mesh(box, Vector3(W, H, 0.008), Vector3(0, H * 0.5, z), card)
	for x in [-W * 0.5, W * 0.5]:
		_box_mesh(box, Vector3(0.008, H, D), Vector3(x, H * 0.5, 0), card)
	for f in [["FlapBack", -1.0], ["FlapFront", 1.0]]:
		var hinge := Node3D.new()
		hinge.name = f[0]
		hinge.position = Vector3(0, H, D * 0.5 * f[1])
		box.add_child(hinge)
		_box_mesh(hinge, Vector3(W, 0.006, D * 0.5 - 0.001), Vector3(0, 0, -D * 0.25 * f[1]), card)
	var tape := _box_mesh(box, Vector3(W, 0.002, 0.05), Vector3(0, H + 0.0045, 0), _clock_mat("tape", Color(0.72, 0.6, 0.36), 0.25, 0.6))
	tape.name = "Tape"
	var says := Label3D.new()
	says.text = "FUEL YOUR GRIND\n24 x 0,5 l"
	says.font_size = 40
	says.pixel_size = 0.0012
	says.modulate = Color(0.08, 0.26, 0.12)
	says.position = Vector3(0, H * 0.55, D * 0.5 + 0.006)
	box.add_child(says)
	for part in [[0.033, 0.15, Color(0.12, 0.55, 0.22), 0.0], [0.028, 0.158, Color(0.75, 0.77, 0.8), 0.0], [0.034, 0.02, Color(0.95, 0.85, 0.2), 0.02]]:
		var can := CylinderMesh.new()
		can.top_radius = part[0]
		can.bottom_radius = part[0]
		can.height = part[1]
		can.radial_segments = 12
		can.rings = 0
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = can
		mm.instance_count = 24
		for i in 24:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(-0.2 + 0.08 * (i % 6), 0.147 + part[3], -0.126 + 0.084 * floorf(i / 6.0))))
		var cans := MultiMeshInstance3D.new()
		cans.multimesh = mm
		cans.material_override = _clock_mat("can%s" % part[0], part[2], 0.3, 0.6)
		box.add_child(cans)
	var knife := ItemModels.build("cutter", "world", false)
	knife.name = "Knife"
	knife.position = Vector3(0.27, TOP + 0.015, 0.05)
	knife.rotation.y = 1.3
	on.add_child(knife)
	return box


func _open_can_box() -> void:
	if not _can_box.has_meta("open"):
		var knife := _can_spot.get_node("Knife") as Node3D
		knife.visible = false
		var at := _can_box.global_transform * Transform3D(HandGame.FLAT, Vector3(0, 0.262, 0))
		var won := await HandGame.play(self, "tape", _can_box, at)
		knife.visible = true
		if not won:
			return
	_take_energy()


func _handle_startup_door(door: Door) -> bool:
	if not door.locked:
		return false
	if chapter < 2:
		_toast("GRINDSET s.r.o. keypad. not my business.")
		return true
	if _quests == null or _quests.state("startup") != "active":
		_toast("GRINDSET s.r.o. keypad. four digits. not my business.")
		return true
	_open_startup(door)
	return true


func _open_startup(door: Door) -> void:
	if HandGame.running(self):
		return
	var keypad := _level.get_node("StartupKeypad") as Node3D
	if not await HandGame.play(self, "keypad", keypad, keypad.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.018))):
		return
	var pad := _level.get_node_or_null("StartupKeypad/PadLed") as MeshInstance3D
	if pad:
		var m := (pad.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.albedo_color = Color(0.2, 1.0, 0.35)
		m.emission = Color(0.2, 1.0, 0.35)
		pad.material_override = m
	_toast("0447. ...green. of course.")
	_side["startup_open"] = true
	door.set_locked_state(false)
	door.force_open()
	if _quests:
		_quests.update("startup", "door's open. there's a taped box of cans on the trolley by the left wall.")


func _take_energy() -> void:
	if bool(_side.get("energy_taken", false)):
		_toast("one's enough. it's not my box.")
		return
	if _inv and not _inv.give_item("energy", true):
		_toast("hands full.")
		return
	_side["energy_taken"] = true
	for cans in _can_box.find_children("*", "MultiMeshInstance3D", true, false):
		(cans as MultiMeshInstance3D).multimesh.set_instance_transform(20, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "pickup", _can_spot, -4.0, 1.0)
	_toast("twenty-four of them. taking one. they owe me.")
	if _quests:
		_quests.update("patrik", "got the can. durgo aqua (2nd floor, room 5): E on patrik.")
	_side_done("startup")


# Hand-ins.

func _petr_hand_in() -> bool:
	if _quests == null:
		return false
	if _quests.state("internet") == "active" and bool(_side.get("net_fixed", false)):
		_petr_net_done()
		return true
	if _quests.state("vacuum") == "active" and _inv and _inv.has_item("vacuum"):
		_petr_vacuum_done()
		return true
	return false


func _petr_net_done() -> void:
	await _say([
		{"s": "you", "t": "your net."},
		{"s": "Petr", "t": "...it's back. huh. what was it?"},
		{"s": "you", "t": "dead switch. there's a new one in. from sspš."},
		{"s": "Petr", "t": "they just gave it to you? they never give anybody anything."},
		{"s": "you", "t": "they were busy. something was on fire."},
		{"s": "Petr", "t": "huh. classic."},
	])
	_side_done("internet")
	if _main_door:      # and the house has you again
		_main_door.force_close(true, "it doesn't budge. not locked. just... doesn't.")


func _petr_vacuum_done() -> void:
	if _inv:
		_inv.remove_item("vacuum")
	_side["vac_given"] = true
	await _say([
		{"s": "you", "t": "found the vacuum. %s." % FLOOR_WORDS.get(int(_vac_spot[0]), "somewhere")},
		{"s": "Petr", "t": "the building one? finally. someone always walks off with it."},
		{"s": "Petr", "t": "floors at two, like always. ...it's still 4:47, isn't it."},
		{"s": "you", "t": "it is."},
		{"s": "Petr", "t": "timeservers. i'm telling you."},
	])
	_side_done("vacuum")


## Everything's done: Mario is the one who knows about the clocks.
func wants_clock_tip() -> bool:
	return chapter >= 2 and phase == Phase.CH2_MET_PETR and _quests != null \
		and _quests.done_count() >= QuestLog.SIDE_TOTAL


func _mario_clock_tip() -> void:
	await _say([
		{"s": "you", "t": "mario. why is every clock in this building fucked?"},
		{"s": "Mario", "t": "bro. you noticed too? every single one. 4:47."},
		{"s": "Mario", "t": "petr thinks it's the timeservers. he's been saying timeservers for like three years."},
		{"s": "Mario", "t": "nah. the whole building hangs off one old master clock. basement, far end, under durgo aqua. from like 1931."},
		{"s": "Mario", "t": "that one stops, they all stop. give it a kick. there's a lever."},
		{"s": "you", "t": "...the basement. at night."},
		{"s": "Mario", "t": "content, bro."},
	])
	phase = Phase.CH2_CLOCK_FOUND
	if _quests:
		_quests.clear_marks()
	_refresh_side_brief()
	_mark(0, "staircase_upper")
	_mark(-1, CellarDressing.CLOCK_ROOM)
	_toast("the basement. at night. great.")
	_checkpoint()


func _patrik_chapter_two() -> void:
	if bool(_side.get("patrik_awake", false)):
		_toast("Patrik: ...thanks. i think. go.")
		return
	if _equip("energy"):
		_wake_patrik()
		return
	if _quests and _quests.state("patrik") == "":
		_patrik_mumble()
	elif _quests and _quests.state("patrik") == "active":
		_toast("out cold. he wanted an energy drink — GRINDSET, 1st floor.")
	else:
		_toast("out cold. doesn't even twitch.")


## Half-asleep Patrik asks for an energy drink: hands out the GRINDSET and
## wake-up quests himself.
func _patrik_mumble() -> void:
	await _say([
		{"s": "you", "t": "patrik?"},
		{"s": "Patrik", "t": "...mmnh. five more minutes."},
		{"s": "you", "t": "it's 4:47."},
		{"s": "Patrik", "t": "...still? it's been quarter to five for an unhealthy amount of time."},
		{"s": "Patrik", "t": "can't... open my eyes. need an energy drink. like, need need."},
		{"s": "Patrik", "t": "GRINDSET. 1st floor, west end. a whole box of them, still taped. keypad on the door."},
		{"s": "you", "t": "what's the code?"},
		{"s": "Patrik", "t": "...dunno. it's always something dumb with those guys. ...zzz."},
	])
	_give_quest("startup")
	_give_quest("patrik")
	_refresh_side_brief()
	_checkpoint()


func _wake_patrik() -> void:
	_set_player_locked(true)   # no wandering off between the *psst* and the scare
	if _inv:
		_inv.remove_item("energy")
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "metal", _patrik, -2.0, 1.4)
	_toast("*psst*")
	await get_tree().create_timer(1.3).timeout
	_side["patrik_awake"] = true
	await _patrik_jumpscare()
	_set_patrik_awake(true)
	await _say([
		{"s": "Patrik", "t": "AAAH— jesus. JESUS. dude. what—"},
		{"s": "you", "t": "morning."},
		{"s": "Patrik", "t": "is it? what time is it?"},
		{"s": "you", "t": "4:47."},
		{"s": "Patrik", "t": "still? it's been quarter to five for an unhealthy amount of time."},
		{"s": "Patrik", "t": "...is this GRINDSET's? they're gonna kill me."},
		{"s": "you", "t": "drink it."},
	])
	_side_done("patrik")


## Patrik bolts upright into your face: loud stinger, camera kick, he lunges
## at the player for a beat and then settles back.
func _patrik_jumpscare() -> void:
	if _patrik == null or _player == null:
		return
	var ga := get_node_or_null("/root/GameAudio")
	if ga and ga.has_method("scare"):
		ga.call("scare")
	if _player.has_method("add_trauma"):
		_player.add_trauma(0.85)
	if _player.has_method("punch_fov"):
		_player.punch_fov(-14.0, 0.35)
	if _patrik.has_method("set_idle_mode"):
		_patrik.set_idle_mode("stand")
	if _patrik.has_method("face_toward"):
		_patrik.face_toward(_player.global_position)
	var home: Vector3 = _patrik.global_position
	var to_me: Vector3 = _player.global_position - home
	to_me.y = 0.0
	var lunge := home + to_me.normalized() * minf(0.55, to_me.length() * 0.5)
	var tw := create_tween()
	tw.tween_property(_patrik, "global_position", lunge, 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.6)
	tw.tween_property(_patrik, "global_position", home, 0.5).set_trans(Tween.TRANS_SINE)
	await tw.finished


## Awake, Patrik sits on the desk chair in room_5, swivelled round to face the room
## (on the bare floor the sit clip left him sitting on air). `walk`: he gets there
## on his own feet, straight after the scare.
func _set_patrik_awake(walk := false) -> void:
	if _patrik == null:
		return
	var room := _get_room_node(2, "room_5")
	var chair: Node3D = room.find_child("*chairDesk*", true, false) as Node3D if room else null
	if chair == null:
		if _patrik.has_method("set_idle_mode"):
			_patrik.set_idle_mode("stand")
		return
	if not chair.has_meta("swivelled"):
		chair.rotation.y += PI
		chair.set_meta("swivelled", true)
	var seat := chair.global_position
	seat.y = 2.0 * FLOOR_H
	var face := chair.global_basis.z
	face.y = 0.0
	if walk and _patrik.has_method("play_locomotion"):
		var far := Vector2(seat.x - _patrik.global_position.x, seat.z - _patrik.global_position.z).length()
		if far > 0.2:
			_patrik.call("set_idle_mode", "stand")
			_patrik.call("face_toward", seat)
			_patrik.call("play_locomotion", 1.1)
			var tw := create_tween()
			tw.tween_property(_patrik, "global_position", seat, far / 1.1)
			await tw.finished
			if _patrik == null:
				return
			_patrik.call("play_locomotion", 0.0)
	_patrik.global_position = seat
	if _patrik.has_method("face_direction"):
		_patrik.call("face_direction", face)
	if _patrik.has_method("set_idle_mode"):
		_patrik.call("set_idle_mode", "sit")


## Roof hatch / půda ladder ask before moving the player (Mario's quest).
func roof_ladder_blocked(mode: String) -> String:
	return str(_mario.call("ladder_blocked", mode)) if _mario else ""


func on_roof_climb(mode: String) -> void:
	if _mario:
		_mario.call("on_climb", mode)


func on_prop_side(prop_id: String, prop: Node = null) -> bool:
	match prop_id:
		"mario_grab":
			if _mario:
				_mario.call("grab")
			return true
		"patrik_drawer":
			_use_drawer()
			return true
		"school_bin":
			_dig_bin(prop)
			return true
		"server_wires":
			_burn_servers()
			return true
		"it_switch":
			_take_switch()
			return true
		"net_box":
			if bool(_side.get("net_fixed", false)):
				_toast("green. petr's back online.")
			elif chapter < 2:
				_toast("network box. a cable hangs loose. not my problem. yet.")
			elif _quests and _quests.state("internet") == "active":
				_plug_net()
			else:
				_toast("a network box. blinking red. someone's offline.")
			return true
		"startup_box":
			if chapter < 2 or _quests == null or _quests.state("startup") != "active":
				_toast("energy drinks. not mine.")
			else:
				_open_can_box()
			return true
	return false


# --- Finale: 4:48 -----------------------------------------------------------------

var _force_prompt_open := false


func _set_clock_hands(minute: float) -> void:
	## Every clock in the building follows the master.
	var hour_deg := (4.0 + minute / 60.0) * 30.0
	for root in [_master_clock, _level.get_node_or_null("WallClock") if _level else null]:
		if root == null:
			continue
		var pivots: Array = _mclock_hands if root == _master_clock else _wall_hands
		if pivots.size() == 2:
			(pivots[0] as Node3D).rotation.z = -deg_to_rad(hour_deg)
			(pivots[1] as Node3D).rotation.z = -deg_to_rad(minute * 6.0)


func _run_clock_hold(prop: Node3D, held: bool) -> void:
	_scene_lock = true
	_dialogue_busy = true
	_set_player_locked(true)
	if prop:
		_cinematic_look(prop.global_position + Vector3(0, 1.6, 0), 0.6)
	if _dialogue:
		for t in ["...there you are.", "the plate says ARBES 1931. every clock in the building hangs off this thing.", "a lever. okay."]:
			_dialogue.show_line("you", t)
			await _dialogue.line_finished
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "latch", prop, -2.0, 0.8)
	if _mclock_hands.size() == 2:
		var mp := _mclock_hands[1] as Node3D
		var tw := create_tween()
		tw.tween_property(mp, "rotation:z", -deg_to_rad(MINUTE_DEG + 6.0), 0.25).set_trans(Tween.TRANS_BACK)
		await tw.finished
	await get_tree().create_timer(1.4).timeout
	if not held and _mclock_hands.size() == 2:
		# It shudders. Doesn't snap back. Not yet.
		var mp2 := _mclock_hands[1] as Node3D
		var sh := create_tween()
		for i in 4:
			sh.tween_property(mp2, "rotation:z", -deg_to_rad(MINUTE_DEG + 4.5), 0.06)
			sh.tween_property(mp2, "rotation:z", -deg_to_rad(MINUTE_DEG + 6.0), 0.06)
		await sh.finished
	if ga:
		ga.call("play", "thud", prop, -6.0, 0.6)
	if _dialogue:
		var lines := ["...it holds.", "4:48."] if held else \
			["it's... holding. barely. the hand's shaking.", "somebody in here is still stuck. it'll slip back."]
		for t in lines:
			_dialogue.show_line("you", t)
			await _dialogue.line_finished
		_dialogue.close()
	_dialogue_busy = false
	_scene_lock = false
	_side["clock"] = "held" if held else "forced"
	_flash_hit_dim(Color(0.95, 0.93, 0.88, 0.85), 1.6)
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.3)
	_apply_morning(true)
	_set_player_locked(false)
	_checkpoint()


## The loop breaks (or bends): clocks on 4:48, lights steady, and somebody's
## come in early to do his round.
func _apply_morning(announce: bool) -> void:
	phase = Phase.MR_T_PRESSURE
	_set_clock_hands(48.0)
	for f in _flicker:
		var l := f["l"] as Light3D
		if is_instance_valid(l):
			l.light_energy = float(f["e"])
	_flicker.clear()
	if _main_door:
		_main_door.set_locked_state(true, "someone's on the other side.")
	if _quests:
		_quests.clear_marks()
	_mark(0, "entrance")
	_refresh_side_brief()
	_ensure_mr_t_at_entrance()
	_mr_t_door_toast = true
	if announce:
		await get_tree().create_timer(1.2).timeout
		_toast("4:48. upstairs, every clock ticks over at once.")
		await get_tree().create_timer(3.0).timeout
		_toast("...and the street door just opened. someone's in.")
		await get_tree().create_timer(1.0).timeout
	else:      # a save from the clock: the player is put there after this
		await get_tree().create_timer(3.0).timeout
	_dread.start_chase()


func _escape_lines() -> PackedStringArray:
	if chapter < 2:
		return PackedStringArray([
			"you walk out onto the street.",
			"cold air. almost morning.",
			"behind you, arbes is still dark.",
			"you dont look back.",
			"",
			"escape from arbes — good ending",
		])
	if not _ran_past and str(_side.get("clock", "")) == "held":
		return PackedStringArray([
			"you walk out onto arbesovo náměstí.",
			"the clock at the tram stop says 4:48.",
			"then 4:49.",
			"petr finishes the site and goes home. first time in weeks.",
			"at two the next night, he vacuums.",
			"patrik makes his deadline. then switches to tea.",
			"GRINDSET s.r.o. reports one energy drink missing.",
			"mr. t writes a report about you. nobody reads it.",
			"",
			"escape from arbes — true ending",
		])
	return PackedStringArray([
		"you shove past him and out the door.",
		"the clock at the tram stop says 4:48. morning. finally.",
		"behind you, mr. t is already writing.",
		"at nine, an email: \"incident report — night shift\".",
		"the basement. the startup. the box. you.",
		"by friday your card doesn't open the front door anymore.",
		"you got out. just not the way you wanted.",
		"",
		"escape from arbes — good ending",
		"(you could've stood your ground.)",
	])


# --- Good ending: no fight, just run ----------------------------------------------

var _ran_past := false


func _run_past_mr_t() -> void:
	_ran_past = true
	phase = Phase.ENDING
	_clear_brief()
	_scene_lock = true
	_dialogue_busy = true
	if _dialogue:
		_dialogue.show_line("you", "...")
		await _dialogue.line_finished
		_dialogue.show_line("Mr. T", "hey — HEY. i know your name. i know which office.")
		await _dialogue.line_finished
		_dialogue.close()
	_dialogue_busy = false
	_scene_lock = false
	if _player and _player.has_method("add_trauma"):
		_player.add_trauma(0.45)
	if _main_door == null:
		_main_door = _find_entrance_door()
	if _main_door:
		_main_door.set_locked_state(false)
		_main_door.force_open()
		_begin_escape_whiteout(_main_door)
	else:
		_play_good_ending()


# --- Chapter 2: the flashlight acts up ---------------------------------------------

var _torch_cd := 6.0


## Every so often the flashlight stutters: short dropouts, sometimes a burst
## of two or three. Worse in the basement. Stops once the clock holds.
func _update_torch_flicker(delta: float) -> void:
	if _player == null or not _player.has_method("is_flashlight_on") or not _player.is_flashlight_on():
		return
	var fl = _player.get("flashlight")
	if fl and fl.get("flicker_amplitude") != null:
		fl.set("flicker_amplitude", 0.14)
	_torch_cd -= delta
	if _torch_cd > 0.0:
		return
	var cellar := _player.global_position.y < -1.0
	_torch_cd = randf_range(3.0, 8.0) if cellar else randf_range(7.0, 16.0)
	var bursts := randi_range(1, 3 if cellar else 2)
	for i in bursts:
		_player.hitch_flashlight(randf_range(0.12, 0.45))
		await get_tree().create_timer(randf_range(0.18, 0.5)).timeout


# --- Scares ----------------------------------------------------------------------------

var _scared := {}            # one-shot scares that have played: once per night, loads included
var _cellar_ghost: Node3D


## Chapter 1, mid-cigarette, over in half a second: a bang on a dark ground-floor
## window of the yard whips your head round and a creature is at the glass, lit
## for a few frames (only it, not the room behind). Gone.
## (Who it really is stays hidden until the finale: never show or name him here.)
const YARD_WINDOWS := [Vector3(8.71, 0.0, 23.92), Vector3(18.46, 0.0, 23.92)]   # res1, room_1
## Built with the level and kept "visible" far below it, so its first appearance
## has nothing left to compile (that froze the scare for half a second).
const CREATURE_PARKED := Vector3(13.0, -60.0, 20.0)
var _creature: Node3D
var _unease: Unease
var _dread: CellarDread
var _phone: Phone


func _yard_knock() -> void:
	if not _smoking or _scared.has("knock") or _player == null:
		return
	_scare_done("knock")
	var pp := _player.global_position
	var win: Vector3 = YARD_WINDOWS[0]
	if YARD_WINDOWS[1].distance_to(pp) < win.distance_to(pp):
		win = YARD_WINDOWS[1]
	var face := win + Vector3(-0.05, 2.2, 0.3)
	_creature.position = win + Vector3(-0.08, 0, 1.2)
	_creature.rotation = Vector3(0, PI, 0)
	var lamp := OmniLight3D.new()
	lamp.position = win + Vector3(0.3, 1.5, -0.7)     # from below, like a torch under the chin
	lamp.light_color = Color(1.0, 0.86, 0.7)
	lamp.light_energy = 0.0
	lamp.omni_range = 4.0
	lamp.light_cull_mask = Creature.LAYER
	_level.add_child(lamp)

	_set_player_locked(true)
	var torch: Node3D = _player.flashlight
	var was_on: bool = _player.is_flashlight_on()
	torch.visible = false
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("play", "door_close", face, 16.0, 0.5)
		ga.call("scare", 4.0)
	_player.look_toward(face, 0.12)
	_player.zoom_to(face, 0.45, 0.12)
	await get_tree().create_timer(0.12).timeout
	_player.add_trauma(0.9)
	_tape_glitch(0.35)
	lamp.light_energy = 2.8
	var tw := create_tween()
	tw.tween_property(_creature, "position:z", win.z + 0.42, 0.07).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(lamp, "light_energy", 0.5, 0.04)
	tw.tween_property(lamp, "light_energy", 3.0, 0.04)
	tw.tween_interval(0.1)
	await tw.finished
	_creature.position = CREATURE_PARKED
	lamp.queue_free()
	_player.focus_release()
	_set_player_locked(false)
	if was_on:
		torch.visible = true
		_player.hitch_flashlight(0.35)
	_toast("—WHAT. what the fuck was that?")
	await get_tree().create_timer(2.6).timeout
	if _smoking:
		_toast("...nobody. it's 4am. nobody's here.")


## Remember it in the save on disk too: that one was written before the scare.
func _scare_done(key: String) -> void:
	_scared[key] = true
	var sg := get_node_or_null("/root/SaveGame")
	var data: Dictionary = sg.call("read") if sg else {}
	if data.is_empty() or int(data.get("seed", 0)) != _seed:
		return
	var flags: Dictionary = data.get("flags", {})
	flags["scared"] = _scared.keys()
	data["flags"] = flags
	sg.call("write", data, false)


## The tape tears for a moment (post_grade.gdshader).
## The picture's shader (post_grade), if there is one.
func _tape() -> ShaderMaterial:
	var view := _player.get_viewport().get_parent() as SubViewportContainer
	return view.material as ShaderMaterial if view else null


func _tape_glitch(duration: float) -> void:
	var tape := _tape()
	if tape == null:
		return
	var tear := func(v: float) -> void: tape.set_shader_parameter("glitch", v)
	create_tween().tween_method(tear, 0.22, 0.0, duration)


func _update_cellar_scares() -> void:
	if _player == null or _player_floor() != -1 or _scene_lock or _cellar_ghost != null:
		return
	if not _scared.has("ghost") and _player_in_room(-1, "west_corridor_south") \
			and _player.global_position.z < 30.0:
		_scare_done("ghost")
		_cellar_ghost_scare()
	if not _scared.has("slam") and _player_in_room(-1, CellarDressing.CLOCK_ROOM) \
			and _player.global_position.z < 6.4:
		_scare_done("slam")
		_clock_room_slam()


## Basement, heading north to the clock: someone at the far end, the torch dies,
## steps run at you in the dark, a breath of silence, and it is in your face.
func _cellar_ghost_scare() -> void:
	_torch_cd = 9.0   # no random flicker over the reveal
	_cellar_ghost = _creature
	var torch: Node3D = _player.flashlight
	var was_on: bool = _player.is_flashlight_on()
	var ga := get_node_or_null("/root/GameAudio")
	var floor_y := _floor_y_at(-1)
	_creature.rotation = Vector3.ZERO     # facing south, at you
	_creature.global_position = Vector3(22.2, floor_y, maxf(_player.global_position.z - 8.0, 9.6))
	if ga:
		ga.call("play", "creak", _creature.global_position, 6.0, 0.6)
	await get_tree().create_timer(1.1).timeout
	torch.visible = false
	_creature.position = CREATURE_PARKED
	if ga:
		ga.call("play", "switch", _player.global_position, 0.0, 0.7)
	await get_tree().create_timer(0.55).timeout
	for i in 8:
		if ga:
			ga.call("play", "step", _player.global_position + Vector3(0, 0, -lerpf(8.0, 0.9, i / 7.0)), 3.0 + i * 1.5, 0.6)
		await get_tree().create_timer(0.27 - i * 0.022).timeout
	_dread.whisper(_player.global_position + Vector3(0, 1.6, 0) + _player.global_transform.basis.z * 0.5, 4.0)
	await get_tree().create_timer(0.7).timeout
	if not _player_locked and _player_floor() == -1:
		await _cellar_face(floor_y)
	_creature.position = CREATURE_PARKED
	_creature.rotation = Vector3.ZERO
	await get_tree().create_timer(0.5).timeout
	if was_on:
		torch.visible = true
		_player.hitch_flashlight(0.35)
	_cellar_ghost = null
	await get_tree().create_timer(0.6).timeout
	_toast("...no. no no. there was something there.")


## A third of a second of it, lit from under the chin, leaning into the camera.
func _cellar_face(floor_y: float, it: Node3D = _creature) -> void:
	var dir := -_player.global_transform.basis.z
	if _dread._reach(dir, 3.0) < 2.2:
		dir = -dir      # a wall in front of you: then it is behind you
	var at := _player.global_position + dir * 1.9
	it.global_position = Vector3(at.x, floor_y - 0.38, at.z)      # crouching: the skull comes in at eye level
	it.rotation = Vector3(0.3, atan2(-dir.x, -dir.z), 0)
	var face := Vector3(_player.global_position.x, floor_y + 1.66, _player.global_position.z) + dir * 0.9
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.86, 0.7)
	lamp.light_energy = 2.6
	lamp.omni_range = 3.0
	lamp.light_cull_mask = Creature.LAYER
	_level.add_child(lamp)
	lamp.global_position = face + Vector3(0, -0.5, 0) - dir * 0.4
	_set_player_locked(true)
	var ga := get_node_or_null("/root/GameAudio")
	if ga:
		ga.call("scare", 4.0)
	_player.look_toward(face, 0.06)
	_player.add_trauma(1.0)
	_tape_glitch(0.4)
	var tw := create_tween()
	tw.tween_property(it, "global_position", it.global_position - dir * 0.22, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(lamp, "light_energy", 0.4, 0.04)
	tw.tween_property(lamp, "light_energy", 3.0, 0.04)
	tw.tween_interval(0.14)
	await tw.finished
	lamp.queue_free()
	_set_player_locked(false)


func _floor_y_at(floor_i: int) -> float:
	var room := _get_room_node(floor_i, CellarDressing.CLOCK_ROOM) if floor_i == -1 else null
	if room:
		return float(room.get_meta("floor_y", -3.6))
	return float(floor_i) * FLOOR_H


## Walking into the clock room: the door bangs shut behind you and the bulb pops.
func _clock_room_slam() -> void:
	var door := _find_door_for_room(-1, CellarDressing.CLOCK_ROOM)
	var ga := get_node_or_null("/root/GameAudio")
	if door and door.is_open():
		door.force_close(false)
	var at: Vector3 = _door_world_pos(door) + Vector3(0, 1.2, 0) if door else _player.global_position
	if ga:
		ga.call("play", "door_close", at, 12.0, 0.7)
		ga.call("play", "thud", at, 6.0, 0.5)
		if ga.has_method("scare"):
			ga.call("scare", -4.0)
	if _player.has_method("add_trauma"):
		_player.add_trauma(0.7)
	var room := _get_room_node(-1, CellarDressing.CLOCK_ROOM)
	if room:
		for l in room.find_children("*", "Light3D", true, false):
			var light := l as Light3D
			var e := light.light_energy
			var tw := create_tween()
			tw.tween_property(light, "light_energy", e * 3.0, 0.05)
			tw.tween_property(light, "light_energy", 0.0, 0.08)
			tw.tween_interval(0.25)
			tw.tween_property(light, "light_energy", e * 0.35, 0.04)
			tw.tween_property(light, "light_energy", 0.0, 0.1)
		if ga:
			ga.call("play", "switch", room.global_position + Vector3(0, 2.4, 0), 6.0, 1.6)
	await get_tree().create_timer(0.9).timeout
	_cinematic_look(at, 0.35)
	_toast("—fuck. FUCK. ...it's just the door. it's just the door.")
