extends Node3D
## Contact sheet of animations: res://src/dev/anim.tscn -- out.png "action:speed:weapon" ...
func _ready() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); RenderingServer.render_loop_enabled = false
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.45, .5, .55); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.7, .75, .85); e.ambient_light_energy = .6; env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-.8, .6, 0); sun.light_energy = 1.2; sun.shadow_enabled = true; add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); fl.mesh = pm; add_child(fl)
	var rows := a.slice(1); var cols := int(OS.get_environment("COLS")) if OS.has_environment("COLS") else 8; var face := float(OS.get_environment("FACE")) if OS.has_environment("FACE") else -2.2
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; add_child(cam)
	for r in rows.size():
		var q := rows[r].split(":")
		for c in cols:
			var h := Human.new(); h.dress({"body": (OS.get_environment("BODY") if OS.has_environment("BODY") else "m_tee") if r % 2 == 0 else "f_tee", "head": "m_short" if r % 2 == 0 else "f_bob", "skin": "cf9b78", "hair": "2a1a10", "top": "3a6a9a", "top2": "ffffff", "bottom": "3a4660", "shoe": "2a211b", "pattern": 0, "height": 1.8})
			add_child(h); h.position = Vector3(c * 1.45, 0, 0); h.rotation.y = face; h.against = float(OS.get_environment("WALL")) if OS.has_environment("WALL") else 0.0; h.habit = r + (c * 2 if OS.has_environment("VARY") else 0)
			var sp := float(q[1]); var act := q[0]
			if act != "swing": h.act(act)
			for i in int(q[3]) if q.size() > 3 else 45: h.animate(1.0 / 30.0, sp)
			if act == "swing": h.act("swing")
			if q.size() > 2: h.set("weapon", q[2]); Player.grip(h).mesh = Player.prop_mesh(q[2])
			var span := .7 if act == "swing" else 1.0 / maxf(sp, .8) * 1.4
			for i in int(c * span / cols * 60): h.animate(1.0 / 60.0, sp)
			h.position.y = -r * 2.15; if c == 0: var sl := fl.duplicate(); (sl as MeshInstance3D).mesh = PlaneMesh.new(); sl.mesh.size = Vector2(14, 1.6); sl.position = Vector3(5, -r * 2.15, 0); add_child(sl)
	fl.visible = false
	cam.size = rows.size() * 2.15 + .1; cam.position = Vector3((cols - 1) * .725, -(rows.size() - 1) * 1.075 + .98, 12); cam.rotation = Vector3.ZERO
	if OS.has_environment("ZOOM"): cam.size = 1.1; cam.position = Vector3(.55, 1.45, 12)
	for i in 3: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(a[0]); get_tree().quit()
