class_name Shadow
extends RefCounted
## Two men in a plain sedan. When the detective half believes it is him and cannot prove it, he does what detectives do: he waits.
## They see what can be seen from a car. They sleep, they lose people, and somebody upstairs is paying for the gasoline.

const DAY := 86400.0
var on := false
var from := 0.0; var to := 0.0
var last := -1e12            ## when the last watch ended
var car := {"pos": Vector3.ZERO, "heading": 0.0, "speed": 0.0, "route": []}
var post := Vector3.ZERO     ## where they sit when he is home
var case := -1
var there := false           ## the car is out right now
var sees := false
var foot := {}              ## the one who gets out and walks when the car cannot follow: {pos, heading, speed, path, act, t}
var trail := []              ## where he has walked, a step at a time
var quick := 0.0             ## the fastest he went after they last had him
var lost := 0.0              ## real seconds without him
var slipped := 0             ## times he got away from them
var clocked := 0             ## times he has noticed them
var noted := {}              ## what is already in their book
var _t := 0.0
var _near := 0.0
var _said := -1e9

## Shifts: they come at eight in the morning and somebody stays till three. Some nights nobody does.
func hours(sim: CitySim) -> bool:
	var h := sim.clock.hour(); if h >= 8.0 and h < 24.0: return true
	return h < 3.0 + 2.0 * minf(sim.media.pressure, 1.0) and hash("%d/%d" % [sim.clock.day_index(), sim.seed_value]) % 5 != 0

func begin(sim: CitySim, c: int) -> void:
	if on or sim.player.evicted or sim.clock.seconds - last < 45.0 * DAY: return
	on = true; case = c; from = sim.clock.seconds; to = from + (4.0 + 5.0 * minf(sim.media.pressure, 1.4) + 3.0 * sim.rng.police.randf()) * DAY; noted = {}; slipped = 0; clocked = 0; there = false; lost = 0.0; foot = {}; trail = []
	var b: Dictionary = sim.map.buildings[sim.player.home]; var best := 1e9
	for k in 24:  # across the street and a little way down
		var q := Police.snap_road(b.door + Vector3(sin(k * TAU / 24.0), 0, cos(k * TAU / 24.0)) * 42.0); var d := absf(q.distance_to(b.door) - 36.0) + (30.0 if sim.map.barrier(q, b.door).walls > 0 else 0.0)
		var on_ := CityMap.on_road(q); if on_.d > 9.0: continue
		if d < best: best = d; post = q
	car.pos = post; car.speed = 0.0; sim.traffic.leave(KEY)
	var o := CityMap.on_road(post); car.heading = 0.0 if o.span.axis == 0 else PI * .5
	sim.cases.cases[c].trail.append({"evidence": -1, "attr": "watch", "text": "Two men in a plain car outside the Seabreeze", "time": sim.clock.seconds})
	sim.emit("WATCHED", post, {})
	if sim.years.passing: sim.years.write(sim, "A gray car across the street, two nights running. Two men in it, not talking.")

func end(sim: CitySim, why: String) -> void:
	if not on: return
	if sim.years.passing and why != "moved": sim.years.write(sim, ["The gray car was gone this morning. There was a coffee cup where it had been.", "No car across the street. I looked four times."][sim.clock.day_index() % 2])
	sim.traffic.let_go(KEY); on = false; there = false; sees = false; foot = {}; trail = []; last = sim.clock.seconds
	if why == "nothing" and noted.is_empty() and slipped < 2: sim.cases.watched_clean += 1
	sim.emit("UNWATCHED", car.pos, {"why": why, "noted": noted.size()})

## Once an hour, awake or not.
func hourly(sim: CitySim) -> void:
	if not on: return
	if sim.player.evicted or case >= sim.cases.cases.size() or sim.cases.cases[case].status not in ["open"]: end(sim, "moved")
	elif sim.clock.seconds > to: end(sim, "nothing" if noted.is_empty() else "pulled")

func can_see(sim: CitySim, reach := 62.0) -> bool:
	if not on or not there: return false
	var p := sim.player; var d: float = car.pos.distance_to(p.pos); if d > reach: return false
	if sim.map.building_at(p.pos) >= 0: return false
	return d < 16.0 or sim.map.barrier(car.pos, p.pos).clear and (sim.light(p.pos) > .14 or d < 30.0)

func foot_sees(sim: CitySim) -> bool:
	if foot.is_empty() or sim.map.building_at(sim.player.pos) >= 0: return false
	var d: float = foot.pos.distance_to(sim.player.pos); return d < 48.0 and sim.map.barrier(foot.pos, sim.player.pos).clear and (sim.light(sim.player.pos) > .12 or d < 26.0)

## How close the nearer of the two is.
func reach(sim: CitySim) -> float: return minf(car.pos.distance_to(sim.player.pos), foot.pos.distance_to(sim.player.pos) if not foot.is_empty() else 1e9)

## Twenty-odd metres back, across the street if he can, looking in windows. He goes where the other one went, round the same corners.
func _afoot(sim: CitySim, dt: float, w: Dictionary, away: float) -> void:
	var p := sim.player; var inside := sim.map.building_at(p.pos) >= 0
	if p.inside_car: trail = []
	elif not inside and (trail.is_empty() or trail[-1].distance_to(p.pos) > 1.4): trail.append(CityMap.ground(p.pos)); if trail.size() > 160: trail.pop_front()
	if foot.is_empty():
		var d: float = car.pos.distance_to(p.pos)
		if p.inside_car or away < 46.0 or inside or w.v > .4 or w.link >= 0 or d > 85.0 or d < 14.0 or sees and d < 34.0 or lost > 30.0: return
		var side: Vector3 = Vector3(cos(w.heading), 0, -sin(w.heading)); foot = {"pos": CityMap.ground(w.pos) + side * 1.7, "heading": w.heading, "speed": 0.0, "path": PackedVector3Array(), "i": 0, "act": "", "t": 0.0, "home": false}; w.hold_ = 1.0; sim.emit("CAR_DOOR", car.pos, {}); return
	foot.t -= dt; var d2: float = foot.pos.distance_to(p.pos); foot.home = foot.home and away < 60.0 or p.inside_car or away < 40.0 or lost > 44.0
	if foot.t <= 0.0:
		foot.t = .5; var goal := Vector3.INF
		if foot.home: goal = car.pos + Vector3(cos(w.heading), 0, -sin(w.heading)) * 1.7
		elif not trail.is_empty():  # back along the way he came until it is far enough
			var left := 21.0; var at := trail.size() - 1
			while at > 0 and left > 0.0: left -= trail[at].distance_to(trail[at - 1]); at -= 1
			if (d2 > 23.0 or left <= 0.0 and not foot_sees(sim)) and not (inside and d2 < 34.0): goal = trail[at]
		if goal == Vector3.INF: foot.path = PackedVector3Array()
		elif foot.path.is_empty() or foot.path[-1].distance_to(goal) > 2.0: foot.path = sim.map.route(foot.pos, goal) if not sim.map.barrier(foot.pos, goal).clear else PackedVector3Array([foot.pos, goal]); foot.i = 0
	var want := 0.0
	if foot.i < foot.path.size():
		var q: Vector3 = foot.path[foot.i]; var to: Vector3 = q - foot.pos; to.y = 0.0
		if to.length() < .35: foot.i += 1
		else:
			var turn := wrapf(atan2(-to.x, -to.z) - foot.heading, -PI, PI); foot.heading += clampf(turn, -5.0 * dt, 5.0 * dt)
			want = (0.0 if absf(turn) > 1.0 else 1.5 if foot.home else clampf(1.1 + (d2 - 24.0) * .06, 1.0, 2.9)); foot.pos = (foot.pos as Vector3).move_toward(q, foot.speed * dt); foot.pos.y = q.y
	foot.speed = move_toward(foot.speed, want, 3.0 * dt)
	if want == 0.0 and foot.speed < .1: foot.act = ["smoke", "", ""][int(sim.clock.seconds / 1800.0) % 3] if d2 > 9.0 else ""; if foot_sees(sim): foot.heading = lerp_angle(foot.heading, atan2(foot.pos.x - p.pos.x, foot.pos.z - p.pos.z) + .7, 1.0 - exp(-2.0 * dt))
	else: foot.act = ""
	if foot.home and foot.pos.distance_to(car.pos) < 2.6 or p.inside_car and d2 > 70.0 or foot.pos.distance_to(car.pos) > 260.0: foot = {}; sim.emit("CAR_DOOR", car.pos, {})

func step(sim: CitySim, dt: float) -> void:
	if not on: return
	_t -= dt; var p := sim.player; var was := there; there = hours(sim) and not sim.coarse
	if sim.police.pursuing: there = was; return
	var tr := sim.traffic; var w := tr.keyed(KEY)
	if not there: sees = false; foot = {}; if not w.is_empty(): tr.leave(KEY)
	if not there: return
	if w.is_empty():
		w = tr.summon(sim.rng.traffic, KEY, post, "sedan", 7); if w.is_empty(): return
		w.lat = tr.lanes[w.lane].room; w.lat_to = w.lat; w.still = true; w.v = 0.0; w.nimble = true; lost = 0.0
	car.pos = w.pos; car.heading = w.heading; car.speed = w.v
	var away: float = p.pos.distance_to(post); var d: float = car.pos.distance_to(p.pos); var inside := sim.map.building_at(p.pos) >= 0
	_afoot(sim, dt, w, away)
	if _t <= 0.0:
		_t = 1.0; sees = can_see(sim) or foot_sees(sim); var close := reach(sim); lost = 0.0 if sees or inside and close < 90.0 else lost + 1.0
		quick = 0.0 if sees else maxf(quick, absf(p.speed) if not p.inside_car or absf(p.speed) > 13.0 else 0.0)
		if sim.player_active: _book(sim, close, inside)
		if away > 52.0 and lost < 45.0:  # leave him room
			var back: Vector3 = p.pos + (car.pos - p.pos).normalized() * (30.0 if p.inside_car else 26.0)
			if not foot.is_empty():
				if foot.home: _wait(sim, w)
				elif d > 75.0 and (tr.arrived(w) or not w.has("goal")): _after(sim, w, back)  # round by the streets, and wait there
			elif (d > 46.0 or not sees and not inside) and (tr.arrived(w) or not w.has("goal") or (w.goal as Vector3).distance_to(p.pos) > 44.0): _after(sim, w, back if d > 40.0 else p.pos)
			elif d < 34.0 and not p.inside_car: tr.pull_in(w)
		elif away <= 52.0 and foot.is_empty() and car.pos.distance_to(post) > 14.0 and (tr.arrived(w) or not w.has("goal")): _after(sim, w, post)
		if lost >= 45.0 and lost < 46.0 and away > 52.0:
			slipped += 1; sim.emit("SLIPPED", p.pos, {})
			if quick > 4.0: _note(sim, "ran", .26, "the watch car, which he lost on purpose")
			if foot.is_empty(): _after(sim, w, post)
	w.vmax = clampf(d * .34, 5.0, 19.0) if away > 52.0 else 9.0

const KEY := 100
## For the one on foot to come back to.
func _wait(sim: CitySim, w: Dictionary) -> void:
	if car.pos.distance_to(foot.pos) > 90.0: _after(sim, w, foot.pos)
	elif not sim.traffic.arrived(w) and not w.get("berth", false): sim.traffic.pull_in(w)
func _after(sim: CitySim, w: Dictionary, to: Vector3) -> void:
	if w.has("goal") and (w.goal as Vector3).distance_to(CityMap.ground(to)) < 9.0: return
	sim.traffic.send(w, CityMap.ground(to), false, 9.0)

## What goes in the book. Everything in it is something he did where they could see.
func _book(sim: CitySim, d: float, inside: bool) -> void:
	var p := sim.player; var now := sim.clock.seconds; var r: RandomNumberGenerator = sim.rng.police
	if not sees: _near = maxf(0.0, _near - .3); return
	if p.dragging >= 0 or p.blood > .18 and d < 45.0 and sim.light(p.pos) > .12:
		sim.cases.add_evidence("named", .9, now, p.pos, sim._recent_incident(p.pos) if sim._recent_incident(p.pos) >= 0 else sim.cases.cases[case].incidents[-1], "two detectives in a parked car", {"who": -1}); _go(sim, "blood" if p.dragging < 0 else "body"); return
	if p.weapon_out and p.weapon != "hands" and d < 40.0: _go(sim, "weapon"); return
	# He goes back. They always write it down when he goes back.
	for i: int in sim.cases.cases[case].incidents:
		var inc: Dictionary = sim.cases.incidents[i]
		if inc.pos.distance_to(p.pos) < 14.0 and p.speed < .4: _near += 1.0; if _near > 14.0: _near = 0.0; _note(sim, "back%d" % i, .42, "the watch car: he went back to %s and stood there" % sim.map.street_name_at(inc.pos))
	for n in sim.people:
		if n.pos.distance_squared_to(p.pos) < 170.0 and sim.unease.behind.get(n.id, 0.0) > 12.0: _note(sim, "tail%d" % sim.clock.day_index(), .38, "the watch car: he followed somebody for a block"); break
	# And he may see them.
	if now - _said > 5400.0 and d < 58.0 and r.randf() < .022 * (1.6 if d < 34.0 else 1.0): _said = now; clocked += 1; sim.emit("CLOCKED", car.pos, {"k": clocked})

func _note(sim: CitySim, key: String, q: float, source: String) -> void:
	if noted.has(key): return
	noted[key] = sim.clock.seconds; to = maxf(to, sim.clock.seconds + 3.0 * DAY); sim.cases.add_evidence("field", q, sim.clock.seconds, sim.player.pos, sim.cases.cases[case].incidents[-1], source, {"who": -1}, 3600.0)

func _go(sim: CitySim, why: String) -> void:
	noted["caught"] = sim.clock.seconds; sim.police.call_in(sim, "officer", sim.player.pos, -1, {}, "a plain car"); sim.police.begin_pursuit(sim, why)

## Whatever goes in the dumpster while they are watching comes out again.
func binned(sim: CitySim, pos: Vector3, what: String) -> bool:
	if not can_see(sim) or pos.distance_to(sim.player.pos) > 4.0: return false
	_note(sim, "bin", .85, "%s, out of a dumpster he used" % what); return true

## Somebody screams and the car door opens.
func struck(sim: CitySim) -> void: if can_see(sim, 80.0) or on and there and car.pos.distance_to(sim.player.pos) < 55.0 and sim.rng.police.randf() < .7: _go(sim, "seen")
