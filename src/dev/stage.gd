class_name Stage
## Puts somebody where a deed of each kind can happen. For tests and pictures only.

static func ready(g: Game, kind: String, r: RandomNumberGenerator, plain := false) -> int:
	var sim := g.sim; var pos := kind.get_slice("_", 0); var w := kind.get_slice("_", 1); var pool: Array = sim.people.filter(func(n: Npc) -> bool: return n.alive and not n.gone and not n.down() and n.home >= 0 and n.unit >= 0 and n.home != sim.player.home and n.wounds.is_empty())
	sim.police.units.clear() if plain else null; if w == "fists": w = "hands"
	sim.player.weapon = w; sim.player.rounds = 12; for k: String in ["knife", "hammer", "pistol"]: sim.player.items[k] = 1
	sim.player.stamina = 1.0; sim.player.fatigue = .1; sim.player.stress = .1; sim.player.wounds.clear(); sim.player.blood = 0.0; sim.player.blood_level = 1.0; sim.police.pursuing = false
	for go in 60:
		var n: Npc = pool[r.randi() % pool.size()]; sim._release(n); n.alarm = ""; n.path.clear(); n.speed = 0.0; n.hidden = false; n.ride = {}; n.until = sim.clock.seconds + 9000.0; n.remove_meta("wait")
		var here := Vector3.ZERO; var yaw := 0.0
		if pos == "asleep":
			var b := sim.map.buildings[n.home]; var i := -1
			for k in b.plan.spots.size(): if b.plan.spots[k].t == "bed%d" % n.unit: i = k; break
			if i < 0: continue
			n.pos = sim.map.spot_pos(b, i); n.place = n.home; n.spot = i; n.act = "sleep"; n.pose = "lie"; n.heading = CityMap.heading(b, b.plan.spots[i].f)
			var back := Vector3(sin(n.heading), 0, cos(n.heading)); var best := -9.0
			var free := func(c: Vector3) -> bool:  # on the floor, not in the nightstand
				var k := CityMap.to_local(b, c); return not b.plan.items.any(func(o: Dictionary) -> bool: return o.k not in CityMap.FLAT and absf(k.x - o.u) < o.w * .5 + .26 and absf(k.y - o.v) < o.d * .5 + .26)
			var chest := n.pos + back * .33
			for q in 64:
				var c: Vector3 = chest + Vector3(cos(q * TAU / 16), 0, sin(q * TAU / 16)) * [.85, 1.0, 1.2, 1.36][q / 16]; var how := -float(q / 16)
				if how > best and sim.map.unit_at(b, c) == n.unit and sim.map.barrier(n.pos, c).walls == 0 and sim.map.roomy(c) and free.call(c): here = c; best = how
			if here == Vector3.ZERO: continue
			yaw = atan2(-(n.pos.x - here.x), -(n.pos.z - here.z))
		elif pos == "sit":
			var b: Dictionary = sim.map.benches[r.randi() % sim.map.benches.size()]; n.pos = b.pos; n.place = -1; n.spot = -1; n.act = "bench"; n.pose = "sit"; n.heading = b.f; var f := Vector3(-sin(n.heading), 0, -cos(n.heading)); here = n.pos + f * .95; yaw = n.heading + PI
		else:
			n.pos = Vector3(73.5, 0, r.randf_range(30, 300)) if plain else sim._on_walk(r, sim.map.buildings[r.randi() % sim.map.buildings.size()].door); n.place = -1; n.spot = -1; n.act = "bench"; n.pose = ""; n.heading = r.randf() * TAU; var f := Vector3(-sin(n.heading), 0, -cos(n.heading)); var back := pos != "front"
			here = n.pos + f * (-.85 if back else .85); yaw = n.heading + (0.0 if back else PI)
		sim.player.weapon = "hands"; sim.gripped = n.id; g.player.place(here, yaw); await g.world.settle(here); g.actors.forget()
		for q in 6: await g.get_tree().process_frame
		if not g.actors.people.has(n.id) or n.alarm != "" or n.down(): sim.gripped = -1; continue
		if pos == "down": sim.gripped = -1
		if pos == "down": sim.attack(n.id, "hammer" if not kind.ends_with("hands") else "knife", 1.0, "head"); n.shock = 1.0; n._grade(); n.alarm = ""; for q in 60: await g.get_tree().process_frame
		if pos == "down": var c: Vector3 = g.actors.people[n.id].doll.p[2] if g.actors.people[n.id].doll else n.pos; g.player.place(Vector3(c.x, 0, c.z) - g.player.forward() * .8, g.player.yaw); for q in 3: await g.get_tree().process_frame
		if kind == "front_fists": n.wound("head", "blunt", .08, sim.clock.seconds); n.alarm = "freeze"; n.alarm_t = 0.0
		sim.player.weapon = w; sim.gripped = n.id if pos != "down" else -1; return n.id
	return -1
