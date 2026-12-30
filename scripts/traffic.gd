extends Node3D
class_name Traffic

## Night traffic on the way to school: along Arbesovo náměstí and right into
## Preslova, and up Preslova the other way. Only runs while the player is out on
## the street. Cars don't brake, they honk; getting hit ends the night.

## Centre lines (x, z). The first joins the square street with Preslova.
const LANES := [
	{"speed": 10.0, "way": [Vector2(78.5, -25.0), Vector2(88.4, 43.0), Vector2(87.8, 50.6), Vector2(83.6, 54.9), Vector2(76.0, 55.5), Vector2(-30.0, 55.5), Vector2(-37.5, 55.6), Vector2(-43.2, 52.2), Vector2(-46.2, 45.4),
		Vector2(-79.4, -36.3), Vector2(-84.8, -43.6), Vector2(-93.6, -56.5), Vector2(-115.5, -89.5)]},
	{"speed": 11.5, "way": [Vector2(-119.0, -88.0), Vector2(-97.1, -55.1), Vector2(-88.6, -42.1), Vector2(-81.4, -32.0),
		Vector2(-48.6, 49.2), Vector2(-40.6, 58.7), Vector2(-33.7, 67.5), Vector2(-20.5, 84.5)]},
]
const PER_LANE := 3
const HALF_LENGTH := 2.25
const HALF_WIDTH := 0.95

var _cars: Array[Dictionary] = []     # node, lane, s (metres driven, < 0 = waiting), honked
var _length: Array[float] = []
var _next: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _meshes := {}
var _killed := false
static var _engine: AudioStreamWAV
static var _horn: AudioStreamWAV


static func add_to(parent: Node3D, foot_y: float, layers: int) -> void:
	var t := Traffic.new()
	t.name = "Traffic"
	parent.add_child(t)
	t.position.y = foot_y
	for i in LANES.size():
		var l := 0.0
		var way: Array = LANES[i]["way"]
		for k in way.size() - 1:
			l += (way[k] as Vector2).distance_to(way[k + 1])
		t._length.append(l)
		t._next.append(1.0 + i * 1.5)
		for k in PER_LANE:
			t._cars.append(t._make_car(i, foot_y, layers))


func _make_car(lane: int, foot_y: float, layers: int) -> Dictionary:
	var node := Node3D.new()
	node.visible = false
	add_child(node)
	var body := ArbesStreets._place(node, "Body", _mesh(0, false), foot_y, 0.55, layers)
	var beam := SpotLight3D.new()
	beam.position = Vector3(2.2, 0.7, 0.0)
	beam.rotation = Vector3(-0.06, -PI * 0.5, 0.0)
	beam.light_color = Color(1.0, 0.93, 0.78)
	beam.light_energy = 5.0
	beam.spot_range = 20.0
	beam.spot_angle = 32.0
	node.add_child(beam)
	var hum := AudioStreamPlayer3D.new()
	hum.stream = _engine_sound()
	hum.unit_size = 5.0
	hum.max_distance = 55.0
	hum.volume_db = -16.0
	node.add_child(hum)
	var horn := AudioStreamPlayer3D.new()
	horn.stream = _horn_sound()
	horn.unit_size = 14.0
	horn.volume_db = -9.0
	horn.max_distance = 90.0
	node.add_child(horn)
	return {"node": node, "body": body, "hum": hum, "horn": horn, "lane": lane, "s": -1.0, "honked": false}


func _mesh(color: int, estate: bool) -> ArrayMesh:
	var key := color * 2 + int(estate)
	if not _meshes.has(key):
		_meshes[key] = ArbesStreets._car_mesh(ArbesStreets.CAR_COLORS[color], estate, true)
	return _meshes[key]


func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not MapZones.outside(player):
		for car in _cars:
			_park(car)
		return
	for i in LANES.size():
		_next[i] -= delta
		if _next[i] <= 0.0:
			_next[i] = _rng.randf_range(4.0, 9.0)
			for car in _cars:
				if car["lane"] == i and car["s"] < 0.0:
					_send(car)
					break
	for car in _cars:
		if car["s"] >= 0.0:
			_drive(car, delta, player)


func _send(car: Dictionary) -> void:
	car["s"] = 0.0
	car["honked"] = false
	(car["body"] as MeshInstance3D).mesh = _mesh(_rng.randi() % ArbesStreets.CAR_COLORS.size(), _rng.randf() < 0.4)
	var hum: AudioStreamPlayer3D = car["hum"]
	hum.pitch_scale = _rng.randf_range(0.85, 1.2)
	hum.play()
	(car["node"] as Node3D).visible = true


func _park(car: Dictionary) -> void:
	if car["s"] < 0.0:
		return
	car["s"] = -1.0
	(car["node"] as Node3D).visible = false
	(car["hum"] as AudioStreamPlayer3D).stop()


func _drive(car: Dictionary, delta: float, player: Node3D) -> void:
	var lane: int = car["lane"]
	car["s"] += float(LANES[lane]["speed"]) * delta
	var s: float = car["s"]
	if s >= _length[lane]:
		_park(car)
		return
	var back := _point(lane, s - 1.5)
	var front := _point(lane, s + 1.5)
	var dir := (front - back).normalized()
	var mid := (front + back) * 0.5
	var node: Node3D = car["node"]
	node.position = Vector3(mid.x, 0.0, mid.y)
	node.rotation.y = atan2(-dir.y, dir.x)
	# Where the player is, seen from the car: along it and across it.
	var to := Vector2(player.global_position.x, player.global_position.z) - mid
	var along := to.dot(dir)
	var across := absf(to.dot(Vector2(-dir.y, dir.x)))
	if not car["honked"] and along > 0.0 and along < 17.0 and across < 1.7:
		car["honked"] = true
		(car["horn"] as AudioStreamPlayer3D).play()
	if absf(along) < HALF_LENGTH + 0.25 and across < HALF_WIDTH + 0.25 and player.global_position.y - global_position.y < 1.4:
		_hit(player, dir)


func _hit(player: Node3D, dir: Vector2) -> void:
	if _killed or bool(player.call("is_story_locked")):
		return
	var story := get_tree().get_first_node_in_group("story_director")
	if story == null:
		return
	_killed = true
	player.set("velocity", Vector3(dir.x, 0.0, dir.y) * 9.0 + Vector3.UP * 3.0)
	player.call("add_trauma", 1.0)
	story.call("killed_by_car")


func _point(lane: int, s: float) -> Vector2:
	var way: Array = LANES[lane]["way"]
	for k in way.size() - 1:
		var a: Vector2 = way[k]
		var b: Vector2 = way[k + 1]
		var l := a.distance_to(b)
		if s <= l or k == way.size() - 2:
			return a + (b - a) * (s / l)
		s -= l
	return way[0]


# --- Sounds, synthesized once ---------------------------------------------------

static func _wav(seconds: float, loop: bool, voice: Callable) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * seconds)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(voice.call(float(i) / rate), -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


static func _engine_sound() -> AudioStreamWAV:
	if _engine == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 12
		var lp := [0.0]
		# Whole cycles in one second, so the loop has no click.
		_engine = _wav(1.0, true, func (t: float) -> float:
			lp[0] += (rng.randf_range(-1.0, 1.0) - lp[0]) * 0.12   # tyres on wet setts
			return sin(TAU * 46.0 * t) * 0.32 + sin(TAU * 92.0 * t) * 0.18 + sin(TAU * 138.0 * t) * 0.08 + lp[0] * 0.9)
	return _engine


static func _horn_sound() -> AudioStreamWAV:
	if _horn == null:
		_horn = _wav(0.9, false, func (t: float) -> float:
			var v := 0.0
			for hz in [415.0, 523.0]:
				for h in [1.0, 2.0, 3.0]:
					v += sin(TAU * hz * h * t) * 0.24 / h
			return v * minf(t / 0.01, 1.0) * clampf((0.9 - t) / 0.06, 0.0, 1.0))
	return _horn
