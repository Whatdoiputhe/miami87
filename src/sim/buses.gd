class_name Buses
extends RefCounted
## City buses. A sign on a pole, a bench, and every so often forty feet of diesel that stops there and lets somebody down.
## They run on the same lanes as everybody else and hold up the same traffic.

const FARE := .75
const LINES := {"Collins Ave": "3  COLLINS", "Washington Ave": "6  WASHINGTON", "Alton Road": "11  ALTON ROAD", "Biscayne Blvd": "9  BISCAYNE", "Miami Ave": "14  RIVER", "7th Ave": "22  UPTOWN", "12th Ave": "27  12TH AVE"}
var stops: Array = []      ## {pos, f, name, lane, s, area}
var due := 20.0            ## real seconds to the next one near here
var served := 0; var boarded := 0; var let_off := 0

func setup(sim: CitySim) -> void:
	stops.clear()
	for b: Dictionary in sim.map.benches:
		if not b.has("bus"): continue
		var sign_ := Vector3(b.pos.x, 0, b.pos.z + 2.2); var best := -1; var bd := 9.0
		for i in sim.traffic.lanes.size():
			var l: Dictionary = sim.traffic.lanes[i]; if l.axis != 0 or l.sib >= 0 and not l.outer: continue
			var zlo := minf(l.a.z, l.b.z) + 7.0; var zhi := maxf(l.a.z, l.b.z) - 6.0; if sign_.z < zlo or sign_.z > zhi: continue
			var d: float = absf(l.a.x - sign_.x); if d < bd and (sign_.x - l.a.x) * -float(l.dir) > 0.0: bd = d; best = i  # the side the door is on
		if best < 0: continue
		var on := CityMap.on_road(sign_); stops.append({"pos": Vector3(b.pos), "sign": sign_, "f": b.f, "name": on.span.name, "lane": best, "s": absf(sign_.z - sim.traffic.lanes[best].a.z) - 4.2, "area": CityMap.area_at(sign_)})

static func running(h: float) -> bool: return h > 5.2 or h < 1.3

## Real seconds between buses at this hour.
static func gap(h: float) -> float: return 45.0 if h > 6.5 and h < 9.5 or h > 15.5 and h < 19.0 else 70.0 if h > 5.2 and h < 21.0 else 130.0

func near(p: Vector3, reach := 1.9) -> int:
	for i in stops.size(): if minf(stops[i].pos.distance_to(p), stops[i].sign.distance_to(p)) < reach: return i
	return -1

func step(sim: CitySim, dt: float) -> void:
	due -= dt
	if due < 0.0:
		due = 6.0
		if running(sim.clock.hour()) and sim.traffic.cars.filter(func(c: Dictionary) -> bool: return c.type == "bus").size() < 2 and _send(sim): due = gap(sim.clock.hour()) * sim.rng.traffic.randf_range(.7, 1.3)
	for c: Dictionary in sim.traffic.cars:
		if c.type != "bus": continue
		if c.link >= 0: c.erase("halt"); continue
		if not c.has("halt"):
			for i in stops.size(): if stops[i].lane == c.lane and stops[i].s > c.s and c.get("done", -1) != i: c.halt = stops[i].s; c.stop = i; c.dwell = 0.0
		elif c.v < .15 and absf(c.halt - c.s) < 3.2:
			if c.dwell == 0.0: _open(sim, c)
			c.dwell += dt; hourglass(sim)
			if c.dwell > (5.0 if c.dwell > 9.0 or not _boarding(sim, c.stop) else 14.0): c.done = c.stop; c.erase("halt"); served += 1; sim.emit("BUS_GO", door(c), {"id": c.id})

static func door(c: Dictionary) -> Vector3:
	var f := Vector3(-sin(c.heading), 0, -cos(c.heading)); return c.pos + f * 4.2 + Vector3(-f.z, 0, f.x) * 1.9

func _boarding(sim: CitySim, i: int) -> bool:
	for id: int in sim.passers.ids: if sim.people[id].act == "bus" and sim.people[id].get_meta("stop", -1) == i and sim.people[id].pos.distance_to(stops[i].sign) < 6.0: return true
	return false

## Out of sight up the avenue, coming this way.
func _send(sim: CitySim) -> bool:
	var p := sim.traffic.centre; var r: RandomNumberGenerator = sim.rng.traffic; var some := stops.filter(func(q: Dictionary) -> bool: return q.pos.distance_to(p) < 210.0)
	if some.is_empty(): return false
	some.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.pos.distance_to(p) < y.pos.distance_to(p))
	var q: Dictionary = some[0 if r.randf() < .65 else r.randi() % some.size()]; var l: Dictionary = sim.traffic.lanes[q.lane]; var best := -1; var bd := 1e9; var from := 9.0
	for i in sim.traffic.lanes.size():
		var m: Dictionary = sim.traffic.lanes[i]
		if m.axis != 0 or m.dir != l.dir or absf(m.a.x - l.a.x) > .6 or m.sib >= 0 and not m.outer or (q.pos.z - m.a.z) * l.dir < 0.0: continue
		var way: Vector3 = (m.b - m.a).normalized(); var off := 9.0
		while off < maxf(10.0, m.a.distance_to(m.b) - 30.0):  # the long ones come in from out of town
			var at: Vector3 = m.a + way * off; var d := at.distance_to(p)
			if d > Traffic.NEAR and d < Traffic.FAR - 30.0 and d < bd and (q.pos - at).dot(way) > 0.0: bd = d; best = i; from = off
			off += 40.0
	var route := []
	if best < 0: route = _from_town(sim, q.lane, p); if not route.is_empty(): best = route[0]
	if best < 0 or not sim.traffic.spawn(r, best, from): return false
	var c: Dictionary = sim.traffic.cars[-1]; c.type = "bus"; c.len = 11.4; c.mood = "normal"; c.v0 = .84; c.headway = 2.0; c.polite = 1.0; c.color = maxi(0, LINES.keys().find(q.name)); c.route = route; sim.traffic.choose_on(c); return true

## Where the avenue itself starts too close by, it comes out of a side street and turns onto it: [lane, …, the lane of the stop].
func _from_town(sim: CitySim, goal: int, p: Vector3) -> Array:
	var tr: Traffic = sim.traffic; var on := {goal: -1}; var todo := [goal]
	while not todo.is_empty():
		var i: int = todo.pop_front(); var l: Dictionary = tr.lanes[i]
		var d: float = (l.a as Vector3).lerp(l.b, clampf(9.0 / maxf(l.len, 1.0), 0.0, 1.0)).distance_to(p)
		if i != goal and l.len > 40.0 and d > Traffic.NEAR and d < Traffic.FAR - 30.0:
			var out := [i]; while on[out[-1]] >= 0: out.append(on[out[-1]])
			return out
		for k: Dictionary in tr.links:
			var m: Dictionary = tr.lanes[k.from]; if k.to != i or on.has(k.from) or m.sib >= 0 and not m.outer or k.kind == "left" and l.sib >= 0: continue
			on[k.from] = i; todo.append(k.from)
	return []

func _open(sim: CitySim, c: Dictionary) -> void:
	sim.emit("BUS", door(c), {"id": c.id, "stop": c.stop}); var r: RandomNumberGenerator = sim.rng.people
	for id: int in sim.passers.ids:
		var n := sim.people[id]
		if n.act == "bus" and n.get_meta("stop", -1) == c.stop and n.pos.distance_to(stops[c.stop].sign) < 7.0 and n.alarm == "": n.act = "board"; n.pose = ""; n.path = PackedVector3Array([n.pos, door(c)]); n.path_i = 1; n.speed = 1.3; n.until = 1e12
	var h := sim.clock.hour(); var off := r.randi_range(0, 3) if h > 6.0 and h < 21.0 else int(r.randf() < .5)
	for i in off: let_off += int(sim.passers.alight(sim, door(c), i))

## Whoever has got to the door is gone up the steps.
func hourglass(sim: CitySim) -> void:
	for id: int in sim.passers.ids:
		var n := sim.people[id]
		if n.act == "board" and n.path_i >= n.path.size(): boarded += 1; sim.passers.rest(sim, n)
