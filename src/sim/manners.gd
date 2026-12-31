class_name Manners
extends RefCounted
## Small habits of people who share pavements: stopping to talk, nodding, holding still when a stranger is too close,
## and what they do when there is a body on the ground and it is nobody's job yet.

var chats: Array = []      ## [{a, b, until, kind}]
var _said := {}            ## pairs that have already had their talk today
var started := 0; var nods := 0

func chatting(id: int) -> Dictionary:
	for c: Dictionary in chats: if c.a == id or c.b == id: return c
	return {}

func beat(sim: CitySim) -> void:
	var now := sim.clock.seconds; var near := []  ## [x, id]: in a row from west to east, so that nobody is compared with the whole beach
	for c: Dictionary in chats.duplicate():
		var a := sim.people[c.a]; var b := sim.people[c.b]
		if now > c.until or not _able(a) or not _able(b) or a.pos.distance_to(b.pos) > 3.2: _part(sim, c)
	var dark := Unease.dark(sim); _gawk(sim)
	for n in sim.people:
		if n.far or not _free(n) or n.place >= 0 or n.job == "tourist" and n.id % 2: continue
		if n.pose in ["", "smoke"] or n.path_i < n.path.size(): near.append([n.pos.x, n.id])
	near.sort()
	for i in near.size():
		var a := sim.people[near[i][1]]
		if a.has_meta("chat") or a.has_meta("gawk") or a.path_i >= a.path.size() and a.pose not in ["", "smoke"]: continue
		for j in range(i + 1, near.size()):
			if near[j][0] - near[i][0] > 2.6: break
			var b := sim.people[near[j][1]]; if absf(a.pos.z - b.pos.z) > 2.6: continue
			if b.has_meta("chat") or b.has_meta("gawk") or b.pose not in ["", "smoke"] or absf(a.pos.x - b.pos.x) > 2.6: continue
			if CityMap.kind_at(a.pos.x, a.pos.z) not in ["walk", "grass", "lot", "sand"] or CityMap.kind_at(b.pos.x, b.pos.z) not in ["walk", "grass", "lot", "sand"]: continue
			var key := mini(a.id, b.id) * 5000 + maxi(a.id, b.id); if _said.has(key) or a.get_meta("with", -1) == b.id: continue
			_said[key] = true; if _said.size() > 4000: _said.clear()
			var friends: bool = b.id in a.friends or a.household == b.household and a.household >= 0; var neighbors: bool = a.home == b.home and a.home >= 0
			var p: float = (.85 if friends else .45 if neighbors else .10 * (a.social + b.social)) * (.45 if dark else 1.0) * (1.0 - .75 * maxf(a.fear, b.fear) * float(not friends))
			if sim.weather.rain > .15 or sim.rng.people.randf() > p:
				if neighbors or friends or sim.rng.people.randf() < .3 * a.social: a.glance = 1.4; a.glance_at = b.pos; b.glance = 1.4; b.glance_at = a.pos; nods += 1
				continue
			var kind := "argue" if friends and sim.rng.people.randf() < .05 + .10 * a.bold else "chat"
			var c := {"a": a.id, "b": b.id, "until": now + sim.rng.people.randf_range(18.0, 75.0) * (1.6 if friends else 1.0) * CitySim.SCALE, "kind": kind, "t": now}
			chats.append(c); a.set_meta("chat", b.id); b.set_meta("chat", a.id); started += 1; break
	for c: Dictionary in chats:  # they square up, an arm and a half apart
		var a := sim.people[c.a]; var b := sim.people[c.b]; var d := b.pos - a.pos; d.y = 0.0; var l := d.length(); if l < .05: d = Vector3(1, 0, 0); l = 1.0
		a.heading = atan2(-d.x, -d.z) - .22; b.heading = atan2(d.x, d.z) - .22; a.pose = "talk"; b.pose = "talk"; a.speed = 0.0; b.speed = 0.0
		var want := 1.15; var mid := (a.pos + b.pos) * .5; var e := d / l * want * .5; var pa := mid - e; var pb := mid + e
		if sim.map.building_at(pa) < 0 and sim.map.building_at(pb) < 0 and CityMap.kind_at(mid.x, mid.z) != "road": a.pos = a.pos.move_toward(pa, .5); b.pos = b.pos.move_toward(pb, .5)

static func _able(n: Npc) -> bool: return n.alive and not n.gone and n.alarm == "" and not n.down() and not n.in_custody and n.ride.is_empty() and n.act != "led"

static func _free(n: Npc) -> bool:
	return n.alive and not n.gone and not n.hidden and n.alarm == "" and not n.down() and n.ride.is_empty() and not n.in_custody and not n.has_meta("chat") and n.act not in ["sleep", "vigil", "work", "alley", "beach", "bench", "domino", "led"]

## A body on the pavement: people slow down, stop short of it, stare, and then remember they have somewhere to be.
func _gawk(sim: CitySim) -> void:
	var now := sim.clock.seconds
	for i: int in sim._bodies:
		var v := sim.people[i]; if v.gone or v.stash != "" or v.place >= 0 or v.pos.distance_to(sim.player.pos) > 90.0: continue
		var crowd := 0
		for n in sim.people:
			if n.far or n == v or not _free(n) or n.place >= 0 or absf(n.pos.x - v.pos.x) > 11.0 or absf(n.pos.z - v.pos.z) > 11.0: continue
			if n.has_meta("gawk"):
				var g: Array = n.get_meta("gawk"); crowd += 1
				if now < g[0] and g[1] == i: n.speed = 0.0; var d := v.pos - n.pos; n.heading = atan2(-d.x, -d.z); n.until = maxf(n.until, now + 20.0)
				elif n.speed == 0.0 and n.path_i < n.path.size(): n.speed = sim.gait_speed(n) * 1.25
				continue
			var l := n.pos.distance_to(v.pos); if l > (3.4 + 5.5 * Unease.mark(n.id, 9) if v.found else 4.5) or CityMap.kind_at(n.pos.x, n.pos.z) == "road": continue
			if crowd >= 9 or sim.rng.people.randf() < .25 + .3 * n.fear: n.set_meta("gawk", [now, i]); n.glance_at = v.pos; n.glance = 3.0; n.speed = sim.gait_speed(n) * 1.35; continue
			n.set_meta("gawk", [now + sim.rng.people.randf_range(12.0, 70.0) * CitySim.SCALE, i]); n.speed = 0.0; n.glance_at = v.pos; n.fear = minf(1.0, n.fear + .10); crowd += 1

func _part(sim: CitySim, c: Dictionary) -> void:
	chats.erase(c)
	for id: int in [c.a, c.b]:
		var n := sim.people[id]; n.remove_meta("chat"); if n.pose == "talk": n.pose = ""
		if n.path_i < n.path.size() and n.alarm == "" and n.speed == 0.0: n.speed = sim.gait_speed(n)
