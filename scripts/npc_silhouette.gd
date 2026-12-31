extends Node3D
class_name NpcSilhouette

## Low-poly SA-style 3D NPC. Interact opens story dialogue via story_id.
## Keeps the legacy public API used by StoryDirector (setup, idle modes, FX).

@export var story_id: String = ""
@export var display_name: String = "???"
@export var texture_path: String = "" ## Model path (.glb / PackedScene). Name kept for API compat.
@export var sprite_height: float = 1.75
@export var interactable: bool = true
## Keep albedo texture from the imported model (scanned / Mixamo characters).
@export var use_model_texture: bool = false

const CHAR_SHADER := "res://shaders/character_ps1.gdshader"
const REF_MODEL_HEIGHT := 1.85
const SIT_ANIM_PATH := "res://assets/characters/animations/sit_idle.res"
const SIT_ANIM_NAME := "Sit_Idle"
## Match level_builder room light cull masks so lit rooms also light NPCs.
const VISUAL_LAYERS := 1 | 2 | 4 | 8 | 16 # world|corridor|apartment|entrance|stairs

# Quaternius Ultimate Modular Men (+ Mixamo / legacy KayKit names as fallback).
const ANIM_IDLE := [
	"CharacterArmature|Idle", "CharacterArmature|Idle_Neutral",
	"Idle", "Idle_Neutral", "Unarmed_Idle",
	"mixamo_com", "/mixamo_com",
]
const ANIM_DANCE := [
	"mixamo_com", "/mixamo_com",
	"Hip Hop Dancing", "HipHopDancing",
]
const ANIM_WALK := ["CharacterArmature|Walk", "Walk", "Walking_A", "Walking_B", "Walking_C"]
const ANIM_RUN := ["CharacterArmature|Run", "Run", "Running_A", "Running_B"]
const ANIM_TYPE := [
	"CharacterArmature|Interact", "Interact",
	"CharacterArmature|Wave", "Wave", "Use_Item", "Idle",
]
const ANIM_SIT := [SIT_ANIM_NAME, "Sit_Idle", "CharacterArmature|Idle_Neutral", "Idle_Neutral"]
const ANIM_SLEEP := [
	"CharacterArmature|Death", "Death",
	"Lie_Idle", "Lie_Pose", "Sit_Floor_Idle",
	"CharacterArmature|Idle_Neutral", "Idle_Neutral",
]
const ANIM_WINDUP := [
	"CharacterArmature|Idle_Gun_Pointing", "Idle_Gun_Pointing",
	"CharacterArmature|Idle_Sword", "Idle_Sword", "Idle",
]
const ANIM_LUNGE := [
	"CharacterArmature|Punch_Right", "Punch_Right",
	"CharacterArmature|Punch_Left", "Punch_Left",
	"CharacterArmature|Kick_Right", "Kick_Right",
	"Unarmed_Melee_Attack_Punch_A",
]
const ANIM_HIT := [
	"CharacterArmature|HitRecieve", "HitRecieve",
	"CharacterArmature|HitRecieve_2", "HitRecieve_2",
	"Hit_A", "Hit_B",
]
const ANIM_WAVE := ["CharacterArmature|Wave", "Wave"]
const ANIM_TALK := ["CharacterArmature|Interact", "Interact"]
const ANIM_STARTLE := ["CharacterArmature|HitRecieve_2", "HitRecieve_2"]
## Native ground speed of the walk / run clips at model scale 1 (m/s) — used to
## scale playback so feet don't skate.
const WALK_CLIP_SPEED := 1.35
const RUN_CLIP_SPEED := 4.2
const ANIM_CRUMPLE := ["CharacterArmature|Death", "Death", "Death_A", "Death_B"]

const HIDE_NAME_HINTS := [
	"knife", "crossbow", "throwable", "spellbook", "wand", "staff",
	"axe", "shield", "mug", "cape", "hat", "hood", "quiver", "sword",
	"gun", "weapon",
]

## Night-grade defaults (unused while silhouettes are pure black).
const GRADE_DARK := 0.0
const GRADE_DESAT := 0.0
const GRADE_STRENGTH := 0.0
const GRADE_TINT := Color(1, 1, 1, 1)
const SLEEP_PITCH := -90.0
const SLEEP_Y_LIFT := 0.18

var _model_root: Node3D
var _visual: Node3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _body: StaticBody3D
var _mesh_mats: Array[ShaderMaterial] = []
var _threat_tint: Color = Color(1, 1, 1, 1)
var _fx_tween: Tween
var _breath_tween: Tween
var _idle_tween: Tween
var _crumpled: bool = false
var _idle_mode: String = "none"
var _approach_scale: float = 1.0
var _base_model_scale: float = 1.0
var _current_anim: String = ""
var _locomotion: String = "idle" # idle | walk | run
var _rng := RandomNumberGenerator.new()
var _sit_bones_hooked: bool = false


func _ready() -> void:
	add_to_group("story_npc")
	_rng.randomize()
	_ensure_model()
	_ensure_collision()


func setup(id: String, tex: String, height: float = 1.75, label: String = "",
		keep_texture: bool = false) -> void:
	story_id = id
	texture_path = tex
	sprite_height = height
	use_model_texture = keep_texture
	if label != "":
		display_name = label
	_ensure_model()
	_ensure_collision()
	_apply_scale()


func interact(player: Node = null) -> void:
	if not interactable:
		return
	react("talk")
	var story := get_tree().get_first_node_in_group("story_director")
	if story != null and story.has_method("on_npc_interact"):
		story.on_npc_interact(story_id, self, player)


## "E  talk to Petr"
func interact_hint() -> String:
	return "talk to " + display_name if interactable and display_name != "" else ""


func set_interactable(enabled: bool) -> void:
	interactable = enabled
	if _body:
		_body.collision_layer = 1 if enabled else 0


func set_threat_tint(tint: Color) -> void:
	_threat_tint = tint
	if not _crumpled:
		_apply_tint(_threat_tint)


func set_approach_scale(scale_mul: float) -> void:
	_approach_scale = clampf(scale_mul, 0.35, 1.35)
	_apply_scale()


func set_idle_mode(mode: String) -> void:
	_idle_mode = mode
	_kill_idle()
	_kill_breath()
	_locomotion = "idle"
	_reset_pose_offsets()
	# Sleeping / typing NPCs keep their heads down.
	set_head_look(mode != "sleep" and mode != "type")
	_set_asleep(mode == "sleep")
	match mode:
		"sit", "type":
			_apply_sit_pose()
			_play_clip_group(ANIM_SIT, true)
		"sleep":
			_apply_sleep_pose()
		"dance":
			_play_clip_group(ANIM_DANCE, true)
		"party":
			_play_clip_group(ANIM_IDLE, true)
			_start_party_idle()
		"pose", "hang", "climb":
			# Frozen on the wave's raised-arm frame: a hand sign for photos,
			# one hand on the railing, reaching up the turret.
			hold_clip(ANIM_WAVE, 0.42)
		"vr":      # arms out in front, waiting for the next block
			_play_clip_group(ANIM_WINDUP, true)
		"stalk":
			_play_clip_group(ANIM_IDLE, true)
			start_idle_breath()
		_:
			_play_clip_group(ANIM_IDLE, true)


func play_locomotion(speed: float) -> void:
	if _crumpled:
		return
	var next := "idle"
	if speed > 2.2:
		next = "run"
	elif speed > 0.15:
		next = "walk"
	if next == _locomotion and _anim and _anim.is_playing():
		if _react_busy <= 0.0:
			_match_stride(speed)
		return
	_locomotion = next
	_react_busy = 0.0
	match next:
		"run":
			_play_clip_group(ANIM_RUN, true)
		"walk":
			_play_clip_group(ANIM_WALK, true)
		_:
			_play_clip_group(ANIM_IDLE, true)
	_match_stride(speed)


func _match_stride(speed: float) -> void:
	if _anim == null:
		return
	var sc := maxf(_base_model_scale * _approach_scale, 0.1)
	match _locomotion:
		"run":
			_anim.speed_scale = clampf(speed / (RUN_CLIP_SPEED * sc), 0.6, 1.8)
		"walk":
			_anim.speed_scale = clampf(speed / (WALK_CLIP_SPEED * sc), 0.5, 1.8)
		_:
			_anim.speed_scale = 1.0


# --- Reactions -------------------------------------------------------------------

var _greeted := false
var _react_busy := 0.0
var _startle_cd := 0.0
var _last_cam := Vector3.INF


## "greet" (wave), "talk" (gesture + nod), "startle" (flinch), "nod".
## Seated / sleeping NPCs only use the head so their pose never breaks.
func react(kind: String) -> void:
	if _crumpled or _anim == null:
		return
	var standing := (_idle_mode == "none" or _idle_mode == "party") and _locomotion == "idle"
	var hl: HeadLook = null
	if _skeleton:
		hl = _skeleton.get_node_or_null("HeadLook") as HeadLook
	if _idle_mode in ["sleep", "pose", "hang", "climb"]:
		return
	match kind:
		"greet":
			if standing:
				_one_shot(ANIM_WAVE)
			elif hl:
				hl.nod()
		"talk":
			if hl:
				hl.nod()
			if standing:
				_one_shot(ANIM_TALK)
		"startle":
			if standing:
				_one_shot(ANIM_STARTLE)
		"nod":
			if hl:
				hl.nod()


func _one_shot(group: Array) -> void:
	var clip := _resolve_clip(group)
	if clip == "":
		return
	var a := _anim.get_animation(clip)
	if a:
		a.loop_mode = Animation.LOOP_NONE
	_current_anim = clip
	_anim.speed_scale = 1.0
	_anim.play(clip, 0.2)
	_react_busy = a.length if a else 1.0


func _physics_process(delta: float) -> void:
	if _react_busy > 0.0:
		_react_busy -= delta
		if _react_busy <= 0.0 and not _crumpled and _locomotion == "idle":
			if _idle_mode == "none" or _idle_mode == "stalk" or _idle_mode == "party":
				_play_clip_group(ANIM_IDLE, true)
			elif _idle_mode == "vr":
				_play_clip_group(ANIM_WINDUP, true)
	_startle_cd = maxf(_startle_cd - delta, 0.0)
	if story_id == "mr_t" or _crumpled or not is_inside_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var d := Vector2(cp.x - global_position.x, cp.z - global_position.z).length()
	var near_floor := absf(cp.y - global_position.y) < 2.6
	var cam_speed := 0.0
	if _last_cam != Vector3.INF and delta > 0.0:
		cam_speed = Vector2(cp.x - _last_cam.x, cp.z - _last_cam.z).length() / delta
	_last_cam = cp
	if not near_floor:
		return
	if not _greeted and d < 3.6:
		_greeted = true
		react("greet")
	elif d < 1.4 and cam_speed > 3.5 and _startle_cd <= 0.0:
		_startle_cd = 6.0
		react("startle")


func face_direction(dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	# Models face +Z; yaw so +Z aligns with movement/look.
	rotation.y = atan2(dir.x, dir.z)


## Turn towards `dir` over a few frames, for anyone on the move.
func steer(dir: Vector3, delta: float) -> void:
	if Vector2(dir.x, dir.z).length_squared() > 0.000001:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 1.0 - exp(-9.0 * delta))


func face_toward(world_pos: Vector3) -> void:
	face_direction(world_pos - global_position)


## Dialogue: whoever stands turns to face you (sitting / lying ones only look).
func turn_toward(world_pos: Vector3) -> void:
	if not _idle_mode in ["none", "party", "stalk", "vr"]:
		return
	var dir := world_pos - global_position
	var yaw := rotation.y + angle_difference(rotation.y, atan2(dir.x, dir.z))
	create_tween().tween_property(self, "rotation:y", yaw, 0.4).set_trans(Tween.TRANS_SINE)


## Middle of the face, whatever the pose.
func head_position() -> Vector3:
	var bone := _skeleton.find_bone("Head") if _skeleton else -1
	if bone < 0:
		return global_position + Vector3.UP * sprite_height * 0.9
	# The bone sits at the neck. The rigs are imported at ~100x, hence normalized().
	var head := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)
	return head.origin + head.basis.y.normalized() * 0.1


func pulse_objective() -> void:
	if _visual == null or _crumpled:
		return
	_kill_fx()
	_apply_tint(Color(1.0, 0.92, 0.7, 1.0))
	_fx_tween = create_tween()
	_fx_tween.tween_method(_set_temp_scale, _approach_scale * 1.08, _approach_scale, 0.5)
	_fx_tween.parallel().tween_callback(func ():
		if not _crumpled:
			_apply_tint(_threat_tint)
	)


func flash_hit(intensity: float = 1.0) -> void:
	if _visual == null or _crumpled:
		return
	_kill_fx()
	_play_clip_group(ANIM_HIT, false)
	var hot := Color(1.0, 0.55, 0.45, 1.0).lerp(Color(1, 1, 1, 1), 1.0 - intensity)
	_apply_tint(hot)
	_fx_tween = create_tween()
	_fx_tween.set_parallel(true)
	_fx_tween.tween_method(_set_temp_scale, _approach_scale * (1.0 + 0.08 * intensity), _approach_scale, 0.28)
	_fx_tween.tween_callback(func ():
		if not _crumpled:
			_apply_tint(_threat_tint)
			if _idle_mode == "stalk":
				_play_clip_group(ANIM_IDLE, true)
	)


func pulse_telegraph(duration: float = 0.45) -> void:
	if _visual == null or _crumpled:
		return
	_kill_fx()
	_kill_breath()
	_play_clip_group(ANIM_WINDUP, true)
	var hot := Color(0.95, 0.25, 0.2, 1.0)
	_apply_tint(hot)
	_fx_tween = create_tween()
	var pulses := maxi(2, int(duration / 0.12))
	for i in pulses:
		_fx_tween.tween_method(_set_temp_scale, _approach_scale * 1.1, _approach_scale * 0.96, 0.12)
	_fx_tween.tween_callback(func ():
		if is_instance_valid(_visual) and not _crumpled:
			_apply_tint(_threat_tint)
			_apply_scale()
	)


func play_lunge() -> void:
	if _crumpled:
		return
	_play_clip_group(ANIM_LUNGE, false)


func start_idle_breath() -> void:
	if _visual == null or _crumpled:
		return
	_kill_breath()
	_breath_tween = create_tween()
	_breath_tween.set_loops()
	_breath_tween.tween_method(_set_temp_scale, _approach_scale * 1.02, _approach_scale, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breath_tween.tween_method(_set_temp_scale, _approach_scale, _approach_scale * 1.02, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func stop_idle_breath() -> void:
	_kill_breath()
	_apply_scale()


func set_head_look(enabled: bool) -> void:
	if _skeleton:
		var hl := _skeleton.get_node_or_null("HeadLook") as HeadLook
		if hl:
			hl.looking = enabled


func play_crumple() -> void:
	set_head_look(false)
	_crumpled = true
	set_interactable(false)
	_kill_fx()
	_kill_breath()
	_kill_idle()
	_play_clip_group(ANIM_CRUMPLE, false)
	_fx_tween = create_tween()
	_fx_tween.set_parallel(true)
	_fx_tween.tween_method(_apply_tint, _threat_tint, Color(0.35, 0.08, 0.08, 1.0), 0.85)
	_fx_tween.tween_method(_set_temp_scale, _approach_scale, _approach_scale * 0.85, 0.85)
	_fx_tween.chain().tween_callback(func (): visible = false)


func get_portrait_model_path() -> String:
	return texture_path


# --- Internals --------------------------------------------------------------

func _ensure_model() -> void:
	if texture_path == "":
		return
	if _model_root != null and is_instance_valid(_model_root):
		# Already built for this path?
		if str(_model_root.get_meta("model_path", "")) == texture_path:
			return
		_model_root.queue_free()
		_model_root = null
		_visual = null
		_anim = null
		_mesh_mats.clear()

	if not ResourceLoader.exists(texture_path):
		push_warning("NpcSilhouette: missing model %s" % texture_path)
		_spawn_fallback_mesh()
		return

	var packed := load(texture_path)
	if not (packed is PackedScene):
		push_warning("NpcSilhouette: unsupported model resource %s" % texture_path)
		_spawn_fallback_mesh()
		return
	_model_root = (packed as PackedScene).instantiate() as Node3D
	if _model_root == null:
		push_warning("NpcSilhouette: failed to instance %s" % texture_path)
		_spawn_fallback_mesh()
		return

	_model_root.set_meta("model_path", texture_path)
	_model_root.name = "Model"
	add_child(_model_root)
	_visual = _model_root
	_anim = _find_animation_player(_model_root)
	_skeleton = _find_skeleton(_model_root)
	if _skeleton and _skeleton.get_node_or_null("HeadLook") == null:
		var hl := HeadLook.new()
		hl.name = "HeadLook"
		hl.facing_node = self
		_skeleton.add_child(hl)
	_ensure_sit_animation()
	_hide_fantasy_props(_model_root)
	if CharacterLook.has_look(story_id):
		_mesh_mats = CharacterLook.apply(_model_root, story_id)
	else:
		_apply_character_materials(_model_root)
	_apply_visual_layers(_model_root)
	_base_model_scale = sprite_height / REF_MODEL_HEIGHT
	_apply_scale()
	if _idle_mode == "none":
		_play_clip_group(ANIM_IDLE, true)


func _spawn_fallback_mesh() -> void:
	## Visible stand-in if a GLB failed to import/load.
	var body := MeshInstance3D.new()
	body.name = "FallbackBody"
	var cap := CapsuleMesh.new()
	cap.radius = 0.22
	cap.height = maxf(1.2, sprite_height)
	body.mesh = cap
	body.position.y = cap.height * 0.5
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.68, 0.58)
	body.set_surface_override_material(0, mat)
	body.layers = VISUAL_LAYERS
	add_child(body)
	_model_root = body
	_visual = body
	_model_root.set_meta("model_path", texture_path)
	_base_model_scale = 1.0
	_apply_scale()


func _ensure_contact_shadow() -> void:
	## Soft blob under the feet: grounds the NPC even under shadowless fill light.
	if has_node("ContactShadow"):
		return
	var d := Decal.new()
	d.name = "ContactShadow"
	d.texture_albedo = load("res://assets/textures/decals/blob_shadow.png")
	d.size = Vector3(0.95, 0.5, 0.95)
	d.position = Vector3(0, 0.05, 0)
	d.modulate = Color(1, 1, 1, 0.75)
	d.upper_fade = 0.6
	d.lower_fade = 0.3
	add_child(d)


func _ensure_collision() -> void:
	_ensure_contact_shadow()
	if _body == null:
		_body = StaticBody3D.new()
		_body.name = "InteractBody"
		_body.collision_layer = 1 if interactable else 0
		_body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.55, sprite_height, 0.45)
		shape.shape = box
		shape.position.y = sprite_height * 0.5
		_body.add_child(shape)
		add_child(_body)
	else:
		var shape := _body.get_child(0) as CollisionShape3D
		if shape and shape.shape is BoxShape3D:
			(shape.shape as BoxShape3D).size = Vector3(0.55, sprite_height, 0.45)
			shape.position.y = sprite_height * 0.5


func _find_animation_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var found := _find_animation_player(c)
		if found:
			return found
	return null


func _ensure_sit_animation() -> void:
	## Custom sit clip (Quaternius ships none). Feet are Root-parented IK targets.
	if _anim == null:
		return
	if _anim.has_animation(SIT_ANIM_NAME):
		return
	if not ResourceLoader.exists(SIT_ANIM_PATH):
		push_warning("NpcSilhouette: missing sit animation %s" % SIT_ANIM_PATH)
		return
	var sit := load(SIT_ANIM_PATH) as Animation
	if sit == null:
		return
	var lib: AnimationLibrary = _anim.get_animation_library("")
	if lib == null:
		lib = AnimationLibrary.new()
		_anim.add_animation_library("", lib)
	lib.add_animation(SIT_ANIM_NAME, sit.duplicate(true))


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null


func _hide_fantasy_props(n: Node) -> void:
	var lname := String(n.name).to_lower()
	for hint in HIDE_NAME_HINTS:
		if hint in lname:
			if n is Node3D:
				(n as Node3D).visible = false
			break
	for c in n.get_children():
		_hide_fantasy_props(c)


func _apply_character_materials(n: Node) -> void:
	var shader := load(CHAR_SHADER) as Shader
	if shader == null:
		return
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var count := mi.mesh.get_surface_count() if mi.mesh else 0
		for si in count:
			var src := mi.get_active_material(si)
			var albedo_tex: Texture2D = null
			if src is BaseMaterial3D:
				albedo_tex = (src as BaseMaterial3D).albedo_texture
			elif src is ShaderMaterial:
				var maybe: Variant = (src as ShaderMaterial).get_shader_parameter("albedo_texture")
				if maybe is Texture2D:
					albedo_tex = maybe as Texture2D
			var mat := ShaderMaterial.new()
			mat.shader = shader
			if use_model_texture and albedo_tex != null:
				mat.set_shader_parameter("albedo_color", Color(1, 1, 1, 1))
				mat.set_shader_parameter("albedo_texture", albedo_tex)
				mat.set_shader_parameter("use_texture", 1.0)
			elif use_model_texture and src is BaseMaterial3D:      # painted in plain colours
				mat.set_shader_parameter("albedo_color", (src as BaseMaterial3D).albedo_color)
				mat.set_shader_parameter("use_texture", 0.0)
			else:
				mat.set_shader_parameter("albedo_color", Color(0, 0, 0, 1))
				mat.set_shader_parameter("use_texture", 0.0)
			mat.set_shader_parameter("tint", Color(1, 1, 1, 1))
			mi.set_surface_override_material(si, mat)
			_mesh_mats.append(mat)
	for c in n.get_children():
		_apply_character_materials(c)


func _apply_visual_layers(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).layers = VISUAL_LAYERS
	for c in n.get_children():
		_apply_visual_layers(c)


func _apply_tint(tint: Color) -> void:
	for mat in _mesh_mats:
		if is_instance_valid(mat):
			mat.set_shader_parameter("tint", tint)


func _apply_scale() -> void:
	if _visual:
		_visual.scale = Vector3.ONE * (_base_model_scale * _approach_scale)


func _set_temp_scale(mul: float) -> void:
	if _visual and not _crumpled:
		_visual.scale = Vector3.ONE * (_base_model_scale * mul)


func _play_clip_group(candidates: Array, loop: bool) -> void:
	if _anim == null:
		return
	var clip := _resolve_clip(candidates)
	if clip == "":
		return
	if clip == _current_anim and _anim.is_playing() and loop:
		return
	_current_anim = clip
	var anim := _anim.get_animation(clip)
	if anim:
		anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_anim.speed_scale = 1.0
	# Blend between clips instead of snapping.
	_anim.play(clip, 0.22)


func _resolve_clip(candidates: Array) -> String:
	## Match exact names, then library-prefixed variants Godot may invent on import.
	for name in candidates:
		var key := str(name)
		if _anim.has_animation(key):
			return key
	var available: PackedStringArray = _anim.get_animation_list()
	for name in candidates:
		var want := str(name)
		# Strip glTF "Armature|" prefix for fuzzy match.
		var short := want.get_slice("|", want.get_slice_count("|") - 1)
		for clip in available:
			var c := str(clip)
			if c == want or c.ends_with("/" + want) or c.ends_with("|" + want):
				return c
			if c == short or c.ends_with("/" + short) or c.ends_with("|" + short):
				return c
	return ""


func _start_type_idle() -> void:
	_idle_tween = create_tween()
	_idle_tween.set_loops()
	_idle_tween.tween_callback(func ():
		if _crumpled:
			return
		if _rng.randf() < 0.35:
			_play_clip_group(ANIM_TYPE, true)
	)
	_idle_tween.tween_interval(1.1)


## Plays a clip and stops on one frame (frac of its length) to hold a pose.
func hold_clip(group: Array, frac: float) -> void:
	if _anim == null:
		return
	var clip := _resolve_clip(group)
	if clip == "":
		return
	var a := _anim.get_animation(clip)
	_current_anim = clip
	_anim.speed_scale = 1.0
	_anim.play(clip, 0.15)
	_anim.seek((a.length if a else 1.0) * frac, true)
	_anim.pause()


## Peak-party idle: bouncing on the beat, swaying, the odd "ayyy" wave.
func _start_party_idle() -> void:
	if _visual == null:
		return
	_idle_tween = create_tween()
	_idle_tween.set_loops()
	for i in 2:
		var lean := 4.0 if i == 0 else -4.0
		_idle_tween.tween_property(_visual, "position:y", 0.07, 0.17).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_idle_tween.parallel().tween_property(_visual, "rotation_degrees:z", lean, 0.24).set_trans(Tween.TRANS_SINE)
		_idle_tween.tween_property(_visual, "position:y", 0.0, 0.31).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_idle_tween.tween_callback(func ():
		if _crumpled or _react_busy > 0.0:
			return
		if _rng.randf() < 0.12:
			_one_shot(ANIM_WAVE)
	)


## Eyes shut for as long as he sleeps.
func _set_asleep(on: bool) -> void:
	if _skeleton == null:
		return
	var pose := _skeleton.get_node_or_null("SleepPose") as SleepPose
	if on and pose == null:
		pose = SleepPose.new()
		pose.name = "SleepPose"
		pose.body = self
		_skeleton.add_child(pose)
	elif not on and pose:
		pose.queue_free()
	var lids := _skeleton.find_child("Blinker", true, false)
	if lids and lids.get("material"):
		lids.set_process(not on)
		lids.get("material").set_shader_parameter("albedo_texture", lids.get("closed_tex") if on else lids.get("open_tex"))


func _reset_pose_offsets() -> void:
	if _visual:
		_visual.position = Vector3.ZERO
		_visual.rotation_degrees.x = 0.0
		_visual.rotation_degrees.z = 0.0
	_clear_sit_bone_overrides()
	_set_lower_body_visible(true)
	_set_feet_visible(true)
	_ensure_collision()
	if _body:
		var shape := _body.get_child(0) as CollisionShape3D
		if shape and shape.shape is BoxShape3D:
			(shape.shape as BoxShape3D).size = Vector3(0.55, sprite_height, 0.45)
			shape.position.y = sprite_height * 0.5


func _apply_sit_pose() -> void:
	## Custom Sit_Idle: hips ~0.5m, thighs forward, feet on floor. Legs stay visible.
	_clear_sit_bone_overrides()
	_set_lower_body_visible(true)
	_set_feet_visible(true)
	if _visual:
		_visual.position = Vector3.ZERO
		_visual.rotation_degrees.x = 0.0
	_reshape_collision(Vector3(0.7, sprite_height * 0.55, 0.75), sprite_height * 0.35)


func _apply_sleep_pose() -> void:
	## Quaternius has no lie clip: tip Idle onto its back, SleepPose does the rest.
	_clear_sit_bone_overrides()
	hold_clip(ANIM_IDLE, 0.0)
	if _visual:
		_visual.rotation_degrees.x = SLEEP_PITCH
		_visual.position.y = SLEEP_Y_LIFT
		_visual.rotation_degrees.y = 0.0
	_set_lower_body_visible(true)
	_set_feet_visible(true)
	# On the back the body stretches from the feet (origin) towards -Z.
	_reshape_collision(Vector3(0.9, 0.5, sprite_height + 0.1), 0.25, -sprite_height * 0.5)


func _hook_sit_bones() -> void:
	pass


func _process(_delta: float) -> void:
	pass


func _apply_sit_bone_overrides() -> void:
	pass


func _clear_sit_bone_overrides() -> void:
	if _skeleton:
		_skeleton.clear_bones_global_pose_override()
	_sit_bones_hooked = false
	set_process(false)

func _set_lower_body_visible(visible_flag: bool) -> void:
	if _model_root == null:
		return
	_set_name_mesh_visible(_model_root, ["leg"], visible_flag)


func _set_feet_visible(visible_flag: bool) -> void:
	if _model_root == null:
		return
	_set_name_mesh_visible(_model_root, ["foot", "feet"], visible_flag)


func _set_name_mesh_visible(n: Node, hints: Array, visible_flag: bool) -> void:
	var lname := String(n.name).to_lower()
	if n is MeshInstance3D:
		for hint in hints:
			if str(hint) in lname:
				(n as MeshInstance3D).visible = visible_flag
				break
	for c in n.get_children():
		_set_name_mesh_visible(c, hints, visible_flag)


func _reshape_collision(size: Vector3, y_center: float, z_center: float = 0.0) -> void:
	_ensure_collision()
	if _body == null:
		return
	var shape := _body.get_child(0) as CollisionShape3D
	if shape and shape.shape is BoxShape3D:
		(shape.shape as BoxShape3D).size = size
		shape.position.y = y_center
		shape.position.z = z_center


func _kill_fx() -> void:
	if _fx_tween:
		_fx_tween.kill()
		_fx_tween = null


func _kill_breath() -> void:
	if _breath_tween:
		_breath_tween.kill()
		_breath_tween = null


func _kill_idle() -> void:
	if _idle_tween:
		_idle_tween.kill()
		_idle_tween = null
