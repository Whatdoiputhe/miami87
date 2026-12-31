extends Node
## Screenshots of the running game: res://src/dev/shots.tscn -- outprefix name...
var g: Game
var out := ""
func _ready() -> void: go.call_deferred()
func snap(n: String, frames := 12) -> void:
	for i in frames: await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png("%s_%s.png" % [out, n]); print(n, " ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " calls ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " tris")
	RenderingServer.render_loop_enabled = false
func at(h: float, p: Vector3, yaw: float, pitch := -.08) -> void:
	if g.player.driving: g.player.car_v = 0; g.player.leave_car()
	g.hud.close(); g.sim.clock.seconds = 86400.0 + fposmod(h - 19.6667, 24.0) * 3600.0; g.player.place(p, yaw); g.player.pitch = pitch; g.player.first = false; g.hud.hush(); g.hud.corner.text = ""; g.visit = {}; g.sim.player.stress = .1; g.sim.player.stability = .8; g.sim.player.wounds.clear()
	for i in 6: await get_tree().process_frame
func go() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; RenderingServer.render_loop_enabled = false
	g = Game.new(); g.auto = true; add_child(g)
	if "title" in a: await g.title(); g.hud.black = 0; await snap("title", 30)
	await g.load_city(); g._start(); g.hud.black = 0; g.hud.black_want = 0
	for n: String in a.slice(1): if n != "title": await callv(n.get_slice(":", 0), [n.get_slice(":", 1)] if ":" in n else [])
	get_tree().quit()
func street() -> void: await at(20.2, Vector3(73.5, 0, 110), 0.0); g.sim.skip(5); await snap("street", 60)
func first() -> void: await at(21.0, Vector3(73.5, 0, 200), PI); g.player.first = true; await snap("first", 60)
func talk() -> void:
	await at(13.0, Vector3(73, 0, 110), 0.0); g.sim.skip(10); var n: Npc
	for x in g.sim.people: if x.place < 0 and not x.hidden and x.alarm == "": n = x; break
	var f := Vector3(-sin(n.heading), 0, -cos(n.heading)); await at(13.0, n.pos + f * 1.3, n.heading + PI); g.player.first = true; for i in 10: await get_tree().process_frame
	g.talk(n.id); await snap("talk", 30); g.hud.close(); await get_tree().process_frame
func shop() -> void:
	var b: Dictionary = g.sim.map.buildings[g.sim.player.job_b]; g.sim.clock.seconds = 86400.0 + 2.5 * 3600.0; g.sim.skip(30)
	for i in b.plan.spots.size(): if b.plan.spots[i].t == "queue":
		var p := g.sim.map.spot_pos(b, i); await at(22.5, p, CityMap.heading(b, 0) + 0.0); g.player.first = true; await snap("shop", 40); g.counter(b); await snap("counter", 6); g.hud.close(); break
func car() -> void:
	await at(23.0, g.sim.player.car_pos + Vector3(-2.5, 0, 3.5), -.6); await snap("carout", 20)
	g.player.enter_car(); g.player.car.position = Vector3(CityMap.AVENUES[1].x + 2.2, 0, 210); g.player.car.rotation.y = 0; g.player.yaw = 0; await snap("carthird", 40); g.player.first = true; g.hud.say("", "Eleven months. I would like it to stay quiet."); await snap("cockpit", 30); g.player.car_v = 0; g.player.leave_car()
func cop() -> void:
	await at(22.0, Vector3(73.5, 0, 150), 0.0); g.sim.police.begin_pursuit(g.sim, "running"); await snap("cop", 170); g.sim.police.pursuing = false
func body() -> void:
	await at(21.0, Vector3(73.5, 0, 160), 0.0); g.sim.police.units.clear(); var n := g.sim.people[3]; n.hidden = false; n.place = -1; n.spot = -1; n.pos = g.player.position + Vector3(.2, 0, -2.0); n.path.clear(); n.act = "bench"
	for i in 14: await get_tree().process_frame
	for i in 7: g.sim.attack(3, "knife", 1.0)
	await snap("body", 300); n.pos = g.actors.people[3].doll.p[2] if g.actors.people.has(3) else n.pos; g.player.grab(3); Input.action_press("back"); await snap("drag", 60); Input.action_release("back"); g.player.drop()
func papers() -> void:
	await at(12.0, Vector3(73.5, 0, 110), 0.0); var i := g.sim.cases.open_incident("assault", g.sim.clock.seconds, Vector3(70, 0, 100), -1, 40, "knife"); g.sim.people[40].alive = false; g.sim.people[40].trauma = "dead"; g.sim.cases.new_violence(g.sim); g.sim.police.call_in(g.sim, "assault", Vector3(70, 0, 100), i, {}, "a neighbor"); g.sim.skip(60 * 26); g.paper(); await snap("paper", 5); g.hud.close(); g.notebook(); await snap("notebook", 5); g.hud.close(); g.hud.map_sheet(g.sim); await snap("map", 5); g.hud.close(); g.settings_menu(g._unpause); await snap("settings", 5); g.hud.close(); g.board(); await snap("board", 5); g.hud.close()
	g.ending("arrested"); await snap("ending", 8)
func look() -> void:
	await at(15.0, Vector3(73.5, 0, 110), 0.0); var k := 0
	for n in g.sim.people:
		if k >= 7: break
		if n.id % 5: continue
		n.hidden = false; n.place = -1; n.spot = -1; n.pos = g.player.position + Vector3(-1.8 + k * .62, 0, -2.6); n.heading = PI; n.path.clear(); n.speed = 0; n.act = "bench"; k += 1
	g.player.first = true;  await snap("people", 14); g.player.first = false; g.player.yaw = 0; g.player.human.rotation.y = PI; g.player.pose = ""; await get_tree().process_frame; g.sim.player.blood = .6; g.player.human.rotation.y = PI; await snap("blood", 1); g.sim.player.blood = 0.0
func cab() -> void:
	await at(23.0, g.sim.player.car_pos + Vector3(-2.5, 0, 3.5), -.6); g.player.enter_car(); g.player.car.position = Vector3(CityMap.AVENUES[1].x + 2.2, 0, 210); g.player.car.rotation.y = 0; g.player.yaw = 0; g.player.pitch = -.2; g.player.first = true; await snap("cab", 40)
func streetmap() -> void:
	await at(15.0, Vector3(-15, 0, 110), 0.0); g.hud.map_sheet(g.sim); await snap("map", 8); g.hud.close()
func police() -> void:
	await at(11.0, Vector3(-15, 0, 120), 0.0); g.sim.weather.rain = 0.0; var row := Node3D.new(); g.add_child(row); var k := 0
	for q: Array in [["police", 0], ["police", 1], ["sedan", 7]]:
		var m := CarArt.meshes(q[0], q[1]); var n := Node3D.new(); row.add_child(n); for w: String in ["body", "wheels"]: var i := MeshInstance3D.new(); i.mesh = m[w]; n.add_child(i)
		n.position = g.player.position + Vector3(-3.0 + k * 3.4, 0, -5.5 - k); n.rotation.y = .7; k += 1
	g.player.first = true; g.player.yaw = 0.0; await snap("police", 30); row.queue_free()
func _eye(from: Vector3, to: Vector3) -> void:
	g.player.place(from, 0.0); var d := to - (from + Vector3(0, 1.62, 0)); g.player.yaw = atan2(-d.x, -d.z); g.player.pitch = atan2(d.y, Vector2(d.x, d.z).length()); g.player.first = true

func bus() -> void:
	for q: Array in [[20.6, "Alton Road", "night"]]:
		var st: Dictionary = g.sim.buses.stops.filter(func(x: Dictionary) -> bool: return x.name == q[1])[0]; var in_ := signf((CityMap.on_road(st.sign).pos - st.sign).x)
		await at(q[0], st.sign + Vector3(-in_ * .6, 0, -9.0), 0.0); g.player.first = true; var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 40000:
			for i in 2: await get_tree().process_frame
			var c: Array = g.sim.traffic.cars.filter(func(x: Dictionary) -> bool: return x.type == "bus" and x.get("dwell", 0.0) > 1.2 and x.pos.distance_to(st.sign) < 9.0)
			if not c.is_empty():
				_eye(st.sign + Vector3(-in_ * .4, 0, -11.0), c[0].pos + Vector3(0, 1.4, 0)); await snap("bus_" + q[2], 2); _eye(c[0].pos + Vector3(in_ * 6.0, 0, -7.0), c[0].pos + Vector3(0, 1.5, 0)); await snap("bus_%s_side" % q[2], 2); break

func traffic() -> void:
	await at(16.0, Vector3(-15, 0, 120), 0.0); var c: Dictionary = g.sim.traffic.cars[0]; for x: Dictionary in g.sim.traffic.cars: if x.pos.distance_to(Vector3(-20, 0, 120)) < c.pos.distance_to(Vector3(-20, 0, 120)): c = x
	g.player.place(c.pos + Vector3(4, 0, -3), 0); var d: Vector3 = c.pos - g.player.position; g.player.yaw = atan2(-d.x, -d.z); g.player.first = true; await snap("traffic", 3)
func perf() -> void:
	await at(20.5, Vector3(73.5, 0, 110), 0.0); g.sim.skip(3); await _cost()
	await at(12.4, Vector3(-745.0, 0, 40), 0.0); g.sim.weather.rain = 0.0; g.sim.clock.seconds += 86400.0 * 4; g.sim.passers.beat(g.sim, true); await _cost(); await snap("downtown", 20)
func spots() -> void:  # SPOTS="name,x,z,yaw degrees,hour;..."
	for t: String in OS.get_environment("SPOTS").split(";", false):
		var q := t.split(","); var p := Vector3(float(q[1]), 0, float(q[2])); await at(float(q[4]), p, deg_to_rad(float(q[3])), -.04); g.sim.weather.rain = 0.0; g.sim.weather.wetness = 0.0; g.world.settle(p); g.player.place(p, deg_to_rad(float(q[3]))); g.sim.player.pos = p; g.sim._reach(); g.sim.passers.beat(g.sim, true)
		g.player.first = true; g.player.pitch = -.04; await snap(q[0], 40)

func crowd() -> void:  # the same city at the hours people use it
	for q: Array in [["dt", 12.4, Vector3(-745.0, 0, 40), 0, 3], ["dt2", 17.5, Vector3(-790.0, 0, 110), 1, 3], ["beach", 13.0, Vector3(112, 0, 110), 9, 1], ["beach2", 13.0, Vector3(134, 0, 160), 8, 1], ["ocean", 21.5, Vector3(66, 0, 130), 0, 1], ["ave", 11.0, Vector3(-28, 0, 170), 1, 1], ["lh", 12.5, Vector3(-930, 0, 205), 0, 1], ["lh2", 17.5, Vector3(-1000, 0, 235), 1, 1], ["ot", 17.5, Vector3(-930, 0, 40), 0, 3], ["alton", 15.0, Vector3(-340, 0, 160), 0, 1]]:
		var yaw := -1.2 if q[3] == 9 else .15
		if q[3] < 2:  # on the pavement, looking along it
			var on := CityMap.on_road(q[2]); var half: float = (CityMap.ave(on.span.name).w if on.span.axis == 0 else CityMap.STREET_W) * .5 + CityMap.WALK * .5
			q[2] = on.pos + (Vector3(half, 0, 0) if on.span.axis == 0 else Vector3(0, 0, half)); yaw = (PI if q[3] else 0.0) if on.span.axis == 0 else (PI * .5 if q[3] else -PI * .5)
		await at(q[1], q[2], yaw, -.04); g.sim.clock.seconds += 86400.0 * (q[4] - 1); g.sim.weather.rain = 0.0; g.sim.weather.wetness = 0.0; g.sim.weather.cloud = .2; g.sim.last_media_day = g.sim.clock.day_index(); g.world.settle(q[2])
		g.player.place(q[2], yaw); g.sim.player.pos = q[2]; g.sim._reach(); g.sim.passers.beat(g.sim, true); g.player.first = true; g.player.pitch = -.04; await snap("crowd_" + q[0], 100)
func _cost() -> void:
	for w: String in ["all", "nosim", "noactors", "noworld"]:
		var t := Time.get_ticks_usec(); for i in 90: await get_tree().process_frame
		print("%s frame %.2f ms cpu" % [w, (Time.get_ticks_usec() - t) / 90000.0])
		if w == "all":
			for q: Array in [["sim", func() -> void: g.sim.step(.0333)], ["player", func() -> void: g.player.tick(.0001)], ["actors", func() -> void: g.actors.update(.0333, g.player.cam.global_position)], ["world", func() -> void: g.world.update(.0333, g.player.cam.global_position, [])], ["sound", func() -> void: g._sound(g.player.cam.global_position)], ["look", func() -> void: g._look()]]:
				t = Time.get_ticks_usec(); for i in 60: q[1].call()
				print("  %s %.2f ms  (%d people, %d cars)" % [q[0], (Time.get_ticks_usec() - t) / 60000.0, g.actors.people.size(), g.actors.cars.size()])
			return
func home() -> void:
	var q := g.sim.home_pos(-1); await at(21.0, q, 0.0); g.player.first = true
	for k in [0, 2]: g.player.yaw = k * PI / 2; g.player.pitch = -.05; await snap("home%d" % k, 10)
func arms() -> void:
	await at(16.0, Vector3(75.0, 0, 200), PI); g.sim.player.items = {"knife": 1, "hammer": 1, "pistol": 1}; g.sim.player.rounds = 6; g.sim.police.units.clear(); for n in g.sim.people: if n.pos.distance_to(g.player.position) < 60.0: n.hidden = true
	g.player.first = true
	for w: String in ["knife", "hammer", "pistol"]: g.sim.player.weapon = w; await snap("hold_" + w, 40)
	Input.action_press("aim"); await snap("aimfp", 40); g.player.first = false; await snap("aim3", 40); Input.action_release("aim")
	g.player.first = true; g.sim.player.weapon = "knife"; for i in 40: await get_tree().process_frame
	Input.action_press("attack"); await get_tree().process_frame; await get_tree().process_frame; Input.action_release("attack"); for i in int(PlayerState.WEAPONS.knife.time * .42 * 30): await get_tree().process_frame
	await snap("stab", 0)
func faces() -> void:
	await at(15.0, Vector3(73.5, 0, 110), 0.0); var k := 0
	for n in g.sim.people:
		if k >= 6: break
		if n.id % 7: continue
		n.hidden = false; n.place = -1; n.spot = -1; n.pos = g.player.position + Vector3(-1.5 + k * .6, 0, -1.9); n.heading = PI; n.path.clear(); n.speed = 0; n.act = "bench"; n.pose = ["stand", "phone", "smoke", "stand", "stand", "freeze"][k]; k += 1
	g.player.first = true; g.player.pitch = -.12; await snap("faces", 25)
func tour() -> void:
	var k := 0
	for q: Array in [[9.0, Vector3(73.5, 0, 60), .5], [18.8, Vector3(80, 0, 230), 0.3], [22.0, Vector3(CityMap.AVENUES[1].x - 9.0, 0, 90), -.35], [23.0, Vector3(CityMap.alley_x(1), 0, 60), 0.0], [12.0, Vector3(120, 0, 120), 1.2], [21.0, Vector3(-15, 0, 215), -1.2]]:
		await at(q[0], q[1], q[2], .02); g.player.first = true; await snap("tour%d" % k, 20); k += 1
func city() -> void:
	var k := 0
	for q: Array in [[10.0, Vector3(-227, 0, 40), .4], [16.5, Vector3(-331, 0, 150), .5], [18.9, Vector3(-430, 0, 104), 1.45], [9.5, Vector3(-662, 0, 60), 1.0], [21.5, Vector3(-790, 0, 150), .15], [12.0, Vector3(-926, 0, -40), .3], [17.0, Vector3(-960, 0, 322), 1.3], [11.0, Vector3(-1042, 0, 420), .4], [22.0, Vector3(-868, 0, 60), 0.0], [15.0, Vector3(-740, 0, 234), 1.2], [13.0, Vector3(-815, 0, 400), -.4], [23.0, Vector3(-700, 0, 30), 0.0]]:
		await at(q[0], q[1], q[2], .02); g.player.first = true; await snap("city%d" % k, 20); k += 1
func rain() -> void:
	await at(21.5, Vector3(CityMap.AVENUES[1].x - 9.0, 0, 90), -.35, .0); g.sim.weather.rain = 1.0; g.sim.weather.wetness = 1.0; g.sim.weather.cloud = 1.0; g.player.first = true; await snap("rain", 6)
func brolly() -> void:  # who has an umbrella at four in the afternoon
	await at(16.5, Vector3(73.5, 0, 110), 0.0); g.sim.player_active = false; var w := g.sim.weather; w.state = Weather.RAIN; w.hour_mark = int(g.sim.clock.unix() / 3600); w.rain = .8; w.wetness = 1.0; w.cloud = 1.0; for i in 60: await get_tree().process_frame; w.rain = .8
	var ids := g.actors.people.keys().filter(func(i: int) -> bool: return g.actors.people[i].get("brolly", false)); ids.sort_custom(func(x: int, y: int) -> bool: return int((x * 7 + 3) % 10 == 6) > int((y * 7 + 3) % 10 == 6)); print("umbrellas ", ids.size(), " of ", g.actors.people.size()); var strip := Image.create(3 * 640, 2 * 720, false, Image.FORMAT_RGB8); var k := 0
	for i: int in ids:
		if k >= 6 or not g.actors.people.has(i) or not g.actors.people[i].get("brolly", false): continue
		var h: Human = g.actors.people[i].h; var a: float = h.rotation.y + [.5, -.7, 1.4, 2.6, .2, -1.6][k]; _eye(h.position + Vector3(-sin(a) * 2.4, 0, -cos(a) * 2.4), h.position + Vector3(0, 1.35, 0)); for f in 3: await get_tree().process_frame
		_eye(h.position + Vector3(-sin(a) * 2.4, 0, -cos(a) * 2.4), h.position + Vector3(0, 1.35, 0)); g.hud.hush()
		RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; var im := get_tree().root.get_texture().get_image(); RenderingServer.render_loop_enabled = false
		im.convert(Image.FORMAT_RGB8); im.resize(1280, 720); strip.blit_rect(im, Rect2i(320, 0, 640, 720), Vector2i(k % 3 * 640, k / 3 * 720)); k += 1
	strip.save_png("%s_brolly.png" % out)
func lifts() -> void:  # the floors above the lobbies
	var k := 0
	for b: Dictionary in g.sim.map.buildings:
		if not b.has("tower") or k > 3: continue
		await at(21.5, g.sim.map.lift(b), 0.0); g.sim.player_active = false; g.player.first = true; await snap("up%d" % k, 6)
		var u: Dictionary = b.plan.units[k]; var c := CityMap.local(b, (u.u0 + u.u1) * .5, (u.v0 + u.v1) * .5); await at(20.5, CityMap.local(b, u.door.x + u["in"].x * 1.0, u.door.y + u["in"].y * 1.0), 0.0); var d := c - g.player.position; g.player.place(g.player.position, atan2(-d.x, -d.z)); await snap("flat%d" % k, 6); k += 1
func far() -> void:  # the same view with the near fronts and with the cheap ones
	for q: Array in [["a", Vector3(-28.5, 0, 340), 0.0, 13.0], ["b", Vector3(-720, 0, 2), PI * .5, 13.0], ["c", Vector3(-28.5, 0, 340), 0.0, 22.0]]:
		await at(q[3], q[1], q[2]); g.sim.player_active = false; g.player.first = true; await snap("near_" + q[0], 8)
		for room: Dictionary in g.world.rooms: if room.front and g.world._gap(room.b, q[1]) > 120.0: g.world._drop(room, "front")
		g.world.set_process(false); RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_tree().root.get_texture().get_image().save_png("%s_far_%s.png" % [out, q[0]]); RenderingServer.render_loop_enabled = false
func later() -> void:  # what the years bring in
	await at(13.0, Vector3(73.5, 0, 110), 0.0); g.sim.player_active = false; var strip := Image.create(3 * 640, 2 * 360, false, Image.FORMAT_RGB8); var k := 0
	for q: Array in [["aero", 1, .7], ["aero", 3, 2.6], ["minivan", 2, .7], ["minivan", 5, 2.6], ["sedan", 3, .7], ["compact", 2, 2.6]]:
		var p := Vector3(76.0 + (k % 2) * 6.5, 0, 126.0 + k * 9.0); g.actors.parked.append([p, 0.0, q[0], q[1]]); g.sim.traffic.cars.clear(); for f in 14: await get_tree().process_frame
		_eye(p + Vector3(sin(q[2]) * 5.4, 1.5, -cos(q[2]) * 5.4), p + Vector3(0, .5, 0)); g.hud.hush()
		for f in 3: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; var im := get_tree().root.get_texture().get_image(); RenderingServer.render_loop_enabled = false
		im.convert(Image.FORMAT_RGB8); im.resize(640, 360); strip.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360)); k += 1
	strip.save_png("%s_later.png" % out)
func rooms() -> void:
	var seen := {}; var k := 0
	for b: Dictionary in g.sim.map.buildings:
		if seen.has(b.kind) or k >= 9: continue
		seen[b.kind] = true
		for i in b.plan.spots.size():
			if b.plan.spots[i].t in ["queue", "seat", "stand", "dance", "door"]:
				await at(21.0, g.sim.map.spot_pos(b, i), CityMap.heading(b, 0) + PI); g.player.first = true; await snap("room%d" % k, 12); print("  ", b.kind, " ", b.name); k += 1; break
func cars() -> void:
	var k := 0
	for h: float in [11.0, 22.5]:
		await at(h, g.sim.player.car_pos + Vector3(-3.4, 0, -4.2), PI + .75, -.18); g.player.first = true; await snap("cars%d" % k, 12); k += 1
	await at(18.6, Vector3(66, 0, 206), .55, .0); g.player.first = true; await snap("corner", 12)
	await at(20.6, Vector3(CityMap.alley_x(0) + 2, 0, 96), 0.35, .06); g.player.first = true; await snap("alley", 12)
	await at(9.0, Vector3(73.5, 0, 60), .5, -.05); g.player.first = true; await snap("hedge", 12)
func wheels() -> void:
	await at(16.0, Vector3(-15, 0, 120), 0.0); g.player.first = true; var k := 0
	for t in 900:
		await get_tree().process_frame
		for c: Dictionary in g.sim.traffic.cars:
			if k < 3 and c.link >= 0 and c.blink != 0 and c.v > 3.0 and t % 40 == 0:
				var f := Vector3(-sin(c.heading), 0, -cos(c.heading)); g.player.place(c.pos + f * 5.5 + Vector3(f.z, 0, -f.x) * 3.4 * (1 if k % 2 else -1), 0); var d: Vector3 = c.pos + f * 1.5 - g.player.position; g.player.yaw = atan2(-d.x, -d.z); g.player.pitch = -.16; await snap("wheel%d" % k, 1); k += 1; break
func fxs() -> void:
	await at(13.0, Vector3(73.5, 0, 160), 0.0); g.sim.police.units.clear(); g.player.first = true; var b: Dictionary = g.sim.map.buildings.filter(func(x: Dictionary) -> bool: return x.kind in ["mart", "laundry", "bar", "hotel", "hardware", "apts", "diner"])[0]
	g.sim.media.editions.append({"day": 1, "date": "June 13th, 1987", "headline": "x", "stories": [], "weather": "clear", "temp": 88, "sketch": {"face": [.6, .4, .5, .7], "beliefs": {"hair": [0, 1, 0, 0], "beard": [0, 1], "glasses": [1, 0]}}}); g.fx.refresh_notices()
	var q: Vector3 = g.fx.notices[0]; var n := Vector3(0, 0, 1).rotated(Vector3.UP, CityMap.heading(b, 0) + PI); g.player.first = true; await at(13.0, Vector3(q.x, 0, q.z) + n * 1.7, atan2(n.x, n.z)); g.player.first = true; await snap("notice", 22)
	var wall := g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g.player.cam.global_position, g.player.cam.global_position - n * 6.0 + Vector3(.7, -.2, 0), 1))
	if wall: g.marks.wall(6, wall.position, wall.normal, .9); g.marks.wall(7, wall.position + Vector3(0, .5, 0), wall.normal, .05); g.fx.burst("dust", wall.position + Vector3(0, .5, 0), wall.normal)
	g.fx.burst("blood", g.player.cam.global_position - n * .9 + Vector3(-.3, 0, 0), Vector3(1, .3, 0)); g.sim.trace("casing", g.player.position, 0, .7, {}); g.player.pitch = -.2; await snap("wall", 2)
	g.sim.weather.rain = .9; g.sim.weather.wetness = 1.0; g.player.place(g.player.position + n * 5.0, 0.3); g.player.pitch = -.5; for i in 20: g.sim.weather.rain = .9; await get_tree().process_frame
	await snap("splash", 2)
	g.sim.player.car_damage = .9; await at(15.0, g.sim.player.car_pos + Vector3(-3.0, 0, -4.4), PI + .6); g.player.enter_car(); for i in 20: await get_tree().process_frame
	g.player.leave_car(); g.player.place(g.player.car.global_transform * Vector3(-2.8, 0, -3.8), g.player.car.rotation.y + PI + .65); g.player.first = true; await snap("dents", 3)
	g.sim.player.car_damage = 0.0
func gun() -> void:
	await at(23.0, Vector3(73.5, 0, 160), 0.0); g.player.first = true; g.sim.player.items["pistol"] = 1; g.sim.player.rounds = 9; g.sim.player.weapon = "pistol"; for i in 20: await get_tree().process_frame
	Input.action_press("attack"); await get_tree().process_frame; Input.action_release("attack"); await snap("gun", 0)
func shift() -> void:
	await at(22.0, Vector3(73.5, 0, 160), 0.0); g.sim.clock.seconds = 86400.0 * 4 + 2.4 * 3600.0; g.auto = false; g.shift(); for i in 60: await get_tree().process_frame
	g.night.robot = false; g.night._chore = ""; await snap("shift0", 40)
	for i in 900: if g.night._step != "pay": await get_tree().process_frame
	g.player.yaw = CityMap.heading(g.night.b, 1.0); await snap("shift1", 25); g.night.ring_up(); await snap("shift2", 4); g.hud._take(0); g.night.chore(0); g.night._chore = ""
	for k in 2: g.night.chore(k); g.player.place(g.night._chore_at + Vector3(.9, 0, .6), PI * .3); g.player.pitch = -.7; await snap("chore%d" % k, 20); g.night._chore = ""
func guests() -> void:
	var b: Dictionary = g.sim.map.buildings[g.sim.player.home]; var u: Dictionary = b.plan.units[g.sim.player.unit]; await at(15.0, CityMap.local(b, (u.u0 + u.u1) * .5, (u.v0 + u.v1) * .5), 0.0); g.player.first = true; for i in 30: await get_tree().process_frame
	var n := Story.neighbor(g.sim); g.story.call_on(Story.BEATS[0], n); g.hud._take(0); await snap("neighbor", 30); g.hud._take(0); await get_tree().process_frame; await get_tree().process_frame
	g._hold(); g.guest_in(Game.KINNEY, 58, true); await snap("kinney", 30); g.guest_out(); g.farewell(); await snap("farewell", 30); g.hud._take(1); await snap("farewell2", 30); g.guest_out(); g._hold(); g.guest_in(Game.REYES, 45, true); g.hud.say("Det. Reyes", "Alan Reyes, Beach Police. We're talking to everybody. You're part of everybody."); await snap("reyes", 30); g.guest_out()
	await at(23.0, Vector3(73.5, 0, 160), 0.0); g.player.first = true; for i in 20: await get_tree().process_frame
	g.visit = {"kind": "stop", "reason": "description", "since": 0.0, "case": -1}; g.stopped(); await snap("officer", 20)
func deeds() -> void:
	await at(20.0, Vector3(73.5, 0, 160), 0.0); g.sim.police.units.clear(); var n := g.sim.people[3]; n.hidden = false; n.place = -1; n.spot = -1; n.pos = g.player.position + Vector3(0, 0, -1.25); n.heading = PI; n.path.clear(); n.act = "bench"; n.until = 1e12; g.player.first = true; g.sim.player.items["knife"] = 1; g.sim.player.weapon = "knife"
	for i in 30: await get_tree().process_frame
	Input.action_press("attack"); await get_tree().process_frame; Input.action_release("attack"); await snap("stab", 7)
	n.alarm = "struggle"; n.pos = g.player.position + Vector3(0, 0, -1.2); n.path.clear(); await snap("struggle", 14)
	n.pos = g.player.position + Vector3(.3, 0, -1.6)
	for i in 7: g.sim.attack(3, "knife", 1.0)
	g.sim.player.weapon = "hands"; g.player.first = false
	for i in 150: await get_tree().process_frame
	g.marks.add(2, g.player.position + Vector3(0, 0, -.6), 1.0, .9); Input.action_press("scrub"); await snap("scrub", 40); Input.action_release("scrub")
	if g.actors.people.has(3): g.player.place(g.actors.people[3].doll.p[2] + Vector3(0, 0, .8), 0.0); g.player.grab(3); Input.action_press("back"); await snap("drag2", 50); Input.action_release("back"); g.player.drop()
func seated() -> void:
	var b: Dictionary = g.sim.map.buildings.filter(func(x: Dictionary) -> bool: return x.kind == "diner")[0]; g.sim.clock.seconds = 86400.0 + 17.0 * 3600.0; g.sim.skip(20); var q := CityMap.local(b, b.plan.door, 3.0); var k := 0
	for i in b.plan.spots.size():
		if b.plan.spots[i].t == "seat" and k < 4: var n := g.sim.people[20 + k]; n.hidden = false; n.place = b.id; n.spot = i; n.pos = g.sim.map.spot_pos(b, i); n.heading = CityMap.heading(b, b.plan.spots[i].f); n.pose = ["eat", "sit"][k % 2]; n.path.clear(); n.until = 1e12; k += 1
	g.player.place(q, CityMap.heading(b, 2.0)); g.player.first = true; g.player.pitch = -.1; await snap("seated", 40); g.player.yaw += .9; await snap("seated2", 10)
func wet() -> void:
	await at(21.0, Vector3(73.5, 0, 160), 0.0); g.player.first = true
	for i in 60: g.sim.weather.rain = .9; g.sim.weather.wetness = 1.0; await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for i in 25: g.sim.weather.rain = .9; await get_tree().process_frame
	await snap("wet", 0)
func people() -> void:  # who is around, seen close: seats, booths, benches, beds
	for q: Array in [["diner", "seat", 12.5], ["bar", "seat", 22.0], ["hotel", "seat", 15.0], ["laundry", "seat", 14.0], ["club", "seat", 23.5]]:
		g.sim.clock.seconds = 86400.0 + q[2] * 3600.0; g.sim.skip(20)
		for b: Dictionary in g.sim.map.buildings:
			if b.kind != q[0]: continue
			var hit: Npc = null
			for n in g.sim.people: if n.alive and b.plan.has("spots") and n.place == g.sim.map.buildings.find(b) and n.pose in ["sit", "eat"] and n.speed < .1: hit = n; break
			if hit == null: continue
			var f := Vector3(-sin(hit.heading), 0, -cos(hit.heading)); var side := Vector3(f.z, 0, -f.x); g.player.first = true; g.player.pitch = -.35
			g.player.place(hit.pos + f * .9 + side * 1.5, 0.0); var d := hit.pos - g.player.position; g.player.yaw = atan2(-d.x, -d.z); await snap("people_" + q[0], 45); break
func down() -> void:  # looking down at yourself, standing, walking and armed
	await at(13.0, Vector3(73.5, 0, 160), 0.0); g.player.first = true
	for q: Array in [["hands", -1.1, 40], ["hands", -.5, 400], ["knife", -.6, 40], ["pistol", -.2, 40]]: g.sim.player.weapon = q[0]; g.player.pitch = q[1]; await snap("down%d" % absi(int(q[1] * 10)), q[2])
	Input.action_press("aim"); await snap("aim", 40); Input.action_release("aim"); g.sim.player.weapon = "hands"; g.player.pitch = -.8; Input.action_press("forward"); await snap("downwalk", 45); Input.action_release("forward")

func years() -> void:
	await at(21.0, g.sim.home_pos(-1), 0.0); var b: Dictionary = g.sim.map.buildings[g.sim.player.home]
	for i: Dictionary in b.plan.items: if i.k == "calendar":
		var f: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][int(i.r)]; var a := CityMap.local(b, i.u + f.x * 1.3, i.v + f.y * 1.3); var d := CityMap.local(b, i.u, i.v) - a; await at(21.0, a, atan2(-d.x, -d.z)); await g.world.settle(a); g.player.first = true; await snap("wallcal", 40)
	for k in 5: g.sim.media.report("homicide", {"id": 40 + k, "area": "South Beach", "how": "knife", "asleep": false, "home": false, "late": true, "name": g.sim.people[40 + k].name, "age": g.sim.people[40 + k].age, "sex": g.sim.people[40 + k].sex, "where": "Collins Avenue", "when": "last night", "pos": Vector3(70, 0, 100)})
	g.sim.player.kills = 5; g.sim.player.urge = .8; g.hud.black = 0.0; var al := g.hud.almanac(g.sim)
	for d in 7: g.sim.years.pass_day(g.sim)
	g.sim.media.report("serial", {})
	for d in 90: g.sim.years.pass_day(g.sim); if d == 1: g.hud.almanac_off(); g.hud.newspaper(g.sim.media.editions[-1], g.sim.media); await snap("front", 6); g.hud.close(); al = g.hud.almanac(g.sim)
	al.why = Game.STOPS.DETECTIVE; await snap("almanac", 10); g.hud.almanac_off(); g.sim.years.land(g.sim)
	for e: Dictionary in g.sim.media.editions: print(e.date, " | ", e.headline, " | ", e.stories.map(func(q: Dictionary) -> String: return q.title))
	print(g.sim.media.near, g.sim.media.rumors.map(func(q: Dictionary) -> String: return q.text))

## kills:<kind>,<kind>... a strip of small pictures of each, one row of eight
func kills(list := "") -> void:
	var r := RandomNumberGenerator.new(); r.seed = 4; g.auto_hold = true
	for k: String in list.split(","):
		await at(21.5 if not k.begins_with("asleep") else 3.0, Vector3(73.5, 0, 110), 0.0); var id: int = await Stage.ready(g, k, r, true)
		if id < 0: print("no stage for ", k); continue
		g.world.settle(g.player.position)
		var m := g.sim.people[id]; print(k, " ", m.act, "/", m.pose, " alarm '", m.alarm, "' down ", m.down(), " far ", m.pos.distance_to(g.player.position))
		g.hud.hush(); var offer := Deed.offer(g.sim, g.actors, id, g.player.position); g.act_on(id, offer if offer != "" else k); g.player.deed.plan.fails = false; var d := g.player.deed; var n := 0
		var long := k in Deed.LONG; var step: float = 1.9 if long else (Deed.LENGTH[k] + .3) / 9.0; var strip := Image.create(4 * 480, 2 * 270, false, Image.FORMAT_RGB8)
		for i in 900:
			await get_tree().process_frame
			if n < 8 and is_instance_valid(d) and d.t >= .25 + step * n:
				RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; var im := get_tree().root.get_texture().get_image(); RenderingServer.render_loop_enabled = false
				im.convert(Image.FORMAT_RGB8); im.resize(480, 270); strip.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(n % 4 * 480, n / 4 * 270)); n += 1
			if not is_instance_valid(d): break
		strip.save_png("%s_%s.png" % [out, k]); print(k, " offered ", offer, " ", g.sim.people[id].trauma)
func bedtime() -> void:  # out of bed and back into it
	await at(3.0, Vector3(73.5, 0, 110), 0.0); g.sim.skip(5.0); var k := 0
	for n in g.sim.people:
		if n.act != "sleep" or n.place < 0 or n.spot < 0 or n.age > 60 or k >= 3: continue
		var b := g.sim.map.buildings[n.place]; var bed := g.sim.map.bedside(b, n.spot, n.pos + Vector3(1, 0, 0)); if bed.is_empty() or k == 1 and n.sex == 0: continue
		var cam: Vector3 = bed.c + bed.side * 2.3 + (bed.side as Vector3).rotated(Vector3.UP, PI * .5) * .9
		if g.sim.map.building_at(cam) != b.id or g.sim.map.barrier(cam, bed.c).walls > 0 or not g.sim.map.roomy(cam): continue
		_eye(cam, bed.c + Vector3(0, .7, 0)); g.world.settle(cam); g.sim.player_active = false; for i in 30: await get_tree().process_frame
		var strip := Image.create(6 * 320, 2 * 240, false, Image.FORMAT_RGB8); n.fear = 0.0; n.alarm = ""
		for way in 2:
			g.sim._release(n)
			if way == 0: n.act = "home"; n.until = g.sim.clock.seconds + 9999.0; n.set_meta("aim", [-1, -1]); g.sim._go(n, bed.floor + bed.side * .5, 1.0)
			else: n.act = "sleep"; n.until = g.sim.clock.seconds + 99999.0; n.set_meta("aim", [b.id, k_spot(b, bed.c)]); g.sim._go(n, bed.c, 1.0)
			for f in 6:
				for i in 15: await get_tree().process_frame
				_eye(cam, bed.c + Vector3(0, .7, 0)); g.hud.hush(); print(k, way, f, " ", n.act, " ", n.pose, " ", n.pos, " alarm ", n.alarm, " bed_t ", g.actors.people[n.id].get("bed_t", -1.0) if g.actors.people.has(n.id) else -9)
				RenderingServer.render_loop_enabled = true; await get_tree().process_frame; await RenderingServer.frame_post_draw; var im := get_tree().root.get_texture().get_image(); RenderingServer.render_loop_enabled = false
				im.convert(Image.FORMAT_RGB8); im.resize(426, 240); strip.blit_rect(im, Rect2i(53, 0, 320, 240), Vector2i(f * 320, way * 240))
			if way == 0: for i in 60: await get_tree().process_frame
		strip.save_png("%s_bed%d.png" % [out, k]); k += 1
func k_spot(b: Dictionary, c: Vector3) -> int:
	for i in b.plan.spots.size(): if g.sim.map.spot_pos(b, i).distance_to(c) < .1: return i
	return -1
func clothes() -> void:  # what people wear to work, and to the sand
	g.sim.player_active = false; var strip := Image.create(3 * 640, 2 * 360, false, Image.FORMAT_RGB8); var k := 0
	for q: Array in [["diner", 12.5], ["clinic", 11.0], ["garage", 10.5], ["mart", 11.5], ["hotel", 11.0], ["beach", 13.5]]:
		await at(q[1], Vector3(73.5, 0, 110), 0.0); g.sim.skip(3.0); var n: Npc = null
		if q[0] == "beach": g.player.place(Vector3(112, 0, 150), -PI * .5); g.sim.skip(1.0); g.sim.passers.beat(g.sim, true)
		for m in g.sim.people: if m.alive and not m.hidden and (m.act == "work" and m.place >= 0 and m.place == m.work and g.sim.map.buildings[m.work].kind == q[0] or q[0] == "beach" and m.act == "beach" and m.pos.distance_to(g.player.position) < 40.0 and m.pose != "lie"): n = m; break
		if n == null: print("nobody at ", q[0]); k += 1; continue
		var best := Vector3.INF; var bd := 1e9
		for i in 24:
			var p := n.pos + Vector3(sin(i * PI / 12.0), 0, cos(i * PI / 12.0)) * (3.2 if i % 2 else 2.4); if g.sim.map.building_at(p) != n.place or g.sim.map.barrier(p, n.pos).walls > 0 or not g.sim.map.roomy(p): continue
			var a := absf(angle_difference(n.heading, atan2(-(p.x - n.pos.x), -(p.z - n.pos.z)))); if a < bd: bd = a; best = p
		if best == Vector3.INF: best = n.pos + Vector3(0, 0, 2.5)
		_eye(best, n.pos + Vector3(0, 1.0, 0)); g.world.settle(best); g.actors.forget(); for i in 40: await get_tree().process_frame
		_eye(best, n.pos + Vector3(0, 1.0, 0)); g.hud.close(); g.hud.hush(); RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var im := get_tree().root.get_texture().get_image(); RenderingServer.render_loop_enabled = false; print(q[0], " ", n.job, " ", n.act, " ", Wardrobe.key(g.sim, n))
		im.convert(Image.FORMAT_RGB8); im.resize(640, 360); strip.blit_rect(im, Rect2i(0, 0, 640, 360), Vector2i(k % 3 * 640, k / 3 * 360)); k += 1
	strip.save_png("%s_clothes.png" % out)
func rockets() -> void:  # the Fourth, and midnight on the last day of the year
	var c := g.sim.clock
	for q: Array in [["bay", 7, 4, 21.3, Vector3(-128, 0, 150), Vector3(-330, 80, 160)], ["ocean", 7, 4, 21.4, Vector3(108, 0, 118), Vector3(330, 40, 130)], ["street", 12, 31, 23.98, Vector3(70, 0, 170), Vector3(200, 60, 140)]]:
		await at(20.0, q[4], 0.0); c.seconds = 86400.0 * 5; while c.date().month != q[1] or c.date().day != q[2]: c.seconds += 86400.0
		c.seconds += (q[3] - c.hour()) * 3600.0; g.sim.weather.rain = 0.0; g.sim.last_media_day = c.day_index(); _eye(q[4], q[5]); g.world.settle(q[4])
		if q[0] == "ocean": c.seconds -= 4500.0; g.sim.skip(74.0); print("watching ", g.sim.people.filter(func(n: Npc) -> bool: return n.act == "watch").size(), " on the sand ", g.sim.people.filter(func(n: Npc) -> bool: return n.act == "watch" and n.pos.x > 100.0).size())
		for i in 150: await get_tree().process_frame
		_eye(q[4], q[5]); g.hud.close(); g.hud.hush(); g.visit = {}; await snap(q[0], 4); print(q[0], " ", c.fireworks(), " shells ", g.above.shells.size())
func rot() -> void:  # an hour, half a day, three days, a week
	var r := RandomNumberGenerator.new(); r.seed = 4; g.auto_hold = true; await at(3.0, Vector3(73.5, 0, 110), 0.0); var id: int = await Stage.ready(g, "front_knife", r, true); var sim := g.sim; var n := sim.people[id]
	for i in 5: sim.attack(id, "knife", 1.2)
	for i in 9: if n.alive: sim.attack(id, "knife", 1.2)
	sim.gripped = -1; g.auto_hold = false; n.alive = false; n.trauma = "dead"; n.blood = .3; n.died = sim.clock.seconds; if not sim._bodies.has(id): sim._bodies.append(id)
	for i in 200: await get_tree().process_frame
	for q: Array in [["1h", 1.0], ["12h", 12.0], ["70h", 70.0], ["7d", 170.0]]:
		n.died = sim.clock.seconds - q[1] * 3600.0; var c: Vector3 = g.actors.people[id].doll.p[Human.CHEST]; var d: Vector3 = (g.player.position - c); d.y = 0.0; d = d.normalized()
		_eye(c + d * 1.5 + Vector3(0, .9 - c.y, 0), c); for i in 70: await get_tree().process_frame
		_eye(c + d * 1.5 + Vector3(0, .9 - c.y, 0), c); g.hud.close(); g.hud.hush(); print(q[0], " ", sim.decay(n), " rigid ", g.actors.people[id].doll.rigid, " air ", g._rot); await snap(q[0], 4)
func pages() -> void:  # every menu, for looking at in odd windows
	await at(12.0, Vector3(73.5, 0, 110), 0.0); g.sim.skip(5.0)
	for q: Array in [["settings", func() -> void: g.settings_menu(func() -> void: pass)], ["controls", func() -> void: g.controls_menu(func() -> void: pass)], ["pause", g.pause_menu], ["notebook", g.notebook], ["calendar", g.calendar], ["map", g.hud.map_sheet.bind(g.sim)]]:
		g.hud.close(); g.state = "play"; (q[1] as Callable).call(); await snap(q[0], 6)
	g.hud.close(); g.talk(g.sim.people[40].id); await snap("talkmenu", 6)
func patrol(a := "1") -> void:  # patrol:seed;x;z;reach;hour  sixteen things somebody walking there would see
	var q := a.split(";"); var r := RandomNumberGenerator.new(); r.seed = int(q[0]); var c := Vector3(float(q[1]), 0, float(q[2])); var reach := float(q[3]); var sheet := Image.create(4 * 480, 4 * 270, false, Image.FORMAT_RGB8); var k := 0
	await at(float(q[4]), c, 0.0); g.sim.weather.rain = 0.0; g.sim.player.pos = c; g.sim.skip(6.0); g.sim.player_active = false
	while k < 16:
		var p := g.sim._on_walk(r, c + Vector3(r.randf_range(-reach, reach), 0, r.randf_range(-reach, reach))); if g.sim.map.building_at(p) >= 0: continue
		var yaw: float = r.randi_range(0, 3) * PI * .5 + r.randf_range(-.5, .5); g.player.place(p, yaw); g.player.yaw = yaw; g.player.pitch = r.randf_range(-.10, .10); g.player.first = true; g.world.settle(p); g.hud.close(); g.hud.hush()
		for i in 12: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var im := get_tree().root.get_texture().get_image(); RenderingServer.render_loop_enabled = false
		im.convert(Image.FORMAT_RGB8); im.resize(480, 270, Image.INTERPOLATE_BILINEAR); sheet.blit_rect(im, Rect2i(0, 0, 480, 270), Vector2i(k % 4 * 480, k / 4 * 270)); print(k, " ", snappedf(p.x, .1), ",", snappedf(p.z, .1), ",", snappedf(rad_to_deg(yaw), 1)); k += 1
	sheet.save_png("%s_%s.png" % [out, q[0]])
func fear() -> void:  # what a frightened town looks like
	var sim := g.sim; await at(20.4, Vector3(73.5, 0, 118), PI); sim.clock.seconds += 86400.0 * 30.0; Mood.frighten(sim, 3); sim.last_media_day = sim.clock.day_index(); sim.unease.day(sim); sim.skip(8); sim.player_active = true
	var v: Dictionary = sim.unease.gathering; g.player.place(v.pos + Vector3(3.6, 0, 3.4), PI * .25); g.player.pitch = -.12; g.player.first = true; await snap("vigil", 70); g.hud.close(); g.hud.hush()
	var f: Dictionary = sim.media.flyers[0]; var best := 0; for i in sim.map.lamps.size(): if sim.map.lamps[i].distance_to(f.pos) < sim.map.lamps[best].distance_to(f.pos) and Unease.mark(i, f.id * 3 + 5) < .55: best = i
	var l: Vector3 = sim.map.lamps[best]; var r := CityMap.on_road(l); var to: Vector3 = (r.pos - l).normalized(); await _by(l - to * 1.6 + Vector3(0, 0, .2), l, -.02); await snap("flyer", 40)
	for s: Dictionary in sim.media.shrines.slice(-1): var e := g.dread._edge(s.pos); print("shrine ", s.pos, " -> ", e, " kind ", CityMap.kind_at(e.x, e.z), " in ", sim.map.building_at(e)); var q := CityMap.on_road(e); await _by(e + (q.pos - e).normalized() * 2.2, e, -.45); await snap("shrine", 40)
	sim.unease.post = {"pos": Vector3(-392, 0, 110), "yaw": PI * .5, "from": sim.clock.seconds - 10.0, "to": sim.clock.seconds + 9000.0, "unit": -1, "done": true}; await _by(Vector3(-372, 0, 106), Vector3(-392, 0, 110), -.06); await snap("post", 90)
	for k: String in ["hardware", "mart", "bar"]: var b: Dictionary = sim.map.buildings[sim.map.by_kind[k][0]]; await _by(b.outside + b.out * 1.2 - b.uu * .6, b.door - b.uu * .9, .0); await snap("sign_" + k, 40)
func _by(p: Vector3, look: Vector3, pitch: float) -> void:
	var d := look - p; g.player.place(p, atan2(-d.x, -d.z)); g.player.pitch = pitch; g.player.first = true; g.hud.close(); g.hud.hush(); g.visit = {}; g.sim.police.pursuing = false; g.world.settle(p); g.dread.settle(p); for i in 4: await get_tree().process_frame
func feast() -> void:  # December, October, July, and the day before a storm
	var sim := g.sim; await at(20.0, Vector3(-60, 0, 150), PI * .5)
	for q: Array in [["xmas", 12, 18, 19.6], ["pumpkin", 10, 30, 19.8], ["flag", 7, 4, 10.0], ["storm1", 9, 9, 15.0], ["storm2", 9, 9, 15.0]]:
		var c := sim.clock; c.seconds = 86400.0 * 5; while c.date().month != q[1] or c.date().day != q[2]: c.seconds += 86400.0
		c.seconds += (q[3] - c.hour()) * 3600.0; sim.last_media_day = c.day_index(); sim.media.watch = {} if not q[0].begins_with("storm") else {"name": "Floyd", "from": c.day_index() - 2, "day": c.day_index() + (2 if q[0] == "storm1" else 0), "hits": q[0] == "storm2"}
		var want: Callable = func(b: Dictionary) -> bool: return b.kind == "apts" and b.style in ["bungalow", "spanish", "duplex"] and Unease.mark(b.id, 47) < .29
		for kind: String in (["home", "shop"] if q[0] in ["xmas", "storm1", "storm2"] else ["home"]):
			for b: Dictionary in sim.map.buildings:
				if kind == "home" and want.call(b) or kind == "shop" and b.plan.glass and b.kind != "police" and Unease.mark(b.id, 47) < .34: await _by(b.outside + b.out * (5.0 if kind == "home" else 7.0) - b.uu * 1.5, b.door + b.uu * .5, .04); await snap(q[0] + "_" + kind, 50); break
func manners() -> void:  # people with each other, people at work, people around a body
	var sim := g.sim; await at(16.0, Vector3(-60, 0, 150), PI * .5); sim.weather.rain = 0.0
	var spot := Vector3(CityMap.AVENUES[1].x + CityMap.AVENUES[1].w * .5 + 2.2, 0, 150); g.player.first = true; var used := {}
	var pick := func(i: int) -> Npc:
		for n in sim.people: if n.id % 9 == i and n.alive and not n.gone and not used.has(n.id) and n.act not in ["bench"]: used[n.id] = true; sim._release(n); n.path = PackedVector3Array(); n.path_i = 0; n.speed = 0.0; n.act = "stroll"; n.pose = ""; n.hidden = false; n.far = false; n.fear = 0.0; n.until = sim.clock.seconds + 7200.0; n.place = -1; n.unit = maxi(n.unit, 0); return n
		return null
	for k in 3:
		var a: Npc = pick.call(k); var b: Npc = pick.call(k + 3); a.pos = spot + Vector3(-.5 + .3 * k, 0, -k * .2); b.pos = a.pos + Vector3(1.0, 0, .3)
		sim.manners.chats = [{"a": a.id, "b": b.id, "until": sim.clock.seconds + 7200.0, "kind": "argue" if k == 1 else "chat", "t": 0.0}]; a.set_meta("chat", b.id); b.set_meta("chat", a.id)
		for j in 3: await _by(spot + Vector3(.2, 0, 3.4), spot + Vector3(0, 1.3, 0), -.05); await snap("chat%d%d" % [k, j], 40 + 45 * j)
		a.remove_meta("chat"); b.remove_meta("chat"); a.pos = Vector3(0, 0, 400); b.pos = a.pos; sim.manners.chats = []
	var acts := ["sweep", "mop", "wipe", "yawn", "cry", "cry_low", "laugh"]
	for k in acts.size():
		var n: Npc = pick.call(k % 7); n.pos = spot + Vector3(-1.2 + 1.2 * (k % 3), 0, -float(k / 3) * 1.4); n.heading = PI * .85; g.actors.force[n.id] = acts[k]
	for j in 3: await _by(spot + Vector3(.2, 0, 3.6), spot + Vector3(0, 1.3, 0), -.05); await snap("acts%d" % j, 50)
	g.actors.force.clear()

func green() -> void:  # hedges, trees and yards by day
	await at(10.5, Vector3(-200, 0, 150), 0.0); var k := 0
	for b: Dictionary in g.sim.map.buildings:
		if b.kind == "apts" and b.style in ["bungalow", "spanish", "duplex", "shotgun", "court"] and b.id % 7 == 3 and k < 6: k += 1; await _by(b.outside + b.out * 6.5 + b.uu * 4.0, b.door, .02); await snap("green%d" % k, 24)

## What moves out of reach: highway, gulls, a plane, boats, the helicopter and its light.
func sky() -> void:
	var sim := g.sim
	for q: Array in [["hw", Vector3(-925, 0, 110), -90, 17.4, .10], ["hwn", Vector3(-925, 0, 110), -60, 19.9, .10], ["gulls", Vector3(118, 0, 100), -110, 11.0, .30], ["plane", Vector3(110, 0, 120), -90, 16.0, .28], ["ship", Vector3(140, 0, 120), -100, 9.0, .02], ["shipn", Vector3(140, 0, 120), -100, 22.0, .02], ["boat", Vector3(-392, 0, 60), 90, 15.0, .0], ["heli", Vector3(-20, 0, 128), -40, 22.5, .55], ["heli2", Vector3(40, 0, 100), 90, 22.5, .20]]:
		await at(q[3], q[1], deg_to_rad(q[2]), q[4]); sim.weather.rain = 0.0; sim.weather.wetness = 0.0; sim.weather.cloud = .15; g.world.settle(q[1]); g.player.place(q[1], deg_to_rad(q[2])); g.player.first = true; g.player.pitch = q[4]
		if q[0].begins_with("heli"): Mood.frighten(sim, 3); sim.media.hot_spot = q[1] + Vector3(6, 0, -34); sim.police.alert = 60.0; sim.police.alert_pos = sim.media.hot_spot; g.above.chopper.visible = true; g.above.chopper.position = q[1] + Vector3(14, 46, -58); g.above._hunt = sim.media.hot_spot
		if q[0] == "plane": g.above._fly = 3.0; g.above.plane.set_meta("z", 60.0)
		g.player.pitch = q[4]; await snap("sky_" + q[0], 40)

func front() -> void:  # the paper on four kinds of day
	await at(12.0, Vector3(73.5, 0, 110), 0.0); var m := g.sim.media; var r := RandomNumberGenerator.new(); r.seed = 6
	for d in 160:
		g.sim.clock.seconds += 86400.0
		if d in [20, 60, 80, 95, 97, 150]: var v: Npc = g.sim.people[d + 13]; m.report("homicide", {"id": v.id, "job": v.job, "area": "South Beach", "how": "knife", "asleep": false, "home": false, "late": true, "name": v.name, "age": v.age, "sex": v.sex, "where": "Collins and 9th", "when": "before dawn", "pos": Vector3(r.randf_range(-900, 90), 0, r.randf_range(0, 300))})
		if d == 96: m.report("serial", {})
		m.step_day(g.sim, r)
		if d in [5, 20, 96, 150]: g.hud.newspaper(m.editions[-1], m); await snap("front_%03d" % d, 5); g.hud.close()

## Somebody beside him: on the pavement, in the other seat, from outside.
func led() -> void:
	var s := g.sim; await at(20.5, Vector3(-27.7, 0, 60), 0.0); var n: Npc = null
	for q in s.people: if q.place < 0 and not q.hidden and q.alarm == "" and not q.minor and q.home >= 0 and q.act not in ["gone", "away", "sleep"]: n = q; break
	n.pos = g.player.position + Vector3(1.0, 0, -.6); n.path.clear(); n.trust = 1.0; n.social = 1.0; n.fear = 0.0; s.player.car_pos = g.player.position + Vector3(4, 0, 6); g.player.car.position = s.player.car_pos + Vector3(0, .02, 0)
	var res := {"yes": false}; for i in 40: if not res.yes: s.lure.asked.clear(); res = s.lure.ask(s, n.id, "ride")
	Input.action_press("forward"); for i in 70: await get_tree().process_frame
	await snap("beside", 4); Input.action_release("forward"); g.player.position = g.player.car.position + Vector3(2, 0, 0); for i in 60: await get_tree().process_frame
	g.player.enter_car(); for i in 40: await get_tree().process_frame
	g.player.first = true; g.player.yaw = g.player.car.rotation.y - .75; await snap("seat", 30); g.player.yaw = g.player.car.rotation.y - .2; await snap("seat2", 30)
	g.player.first = false; g.player.yaw = g.player.car.rotation.y + 2.6; await snap("outside", 40)

func ways() -> void:
	var m := g.sim.media; m.stage = 3; for a: String in Media.AREAS: m.near[a] = .7
	m.ways.street = .7; await at(22.0, Vector3(29.0, 0, 84), 0.0, .08); g.player.first = true; await g.wait(1.5); g.dread.settle(g.player.position); await snap("alley", 60); print(g.dread.made.get("l28_66"), g.dread.made.get("l28_66").get_children().map(func(c: Node3D) -> String: return "%s %s %s" % [c.get_class(), c.visible, c.global_position]) if g.dread.made.get("l28_66") else "", g.dread._bulbs.size()); await at(15.0, Vector3(27.0, 0, 60), 0.0, .02); g.player.first = true; await g.wait(1.5)
	m.ways.street = 0.0; m.ways.ride = .7; var l: Vector3 = g.sim.map.lamps[0]; for i in g.sim.map.lamps.size(): if Unease.mark(i, 613) < .3 and g.sim.map.lamps[i].distance_to(Vector3(30, 0, 100)) < 60.0: l = g.sim.map.lamps[i]
	l = g.sim.map.off_path(l, .5); l.y = 0.0; var y: float = Dread.new()._face(l) + PI; await at(15.0, l + Vector3(sin(y), 0, cos(y)) * 1.9, y, .05); g.player.first = true; await g.wait(1.5); await snap("post", 60)
	m.ways.ride = 0.0; m.ways.home = .9; m.wary = .6
	for b: Dictionary in g.sim.map.buildings:
		if b.kind == "apts" and b.style in ["bungalow", "block"] and Unease.mark(b.id, 77) < .8: var f := BuildingArt.frame(b); await at(20.6, b.outside + (b.outside - b.door).normalized() * 3.0, atan2((b.outside - b.door).x, (b.outside - b.door).z), .03); g.player.first = true; await g.wait(1.5); await snap("house", 60); break

func goods() -> void:
	for k: String in ["hardware", "pharmacy", "pawn"]:
		var b: Dictionary = g.sim.map.buildings[g.sim.map.by_kind[k][0]]; await at(12.0, BuildingArt.room_frame(b) * Vector3(b.room * .5 + 1.0, 0, -7.6), atan2(b.out.x, b.out.z), .06); g.player.first = true; await g.wait(1.5); await snap("goods_" + k, 60)

func carseat() -> void:
	await at(21.0, Vector3(-27.7, 0, 60), 0.0); var s: CitySim = g.sim; g.auto_hold = true; s.player.car_pos = Vector3(-15.6, 0, 60); s.player.car_heading = 0.0; g.player.car.position = s.player.car_pos; g.player.car.rotation.y = 0.0; g.player.first = true; var k := 0
	if OS.has_environment("REDUCED"): Settings.v.gore = 0
	for w: String in (OS.get_environment("WHICH").split(",") if OS.has_environment("WHICH") else ["knife", "hands"]):
		var n: Npc = null; for q in s.people: if q.alive and not q.minor and not q.hidden and q.home >= 0 and q.id % 3 == k % 3 and q.act not in ["gone", "away"]: n = q
		k += 1; s.player.items[w] = 1; s.player.rounds = 6; s.player.weapon = w; if not g.player.driving: g.player.enter_car()
		s.lure.who = n.id; s.lure.kind = "ride"; s.lure.ease = 1.0; s.lure.goal = Vector3(-300, 0, 300); s.lure.in_car = true; n.hidden = true; n.place = -2; n.pos = s.player.pos
		for i in 12: await get_tree().process_frame
		if k == 1: g.player.yaw = g.player.car.rotation.y - .9; await snap("seat_offer", 3)
		var d := g.act_on(n.id, "car_" + w); d.plan.fails = OS.has_environment("FAIL"); var at_: Array = {"knife": [.6, .87, 1.8, 3.4], "hands": [.8, 3.0, 6.0, 9.6], "hammer": [.7, .92, 1.75, 2.9], "pistol": [.7, .97, 1.3, 2.2]}[w]; var m := 0
		while is_instance_valid(d) and d.on:
			await get_tree().process_frame
			if m < 4 and is_instance_valid(d) and d.t >= at_[m]: await snap("seat_%s%d" % [w, m], 0); m += 1
		for i in 20: await get_tree().process_frame
		g.player.yaw = g.player.car.rotation.y - .9; await snap("seat_%s_after" % w, 3); s.unseat(); n.gone = true; n.hidden = true

func climb(a := "walkup;0;15") -> void:  # climb:style;which;hour  a house with a stair, from the street to a room at the top
	var q := a.split(";"); var all: Array = g.sim.map.buildings.filter(func(b: Dictionary) -> bool: return b.style == q[0] and b.has("uppers")); var b: Dictionary = all[int(q[1]) % all.size()]; var u: Dictionary = b.uppers[0]
	var top: Dictionary = b.uppers[-1]; await at(float(q[2]), b.outside, 0.0); g.all_open = true
	var see := func(n: String, p: Vector3, to: Vector3, pitch := -.05, first := true) -> void: _by(p, to, pitch); g.player.first = first; await g.world.settle(p); await snap("%s%s_%s" % [q[0], q[1], n], 24)
	var L := func(f: Dictionary, x: float, v: float) -> Vector3: return CityMap.local(f, x, v)
	await see.call("front", L.call(b, b.width * .5 - 6.0, -b.setback - 9.0), L.call(b, b.width * .5, 0.0), .12); await see.call("corner", L.call(b, -7.0, -b.setback - 5.0), L.call(b, 3.0, 2.0), .10)
	var along: Vector3 = (u.high - u.low) * Vector3(1, 0, 1); along = along.normalized(); var side := Vector3(-along.z, 0, along.x)
	await see.call("foot", u.low - along * 1.9 + side * .25, u.high, .1); await see.call("stair", u.low.lerp(u.high, .5), u.high, .1, false); await see.call("head", u.head + along * .3, u.low, -.25)
	await see.call("back", u.head + along * .1, u.head + along * 4.0); var n: Dictionary = top.plan.units[-1]
	await see.call("door", L.call(top, n.door.x - n["in"].x * .8, n.door.y - n["in"].y * .8), L.call(top, n.door.x + n["in"].x, n.door.y + n["in"].y)); await see.call("room", L.call(top, n.door.x + n["in"].x * .8, n.door.y + n["in"].y * .8), L.call(top, (n.u0 + n.u1) * .5, (n.v0 + n.v1) * .5))
	await see.call("back2", top.head, top.head - along * 6.0)

func above(a := "-74;60;55;14") -> void:  # above:x;z;height;hour  straight down, to see what fills a block
	var q := Array(a.split(";")).map(func(s: String) -> float: return float(s)); await at(q[3], Vector3(q[0], 0, q[1]), 0.0); await g.world.settle(g.player.position)
	var c := Camera3D.new(); add_child(c); c.position = Vector3(q[0], q[2], q[1] + (0.0 if q.size() < 5 else q[4])); c.look_at(Vector3(q[0], 0, q[1]), Vector3.FORWARD); c.fov = 70; c.far = 600; g.hud.visible = false
	for k in 3: c.make_current(); await get_tree().process_frame
	g.player.visible = false; c.make_current(); await snap("above_%d_%d" % [q[0], q[1]], 20); c.queue_free()

## A murder in the street and everything that comes after it, looked at from a few steps away.
func scene(what := "") -> void:
	var q := what.split(";"); var hr := float(q[0]) if q[0] != "" else 20.5
	await at(hr, Vector3(-14, 0, 103), 0.0); var s := g.sim; s.skip(3.0); s.player_active = false; var v: Npc = null; var goal := Vector3(float(q[1]), 0, float(q[2])) if q.size() > 2 else Vector3(-16, 0, 110)
	for n in s.people: if n.place < 0 and not n.hidden and not n.far and (v == null or n.pos.distance_to(goal) < v.pos.distance_to(goal)): v = n
	v.path.clear(); s.player.pos = v.pos + Vector3(1, 0, 0); for i in 5: if v.alive: s.attack(v.id, "pistol", 1.2)
	s.player.blood = 0.0; s.player.weapon_out = false; if s.police.calls.is_empty(): s.police.call_in(s, "shooting", v.pos, v.incident, {}, "x")
	var see := func(p: Vector3, tag: String, far := 8.0) -> void:
		var best := Vector3.INF
		for k in 12: var a := k * TAU / 12.0; var c: Vector3 = p + Vector3(cos(a), 0, sin(a)) * far; if s.map.building_at(c) < 0 and s.map.barrier(c, p).clear and (best == Vector3.INF or CityMap.kind_at(c.x, c.z) == "road"): best = c
		if best == Vector3.INF: best = p + Vector3(3, 0, 3)
		var to := p - best; g.player.place(best, atan2(-to.x, -to.z)); g.player.first = true; g.player.pitch = -.16; g.hud.hush(); await snap("sc_" + tag, 26); for id: int in g.actors.people: if g.actors.people[id].h.position.distance_to(v.pos) < 3.0: var o: Npc = s.people[id]; var w: Dictionary = g.actors.people[id]; print(tag, " ", id, " v" if o == v else "", " alive ", o.alive, " down ", o.down(), " doll ", w.doll != null, " alarm ", o.alarm, " act ", o.act, " at ", w.h.position, " ", o.pos, " gripped ", s.gripped)
	var seen := {}
	for i in 30 * 400:
		s.tick(); s.player.last_stop = s.clock.seconds; g.visit = {}
		for u: Dictionary in s.police.units:
			if u.state == "enroute" and not seen.has("drive"):
				var c := s.traffic.keyed(u.id); if c.get("hot", false) and c.v > 6.0 and c.pos.distance_to(v.pos) < 95.0: seen.drive = 1; await see.call(c.pos + Vector3(-sin(c.heading), 0, -cos(c.heading)) * 14.0, "drive", 9.0)
			for k: Dictionary in u.cops:
				if k.act == "" and k.job != "stake" and k.speed > 1.0 and not seen.has("walk"): seen.walk = 1; await see.call(k.pos, "walk", 5.0)
				elif k.job != "" and k.trail.is_empty() and k.wait <= 0.0 and not seen.has(k.job): seen[k.job] = 1; for w in 24: s.tick()
				if seen.get(k.job, 0) == 1 and k.job not in ["walk", "home"]: seen[k.job] = 2; await see.call(k.pos, k.job, 5.0)
		for c: Dictionary in s.police.scenes.values(): if c.up >= 4 and not seen.has("tape"): seen.tape = 1; await see.call(c.pos, "tape", 10.0)
		var am: Dictionary = s.police.ambulance; if am.state in ["treating", "loading"] and not seen.has(am.state) and am.since > (1.0 if am.state == "treating" else 5.0) and (am.t < 1e8 or am.state == "loading"): seen[am.state] = 1; await see.call(am.medics[0].pos, "med_" + am.state, 6.0)
		if seen.has("loading"): break
	print(seen)
## The one who gets out and walks behind.
func tail() -> void:
	await at(16.0, Vector3(-12, 0, 65), 0.0); var s := g.sim; var inc := s.cases.open_incident("assault", s.clock.seconds - 86400.0 * 9, Vector3(-20, 0, 100), -1, 60, "knife"); s.cases.incidents[inc].reported = s.clock.seconds - 86400.0 * 8.9; s.cases.assign_case(inc, s)
	s.shadow.begin(s, s.cases.cases.size() - 1); s.shadow.foot = {"pos": Vector3(-12, 0, 58), "heading": PI * .9, "speed": 0.0, "path": PackedVector3Array(), "i": 0, "act": "", "t": 1e6, "home": false}
	for i in 5: await get_tree().process_frame
	print("foot ", s.shadow.foot, " on ", s.shadow.on, " there ", s.shadow.there, " drawn ", g.actors.officers.keys()); s.shadow.foot = {"pos": g.player.position + Vector3(.3, 0, -3.6), "heading": PI * .9, "speed": 0.0, "path": PackedVector3Array(), "i": 0, "act": "", "t": 1e6, "home": false}
	g.player.first = true; await snap("tail", 20); print(s.shadow.foot, " ", g.actors.officers.keys()); s.shadow.foot.act = "smoke"; await snap("tail2", 60)
## Eight people standing about, looked at three times, some seconds apart.
func idles(act_ := "") -> void:
	await at(15.0, Vector3(-15, 0, 118), 0.0); g.set_process(false); var row := []; var root := Node3D.new(); g.add_child(root)
	for k in 8:
		var h := Human.new(); h.dress(Wardrobe.of(g.sim, g.sim.people[k * 7 + 3], "")) if false else h.dress({"body": ["m_tee", "f_tank", "m_guayabera", "f_blouse", "m_suit", "f_dress", "m_jacket", "f_tee"][k], "head": ["m_short", "f_long", "m_slick", "f_perm", "m_glasses", "f_bob", "m_mullet", "f_bun"][k], "top": "c8a070"}); root.add_child(h)
		h.position = Vector3(-18.3 + k * .95, .0, 112.5); h.position.y = StreetArt.ground(h.position); h.rotation.y = PI; h.habit = k; h.act(act_); row.append(h)
	g.player.visible = false; g.player.cam.global_position = Vector3(-15, 1.45, 118.6); var c := Camera3D.new(); g.add_child(c); c.position = Vector3(-15, 1.35, 118.4); c.fov = 46; c.current = true
	for q in 3:
		for i in 200: for h: Human in row: h.animate(1.0 / 30.0, 0.0)
		c.current = true; g.hud.hush(); await snap("idle_%s%d" % [act_, q], 2)
	root.queue_free(); g.set_process(true)
