class_name CitySim
extends RefCounted
## Owns everything that must stay true whether or not it is on screen.
## Fixed 30 Hz tick, one seeded random stream per subsystem, and one typed event stream.

const TICK := 1.0 / 30.0
const SCALE := 20.0        ## game seconds per real second
const STREAMS := ["people", "weather", "police", "traffic", "witness", "case", "media", "world"]

signal event(kind: String, pos: Vector3, data: Dictionary)

var seed_value := 87
var clock := SimClock.new()
var weather := Weather.new()
var map := CityMap.shared()
var people: Array[Npc] = []
var police := Police.new()
var cases := CaseFile.new()
var media := Media.new()
var traffic := Traffic.new()
var player := PlayerState.new()
var locks := Locks.new()
var years := Years.new()
var unease := Unease.new()
var shadow := Shadow.new()
var leavings := Leavings.new()
var goods := Goods.new()
var theft := Theft.new()
var motor := Motor.new()
var buses := Buses.new()
var manners := Manners.new()
var passers := Passers.new()
var lure := Lure.new()
var rng := {}
var ticks := 0
var carry := 0.0
var last_hour := -1
var last_media_day := 0
var last_job_day := -1
var log: Array = []
var stats := {"calls": 0, "witnessed": 0}
var over := ""           ## "", arrested, dead, left
var coarse := false
var player_active := true
var _occupied := {}

func _init(seed_ := 87) -> void:
	seed_value = seed_
	for i in STREAMS.size():
		var r := RandomNumberGenerator.new()
		r.seed = hash("%d/%s" % [seed_, STREAMS[i]])
		rng[STREAMS[i]] = r
	player.home = map.named("Seabreeze Apartments").id
	player.job_b = map.named("Night Owl Mart").id
	player.pos = home_pos(-1)
	player.car_pos = Vector3(-15.2, 0, 72.0)
	people = Population.generate(map, rng.people, 0, {"home": player.home, "unit": player.unit})
	for n in people:
		n.knows_player = n.home == player.home or n.work == player.job_b
	passers.setup(self); map.warm()
	police.setup(rng.police)
	traffic.setup(); buses.setup(self)
	weather.step(clock, rng.weather, 0.0)
	for n in people: _settle(n)
	passers.beat(self, true)
	traffic.centre = CityMap.ground(player.pos)
	for i in 200:
		var k: int = rng.traffic.randi() % traffic.lanes.size(); var l: Dictionary = traffic.lanes[k]; var at: float = rng.traffic.randf_range(5, maxf(6.0, l.len - 12.0))
		if l.a.lerp(l.b, at / l.len).distance_to(player.pos) < 280.0 and traffic.cars.size() < 24: traffic.spawn(rng.traffic, k, at)
	_density()

func emit(kind: String, pos: Vector3, data: Dictionary) -> void:
	log.append([snappedf(clock.seconds, .1), kind, data.duplicate()])
	if log.size() > 500: log.pop_front()
	match kind:
		"ARREST": media.report("arrest", {"name": people[data.who].name})
		"RELEASED": media.report("release", {"name": people[data.who].name})
		"SERIAL": media.report("serial", {})
	years.heard(kind, data, self)
	event.emit(kind, pos, data)

## Everything costs a little more every year.
func dear() -> float: return pow(1.043, clock.day_index() / 365.0)
func price(k: String) -> float: return snappedf(PlayerState.PRICES[k] * dear(), .05 if PlayerState.PRICES[k] < 10.0 and dear() > 1.01 else .01)
func prices() -> Dictionary:
	var o := {}; for k: String in PlayerState.PRICES: o[k] = price(k)
	return o
func rent() -> float: return snappedf(PlayerState.RENT * dear(), 1.0)
func wage() -> float: return snappedf(PlayerState.WAGE + float(player.work.get("raise", 0.0)) + .15 * int(clock.day_index() / 365.0), .01)

func home_pos(who: int) -> Vector3:
	var b: int = player.home if who < 0 else people[who].home
	var u: int = player.unit if who < 0 else people[who].unit
	if b < 0: return _alley(who)
	var bd := map.buildings[b]
	if u >= 0:
		for i in (range(bd.plan.spots.size() - 1, -1, -1) if who < 0 else range(bd.plan.spots.size())): if bd.plan.spots[i].t == "home%d" % u: return map.spot_pos(bd, i)
	return bd.door

func is_open(b: Dictionary) -> bool:
	var h := clock.hour()
	if media.stage == 3 and unease.shuts(self, b, h) or media.watch.get("hits", false) and media.watch.day == clock.day_index() and h > 13.0 and b.kind not in ["apts", "hotel", "police", "clinic"]: return false
	match b.kind:
		"mart", "hotel", "apts", "police", "clinic", "gas", "depot": return true
		"church": return h >= 8.0 and h < 20.0
		"bank": return h >= 9.0 and h < 16.0 and not clock.is_weekend() and clock.holiday() == ""
		"garage": return h >= 8.0 and h < 18.0 and clock.weekday() != 0
		"warehouse": return h >= 6.0 and h < 17.0 and not clock.is_weekend()
		"gym": return h >= 7.0 and h < 22.0
		"diner": return h >= 6.0 or h < 1.0
		"cafe": return h >= 7.0 and h < 22.5
		"bar": return h >= 15.0 or h < 3.5
		"club": return h >= 20.0 or h < 4.5
		"laundry": return h >= 6.0 and h < 23.0
		"office": return h >= 8.0 and h < 18.0 and not clock.is_weekend()
	return h >= 9.0 and h < 19.3 and clock.holiday() == ""

func lit(b: int) -> bool:
	return is_open(map.buildings[b])

func light(p: Vector3) -> float:
	var l := map.light_at(p, clock.daylight() * (1.0 - .5 * weather.cloud), lit)
	if l < .5 and media.ways.street > .3: for q in Unease.floods(p): l = maxf(l, .5 * (1.0 - smoothstep(5.0, 15.0, q.distance_to(p))))
	return l

## How frightened the neighborhood around a point is.
func fear_at(p: Vector3) -> float: return media.at(CityMap.area_at(p))

func ambient(p: Vector3) -> float:
	var b := map.building_at(p)
	var loud := 0.0
	if b >= 0 and lit(b): loud = {"club": 92.0, "bar": 72.0, "diner": 60.0, "laundry": 62.0}.get(map.buildings[b].kind, 40.0)
	var show := clock.fireworks(); if show > 0.0 and weather.rain < .4: loud = maxf(loud, (46.0 + 26.0 * show) - (14.0 if b >= 0 else 0.0))
	return Senses.ambient_db(clock.hour(), weather.rain * (.35 if b >= 0 else 1.0), loud)

## --- time ---
func step(dt: float) -> void:
	carry += dt
	while carry >= TICK - 1e-9:
		carry -= TICK
		tick()

func tick() -> void:
	if over != "": return
	ticks += 1
	var gs := TICK * SCALE
	clock.seconds += gs
	weather.step(clock, rng.weather, gs)
	for i in range(ticks % 3, people.size(), 3):  # people streets away are thought about eight times less often
		var n := people[i]
		if i == lure.who and n.alarm == "": continue
		if n.far and n.alarm == "" and n.wounds.is_empty():
			if (i / 3 + ticks / 3) % 8 == 0: _person(n, TICK * 24.0)
		else: _person(n, TICK * 3.0)
	if lure.who >= 0 and people[lure.who].alarm == "": _person(people[lure.who], TICK)  # step for step with him
	if ticks % 15 == 0: _reach()
	if ticks % 30 == 0: unease.beat(self, TICK * 30.0); lure.beat(self, TICK * 30.0); if player.seat >= 0: _seated()
	if shadow.on: shadow.step(self, TICK)
	if ticks % 30 == 15: manners.beat(self); motor.second(self)
	if ticks % 30 == 7: passers.beat(self)
	traffic.centre = CityMap.ground(player.pos)
	traffic.wet = weather.wetness
	if ticks % 6 == 0: _road_users()
	traffic.step(TICK, rng.traffic); buses.step(self, TICK)
	police.step(self, TICK, rng.police)
	if player_active: player.live(TICK, gs, weather.temp_c)
	_hourly()

## Skip ahead (sleep, a shift). Same schedules, injuries, police and detective, minus the walking.
func skip(game_minutes: float, sleeping := false) -> void:
	if not lure.idle(): lure.part(self, true)
	coarse = true; police.off_road(self); for c: Dictionary in manners.chats.duplicate(): manners._part(self, c)
	var left := game_minutes
	while left > 0.0 and over == "":
		var m := minf(left, 5.0)
		left -= m
		clock.seconds += m * 60.0
		weather.step(clock, rng.weather, m * 60.0)
		var real := m * 60.0 / SCALE
		for n in people:
			if n.alarm != "":
				if n.alarm in ["call", "get_help"]: _phone_in(n)
				n.alarm = ""
			if not n.wounds.is_empty() and n.suffer(real, clock.seconds): _died(n)
			if clock.seconds > n.until and n.alive and not n.gone: _settle(n)
		var at := 0.0
		while at < real:  # fine steps only while police have something to do
			var ds := .5 if police.busy() else 15.0
			police.step(self, ds, rng.police); at += ds
		player.live(real, m * 60.0, weather.temp_c, sleeping)
		player.running = false
		if not unease.post.is_empty(): unease._post(self)
		_hourly()
	coarse = false
	for n in people:
		if n.alive and not n.gone and n.alarm == "": _settle(n)
	_reach(); _underway(); passers.beat(self, true)

## A city looked at again is already busy: some are halfway down the street, and nobody's errand started on the same minute.
func _underway() -> void:
	var r: RandomNumberGenerator = rng.people
	for n in people:
		if not n.alive or n.gone or n.in_custody or n.down() or n.alarm != "" or n.act in ["gone", "away", "sleep"]: continue
		n.until = clock.seconds + maxf(0.0, n.until - clock.seconds) * r.randf()
		var from := Vector3.INF; var to := n.pos; var walking: bool = n.act == "stroll" and n.place < 0
		if walking: from = n.pos; to = _on_walk(r, n.pos); n.set_meta("aim", [-1, -1])
		elif not n.far and n.place >= 0 and n.act not in ["home", "work", "lobby"] and r.randf() < .14:
			from = map.buildings[n.home].outside if n.home >= 0 and n.home != n.place and map.buildings[n.home].door.distance_to(n.pos) < 260.0 else _on_walk(r, map.buildings[n.place].outside)
		if from == Vector3.INF or CityMap.aloft(from) != CityMap.aloft(to) or from.distance_to(to) > 290.0 or from.distance_to(to) < 3.0: continue
		n.pos = from; n.place = map.building_at(from); _go(n, to, gait_speed(n))
		var left := 0.0; var a := n.pos
		for q in n.path: left += CityMap.leg(a, q); a = q
		left *= r.randf_range(.0, .8); a = n.pos
		while n.path_i < n.path.size() - 1 and left > CityMap.leg(a, n.path[n.path_i]): left -= CityMap.leg(a, n.path[n.path_i]); a = n.path[n.path_i]; n.path_i += 1
		if n.path_i < n.path.size(): var d := n.path[n.path_i] - a; n.pos = a + d.limit_length(left); d.y = 0.0; if d.length() > .1: n.heading = atan2(-d.x, -d.z)
		n.place = map.building_at(n.pos); n.until = maxf(n.until, clock.seconds + 60.0)
		if walking and r.randf() < .24 + (.8 * n.fear if Unease.dark(self) else 0.0): unease.pair_up(self, n)

func _reach() -> void:
	for n in people: n.far = n.pos.distance_squared_to(player.pos) > 170.0 * 170.0

func _alley(who: int) -> Vector3:
	var i := who % CityData.ALLEYS.size(); var l: Dictionary = CityData.ALLEYS[i]
	return map.off_path(Vector3(l.x + (2.0 if who % 4 < 2 else -2.0), 0, l.z0 + 28.0 + fmod(who * 37.0, l.z1 - l.z0 - 50.0)))

func _hourly() -> void:
	var h := int(clock.unix() / 3600)
	if h == last_hour: return
	last_hour = h
	var hr := int(clock.hour())
	cases.hour(self, rng.case)
	cases.run_orders(self, rng.case)
	_density()
	_bodies_age()
	if hr == 5 and clock.day_index() != last_media_day:
		last_media_day = clock.day_index()
		_sketches()
		media.step_day(self, rng.media)
		emit("PAPER", Vector3.ZERO, {"day": last_media_day})
	if hr == 4: lure.day(self); years.day(self); passers.day(self)
	shadow.hourly(self); leavings.hourly(self); goods.hourly(self); theft.hourly(self); motor.hourly(self)
	if hr == 6 and not years.passing: unease.day(self)
	if hr == 23 and last_job_day != clock.day_index():
		last_job_day = clock.day_index()
		_job_day()
	if hr == 12 and clock.day_index() >= player.rent_due_day and not player.evicted and player.rent_late < 9:
		player.rent_late += 1
		emit("RENT", home_pos(-1), {"late": player.rent_late})
		if player.rent_late >= 4 and not player.evicted: player.evicted = true; emit("EVICTED", home_pos(-1), {})
	for n in people:
		if not n.alive or n.gone: continue
		if years.passing and hr != 6: continue
		var area: String = map.buildings[n.home].area if n.home >= 0 else CityMap.area_at(n.pos)
		n.fear = maxf(maxf(media.at(area) * (1.1 - n.bold * .5), n.fear * (.97 if not years.passing else .6)), n.grief * .5)
		n.trust *= .998 if not years.passing else .995
		if rng.people.randf() < .05 * n.social: _gossip(n)

func _density() -> void:
	var h := clock.hour()
	var rush := exp(-pow((h - 8.2) / 1.2, 2)) + exp(-pow((h - 17.6) / 1.6, 2)) + .5 * exp(-pow((h - 12.4) / 1.2, 2))
	var night := .55 * exp(-pow((fposmod(h + 12.0, 24.0) - 11.0) / 2.4, 2)) * (1.0 if clock.weekday() >= 5 or clock.weekday() == 0 else .35)
	traffic.year = clock.date().year; traffic.target = int(8 + 26 * clampf(rush + night + .35 * smoothstep(6, 9, h) * (1.0 - smoothstep(20, 23, h)), 0, 1.15))

func _road_users() -> void:
	var o := []
	if player_active and map.building_at(player.pos) < 0: o.append(player.pos)
	traffic.unblock()
	if not player.inside_car and not traffic.block(CityMap.ground(player.car_pos)): o.append(player.car_pos)
	for q: Dictionary in motor.rides: if q.pos.distance_squared_to(player.pos) < 90000.0: traffic.block(q.pos)
	for n in people:
		if n.place < 0 and not n.far and not n.hidden and not n.gone and n.speed > .1:
			for a in CityMap.AVENUES:
				if absf(n.pos.x - a.x) < a.w * .5: o.append(n.pos)
			for s in CityMap.STREETS:
				if absf(n.pos.z - s.z) < CityMap.STREET_W * .5: o.append(n.pos)
	var shut := []
	for s: Dictionary in police.scenes.values():
		if s.body >= 0 and not people[s.body].gone and CityMap.kind_at(s.pos.x, s.pos.z) == "road" and s.pos.y < 1.0: traffic.block(s.pos, 8.0); shut.append(s.pos)  # round it, one at a time
	for u in police.units: for k: Dictionary in u.cops: if not shut.any(func(p: Vector3) -> bool: return p.distance_to(k.pos) < 5.5): o.append(k.pos)
	for k: Dictionary in police.ambulance.medics: o.append(k.pos)
	traffic.obstacles = o

## --- everyday life ---
func _choose(n: Npc) -> Dictionary:
	if n.taste == "visitor" and not n.gone and not n.in_custody: return passers.choose(self, n)
	if n.gone or n.in_custody: return {"act": "gone", "place": n.home, "types": [], "hours": 6.0}
	if not unease.gathering.is_empty() and unease.called(self, n) and Population.on_shift(n, clock.hour(), clock.weekday()) <= 0.0:
		return {"act": unease.gathering.kind, "place": unease.gathering.b, "types": ["pew", "seat"] if unease.gathering.b >= 0 else [], "hours": maxf(.2, (unease.gathering.to - clock.seconds) / 3600.0 + .1 * Unease.mark(n.id, 2))}
	if years.passing == false and media.ways.home > .35 and unease.elsewhere(self, n): return {"act": "away", "place": -1, "types": [], "hours": fposmod(7.0 - clock.hour(), 24.0) + Unease.mark(n.id, 3)}
	var p := Population.plan(n, clock.hour(), clock.is_weekend() or clock.holiday() != "", rng.people, weather.rain < .15, n.fear, clock.weekday())
	var act: String = p[0]
	var show := clock.fireworks() if clock.date().month != 12 or clock.hour() > 22.5 else 0.0
	if show >= .30 and weather.rain < .15 and (act != "work") and (act != "sleep" or n.age < 60 and Unease.mark(n.id, 71) < .5) and Unease.mark(n.id, 70) < .55 - n.fear * .5: return {"act": "watch", "place": -1, "types": [], "hours": .8}  # the whole city stands about looking up
	# Free time bends toward whatever is most lacking.
	if act in ["home", "stroll", "shop"] and n.needs.hunger > .8: act = "eat"
	var b := -1; var types := []
	var r: RandomNumberGenerator = rng.people
	match act:
		"home", "sleep":
			b = n.home
			types = ["bed%d" % n.unit] if act == "sleep" and n.unit >= 0 else _around(n) if n.unit >= 0 else ["upstairs"]
			if b < 0: act = "alley"
		"lobby": b = n.home if n.home >= 0 and map.buildings[n.home].kind == "hotel" else _some(["hotel"], n); types = ["seat"]
		"work":
			b = n.work; types = ["work", "staff"]
			if b < 0 or not is_open(map.buildings[b]): act = "home"; b = n.home; types = ["home%d" % n.unit] if n.unit >= 0 else ["upstairs"]
		"eat": b = _some(["diner", "cafe"], n); types = ["seat", "queue"]
		"bar": b = _some(["bar"], n); types = ["seat", "wander"]
		"club": b = _some(["club"], n); types = ["dance", "seat"]
		"shop": b = _some(["mart", "thrift", "pharmacy", "hardware", "laundry", "records", "barber", "pawn", "books", "electronics"], n); types = ["browse", "queue", "seat"]
		"records": b = _some(["records", "books"], n); types = ["browse"]
		"laundry": b = _some(["laundry"], n); types = ["seat", "browse"]
		"church": b = _some(["church"], n); types = ["pew"]
		"gym": b = _some(["gym"], n); types = ["browse", "seat"]
		"visit":
			for id: int in n.friends:
				var f := people[id]
				if b < 0 and f.household != n.household and f.alive and not f.gone and f.unit >= 0 and f.act == "home" and f.place == f.home and f.pos.distance_to(n.pos) < 260.0: b = f.home; types = ["home%d" % f.unit]
			if b < 0: act = "stroll" if clock.hour() < 21.0 and weather.rain < .15 else "home"
			if act == "home": b = n.home; types = ["home%d" % n.unit] if n.unit >= 0 else ["upstairs"]
	if act in ["eat", "bar", "club", "shop", "records", "lobby", "laundry", "church", "gym"] and b < 0:
		act = "stroll" if weather.rain < .15 else "home"
		if act == "home": b = n.home; types = ["home%d" % n.unit] if n.unit >= 0 else ["upstairs"]
	if act == "eat": n.needs.hunger = 0.0
	n.needs.hunger = minf(1.0, n.needs.hunger + .1 * p[1])
	return {"act": act, "place": b, "types": types, "hours": p[1]}

## At home people move between rooms: mostly sitting, cooking or eating, now and then the bathroom, the phone or the yard.
func _around(n: Npc) -> Array:
	var r: float = rng.people.randf(); var h := "home%d" % n.unit
	if r < .08: return ["bath%d" % n.unit, h]
	if r < .14: return ["call%d" % n.unit, h]
	if r < .22 and clock.daylight() > .3: return ["court", "shared", h]
	return [h]

func _some(kinds: Array, n: Npc) -> int:
	var best := -1; var score := -1e9
	for k: String in kinds:
		for b: int in map.by_kind.get(k, []):
			if not is_open(map.buildings[b]): continue
			var s: float = rng.people.randf() * 120.0 - n.pos.distance_to(map.buildings[b].door) * .7
			if s > score: score = s; best = b
	return best

func _free_spot(n: Npc, b: int, types: Array) -> int:
	var plan: Dictionary = map.buildings[b].plan
	for t: String in types:
		var o := []
		for i in plan.spots.size():
			if plan.spots[i].t == t and not _occupied.has(b * 1000 + i): o.append(i)
		if not o.is_empty(): return o[rng.people.randi() % o.size()]
		if t.begins_with("bed") or t.begins_with("home") or t == "upstairs":
			for i in plan.spots.size(): if plan.spots[i].t == t: return i
	return -1

func _release(n: Npc) -> void:
	if n.spot >= 0 and n.place >= 0 and _occupied.get(n.place * 1000 + n.spot, -1) == n.id: _occupied.erase(n.place * 1000 + n.spot)
	n.spot = -1

func _target(n: Npc, c: Dictionary) -> Vector3:
	var r: RandomNumberGenerator = rng.people; n.remove_meta("lean")
	n.act = c.act
	n.until = clock.seconds + c.hours * 3600.0
	if c.act in ["gone", "away"]:
		n.set_meta("aim", [-1, -1]); if n.taste == "visitor" and c.act == "away": passers.rest(self, n)
		return n.pos
	if c.place >= 0:
		var s := _free_spot(n, c.place, c.types)
		if s < 0:
			n.act = "stroll"; n.until = clock.seconds + 1500.0
			n.set_meta("aim", [-1, -1])
			return _on_walk(r, map.buildings[c.place].outside)  # full: they look in and walk on
		_occupied[c.place * 1000 + s] = n.id
		n.set_meta("aim", [c.place, s])
		return map.spot_pos(map.buildings[c.place], s)
	n.set_meta("aim", [-1, -1])
	match c.act:
		"beach" when CityMap.mainland(n.pos) and rng.people.randf() < .8: return Vector3(-661.0 + r.randf_range(-9, 9), 0, r.randf_range(-120, 220))
		"domino" when n.pos.x < -800.0 and n.pos.z > 100.0: var d: Dictionary = map.domino[n.id % map.domino.size()]; var q := (n.id / 5) % 4; n.set_meta("seat", [d.pos, q]); return d.pos + Vector3(0, 0, .95).rotated(Vector3.UP, q * PI * .5)
		"beach": return map.beach_spots[r.randi() % map.beach_spots.size()] + Vector3(r.randf_range(-2, 2), 0, r.randf_range(-2, 2))
		"watch":  # wherever there is open sky over water, or their own street
			if CityMap.mainland(n.pos) and r.randf() < .8: return Vector3(-661.0 + r.randf_range(-9, 9), 0, r.randf_range(-120, 220))
			if n.pos.distance_to(Vector3(110, 0, n.pos.z)) < 260.0: return map.beach_spots[r.randi() % map.beach_spots.size()] + Vector3(r.randf_range(-3, 3), 0, r.randf_range(-3, 3))
			return _on_walk(r, n.pos)
		"bench":
			for go in 5: var q := _sit_on(_bench(n, r).pos, n); if q != Vector3.INF: return q
			n.act = "stroll"; return _on_walk(r, n.pos)
		"bus":
			var st: Dictionary = buses.stops[n.get_meta("stop")]; var q := _sit_on(st.pos, n); n.until = clock.seconds + 2400.0 + r.randf() * 1500.0
			if q != Vector3.INF and (n.id % 3 > 0 or n.age > 60): return q
			var out_ := -signf((CityMap.on_road(st.sign).pos - st.sign).x)
			for go in 9:
				q = st.sign + Vector3(out_ * r.randf_range(.1, 1.1), 0, r.randf_range(.5, 3.4)); var free_ := map.building_at(q) < 0
				for m in people: if absf(m.pos.x - q.x) < .75 and absf(m.pos.z - q.z) < .75 and m != n or m.path.size() > 0 and m != n and m.path[-1].distance_squared_to(q) < .5: free_ = false; break
				if free_: return q
			n.act = "pass"; return _on_walk(r, n.pos)
		"alley": return _alley(n.id)
		"vigil": return unease.stand(self, n)
		"pass": n.until = clock.seconds + 60.0; return n.get_meta("way", _on_walk(r, n.pos))
	n.until = clock.seconds + 1200.0
	if n.id % 5 < 3 and n.age < 66 and r.randf() < .6:  # nobody stands in the middle of a pavement for twenty minutes
		for go in 14:
			var q: Dictionary = map.leans[r.randi() % map.leans.size()]
			if absf(q.pos.x - n.pos.x) > 170.0 or absf(q.pos.z - n.pos.z) > 170.0: continue
			var free_ := true
			for m in people: if absf(m.pos.x - q.pos.x) < 1.0 and absf(m.pos.z - q.pos.z) < 1.0 or m.path.size() > 0 and m.path[-1].distance_squared_to(q.pos) < 1.0: free_ = false; break
			if free_: n.set_meta("lean", q.f); return q.pos
	return _on_walk(r, n.pos)

## One end of a bench or the other, if somebody has not got it.
func _sit_on(at: Vector3, n: Npc) -> Vector3:
	for e: float in ([-.45, .45] if n.id % 2 == 0 else [.45, -.45]):
		var q := at + Vector3(0, 0, e); var free_ := true
		for m in people: if m != n and not m.hidden and (absf(m.pos.x - q.x) < .6 and absf(m.pos.z - q.z) < .6 or m.path.size() > 0 and m.path[-1].distance_squared_to(q) < .3): free_ = false; break
		if free_: return q
	return Vector3.INF

func _bench(n: Npc, r: RandomNumberGenerator) -> Dictionary:
	var best: Dictionary = map.benches[0]; var bd := 1e9
	for b: Dictionary in map.benches:
		var d: float = b.pos.distance_to(n.pos) + r.randf() * 160.0
		if d < bd: bd = d; best = b
	return best

## A point on a sidewalk within a few blocks.
func _on_walk(r: RandomNumberGenerator, near: Vector3) -> Vector3:
	for go in 8:
		var p := near + Vector3(r.randf_range(-150, 150), 0, r.randf_range(-150, 150)); var on := CityMap.on_road(p)
		if on.d > 60.0 or CityMap.in_water(on.pos.x, on.pos.z, 3.0): continue
		var s: Dictionary = on.span; var e := 1.0 if r.randf() < .5 else -1.0; var half: float = CityMap.STREET_W * .5
		if s.axis == 0: half = CityMap.ave(s.name).w * .5
		var q: Vector3 = on.pos + (Vector3(e, 0, 0) if s.axis == 0 else Vector3(0, 0, e)) * (half + CityMap.WALK * .5 + r.randf_range(-.8, .8))
		if q.x > CityMap.WEST + 6.0 and q.z > (CityMap.NORTH + 4.0 if q.x < -600.0 else CityMap.BEACH_N + 4.0) and q.z < (CityMap.SOUTH - 4.0 if q.x < -600.0 else CityMap.BEACH_S - 6.0) and CityMap.kind_at(q.x, q.z) in ["walk", "span"]: return q
	var g := map.graph.get_point_position(map.graph.get_closest_point(Vector2(near.x, near.z))); return Vector3(g.x, 0, g.y)

## Put someone where their schedule says they are, without a journey.
func _settle(n: Npc) -> void:
	_release(n)
	var c := _choose(n)
	n.pos = _target(n, c)
	n.path.clear(); n.speed = 0.0; n.ride = {}
	_arrive(n)

func _arrive(n: Npc) -> void:
	var aim: Array = n.get_meta("aim", [-1, -1]); n.remove_meta("against")
	n.place = aim[0]; n.spot = aim[1]
	n.speed = 0.0
	n.hidden = n.act in ["gone", "away"]
	n.pose = ""
	if n.place >= 0:
		var b := map.buildings[n.place]; var s: Dictionary = b.plan.spots[n.spot]
		n.heading = CityMap.heading(b, s.f)
		if s.t in ["upstairs", "staff"]: n.hidden = true
		elif s.has("p"): n.pose = s.p if s.p != "lie" or n.act == "sleep" else "sit"
		elif s.t.begins_with("bed"): n.pose = "lie"
		elif s.t == "pew": n.pose = "sit"
		elif s.t == "seat": n.pose = "eat" if n.act == "eat" and n.id % 2 == 0 else "sit"
		elif s.t.begins_with("home"): n.pose = "sit" if n.id % 2 == 0 and n.spot % 3 == 1 else ""
		elif s.t == "work": n.pose = "work" if n.id % 2 == 0 else ""
		if n.pose == "lie": n.pos = map.spot_pos(b, n.spot); n.set_meta("bed", [n.place, n.spot])
	else:
		n.place = map.building_at(n.pos)
		if n.act == "bus" and n.has_meta("stop"): n.heading = buses.stops[n.get_meta("stop")].f + (Unease.mark(n.id, 5) - .5) * .8; n.pose = "sit" if n.pos.distance_to(buses.stops[n.get_meta("stop")].pos) < .9 else ""
		elif n.act == "bench": n.pose = "sit"; n.heading = _bench_heading(n.pos)
		elif n.act == "domino" and n.has_meta("seat"): n.pose = "sit"; var d: Vector3 = n.get_meta("seat")[0] - n.pos; n.heading = atan2(-d.x, -d.z); n.remove_meta("seat")
		elif n.act == "alley": n.pose = "sit"
		elif n.act == "vigil" and not unease.gathering.is_empty(): var d: Vector3 = unease.gathering.pos - n.pos; n.heading = atan2(-d.x, -d.z)
		elif n.act == "beach": n.pose = "lie" if (n.id * 5 / 3) % 5 < 3 and clock.daylight() > .4 else ""; n.heading = -PI * .5
		elif n.has_meta("lean"): n.heading = n.get_meta("lean"); n.pose = "smoke" if n.id % 3 == 0 else ""; n.set_meta("against", true); n.remove_meta("lean"); n.until = maxf(n.until, clock.seconds + 900.0 + 90.0 * (n.id % 23))
		elif n.id % 3 == 0: n.pose = "smoke"

func _bench_heading(p: Vector3) -> float:
	for b: Dictionary in map.benches: if b.pos.distance_squared_to(p) < 1.0: return b.f
	return -PI * .5

## Beyond a few blocks nobody walks: out to the curb, into a car or a bus, and out again at the other end.
func _go(n: Npc, to: Vector3, speed: float) -> void:
	n.ride = {}; n.remove_meta("against")
	if n.alarm == "" and (CityMap.ground(n.pos).distance_to(CityMap.ground(to)) > 300.0 or CityMap.mainland(n.pos) != CityMap.mainland(to)):
		var b := map.building_at(n.pos); var curb: Vector3 = n.pos if b < 0 else map.way_in(map.buildings[b], n.pos).outside
		n.ride = {"to": to, "until": 0.0, "speed": speed}
		if b >= 0: to = curb
		else: to = _on_walk(rng.people, n.pos) if CityMap.kind_at(n.pos.x, n.pos.z) != "walk" else n.pos
	if n.pose in ["sit", "eat", "lie"] and n.alarm == "" and not coarse and not n.far: n.stagger = 1.1 if n.pose != "lie" else 3.0  # nobody leaves a chair already walking
	var bed := {}
	if n.pose == "lie" and n.alarm == "" and not coarse and not n.far and n.has_meta("bed"): var at_: Array = n.get_meta("bed"); if map.spot_pos(map.buildings[at_[0]], at_[1]).distance_to(n.pos) < .3: bed = map.bedside(map.buildings[at_[0]], at_[1], to)
	n.path = map.route(n.pos, to); n.path_i = 0; n.speed = speed; n.pose = ""; n.hidden = false
	if not bed.is_empty() and n.path.size() > 0:  # out the side of it, not through the headboard
		n.pos = bed.floor; n.path[0] = bed.floor; n.set_meta("rose", ticks)
	var aim: Array = n.get_meta("aim", [-1, -1])
	if n.act == "sleep" and aim[0] >= 0 and n.path.size() > 1 and not coarse and not n.far:
		bed = map.bedside(map.buildings[aim[0]], aim[1], n.path[-2]); if not bed.is_empty(): n.path[-1] = bed.floor
	if not n.far and n.alarm == "" and not coarse:  # nobody walks the exact middle of a pavement
		var e := (Unease.mark(n.id, 61) - .42) * 2.1
		for i in range(1, n.path.size() - 1):
			var d := n.path[i] - n.path[i - 1]; d.y = 0.0; if d.length() < 2.0 or CityMap.kind_at(n.path[i].x, n.path[i].z) != "walk" or CityMap.kind_at(n.path[i - 1].x, n.path[i - 1].z) == "road": continue
			var q := n.path[i] + Vector3(-d.z, 0, d.x).normalized() * e; if CityMap.kind_at(q.x, q.z) == "walk" and map.building_at(q) < 0: n.path[i] = q

func _ride(n: Npc) -> void:
	if n.ride.until <= 0.0:
		n.hidden = true; n.place = -2; n.speed = 0.0; n.ride.until = clock.seconds + n.pos.distance_to(CityMap.ground(n.ride.to)) / 11.0 * SCALE + 240.0
	elif clock.seconds > n.ride.until:
		var to: Vector3 = n.ride.to; var b := map.building_at(to); var speed: float = n.ride.speed; n.ride = {}; n.hidden = false
		n.pos = to if b < 0 else map.way_in(map.buildings[b], to).outside
		n.place = -1; _go(n, to, speed)

func gait_speed(n: Npc) -> float:
	return (1.42 if n.age < 60 else .98) * (1.0 + (n.bold - .5) * .25) * (1.12 if weather.rain > .2 else 1.0)

func _person(n: Npc, dt: float) -> void:
	if n.id == gripped:
		n.speed = 0.0; n.path.clear()
		if n.suffer(dt, clock.seconds): _died(n)
		return
	if n.id == lure.who and n.alarm == "" and not n.down():
		lure.walk(self, n, dt); if n.path_i < n.path.size() and not lure.in_car and n.id != held: _walk_on(n, dt)
		return
	if n.id == held and n.alarm == "" and not n.down(): n.speed = 0.0; return
	if (not n.wounds.is_empty() or n.air < 1.0) and n.alive:
		if n.suffer(dt, clock.seconds): _died(n)
	if not n.alive or n.gone or n.down(): n.speed = 0.0; return
	n.stagger = maxf(0.0, n.stagger - dt)
	if n.alarm != "": _alarmed(n, dt)
	elif n.in_custody: return
	elif n.has_meta("chat"): n.speed = 0.0; n.until = maxf(n.until, clock.seconds + 1.0)
	elif not n.ride.is_empty() and n.path_i >= n.path.size(): _ride(n)
	elif n.path_i >= n.path.size() and clock.seconds > n.until:
		_release(n)
		var c := _choose(n)
		var to := _target(n, c)
		n.note(clock, "%s%s" % [n.act, " at " + map.buildings[c.place].name if c.place >= 0 else ""])
		if n.act in ["gone", "away"] or n.pos.distance_to(to) < .4: _arrive(n)
		else:
			var from := n.place; _go(n, to, gait_speed(n))
			if not years.passing and not unease.together(self, n, c) and n.fear > .28: unease.company(self, n, c, from)
	if n.path_i < n.path.size(): _walk(n, dt)
	if (n.id + ticks / 3) % 5 == 0 and not n.hidden: _notice(n)

func _walk(n: Npc, dt: float) -> void:
	if n.stagger > 0.0: return
	var left := n.speed * dt * (1.0 if n.trauma != "impaired" else .45)
	# Waiting at the curb: people cross avenues when no car is close, unless bold or panicking.
	while left > 0.0 and n.path_i < n.path.size():
		var g := n.path[n.path_i]
		var to := g - n.pos; to.y = 0.0
		var d := to.length()
		if d > 1500.0: n.pos = g; n.path_i += 1; n.stagger = 1.2 if n.alarm == "" else .3; continue  # the elevator
		if d > .02: n.heading = lerp_angle(n.heading, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * dt))
		if n.alarm == "" and _at_curb(n, to):
			n.speed = maxf(n.speed, .01); n.set_meta("wait", true); return
		if n.has_meta("wait"): n.remove_meta("wait")
		if d <= left: n.pos = g; left -= d; n.path_i += 1
		else: n.pos += (g - n.pos) * (left / d); left = 0.0
	if n.path_i >= n.path.size():
		if not n.ride.is_empty() and n.alarm == "": return
		if n.alarm == "": _arrive(n)
		else: n.speed = 0.0; n.place = map.building_at(n.pos)
	else: n.place = -2 if n.hidden else map.building_at(n.pos) if ticks % 9 < 3 else n.place

## Beside someone: the same feet, without arriving anywhere.
func _walk_on(n: Npc, dt: float) -> void:
	var left := n.speed * dt; if n.stagger > 0.0: n.stagger -= dt; return
	while left > 0.0 and n.path_i < n.path.size():
		var to := n.path[n.path_i] - n.pos; to.y = 0.0; var d := to.length()
		if d > 1500.0: n.pos = n.path[n.path_i]; n.path_i += 1; continue
		if d > .02: n.heading = lerp_angle(n.heading, atan2(-to.x, -to.z), 1.0 - exp(-9.0 * dt))
		if d <= left: n.pos = n.path[n.path_i]; left -= d; n.path_i += 1
		else: n.pos += (n.path[n.path_i] - n.pos) * (left / d); left = 0.0

## The curbs, by the metre: which street or avenue one is standing at the edge of, if any.
static var _curb_x := {}; static var _curb_z := {}
static func _curbs() -> void:
	for s: Dictionary in CityMap.STREETS: for q in range(floori(s.z - CityMap.STREET_W * .5 - 1.9), floori(s.z + CityMap.STREET_W * .5 + 1.9) + 1): if not _curb_z.has(q): _curb_z[q] = []; _curb_z[q].append(s)
	for a: Dictionary in CityMap.AVENUES: for q in range(floori(a.x - a.w * .5 - 1.9), floori(a.x + a.w * .5 + 1.9) + 1): if not _curb_x.has(q): _curb_x[q] = []; _curb_x[q].append(a)

func _at_curb(n: Npc, to: Vector3) -> bool:
	if n.far or n.act == "board": return false
	if _curb_z.is_empty(): _curbs()
	if absf(to.z) > .08: for s: Dictionary in _curb_z.get(floori(n.pos.z), []):
		var dz: float = n.pos.z - s.z
		if to.z * dz < -1.0 and absf(dz) < CityMap.STREET_W * .5 + 1.9 and absf(dz) > CityMap.STREET_W * .5 and n.pos.x > s.x0 - 30.0 and n.pos.x < s.x1:
			for c: Dictionary in traffic.cars:
				if absf(c.pos.z - s.z) < CityMap.STREET_W * .5 and c.v > 1.0 and absf(c.pos.x - n.pos.x) < 20.0 and (n.pos.x - c.pos.x) * -sin(c.heading) > -2.0: return true
	if absf(to.x) > .08: for a: Dictionary in _curb_x.get(floori(n.pos.x), []):
		var dx: float = n.pos.x - a.x
		if to.x * dx < -1.0 and absf(dx) < a.w * .5 + 1.9 and absf(dx) > a.w * .5:
			for c: Dictionary in traffic.cars:
				if absf(c.pos.x - a.x) < a.w * .5 and c.v > 1.0 and absf(c.pos.z - n.pos.z) < 24.0 and (n.pos.z - c.pos.z) * -cos(c.heading) > -2.0: return true
	return false

## --- noticing the player and the dead ---
func _notice(n: Npc) -> void:
	if player_active and not player.inside_car:
		var d := n.pos.distance_to(player.pos)
		if d < 48.0:
			var angle := absf(angle_difference(n.heading, atan2(-(player.pos.x - n.pos.x), -(player.pos.z - n.pos.z))))
			var lum := light(player.pos)
			var q := Senses.view_quality(d, lum, weather.rain, angle, .5 if n.pose in ["sit", "eat", "work"] else .85) if n.pose != "lie" or n.act != "sleep" else 0.0
			if player.sneaking: q *= .6
			if q > .05 and map.barrier(n.pos, player.pos).clear: _sees_player(n, q, lum, d)
	for i: int in _bodies:
		var v := people[i]
		if v.stash != "" or v.gone or v == n: continue
		if n.pos.distance_to(v.pos) < 34.0 and not (n.alarm in ["get_help", "call", "flee"]):
			var a := absf(angle_difference(n.heading, atan2(-(v.pos.x - n.pos.x), -(v.pos.z - n.pos.z))))
			if n.act != "sleep" and rng.witness.randf() < Senses.view_quality(n.pos.distance_to(v.pos), light(v.pos), weather.rain, a, .8) * .6 and map.barrier(n.pos, v.pos).clear:
				find_body(n, v)

## Could this person make him out from where they are?
func sees(n: Npc, at: Vector3) -> bool:
	if n.act == "sleep" or n.hidden or not n.alive: return false
	var a := absf(angle_difference(n.heading, atan2(-(at.x - n.pos.x), -(at.z - n.pos.z))))
	return Senses.view_quality(n.pos.distance_to(at), light(at), weather.rain, a, .8) > .15 and map.barrier(n.pos, at).clear

func _sees_player(n: Npc, q: float, lum: float, d: float) -> void:
	var p := player
	if n.knows_player and rng.witness.randf() < q * .25:  # ordinary recognition: the raw stuff of alibis
		var last: Dictionary = n.memories[-1] if n.memories and n.memories[-1].kind == "sighting" else {}
		if last.is_empty() or clock.seconds - last.time > 2400.0:
			remember(n, "sighting", p.pos, {}, .9, 0.0, -1)
	var alarm := 0.0; var why := ""
	if locks.trespass(self, n) and n.act != "door":
		if n.trust > .55 and p.blood < .1 and not p.weapon_out: locks.welcome[Locks.key(n.home, n.unit)] = clock.seconds + 1200.0; emit("SURPRISED", n.pos, {"who": n.id}); return
		alarm = .95; why = "intruder"
	elif p.dragging >= 0: alarm = 1.0; why = "body"
	elif p.weapon_out and p.weapon != "hands": alarm = .85; why = "weapon"
	elif p.blood > .25: alarm = p.blood * .8; why = "blood"
	elif p.shows("hammer") or p.shows("knife") or p.shows("pistol"): alarm = .25; why = "weapon"
	if alarm <= 0.0 and p.gloves and q > .3 and weather.temp_c > 18.0 and rng.witness.randf() < .05 and n.alarm == "":  # leather, in this
		var g := _recent_incident(p.pos); n.glance = 1.2; n.suspicion = minf(1.0, n.suspicion + .02); stats.gloves = stats.get("gloves", 0) + 1
		if g >= 0 and not n.memories.any(func(m: Dictionary) -> bool: return m.kind == "odd" and m.incident == g): remember(n, "odd", p.pos, Senses.observe(rng.witness, p.attrs(), minf(1.0, q * 1.3), .1, false, lum), q, .1, g)
	if alarm <= 0.0 or q < .15 or n.alarm != "" or rng.witness.randf() > q * alarm: return
	var inc := people[p.dragging].incident if p.dragging >= 0 else _recent_incident(p.pos)
	remember(n, "intruder" if why == "intruder" else "blood_person" if why == "blood" else "armed_person" if why == "weapon" else "body_person", p.pos, Senses.observe(rng.witness, p.attrs(), q, .5, why == "weapon", lum), q, .5, inc)
	n.threat = true
	n.note(clock, "saw player at %.0f m: %s, quality %.2f" % [d, why, q])
	if alarm > .5: frighten(n, p.pos, alarm, "burglary" if why == "intruder" else "suspicious" if why != "body" else "body", why == "weapon" or p.weapon_out and p.weapon != "hands")
	if why == "intruder" and unease.armed(self, n) and n.bold > .38 and d < 9.0: n.alarm = "gun"; n.alarm_t = 0.0; n.path.clear(); n.speed = 0.0
	if why == "intruder": emit("INTRUDER", n.pos, {"who": n.id}); if rng.witness.randf() < .5: scream(n)

func _recent_incident(near: Vector3) -> int:
	for i in range(cases.incidents.size() - 1, -1, -1):
		var c: Dictionary = cases.incidents[i]
		if clock.seconds - c.time < 7200.0 and c.pos.distance_to(near) < 160.0: return c.id
	return -1

func remember(n: Npc, kind: String, pos: Vector3, attrs_: Dictionary, conf: float, stress: float, incident: int) -> void:
	n.memories.append({"kind": kind, "time": clock.seconds, "pos": pos, "attrs": attrs_, "conf": conf, "stress": stress, "incident": incident, "told": false, "plate": conf > .85 and stress < .4})
	if n.memories.size() > 14: n.memories.pop_front()

func recall(m: Dictionary) -> float:
	return m.conf * Senses.retention((clock.seconds - m.time) / 3600.0)

## A loud or violent thing happened. Everyone in range hears, sees, interprets, reacts.
func disturb(kind: String, pos: Vector3, db: float, incident: int, by_player: bool, victim: int) -> int:
	var witnesses := 0
	var crowd: Array = []
	var lum := light(pos)
	for n in people:
		if not n.alive or n.gone or n.down() or n.id == victim or n.in_custody or n.act == "away": continue
		var d := n.pos.distance_to(pos)
		if d > 420.0: continue
		var bar: Dictionary = map.barrier(n.pos, pos) if d < 160.0 else {"walls": 1 if n.place >= 0 else 0, "clear": false}
		var again: Array = n.get_meta("heard", [-2, 0]); var rank: int = {"struggle": 1, "scream": 2, "break_in": 2, "gunshot": 3}.get(kind, 0)
		var heard: bool = rng.witness.randf() < Senses.p_hear(Senses.heard_db(db, d, bar.walls + (1 if n.hidden else 0)), ambient(n.pos) + (14.0 if n.act == "sleep" else 0.0))
		var q := 0.0
		if bar.clear and not n.hidden and not (n.act == "sleep" and not heard):
			var angle := absf(angle_difference(n.heading, atan2(-(pos.x - n.pos.x), -(pos.z - n.pos.z))))
			if heard: angle *= .35  # people turn toward a noise
			q = Senses.view_quality(d, lum, weather.rain, angle, .8)
		if q <= .08 and incident >= 0 and again[0] == incident and again[1] >= rank and (rank < 3 or rng.witness.randf() > .3): continue  # they have made up their mind what that is
		if heard and incident >= 0: n.set_meta("heard", [incident, maxi(rank, again[1] if again[0] == incident else 0)])
		if q > .08 or heard: crowd.append([n, d, q, heard])
	var ears := []; var faint: float = .2 if kind == "struggle" else .08  # two people close together in the dark could be anything
	for c: Array in crowd:
		var n: Npc = c[0]
		if c[2] > faint and kind != "noise":
			witnesses += 1
			var at := Senses.observe(rng.witness, player.attrs(), c[2], .75, player.weapon != "hands", lum) if by_player else {}
			remember(n, kind, pos, at, c[2], .75, incident)
			n.threat = by_player
			if by_player and n.knows_player and c[2] > .45: n.memories[-1].named = true
			n.note(clock, "saw %s at %.0f m, quality %.2f" % [kind, c[1], c[2]])
			frighten(n, pos, 1.0 if kind != "break_in" else .6, {"gunshot": "shooting", "break_in": "burglary"}.get(kind, "assault"), player.weapon == "pistol", crowd.size(), victim)
		else:
			var sure := _interpret(n, kind, c[1])
			n.note(clock, "heard %s at %.0f m, took it for %s" % [kind, c[1], "trouble" if sure > .5 else "nothing much"])
			if sure > .5:
				remember(n, "heard_" + kind, pos, {}, .5, .3, incident)
				ears.append(c)
				if n.place < 0 and n.alarm == "" and c[1] < 70.0 and kind != "struggle": frighten(n, pos, .5 if kind == "gunshot" else .25, "", false, crowd.size())
	stats.witnessed += witnesses
	if not ears.is_empty(): _who_rings(kind, pos, ears, incident)
	return witnesses

## Everybody who heard it and thought it was trouble waits for somebody else to ring. So one or two do, or nobody.
func _who_rings(kind: String, pos: Vector3, ears: Array, incident := -1) -> void:
	var r: RandomNumberGenerator = rng.witness; var worry := 0.0; var most := 0.0
	var here := map.building_at(pos); var heard := 0.0  # next door, through a wall, nobody mistakes it for a truck
	for c: Array in ears: worry += c[0].fear * .5 + c[0].civic * .5; heard += 3.0 if here >= 0 and c[0].place == here and kind in ["gunshot", "break_in"] else 1.0
	var odds: float = {"gunshot": .86, "break_in": .6, "scream": .42, "struggle": .07}.get(kind, .02) * (1.0 - exp(-heard / 5.0)) * clampf(.62 + .8 * worry / ears.size(), .5, 1.35)
	if incident >= 0:  # the second scream changes few minds that the first one did not
		var inc: Dictionary = cases.incidents[incident]; var before: int = inc.get("ears_" + kind, 0); inc["ears_" + kind] = before + 1; if before > 0: odds *= .2
	for go in 3:
		if r.randf() > odds: return
		var pick: Npc = null; most = 0.0
		for c: Array in ears: var n: Npc = c[0]; if n.alarm not in ["call", "get_help"] and not n.called: var w: float = (.2 + n.civic) * (1.6 if n.place == n.home and n.place >= 0 else .7) * r.randf(); if w > most: most = w; pick = n
		if pick == null: return
		_start_call(pick, {"gunshot": "shooting", "break_in": "burglary"}.get(kind, "noise"), map.off_path(pos + Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * minf(16.0, pick.pos.distance_to(pos) * .22)) if map.building_at(pos) < 0 else pos)
		odds *= .35

## Hearing a bang is not knowing it was a shot. Returns confidence that it meant trouble.
func _interpret(n: Npc, kind: String, d: float) -> float:
	var s: float = {"gunshot": .46, "scream": .50, "break_in": .55, "struggle": .34, "noise": .15}.get(kind, .2)
	s += .30 * n.fear + .22 * (n.suspicion - .5) + .22 * (1.0 - smoothstep(10.0, 120.0, d))
	if kind == "gunshot": s -= .30 if clock.fireworks() > 0.0 else .25 if clock.date().month == 7 and clock.date().day <= 5 else 0.0  # one more bang
	return s + rng.witness.randf_range(-.18, .18)

func frighten(n: Npc, pos: Vector3, severity: float, call_kind: String, armed: bool, crowd := 1, victim := -1) -> void:
	if n.alarm in ["call", "get_help"] or n.down(): return
	var d := n.pos.distance_to(pos)
	var who := {"bold": n.bold, "empathy": n.empathy, "civic": n.civic}
	var r := Senses.reaction(rng.witness, who, d, armed, crowd < 3, victim >= 0)
	n.fear = minf(1.0, n.fear + .5 * severity)
	n.alarm_pos = pos; n.alarm_t = 0.0
	n.call_kind = call_kind; n.call_pos = pos
	_release(n)
	if r != "get_help" and r != "freeze" and rng.witness.randf() < Senses.p_call(n.civic, n.empathy, crowd, severity) * .6: r = "get_help"
	if call_kind == "": r = "freeze" if d > 25.0 or n.bold > .6 else "flee"  # only heard it: stops dead and listens, or gets away from there
	if r == "get_help": _start_call(n, call_kind, pos); return
	n.alarm = r
	n.hidden = false
	match r:
		"flee": _go(n, _away(n, pos), 4.4 if n.age < 60 else 2.3)
		"hide": _go(n, _shelter(n, pos), 3.4 if n.age < 60 else 1.8)
		"help": _go(n, pos, 3.0)
		"fight": _go(n, pos, 3.6)
		"freeze": n.path.clear(); n.speed = 0.0
	n.note(clock, "chose %s" % r)

func _away(n: Npc, pos: Vector3) -> Vector3:
	var best := n.pos; var s := -1e9
	for i in 7:
		var p := _on_walk(rng.witness, n.pos)
		var v := p.distance_to(pos) - p.distance_to(n.pos) * .55
		if v > s: s = v; best = p
	return best

func _shelter(n: Npc, pos: Vector3) -> Vector3:
	var best := -1; var s := 1e9
	for b in map.buildings:
		if b.has("tower") or b.has("on"): continue
		if b.rect.get_center().distance_squared_to(Vector2(n.pos.x, n.pos.z)) > 160000.0 or b.kind != "apts" and not is_open(b): continue
		var d: float = b.door.distance_to(n.pos) + maxf(0.0, 25.0 - b.door.distance_to(pos)) * 3.0
		if d < s: s = d; best = b.id
	if best < 0: return _away(n, pos)
	return CityMap.local(map.buildings[best], map.buildings[best].plan.door, 2.0)

func _start_call(n: Npc, kind: String, pos: Vector3) -> void:
	if n.called or n.alarm == "call": return
	_release(n)
	n.alarm = "get_help"; n.alarm_t = 0.0; n.alarm_pos = pos; n.call_kind = kind; n.call_pos = pos
	var best := {}; var s := 1e9
	for p: Dictionary in map.payphones:
		if p.b >= 0 and not is_open(map.buildings[p.b]): continue
		var d: float = p.pos.distance_to(n.pos) + maxf(0.0, 16.0 - p.pos.distance_to(pos)) * 4.0
		if d < s: s = d; best = p
	if n.place >= 0 and n.place == n.home: n.path.clear(); n.speed = 0.0; n.alarm = "call"  # own telephone
	else: _go(n, best.pos, 3.9 if n.age < 60 else 1.9)
	n.note(clock, "went to phone about %s" % kind)

func _phone_in(n: Npc) -> void:
	if n.called: return
	n.called = true; stats.calls += 1
	var desc := {}; var inc := -1
	for m: Dictionary in n.memories:
		if m.kind != "sighting" and not m.kind.begins_with("heard") and m.pos.distance_to(n.call_pos) < 60.0:
			if not m.attrs.is_empty(): desc = m.attrs
			inc = maxi(inc, m.incident)
	police.call_in(self, n.call_kind, n.call_pos, inc, desc, n.name, inc < 0, n.id)

## Out of bed, listening.
func wake(n: Npc) -> void:
	if n.id == gripped: return
	if n.act != "sleep" or n.down(): return
	_release(n); n.act = "home"; n.pose = ""; n.path.clear(); n.speed = 0.0; n.until = clock.seconds + 1500.0
	n.note(clock, "woke up")
	if locks.trespass(self, n): emit("WOKE", n.pos, {"who": n.id}); _go(n, player.pos, 1.1)

## One footstep of the player's, as heard by whoever is under the same roof.
func footfall(db: float) -> void:
	var b := map.building_at(player.pos); if b < 0 or map.buildings[b].kind != "apts": return
	for n in people:
		if n.place != b or n.hidden or n.gone or not n.alive or n.alarm != "" or n.down(): continue
		var d := n.pos.distance_to(player.pos); if d > 14.0: continue
		var asleep := n.act == "sleep"; if not asleep and not locks.trespass(self, n): continue
		if rng.witness.randf() > Senses.p_hear(Senses.heard_db(db, d, map.barrier(n.pos, player.pos).walls), Senses.ambient_db(clock.hour(), weather.rain * .35, 0.0) + (14.0 if asleep else -6.0)): continue
		if asleep: wake(n)
		elif n.act != "listen": n.act = "listen"; n.until = clock.seconds + 900.0; _release(n); n.pose = ""; emit("WHO", n.pos, {"who": n.id}); _go(n, player.pos, 1.0)

## Somebody comes to the door and stands in it.
func answer(n: Npc) -> void:
	var b := map.buildings[n.home]; var u: Dictionary = b.plan.units[n.unit]; var at: Vector2 = u.door + u["in"] * .95
	_release(n); n.act = "door"; n.pose = ""; n.hidden = false; n.set_meta("aim", [-1, -1]); n.until = clock.seconds + 1100.0; n.path = map.route(n.pos, CityMap.local(b, at.x, at.y)); n.path_i = 0; n.speed = 1.3

func _alarmed(n: Npc, dt: float) -> void:
	n.alarm_t += dt
	match n.alarm:
		"get_help":
			if n.path_i >= n.path.size(): n.alarm = "call"; n.alarm_t = 0.0; n.pose = "phone"; n.speed = 0.0
		"call":
			n.pose = "phone"; n.hidden = false
			if n.alarm_t > 11.0 + n.id % 9:  # finding the number, waiting for somebody to pick up, saying it twice
				_phone_in(n); n.pose = ""; n.alarm = "wait"; n.alarm_t = 0.0
		"flee", "hide":
			if n.path_i >= n.path.size() and n.alarm_t > 25.0:
				if not n.called and n.memories.any(func(m: Dictionary) -> bool: return m.kind == "attack" and clock.seconds - m.time < 3000.0) and Unease.mark(n.id, 91) < .9: _start_call(n, "assault", n.call_pos)  # got away, and tells somebody
				else: _calm(n)
		"freeze":
			n.pose = "freeze"
			if n.alarm_t > 5.0 and n.call_kind == "" and n.pos.distance_to(n.alarm_pos) > 25.0: _calm(n); return  # nothing more. He walks on, a little quicker
			if n.alarm_t > 5.0: n.alarm = "flee"; n.pose = ""; _go(n, _away(n, n.alarm_pos), 4.0 if n.age < 60 else 2.1)
		"fight":
			if player.pos.distance_to(n.pos) > 1.2 and n.alarm_t < 14.0 and int(n.alarm_t * 2.0) != int((n.alarm_t - dt) * 2.0): _go(n, player.pos, 3.7)
			elif n.alarm_t >= 14.0: _calm(n)
		"help":
			if n.alarm_t > 16.0: _start_call(n, "assault", n.alarm_pos)
		"struggle":
			n.speed = 0.0
			if n.alarm_t > 2.5: n.alarm = "flee"; _go(n, _away(n, n.alarm_pos), 4.2 if n.age < 60 else 2.2)
		"gun":  # one warning, more or less
			n.speed = 0.0; n.pose = ""; n.heading = lerp_angle(n.heading, atan2(-(player.pos.x - n.pos.x), -(player.pos.z - n.pos.z)), 1.0 - exp(-10.0 * dt))
			if not locks.trespass(self, n) or player.pos.distance_to(n.pos) > 12.0: n.alarm = "get_help"; _start_call(n, "burglary", n.pos)
			elif n.alarm_t > 2.2 and int(n.alarm_t / 1.3) != int((n.alarm_t - dt) / 1.3) and map.barrier(n.pos, player.pos).clear:
				var hit: bool = rng.witness.randf() < .42 - .03 * player.pos.distance_to(n.pos) + .15 * n.bold
				if hit: player.hurt(["arm", "torso", "leg", "torso"][rng.witness.randi() % 4], "ballistic", rng.witness.randf_range(.22, .45), clock.seconds); trace("blood", player.pos, -1, .8, {"abo": player.blood_type, "owner": -1})
				disturb("gunshot", n.pos, 152.0, -1, false, -1); emit("HOUSE_SHOT", n.pos, {"who": n.id, "hit": hit})
		"wait":
			if n.alarm_t > 40.0 + 170.0 * n.civic: _calm(n)  # says it will wait for them, and mostly does
		"held":  # an officer has a couple of questions
			n.speed = 0.0; n.path.clear(); n.pose = "talk" if n.alarm_t > 0.0 and fmod(n.alarm_t + n.id, 5.0) < 3.0 else ""
			n.heading = lerp_angle(n.heading, atan2(-(n.alarm_pos.x - n.pos.x), -(n.alarm_pos.z - n.pos.z)), 1.0 - exp(-5.0 * dt)); if n.alarm_t > 24.0: _calm(n)

func _calm(n: Npc) -> void:
	n.alarm = ""; n.pose = ""; n.until = clock.seconds; n.path.clear(); n.path_i = 0
	n.called = false

func _gossip(n: Npc) -> void:
	if n.friends.is_empty(): return
	var f := people[n.friends[rng.people.randi() % n.friends.size()]]
	if not f.alive or f.gone: return
	f.fear = lerpf(f.fear, maxf(f.fear, n.fear), .4)
	for m: Dictionary in n.memories:  # witnesses who compare notes drift toward each other
		if m.kind == "sighting": continue
		for o: Dictionary in f.memories:
			if o.incident == m.incident and m.incident >= 0:
				for a: String in o.attrs:
					if a != "face" and m.attrs.has(a) and m.attrs[a][1] > o.attrs[a][1] and rng.people.randf() < .4: o.attrs[a] = [m.attrs[a][0], minf(.8, o.attrs[a][1] + .12)]

## --- violence and what it leaves ---
var _bodies: Array = []

## The one door through which the player can hurt anyone. Returns what happened.
func attack(victim: int, weapon: String, power := 1.0, region := "") -> Dictionary:
	var n := people[victim]
	if n.minor or n.gone: return {"hit": false}
	var w: Dictionary = PlayerState.WEAPONS[weapon]
	var r: RandomNumberGenerator = rng.world
	if region == "": region = ["torso", "torso", "torso", "arm", "arm", "head", "leg"][r.randi() % 7]
	var was_alive := n.alive
	var sev: float = w.power * power * r.randf_range(.7, 1.3) * lerpf(1.0, .75, player.fatigue)
	if n.incident < 0 or clock.seconds - cases.incidents[n.incident].time > 14400.0:
		n.incident = cases.open_incident("assault", clock.seconds, n.pos, map.building_at(n.pos), victim, weapon)
		cases.new_violence(self)
	leavings.mark(self, weapon, n.incident)
	if not was_alive: return {"hit": true, "dead": true, "region": region}
	if shadow.on: shadow.struck(self)
	n.wound(region, w.type, sev, clock.seconds)
	n.threat = true; n.stagger = .8
	var inc: int = n.incident
	remember(n, "attack", n.pos, Senses.observe(rng.witness, player.attrs(), .85, .9, weapon != "hands", light(n.pos)), .85, .9, inc)
	if n.knows_player: n.memories[-1].named = true
	var hurt_back := {}
	if weapon == "pistol": disturb("gunshot", player.pos, w.db, inc, true, victim)
	else: disturb("struggle", n.pos, w.db + 8.0, inc, true, victim)
	if not n.down():
		if r.randf() < (.16 if n.get_meta("cried", -1) == inc else .6): n.set_meta("cried", inc); scream(n)  # once, mostly: then there is no breath for it
		var close := n.pos.distance_to(player.pos) < 2.2
		if close and r.randf() < .18 + .45 * n.bold * (1.3 if n.age < 60 else .5):
			hurt_back = {"severity": r.randf_range(.04, .14), "type": "blunt"}
			player.hurt(["arm", "head", "torso"][r.randi() % 3], "blunt", hurt_back.severity, clock.seconds)
			if r.randf() < .14: trace("blood", n.pos, inc, .5, {"abo": player.blood_type, "owner": -1})
			n.alarm = "struggle"; n.alarm_t = 0.0; n.alarm_pos = player.pos; n.path.clear()
		else:
			n.alarm = "flee"; n.alarm_t = 0.0; n.alarm_pos = player.pos; n.call_kind = "assault"; n.call_pos = n.pos; _release(n); n.hidden = false
			_go(n, _away(n, player.pos), (4.3 if n.age < 60 else 2.1) * (1.0 - .4 * minf(1.0, n.pain())))
	else: n.alarm = ""; n.path.clear(); n.speed = 0.0; n.pose = ""; _release(n)
	if w.type != "blunt" or sev > .3:
		if n.pos.distance_to(player.pos) < 2.4: player.blood = minf(1.0, player.blood + sev * (.38 if w.type == "sharp" else .2))
	if weapon == "pistol": trace("casing", player.pos, inc, .7, {"owner": -1, "gun": player.gun})
	elif r.randf() < .06: _dropped(n.pos, inc, r)
	if map.building_at(n.pos) >= 0 and r.randf() < .08 and not player.gloves: trace("print", n.pos, inc, .55, {"owner": -1})
	return {"hit": true, "severity": sev, "region": region, "trauma": n.trauma, "hurt_back": hurt_back, "type": w.type}

## --- the deliberate ones ---
const DEEDS := {"behind_knife": .80, "behind_hammer": .86, "behind_hands": .62, "asleep_knife": .88, "asleep_hammer": .93, "asleep_hands": .74, "sit_knife": .68, "sit_hammer": .78, "sit_hands": .50, "car_knife": .74, "car_hammer": .68, "car_hands": .47, "car_pistol": .97, "front_knife": .54, "front_hammer": .62, "front_hands": .36, "front_fists": .66, "down_fists": 1.0, "down_knife": 1.0, "down_hammer": 1.0, "down_hands": .97, "down_pistol": 1.0, "behind_pistol": .98, "front_pistol": .93, "sit_pistol": .97, "asleep_pistol": .99}

## How likely it is to go the way he sees it going.
func deed_odds(n: Npc, kind: String) -> float:
	var p: float = DEEDS.get(kind, .5); var hurt := n.pain()
	if not kind.begins_with("down"):
		p -= .30 * (n.bold - .5) + (.07 if n.sex == 0 else 0.0) + (.06 if n.age < 40 else -.10 if n.age > 64 else 0.0) + .16 * n.fear * (0.0 if kind.begins_with("asleep") else 1.0)
		if n.look.body in ["m_heavy", "f_heavy"]: p -= .05
	p += minf(.4, hurt * .5) - .26 * maxf(0.0, player.fatigue - .35) - .22 * maxf(0.0, player.stress - .45) - .3 * (1.0 - player.stamina) - .5 * player.pain() + .012 * minf(player.kills, 9)
	if n.act in ["bar", "club"] and clock.hour() < 6.0: p += .07
	return clampf(p, .06, 1.0 if kind.begins_with("down") else .97)

func deed_plan(victim: int, kind: String) -> Dictionary:
	var n := people[victim]; var r: RandomNumberGenerator = rng.world; var p := deed_odds(n, kind)
	return {"fails": r.randf() > p, "odds": p, "breaks": r.randf_range(1.3, 3.4)}

func _open(n: Npc, weapon: String) -> int:
	if n.incident < 0 or clock.seconds - cases.incidents[n.incident].time > 14400.0:
		n.incident = cases.open_incident("assault", clock.seconds, n.pos, map.building_at(n.pos), n.id, weapon); cases.new_violence(self)
	leavings.mark(self, weapon, n.incident)
	return n.incident

func _seen_by(n: Npc, kind: String) -> void:
	var q: float = {"behind": .22, "asleep": .38, "sit": .82, "car": .92, "front": .9, "down": .6}[kind.get_slice("_", 0)]
	remember(n, "attack", n.pos, Senses.observe(rng.witness, player.attrs(), q, .9, not kind.ends_with("hands") and not kind.ends_with("fists"), light(n.pos)), q, .9, n.incident)
	if n.knows_player and q > .3: n.memories[-1].named = true

## One blow of a deed, number k of all.
func deed_strike(victim: int, kind: String, k: int, all: int) -> Dictionary:
	var n := people[victim]; var w := kind.get_slice("_", 1); var pos := kind.get_slice("_", 0); var r: RandomNumberGenerator = rng.world; var fists := w == "fists"; if fists: w = "hands"
	var inc := _open(n, w); var was := n.alive
	if n.act == "sleep": n.set_meta("asleep", true)
	if k == 1: _seen_by(n, kind)
	var type: String = PlayerState.WEAPONS[w].type; var region := "torso" if pos == "front" and w == "knife" or pos == "down" and w == "knife" else "head"
	if was:
		n.wound(region, type, r.randf_range(.34, .52) if fists else r.randf_range(.72, 1.0) if w != "pistol" else 1.3, clock.seconds); n.threat = true; n.alarm = ""
		var sure := (float(k) / all) if pos != "asleep" else 1.0
		n.shock = maxf(n.shock, .50 + .42 * sure); n._grade()
		if w == "pistol" and region == "head" and r.randf() < .8 or pos == "down" and k == all: n.blood = minf(n.blood, .43)
		if n.pose not in ["lie", "sit", "eat"]: _release(n)
	if fists and r.randf() < .16: player.hurt("arm", "blunt", .04, clock.seconds); if not player.gloves: trace("blood", n.pos, inc, .4, {"abo": player.blood_type, "owner": -1})  # his own knuckles
	player.blood = minf(1.0, player.blood + ({"behind": .16, "asleep": .14, "sit": .20, "car": .30, "front": .24, "down": .18}[pos] if w == "knife" else .09 if w == "hammer" else .05)); player.stamina = maxf(0.0, player.stamina - .10)
	disturb("gunshot" if w == "pistol" else "struggle", n.pos, 155.0 if w == "pistol" else {"behind": 48.0, "asleep": 50.0, "sit": 58.0, "car": 43.0, "front": 62.0, "down": 50.0}[pos] + (8.0 if w == "hammer" else 0.0), inc, true, victim)
	if pos == "car": player.seats = minf(1.0, player.seats + {"knife": .4, "hammer": .3, "pistol": .6}.get(w, 0.0)); return {"hit": true, "dead": not n.alive}  # it is all in the car
	if w == "pistol": trace("casing", player.pos, inc, .7, {"owner": -1, "gun": player.gun})
	elif r.randf() < .05: _dropped(n.pos, inc, r)
	if map.building_at(n.pos) >= 0 and r.randf() < .07 and not player.gloves: trace("print", n.pos, inc, .55, {"owner": -1})
	return {"hit": true, "dead": not n.alive}

## A second or two of not letting go.
func deed_press(victim: int, kind: String, dt: float) -> void:
	var n := people[victim]; var r: RandomNumberGenerator = rng.world
	if not n.has_meta("grip"):
		n.set_meta("grip", true); if n.act == "sleep": n.set_meta("asleep", true)
		_open(n, "hands"); _seen_by(n, kind); n.threat = true
		if r.randf() < (.38 if not kind.begins_with("asleep") else .22): player.hurt("arm", "sharp", .05, clock.seconds); trace("blood", n.pos, n.incident, .45, {"abo": player.blood_type, "owner": -1, "nails": true})
		player.stress = minf(1.0, player.stress + .15)
	n.choked = true; var strong := 1.0 - .35 * player.fatigue; n.air = maxf(0.0, n.air - dt / (8.5 if n.air > .47 else 6.5) * strong); n.alarm = ""
	if n.air <= .47: n.trauma = "unconscious"
	else: n.trauma = "steady" if n.wounds.is_empty() else n.trauma
	if r.randf() < dt * .7 and n.air > .5: disturb("struggle", n.pos, 47.0 if kind.begins_with("asleep") else 53.0, n.incident, true, victim)
	if n.air <= 0.0 and n.alive: n.alive = false; n.died = clock.seconds; n.trauma = "dead"; n.remove_meta("grip"); n.choked = false; _died(n)

func deed_released(victim: int, kind: String) -> void:
	if kind.begins_with("car"): lure.let_out(self)
	var n := people[victim]; n.choked = false; n.remove_meta("grip"); n.trauma = "steady" if n.wounds.is_empty() else n.trauma; n.act = "home" if n.act == "sleep" else n.act; n.pose = ""
	scream(n) if rng.world.randf() < .6 else null; _bolt(n, kind)

## They twist out of it. Usually hurt, always loud.
func deed_failed(victim: int, kind: String) -> Dictionary:
	if kind.begins_with("car"): lure.let_out(self)
	var n := people[victim]; var r: RandomNumberGenerator = rng.world; var w := kind.get_slice("_", 1).replace("fists", "hands"); var inc := _open(n, w); var o := {"hit": true, "cut": false}
	n.choked = false; if n.has_meta("grip"): n.remove_meta("grip")
	if n.act == "sleep": n.act = "home"
	n.pose = ""; n.memories.append({"kind": "attack", "time": clock.seconds, "pos": n.pos, "attrs": Senses.observe(rng.witness, player.attrs(), .88, .8, w != "hands", light(n.pos)), "conf": .88, "stress": .8, "incident": inc, "told": false, "plate": false})
	if n.knows_player: n.memories[-1].named = true
	n.threat = true
	if w in ["knife", "hammer"] and r.randf() < .65: n.wound("arm", PlayerState.WEAPONS[w].type, r.randf_range(.15, .3), clock.seconds); o.cut = true
	if w == "pistol": player.rounds -= 1; disturb("gunshot", n.pos, 155.0, inc, true, victim)
	if r.randf() < .30 + .45 * n.bold: o.hurt_back = {"severity": r.randf_range(.05, .16), "type": "blunt"}; player.hurt(["arm", "head", "torso"][r.randi() % 3], "blunt", o.hurt_back.severity, clock.seconds)
	if r.randf() < .18: trace("blood", n.pos, inc, .5, {"abo": player.blood_type, "owner": -1})
	player.stress = minf(1.0, player.stress + .25); if not n.down(): scream(n); _bolt(n, kind)
	disturb("struggle", n.pos, 68.0, inc, true, victim); return o

## They stay in the passenger seat until he does something about it.
func seat(victim: int) -> void:
	var n := people[victim]; lure.who = -1; lure.in_car = false; n.stash = "seat"; n.hidden = true; n.place = -1; n.path.clear(); n.speed = 0.0; n.alarm = ""; player.seat = victim

func unseat() -> void:
	if player.seat < 0: return
	var n := people[player.seat]; player.seat = -1; n.stash = ""; n.hidden = false; n.place = -1
	n.pos = map.off_path(CityMap.ground(player.car_pos + Vector3(cos(player.car_heading), 0, -sin(player.car_heading)) * 1.7))

## Once a second: whoever looks in through the glass.
func _seated() -> void:
	var v := people[player.seat]; v.pos = CityMap.ground(player.car_pos)
	if v.gone: player.seat = -1; return
	if v.alive and not v.down(): unseat(); scream(v); _bolt(v, "car"); return
	if player.inside_car and player.speed > 4.0: return
	var bloody: bool = not v.wounds.is_empty(); var lum := light(v.pos); if lum < .06: return
	for u: Dictionary in police.units:
		if u.cops.any(func(k: Dictionary) -> bool: return k.pos.distance_to(v.pos) < 14.0) and rng.police.randf() < .25 and not police.pursuing: police.begin_pursuit(self, "blood"); return  # they have come to look, so they look
		if u.pos.distance_to(v.pos) < 9.0 and rng.police.randf() < (.10 if bloody else .02) * (.4 + .6 * lum) and not police.pursuing: police.begin_pursuit(self, "blood"); return
	for m in people:
		if m.far or m.hidden or m.down() or m.alarm != "" or m.act == "sleep" or m.pos.distance_squared_to(v.pos) > 20.0 or not sees(m, v.pos) or rng.witness.randf() > (.05 if bloody else .010) * (.3 + .7 * lum): continue
		var at := Senses.observe(rng.witness, player.attrs(), .5, .5, false, lum) if player.inside_car else {}; at["car"] = [Motor.look(player.car_type, player.car_color), .85]
		remember(m, "odd", v.pos, at, .75, .5, v.incident); m.fear = minf(1.0, m.fear + .4); emit("NOTICED", m.pos, {"who": m.id, "seat": true}); _start_call(m, "assault", v.pos); return

## Something of his, on somebody else's floor.
func _dropped(at: Vector3, inc: int, r: RandomNumberGenerator) -> void:
	var what: String = ["a shirt button", "a matchbook", "a receipt"][r.randi() % 3]
	trace("object", at, inc, .5, {"what": what, "owner": -1, "outfit": player.outfit if what == "a shirt button" else ""})

## A rag over the doorknob, the table, the glass. He does not know what he touched, so he does all of it. Returns how much is left to do, 0..1.
func wipe(amount: float) -> float:
	var left := 0.0
	for i in range(traces.size() - 1, -1, -1):
		var t: Dictionary = traces[i]; if t.type != "print" or t.found or t.pos.distance_to(player.pos) > 6.0: continue
		t.quality -= amount; if t.quality <= .04: traces.remove_at(i)
	var id := _recent_incident(player.pos); if id < 0: return 0.0
	var c: Dictionary = cases.incidents[id]; c.wiped = minf(1.0, c.get("wiped", 0.0) + amount); left = 1.0 - c.wiped; return left

func _bolt(n: Npc, _kind: String) -> void:
	if n.down(): return
	_release(n); n.hidden = false; n.stagger = .5; n.call_kind = "assault"; n.call_pos = n.pos; n.alarm_t = 0.0; n.alarm_pos = player.pos
	if rng.witness.randf() < .10 + .35 * n.bold: n.alarm = "struggle"; n.path.clear()
	else: n.alarm = "flee"; _go(n, _away(n, player.pos), (4.3 if n.age < 60 else 2.1) * (1.0 - .4 * minf(1.0, n.pain())))

## Struck by the player's car. Speed in m/s.
func run_over(victim: int, speed: float) -> bool:
	var n := people[victim]
	if n.minor or n.gone or not n.alive or speed < 2.5: return false
	if n.incident < 0: n.incident = cases.open_incident("assault", clock.seconds, n.pos, -1, victim, "car"); cases.new_violence(self)
	n.wound(["leg", "torso"][rng.world.randi() % 2], "fall", clampf(speed / 13.0, .15, 1.3), clock.seconds)
	n.wounds.append({"region": "torso", "type": "sharp", "severity": clampf((speed - 7.0) / 10.0, 0.0, .8), "time": clock.seconds})
	n.stagger = 1.5
	player.car_damage = minf(1.0, player.car_damage + speed * .012)
	disturb("struggle", n.pos, 92.0, n.incident, true, victim)
	if n.down(): n.alarm = ""; n.path.clear(); n.speed = 0.0; _release(n)
	else: frighten(n, n.pos, 1.0, "accident", false, 3)
	return true

func scream(n: Npc) -> void:
	emit("SCREAM", n.pos, {"who": n.id, "sex": n.sex})
	disturb("scream", n.pos, Senses.SCREAM_DB, n.incident, true, n.id)

func trace(type: String, pos: Vector3, incident: int, quality: float, data: Dictionary) -> void:
	data.found = false; data.quality = quality; data.type = type; data.pos = pos; data.incident = incident; data.time = clock.seconds; data.outdoors = map.building_at(pos) < 0
	traces.append(data)

var traces: Array = []
var gripped := -1        ## in his hands right now
var held := -1           ## someone the player is talking to stands still
var marks: Array = []   ## blood on the ground; see Marks

func _died(n: Npc) -> void:
	n.pose = "dead"; n.alarm = ""; n.path.clear(); n.speed = 0.0; n.hidden = n.stash != ""
	_bodies.append(n.id)
	if n.incident >= 0: var c: Dictionary = cases.incidents[n.incident]; c.kind = "homicide"; c.name = n.name; c.age = n.age; c.job = n.job; c.found = false
	years.after(self, n); player.after_killing(); player.last_kill = clock.seconds
	emit("DEATH", n.pos, {"who": n.id})

## What time and heat have done: hours that count, how stiff, how far gone, how much the air says so.
func decay(v: Npc) -> Dictionary:
	if v.alive: return {"h": 0.0, "stiff": 0.0, "gone": 0.0, "smell": 0.0}
	var hours := (clock.seconds - v.died) / 3600.0; var h := hours * clampf((weather.temp_c - 6.0) / 19.0, .35, 1.5)
	return {"h": hours, "stiff": smoothstep(2.0, 7.0, h) * (1.0 - smoothstep(26.0, 44.0, h)), "gone": smoothstep(20.0, 110.0, h), "smell": maxf(0.0, hours - 14.0) * maxf(.3, (weather.temp_c - 16.0) / 12.0)}

func find_body(finder: Npc, v: Npc) -> void:
	if v.gone: return
	finder.fear = 1.0
	if v.incident >= 0: cases.incidents[v.incident].found = true
	remember(finder, "body", v.pos, {}, .8, .8, v.incident)
	var ripe: float = decay(v).smell; finder.note(clock, "found the body of %s" % v.name if ripe < 8.0 else "went to see about the smell and found %s" % v.name); v.set_meta("ripe", ripe > 8.0)
	if not v.found: v.found = true; emit("BODY_FOUND", v.pos, {"who": v.id, "by": finder.id})
	_start_call(finder, "body", v.pos)

func _bodies_age() -> void:
	var r: RandomNumberGenerator = rng.world
	for t: Dictionary in traces:
		if t.outdoors: t.quality *= 1.0 - (.010 + .16 * weather.rain)
		else: t.quality *= .997
	for i in range(marks.size() - 1, -1, -1):
		if not marks[i][8]: marks[i][7] -= .02 + .5 * weather.rain
		if marks[i][7] <= .04: marks.remove_at(i)
	for i: int in _bodies.duplicate():
		var v := people[i]
		if v.gone: _bodies.erase(i); continue
		var hours := (clock.seconds - v.died) / 3600.0
		# Someone is missed before anyone finds them.
		if hours > 30.0 and not v.has_meta("missing") and not v.found and r.randf() < .10 + .02 * v.friends.size():
			v.set_meta("missing", true)
			media.report("missing", {"name": v.name, "age": v.age, "sex": v.sex, "when": "earlier this week", "id": v.id, "area": CityMap.area_at(map.buildings[v.home].door if v.home >= 0 else v.pos), "pos": map.buildings[v.home].door if v.home >= 0 else v.pos, "family": not v.friends.is_empty()}); years.mourn(self, v, .8); years.vacate(self, v)
			if v.incident >= 0 and cases.incidents[v.incident].reported < 0.0: cases.incidents[v.incident].reported = clock.seconds
		var odds := 0.0
		var smell := maxf(0.0, hours - 14.0) * maxf(.3, (weather.temp_c - 16.0) / 12.0)  # grows with heat
		match v.stash:
			"": odds = clampf(smell * .006, 0.0, .5)
			"dumpster": odds = .02 + clampf(smell * .004, 0.0, .3) + (.35 if int(clock.hour()) == 7 and clock.weekday() in [1, 4] else 0.0)
			"trunk": odds = clampf((smell - 24.0) * .006, 0.0, .4) * (0.0 if player.inside_car else 1.0)
			"seat": odds = 0.0 if player.inside_car else (.16 if clock.daylight() > .3 else .04) + clampf(smell * .01, 0.0, .5)
			"ocean": odds = 0.0 if hours < 20.0 else .02 if v.pos.x > 60.0 else .03  # nothing carries it out of the bay
		if hours > 2400.0: odds *= .02  # by now there is not much to find
		if hours > 9000.0: _bodies.erase(i); v.gone = true; v.hidden = true; continue
		if r.randf() < odds:
			var near: Npc = null; var bd := 1e9
			if years.passing:  # nobody is anywhere in particular: whoever lives or works closest
				for n in people:
					if not n.alive or n.gone or n.in_custody or n.alarm != "" or n.home < 0: continue
					var d := minf(map.buildings[n.home].door.distance_to(v.pos), map.buildings[n.work].door.distance_to(v.pos) if n.work >= 0 else 1e9) + r.randf() * 90.0
					if d < bd: bd = d; near = n
			else: for n in people:
				if n.alive and not n.gone and not n.in_custody and n.alarm == "" and n.act != "sleep" and n.pos.distance_to(v.pos) < bd: bd = n.pos.distance_to(v.pos); near = n
			if v.stash == "ocean": v.pos = CityMap.ashore(v.pos, r.randf_range(-60, 60))
			if v.stash in ["trunk", "seat"]:
				if v.stash == "seat": unseat()
				cases.add_evidence("named", .95, clock.seconds, v.pos, v.incident, "the player's car", {"who": -1})
				player.trunk.erase(i)
			v.stash = ""
			if near: find_body(near, v)

## First officers and the examiner. Careless officers lose things; time and weather already have.
## watched: officers have been round it on foot, asked who they asked, and are still waiting for the ambulance.
func work_scene(incident: int, careful: float, watched := false) -> void:
	var inc: Dictionary = cases.incidents[incident]
	var r: RandomNumberGenerator = rng.police
	inc.scene_done = true
	for t: Dictionary in traces:
		if t.incident != incident and not (t.incident < 0 and t.pos.distance_to(inc.pos) < 16.0 and absf(t.time - inc.time) < 43200.0) or t.found or t.pos.distance_to(inc.pos) > 60.0 and t.type != "blood": continue
		if r.randf() < careful * (.35 + .65 * t.quality):
			t.found = true
			var span: Array = CaseFile.LAB_DAYS.get(t.type, [1.0, 3.0])
			cases.add_evidence(t.type, t.quality * lerpf(.7, 1.0, careful), clock.seconds, t.pos, incident, {"blood": "blood at the scene", "print": "a latent print", "casing": "a shell casing", "object": "an object left behind", "footprint": "a bloody shoe print", "tool": "tool marks on a door frame"}.get(t.type, t.type) + (" from a man's ten, %s" % PlayerState.SOLES.get(t.get("pair", ""), "no tread to speak of") if t.type == "footprint" else ": " + str(t.what) if t.type == "object" and t.has("what") else ""), t.duplicate(), r.randf_range(span[0], span[1]) * 86400.0)
	for n in people:
		if watched and not n.called: continue
		if n.alive and not n.gone and n.pos.distance_to(inc.pos) < 60.0: take_statement(n, incident, "scene")
		elif n.called and n.alive: take_statement(n, incident, "caller")
	# Whoever else happened to be around gets a name in a notebook, guilty or not.
	var around := people.filter(func(n: Npc) -> bool: return n.alive and not n.gone and n.id != inc.victim and n.pos.distance_to(inc.pos) < 90.0)
	for i in mini(around.size(), r.randi_range(0, 3)):
		var n: Npc = around[r.randi() % around.size()]
		cases.add_evidence("field", r.randf_range(.35, 1.0), clock.seconds, inc.pos, incident, "a patrol notebook: %s was nearby" % n.name, {"who": n.id})
	var v: Npc = people[inc.victim] if inc.victim >= 0 else null
	if v and not v.alive:
		if not watched: claim(incident)
	elif v and v.alive: media.report("assault", {"area": CityMap.area_at(inc.pos), "age": v.age, "where": map.street_name_at(inc.pos), "pos": inc.pos})

## A body with police standing over it: named, photographed, taken away.
func claim(incident: int) -> void:
	if incident < 0: return
	var inc: Dictionary = cases.incidents[incident]
	var v: Npc = people[inc.victim] if inc.victim >= 0 else null
	if v and not v.alive: cases.assign_case(incident, self)  # a body is a case, whatever else there is
	if v and not v.alive and v.stash == "" and not v.gone:
		v.found = true; v.gone = true; v.hidden = true
		if v.incident >= 0: cases.incidents[v.incident].found = true
		var hour := fposmod(float(SimClock.start_unix() % 86400) + inc.time, 86400.0) / 3600.0
		years.mourn(self, v); years.vacate(self, v); var led := lure.recalled(self, v.id, inc.id) > 0; if led: inc.lured = true
		media.report("homicide", {"id": v.id, "job": v.job, "area": CityMap.area_at(inc.pos), "how": inc.weapon, "asleep": v.has_meta("asleep"), "home": inc.b >= 0 and inc.b == v.home, "lured": led, "taste": v.taste, "night": v.job in ["night", "dancer", "bartender", "clerk", "janitor", "driver"], "late": hour > 23.0 or hour < 5.0, "name": v.name, "age": v.age, "sex": v.sex, "where": map.street_name_at(inc.pos), "when": "in the early hours" if clock.hour() < 6 else "last night" if clock.hour() > 19 or clock.hour() < 9 else "in broad daylight", "pos": inc.pos})
		emit("BODY_REMOVED", v.pos, {"who": v.id})

func survivor(n: Npc) -> void:
	emit("SURVIVED", n.pos, {"who": n.id})
	take_statement(n, n.incident, "survivor", 36.0 * 3600.0)

## A statement is exactly what this person still remembers, no more.
func take_statement(n: Npc, incident: int, how: String, delay := 0.0) -> void:
	for m: Dictionary in n.memories:
		if m.told or m.kind.begins_with("heard"): continue
		if m.kind == "sighting":
			var inc: Dictionary = cases.incidents[incident]
			if absf(m.time - inc.time) < 3600.0 and m.pos.distance_to(inc.pos) < 60.0:
				m.told = true
				cases.add_evidence("field", .35 * recall(m), clock.seconds, m.pos, incident, "%s, who saw the player nearby" % n.name, {"who": -1})
			continue
		if m.incident != incident: continue
		m.told = true
		var q := recall(m) * (1.15 if how == "survivor" else 1.0)
		if m.get("named", false): cases.add_evidence("named", clampf(q + .25, 0, .95), clock.seconds, m.pos, incident, "%s, who knows the player" % n.name, {"who": -1}, delay)
		if not m.attrs.is_empty(): cases.add_evidence("witness", q, clock.seconds, m.pos, incident, n.name, {"attrs": m.attrs.duplicate(true), "how": how}, delay)

func match_desc(desc: Dictionary, at: Dictionary) -> float:
	var s := 0.0; var t := 0.0
	for a: String in desc:
		if a == "face" or not at.has(a): continue
		t += desc[a][1]
		if desc[a][0] == at[a]: s += desc[a][1]
		elif Senses.BINS.has(a) and absi(desc[a][0] - at[a]) == 1: s += desc[a][1] * .5
	return s / t if t > .5 else 0.0

func _sketches() -> void:
	for c: Dictionary in cases.cases:
		if c.status == "open" and not c.sketch.is_empty() and not c.sketch.get("run", false) and (c.serial or media.pressure > .25):
			c.sketch.run = true
			media.report("sketch", {"sketch": {"face": c.sketch.face, "beliefs": c.beliefs.duplicate(true)}, "text": cases.describe(c), "beliefs": c.beliefs})

## --- the player's obligations ---
func _job_day() -> void:
	var p := player
	if p.fired or clock.weekday() in [0, 3] or clock.day_index() == 0: return
	if p.worked_today == clock.day_index(): return
	p.missed += 1
	emit("MISSED_SHIFT", map.buildings[p.job_b].door, {"count": p.missed})
	for i: Dictionary in cases.incidents:  # an absence that lines up with an incident gets noticed
		if absf(i.time - clock.seconds) < 43200.0: cases.add_evidence("record", .4, clock.seconds, i.pos, i.id, "a time card at %s" % map.buildings[p.job_b].name, {"who": -1})
	if p.missed >= 4: p.fired = true; p.work["last"] = p.job_b; emit("FIRED", Vector3.ZERO, {})

## What the detective can check about where the player was. Truth comes from neighbours' memories.
func alibi_check(time: float) -> Dictionary:
	for n in people:
		for m: Dictionary in n.memories:
			if m.kind == "sighting" and absf(m.time - time) < 2700.0: return {"by": n.name, "pos": m.pos, "conf": recall(m)}
	return {}

func identity_pressure() -> float:
	var worst := 0.0
	for c: Dictionary in cases.cases:
		if c.status == "open":
			for s: Array in c.suspects: if s[0] == -1: worst = maxf(worst, s[2])
	return worst

## --- save, load, hash ---
const PARTS := ["clock", "weather", "police", "cases", "media", "player", "locks", "years", "unease", "manners", "passers", "lure", "shadow", "leavings", "buses", "goods", "theft", "motor"]
func save() -> Dictionary:
	var d := {"seed": seed_value, "ticks": ticks, "carry": carry, "last_hour": last_hour, "last_media_day": last_media_day, "last_job_day": last_job_day, "over": over, "stats": stats.duplicate(), "traces": traces.duplicate(true), "marks": marks.duplicate(true), "bodies": _bodies.duplicate(), "occupied": _occupied.duplicate(), "log": log.duplicate(true), "version": 2}
	for p: String in PARTS: d[p] = Ser.dump(get(p))
	d.people = people.map(func(n: Npc) -> Dictionary:
		var x := Ser.dump(n)
		x["_meta"] = {}
		for k in n.get_meta_list(): x._meta[k] = n.get_meta(k)
		return x)
	d.rng = {}
	for s: String in STREAMS: d.rng[s] = [rng[s].seed, rng[s].state]
	d.cars = traffic.cars.duplicate(true)
	d.traffic = [traffic.time, traffic.wet, traffic.target, traffic.next_id, traffic.obstacles.duplicate()]
	return d

func load_state(d: Dictionary) -> void:
	d = d.duplicate(true)
	seed_value = d.seed; ticks = d.ticks; carry = d.carry; last_hour = d.last_hour; last_media_day = d.last_media_day; last_job_day = d.last_job_day; over = d.over
	stats = d.stats; traces = d.traces; marks = d.marks; _bodies = d.bodies; _occupied = d.occupied; log = d.log
	for p: String in PARTS: Ser.restore(get(p), d[p])
	people.clear()
	for x: Dictionary in d.people:
		var n := Npc.new()
		var meta: Dictionary = x._meta
		x.erase("_meta")
		Ser.restore(n, x)
		for k: String in meta: n.set_meta(k, meta[k])
		people.append(n)
	for s: String in STREAMS: rng[s].seed = d.rng[s][0]; rng[s].state = d.rng[s][1]
	traffic.year = clock.date().year; traffic.time = d.traffic[0]; traffic.wet = d.traffic[1]; traffic.target = d.traffic[2]; traffic.next_id = d.traffic[3]; traffic.obstacles = d.traffic[4]
	traffic.cars = d.cars
	for l in traffic.lanes: l.cars = []
	for l in traffic.links: l.cars = []
	for c in traffic.cars: (traffic.lanes[c.lane] if c.link < 0 else traffic.links[c.link]).cars.append(c)
	for l in traffic.lanes: traffic._sort(l.cars)
	for l in traffic.links: traffic._sort(l.cars)

func state_hash() -> int:
	return hash(var_to_bytes(save()))
