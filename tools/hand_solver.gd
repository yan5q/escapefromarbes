extends RefCounted

## Plays whichever HandGame is open with real mouse and key events (for the dev tests).

static func _wait(t: SceneTree) -> Node:
	if t.root.size.x < 640:
		t.root.size = Vector2i(1280, 720)   # mouse motion gets lost in the 64 px headless window
	for i in 150:   # real time: headless frames fly by
		var g := t.get_first_node_in_group("hand_game")
		if g and g.live:
			return g
		await t.create_timer(0.02).timeout
	print("FAIL  no hand game opened")
	return null


static func _button(t: SceneTree, down: bool, keys := false) -> void:
	var e: InputEvent
	if keys:
		e = InputEventKey.new()
		e.physical_keycode = KEY_E
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	Input.parse_input_event(e)
	await t.process_frame
	await t.process_frame


static func _to(t: SceneTree, g: Node, at: Vector2) -> void:
	var until := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < until:
		if not is_instance_valid(g) or not g.live or g.cursor.distance_to(at) < 0.004:
			return
		var e := InputEventMouseMotion.new()
		var d: Vector2 = (at - g.cursor).limit_length(0.04) / (g.story._player.mouse_sensitivity * 0.4 * g._half.x / 0.24)
		e.relative = Vector2(d.x, -d.y) * t.root.get_final_transform().get_scale()   # the window stretch undoes it
		Input.parse_input_event(e)
		await t.process_frame


static func leave(t: SceneTree) -> bool:
	if await _wait(t) == null:
		return false
	var e := InputEventKey.new()
	e.physical_keycode = KEY_Q
	e.pressed = true
	Input.parse_input_event(e)
	return await _over(t)


static func _over(t: SceneTree) -> bool:
	for i in 180:
		if t.get_first_node_in_group("hand_game") == null:
			await t.process_frame
			return true
		await t.create_timer(0.02).timeout
	var g := t.get_first_node_in_group("hand_game")
	print("FAIL  the hand game never ended: %s at %s, %.2f" % [g.kind, g.cursor, g.progress])
	return false


## Every job up to its last move; the photo tool stops short of it with `last` = false.
static func solve(t: SceneTree, keys := false, last := true) -> void:
	var g := await _wait(t)
	if g == null:
		return
	match g.kind:
		"tape":
			if keys:
				for a in [["ui_down", 0.0, 1], ["ui_right", 0.24, 0]]:
					if a[0] == "ui_right":
						await _button(t, true, true)
					Input.action_press(a[0])
					var until := Time.get_ticks_msec() + 4000
					while Time.get_ticks_msec() < until:
						if not is_instance_valid(g) or not g.live or (a[2] == 1 and g.cursor.y < 0.01):
							break
						await t.process_frame
					Input.action_release(a[0])
				await _button(t, false, true)
			else:
				await _to(t, g, Vector2(-0.235, 0))
				await _button(t, true)
				await _to(t, g, Vector2(0.24 if last else 0.05, 0))
				if last:
					await _button(t, false)
		"plug":
			await _to(t, g, g.port_pos(g._port - 1))
			await _button(t, true)
			await _button(t, false)
			if not g.live:
				print("FAIL  the wrong port was accepted")
			await _to(t, g, g.port_pos(g._port))
			if last:
				await _button(t, true)
				await _button(t, false)
		"keypad":
			for ch in "12340447" if last else "044":
				await _to(t, g, g.key_pos(g.KEYS.find(ch)))
				await _button(t, true)
				await _button(t, false)
		"pick":
			await _to(t, g, Vector2(-g._sweet, 0))      # the wrong spot sticks
			await _button(t, true)
			await t.create_timer(1.2).timeout
			if not g.live:
				print("FAIL  the lock turned in the wrong spot")
			await _button(t, false)
			await _to(t, g, Vector2(g._sweet, 0))
			if last:
				await _button(t, true)
				await t.create_timer(1.3).timeout
				await _button(t, false)
		"burn":
			for w: Vector2 in g.WIRES if last else g.WIRES.slice(0, 2):
				await _to(t, g, w)
				await _button(t, true)
				await t.create_timer(1.0).timeout
				await _button(t, false)
		"drawer", "trash":
			await _to(t, g, Vector2.ZERO)
			var pieces: Array = g.junk()
			pieces.reverse()
			for j in pieces.slice(0, 5 if last else 3):
				var at: Vector2 = g.at_board(j)
				await _to(t, g, at)
				await _button(t, true)
				await _to(t, g, Vector2(at.x, 0.13 if at.y > 0.0 else -0.13))
				await _button(t, false)
			if last:
				await _to(t, g, Vector2.ZERO)
				await _button(t, true)
				await _button(t, false)
		"cord":
			for i in 80 if last else 30:
				if not is_instance_valid(g) or not g.live:
					break
				await _to(t, g, Vector2.from_angle(i * 0.4) * 0.08)
		"pry":
			for i in 7 if last else 4:
				await _to(t, g, Vector2(0.08 if i % 2 == 0 else -0.08, 0))
	if last:
		await _over(t)
