class_name Unease
extends RefCounted
## What fear does to an ordinary evening: who walks with whom, who looks back, who keeps a dog or a gun,
## when the shutters come down, where people gather with candles, and where the police put out flares.

var behind := {}         ## id -> how long, more or less, the player has been at their back
var gathering := {}      ## {kind: vigil|funeral, pos, b, from, to, name, id, seen}
var post := {}           ## tonight's checkpoint: {pos, yaw, from, to, unit, done}
var barked := -1e9
var canvassed := -1
var pairs := 0; var looks := 0; var crossed := 0; var hurried := 0   ## kept for the tests

## Something about a place or a person that stays the same however often it is asked.
static func mark(a: int, b: int) -> float: return absi(hash(Vector2i(a * 7919 + 13, b * 104729 + 7))) % 10007 / 10007.0

func has_dog(sim: CitySim, b: int, u: int) -> bool:
	var h := sim.map.buildings[b]; if h.kind != "apts" or b == sim.player.home and u == sim.player.unit: return false
	var base: float = {"bungalow": .26, "spanish": .26, "shotgun": .24, "duplex": .2, "block": .2, "rows": .12}.get(h.style, .055)
	return mark(b, u) < base * (1.0 + 1.4 * sim.media.ways.home + 1.6 * sim.media.wary + .8 * sim.media.at(h.area))

## Living alone, reading about bedrooms: a sister's couch for the night.
func elsewhere(sim: CitySim, n: Npc) -> bool:
	var h := sim.clock.hour(); if h < 18.5 and h > 5.0 or n.unit < 0 or n.home == sim.player.home or n.fear < .25 or n.friends.is_empty() or mark(n.id, sim.clock.day_index()) > .28 * sim.media.ways.home: return false
	for m in sim.people: if m.household == n.household and m != n and m.alive and not m.gone: return false
	return true

func armed(sim: CitySim, n: Npc) -> bool:
	return n.unit >= 0 and n.job not in ["homeless", "tourist"] and mark(n.id, 5) < .055 + .20 * sim.media.wary + .10 * n.fear + .12 * sim.media.ways.home

## Shops do not wait for dark once people have stopped coming after it.
func shuts(sim: CitySim, b: Dictionary, h: float) -> bool:
	if sim.media.stage < 3 and sim.media.ways.street < .6 or sim.media.at(b.area) < .5: return false
	match b.kind:
		"bar": return h >= 1.0 and h < 12.0
		"club": return h >= 2.5 and h < 12.0
		"cafe": return h >= 20.0
		"laundry", "gym": return h >= 19.0
		"diner", "mart", "hotel", "apts", "police", "clinic", "gas", "depot", "church", "bank", "garage", "warehouse", "office": return false
	return h >= 17.5

## The commission's forty lamps: in the alleys, on poles that were not there last month.
static func floods(near_: Vector3, reach := 20.0) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for i in CityData.ALLEYS.size():
		var a: Dictionary = CityData.ALLEYS[i]; if absf(a.x - near_.x) > reach: continue
		var z: float = a.z0 + 22.0
		while z < a.z1:
			if absf(z - near_.z) < reach and CityMap.kind_at(a.x, z) == "alley": o.append(Vector3(a.x + (2.6 if int(z) % 88 < 44 else -2.6), 0, z))
			z += 44.0
	return o

static func dark(sim: CitySim) -> bool: var h := sim.clock.hour(); return h >= 19.5 or h < 5.6

## Nobody walks alone who can help it. Called when someone sets out; whoever is with them may put their shoes on.
func company(sim: CitySim, n: Npc, c: Dictionary, from: int) -> void:
	if not dark(sim) or n.fear < .28 or from < 0 or n.path.size() < 3 or not n.ride.is_empty() or c.act in ["sleep", "home"] and sim.map.buildings[from].kind == "apts" or sim.rng.people.randf() > n.fear * (1.0 + .8 * sim.media.ways.street): return
	for m in sim.people:
		if m == n or m.place != from or m.unit < 0 or m.hidden or m.alarm != "" or m.down() or m.gone or not m.alive or m.act in ["sleep", "work", "door"] or m.path_i < m.path.size() or m.pos.distance_to(n.pos) > 16.0: continue
		if m.household != n.household and m.id not in n.friends and (sim.map.buildings[from].kind == "apts" or sim.rng.people.randf() > .35): continue
		sim._release(m); m.fear = maxf(m.fear, .2); if n.has_meta("stop"): m.set_meta("stop", n.get_meta("stop"))
		var to := sim._target(m, {"act": "shop" if c.act == "work" else c.act, "place": c.place, "types": c.types if c.act != "work" else ["queue", "browse", "seat"], "hours": c.hours if c.act != "work" else .15})
		sim._go(m, to, n.speed); if not m.ride.is_empty(): return
		_beside(sim, n, m); return

## Two who are out together stay together until one of them goes home to a different door.
func together(sim: CitySim, n: Npc, c: Dictionary) -> bool:
	if not n.has_meta("with"): return false
	var m: Npc = sim.people[n.get_meta("with")]; n.remove_meta("with"); m.remove_meta("with")
	if m.pos.distance_to(n.pos) > 7.0 or not m.alive or m.gone or m.down() or m.alarm != "" or m.in_custody or not n.ride.is_empty() or c.act in ["home", "sleep", "work"] and m.household != n.household or c.act == "work" or sim.rng.people.randf() < .12: return false
	if c.act == "bus": m.set_meta("stop", n.get_meta("stop"))
	sim._release(m); var to := sim._target(m, {"act": c.act if c.act != "sleep" else "home", "place": c.place, "types": c.types if c.act != "sleep" else ["home%d" % m.unit], "hours": c.hours})
	if n.act == "stroll" and m.act == "stroll": to = n.path[n.path.size() - 1]
	sim._go(m, to, n.speed); if m.ride.is_empty(): _beside(sim, n, m); m.until = maxf(m.until, n.until + 30.0)
	return true

## Two shoulders on one pavement: on the side away from the traffic, and in single file where there is no room for two.
func _beside(sim: CitySim, n: Npc, m: Npc) -> void:
	var own: float = 1.0 if m.id % 2 == 0 else -1.0; var before := m.path[m.path_i - 1] if m.path_i > 0 and m.path_i <= m.path.size() else m.pos; var bk := CityMap.kind_at(before.x, before.z)
	for i in range(m.path_i, m.path.size() - (1 if m.place >= 0 or m.get_meta("aim", [-1, -1])[0] >= 0 else 0)):
		var d := m.path[i] - before; d.y = 0.0; before = m.path[i]; var k := CityMap.kind_at(before.x, before.z); var along := bk == k; bk = k
		if d.length() <= 1.0 or sim.map.building_at(before) >= 0: continue
		var r := Vector3(-d.z, 0, d.x).normalized() * .62
		for e: float in [own, -own]:
			var q := before + r * e; var mid := q - d * .5; if sim.map.building_at(q) >= 0 or CityMap.kind_at(q.x, q.z) in ["road", "water"] or along and k != "road" and CityMap.kind_at(mid.x, mid.z) == "road": continue
			m.path[i] = q; own = e; break
	m.set_meta("with", n.id); n.set_meta("with", m.id); pairs += 1

## Somebody already out walking has somebody with them.
func pair_up(sim: CitySim, n: Npc) -> void:
	var best: Npc = null; var score := 90.0
	for m in sim.people:
		if m == n or m.act not in ["stroll", "home", "shop"] or m.has_meta("with") or not m.alive or m.gone or m.unit < 0 or m.down() or m.alarm != "" or m.act == "home" and (m.household != n.household or dark(sim)): continue
		var d := m.pos.distance_to(n.pos) - (200.0 if m.household == n.household else 60.0 if m.id in n.friends else 0.0); if d < score: score = d; best = m
	if best == null: return
	sim._release(best); var m := best; m.act = "stroll"; m.set_meta("aim", [-1, -1]); m.ride = {}; m.pose = ""; m.hidden = false; m.path = n.path.duplicate(); m.path_i = n.path_i; m.speed = n.speed; m.heading = n.heading; m.until = n.until; m.pos = n.pos; m.place = n.place
	_beside(sim, n, m); var e := Vector3(.62 if m.id % 2 == 0 else -.62, 0, 0).rotated(Vector3.UP, n.heading); if sim.map.building_at(m.pos + e) < 0 and n.place < 0 and CityMap.kind_at(m.pos.x + e.x, m.pos.z + e.z) != "road": m.pos += e

func alone(sim: CitySim, n: Npc) -> bool:
	if not n.has_meta("with"): return true
	var m: Npc = sim.people[n.get_meta("with")]
	if m.pos.distance_to(n.pos) > 9.0 or not m.alive or m.gone: n.remove_meta("with"); return true
	return false

## Once a second, only close to the player.
func beat(sim: CitySim, dt: float) -> void:
	var p := sim.player; var now := sim.clock.seconds
	if not post.is_empty(): _post(sim)
	if not gathering.is_empty(): _gather(sim)
	if not sim.player_active or p.inside_car: behind.clear(); return
	_dogs(sim, now)
	var night := dark(sim); var me := sim.map.building_at(p.pos)
	for n in sim.people:
		if n.far: continue
		if n.hidden or n.gone or n.alarm != "" or n.speed < .3 or n.place >= 0 or me >= 0 or n.down(): behind.erase(n.id); continue
		var d := p.pos - n.pos; d.y = 0.0; var l := d.length()
		if l > 21.0 or l < .4: behind.erase(n.id); continue
		var f := Vector3(-sin(n.heading), 0, -cos(n.heading)); var ahead := d.normalized().dot(f); var solo := alone(sim, n)
		if ahead < -.45 and p.speed > .4:
			var k: float = behind.get(n.id, 0.0); var was := k
			k += dt * (1.0 if night else .35) * (.42 + 1.5 * n.fear) * (1.35 - l / 22.0) * (.42 if p.sneaking else 1.0) * (1.0 if solo else .7) * (1.15 if n.sex == 1 else 1.0); behind[n.id] = k
			if was < 4.0 and k >= 4.0 or was < 7.0 and k >= 7.0: n.glance = 1.5; n.speed *= 1.12; looks += 1; if was < 4.0 and l < 14.0: sim.emit("NOTICED", n.pos, {"who": n.id, "k": 0})
			if was < 9.5 and k >= 9.5: n.glance = 1.2; _cross(sim, n); sim.emit("NOTICED", n.pos, {"who": n.id, "k": 1})
			if was < 15.0 and k >= 15.0:
				hurried += 1; n.glance = 1.0; n.fear = minf(1.0, n.fear + .2); var in_ := _refuge(sim, n)
				sim.remember(n, "follower", p.pos, Senses.observe(sim.rng.witness, p.attrs(), .55, .4, false, sim.light(p.pos)), .55, .4, sim._recent_incident(p.pos))
				if in_ != Vector3.INF: sim._release(n); n.set_meta("aim", [-1, -1]); n.act = "stroll"; n.until = now + 900.0; sim._go(n, in_, 2.9 if n.age < 62 else 1.8)
				sim.emit("NOTICED", n.pos, {"who": n.id, "k": 2})
				if n.fear > .45 and sim.rng.witness.randf() < .25 + .5 * sim.media.fear: n.set_meta("report", now + 240.0)
		else:
			if behind.has(n.id): behind[n.id] -= dt * .8; if behind[n.id] <= 0.0: behind.erase(n.id)
			# Somebody coming the other way, late, and nobody else about.
			if night and solo and ahead > .7 and l > 6.0 and l < 15.0 and n.fear > .42 and n.bold < .75 and p.speed > .3 and now > n.get_meta("crossed", -1e9) + 1800.0:
				n.set_meta("crossed", now); if sim.rng.people.randf() < n.fear: _cross(sim, n)
	for n in sim.people:
		if n.has_meta("report") and now > n.get_meta("report"): n.remove_meta("report"); if n.alive and not n.gone and n.alarm == "": sim._start_call(n, "suspicious", n.pos)

func _cross(sim: CitySim, n: Npc) -> void:
	var on := CityMap.on_road(n.pos); var over: Vector3 = on.pos * 2.0 - n.pos; over.y = 0.0
	if on.d > 13.0 or n.path_i >= n.path.size() or sim.map.building_at(over) >= 0 or CityMap.kind_at(over.x, over.z) not in ["walk", "span"]: n.speed = maxf(n.speed, 1.9); return
	var to := n.path[n.path.size() - 1]; var f := Vector3(-sin(n.heading), 0, -cos(n.heading)); var p := PackedVector3Array([over + f * 3.0]); p.append_array(sim.map.route(over + f * 3.0, to))
	n.path = p; n.path_i = 0; n.speed = maxf(n.speed, 1.85); crossed += 1

## Lights, people, a counter with somebody behind it.
func _refuge(sim: CitySim, n: Npc) -> Vector3:
	var best := Vector3.INF; var bd := 130.0
	for b in sim.map.buildings:
		if b.kind == "apts" and b.id != n.home or not sim.is_open(b): continue
		var d: float = b.door.distance_to(n.pos); if d < bd and (b.door - sim.player.pos).length() > d * .6: bd = d; best = b.door
	return best

func _dogs(sim: CitySim, now: float) -> void:
	var p := sim.player; if now < barked + 160.0: return
	var h := sim.clock.hour(); var late := h >= 21.5 or h < 6.5; if not late and sim.media.fear < .3: return
	var bi := sim.map.building_at(p.pos)
	for b in sim.map.buildings:
		if b.kind != "apts" or b.id != bi and absf(b.door.x - p.pos.x) + absf(b.door.z - p.pos.z) > 40.0: continue
		for d: Dictionary in b.doors:
			if d.unit < 0 or not has_dog(sim, b.id, d.unit): continue
			var l: float = d.outside.distance_to(p.pos); var in_: bool = bi == b.id and sim.map.unit_at(b, p.pos) == d.unit
			if in_ or l < (2.6 if p.sneaking else 6.5):
				barked = now; sim.emit("DOG", d.outside, {"in": in_}); sim.disturb("noise", d.outside, 72.0 if in_ else 64.0, -1, true, -1)
				for n in sim.people: if n.home == b.id and n.unit == d.unit and n.act == "sleep" and n.place == b.id and sim.rng.people.randf() < (.9 if in_ else .3): sim.wake(n)
				return

## --- once a day, before noon: what tonight holds ---
func day(sim: CitySim) -> void:
	var m := sim.media; var today := sim.clock.day_index(); var now := sim.clock.seconds; var h := sim.clock.hour(); var r: RandomNumberGenerator = sim.rng.people
	gathering = {}; var noon := now - h * 3600.0
	if not m.vigil.is_empty() and m.vigil.day == today: gathering = {"kind": "vigil", "pos": _ground(sim, m.vigil.pos), "b": -1, "from": noon + 19.8 * 3600.0, "to": noon + 21.6 * 3600.0, "name": m.vigil.name, "id": m.toll[-1].id if m.toll else -1, "seen": false}
	for v: Dictionary in m.toll:
		if today - v.day != 4 or not gathering.is_empty(): continue
		var best := -1; var bd := 1e9
		for b: int in sim.map.by_kind.get("church", []): var d: float = sim.map.buildings[b].door.distance_to(v.pos); if d < bd: bd = d; best = b
		if best >= 0: gathering = {"kind": "funeral", "pos": sim.map.buildings[best].door, "b": best, "from": noon + 13.0 * 3600.0, "to": noon + 14.8 * 3600.0, "name": v.name, "id": v.id, "seen": false}
	post = {}
	if m.stage >= 2 and r.randf() < .22 + .30 * minf(m.pressure, 1.2):
		var spots := [[Vector3(-392, 0, 110), PI * .5], [Vector3(-652, 0, 110), PI * .5]]
		var near_ := Police.snap_road(m.hot_spot); spots.append([near_, 0.0 if CityMap.on_road(near_).span.axis == 0 else PI * .5]); var s: Array = spots[r.randi() % 3]
		post = {"pos": s[0], "yaw": s[1], "from": noon + 21.0 * 3600.0, "to": noon + 26.5 * 3600.0, "unit": -1, "done": false}
	for v: Dictionary in m.toll:  # they go door to door
		if v.day == today and canvassed != today and v.pos.distance_to(sim.home_pos(-1)) < 170.0: canvassed = today; sim.emit("CANVASS", v.pos, {"name": v.name})

func _ground(sim: CitySim, at: Vector3) -> Vector3:
	var p := Vector3(at.x, 0, at.z); if sim.map.building_at(p) >= 0: p = sim.map.way_in(sim.map.buildings[sim.map.building_at(p)], p).outside
	if CityMap.kind_at(p.x, p.z) in ["walk", "grass", "sand", "span"]: return p
	var g := sim.map.graph.get_point_position(sim.map.graph.get_closest_point(Vector2(p.x, p.z))); return Vector3(g.x, 0, g.y)

func on(sim: CitySim) -> bool: return not gathering.is_empty() and sim.clock.seconds > gathering.from - 1500.0 and sim.clock.seconds < gathering.to

## Is this somebody who would be there?
func called(sim: CitySim, n: Npc) -> bool:
	if not on(sim) or n.job == "tourist" or n.id == gathering.id: return false
	var v: Npc = sim.people[gathering.id] if gathering.id >= 0 else null
	if v and (n.household == v.household and v.household >= 0 or n.id in v.friends or n.grief > .3): return true
	var d: float = gathering.pos.distance_to(n.pos); if gathering.kind == "funeral": return d < 200.0 and mark(n.id, int(gathering.from)) < .10
	return d < 230.0 and mark(n.id, int(gathering.from)) < .04 + .16 * n.empathy * (1.0 - .5 * n.fear)

func stand(sim: CitySim, n: Npc) -> Vector3:
	var c: Vector3 = gathering.pos
	for k in 14:
		var a := (n.id * 2.399 + k * .7); var q := c + Vector3(cos(a), 0, sin(a)) * (1.7 + .22 * ((n.id + k * 3) % 13)); if sim.map.building_at(q) < 0 and CityMap.kind_at(q.x, q.z) != "road" and sim.map.barrier(c, q).walls == 0: return q
	return c + Vector3(1.5, 0, 0)

func _gather(sim: CitySim) -> void:
	if not on(sim) or gathering.seen or not sim.player_active: return
	if sim.player.pos.distance_to(gathering.pos) < 11.0 and sim.clock.seconds > gathering.from: gathering.seen = true; sim.emit(str(gathering.kind).to_upper(), gathering.pos, {"name": gathering.name})

func _post(sim: CitySim) -> void:
	var now := sim.clock.seconds
	if now > post.to or sim.police.pursuing:
		if post.unit >= 0 and sim.police.units[post.unit].state == "post": sim.police.units[post.unit].state = "patrol"
		if now > post.to: post = {}
		else: post.unit = -1
		return
	if now < post.from: return
	if post.unit < 0:
		var bd := 1e9
		for u: Dictionary in sim.police.units:
			if u.state == "patrol" and u.force == Police.force_at(post.pos) and u.pos.distance_to(post.pos) < bd: bd = u.pos.distance_to(post.pos); post.unit = u.id
		if post.unit < 0: return
		var u: Dictionary = sim.police.units[post.unit]; u.state = "post"; u.post = post.pos
	var p := sim.player; var u: Dictionary = sim.police.units[post.unit]; if u.state != "post": post.unit = -1; return
	if post.done or not p.inside_car or u.cops.is_empty(): return
	var d: float = p.pos.distance_to(post.pos)
	if d < 13.0: post.done = true; sim.emit("CHECKPOINT", post.pos, {"ran": p.speed > 9.5})
