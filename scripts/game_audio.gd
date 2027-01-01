extends Node
## Game audio (autoload "GameAudio").
##
## - One-shots from the Kenney RPG pack (CC0): footsteps, doors, switches,
##   pickups, cloth rustle, distant creaks. 2D or positional, pooled players.
## - Procedural ambience via AudioStreamGenerator: indoor room tone (soft brown
##   noise + faint mains hum) and outdoor wind (gusting band-limited noise),
##   cross-faded by zone.
## - A reverb on the SFX bus that follows the zone: tight in flats, wet in
##   tiled bathrooms, big and echoing in the stairwell and corridors, almost dry
##   outside.

const DIR := "res://assets/audio/kenney/"
const MIX_RATE := 22050.0

const SETS := {
	"step": ["footstep00", "footstep01", "footstep02", "footstep03", "footstep04",
		"footstep05", "footstep06", "footstep07", "footstep08", "footstep09"],
	"door_open": ["doorOpen_1", "doorOpen_2"],
	"door_close": ["doorClose_1", "doorClose_2", "doorClose_3", "doorClose_4"],
	"switch": ["metalClick"],
	"latch": ["metalLatch"],
	"pickup": ["handleSmallLeather", "handleSmallLeather2", "clothBelt"],
	"cloth": ["cloth1", "cloth2", "cloth3", "cloth4"],
	"creak": ["creak1", "creak2", "creak3"],
	"thud": ["dropLeather"],
	"flesh": ["chop", "knifeSlice", "knifeSlice2"],
	"metal": ["metalPot1", "metalPot2", "metalPot3"],
}

## zone -> [reverb room size, damping, wet, room tone gain, wind gain]
const ZONES := {
	"flat": [0.32, 0.6, 0.1, 1.0, 0.0],
	"bath": [0.38, 0.2, 0.22, 0.9, 0.0],
	"hall": [0.78, 0.35, 0.28, 0.75, 0.08],
	"stairs": [0.9, 0.3, 0.36, 0.6, 0.15],
	"outside": [0.15, 0.8, 0.03, 0.0, 1.0],
}

var _streams := {}
var _pool2d: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _sfx_bus := -1
var _amb_bus := -1
var _reverb: AudioEffectReverb
var _zone := "flat"
var _zone_mix := {}  # zone param blending
var _amb_player: AudioStreamPlayer
var _amb_pb: AudioStreamGeneratorPlayback
var _creak_timer := 30.0
# Noise state
var _brown := 0.0
var _brown2 := 0.0
var _wind_lp := 0.0
var _wind_lp2 := 0.0
var _gust := 0.5
var _gust_target := 0.5
var _hum_phase := 0.0
var _dread_a := 0.0
var _dread_b := 0.0
var _dread := 0.0
var _dread_t := 0.0
var _tone_gain := 1.0
var _wind_gain := 0.0
var _tone_target := 1.0
var _wind_target := 0.0
var _last_step_side := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_setup_buses()
	if _scare_stream == null:
		_scare_task = WorkerThreadPool.add_task(_make_scare)
	for k in SETS:
		var arr: Array = []
		for n in SETS[k]:
			var s := load(DIR + str(n) + ".ogg") as AudioStream
			if s:
				arr.append(s)
		_streams[k] = arr
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool2d.append(p)
	for i in 10:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.unit_size = 3.0
		p3.max_distance = 30.0
		p3.attenuation_filter_cutoff_hz = 6000.0
		p3.attenuation_filter_db = -18.0
		add_child(p3)
		_pool3d.append(p3)
	_amb_player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.25
	_amb_player.stream = gen
	_amb_player.bus = "Ambience"
	_amb_player.volume_db = -36.0
	add_child(_amb_player)
	_amb_player.play()
	_amb_pb = _amb_player.get_stream_playback() as AudioStreamGeneratorPlayback
	_apply_zone_instant("flat")


func _setup_buses() -> void:
	_sfx_bus = AudioServer.get_bus_index("SFX")
	if _sfx_bus < 0:
		AudioServer.add_bus()
		_sfx_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_sfx_bus, "SFX")
		AudioServer.set_bus_send(_sfx_bus, "Master")
		_reverb = AudioEffectReverb.new()
		_reverb.predelay_msec = 40.0
		_reverb.hipass = 0.15
		AudioServer.add_bus_effect(_sfx_bus, _reverb)
	else:
		_reverb = AudioServer.get_bus_effect(_sfx_bus, 0) as AudioEffectReverb
	_amb_bus = AudioServer.get_bus_index("Ambience")
	if _amb_bus < 0:
		AudioServer.add_bus()
		_amb_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_amb_bus, "Ambience")
		AudioServer.set_bus_send(_amb_bus, "Master")


# --- Public API -------------------------------------------------------------------

## Play a random sound from a set. `at` = world position (3D) or null (2D).
## The menu theme, and the intro's own: Broken Tape from the Arbes Music Pack (tools/soundtrack/).
const THEME := "res://assets/audio/music/arbes_theme.wav"
const INTRO_THEME := "res://assets/audio/music/arbes_c3.ogg"
const MUSIC_SCENES := ["res://scenes/Intro.tscn", "res://scenes/MainMenu.tscn"]
## The hidden Arbes Music Pack in the main menu: [title, path, line].
const MUSIC_PACK := [
	["Arbes", "res://assets/audio/music/arbes_theme.wav", "the original theme"],
	["Arbes II", "res://assets/audio/music/arbes_a2.ogg", "the theme played for real: organ, strings, music box"],
	["Dark Piano", "res://assets/audio/music/arbes_a3.ogg", "a low piano over the buzzing drone"],
	["Broken Tape", "res://assets/audio/music/arbes_c3.ogg", "the same piano on a dying tape (the intro)"],
]
const MUSIC_DB := -9.0
var _music: AudioStreamPlayer
var _music_tw: Tween
var _music_path := THEME


func _music_stream(path: String) -> AudioStream:
	var st := load(path) as AudioStream
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	return st


## The menu theme: starts on the intro ident, carries through the main menu
## and fades out on its own once any other scene (the game) takes over.
func music_start(fade: float = 3.0) -> void:
	if _music == null:
		_music = AudioStreamPlayer.new()
		_music.stream = _music_stream(_music_path)
		_music.bus = "Master"
		_music.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_music)
	if _music.playing and _music.volume_db > -40.0:
		return
	if _music_tw:
		_music_tw.kill()
	_music.volume_db = -40.0
	if not _music.playing:
		_music.play()
	_music_tw = create_tween()
	_music_tw.tween_property(_music, "volume_db", MUSIC_DB, fade).set_trans(Tween.TRANS_SINE)


## Switch the music to another track: a quick fade out, then the new one fades in.
func music_play(path: String, fade: float = 1.2) -> void:
	if _music == null:
		_music_path = path
		music_start(fade)
		return
	if path == _music_path and _music.playing:
		return
	_music_path = path
	if _music_tw:
		_music_tw.kill()
	_music_tw = create_tween()
	_music_tw.tween_property(_music, "volume_db", -50.0, 0.5 if _music.playing else 0.01)
	_music_tw.tween_callback(func ():
		_music.stream = _music_stream(path)
		_music.play()
	)
	_music_tw.tween_property(_music, "volume_db", MUSIC_DB, fade).set_trans(Tween.TRANS_SINE)


func music_track() -> String:
	return _music_path


## [seconds played, length] of what is on now.
func music_progress() -> Vector2:
	if _music == null or _music.stream == null or not _music.playing:
		return Vector2.ZERO
	return Vector2(_music.get_playback_position(), _music.stream.get_length())


func music_stop(fade: float = 2.5) -> void:
	if _music == null or not _music.playing:
		return
	if _music_tw:
		_music_tw.kill()
	_music_tw = create_tween()
	_music_tw.tween_property(_music, "volume_db", -60.0, fade).set_trans(Tween.TRANS_SINE)
	_music_tw.tween_callback(_music.stop)


## Loading's tram walk keeps the theme going although the game scene is
## already current behind it; it lets go when you step through the door.
var music_hold := false


func _update_music() -> void:
	if _music == null or not _music.playing or music_hold:
		return
	var sc := get_tree().current_scene
	if sc and not (sc.scene_file_path in MUSIC_SCENES) and _music.volume_db > -59.0 \
			and (_music_tw == null or not _music_tw.is_running()):
		music_stop()


static var _blip_streams := {}      # speaker -> AudioStreamWAV, made on their first word
var _blip_players: Array[AudioStreamPlayer] = []
var _blip_i := 0

## How everyone's talking sounds. hz: pitch; slide: how far it bends by the end;
## len: seconds; mix: harmonics 1, 2, 3...; air: breath noise; growl: Hz of a rough
## tremble; db: volume; vary: how much the pitch wanders from letter to letter.
const VOICES := {
	# round and plain: your own voice, in your head
	"you": {"hz": 285.0, "slide": 0.92, "len": 0.08, "mix": [1.0, 0.22, 0.06], "db": -20.0, "vary": 0.03},
	# hollow and bouncy, every syllable goes up
	"Petr": {"hz": 330.0, "slide": 1.22, "len": 0.07, "mix": [1.0, 0.0, 0.42, 0.0, 0.2], "db": -21.0, "vary": 0.1},
	# half asleep: low, long, breathy, sinking
	"Patrik": {"hz": 205.0, "slide": 0.72, "len": 0.13, "mix": [1.0, 0.35, 0.1], "air": 0.35, "db": -18.0, "vary": 0.03},
	# fast and nasal
	"Mario": {"hz": 480.0, "slide": 0.96, "len": 0.045, "mix": [0.5, 0.9, 0.7, 0.5, 0.3], "db": -23.0, "vary": 0.06},
	# a growl under the floor, never changing its tone
	"Mr. T": {"hz": 98.0, "slide": 0.88, "len": 0.16, "mix": [1.0, 0.8, 0.6, 0.45, 0.3, 0.2], "air": 0.12, "growl": 31.0, "db": -13.0, "vary": 0.01},
	"Martin": {"hz": 262.0, "slide": 1.12, "len": 0.06, "mix": [1.0, 0.5, 0.3, 0.12], "db": -20.0, "vary": 0.07},
	# old, hoarse and in no hurry to breathe
	"Sablík": {"hz": 132.0, "slide": 0.9, "len": 0.11, "mix": [1.0, 0.7, 0.5, 0.35, 0.2], "air": 0.25, "growl": 24.0, "db": -15.0, "vary": 0.12},
	"Pickle": {"hz": 150.0, "slide": 0.8, "len": 0.09, "mix": [1.0, 0.6, 0.35, 0.2], "db": -17.0, "vary": 0.02},
	"Junior admin": {"hz": 410.0, "slide": 1.05, "len": 0.06, "mix": [1.0, 0.2, 0.3], "db": -21.0, "vary": 0.08},
	"": {"hz": 380.0, "slide": 0.92, "len": 0.08, "mix": [1.0, 0.22, 0.06], "db": -21.0, "vary": 0.03},
}


## One beep of talking, old RPG style, in the speaker's own voice.
func blip(speaker: String) -> void:
	var who := speaker if VOICES.has(speaker) else ""
	if not _blip_streams.has(who):
		_blip_streams[who] = _make_blip(VOICES[who])
	if _blip_players.is_empty():
		for i in 3:
			var bp := AudioStreamPlayer.new()
			bp.bus = "SFX"
			add_child(bp)
			_blip_players.append(bp)
	var p := _blip_players[_blip_i]
	_blip_i = (_blip_i + 1) % _blip_players.size()
	var vary: float = VOICES[who]["vary"]
	p.stream = _blip_streams[who]
	p.pitch_scale = _rng.randf_range(1.0 - vary, 1.0 + vary)
	p.volume_db = VOICES[who]["db"]
	p.play()


static func _make_blip(v: Dictionary) -> AudioStreamWAV:
	var rate := 22050
	var length: float = v["len"]
	var n := int(rate * length)
	var mix: Array = v["mix"]
	var wave := PackedFloat32Array()
	wave.resize(n)
	var ph := 0.0
	var peak := 0.001
	for i in n:
		var t := float(i) / rate
		ph += TAU * float(v["hz"]) * lerpf(1.0, v["slide"], t / length) / rate
		var s := randf_range(-1.0, 1.0) * float(v.get("air", 0.0))
		for h in mix.size():
			s += float(mix[h]) * sin(ph * (h + 1))
		if v.has("growl"):
			s *= 0.65 + 0.35 * sin(TAU * float(v["growl"]) * t)
		s *= smoothstep(0.0, 0.01, t) * exp(-t * 1.8 / length) * clampf((length - t) / 0.02, 0.0, 1.0)
		wave[i] = s
		peak = maxf(peak, absf(s))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(wave[i] / peak * 0.6 * 32767.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = rate
	out.data = data
	return out


## Smoker's cough, yours: three barks, breath torn into noise over a hoarse voice.
static func cough() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for bark in [[0.0, 1.0, 0.24], [0.29, 0.8, 0.2], [0.55, 0.6, 0.32]]:
			var u: float = (t - bark[0]) / bark[2]
			if u > 0.0 and u < 1.0:
				low += (rng.randf_range(-1.0, 1.0) - low) * lerpf(0.5, 0.16, u)      # closes up as the air runs out
				ph += TAU * lerpf(210.0, 120.0, u) / rate
				s += float(bark[1]) * smoothstep(0.0, 0.03, u) * exp(-u * 4.0) * (low * 1.5 + 0.35 * sin(ph) + 0.2 * sin(ph * 2.0 + low))
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


## Somebody screaming because the door opened.
static func yell(hz: float) -> AudioStreamWAV:
	return _make_blip({"hz": hz, "slide": 0.72, "len": 1.1, "mix": [1.0, 0.9, 0.8, 0.6, 0.5, 0.3], "air": 0.5, "growl": 37.0})


## The school's alarm: a buzz on, a buzz off.
static func alarm_loop() -> AudioStreamWAV:
	var w := _make_blip({"hz": 720.0, "slide": 1.0, "len": 0.7, "mix": [1.0, 0.0, 0.5, 0.0, 0.3]})
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = w.data.size() / 2
	return w


## A fire: a low rush with splinters cracking in it, two seconds round.
static func fire_loop() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	var pop := 0.0
	for i in n:
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.06
		pop = rng.randf_range(0.3, 1.0) if rng.randf() < 0.0009 else pop * 0.992
		data.encode_s16(i * 2, int(clampf(low * 1.3 + pop * rng.randf_range(-0.7, 0.7), -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	return w


static var _scare_stream: AudioStreamWAV


## Synthesizing takes ~100 ms: done on a worker at boot, never in the scare itself.
var _scare_task := -1


func _finish_scare_task() -> void:
	if _scare_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_scare_task)
		_scare_task = -1


func _exit_tree() -> void:
	_finish_scare_task()


static func _make_scare() -> void:
	var rate := 44100
	var n := int(rate * 1.7)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 447
	var freqs := [92.5, 98.0, 138.6, 146.8, 207.7, 311.1, 440.0, 466.2]
	var ph := []
	ph.resize(freqs.size())
	ph.fill(0.0)
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var env := minf(t / 0.008, 1.0) * exp(-t * 2.2)
		var v := 0.0
		for k in freqs.size():
			ph[k] = fposmod(ph[k] + freqs[k] * (1.0 + 0.004 * sin(t * 31.0 + k)) / rate, 1.0)
			v += (2.0 * ph[k] - 1.0) * (0.16 if k < 4 else 0.1)   # saws
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35
		v += lp * 1.4 * exp(-t * 9.0)                                # noise hit
		v += sin(TAU * (55.0 - 25.0 * t) * t) * 0.9 * exp(-t * 5.0)  # sub thump
		v = tanh(v * env * 1.6) * 0.95
		data.encode_s16(i * 2, int(v * 32767.0))
	_scare_stream = AudioStreamWAV.new()
	_scare_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_scare_stream.mix_rate = rate
	_scare_stream.data = data


## Loud jumpscare stinger, synthesized once: a detuned dissonant brass-like
## stab with a noise burst and a sub thump, ringing out for ~1.6 s.
func scare(volume_db: float = 4.0) -> void:
	_finish_scare_task()
	var p := AudioStreamPlayer.new()
	p.stream = _scare_stream
	p.volume_db = volume_db
	p.bus = "Master"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func play(set_name: String, at: Variant = null, volume_db: float = 0.0, pitch: float = 1.0,
		pitch_jitter: float = 0.06) -> void:
	var arr: Array = _streams.get(set_name, [])
	if arr.is_empty():
		return
	var stream: AudioStream = arr[_rng.randi() % arr.size()]
	var pt := pitch * (1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter))
	if at is Vector3:
		var p3 := _free3d()
		p3.stream = stream
		p3.volume_db = volume_db
		p3.pitch_scale = pt
		p3.global_position = at
		p3.play()
	else:
		var p := _free2d()
		p.stream = stream
		p.volume_db = volume_db
		p.pitch_scale = pt
		p.play()


## Footstep on a surface material id (from the floor collider's meta).
func footstep(surface: String, sprinting: bool, crouching: bool) -> void:
	set_zone_from_surface(surface)
	var vol := -11.0
	var pitch := 1.0
	match surface:
		"generic_room", "room_carpet", "carpet":
			vol = -17.0
			pitch = 0.82
		"corridor", "entrance_hall", "stairs", "kitchen", "bathroom":
			vol = -9.0
			pitch = 1.08
		"courtyard_exterior", "courtyard_deck", "exterior", "street":
			vol = -12.0
			pitch = 0.72
	if sprinting:
		vol += 4.0
		pitch *= 1.04
	if crouching:
		vol -= 8.0
	# Alternate feet slightly so it doesn't machine-gun.
	_last_step_side = -_last_step_side
	play("step", null, vol, pitch * (1.0 + 0.025 * _last_step_side), 0.07)


func set_zone_from_surface(surface: String) -> void:
	var z := "flat"
	match surface:
		"corridor", "entrance_hall":
			z = "hall"
		"stairs":
			z = "stairs"
		"bathroom":
			z = "bath"
		"courtyard_exterior", "courtyard_deck", "courtyard_bench", "exterior", "street", "roof":
			z = "outside"
	set_zone(z)


func set_zone(z: String) -> void:
	if z == _zone or not ZONES.has(z):
		return
	_zone = z
	var p: Array = ZONES[z]
	_tone_target = float(p[3])
	_wind_target = float(p[4])
	if _reverb:
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(_reverb, "room_size", float(p[0]), 0.8)
		tw.tween_property(_reverb, "damping", float(p[1]), 0.8)
		tw.tween_property(_reverb, "wet", float(p[2]), 0.8)


func _apply_zone_instant(z: String) -> void:
	_zone = z
	var p: Array = ZONES[z]
	if _reverb:
		_reverb.room_size = float(p[0])
		_reverb.damping = float(p[1])
		_reverb.wet = float(p[2])
		_reverb.dry = 1.0
	_tone_target = float(p[3])
	_wind_target = float(p[4])
	_tone_gain = _tone_target
	_wind_gain = _wind_target


# --- Internals --------------------------------------------------------------------

func _free2d() -> AudioStreamPlayer:
	for p in _pool2d:
		if not p.playing:
			return p
	return _pool2d[_rng.randi() % _pool2d.size()]


func _free3d() -> AudioStreamPlayer3D:
	for p in _pool3d:
		if not p.playing:
			return p
	return _pool3d[_rng.randi() % _pool3d.size()]


func _process(delta: float) -> void:
	_update_music()
	_fill_ambience()
	_tone_gain = move_toward(_tone_gain, _tone_target, delta * 0.6)
	_wind_gain = move_toward(_wind_gain, _wind_target, delta * 0.6)
	# Rare distant creaks indoors — the building settling. Never in menus.
	if get_tree().paused:
		return
	_creak_timer -= delta
	if _creak_timer <= 0.0:
		_creak_timer = _rng.randf_range(28.0, 70.0)
		if _zone != "outside":
			var cam := get_viewport().get_camera_3d()
			var vp := _game_camera()
			if vp:
				cam = vp
			if cam:
				var ang := _rng.randf() * TAU
				var at := cam.global_position + Vector3(cos(ang), _rng.randf_range(-0.5, 2.0), sin(ang)) * _rng.randf_range(6.0, 11.0)
				play("creak", at, _rng.randf_range(-14.0, -8.0), _rng.randf_range(0.7, 0.95), 0.0)


func _game_camera() -> Camera3D:
	# The 3D world renders in a SubViewport; its camera isn't the root viewport's.
	var vp := get_tree().root.find_child("GameViewport", true, false) as SubViewport
	if vp:
		return vp.get_camera_3d()
	return null


func _fill_ambience() -> void:
	if _amb_pb == null:
		return
	var n := _amb_pb.get_frames_available()
	if n <= 0:
		return
	var buf := PackedVector2Array()
	buf.resize(n)
	var hum_inc := TAU * 50.0 / MIX_RATE
	# Two notes a sour half step apart, swelling up out of the hum and gone again.
	_dread_t += n / float(MIX_RATE)
	_dread = maxf(sin(_dread_t * 0.11) * sin(_dread_t * 0.047 + 1.0), 0.0) * 0.045
	var dread_a := TAU * 110.0 / MIX_RATE
	var dread_b := TAU * 116.5 / MIX_RATE
	for i in n:
		# Room tone: brown noise (integrated white), gently low-passed twice.
		var w := _rng.randf() * 2.0 - 1.0
		_brown = clampf(_brown * 0.996 + w * 0.06, -1.0, 1.0)
		_brown2 += (_brown - _brown2) * 0.08
		_hum_phase = fmod(_hum_phase + hum_inc, TAU)
		var hum := sin(_hum_phase) * 0.05 + sin(_hum_phase * 2.0) * 0.025
		var tone := (_brown2 * 0.9 + hum) * _tone_gain
		# Wind: white noise through a moving low-pass; gusts swell and fade.
		if i % 256 == 0:
			if _rng.randf() < 0.004:
				_gust_target = _rng.randf_range(0.2, 1.0)
			_gust = lerpf(_gust, _gust_target, 0.01)
		var cut := 0.02 + _gust * 0.06
		_wind_lp += (w - _wind_lp) * cut
		_wind_lp2 += (_wind_lp - _wind_lp2) * cut
		var wind := _wind_lp2 * (1.6 + _gust * 2.2) * _wind_gain * 10.0
		_dread_a = fmod(_dread_a + dread_a, TAU)
		_dread_b = fmod(_dread_b + dread_b, TAU)
		var s := clampf(tone + wind + (sin(_dread_a) + sin(_dread_b)) * _dread, -1.0, 1.0)
		buf[i] = Vector2(s, s * 0.96 + _wind_lp * 0.04 * _wind_gain)
	_amb_pb.push_buffer(buf)
