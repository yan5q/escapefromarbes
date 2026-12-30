extends Node

## Boots the game world in a native-resolution SubViewport. The container
## carries the post-process pass (grading, vignette, grain, aberration).

const POST_SHADER := "res://shaders/post_grade.gdshader"

# Street-level entrance sits entrance_drop (1.7m) below the corridor floor.
@export var player_spawn: Vector3 = Vector3(13.6, -1.6, 44.5)

@onready var viewport_container: SubViewportContainer = $SubViewportContainer
@onready var game_viewport: SubViewport = $SubViewportContainer/GameViewport
@onready var player: CharacterBody3D = $SubViewportContainer/GameViewport/World/Player

func _ready() -> void:
	viewport_container.stretch = true
	viewport_container.stretch_shrink = 1
	game_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	game_viewport.handle_input_locally = true
	game_viewport.msaa_3d = Viewport.MSAA_4X
	# Runtime occluders (StaticBatcher) only work when the viewport opts in.
	game_viewport.use_occlusion_culling = true
	game_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	game_viewport.use_debanding = true
	game_viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
	viewport_container.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var post := ShaderMaterial.new()
	post.shader = load(POST_SHADER)
	viewport_container.material = post
	var dressing := SetDressing.new()
	dressing.name = "SetDressing"
	$SubViewportContainer/GameViewport/World.add_child(dressing)
	var zones := MapZones.new()
	zones.name = "MapZones"
	add_child(zones)
	player.global_position = player_spawn
