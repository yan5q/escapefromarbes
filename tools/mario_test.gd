extends SceneTree

## Dev test: Mario's roof-pics quest end to end + save round trip.
##   godot --headless --path . --script tools/mario_test.gd

var _fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _story() -> Node:
	for n in get_nodes_in_group("story_director"):
		if is_instance_valid(n) and n.is_inside_tree():
			return n
	return null


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Clicks through dialogue (and, if asked, keeps the camera on Mario) until done.
func _advance_until(story: Node, done: Callable, seconds := 25.0, watch := false) -> void:
	var t0 := Time.get_ticks_msec()
	var i := 0
	while Time.get_ticks_msec() - t0 < seconds * 1000.0:
		if done.call():
			return
		if story._dialogue and i % 6 == 0:
			story._dialogue.emit_signal("line_finished")
		if watch:
			var m: Node3D = story._mario.npc
			var cam: Camera3D = story._player.get_viewport().get_camera_3d()
			if cam:
				cam.look_at(m.global_position + Vector3(0, 1.3, 0))
		i += 1
		await process_frame


func _run() -> void:
	await _frames(3)
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	var qs := {}
	var order := 0
	for q in [["internet", "Petr's internet", "Petr"], ["vacuum", "The vacuum", "Petr"],
			["startup", "Energy drinks", "Patrik"], ["patrik", "Wake Patrik", "Patrik"]]:
		order += 1
		qs[q[0]] = {"title": q[1], "giver": q[2], "step": "-", "state": "active", "order": order}
	sg.pending = {
		"chapter": 2, "phase": 16, "label": "Sablík do senátu", "seed": 4242,
		"brief": "petr's internet — basement, look for a red light",
		"inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [3.0, 9.65, 34.5], "yaw": 0.0},
		"flags": {}, "quests": {"quests": qs, "marks": [], "order": order},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	var story := _story()
	var mq = story._mario
	_check(mq != null and mq.npc != null, "mario spawned")
	_check(mq.npc.global_position.y > 9.0 and mq.npc.global_position.y < 10.0 and mq.npc.global_position.z > 35.6,
		"mario in room_9, 2nd floor " + str(mq.npc.global_position))
	_check(mq._deck != Vector3.ZERO, "deck found " + str(mq._deck))

	# Party music: loud in the office, muffled down the corridor, silent elsewhere.
	var pl: CharacterBody3D = story._player
	pl.set_physics_process(false)
	var oc: Vector3 = story._room_center(2, "room_9")
	pl.global_position = Vector3(oc.x, 9.65, oc.z)
	await create_timer(2.5).timeout
	_check(mq._music.volume_db > -12.0, "music loud in the office %.1f dB" % mq._music.volume_db)
	pl.global_position = Vector3(13.6, 9.65, 30.0)
	await create_timer(2.5).timeout
	_check(mq._music.volume_db < -20.0 and mq._music.volume_db > -79.0, "music faint down the corridor %.1f dB" % mq._music.volume_db)
	pl.global_position = Vector3(oc.x, 9.65, 20.0)
	await create_timer(2.5).timeout
	_check(mq._music.volume_db <= -79.0, "music silent at the far end %.1f dB" % mq._music.volume_db)
	pl.global_position = Vector3(oc.x, 0.05, oc.z)
	await create_timer(2.5).timeout
	_check(mq._music.volume_db <= -79.0, "music silent on the ground floor %.1f dB" % mq._music.volume_db)
	pl.global_position = Vector3(3.0, 9.65, 34.5)
	pl.set_physics_process(true)
	await _frames(5)

	# Offer
	story.on_npc_interact("mario", mq.npc, story._player)
	await _advance_until(story, func(): return mq.step == "roof")
	_check(story._quests.state("mario") == "active", "quest given")
	_check(str(story._brief_text).begins_with("roof with mario"), "brief: " + str(story._brief_text))
	_check(mq._following, "mario follows you")
	# Walk out of his office into the corridor and east along it.
	var route: Array[Vector3] = [Vector3(2.7, 9.65, 40.0), Vector3(2.7, 9.65, 34.8), Vector3(12.0, 9.65, 34.8)]
	story._player.set_physics_process(false)
	for target in route:
		for guard in 600:
			if story._player.global_position.distance_to(target) <= 0.1:
				break
			story._player.global_position = story._player.global_position.move_toward(target, 0.06)
			await process_frame
	await create_timer(4.0).timeout
	story._player.set_physics_process(true)
	var mp: Vector3 = mq.npc.global_position
	_check(mp.distance_to(story._player.global_position) < 3.0 and mp.x > 8.0,
		"he walked after you to " + str(mp))

	# Up the ladder: you arrive, he follows through the hatch.
	story._player.global_position = mq._deck + Vector3(-0.35, 0.05, -0.9)
	story.on_roof_climb("up")
	await _advance_until(story, func(): return mq.step == "deck")
	_check(mq.npc.visible and mq.npc.global_position.distance_to(mq._deck) < 2.6, "mario on the deck")
	_check(story.roof_ladder_blocked("down") != "", "can't leave him up there")

	# Photo 1, then the tower (he only climbs while watched).
	story.on_npc_interact("mario", mq.npc, story._player)
	await _advance_until(story, func(): return mq.step == "tower")
	_check(mq.step == "tower", "first photo taken")
	story._player.rotation.y += PI   # back to him
	var k0: float = mq._climb_k
	await create_timer(1.5).timeout
	_check(mq._climb_k - k0 < 0.02, "doesn't climb unwatched (%.2f)" % mq._climb_k)
	await _advance_until(story, func(): return mq.step == "hang", 30.0, true)
	_check(mq.step == "hang", "climbed, second photo, slipped")
	_check(mq.npc.global_position.y < mq._deck.y, "hanging below the deck")
	_check(is_instance_valid(mq._grab), "railing grab spot")

	# Haul him up, down to the office.
	story.on_prop_interact("mario_grab", mq._grab)
	await _advance_until(story, func(): return mq.step == "down")
	_check(mq.step == "down", "hauled up")
	_check(absf(mq.npc.global_position.y - 9.6) < 0.2, "back in the office")
	_check(story.roof_ladder_blocked("down") == "", "hatch free again")
	_check(str(story._side.get("mario", "")) == "down", "side flag down")

	story._player.global_position = mq.npc.global_position + Vector3(0, 0.05, -1.5)
	story.on_npc_interact("mario", mq.npc, story._player)
	await _advance_until(story, func(): return mq.step == "done")
	_check(story._quests.state("mario") == "done", "quest done")
	_check(story._quests.done_count() == 1, "counts: 1/5")
	_check(not str(story._brief_text).contains("mario"), "objective back to petr's list: " + str(story._brief_text))
	await _frames(5)
	_check(not story._player_locked, "player free")

	# Restore
	var saved: Dictionary = sg.read()
	sg.pending = saved
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	story = _story()
	_check(story._mario.step == "done", "restored done")
	_check(story._quests.state("mario") == "done", "restored quest done")

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
