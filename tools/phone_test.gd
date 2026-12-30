extends SceneTree

## Dev test: each phase's text arrives once, after its delay, never over a scene;
## and a scare that has played is remembered by the save.
##   godot --headless --path . --script tools/phone_test.gd

var _fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _boot(flags: Dictionary) -> Node:
	root.get_node("SaveGame").pending = {
		"chapter": 1, "phase": 4, "label": "x", "seed": 77, "brief": "x", "inventory": ["", "", "", ""],
		"selected": 0, "player": {"pos": [10.0, 9.65, 34.1], "yaw": 0.0}, "flags": flags, "quests": {},
	}
	change_scene_to_file("res://scenes/Main.tscn")
	await create_timer(2.5).timeout
	return get_nodes_in_group("story_director").filter(func(n): return n.is_inside_tree())[0]


func _run() -> void:
	for i in 3:
		await process_frame
	var sg = root.get_node("SaveGame")
	var backup: Dictionary = sg.read()
	var st = await _boot({})
	var ph = st._phone
	for k in Phone.TEXTS:
		_check(st.Phase.has(k), "%s is a phase" % k)
	st.phase = st.Phase.MET_PETR
	ph._process(0.1)
	_check(ph.inbox.is_empty(), "not at once")
	st._player_locked = true
	ph._process(60.0)
	_check(ph.inbox.is_empty(), "not over a scene")
	st._player_locked = false
	ph._process(60.0)
	ph._process(60.0)
	_check(ph.inbox == ["MET_PETR"] and ph.unread == ["MET_PETR"], "then it arrives, once")
	ph._cue_left = Phone.CUE_SECONDS      # the test jumped a minute ahead
	ph._process(0.1)
	_check(ph._cue.visible, "a P on the screen")
	var pm = get_first_node_in_group("pause_menu")
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_P
		e.keycode = KEY_P
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	await process_frame
	_check(pm.is_paused() and pm._cur() == "phone", "P opens the phone")
	var shows := func(what: String) -> bool:
		return pm._phone_screen.find_children("*", "Label", true, false).any(func(l): return l.text.contains(what))
	_check(shows.call("knock") and ph.unread.is_empty(), "with the text on it")
	ph._process(0.1)
	_check(not ph._cue.visible, "read: the P is gone")
	var all: Array = ph.inbox
	ph.inbox = Phone.TEXTS.keys().filter(func(k): return Phone.TEXTS[k][1] == Phone.NOBODY)
	for i in 3:
		ph.inbox.append_array(ph.inbox.duplicate())
	ph.unread = [ph.inbox[-1]]
	ph.render_into(pm._phone_screen)
	for i in 4:
		await process_frame
	var sc = pm._phone_screen.get_parent()
	_check(sc.scroll_vertical > 0 and sc.scroll_vertical + sc.size.y >= pm._phone_screen.size.y - 1.0, "a long chat opens at its end")
	ph.inbox = all
	ph.render_into(pm._phone_screen)
	ph.inbox = ["READY_TO_SMOKE", "MET_PETR"]
	ph.switch_chat(pm._phone_screen, 1)
	_check(shows.call("love you") and not shows.call("knock"), "down switches to the other chat")
	ph.inbox = ["MET_PETR"]
	pm.resume()
	_check(st._snapshot()["flags"]["phone"] == ["MET_PETR"], "the inbox is saved")

	# The window scare: once, whatever you load afterwards.
	sg.write(st._snapshot(), false)
	st._smoking = true
	st._player.global_position = Vector3(12.0, -0.9, 20.3)
	st._yard_knock()
	_check(st._scared.has("knock"), "the scare plays")
	_check((sg.read()["flags"] as Dictionary).get("scared", []) == ["knock"], "the save on disk knows at once")
	await create_timer(1.0).timeout
	st = await _boot({"scared": ["knock"], "phone": ["LOCKED_OUT"]})
	st._phone._process(60.0)
	_check(st._phone.inbox == ["LOCKED_OUT"], "a loaded inbox gets no text twice")
	st._smoking = true
	st._yard_knock()
	_check(not st._player_locked, "and it never plays again")
	if backup.is_empty():
		sg.clear()
	else:
		sg.write(backup, false)
	print("DONE fails=%d" % _fails)
	quit(_fails)
