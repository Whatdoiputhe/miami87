class_name Police
extends RefCounted
## Beach patrol: call queue, units on the road, scene work, area search and pursuit.

const PRIORITY := {"officer": 0, "shooting": 1, "assault": 1, "body": 2, "suspicious": 4, "noise": 5, "accident": 3, "burglary": 4}
const DRIVE := 13.0

var calls: Array = []   ## {id, kind, pos, time, priority, incident, desc, taken, repeats}
var units: Array = []   ## {id, state, pos, target, t, call, path, route_i, careful, foot}
var ambulance := {"state": "idle", "t": 0.0, "pos": Vector3.ZERO, "patient": -1}
var alert := 0.0        ## real seconds of area search left
var alert_pos := Vector3.ZERO
var alert_desc := {}
var response_log: Array = []
var pursuing := false
var lost_t := 0.0
var last_known := Vector3.ZERO

func setup(rng: RandomNumberGenerator) -> void:
	for i in 5:
		units.append({"id": i, "state": "patrol", "pos": Vector3(CityMap.AVENUES[i % 3].x + 1.8, 0, 40.0 + 62.0 * i), "goal": Vector3.ZERO, "route": [], "t": 0.0, "call": -1, "careful": rng.randf_range(.35, .95), "speed": 0.0, "heading": 0.0, "foot": Vector3.ZERO})

func call_in(sim: CitySim, kind: String, pos: Vector3, incident: int, desc: Dictionary, by: String) -> void:
	for c: Dictionary in calls:
		if c.kind == kind and c.pos.distance_to(pos) < 45.0 and sim.clock.seconds - c.time < 3600.0:
			c.repeats += 1
			if c.desc.is_empty(): c.desc = desc
			return
	calls.append({"id": calls.size(), "kind": kind, "pos": pos, "time": sim.clock.seconds, "priority": PRIORITY.get(kind, 4), "incident": incident, "desc": desc, "taken": -1, "done": false, "repeats": 0, "by": by})
	if incident >= 0 and sim.cases.incidents[incident].reported < 0.0: sim.cases.incidents[incident].reported = sim.clock.seconds
	sim.emit("DISPATCH", pos, {"kind": kind, "desc": desc, "by": by})

static func snap_road(p: Vector3) -> Vector3:
	var best := Vector3.ZERO; var bd := 1e9
	for a in CityMap.AVENUES:
		var q := Vector3(a.x + 1.8, 0, clampf(p.z, CityMap.NORTH, CityMap.SOUTH))
		if q.distance_to(p) < bd: bd = q.distance_to(p); best = q
	return best

## Manhattan route on the street grid.
static func road_route(a: Vector3, b: Vector3) -> Array:
	var from := snap_road(a); var to := snap_road(b)
	if absf(from.x - to.x) < 1.0: return [to]
	var best := 0.0; var bd := 1e9
	for s in CityMap.STREETS:
		var d := absf(from.z - s.z) + absf(to.z - s.z)
		if d < bd: bd = d; best = s.z + 2.0
	return [Vector3(from.x, 0, best), Vector3(to.x, 0, best), to]

func _drive(u: Dictionary, dt: float, v: float) -> bool:
	if u.route.is_empty(): u.speed = 0.0; return true
	var goal: Vector3 = u.route[0]
	var to: Vector3 = goal - u.pos
	var d := to.length()
	u.speed = move_toward(u.speed, v if u.route.size() > 1 or d > 14.0 else maxf(2.5, v * d / 14.0), 5.0 * dt)
	var step: float = u.speed * dt
	if d > .05: u.heading = lerp_angle(u.heading, atan2(-to.x, -to.z), 1.0 - exp(-6.0 * dt))
	if step >= d:
		u.pos = goal; u.route.remove_at(0)
	else: u.pos += to / d * step
	return u.route.is_empty()

func step(sim: CitySim, dt: float, rng: RandomNumberGenerator) -> void:
	var now := sim.clock.seconds
	alert = maxf(0.0, alert - dt)
	_dispatch(sim, rng)
	for u: Dictionary in units:
		u.t -= dt
		match u.state:
			"patrol":
				if _drive(u, dt, 7.0):
					var bias: Vector3 = sim.media.hot_spot if sim.media.pressure > .3 and rng.randf() < .5 else Vector3(CityMap.AVENUES[rng.randi() % 3].x, 0, rng.randf_range(0, 330))
					u.route = road_route(u.pos, bias)
				_eyes(sim, u, dt, rng)
			"enroute":
				if _drive(u, dt, DRIVE * (1.0 - .25 * sim.weather.rain)):
					var c: Dictionary = calls[u.call]
					u.state = "scene"; u.t = 26.0 if c.incident >= 0 else 12.0
					response_log.append({"kind": c.kind, "minutes": (now - c.time) / 60.0, "pos": c.pos})
					u.foot = u.pos
					sim.emit("POLICE_ARRIVE", c.pos, {"unit": u.id, "call": c.id})
					if not c.desc.is_empty(): alert = 90.0; alert_pos = c.pos; alert_desc = c.desc
			"scene":
				u.foot = u.foot.move_toward(calls[u.call].pos, 2.4 * dt)
				_eyes(sim, u, dt, rng)
				if u.t <= 0.0:
					var c: Dictionary = calls[u.call]
					c.done = true
					if c.incident >= 0: sim.work_scene(c.incident, u.careful)
					u.state = "search" if alert > 0.0 else "patrol"; u.t = 60.0; u.call = -1
			"search":
				if _drive(u, dt, 6.0):
					var a := rng.randf() * TAU
					u.route = road_route(u.pos, alert_pos + Vector3(cos(a), 0, sin(a)) * rng.randf_range(20, 110))
				_eyes(sim, u, dt, rng)
				if u.t <= 0.0: u.state = "patrol"
			"pursuit":
				_pursue(sim, u, dt)
	_ambulance(sim, dt)
	if pursuing:
		var seen := false
		for u: Dictionary in units: if u.state == "pursuit" and u.get("sees", false): seen = true
		lost_t = 0.0 if seen else lost_t + dt
		if seen: last_known = sim.player.pos
		if lost_t > 38.0:
			pursuing = false; alert = 120.0; alert_pos = last_known
			for u: Dictionary in units: if u.state == "pursuit": u.state = "search"; u.t = 90.0
			sim.emit("PURSUIT_LOST", last_known, {})

func busy() -> bool:
	if pursuing or alert > 0.0 or ambulance.state != "idle": return true
	for u: Dictionary in units: if u.state != "patrol": return true
	return not calls.is_empty() and calls[-1].taken < 0

func _dispatch(sim: CitySim, rng: RandomNumberGenerator) -> void:
	var open := calls.filter(func(c: Dictionary) -> bool: return c.taken < 0)
	if open.is_empty(): return
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.priority < b.priority if a.priority != b.priority else a.time < b.time)
	for c: Dictionary in open:
		if sim.clock.seconds - c.time < 60.0: continue  # intake and radio time
		var best := -1; var bd := 1e9
		for u: Dictionary in units:
			if u.state in ["patrol", "search"] and u.pos.distance_to(c.pos) < bd: bd = u.pos.distance_to(c.pos); best = u.id
		if best < 0: return
		var u: Dictionary = units[best]
		u.state = "enroute"; u.call = c.id; u.route = road_route(u.pos, c.pos); c.taken = best
		sim.emit("UNIT_SENT", u.pos, {"unit": best, "kind": c.kind})

## Police notice what anyone would, plus anyone matching the radioed description.
func _eyes(sim: CitySim, u: Dictionary, dt: float, rng: RandomNumberGenerator) -> void:
	var p := sim.player
	if p.inside_car and alert <= 0.0 and not p.wanted: return
	var eye: Vector3 = u.foot if u.state == "scene" else u.pos
	var d := eye.distance_to(p.pos)
	if d > 55.0: return
	var light := sim.light(p.pos)
	var q := Senses.view_quality(d, light, sim.weather.rain, 0.0, 1.0)
	if q <= .08 or not sim.map.barrier(eye, p.pos).clear: return
	var reason := ""
	if p.dragging >= 0: reason = "body"
	elif p.weapon_out and p.weapon != "hands": reason = "weapon"
	elif p.blood > .3 and q > .3: reason = "blood"
	elif p.wanted and q > .22: reason = "warrant"
	elif alert > 0.0 and not alert_desc.is_empty() and p.pos.distance_to(alert_pos) < 130.0:
		if sim.match_desc(alert_desc, p.attrs()) > .72 and rng.randf() < dt * .35 * q: reason = "description"
	elif p.running and alert > 0.0 and rng.randf() < dt * .1: reason = "running"
	if reason == "": return
	if reason in ["description", "running"]:
		if sim.clock.seconds - p.last_stop < 5400.0: return
		p.last_stop = sim.clock.seconds
		sim.emit("STOPPED", eye, {"unit": u.id, "reason": reason})
	else: begin_pursuit(sim, reason)

func begin_pursuit(sim: CitySim, reason: String) -> void:
	last_known = sim.player.pos; lost_t = 0.0
	if not pursuing: sim.emit("PURSUIT", sim.player.pos, {"reason": reason})
	pursuing = true
	for u: Dictionary in units:
		if u.state != "pursuit" and u.pos.distance_to(sim.player.pos) < 190.0:
			u.state = "pursuit"; u.foot = u.pos; u.sees = true; u.on_foot = false

func _pursue(sim: CitySim, u: Dictionary, dt: float) -> void:
	var p := sim.player
	var eye: Vector3 = u.foot if u.get("on_foot", false) else u.pos
	var d := eye.distance_to(p.pos)
	u.sees = d < Senses.figure_range(sim.light(p.pos), sim.weather.rain) + 6.0 and sim.map.barrier(eye, p.pos).clear
	var goal: Vector3 = p.pos if u.sees else last_known
	if u.get("on_foot", false):
		u.repath = u.get("repath", 0.0) - dt
		if u.repath <= 0.0:
			u.repath = .7
			u.trail = Array(sim.map.route(u.foot, goal)) if not u.sees or sim.map.building_at(p.pos) >= 0 else [goal]
		if not u.trail.is_empty():
			var to: Vector3 = u.trail[0] - u.foot; to.y = 0
			if to.length() > .1: u.heading = lerp_angle(u.heading, atan2(-to.x, -to.z), 1.0 - exp(-8.0 * dt))
			u.speed = 5.1
			u.foot = u.foot.move_toward(u.trail[0], 5.1 * dt)
			if u.foot.distance_to(u.trail[0]) < .3 and u.trail.size() > 1: u.trail.remove_at(0)
		if d < 1.7 and not p.inside_car: p.caught_t += dt
		if p.inside_car and u.foot.distance_to(p.pos) > 30.0: u.on_foot = false
	else:
		if u.route.is_empty() or u.t <= 0.0: u.route = road_route(u.pos, goal); u.t = 2.0
		_drive(u, dt, 19.0 if p.inside_car else 15.0)
		if snap_road(goal).distance_to(u.pos) < 16.0 and not p.inside_car: u.on_foot = true; u.foot = u.pos; u.trail = []; u.repath = 0.0
		if p.inside_car and u.pos.distance_to(p.pos) < 6.0 and p.speed < 1.5: p.caught_t += dt

func _ambulance(sim: CitySim, dt: float) -> void:
	var a := ambulance
	a.t -= dt
	match a.state:
		"idle":
			for n in sim.people:
				if n.alive and not n.gone and n.down() and n.incident >= 0 and sim.cases.incidents[n.incident].reported >= 0.0 and n.stash == "":
					a.state = "coming"; a.patient = n.id; a.t = 18.0 + n.pos.distance_to(Vector3(-20, 0, 270)) / 14.0
					sim.emit("AMBULANCE", n.pos, {}); break
		"coming":
			if a.t <= 0.0: a.state = "treating"; a.t = 9.0
		"treating":
			if a.t <= 0.0:
				var n := sim.people[a.patient]
				a.state = "idle"
				if n.alive:
					n.gone = true; n.hidden = true; n.found = true
					n.until = sim.clock.seconds + 86400.0 * 4.0
					if n.blood > .46: sim.survivor(n)
					else: n.alive = false; n.died = sim.clock.seconds
