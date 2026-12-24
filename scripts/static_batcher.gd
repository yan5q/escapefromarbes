extends RefCounted
class_name StaticBatcher

## Merges the level's thousands of little static boxes into a few meshes per
## room, material and spatial cell. Draw calls (and shadow-map draws, which
## multiply by 6 per omni light) drop by an order of magnitude.
##
## Skipped: anything under a scripted node (doors, switches, pickups, NPCs),
## nodes tagged with meta "no_batch", hidden nodes, skinned meshes and the
## protected subtrees the story code looks up by name.

const CELL := 12.0
const PROTECTED := ["Couch", "BloodyCardboardCutter", "MacBook", "Glow", "CutterPickup", "OfficeCouchSit"]


static func run(root: Node3D) -> Dictionary:
	var groups := {}  # key -> {parent, material, layers, shadow, items: []}
	var victims: Array[MeshInstance3D] = []
	_collect(root, root, groups, victims)
	var merged := 0
	for key in groups:
		var g: Dictionary = groups[key]
		if (g["items"] as Array).size() < 2:
			_skip("single_in_group")
			continue
		if _merge(g):
			merged += 1
			for mi in g["items"]:
				(mi[0] as MeshInstance3D).set_meta("_batched", true)
	var freed := 0
	for mi in victims:
		if mi.has_meta("_batched"):
			# Keep the node (scripts may hold it, children stay visible), drop the draw.
			mi.mesh = null
			freed += 1
	_arr_cache.clear()
	var occ := _emit_occluders()
	return {"groups": merged, "instances": freed, "skipped": skipped, "occluders": occ}


static func _collect(n: Node, root: Node3D, groups: Dictionary, victims: Array[MeshInstance3D]) -> void:
	if n != root:
		if n.get_script() != null or n.has_meta("no_batch"):
			return
		if n is Node3D and not (n as Node3D).visible:
			return
		if n is GPUParticles3D or n is CPUParticles3D or n is Skeleton3D:
			return
		for p in PROTECTED:
			if String(n.name).begins_with(p):
				return
	if n is MeshInstance3D:
		_consider(n as MeshInstance3D, groups, victims)
	for c in n.get_children():
		_collect(c, root, groups, victims)


static var skipped := {}


static func _skip(why: String) -> void:
	skipped[why] = int(skipped.get(why, 0)) + 1


static func _consider(mi: MeshInstance3D, groups: Dictionary, victims: Array[MeshInstance3D]) -> void:
	var mesh := mi.mesh
	if mesh == null or mi.skeleton != NodePath("") and mi.skin != null:
		_skip("nomesh/skin"); return
	if mi.transparency > 0.0:
		_skip("transparency"); return
	var room := _room_of(mi)
	if room == null:
		_skip("noroom"); return
	var xf: Transform3D = room.global_transform.affine_inverse() * mi.global_transform
	var cell := Vector3i((xf.origin / CELL).floor())
	var usable := false
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			_skip("prim"); return
		if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).flip_faces:
			_skip("flip"); return
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.get_surface_override_material(s)
		if mat == null:
			mat = mesh.surface_get_material(s)
		if mat == null:
			_skip("nomat"); return
		if mat is StandardMaterial3D and ((mat as StandardMaterial3D).normal_enabled \
				or (mat as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED):
			_skip("std_alpha_or_normal"); return
		var sig := _signature(mat)
		# Tiny props don't need to be in every shadow map (6 faces per omni).
		var aabb := mi.get_aabb()
		if aabb.get_longest_axis_size() * xf.basis.get_scale().abs().x < 0.35:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var key := "%d|%s|%d|%d|%s" % [room.get_instance_id(), sig[0], mi.layers,
			mi.cast_shadow, str(cell)]
		if not groups.has(key):
			groups[key] = {"parent": room, "material": sig[2], "layers": mi.layers,
				"shadow": mi.cast_shadow, "items": []}
		(groups[key]["items"] as Array).append([mi, s, xf, sig[1]])
		usable = true
	if usable:
		victims.append(mi)
		_maybe_occluder(mi, room, xf)


static var _sig_cache := {}
static var _neutral := {}


static func _signature(mat: Material) -> Array:
	## [key, uv_scale, neutral material]. Materials that only differ by UV tiling
	## share a key; tiling is baked into the merged mesh's UVs instead.
	var id := mat.get_instance_id()
	if _sig_cache.has(id):
		return _sig_cache[id]
	var out: Array
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var uvs := Vector2.ONE
		var parts := PackedStringArray([str(sm.shader.get_rid().get_id()) if sm.shader else "-"])
		for u in sm.shader.get_shader_uniform_list() if sm.shader else []:
			var n: String = u["name"]
			var v = sm.get_shader_parameter(n)
			if n == "uv_scale":
				uvs = v if v != null else Vector2.ONE
				continue
			if v is Resource:
				parts.append(n + "=" + str((v as Resource).get_rid().get_id() if (v as Resource).get_rid().is_valid() else v.get_instance_id()))
			else:
				parts.append(n + "=" + str(v))
		parts.append(str(sm.render_priority))
		var key := "S" + str("|".join(parts).hash())
		if not _neutral.has(key):
			var nm := sm.duplicate() as ShaderMaterial
			nm.set_shader_parameter("uv_scale", Vector2.ONE)
			_neutral[key] = nm
		out = [key, uvs, _neutral[key]]
	elif mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		var key := "B" + str(var_to_str([m.albedo_color, m.albedo_texture, m.emission_enabled, m.emission,
			m.emission_energy_multiplier, m.shading_mode, m.cull_mode, m.vertex_color_use_as_albedo,
			m.roughness, m.metallic, m.uv1_scale, m.uv1_offset, m.texture_filter,
			m.emission_texture, m.billboard_mode]).hash())
		if not _neutral.has(key):
			_neutral[key] = m
		out = [key, Vector2.ONE, _neutral[key]]
	else:
		out = ["I" + str(id), Vector2.ONE, mat]
	_sig_cache[id] = out
	return out


static func _room_of(n: Node) -> Node3D:
	## Nearest ancestor that is a room (has the "rect" meta) or a Level child.
	var p := n.get_parent()
	while p != null:
		if p.has_meta("rect"):
			return p as Node3D
		var gp := p.get_parent()
		if gp != null and (gp.name == "Level" or gp.name == "SetDressing"):
			return p as Node3D
		if p.name == "Level" or p.name == "SetDressing":
			return p as Node3D
		p = gp
	return null


static var _occ := {}  # room -> [PackedVector3Array, PackedInt32Array]
const BOX_TRIS := [0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6, 0, 4, 5, 0, 5, 1,
	1, 5, 6, 1, 6, 2, 2, 6, 7, 2, 7, 3, 3, 7, 4, 3, 4, 0]


static func _maybe_occluder(mi: MeshInstance3D, room: Node3D, xf: Transform3D) -> void:
	## Opaque walls / slabs become occlusion-culling geometry (no baking needed).
	if not (mi.mesh is BoxMesh) or room.name == "SetDressing":
		return
	var mat := mi.material_override
	if mat is ShaderMaterial:
		var a = (mat as ShaderMaterial).get_shader_parameter("alpha_scissor")
		if a != null and float(a) > 0.0:
			return
	elif mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return
	var sz := (mi.mesh as BoxMesh).size
	var dims := [sz.x, sz.y, sz.z]
	dims.sort()
	if dims[0] < 0.08 or dims[1] < 1.2 or dims[2] < 1.2:
		return
	if not _occ.has(room):
		_occ[room] = [PackedVector3Array(), PackedInt32Array()]
	var o: Array = _occ[room]
	var v: PackedVector3Array = o[0]
	var ix: PackedInt32Array = o[1]
	var base := v.size()
	# Shrink a hair so occluders never poke through thin seams.
	var h := sz * 0.5 - Vector3(0.01, 0.01, 0.01)
	for c in [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
			Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]:
		v.append(xf * c)
	for t in BOX_TRIS:
		ix.append(base + t)
	o[0] = v
	o[1] = ix


static func _emit_occluders() -> int:
	var n := 0
	for room in _occ:
		var o: Array = _occ[room]
		var ao := ArrayOccluder3D.new()
		ao.set_arrays(o[0], o[1])
		var oi := OccluderInstance3D.new()
		oi.name = "Occluder"
		oi.occluder = ao
		(room as Node3D).add_child(oi)
		n += 1
	_occ.clear()
	return n


static var _arr_cache := {}


static func _arrays_of(mesh: Mesh, surface: int) -> Array:
	## surface_get_arrays reads back from the GPU (slow); primitives regenerate on CPU,
	## and identical primitives (same class + params) share one result.
	var key: String
	if mesh is PrimitiveMesh:
		if mesh is BoxMesh:
			var b := mesh as BoxMesh
			key = "box%s%d%d%d" % [b.size, b.subdivide_width, b.subdivide_height, b.subdivide_depth]
		else:
			key = "p%d" % mesh.get_instance_id()
		if not _arr_cache.has(key):
			_arr_cache[key] = (mesh as PrimitiveMesh).get_mesh_arrays()
	else:
		key = "a%d_%d" % [mesh.get_instance_id(), surface]
		if not _arr_cache.has(key):
			_arr_cache[key] = mesh.surface_get_arrays(surface)
	return _arr_cache[key]


static func _merge(g: Dictionary) -> bool:
	# Native packed-array ops (Transform3D * PackedVector3Array etc.) keep this fast.
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	var parts: Array = []
	var any_color := false
	for it in g["items"]:
		var arr: Array = _arrays_of((it[0] as MeshInstance3D).mesh, int(it[1]))
		parts.append(arr)
		if arr[Mesh.ARRAY_COLOR] != null:
			any_color = true
	for i in parts.size():
		var it: Array = g["items"][i]
		var arr: Array = parts[i]
		var xf: Transform3D = it[2]
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n = arr[Mesh.ARRAY_NORMAL]
		var uv = arr[Mesh.ARRAY_TEX_UV]
		var base := verts.size()
		verts.append_array(xf * v)
		if n != null:
			norms.append_array(Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * (n as PackedVector3Array))
		else:
			var fill := PackedVector3Array()
			fill.resize(v.size())
			fill.fill(Vector3.UP)
			norms.append_array(fill)
		if uv != null:
			var sc: Vector2 = it[3]
			uvs.append_array(Transform2D(0.0, sc, 0.0, Vector2.ZERO) * (uv as PackedVector2Array) if sc != Vector2.ONE else uv)
		else:
			var fu := PackedVector2Array()
			fu.resize(v.size())
			uvs.append_array(fu)
		if any_color:
			var c = arr[Mesh.ARRAY_COLOR]
			if c != null:
				colors.append_array(c)
			else:
				var fc := PackedColorArray()
				fc.resize(v.size())
				fc.fill(Color.WHITE)
				colors.append_array(fc)
		var ind = arr[Mesh.ARRAY_INDEX]
		var ia: PackedInt32Array = ind if ind != null else PackedInt32Array(range(v.size()))
		var flip := xf.basis.determinant() < 0.0
		var start := idx.size()
		idx.resize(start + ia.size())
		if flip:
			for t in range(0, ia.size(), 3):
				idx[start + t] = base + ia[t]
				idx[start + t + 1] = base + ia[t + 2]
				idx[start + t + 2] = base + ia[t + 1]
		else:
			for t in ia.size():
				idx[start + t] = base + ia[t]
	if verts.is_empty():
		return false
	for i in norms.size():
		norms[i] = norms[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	if any_color:
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var out := MeshInstance3D.new()
	out.name = "Batched"
	out.mesh = am
	out.material_override = g["material"]
	out.layers = g["layers"]
	out.cast_shadow = g["shadow"]
	(g["parent"] as Node3D).add_child(out)
	return true
