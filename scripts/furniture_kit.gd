class_name FurnitureKit
extends RefCounted
## Real furniture shapes (Kenney Furniture Kit, CC0) in place of the old box
## stand-ins. Each model is baked to an exact target size (vertices scaled, so
## no node scale — keeps the static batcher happy), recentred so the footprint
## is centred on the origin with its base at y = 0, front facing local +Z, and
## given metre-based box-projected UVs so the game's own tiled textures and the
## PS1 surface shader apply cleanly.

const DIR := "res://assets/furniture/kenney/"

## Kenney material name -> role. Roles are resolved by the caller's `mats`.
const ROLE := {
	"wood": "wood", "woodDark": "wood",
	"carpet": "fabric", "carpetWhite": "fabric", "carpetDarker": "fabric", "carpetBlue": "fabric",
	"fur": "fabric",
	"metal": "metal", "metalLight": "metal", "metalMedium": "metal", "metalDark": "metal_dark",
	"glass": "glass", "lamp": "lamp", "plant": "plant", "_defaultMat": "fabric",
}

static var _cache := {}


## Instance `model` fitted to `size` (x = width, y = height, z = depth).
## `mats` maps roles ("wood", "fabric", "metal", ...) to materials; roles left
## out fall back to "wood", then to a neutral grey.
static func place(parent: Node, model: String, pos: Vector3, size: Vector3, yaw: float,
		mats: Dictionary, node_name: String = "") -> Node3D:
	var mesh := baked(model, size)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name if node_name != "" else "Kit_" + model
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	for si in mesh.get_surface_count():
		var role := str(mesh.surface_get_name(si))
		var m: Material = mats.get(role, mats.get("wood", null))
		if role == "metal_dark" and not mats.has(role):
			m = mats.get("metal", m)
		if m != null:
			mi.set_surface_override_material(si, m)
	parent.add_child(mi)
	return mi


static func baked(model: String, size: Vector3) -> ArrayMesh:
	var key := "%s|%.2f|%.2f|%.2f" % [model, size.x, size.y, size.z]
	if _cache.has(key):
		return _cache[key]
	var ps := load(DIR + model + ".glb") as PackedScene
	if ps == null:
		push_warning("FurnitureKit: missing model " + model)
		return null
	var root := ps.instantiate() as Node3D
	# Gather surfaces by role in model space.
	var parts := {}  # role -> [verts, normals]
	var aabb := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var xf := _xform_to(mi, root)
		var m := mi.mesh
		for si in m.get_surface_count():
			var arr := m.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var mat := mi.get_active_material(si)
			var mname := mat.resource_name if mat else "_defaultMat"
			var role: String = ROLE.get(mname, "wood")
			if not parts.has(role):
				parts[role] = [PackedVector3Array(), PackedVector3Array()]
			var pv: PackedVector3Array = parts[role][0]
			var pn: PackedVector3Array = parts[role][1]
			var count := idx.size() if not idx.is_empty() else verts.size()
			for k in count:
				var vi := idx[k] if not idx.is_empty() else k
				var p := xf * verts[vi]
				pv.append(p)
				pn.append((xf.basis * norms[vi]).normalized() if vi < norms.size() else Vector3.UP)
				if first:
					aabb = AABB(p, Vector3.ZERO)
					first = false
				else:
					aabb = aabb.expand(p)
			parts[role][0] = pv
			parts[role][1] = pn
	root.free()
	if first:
		return null
	# Negative width = mirrored (e.g. an L-sofa with the chaise on the other side).
	var sc := Vector3(size.x / maxf(aabb.size.x, 0.001), size.y / maxf(aabb.size.y, 0.001),
		size.z / maxf(aabb.size.z, 0.001))
	var off := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y,
		aabb.position.z + aabb.size.z * 0.5)
	var out := ArrayMesh.new()
	for role in parts:
		var pv: PackedVector3Array = parts[role][0]
		var pn: PackedVector3Array = parts[role][1]
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		verts.resize(pv.size())
		norms.resize(pv.size())
		uvs.resize(pv.size())
		for i in pv.size():
			var p := (pv[i] - off) * sc
			# Non-uniform scale: transform normals by the inverse scale.
			var nn := (pn[i] / sc).normalized()
			verts[i] = p
			norms[i] = nn
			var a := nn.abs()
			if a.y >= a.x and a.y >= a.z:
				uvs[i] = Vector2(p.x, p.z)
			elif a.x >= a.z:
				uvs[i] = Vector2(p.z, -p.y)
			else:
				uvs[i] = Vector2(p.x, -p.y)
		if sc.x < 0.0:
			for t in range(0, verts.size() - 2, 3):
				var tv := verts[t + 1]; verts[t + 1] = verts[t + 2]; verts[t + 2] = tv
				var tn := norms[t + 1]; norms[t + 1] = norms[t + 2]; norms[t + 2] = tn
				var tu := uvs[t + 1]; uvs[t + 1] = uvs[t + 2]; uvs[t + 2] = tu
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_TEX_UV] = uvs
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_name(out.get_surface_count() - 1, role)
	_cache[key] = out
	return out


static func _xform_to(node: Node3D, ancestor: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != ancestor:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
