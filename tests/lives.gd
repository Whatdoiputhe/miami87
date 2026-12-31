extends SceneTree
## Whole lives, years long, lived by four kinds of person:  -- kind first_seed runs days
##   careless  kills every few days, a pistol, wherever people are, keeps the weapon on them
##   careful   every six weeks or so, alone with them, changes clothes and method
##   patient   about twice a year, the same but slower
##   harmless  goes to work, sleeps, talks to people, and never touches anyone
## One line per life, and a complaint for anything that should not be possible.
const GAP := {"careless": 4, "careful": 45, "patient": 170, "harmless": 30}
var wrong := []
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var kind := a[0]; var t0 := Time.get_ticks_msec()
	for k in int(a[2]):
		if OS.has_environment("CAP") and Time.get_ticks_msec() - t0 > int(OS.get_environment("CAP")) * 1000: break
		live(kind, int(a[1]) + k, int(a[3]))
	quit()

func live(kind: String, seed_: int, most: int) -> void:
	wrong = []; var t0 := Time.get_ticks_msec()
	var s := CitySim.new(seed_); var r := RandomNumberGenerator.new(); r.seed = seed_ * 7 + 1
	var log := {"warrant": -1, "serial": -1, "found": 0, "arrest": 0, "asked": 0}; var end := ""
	s.event.connect(func(what: String, _p: Vector3, _d: Dictionary) -> void:
		var day := s.clock.day_index()
		if what == "WARRANT" and log.warrant < 0: log.warrant = day
		if what == "SERIAL" and log.serial < 0: log.serial = day
		if what == "ARREST": log.arrest += 1
		if what == "BODY_FOUND": log.found += 1
		if what == "DETECTIVE": log.asked += 1; s.cases.printed["-1"] = true; s.cases.soles.append(s.player.pair); s.cases.interviews.append({"who": -1, "time": s.clock.seconds, "result": "questioned"}); s.cases.orders = s.cases.orders.filter(func(o: Dictionary) -> bool: return o.who >= 0))
	var kills := 0; var gap: int = GAP[kind]; var checked := 0
	while s.clock.day_index() < most and log.warrant < 0 and s.over == "":
		for d in maxi(1, gap - 1 + r.randi_range(-gap / 4, gap / 4)):
			s.years.pass_day(s)
			if log.warrant >= 0: break
		if log.warrant >= 0: break
		s.years.land(s); s.skip(r.randf_range(0, 480)); check(s, "after skipping")
		if kind == "harmless": _day_out(s, r)
		else: _kill(s, r, kind)
		for i in 240: s.tick()
		s.skip(60)
		if s.clock.day_index() / 240 > checked: checked = s.clock.day_index() / 240; _saved(s)
	check(s, "at the end")
	kills = s.player.kills; end = "caught" if log.warrant >= 0 else s.over if s.over != "" else "free"
	print("LIFE %s seed %d %s day %d kills %d found %d linked %d arrests %d asked %d stage %s fear %.2f name %s people %d %ds%s" % [kind, seed_, end, s.clock.day_index(), kills, log.found, log.serial, log.arrest, log.asked, s.media.stage, s.media.fear, str(s.media.moniker).replace(" ", "_"), s.people.filter(func(n: Npc) -> bool: return n.alive and not n.gone).size(), (Time.get_ticks_msec() - t0) / 1000, "" if wrong.is_empty() else "  WRONG " + str(wrong.slice(0, 5))])

func _kill(s: CitySim, r: RandomNumberGenerator, kind: String) -> void:
	var pool := s.people.filter(func(n: Npc) -> bool: return n.alive and not n.gone and not n.hidden and not n.in_custody and n.act != "away")
	if kind != "careless":
		var alone := pool.filter(func(n: Npc) -> bool:
			for o: Npc in pool: if o != n and o.pos.distance_to(n.pos) < 26.0: return false
			return true)
		if alone: pool = alone
		s.player.outfit = PlayerState.OUTFITS.keys()[r.randi() % PlayerState.OUTFITS.size()]
	if pool.is_empty(): return
	var v: Npc = pool[r.randi() % pool.size()]; s.player.pos = v.pos + Vector3(.8, 0, 0); s.player.blood = 0.0
	s.player.weapon = "pistol" if kind == "careless" else ["knife", "hammer", "hands"][r.randi() % 3]
	s.player.gloves = kind != "careless" and r.randf() < .5
	if r.randf() < .3 and v.home >= 0:  # some of them came along of their own accord
		for i in 8: if s.lure.idle() and s.lure.may(s, v, "walk"): s.lure.ask(s, v.id, "walk")
		for i in 500: if not s.lure.idle(): s.tick()
		if v.alarm != "" or v.hidden: return
		s.player.pos = v.pos + Vector3(.8, 0, 0)
	for i in 9: if v.alive and not v.gone: s.attack(v.id, s.player.weapon, 1.2)
	if r.randf() < .3: s.trace("footprint", v.pos, v.incident, .4, {"owner": -1, "pair": s.player.pair})
	if kind != "careless":
		for i in 20: s.wipe(.05)
		if r.randf() < .3: s.player.pairs = ["work boots"] if s.player.pair != "work boots" else ["canvas sneakers"]; s.player.pair = s.player.pairs[0]
	if kind != "careless" and not v.alive: v.stash = ["dumpster", "ocean", ""][r.randi() % 3]
	s.player.blood = 0.0; s.player.weapon_out = false; s.player.pos = s.home_pos(-1); s.police.pursuing = false

## An ordinary day: be somewhere, near people, with nothing in your hands.
func _day_out(s: CitySim, r: RandomNumberGenerator) -> void:
	for i in 3:
		var n: Npc = s.people[r.randi() % s.people.size()]
		if n.alive and not n.gone and not n.hidden: s.player.pos = n.pos + Vector3(1.4, 0, 0)
		for k in 90: s.tick()
	s.player.pos = s.home_pos(-1)

func check(s: CitySim, when: String) -> void:
	var alive := 0
	for n: Npc in s.people:
		if not n.pos.is_finite() or is_nan(n.heading): wrong.append("%s nowhere %s" % [n.name, when])
		if n.alive and not n.gone: alive += 1
		if n.alive and not n.gone and n.home >= s.map.buildings.size(): wrong.append("%s lives nowhere" % n.name)
		if not n.alive and n.speed > 0.0 and n.alarm != "": wrong.append("dead %s walks %s" % [n.name, when])
	if alive < 150: wrong.append("only %d people %s" % [alive, when])
	if not is_finite(s.media.fear) or s.media.fear < 0.0 or s.media.fear > 1.001: wrong.append("fear %f" % s.media.fear)
	for c: Dictionary in s.cases.cases: for x: Array in c.get("suspects", []): if not is_finite(x[1]): wrong.append("suspicion is not a number")

func _saved(s: CitySim) -> void:
	var d := s.save(); var b := bytes_to_var(var_to_bytes(d)) as Dictionary; var t := CitySim.new(d.seed); t.load_state(b)
	if var_to_bytes(t.save()) != var_to_bytes(d): wrong.append("a saved game is not the same game, day %d" % s.clock.day_index())
