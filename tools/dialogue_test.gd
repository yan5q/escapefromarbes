extends SceneTree

## Dev test: dialogue with real key events. E only skips / continues (and never
## talks to the NPC again), only T (flashlight) gets through, choices take the arrows
## + Enter, the camera frames the speaker, and chapter 2's objective stays right
## when Patrik is visited before Petr.
##   godot --headless --path . --script tools/dialogue_test.gd

var _fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(k: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = down
		Input.parse_input_event(ev)
		await _frames(2)


## Stand in front of an NPC with the crosshair on them.
func _face(story: Node, npc: Node3D, off: Vector3) -> void:
	var p = story._player
	p.global_position = npc.global_position + off
	p.velocity = Vector3.ZERO
	await _frames(3)
	var body: Node3D = npc._body.get_child(0)
	p.look_toward(body.global_position, 0.05)
	await create_timer(0.3).timeout


func _read_all(dlg: Node) -> int:
	var lines := 0
	while dlg.is_open() and lines < 40:
		if dlg._typing:
			await _key(KEY_E)
		await _key(KEY_E)
		lines += 1
	return lines


func _run() -> void:
	await _frames(3)
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	sg.pending = {
		"chapter": 2, "phase": 15, "label": "Again", "seed": 4242,
		"brief": "take mario's photo — E on him",   # stale on purpose
		"inventory": ["keys", "", "", ""], "selected": 0,
		"player": {"pos": [3.0, 9.65, 34.5], "yaw": 0.0}, "flags": {}, "quests": {},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await _frames(60)
	var story = get_first_node_in_group("story_director")
	var dlg = story._dialogue
	var player = story._player
	_check(str(story._brief_text).contains("find petr"), "restored objective recomputed: " + story._brief_text)

	# --- Patrik first, by keyboard only ---------------------------------------
	await _face(story, story._patrik, Vector3(0.0, 0.05, 1.3))
	_check(player.can_interact(), "crosshair on patrik")
	await _key(KEY_E)
	_check(dlg.is_open() and dlg._typing, "E opened it, and didn't skip the first line")
	_check(player.is_story_locked(), "player held still")
	var first: String = dlg._full_text
	for k in [KEY_SPACE, KEY_ESCAPE, KEY_M, KEY_J, KEY_W, KEY_1, KEY_ENTER]:
		await _key(k)
	_check(dlg._full_text == first and dlg.is_open() and not paused,
		"space, esc, M, J, W, 1, enter do nothing")
	await _key(KEY_T)
	_check(player.is_flashlight_on() and dlg.is_open(), "T turns the flashlight on mid-dialogue")
	await _key(KEY_T)
	_check(not player.is_flashlight_on(), "and off")
	await create_timer(1.2).timeout
	var cam: Camera3D = player.camera
	var face: Vector2 = cam.unproject_position(story._patrik.head_position())
	var mid: Vector2 = cam.get_viewport().get_visible_rect().size * 0.5
	_check(face.distance_to(mid) < 60.0, "patrik's face centred (%s vs %s)" % [face, mid])
	for n in [story._petr, story._patrik, story._mario.npc]:
		_check(n.head_position().distance_to(n.global_position) < 2.0, n.display_name + "'s head is on their body")
	_check(cam.fov < 61.0, "zoomed in (%.0f)" % cam.fov)
	if not dlg._typing:
		dlg.show_line("Patrik", "a long enough line to still be typing when E comes.")
	await _key(KEY_E)
	_check(not dlg._typing and dlg.is_open(), "first E finishes the line")
	var lines := await _read_all(dlg)
	_check(lines <= 8, "8 lines, read once (%d)" % lines)
	await create_timer(0.8).timeout
	_check(not dlg.is_open() and not story._dialogue_busy and not player.is_story_locked(), "closed, player free")
	_check(absf(cam.fov - player._base_fov) < 0.5, "zoom released")
	_check(story._quests.state("startup") == "active", "patrik's quests given")
	_check(str(story._brief_text).contains("GRINDSET"), "objective: " + story._brief_text)

	# --- Then Petr -------------------------------------------------------------
	await _face(story, story._petr, story._petr.global_basis.z * 1.4 + Vector3(0, 0.05, 0))
	_check(player.can_interact(), "crosshair on petr")
	await _key(KEY_E)
	lines = await _read_all(dlg)
	_check(int(story.phase) == story.Phase.CH2_MET_PETR and lines <= 11, "petr's list, 11 lines once (%d)" % lines)
	_check(str(story._brief_text).contains("GRINDSET"), "objective not sent back to patrik: " + story._brief_text)

	# --- Choices ----------------------------------------------------------------
	await create_timer(0.5).timeout
	await _face(story, story._petr, story._petr.global_basis.z * 1.4 + Vector3(0, 0.05, 0))
	await _key(KEY_E)
	_check(dlg.is_open() and dlg._choice_mode, "petr asks what's up")
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_SPACE)
	_check(dlg._choice_mode and dlg.is_open(), "E / space don't pick a choice")
	await _key(KEY_DOWN)
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	await _frames(3)
	_check(dlg.is_open() and dlg._full_text == "petr. what now?", "arrows + enter pick, no 'no taking it back': " + dlg._full_text)
	await _read_all(dlg)
	await create_timer(0.5).timeout
	await _face(story, story._petr, story._petr.global_basis.z * 1.4 + Vector3(0, 0.05, 0))
	await _key(KEY_E)
	await _key(KEY_E)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _frames(3)
	_check(not dlg.is_open() and not player.is_story_locked(), "'nothing' just closes")
	await create_timer(1.2).timeout
	_check(player._face_light.light_energy < 0.01, "face light off, even closed mid fade-in")

	# --- Mr. T's choices do ask twice, and the second prompt takes keys too -----
	dlg.show_choices("Mr. T", "so. what now?", [{"id": "a", "label": "a"}, {"id": "b", "label": "b"}], true)
	await _key(KEY_E)
	await _key(KEY_ENTER)
	await _frames(3)
	_check(dlg._confirm_mode, "final choice asks twice")
	var picked := []
	dlg.choice_made.connect(func(id): picked.append(id))
	await _key(KEY_E)
	await _key(KEY_ENTER)
	_check(picked == ["a"], "confirmed by keyboard " + str(picked))
	dlg.close()

	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit()
