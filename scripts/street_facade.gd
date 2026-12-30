extends RefCounted
class_name StreetFacade

## The front on Arbesovo náměstí, dressed after the real house: a rusticated
## ground floor with barred arches, a stone portal, corner stones either side of
## the two end bays, window surrounds, arches on the 3rd floor, cornices, and
## over the eaves the attic wall with two round windows and the gable.
## Visual only (no collision); one merged mesh per material.

const WALL_Z := 46.8           # centre plane of the street wall
const FACE := 46.88            # its outer face, a hair inside
const X0 := 0.0
const X1 := 26.0
const BAY_L := 5.46            # inner edges of the end bays
const BAY_R := 20.54
const DOOR_X := 13.585

static var _mats := {}
## The house's own exterior plaster (LevelBuilder sets it before build): stucco
## and stone are that material re-tinted, so the street front has the same
## texture, brick patches and snow on the sills as the courtyard walls.
static var wall_base: ShaderMaterial


static func _mat(id: String, col: Color) -> Material:
	if not _mats.has(id) and wall_base != null and (id == "stucco" or id == "stone"):
		var w := wall_base.duplicate() as ShaderMaterial
		w.set_shader_parameter("albedo_color", col)
		# Facade UVs run 0.5 per metre; the plaster repeats every 4.5 m.
		w.set_shader_parameter("uv_scale", Vector2(0.444, 0.444))
		_mats[id] = w
	if not _mats.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.92
		m.metallic_specular = 0.2
		_mats[id] = m
	return _mats[id]


static func stucco() -> Material:
	return _mat("stucco", Color(0.72, 0.7, 0.66))


static func stone() -> Material:
	return _mat("stone", Color(0.55, 0.52, 0.45))


static func dark() -> Material:
	return _mat("dark", Color(0.05, 0.05, 0.06))


# --- Geometry helpers ---------------------------------------------------------

## Collects triangles per material; commit() makes one mesh for each.
class Kit:
	var tools := {}

	func tool(mat: Material) -> SurfaceTool:
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
		return tools[mat]

	## Box on the wall: x0..x1, y0..y1, standing `out` proud of the face.
	func slab(mat: Material, x0: float, x1: float, y0: float, y1: float, out: float) -> void:
		if x1 - x0 < 0.02 or y1 - y0 < 0.01:
			return
		poly(mat, PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]),
			FACE, FACE + out)

	func poly(mat: Material, pts: PackedVector2Array, z0: float, z1: float) -> void:
		StreetFacade._extrude_into(tool(mat), pts, z0, z1)

	func commit(parent: Node3D) -> void:
		for mat in tools:
			var mi := MeshInstance3D.new()
			mi.mesh = (tools[mat] as SurfaceTool).commit()
			mi.material_override = mat
			mi.set_meta("no_batch", true)
			mi.set_meta("exterior_lit", true)
			parent.add_child(mi)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3) -> void:
	# Godot's front faces wind clockwise.
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b
		b = c
		c = t
	for v in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2(v.x, -v.y) * 0.5)
		st.add_vertex(v)


## Flat outline in (x, y) pulled from z0 to z1. No back face at z0.
static func _extrude_into(st: SurfaceTool, pts: PackedVector2Array, z0: float, z1: float, back := false) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		var p := [pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]]]
		for f in ([[z1, 1.0], [z0, -1.0]] if back else [[z1, 1.0]]):
			_tri(st, Vector3(p[0].x, p[0].y, f[0]), Vector3(p[1].x, p[1].y, f[0]),
				Vector3(p[2].x, p[2].y, f[0]), Vector3(0, 0, f[1]))
	var turn := -1.0 if Geometry2D.is_polygon_clockwise(pts) else 1.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var n := Vector3(b.y - a.y, a.x - b.x, 0.0).normalized() * turn
		_tri(st, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), n)
		_tri(st, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), n)


static func extrude(pts: PackedVector2Array, z0: float, z1: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_extrude_into(st, pts, z0, z1, true)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.set_meta("no_batch", true)
	return mi


## Points of an arch from its right springing over the top to the left.
static func _arc(cx: float, spring: float, rx: float, ry: float, n := 14) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var t := PI * float(i) / n
		out.append(Vector2(cx + cos(t) * rx, spring + sin(t) * ry))
	return out


## The two corner pieces that turn a square-headed opening into an arch.
static func arch_corners(a: float, b: float, top: float, rise: float) -> Array:
	var arc := _arc((a + b) * 0.5, top - rise, (b - a) * 0.5, rise)
	var half := arc.size() / 2
	var right := arc.slice(0, half + 1)
	right.append(Vector2(b, top))
	var left := arc.slice(half)
	left.append(Vector2(a, top))
	# The crown touches the top edge: drop the zero-height sliver there.
	return [right, left]


static func _arch_band(kit: Kit, mat: Material, cx: float, spring: float, r: float, band: float, out: float) -> void:
	var inner := _arc(cx, spring, r, r)
	var outer := _arc(cx, spring, r + band, r + band)
	for i in inner.size() - 1:
		kit.poly(mat, PackedVector2Array([inner[i], outer[i], outer[i + 1], inner[i + 1]]), FACE, FACE + out)


static func _disc(cx: float, cy: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 20:
		out.append(Vector2(cx, cy) + Vector2.from_angle(TAU * i / 20.0) * r)
	return out


# --- The front ----------------------------------------------------------------

static func build(parent: Node3D, windows: Array, storey: float, street_y: float, sill_y: float,
		door_w: float, door_h: float, copper: Material) -> void:
	var root := Node3D.new()
	root.name = "StreetFacade"
	parent.add_child(root)
	var kit := Kit.new()
	var portal := door_w * 0.5 + 0.62
	var portal_top := storey - 0.42

	# Ashlar courses between the openings: heavy below, fine on floors 1 and 2.
	for f in 3:
		var y: float = f * storey + (0.06 if f == 0 else 0.1)
		var end: float = (f + 1) * storey - 0.5
		var pitch := 0.48 if f == 0 else 0.4
		while y + pitch <= end:
			var holes: Array = []
			for w in windows:
				if int(w["floor"]) == f:
					var hw := _half_width_at(w, y)
					if hw > 0.0:
						var c: float = (float(w["a"]) + float(w["b"])) * 0.5
						holes.append(Vector2(c - hw, c + hw))
			if f == 0:
				holes.append(Vector2(DOOR_X - portal, DOOR_X + portal))
			holes.sort_custom(func(p, q): return p.x < q.x)
			var x := X0
			for hole in holes + [Vector2(X1, X1)]:
				kit.slab(stucco(), x, hole.x, y, y + pitch - 0.05, 0.06 if f == 0 else 0.035)
				x = maxf(x, hole.y)
			y += pitch

	# Corner stones on both edges of the end bays, long and short in turn.
	var eave := 4.0 * storey
	var qy := 0.06
	var k := 0
	while qy + 0.42 < eave - 0.3:
		var len := 0.95 if k % 2 == 0 else 0.6
		for q in [[X0 + 0.14, 1.0], [BAY_L, -1.0], [BAY_R, 1.0], [X1 - 0.14, -1.0]]:
			var qa: float = q[0]
			var qb: float = qa + len * float(q[1])
			kit.slab(stone() if k % 2 == 0 else stucco(), minf(qa, qb), maxf(qa, qb), qy, qy + 0.42, 0.12)
			if k % 2 == 0:
				kit.slab(stone(), minf(qa, qb) + 0.2, maxf(qa, qb) - 0.2, qy + 0.12, qy + 0.3, 0.17)
		qy += 0.48
		k += 1

	# Cornices: over the ground floor, under the arcaded 3rd floor, a thin one between.
	for c in [[storey, 0.4, 0.3], [2.0 * storey, 0.14, 0.1], [3.0 * storey, 0.3, 0.28]]:
		var top: float = float(c[0]) + 0.12
		kit.slab(stone(), X0, X1, top - float(c[1]) - 0.12, top - 0.12, 0.14)
		kit.slab(stone(), X0 - 0.05, X1 + 0.05, top - 0.12, top, float(c[2]))
	# Dentils under the eaves.
	var dx := X0 + 0.2
	while dx < X1 - 0.2:
		kit.slab(stone(), dx, dx + 0.2, eave - 0.3, eave - 0.08, 0.26)
		dx += 0.42

	for w in windows:
		_surround(kit, w, storey, street_y)
	_portal(kit, sill_y, door_w, door_h, portal, portal_top, storey)
	_attic(kit, eave, storey, copper)
	kit.commit(root)

	# The house number, white on red enamel.
	var plate := Label3D.new()
	plate.text = "70"
	plate.font_size = 48
	plate.pixel_size = 0.0045
	plate.outline_size = 0
	plate.shaded = true
	plate.double_sided = false
	plate.position = Vector3(DOOR_X - portal - 0.4, 1.35, FACE + 0.13)
	root.add_child(plate)


## Half the width the wall must leave open for window `w` at course height y
## (surround included), 0 when the course misses it.
static func _half_width_at(w: Dictionary, y: float) -> float:
	var half: float = (float(w["b"]) - float(w["a"])) * 0.5 + 0.2
	var y0: float = float(w["y0"]) - 0.2
	var y1: float = float(w["y1"]) + (0.2 if w["arched"] else 0.45)
	if y + 0.48 < y0 or y > y1:
		return 0.0
	if not w["arched"]:
		return half
	var up: float = y - (y1 - half)
	return half if up <= 0.0 else sqrt(maxf(half * half - up * up, 0.0))


static func _surround(kit: Kit, w: Dictionary, storey: float, street_y: float) -> void:
	var a: float = w["a"]
	var b: float = w["b"]
	var y0: float = w["y0"]
	var y1: float = w["y1"]
	var f: int = w["floor"]
	var mid := (a + b) * 0.5
	var r := (b - a) * 0.5
	var end_bay := mid < BAY_L or mid > BAY_R
	var fy := f * storey
	kit.slab(stone(), a - 0.25, b + 0.25, y0 - 0.14, y0, 0.24)      # sill
	if w["arched"]:
		var spring := y1 - r
		for s in [[a - 0.18, a], [b, b + 0.18]]:
			kit.slab(stone(), s[0], s[1], y0, spring, 0.1)
			kit.slab(stone(), float(s[0]) - 0.05, float(s[1]) + 0.05, spring - 0.12, spring + 0.04, 0.16)
		_arch_band(kit, stone(), mid, spring, r, 0.18, 0.1)
		# Keystone; the ground floor ones carry a carved face.
		kit.poly(stone(), PackedVector2Array([Vector2(mid - 0.12, y1 - 0.03), Vector2(mid + 0.12, y1 - 0.03),
			Vector2(mid + 0.2, y1 + 0.5), Vector2(mid - 0.2, y1 + 0.5)]), FACE, FACE + 0.2)
		if f == 0:
			kit.poly(stone(), _disc(mid, y1 + 0.26, 0.13), FACE + 0.2, FACE + 0.27)
			# Apron on two brackets, and the cellar vent in the plinth.
			kit.slab(stone(), a + 0.05, b - 0.05, 0.12, y0 - 0.2, 0.08)
			kit.slab(stucco(), a + 0.25, b - 0.25, 0.22, y0 - 0.3, 0.11)
			for bx in [a - 0.12, b - 0.08]:
				kit.slab(stone(), bx, float(bx) + 0.2, 0.1, y0 - 0.14, 0.18)
			var vy := street_y + 0.55
			for i in 5:
				kit.slab(dark(), mid - 0.5, mid + 0.5, vy + i * 0.09, vy + i * 0.09 + 0.05, 0.375)
		return
	for s in [[a - 0.18, a], [b, b + 0.18]]:
		kit.slab(stone(), s[0], s[1], y0, y1 + 0.18, 0.1)
	kit.slab(stone(), a, b, y1, y1 + 0.18, 0.1)
	if f == 1:
		# Cornice on little brackets.
		var n := 5 if end_bay else 3
		for i in n:
			var cx := lerpf(a, b, float(i) / (n - 1))
			kit.slab(stone(), cx - 0.07, cx + 0.07, y1 + 0.18, y1 + 0.4, 0.2)
		kit.slab(stone(), a - 0.35, b + 0.35, y1 + 0.4, y1 + 0.54, 0.34)
	else:
		kit.slab(stone(), a - 0.25, b + 0.25, y1 + 0.18, y1 + 0.27, 0.2)
		if end_bay:
			# Carved panel: a cartouche between two scrolls.
			kit.slab(stone(), a, b, fy + 0.16, y0 - 0.16, 0.07)
			kit.poly(stone(), _disc(mid, (fy + y0) * 0.5, 0.27), FACE, FACE + 0.17)
			for s in [-1.0, 1.0]:
				kit.poly(stone(), _disc(mid + s * 0.55, (fy + y0) * 0.5 - 0.05, 0.17), FACE, FACE + 0.14)
				kit.poly(stone(), _disc(mid + s * 0.92, (fy + y0) * 0.5 + 0.05, 0.12), FACE, FACE + 0.12)


## Street door: an arched head in a stone frame, pilasters, entablature, crest.
static func _portal(kit: Kit, sill: float, door_w: float, door_h: float, half: float, top: float, storey: float) -> void:
	var a := DOOR_X - door_w * 0.5
	var b := DOOR_X + door_w * 0.5
	var head := sill + door_h
	for corner in arch_corners(a, b, head, 1.15):
		kit.poly(stone(), corner, FACE, FACE + 0.16)
	for s in [-1.0, 1.0]:
		var x0: float = minf(DOOR_X + s * door_w * 0.5, DOOR_X + s * half)
		var x1: float = maxf(DOOR_X + s * door_w * 0.5, DOOR_X + s * half)
		kit.slab(stone(), x0, x1, sill, head + 0.25, 0.22)
		var y := sill + 0.55
		while y + 0.4 < head - 0.3:
			kit.slab(stone(), x0 + 0.08, x1 - 0.08, y, y + 0.36, 0.3)
			y += 0.5
		kit.slab(stone(), x0 - 0.06, x1 + 0.06, sill, sill + 0.4, 0.3)
		kit.slab(stone(), x0 - 0.05, x1 + 0.05, head + 0.05, head + 0.55, 0.42)   # console
	kit.slab(stone(), a, b, head, head + 0.55, 0.2)
	kit.poly(stone(), _disc(DOOR_X, head + 0.2, 0.26), FACE, FACE + 0.34)
	kit.slab(stone(), DOOR_X - half - 0.2, DOOR_X + half + 0.2, head + 0.55, head + 0.72, 0.6)
	# Crest up to the cornice, breaking its line.
	kit.slab(stone(), DOOR_X - 1.6, DOOR_X + 1.6, head + 0.72, storey + 0.1, 0.2)
	kit.poly(stone(), _disc(DOOR_X, (head + 0.72 + storey) * 0.5 + 0.1, 0.42), FACE, FACE + 0.36)
	for s in [-1.0, 1.0]:
		kit.poly(stone(), _disc(DOOR_X + s * 0.8, (head + 0.72 + storey) * 0.5, 0.28), FACE, FACE + 0.3)
	kit.slab(_mat("enamel", Color(0.5, 0.05, 0.05)), DOOR_X - half - 0.64, DOOR_X - half - 0.16, 1.18, 1.52, 0.12)


## Above the eaves: attic wall over the four middle windows, gable, side dormers.
## The openings are the mansard storey's own windows (floor4_top.json).
static func _attic(kit: Kit, eave: float, storey: float, copper: Material) -> void:
	var y0 := eave + 0.3
	var w0 := eave + 0.95
	var w1 := eave + 3.4
	var top := eave + 3.95
	var x := BAY_L
	for c in [7.53, 13.6, 19.2]:
		kit.slab(stucco(), x, c - 0.8, y0, top, 0.14)
		kit.slab(stucco(), c - 0.8, c + 0.8, y0, w0 - 0.05, 0.14)
		kit.slab(stucco(), c - 0.8, c + 0.8, w1, top, 0.14)
		for s in [[c - 0.94, c - 0.78], [c + 0.78, c + 0.94]]:
			kit.slab(stone(), s[0], s[1], w0 - 0.1, w1 + 0.14, 0.2)
		kit.slab(stone(), c - 0.94, c + 0.94, w1, w1 + 0.16, 0.22)
		x = c + 0.8
	kit.slab(stucco(), x, BAY_R, y0, top, 0.14)
	kit.slab(stone(), BAY_L - 0.12, BAY_R + 0.12, top, top + 0.2, 0.32)
	for ox in [10.55, 16.65]:
		kit.poly(stone(), _disc(ox, eave + 2.45, 0.62), FACE, FACE + 0.22)
		kit.poly(dark(), _disc(ox, eave + 2.45, 0.42), FACE, FACE + 0.235)
		kit.slab(stone(), ox - 1.1, ox + 1.1, eave + 0.75, eave + 1.4, 0.19)
	for px in [BAY_L + 0.25, BAY_R - 0.25]:
		kit.slab(stone(), px - 0.3, px + 0.3, top + 0.2, top + 0.75, 0.24)
		kit.poly(copper, PackedVector2Array([Vector2(px - 0.36, top + 0.75), Vector2(px + 0.36, top + 0.75),
			Vector2(px, top + 1.7)]), FACE - 0.35, FACE + 0.3)
	# Gable: wide shoulders, then the triangle with its copper coping.
	var gy := top + 0.2
	var g := DOOR_X + 0.015
	var gable := PackedVector2Array([Vector2(g - 4.1, gy), Vector2(g + 4.1, gy), Vector2(g + 3.6, gy + 0.6),
		Vector2(g + 2.5, gy + 1.0), Vector2(g + 2.3, gy + 2.3), Vector2(g, gy + 4.1),
		Vector2(g - 2.3, gy + 2.3), Vector2(g - 2.5, gy + 1.0), Vector2(g - 3.6, gy + 0.6)])
	kit.poly(stucco(), gable, FACE - 0.3, FACE + 0.14)
	for s in [-1.0, 1.0]:
		kit.poly(copper, PackedVector2Array([Vector2(g + s * 2.65, gy + 2.15), Vector2(g + s * 2.55, gy + 2.45),
			Vector2(g, gy + 4.45), Vector2(g, gy + 4.05)]), FACE - 1.6, FACE + 0.3)
		kit.slab(dark(), g + s * 0.55 - 0.38, g + s * 0.55 + 0.38, gy + 1.0, gy + 2.1, 0.16)
		kit.slab(stone(), g + s * 0.55 - 0.03, g + s * 0.55 + 0.03, gy + 1.0, gy + 2.1, 0.18)
	kit.slab(stone(), g - 1.2, g + 1.2, gy + 0.85, gy + 1.0, 0.26)
	kit.slab(stone(), g - 1.2, g + 1.2, gy + 2.1, gy + 2.25, 0.26)
	kit.slab(stone(), g - 2.4, g + 2.4, gy + 0.6, gy + 0.72, 0.2)
	# Dormers over the end bays: a stone frame and a little copper roof.
	for c in [2.73, 23.4]:
		for s in [[c - 0.98, c - 0.78], [c + 0.78, c + 0.98]]:
			kit.slab(stone(), s[0], s[1], w0 - 0.1, w1 + 0.1, 0.3)
		kit.slab(stone(), c - 1.05, c + 1.05, w0 - 0.2, w0 - 0.02, 0.36)
		kit.slab(stone(), c - 1.05, c + 1.05, w1, w1 + 0.18, 0.36)
		kit.poly(copper, PackedVector2Array([Vector2(c - 1.25, w1 + 0.18), Vector2(c + 1.25, w1 + 0.18),
			Vector2(c, w1 + 1.5)]), FACE - 0.6, FACE + 0.42)
