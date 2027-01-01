extends Node

## Autoload "GraphicsSettings": every user-facing display / rendering option,
## quality presets, persistence (user://settings.cfg) and live application to
## the running game. The SettingsMenu UI is generated from DEFS.
##
## "Ray tracing" here means what Godot's Forward+ renderer offers without
## hardware RT: SDFGI (real-time GI traced through signed distance fields),
## screen-space ray-marched reflections (SSR) and indirect light (SSIL).

signal changed(key: String)

const PATH := "user://settings.cfg"
const BASE_EXPOSURE := 1.25
const BASE_GRAIN := 0.025
const BASE_ABERRATION := 0.0018
const BASE_VIGNETTE := 0.42

## Each entry: key, tab, label, kind ("choice" | "slider"), default, plus
## options (choice) or min/max/step/fmt (slider), and an optional hint.
var DEFS: Array = [
	# --- DISPLAY ----------------------------------------------------------------
	{"key": "window_mode", "tab": "DISPLAY", "label": "Window", "kind": "choice", "default": 0,
		"options": ["Windowed", "Fullscreen", "Exclusive fullscreen"]},
	{"key": "vsync", "tab": "DISPLAY", "label": "V-Sync", "kind": "choice", "default": 1,
		"options": ["Off", "On", "Adaptive"]},
	{"key": "fps_limit", "tab": "DISPLAY", "label": "Frame limit", "kind": "choice", "default": 0,
		"options": ["Unlimited", "30", "60", "90", "120", "144", "240"]},
	{"key": "fov", "tab": "DISPLAY", "label": "Field of view", "kind": "slider", "default": 75.0,
		"min": 60.0, "max": 110.0, "step": 1.0, "fmt": "%d°"},
	{"key": "brightness", "tab": "DISPLAY", "label": "Brightness", "kind": "slider", "default": 1.0,
		"min": 0.6, "max": 1.8, "step": 0.05, "fmt": "%.2f"},
	{"key": "show_fps", "tab": "DISPLAY", "label": "FPS counter", "kind": "choice", "default": 0,
		"options": ["Off", "On"]},

	# --- RENDERING ----------------------------------------------------------------
	{"key": "preset", "tab": "RENDERING", "label": "Quality preset", "kind": "choice", "default": 0,
		"options": ["Low", "Medium", "High", "Ultra", "Custom"],
		"hint": "Sets every rendering and lighting option at once."},
	{"key": "render_scale", "tab": "RENDERING", "label": "Render scale", "kind": "slider", "default": 1.0,
		"min": 0.5, "max": 2.0, "step": 0.05, "fmt": "%d%%", "fmt_mul": 100.0,
		"hint": "3D resolution. Above 100% supersamples."},
	{"key": "upscaler", "tab": "RENDERING", "label": "Upscaler", "kind": "choice", "default": 0,
		"options": ["Bilinear", "FSR 1.0", "FSR 2.2", "MetalFX Spatial", "MetalFX Temporal"],
		"hint": "Used when render scale is below 100%. MetalFX needs a Mac."},
	{"key": "sharpness", "tab": "RENDERING", "label": "Upscale sharpness", "kind": "slider", "default": 0.2,
		"min": 0.0, "max": 2.0, "step": 0.1, "fmt": "%.1f", "hint": "FSR: 0 = sharpest."},
	{"key": "msaa", "tab": "RENDERING", "label": "MSAA", "kind": "choice", "default": 2,
		"options": ["Off", "2x", "4x", "8x"]},
	{"key": "screen_aa", "tab": "RENDERING", "label": "Post AA", "kind": "choice", "default": 1,
		"options": ["Off", "FXAA", "SMAA"]},
	{"key": "taa", "tab": "RENDERING", "label": "Temporal AA", "kind": "choice", "default": 0,
		"options": ["Off", "On"]},
	{"key": "aniso", "tab": "RENDERING", "label": "Texture filtering", "kind": "choice", "default": 3,
		"options": ["Off", "2x", "4x", "8x", "16x"]},
	{"key": "snow", "tab": "RENDERING", "label": "Snowfall", "kind": "choice", "default": 2,
		"options": ["Off", "Light", "Heavy"]},
	{"key": "dust", "tab": "RENDERING", "label": "Dust motes", "kind": "choice", "default": 1,
		"options": ["Off", "On"]},

	# --- LIGHTING & RAY TRACING -------------------------------------------------
	{"key": "sdfgi", "tab": "LIGHTING", "label": "Ray-traced GI (SDFGI)", "kind": "choice", "default": 0,
		"options": ["Off", "Low", "Medium", "High", "Ultra"],
		"hint": "Light bounces traced through a distance field. Expensive."},
	{"key": "ssr", "tab": "LIGHTING", "label": "Ray-marched reflections", "kind": "choice", "default": 2,
		"options": ["Off", "Low", "High", "Ultra"]},
	{"key": "ssil", "tab": "LIGHTING", "label": "Indirect light (SSIL)", "kind": "choice", "default": 2,
		"options": ["Off", "Low", "Medium", "High", "Ultra"]},
	{"key": "ssao", "tab": "LIGHTING", "label": "Ambient occlusion", "kind": "choice", "default": 3,
		"options": ["Off", "Low", "Medium", "High", "Ultra"]},
	{"key": "shadows", "tab": "LIGHTING", "label": "Shadow quality",
		"hint": "Moon and flashlight shadows.", "kind": "choice", "default": 2,
		"options": ["Low", "Medium", "High", "Ultra"]},
	{"key": "fog", "tab": "LIGHTING", "label": "Volumetric fog", "kind": "choice", "default": 2,
		"options": ["Off", "Low", "High", "Ultra"]},
	{"key": "bloom", "tab": "LIGHTING", "label": "Bloom", "kind": "choice", "default": 1,
		"options": ["Off", "On"]},

	# --- EFFECTS ------------------------------------------------------------------
	{"key": "vhs", "tab": "EFFECTS", "label": "VHS tape", "kind": "slider", "default": 1.0,
		"min": 0.0, "max": 1.5, "step": 0.05, "fmt": "%d%%", "fmt_mul": 100.0},
	{"key": "grain", "tab": "EFFECTS", "label": "Film grain", "kind": "slider", "default": 1.0,
		"min": 0.0, "max": 2.0, "step": 0.05, "fmt": "%d%%", "fmt_mul": 100.0},
	{"key": "aberration", "tab": "EFFECTS", "label": "Chromatic aberration", "kind": "slider", "default": 1.0,
		"min": 0.0, "max": 2.0, "step": 0.05, "fmt": "%d%%", "fmt_mul": 100.0},
	{"key": "vignette", "tab": "EFFECTS", "label": "Vignette", "kind": "slider", "default": 1.0,
		"min": 0.0, "max": 1.5, "step": 0.05, "fmt": "%d%%", "fmt_mul": 100.0},
	{"key": "grading", "tab": "EFFECTS", "label": "Color grading", "kind": "choice", "default": 1,
		"options": ["Off", "On"]},
	{"key": "torch_lag", "tab": "EFFECTS", "label": "Flashlight lag", "kind": "choice", "default": 1,
		"options": ["Off", "On"], "hint": "The beam trails a little behind where you look."},

	# --- AUDIO ----------------------------------------------------------------------
	{"key": "volume", "tab": "AUDIO", "label": "Master volume", "kind": "slider", "default": 1.0,
		"min": 0.0, "max": 1.0, "step": 0.01, "fmt": "%d%%", "fmt_mul": 100.0},
]

const TABS := ["DISPLAY", "RENDERING", "LIGHTING", "EFFECTS", "AUDIO"]

## Values per preset for every key the preset controls.
const PRESETS := [
	{ # Low
		"render_scale": 0.75, "upscaler": 1, "msaa": 0, "screen_aa": 1, "taa": 0, "aniso": 1,
		"snow": 1, "dust": 0, "sdfgi": 0, "ssr": 0, "ssil": 0, "ssao": 1, "shadows": 0,
		"fog": 0, "bloom": 1},
	{ # Medium
		"render_scale": 1.0, "upscaler": 0, "msaa": 1, "screen_aa": 1, "taa": 0, "aniso": 2,
		"snow": 2, "dust": 1, "sdfgi": 0, "ssr": 1, "ssil": 0, "ssao": 2, "shadows": 1,
		"fog": 1, "bloom": 1},
	{ # High (the game's tuned look)
		"render_scale": 1.0, "upscaler": 0, "msaa": 2, "screen_aa": 1, "taa": 0, "aniso": 3,
		"snow": 2, "dust": 1, "sdfgi": 0, "ssr": 2, "ssil": 2, "ssao": 3, "shadows": 2,
		"fog": 2, "bloom": 1},
	{ # Ultra
		"render_scale": 1.0, "upscaler": 0, "msaa": 2, "screen_aa": 2, "taa": 1, "aniso": 4,
		"snow": 2, "dust": 1, "sdfgi": 1, "ssr": 3, "ssil": 3, "ssao": 4, "shadows": 2,
		"fog": 2, "bloom": 1},
]

var values: Dictionary = {}
var _fps_label: Label
var _applying_preset := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for d in DEFS:
		values[d["key"]] = d["default"]
	# Fresh installs (and settings from before v2) start on the Low preset.
	if not _load():
		for k in PRESETS[0]:
			values[k] = PRESETS[0][k]
		values["preset"] = 0
		_save()
	_apply_global()
	get_tree().node_added.connect(_on_node_added)
	set_process(true)


func _process(_delta: float) -> void:
	if _fps_label and _fps_label.visible:
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()


# --- Public API ---------------------------------------------------------------------

func def_of(key: String) -> Dictionary:
	for d in DEFS:
		if d["key"] == key:
			return d
	return {}


func get_value(key: String) -> Variant:
	return values.get(key, def_of(key).get("default"))


func set_value(key: String, v: Variant) -> void:
	if values.get(key) == v:
		return
	values[key] = v
	if key != "window_mode":
		_keep_window_mode()
	if key == "preset":
		if int(v) < PRESETS.size():
			_applying_preset = true
			for k in PRESETS[int(v)]:
				values[k] = PRESETS[int(v)][k]
				changed.emit(k)
			_applying_preset = false
	elif not _applying_preset and _is_preset_key(key) and int(values["preset"]) != 4:
		values["preset"] = 4  # Custom
		changed.emit("preset")
	_save()
	_apply_global()
	apply_to_scene()
	changed.emit(key)


func reset_defaults() -> void:
	for d in DEFS:
		values[d["key"]] = d["default"]
	_keep_window_mode()
	_save()
	_apply_global()
	apply_to_scene()
	for d in DEFS:
		changed.emit(d["key"])


func metal_available() -> bool:
	return RenderingServer.get_current_rendering_driver_name().to_lower().contains("metal")


# --- Persistence ---------------------------------------------------------------------

const SETTINGS_VERSION := 2


func _load() -> bool:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return false
	if int(cf.get_value("meta", "version", 1)) < SETTINGS_VERSION:
		return false
	for d in DEFS:
		var k: String = d["key"]
		if cf.has_section_key("graphics", k):
			values[k] = cf.get_value("graphics", k)
	return true


func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", SETTINGS_VERSION)
	for k in values:
		cf.set_value("graphics", k, values[k])
	cf.save(PATH)


func _is_preset_key(key: String) -> bool:
	return PRESETS[0].has(key)


# --- Application -----------------------------------------------------------------------

## Fullscreen can also be entered with the window's own button: adopt that, or
## changing any other setting would throw the player back to a window.
func _keep_window_mode() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var now := 0
	match DisplayServer.window_get_mode():
		DisplayServer.WINDOW_MODE_FULLSCREEN:
			now = 1
		DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
			now = 2
	if int(get_value("window_mode")) != now:
		values["window_mode"] = now
		changed.emit("window_mode")


func _apply_global() -> void:
	## Window / engine-wide state; safe in any scene.
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var wm: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN,
			DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][int(get_value("window_mode"))]
		if DisplayServer.window_get_mode() != wm:
			DisplayServer.window_set_mode(wm)
		DisplayServer.window_set_vsync_mode([DisplayServer.VSYNC_DISABLED, DisplayServer.VSYNC_ENABLED,
			DisplayServer.VSYNC_ADAPTIVE][int(get_value("vsync"))])
	Engine.max_fps = [0, 30, 60, 90, 120, 144, 240][int(get_value("fps_limit"))]
	var vol := float(get_value("volume"))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(vol, 0.0001)))
	AudioServer.set_bus_mute(0, vol <= 0.001)

	# Shadow resolution & filtering are renderer-wide.
	var sq := int(get_value("shadows"))
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][sq], true)
	var filt: int = [RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA][sq]
	RenderingServer.positional_soft_shadow_filter_set_quality(filt)
	RenderingServer.directional_soft_shadow_filter_set_quality(filt)

	var ao := int(get_value("ssao"))
	if ao > 0:
		RenderingServer.environment_set_ssao_quality(ao - 1, ao < 3, 0.5, [1, 2, 2, 3][ao - 1], 50.0, 300.0)
	var il := int(get_value("ssil"))
	if il > 0:
		RenderingServer.environment_set_ssil_quality(il - 1, il < 3, 0.5, [2, 3, 4, 4][il - 1], 50.0, 300.0)
	var gi := int(get_value("sdfgi"))
	if gi > 0:
		RenderingServer.environment_set_sdfgi_ray_count([RenderingServer.ENV_SDFGI_RAY_COUNT_16,
			RenderingServer.ENV_SDFGI_RAY_COUNT_32, RenderingServer.ENV_SDFGI_RAY_COUNT_64,
			RenderingServer.ENV_SDFGI_RAY_COUNT_128][gi - 1])
		RenderingServer.environment_set_sdfgi_frames_to_converge([RenderingServer.ENV_SDFGI_CONVERGE_IN_30_FRAMES,
			RenderingServer.ENV_SDFGI_CONVERGE_IN_20_FRAMES, RenderingServer.ENV_SDFGI_CONVERGE_IN_15_FRAMES,
			RenderingServer.ENV_SDFGI_CONVERGE_IN_10_FRAMES][gi - 1])
	var fog := int(get_value("fog"))
	if fog > 0:
		var fs: int = [64, 96, 160][fog - 1]
		RenderingServer.environment_set_volumetric_fog_volume_size(fs, [48, 96, 160][fog - 1])
		RenderingServer.environment_set_volumetric_fog_filter_active(fog > 1)


func _on_node_added(n: Node) -> void:
	# Main scene builds its environment / dressing in _ready & deferred calls:
	# re-apply once those exist.
	if n.name == "WorldEnvironment" or n.name == "SetDressing" or n is SubViewportContainer:
		call_deferred("apply_to_scene")


func apply_to_scene() -> void:
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	_ensure_fps_label()
	var vp := scene.get_node_or_null("SubViewportContainer/GameViewport") as SubViewport
	if vp:
		_apply_viewport(vp)
	var container := scene.get_node_or_null("SubViewportContainer") as SubViewportContainer
	if container and container.material is ShaderMaterial:
		_apply_post(container.material as ShaderMaterial)
	var we := scene.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we and we.environment:
		_apply_environment(we.environment)
	var player := scene.find_child("Player", true, false)
	if player:
		var cam := player.get("camera") as Camera3D
		if cam:
			player.set("_base_fov", float(get_value("fov")))
			cam.fov = float(get_value("fov"))
	var sd := scene.find_child("SetDressing", true, false)
	if sd and sd.has_method("apply_settings"):
		sd.call("apply_settings")


func _apply_viewport(vp: SubViewport) -> void:
	var scale := float(get_value("render_scale"))
	var up := int(get_value("upscaler"))
	if up >= 3 and not metal_available():
		up = 1
	vp.fsr_sharpness = float(get_value("sharpness"))
	var temporal_up := scale < 0.999 and (up == 2 or up == 4)
	# Temporal upscalers do their own AA; MSAA/TAA on top only costs time.
	vp.msaa_3d = Viewport.MSAA_DISABLED if temporal_up else [Viewport.MSAA_DISABLED, Viewport.MSAA_2X,
		Viewport.MSAA_4X, Viewport.MSAA_8X][int(get_value("msaa"))]
	vp.use_taa = int(get_value("taa")) == 1 and not temporal_up
	vp.scaling_3d_scale = scale
	if scale >= 0.999:
		# Supersampling (>100%) or native: plain bilinear resolve.
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	else:
		vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR,
			Viewport.SCALING_3D_MODE_FSR2, Viewport.SCALING_3D_MODE_METALFX_SPATIAL,
			Viewport.SCALING_3D_MODE_METALFX_TEMPORAL][up]
	vp.screen_space_aa = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_FXAA,
		Viewport.SCREEN_SPACE_AA_SMAA][int(get_value("screen_aa"))]
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X,
		Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][int(get_value("aniso"))]
	vp.positional_shadow_atlas_size = [2048, 4096, 8192, 16384][int(get_value("shadows"))]


func _apply_environment(env: Environment) -> void:
	env.tonemap_exposure = BASE_EXPOSURE * float(get_value("brightness"))
	env.ssao_enabled = int(get_value("ssao")) > 0
	env.ssil_enabled = int(get_value("ssil")) > 0
	var ssr := int(get_value("ssr"))
	env.ssr_enabled = ssr > 0
	if ssr > 0:
		env.ssr_max_steps = [32, 72, 128][ssr - 1]
	env.volumetric_fog_enabled = int(get_value("fog")) > 0
	env.glow_enabled = int(get_value("bloom")) == 1
	var gi := int(get_value("sdfgi"))
	env.sdfgi_enabled = gi > 0
	if gi > 0:
		env.sdfgi_use_occlusion = true
		env.sdfgi_read_sky_light = false
		env.sdfgi_cascades = [3, 4, 4, 6][gi - 1]
		env.sdfgi_min_cell_size = [0.4, 0.25, 0.2, 0.15][gi - 1]
		env.sdfgi_energy = 0.9
		env.sdfgi_bounce_feedback = 0.4
		env.sdfgi_normal_bias = 1.1
		env.sdfgi_probe_bias = 1.1


## The game's tape look for anything drawn outside its viewport (intro, the walk).
func tape_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/post_grade.gdshader")
	_apply_post(m)
	return m


func _apply_post(m: ShaderMaterial) -> void:
	m.set_shader_parameter("vhs", float(get_value("vhs")))
	m.set_shader_parameter("grain_amount", BASE_GRAIN * float(get_value("grain")))
	m.set_shader_parameter("aberration", BASE_ABERRATION * float(get_value("aberration")))
	m.set_shader_parameter("vignette_strength", clampf(BASE_VIGNETTE * float(get_value("vignette")), 0.0, 1.0))
	m.set_shader_parameter("grading_amount", float(get_value("grading")))


func _ensure_fps_label() -> void:
	if _fps_label == null:
		var layer := CanvasLayer.new()
		layer.layer = 120
		add_child(layer)
		_fps_label = Label.new()
		# Bottom-right corner, clear of the objective (top-left) and hints (top-right).
		_fps_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		_fps_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_fps_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_fps_label.offset_right = -10
		_fps_label.offset_bottom = -6
		_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_fps_label.add_theme_font_size_override("font_size", 13)
		_fps_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.7))
		_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_fps_label.add_theme_constant_override("outline_size", 3)
		var f := load("res://assets/fonts/GeistMono-Regular.ttf") as Font
		if f:
			_fps_label.add_theme_font_override("font", f)
		layer.add_child(_fps_label)
	_fps_label.visible = int(get_value("show_fps")) == 1
