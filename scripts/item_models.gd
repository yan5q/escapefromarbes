extends RefCounted
class_name ItemModels

## Low-poly 3D models of the inventory items, built from primitives.
## Used by the first-person ViewModel (variant "held", depth-hacked) and by
## the rotating hotbar icons (variant "icon").
## Each model's origin is its grip point; its handle runs along local X.

const SHADER := preload("res://shaders/viewmodel.gdshader")

static var _mats := {}


static func build(item_id: String, variant: String, viewmodel: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "Item_" + item_id
	match item_id:
		"cutter":
			_cutter(root, viewmodel)
		"screwdriver":
			_screwdriver(root, viewmodel)
		"clip":
			_clip(root, viewmodel)
		"bozkov":
			_bozkov(root, viewmodel)
		"switch":
			_switch(root, viewmodel)
		"keys":
			_keys(root, viewmodel, variant)
		"energy":
			_energy(root, viewmodel)
		"vacuum":
			_vacuum(root, viewmodel, variant)
		"cigarettes":
			if variant == "held":
				_cigarette(root, viewmodel)
			else:
				_cig_pack(root, viewmodel)
	return root


static func mat(key: String, col: Color, viewmodel: bool, rough: float = 0.7, metal: float = 0.0,
		spec: float = 0.4) -> ShaderMaterial:
	var k := "%s_%s" % [key, viewmodel]
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("albedo_color", col)
		m.set_shader_parameter("roughness", rough)
		m.set_shader_parameter("metallic", metal)
		m.set_shader_parameter("specular", spec)
		m.set_shader_parameter("depth_hack", 1.0 if viewmodel else 0.0)
		m.set_shader_parameter("fill", 0.05 if viewmodel else 0.12)
		_mats[k] = m
	return _mats[k]


static func all_materials(viewmodel: bool) -> Array:
	var out: Array = []
	var suffix := "_%s" % viewmodel
	for k in _mats:
		if str(k).ends_with(suffix):
			out.append(_mats[k])
	return out


# --- Primitive helpers ------------------------------------------------------------

static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, sides: int, pos: Vector3,
		m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = sides
	c.rings = 1
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Box stretched between two points (for fingers, key blades...).
static func segment(parent: Node3D, a: Vector3, b: Vector3, w: float, h: float, m: Material,
		up := Vector3.UP) -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	var mi := box(parent, Vector3(w, h, length), (a + b) * 0.5, m)
	if length > 0.0001:
		var z := d / length
		var u := up if absf(z.dot(up)) < 0.98 else Vector3.RIGHT
		var x := u.cross(z).normalized()
		var y := z.cross(x).normalized()
		mi.basis = Basis(x, y, z)
	return mi


# --- Items -------------------------------------------------------------------------

static func _cutter(root: Node3D, vm: bool) -> void:
	# Snap-off box cutter: orange body with black rubber, segmented blade at -X.
	var orange := mat("cutter_orange", Color(0.95, 0.45, 0.08), vm, 0.45, 0.0, 0.5)
	var black := mat("rubber", Color(0.05, 0.05, 0.055), vm, 0.85)
	var steel := mat("steel", Color(0.78, 0.8, 0.84), vm, 0.22, 0.9, 0.6)
	var dark_steel := mat("steel_dark", Color(0.35, 0.36, 0.4), vm, 0.3, 0.8)
	box(root, Vector3(0.13, 0.022, 0.026), Vector3(0.01, 0, 0), orange)
	box(root, Vector3(0.085, 0.024, 0.018), Vector3(0.025, -0.002, 0), black)  # grip insert
	box(root, Vector3(0.022, 0.008, 0.014), Vector3(-0.02, 0.014, 0), black)  # slider
	for i in 3:
		box(root, Vector3(0.004, 0.003, 0.015), Vector3(-0.026 + i * 0.006, 0.019, 0), dark_steel)
	# Blade: angled snap-off tip, segment lines.
	box(root, Vector3(0.05, 0.016, 0.004), Vector3(-0.078, 0.002, 0), steel)
	var tip := box(root, Vector3(0.02, 0.016, 0.004), Vector3(-0.1, 0.006, 0), steel, Vector3(0, 0, -0.55))
	tip.scale = Vector3(1, 0.7, 1)
	for i in 4:
		box(root, Vector3(0.0012, 0.017, 0.0045), Vector3(-0.062 - i * 0.009, 0.002, 0), dark_steel,
			Vector3(0, 0, 0.5))
	box(root, Vector3(0.012, 0.024, 0.027), Vector3(0.078, 0, 0), black)  # end cap


static func _screwdriver(root: Node3D, vm: bool) -> void:
	var yellow := mat("sd_yellow", Color(0.95, 0.75, 0.08), vm, 0.35, 0.0, 0.55)
	var black := mat("rubber", Color(0.05, 0.05, 0.055), vm, 0.85)
	var steel := mat("steel", Color(0.78, 0.8, 0.84), vm, 0.22, 0.9, 0.6)
	var rz := Vector3(0, 0, PI * 0.5)  # cylinders along X
	cyl(root, 0.015, 0.017, 0.1, 8, Vector3(0.02, 0, 0), yellow, rz)
	for i in 3:
		cyl(root, 0.0175, 0.0175, 0.012, 8, Vector3(0.0 + i * 0.03, 0, 0), black, rz)
	cyl(root, 0.012, 0.016, 0.02, 8, Vector3(-0.04, 0, 0), yellow, rz)
	cyl(root, 0.0035, 0.0035, 0.11, 6, Vector3(-0.105, 0, 0), steel, rz)
	box(root, Vector3(0.016, 0.0025, 0.007), Vector3(-0.165, 0, 0), steel)


## A paper clip bent open: one long straight end at -X, the loop still in it.
static func _clip(root: Node3D, vm: bool) -> void:
	var steel := mat("steel", Color(0.78, 0.8, 0.84), vm, 0.22, 0.9, 0.6)
	var pts := [Vector3(-0.055, 0, 0), Vector3(0.0, 0, 0), Vector3(0.03, 0.008, 0), Vector3(0.036, 0.002, 0), Vector3(0.03, -0.006, 0),
		Vector3(0.006, -0.006, 0), Vector3(0.002, -0.001, 0), Vector3(0.006, 0.004, 0), Vector3(0.026, 0.004, 0)]
	for i in pts.size() - 1:
		segment(root, pts[i], pts[i + 1], 0.0022, 0.0022, steel)


## A bottle of blue Božkov, standing, held by the neck (the origin).
static func _bozkov(root: Node3D, vm: bool) -> void:
	var glass := mat("bozkov_glass", Color(0.05, 0.2, 0.62), vm, 0.12, 0.1, 0.8)
	var label := mat("bozkov_label", Color(0.88, 0.89, 0.9), vm, 0.7)
	var cap := mat("bozkov_cap", Color(0.72, 0.74, 0.78), vm, 0.3, 0.7)
	cyl(root, 0.04, 0.04, 0.17, 12, Vector3(0, -0.175, 0), glass)
	cyl(root, 0.015, 0.04, 0.05, 12, Vector3(0, -0.065, 0), glass)
	cyl(root, 0.014, 0.015, 0.07, 10, Vector3(0, -0.005, 0), glass)
	cyl(root, 0.017, 0.017, 0.025, 10, Vector3(0, 0.04, 0), cap)
	cyl(root, 0.0408, 0.0408, 0.085, 12, Vector3(0, -0.18, 0), label)
	for side in [0.0, PI]:
		var l := Label3D.new()
		l.text = "BOŽKOV"
		l.font = load("res://assets/fonts/GeistPixel-Square.ttf")
		l.font_size = 32
		l.pixel_size = 0.0005
		l.outline_size = 0
		l.modulate = Color(0.06, 0.16, 0.5)
		l.position = Vector3(0, -0.175, 0.0425).rotated(Vector3.UP, side)
		l.rotation.y = side
		root.add_child(l)


## An eight-port network switch, ports to the front (+Z).
static func _switch(root: Node3D, vm: bool) -> void:
	var shell := mat("switch_shell", Color(0.2, 0.25, 0.34), vm, 0.45, 0.4)
	var dark := mat("rubber", Color(0.05, 0.05, 0.055), vm, 0.85)
	var led := mat("switch_led", Color(0.2, 0.85, 0.35), vm, 0.4)
	box(root, Vector3(0.24, 0.045, 0.13), Vector3.ZERO, shell)
	for i in 8:
		var x := -0.084 + i * 0.024
		box(root, Vector3(0.017, 0.014, 0.004), Vector3(x, -0.006, 0.065), dark)
		box(root, Vector3(0.006, 0.004, 0.004), Vector3(x, 0.012, 0.065), led)


static func _keys(root: Node3D, vm: bool, variant: String) -> void:
	var silver := mat("key_silver", Color(0.75, 0.76, 0.78), vm, 0.3, 0.85, 0.6)
	var brass := mat("key_brass", Color(0.78, 0.6, 0.28), vm, 0.3, 0.85, 0.6)
	var black := mat("rubber", Color(0.05, 0.05, 0.055), vm, 0.85)
	# Split ring (low-poly torus) in the X/Y plane, hanging from the grip.
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.011
	t.outer_radius = 0.014
	t.rings = 10
	t.ring_segments = 4
	ring.mesh = t
	ring.material_override = silver
	ring.rotation = Vector3(PI * 0.5, 0, 0)
	ring.position = Vector3(0, -0.012, 0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	# Keys hang from pivots so the ViewModel can swing them (meta "pendulum").
	var specs := [[silver, -0.35, 0.062], [brass, 0.1, 0.055], [silver, 0.5, 0.05]]
	for i in specs.size():
		var s: Array = specs[i]
		var pivot := Node3D.new()
		pivot.name = "KeyPivot%d" % i
		pivot.position = Vector3(0, -0.024, 0)
		pivot.rotation = Vector3(0, 0.4 * i, float(s[1]))
		pivot.set_meta("pendulum", true)
		root.add_child(pivot)
		var m: Material = s[0]
		var length: float = s[2]
		# Bow (head) as a flat octagon, blade, teeth.
		cyl(pivot, 0.012, 0.012, 0.003, 8, Vector3(0, -0.012, 0), m, Vector3(PI * 0.5, 0, 0))
		box(pivot, Vector3(0.008, length - 0.02, 0.0025), Vector3(0, -0.024 - (length - 0.02) * 0.5, 0), m)
		for k in 4:
			box(pivot, Vector3(0.005, 0.004, 0.0025),
				Vector3(0.006, -0.03 - k * (length - 0.03) / 4.0, 0), m)
	# Fob.
	var fob := Node3D.new()
	fob.name = "KeyPivotFob"
	fob.position = Vector3(0, -0.024, 0)
	fob.rotation = Vector3(0, -0.5, -0.7)
	fob.set_meta("pendulum", true)
	root.add_child(fob)
	box(fob, Vector3(0.018, 0.03, 0.008), Vector3(0, -0.022, 0), black)
	box(fob, Vector3(0.006, 0.006, 0.009), Vector3(0, -0.012, 0), silver)
	if variant == "icon":
		root.rotation = Vector3(0, 0, 0)


static func _cigarette(root: Node3D, vm: bool) -> void:
	var paper := mat("cig_paper", Color(0.93, 0.92, 0.88), vm, 0.8)
	var filter := mat("cig_filter", Color(0.85, 0.55, 0.25), vm, 0.85)
	var ash := mat("cig_ash", Color(0.32, 0.3, 0.29), vm, 1.0)
	var rz := Vector3(0, 0, PI * 0.5)
	cyl(root, 0.0042, 0.0042, 0.026, 6, Vector3(0.026, 0, 0), filter, rz)
	cyl(root, 0.0042, 0.0042, 0.05, 6, Vector3(-0.012, 0, 0), paper, rz)
	cyl(root, 0.0041, 0.0041, 0.006, 6, Vector3(-0.04, 0, 0), ash, rz)
	var ember := mat("cig_ember", Color(0.25, 0.08, 0.04), vm, 1.0)
	var e := cyl(root, 0.0043, 0.0043, 0.003, 6, Vector3(-0.0445, 0, 0), ember, rz)
	e.name = "Ember"


static func _cig_pack(root: Node3D, vm: bool) -> void:
	# Generic soft-pack: white with a red top band, flip lid open, two cigarettes out.
	var white := mat("pack_white", Color(0.92, 0.91, 0.88), vm, 0.55)
	var red := mat("pack_red", Color(0.72, 0.08, 0.08), vm, 0.5)
	var foil := mat("pack_foil", Color(0.8, 0.78, 0.7), vm, 0.25, 0.8)
	var paper := mat("cig_paper", Color(0.93, 0.92, 0.88), vm, 0.8)
	var filter := mat("cig_filter", Color(0.85, 0.55, 0.25), vm, 0.85)
	box(root, Vector3(0.055, 0.085, 0.022), Vector3(0, 0, 0), white)
	box(root, Vector3(0.056, 0.03, 0.023), Vector3(0, 0.03, 0), red)
	box(root, Vector3(0.05, 0.004, 0.018), Vector3(0, 0.0445, 0), foil)
	box(root, Vector3(0.056, 0.026, 0.004), Vector3(0, 0.052, -0.016), red, Vector3(-0.9, 0, 0))
	box(root, Vector3(0.03, 0.012, 0.0235), Vector3(0, -0.012, 0), red)  # label mark
	for i in 2:
		var x := -0.01 + i * 0.016
		cyl(root, 0.0042, 0.0042, 0.02, 6, Vector3(x, 0.052 + i * 0.006, 0.002), filter)


static func _energy(root: Node3D, vm: bool) -> void:
	# 0.5 l can: green body, silver lid and base, yellow lightning stripe.
	var green := mat("energy_green", Color(0.12, 0.55, 0.22), vm, 0.35, 0.3, 0.6)
	var silver := mat("energy_lid", Color(0.75, 0.77, 0.8), vm, 0.25, 0.85, 0.6)
	var yellow := mat("energy_bolt", Color(0.98, 0.88, 0.2), vm, 0.4, 0.0, 0.5)
	var rz := Vector3(0, 0, PI * 0.5)
	cyl(root, 0.033, 0.033, 0.15, 12, Vector3.ZERO, green, rz)
	cyl(root, 0.029, 0.033, 0.012, 12, Vector3(-0.081, 0, 0), silver, rz)
	cyl(root, 0.033, 0.03, 0.01, 12, Vector3(0.08, 0, 0), silver, rz)
	box(root, Vector3(0.006, 0.003, 0.016), Vector3(-0.088, 0.0, 0.006), silver)   # tab
	# Zig-zag bolt on the front.
	segment(root, Vector3(-0.045, 0.012, 0.033), Vector3(-0.005, -0.008, 0.034), 0.008, 0.003, yellow, Vector3.FORWARD)
	segment(root, Vector3(-0.005, -0.008, 0.034), Vector3(0.005, 0.01, 0.034), 0.008, 0.003, yellow, Vector3.FORWARD)
	segment(root, Vector3(0.005, 0.01, 0.034), Vector3(0.045, -0.012, 0.033), 0.008, 0.003, yellow, Vector3.FORWARD)


static func _vacuum(root: Node3D, vm: bool, variant := "") -> void:
	# The building's yellow canister vacuum: body, wheels, hose loop, wand.
	var yellow := mat("vac_yellow", Color(0.96, 0.78, 0.1), vm, 0.4, 0.0, 0.5)
	var black := mat("rubber", Color(0.05, 0.05, 0.055), vm, 0.85)
	var grey := mat("vac_grey", Color(0.3, 0.31, 0.33), vm, 0.5, 0.2)
	var steel := mat("steel", Color(0.78, 0.8, 0.84), vm, 0.22, 0.9, 0.6)
	box(root, Vector3(0.16, 0.1, 0.11), Vector3(0.0, 0.0, 0.0), yellow)
	box(root, Vector3(0.05, 0.08, 0.1), Vector3(-0.07, 0.01, 0.0), grey)            # nose / hose socket
	box(root, Vector3(0.1, 0.02, 0.06), Vector3(0.02, 0.06, 0.0), grey)            # handle
	for x in [-0.05, 0.06]:
		for z in [-0.058, 0.058]:
			cyl(root, 0.022, 0.022, 0.012, 10, Vector3(x, -0.05, z), black, Vector3(PI * 0.5, 0, 0))
	segment(root, Vector3(-0.095, 0.01, 0.0), Vector3(-0.15, 0.08, 0.03), 0.022, 0.022, black)
	segment(root, Vector3(-0.15, 0.08, 0.03), Vector3(-0.17, 0.2, 0.02), 0.022, 0.022, black)
	if variant == "icon":
		return   # the wand makes the icon a stick; body + hose reads better
	segment(root, Vector3(-0.17, 0.2, 0.02), Vector3(-0.2, 0.3, 0.0), 0.012, 0.012, steel)
	box(root, Vector3(0.09, 0.015, 0.03), Vector3(-0.2, 0.31, 0.0), grey)
