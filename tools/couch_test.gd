extends SceneTree

## Dev test: coding on the couch. One key press = one word at once, no waiting;
## the last word finishes it. `-- <file.png>` (with a window) also saves a picture.
##   godot --headless --path . --script tools/couch_test.gd

var _fails := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fails += 1


func _run() -> void:
	for i in 3:
		await process_frame
	change_scene_to_file("res://scenes/Main.tscn")
	await create_timer(2.5).timeout
	var st = get_first_node_in_group("story_director")
	var cut = st._office_cutscene
	st._player.global_position = st._room_center(3, "room_1")
	var spot := Marker3D.new()
	st._level.add_child(spot)
	spot.global_position = st._player.global_position
	cut.coding_requested.disconnect(st._begin_office_coding)
	cut.typing_finished.disconnect(st._on_office_typing_finished)
	var plain := RegEx.create_from_string("\\[.*?\\]").sub("".join(cut._cut_words()), "", true)
	_check(plain.strip_edges() == cut.CODE.strip_edges(), "the words add up to the code")
	cut.play(spot, st._player)
	await cut.coding_requested
	cut.start_typing()
	await create_timer(0.9).timeout
	var total: int = cut._words.size()
	for i in total:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_A + i % 26
		e.pressed = true
		cut._input(e)
		if i == 9:
			_check(cut._typed == 10, "ten presses, ten words, no waiting")
		if i == int(total * 0.8) and not OS.get_cmdline_user_args().is_empty():
			await create_timer(0.3).timeout
			RenderingServer.force_draw()
			root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	await create_timer(1.0).timeout
	_check(cut.is_typing_done(), "done after the last of %d words" % total)
	cut.notify_coding_done()
	print("DONE fails=%d" % _fails)
	quit(_fails)
