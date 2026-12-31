class_name Passers
extends RefCounted
## Everybody who does not live here: people off the bus, at lunch, in from Hialeah for shoes, down from Ohio for the sand.
## They are residents of somewhere else, and full people while they are here: they see things, and things can happen to them.
## While nobody is near them they are simply away.

const POOL := 190
const NOWHERE := Vector3(0, 0, 9000)
## walkers within a block or so of you: morning, midday, evening, late, and what a weekend does to it
const FOOT := {"South Beach": [12, 24, 30, 13, 1.35], "Flamingo": [7, 12, 13, 4, 1.15], "Alton Road": [10, 18, 16, 5, 1.1], "the Causeway": [1, 2, 2, 1, 1.2], "the River": [5, 8, 5, 1, .8], "Brickell": [14, 22, 9, 2, .4], "Downtown": [30, 46, 14, 4, .35], "Little Havana": [14, 24, 20, 5, 1.15], "Overtown": [9, 15, 15, 6, 1.0]}
const FROM := ["Hialeah", "Kendall", "Coral Gables", "Homestead", "Hollywood", "Opa-locka", "North Miami", "Sweetwater", "Key Biscayne", "Ohio", "Montreal", "New Jersey", "Tampa", "Queens"]

var ids: Array = []
var crowd := 1.0          ## the player's setting: how full the streets are drawn and peopled
var shown := 0

static func from(n: Npc) -> String: return FROM[(n.id * 7 + 3) % (9 if n.job != "tourist" else FROM.size())] if n.job != "tourist" else FROM[9 + n.id % 5]

func add(sim: CitySim, r: RandomNumberGenerator) -> void:
	var k := ids.size() % 10; var n := Population.person(r, sim.people.size(), r.randi_range(19, 71), r.randi() % 2, Population.pick(r, {"en": .5, "es": .42, "ht": .08}))
	n.job = ["tourist", "office", "labor", "tourist", "student", "office", "retiree", "nightlife", "tourist", "labor"][k]
	if n.job == "retiree": n.age = r.randi_range(62, 80)
	elif n.job == "student": n.age = r.randi_range(19, 26)
	elif n.job != "tourist": n.age = r.randi_range(22, 60)
	n.taste = "visitor"; Population.dress(n, r); sim.people.append(n); ids.append(n.id); rest(sim, n)

func setup(sim: CitySim) -> void:
	for i in POOL: add(sim, sim.rng.people)

func day(sim: CitySim) -> void:  # there is always somebody else getting off the bus
	var live := 0; for i: int in ids: live += int(sim.people[i].alive and not sim.people[i].gone)
	for i in mini(4, POOL - live): add(sim, sim.rng.people)

func rest(sim: CitySim, n: Npc) -> void:
	sim._release(n); n.act = "away"; n.hidden = true; n.pos = NOWHERE + Vector3(n.id, 0, 0); n.place = -1; n.path = PackedVector3Array(); n.path_i = 0; n.speed = 0.0; n.pose = ""; n.ride = {}; n.far = true; n.until = 1e12
	n.set_meta("aim", [-1, -1]); for k: String in ["with", "chat", "gawk", "way"]: n.remove_meta(k)

static func out(n: Npc) -> bool: return n.act != "away"

func want(sim: CitySim) -> int:
	var h := sim.clock.hour(); var p := CityMap.ground(sim.player.pos); var f: Array = FOOT.get(CityMap.area_at(p), FOOT["Flamingo"])
	var t := lerpf(lerpf(2.0, f[0], smoothstep(5.8, 8.3, h)), f[1], smoothstep(10.0, 12.2, h)); t = lerpf(t, f[2], smoothstep(16.5, 19.0, h)); t = lerpf(t, f[3], smoothstep(21.0, 23.3, h)); if h < 5.0: t = lerpf(f[3], 1.0, smoothstep(.5, 3.6, h))
	if sim.clock.is_weekend() or sim.clock.holiday() != "": t *= f[4]
	var scared := sim.fear_at(p); t *= 1.0 - (minf(.92, .60 + .45 * sim.media.ways.street) if Unease.dark(sim) else .30) * scared
	t *= 1.0 - .75 * smoothstep(.08, .5, sim.weather.rain)
	if sim.media.watch.get("hits", false) and sim.media.watch.day == sim.clock.day_index(): t *= .05
	return roundi(t * crowd * (.7 if sim.map.building_at(p) >= 0 else 1.0))

func sand(sim: CitySim) -> int:
	var h := sim.clock.hour(); var p := CityMap.ground(sim.player.pos); if p.x < 30.0 or p.x > 400.0 or p.z < -40.0 or p.z > 400.0: return 0
	var t := 46.0 * smoothstep(8.0, 11.0, h) * (1.0 - smoothstep(16.5, 19.6, h)) + 2.0 * float(h > 19.0 and h < 23.0)
	return roundi(t * (1.4 if sim.clock.is_weekend() else 1.0) * (1.0 - .9 * smoothstep(.05, .3, sim.weather.rain)) * clampf(remap(sim.weather.temp_c, 17.0, 25.0, .1, 1.0), .1, 1.0) * (1.0 - .35 * sim.fear_at(p)) * crowd)

## Once a second. "all" fills the street at once, for when nobody has been watching it.
func beat(sim: CitySim, all := false) -> void:
	var p := CityMap.ground(sim.player.pos); var foot := 0; var bathe := 0; var idle: Array[Npc] = []; shown = 0
	for i: int in ids:
		var n := sim.people[i]
		if not n.alive or n.gone or n.in_custody: continue
		if not out(n): idle.append(n); continue
		var d := n.pos.distance_to(p)
		if d > 185.0 and n.alarm == "" and n.wounds.is_empty() and n.ride.is_empty() or all and n.wounds.is_empty() and n.alarm == "": rest(sim, n); idle.append(n); continue
		shown += 1; if n.act == "beach": bathe += 1
		elif d < 112.0 and n.place < 0: foot += 1
	sim.buses.hourglass(sim); queue(sim, all)
	var r: RandomNumberGenerator = sim.rng.people; var need := want(sim) - foot; var need_b := sand(sim) - bathe; need = mini(need, 95 - shown)
	for i in (need if all else mini(need, 2)):
		var n := _pick(idle, ["office", "labor", "nightlife", "student", "retiree", "tourist"] if CityMap.area_at(p) != "Downtown" else ["office", "office", "labor"], r); if n == null: break
		start(sim, n, all)
	for i in (need_b if all else mini(need_b, 2)):
		var n := _pick(idle, ["tourist", "student", "retiree"], r); if n == null: break
		var at := beach(sim); if at == Vector3.INF: break
		_wake(sim, n); n.act = "beach"; n.until = sim.clock.seconds + r.randf_range(.6, 3.5) * 3600.0; n.set_meta("aim", [-1, -1])
		if all or at.distance_to(p) > 95.0: n.pos = at; sim._arrive(n)
		else: n.pos = Vector3(84.0, 0, at.z + r.randf_range(-20, 20)); sim._go(n, at, sim.gait_speed(n) * .85)

## Two or three people with nothing to do but look up the road.
func queue(sim: CitySim, all: bool) -> void:
	var h := sim.clock.hour(); if not Buses.running(h): return
	var r: RandomNumberGenerator = sim.rng.people
	for i in sim.buses.stops.size():
		var st: Dictionary = sim.buses.stops[i]; if st.pos.distance_to(CityMap.ground(sim.player.pos)) > 130.0: continue
		var k := 0; var near: Npc = null; var bd := 110.0
		for id: int in ids:
			var n := sim.people[id]
			if n.act in ["bus", "board"] and n.get_meta("stop", -1) == i: k += 1
			elif n.act == "pass" and not n.hidden and n.alarm == "" and not n.down() and n.ride.is_empty() and not n.has_meta("with") and not n.has_meta("chat") and n.place < 0 and n.pos.distance_to(st.pos) < bd: bd = n.pos.distance_to(st.pos); near = n
		var want_ := (1.0 + 3.0 * (smoothstep(6.0, 7.5, h) - smoothstep(9.5, 11.0, h)) + 3.0 * (smoothstep(15.0, 16.5, h) - smoothstep(18.5, 20.0, h)) if h > 5.5 and h < 21.0 else .6) * (1.0 - .5 * sim.fear_at(st.pos) * float(h > 20.0)) + Unease.mark(sim.clock.day_index() + i, int(h * 2.0)) * 1.2 - .4
		while k < roundi(want_):
			k += 1
			if all:
				var idle := ids.filter(func(id: int) -> bool: var n := sim.people[id]; return not out(n) and n.alive and not n.gone and not n.in_custody); if idle.is_empty(): return
				near = sim.people[idle[r.randi() % idle.size()]]; _wake(sim, near)
			if near == null: break
			near.set_meta("stop", i); sim._release(near); var to := sim._target(near, {"act": "bus", "place": -1, "types": [], "hours": .9})
			if all: near.pos = to; near.path.clear(); near.path_i = 0; near.speed = 0.0; near.set_meta("aim", [-1, -1]); sim._arrive(near)
			else: sim._go(near, to, sim.gait_speed(near)); near = null

func _pick(idle: Array[Npc], jobs: Array, r: RandomNumberGenerator) -> Npc:
	if idle.is_empty(): return null
	for go in 7:
		var n := idle[r.randi() % idle.size()]; if n.job in jobs: idle.erase(n); return n
	return idle.pop_back()

func _wake(sim: CitySim, n: Npc) -> void:
	n.hidden = false; n.far = false; n.pose = ""; n.place = -1; n.fear = sim.fear_at(CityMap.ground(sim.player.pos)) * (1.1 - n.bold * .5); n.needs.hunger = sim.rng.people.randf() * .8

func beach(sim: CitySim) -> Vector3:
	var r: RandomNumberGenerator = sim.rng.people
	for go in 12:
		var z := CityMap.ground(sim.player.pos).z + r.randfn(0.0, 52.0); if absf(z - CityMap.ground(sim.player.pos).z) > 135.0: continue
		var q := Vector3(minf(147.0, 118.0 + absf(r.randfn(14.0, 9.0))), 0, clampf(z, 6.0, 340.0))
		if r.randf() < .55:  # people settle near people
			for i: int in ids: var o := sim.people[i]; if o.act == "beach" and o.pos.distance_to(q) < 14.0: q = o.pos + Vector3(r.randf_range(-3.2, 3.2), 0, r.randf_range(-3.2, 3.2)); break
		if q.distance_to(CityMap.ground(sim.player.pos)) < 4.0 or CityMap.kind_at(q.x, q.z) != "sand": continue
		var clear := true
		for i: int in ids: var o := sim.people[i]; if o.act == "beach" and absf(o.pos.x - q.x) < 1.5 and absf(o.pos.z - q.z) < 1.7: clear = false; break
		if clear: return q
	return Vector3.INF

## Somebody comes round the corner, or is already halfway down the block.
func start(sim: CitySim, n: Npc, already: bool) -> void:
	var r: RandomNumberGenerator = sim.rng.people; var p := CityMap.ground(sim.player.pos); var at := Vector3.INF
	for go in 14:
		var q := _along(sim, p, r.randf_range(12.0, 125.0) if already else r.randf_range(80.0, 138.0), 1.0 if r.randf() < .5 else -1.0) if go < 9 and r.randf() < .68 else sim._on_walk(r, p); if q == Vector3.INF: continue
		var d := q.distance_to(p)
		if d < (9.0 if already else 78.0) or d > 145.0 or sim.map.building_at(q) >= 0: continue
		at = q; if already or d > 105.0 or sim.map.barrier(q, p).walls > 0: break
	if at == Vector3.INF: return
	_wake(sim, n); n.pos = at; var to := _across(sim, at); n.act = "pass"; n.until = sim.clock.seconds + 60.0; n.set_meta("aim", [-1, -1]); sim._go(n, to, sim.gait_speed(n))
	if already and n.path.size() > 1:
		var skip_ := r.randi() % maxi(1, n.path.size() - 1); if n.path[skip_].distance_to(p) > 8.0 and sim.map.building_at(n.path[skip_]) < 0: n.pos = n.path[skip_]; n.path_i = skip_ + 1
		var f := n.path[n.path_i] - n.pos; if Vector2(f.x, f.z).length() > .1: n.heading = atan2(-f.x, -f.z)
	if r.randf() < .30 + .65 * sim.fear_at(p): _friend(sim, n)

## Down the steps of a bus, a look each way, and off.
func alight(sim: CitySim, at: Vector3, k: int) -> bool:
	var idle: Array[Npc] = []; for i: int in ids: if not out(sim.people[i]) and sim.people[i].alive and not sim.people[i].gone and not sim.people[i].in_custody: idle.append(sim.people[i])
	var n := _pick(idle, ["labor", "office", "student", "retiree"], sim.rng.people); if n == null: return false
	_wake(sim, n); n.pos = at; n.act = "pass"; n.until = sim.clock.seconds + 60.0; n.set_meta("aim", [-1, -1]); sim._go(n, _across(sim, at), sim.gait_speed(n) * .9); n.stagger = .3 + 1.3 * k; return true

## The other end of a walk that goes past where you are, not to you.
func _across(sim: CitySim, at: Vector3) -> Vector3:
	var p := CityMap.ground(sim.player.pos); var best := at; var s := -1e9
	for i: int in sim._bodies:  # word goes down a street faster than an ambulance
		var v := sim.people[i]
		if v.found and not v.gone and v.stash == "" and v.place < 0 and v.pos.distance_to(at) < 130.0 and sim.rng.people.randf() < .45:
			var a := v.pos.angle_to(at) * 7.0 + at.x; var e := v.pos + Vector3(cos(a), 0, sin(a)) * 4.2; if CityMap.kind_at(e.x, e.z) in ["walk", "lot", "grass", "alley"] and sim.map.building_at(e) < 0: return e
	if absf((CityMap.on_road(p).pos as Vector3).distance_to(CityMap.on_road(at).pos)) > 1.0 and sim.rng.people.randf() < .72:
		var on := CityMap.on_road(p); var go_ := signf((on.pos - at).z if on.span.axis == 0 else (on.pos - at).x); var q := _along(sim, p, sim.rng.people.randf_range(45.0, 135.0), go_ if go_ != 0.0 else 1.0); if q != Vector3.INF: return q
	for go in 6:
		var q := sim._on_walk(sim.rng.people, p + (p - at).limit_length(60.0)); var v: float = q.distance_to(at) - absf(q.distance_to(at) - 150.0) * .5 + sim.rng.people.randf() * 50.0; if v > s: s = v; best = q
	return best

## A point on the pavement of the street the player is on, so far up it or down it.
func _along(sim: CitySim, p: Vector3, far_: float, way: float) -> Vector3:
	var on := CityMap.on_road(p); if on.d > 45.0: return Vector3.INF
	var r: RandomNumberGenerator = sim.rng.people; var a: bool = on.span.axis == 0; var half: float = (CityMap.ave(on.span.name).w if a else CityMap.STREET_W) * .5 + CityMap.WALK * .5 + r.randf_range(-.8, .8)
	var q: Vector3 = on.pos + (Vector3(half * (1.0 if r.randf() < .5 else -1.0), 0, way * far_) if a else Vector3(way * far_, 0, half * (1.0 if r.randf() < .5 else -1.0)))
	return q if CityMap.kind_at(q.x, q.z) in ["walk", "span"] else Vector3.INF

func _friend(sim: CitySim, n: Npc) -> void:
	for i: int in ids:
		var m := sim.people[i]
		if out(m) or not m.alive or m.gone or m.job != n.job or absi(m.age - n.age) > 14: continue
		_wake(sim, m); m.act = "pass"; m.until = n.until; m.set_meta("aim", [-1, -1]); m.path = n.path.duplicate(); m.path_i = n.path_i; m.speed = n.speed; m.pos = n.pos; m.heading = n.heading
		sim.unease._beside(sim, n, m); return

## What next: a shop, a bench, a drink, more pavement, or home once nobody is looking.
func choose(sim: CitySim, n: Npc) -> Dictionary:
	var r: RandomNumberGenerator = sim.rng.people; var h := sim.clock.hour(); var d := n.pos.distance_to(CityMap.ground(sim.player.pos)); var stay := {"act": "pass", "place": -1, "types": [], "hours": .02}
	if sim.coarse or n.pos.z > 5000.0: return {"act": "away", "place": -1, "types": [], "hours": 1e6}
	if d > 95.0 and n.place < 0 or d > 60.0 and sim.map.barrier(n.pos, CityMap.ground(sim.player.pos)).walls > 0: return {"act": "away", "place": -1, "types": [], "hours": 1e6}
	var q := r.randf()
	if n.act == "bus": return {"act": "away", "place": -1, "types": [], "hours": 1e6} if d > 60.0 else stay  # it is not coming
	if n.act == "pass" and Buses.running(h) and r.randf() < .30:
		for i in sim.buses.stops.size():
			if sim.buses.stops[i].pos.distance_to(n.pos) < 75.0 and CityMap.on_road(n.pos).span.name == sim.buses.stops[i].name: n.set_meta("stop", i); return {"act": "bus", "place": -1, "types": [], "hours": .9}
	if n.act == "pass" and q < .55:
		var c := {}
		if h > 6.5 and h < 21.0 and q < .28: c = {"act": "shop", "place": sim._some(["mart", "thrift", "pharmacy", "hardware", "records", "pawn", "books", "electronics"], n), "types": ["browse", "queue"], "hours": r.randf_range(.1, .4)}
		elif (h > 11.0 and h < 14.5 or h > 17.0 and h < 22.0 or h > 6.5 and h < 9.5) and q < .42: c = {"act": "eat", "place": sim._some(["diner", "cafe"], n), "types": ["seat", "queue"], "hours": r.randf_range(.4, .9)}
		elif (h > 20.0 or h < 3.0) and q < .50: c = {"act": "bar" if q < .46 else "club", "place": sim._some(["bar"] if q < .46 else ["club"], n), "types": ["seat", "wander"] if q < .46 else ["dance", "seat"], "hours": r.randf_range(.5, 1.6)}
		elif h > 7.0 and h < 21.0: return {"act": "bench", "place": -1, "types": [], "hours": r.randf_range(.1, .5)}
		if not c.is_empty() and c.place >= 0 and sim.map.buildings[c.place].door.distance_to(n.pos) < 170.0: return c
	n.set_meta("way", _across(sim, n.pos)); return stay
