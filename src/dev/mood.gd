class_name Mood
## A city at a given stage of fear, with a history that fits.
static func frighten(sim: CitySim, stage: int, at := Vector3(73.5, 0, 120)) -> void:
	var m := sim.media; var r := RandomNumberGenerator.new(); r.seed = 11; var day := sim.clock.day_index()
	m.stage = stage; m.killings = [1, 3, 5, 8][stage]; m.wary = [.0, .15, .45, .8][stage]; m.pressure = [.1, .3, .8, 1.2][stage]; m.tip_line = stage >= 2; m.hot_spot = at
	if stage >= 2: m.moniker = "the Low Tide Killer"
	for a: String in Media.AREAS: m.near[a] = [.03, .22, .5, .8][stage] * (1.0 if not Media.mainland(a) else .7)
	m._sum(); var pool := sim.people.filter(func(n: Npc) -> bool: return n.home >= 0 and n.home != sim.player.home and n.job not in ["tourist", "homeless"])
	m.toll = []; m.flyers = []; m.shrines = []; m.rumors = []
	for i in m.killings:
		var n: Npc = pool[r.randi() % pool.size()]; var p: Vector3 = at + Vector3(r.randf_range(-90, 20), 0, r.randf_range(-90, 90)) if i else at
		n.alive = false; n.trauma = "dead"; n.gone = true; n.found = true
		m.toll.append({"id": n.id, "name": n.name, "age": n.age, "sex": n.sex, "job": n.job, "pos": p, "area": sim.map.area_at(p), "where": sim.map.street_name_at(p), "how": "knife", "home": false, "asleep": false, "day": day - (m.killings - i) * 9})
		m.shrines.append({"pos": p, "name": n.name, "day": day - (m.killings - i) * 6})
	for i in stage:
		var n: Npc = pool[r.randi() % pool.size()]; m.flyers.append({"name": n.name, "age": n.age, "sex": n.sex, "id": n.id, "day": day - 6 - i * 14, "pos": at + Vector3(r.randf_range(-60, 0), 0, r.randf_range(-60, 60))})
	for i in stage * 2: m.rumors.append({"text": Media.RUMORS[i], "day": day, "area": "South Beach"})
	for n in sim.people: n.fear = clampf(m.at(sim.map.area_at(n.pos)) * (1.15 - .6 * n.bold), 0.0, 1.0)
	if stage: m.toll[-1].day = day - 4; m.vigil = {"day": day, "pos": m.toll[-1].pos, "name": m.toll[-1].name}
