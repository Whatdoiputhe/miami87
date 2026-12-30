extends Node3D
## How bodies fall: res://src/dev/dolls.tscn -- out.png    rows are moments, columns are different people and blows
func _ready() -> void: go.call_deferred()
func go() -> void:
	RenderingServer.render_loop_enabled = false
	var env := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(.45, .5, .55); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.7, .75, .85); e.ambient_light_energy = .6; env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-.9, .6, 0); sun.light_energy = 1.2; sun.shadow_enabled = true; add_child(sun)
	var fl := MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); (fl.mesh as PlaneMesh).size = Vector2(80, 80); add_child(fl)
	var times := [20, 45, 80, 400]; var from := Vector3(20, 0, 120); fl.position = from + Vector3(0, StreetArt.ground(from), 0)
	for r in 4:
		for c in 6:
			var h := Human.new(); h.dress({"body": ["m_tee", "f_tee", "m_suit", "f_dress", "m_heavy", "f_tank"][c], "head": ["m_short", "f_bob", "m_slick", "f_long", "m_bald", "f_perm"][c], "skin": "cf9b78", "hair": "2a1a10", "top": "3a6a9a", "bottom": "3a4660", "shoe": "2a211b", "height": 1.75})
			add_child(h); h.position = from + Vector3(c * 2.0 - 5.0, 0, r * 2.4 - 4.0); h.position.y = StreetArt.ground(h.position); h.habit = c; h.rotation.y = c * 1.1
			for i in 30 + c * 7: h.animate(1.0 / 30.0, 1.4 if c == 4 else 0.0)
			var d := Ragdoll.new(); d.start(h, -h.global_basis.z * (1.4 if c == 4 else 0.0), [Vector3.ZERO, h.global_basis.z * 1.6, -h.global_basis.z * 1.4, h.global_basis.x * 1.2, Vector3.ZERO, Vector3(.4, 0, .4)][c])
			for i in times[r]: d.step()
			d.pose()
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; add_child(cam); cam.size = 9.6; cam.position = from + Vector3(0, 12, 8.4); cam.look_at(from + Vector3(0, .3, 0))
	for i in 3: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]); get_tree().quit()
