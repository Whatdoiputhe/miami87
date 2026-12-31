class_name Police
extends RefCounted
## Beach patrol: call queue, units on the road, scene work, area search and pursuit.

const PRIORITY := {"officer": 0, "shooting": 1, "assault": 1, "body": 2, "suspicious": 4, "noise": 5, "accident": 3, "burglary": 4}
const DRIVE := 13.0

var pairs := 0          ## times two cars went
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
	for i in BEATS.size():
		units.append({"id": i, "beat": BEATS[i], "force": "city" if i > 4 else "beach", "state": "patrol", "pos": Vector3.ZERO, "goal": Vector3.ZERO, "route": [], "t": 0.0, "call": -1, "careful": rng.randf_range(.35, .95), "speed": 0.0, "heading": 0.0, "foot": Vector3.ZERO})
		units[i].pos = snap_road(_beat(units[i], rng))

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
	var r := CityMap.on_road(p); return r.pos + (Vector3(1.8, 0, 0) if r.span.axis == 0 else Vector3(0, 0, 1.8))

static func road_route(a: Vector3, b: Vector3) -> Array: return CityMap.drive(a, b)

## Two departments share this city, and a bay between them. Each works its own side.
const BEATS := ["South Beach", "South Beach", "South Beach", "Flamingo", "Alton Road", "Downtown", "Downtown", "Overtown", "Little Havana", "Little Havana", "Brickell"]
static func force_at(p: Vector3) -> String: return "city" if CityMap.mainland(p) else "beach"

func _beat(u: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	for a: Array in CityData.AREAS: if a[0] == u.beat: return Vector3(rng.randf_range(maxf(a[1], CityMap.WEST), minf(a[2], 85.0)), 0, rng.randf_range(maxf(a[3], -220.0), minf(a[4], 540.0)) if u.force == "city" else rng.randf_range(-110.0, 440.0))
	return u.pos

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
					var bias: Vector3 = sim.media.hot_spot if sim.media.pressure > .3 and rng.randf() < .5 and force_at(sim.media.hot_spot) == u.force else _beat(u, rng)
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
				var at_: Vector3 = calls[u.call].pos; if CityMap.aloft(at_) != CityMap.aloft(u.foot): u.foot = sim.map.lift(sim.map.buildings[sim.map.building_at(at_)]) if sim.map.building_at(at_) >= 0 else at_  # up in the elevator
				u.foot = u.foot.move_toward(at_, 2.4 * dt)
				_eyes(sim, u, dt, rng)
				if u.t <= 0.0:
					var c: Dictionary = calls[u.call]
					c.done = true
					if c.incident >= 0: sim.work_scene(c.incident, u.careful)
					u.state = "search" if alert > 0.0 else "patrol"; u.t = 60.0; u.call = -1
			"search":
				if _drive(u, dt, 6.0):
					var a := rng.randf() * TAU
					u.route = road_route(u.pos, CityMap.ground(alert_pos) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(20, 110))
				_eyes(sim, u, dt, rng)
				if u.t <= 0.0: u.state = "patrol"
			"post":
				if _drive(u, dt, DRIVE * .8): u.foot = u.pos + Vector3(1.9, 0, 1.2); _eyes(sim, u, dt, rng)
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
			if u.force == force_at(c.pos) and u.state in ["patrol", "search"] and u.pos.distance_to(CityMap.ground(c.pos)) < bd: bd = u.pos.distance_to(CityMap.ground(c.pos)); best = u.id
		if best < 0: continue
		var u: Dictionary = units[best]
		u.state = "enroute"; u.call = c.id; u.route = road_route(u.pos, c.pos); c.taken = best
		sim.emit("UNIT_SENT", u.pos, {"unit": best, "kind": c.kind})
		if c.priority <= 2 and sim.media.ways.gun > .22:  # two cars at a time now
			var two := -1; bd = 1e9
			for v: Dictionary in units:
				if v.id != best and v.force == u.force and v.state == "patrol" and v.pos.distance_to(CityMap.ground(c.pos)) < bd: bd = v.pos.distance_to(CityMap.ground(c.pos)); two = v.id
			if two >= 0: units[two].state = "enroute"; units[two].call = c.id; units[two].route = road_route(units[two].pos, c.pos); pairs += 1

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
	elif alert > 0.0 and not alert_desc.is_empty() and CityMap.ground(p.pos).distance_to(CityMap.ground(alert_pos)) < 130.0:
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
		if u.state != "pursuit" and u.pos.distance_to(CityMap.ground(sim.player.pos)) < 190.0:
			u.state = "pursuit"; u.foot = u.pos; u.sees = true; u.on_foot = false

func _pursue(sim: CitySim, u: Dictionary, dt: float) -> void:
	var p := sim.player
	var eye: Vector3 = u.foot if u.get("on_foot", false) else u.pos
	var d := eye.distance_to(p.pos)
	u.sees = d < Senses.figure_range(sim.light(p.pos), sim.weather.rain) + 6.0 and sim.map.barrier(eye, p.pos).clear
	var goal: Vector3 = p.pos if u.sees else last_known
	if u.get("on_foot", false):
		# He has a belt, a radio and forty pounds of breakfast: one good sprint, then he is a man walking fast.
		var wind: float = u.get("wind", 1.0)
		u.repath = u.get("repath", 0.0) - dt
		if u.sees: u.hunt = 0.0
		elif u.foot.distance_to(goal) < 2.0 or u.get("hunt", 0.0) > 0.0: u.hunt = u.get("hunt", 0.0) + dt
		if u.repath <= 0.0:
			u.repath = .7
			if u.sees: u.trail = Array(sim.map.route(u.foot, goal)) if sim.map.building_at(p.pos) >= 0 or sim.map.building_at(u.foot) >= 0 else [goal]
			elif u.get("hunt", 0.0) <= 0.0: u.trail = Array(sim.map.route(u.foot, goal))
			elif u.trail.is_empty() or u.trail.size() == 1 and u.foot.distance_to(u.trail[0]) < .5: u.trail = Array(sim.map.route(u.foot, _look(sim, u)))
		if not u.trail.is_empty():
			var to: Vector3 = u.trail[0] - u.foot; to.y = 0
			if to.length() > .1: u.heading = lerp_angle(u.heading, atan2(-to.x, -to.z), 1.0 - exp(-8.0 * dt))
			var v := 1.9 if u.get("hunt", 0.0) > 0.0 else lerpf(3.3, 5.5, smoothstep(0.0, .5, wind))
			if u.get("hunt", 0.0) > 0.0 and int(u.hunt * .6 + u.id) % 4 == 3: v = 0.0  # he stops, and listens
			u.speed = v; u.wind = clampf(wind + (-dt / 24.0 if v > 3.0 else dt / 40.0), 0.0, 1.0)
			u.foot = u.foot.move_toward(u.trail[0], v * dt) if CityMap.aloft(u.foot) == CityMap.aloft(u.trail[0]) else u.trail[0]
			if u.foot.distance_to(u.trail[0]) < .3 and u.trail.size() > 1: u.trail.remove_at(0)
		else: u.speed = 0.0
		if d < 1.7 and not p.inside_car: p.caught_t += dt
		if p.inside_car and u.foot.distance_to(p.pos) > 30.0: u.on_foot = false
	else:
		if u.route.is_empty() or u.t <= 0.0: u.route = road_route(u.pos, goal); u.t = 2.0
		_drive(u, dt, 19.0 if p.inside_car else 15.0)
		if snap_road(goal).distance_to(u.pos) < 16.0 and not p.inside_car: u.on_foot = true; u.foot = u.pos; u.trail = []; u.repath = 0.0; u.hunt = 0.0; u.wind = 1.0
		if p.inside_car and u.pos.distance_to(p.pos) < 6.0 and p.speed < 1.5: p.caught_t += dt

## He has lost sight of somebody. Where would he look next? The room he saw them go into, the hall, behind, across the street.
## Not through a stranger's locked door: he did not see which one.
func _look(sim: CitySim, u: Dictionary) -> Vector3:
	var rng: RandomNumberGenerator = sim.rng.police; var i := sim.map.building_at(last_known); var a := rng.randf_range(0.0, TAU); var out := last_known + Vector3(cos(a), 0, sin(a)) * rng.randf_range(5.0, 22.0)
	if i < 0: return out if sim.map.building_at(out) < 0 else last_known
	var b: Dictionary = sim.map.buildings[i]; var unit := sim.map.unit_at(b, last_known); var room := []
	for k in b.plan.spots.size():
		var at := sim.map.spot_pos(b, k)
		if sim.map.unit_at(b, at) == unit: room.append(at)
	if rng.randf() < .3 or room.is_empty(): return CityMap.local(b, b.width * rng.randf_range(.2, .8), b.depth + 1.5) if not b.has("tower") and rng.randf() < .5 else b.outside
	return room[rng.randi() % room.size()]

func _ambulance(sim: CitySim, dt: float) -> void:
	var a := ambulance
	a.t -= dt
	match a.state:
		"idle":
			if a.t > -2.0: return
			a.t = 0.0
			for n in sim.people:
				if not n.alive and not n.gone and n.incident >= 0 and n.stash == "" and sim.cases.incidents[n.incident].get("scene_done", false) and n.pos.distance_to(sim.cases.incidents[n.incident].pos) < 25.0: sim.claim(n.incident); break  # he died while they stood there
				if n.alive and not n.gone and n.down() and n.incident >= 0 and sim.cases.incidents[n.incident].reported >= 0.0 and n.stash == "":
					a.state = "coming"; a.patient = n.id; a.t = 18.0 + CityMap.ground(n.pos).distance_to(Vector3(-810, 0, 180) if CityMap.mainland(n.pos) else Vector3(-20, 0, 270)) / 14.0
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
