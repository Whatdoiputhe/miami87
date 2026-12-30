extends SceneTree
## Visual check: godot --path . --script src/dev/lineup.gd -- out.png mode
func _initialize() -> void:
	go.call_deferred()
func go() -> void:
	await process_frame
	var out := OS.get_cmdline_user_args()[0]; var mode := OS.get_cmdline_user_args()[1]
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(.08, .07, .08)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(.55, .45, .42); env.environment.ambient_light_energy = .5
	w.add_child(env)
	var l := OmniLight3D.new(); l.position = Vector3(1.5, 3, -2.5); l.omni_range = 12; l.light_energy = 6; l.light_color = Color(1, .85, .65); w.add_child(l)
	var cam := Camera3D.new(); cam.fov = 35; w.add_child(cam)
	var B := ["m_guayabera","m_tee","m_tank","m_suit","m_jacket","m_heavy","m_track","m_cop","f_dress","f_blouse","f_tank","f_heavy","f_jacket","f_tee"]
	var H := ["m_mullet","m_short","m_afro","m_slick","m_beard","m_bald","m_cap","m_cop","f_long","f_perm","f_afro","f_bun","f_bob","f_long"]
	var skins := ["c58c6a","8a5a3c","4a2d1e","d9a583"]
	for i in 14:
		var h := Human.new(); w.add_child(h)
		h.dress({"body": B[i], "head": H[i], "skin": skins[i % 4], "top": ["e8e2d0","3d6b78","c8b070","5a5a62","3a2a22","b8c8d8","7a2f3a","8fa3b8"][i % 8], "top2": "b04a50", "bottom": ["3a3a44","4a5670","c8bca0"][i % 3], "hair": ["1a1210","3a2415","0c0908","6a4a28"][i % 4], "shoe":"2a211c", "pattern": i % 4})
		if mode == "line" : h.position = Vector3((i % 7 - 3) * .8, 0, (i / 7) * -0.0 + (3.0 if i > 6 else 0.0)); h.rotation.y = .3
		if mode == "line2": h.position = Vector3((i % 7 - 3) * .8, 0, 3.0 if i < 7 else 0.0); h.rotation.y = -.3
		if mode == "face": h.position = Vector3((i % 7 - 3) * .34, -(i / 7) * .42, 0); h.body_mesh.visible = false; h.rotation.y = .5
		if mode == "gait": h.position = Vector3((i - 6.5) * .62, 0, 0); h.rotation.y = PI / 2; h.dress({"body": "m_tee", "head":"m_short"})
		var v := 0.0
		if mode == "gait":
			v = 1.4 if i < 7 else 5.5
		for t in 30 + (i % 7) * 8: h.animate(1.0 / 60.0, v)
		if mode == "act":
			h.position = Vector3((i % 7 - 3) * .95, 0, 2.2 if i > 6 else 0.0); h.rotation.y = .6
			h.act(["sit","talk","phone","carry","drag","aim","hands_up","scrub","smoke","sit_car","lie","work","swing",""][i])
			h.sneaking = 1.0 if i == 13 else 0.0
			for t in 90 if i != 12 else 17: h.animate(1.0 / 60.0, 0.0)
	match mode:
		"face": cam.position = Vector3(0, 1.45, -3.2); cam.look_at(Vector3(0, 1.45, 0)); cam.fov = 26
		"gait": cam.position = Vector3(0, 1.1, -6.0); cam.look_at(Vector3(0, .85, 0)); cam.fov = 50; l.position = Vector3(1, 4, -5)
		"act": cam.position = Vector3(0, 2.2, -5.6); cam.look_at(Vector3(0, .8, 0)); cam.fov = 42
		_: cam.position = Vector3(0, 1.3, -4.6); cam.look_at(Vector3(0, .95, 0)); cam.fov = 40
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	quit()
