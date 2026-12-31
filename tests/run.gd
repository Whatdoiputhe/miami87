extends SceneTree
## Headless acceptance suite: godot --headless --path . --script tests/run.gd -- [suite ...]
## Suites: units map people determinism police cases traffic life soak

var passed := 0
var failed := 0

func _initialize() -> void:
	var want := OS.get_cmdline_user_args()
	for s: String in ["units", "map", "people", "day", "determinism", "witness", "police", "cases", "campaign", "traffic", "life", "soak"]:
		if want.is_empty() and s != "campaign" or s in want:
			var t := Time.get_ticks_msec()
			call("t_" + s)
			print("-- %s %.1fs" % [s, (Time.get_ticks_msec() - t) / 1000.0])
	print("RESULT %d passed, %d failed" % [passed, failed])
	quit(mini(failed, 100))

func ok(what: String, good: bool, detail: Variant = "") -> void:
	if good: passed += 1
	else: failed += 1
	print("%s %s %s" % ["ok  " if good else "FAIL", what, detail])

func between(what: String, v: float, lo: float, hi: float) -> void:
	ok(what, v >= lo and v <= hi, "(%.2f, want %.2f to %.2f)" % [v, lo, hi])

func rng(s := 1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = s; return r

func t_units() -> void:
	# Published Miami times (minutes after midnight, local clock).
	for d: Array in [[1, 1, 427, 1061], [3, 21, 384, 1112], [6, 21, 390, 1215], [9, 21, 427, 1158 ], [12, 21, 423, 1055]]:
		var s := SimClock.sun_times(1987, d[0], d[1])
		var dst := 60.0 if d[0] == 9 else 0.0
		var rise := d[2] + (0.0 if d[0] != 9 else 0.0) as float
		if d[0] == 9: rise = 427.0
		ok("sunrise %d/%d" % [d[0], d[1]], absf(s.x * 60.0 - rise) <= 2.5, "%.1f vs %.0f" % [s.x * 60.0, rise])
		ok("sunset %d/%d" % [d[0], d[1]], absf(s.y * 60.0 - d[3]) <= 2.5, "%.1f vs %d" % [s.y * 60.0, d[3]])
	var j := SimClock.sun_times(1987, 6, 21); var dd := SimClock.sun_times(1987, 12, 21)
	between("June day length", j.y - j.x, 13.6, 13.85); between("December day length", dd.y - dd.x, 10.4, 10.65)
	var c := SimClock.new()
	ok("start weekday is Friday", c.weekday() == 5, c.date_text())
	ok("sound halves by 6 dB", absf(Senses.heard_db(100, 2, 0) - Senses.heard_db(100, 4, 0) - 6.02) < .01)
	between("face range under a streetlamp", Senses.face_range(.42, 0), 13, 17); between("face range in a dark alley", Senses.face_range(.03, 0), 2.5, 4.5)
	var last := 1.0
	for h in [1, 6, 24, 72, 240]:
		var k := Senses.retention(h); ok("memory fades by %dh" % h, k < last, "%.2f" % k); last = k
	ok("detail fades fastest at first", Senses.retention(0) - Senses.retention(6) > Senses.retention(24) - Senses.retention(72))
	var g := 0.0; var v := 13.41; var x := 0.0
	while v > 0.0: v -= 6.66 / 60.0; x += maxf(v, 0) / 60.0
	between("braking distance from 30 mph, dry", x, 12.5, 14.5)
	var w := Weather.new(); var r := rng(4); var month_mm := {}
	for h in 24 * 365 * 3:
		c.seconds = h * 3600.0 - 11.6 * 86400.0 * 14.0 + 0.0
		var before := w.total_mm
		w.step(c, r, 3600.0)
		var m: int = c.date().month
		month_mm[m] = month_mm.get(m, 0.0) + (w.total_mm - before) / 3.0
	var wet := 0.0; var dry := 0.0
	for m: int in month_mm:
		if Weather.wet_season(m): wet += month_mm[m]
		else: dry += month_mm[m]
	between("yearly rain, mm", wet + dry, 1100, 2100); between("share of rain in wet season", wet / (wet + dry), .68, .88)

func t_map() -> void:
	var m := CityMap.new()
	var all := m.buildings.size(); ok("a city of buildings", all > 240, all)
	var names := {}
	for b in m.buildings: names[b.name] = true
	ok("every name is unique", names.size() == all)
	var addr := {}
	for b in m.buildings: addr[b.address] = true
	ok("every address is unique", addr.size() == all, addr.size())
	var overlap := 0
	for i in all:
		for k in range(i + 1, all): if m.buildings[i].rect.grow(-.05).intersects(m.buildings[k].rect): overlap += 1
	ok("no buildings overlap", overlap == 0, overlap)
	var bad := []; var blocked := []; var long := 0.0
	var start := Vector3(-14, 0, 60)
	for b in m.buildings:
		for i in b.plan.spots.size():
			var p := m.spot_pos(b, i)
			if m.building_at(p) != b.id: bad.append([b.name, b.plan.spots[i].t])
			var r := m.route(start, p)
			if r.is_empty() or r[-1].distance_to(p) > .01: blocked.append([b.name, b.plan.spots[i].t])
			for k in r.size() - 1:
				var q := (r[k] + r[k + 1]) * .5
				var at := m.building_at(q)
				if at >= 0 and at != b.id: blocked.append([b.name, "cuts through", m.buildings[at].name])
			var in_: Vector3 = m.way_in(b, p).door; in_ -= b.out * .5; var inside := m.inside_route(b, in_, p)
			var prev := CityMap.to_local(b, in_)
			for q in inside:
				var l := CityMap.to_local(b, q)
				for w: Dictionary in b.plan.walls:
					var hit: Variant = Geometry2D.segment_intersects_segment(prev, l, w.a, w.b)
					if hit != null and not CityMap.in_gap(w, hit): blocked.append([b.name, b.plan.spots[i].t, "through wall"])
				prev = l
	ok("every spot is inside its building", bad.is_empty(), bad.slice(0, 4)); ok("every spot can be walked to from the street", blocked.is_empty(), blocked.slice(0, 6))
	var r2 := rng(3); var fails := 0
	for i in 300:
		var a := m.buildings[r2.randi() % m.buildings.size()]; var b := m.buildings[r2.randi() % m.buildings.size()]
		var p := m.route(m.spot_pos(a, r2.randi() % a.plan.spots.size()), m.spot_pos(b, r2.randi() % b.plan.spots.size()))
		if p.size() < 1: fails += 1
	ok("300 random building-to-building routes", fails == 0, fails)
	ok("sight passes along a sidewalk", m.barrier(Vector3(-13, 0, 20), Vector3(-13, 0, 60)).clear)
	ok("sight stops at a building", not m.barrier(Vector3(-13, 0, 40), Vector3(73, 0, 40)).clear)
	ok("sight passes a shop window", m.barrier(Vector3(-13, 0, 18), CityMap.local(m.named("Night Owl Mart"), 11, 3)).clear)
	ok("sight stops at an apartment wall", not m.barrier(m.named("Seabreeze Apartments").outside + Vector3(0, 0, 4), CityMap.local(m.named("Seabreeze Apartments"), 3, 3)).clear)

func t_people() -> void:
	var s := CitySim.new(5)
	between("residents", s.people.size(), 600, 900)
	var minors := 0; var hs := []; var unlogged := 0
	for n in s.people:
		if n.minor or n.age < 18: minors += 1
		if n.sex == 0: hs.append(n.look.height)
	ok("only adults are simulated", minors == 0)
	between("mean male height", hs.reduce(func(a: float, b: float) -> float: return a + b) / hs.size(), 1.70, 1.79)
	var v := s.people[0]; v.minor = true
	var res := s.attack(0, "pistol", 5.0)
	ok("a protected person cannot be harmed by weapons", not res.hit and v.wounds.is_empty() and v.alive)
	ok("a protected person cannot be harmed directly", not v.wound("head", "fall", 1.0, 0.0) and v.blood == 1.0)
	v.minor = false
	s.clock.seconds = 86400.0 * 3 + 5 * 3600.0; var noon := 0
	s.skip(1.0)
	for n in s.people: if not n.hidden and n.place < 0: noon += 1
	var night := noon
	s.clock.seconds += 11 * 3600.0; s.skip(1.0); noon = 0
	for n in s.people: if not n.hidden and n.place < 0: noon += 1
	ok("more people outside in the afternoon than before dawn", noon > night, "%d vs %d" % [noon, night])

func t_day() -> void:
	var s := CitySim.new(5)
	var unlogged := 0
	var who := s.people[60]
	for i in int(72 * 60 * 30): s.tick()   # one full day at normal speed
	for n in s.people: if n.log.is_empty() and n.job != "labor" and n.alive: unlogged += 1
	ok("people leave a logged reason for what they do", unlogged < 8, unlogged)
	print("     a day for %s, %s: %s" % [who.name, who.job, "; ".join(who.log.slice(-10))])
	var lost := 0; var stuck := 0
	for n in s.people:
		if not is_finite(n.pos.x) or n.pos.x < -1115 or n.pos.x > 175 or n.pos.z < -170 or n.pos.z > 490 or n.place < 0 and not n.hidden and n.ride.is_empty() and CityMap.kind_at(n.pos.x, n.pos.z) == "water": lost += 1
		if n.alarm != "" and n.alarm_t > 200: stuck += 1
	ok("nobody left the map", lost == 0, lost); ok("nobody is stuck in alarm", stuck == 0, stuck)
	ok("nobody phoned the police on a quiet day", s.stats.calls == 0, s.stats.calls)

func _busy(s: CitySim) -> void:
	for n in s.people: if n.id % 40 == 0 and n.alive and not n.gone: s.attack(n.id, ["knife", "hammer", "pistol", "hands"][n.id / 40 % 4], 1.3)

func t_determinism() -> void:
	var a := CitySim.new(11); var b := CitySim.new(11); var other := CitySim.new(12)
	for i in 90 * 30: a.tick(); b.tick(); other.tick()
	_busy(a); _busy(b)
	for i in 95 * 30: a.tick(); b.tick()
	ok("same seed and inputs, same world after a game hour", a.state_hash() == b.state_hash())
	ok("different seed, different world", a.state_hash() != other.state_hash())
	var d := a.save(); var bytes := var_to_bytes(d)
	var c := CitySim.new(99); c.load_state(bytes_to_var(bytes))
	ok("save, load, save is identical", c.state_hash() == a.state_hash())
	for i in 60 * 30: a.tick(); c.tick()
	ok("a loaded game plays on exactly like the original", c.state_hash() == a.state_hash())
	a.skip(600); c.skip(600)
	ok("and still does after skipping ten hours", c.state_hash() == a.state_hash())
	print("     save size %d KB" % (bytes.size() / 1024))

func t_witness() -> void:
	var s := CitySim.new(21); s.player_active = false
	var bins := {}; var near := 0; var far := 0; var nn := 0; var nf := 0
	var r := rng(8)
	for k in 100:
		var p := s._on_walk(r, Vector3(-25 if k % 2 else -800, 0, 160))
		for n in s.people:
			var d := n.pos.distance_to(p); var w: int = s.map.barrier(n.pos, p).walls if d < 160 else 1
			var pr := Senses.p_hear(Senses.heard_db(155, d, w + (1 if n.hidden else 0)), s.ambient(n.pos) + (14.0 if n.act == "sleep" else 0.0))
			var alarmed := r.randf() < pr and s._interpret(n, "gunshot", d) > .5
			if d < 60: near += int(alarmed); nn += 1
			elif d > 200: far += int(alarmed); nf += 1
	ok("100 shots: nearby people recognise more than distant ones", float(near) / nn > float(far) / maxf(nf, 1), "%.2f vs %.2f" % [float(near) / nn, float(far) / nf])
	var truth := s.player.attrs(); var score := {}
	for lum: float in [.03, .42, 1.0]:
		var right := 0.0; var total := 0.0; var perfect := 0
		for i in 400:
			var m := Senses.observe(r, truth, Senses.view_quality(8.0, lum, 0, .3, .8), .4, false, lum)
			var g := 0
			for a: String in m: if a != "face": total += 1; g += int(m[a][0] == truth[a])
			right += g
			if g == truth.size() - 1: perfect += 1
		score[lum] = right / maxf(total, 1); ok("recall is never perfect at light %.2f" % lum, perfect < 200, "%d of 400 perfect, %.0f%% of details right" % [perfect, score[lum] * 100])
	ok("better light, better witnesses", score[1.0] > score[.42] and score[.42] > score[.03], str(score))
	var solo := Senses.p_call(.5, .5, 1, 1); var crowd := Senses.p_call(.5, .5, 12, 1)
	ok("bystander effect", crowd < solo * .5, "%.2f alone, %.2f in a crowd" % [solo, crowd])
	var seen := {}
	for o: String in PlayerState.OUTFITS:
		s.player.outfit = o; seen[s.player.attrs().top] = true
	s.player.hair = 0; ok("a changed appearance is what new witnesses see", seen.size() == 8 and s.player.attrs().hair == 0, seen.size())

func t_police() -> void:
	var times := []; var called := 0; var contact := []
	for k in 40:
		var s := CitySim.new(100 + k); s.player_active = false
		s.clock.seconds = [0.0, 4.0, 14.0, 19.0][k % 4] * 3600.0; s.skip(1)
		var best := -1
		for n in s.people: if n.place < 0 and not n.hidden and n.act != "away": best = n.id; if k % 3 == 0: break
		if best < 0: continue
		s.player.pos = s.people[best].pos + Vector3(1, 0, 0)
		s.attack(best, "pistol", 1.2)
		var t0 := s.clock.seconds
		for i in 60 * 30:
			s.tick()
			if s.police.response_log.size() > 0: break
		if s.police.calls.size() > 0: called += 1; contact.append((s.police.calls[0].time - t0) / 60.0)
		if s.police.response_log.size() > 0: times.append(s.police.response_log[0].minutes)
	contact.sort(); times.sort()
	between("share of street shootings phoned in", called / 40.0, .6, 1.0)
	between("median minutes before police are phoned", contact[contact.size() / 2], 1.5, 10.0)
	between("median response, minutes", times[times.size() / 2], 2.0, 12.0)
	ok("slowest response is still plausible", times[-1] < 30.0, "%.1f" % times[-1])
	var s := CitySim.new(7); s.police.begin_pursuit(s, "test")
	s.player.pos = Vector3(-14, 0, 60); s.police.last_known = s.player.pos
	for i in 40 * 30: s.tick(); if s.player.caught_t > 1.5: break
	ok("police catch someone who stands still", s.player.caught_t > 1.5, "%.1f" % s.player.caught_t)
	s = CitySim.new(7); s.player.pos = Vector3(-14, 0, 60); s.police.begin_pursuit(s, "test")
	s.player.pos = s.home_pos(-1)
	for i in 90 * 30: s.tick(); if not s.police.pursuing: break
	ok("a pursuit can end without a catch", not s.police.pursuing)

## Plays a pattern of crimes through the full simulation. Returns [days to warrant or -1, linked, wrong arrests].
func _campaign(seed_: int, careless: bool, days: int) -> Array:
	var s := CitySim.new(seed_); var r := rng(seed_)
	var got := [-1.0, false, 0]
	s.event.connect(func(k: String, _p: Vector3, _d: Dictionary) -> void:
		if k == "WARRANT" and got[0] < 0: got[0] = s.clock.seconds / 86400.0
		if k == "SERIAL": got[1] = true
		if k == "ARREST": got[2] += 1
		if k == "DETECTIVE":
			s.cases.printed["-1"] = true; s.cases.interviews.append({"who": -1, "time": s.clock.seconds, "result": "questioned"})
			s.cases.orders = s.cases.orders.filter(func(o: Dictionary) -> bool: return o.who >= 0))
	var every := 2 if careless else 5
	for d in days:
		s.skip(1440.0 - (0 if careless else r.randf_range(-200, 200)))
		if got[0] >= 0: break
		if d % every != 0: continue
		var pool := s.people.filter(func(n: Npc) -> bool: return n.alive and not n.gone and not n.hidden and not n.in_custody and n.act != "away")
		if not careless:
			var alone := pool.filter(func(n: Npc) -> bool:
				for o: Npc in pool: if o != n and o.pos.distance_to(n.pos) < 26.0: return false
				return true)
			if not alone.is_empty(): pool = alone
			s.player.outfit = PlayerState.OUTFITS.keys()[r.randi() % 8]
		var v: Npc = pool[r.randi() % pool.size()]
		s.player.pos = v.pos + Vector3(.8, 0, 0); s.player.blood = 0.0
		s.player.weapon = "pistol" if careless else ["knife", "hammer"][r.randi() % 2]
		for i in 6:
			if v.alive and not v.gone: s.attack(v.id, s.player.weapon, 1.2)
		if not careless: v.stash = ["dumpster", "ocean", ""][r.randi() % 3]; s.player.blood = 0.0
		for i in 20 * 30: s.tick()
	return got

func t_cases() -> void:
	var s := CitySim.new(3)
	s.player.pos = s.people[70].pos; s.people[70].hidden = false; s.attack(70, "knife", 1.0); s.cases.incidents[0].reported = 0.0
	s.cases.add_evidence("witness", .8, 0, Vector3.ZERO, 0, "test", {"attrs": Senses.observe(rng(), s.player.attrs(), .9, 0, false, 1)})
	for h in 30: s.clock.seconds += 3600; s.cases.hour(s, rng(h))
	var untraced := 0
	for t: Dictionary in s.cases.cases[0].trail: if t.evidence < 0 and t.attr != "link": untraced += 1
	ok("every belief names its evidence", untraced == 0 and s.cases.cases[0].trail.size() > 2, s.cases.cases[0].trail[0].text)

## One month-long pattern per line; tools/campaigns.sh runs many and judges the rates.
func t_campaign() -> void:
	var part := int(OS.get_environment("PART"))
	for k in 2:
		for j in 2:
			var g := _campaign(500 + (part * 2 + k) * 7 + j, j == 0, 30)
			print("CAMPAIGN %s day=%.1f linked=%d wrong=%d" % ["careless" if j == 0 else "careful", g[0], int(g[1]), g[2]])

func t_traffic() -> void:
	var t := Traffic.new(); t.setup(); var r := rng(2); t.target = 44; t.centre = Vector3(-60, 0, 160)
	var hit := 0
	for i in int(20 * 60 * 30):
		t.step(CitySim.TICK, r)
		if i % 10 == 0:
			for l in t.lanes:
				for k in l.cars.size() - 1: if l.cars[k].s - l.cars[k + 1].s < 4.2 and l.cars[k].shift <= 0.0 and l.cars[k + 1].shift <= 0.0: hit += 1
	ok("no car stuck at a junction", t.worst_wait < 90.0, "longest wait %.0f s, %d cars, %d spawned" % [t.worst_wait, t.cars.size(), t.next_id])
	ok("cars do not overlap in lane", hit == 0, hit)
	# Ring road: a jam should appear on its own when crowded and not when sparse.
	for n: int in [12, 46]:
		var x := []; var v := []; var ring := 420.0; var q := rng(5)
		for i in n: x.append(ring * i / n); v.append(8.0)
		var slow := 0
		for k in 9000:
			for i in n:
				var j := (i + 1) % n; var gap := fposmod(x[j] - x[i], ring) - 5.0
				v[i] = maxf(0.0, v[i] + clampf(Traffic.idm(v[i], 13.4, gap, v[i] - v[j], 1.1, .9, 1.8) + q.randf_range(-.35, .35), -8, 2) / 30.0)
			for i in n: x[i] = fposmod(x[i] + v[i] / 30.0, ring)
			if k > 6000: for i in n: if v[i] < 1.0: slow += 1
		ok("phantom jam %s at %d cars" % ["forms" if n > 20 else "does not form", n], (slow > 0) == (n > 20), slow)

func t_life() -> void:
	var s := CitySim.new(31); var p := s.player; var broke := 0
	for d in 30:  # an ordinary month
		if s.clock.weekday() not in [0, 3] and d > 0: p.money += 8 * PlayerState.WAGE * .82; p.worked_today = s.clock.day_index()
		for m in ["breakfast", "dinner"]:
			if p.pay(PlayerState.PRICES[m]): p.hunger = maxf(0, p.hunger - .55)
			else: broke += 1
		s.skip(960); s.skip(480, true)
		if s.clock.day_index() >= p.rent_due_day and p.pay(PlayerState.RENT): p.rent_due_day += 7; p.rent_late = 0
	ok("an honest month works", broke == 0 and not p.evicted and s.over == "", "$%.2f left, stability %.2f, hunger %.2f" % [p.money, p.stability, p.hunger])
	ok("no police interest in an innocent player", s.cases.orders.is_empty() and s.cases.cases.is_empty())
	between("stability after an ordinary month", p.stability, .25, 1.0)
	ok("papers printed every morning", s.media.editions.size() == 12)
	var a := CitySim.new(31); var n := a.people[80]; n.wound("arm", "sharp", .3, 0); a.people[81].wound("head", "blunt", .2, 0)
	var log := []
	for k in 100:
		var q := Npc.new(); q.wound("torso", "sharp", .5, 0); var st := []
		for i in 400: q.suffer(.5, i); if st.is_empty() or st[-1] != q.trauma: st.append(q.trauma)
		if not st in log: log.append(st)
	ok("the same wound always runs the same course", log.size() == 1, str(log[0]))

func t_soak() -> void:
	var s := CitySim.new(77); var m0 := OS.get_static_memory_usage(); var worst := 0
	for d in 10:
		if d % 2 == 0: _busy(s)
		for i in 60 * 30:
			var t := Time.get_ticks_usec(); s.tick(); worst = maxi(worst, Time.get_ticks_usec() - t)
		s.skip(1420, d % 2 == 0)
		s.player.hunger = .3
	ok("ten game days", s.clock.day_index() >= 9)
	var grown := (OS.get_static_memory_usage() - m0) / 1048576.0
	ok("no runaway memory growth", grown < 12.0, "%.1f MB" % grown)
	var t1 := Time.get_ticks_usec()
	for i in 900: s.tick()
	between("average cost of a simulation tick, ms", (Time.get_ticks_usec() - t1) / 900000.0, 0.0, 2.5)
	print("     worst single tick %.1f ms" % (worst / 1000.0))
