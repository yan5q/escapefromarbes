extends SceneTree
## Frame-time trace of menu -> loading walk -> game.
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/MainMenu.tscn")
	for i in 30:
		await process_frame
	var loading := root.get_node("Loading")
	root.get_node("GameSession").call("start_story")
	var last := Time.get_ticks_msec()
	var phase := "pre"
	var worst := {}
	var n := 0
	var rv := [-1]
	loading.revealed.connect(func(): rv[0] = 1)
	while n < 3000:
		await process_frame
		n += 1
		var now := Time.get_ticks_msec()
		var dt := now - last
		last = now
		if loading.get("_prebuilt") and phase == "pre":
			phase = "walk"
		if rv[0] == 1 and phase != "game":
			phase = "game"
			rv.append(n)
		if phase == "game" and (n - rv[1]) % 4 == 0 and n - rv[1] <= 48:
			var img := root.get_texture().get_image()
			img.resize(32, 18)
			var sum := 0.0
			var mx := 0.0
			for y in 18:
				for x in 32:
					var l := img.get_pixel(x, y).get_luminance()
					sum += l
					mx = maxf(mx, l)
			print("LUMA +%d mean=%.3f max=%.3f black=%.2f" % [n - rv[1], sum / 576.0, mx, loading.get("_black").color.a])
		if dt > 40:
			print("HITCH frame=%d phase=%s dt=%d black=%.2f" % [n, phase, dt, loading.get("_black").color.a])
		if phase == "game" and n > rv[1] + 120:
			break
	var dlg := current_scene.get_node_or_null("MessageToast")
	print("HITCH done frames=%d scene=%s mouse=%d" % [n, current_scene.name, Input.mouse_mode])
	quit()
