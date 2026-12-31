class_name Police
extends RefCounted
## Two departments: a call queue, cars that are in the traffic like everybody else's, and officers who are people. They know
## what they were told and what they can see. Everything here runs on the time the player feels, not on the city's clock:
## somebody has to get to a phone, somebody has to answer it, and somebody has to drive there.

const PRIORITY := {"officer": 0, "shooting": 1, "assault": 1, "body": 2, "suspicious": 4, "noise": 5, "accident": 3, "burglary": 4, "theft": 5, "carjack": 1}
## Seconds between hanging up and a car being given it.
const RADIO := [[5.0, 12.0], [24.0, 50.0], [30.0, 65.0], [45.0, 90.0], [70.0, 170.0], [100.0, 260.0]]
const DRIVE := 11.0        ## metres a second across town, lights and corners and all, when nobody is watching it happen
const WALK := 1.55; const JOG := 2.9
const MEDIC := 50          ## the ambulance's key in the traffic; patrol cars use their own number

var pairs := 0             ## times two cars went
var calls: Array = []      ## {id, kind, pos, time, priority, incident, desc, taken, done, repeats, by, who, vague, age, hold}
var units: Array = []      ## {id, beat, force, state, pos, heading, speed, t, call, careful, cops}
var scenes := {}           ## call id -> what is going on there
var ambulance := {"state": "idle", "t": 0.0, "pos": Vector3.ZERO, "patient": -1, "medics": [], "gurney": {}}
var alert := 0.0           ## real seconds of area search left
var alert_pos := Vector3.ZERO
var alert_desc := {}
var response_log: Array = []
var pursuing := false
var lost_t := 0.0
var last_known := Vector3.ZERO
var stats := {"unfounded": 0, "found": 0, "asked": 0}

func setup(rng: RandomNumberGenerator) -> void:
	for i in BEATS.size():
		units.append({"id": i, "beat": BEATS[i], "force": "city" if i > 4 else "beach", "state": "patrol", "pos": Vector3.ZERO, "t": 0.0, "call": -1, "careful": rng.randf_range(.35, .95), "speed": 0.0, "heading": 0.0, "cops": [], "route": []})
		units[i].pos = snap_road(_beat(units[i], rng))

## Somebody rang. vague: they only heard something, and this is about where they think it was.
func call_in(sim: CitySim, kind: String, pos: Vector3, incident: int, desc: Dictionary, by: String, vague := false, who := -1) -> void:
	for c: Dictionary in calls.slice(-12):
		if incident >= 0 and c.incident == incident and c.done and c.has("came"): return  # they have been, and gone
		if (c.kind == kind or c.priority <= 5 and PRIORITY.get(kind, 4) <= 5 and c.pos.distance_to(pos) < 45.0) and c.pos.distance_to(pos) < 60.0 and (sim.clock.seconds - c.time < 3600.0 or scenes.has(c.id) or c.taken < 0) and not c.done:
			c.repeats += 1; c.hold = maxf(RADIO[c.priority][0], c.hold * .85)
			if c.desc.is_empty(): c.desc = desc
			if PRIORITY.get(kind, 4) < c.priority: c.priority = PRIORITY[kind]; c.kind = kind; c.hold = minf(c.hold, c.age + sim.rng.police.randf_range(RADIO[c.priority][0], RADIO[c.priority][1])); _upgraded(sim, c)
			if incident >= 0 and c.incident < 0: c.incident = incident; c.pos = pos; c.vague = false; _reported(sim, incident)
			return
	var p: int = PRIORITY.get(kind, 4)
	calls.append({"id": calls.size(), "kind": kind, "pos": pos, "time": sim.clock.seconds, "priority": p, "incident": incident, "desc": desc, "taken": -1, "done": false, "repeats": 0, "by": by, "who": who, "vague": vague, "age": 0.0, "hold": sim.rng.police.randf_range(RADIO[p][0], RADIO[p][1])})
	if incident >= 0: _reported(sim, incident)
	sim.emit("DISPATCH", pos, {"kind": kind, "desc": desc, "by": by})

func _reported(sim: CitySim, incident: int) -> void:
	if sim.cases.incidents[incident].reported < 0.0: sim.cases.incidents[incident].reported = sim.clock.seconds
func _upgraded(sim: CitySim, c: Dictionary) -> void:  # it was a noise when they set off
	for u: Dictionary in units: if u.state == "enroute" and u.call == c.id: sim.traffic.send(_car(sim, u), c.pos, c.priority <= 2)

static func snap_road(p: Vector3) -> Vector3:
	var r := CityMap.on_road(p); return r.pos + (Vector3(1.8, 0, 0) if r.span.axis == 0 else Vector3(0, 0, 1.8))

static func road_route(a: Vector3, b: Vector3) -> Array: return CityMap.drive(a, b)

## Two departments share this city, and a bay between them. Each works its own side.
const BEATS := ["South Beach", "South Beach", "South Beach", "Flamingo", "Alton Road", "Downtown", "Downtown", "Overtown", "Little Havana", "Little Havana", "Brickell"]
static func force_at(p: Vector3) -> String: return "city" if CityMap.mainland(p) else "beach"

func _beat(u: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	for a: Array in CityData.AREAS: if a[0] == u.beat: return Vector3(rng.randf_range(maxf(a[1], CityMap.WEST), minf(a[2], 85.0)), 0, rng.randf_range(maxf(a[3], -220.0), minf(a[4], 540.0)) if u.force == "city" else rng.randf_range(-110.0, 440.0))
	return u.pos

## Its car, in the traffic. Made again after a night has been skipped.
func _car(sim: CitySim, u: Dictionary) -> Dictionary:
	var c := sim.traffic.keyed(u.id)
	if c.is_empty():
		c = sim.traffic.summon(sim.rng.traffic, u.id, u.pos, "police", int(u.force == "city"))
		if not c.is_empty() and u.state in ["scene", "post"]: c.lat = sim.traffic.lanes[c.lane].room; c.lat_to = c.lat; c.still = true; c.v = 0.0
	return c

func step(sim: CitySim, dt: float, rng: RandomNumberGenerator) -> void:
	alert = maxf(0.0, alert - dt)
	_dispatch(sim, dt, rng)
	if sim.coarse: _coarse(sim, dt, rng); return
	if units.is_empty(): for i in BEATS.size(): if not sim.traffic.keyed(i).is_empty(): sim.traffic.leave(i)
	for u: Dictionary in units:
		var c := _car(sim, u); if c.is_empty(): continue
		u.pos = c.pos; u.heading = c.heading; u.speed = c.v; u.t -= dt
		match u.state:
			"patrol":
				if not u.cops.is_empty(): _back(sim, u, "patrol"); continue
				if c.get("hot", false) or not c.has("goal") and not sim.traffic.arrived(c): sim.traffic.send(c, _next(sim, u, rng), false, 9.0)
				elif sim.traffic.arrived(c):  # sits a while, watches the street go by
					if u.t < -30.0: u.t = rng.randf_range(4.0, 26.0)
					elif u.t <= 0.0: sim.traffic.send(c, _next(sim, u, rng), false, 9.0); u.t = 0.0
				_eyes(sim, u, dt, rng)
			"enroute":
				var q: Dictionary = calls[u.call]
				if not u.cops.is_empty(): u.after = "enroute"; if not _board(sim, u, dt): continue
				if u.t > 0.0: continue  # finishing his coffee
				if not c.has("goal") and not sim.traffic.arrived(c) or not u.get("sent", false): sim.traffic.send(c, q.pos, q.priority <= 2, 0.0 if q.priority <= 2 else 12.0); u.sent = true
				if sim.traffic.arrived(c) or u.t < -240.0 and c.v < 1.0: _on_scene(sim, u, q)
			"scene":
				_eyes(sim, u, dt, rng)
			"back":
				if _board(sim, u, dt): u.state = u.after; u.sent = false; if u.state == "patrol": u.t = 0.0; c.erase("goal"); c.still = false; c.lat_to = 0.0
			"search":
				if not u.cops.is_empty(): _back(sim, u, "search"); continue
				if not c.has("goal") or c.get("hot", false):
					var a := rng.randf() * TAU; sim.traffic.send(c, CityMap.ground(alert_pos) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(20, 110), false, 6.5)
				_eyes(sim, u, dt, rng)
				if u.t <= 0.0: u.state = "patrol"
			"post":
				if u.get("post", Vector3.INF) != Vector3.INF: sim.traffic.send(c, u.post, false); u.post = Vector3.INF
				elif sim.traffic.arrived(c):
					if u.cops.is_empty(): _out(sim, u, 1); u.cops[0].trail = [u.cops[0].pos + Vector3(1.2, 0, 1.2)]
					_walk(sim, u.cops[0], dt); _eyes(sim, u, dt, rng)
			"pursuit":
				_pursue(sim, u, c, dt)
	for id: int in scenes.keys(): _scene(sim, scenes[id], dt, rng)
	_ambulance(sim, dt)
	if pursuing:
		var seen := false
		for u: Dictionary in units: if u.state == "pursuit" and u.get("sees", false): seen = true
		var there := units.any(func(u: Dictionary) -> bool: return u.state == "pursuit" and u.pos.distance_to(last_known) < 75.0)
		lost_t = 0.0 if seen else lost_t + dt * (1.0 if there else .3)  # nobody gives up on the way there
		if seen: last_known = sim.player.pos
		if lost_t > 38.0:
			pursuing = false; alert = 120.0; alert_pos = last_known
			for u: Dictionary in units: if u.state == "pursuit": _back(sim, u, "search"); u.t = 90.0
			sim.emit("PURSUIT_LOST", last_known, {})

## Before a night is skipped: the cars come off the road, and are found somewhere else afterwards.
func off_road(sim: CitySim) -> void: for u: Dictionary in units: sim.traffic.leave(u.id); u.sent = false
	
func _next(sim: CitySim, u: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	return sim.media.hot_spot if sim.media.pressure > .3 and rng.randf() < .5 and force_at(sim.media.hot_spot) == u.force else _beat(u, rng)

func busy() -> bool:
	if pursuing or alert > 0.0 or ambulance.state != "idle": return true
	for u: Dictionary in units: if u.state != "patrol": return true
	return not calls.is_empty() and calls[-1].taken < 0

func _dispatch(sim: CitySim, dt: float, rng: RandomNumberGenerator) -> void:
	var open := []
	for i in range(calls.size() - 1, maxi(-1, calls.size() - 40), -1): if calls[i].taken < 0 and not calls[i].done: open.append(calls[i]); calls[i].age += dt
	if open.is_empty(): return
	open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.priority < b.priority if a.priority != b.priority else a.time < b.time)
	for c: Dictionary in open:
		if c.age < c.hold: continue  # somebody is writing it on a card
		var u := _nearest(c.pos); if u.is_empty(): continue
		c.taken = u.id; _give(sim, u, c, rng); sim.emit("UNIT_SENT", u.pos, {"unit": u.id, "kind": c.kind})
		if c.priority <= 1 and c.kind in ["shooting", "officer"] or c.priority <= 2 and sim.media.ways.gun > .22: _second(sim, c, rng)  # two cars at a time now

func _nearest(p: Vector3, skip := -1) -> Dictionary:
	var best := {}; var bd := 1e9
	for u: Dictionary in units:
		var d: float = u.pos.distance_to(CityMap.ground(p)); if u.id != skip and u.force == force_at(p) and u.state in ["patrol", "search"] and d < bd: bd = d; best = u
	return best

func _second(sim: CitySim, c: Dictionary, rng: RandomNumberGenerator) -> void:
	var u := _nearest(c.pos, c.taken); if not u.is_empty(): _give(sim, u, c, rng); pairs += 1

func _give(sim: CitySim, u: Dictionary, c: Dictionary, rng: RandomNumberGenerator) -> void:
	u.state = "enroute"; u.call = c.id; u.sent = false; u.t = rng.randf_range(3.0, 14.0)
	if sim.coarse: u.t += u.pos.distance_to(CityMap.ground(c.pos)) * 1.3 / DRIVE

## --- arriving, looking, finding ---
func _on_scene(sim: CitySim, u: Dictionary, c: Dictionary) -> void:
	u.state = "scene"; u.t = 0.0
	if not c.has("came"):
		c.came = true; response_log.append({"kind": c.kind, "minutes": (sim.clock.seconds - c.time) / CitySim.SCALE / 60.0, "pos": c.pos}); sim.emit("POLICE_ARRIVE", c.pos, {"unit": u.id, "call": c.id})
		if not c.desc.is_empty(): alert = 90.0; alert_pos = c.pos; alert_desc = c.desc
	if not scenes.has(c.id): scenes[c.id] = {"call": c.id, "inc": c.incident, "pos": _reach(sim, c.pos), "stage": "look", "clock": 0.0, "tape": [], "up": 0, "asked": [], "looked": 0, "body": -1, "seen": [], "worked": false, "careful": u.careful}
	var h := sim.clock.hour(); _out(sim, u, 2 if h > 20.0 or h < 6.0 else 1)

## Where an officer can stand: a stranger's flat is behind its door.
func _reach(sim: CitySim, p: Vector3) -> Vector3:
	var b := sim.map.building_at(p); if b < 0: return sim.map.off_path(p) if not CityMap.aloft(p) else p
	return p

func _out(sim: CitySim, u: Dictionary, n: int) -> void:
	var f := Vector3(-sin(u.heading), 0, -cos(u.heading)); var r := Vector3(-f.z, 0, f.x); u.cops = []
	for i in n: u.cops.append({"of": u.id, "i": i, "pos": CityMap.ground(u.pos) + r * (1.55 if i else -1.55) + f * .2, "heading": u.heading + (-PI * .5 if i else PI * .5), "speed": 0.0, "v": WALK, "trail": [], "look": null, "act": "", "job": "", "t": 0.0, "wait": .8 + i * .5})
	sim.emit("CAR_DOOR", u.pos, {})

## One officer on foot. Turns to where he is going, then goes there: never sideways.
func _walk(sim: CitySim, k: Dictionary, dt: float) -> bool:
	if k.wait > 0.0: k.wait -= dt; k.speed = 0.0; return false
	var want := 0.0; var yaw: float = k.heading
	while not k.trail.is_empty() and (Vector2(k.trail[0].x - k.pos.x, k.trail[0].z - k.pos.z).length() < .22 and absf(k.trail[0].y - k.pos.y) < .6 or CityMap.aloft(k.trail[0]) != CityMap.aloft(k.pos)):
		if CityMap.aloft(k.trail[0]) != CityMap.aloft(k.pos): k.pos = k.trail[0]  # the elevator
		k.trail.pop_front()
	if not k.trail.is_empty():
		var to: Vector3 = k.trail[0] - k.pos; yaw = atan2(-to.x, -to.z); var off := absf(angle_difference(k.heading, yaw)); want = k.v if off < .35 else k.v * .4 if off < .8 else 0.0
	elif k.look != null: var to: Vector3 = k.look - k.pos; if Vector2(to.x, to.z).length() > .1: yaw = atan2(-to.x, -to.z)
	k.heading = rotate_toward(k.heading, yaw, (6.5 if k.v > 2.0 else 4.2) * dt); k.speed = move_toward(k.speed, want, (6.0 if want > k.speed else 16.0) * dt)
	if k.trail.is_empty(): k.speed = 0.0; return true
	k.pos = (k.pos as Vector3).move_toward(k.trail[0], k.speed * dt); return false

func _to(sim: CitySim, k: Dictionary, p: Vector3, v := WALK) -> void:
	k.v = v; k.act = ""; k.trail = Array(sim.map.route(k.pos, p)) if k.pos.distance_to(p) > 24.0 or sim.map.building_at(k.pos) != sim.map.building_at(p) or not sim.map.barrier(k.pos, p).clear else [p]
	while k.trail.size() > 2 and k.pos.distance_to(k.trail[1]) < k.trail[0].distance_to(k.trail[1]) and sim.map.building_at(k.pos) < 0: k.trail.pop_front()

## Stand a little short of something, on the near side of it.
static func _by(k: Dictionary, p: Vector3, gap: float) -> Vector3: var d: Vector3 = k.pos - p; d.y = 0.0; return p + (d.normalized() if d.length() > .1 else Vector3(0, 0, 1)) * gap

func _back(_sim: CitySim, u: Dictionary, after: String) -> void:
	u.state = "back"; u.after = after; u.sees = false; u.on_foot = false; u.since = 0.0
	for k: Dictionary in u.cops: k.trail = []; k.job = "home"; k.act = ""

func _board(sim: CitySim, u: Dictionary, dt: float) -> bool:
	if u.cops.is_empty(): return true
	u.since = u.get("since", 0.0) + dt; var all := true; var f := Vector3(-sin(u.heading), 0, -cos(u.heading)); var r := Vector3(-f.z, 0, f.x)
	for k: Dictionary in u.cops:
		var door: Vector3 = CityMap.ground(u.pos) + r * (1.5 if k.i else -1.5) + f * .2
		if k.pos.distance_to(door) < 1.0: k.trail = []; k.speed = 0.0; k.look = u.pos; _walk(sim, k, dt); continue
		all = false; if k.trail.is_empty(): _to(sim, k, door, JOG if u.get("after", "") == "enroute" else WALK)
		_walk(sim, k, dt)
	if all or u.since > 75.0 and (sim.player.pos.distance_to(u.pos) > 45.0 or u.since > 140.0): u.cops = []; u.since = 0.0; sim.emit("CAR_DOOR", u.pos, {}); return true
	return false

func _at(call: int) -> Array:
	var o := []; for u: Dictionary in units: if u.state == "scene" and u.call == call: o.append(u)
	return o

## What an officer standing here can see lying about.
func _spot(sim: CitySim, k: Dictionary) -> int:
	for n in sim.people:
		if n.gone or n.stash != "" or n.hidden and not n.alive or not (not n.alive or n.down()): continue
		var d: float = n.pos.distance_to(k.pos); if d > 26.0 or absf(n.pos.y - k.pos.y) > 2.0: continue
		if d < (26.0 if sim.light(n.pos) > .4 else 13.0) and sim.map.barrier(k.pos, n.pos).clear: return n.id  # he has a flashlight
	return -1

func _scene(sim: CitySim, s: Dictionary, dt: float, rng: RandomNumberGenerator) -> void:
	var c: Dictionary = calls[s.call]; var here := _at(s.call); s.clock += dt
	if here.is_empty():
		for u: Dictionary in units: if u.state == "enroute" and u.call == s.call: return
		if s.stage != "over": _close(sim, s, c)
		scenes.erase(s.call); return
	var n := -1
	for u: Dictionary in here:
		for k: Dictionary in u.cops:
			n += 1; k.t -= dt; var there := _walk(sim, k, dt)
			if s.body < 0 and s.stage != "over" and int(s.clock * 3.0) != int((s.clock - dt) * 3.0):
				var v := _spot(sim, k); if v >= 0: _found(sim, s, c, v)
			if there and k.t <= 0.0: _job(sim, s, c, u, k, n, rng)
	if s.stage == "crime" and not s.worked and s.clock - s.get("since", 0.0) > 45.0 and not here.any(func(u: Dictionary) -> bool: return u.cops.any(func(k: Dictionary) -> bool: return k.job in ["check", "radio", "tape", "search", "ask"])):
		s.worked = true; if s.inc >= 0: sim.work_scene(s.inc, s.careful, true)
	if s.stage == "crime" and s.worked:
		var v: Npc = sim.people[s.body] if s.body >= 0 else null
		if v == null or v.gone or s.clock - s.get("since", 0.0) > 420.0: if v and not v.alive and not v.gone: sim.claim(v.incident)
		if v == null or v.gone: s.stage = "over"
	if s.stage == "over":
		_close(sim, s, c)
		for u: Dictionary in here: _back(sim, u, "search" if alert > 0.0 else "patrol"); u.t = 60.0; u.call = -1

func _close(sim: CitySim, s: Dictionary, c: Dictionary) -> void:
	s.stage = "over"; s.tape = []; c.done = true
	if s.body >= 0 and s.worked and not sim.people[s.body].alive and not sim.people[s.body].gone and ambulance.patient != s.body: sim.claim(sim.people[s.body].incident)
	if s.inc >= 0 and not s.worked: s.worked = true; sim.work_scene(s.inc, s.careful, true)

func _found(sim: CitySim, s: Dictionary, c: Dictionary, id: int) -> void:
	var v := sim.people[id]; s.body = id; s.stage = "crime"; s.since = s.clock; s.pos = v.pos; stats.found += 1
	for u: Dictionary in _at(s.call): for k: Dictionary in u.cops: k.trail = []; k.t = 0.0; k.job = ""
	if v.incident >= 0: s.inc = v.incident; c.incident = v.incident; _reported(sim, v.incident); sim.cases.incidents[v.incident].found = true
	if not v.alive and not v.found: v.found = true; sim.emit("BODY_FOUND", v.pos, {"who": id, "by": -1})

## What this one does next. n: how many of them were asked before him.
func _job(sim: CitySim, s: Dictionary, c: Dictionary, u: Dictionary, k: Dictionary, n: int, rng: RandomNumberGenerator) -> void:
	k.act = ""; var was: String = k.job; k.job = ""
	match was:  # what he has just got to the end of walking to, or of doing
		"check": s.checked = true; k.job = "radio"; k.act = "phone"; k.t = 5.0; return
		"radio":
			if not s.has("told"): s.told = true; sim.emit("RADIO", k.pos, {}); if _at(s.call).size() < 2: _second(sim, c, rng)
		"kneel": k.job = "check"; k.act = "scrub"; k.t = 6.5; return
		"stake": s.up = mini(s.up + 1, 4)
		"walk_ask":
			var w := sim.people[k.who]
			if not w.alive or w.down() or w.gone or w.pos.distance_to(k.pos) > 5.0 or w.alarm not in ["", "wait", "held"]: return
			w.alarm = "held"; w.alarm_t = 0.0; w.alarm_pos = k.pos; w.path.clear(); w.speed = 0.0; k.look = w.pos; k.job = "ask"; k.act = "talk"; k.t = rng.randf_range(8.0, 15.0); return
		"ask":
			var w := sim.people[k.who]; stats.asked += 1; if w.alarm == "held": sim._calm(w)
			if s.inc >= 0 and w.alive: sim.take_statement(w, s.inc, "scene" if w.id != c.who else "caller")
			if c.vague and s.stage == "look" and w.id == c.who: s.pos = _reach(sim, c.pos)
		"walk_search": k.job = "search"; k.act = "scrub"; k.t = 4.5; return
		"look": s.looked += 1
		"knock":
			sim.emit("POLICE_KNOCK", k.pos, {"pos": s.pos}); k.job = "listen"; k.t = 9.0; k.look = s.pos; return
		"listen": s.looked = 9
	if s.stage == "look":
		var w: Npc = sim.people[c.who] if c.who >= 0 else null
		if w and w.id not in s.asked and w.alive and w.alarm in ["wait", ""] and w.pos.distance_to(k.pos) < 60.0 and not w.hidden: s.asked.append(w.id); _go_ask(sim, k, w); return
		var b := sim.map.building_at(s.pos); var unit := sim.map.unit_at(sim.map.buildings[b], s.pos) if b >= 0 else -1
		if unit >= 0 and c.priority > 2 and sim.locks.locked(sim, b, unit):  # behind somebody's door
			if not s.has("knocked"): s.knocked = true; var d: Dictionary = sim.map.buildings[b].plan.units[unit]; var at: Vector2 = d.door - d["in"] * .7; _to(sim, k, CityMap.local(sim.map.buildings[b], at.x, at.y)); k.job = "knock"; k.look = s.pos; return
			if s.looked < 9: k.t = 1.0; k.look = s.pos; k.job = "wait"; return
		if s.inc >= 0 and s.looked >= 2: s.stage = "crime"; s.since = s.clock; return  # whoever it was has gone, and there is still blood on the ground
		if s.looked >= (3 if c.priority > 2 else 5) + n: s.stage = "over"; stats.unfounded += 1; sim.emit("UNFOUNDED", s.pos, {"call": c.id}); return
		k.job = "look"; k.t = rng.randf_range(2.0, 4.0); k.look = s.pos + Vector3(rng.randf_range(-9, 9), 0, rng.randf_range(-9, 9)); var p: Vector3 = s.pos
		if s.looked + n > 0 and sim.map.building_at(p) < 0: var a := rng.randf() * TAU; p = sim.map.off_path(p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.0, 13.0)); if sim.map.building_at(p) >= 0 or CityMap.kind_at(p.x, p.z) in ["water", "road"]: p = s.pos
		_to(sim, k, p, JOG if c.priority <= 2 and s.looked == 0 else WALK); return
	if s.stage != "crime": return
	var v: Npc = sim.people[s.body] if s.body >= 0 else null
	if v and not s.has("first"): s.first = true; _to(sim, k, _by(k, v.pos, .75), JOG); k.job = "kneel"; k.look = v.pos; return
	if v and not s.has("checked"):
		k.t = 1.0; k.job = "stand"
		if k.pos.distance_to(v.pos) > 6.0: _to(sim, k, _by(k, v.pos, 2.6), JOG)
		k.look = v.pos; return
	if v and sim.map.building_at(v.pos) < 0 and not CityMap.aloft(v.pos) and s.tape.is_empty(): s.tape = _corners(sim, v.pos)
	if s.up + s.get("staking", 0) < s.tape.size() and s.get("stake_by", [u.id, k.i]) == [u.id, k.i]: s.stake_by = [u.id, k.i]; _to(sim, k, s.tape[s.up]); k.job = "stake"; k.t = 1.2; k.look = s.pos; return
	if s.asked.size() < 6:
		var w := _witness(sim, s, k); if w: s.asked.append(w.id); _go_ask(sim, k, w); return
	if s.inc >= 0 and s.seen.size() < 5:
		for i in sim.traces.size():
			var t: Dictionary = sim.traces[i]; if i in s.seen or t.incident != s.inc or t.pos.distance_to(s.pos) > 22.0 or absf(t.pos.y - s.pos.y) > 1.0: continue
			s.seen.append(i); _to(sim, k, _by(k, t.pos, .6)); k.job = "walk_search"; k.look = t.pos; return
	# Nothing left but to stand there and keep people back.
	if not k.has("ward") or k.ward != s.call:
		k.ward = s.call; var p := Vector3.INF; var road := CityMap.kind_at(s.pos.x, s.pos.z) == "road"
		for go in 9:
			var a := n * 2.1 + .7 + go * .7; p = s.pos + Vector3(cos(a), 0, sin(a)) * (4.4 if sim.map.building_at(s.pos) < 0 else 1.6)
			if sim.map.building_at(p) == sim.map.building_at(s.pos) and (road or CityMap.kind_at(p.x, p.z) != "road") and sim.map.barrier(s.pos, p).clear: break
			p = _by(k, s.pos, 1.8)
		_to(sim, k, p)
	k.job = "guard"; k.t = rng.randf_range(3.0, 8.0); var a_ := rng.randf_range(-1.2, 1.2) + atan2(k.pos.x - s.pos.x, k.pos.z - s.pos.z); k.look = k.pos + Vector3(sin(a_), 0, cos(a_)) * 5.0

func _go_ask(sim: CitySim, k: Dictionary, w: Npc) -> void:
	if CityMap.kind_at(w.pos.x, w.pos.z) == "road" and w.pos.y < 1.0 and w.place < 0: return  # let them get out of the road first
	k.who = w.id; k.job = "walk_ask"; k.look = w.pos; _to(sim, k, _by(k, w.pos, 1.15))
	if w.alarm in ["", "wait"] and w.act != "sleep": w.alarm = "held"; w.alarm_t = -20.0; w.alarm_pos = k.pos; w.path.clear(); w.speed = 0.0  # "Ma'am? One moment."

func _witness(sim: CitySim, s: Dictionary, k: Dictionary) -> Npc:
	var best: Npc = null; var most := 0.0
	for w in sim.people:
		if w.far or not w.alive or w.gone or w.hidden or w.down() or w.id == s.body or w.id in s.asked or w.act == "sleep" or w.alarm not in ["", "wait"]: continue
		var d := w.pos.distance_to(k.pos); if d > 27.0 or absf(w.pos.y - k.pos.y) > 1.0 or w.place >= 0 and w.place != sim.map.building_at(s.pos): continue
		var worth := 1.0 - d / 60.0; for m: Dictionary in w.memories: if m.incident == s.inc and s.inc >= 0: worth += 2.0
		if worth > most: most = worth; best = w
	return best

func _corners(sim: CitySim, p: Vector3) -> Array:
	var o := []
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var at := p + Vector3(q.x * 3.6, 0, q.y * 3.6)
		for go in 6: if sim.map.building_at(at) >= 0 or not sim.map.barrier(p, at).clear or CityMap.kind_at(at.x, at.z) == "road" and CityMap.kind_at(p.x, p.z) != "road": at = p.lerp(at, .82)  # up to the wall, in an alley
		o.append(at)
	return o

## --- when nobody is there to watch it: the same things, by the clock ---
func _coarse(sim: CitySim, dt: float, rng: RandomNumberGenerator) -> void:
	for u: Dictionary in units:
		u.t -= dt; u.cops = []
		match u.state:
			"enroute":
				if u.t <= 0.0: var c: Dictionary = calls[u.call]; u.pos = snap_road(c.pos); _on_scene(sim, u, c); u.cops = []; u.t = 70.0 if c.incident >= 0 or _lying(sim, c.pos) >= 0 else 30.0
			"scene":
				if u.t <= 0.0:
					var c: Dictionary = calls[u.call] if u.call >= 0 else {}
					if not c.is_empty() and not c.done:
						c.done = true; var v := _lying(sim, c.pos)
						if v >= 0 and sim.people[v].incident >= 0: c.incident = sim.people[v].incident; _reported(sim, c.incident); if not sim.people[v].found and not sim.people[v].alive: sim.people[v].found = true; sim.emit("BODY_FOUND", sim.people[v].pos, {"who": v, "by": -1})
						if c.incident >= 0 and not scenes.get(c.id, {}).get("worked", false): sim.work_scene(c.incident, u.careful)
						elif c.incident >= 0: sim.claim(c.incident)
					scenes.erase(u.call); u.state = "search" if alert > 0.0 else "patrol"; u.t = 60.0; u.call = -1
			"back": u.state = u.after if u.after != "enroute" else "patrol"
			"search": if u.t <= 0.0: u.state = "patrol"
			"patrol": if rng.randf() < dt * .004: u.pos = snap_road(_beat(u, rng))
			"pursuit": if not pursuing: u.state = "patrol"
	_ambulance(sim, dt)
	if pursuing: lost_t += dt; if lost_t > 38.0: pursuing = false; for u: Dictionary in units: if u.state == "pursuit": u.state = "patrol"

func _lying(sim: CitySim, p: Vector3) -> int:
	for n in sim.people: if not n.gone and n.stash == "" and (not n.alive or n.down()) and n.pos.distance_to(p) < 18.0 and (sim.map.building_at(p) == sim.map.building_at(n.pos)): return n.id
	return -1

## Police notice what anyone would, plus anyone matching the radioed description.
func _eyes(sim: CitySim, u: Dictionary, dt: float, rng: RandomNumberGenerator) -> void:
	var p := sim.player
	if p.inside_car and alert <= 0.0 and not p.wanted and not sim.motor.hot(sim) or u.pos.distance_to(CityMap.ground(p.pos)) > 90.0 and not CityMap.aloft(p.pos): return
	for e: Vector3 in (u.cops.map(func(k: Dictionary) -> Vector3: return k.pos) if not u.cops.is_empty() else [u.pos]):
		var d := e.distance_to(p.pos)
		if d > 55.0: continue
		var q := Senses.view_quality(d, sim.light(p.pos), sim.weather.rain, 0.0, 1.0)
		if q <= .08 or not sim.map.barrier(e, p.pos).clear: continue
		var reason := ""
		if p.dragging >= 0: reason = "body"
		elif p.weapon_out and p.weapon != "hands": reason = "weapon"
		elif p.blood > .3 and q > .3: reason = "blood"
		elif p.wanted and q > .22: reason = "warrant"
		elif p.inside_car and sim.motor.hot(sim) and d < 34.0 and rng.randf() < dt * .16 * sim.motor.knows(sim): reason = "stolen car"
		elif alert > 0.0 and not alert_desc.is_empty() and CityMap.ground(p.pos).distance_to(CityMap.ground(alert_pos)) < 130.0:
			if sim.match_desc(alert_desc, p.attrs()) > .72 and rng.randf() < dt * .35 * q: reason = "description"
		elif p.running and alert > 0.0 and rng.randf() < dt * .1: reason = "running"
		if reason == "": continue
		if reason in ["description", "running"]:
			if sim.clock.seconds - p.last_stop < 5400.0: return
			p.last_stop = sim.clock.seconds; sim.emit("STOPPED", e, {"unit": u.id, "reason": reason})
		else: begin_pursuit(sim, reason)
		return

func begin_pursuit(sim: CitySim, reason: String) -> void:
	last_known = sim.player.pos; lost_t = 0.0
	if not pursuing: sim.emit("PURSUIT", sim.player.pos, {"reason": reason})
	pursuing = true; var p := CityMap.ground(sim.player.pos)
	var by := units.duplicate(); by.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pos.distance_to(p) < b.pos.distance_to(p))
	for at in by.size():  # everybody close, and the nearest two wherever they are
		var u: Dictionary = by[at]
		if u.state != "pursuit" and (u.pos.distance_to(p) < 190.0 or at < 2 and u.state in ["patrol", "search"] and u.pos.distance_to(p) < 900.0):
			var near: bool = not u.cops.is_empty() and u.cops.any(func(k: Dictionary) -> bool: return k.pos.distance_to(sim.player.pos) < 60.0)
			u.state = "pursuit"; u.sees = u.pos.distance_to(p) < 60.0; u.on_foot = near; u.t = 0.0 if near or u.sees else sim.rng.police.randf_range(2.0, 7.0); u.since = 0.0
			for k: Dictionary in u.cops: k.trail = []; k.job = "chase"; k.act = ""; k.wait = 0.0; k.wind = 1.0; k.hunt = 0.0; k.repath = 0.0

func _pursue(sim: CitySim, u: Dictionary, c: Dictionary, dt: float) -> void:
	var p := sim.player; u.sees = false
	var see := func(eye: Vector3) -> bool: return eye.distance_to(p.pos) < Senses.figure_range(sim.light(p.pos), sim.weather.rain) + 6.0 and sim.map.barrier(eye, p.pos).clear
	if u.on_foot:
		for k: Dictionary in u.cops: k.sees = see.call(k.pos); u.sees = u.sees or k.sees
		for k: Dictionary in u.cops: _chase(sim, u, k, dt)
		if p.inside_car and u.cops.all(func(k: Dictionary) -> bool: return k.pos.distance_to(p.pos) > 26.0): u.on_foot = false; u.since = 0.0; for k: Dictionary in u.cops: k.trail = []; k.act = ""
		return
	if not u.cops.is_empty(): u.after = "enroute"; if not _board(sim, u, dt): return
	if u.t > 0.0 and not c.get("hot", false): return
	u.sees = see.call(u.pos); var goal: Vector3 = CityMap.ground(p.pos if u.sees else last_known); var d: float = u.pos.distance_to(goal)
	if not p.inside_car and (c.v < 1.0 or sim.traffic.arrived(c)) and d < 34.0 and c.link < 0: _out(sim, u, 1 + int(sim.clock.daylight() < .4)); u.on_foot = true; for k: Dictionary in u.cops: k.job = "chase"; k.wind = 1.0; k.hunt = 0.0; k.repath = 0.0; k.wait = .5
	elif u.t <= 0.0 or not c.has("goal"): u.t = 2.0; if not c.has("goal") or (c.goal as Vector3).distance_to(goal) > 12.0 or not c.get("hot", false): sim.traffic.send(c, goal, true, 19.0 if p.inside_car else 15.0)
	if p.inside_car and d < 7.5 and p.speed < 1.5: p.caught_t += dt

## He has a belt, a radio and forty pounds of breakfast: one good sprint, then he is a man walking fast.
func _chase(sim: CitySim, u: Dictionary, k: Dictionary, dt: float) -> void:
	var p := sim.player; var goal: Vector3 = p.pos if u.sees else last_known; var near: float = k.pos.distance_to(goal); k.repath -= dt; k.act = ""
	if u.sees: k.hunt = 0.0
	elif near < 2.0 or k.hunt > 0.0: k.hunt += dt
	if k.repath <= 0.0:
		k.repath = .7
		if u.sees: k.trail = Array(sim.map.route(k.pos, goal)) if sim.map.building_at(p.pos) >= 0 or sim.map.building_at(k.pos) >= 0 else [goal + (Vector3(cos(k.of * 2.0 + k.i * PI), 0, sin(k.of * 2.0 + k.i * PI)) * (.9 if k.i else .0))]
		elif k.hunt <= 0.0: k.trail = Array(sim.map.route(k.pos, goal))
		elif k.trail.is_empty(): k.trail = Array(sim.map.route(k.pos, _look(sim, u)))
	k.v = WALK * 1.2 if k.hunt > 0.0 else lerpf(3.3, 5.5, smoothstep(0.0, .5, k.wind))
	if k.hunt > 0.0 and int(k.hunt * .6 + u.id) % 4 == 3: k.speed = 0.0; k.look = null  # he stops, and listens
	else: k.look = p.pos if u.sees else null; if not (u.sees and near < 1.3): _walk(sim, k, dt)
	k.wind = clampf(k.wind + (-dt / 24.0 if k.speed > 3.0 else dt / 40.0), 0.0, 1.0)
	if near < 1.7 and u.sees and not p.inside_car: p.caught_t += dt

## He has lost sight of somebody. Where would he look next? The room he saw them go into, the hall, behind, across the street.
## Not through a stranger's locked door: he did not see which one.
func _look(sim: CitySim, _u: Dictionary) -> Vector3:
	var rng: RandomNumberGenerator = sim.rng.police; var i := sim.map.building_at(last_known); var a := rng.randf_range(0.0, TAU); var out := last_known + Vector3(cos(a), 0, sin(a)) * rng.randf_range(5.0, 22.0)
	if i < 0: return out if sim.map.building_at(out) < 0 else last_known
	var b: Dictionary = sim.map.buildings[i]; var unit := sim.map.unit_at(b, last_known); var room := []
	for k in b.plan.spots.size():
		var at := sim.map.spot_pos(b, k)
		if sim.map.unit_at(b, at) == unit: room.append(at)
	if rng.randf() < .3 or room.is_empty(): return CityMap.local(b, b.width * rng.randf_range(.2, .8), b.depth + 1.5) if not b.has("tower") and rng.randf() < .5 else b.outside
	return room[rng.randi() % room.size()]

## --- the ambulance, for the living and for the dead ---
func _ambulance(sim: CitySim, dt: float) -> void:
	var a := ambulance; a.t -= dt; var n: Npc = sim.people[a.patient] if a.patient >= 0 else null
	if a.state == "idle":
		if a.t > -2.0: return
		a.t = 0.0
		for v in sim.people:
			if v.gone or v.stash != "" or v.incident < 0: continue
			var inc: Dictionary = sim.cases.incidents[v.incident]; if v.pos.distance_to(inc.pos) > 60.0: continue
			if v.alive and v.down() and inc.reported >= 0.0 and sim.clock.seconds - inc.reported > 500.0 or not v.alive and _told(v.id):
				if sim.coarse and not v.alive: sim.claim(v.incident); break
				a.state = "coming"; a.patient = v.id; a.t = 18.0 + CityMap.ground(v.pos).distance_to(Vector3(-810, 0, 180) if CityMap.mainland(v.pos) else Vector3(-20, 0, 270)) / DRIVE; a.medics = []; a.gurney = {}; a.erase("sent"); a.since = 0.0
				sim.emit("AMBULANCE", v.pos, {}); break
		return
	a.since = a.get("since", 0.0) + dt
	if n.stash != "" or n.gone and a.state in ["coming", "treating"]: _dismiss(sim); return  # he has been taken somewhere else
	if sim.coarse:
		a.medics = []; a.gurney = {}
		match a.state:
			"coming": if a.t <= 0.0: a.state = "treating"; a.t = 9.0
			"treating": if a.t <= 0.0: _taken(sim, n); _dismiss(sim)
			_: if not n.gone: _taken(sim, n)
			
		if a.state not in ["coming", "treating", "idle"]: _dismiss(sim)
		return
	var c := sim.traffic.keyed(MEDIC)
	match a.state:
		"coming":
			if not a.has("sent"): a.sent = true; c = sim.traffic.summon(sim.rng.traffic, MEDIC, CityMap.ground(n.pos), "ambulance", 0, CityMap.ground(sim.player.pos)); sim.traffic.send(c, CityMap.ground(n.pos), n.alive)
			if c.is_empty():
				a.erase("sent")
				if a.since > 60.0: _taken(sim, n); _dismiss(sim)
			elif sim.traffic.arrived(c) or a.since > 240.0:
				a.state = "treating"; a.pos = c.pos; a.t = 1e9; var f := Vector3(-sin(c.heading), 0, -cos(c.heading)); var r := Vector3(-f.z, 0, f.x)
				for i in 2: var k := {"of": MEDIC, "i": i, "pos": CityMap.ground(c.pos) + r * (1.6 if i else -1.6) + f, "heading": c.heading, "speed": 0.0, "v": JOG, "trail": [], "look": n.pos, "act": "", "job": "", "t": 0.0, "wait": .6 + i * .4}; a.medics.append(k); _to(sim, k, _by(k, n.pos, .8) + Vector3(-f.z, 0, f.x) * (.45 if i else -.45), JOG if n.alive else WALK)
		"treating":
			var there := true; for k: Dictionary in a.medics: there = _walk(sim, k, dt) and there; k.look = n.pos; k.act = "scrub" if k.trail.is_empty() and k.wait <= 0.0 else ""
			if there and a.t > 1e8: a.t = 11.0
			if a.t <= 0.0 or a.since > 420.0:
				a.state = "loading"; a.gurney = {"pos": n.pos, "heading": 0.0, "covered": not n.alive or n.blood <= .46}; _taken(sim, n)
				var back := _tail(c, a); var lead: Dictionary = a.medics[0]; lead.act = "carry"; a.medics[1].act = "carry"; _to(sim, lead, back); lead.act = "carry"; a.since = 0.0
		"loading":
			var k: Dictionary = a.medics[0]; var m: Dictionary = a.medics[1]; k.v = 1.25; var done := _walk(sim, k, dt); var f := Vector3(-sin(k.heading), 0, -cos(k.heading))
			a.gurney.pos = k.pos - f * 1.15; a.gurney.heading = k.heading; var at: Vector3 = k.pos - f * 2.3; m.speed = k.speed; m.heading = k.heading; m.pos = (m.pos as Vector3).move_toward(at, 2.2 * dt)
			if done or a.since > 90.0: a.state = "shutting"; a.gurney = {}; a.t = 3.0; sim.emit("CAR_DOOR", a.pos, {}); k.act = "work"; m.act = "work"
		"shutting":
			if a.t <= 0.0: a.medics = []; a.state = "leaving"; a.since = 0.0; sim.traffic.send(c, Vector3(-810, 0, 180) if CityMap.mainland(a.pos) else Vector3(-20, 0, 270), not a.get("dead", false))
		"leaving":
			if c.is_empty() or a.since > 25.0 and c.pos.distance_to(CityMap.ground(sim.player.pos)) > 130.0 or a.since > 200.0: _dismiss(sim)

func _tail(c: Dictionary, a: Dictionary) -> Vector3: return CityMap.ground(a.pos) - Vector3(-sin(c.heading), 0, -cos(c.heading)) * 4.2 if not c.is_empty() else a.pos
func _told(id: int) -> bool:
	for s: Dictionary in scenes.values(): if s.body == id and s.worked: return true
	return false

func _dismiss(sim: CitySim) -> void: sim.traffic.leave(MEDIC); ambulance = {"state": "idle", "t": 0.0, "pos": Vector3.ZERO, "patient": -1, "medics": [], "gurney": {}}

func _taken(sim: CitySim, n: Npc) -> void:
	if not n.alive: ambulance.dead = true; sim.claim(n.incident); return
	n.gone = true; n.hidden = true; n.found = true; n.until = sim.clock.seconds + 86400.0 * 4.0
	if n.blood > .46: sim.survivor(n)
	else: n.alive = false; n.died = sim.clock.seconds
