extends Node3D
class_name Atmosphere

## Night WorldEnvironment (star sky) + exterior moonlight.
## Moonlight only hits exterior / courtyard layers — never apartment interiors.

@export var courtyard_center: Vector3 = Vector3(13.6, 4.5, 20.5)

const LAYER_WORLD := 1
const LAYER_CORRIDOR := 2
const LAYER_APARTMENT := 4
const LAYER_ENTRANCE := 8
const LAYER_STAIRS := 16
const LAYER_EXTERIOR := 32
const LAYER_LID := 1 << 11     # shadow-only lid under the roof: for the moon, never for a torch

func _ready() -> void:
	_build_environment()
	_build_lights()

func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = _make_night_sky()
	env.sky_custom_fov = 70.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Low global ambient — rooms stay dark until their own lights are on.
	env.ambient_light_color = Color(0.05, 0.07, 0.12)
	env.ambient_light_energy = 0.1

	# Distance haze: nothing within ~15 m, then a thin cold veil that greys
	# the far blocks out (SSPŠ across the square stays readable), PS1 draw
	# distance without the black wall.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.035, 0.04, 0.055)
	env.fog_light_energy = 1.0
	env.fog_density = 0.45
	env.fog_depth_begin = 15.0
	env.fog_depth_end = 170.0
	env.fog_depth_curve = 0.8
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.35

	# Volumetric fog: visible light shafts from lamps / flashlight / streetlights.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.022
	env.volumetric_fog_albedo = Color(0.9, 0.9, 0.95)
	env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.92

	# Contact shadows + bounce light.
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.45   # lamps are nearly all the light there is indoors
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 1.6
	env.ssil_sharpness = 0.9
	env.ssil_normal_rejection = 1.0

	# Reflections on polished floors.
	env.ssr_enabled = true
	env.ssr_max_steps = 72
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 2.4
	env.ssr_depth_tolerance = 0.25

	# Bloom on bulbs, lamps, screens.
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 1.0
	env.glow_strength = 1.0
	env.glow_bloom = 0.02
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.85
	env.glow_hdr_scale = 2.0
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.6)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.8)
	env.set_glow_level(4, 0.5)
	env.set_glow_level(5, 0.3)
	env.set_glow_level(6, 0.0)

	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.tonemap_white = 4.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.0

	world_env.environment = env
	add_child(world_env)


func _make_night_sky() -> Sky:
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/night_sky.gdshader")
	mat.set_shader_parameter("stars", load("res://assets/textures/exterior/night_starfield.png"))
	mat.set_shader_parameter("skyline", load("res://assets/textures/exterior/skyline.png"))
	sky.sky_material = mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	return sky

func _build_lights() -> void:
	# Cool moonlight — exterior facades + courtyard / world only.
	var moon := DirectionalLight3D.new()
	moon.name = "Moonlight"
	moon.light_color = Color(0.55, 0.62, 0.85)
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 26.0
	moon.light_angular_distance = 0.5
	moon.light_volumetric_fog_energy = 1.6
	moon.shadow_bias = 0.03
	moon.shadow_normal_bias = 1.5
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL   # redrawn every frame: one pass, not two
	# The outer shell alone keeps it out of the rooms: thousands of indoor props
	# would otherwise be redrawn into its shadow map every frame.
	moon.shadow_caster_mask = LAYER_EXTERIOR | LAYER_WORLD | LAYER_LID
	moon.light_specular = 0.06
	# With shadows on, moonlight only reaches interiors through the windows.
	moon.light_cull_mask = 0xFFFFF
	moon.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	add_child(moon)

	var courtyard_fill := OmniLight3D.new()
	courtyard_fill.name = "CourtyardFill"
	courtyard_fill.position = courtyard_center
	courtyard_fill.light_color = Color(0.45, 0.55, 0.8)
	courtyard_fill.light_energy = 0.35
	courtyard_fill.omni_range = 16.0
	courtyard_fill.shadow_enabled = false
	courtyard_fill.light_cull_mask = LAYER_EXTERIOR | LAYER_WORLD
	add_child(courtyard_fill)

	# Weak broken bulb near the entrance hall — short range to avoid wall bleed.
	var bulb := OmniLight3D.new()
	bulb.name = "BrokenBulb"
	bulb.set_script(preload("res://scripts/flicker_light.gd"))
	bulb.position = Vector3(13.6, 2.2, 39.7)
	bulb.light_color = Color(1.0, 0.75, 0.45)
	bulb.omni_range = 3.2
	bulb.omni_attenuation = 1.8
	bulb.shadow_enabled = false
	bulb.light_cull_mask = LAYER_ENTRANCE | LAYER_WORLD | LAYER_EXTERIOR
	bulb.set("base_energy", 0.28)
	bulb.set("amplitude", 0.1)
	bulb.set("speed", 1.1)
	add_child(bulb)

	# Distant streetlight glow through the south entrance area
	var street := SpotLight3D.new()
	street.name = "StreetlightBleed"
	street.position = Vector3(13.6, 3.8, 48.8)
	street.rotation_degrees = Vector3(-35.0, 180.0, 0.0)
	street.light_color = Color(0.85, 0.7, 0.45)
	street.light_energy = 0.55
	street.spot_range = 14.0
	street.spot_angle = 40.0
	street.shadow_enabled = false
	street.light_size = 0.15
	street.light_volumetric_fog_energy = 3.0
	street.light_cull_mask = LAYER_ENTRANCE | LAYER_WORLD | LAYER_EXTERIOR | LAYER_CORRIDOR
	add_child(street)
