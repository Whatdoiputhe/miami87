extends SceneTree
## Look around the city: --script src/dev/view.gd -- outprefix "hour;x,y,z;tx,ty,tz[;rain]" ...
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	RenderingServer.render_loop_enabled = false
	root.scaling_3d_scale = .75
	var sim := CitySim.new(5); var w := World.new(); root.add_child(w)
	var t := Time.get_ticks_msec()
	await w.build(sim)
	print("built in %d ms" % (Time.get_ticks_msec() - t))
	var cam := Camera3D.new(); cam.fov = 62; cam.near = .06; cam.far = 700; root.add_child(cam); cam.make_current()
	var layer := CanvasLayer.new(); var rect := ColorRect.new(); rect.set_anchors_preset(Control.PRESET_FULL_RECT); var m := ShaderMaterial.new(); m.shader = load("res://shaders/film.gdshader"); rect.material = m; layer.add_child(rect); root.add_child(layer)
	for i in range(1, a.size()):
		var q := a[i].split(";")
		sim.clock.seconds = 86400.0 + fposmod(float(q[0]) - 19.6667, 24.0) * 3600.0
		sim.weather.rain = 0.0; sim.weather.cloud = .25; sim.weather.wetness = 0.0
		if q.size() > 3: sim.weather.rain = float(q[3]); sim.weather.cloud = .9; sim.weather.wetness = 1.0
		cam.look_at_from_position(_v(q[1]), _v(q[2]))
		for k in 24: w.update(.05, cam.position, []); await process_frame
		RenderingServer.render_loop_enabled = true
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s%d.png" % [a[0], i])
		print("%d: %d draw calls, %d tris" % [i, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		RenderingServer.render_loop_enabled = false
	quit()
func _v(s: String) -> Vector3:
	var p := s.split(","); return Vector3(float(p[0]), float(p[1]), float(p[2]))
