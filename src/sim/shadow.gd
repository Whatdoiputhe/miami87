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
	on = true; case = c; from = sim.clock.seconds; to = from + (4.0 + 5.0 * minf(sim.media.pressure, 1.4) + 3.0 * sim.rng.police.randf()) * DAY; noted = {}; slipped = 0; clocked = 0; there = false; lost = 0.0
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
	sim.traffic.let_go(KEY); on = false; there = false; sees = false; last = sim.clock.seconds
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

func step(sim: CitySim, dt: float) -> void:
	if not on: return
	_t -= dt; var p := sim.player; var was := there; there = hours(sim) and not sim.coarse
	if sim.police.pursuing: there = was; return
	var tr := sim.traffic; var w := tr.keyed(KEY)
	if not there: sees = false; if not w.is_empty(): tr.leave(KEY)
	if not there: return
	if w.is_empty():
		w = tr.summon(sim.rng.traffic, KEY, post, "sedan", 7); if w.is_empty(): return
		w.lat = tr.lanes[w.lane].room; w.lat_to = w.lat; w.still = true; w.v = 0.0; lost = 0.0
	car.pos = w.pos; car.heading = w.heading; car.speed = w.v
	var away: float = p.pos.distance_to(post); var d: float = car.pos.distance_to(p.pos); var inside := sim.map.building_at(p.pos) >= 0
	if _t <= 0.0:
		_t = 1.0; sees = can_see(sim); lost = 0.0 if sees or inside and d < 90.0 else lost + 1.0
		if sim.player_active: _book(sim, d, inside)
		if away > 52.0 and lost < 45.0:  # leave him room
			var back: Vector3 = p.pos + (car.pos - p.pos).normalized() * (30.0 if p.inside_car else 26.0)
			if d > 46.0 or not sees and not inside: _after(sim, w, back if d > 40.0 else p.pos)
			elif d < 34.0 and not p.inside_car: tr.pull_in(w)
		elif away <= 52.0 and car.pos.distance_to(post) > 14.0 and (tr.arrived(w) or not w.has("goal")): _after(sim, w, post)
		if lost >= 45.0 and lost < 46.0 and away > 52.0:
			slipped += 1; sim.emit("SLIPPED", p.pos, {})
			if p.speed > 12.0 or slipped > 1: _note(sim, "ran", .26, "the watch car, which he lost on purpose")
			_after(sim, w, post)
	w.vmax = clampf(d * .34, 5.0, 19.0) if away > 52.0 else 9.0

const KEY := 100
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
