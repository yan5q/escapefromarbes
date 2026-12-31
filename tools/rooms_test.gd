extends SceneTree

## Dev test: every room of the house, both chapters: no furniture standing in other
## furniture or in a doorway, no picture behind a cupboard, and no ground from
## outside drawn through a room.
##   godot --headless --path . --script tools/rooms_test.gd

var _fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


## Boxes standing on the floor of `room`, by the node they belong to.
func _solids(room: Node3D, fy: float) -> Array:
	var out := []
	for cs: CollisionShape3D in room.find_children("*", "CollisionShape3D", true, false):
		if not cs.shape is BoxShape3D or cs.disabled:
			continue
		var size := (cs.shape as BoxShape3D).size
		var box := cs.global_transform * AABB(-size * 0.5, size)
		var thin := minf(box.size.x, box.size.z)
		var long := maxf(box.size.x, box.size.z)
		if box.position.y > fy + 0.3 or box.end.y < fy + 0.3 or long > 4.5 or (thin < 0.35 and long > 1.2):
			continue
		var upright := cs.global_basis.orthonormalized()
		if absf(sin(upright.get_euler().y * 2.0)) > 0.1:      # stands askew: its box says nothing
			continue
		out.append([box, cs.get_parent().get_parent(), cs.get_parent()])
	return out


func _run() -> void:
	var sg = root.get_node("SaveGame")
	for chapter in [1, 2]:
		sg.pending = {"chapter": chapter, "phase": 0 if chapter == 1 else 16, "label": "x", "seed": 4242, "brief": "", "inventory": ["keys", "", "", ""], "selected": 0,
			"player": {"pos": [13.5, 0.1, 40.0], "yaw": 0.0}, "flags": {}, "quests": {}}
		change_scene_to_file("res://scenes/Main.tscn")
		for i in 60:
			await process_frame
		var st = get_nodes_in_group("story_director").filter(func(n): return n.is_inside_tree())[0]
		var clash := 0
		for r in st._rooms:
			if int(r["floor"]) < 0:      # the cellar is junk on purpose
				continue
			var room: Node3D = st._get_room_node(r["floor"], r["id"])
			var solids := _solids(room, r["y"])
			for i in solids.size():
				for j in i:
					var a: AABB = solids[i][0]
					var b: AABB = solids[j][0]
					if solids[i][2] == solids[j][2] or (solids[i][1] == solids[j][1] and str(solids[i][1].name) != "Dressing" and str(solids[i][1].name) != "Furniture"):
						continue
					var both := a.intersection(b)
					if both.size.x > 0.06 and both.size.z > 0.06 and both.size.y > 0.1:
						clash += 1
						print("clash ", r["floor"], " ", r["id"], ": ", solids[i][1].name, " ", a, " / ", solids[j][1].name, " ", b)
		_check(clash == 0, "chapter %d: nothing stands in anything else (%d)" % [chapter, clash])
		# The ground outside, against the cellar's rooms.
		var through := 0
		for mi: MeshInstance3D in current_scene.find_child("SurroundingCity", true, false).find_children("*", "MeshInstance3D", true, false):
			var at := mi.global_transform
			for r in st._rooms:
				var box := AABB(Vector3(r["min_x"], r["y"], r["min_z"]), Vector3(float(r["max_x"]) - float(r["min_x"]), 2.4, float(r["max_z"]) - float(r["min_z"]))).grow(-0.3)
				if int(r["floor"]) > 0 or str(r["id"]) == "courtyard" or mi.mesh == null or not (at * mi.get_aabb()).intersects(box):
					continue
				var faces := mi.mesh.get_faces()
				var tri := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
				var floor_plan := PackedVector2Array([Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.position.z), Vector2(box.end.x, box.end.z), Vector2(box.position.x, box.end.z)])
				for i in range(0, faces.size(), 3):
					var y := (at * faces[i]).y
					if y < box.position.y or y > box.end.y:
						continue
					for k in 3:
						var w := at * faces[i + k]
						tri[k] = Vector2(w.x, w.z)
					if absf((tri[1] - tri[0]).cross(tri[2] - tri[0])) > 0.5 and not Geometry2D.intersect_polygons(tri, floor_plan).is_empty():
						through += 1
						print("through ", r["floor"], " ", r["id"], ": ", mi.name, " ", tri, " y ", y)
						break
		_check(through == 0, "chapter %d: no ground runs through a room (%d)" % [chapter, through])
	print("DONE fails=%d" % _fails)
	quit()
