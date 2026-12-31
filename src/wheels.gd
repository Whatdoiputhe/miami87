class_name Wheels
extends RefCounted
## Other people's cars, as far as his hands are concerned.

var g: Game
const RUN := ["Get out! Get out of the car!"]
const DRIVER := ["Okay! Okay! Take it! Take it!", "Please. Please, my bag's in there.", "Don't hurt me. The keys are in it. Don't hurt me.", "What are you— hey! HEY!"]
const LOCKED := ["The button goes down. The car goes forward.", "They saw me coming. They don't even look at me as they go.", "The door doesn't open. A face, and then the whole car, leaving."]

## What stands near enough to have a hand on it.
func look(t: Taking) -> void:
	var sim := g.sim; var here := g.player.position
	if CityMap.aloft(here) or sim.map.building_at(sim.player.pos) >= 0: return
	for key: String in g.actors.cars:
		var c: Dictionary = g.actors.cars[key]; if (c.node.position as Vector3).distance_squared_to(here) > 14.0: continue
		var l: Vector3 = c.node.to_local(here); var w: float = CarArt.TYPES[c.type].w if CarArt.TYPES.has(c.type) else 0.0; if w == 0.0 or c.type in ["police", "ambulance", "bus"] or absf(l.x) > w * .5 + .95 or absf(l.z) > 1.9: continue
		var at: Vector3 = c.node.global_transform * Vector3(signf(l.x) * w * .5, 1.0, -.1)
		if key[0] == "p": t.want("Break into the %s" % Motor.NAME.get(c.type, "car"), at, pry.bind(int(key.substr(1)), c), .15)
		elif key[0] == "t" and l.x < .2:
			var q := _traffic(int(key.substr(1))); if not q.is_empty() and q.v < 1.2 and not q.has("key"): t.want("Pull the driver out", at, pull.bind(q, c), -.4)

func _traffic(id: int) -> Dictionary:
	for c: Dictionary in g.sim.traffic.cars: if c.id == id: return c
	return {}

func _mine(r: Dictionary) -> void:
	g.sim.motor.swap(g.sim, r); _sit(0.0)
## The rides he has left about: these he just gets into.
func offers(here: Vector3) -> void:
	for r: Dictionary in g.sim.motor.rides:
		if r.pos.distance_to(CityMap.flat(here)) < 2.9: g._add("Drive the %s" % Motor.NAME.get(r.type, "car") if not r.own else "Drive my own car", r.pos + Vector3(0, .8 + StreetArt.ground(here), 0), _mine.bind(r))

func _sit(cold: float) -> void:
	var p := g.player; p.paint_car(); var st := g.sim.player; p.car.position = Vector3(st.car_pos.x, StreetArt.ground(st.car_pos), st.car_pos.z); p.car.rotation.y = st.car_heading; g.actors.settle_cars(); p.enter_car(cold)

func pry(i: int, c: Dictionary) -> void:
	var sim := g.sim; var hammer := sim.goods.has(sim.player, "hammer"); var r: RandomNumberGenerator = sim.rng.world; var open := Unease.mark(i, 7) < .22; var at: Vector3 = c.node.position; var yaw: float = c.node.rotation.y; var type: String = c.type; var color: int = g.actors.parked[i][3]
	var done := func() -> void:
		if not g.actors.cars.has("p%d" % i): return
		if hammer and not open: Sound.at("glass", at + Vector3(0, 1, 0), 2.0, 1.0, 10.0); sim.disturb("break_in", sim.player.pos, 82.0, -1, true, -1)
		if not sim.player.gloves: sim.trace("print", at, -1, .3, {"owner": -1})
		_seen(at)
		var keys := r.randf() < .16; sim.motor.take_parked(sim, i, type, color, at, yaw); _sit(0.0 if keys else 4.5); sim.player.stress = minf(1.0, sim.player.stress + .10)
		g.hud.say("", "Behind the visor. People are so trusting." if keys else "Under the dash. Red to red.", 3.0); g.hint("stolen", "When the owner notices, the police get the plate and the color. Paint it, change the plates at a garage, sell it for parts there after dark, or leave it somewhere.", 9.0)
	if open: g.hud.note("It isn't even locked.", 2.0); g.taking.begin("Getting in", .7, done, "cloth", 30.0)
	else: g.taking.begin("One look around, then the window" if hammer else "Working the lock with a coat hanger", 1.3 if hammer else 7.5, done, "cloth" if hammer else "door_locked", 36.0)

## Whoever happens to be looking at a man in somebody else's car.
func _seen(at: Vector3) -> void:
	var sim := g.sim; var r: RandomNumberGenerator = sim.rng.witness
	for n in sim.people:
		if n.far or n.hidden or n.down() or n.alarm != "" or n.pos.distance_to(at) > 30.0 or not sim.sees(n, at) or r.randf() > .10 + .30 * n.suspicion: continue
		sim.remember(n, "thief", at, Senses.observe(r, sim.player.attrs(), .55, .2, false, sim.light(at)), .55, .2, -1); n.glance = 4.0
		if r.randf() < .3 + .6 * n.civic: sim._start_call(n, "theft", at)
		return

func pull(q: Dictionary, c: Dictionary) -> void:
	var sim := g.sim; var p := sim.player; var r: RandomNumberGenerator = sim.rng.people; var node: Node3D = c.node; var door: Vector3 = node.global_transform * Vector3(-1.75, 0, -.1); g.player.human.use()
	var odds: float = .30 + (.55 if p.weapon == "pistol" else .25 if p.weapon != "hands" else 0.0) - .25 * sim.media.ways.ride - .15 * sim.fear_at(p.pos) + (.10 if sim.clock.daylight() > .4 else 0.0)
	Sound.at("car_door", node.position, -1.0); sim.disturb("struggle", p.pos, 74.0, -1, true, -1); p.stress = minf(1.0, p.stress + .18)
	if r.randf() > odds:
		q.v = maxf(q.v, 5.5); q["wait"] = 0.0; g.hud.say("", LOCKED[r.randi() % LOCKED.size()], 3.0); sim.police.call_in(sim, "suspicious", p.pos, -1, Senses.observe(sim.rng.witness, p.attrs(), .5, .5, p.weapon != "hands", sim.light(p.pos)), "a driver"); return
	var key := "t%d" % q.id; var n := sim.motor.pull_out(sim, q, door)
	if g.actors.cars.has(key): g.actors.cars[key].node.queue_free(); g.actors.cars.erase(key)
	if n: g.hud.say("The driver", DRIVER[r.randi() % DRIVER.size()], 3.0); Sound.voice(n.sex, door + Vector3(0, 1.5, 0), 6.0)
	_sit(0.0); g.hint("stolen", "When the owner notices, the police get the plate and the color. Paint it, change the plates at a garage, sell it for parts there after dark, or leave it somewhere.", 9.0)

## A man under a lift who has not looked at the car, and will not.
func garage(b: Dictionary) -> Array:
	var sim := g.sim; var p := sim.player; var near := p.car_pos.distance_to(CityMap.flat(b.door)) < 45.0; var m := sim.motor; var night := sim.clock.hour() > 17.0 or sim.clock.hour() < 9.0; var o := []
	o.append(g._buy("gas", 9.0 * sim.dear(), "Fill it up", b, func() -> void: p.gas = 1.0, p.gas > .92 or not near))
	o.append(g._buy("repair", 35.0 + 120.0 * p.car_damage, "Beat the dents out", b, func() -> void: p.car_damage = 0.0; g.player.paint_car(), p.car_damage < .05 or not near))
	for k: Array in [[7, "gray"], [1, "black"], [3, "blue"]]: if k[0] != p.car_color: o.append(g._buy("paint", sim.price("paint"), "Paint it " + k[1], b, func() -> void: p.car_color = k[0]; m.cur.painted = true; g.player.paint_car(), not near))
	if m.cur.stolen:
		o.append(g._buy("plates", 45.0, "Another set of plates, no questions", b, func() -> void: m.cur.plates += 1, not near or m.cur.plates > 0))
		o.append({"text": "Sell it for parts   $%.0f" % snappedf(Motor.PARTS.get(p.car_type, 150.0) * sim.dear() * (1.0 - .5 * p.car_damage), 5.0), "off": not near or not night or p.trunk.size() > 0 or p.seat >= 0, "fn": func() -> void: m.sell(sim); g.player.paint_car(); g.player.car.position = Vector3(p.car_pos.x, StreetArt.ground(p.car_pos), p.car_pos.z); g.player.car.rotation.y = p.car_heading; g.hud.say("The mechanic", "What car?", 3.0)})
	return o
