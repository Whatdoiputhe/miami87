class_name Lure
extends RefCounted
## Getting somebody to come along, and what it leaves behind. People go with a man they know, or one who seems all right,
## in a city that is not afraid yet. They watch him the whole way, and so does everybody they pass.

const ASKS := {"ride": "\"You want a ride home?\"", "carry": "\"Could you give me a hand with something in the car?\"", "visit": "\"Come up for a coffee. It's close.\"", "walk": "\"I'll walk with you a little way.\""}
var who := -1            ## whoever is with him now
var kind := ""           ## what they were asked
var ease := 0.0          ## how all right it still is, 0..1
var since := 0.0; var goal := Vector3.ZERO; var best := 0.0; var warned := 0; var in_car := false; var there := false
var seen: Array = []     ## {by, who, t, attrs, conf}: someone who passed the two of them
var asked: Array = []    ## {who, t, kind, yes, told}
var kept := 0            ## people who got where they were going
var noise := -1; var noise_until := 0.0

func idle() -> bool: return who < 0

## Would they? What they think of him, what they think of everybody, the hour, and what is on his hands.
func odds(sim: CitySim, n: Npc, k: String) -> float:
	var p := sim.player; var h := sim.clock.hour(); var late := h > 21.5 or h < 6.0; var m := sim.media
	if n.minor or n.job in ["police"] or p.blood > .12 or p.weapon_out and p.weapon != "hands" or p.wanted: return 0.0
	var o: float = {"ride": .30, "carry": .42, "visit": .10, "walk": .30}[k] + .75 * n.trust + .22 * (n.social - .5) - .45 * (n.suspicion - .5) - (.0 if n.knows_player else .06)
	o -= n.fear * (1.05 if k != "carry" else .85) + .55 * m.ways.ride * (1.0 if k == "ride" else .6) + (.14 if late and k != "ride" else .05 if late else 0.0) + (.12 if n.sex == 1 and not n.knows_player else 0.0)
	if k == "ride": o += .18 * float(sim.weather.rain > .2) + .10 * float(late and n.fear < .3) + .08 * float(n.act == "bus")
	if k == "walk": o += .25 * float(late) * (.4 + n.trust)
	if p.gloves and sim.weather.temp_c > 18.0: o -= .15
	o -= .25 * p.stress * float(p.stress > .6) + .2 * p.beard * float(p.beard > .8)
	if n.act == "work": o -= .6
	if n.has_meta("with"): o *= .3
	for a: Dictionary in asked: if a.who == n.id and not a.yes and sim.clock.seconds - a.t < 3.0 * 86400.0: o -= .4
	return clampf(o, 0.0, .96)

func may(sim: CitySim, n: Npc, k: String) -> bool:
	if not idle() or n.minor or n.down() or n.alarm != "" or n.act in ["sleep", "door"] or n.hidden or n.in_custody: return false
	var p := sim.player; var car := p.pos.distance_to(p.car_pos); if k == "ride" and n.home >= 0 and CityMap.ground(n.pos).distance_to(CityMap.ground(sim.home_pos(n.id))) < 130.0: return false
	if p.seat >= 0 and k in ["ride", "carry"]: return false  # not with who is in it now
	match k:
		"ride": return car < 60.0 and p.gas > .02 and not CityMap.aloft(n.pos) and sim.map.building_at(n.pos) != n.home
		"carry": return car < 90.0 and car > 4.0 and not CityMap.aloft(n.pos)
		"visit": return n.trust > .12 and n.home != p.home and not p.evicted and CityMap.ground(p.pos).distance_to(CityMap.ground(sim.home_pos(-1))) < 260.0
		"walk": return n.place < 0 and n.home >= 0 and n.act != "bench" and n.pos.distance_to(sim.home_pos(n.id)) < 420.0 and n.pos.distance_to(sim.home_pos(n.id)) > 30.0
	return false

func ask(sim: CitySim, id: int, k: String) -> Dictionary:
	var n := sim.people[id]; var o := odds(sim, n, k); var yes: bool = sim.rng.people.randf() < o
	asked.append({"who": id, "t": sim.clock.seconds, "kind": k, "yes": yes, "told": false}); if asked.size() > 60: asked.pop_front()
	n.set_meta("asked_by", sim.clock.seconds)
	if yes:
		sim._release(n); n.path.clear(); n.path_i = 0; n.speed = 0.0; n.pose = ""; n.ride = {}; n.remove_meta("with"); var c := sim.manners.chatting(id); if c: sim.manners._part(sim, c)
		n.remove_meta("gawk"); n.knows_player = true
		who = id; kind = k; side = 0.0; crumbs = []; since = sim.clock.seconds; ease = clampf(.55 + .5 * n.trust - .4 * n.fear, .3, 1.0); warned = 0; in_car = false; there = false; n.act = "led"
		goal = {"ride": sim.home_pos(id) if n.home >= 0 else n.pos, "walk": sim.home_pos(id), "visit": sim.home_pos(-1), "carry": sim.player.car_pos}[k]; best = _far(sim)
	else: n.suspicion = minf(1.0, n.suspicion + (.03 if n.knows_player else .08)); n.fear = minf(1.0, n.fear + .05)
	return {"yes": yes, "odds": o}

func _far(sim: CitySim) -> float: return CityMap.ground(sim.player.pos).distance_to(CityMap.ground(goal))

## Saying something. It is the quiet that people remember.
func chat(sim: CitySim) -> void: ease = minf(1.0, ease + .10 * (1.0 - float(warned) * .4)); sim.people[who].trust = minf(1.0, sim.people[who].trust + .02)

func get_in(sim: CitySim) -> bool:
	if idle() or in_car or kind != "ride" or sim.player.seat >= 0 or sim.people[who].pos.distance_to(sim.player.pos) > 7.0: return false
	var n := sim.people[who]; in_car = true; n.hidden = true; n.path.clear(); n.speed = 0.0; n.place = -2; n.pos = sim.player.pos; return true

func get_out(sim: CitySim) -> void:
	if idle() or not in_car: return
	var n := sim.people[who]; in_car = false; n.hidden = false; n.place = -1
	n.pos = sim.map.off_path(CityMap.ground(sim.player.car_pos + Vector3(cos(sim.player.car_heading), 0, -sin(sim.player.car_heading)) * 1.7)); n.path.clear(); n.path_i = 0

## The door is open and they are out of it, whatever happens next.
func let_out(sim: CitySim) -> void:
	get_out(sim); who = -1

## They go back to their own evening. well: glad they met him.
func part(sim: CitySim, well: bool) -> void:
	if idle(): return
	var n := sim.people[who]; if in_car: get_out(sim)
	who = -1; n.until = sim.clock.seconds; n.act = "home"; n.speed = 0.0
	if well: n.trust = minf(1.0, n.trust + .22); n.fear *= .8; kept += 1; sim.remember(n, "sighting", sim.player.pos, {}, .9, 0.0, -1)
	else: n.trust = maxf(-.3, n.trust - .3); n.suspicion = minf(1.0, n.suspicion + .2)

## Thirty times a second, for the one who is with him. Shoulder to shoulder where there is room, in his footsteps where there is not.
## They turn like somebody walking and they speed up like somebody walking; they never slide to where they ought to be.
var side := 0.0              ## which side of him they have settled on
var crumbs := []             ## where he has just walked
var _swap := 0.0
func walk(sim: CitySim, n: Npc, dt: float) -> void:
	var p := sim.player; n.until = sim.clock.seconds + 600.0; n.path.clear(); n.path_i = 0
	if in_car: n.pos = p.pos; n.hidden = true; crumbs = []; return
	if crumbs.is_empty() or crumbs[0].distance_to(n.pos) > 60.0 and crumbs[0].distance_to(n.pos) < 1500.0: crumbs = Array(sim.map.route(n.pos, p.pos)); side = 0.0
	if crumbs.is_empty() or crumbs[-1].distance_to(p.pos) > .45: crumbs.append(p.pos)
	var gap := n.pos.distance_to(p.pos); var fwd := Vector3(-sin(p.heading), 0, -cos(p.heading)); var right := Vector3(-fwd.z, 0, fwd.x); var to := Vector3.INF; var pace := 0.0; var top := 3.6 if n.age < 60 else 2.3
	var out := sim.map.building_at(p.pos) < 0 and sim.map.building_at(n.pos) < 0 and gap < 5.0
	if out and p.speed > .4:
		var free := func(s: float) -> bool: var q: Vector3 = p.pos + right * .92 * s + fwd * .3; return sim.map.building_at(q) < 0 and CityMap.kind_at(q.x, q.z) == CityMap.kind_at(p.pos.x, p.pos.z) and sim.map.barrier(p.pos, q).clear
		if side == 0.0: var s0 := signf((n.pos - p.pos).dot(right)); s0 = s0 if s0 != 0.0 else 1.0; side = s0 if free.call(s0) else -s0 if free.call(-s0) else 0.0; _swap = 0.0
		elif free.call(side): _swap = 0.0
		else:
			_swap += dt; if _swap > .9: side = 0.0  # a pole goes by between them; a wall sends them behind
		if side != 0.0 and _swap < .25 and sim.map.barrier(n.pos, p.pos).clear:
			var slot: Vector3 = p.pos + right * .92 * side; var along := (slot - n.pos).dot(fwd); to = slot + fwd * 1.6; pace = p.speed + along * 1.1; crumbs = [n.pos, p.pos]
	if to == Vector3.INF:  # behind him, the way he went
		while crumbs.size() > 1 and n.pos.distance_to(crumbs[0]) < .55: crumbs.pop_front()
		if crumbs[0].distance_to(n.pos) > 1500.0: n.pos = crumbs[0]; crumbs.pop_front(); return  # the same elevator
		var left: float = n.pos.distance_to(crumbs[0]); for i in crumbs.size() - 1: if crumbs[i].distance_to(crumbs[i + 1]) < 1500.0: left += crumbs[i].distance_to(crumbs[i + 1])
		if left > 1.75 or left > 1.35 and n.speed > .3: to = crumbs[0]; pace = clampf(p.speed * .9 + (left - 1.4) * 1.1, .7, top)
	n.pose = ""
	if to == Vector3.INF:
		n.speed = move_toward(n.speed, 0.0, 5.0 * dt); var v := p.pos - n.pos
		if n.speed <= 0.0 and v.length() > .2 and not there: var a := wrapf(atan2(-v.x, -v.z) - n.heading, -PI, PI); if absf(a) > .5 or absf(a) > .04 and n.get_meta("turning", false): n.heading += clampf(a, -2.4 * dt, 2.4 * dt); n.set_meta("turning", absf(a) > .04)
	else:
		var d := to - n.pos; d.y = 0.0; var a := wrapf(atan2(-d.x, -d.z) - n.heading, -PI, PI); n.heading = wrapf(n.heading + clampf(a * 7.0, -4.2, 4.2) * dt, -PI, PI)
		n.speed = move_toward(n.speed, clampf(pace, 0.0, top) * clampf(1.35 - absf(a), .0, 1.0), (2.8 if pace > n.speed else 4.0) * dt)
	var step := Vector3(-sin(n.heading), 0, -cos(n.heading)) * n.speed * dt; var next := n.pos + step
	if to != Vector3.INF and sim.map.building_at(next) != sim.map.building_at(n.pos) or CityMap.aloft(n.pos) or sim.map.building_at(n.pos) >= 0: next = n.pos.move_toward(Vector3(to.x, n.pos.y, to.z), n.speed * dt) if to != Vector3.INF else n.pos  # through a doorway: exactly where he went
	if next.distance_to(p.pos) < .5 and next.distance_to(p.pos) < n.pos.distance_to(p.pos): next = n.pos
	n.pos = next; n.place = sim.map.building_at(n.pos)

## Once a second: how it feels from the other seat, and who is looking.
func beat(sim: CitySim, dt: float) -> void:
	if noise >= 0 and sim.clock.seconds > noise_until: _lose(sim, sim.people[noise]); noise = -1
	if idle() or in_car and sim.gripped == who: return
	var n := sim.people[who]; var p := sim.player
	if n.down() or not n.alive or n.gone: if in_car: get_out(sim)
	if n.down() or not n.alive or n.gone or n.alarm != "" or sim.gripped == who: who = -1; return
	var gone_ := (sim.clock.seconds - since) / CitySim.SCALE; var far := _far(sim); best = minf(best, far)
	var h := sim.clock.hour(); var night := h > 20.0 or h < 6.0; var lum := sim.light(p.pos)
	var bad: float = .004 + .010 * n.fear + .006 * sim.media.ways.ride
	if far > best + 90.0: bad += .022 + .00006 * minf(far - best, 500.0)  # this is not the way
	if kind == "carry" and gone_ > 45.0: bad += .03
	if night and lum < .12: bad += .008 + .012 * n.fear
	if in_car: bad += .03 * float(p.speed > 21.0) + .02 * float(p.speed < .5 and gone_ > 20.0 and far > 60.0)
	elif n.pos.distance_to(p.pos) > 16.0: bad += .05
	if p.blood > .1 or p.weapon_out and p.weapon != "hands": bad += .4
	if sim.map.building_at(p.pos) < 0 and p.sneaking: bad += .03
	if there: bad = .002 + (.03 if gone_ > 120.0 else 0.0)
	ease -= bad * dt * (1.2 - .6 * n.trust)
	_watched(sim, n)
	if not there and kind in ["ride", "walk"] and far < (38.0 if kind == "ride" else 14.0) and p.speed < 1.5: sim.emit("LURE", n.pos, {"who": who, "what": "home"}); part(sim, true); return
	if not there and kind == "carry" and far < 5.0: there = true; since = sim.clock.seconds; sim.emit("LURE", n.pos, {"who": who, "what": "car"})
	if not there and kind == "visit" and p.pos.distance_to(goal) < 5.0 and n.pos.distance_to(p.pos) < 5.0: there = true; since = sim.clock.seconds; ease = maxf(ease, .5); sim.emit("LURE", n.pos, {"who": who, "what": "room"})
	if there and gone_ > {"carry": 25.0, "visit": 75.0}.get(kind, 40.0): sim.emit("LURE", n.pos, {"who": who, "what": "thanks"}); part(sim, true); return
	if ease < .38 and warned == 0: warned = 1; sim.emit("LURE", n.pos, {"who": who, "what": "uneasy"})
	elif ease < .18 and warned == 1: warned = 2; sim.emit("LURE", n.pos, {"who": who, "what": "stop"})
	elif ease <= 0.0:
		if in_car and p.speed > 6.0: ease = 0.0; return  # nobody opens a door at that speed; the moment it slows, they will
		var scared := warned >= 2 and (in_car or far > best + 60.0 or p.blood > .1); sim.emit("LURE", n.pos, {"who": who, "what": "bolt" if scared else "leave"}); var car := in_car; part(sim, false)
		if scared:
			sim.remember(n, "odd", p.pos, Senses.observe(sim.rng.witness, p.attrs(), .8, .5, false, lum), .8, .5, sim._recent_incident(p.pos)); if car: n.memories[-1].attrs["car"] = [Motor.look(p.car_type, p.car_color), .8]
			n.call_kind = "suspicious"; n.call_pos = p.pos; n.alarm = "flee"; n.alarm_t = 0.0; n.alarm_pos = p.pos; sim._go(n, sim._away(n, p.pos), 4.0 if n.age < 60 else 2.1)
			n.set_meta("report", sim.clock.seconds + 240.0); sim.media.ways.ride = minf(1.0, sim.media.ways.ride + .06)

## Two people going somewhere together is nothing at all, until one of them is in the paper.
func _watched(sim: CitySim, n: Npc) -> void:
	var p := sim.player; if int(sim.ticks / 30) % 4 != 0: return
	for m in sim.people:
		if m == n or m.far or m.pos.distance_squared_to(p.pos) > 900.0 or m.down() or not sim.sees(m, p.pos) or sim.rng.witness.randf() > .16: continue
		if seen.any(func(s: Dictionary) -> bool: return s.by == m.id and s.who == n.id): continue
		var a := Senses.observe(sim.rng.witness, p.attrs(), .55 if not in_car else .25, .1, false, sim.light(p.pos)); if in_car: a["car"] = [Motor.look(p.car_type, p.car_color), .7]
		seen.append({"by": m.id, "who": n.id, "t": sim.clock.seconds, "attrs": a, "knows": m.knows_player, "told": false}); if seen.size() > 80: seen.pop_front()

## A name in the paper, and somebody puts down their coffee. inc: the incident it belongs to.
func recalled(sim: CitySim, victim: int, inc: int) -> int:
	var o := 0; var t: float = sim.cases.incidents[inc].time
	for s: Dictionary in seen:
		var m := sim.people[s.by]
		if s.who != victim or s.told or t - s.t > 43200.0 or s.t > t + 600.0 or not m.alive or m.gone or sim.rng.case.randf() > .35 + .5 * m.civic: continue
		s.told = true; o += 1; var q: float = .55 * exp(-(sim.clock.seconds - s.t) / (12.0 * 86400.0)) + .15
		sim.cases.add_evidence("sighting", q, sim.clock.seconds, sim.cases.incidents[inc].pos, inc, "%s, who saw the victim with a man" % m.name, {"attrs": s.attrs}, sim.rng.case.randf_range(.3, 3.0) * 86400.0)
		if s.knows and sim.rng.case.randf() < .6: sim.cases.add_evidence("named", .42, sim.clock.seconds, sim.cases.incidents[inc].pos, inc, "%s, who knew the man the victim was with" % m.name, {"who": -1}, sim.rng.case.randf_range(.3, 4.0) * 86400.0)
	if o > 0: sim.media.lured(sim)
	return o

## The ones who said no, once the paper gives them a reason to think about it.
func day(sim: CitySim) -> void:
	seen = seen.filter(func(s: Dictionary) -> bool: return sim.clock.seconds - s.t < 40.0 * 86400.0); asked = asked.filter(func(s: Dictionary) -> bool: return sim.clock.seconds - s.t < 120.0 * 86400.0)
	if sim.media.ways.ride < .2 or sim.cases.incidents.is_empty(): return
	for a: Dictionary in asked:
		var m := sim.people[a.who]; if a.told or a.yes and m.trust > .1 or not m.alive or m.gone or sim.rng.case.randf() > .04 + .10 * m.civic * sim.media.ways.ride: continue
		a.told = true; var inc := -1; for i in range(sim.cases.incidents.size() - 1, -1, -1): if sim.cases.incidents[i].get("lured", false): inc = i; break
		if inc < 0: return
		sim.cases.add_evidence("sighting", .4, sim.clock.seconds, m.pos, inc, "%s, who was asked the same thing" % m.name, {"attrs": Senses.observe(sim.rng.witness, sim.player.attrs(), .5, .1, false, .8)}, 86400.0)
		if m.knows_player and m.trust < .3: sim.cases.add_evidence("named", .3, sim.clock.seconds, m.pos, inc, "%s, who told him no" % m.name, {"who": -1, "tip": true}, 86400.0)

## A knock, and nobody there. Returns {"how", "who"}: look, call, lock, dark, empty.
func rap(sim: CitySim, b: int, unit: int) -> Dictionary:
	var res := sim.locks.knock(sim, b, unit); var n: Npc = res.who
	if n == null: return res
	var r: float = sim.rng.people.randf(); var a: int = sim.locks.asked[Locks.key(b, unit)][0]
	var nerve: float = .62 + .5 * (n.bold - .5) - 1.0 * n.fear - .5 * sim.media.ways.home - .12 * (a - 1)
	if r < nerve:
		sim._release(n); var out: Vector3 = sim.map.way_in(sim.map.buildings[b], n.pos).outside; n.act = "look"; n.set_meta("aim", [-1, -1]); sim._go(n, out, 1.1); n.until = sim.clock.seconds + 900.0; noise = n.id; noise_until = sim.clock.seconds + 40.0 * CitySim.SCALE
		return {"how": "look", "who": n}
	n.fear = minf(1.0, n.fear + .10); n.suspicion = minf(1.0, n.suspicion + .05); sim.locks.welcome.erase(Locks.key(b, unit))
	if a > 1 and r < nerve + .5 or n.fear > .55: n.call_kind = "suspicious"; n.call_pos = n.pos; n.alarm = "call"; n.alarm_t = 0.0; return {"how": "call", "who": n}
	return {"how": "lock", "who": n}

func _lose(sim: CitySim, n: Npc) -> void: if n.act == "look" and n.alarm == "" and not n.down(): n.until = sim.clock.seconds
