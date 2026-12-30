extends SceneTree

## Writes <out>/<id>.json: every triangle of the T-posed NPC bodies as x, y, z, u, v
## per corner, for tools/make_body_textures.py.
## godot --headless --path . --script tools/dump_bodies.gd -- <out>


func _init() -> void:
	var looks := CharacterLook._looks()
	for id in looks:
		var kit := "casual" if id in ["petr", "mario", "honza"] else "suit"
		var scene := (load("res://assets/characters/models/%s.glb" % kit) as PackedScene).instantiate()
		var head := scene.find_children("*_Head", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var xf := CharacterLook._xform_to(CharacterLook._find_skeleton(scene), scene)
		var arr := CharacterLook.PSX_BODY.build(head.skin, xf, looks[id]["outfit"]).surface_get_arrays(0)
		var out := []
		for v in (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			var p: Vector3 = xf * arr[Mesh.ARRAY_VERTEX][v]
			var uv: Vector2 = arr[Mesh.ARRAY_TEX_UV][v]
			out.append_array([p.x, p.y, p.z, uv.x, uv.y])
		FileAccess.open(OS.get_cmdline_user_args()[0].path_join(id + ".json"), FileAccess.WRITE).store_string(JSON.stringify(out))
		print(id, ": ", out.size() / 15, " triangles")
		scene.free()
	quit()
