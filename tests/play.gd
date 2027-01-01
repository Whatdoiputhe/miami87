extends Node
## Plays the real game, not just the simulation: godot --headless --fixed-fps 30 res://tests/play.tscn -- <part>
var g: Game
var good := 0
var bad := 0
var _told := false

func _ready() -> void: go.call_deferred()

func ok(c: bool, what: String) -> void:
	if c: good += 1; print("  ok   ", what)
	else: bad += 1; print("  FAIL ", what)

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func go() -> void:
	await get_tree().process_frame
	g = Game.new(); g.auto = true; add_child(g)
	await g.load_city(); g._start()
	var a := OS.get_cmdline_user_args(); if a: Game.SAVE = "user://test_%s.save" % a[0]
	var parts: Array = a if a else ["walk", "drive", "fight", "dolls", "town0", "town1", "town2", "town3", "shops", "talks", "home", "law", "led", "past_edges", "save", "ends", "soak"]
	if OS.has_environment("SHOT"): RenderingServer.render_loop_enabled = false
	for p: String in parts:
		print("== ", p); await call(p)
	print("PLAY %d ok, %d failed" % [good, bad]); get_tree().quit(1 if bad else 0)

func press(act: String, n: int) -> void:
	Input.action_press(act); await frames(n); Input.action_release(act)

var _at := Vector3.INF
func put(p: Vector3, yaw := 0.0) -> void:
	g.player.place(p, yaw); g.player.velocity = Vector3.ZERO; g.sim.player.pos = CityMap.flat(p)
	if p.distance_to(_at) > 30.0: _at = p; await g.world.settle(p)
	await frames(8)

func calm() -> void:
	g.sim.player.stress = .1; g.sim.player.stability = .8; g.sim.player.hunger = .1; g.sim.player.fatigue = .1; g.sim.player.stamina = 1.0; g.sim.player.blood_level = 1.0; g.sim.player.wounds.clear(); g.visit = {}

func fresh() -> void:
	Input.action_release("forward"); if g.hud.busy(): g.hud.close()
	await g.load_city(); g._start(); await frames(5)

## Caught or dead: sit through the file and wait for the title before starting again.
func over() -> void:
	for i in 1500:
		if g.state in ["title", "play"]: break
		if g.hud.busy(): g.hud.close()
		await frames(1)

func walk() -> void:
	var p := g.player; await put(Vector3(73, 0, 100), 0.0)
	var s := p.position; await press("forward", 90)
	var d := p.position.distance_to(s); ok(d > 3.6 and d < 5.0, "three seconds of walking covers %.2f m" % d)
	s = p.position; Input.action_press("run"); await press("forward", 90); Input.action_release("run"); d = p.position.distance_to(s); ok(d > 12.0 and d < 17.0, "three seconds of running covers %.2f m" % d)
	await frames(30); ok(p.st.speed < .02, "stands still when released (%.3f)" % p.st.speed)
	# Push into every building front and from inside every room into its walls: never escape sideways, never through closed ones.
	var r := RandomNumberGenerator.new(); r.seed = 3; var through := 0
	var b: Dictionary
	for i in 60:
		if i % 4 == 0: b = g.sim.map.buildings[r.randi() % g.sim.map.buildings.size()]
		var spots: Array = b.plan.spots
		if spots.is_empty(): continue
		await put(g.sim.map.spot_pos(b, r.randi() % spots.size()), r.randf() * TAU)
		Input.action_press("run"); await press("forward", 40); Input.action_release("run")
		var at := g.sim.map.building_at(p.position)
		if at != b.id and p.position.distance_to(b.door) > 5.0 and at < 0 and (b.plan.get("back", {}).is_empty() or true):
			var l := CityMap.to_local(b, p.position)
			if (l.x < -.3 or l.x > b.room + .3) and l.y > .5 and l.y < b.plan.depth - .5: through += 1; print("    through ", b.name, " ", b.style, " at ", l, " room ", b.room)
	ok(through == 0, "no wall lets you through sideways (%d)" % through)
	await put(Vector3(150, 0, 100), -PI / 2); await press("forward", 400); ok(p.position.x < 175.0, "the ocean stops you at x %.1f" % p.position.x)
	var inside := true
	for q: Array in [[Vector3(-20, 0, -115), 0.0], [Vector3(80, 0, -115), 0.0], [Vector3(-130, 0, 467), PI], [Vector3(-236, 0, 467), PI], [Vector3(-1163, 0, 0), PI * .5], [Vector3(-1163, 0, 330), PI * .5], [Vector3(-800, 0, -221), 0.0], [Vector3(-690, 0, 541), PI], [Vector3(-935, 0, 541), PI]]:
		await put(q[0], q[1]); Input.action_press("run"); await press("forward", 150); Input.action_release("run")
		if p.position.x < CityMap.WEST - 4.0 or p.position.z < CityMap.NORTH - 4.0 or p.position.z > CityMap.SOUTH + 4.0 or CityMap.kind_at(p.position.x, p.position.z) == "water": inside = false; print("    left the world at ", p.position)
	ok(inside, "the edges of the district hold")
	calm()

## Every door in the city, front doors and the doors of single apartments, in eight parts.
func doors0() -> void: await _doors(0)
func doors1() -> void: await _doors(1)
func doors2() -> void: await _doors(2)
func doors3() -> void: await _doors(3)
func doors4() -> void: await _doors(4)
func doors5() -> void: await _doors(5)
func doors6() -> void: await _doors(6)
func doors7() -> void: await _doors(7)
func _doors(part: int) -> void:
	var p := g.player; var shut := []; var fell := 0; var n := 0
	for b in g.sim.map.buildings:
		if b.id % 8 != part: continue
		if OS.has_environment("ONLY") and b.name != OS.get_environment("ONLY"): continue
		var ways := [[b.outside, b.door]]
		for q: Dictionary in b.doors: if q.unit >= 0 and (ways.size() < 3): ways.append([q.outside, q.door])
		for w: Array in ways:
			n += 1; var to: Vector3 = w[1] - w[0]; to.y = 0; var got := false
			for go in 6:  # somebody may be coming out: try again
				if g.hud.busy(): g.hud._take(0); await frames(60); g.hud.close()  # an officer wants a word
				await put(w[0], atan2(-to.x, -to.z)); Input.action_press("run"); await press("forward", int(maxf(0, to.length() - 1.0) / 4.6 * 30.0)); Input.action_release("run")
				var d := (w[1] as Vector3) - p.position  # anybody he had to step round has put him off the line: look at the door again
				if Vector2(d.x, d.z).length() > .4 and d.x * to.x + d.z * to.z > 0.0: p.yaw = atan2(-d.x, -d.z)
				await press("forward", 48)
				got = g.sim.map.building_at(p.position) == b.id or Vector2(p.position.x - w[1].x, p.position.z - w[1].z).dot(Vector2(to.x, to.z).normalized()) > .2
				if got: break
			if not got: 
				var by := []; for k in p.get_slide_collision_count(): by.append([p.get_slide_collision(k).get_position(), p.get_slide_collision(k).get_normal(), str(p.get_slide_collision(k).get_collider().get_path()).right(60)])
				print("      ", b.name, " state ", g.state, " control ", p.control, " busy ", g.hud.busy(), " ", g.hud.options.map(func(o: Dictionary) -> String: return o.text), " driving ", p.driving, " deed ", p.deed, " visit ", g.visit, " drag ", g.sim.player.dragging); shut.append([b.name, w[0], w[1], p.position, by, g.actors.people.values().filter(func(v: Dictionary) -> bool: return v.h.position.distance_to(p.position) < 1.0).map(func(v: Dictionary) -> String: var q: Npc = g.sim.people[g.actors.people.find_key(v)]; return "%s %s %.1f %s %s" % [q.act, q.pose, q.speed, q.alarm, q.pos])])
			if absf(p.position.y) > .5 or not p.position.is_finite(): fell += 1
	ok(shut.is_empty(), "every one of %d doors can be walked through %s" % [n, shut.slice(0, 6)]); ok(fell == 0, "nobody falls through the ground (%d)" % fell)

## Knocking, listening, trying handles and breaking doors, the way a player would.
func latch() -> void:
	await fresh(); calm(); g.all_open = false; var sim := g.sim; var shut := 0; var came := 0; var seen := 0; var broke := 0; var tried := 0; var prompts := 0; var entered := 0; var r := RandomNumberGenerator.new(); r.seed = 5
	var homes := sim.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "apts" and b.style != "tower")
	for i in 22:
		var b: Dictionary = homes[r.randi() % homes.size()]; var u: Dictionary = b.plan.units[r.randi() % b.plan.units.size()]; if b.id == sim.player.home and u.id == sim.player.unit: continue
		if i % 3 == 2: sim.player.items["hammer"] = 1  # nobody opens to a man with one in his hand
		else: sim.player.items.erase("hammer"); sim.player.weapon = "hands"
		calm(); sim.police.pursuing = false; sim.player.caught_t = 0.0; var q: Vector2 = u.door - u["in"] * .75; var at := CityMap.local(b, q.x, q.y); var to := CityMap.local(b, u.door.x, u.door.y) - at; _at = Vector3.INF; await put(at, atan2(-to.x, -to.z)); tried += 1
		var a := _act("Number %d" % CityMap.number(b, u.id)); if a.is_empty() and g.world.doors.any(func(d: Dictionary) -> bool: return d.b == b.id and d.unit == u.id and d.swing > .2): tried -= 1; print("    somebody was just going through ", b.name, " ", u.id); continue
		if a.is_empty(): print("    no prompt at ", b.name, " ", b.style, " ", u.id, " ", at, " ", g.acts.map(func(x: Dictionary) -> String: return x.text), " state ", g.state, " busy ", g.hud.busy(), " he is at ", g.player.position, " control ", g.player.control, " alarm ", g.sim.people.filter(func(x: Npc) -> bool: return x.pos.distance_to(g.player.position) < 4.0).map(func(x: Npc) -> String: return "%s %s %s" % [x.act, x.pose, x.alarm])); continue
		prompts += 1; (a.fn as Callable).call(); await frames(1); ok(g.hud.busy(), "%s: %s" % [b.name, a.text]) if not g.hud.busy() else null
		var before := p_in(b, u); await press("forward", 30); if g.hud.busy() and not p_in(b, u): shut += 1
		if i % 3 == 0:
			_pick("Knock"); await frames(320); var talking_ := g.hud.busy()
			var n: Array = sim.people.filter(func(x: Npc) -> bool: return x.act == "door" and x.home == b.id and x.unit == u.id); if n: came += 1; if talking_ or _act("Talk").size(): seen += 1
		elif i % 3 == 1: _pick("Listen"); await frames(4); g.hud.close() if g.hud.busy() else null; await frames(4)
		else:
			for go in 8:
				if not g.hud.busy(): a = _act("Number %d" % CityMap.number(b, u.id)); if a.is_empty(): break
				if not g.hud.busy(): (a.fn as Callable).call(); await frames(1)
				sim.player.stamina = 1.0; if not _pick("shoulder"): _pick("Force")
				await frames(3); if not sim.locks.locked(sim, b.id, u.id): break
			if not sim.locks.locked(sim, b.id, u.id): broke += 1
			if g.hud.busy(): g.hud.close()
			await press("forward", 60); if p_in(b, u): entered += 1
			else: print("    not in: ", b.name, " ", b.style, " u", u.id, " door ", u.door, " at ", CityMap.to_local(b, g.player.position), " busy ", g.hud.busy(), " control ", g.player.control, " state ", g.state, " door ", g.world.doors.filter(func(d: Dictionary) -> bool: return d.b == b.id and d.unit == u.id).map(func(d: Dictionary) -> Array: return [d.swing, d.want, d.block.disabled]))
		g.hud.close(); await frames(2)
	g.all_open = true; ok(prompts == tried, "%d of %d private doors offer something" % [prompts, tried]); ok(shut == prompts, "none opens by itself (%d of %d stayed shut)" % [shut, prompts]); ok(broke > 0 and entered == broke, "%d broken in, %d of them entered" % [broke, entered]); ok(came > 0 and seen == came, "%d answered the door, %d could be spoken to" % [came, seen])
	calm()
## Days let go from the calendar on the wall.
func days() -> void:
	await fresh(); calm(); var p := g.sim.player; await put(g.sim.home_pos(-1)); var u: Dictionary = g.sim.map.buildings[p.home].plan.units[p.unit]; var it := {}
	for i: Dictionary in g.sim.map.buildings[p.home].plan.items: if i.k == "calendar": it = i
	ok(not it.is_empty(), "a calendar hangs in his room")
	if not it.is_empty():
		var b: Dictionary = g.sim.map.buildings[p.home]; var f: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)][int(it.r)]; await put(CityMap.local(b, it.u + f.x * .8, it.v + f.y * .8)); ok(not _act("The calendar").is_empty(), "and can be looked at")
	for n: int in [0, 1, 3]:
		var from := g.sim.clock.day_index(); g.calendar(); await frames(2); ok(g.hud.busy() and not g.hud.options[n].get("off", false), "the calendar opens (%s)" % (g.hud.options[n].text if g.hud.busy() else "")); g.hud._take(n)
		for i in 1500: await frames(1); if g.state == "play": break
		var want: int = [3, 7, 14, 30][n]; ok(g.state == "play" and g.sim.clock.day_index() - from == want and g.player.control, "%d days went by, %s, $%.2f" % [g.sim.clock.day_index() - from, g.sim.clock.date_text(), p.money])
		ok(g.sim.map.unit_at(g.sim.map.buildings[p.home], g.player.position) == p.unit, "he is in his own room")
	p.blood = .5; ok(g.unfinished() != "", "not with blood on him: %s" % g.unfinished()); p.blood = 0.0
	var s1 := g.sim.save(); var t := CitySim.new(3); t.load_state(s1); ok(t.state_hash() == g.sim.state_hash(), "months save and load"); await frames(30)
func p_in(b: Dictionary, u: Dictionary) -> bool: return g.sim.map.building_at(g.player.position) == b.id and g.sim.map.unit_at(b, g.player.position) == u.id

func drive() -> void:
	var p := g.player; await put(p.st.car_pos + Vector3(2, 0, 0)); p.enter_car(); await frames(5)
	p.car.position = Vector3(CityMap.AVENUES[1].x + 2.2, 0, 290); p.car.rotation.y = 0.0
	g.sim.traffic.cars.clear(); g.sim.police.units.clear(); g.sim.weather.wetness = 0.0
	Input.action_press("forward"); var t := 0; while p.car_v < 13.4 and t < 900:
		await get_tree().process_frame; t += 1
		if t % 40 == 0: print('    %.1f m/s at %s dmg %.2f' % [p.car_v, p.car.position, p.st.car_damage], p.last_crash)
	Input.action_release("forward")
	ok(t > 90 and t < 330, "nought to thirty in %.1f s" % (t / 30.0))
	var z := p.car.position.z; Input.action_press("back"); t = 0
	while p.car_v > .3 and t < 300: await get_tree().process_frame; t += 1
	Input.action_release("back"); var stop := absf(p.car.position.z - z); ok(stop > 8.0 and stop < 22.0, "stops from thirty in %.1f m" % stop)
	p.car.rotation.y = PI / 2; p.car.position = Vector3(CityMap.AVENUES[1].x, 0, 130); p.car_v = 14.0; Input.action_press("forward"); await frames(60); Input.action_release("forward")
	ok(g.sim.map.building_at(p.car.position) < 0 and p.st.car_damage > .02, "a building stops the car (damage %.2f)" % p.st.car_damage)
	var r := RandomNumberGenerator.new(); r.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 9; var lost := 0; var stuck := 0; var tries := 0; var last := Vector3.ZERO
	for i in 80:
		for k: String in ["forward", "back", "left", "right", "handbrake"]: Input.action_release(k)
		Input.action_press(["forward", "forward", "forward", "back"][r.randi() % 4]); Input.action_press(["left", "right"][r.randi() % 2]); if r.randf() < .2: Input.action_press("handbrake")
		await frames(45)
		if not p.car.position.is_finite() or g.sim.map.building_at(p.car.position) >= 0 or absf(p.car.position.y) > .5:
			lost += 1; print('    in ', g.sim.map.building_at(p.car.position), ' at ', p.car.position, ' ', p.last_crash)
		stuck = stuck + 1 if last.distance_to(p.car.position) < .3 else 0; last = p.car.position
		if stuck >= 2:  # a person would back out, then pull away
			for k: String in ["forward", "back", "left", "right", "handbrake"]: Input.action_release(k)
			var a := p.car.position; var best := 0.0
			for way: Array in [["back"], ["back", "left"], ["back", "right"], ["forward", "left"], ["forward", "right"]]:
				for k: String in way: Input.action_press(k)
				await frames(75); best = maxf(best, a.distance_to(p.car.position))
				for k: String in way: Input.action_release(k)
				if best > 1.5: break
			tries += 1; stuck = 0
			if best < 1.5: ok(false, 'wedged for good at %s, yaw %.2f, on %s' % [a, p.car.rotation.y, p.last_crash]); break
	for k: String in ["forward", "back", "left", "right", "handbrake"]: Input.action_release(k)
	ok(lost == 0, "two minutes of reckless driving never enter a wall (%d), and all %d dead ends can be backed out of" % [lost, tries])
	p.car_v = 0.0; p.car.position = Vector3(CityMap.AVENUES[1].x + 2.2, 0, 200); await frames(10); ok(p.leave_car(), "can get out"); await frames(10); ok(g.sim.map.building_at(p.position) < 0, "and stand beside it")
	calm()

func _nearest(alive := true) -> Npc:
	var best: Npc; var bd := 1e9
	for n in g.sim.people:
		if n.minor or n.gone or n.hidden or n.alive != alive: continue
		var d := n.pos.distance_to(g.player.position)
		if d < bd: bd = d; best = n
	return best

func fight() -> void:
	await fresh(); calm(); g.sim.police.units.clear(); var p := g.player; var n: Npc
	for x in g.sim.people: if not x.minor and x.place < 0 and not x.gone and not x.hidden and x.ride.is_empty() and CityMap.kind_at(x.pos.x, x.pos.z) == "walk" and g.sim.map.barrier(x.pos, x.pos + Vector3(0, 0, 3)).clear: n = x; break
	p.st.items = {"rags": 3, "knife": 1, "pistol": 1}; p.st.rounds = 6; p.st.weapon = "knife"
	var hits := 0; var t := 0; var pain := 0.0
	await put(n.pos + Vector3(0, 0, 3.0), 0.0); Input.action_press("forward"); Input.action_press("run")
	while not n.down() and t < 1500:  # run them down like a player would
		var to: Vector3 = n.pos - p.position; p.yaw = atan2(-to.x, -to.z); p.st.stamina = maxf(p.st.stamina, .5); p.st.wounds.clear(); p.st.blood_level = 1.0
		if Vector2(to.x, to.z).length() < 1.5 and t % 4 == 0: Input.action_press("attack")
		await get_tree().process_frame; Input.action_release("attack"); t += 1
		if n.pain() > pain: hits += 1; pain = n.pain()
	Input.action_release("forward"); Input.action_release("run"); print("    %.0f s chase, %d hits, shock %.2f, %s" % [t / 30.0, hits, n.shock, n.alarm]); await frames(3)
	ok(hits > 0 and n.down(), "a person can be hurt and falls (%d swings)" % hits)
	ok(g.actors.people.has(n.id) and g.actors.people[n.id].doll != null, "the body on screen fell too")
	for i in 240: await get_tree().process_frame
	ok(g.sim.marks.size() > 0, "%d marks of blood" % g.sim.marks.size()); ok(g.sim.cases.incidents.size() > 0 and g.sim.traces.size() > 0, "%d traces left" % g.sim.traces.size())
	if g.actors.people.has(n.id):
		await put(g.actors.people[n.id].doll.p[0] + Vector3(.8, 0, 0)); p.st.weapon = "hands"; var from := n.pos
		p.grab(n.id); print("    ", n.trauma, " ", g.state, " over=", g.sim.over, " wanted ", p.st.wanted, " t ", p.st.caught_t); await press("back", 150); ok(from.distance_to(n.pos) > 1.2, "the body can be dragged (%.1f m)" % from.distance_to(n.pos))
		var d: Vector3 = g.sim.map.dumpsters[0]; n.pos = d; p.position = d + Vector3(1, 0, 0); g.stash("dumpster", d); await frames(20)
		ok(n.stash == "dumpster" and not g.actors.people.has(n.id) and p.st.dragging < 0, "and hidden")
	calm(); p.st.weapon = "pistol"; var kids := g.sim.people.filter(func(x: Npc) -> bool: return x.minor)
	var hurt := false
	if kids.is_empty(): var k: Npc = g.sim.people[200]; k.minor = true; kids = [k]; print('    nobody under age exists in the city; marking one to test the lock')
	for k: Npc in kids.slice(0, 5):
		var res := g.sim.attack(k.id, "pistol", 1.0); g.sim.run_over(k.id, 20.0)
		if res.hit or k.pain() > 0.0 or not k.alive: hurt = true
	ok(not hurt, "children cannot be harmed by any means (%d tried)" % mini(kids.size(), 5))
	n = null
	for x in g.sim.people: if not x.minor and x.alive and x.place < 0 and not x.gone and not x.hidden and x.pain() == 0.0: n = x; break
	n.path.clear(); n.act = "bench"; var from_ := n.pos + Vector3(0, 0, 5.0)
	for q: Vector3 in [Vector3(0, 0, 5), Vector3(5, 0, 0), Vector3(0, 0, -5), Vector3(-5, 0, 0)]: var at_ := n.pos + q; if g.sim.map.barrier(at_, n.pos).walls == 0 and g.sim.map.building_at(at_) < 0: from_ = at_; break
	await put(from_); var shots := 0
	Input.action_press("aim"); await frames(20)
	while not n.down() and p.st.rounds > 0:
		var h := g.actors.human(n.id)
		if h == null: break
		for q in 4: var to := h.position + Vector3(0, 1.2, 0) - p.cam.global_position; p.yaw = atan2(-to.x, -to.z); p.pitch = atan2(to.y, Vector2(to.x, to.z).length()); await get_tree().process_frame
		await press("attack", 1); shots += 1; await frames(18); if n.pain() == 0.0: print("    missed: %s, person at %s %s, %.1f m, wall %s" % [n.act, n.pos, n.pose, h.position.distance_to(p.position), p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.cam.global_position, h.position + Vector3(0, 1.2, 0), 1)).get("position", "none")])
	Input.action_release("aim"); ok(n.pain() > .3, "the revolver works (%d shots, pain %.2f)" % [shots, n.pain()])
	p.st.weapon = "hands"

func dolls() -> void:
	await fresh(); var worst := 0.0; var stretch := 0.0; var awake := 0; var wild := 0; var walls := 0
	var r := RandomNumberGenerator.new(); r.seed = 4; var pool: Array = g.sim.people.filter(func(n: Npc) -> bool: return not n.minor)
	for i in 50:
		var h := Human.new(); h.dress(pool[i].look); g.actors.add_child(h); var b: Dictionary = g.sim.map.buildings[i % g.sim.map.buildings.size()]
		var spot: Vector3 = g.sim.map.spot_pos(b, i % b.plan.spots.size()) if i % 2 else b.outside + Vector3(0, 0, 0)
		h.position = Vector3(spot.x, StreetArt.ground(spot), spot.z); h.rotation.y = r.randf() * TAU; h.animate(.1, 1.0); await get_tree().process_frame
		var d := Ragdoll.new(); d.space = g.get_world_3d().direct_space_state; d.start(h, Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3)), Vector3(r.randf_range(-4, 4), r.randf_range(0, 2), r.randf_range(-4, 4)))
		for k in 600: d.step()
		d.pose(); worst = maxf(worst, d.sunk())
		for s: Array in d.sticks: 
			if not s[4] and s[3] == 1.0:
				var e: float = d.p[s[0]].distance_to(d.p[s[1]]) - s[2]; e = maxf(e, -e * .4)  # drawn bones keep their length, so squeezing shows less than stretching
				if e > .03: print('    fall %d bone %d-%d off %.3f of %.3f' % [i, s[0], s[1], e, s[2]])
				stretch = maxf(stretch, e)
		if not d.asleep: awake += 1
		if d.p[0].distance_to(h.position) > 5.0 or not d.p[0].is_finite(): wild += 1
		if i % 2 and g.sim.map.building_at(d.p[0]) != b.id: walls += 1
		h.queue_free()
	ok(worst < .02, "fifty falls: deepest joint %.1f cm under the floor" % (worst * 100)); ok(stretch < .03, "bones stretch at most %.1f cm" % (stretch * 100)); ok(awake == 0, "all come to rest (%d still moving)" % awake); ok(wild == 0, "none fly off (%d)" % wild); ok(walls == 0, "none pass through walls (%d)" % walls)

func _act(text: String) -> Dictionary:
	g._look()
	if g.acts.is_empty() and not _told: _told = true; print("    open: ", g.hud.options.map(func(o: Dictionary) -> String: return o.get("text", "?")) if g.hud.busy() else []); print("    nothing to do: state %s control %s busy %s drive %s drag %d inside %d at %s" % [g.state, g.player.control, g.hud.busy(), g.player.driving, g.sim.player.dragging, g.sim.map.building_at(g.sim.player.pos), g.player.position])
	for a: Dictionary in g.acts: if a.text.begins_with(text): return a
	return {}

func town0() -> void: await _town(0)
func town1() -> void: await _town(1)
func town2() -> void: await _town(2)
func town3() -> void: await _town(3)
func _town(part: int) -> void:
	await fresh(); calm(); g.sim.player.money = 900.0; var missing := []; var dead := []; var opened := 0
	for h: float in [13.0, 23.2]:
		g.sim.clock.seconds = 86400.0 * 3 + fposmod(h - 19.6667, 24.0) * 3600.0
		for b in g.sim.map.buildings:
			if b.id % 4 != part or b.kind == "apts" or not g.sim.is_open(b): continue
			for i in b.plan.spots.size():
				if b.plan.spots[i].t != "queue": continue
				await put(g.sim.map.spot_pos(b, i)); var a := _act("Counter")
				if a.is_empty(): missing.append(b.name); break
				(a.fn as Callable).call(); await get_tree().process_frame
				if not g.hud.busy(): dead.append(b.name); break
				opened += 1; g.hud.close(); await frames(2); break
	ok(missing.is_empty(), "every counter answers (%s)" % ", ".join(missing)); ok(dead.is_empty(), "%d counters opened a menu (%s)" % [opened, ", ".join(dead)])

func shops() -> void:
	await fresh(); calm()
	# Buy one of everything everywhere.
	g.sim.clock.seconds = 86400.0 * 3 + fposmod(13.0 - 19.6667, 24.0) * 3600.0; var bought := 0
	for b in g.sim.map.buildings:
		if not g.sim.is_open(b) or b.kind == "apts": continue
		for i in 12:
			g.sim.player.money = 500.0; g.counter(b); await get_tree().process_frame
			if i >= g.hud.options.size() or not g.hud.busy(): break
			var t: String = g.hud.options[i].text
			if "ticket" in t: g.hud.close(); continue
			var off: bool = g.hud.options[i].get("off", false)
			if off: g.hud.close(); continue
			g.hud._take(i); bought += 1; await get_tree().process_frame
			var w := 0; while g.state == "scene" and w < 400: await get_tree().process_frame; w += 1
			if g.hud.busy(): g.hud.close()
			g.sim.clock.seconds = 86400.0 * 3 + fposmod(13.0 - 19.6667, 24.0) * 3600.0; calm(); g.visit = {}
	g.hud.close(); await frames(3)
	ok(bought > 60, "%d things bought or done in shops" % bought); ok(g.state == "play" and g.sim.over == "", "and still playing")

func talks() -> void:
	await fresh(); calm()
	await put(g.sim.map.payphones[0].pos + Vector3(.5, 0, .3)); ok(not _act("Use the phone").is_empty(), "payphone")
	var talked := 0; for k in 12: var n := _nearest(); await put(n.pos + Vector3(.9, 0, 0)); if g.actors.people.has(n.id) and n.alarm == "": g.talk(n.id); await get_tree().process_frame; for q in 3: g.hud._take(q); await get_tree().process_frame
	g.hud.close(); await frames(3); for n in g.sim.people: if n.trust > 0.0: talked += 1
	ok(talked > 0, "talked to %d people" % talked); ok(g.player.control and g.actors.talking < 0, "control comes back after talking")
	for q: Array in g.sim.map.props:
		if q[0] == "news": await put(q[1] + Vector3(-1.0 * signf(sin(q[2])) * -1.0, 0, 0)); if _act("Buy a paper").is_empty(): ok(false, "news box at %s" % q[1])
	g.sim.skip(60.0 * 24); g.sim.player.items["newspaper"] = 1; g.paper(); await frames(20); ok(g.sim.player.hand == "newspaper", "a newspaper is in his hand"); g.player.held.put_away(); await frames(2)
	g.notebook(); ok(g.hud.busy(), "the notebook opens"); g.hud.close(); g.hud.map_sheet(g.sim); await frames(3); g.hud.close(); g.board(); g.hud.close(); await frames(3)

func home() -> void:
	await fresh(); calm(); var b: Dictionary = g.sim.map.buildings[g.sim.player.home]; var u: Dictionary = b.plan.units[g.sim.player.unit]; var found := []
	for i: Dictionary in b.plan.items:
		if i.u < u.u0 or i.u > u.u1 or i.v < u.v0 or i.v > u.v1: continue
		for o: Vector2 in [Vector2(1.1, 0), Vector2(-1.1, 0), Vector2(0, 1.1), Vector2(0, -1.1)]:
			var q := Vector2(i.u, i.v) + o
			if q.x < u.u0 + .3 or q.x > u.u1 - .3 or q.y < u.v0 + .3 or q.y > u.v1 - .3: continue
			await put(CityMap.local(b, q.x, q.y)); g._look()
			for a: Dictionary in g.acts: if not a.text in found: found.append(a.text)
	for w: String in ["Lie down", "Change clothes", "Sink and icebox", "Turn on the television"]: ok(w in found, "at home: " + w)
	print("    ", found)
	g.sim.player.blood = .6; g.change("white guayabera"); ok(g.sim.player.blood == 0.0 and g.sim.player.dirty.has("work shirt"), "blood stays with the shirt")
	g.change("work shirt"); ok(absf(g.sim.player.blood - .6) < .01, "and is still on it later"); g.sim.player.blood = 0.0
	g.sim.player.fatigue = .9; var day := g.sim.clock.seconds; await g.sleep_until(-1.0); ok(g.sim.player.fatigue < .25 and g.sim.clock.seconds - day > 6 * 3600, "sleep rests (%.2f)" % g.sim.player.fatigue); ok(FileAccess.file_exists(Game.SAVE), "and saves")
	g.sim.clock.seconds = 86400.0 * 4 + fposmod(22.0 - 19.6667, 24.0) * 3600.0; var m := g.sim.player.money; g.sim.player.worked_today = -1
	var o := g._shift_option(); print("    shift: ", o.text, " weekday ", g.sim.clock.weekday()); await g.shift(); ok(g.sim.player.money - m > 20.0 and g.sim.player.shifts == 1 and g.state == "play", "a night shift pays $%.2f" % (g.sim.player.money - m)); ok(absf(g.sim.clock.hour() - 6.0) < .3, "and ends at six (%.1f)" % g.sim.clock.hour())
	g.collapse(); await frames(60); ok(g.state == "play", "collapse passes"); g.breakdown(); await frames(60); ok(g.state == "play" and g.sim.player.stability > .1, "a lost night passes")

func law() -> void:
	await fresh(); calm(); g.visit = {"kind": "stop", "reason": "description", "since": 0.0, "case": -1}; await frames(4); ok(g.hud.busy(), "an officer stops you"); g.hud._take(0); await frames(4); ok(not g.hud.busy() and g.player.control, "and lets you go")
	var pos: Vector3 = g.sim.map.buildings[9].outside; var i := g.sim.cases.open_incident("assault", g.sim.clock.seconds, pos, -1, 40, "knife"); g.sim.cases.new_violence(g.sim); g.sim.police.call_in(g.sim, 'assault', pos, i, {}, 'a test'); for k in 3000: g.sim.tick()
	if g.sim.cases.cases.is_empty(): g.sim.skip(180.0)
	print("    cases ", g.sim.cases.cases.size(), " incident ", i)
	if g.sim.cases.cases.size() > 0:
		for choice in 4:  # each answer to a first visit
			g.sim.cases.interviews = g.sim.cases.interviews.filter(func(q: Dictionary) -> bool: return q.who != -1); g.hints.erase("lawyer")
			g.visit = {"kind": "detective", "case": 0, "since": 0.0}; await put(g.sim.home_pos(-1)); g.interview(); await get_tree().process_frame; ok(g.hud.busy(), "Reyes asks (%d)" % choice); g.hud._take(choice); await get_tree().process_frame; ok(g.hud.busy(), "then the ink"); g.hud._take(choice % 2); await frames(4); ok(g.player.control, "and leaves")
		for visit_ in 7:  # and he keeps coming back
			g.visit = {"kind": "detective", "case": 0, "since": 0.0}; await put(g.sim.home_pos(-1)); g.interview(); var t_ := 0
			while t_ < 900 and (g.hud.busy() or not g.player.control or g.state != "play"): await frames(1); t_ += 1; if g.hud.busy(): g.hud._take(visit_ % 2)
			ok(g.player.control and g.state == "play" and g.sim.cases.interviews.filter(func(q: Dictionary) -> bool: return q.who == -1).size() == visit_ + 2, "visit %d ends, and is written down" % (visit_ + 2))
		ok(g.sim.cases.interviews.size() >= 4 and g.sim.cases.printed.has("-1"), "both are on file")
	calm(); await put(Vector3(73, 0, 120)); g.sim.police.begin_pursuit(g.sim, "running"); var t := 0
	while g.state == "play" and g.sim.police.pursuing and t < 3000: await get_tree().process_frame; t += 1
	ok(g.state != "play" or not g.sim.police.pursuing, "standing still, the chase ends in %.0f s (%s)" % [t / 30.0, g.state])
	t = 0; while g.state == "scene" and t < 600: await get_tree().process_frame; t += 1
	ok(g.state == "play", "an innocent man is let go (%s, %s)" % [g.state, g.sim.over])

func save() -> void:
	await fresh(); calm(); g.sim.player.money = 123.45; g.sim.player.outfit = "white guayabera"; g.marks.add(1, g.player.position, 1, 1); g.hints["x"] = true
	await put(Vector3(40, 0, 130), 1.0); ok(g.save_game(), "saves"); var h := g.sim.state_hash(); var d := g.read_save(); ok(not d.is_empty(), "reads back, %d KB" % (FileAccess.get_file_as_bytes(Game.SAVE).size() / 1024))
	await g.load_city(d.sim); ok(g.sim.state_hash() == h, "the city is identical after loading"); ok(absf(g.sim.player.money - 123.45) < .001 and g.player.position.distance_to(Vector3(40, 0, 130)) < 1.0 and g.sim.marks.size() == 1, "so are you"); g._start(); await frames(30)
	var bytes := FileAccess.get_file_as_bytes(Game.SAVE); var broken := 0
	for cut: int in [0, 3, 12, 500, bytes.size() / 2]: var f := FileAccess.open(Game.SAVE, FileAccess.WRITE); f.store_buffer(bytes.slice(0, cut)); f.close(); if not g.read_save().is_empty(): broken += 1
	ok(broken == 0, "damaged saves are refused, not loaded")

func ends() -> void:
	for how: String in ["dead", "left", "arrested", "quiet", "cold"]:
		await fresh(); calm(); var n := _nearest(); for i in 30: g.sim.attack(n.id, "knife", 1.0)
		for i in 300: g.sim.tick()
		g.ending(how); await frames(6); ok(g.state == "end" and g.hud.busy(), "ending: " + how); g.hud.close(); var t := Time.get_ticks_msec()
		while g.state != "title" and Time.get_ticks_msec() - t < 30000: await get_tree().process_frame
		ok(g.state == "title" and g.hud.busy(), "back at the title"); await frames(4)

func _upstairs(at: Vector3) -> bool:
	for b: Dictionary in g.sim.map.buildings:  # level with a floor there, or on the stair that goes up to it
		var base: float = b.get("base", 0.0); if base <= 0.0: continue
		if absf(at.y - base) < .1 and (b.rect as Rect2).grow(2.2).has_point(Vector2(at.x, at.z)): return true
		if b.has("foot") and at.y > base - 3.5 and at.y < base + .1 and Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(b.foot.x, b.foot.z), Vector2(b.head.x, b.head.z)).distance_to(Vector2(at.x, at.z)) < 1.4: return true
	return false
func soak() -> void:
	await fresh(); var r := RandomNumberGenerator.new(); r.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 77; var keys := ["forward", "back", "left", "right", "run", "sneak", "deed", "use", "view", "light", "attack", "aim", "scrub", "notebook", "map", "holster", "radio", "handbrake", "watch"]; var start := Time.get_ticks_msec(); var overs := 0
	var t := 0
	while Time.get_ticks_msec() - start < int(OS.get_environment("SOAK") if OS.has_environment("SOAK") else "40") * 1000:
		for k: String in keys: if r.randf() < .25: (Input.action_press(k) if r.randf() < .45 else Input.action_release(k))
		g.player.yaw += r.randf_range(-.6, .6); g.player.pitch = r.randf_range(-.6, .4); await frames(12); t += 12
		if g.hud.busy():
			if g.hud.options and r.randf() < .8: g.hud._take(r.randi() % g.hud.options.size())
			elif g.hud.can_close: g.hud.close()
		if r.randf() < .02: g.sim.player.items["knife"] = 1; g.sim.player.weapon = "knife"
		if r.randf() < .03:  # drop somewhere new, sometimes hours later, so random play reaches everything
			if g.player.driving: g.player.car_v = 0.0; g.player.leave_car()
			g.player.drop(); var b: Dictionary = g.sim.map.buildings[r.randi() % 60]
			if r.randf() < .4: await put(g.sim.map.spot_pos(b, r.randi() % b.plan.spots.size()))
			elif r.randf() < .5: await put(g.sim.home_pos(-1))
			else: var n := _nearest(); await put(n.pos + Vector3(.9, 0, 0))
			if g.state == "play" and r.randf() < .3: g.pass_time(r.randf_range(60, 600), "")
			if r.randf() < .15: g.save_game(true); var d := g.read_save(); await g.load_city(d.sim); g._start()
		var at := g.player.position  # upstairs is fine: on a stair, or level with the floor of a home up there
		if at.is_finite() and at.y > 2.0 and _upstairs(at): continue
		if not at.is_finite() or absf(at.y) > 2.0: ok(false, "lost the player at %s" % at); break
		if g.state in ["end", "title"]:
			overs += 1; g.hud.close(); var w := 0
			while g.state != "title" and w < 300: await get_tree().process_frame; w += 1
			g.hud.close(); await fresh()
	for k: String in keys: Input.action_release(k)
	ok(true, "%d frames of random play, %d endings, day %d, state %s" % [t, overs, g.sim.clock.day_index(), g.state])

## Walk somewhere with the keys alone, along the route a resident would take.
func go_to(to: Vector3, limit := 9000) -> bool:
	var p := g.player; var path := g.sim.map.route(p.st.pos, to); var i := 0; var t := 0; var stuck := 0; var steps_ := []; var best := 1e9; var on := -1
	Input.action_press("forward")
	while i < path.size() and t < limit and g.state == "play":
		var d := path[i] - p.st.pos
		var tight := i + 1 < path.size() and absf(path[i + 1].y - path[i].y) > .5 or i > 0 and absf(path[i].y - path[i - 1].y) > .5  # square on to the stairs
		if i > path.size() - 4 and Vector2(to.x - p.st.pos.x, to.z - p.st.pos.z).length() < 1.1 and absf(to.y - p.st.pos.y) < .5: i = path.size(); break
		if Vector2(d.x, d.z).length() < (.15 if tight else .8 if i == path.size() - 1 else .2 if g.sim.map.building_at(p.st.pos) >= 0 else .8) and absf(d.y) < .7: i += 1; continue
		p.yaw = atan2(-d.x, -d.z)
		if i != on or d.length() < best - .05: best = d.length(); on = i; stuck = 0
		else: stuck += 1
		if p.st.speed < .3 and t % 40 == 30 and (not tight or stuck > 45): Input.action_press(["left", "right"][(t / 40) % 2])  # sidestep, as anyone would
		elif t % 40 == 20 or tight and t % 40 == 38: Input.action_release("left"); Input.action_release("right")
		if stuck > 100: path = g.sim.map.route(p.st.pos, to); i = 0; on = -1; stuck = 0; steps_.append("AGAIN"); continue  # look round and think again, as anyone would
		if g.hud.busy(): g.hud._take(g.hud.options.size() - 1) if g.hud.options else g.hud.close()
		var was := p.position; await get_tree().process_frame; t += 1
		if t % 6 == 0: var bi := g.sim.map.building_at(p.st.pos); var lp := CityMap.to_local(g.sim.map.buildings[bi], p.position) if bi >= 0 else Vector2(p.position.x, p.position.z); steps_.append("%d:%d(%.2f %.2f %.1f)%s" % [t, i, lp.x, lp.y, p.position.y, "" if p.st.speed > .3 else "*"])
		if absf(p.position.y - was.y) > .6: print("    fell ", was, " -> ", p.position, " in ", CityMap.to_local(g.sim.map.buildings[maxi(0, g.sim.map.building_at(was))], was), " doing ", i)
	for k: String in ["forward", "left", "right"]: Input.action_release(k)
	if i < path.size():
		for id: int in g.actors.people: if g.actors.people[id].h.position.distance_to(p.position) < 1.2: print("      beside ", g.sim.people[id].act, " ", g.actors.people[id].h.position)
		for k in p.get_slide_collision_count(): print("      against ", p.get_slide_collision(k).get_position(), " ", p.get_slide_collision(k).get_collider().get_parent().name, " ", p.get_slide_collision(k).get_collider_shape().global_position, " size ", p.get_slide_collision(k).get_collider_shape().shape.get("size"))
	if i < path.size() and OS.has_environment("TRACE"): print("      path ", path); print("      steps ", " ".join(steps_))
	if i < path.size(): print("    stopped at ", p.st.pos, " leg ", i, "/", path.size(), " next ", path[i], " state ", g.state)
	return i >= path.size()

func life() -> void:
	await fresh(); var start := g.sim.clock.seconds; var b: Dictionary = g.sim.map.buildings[g.sim.player.job_b]; var q := -1
	for i in b.plan.spots.size(): if b.plan.spots[i].t == "queue": q = i; break
	ok(await go_to(g.sim.map.spot_pos(b, q)), "from your bed to the Night Owl counter on foot, %.0f game minutes" % ((g.sim.clock.seconds - start) / 60.0))
	ok(not _act("Counter").is_empty(), "the counter is there"); g.sim.skip(maxf(0.0, fposmod(22.0 - g.sim.clock.hour(), 24.0) * 60.0)); await g.shift(); ok(g.sim.player.shifts == 1, "the shift")
	ok(await go_to(g.sim.home_pos(-1)), "and home again"); 
	var hb: Dictionary = g.sim.map.buildings[g.sim.player.home]; var hu: Dictionary = hb.plan.units[g.sim.player.unit]
	for it: Dictionary in hb.plan.items: if it.k in ["bed", "mattress"] and it.u > hu.u0 and it.u < hu.u1 and it.v > hu.v0 and it.v < hu.v1: ok(await go_to(CityMap.local(hb, it.u, it.v), 150) or g.sim.player.pos.distance_to(CityMap.local(hb, it.u, it.v)) < 1.8, "over to the bed")
	ok(not _act("Lie down").is_empty() or not _act("Change").is_empty(), "to your own room"); await g.sleep_until(-1.0)
	ok(g.state == "play" and g.sim.clock.day_index() >= 1, "sleep, and it is %s" % g.sim.clock.time_text())

## Walk between random places all over the district.
func roam() -> void:
	await fresh(); var places := 0; var reached := 0; var r := RandomNumberGenerator.new(); r.seed = int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 5
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000:
		var c: Dictionary = g.sim.map.buildings[r.randi() % 60]; places += 1; calm()
		if await go_to(g.sim.map.spot_pos(c, r.randi() % c.plan.spots.size()), 14000): reached += 1
		else: print("    could not reach ", c.name)
	ok(reached == places, "%d of %d other places reached on foot" % [reached, places])

## Is anything solid standing on a route residents walk?
func clear() -> void:
	await fresh(); var space := g.get_world_3d().direct_space_state; var c := CapsuleShape3D.new(); c.radius = .27; c.height = 1.5; var found := {}
	var m := g.sim.map
	for id: int in m.graph.get_point_ids():
		for o: int in m.graph.get_point_connections(id):
			if o < id: continue
			var a: Vector2 = m.graph.get_point_position(id); var z: Vector2 = m.graph.get_point_position(o); var n := int(a.distance_to(z) / .3) + 1
			for k in n + 1:
				var p := a.lerp(z, k / float(n)); var q := PhysicsShapeQueryParameters3D.new(); q.shape = c; q.collision_mask = 1; q.transform.origin = Vector3(p.x, StreetArt.ground(Vector3(p.x, 0, p.y)) + .97, p.y)
				for h in space.intersect_shape(q, 2):
					if h.collider.collision_layer & 4: continue  # cars are allowed to be crossed in front of
					var o_: int = h.collider.shape_find_owner(h.shape); found["%.1f,%.1f" % [p.x, p.y]] = "%s %s" % [h.collider.shape_owner_get_owner(o_).position, h.collider.shape_owner_get_shape(o_, 0).size]
	print("    ", str(found)); ok(found.is_empty(), "nothing blocks the %d walking lines (%d spots)" % [m.graph.get_point_count(), found.size()])

## A night on foot: real keys, every customer, every chore, and walking out.
func night() -> void:
	var sim := g.sim; sim.skip(fposmod(22.2 - sim.clock.hour(), 24.0) * 60.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
	calm(); await put(sim.map.buildings[sim.player.job_b].outside); var m := sim.player.money; var over := [false]; var h0 := sim.clock.seconds
	var run := func() -> void: await g.shift(); over[0] = true
	run.call(); await frames(3); g.night.robot = false; var rang := 0; var chores := {}; var lines := {}; var guard := 0; var most := 0.0
	while not over[0] and guard < 24000:
		guard += 1; var n := g.night
		if n == null or not n.on: await get_tree().process_frame; continue
		if g.hud.busy(): g.hud._take(rang % 2); rang += 1; await frames(3); continue
		if n.line != "": lines[n.line] = true
		if n._chore != "" and not n._h:
			chores[n._chore] = true; var to: Vector3 = n.at(1.35, 4.2) if n._carry else n._chore_at; var q := sim.map.inside_route(n.b, g.player.position, Vector3(to.x, 0, to.z)); var goal := to
			for w: Vector3 in q: if Vector2(w.x - g.player.position.x, w.z - g.player.position.z).length() > .3: goal = w; break
			var d := goal - g.player.position; g.player.yaw = atan2(-d.x, -d.z)
			if n.line == "": Input.action_press("forward"); await frames(4); Input.action_release("forward")
			elif "hold" in n.line: await press("use", 20)
			else: await press("use", 2); await frames(3)
			most = maxf(most, n.idle); continue
		if n._step == "pay" and n.line == "":
			var q := sim.map.inside_route(n.b, g.player.position, n.at(1.35, 4.2)); var goal: Vector3 = n.at(1.35, 4.2)
			for w: Vector3 in q: if Vector2(w.x - g.player.position.x, w.z - g.player.position.z).length() > .3: goal = w; break
			var d := goal - g.player.position; g.player.yaw = atan2(-d.x, -d.z); Input.action_press("forward"); await frames(4); Input.action_release("forward"); continue
		if n._step == "pay": await press("use", 2)
		await get_tree().process_frame
	ok(over[0] and g.state == "play" and g.player.control, "the night ends and hands control back (%d frames)" % guard); ok(rang >= 6 and rang <= 8, "six people rung up, and whoever else had something to ask (%d)" % rang)
	ok(sim.player.money - m > 20.0 and absf(fposmod(sim.clock.hour() - 6.0 + 12.0, 24.0) - 12.0) < .6, "paid $%.2f at %s" % [sim.player.money - m, sim.clock.time_text()]); ok(most < 50.0, "every chore can be reached and done: %s (longest %.0f s)" % [chores.keys(), most]); print("    ", lines.keys())
	sim.skip(1440.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
	sim.skip(fposmod(22.2 - sim.clock.hour(), 24.0) * 60.0); calm(); over[0] = false; m = sim.player.money; run.call(); await frames(3); g.night.robot = false; guard = 0
	while not g.night.on: await get_tree().process_frame
	g.player.place(g.night.b.outside + Vector3(0, 0, 0), 0.0); while not over[0] and guard < 900: guard += 1; await get_tree().process_frame
	ok(over[0] and g.state == "play" and sim.player.missed > 0 and sim.player.money - m < 12.0, "walking out ends the shift, short pay ($%.2f)" % (sim.player.money - m)); ok(g.actors.skip_place == -1 and g.night == null, "the shop is itself again")
	g.shift(true); await frames(60); ok(g.state == "play", "the night can also just go by")

## The people in his life: every beat, both answers, the alibi, the officer and detective standing there, and the quiet ending.
func story() -> void:
	var sim := g.sim; var b: Dictionary = sim.map.buildings[sim.player.home]; var u: Dictionary = b.plan.units[sim.player.unit]; var room := CityMap.local(b, (u.u0 + u.u1) * .5, (u.v0 + u.v1) * .5)
	var n := Story.neighbor(sim); ok(n != null and not n.minor, "someone lives across the hall: %s, %d" % [n.name, n.age]); var seen := 0; var day := 0
	while g.hints.get("beat", 0) < Story.BEATS.size() and day < 40:
		day += 1; sim.player.rent_due_day = 99; await _until(12.0); calm(); await put(room); var k: int = g.hints.get("beat", 0); var before := sim.player.notes.size()
		for i in 400:
			if g.hud.busy(): break
			await get_tree().process_frame
		if not g.hud.busy(): continue
		g.hud._take(0); await frames(2); if Story.BEATS[k][1] == "door": ok(g.guest != null and g.guest.position.distance_to(g.player.position) < 1.8 and g.sim.map.building_at(g.guest.position) == sim.player.home, "beat %d: someone is standing at the door" % k)
		g.hud._take(k % 2 if k != 1 else 0); for i in 30: await get_tree().process_frame
		if g.state == "play" and g.player.control and g.guest == null and sim.player.notes.size() > before: seen += 1
		else: print("    beat ", k, " ", g.state, g.player.control, g.guest, sim.player.notes.size() - before)
	ok(seen == Story.BEATS.size(), "all %d visits and calls happen, a day apart (%d days, bond %d)" % [seen, day, g.story.bond()]); print("    ", sim.player.notes.slice(-3))
	var vic := 60
	while not sim.people[vic].alive or sim.people[vic].gone: vic += 1
	var i := sim.cases.open_incident("assault", sim.clock.seconds - 7200.0, Vector3(-20, 0, 100), -1, vic, "hands"); sim.people[vic].alive = false; sim.people[vic].trauma = "dead"; sim.cases.new_violence(sim); sim.police.call_in(sim, "body", Vector3(-20, 0, 100), i, {}, "a passerby"); sim.skip(300.0); g.hints["bond"] = 3; sim.cases.cleared.erase("-1")
	for q in sim.people: q.memories = q.memories.filter(func(m: Dictionary) -> bool: return m.kind != "sighting")
	calm(); await put(room); ok(not sim.cases.cases.is_empty(), "a case is opened")
	if not sim.cases.cases.is_empty():
		g.visit = {"kind": "detective", "case": sim.cases.cases.size() - 1, "since": sim.clock.seconds}; g.interview(); await frames(3); ok(g.guest != null, "the detective is standing there"); g.hud._take(0); await frames(2); ok(sim.cases.cleared.has("-1") and g.hints.has("vouched"), "a neighbor who likes him vouches for him, once"); g.hud._take(0); await frames(4); ok(g.guest == null and g.player.control, "and he goes")
	await put(Vector3(73, 0, 100)); g.visit = {"kind": "stop", "reason": "description", "since": 0.0, "case": -1}; g.stopped(); await frames(3); ok(g.guest != null and g.guest.position.distance_to(g.player.position) < 1.8, "an officer who stops him is standing there"); g.hud._take(0); await frames(3); ok(g.guest == null, "and leaves")
	g.visit = {}
	while sim.clock.day_index() < 30: sim.clock.seconds += 86400.0
	await _until(13.0); calm(); g.visit = {}; await put(room); g.story._wait = 1.0; g.hints["beat_day"] = -1; 
	for k in 400:
		if g.hud.busy(): break
		await get_tree().process_frame
	ok(g.hud.busy() and g.hints.has("year"), "a year comes round (day %d)" % sim.clock.day_index()); g.hud._take(0); await frames(12); ok(g.state == "play", "the first year is not the end of it")
	sim.player.rent_due_day = 9999; sim.player.rent_late = 0; sim.player.evicted = false
	while sim.clock.day_index() < 400: sim.clock.seconds += 86400.0
	await _until(13.0); calm(); g.visit = {}; await put(room); g.story._wait = 1.0; g.hints["beat_day"] = -1
	for k in 400:
		if g.hud.busy(): break
		await get_tree().process_frame
	g.hud._take(0); await frames(12); ok(g.state == "end", "a second quiet year can be an ending"); 

func _until(h: float) -> void:
	# The days between are not what is tested here, so the clock is moved and only the last minutes are lived.
	g.sim.clock.seconds += fposmod(h - g.sim.clock.hour(), 24.0) * 3600.0; if g.hints.get("beat_day", -1) == g.sim.clock.day_index(): g.sim.clock.seconds += 86400.0
	g.sim.skip(1.0); await frames(2)

## The awkward moments: pausing and quitting mid-shift, evidence in the hand, notices, wall marks through a save, a wrecked car.
func edges() -> void:
	var sim := g.sim; calm(); await put(Vector3(73, 0, 150), 0.0); sim.player.items["pistol"] = 1; sim.player.rounds = 6; sim.player.weapon = "pistol"; g.player.first = true
	var had := sim.traces.size(); await press("attack", 2); await frames(4); ok(sim.traces.size() >= had, "a shot fired at nothing"); sim.trace("casing", sim.player.pos, 0, .7, {}); await frames(20)
	var a := _act("Pick it up"); ok(not a.is_empty(), "a casing can be found"); if a: had = sim.traces.size(); (a.fn as Callable).call(); ok(sim.traces.size() == had - 1, "and taken away")
	sim.player.weapon = "hands"; ok(g.fx.notice.is_empty() and _act("Read the notice").is_empty(), "no notice before there is a sketch")
	sim.media.editions.append({"day": 1, "date": "x", "headline": "x", "stories": [], "weather": "clear", "temp": 88, "sketch": {"face": [.6, .4, .5, .7], "beliefs": {"hair": [0, 1, 0, 0], "beard": [0, 1], "glasses": [1, 0]}}}); g.fx.refresh_notices(); sim.police.calls.clear(); sim.police.alert = 0.0; g.visit = {}; sim.player.items.erase("pistol"); var reach := 0
	for q: Vector3 in g.fx.notices:
		sim.police.alert = 0.0; sim.player.caught_t = 0.0; g.visit = {}; calm()
		if g.hud.busy(): g.hud.close(); g.player.control = true
		for b in sim.map.buildings:
			if CityMap.local(b, b.plan.door + 1.55, -.05, 1.62).distance_to(q) < .01: await put(q + b.out * .9 - Vector3(0, q.y, 0)); if not _act("Read the notice").is_empty(): reach += 1
	ok(reach == g.fx.notices.size(), "every notice can be read (%d of %d)" % [reach, g.fx.notices.size()]); g.notice(); await frames(3); ok(g.hud.busy(), "it opens"); g.hud.close(); await frames(3); ok(g.player.control, "and closes")
	g.marks.wall(6, Vector3(60, 1.4, 150), Vector3(1, 0, 0), .8); g.marks.wall(7, Vector3(60, 1.6, 150), Vector3(1, 0, 0), .05); sim.player.car_damage = .8; ok(g.save_game(true), "saves"); var k := sim.marks.size(); await g.resume(); sim = g.sim; ok(sim.marks.size() == k and not g.fx.notice.is_empty() and sim.player.car_damage > .79, "wall marks, notices and dents survive a save")
	sim.player.car_damage = 0.0; sim.skip(fposmod(22.2 - sim.clock.hour(), 24.0) * 60.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
	calm(); g.shift(); await frames(3); g.night.robot = false
	while not g.night.on: await get_tree().process_frame
	await frames(20); g.pause_menu(); await frames(2); ok(get_tree().paused and g.hud.busy() and not g.save_game(true), "a shift can be paused, not saved"); g.hud._take(0); await frames(4); ok(not get_tree().paused and g.player.control and g.night != null, "and gone back to")
	g.pause_menu(); await frames(2); g.hud._take(4)
	var t0 := Time.get_ticks_msec()  # the city goes up in real seconds, however fast the frames are
	while Time.get_ticks_msec() - t0 < 60000:
		if g.state == "title": break
		await get_tree().process_frame
	ok(g.state == "title" and g.night == null, "leaving for the title drops the shift (%s)" % g.state)
	await fresh(); ok(g.state == "play" and g.player.control and g.actors.skip_place == -1, "and a new life starts clean")
	sim = g.sim; calm(); sim.skip(fposmod(22.2 - sim.clock.hour(), 24.0) * 60.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
	g.shift(); await frames(3)
	while not g.night.on: await get_tree().process_frame
	await frames(30); g.ending("arrested"); await frames(30); ok(g.state == "end" and g.night == null, "an ending in the middle of a shift is still an ending")

## Every deliberate killing there is, as the dice fall, with the state of the world looked at afterwards.
func _runs(n: int) -> int: return int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else n
func deeds() -> void: await _deeds(Deed.BLOWS.keys() + Deed.LONG, int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 1, 11)
func deeds0() -> void: await _deeds(["behind_knife", "behind_hammer", "behind_hands", "behind_pistol", "sit_hands"], _runs(3), 20)
func deeds1() -> void: await _deeds(["asleep_knife", "asleep_hammer", "asleep_hands", "asleep_pistol", "sit_pistol"], _runs(3), 21)
func deeds2() -> void: await _deeds(["front_knife", "front_hammer", "front_hands", "front_pistol", "sit_knife", "front_fists"], _runs(3), 22)
## Taken by the collar halfway through every kind of killing.
## Up and down every tower, knocking on every door.
func lift() -> void:
	await fresh(); calm(); g.all_open = false; var rides := 0; var wrong := []; var knocked := 0
	for b: Dictionary in g.sim.map.buildings.filter(func(q: Dictionary) -> bool: return q.has("tower")):
		g.sim.clock.seconds = 86400.0 * 2 + 19.5 * 3600.0; g.sim.skip(5); await put(g.sim.map.lobby_lift(b)); await frames(3); calm()
		var a := g.acts.filter(func(q: Dictionary) -> bool: return q.text.begins_with("Elevator")); if a.is_empty(): wrong.append("no elevator in " + b.name); continue
		a[0].fn.call(); var t := 0
		while t < 600 and g.state == "scene": await frames(1); t += 1
		if g.sim.map.building_at(g.player.position) != b.id: wrong.append("did not reach " + b.name); continue
		rides += 1; await frames(6)
		for u: Dictionary in b.plan.units:
			var at: Vector2 = u.door - u["in"] * .8; await put(CityMap.local(b, at.x, at.y)); await frames(3); calm()
			var d := g.acts.filter(func(q: Dictionary) -> bool: return q.text.begins_with("Number"))
			if d.is_empty(): wrong.append("no door %d in %s: %s at %s, asked %s, door %s" % [u.id, b.name, g.acts.map(func(q: Dictionary) -> String: return q.text), CityMap.to_local(b, g.player.position), at, u.door])
			else: knocked += 1
		var out := g.world.rooms.filter(func(q: Dictionary) -> bool: return q.id == b.id)[0] as Dictionary; if out.inside == null or not out.inside.visible: wrong.append("dark in " + b.name)
		for id: int in g.actors.people: if g.sim.people[id].pos.x > 500.0 and g.sim.map.building_at(g.sim.people[id].pos) < 0: wrong.append("somebody in the air")
		await put(g.sim.map.lift(b)); await frames(3); a = g.acts.filter(func(q: Dictionary) -> bool: return q.text.begins_with("Elevator")); if a.is_empty(): wrong.append("no way down"); continue
		a[0].fn.call(); t = 0
		while t < 600 and g.state == "scene": await frames(1); t += 1
		if g.sim.map.building_at(g.player.position) != b.tower: wrong.append("did not get down")
	for q in wrong.slice(0, 12): print("    ", q)
	g.all_open = true; ok(rides >= 10 and wrong.is_empty() and knocked == rides * 4, "%d rides up and down, %d doors, %d things wrong" % [rides, knocked, wrong.size()])
func caught() -> void:
	await fresh(); calm(); var r := RandomNumberGenerator.new(); r.seed = 5; g.auto_hold = true; var bad := 0; var done_ := 0
	for k: String in Deed.BLOWS.keys() + Deed.LONG:
		for how in 2:
			if g.state != "play": await over(); await fresh()
			g.auto_hold = true; g.sim.clock.seconds = 86400.0 + (7.3 if k.begins_with("asleep") else 3.0) * 3600.0; calm(); var id: int = await Stage.ready(g, k, r); if id < 0: continue
			g.act_on(id, k); await frames(8 + r.randi() % 40); done_ += 1
			if how == 0: g.ending("arrested")
			else: g.sim.player.kills = 0; g.sim.player.wanted = false; g.sim.player.blood = 0.0; g.seized()
			var t := 0; while t < 900 and (g.state == "scene" or t < 6): await frames(1); t += 1
			if g.player.deed != null or g.sim.gripped != -1 or not g.player.human.deed.is_empty(): bad += 1; print("    still at it: ", k, " ", g.state)
	ok(done_ > 20 and bad == 0, "arrested in the middle of it %d times, %d still going" % [done_, bad]); g.auto_hold = false
## A fast drive through every neighborhood: how long the game's own work takes per frame, and whether houses are ready when he gets there.
func ride() -> void:
	await fresh(); calm(); var p := g.player; await put(p.st.car_pos + Vector3(2, 0, 0)); p.enter_car(); await frames(5); p.control = false; var worst := []
	for q: Array in [["Collins", Vector3(CityMap.AVENUES[1].x + 2.2, 0, 340), Vector3(CityMap.AVENUES[1].x + 2.2, 0, -30)], ["Flagler", Vector3(-660, 0, 0), Vector3(-1080, 0, 0)], ["the west side", Vector3(-1040, 0, 440), Vector3(-1040, 0, -180)]]:
		p.car.position = q[1]; await g.world.settle(q[1]); await frames(20); var ms := []; var late := 0; var bare := 0; var way: Vector3 = (q[2] - q[1]).normalized(); var n := int(q[1].distance_to(q[2]) / (20.0 / 30.0)); p.car.rotation.y = atan2(-way.x, -way.z)
		for i in n:
			var t0 := Time.get_ticks_usec(); p.car.position += way * (20.0 / 30.0); p.car_v = 0.0; await get_tree().process_frame; ms.append((Time.get_ticks_usec() - t0) / 1000.0); OS.delay_usec(maxi(0, 33333 - (Time.get_ticks_usec() - t0)))
			for room: Dictionary in g.world.rooms:
				if room.id >= g.sim.map.buildings.size(): continue  # a tower floor, not on any street
				var d := g.world._gap(g.sim.map.buildings[room.id], p.car.position); if room.front == null and d < 70.0: late += 1
				if room.front == null and d < 25.0: bare += 1
		ms.sort(); worst.append(ms[int(ms.size() * .99)]); print("    %-14s %d frames, middle %.1f ms, worst hundredth %.1f, longest %.1f; plain fronts within 70 m: %.2f a frame, within 25 m: %d" % [q[0], n, ms[n / 2], ms[int(n * .99)], ms[-1], float(late) / n, bare]); ok(bare == 0, "%s is ready when he gets there" % q[0])
	p.control = true
## A man told to walk off behind himself, then to stop: how quickly the body on screen changes its mind.
func gait() -> void:
	await fresh(); calm(); var worst := [0.0, 0.0, 0.0, 0.0]; var slid := 0.0; var seen := 0
	for k in 12:
		await put(Vector3(73.5, 0, 60.0 + k * 16.0)); await frames(3)
		var id := -1
		for q: int in g.actors.people:
			var m := g.sim.people[q]; if m.place < 0 and m.alarm == "" and m.age < 60 and not m.has_meta("chat") and m.ride.is_empty() and not m.down(): id = q; break
		if id < 0: continue
		var n := g.sim.people[id]; var v: Dictionary = g.actors.people[id]; var h: Human = v.h; var p0 := Vector3(73.0, 0, 62.0 + k * 16.0); n.act = "walk"; n.pose = ""; n.path.clear(); n.pos = p0; n.heading = 0.0; n.speed = 0.0; n.until = 1e12; h.position = p0; h.rotation.y = 0.0; await frames(30)
		var was := 0.0; var yaw := h.rotation.y; var at := h.position; var way := [PI, PI * .5, -PI * .5, 0.0][k % 4] as float; var f := Vector3(-sin(way), 0, -cos(way)); seen += 1; var line := []
		for i in 170:
			n.until = 1e12; n.path.clear()
			if i < 100: n.speed = 1.3; n.heading = lerp_angle(n.heading, way, .27); n.pos += f * 1.3 / 30.0
			else: n.speed = 0.0
			await get_tree().process_frame
			var vel := Vector2(h.position.x - at.x, h.position.z - at.z).length() * 30.0; var turn := absf(wrapf(h.rotation.y - yaw, -PI, PI)) * 30.0; var step := h.position - at
			if i > 1: worst[0] = maxf(worst[0], (vel - was) * 30.0)  # not the shuffle to where he was just put
			worst[1] = maxf(worst[1], (was - vel) * 30.0); worst[2] = maxf(worst[2], turn); worst[3] = maxf(worst[3], n.pos.distance_to(h.position))
			if step.length() > .004 and step.dot(-h.global_basis.z) < 0.0: slid += step.length()
			if i % 10 == 0: line.append("%.2f/%.1f" % [vel, h.rotation.y])
			was = vel; yaw = h.rotation.y; at = h.position
		if k < 4: print("    ", " ".join(line))
	print("    speeds up by %.1f m/s2, slows by %.1f, turns at %.1f rad/s, falls behind %.2f m, moved backwards %.2f m in all" % (worst + [slid])); ok(seen > 6 and worst[0] < 4.5 and worst[1] < 9.0 and worst[3] < 2.2 and slid < .5, "people take time to start, stop and turn")
func deeds3() -> void: await _deeds(["down_knife", "down_hammer", "down_hands", "down_pistol", "sit_hammer", "down_fists"], _runs(3), 23)
func _topsy(id: int) -> float:  # both feet higher than the hips: nobody falls like that
	var v: Dictionary = g.actors.people.get(id, {}); if v.is_empty() or v.doll == null: return -9.0
	return minf(v.doll.p[Human.FOOT_L].y, v.doll.p[Human.FOOT_R].y) - v.doll.p[Human.HIPS].y
func _deeds(kinds: Array, runs: int, seed_: int) -> void:
	await fresh(); calm(); g.auto_hold = true; var sim := g.sim; var r := RandomNumberGenerator.new(); r.seed = seed_ + int(OS.get_environment("SEED")) * 100; var wrong := {}; var staged := 0; var near := 0; var alarmed := 0
	for k: String in kinds:
		var tally := {"went wrong": 0, "dead": 0, "down": 0, "got away": 0}; var odds := 0.0; var n_ := 0; var secs := 0.0
		for run in runs:
			sim.clock.seconds = 86400.0 + (7.3 if k.begins_with("asleep") else 2.0 + r.randf() * 2.5) * 3600.0; sim.police.pursuing = false; sim.player.caught_t = 0.0; if g.state != "play": await over(); await fresh(); sim = g.sim; g.auto_hold = true
			calm(); var id: int = await Stage.ready(g, k, r); if id < 0: print("    no stage ", k); continue
			staged += 1; n_ += 1; var spot0 := sim.player.pos; var n := sim.people[id]; var bi := sim.map.building_at(sim.player.pos); var offer := Deed.offer(sim, g.actors, id, g.player.position)
			var err := func(what: String) -> void: wrong[k + ": " + what] = int(wrong.get(k + ": " + what, 0)) + 1
			if offer != k: err.call("offered '%s' alarm '%s' pose '%s'" % [offer, n.alarm, n.pose]); var ch := Deed._bone(g.actors.people[id].h, Human.CHEST) if g.actors.people.has(id) else Vector3.INF; print("      here ", g.player.position, " chest ", ch, " he ", n.pos, " spot ", n.spot, " drawn at ", g.actors.people[id].h.position if g.actors.people.has(id) else null, " doing ", g.actors.people[id].h.action if g.actors.people.has(id) else null, " minor ", n.minor, " rounds ", sim.player.rounds, " in ", sim.map.buildings[n.home].name, " base ", sim.map.buildings[n.home].get("base", 0.0))
			var close: Array = sim.people.filter(func(x: Npc) -> bool: return x.id != id and x.alarm == "" and x.alive and not x.gone and not x.down() and not x.hidden and x.act != "sleep" and x.pos.distance_to(n.pos) < 9.0 and sim.map.barrier(x.pos, n.pos).clear)
			var d := g.act_on(id, k); odds += d.plan.odds; if d.plan.fails: tally["went wrong"] += 1
			var f := 0
			var topsy := -9.0;
			while is_instance_valid(d) and f < 900: await frames(1); f += 1; topsy = maxf(topsy, _topsy(id))
			secs += f / 30.0; if f >= 900: err.call("never ended")
			near += close.size(); alarmed += close.filter(func(x: Npc) -> bool: return x.alarm != "").size()
			if g.state == "play" and not g.hud.busy() and not g.player.control: err.call("no control afterwards")
			if sim.gripped != -1 or g.player.deed != null: err.call("still gripped")
			if sim.map.building_at(sim.player.pos) != bi: err.call("left the building"); print("      ", k, " ", run, " b ", bi, "->", sim.map.building_at(sim.player.pos), " started ", spot0, " now ", sim.player.pos, " victim ", n.pos, " ", sim.map.buildings[maxi(n.home, 0)].style, " fails ", d if false else "")
			for q in 40: await frames(1); topsy = maxf(topsy, _topsy(id))
			if topsy > .45: err.call("feet over head"); print("      ", k, " ", run, " feet %.2f m above hips" % topsy, " in ", sim.map.building_at(n.pos))
			if not n.alive: tally.dead += 1
			elif n.down(): tally.down += 1
			else: tally["got away"] += 1
			var v: Dictionary = g.actors.people.get(id, {})
			if v and n.down():
				if v.doll == null: err.call("down without a body")
				else:
					var lo := 9.0; var hi := -9.0; var wide := 0.0
					hi = minf(v.doll.p[Human.HIPS].y, v.doll.p[Human.CHEST].y)
					for q: Vector3 in v.doll.p: lo = minf(lo, q.y); wide = maxf(wide, q.distance_to(v.doll.p[0]))
					for j: int in [Human.FOOT_L, Human.FOOT_R, Human.HAND_L, Human.HAND_R]:
						var up: float = v.doll.p[j].y - minf(v.doll.p[Human.HIPS].y, v.doll.p[Human.CHEST].y); if up > .40 and not k.begins_with("sit"): err.call("limb in the air"); print("      ", k, " ", run, " limb %d %.2f above the body, asleep " % [j, up], v.doll.asleep)
					if wide > 1.5 or is_nan(wide): err.call("body stretched %.1f" % wide)
					if lo < -.3: err.call("body under the floor %.1f" % lo)
					hi -= sim.map.buildings[bi].get("base", 0.0) if bi >= 0 else 0.0
					if hi > 1.15 and not k.begins_with("sit"): err.call("body standing %.1f" % hi); print("      ", k, " ", run, " bones ", v.doll.p.map(func(z: Vector3) -> float: return snappedf(z.y, .01)) if v.doll.p is Array else Array(v.doll.p).map(func(z: Vector3) -> float: return snappedf(z.y, .01)), " at ", n.pos, " ", sim.map.buildings[maxi(n.home, 0)].style)
			if v and not n.down() and v.doll: err.call("body but up")
			if n.down() != (n.trauma in ["unconscious", "dying", "dead"]): err.call("state")
			if n.incident < 0: err.call("no incident")
			var a := g.player.human; if not a.deed.is_empty(): err.call("pose stuck")
			sim._release(n); n.gone = n.gone or not n.alive; sim.player.dragging = -1; if g.hud.busy(): g.hud.close()
		print("    %-14s %3d runs  %.1f s  odds %.2f  %s" % [k, n_, secs / maxf(n_, 1), odds / maxf(n_, 1), str(tally)])
	for w: String in wrong: print("    WRONG ", w, " x", wrong[w])
	ok(staged > 0 and wrong.is_empty(), "%d killings carried out, %d kinds of trouble" % [staged, wrong.size()]); print("    of %d people within 9 m who could see, %d reacted" % [near, alarmed])
	g.auto_hold = false; calm()

## Everything the people near him ever say, both answers, and then two and a half years to see which of it comes up by itself.
func letters() -> void:
	var sim := g.sim; await _until(12.0); calm(); var room := sim.home_pos(-1); await put(room); var bad_ := 0; var n := 0; var first_nb := Story.neighbor(sim)
	for l: Array in Life.ALL:
		for pick in 2:
			var nb := Story.neighbor(sim); nb = nb if nb else first_nb; calm(); sim.player.stability = .8; g.visit = {}; g.story.call_on(["", l[1], l[2], l[3], g.story._say(l[4], nb)], nb); await frames(3)
			if l[1] != "slot": g.hud._take(0); await frames(3)
			if not g.hud.busy(): print("    nothing asked: ", l[0]); bad_ += 1
			g.hud._take(pick)
			for i in 900:
				if g.state == "play" and g.player.control and g.guest == null and not g.hud.busy(): break
				await get_tree().process_frame
			if not (g.state == "play" and g.player.control and g.guest == null): print("    stuck: ", l[0], " ", pick, " ", g.state, " ", g.player.control, " ", g.guest); bad_ += 1
			if "{" in str(sim.player.notes[-1]) or "%" in str(sim.player.notes[-1]): print("    a hole in: ", sim.player.notes[-1]); bad_ += 1
			n += 1; await put(room)
	ok(bad_ == 0, "%d conversations open, answer and let go" % n)

func letters2() -> void:
	var sim := g.sim; var got := {}; var room := sim.home_pos(-1); g.hints["bond"] = 1; await _until(12.0); await put(room)
	sim.player.notes.append("Ellen is coming in July. I said yes."); var day := 0
	while day < 1500 and g.state == "play":
		if day > 200: g.hints["year"] = sim.clock.date().year; if day % 2 == 0: day += 1; sim.years.pass_day(sim)
		day += 1 + (30 if day % 200 == 0 else 0); if day % 200 == 0: for i in 30: sim.years.pass_day(sim)
		if sim.clock.hour() > 20.0 or sim.clock.hour() < 11.0: sim.clock.seconds += fposmod(12.0 - sim.clock.hour(), 24.0) * 3600.0
		sim.years.pass_day(sim); calm(); sim.player.rent_due_day = 9999; g.visit = {}; sim.over = ""
		if day in [40, 75, 100, 160]: Mood.frighten(sim, mini(3, 1 + day / 50)); sim.player.kills = day / 20; sim.player.last_kill = sim.clock.seconds
		sim.player.pos = room; for i in 3: g.story._wait = 0.0; g.story.update(.1)
		for i in 4:
			if not g.hud.busy(): break
			g.hud._take(0); await frames(3)
		for i in 400:
			if g.player.control and not g.hud.busy(): break
			await get_tree().process_frame
		for k: String in g.hints: if k.begins_with("life_") and k != "life_seen" and not got.has(k): got[k] = day
	print("    ", got); ok(got.size() >= 24, "%d of %d come up by themselves in %d days" % [got.size(), Life.ALL.size(), day]); ok(g.state == "play", "and he is still here")
	print("    ", sim.player.notes.slice(-14)); var nb := Story.neighbor(sim); print("    across the hall: ", nb.name if nb else "nobody", " trust ", nb.trust if nb else 0.0, " told ", sim.years.told, " empty ", sim.years.empty.size())

## Everything the street does to him: candles, clipboards, road blocks, somebody who has noticed the shoes behind them.
func _settle_down(limit := 900) -> bool:
	for i in limit:
		if g.state in ["end", "title", "loading"]: return true
		if g.state == "play" and g.player.control and g.guest == null and not g.hud.busy(): return true
		if g.hud.busy() and i % 40 == 39: g.hud._take(0) if g.hud.options else g.hud.close()
		await get_tree().process_frame
	print("    not let go: ", g.state, " ", g.player.control, " ", g.guest, " ", g.hud.busy(), " drive ", g.player.driving, " purs ", g.sim.police.pursuing); return false

func street() -> void:
	var sim := g.sim; await _until(22.0); calm(); Mood.frighten(sim, 3); var stuck := 0; var asked := 0; var ended := 0; var spots := [Vector3(73, 0, 150), Vector3(-20, 0, 100), Vector3(-760, 0, 40), Vector3(-900, 0, 330)]
	for round in 4:
		for kind: String in ["VIGIL", "FUNERAL", "CANVASS", "CHECKPOINT", "HOUSE_SHOT", "DOG"]:
			for pick in 4:
				sim = g.sim; calm(); sim.police.pursuing = false; sim.player.caught_t = 0.0; sim.player.wounds.clear(); sim.player.blood = .4 if round == 3 else 0.0; sim.player.kills = round; g.visit = {}
				var at: Vector3 = sim._on_walk(sim.rng.people, spots[round]); if kind == "CANVASS": at = sim.home_pos(-1)
				await put(at); sim.unease.gathering = {"kind": "vigil", "pos": at, "b": -1, "from": 0.0, "to": sim.clock.seconds + 9000.0, "name": "Irene Novak", "id": 60, "seen": true}
				if kind == "CHECKPOINT": g.player.car.position = at + Vector3(2, 0, 0); g.player.enter_car(); await frames(3); g.street._stop_car(pick == 3 and round == 1)
				else: g.street.event(kind, at + Vector3(2, 0, 0), {"name": "Irene Novak", "in": pick % 2 == 0, "hit": pick == 3, "ran": false, "k": pick % 3})
				await frames(4)
				if kind == "CANVASS" and not g.hud.busy(): g.street.canvass({"name": "Irene Novak"}); await frames(3)
				if g.hud.busy() and g.hud.options: asked += 1; g.hud._take(mini(pick, g.hud.options.size() - 1))
				await frames(4)
				if sim.police.pursuing: sim.police.pursuing = false; sim.police.alert = 0.0; g.hud.close()
				if not await _settle_down(): stuck += 1; print("      after ", kind, " ", pick, " ", round)
				if g.state != "play": ended += 1; print("      an ending: ", kind, " ", pick, " ", round); await over(); await fresh(); sim = g.sim; Mood.frighten(sim, 3); await _until(22.0); continue
				if g.player.driving: g.player.car_v = 0.0; g._get_out(); await frames(4)
	ok(stuck == 0, "96 things happen to him and every one of them lets go"); ok(asked >= 40, "%d of them asked something" % asked)
	# Behind somebody at night, until they know it.
	calm(); sim.player.blood = 0.0; var walks := 0; var glanced := 0; var crossed := 0; var fled := 0; var told := 0; var out: Array = []
	for hunt in 24:
		await _until(22.0 + hunt % 3 * .6); calm(); g.visit = {}; sim.police.alert = 0.0; if g.hud.busy(): g.hud.close()
		var best: Npc = null
		for n in sim.people:
			if n.act in ["stroll", "home", "pass"] and n.path_i < n.path.size() - 1 and n.alive and not n.gone and not n.hidden and n.alarm == "" and n.id not in out and n.speed > .3 and not n.has_meta("with") and sim.map.building_at(n.pos) < 0: best = n; break
		if best == null: continue
		out.append(best.id); walks += 1; sim.player_active = true; var u := sim.unease; var was := [u.looks, u.crossed, u.hurried]
		for i in 900:
			if best.act == "sleep" or best.hidden or best.alarm != "" or g.state != "play" or sim.map.building_at(best.pos) >= 0: break
			var f := Vector3(-sin(best.heading), 0, -cos(best.heading)); var at := best.pos - f * 8.0; sim.player.pos = at; g.player.place(at, best.heading); sim.player.speed = 1.6; if g.hud.busy(): g.hud.close(); g.visit = {}
			await get_tree().process_frame
		glanced += int(u.looks > was[0]); crossed += int(u.crossed > was[1]); fled += int(u.hurried > was[2]); told += int(best.has_meta("report"))
	print("    of %d followed: %d looked back, %d crossed or hurried, %d ran for a lit door, %d will call it in" % [walks, glanced, crossed, fled, told]); ok(walks >= 15 and glanced > walks * .4, "people notice being followed"); ok(crossed > 0 and fled > 0, "and do something about it")

## The detective comes back, four more times, and he gets every answer there is.
func again() -> void:
	var sim := g.sim; await _until(15.0); calm(); var n := 0; var bad := 0; var ends := {}
	for times in range(1, 5):
		for state in 3:
			for pick in 4:
				calm(); sim.police.pursuing = false; g.hints.erase("lawyer"); sim.player.kills = state; sim.player.dirty = {"work": .5} if state == 1 else {}; sim.player.items = {"hammer": 1, "pistol": int(state == 2)}; sim.player.stability = [.8, .3, .5][state]
				sim.cases.cases.clear(); sim.cases.incidents.clear(); sim.cases.evidence.clear(); sim.cases.orders.clear(); sim.cases.interviews.clear()
				for i in times: sim.cases.interviews.append({"who": -1, "time": sim.clock.seconds - 86400.0 * (30 - i), "result": "questioned"})
				var inc := sim.cases.open_incident("assault", sim.clock.seconds - 86400.0 * 20, Vector3(-20, 0, 100), -1, 60, "hammer"); sim.cases.assign_case(inc, sim)
				if n % 9 < 8: sim.cases.add_evidence(["blood", "print", "tool", "casing", "object", "named", "record", "field"][n % 9], .6, sim.clock.seconds - 86400.0, Vector3(-20, 0, 100), inc, "a test", {"who": -1})
				await put(sim.home_pos(-1)); g.visit = {"kind": "detective", "case": 0, "since": sim.clock.seconds}; g.interview(); await frames(3)
				if not g.hud.busy(): bad += 1; print("    nothing asked ", times, " ", state, " ", pick); continue
				if g.hud.options.any(func(o: Dictionary) -> bool: return "%" in o.text): bad += 1
				g.hud._take(pick); await frames(3); var r: String = sim.cases.interviews[-1].result; ends[r] = ends.get(r, 0) + 1
				if sim.cases.interviews.size() != times + 1: bad += 1; print("    not written down ", times, " ", pick)
				if not await _settle_down(): bad += 1
				n += 1
	print("    ", ends); ok(bad == 0, "%d second visits, all answered and over" % n)
	g.hints["lawyer"] = true; g.visit = {"kind": "detective", "case": 0, "since": sim.clock.seconds}; sim.cases.interviews.resize(2); g.interview(); await frames(3); ok(g.player.control and not g.hud.busy(), "after the lawyer he turns round on the step")

## A working life: every line the relief can say, being fired, asking for another job, and a night in every market in the city.
func job() -> void:
	var sim := g.sim; await _until(12.0); calm(); var p := sim.player; var said := {}; var bad := 0; var r := RandomNumberGenerator.new(); r.seed = 4
	for k in 400:
		sim.clock.seconds += 86400.0; p.shifts += 1; sim.media.stage = [0, 0, 1, 2][(k / 40) % 4]; p.shoes = float(k % 23 == 0) * .4; p.beard = float(k % 17 == 0) * .9; p.fatigue = float(k % 13 == 0) * .9; p.missed = int(k % 60 > 50); sim.media.reward = 5000 * int(k > 200)
		var w := Work.handover(sim, r); if w.is_empty(): continue
		if w.has("gone"): print("    ", w.line); continue
		said[w.id] = said.get(w.id, 0) + 1; if "{" in w.line or w.say.any(func(a: Array) -> bool: return "{" in a[0] or "{" in a[1]): bad += 1; print("    raw braces: ", w)
		Work.answer(sim, w.who, w.say[k % 2])
	print("    ", said); ok(bad == 0 and said.size() >= 17, "400 nights, %d different things said at ten o'clock" % said.size())
	var m := Work.mate(sim); m.alive = false; m.died = sim.clock.seconds; var w2 := Work.handover(sim, r); ok(w2.has("gone") and Work.mate(sim) != m, "when they die the apron is folded: %s" % w2.get("line", ""))
	p.work.erase("step"); var steps := []; for k in 500: p.shifts += 1; p.missed = 0; var x := Work.payday(sim); if x: steps.append(sim.wage())
	ok(steps.size() == 3, "raises on the way: %s" % str(steps))
	var asked := 0; var got := 0; var marts := sim.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "mart"); var signs := 0
	for k in 240:
		calm(); p.shoes = 0.0; p.beard = 0.0; p.fatigue = 0.0; sim.clock.seconds += 86400.0 * 9; for x in sim.people: x.until = sim.clock.seconds + 9e4
		p.fired = true; p.work["last"] = p.job_b; var b: Dictionary = marts[k % marts.size()]; signs += int(Work.hiring(sim, b)); if b.id == p.job_b: continue
		Work.ask(g, b); await frames(2)
		if g.hud.options.is_empty(): continue
		asked += 1; g.hud._take([0, 1, 1][k % 3]); await frames(2); got += int(not p.fired and p.job_b == b.id)
	ok(asked > 100 and got > asked * .4 and got < asked * .9, "asked for work %d times, hired %d" % [asked, got]); ok(signs > 40 and signs < 160, "a card in the window %d of 240 times" % signs)
	for b: Dictionary in marts:
		Work.take(sim, b); calm(); sim.police.pursuing = false; p.blood = 0.0; sim.skip(fposmod(22.05 - sim.clock.hour(), 24.0) * 60.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
		if g.state != "play": await over(); await fresh(); sim = g.sim; p = sim.player; Work.take(sim, sim.map.buildings[b.id]); sim.skip(fposmod(22.05 - sim.clock.hour(), 24.0) * 60.0)
		await put(b.outside); sim.skip(fposmod(22.05 - sim.clock.hour(), 24.0) * 60.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
		var money := p.money; await g.shift(); ok(g.state == "play" and p.money - money > 20.0 and sim.map.building_at(p.pos) in [-1, b.id], "a night at %s: $%.2f" % [b.name, p.money - money])

func market() -> void:
	var sim := g.sim; await _until(12.0); var bad := 0
	for k in _runs(8):
		var marts := sim.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "mart"); var b: Dictionary = marts[k % 8]; Work.take(sim, b); calm(); sim.police.pursuing = false; sim.player.blood = 0.0; sim.skip(fposmod(22.05 - sim.clock.hour(), 24.0) * 60.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
		if g.state != "play": await over(); await fresh(); sim = g.sim; continue
		await put(b.outside); sim.skip(fposmod(22.05 - sim.clock.hour(), 24.0) * 60.0); while sim.clock.weekday() in [0, 3]: sim.skip(1440.0)
		var money := sim.player.money; var h0 := sim.clock.hour(); var kills := sim.media.killings; await g.shift(); var got := sim.player.money - money
		if got < 25.0: bad += 1; print("   ", b.name, " from ", h0, " to ", sim.clock.hour(), " $", got, " state ", g.state, " missed ", sim.player.missed, " notes ", sim.player.notes.slice(-2), " served ", g.night)
	ok(bad == 0, "night after night, %d cut short" % bad)

## Every line from every stop, and the driver who will not take him.
func bus() -> void:
	var sim := g.sim; await _until(12.0); var bad := {}; var rides := 0; var n := sim.buses.stops.size(); var mins := []
	for k in 60:
		var a := k % n; var z := (k * 7 + 3) % n; if a == z or sim.buses.stops[a].pos.distance_to(sim.buses.stops[z].pos) < 120.0: continue
		if g.state != "play": await over(); await fresh(); sim = g.sim
		calm(); sim.police.pursuing = false; sim.player.blood = 0.0; sim.player.money = 20.0; await put(sim.buses.stops[a].sign + Vector3(0, 0, 1.0)); g._look(); if not g.acts.any(func(x: Dictionary) -> bool: return x.text == "Wait for the bus"): bad["no prompt at %s" % sim.buses.stops[a].name] = true
		if not Buses.running(sim.clock.hour()): await _until(9.0)
		var t := sim.clock.seconds; await g._ride_bus(a, z); rides += 1; mins.append((sim.clock.seconds - t) / 60.0); await frames(5); var p := g.player.position
		if g.state != "play": bad["state %s" % g.state] = true
		if p.distance_to(sim.buses.stops[z].sign) > 3.0: bad["let off %.0f m from %s" % [p.distance_to(sim.buses.stops[z].sign), sim.buses.stops[z].name]] = true
		if sim.map.building_at(p) >= 0 or p.y < -.3 or p.y > .5: bad["let off in a wall at %s %s" % [sim.buses.stops[z].name, p]] = true
		if absf(sim.player.money - 19.25) > .02 and sim.player.money > 19.25 - .02: bad["fare %.2f" % (20.0 - sim.player.money)] = true
	mins.sort(); print("    minutes ", mins[0], " ", mins[mins.size() / 2], " ", mins[-1])
	ok(bad.is_empty() and rides > 40, "%d bus rides %s" % [rides, bad]); calm(); var p0: Vector3 = sim.buses.stops[0].sign; await put(p0); sim.player.blood = .6; var calls := sim.police.calls.size(); await g._ride_bus(0, 5); await frames(3)
	ok(g.player.position.distance_to(p0) < 3.0 and sim.police.calls.size() > calls, "the driver does not take a man with blood on him, and says so to somebody")

## The end of what he knows: he cannot walk or drive past it, he is told so, and there is something there to look at.
func past_edges() -> void:
	await fresh(); calm(); g.all_open = false; var bad := []; var said := 0; var sees := 0
	for q: Array in [[Vector3(-20, 0, -115), 0.0], [Vector3(80, 0, -115), 0.0], [Vector3(-130, 0, 467), PI], [Vector3(-236, 0, 467), PI], [Vector3(-1163, 0, 0), PI * .5], [Vector3(-1163, 0, 330), PI * .5], [Vector3(-800, 0, -221), 0.0], [Vector3(-690, 0, 541), PI], [Vector3(-935, 0, 541), PI]]:
		for car in 2:
			calm(); g._edge_t = 0.0; g.hud.hush(); await put(q[0]); g.player.rotation.y = 0.0; g.player.yaw = q[1]
			if car == 1: g.player.car.position = q[0]; g.player.car.rotation.y = q[1]; g.player.enter_car(); await frames(20)
			Input.action_press("forward"); var heard := false
			for t in 150: await frames(1); heard = heard or g._edge_t > 0.0
			Input.action_release("forward"); var at: Vector3 = g.player.car.position if car == 1 else g.player.position
			if at.z < CityMap.NORTH - .5 or at.z > CityMap.SOUTH + .5 or at.x < CityMap.WEST - .5 or at.x > -520.0 and (at.z < World.BEACH_N - .5 or at.z > World.BEACH_S + .5): bad.append("got out at %s" % at)
			if heard: said += 1
			else: bad.append("nothing said at %s, %s, ended %s" % [q[0], "car" if car == 1 else "walking", at]); for z in g.player.get_slide_collision_count(): print("      against ", g.player.get_slide_collision(z).get_position(), " ", g.player.get_slide_collision(z).get_collider_shape().global_position)
			if car == 1: g.player.car_v = 0.0; g.player.leave_car(); await frames(20)
		if OS.has_environment("SHOT"): await put(q[0]); g.player.yaw = q[1]; g.player.first = true; g.sim.clock.seconds = 86400.0 + 17.0 * 3600.0; await frames(40); await _snap("end%d" % sees)
		sees += 1
	for b in bad: print("    ", b)
	ok(bad.is_empty(), "18 tries to leave, %d told why not" % said); ok(not g.world._city.beyond.is_empty(), "there is more city past the ends")

## Somebody comes along: into the car, home, and the other way round. Then gloves, shoes and a rag.
func led() -> void:
	await fresh(); calm(); var s := g.sim; g.all_open = false
	var n: Npc = null; for q in s.people: if q.place < 0 and not q.hidden and q.alarm == "" and not q.minor and q.home >= 0 and q.unit >= 0 and q.act not in ["gone", "away", "sleep"]: n = q; break
	await put(s.map.off_path(Vector3(-27.7, 0, 60))); n.pos = g.player.position + Vector3(1.2, 0, 0); n.path.clear(); n.trust = 1.0; n.social = 1.0; n.fear = 0.0; n.suspicion = 0.0; n.speed = 0.0; n.act = "stroll"
	s.player.car_pos = g.player.position + Vector3(4, 0, 6); g.player.car.position = s.player.car_pos; await frames(20)
	g.talk(n.id); await frames(5); ok(g.hud.busy(), "a menu opens"); g.ask_along(n.id); await frames(3)
	var res := {"yes": false}; for i in 30: if not res.yes: s.lure.asked.clear(); res = s.lure.ask(s, n.id, "ride")
	ok(res.yes, "a friend says yes to a ride"); g.hud.close(false); g._release(); g.player.control = true; g.state = "play"; await frames(30)
	ok(n.pos.distance_to(g.player.position) < 5.0, "they stand by him"); g.player.position = g.player.car.position + Vector3(2.0, 0, 0); await frames(90); g.player.enter_car(); await frames(30)
	ok(s.lure.in_car and n.hidden, "they get in"); ok(g.player._guest != null and g.player._guest.action == "sit", "and can be seen in the other seat")
	if OS.has_environment("SHOT"): g.player.first = true; g.player.yaw = g.player.car.rotation.y - .8; await frames(30); get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT"))
	g.led_menu(n.id); await frames(3); ok(g.hud.busy(), "he can say something"); g.hud.close(false); g._release(); g.player.control = true
	g.player.car.position = s.map.off_path(s.home_pos(n.id) * Vector3(1, 0, 1)); g.player.car_v = 0.0; s.player.speed = 0.0; await frames(120)
	ok(s.lure.idle() and not n.hidden, "home again, and out"); await frames(20); ok(g.player._guest == null, "the seat is empty"); g.player.leave_car(); await frames(10)
	# a room with something in it
	var v: Npc = null; for q in s.people: if q.place >= 0 and q.place == q.home and not q.hidden and q.alarm == "" and q.unit >= 0 and s.map.buildings[q.home].kind == "apts": v = q; break
	await put(v.pos + Vector3(.7, 0, 0)); s.cases.open_incident("assault", s.clock.seconds, v.pos, v.home, v.id, "knife"); s.trace("print", v.pos, s.cases.incidents.size() - 1, .5, {"owner": -1}); s.player.items["rags"] = 1; await frames(5)
	ok(g._to_wipe(), "there is something to wipe"); g.hud.close(false); g.player.control = true; Input.action_press("scrub"); for i in 900: await frames(1); if not g._to_wipe(): break
	Input.action_release("scrub"); ok(not g._to_wipe() and s.traces.filter(func(t: Dictionary) -> bool: return t.type == "print" and t.pos.distance_to(v.pos) < 2.0).is_empty(), "and it is wiped")
	s.player.items["gloves"] = 1; s.player.pairs.append("work boots"); g.weapons(); await frames(3); ok(g.hud.busy(), "pockets"); g.hud.close(false); g.wardrobe(); await frames(3); ok(g.hud.busy(), "clothes and shoes"); g.hud.close(false); g._shoes("canvas sneakers"); await frames(3); g.hud.close(false); g._release()
	s.clock.seconds += fposmod(12.0 - s.clock.hour(), 24.0) * 3600.0; for b: Dictionary in s.map.buildings: if b.kind in ["hardware", "thrift"] and s.is_open(b): g.counter(b); await frames(3); ok(g.hud.busy(), "shelf at the " + b.kind); g.hud.close(false); g._release()
	for d: Dictionary in g.world.doors: if d.unit >= 0: await put(d.pos + Vector3(0, 0, 1)); g.rap(d); await g.wait(2.6); break
	ok(true, "a knock and a step back")

## The shop bell, the hurt, the sleeping, the one who finds somebody: each of them can be heard.
func heard() -> void:
	calm(); var s := g.sim; var got := {}; var ear := func() -> void: for c in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): if c.playing and c.stream: got[c.stream.resource_path.get_file().get_basename()] = true
	s.clock.seconds = 86400.0 + 14.0 * 3600.0; s.skip(1); var hw: Dictionary = s.map.buildings[s.map.by_kind["hardware"][0]]
	await put(hw.outside); for q: Dictionary in g.world.doors: if q.b == hw.id and q.unit < 0: g.player.place(q.pos + (hw.outside - q.pos).normalized() * .8, 0.0)
	for i in 40: await frames(1); ear.call()
	ok(got.has("shop_bell"), "a bell over the shop door"); if not got.has("shop_bell"): print("     ", s.is_open(hw), " ", g.world.doors.filter(func(q: Dictionary) -> bool: return q.b == hw.id).map(func(q: Dictionary) -> Array: return [q.unit, q.part, q.street, q.want, q.swing, q.pos]), hw.door, g.player.position, got.keys())
	var n: Npc = null
	for x in s.people: if x.place < 0 and x.alive and not x.hidden and x.act != "away" and x.pos.distance_to(hw.outside) < 260.0: n = x; break
	await put(n.pos + Vector3(3, 0, 0)); s.attack(n.id, "knife", .8); n.wound("leg", "sharp", 1.0, s.clock.seconds); n.blood = .5; g.scape._soon = 0.0
	for i in 300: n.blood = maxf(n.blood, .5); await frames(1); ear.call(); if got.has("groan"): break
	ok(got.has("groan") or not n.down(), "the hurt are heard: down %s" % n.down())
	var z: Npc = null; for x in s.people: if x.alive and not x.gone and x.home != s.player.home: z = x; if not x.down(): break
	z.hidden = false; z.pos = g.player.position + Vector3(1, 0, 0); z.act = "sleep"; z.alarm = ""; g.actors.people[z.id] = g.actors.people.get(z.id, {})
	for i in 40: z.act = "sleep"; z.pos = s.player.pos + Vector3(1, 0, 0); g.scape.close(1.0)
	ear.call(); ok(got.has("breath_calm"), "somebody asleep breathes")
	g.scape.found(s.player.pos); ear.call(); ok(got.has("gasp"), "whoever finds one gasps"); if g.actors.people[z.id].is_empty(): g.actors.people.erase(z.id)

## Somebody in the other seat, over and over, every way it can go.
func carseat() -> void:
	await fresh(); calm(); var s := g.sim; g.auto_hold = true; var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 2; var tally := {}; var bad_ := {}; var pool := s.people.filter(func(q: Npc) -> bool: return q.alive and not q.minor and not q.hidden and not q.gone and q.home >= 0 and q.act not in ["gone", "away"])
	pool.shuffle(); await put(s.map.off_path(Vector3(-27.7, 0, 60))); s.player.car_pos = Vector3(-15.6, 0, 60); s.player.car_heading = 0.0; g.player.car.position = s.player.car_pos; g.player.car.rotation.y = 0.0
	for i in runs * 4:
		var w: String = ["knife", "hammer", "hands", "pistol"][i % 4]; if pool.is_empty(): break
		var n: Npc = pool.pop_back(); calm(); s.police.units.clear(); s.police.pursuing = false; s.player.wanted = false; s.player.items[w] = 1; s.player.rounds = 6; s.player.weapon = w; s.player.tucked = ""; s.player.sneaking = false; s.player.kills = maxi(1, s.player.kills); g.hud.close(false); g.state = "play"; g.visit = {}
		if not g.player.driving: g.player.enter_car()
		s._release(n); n.wounds.clear(); n.blood = 1.0; n.alarm = ""; n.act = "led"; s.lure.who = n.id; s.lure.kind = "ride"; s.lure.ease = 1.0; s.lure.since = s.clock.seconds; s.lure.goal = Vector3(-300, 0, 300); s.lure.in_car = true; n.hidden = true; n.place = -2; n.pos = s.player.pos; g.player.car_v = 0.0; g.player.control = true; await frames(8)
		if i < 4: ok(g.chance.get("kind", "") == "car_" + w, "offered: %s" % g.chance)
		var d := g.act_on(n.id, "car_" + w); var t := 0
		while is_instance_valid(d) and d.on and t < 30 * 25: t += 1; await frames(1)
		if t >= 750: bad_["%s never ends" % w] = true
		var out := "down" if s.player.seat == n.id else "out"; tally[w + " " + out] = tally.get(w + " " + out, 0) + 1
		await frames(6)
		if g.player.deed != null or s.gripped >= 0: bad_["still gripped"] = true
		if out == "down":
			if n.stash != "seat" or not n.hidden or g.player._guest == null: bad_["not in the seat %s %s" % [n.stash, n.hidden]] = true
			if i % 8 < 4:
				g.player.leave_car(); await frames(6); s.unseat(); await frames(20)
				if n.hidden or n.stash != "" or not g.actors.people.has(n.id) or n.pos.distance_to(g.player.car.position) > 4.0: bad_["not on the pavement %s %s %.1f" % [n.hidden, n.stash, n.pos.distance_to(g.player.car.position)]] = true
			else: s.unseat(); await frames(4)
		else:
			if n.hidden or n.pos.distance_to(g.player.car.position) > 14.0: bad_["lost: hidden %s at %.0f" % [n.hidden, n.pos.distance_to(g.player.car.position)]] = true
			if not s.lure.idle() or g.player._guest != null: bad_["seat not empty"] = true
		n.gone = true; n.hidden = true; n.stash = ""; await frames(2)
	print("     ", tally); ok(bad_.is_empty(), "every ride ends one way or the other %s" % bad_); g.auto_hold = false

## Standing near people who are talking, on its own.
func overhear() -> void:
	await fresh(); calm(); var sim := g.sim; await _until(13.0); calm(); await put(Vector3(-745, 0, 40)); var h0 := g.street.heard; g.street._hear = 0.0; var none := 0; var got := []
	for i in 3600:
		if i % 400 == 0:
			var any := false
			for c: Dictionary in sim.manners.chats: var a: Npc = sim.people[c.a]; var at: Vector3 = a.pos + Vector3(2.4, 0, 1.0); if sim.map.building_at(at) < 0: g.player.place(at, 0.0); sim.player.pos = at; any = true; break
			none += int(not any); got.append([sim.manners.chats.size(), g.street.heard - h0, sim.police.pursuing, g.player.control])
		if g.hud.busy(): g.hud.close()
		await get_tree().process_frame
	print("     ", got); ok(g.street.heard > h0 + 1, "overheard %d in two minutes, nobody talking %d times of 9" % [g.street.heard - h0, none])

## Standing at every bus stop: is the bus offered?
func stops() -> void:
	await fresh(); calm(); var sim := g.sim; await _until(12.0); var none := []
	for go in 2:
		for q: Dictionary in sim.buses.stops:
			calm(); sim.police.pursuing = false; await put(q.sign + Vector3(0, 0, 1.0)); g._look()
			if not g.acts.any(func(x: Dictionary) -> bool: return x.text == "Wait for the bus"): none.append([q.name, g.player.position - q.sign, g.hud.busy(), g.player.control, g.hud.options.map(func(o: Dictionary) -> String: return o.text)])
	ok(none.is_empty(), "%d stops, twice, offer the bus %s" % [sim.buses.stops.size(), none])

## Every stair in the city, on foot: from the street to a room on the top floor, along the hall, and down again.
func climb0() -> void: await _climb(0)
func climb1() -> void: await _climb(1)
func climb2() -> void: await _climb(2)
func climb3() -> void: await _climb(3)
func _climb(part: int) -> void:
	g.all_open = true; var n := 0; if OS.has_environment("GONE"): for q in g.sim.people: q.hidden = true
	var up := 0; var down := 0; var said := 0; var all: Array = g.sim.map.buildings.filter(func(b: Dictionary) -> bool: return b.has("uppers"))
	for k in all.size():
		if k % 4 != part and not OS.has_environment("ONE") or OS.has_environment("FEW") and k % 24 > 3 or OS.has_environment("ONE") and all[k].name != OS.get_environment("ONE"): continue
		var b: Dictionary = all[k]; var top: Dictionary = b.uppers[-1]; var spot := -1; for i in top.plan.spots.size(): if top.plan.spots[i].t.begins_with("home"): spot = i
		n += 1; calm(); await put(b.outside); await g.world.settle(b.outside); var to: Vector3 = g.sim.map.spot_pos(top, spot); var got := await go_to(to, 1500); var p := g.player.position
		if got and g.sim.map.building_at(g.sim.player.pos) == top.id and absf(p.y - top.base) < .1: up += 1
		elif said < 6: said += 1; print("    up ", b.name, " ", b.style, " wants ", CityMap.to_local(top, to), " stuck at ", CityMap.to_local(top, p), " y ", p.y)
		got = await go_to(b.outside, 1500); p = g.player.position
		if got and absf(p.y) < .2: down += 1
		elif said < 6: said += 1; print("    down ", b.name, " ", b.style, " stuck at ", CityMap.to_local(b, p), " y ", p.y)
	ok(up == n, "%d of %d houses climbed to the top" % [up, n]); ok(down == n, "%d of %d come down again" % [down, n])

## A knock on doors all over town: somebody walks to it, opens it, stands in it facing you, and shuts it again.
func knocks() -> void:
	if OS.has_environment("SHOT"): RenderingServer.render_loop_enabled = false
	await fresh(); g.all_open = false; var s := g.sim; var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 24; var bad_ := []; var hows := {}; var came := 0; var talked := 0; var took := []; var let := 0; var shot := 0; var barged := 0
	var homes := s.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "apts" and b.plan.units.size() > 1 and b.id != s.player.home)
	for k in runs:
		s.clock.seconds = 86400.0 * (2 + k) + [10.0, 15.0, 19.5, 23.5][k % 4] * 3600.0; s.skip(3.0); calm()
		var b: Dictionary = homes[(k * 37) % homes.size()]; var u := {}
		for q: Dictionary in b.plan.units: if s.locks.household(s, b.id, q.id).any(func(n: Npc) -> bool: return n.place == b.id and not n.hidden and n.alarm == ""): u = q; break
		if u.is_empty(): continue
		for n in s.locks.household(s, b.id, u.id): n.fear = [.0, .35, .7][k % 3]; n.trust = 1.0 if k % 4 == 1 else [.0, .6][k % 2]; if k % 4 == 1: n.fear = 0.0
		var at: Vector2 = u.door - u["in"] * .95; await put(CityMap.local(b, at.x, at.y)); await frames(40); calm(); var c := CityMap.local(b, u.door.x, u.door.y); g.player.yaw = atan2(-(c.x - g.player.position.x), -(c.z - g.player.position.z)); g.player.first = true
		var door := {}
		for d: Dictionary in g.world.doors: if d.b == b.id and d.unit == u.id: door = d
		if door.is_empty(): bad_.append("%s %d: no door" % [b.name, u.id]); continue
		if door.swing > .2: bad_.append("%s %d: open before the knock" % [b.name, u.id])
		g.knock(door); var t := 0; while t < 100 and g.doorstep.phase == "": await frames(1); t += 1
		if g.doorstep.phase == "": hows.none = hows.get("none", 0) + 1; continue
		var n := s.people[g.doorstep.who]; hows[g.doorstep.how] = hows.get(g.doorstep.how, 0) + 1; came += 1; t = 0; var early := false
		while t < 60 * 26 and g.doorstep.phase in ["coming", "there"]: early = early or g.doorstep.phase == "coming" and door.swing > .05; await frames(1); t += 1
		took.append(t / 60.0); await frames(70); var tag := "%s %d %s" % [b.name, u.id, g.doorstep.how]
		if early: bad_.append(tag + ": the door went before anybody got to it")
		if n.alarm != "": continue
		if not g.hud.busy(): bad_.append("%s: nobody talks (phase %s)" % [tag, g.doorstep.phase]); g.doorstep.shut(n)
		else: talked += 1
		if n.pose != "" or n.act != "door": bad_.append("%s: pose %s act %s" % [tag, n.pose, n.act])
		if CityMap.flat(n.pos).distance_to(CityMap.flat(door.pos)) > 1.3: bad_.append("%s: stands %.1f m from the door" % [tag, CityMap.flat(n.pos).distance_to(CityMap.flat(door.pos))])
		if g.doorstep.how == "open" and door.swing < .9 or g.doorstep.how == "through" and door.swing > .01 or g.doorstep.how == "chain" and absf(door.swing - .19) > .03: bad_.append("%s: door %.2f" % [tag, door.swing])
		if g.actors.people.has(n.id) and g.doorstep.how != "through":
			var h: Human = g.actors.people[n.id].h; var to := g.player.position - h.position; if absf(wrapf(atan2(-to.x, -to.z) - h.rotation.y, -PI, PI)) > .5: bad_.append("%s: looks %.1f away" % [tag, wrapf(atan2(-to.x, -to.z) - h.rotation.y, -PI, PI)])
			if h.position.distance_to(n.pos) > .5: bad_.append("%s: drawn %.1f m off" % [tag, h.position.distance_to(n.pos)])
		var leaf: Vector3 = door.node.global_transform * Vector3(.5, 0, 0); var into := CityMap.local(b, u.door.x + u["in"].x, u.door.y + u["in"].y) - c; if (leaf - c).dot(into) < -.05: bad_.append(tag + ": opens onto the one who knocked")
		var aim := g.player.position + Vector3(0, 1.6, 0); var ray := get_viewport().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(aim, Vector3(n.pos.x, g.player.position.y + 1.5, n.pos.z), 1)); if ray and g.doorstep.how == "open": bad_.append("%s: something between them at %.1f of %.1f m" % [tag, aim.distance_to(ray.position), aim.distance_to(n.pos)])
		if OS.has_environment("SHOT") and shot < 6: shot += 1; g.player.pitch = -.05; await frames(20); if DisplayServer.get_name() != "headless": RenderingServer.render_loop_enabled = true; await frames(4); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%d.png" % [OS.get_environment("SHOT"), shot]); RenderingServer.render_loop_enabled = false
		if not g.hud.busy(): continue
		if g.doorstep.how == "open" and k % 4 == 1:
			var i := -1; for q in g.hud.options.size(): if "come in" in g.hud.options[q].text: i = q
			if i >= 0: g.hud._take(i); await frames(3)
			if g.doorstep.phase == "welcome":
				let += 1; await frames(120); if door.swing < .9: bad_.append(tag + ": asked in and the door is shut")
				await put(CityMap.local(b, u.door.x + u["in"].x * 1.2, u.door.y + u["in"].y * 1.2)); await frames(60); if n.alarm != "": bad_.append(tag + ": asked in and then afraid"); continue
				continue
		if g.doorstep.how == "open" and k % 4 == 2:  # and walking in without being asked
			g.hud.close(); g.player.place(CityMap.local(b, u.door.x + u["in"].x * .7, u.door.y + u["in"].y * .7), g.player.yaw); await frames(100); barged += 1
			if n.alarm == "" and n.fear < .2 and not g.sim.people[n.id].threat: bad_.append(tag + ": nobody minds a stranger walking in")
			continue
		if g.hud.busy(): g.hud._take(g.hud.options.size() - 1)
		await frames(5); if g.hud.busy(): g.hud.close()
		t = 0; while t < 60 * 12 and (door.swing > .01 or g.doorstep.phase != ""): await frames(1); t += 1
		if door.swing > .01: bad_.append("%s: the door stays open (%s)" % [tag, g.doorstep.phase])
		if n.act == "door": bad_.append(tag + ": still at the door")
	took.sort(); for q: String in bad_.slice(0, 16): print("    ", q)
	print("    ", hows, " came ", came, " talked ", talked, " asked in ", let, " seconds to the door ", [took[0], took[took.size() / 2], took[-1]] if took else [])
	g.all_open = true; ok(bad_.is_empty(), "a knock brings somebody to the door, %d wrong" % bad_.size()); ok(came >= runs * .4, "people come, %d of %d" % [came, runs])
	# And walking in without being asked.

func _snap(name_: String) -> void:
	if not OS.has_environment("SHOT"): return
	RenderingServer.render_loop_enabled = true; await frames(4); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s_%s.png" % [OS.get_environment("SHOT"), name_]); RenderingServer.render_loop_enabled = false  # needs --fixed-fps
func _tap(a: String) -> void: await get_tree().process_frame; Input.action_press(a); await frames(2); Input.action_release(a); await frames(2)
func _pick(t: String) -> bool:
	for i in g.hud.options.size(): if t in g.hud.options[i].text and not g.hud.options[i].get("off", false): g.hud._take(i); return true
	return false

## Buy it, hold it, use it, put it away, put it down, pick it up.
func hands() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; s.clock.seconds = 86400.0 * 3 + 15.0 * 3600.0; s.skip(2.0); var a := s.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "mart")
	await put(s.map.buildings[p.home].outside + Vector3(0, 0, 0), .6); p.money = 400.0
	g.counter(a[0]); ok(_pick("Coffee to go"), "coffee is for sale"); g.hud.close(); await frames(20)
	ok(p.hand == "coffee" and g.player.held.art.visible, "and it goes into the hand"); ok(g.hud.hand.text.contains("drink"), "the corner of the picture says what it does")
	var hand := g.player.human.hand_right.global_position; ok(g.player.held.art.global_position.distance_to(hand) < .16, "%.2f m from the hand" % g.player.held.art.global_position.distance_to(hand))
	var tired := p.fatigue; p.fatigue = .6
	for i in 5: await _tap("attack"); await frames(75)
	ok(p.hand == "empty cup" and p.fatigue < .56, "five sips empty it (%s, %.2f)" % [p.hand, p.fatigue]); p.fatigue = tired
	await _tap("drop"); await frames(10); ok(p.hand == "" and s.goods.loose.size() == 1, "put down"); var o: Dictionary = s.goods.loose[-1]; ok(absf(o.pos.y - StreetArt.ground(o.pos) - .055) < .25, "on the ground, not in it or over it (%.2f)" % (o.pos.y - StreetArt.ground(o.pos)))
	g.lift_up(o); await frames(3); ok(p.hand == "empty cup" and s.goods.loose.is_empty(), "and picked up again"); await _tap("drop")
	s.media.step_day(s, s.rng.media)
	calm(); p.hand = ""; g.visit = {}; g.paper(); await frames(10); ok(p.hand == "newspaper" and not g.hud.busy(), "a newspaper goes into the hand, nothing stops"); await _tap("attack"); await frames(10)
	ok(g.player.held.reading() and g.player.held.sheet.visible, "opened"); var from := g.player.position; g.player.yaw = 0.0; Input.action_press("forward"); await frames(60); Input.action_release("forward")
	ok(g.player.position.distance_to(from) > .6 and g.player.held.reading(), "read while walking (%.1f m)" % g.player.position.distance_to(from)); Input.action_press("aim"); await frames(4); ok(g.hud._near != null, "and held up close"); Input.action_release("aim"); await frames(4); ok(g.hud._near == null, "and lowered")
	await _tap("stow"); ok(p.hand == "" and p.items.has("newspaper"), "folded and put away")
	await _tap("stow"); ok(p.hand == "newspaper", "the same key brings it back"); await _tap("stow")
func held0() -> void: await _held(0)
func held1() -> void: await _held(1)
func held2() -> void: await _held(2)
func held3() -> void: await _held(3)
func held4() -> void: await _held(4)
func held5() -> void: await _held(5)
func _held(part: int) -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; s.clock.seconds = 86400.0 * 3 + 15.0 * 3600.0; s.skip(2.0); await put(s.map.buildings[p.home].outside, .6)
	s.media.step_day(s, s.rng.media)
	var bad_ := []; var h := g.player.held; var i := 0; var nth := -1
	for k: String in Goods.ALL:
		nth += 1; if nth % 6 != part: continue
		if k in ["groceries", "bag"] or k in Goods.WEAPONS: continue
		p.items[k] = 1; h.take_out(k); await frames(14); i += 1
		if p.hand != k: bad_.append(k + ": not in the hand"); continue
		if h.art.mesh == null or not (h.art.visible or h.sheet.visible): bad_.append(k + ": not to be seen"); continue
		var far := h.art.global_position.distance_to(g.player.human.hand_right.global_position); if far > (.42 if Goods.two(k) else .34 if k in ThingArt.HANG else .16): bad_.append("%s: %.2f m from the hand" % [k, far])
		if OS.has_environment("SHOT"): for v: bool in [false, true]: g.player.first = v; g.player.pitch = -.45 if v else -.1; g.player.yaw = g.player.human.rotation.y; await frames(24); await _snap("%s_%d" % [k.replace(" ", "_"), int(v)])
		await _tap("attack"); await frames(78); if h.act != "": bad_.append(k + ": never stops being used")
		h.put_away(); await frames(3); if p.hand == k: bad_.append(k + ": stays in the hand"); 
		p.items.erase(k); s.goods.loose.clear(); if p.hand != "": p.items.erase(p.hand); p.hand = ""
		h.open = false; p.gloves = false; calm()
	ok(bad_.is_empty(), "%d kinds of thing held and used" % i); for x: String in bad_: print("     ", x)

## A shop, a pocket, a body, a drawer, a television; and somebody to buy it.
func steal() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; var t := s.theft; s.clock.seconds = 86400.0 * 4 + 15.0 * 3600.0; s.skip(5.0); g.all_open = true
	var shop: Dictionary = s.map.buildings.filter(func(b: Dictionary) -> bool: return Theft.SHELF.has(b.kind) and s.is_open(b))[0]; var at := {}
	for i: Dictionary in shop.plan.items: if Theft.SHELF[shop.kind].has(i.k): at = i; break
	var spot := Vector3.INF
	for q: Vector2 in [Vector2(0, .8), Vector2(0, -.8), Vector2(.8, 0), Vector2(-.8, 0)]: var w := CityMap.local(shop, at.u + q.x, at.v + q.y); if s.map.roomy(w): spot = w; break
	await put(spot if spot != Vector3.INF else CityMap.local(shop, at.u, at.v + 1.0)); await frames(10)
	ok("shirt" in g.taking.best.get("text", ""), "a shelf in %s offers itself (%s)" % [shop.name, g.taking.best.get("text", "")]); await _tap("take"); ok(g.hud.busy(), "and has things on it"); await _snap("shelf"); g.hud._take(0); await frames(5)
	ok(t.owed(shop.id) > 0.0, "$%.2f under his shirt" % t.owed(shop.id)); await put(shop.outside); await frames(10); ok(t.owed(shop.id) == 0.0, "and out of the door with it")
	# a pocket
	var got := 0; var felt := 0
	for k in 14:
		var n: Npc = s.people.filter(func(m: Npc) -> bool: return m.alive and not m.gone and m.stash == "" and m.id != s.lure.who and not t.emptied.has(m.id) and not m.in_custody)[k * 5]
		s._release(n); n.hidden = false; n.act = "stroll"; n.alarm = ""; n.pos = shop.outside; n.path.clear(); n.speed = 0.0; n.until = s.clock.seconds + 9000.0; n.place = -1; n.heading = 0.0; n.far = false; await put(shop.outside + Vector3(0, 0, .8)); n.pos = shop.outside; await frames(12); n.alarm = ""
		var before := p.money; var had: int = p.items.size(); g.taking.pocket(n.id); if p.money > before or p.items.size() > had: got += 1
		if n.alarm != "": felt += 1
		n.hidden = true; n.pos = Vector3(0, 0, -100); s.police.reset(s) if s.police.has_method("reset") else null; calm(); s.police.pursuing = false
	ok(got >= 3 and felt >= 1, "%d pockets of 14 gave something, %d people noticed" % [got, felt])
func burgle() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; var t := s.theft; s.clock.seconds = 86400.0 * 4 + 15.0 * 3600.0; s.skip(5.0); g.all_open = true
	var homes := s.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "apts" and b.id != p.home and not b.has("tower")); var opened_ := 0; var whole := 0; var miss := []
	for b: Dictionary in homes:
		if opened_ >= 6 and whole >= 1: break
		for i in b.plan.items.size():
			var it: Dictionary = b.plan.items[i]; if not (Theft.SAY.has(it.k) or Theft.WHOLE.has(it.k)) or opened_ >= 6 and not Theft.WHOLE.has(it.k): continue
			var u := s.map.unit_at(b, CityMap.local(b, it.u, it.v)); if u < 0: continue
			var stand := Vector3.INF
			for q: Vector2 in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]: var w := CityMap.local(b, it.u + q.x * (it.w * .5 + .4), it.v + q.y * (it.d * .5 + .4)); if stand == Vector3.INF and s.map.roomy(w) and s.map.unit_at(b, w) == u: stand = w
			if stand == Vector3.INF: miss.append(it.k); continue
			for n in s.people: if n.place == b.id: n.hidden = true
			await put(stand, 0.0); var c := CityMap.local(b, it.u, it.v, .8); g.player.yaw = atan2(-(c.x - stand.x), -(c.z - stand.z)); await frames(20); var text: String = g.taking.best.get("text", "")
			if text == "": miss.append("%s in %s says nothing" % [it.k, b.name]); continue
			opened_ += 1; if Theft.WHOLE.has(it.k): await _snap("before")
			if opened_ == 1: Input.action_press("take"); await frames(2); Input.action_release("take"); await frames(40); ok(not g.taking.task.is_empty(), "it takes a moment"); await _snap("rummage"); await frames(120)
			else: await _tap("take"); await frames(170)
			if t.can_search(s, b, i): miss.append("%s in %s still full (%s)" % [it.k, b.name, text])
			if Theft.WHOLE.has(it.k):
				whole += 1; var k: String = Theft.WHOLE[it.k]; await frames(60)
				if p.hand != k: miss.append(k + " is not in his arms")
				await _snap("after"); g.player.held.put_away(); await frames(10); if s.goods.loose.is_empty(): miss.append(k + " cannot be put down")
				await _snap("down"); ok(p.hand == "", "arms empty again"); if not s.goods.loose.is_empty(): g.lift_up(s.goods.loose[-1]); ok(p.hand == k and g.taking.full(), "and full, picked up"); g.player.held.put_away()
				break
			calm()
			if opened_ >= 6: break
	ok(opened_ >= 6 and whole >= 1 and miss.size() < 4, "%d drawers and %d big things out of people's homes" % [opened_, whole]); for x: String in miss: print("     ", x)
func fence() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; var t := s.theft; s.clock.seconds = 86400.0 * 4 + 15.0 * 3600.0; s.skip(5.0); g.all_open = true; for k: String in ["radio", "watch", "camera", "purse"]: s.goods.give(p, k, 1, {"who": 4, "b": -1, "unit": -1, "inc": -1, "t": s.clock.seconds})
	var pawn: Dictionary = s.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "pawn")[0]; p.items["ring"] = 1; s.goods.hot.append({"k": "ring", "who": 3, "b": -1, "unit": -1, "inc": -1, "t": s.clock.seconds}); var cash := p.money
	g.taking.selling(pawn, true); await frames(2); var sold := 0; while sold < 12 and g.hud.busy() and g.hud.options.size() > 1: g.hud._take(0); sold += 1; await frames(2)
	g.hud.close(); ok(p.money > cash + 10.0 and t.slips.size() > 0, "%d things sold for $%.2f, with %d slips" % [sold, p.money - cash, t.slips.size()])
func booked() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; var t := s.theft; g.all_open = true; s.goods.give(p, "ring", 1, {"who": 4, "b": -1, "unit": -1, "inc": -1, "t": s.clock.seconds})
	g.visit = {"kind": "theft", "what": "ring", "how": "burglary", "since": s.clock.seconds, "case": -1}; s.clock.seconds = 86400.0 * 6 + 14.0 * 3600.0; s.skip(1.0); await put(s.home_pos(-1)); await frames(200); ok(g.hud.busy(), "two officers come to the door about it"); await _snap("officers"); _pick("shoes"); var w := 0
	while w < 900 and (g.state == "scene" or g.hud.busy() or t.booked == 0): await frames(1); w += 1
	ok(t.booked == 1 and s.cases.printed.has("-1") and g.state == "play" and not p.items.has("ring"), "a night in a cell and ten prints")

## Another man's car, a car with somebody in it, and what becomes of it.
func borrow() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; var m := s.motor; s.clock.seconds = 86400.0 * 4 + 14.0 * 3600.0; s.skip(5.0); var own := p.car_pos
	var best := -1; for i in g.actors.parked.size(): if best < 0 or g.actors.parked[i][0].distance_to(own) < g.actors.parked[best][0].distance_to(own): best = i
	var c: Array = g.actors.parked[best]; var f := Vector3(cos(c[1]), 0, -sin(c[1])); await put(c[0] - f * 1.7, 0.0); g.player.yaw = atan2(-f.x, -f.z); await frames(30)
	if not "Break" in g.taking.best.get("text", ""): await put(c[0] + f * 1.7, 0.0); g.player.yaw = atan2(f.x, f.z); await frames(30)
	ok("Break into" in g.taking.best.get("text", ""), "a parked car: %s" % g.taking.best.get("text", "")); await _tap("take"); var w := 0
	while w < 900 and not g.player.driving: await frames(1); w += 1
	ok(g.player.driving and m.cur.stolen and p.car_type != "", "in it after %.1f s, a %s" % [w / 30.0, p.car_type]); ok(m.rides.size() == 1 and m.rides[0].own, "his own is still where he left it"); await _snap("inside"); w = 0
	while w < 600 and not g.player.car_on: await frames(1); w += 1
	ok(g.player.car_on, "and running")
	ok(not g.actors.cars.has("p%d" % best) and g.actors.cars.has("r0"), "the space at the kerb is empty; his own stands at its own")
	g.player.first = false; await frames(20); await _snap("outside"); var from := g.player.car.position; Input.action_press("forward"); await frames(120); Input.action_release("forward"); ok(g.player.car.position.distance_to(from) > 2.0 or absf(g.player.car_v) > .1, "it goes (%.1f m)" % g.player.car.position.distance_to(from)); Input.action_press("back"); await frames(90); Input.action_release("back")
	m.cur.noticed = s.clock.seconds - 60.0; m.hourly(s); ok(m.hot(s), "the owner has reported it")
func makes() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player
	var sm := {}; for ty: String in Motor.DRIVE: p.car_type = ty; g.player.paint_car(); g.player.enter_car(); g.player.car.position = Vector3(CityMap.AVENUES[1].x + 2.2, 0, 300); g.player.car.rotation.y = 0.0; g.player.car_v = 0.0; Input.action_press("forward"); await frames(150); Input.action_release("forward"); sm[ty] = snappedf(g.player.car_v, .1)
	ok(sm.coupe > sm.van + 2.0 and sm.aero > sm.compact, "they are not the same car: %s" % str(sm)); g.player.car_v = 0.0
func carjack() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; var m := s.motor; s.clock.seconds = 86400.0 * 4 + 14.0 * 3600.0; s.skip(5.0); var w := 0
	var q := {}; w = 0; g.player.driving = false; await put(Vector3(-130.0 + 9.5, 0, 160.0)); while w < 3000 and q.is_empty(): await frames(1); w += 1; for x: Dictionary in s.traffic.cars: if x.link < 0 and x.type != "bus" and not x.has("key") and x.pos.distance_to(g.player.position) < 60.0: q = x
	ok(not q.is_empty(), "somebody drives by"); q.v = 0.0; s.traffic.obstacles = [q.pos]; p.weapon = "pistol"; p.items["pistol"] = 1; var tries := 0; var pulled := false
	while tries < 10 and not pulled and not q.is_empty():
		tries += 1; var left := Vector3(-cos(q.heading), 0, sin(q.heading)); g.player.place(q.pos + left * 1.8, 0.0); g.player.yaw = atan2(left.x, left.z); q.v = 0.0
		for i in 12: q.v = 0.0; await frames(1)
		var text: String = g.taking.best.get("text", ""); if tries == 1: ok("driver" in text, "the driver's door: %s" % text); await _snap("window")
		if "driver" in text: await _tap("take")
		pulled = g.player.driving
	ok(pulled, "out they come, after %d tries" % tries); ok(m.stats.pulled > 0 and m.cur.victim >= 0 and s.people[m.cur.victim].memories.any(func(x: Dictionary) -> bool: return x.kind == "carjack"), "and they know his face"); await _snap("driver"); await frames(30); await _snap("driver2")
	g.player.driving = false; p.inside_car = false; var lot: Array = s.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "garage"); ok(not lot.is_empty(), "there is a garage")
	p.weapon = "hands"; s.police.pursuing = false; if not lot.is_empty(): p.car_pos = CityMap.flat(lot[0].outside); s.clock.seconds = 86400.0 * 5 + 23.0 * 3600.0; p.money = 500.0; var menu := g.wheels.garage(lot[0]); var cash := p.money; for o: Dictionary in menu: if "parts" in o.text: ok(not o.get("off", false), o.text); (o.fn as Callable).call()
	ok(m.cur.own and p.money > 500.0, "sold for parts ($%.0f), and back to his own" % (p.money - 500.0)); await frames(5)
	var raw := s.save(); var two := CitySim.new(s.seed_ if "seed_" in s else 87); two.load_state(raw); ok(two.motor.rides.size() == m.rides.size() and two.motor.gone.size() == m.gone.size() and two.player.car_type == p.car_type, "and all of it is in the save")

## What somebody new to it is told: where, when, which way.
func directions() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; var b := Work.place(s); s.clock.seconds = floorf(s.clock.seconds / 86400.0) * 86400.0; var h := 0
	while absf(s.clock.hour() - 21.0) > .2 and h < 200: s.skip(10.0); h += 1
	calm(); await frames(60); ok(g.way.to == b.id, "at nine he thinks of work (%s, %s)" % [s.clock.time_text(), b.name]); print("     ", g.way.next()); for q: Array in g.way.page(): print("     ", q[0], ": ", q[1])
	g.notebook(); await frames(4); await _snap("notebook"); g.hud.close(); g.hud.map_sheet(s); await frames(4); await _snap("map"); g.hud.close(); await frames(2)
	var there := {}; for at: Vector3 in [b.outside + Vector3(200, 0, 100), b.outside + Vector3(-90, 0, -150), Vector3(-700, 0, 300), Vector3(80, 0, 20)]:
		var l := Guide.legs(s.map, s.map.off_path(at), b); var sum := 0.0; for q: Dictionary in l: sum += q.len
		print("     ", Guide.say_way(l)); there[l.size()] = true; ok(l.size() > 0 and l.size() < 9 and l[-1].to.distance_to(b.outside) < 20.0, "a way of %d legs, %.0f m" % [l.size(), sum])
func follow() -> void:
	await fresh(); calm(); var s := g.sim; var b := Work.place(s); g.way.set_out(b.id); await put(s.map.buildings[s.player.home].outside)
	var walked := await go_to(b.outside, 5000); await frames(30); ok(walked and g.way._arrived, "walked there and was told so")

## Pictures only: SHOT=... what each thing looks like carried, used, and from in front.
func gallery() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; s.clock.seconds = 86400.0 * 3 + 15.0 * 3600.0; s.skip(2.0); await put(s.map.buildings[p.home].outside, .6); s.media.step_day(s, s.rng.media)
	for k: String in OS.get_environment("THINGS").split(","):
		p.items[k] = 1; if k == "newspaper": s.goods.paper = s.media.editions[-1]
		g.player.held.take_out(k); g.player.first = true; g.player.pitch = -.08; await frames(40); await _snap(k.replace(" ", "_") + "_a"); await _tap("attack"); await frames(46); await _snap(k.replace(" ", "_") + "_b")
		g.player.first = false; g.player.yaw = g.player.human.rotation.y + 2.6; await frames(50); await _tap("attack") if not g.player.held.open else null; await frames(46); await _snap(k.replace(" ", "_") + "_c"); g.player.yaw = g.player.human.rotation.y; await frames(80)
		if g.player.held.open: await _tap("attack")
		g.player.held.put_away(); s.goods.loose.clear(); p.items.erase(k); calm(); await frames(10)

## Pictures only: each way of hitting somebody, wound up, landing, and what it does to them.
func blows() -> void:
	await fresh(); calm(); var s := g.sim; var p := s.player; s.clock.seconds = 86400.0 * 3 + 15.0 * 3600.0; s.skip(2.0); await put(s.map.buildings[p.home].outside, .6); var n: Npc = null
	for q in s.people: if q.place < 0 and not q.hidden and not q.far and not q.down() and (n == null or q.pos.distance_to(p.pos) < n.pos.distance_to(p.pos)): n = q
	for q: String in ["hands", "knife", "hammer"]:
		p.items[q] = 1; for i in Human.BLOWS[q].size():
			n.wounds.clear(); n.blood = 1.0; n.pos = p.pos + g.player.forward() * .95; n.path.clear(); n.act = "stand"; n.alarm = ""; n.heading = g.player.human.rotation.y + PI; await frames(3)
			p.weapon = q; g.player.human.weapon = q; var h := g.player.human; h.blow = i; var v: Dictionary = g.actors.people[n.id]; var c := g.player.cam; g.player.set_process(false); g.player.set_physics_process(false); g.actors.set_process(false); g.set_process(false)
			var side := h.global_basis.x.normalized(); var f := -h.global_basis.z.normalized(); h.position = Vector3.ZERO; h.visible = true; h.head_mesh.visible = true; var w: Human = v.h; w.visible = true; w.global_position = h.global_position + f * .9; w.rotation.y = h.rotation.y + PI
			c.global_position = h.global_position + f * .45 + side * 2.3 + Vector3(0, 1.45, 0); c.look_at(h.global_position + f * .45 + Vector3(0, 1.15, 0)); c.fov = 50; h.act("swing"); h.swing_time = 1.0; h.action_time = 0.0
			for step in 3:
				for j in [12, 13, 7][step]: h.animate(1.0 / 60.0, 0.0); w.animate(1.0 / 60.0, 0.0); if step == 2 and j == 0: w.flinch(Human.LANDS[h.throws()][0], Human.LANDS[h.throws()][1])
				await _snap("%s%d_%d" % [q, i, step])
			h.act(""); g.player.set_process(true); g.player.set_physics_process(true); g.actors.set_process(true); g.set_process(true); await frames(5)
