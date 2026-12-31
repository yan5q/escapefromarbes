extends CanvasLayer
class_name MapZones

## The night is split into maps that are switched on and off around the player:
##   house back   rooms that can't be seen from the street
##   house front  the wing with windows on the square
##   street       the row, park, cars and lamps outside
## There is no loading and no cut: a map is only switched off once nothing can
## see it. The street door closes itself behind you, and that hides the change.

const DOOR := Vector3(13.585, -1.0, 46.8)
const LINE := 47.2                       # past the threshold, on the top step
const NEAR_DOOR := 7.0
## Rooms ending north of this can't be seen from the street.
const STREET_WING_Z := 40.0

var _outside := false
var _known := false        # false until the first look at where the player is
var _door: Door
var _shut_for := 0.0       # seconds the street door has been closed
var _shown := {}           # group -> on
var _title: Label


## On the street: past the door, or anywhere beside the house (the school).
static func outside(p: Node3D) -> bool:
	if p == null:
		return false
	var at := p.global_position
	return at.y < 2.0 and (at.z > LINE or at.x < -1.0) or SchoolInside.contains(at)      # the school goes up three floors


func _ready() -> void:
	layer = 40
	_title = PixelUI.label("", 3, PixelUI.C_TEXT)
	_title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_title.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_title.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_title.position -= Vector2(48, 60)
	_title.modulate.a = 0.0
	add_child(_title)


func _physics_process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	if _door == null:
		for d in get_tree().get_nodes_in_group("level_doors"):
			if (d as Door).get_anchor_position().distance_to(DOOR) < 3.0:
				_door = d
	var open := _door != null and _door.is_open()
	_shut_for = 0.0 if open else _shut_for + delta
	var at := p.global_position
	var out := outside(p)
	var far := at.distance_to(DOOR) > NEAR_DOOR
	if out and far and open:
		_door.force_close()
	# Closed long enough for its swing to finish.
	var sealed := far and _shut_for > 1.2
	# The school court looks at the back of the house.
	var court := out and at.x > -48.0 and at.z < 31.0
	_show("house_back_rooms", court or not (out and sealed))
	_show("house_front_rooms", not (out and sealed and at.z < 45.0) or court)   # round the corner
	_show("street_map", out or not sealed or at.z > 31.0 or at.y > 19.0)
	if _known and out != _outside and not bool(p.get("_story_locked")):
		_name_place("ARBESOVO NÁMĚSTÍ" if out else "ARBES")
	_outside = out
	_known = true


func _show(group: String, on: bool) -> void:
	if _shown.get(group) == on:
		return
	_shown[group] = on
	for n in get_tree().get_nodes_in_group(group):
		(n as Node3D).visible = on


func _name_place(text: String) -> void:
	_title.text = text
	var tw := create_tween()
	tw.tween_property(_title, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.0)
	tw.tween_property(_title, "modulate:a", 0.0, 1.0)
