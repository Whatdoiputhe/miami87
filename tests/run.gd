extends SceneTree
## Headless acceptance suite: godot --headless --path . --script tests/run.gd -- [suite ...]
## Suites: units map people day determinism witness police cases fear manners shadow leavings goods theft motor campaign traffic life soak

var passed := 0
var failed := 0

func _initialize() -> void:
	var want := OS.get_cmdline_user_args()
	for s: String in ["units", "map", "people", "day", "determinism", "witness", "police", "cases", "brass", "towers", "fear", "manners", "scenes", "reports", "beside", "afoot", "shadow", "leavings", "goods", "theft", "pawned", "shoplift", "motor", "found_car", "carjack", "lure", "seat", "ways", "proof", "buses", "campaign", "traffic", "life", "soak"]:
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
		for k in range(i + 1, all): if m.stack(m.buildings[i]) != m.stack(m.buildings[k]) and m.buildings[i].rect.grow(-.05).intersects(m.buildings[k].rect): overlap += 1
	ok("no buildings overlap", overlap == 0, overlap)
	var bad := []; var blocked := []; var long := 0.0
	var start := Vector3(-14, 0, 60)
	for b in m.buildings:
		for i in b.plan.spots.size():
			var p := m.spot_pos(b, i)
			if m.building_at(p) != b.id: bad.append([b.name, b.plan.spots[i].t])
			var r := m.route(start, p)
			if r.is_empty() or r[-1].distance_to(p) > .01: blocked.append([b.name, b.plan.spots[i].t])
			var half := (m.way_in(b, p).outside + m.way_in(b, p).door) * .5 as Vector3; if m.building_at(half) < 0: var r3 := m.route(half, p); if not r3.is_empty() and r3[0].distance_to(p) > half.distance_to(p) + 16.0 or CityMap.leg(half, r3[0]) > half.distance_to(m.way_in(b, p).door) + 1.0: blocked.append([b.name, "goes back to the sidewalk"])
			for k in r.size() - 1:
				var q := (r[k] + r[k + 1]) * .5
				var at := m.building_at(q)
				if at >= 0 and m.stack(m.buildings[at]) != m.stack(b) and at != b.get("tower", -1): blocked.append([b.name, "cuts through", m.buildings[at].name])
			var in_: Vector3 = m.way_in(b, p).door; in_ -= b.out * .5; if b.has("tower"): in_ = m.lift(b)
			var inside := m.inside_route(b, in_, p)
			var prev := CityMap.to_local(b, in_)
			for q in inside:
				var l := CityMap.to_local(b, q)
				for w: Dictionary in b.plan.walls:
					var hit: Variant = Geometry2D.segment_intersects_segment(prev, l, w.a, w.b)
					if hit != null and not CityMap.in_gap(w, hit): blocked.append([b.name, b.plan.spots[i].t, "through wall"])
				prev = l
	ok("every spot is inside its building", bad.is_empty(), bad.slice(0, 4)); ok("every spot can be walked to from the street", blocked.is_empty(), blocked.slice(0, 6))
	var stray := []
	for p: Array in m.props: if CityMap.kind_at(p[1].x, p[1].z) in ["road", "water"] or m.building_at(p[1]) >= 0: stray.append(p)
	for l in m.lamps: var q := m.off_path(l, .5); if CityMap.kind_at(q.x, q.z) in ["road", "water"] or m.building_at(q) >= 0: stray.append(["lamp", q])
	for l: Dictionary in m.payphones: if CityMap.kind_at(l.pos.x, l.pos.z) in ["road", "water"]: stray.append(["phone", l.pos])
	ok("nothing stands in the road", stray.is_empty(), stray.slice(0, 6))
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
	between("residents", s.people.size(), 1400, 2400)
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
	for n in s.people: if n.log.is_empty() and n.job != "labor" and n.alive and n.taste != "visitor": unlogged += 1
	ok("people leave a logged reason for what they do", unlogged < 8, unlogged)
	print("     a day for %s, %s: %s" % [who.name, who.job, "; ".join(who.log.slice(-10))])
	var lost := 0; var stuck := 0
	for n in s.people:
		if n.act == "away" and n.hidden: continue  # out of town
		var at := CityMap.ground(n.pos)  # a floor of a tower counts as the sidewalk under it
		if CityMap.aloft(n.pos) and s.map.building_at(n.pos) < 0: lost += 1
		if not is_finite(at.x) or at.x < CityMap.WEST - 2.0 or at.x > 175 or at.z < CityMap.NORTH - 2.0 or at.z > CityMap.SOUTH + 2.0 or n.place < 0 and not n.hidden and n.ride.is_empty() and CityMap.kind_at(n.pos.x, n.pos.z) == "water": lost += 1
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
	var rang := {}
	for day in [4, 11]:
		rang[day] = 0
		for q in 6:
			var f := CitySim.new(300 + q); f.clock.seconds = 86400.0 * 3
			while f.clock.date().month != 7 or f.clock.date().day != day: f.clock.seconds += 86400.0
			f.clock.seconds += (21.3 - f.clock.hour()) * 3600.0; f.weather.rain = 0.0; f.skip(1.0)
			for k in 5:
				f.disturb("gunshot", Vector3(70 - k * 45, 0, 60 + k * 30), 152.0, -1, false, -1)
				for n in f.people: if n.alarm == "call": rang[day] += 1; n.alarm = ""
	ok("a shot on the Fourth of July is one more bang", rang[4] * 3 < rang[11], str(rang))

func t_police() -> void:
	var times := []; var called := 0; var contact := []; var runs := 14
	for k in runs:
		var s := CitySim.new(100 + k); s.player_active = false
		s.clock.seconds = [0.0, 4.0, 14.0, 19.0][k % 4] * 3600.0; s.skip(1)
		var best := -1
		for n in s.people: if n.place < 0 and not n.hidden and n.act != "away": best = n.id; if k % 3 == 0: break
		if best < 0: continue
		s.player.pos = s.people[best].pos + Vector3(1, 0, 0); s._reach()
		s.attack(best, "pistol", 1.2)
		for i in 240 * 30:
			s.tick()
			if s.police.response_log.size() > 0 or i > 100 * 30 and s.police.calls.is_empty(): break
		if s.police.calls.size() > 0: called += 1; contact.append((s.police.calls[0].time - s.cases.incidents[0].time) / CitySim.SCALE)
		if s.police.response_log.size() > 0: times.append(s.police.response_log[0].minutes)
	contact.sort(); times.sort()
	between("share of street shootings phoned in", called / float(runs), .55, 1.0)
	between("median seconds before police are phoned", contact[contact.size() / 2], 8.0, 90.0)
	between("median response, real minutes", times[times.size() / 2], .8, 4.0)
	ok("slowest response is still plausible", times[-1] < 6.0, "%.1f" % times[-1])
	var s := CitySim.new(7); s.player.pos = Vector3(-14, 0, 60); s.police.begin_pursuit(s, "test")
	for i in 110 * 30: s.tick(); if s.player.caught_t > 1.5: break  # wherever the nearest car was
	ok("police catch someone who stands still", s.player.caught_t > 1.5, "%.1f" % s.player.caught_t)
	s = CitySim.new(7); s.player.pos = Vector3(-14, 0, 60); s.police.begin_pursuit(s, "test")
	var alley: Dictionary = s.map.buildings.filter(func(b: Dictionary) -> bool: return not b.has("tower") and b.outside.distance_to(s.player.pos) > 120.0 and b.outside.distance_to(s.player.pos) < 180.0)[0]
	s.player.pos = CityMap.local(alley, alley.width * .5, alley.depth + CityMap.LANE + (0.0 if alley.get("lane", false) else -1.0))  # over a street and round the back, before anybody has turned the corner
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
## Taken off one detective and given to another: what was believed loosens, what was found stays, and he hears about it.
## The flats above the lobbies: people come and go by the elevator, and what happens up there is the city's business too.
func t_towers() -> void:
	var s := CitySim.new(11); s.player_active = false; var ups := s.map.buildings.filter(func(b: Dictionary) -> bool: return b.has("tower")); var ids := {}
	for b: Dictionary in ups: ids[b.id] = 0
	for n in s.people: if ids.has(n.home): ids[n.home] += 1
	ok("twelve floors, somebody on each", ups.size() == 12 and ids.values().min() >= 2, str(ids.values()))
	var rode := {}; var lost := 0; var stuck := 0; var last := {}
	for part in 6:  # stand on one floor for a while and count who crosses
		var b: Dictionary = ups[part]; s.player.pos = s.map.lift(b); s.clock.seconds = 86400.0 * (1 + part) + [5.0, 6.0, 9.6, 14.5, 16.0, 20.5][part] * 3600.0; s.skip(100)
		for i in 130 * 30:
			s.tick()
			if i % 10: continue
			for n in s.people:
				if n.home != b.id or n.hidden or n.gone: continue
				var up := CityMap.aloft(n.pos); if last.has(n.id) and last[n.id] != up: rode[n.id] = true
				last[n.id] = up; if n.pos.x > 200.0 and s.map.building_at(n.pos) < 0: lost += 1
	ok("residents ride the elevator", rode.size() >= 3, rode.size()); ok("nobody is left between floors", lost == 0, lost)
	var came := 0; var up_there := 0; var told := 0; var taken := 0; var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 20; var found := 0; var tried := 0
	for k in runs:
		var t := CitySim.new(300 + k); var b: Dictionary = t.map.buildings.filter(func(q: Dictionary) -> bool: return q.has("tower"))[k % 10]; t.player.pos = t.map.lift(b); t.clock.seconds = 86400.0 + (19.0 + k % 4) * 3600.0; t.skip(5); t.player_active = false
		var home := t.people.filter(func(n: Npc) -> bool: return n.home == b.id and n.place == b.id and n.alive and not n.hidden); if home.size() < 2: continue
		tried += 1; var v: Npc = home[0]; t.player.pos = v.pos + Vector3(.8, 0, 0); for i in 6: if v.alive and not v.down(): t.attack(v.id, "pistol", 1.2)
		t.player.pos = t.map.lift(b)
		var seen := false
		var here := -1
		for i in 210 * 30:  # and anybody who got there has a minute to ride up
			t.tick(); for u: Dictionary in t.police.units: if u.state == "scene" and u.cops.any(func(q: Dictionary) -> bool: return CityMap.aloft(q.pos)): seen = true
			if here < 0 and not t.police.response_log.is_empty(): here = i
			if seen or (here < 0 and i > 150 * 30) or (here >= 0 and i > here + 60 * 30): break
		if not t.police.calls.is_empty(): told += 1
		if not t.police.response_log.is_empty(): came += 1
		if seen: up_there += 1
		t.skip(60 * 30); if v.gone: found += 1
	ok("a shot upstairs is phoned in, somebody rides up", told > tried * .45 and up_there >= came - 1 and came > tried * .35, "%d tried, %d calls, %d arrivals, %d upstairs" % [tried, told, came, up_there]); ok("and nobody they reached is left lying there", found >= up_there, "%d of %d" % [found, up_there])
	var c := CitySim.new(12); var b2: Dictionary = c.map.buildings.filter(func(q: Dictionary) -> bool: return q.has("tower"))[0]; c.player.pos = CityMap.ground(c.map.lift(b2)); c.police.units[0].pos = Police.snap_road(c.player.pos); c.traffic.leave(0); c.tick(); c.police.begin_pursuit(c, "test"); c.player.pos = CityMap.local(b2, b2.plan.door, 14.0)
	c.police.last_known = c.player.pos; for i in 90 * 30: c.tick(); c.police.lost_t = 0.0; if c.player.caught_t > 1.5: break
	ok("the elevator is not a way out", c.player.caught_t > 1.5, "%.1f" % c.player.caught_t)

func t_brass() -> void:
	var days := []; var knocks := 0; var saved := 0; var lost := 0
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 6; var base := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 0
	for k in range(base, base + runs):
		var s := CitySim.new(900 + k); var heard := [0]; s.event.connect(func(kind: String, _p: Vector3, _d: Dictionary) -> void: if kind == "FAREWELL": heard[0] += 1)
		var v: Npc = s.people[40 + k]; s.cases.open_incident("homicide", s.clock.seconds, v.pos, -1, v.id, "knife"); s.cases.incidents[0].reported = s.clock.seconds; s.cases.assign_case(0, s); s.cases._lean(s.cases.cases[0], 12, 2.0); s.cases.cleared["-1"] = true
		s.cases.add_evidence("print", .4, s.clock.seconds, v.pos, 0, "a door", {"who": -1}); s.cases.interviews.append({"who": -1, "time": 0.0, "result": "answered"})
		s.media.stage = 2; s.media.killings = 5; s.cases.mistaken = k % 3
		for d in 1100:
			s.media.stage = maxi(s.media.stage, 2); s.years.pass_day(s)
			if s.cases.bicycles >= 0 and s.clock.day_index() > s.cases.bicycles + 30: break
		if s.cases.bicycles < 0: continue
		days.append(s.cases.bicycles); knocks += heard[0]
		if not (s.cases.detective.full == "Walter Kinney" and s.cases.evidence.any(func(e: Dictionary) -> bool: return e.source == "a door")): lost += 1
		var t := CitySim.new(1); t.load_state(s.save()); saved += int(t.cases.detective == s.cases.detective and t.cases.bicycles == s.cases.bicycles)
	days.sort(); print("   handed over in %d of %d, days %s, farewells %d" % [days.size(), runs, days, knocks])
	ok("a new man, nothing lost from the file, one farewell, all of it saved", days.size() >= runs * .7 and lost == 0 and knocks == days.size() and saved == days.size(), [days.size(), lost, knocks, saved])

func t_campaign() -> void:
	var part := int(OS.get_environment("PART"))
	for k in 2:
		for j in 2:
			var g := _campaign(500 + (part * 2 + k) * 7 + j, j == 0, 30)
			print("CAMPAIGN %s day=%.1f linked=%d wrong=%d" % ["careless" if j == 0 else "careful", g[0], int(g[1]), g[2]])

## Two cars overlapping on the ground, by a hand's width or more.
static func touch(a: Dictionary, b: Dictionary) -> bool:
	if a.pos.distance_squared_to(b.pos) > (a.len + b.len) * (a.len + b.len) * .3: return false
	for q: Array in [[a, b], [b, a]]:
		for ax in 2:
			var h: float = q[0].heading; var u := Vector3(-sin(h), 0, -cos(h)) if ax == 0 else Vector3(cos(h), 0, -sin(h)); var reach := 0.0
			for o: Dictionary in q: var f := Vector3(-sin(o.heading), 0, -cos(o.heading)); var s := Vector3(-f.z, 0, f.x); reach += absf(f.dot(u)) * o.len * .5 + absf(s.dot(u)) * .9
			if absf((a.pos - b.pos).dot(u)) > reach - .12: return false
	return true

static func _before(past: Array, a: int, b: int) -> void:  # the seven seconds before two cars met
	for row: Array in past: print("        ", row.filter(func(e: Array) -> bool: return e[0] in [a, b]))

## Officers at work, watched all the way through: nobody walks sideways, no car goes through another, and it ends.
func t_scenes() -> void:
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 4; var base := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 40
	var sums := {"touch": 0, "crab": 0, "steps": 0, "jump": 0, "flip": 0, "came": 0, "tape": 0, "asked": 0, "taken": 0, "home": 0, "quick": 1e9, "wait": 0.0}; var notes := []
	var trace := OS.has_environment("TRACE"); var past := []
	for k in runs:
		if OS.has_environment("ONLY") and k != int(OS.get_environment("ONLY")): continue
		var s := CitySim.new(base + k); s.player_active = false; s.clock.seconds = 86400.0 + [21.0, 14.0, 2.0, 18.0][(base + k) % 4] * 3600.0; s.skip(2.0)
		var goal := Vector3(-20 if k % 2 else -800, 0, 100 + k * 30); var v: Npc = null
		for n in s.people: if n.place < 0 and not n.hidden and not n.far and n.act != "away" and (v == null or n.pos.distance_to(goal) < v.pos.distance_to(goal)): v = n
		s.player.pos = v.pos + Vector3(1, 0, 0); s._reach(); for i in 6: if v.alive: s.attack(v.id, "pistol", 1.2)
		s.player.pos += Vector3(0, 0, 60); s.player.blood = 0.0; if s.police.calls.is_empty(): s.police.call_in(s, "shooting", v.pos, v.incident, {}, "test")
		var was := {}; var cars := {}; var hits := {}; var taped := 0; var done := false
		for i in 30 * 540:
			s.tick()
			for u: Dictionary in s.police.units:
				for q: Dictionary in u.cops:
					var id := "%d/%d" % [u.id, q.i]
					if was.has(id):
						var d: Vector3 = q.pos - was[id]; d.y = 0.0; if d.length() > 1.0 and not CityMap.aloft(q.pos): sums.jump += 1
						elif d.length() > .02: sums.steps += 1; sums.crab += int(d.normalized().dot(Vector3(-sin(q.heading), 0, -cos(q.heading))) < .6)
					was[id] = q.pos
				if u.cops.is_empty(): was.erase("%d/0" % u.id); was.erase("%d/1" % u.id)
			for a: Dictionary in s.traffic.cars:
				if cars.has(a.id): sums.flip += int(absf(angle_difference(cars[a.id][1], a.heading)) > .4); if a.pos.distance_to(cars[a.id][0]) > 1.4: sums.jump += 1; if notes.size() < 6: notes.append("%s %s jumped %.1f at %.0f lane %d s %.1f lat %.1f from %s" % [a.type, a.get("key", -1), a.pos.distance_to(cars[a.id][0]), i / 30.0, a.lane, a.s, a.lat, cars[a.id][2]])
				cars[a.id] = [a.pos, a.heading, [a.lane, a.link, snappedf(a.s, .1), snappedf(a.lat, .1), a.shift, a.has("turn")]]
				if a.wait > 60.0 and fmod(a.wait, 40.0) < .034: _why(s, a)
			if trace and i % 15 == 0: past.append(s.traffic.cars.map(func(o: Dictionary) -> Array: return [o.id, o.lane, o.link, snappedf(o.s, .1), snappedf(o.v, .1), snappedf(o.lat, .1), snappedf(o.lat_to, .1), o.get("still", false), o.get("by", "")])); past = past.slice(-14)
			if i % 10 == 0:
				var cs: Array = s.traffic.cars
				for x in cs.size(): for y in range(x + 1, cs.size()): if touch(cs[x], cs[y]) and not hits.has([cs[x].id, cs[y].id]): hits[[cs[x].id, cs[y].id]] = true; _before(past, cs[x].id, cs[y].id); if notes.size() < 6: notes.append("t %.0f" % (i / 30.0)); for o: Dictionary in [cs[x], cs[y]]: notes.append("%s %s lane %d link %d s %.1f v %.1f h %.2f lat %.1f>%.1f %s" % [o.type, o.get("key", -1), o.lane, o.link, o.s, o.v, o.heading, o.lat, o.lat_to, "parked" if o.get("still", false) else "hot" if o.get("hot", false) else ""])
			for sc: Dictionary in s.police.scenes.values(): taped = maxi(taped, sc.up)
			if v.gone and s.police.ambulance.state in ["idle", "leaving"] and not s.police.units.any(func(u: Dictionary) -> bool: return u.state in ["scene", "back", "enroute"]): done = true; break
		if not done: print("      not home: ", s.police.units.filter(func(u: Dictionary) -> bool: return u.state != "patrol").map(func(u: Dictionary) -> String: return "%d %s %s" % [u.id, u.state, u.cops.map(func(q: Dictionary) -> String: return "%s %d steps, %.0f m off, wait %.1f at %s to %s" % [q.job, q.trail.size(), q.pos.distance_to(u.pos), q.wait, q.pos, q.trail[0] if q.trail else null])]), " ", s.police.ambulance, " gone ", v.gone, " ", s.police.scenes)
		sums.touch += hits.size(); sums.came += int(not s.police.response_log.is_empty()); sums.tape += int(taped >= 4); sums.asked += s.police.stats.asked; sums.taken += int(v.gone); sums.home += int(done); sums.wait = maxf(sums.wait, s.traffic.worst_wait)
		if not s.police.response_log.is_empty(): sums.quick = minf(sums.quick, s.police.response_log[0].minutes)
	print("    ", sums, " ", notes)
	ok("somebody comes", sums.came == runs, sums.came); ok("never in under half a minute", sums.quick > .5, sums.quick); ok("officers face the way they walk", sums.crab < sums.steps * .01, "%d of %d" % [sums.crab, sums.steps]); ok("nobody jumps", sums.jump == 0, sums.jump); ok("no car flips round", sums.flip == 0, sums.flip)
	ok("no car goes through another", sums.touch <= runs / 4, sums.touch); ok("tape goes up", sums.tape >= runs * .6, sums.tape); ok("people are asked", sums.asked >= runs * 2, sums.asked); ok("the body is taken away", sums.taken == runs, sums.taken); ok("and everybody goes home", sums.home >= runs * .75, sums.home); ok("traffic gets by", sums.wait < 130.0, sums.wait)

func _why(s: CitySim, a: Dictionary) -> void:
	var t := s.traffic; var l: Dictionary = t.lanes[a.lane]
	print("      %.0f s: %s %s waits %.0f (%s), lane %d link %d%s s %.1f/%.1f lat %.1f>%.1f may %s light %s; ahead %s; next %s; stuck %s" % [s.ticks / 30.0, a.type, a.get("key", -1), a.wait, a.get("by", ""), a.lane, a.link, t.links[a.link].kind if a.link >= 0 else "", a.s, l.len, a.lat, a.lat_to, t.may_enter(a) if a.link < 0 and a.choice >= 0 else null, t.green(l.node, l.axis) if l.node >= 0 else null,
		l.cars.filter(func(o: Dictionary) -> bool: return o.s > a.s).map(func(o: Dictionary) -> String: return "%s %s at %.0f lat %.1f %s%s" % [o.type, o.get("key", -1), o.s, o.lat, "parked" if o.get("still", false) else "", "" if not o.has("key") else " gap %.1f by %s boxed %s to %.1f" % [o.get("gap", 0.0), o.get("by", ""), o.get("boxed"), o.lat_to] + " hot %s goal %s plan %s halt %s merge %s uturn %s turn %s wait %.0f v %.1f choice %d state %s" % [o.get("hot"), o.has("goal"), o.get("plan"), o.get("halt"), o.get("merge"), o.get("uturn"), o.has("turn"), o.wait, o.v, o.choice, s.police.units[o.key].state if o.key < 11 else ""]]), (t.lanes[t.links[a.choice].to].cars.slice(-1).map(func(o: Dictionary) -> String: return "%s at %.0f" % [o.type, o.s])) if a.choice >= 0 else [], l.stuck], " | coming ", l.opp.map(func(j: int) -> Array: return t.lanes[j].cars.map(func(o: Dictionary) -> String: return "%s %s at %.0f lat %.1f>%.1f v %.1f%s" % [o.type, o.get("key", -1), l.len - o.s, o.lat, o.lat_to, o.v, " parked" if o.get("still", false) else ""])), " half %.1f room %.1f gap %.1f round %s retreat %s calm %s boxed %s back %s" % [l.half, l.room, a.get("gap", 0.0), a.get("round"), a.get("retreat"), a.get("calm", 0.0) - t.time, a.get("boxed"), t.time - a.get("back", 0.0)])

## What gets reported. Nobody saw it: a struggle is nothing, a scream is sometimes something, a shot usually is.
func t_reports() -> void:
	var r := rng(5); var out := {}
	for q in 6:
		var s := CitySim.new(700 + q); s.player_active = false; s.clock.seconds = 86400.0; s.skip(60.0 * [16.0, 18.5, 21.0, 11.0][q % 4])
		var back := s.map.buildings.filter(func(b: Dictionary) -> bool: return b.get("lane", false) and not b.has("on") and not b.has("tower"))
		for kind: String in ["struggle", "scream", "gunshot"]:
			for go in 14:
				var b: Dictionary = back[r.randi() % back.size()]; var p := CityMap.local(b, b.width * .5, b.depth + CityMap.LANE * .5); s.player.pos = p; s._reach()
				for n in s.people: n.alarm = ""; n.called = false
				var inc := s.cases.open_incident("assault", s.clock.seconds, p, 0, -1, "knife"); var saw: int = s.stats.witnessed
				s.disturb(kind, p, {"struggle": 80.0, "scream": 105.0, "gunshot": 155.0}[kind], inc, false, -1)
				if s.stats.witnessed > saw: continue
				if not out.has(kind): out[kind] = [0, 0]
				out[kind][0] += 1; out[kind][1] += int(s.people.any(func(n: Npc) -> bool: return n.alarm in ["call", "get_help"]))
				if kind == "scream" and s.people.any(func(n: Npc) -> bool: return n.called and n.memories.any(func(m: Dictionary) -> bool: return m.incident == inc and not m.kind.begins_with("heard"))): out.told = true
	print("    unseen, and phoned in: ", out); var f := func(k: String) -> float: return float(out[k][1]) / out[k][0]
	ok("a struggle nobody saw is nobody's business", f.call("struggle") < .1, out.struggle); between("one scream", f.call("scream"), .12, .55); between("one shot", f.call("gunshot"), .55, .97); ok("nobody describes what they only heard", not out.has("told"))
	var s := CitySim.new(9); s.player_active = false; s.clock.seconds = 86400.0 * 1.9; s.skip(5.0); s.player.pos = Vector3(-20, 0, 100); s._reach(); var gone := [false]; s.event.connect(func(k: String, _p: Vector3, _d: Dictionary) -> void: if k == "UNFOUNDED": gone[0] = true)
	s.police.call_in(s, "noise", s.map.off_path(Vector3(-46, 0, 130)), -1, {}, "test", true); var hot := false
	for i in 30 * 480: s.tick(); hot = hot or s.traffic.cars.any(func(c: Dictionary) -> bool: return c.get("hot", false)); if gone[0]: break
	ok("a noise: one car, no siren, a look round, and away", gone[0] and not hot and s.police.stats.found == 0, [gone[0], hot]); ok("and it took its time", s.police.response_log[0].minutes > 1.2, s.police.response_log[0].minutes)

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
	ok("every lane leads somewhere", t.lanes.all(func(l: Dictionary) -> bool: return not l.next.is_empty()))
	var where := {}; var long := 0.0
	for c: Vector3 in [Vector3(-20, 0, -60), Vector3(-300, 0, 400), Vector3(-700, 0, -190), Vector3(-1150, 0, 190), Vector3(-1040, 0, 500)]:  # the edges of the map
		var e := Traffic.new(); e.setup(); e.target = 34; e.centre = c
		for i in 5 * 60 * 30:
			e.step(CitySim.TICK, r)
			if i % 15 == 0:
				for x in e.cars.size(): for y in x: if touch(e.cars[x], e.cars[y]): where[Vector3i(e.cars[x].pos)] = [e.cars[x].lane, e.cars[x].link, e.cars[y].lane, e.cars[y].link]
		long = maxf(long, e.worst_wait)
	ok("no two cars in one place at the edges", where.is_empty(), [where.size(), where.keys().slice(0, 6), where.values().slice(0, 6)]); ok("nobody stuck at the edges", long < 90.0, long)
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
	var s := CitySim.new(77); var m0 := OS.get_static_memory_usage(); var worst := 0; var half := 0
	for d in 10:
		if d % 2 == 0: _busy(s)
		for i in 60 * 30:
			var t := Time.get_ticks_usec(); s.tick(); worst = maxi(worst, Time.get_ticks_usec() - t)
		s.skip(1420, d % 2 == 0)
		s.player.hunger = .3; if d == 4: half = OS.get_static_memory_usage()
	ok("ten game days", s.clock.day_index() >= 9)
	var grown := (OS.get_static_memory_usage() - m0) / 1048576.0; var late := (OS.get_static_memory_usage() - half) / 1048576.0
	ok("what the city remembers levels off", late < 9.0 and grown < 45.0, "%.1f MB, %.1f of it in the second half" % [grown, late])  # everybody keeps fourteen things
	var t1 := Time.get_ticks_usec()
	for i in 900: s.tick()
	between("average cost of a simulation tick, ms", (Time.get_ticks_usec() - t1) / 900000.0, 0.0, 2.5)
	print("     worst single tick %.1f ms" % (worst / 1000.0))

## What fear does to the streets: pairs, glances, candles, road blocks, shutters.
func t_fear() -> void:
	var n := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 3; var s0 := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 87
	var out := {}
	for st: int in [0, 1, 2, 3]:
		var o := {"pairs": 0, "outside": 0, "solo": 0, "vigil": 0, "posts": 0, "stopped": 0, "crime": 0, "open": 0}; out[st] = o
		for k in n:
			var sim := CitySim.new(s0 + k * 17); sim.player_active = false; sim.clock.seconds = 86400.0 * 5 - (19.6667 - 5.5) * 3600.0 + 86400.0; sim.media.last_kill = -99
			Mood.frighten(sim, st); sim.last_media_day = sim.clock.day_index()
			var seen := {}; sim.event.connect(func(kind: String, _p: Vector3, _d: Dictionary) -> void: seen[kind] = seen.get(kind, 0) + 1)
			sim.skip(13.0 * 60.0)
			var peak := 0; var post := false
			for q in 34:
				sim.skip(15.0); for x in sim.people: x.far = false
				var here := 0; for x in sim.people: here += int(x.act == "vigil" and x.speed < .1 and x.pos.distance_to(sim.unease.gathering.get("pos", Vector3.INF)) < 6.0)
				peak = maxi(peak, here); if sim.unease.post.get("unit", -1) >= 0: post = true
				if q == 14:
					for tick in 30 * 50: sim.step(1.0 / 30.0)
					for x in sim.people: if x.alive and not x.gone and x.place < 0 and not x.hidden and x.act not in ["alley"] and x.job != "homeless" and x.ride.is_empty(): o.outside += 1; o.solo += int(Unease.new().alone(sim, x)); o[x.act] = o.get(x.act, 0) + 1
					for b in sim.map.buildings: if b.kind != "apts": o.open += int(sim.is_open(b))
			o.vigil += peak; o.posts += int(post); o.pairs += sim.unease.pairs; o.crime += sim.cases.incidents.size()
		print("   stage %d over %d nights: %s" % [st, n, o])
	ok("fewer people are out at half past ten when the city is afraid", out[3].outside < out[0].outside * .8, "%d against %d" % [out[3].outside, out[0].outside])
	ok("they go in pairs", float(out[3].outside - out[3].solo) / out[3].outside > float(out[0].outside - out[0].solo) / out[0].outside * 1.5, "%d of %d against %d of %d" % [out[3].outside - out[3].solo, out[3].outside, out[0].outside - out[0].solo, out[0].outside])
	ok("shops shut early", out[3].open < out[0].open, "%d against %d" % [out[3].open, out[0].open])
	ok("people come to the vigil", out[1].vigil >= n * 3 and out[2].vigil >= n * 3, [out[1].vigil, out[2].vigil])
	ok("road blocks only once police say it is one man", out[0].posts + out[1].posts == 0 and out[2].posts + out[3].posts > 0, [out[2].posts, out[3].posts])
	ok("fear alone kills nobody", out[3].crime == 0, out[3].crime)
	# Following somebody home.
	var tally := {}
	for st: int in [0, 3]:
		var got := {"look": 0, "cross": 0, "hurry": 0, "calls": 0, "runs": 0, "after": 0.0}; tally[st] = got
		for k in n * 8:
			var sim := CitySim.new(s0 + k); sim.clock.seconds = 86400.0 * 3 + 2.6 * 3600.0; Mood.frighten(sim, st); sim.unease.day(sim); sim.player_active = true
			var who: Npc = sim.people.filter(func(x: Npc) -> bool: return x.alive and not x.gone and x.unit >= 0 and x.home != sim.player.home)[k * 5 % 60]
			var from: Vector3 = Vector3(73.6, 0, 60.0); sim._release(who); who.place = -1; who.spot = -1; who.hidden = false; who.act = "stroll"; who.pos = from; who.until = 1e12; who.path = PackedVector3Array([Vector3(73.6, 0, 200.0)]); who.path_i = 0; who.speed = 1.35
			sim.player.pos = from - Vector3(0, 0, 9.0); sim.player.heading = PI; sim.player.speed = 1.4; var calls := sim.police.calls.size() if "calls" in sim.police else 0; var ev := {}
			sim.event.connect(func(kind: String, _p: Vector3, d: Dictionary) -> void: if kind == "NOTICED" and d.who == who.id: if not ev.has(d.k): ev[d.k] = sim.ticks)
			var t0 := sim.ticks
			for q in 30 * 45:
				sim.step(1.0 / 30.0); var d := who.pos - sim.player.pos; d.y = 0.0
				if d.length() > 8.0: sim.player.pos += d.normalized() * minf(2.6, d.length() - 7.0) / 30.0
				sim.player.speed = 1.4
			got.after += ((ev[2] - t0) / 30.0 if ev.has(2) else 45.0) / (n * 8); got.runs += 1; got.look += int(ev.has(0)); got.cross += int(ev.has(1)); got.hurry += int(ev.has(2)); got.calls += int(who.has_meta("report") or who.called)
	print("   followed for 45 s: calm %s  afraid %s" % [tally[0], tally[3]])
	ok("somebody followed at night looks back", tally[3].look > tally[3].runs * .8, tally[3].look)
	ok("and does it far sooner when the city is afraid", tally[3].after < tally[0].after * .7, [tally[3].after, tally[0].after])
	# Doors, dogs and guns.
	var sim2 := CitySim.new(s0); var dogs := [0, 0]; var guns := [0, 0]
	for st: int in [0, 1]:
		if st: Mood.frighten(sim2, 3)
		for b in sim2.map.buildings: for d: Dictionary in b.doors: dogs[st] += int(d.unit >= 0 and sim2.unease.has_dog(sim2, b.id, d.unit))
		for x in sim2.people: guns[st] += int(sim2.unease.armed(sim2, x))
	ok("more dogs and more guns behind the doors", dogs[1] > dogs[0] and guns[1] > guns[0] * 1.5, "%s dogs, %s guns" % [dogs, guns])
	var back := CitySim.new(s0); back.load_state(sim2.save()); ok("the whole mood survives a save", back.unease.gathering == sim2.unease.gathering and back.media.moniker == sim2.media.moniker)

## People stop to talk, nod, stare at a body, and every one of them moves on again.
func t_manners() -> void:
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 6; var seed0 := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 40
	var talks := 0; var nods := 0; var left := 0; var gazed := 0; var stuck := 0; var over := 0; var road := 0; var argued := 0; var asked := 0
	for r in runs:
		var s := CitySim.new(seed0 + r); s.skip([330.0, 760.0, 1330.0, 60.0][r % 4]); s.player.pos = [Vector3(-60, 0, 150), Vector3(-150, 0, 60), Vector3(-1000, 0, 80), Vector3(-60, 0, -120)][r / 4 % 4]
		var seen := {}
		for k in 30 * 240:
			s.step(1.0 / 30.0); if k % 30 == 0: for c: Dictionary in s.manners.chats: seen["%d-%d-%d" % [c.a, c.b, int(c.t)]] = c; if c.kind == "argue": argued += 1
			if k % 150 == 0: for c: Dictionary in s.manners.chats: if CityMap.kind_at(s.people[c.a].pos.x, s.people[c.a].pos.z) == "road" and s.clock.seconds - c.t > 40.0: road += 1
		talks += seen.size(); nods += s.manners.nods; for c: Dictionary in s.manners.chats: if s.clock.seconds > c.until + 60.0: left += 1
		# somebody is lying on the pavement
		var v: Npc = null
		for n in s.people: if not n.far and n.place < 0 and n.alive and n.alarm == "" and n.path_i < n.path.size() and CityMap.kind_at(n.pos.x, n.pos.z) != "road": v = n; break
		if v == null: continue
		asked += 1; v.wounds.append({"region": "head", "type": "blunt", "severity": 1.0, "time": s.clock.seconds}); v.alive = false; v.trauma = "dead"; s._died(v); s.player.pos = v.pos + Vector3(14, 0, 14); var crowd := {}; var most := 0
		for k in 30 * 150:
			s.step(1.0 / 30.0); if k % 30: continue
			var now_ := 0
			for n in s.people: if n.has_meta("gawk") and n.alive and not n.far and s.clock.seconds < n.get_meta("gawk")[0]: crowd[n.id] = true; now_ += 1
			most = maxi(most, now_)
		gazed += crowd.size(); over += int(most > 12)
		s.skip(180.0); for n in s.people: if n.alive and not n.gone and n.alarm == "" and n.speed == 0.0 and n.path_i < n.path.size() and not n.has_meta("chat") and n.stagger <= 0.0 and n.ride.is_empty() and not n.has_meta("wait"): stuck += 1
	print("     %d talks (%d heated samples), %d nods, %d onlookers in %d runs" % [talks, argued, nods, gazed, runs])
	ok("people stop to talk", talks > runs * 3); ok("people nod", nods > runs); ok("no talk outlives itself", left == 0, str(left)); ok("nobody holds a conversation in the road", road < talks * .15 + 1, "%d of %d" % [road, talks])
	ok("a body draws people", gazed > asked * .4, "%d for %d" % [gazed, asked]); ok("but never a mob", over == 0, str(over)); ok("and everybody is on their way after", stuck <= runs * 2, str(stuck))

## Two men in a car: what they see, what they miss, and whether an ordinary week makes them go away.
var _q := true
func ok_quiet(b: bool) -> void: if not b: _q = false; print("    !! expected something that was not so")
func t_shadow() -> void:
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 6; var base := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 70
	var clean := 0; var framed := 0; var caught := 0; var tried := 0; var slipped := 0; var back := 0; var follow := 0; var near := 0; var beats := 0; var far := 0; var stuck := 0
	for k in runs:
		var s := CitySim.new(base + k); s.player_active = true; s.clock.seconds = 86400.0 * 20; s.clock.seconds += fposmod(11.0 - s.clock.hour(), 24.0) * 3600.0; s.skip(1.0)
		var inc := s.cases.open_incident("assault", s.clock.seconds - 86400.0 * 9, Vector3(-20, 0, 100), -1, 60 + k, "knife"); s.cases.incidents[inc].reported = s.clock.seconds - 86400.0 * 8.9; s.cases.assign_case(inc, s)
		var home := s.home_pos(-1); s.player.pos = home; s.player.kills = 0; s.player.blood = 0.0
		s.shadow.begin(s, s.cases.cases.size() - 1); ok_quiet(s.shadow.on); var ev := s.cases.evidence.size()
		# He walks to work and back, eats, sits. Nothing to see.
		for day in 2:
			for leg: Vector3 in [s.map.buildings[s.player.job_b].door, [Vector3(73, 0, 210), Vector3(-160, 0, 100), Vector3(66, 0, 20)][k % 3], home]:
				var path := s.map.route(s.player.pos, leg)
				for q in path:
					while s.player.pos.distance_to(q) > .4:
						s.player.pos = s.player.pos.move_toward(q, 1.5 / 30.0); s.player.speed = 1.5; s.step(1.0 / 30.0)
						if s.ticks % 30 == 0 and s.shadow.there and s.map.building_at(s.player.pos) < 0:
							beats += 1; follow += int(s.shadow.sees); var d: float = s.shadow.car.pos.distance_to(s.player.pos); near += int(d < 14.0); far += int(d > 90.0)
				s.player.speed = 0.0; for i in 600: s.step(1.0 / 30.0)
		framed += int(not s.shadow.noted.is_empty()); if not s.shadow.noted.is_empty(): print("    noted ", s.shadow.noted.keys(), " ", s.cases.evidence.slice(ev).map(func(e: Dictionary) -> String: return e.source))
		var n0 := s.cases.watched_clean; s.player.pos = home; for d in 14: s.years.pass_day(s)
		clean += int(not s.shadow.on and s.cases.watched_clean > n0 or not s.shadow.noted.is_empty()); stuck += int(s.shadow.on)
		# The next one: he goes back and stands there.
		s.shadow.last = -1e12; s.clock.seconds += fposmod(12.0 - s.clock.hour(), 24.0) * 3600.0; s.skip(1.0); s.shadow.begin(s, s.cases.cases.size() - 1); s.shadow.there = true; s.player.pos = Vector3(-20, 0, 100); s.player.speed = 0.0; s.shadow.post = Police.snap_road(Vector3(-2, 0, 118)); s.shadow.car.pos = s.shadow.post; s.traffic.leave(Shadow.KEY)
		for i in 1500: s.shadow.lost = 0.0; s.step(1.0 / 30.0)
		back += int(s.shadow.noted.has("back%d" % inc))
		# He outruns them.
		s.player.inside_car = true; s.player.speed = 22.0; var road: Array = Police.road_route(s.player.pos, Vector3(-900, 0, 40)); for q: Vector3 in road: while s.player.pos.distance_to(q) > 1.0: s.player.pos = s.player.pos.move_toward(q, 24.0 / 30.0); s.step(1.0 / 30.0)
		s.player.speed = 0.0; for i in 30 * 60: s.step(1.0 / 30.0)
		slipped += int(s.shadow.slipped > 0); s.player.inside_car = false
		# And he does it in front of them.
		var v := -1
		for n in s.people: if n.alive and not n.gone and not n.hidden and s.map.building_at(n.pos) < 0 and n.alarm == "" and CityMap.kind_at(n.pos.x, n.pos.z) == "walk": v = n.id; break
		if v >= 0: tried += 1; s.shadow.on = true; s.shadow.there = true; s.police.pursuing = false; s.player.pos = s.people[v].pos + Vector3(.8, 0, 0); s.shadow.car.pos = Police.snap_road(s.people[v].pos); s.shadow.post = s.shadow.car.pos; s.traffic.leave(Shadow.KEY); s.attack(v, "knife", 1.0); caught += int(s.police.pursuing)
	print("    watched %d s outdoors: in sight %.0f%%, closer than 14 m %.0f%%, lost sight of altogether %.0f%%" % [beats, 100.0 * follow / maxi(beats, 1), 100.0 * near / maxi(beats, 1), 100.0 * far / maxi(beats, 1)])
	ok("an innocent week puts nothing in the book", framed == 0, "%d of %d" % [framed, runs]); ok("and they go away", clean == runs and stuck == 0, "%d of %d" % [clean, runs])
	ok("they keep him in sight", follow > beats * .45, "%d of %d" % [follow, beats]); ok("without sitting in his lap", near < beats * .35, near)
	ok("going back is written down", back >= runs * .8, back); ok("he can lose them with a fast car", slipped >= runs * .5, slipped); ok("not in front of them", caught >= tried * .65, "%d of %d" % [caught, tried])

## Somebody walking with him for a few blocks, round corners, through doors, with stops: like a person, not like a magnet.
func t_beside() -> void:
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 10; var beats := 0; var close := 0; var by := 0; var jump := 0.0; var spin := 0.0; var crab := 0; var halts := 0; var lag := 0.0; var wall := 0; var overlap := 0; var secs := 0.0
	for k in runs:
		var s := CitySim.new(500 + k); s.player_active = true; s.clock.seconds = 86400.0 * 2 + 16.0 * 3600.0; s.skip(1.0); s.player.pos = s.map.off_path(Vector3([-27.7, 60.0, -140.0, -700.0][k % 4], 0, [60.0, 120.0, 210.0, 130.0][k % 4])); var n: Npc = null
		for q in s.people: if q.home >= 0 and not q.minor and not q.hidden and q.place < 0 and q.alarm == "" and q.age < 60: n = q; break
		n.pos = s.player.pos + Vector3(1.6, 0, .5); s.lure.who = n.id; s.lure.kind = "walk"; s.lure.ease = 1.0; s.lure.goal = Vector3(9999, 0, 0); s.lure.crumbs = []; n.act = "led"; n.alarm = ""
		var legs := []; for j in 3: legs.append(s.map.off_path(s.player.pos + Vector3([70, -30, -60][(j + k) % 3], 0, [20, 90, -70][(j * 2 + k) % 3]))); legs.append(s.map.buildings[s.map.by_kind[["mart", "bar", "diner"][k % 3]][0]].door)
		var last := n.pos; var lh := n.heading; var lv := 0.0
		for leg: Vector3 in legs:
			var route := s.map.route(s.player.pos, leg); if route.size() < 2: continue
			var gone_ := 0.0; for g in route:
				while CityMap.flat(s.player.pos).distance_to(CityMap.flat(g)) > .06 and gone_ < 150.0:
					var to := g - s.player.pos; to.y = 0; var v: float = 1.55 if int(gone_ / 40.0) % 2 == 0 else 2.6; s.player.heading = lerp_angle(s.player.heading, atan2(-to.x, -to.z), .3); s.player.speed = v; s.player.pos = s.player.pos.move_toward(g, v / 30.0); gone_ += v / 30.0
					s.lure.ease = 1.0; n.fear = 0.0; s.lure.seen.clear(); s.tick(); if s.lure.who != n.id: break
					beats += 1; secs += 1.0 / 30.0; var m := n.pos - last; m.y = 0; var d := n.pos.distance_to(s.player.pos); jump = maxf(jump, m.length() * 30.0); spin = maxf(spin, absf(wrapf(n.heading - lh, -PI, PI)) * 30.0); lag = maxf(lag, d); close += int(d < 4.0); overlap += int(d < .45)
					var r := Vector3(cos(s.player.heading), 0, -sin(s.player.heading)); by += int(absf((n.pos - s.player.pos).dot(r)) > .6 and d < 2.0)
					if m.length() * 30.0 > .4 and absf(wrapf(atan2(-m.x, -m.z) - n.heading, -PI, PI)) > .6: crab += 1
					if lv > .5 and n.speed < .1: halts += 1
					if OS.has_environment("WHY") and (lv > .5 and n.speed < .1 or d > 6.0 or m.length() * 30.0 > 5.0) and int(secs * 30.0) % 10 == 0: print("  %d %.1f d %.2f v %.2f was %.2f alarm '%s' pose '%s' wounds %d stag %.1f side %.0f crumbs %d first %.2f at %s him %s in %d/%d" % [k, secs, d, n.speed, lv, n.alarm, n.pose, n.wounds.size(), n.stagger, s.lure.side, s.lure.crumbs.size(), -1.0 if s.lure.crumbs.is_empty() else s.lure.crumbs[0].distance_to(n.pos), n.pos, s.player.pos, s.map.building_at(n.pos), s.map.building_at(s.player.pos)])
					wall += int(s.map.building_at(n.pos) >= 0 and s.map.building_at(s.player.pos) < 0 and d > 3.0); lv = n.speed; last = n.pos; lh = n.heading
			s.player.speed = 0.0; for i in 120: s.tick(); last = n.pos; lh = n.heading; lv = n.speed
			if s.lure.who != n.id: break
	print("    %.0f s walked, within 4 m %.0f%%, side by side %.0f%%, furthest %.1f m, fastest %.1f m/s, turning %.1f rad/s, sideways %d ticks, dead stops %d, on top of him %d, in a wall %d" % [secs, 100.0 * close / beats, 100.0 * by / beats, lag, jump, spin, crab, halts, overlap, wall])
	ok("they keep up", close > beats * .93 and lag < 9.0, [snapped(100.0 * close / beats, .1), snapped(lag, .1)]); ok("beside him where there is room", by > beats * .35, snapped(100.0 * by / beats, 1)); ok("without a jump", jump < 4.4, jump); ok("or a spin", spin < 9.6, spin)
	ok("nobody walks sideways", crab < beats * .02, crab); ok("or in fits and starts", halts < secs / 25.0, halts); ok("or through him", overlap < beats * .01, overlap); ok("or into a wall", wall == 0, wall)

## The pavement is for walking on. How far does anybody's way run along a road?
func _longest(at: Vector3, path: PackedVector3Array, i0 := 0) -> Array:
	var run := 0.0; var from := at; var top := 0.0; var o := [0.0, at, at]
	for i in range(i0, path.size()):
		var g := path[i]; var l := at.distance_to(g); if l > 1000.0: at = g; continue
		var st := maxi(1, int(l / .5))
		for j in range(1, st + 1):
			var q := at.lerp(g, float(j) / st)
			if CityMap.kind_at(q.x, q.z) in ["road", "bridge"]:
				run += l / st
				if run > top: top = run; o = [top, from, q]
			else:
				run = 0.0; from = q
		at = g
	return o

func t_afoot() -> void:
	var s := CitySim.new(70); s.player_active = true; var n_ := 0; var worst := [0.0]; var m := s.map; var r := RandomNumberGenerator.new(); r.seed = 5; var pts := []
	for b: Dictionary in m.buildings: if not b.has("on") and not b.has("tower"): pts.append(b.doors[0].outside if b.doors else b.outside)
	for i in 1200: var p := Vector3(r.randf_range(-1800, 100), 0, r.randf_range(-100, 470)); if CityMap.kind_at(p.x, p.z) == "walk" and m.building_at(p) < 0: pts.append(p)
	for k in 4000:
		var a: Vector3 = pts[r.randi() % pts.size()]; var z: Vector3 = pts[r.randi() % pts.size()]; if a.distance_to(z) > 400.0: continue
		var w := _longest(a, m.route(a, z)); n_ += 1; if w[0] > worst[0]: worst = w
	ok("nobody's way runs along a road", n_ > 600 and worst[0] < 15.5, [n_, worst]); worst = [0.0]; n_ = 0; var pairs := 0
	for h: float in [13.0, 21.0]: for st: int in [0, 2]:
		s = CitySim.new(71 + st); s.player_active = true; s.clock.seconds = 86400.0 * 2 + h * 3600.0; Mood.frighten(s, st); s.skip(2.0)
		for c: Vector3 in [Vector3(-27, 0, 60), Vector3(-130, 0, 300), Vector3(-200, 0, -4), Vector3(-900, 0, 226), Vector3(-1500, 0, 100), Vector3(-1100, 0, 330)]:
			s.player.pos = s.map.off_path(c); s._reach()
			for k in 4:
				s.passers.beat(s, true)
				for n in s.people:
					if n.far or n.hidden or n.act == "beach" or n.path_i >= n.path.size(): continue
					var w := _longest(n.pos, n.path, n.path_i); n_ += 1; pairs += int(n.has_meta("with")); if w[0] > worst[0]: worst = w + [n.act, n.has_meta("with")]
	ok("nor anybody out there, alone or beside somebody", n_ > 500 and pairs > 100 and worst[0] < 15.5, [n_, pairs, worst])

## A thing thrown away three hundred times in each place.
func t_leavings() -> void:
	var s := CitySim.new(5); s.player_active = false; s.skip(600.0); var found := {}; var bins := s.map.dumpsters; var kinds := {}
	for where: String in ["near", "far", "water"]:
		found[where] = 0
		for k in 300:
			var at := Vector3(bins[k % bins.size()]); var spot := at + (Vector3(20, 0, 12) if where == "near" else Vector3(400, 0, 0)); if where == "water": at = Vector3(120, 0, 100); spot = Vector3(-60, 0, 100)
			var inc := s.cases.open_incident("assault", s.clock.seconds, spot, -1, k % 200, "hammer"); s.cases.incidents[inc].reported = s.clock.seconds; s.cases.incidents[inc].scene_done = true
			var thing: String = ["knife", "hammer", "pistol", "bag"][k % 4]; s.player.items[thing] = 1; s.player.weapon = thing if thing != "bag" else "hands"
			if thing != "bag": s.leavings.mark(s, thing, inc)
			else:
				s.player.dirty = {"white guayabera": .5, "work shirt": 0.0}; s.player.closet = ["work shirt", "white guayabera"]; s.player.kills = 1; s.leavings.pack(s)
				if s.player.closet != ["work shirt"] or not s.leavings.has_bag(s): kinds["packing"] = true
			var ev := s.cases.evidence.size(); s.leavings.throw(s, thing, "dumpster" if where != "water" else "water", at)
			if s.player.items.has(thing) or s.player.weapon != "hands" or s.leavings.used.has(thing): kinds["kept %s" % thing] = true
			var hours := 24 * (8 if where != "water" else 90)
			for h in hours: s.clock.seconds += 3600.0; s.leavings.hourly(s)
			if s.cases.evidence.size() > ev: found[where] += 1
			if where != "water" and not s.leavings.thrown.is_empty(): kinds["still in the bin after a week"] = true
			s.leavings.thrown.clear(); s.cases.evidence.clear()
	print("    turned up, of 300: ", found, " ", kinds)
	ok("nothing goes wrong throwing things away", kinds.is_empty(), kinds)
	between("found in a dumpster by the scene", found.near / 300.0, .45, .97); between("found in a dumpster across town", found.far / 300.0, .005, .20); between("found in the water within three months", found.water / 300.0, .05, .45)
	var a := CitySim.new(5); a.player.items["knife"] = 1; a.leavings.mark(a, "knife", 0); a.cases.open_incident("assault", 0.0, Vector3.ZERO, -1, 3, "knife"); a.leavings.throw(a, "knife", "water", Vector3(120, 0, 100)); var b := CitySim.new(5); b.load_state(a.save())
	ok("a save remembers where it went", b.leavings.thrown.size() == 1 and b.leavings.thrown[0].thing == "knife")

## Stand by every stop in the city for a while and watch the buses.
func t_buses() -> void:
	var s := CitySim.new(8); s.player_active = true; ok("every bus stop has a lane", s.buses.stops.size() >= 9, s.buses.stops.size()); var bad := {}; var waits := []; var stood := 0; var sat := 0; var hits := 0
	var mins := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 6
	for i in s.buses.stops.size():
		var st: Dictionary = s.buses.stops[i]; s.player.pos = st.pos + Vector3(-signf((CityMap.on_road(st.sign).pos - st.sign).x) * 1.2, 0, -7.0); s.clock.seconds += fposmod([8.0, 12.0, 17.0, 22.0][i % 4] - s.clock.hour(), 24.0) * 3600.0; s.skip(2.0); var last := s.ticks; var was := s.buses.served; var seen := false
		for t in 30 * 60 * mins:
			s.step(1.0 / 30.0)
			if t % 15 == 0:
				for c: Dictionary in s.traffic.cars:
					if c.type != "bus": continue
					seen = true
					if c.has("halt") and c.dwell > 0.0 and c.pos.distance_to(st.pos) < 12.0: var d := Buses.door(c); if absf(d.z - st.sign.z) > 3.4 or absf(d.x - st.sign.x) > 6.6: bad["door far from the sign %.1f %.1f at %s" % [d.x - st.sign.x, d.z - st.sign.z, st.name]] = true
					for o: Dictionary in s.traffic.cars:
						if o.id == c.id: continue
						var f := Vector3(-sin(c.heading), 0, -cos(c.heading)); var r: Vector3 = o.pos - c.pos; if touch(c, o):
							hits += 1; print("      bus lane %d link %d s %.1f v %.1f halt %s | %s lane %d link %d s %.1f v %.1f shift %.2f lat %.1f>%.1f by %s bus lat %.1f ahead %.1f side %.1f" % [c.lane, c.link, c.s, c.v, c.get("halt", -1), o.type, o.lane, o.link, o.s, o.v, o.shift, o.lat, o.lat_to, o.get("by", ""), c.lat, r.dot(f), r.x * f.z - r.z * f.x])
				for id: int in s.passers.ids: var n := s.people[id]; if n.act == "bus" and n.path_i >= n.path.size(): if n.pose == "sit": sat += 1 
				for id: int in s.passers.ids: var n := s.people[id]; if n.act == "bus" and n.path_i >= n.path.size() and n.pose != "sit": stood += 1
			if s.buses.served > was: waits.append((s.ticks - last) / 30.0); last = s.ticks; was = s.buses.served
		if not seen: bad["no bus ever at %s" % st.name] = true
	waits.sort(); print("    stops served ", s.buses.served, " got on ", s.buses.boarded, " got off ", s.buses.let_off, " sitting/standing ", sat, "/", stood, " touching ", hits, " waits ", [waits[0], waits[waits.size() / 2], waits[-1]] if waits else [])
	ok("buses come, stop at the sign and go on", bad.is_empty() and s.buses.served > 10, bad); ok("people get on and off", s.buses.boarded > 3 and s.buses.let_off > 8); ok("no bus drives through a car", hits < 4, hits)

## Asking people to come along: who does, when, how it ends, and what is left of it afterwards.
## Things in his pockets and out of them.
func t_goods() -> void:
	var s := CitySim.new(5); var p := s.player; var g := s.goods; s.skip(60.0)
	p.hunger = .5; g.give(p, "sandwich"); p.hand = "sandwich"; for i in 3: g.use(p, "sandwich")
	ok("a sandwich is four bites", g.has(p, "sandwich") and p.hunger < .25, p.hunger); g.use(p, "sandwich"); ok("and then it is gone", not g.has(p, "sandwich") and p.hand == "", p.hand)
	g.give(p, "beer", 2); g.use(p, "beer"); for i in 5: g.use(p, "beer")
	ok("one bottle leaves one bottle", p.items.get("beer", 0) == 1 and p.items.get("empty bottle", 0) == 1, p.items); ok("and he feels it", p.drunk > .1, p.drunk); s.skip(600.0); ok("until he does not", p.drunk < .1, p.drunk)
	for k: String in Goods.ALL: for q: String in ["name", "use", "kg"]: if not Goods.ALL[k].has(q): ok("%s has a %s" % [k, q], false)
	g.give(p, "watch", 1, {"who": 7, "b": -1, "unit": -1, "t": 0.0, "inc": -1}); var o := g.put_down(s, "watch", p.pos + Vector3(1, 0, 0), 0.0); ok("put down it stops being on him", not g.has(p, "watch") and g.hot.is_empty() and g.loose.size() == 1, g.hot)
	g.pick_up(s, o); ok("picked up it is still theirs", g.whose("watch").get("who", -1) == 7, g.hot); p.items["knife"] = 1; o = g.put_down(s, "knife", p.pos + Vector3(1, 0, 0), 0.0); p.weapon = "hands"
	var two := CitySim.new(5); two.load_state(s.save()); ok("all of it is in a save", two.goods.loose.size() == 1 and two.goods.whose("watch").get("who", -1) == 7 and two.player.items.get("beer", 0) == 1, two.goods.loose.size())
	for i in 30: g.loose.append({"id": 900 + i, "k": "radio", "pos": Vector3(80, 0, 100 + i), "yaw": 0.0, "t": s.clock.seconds, "hot": {}, "left": -1})
	s.skip(60.0 * 30.0); var gone := 31 - g.loose.size(); between("a radio left on the pavement is not there next day", gone, 20, 31)

## What is taken, who notices, and where it turns up.
func t_theft() -> void:
	var s := CitySim.new(11); var p := s.player; var t := s.theft; var heard := []; s.event.connect(func(k: String, _a: Vector3, d: Dictionary) -> void: if k in ["THEFT", "THEFT_NOTICED"]: heard.append([k, d]))
	s.skip(60.0 * 18.0); var cash := []; var kinds := {}; for n in s.people: var o := t.on(s, n); cash.append(o.cash); for k: String in o.things: kinds[k] = kinds.get(k, 0) + 1
	cash.sort(); between("most people carry a little money", cash[cash.size() / 2], 5.0, 30.0); ok("and all kinds of things", kinds.size() >= 6, kinds)
	var n := s.people[20]; s._release(n); n.act = "stroll"; n.pose = ""; n.place = -1; n.hidden = false; n.far = false; n.alarm = ""; n.heading = 0.0; n.pos = Vector3(60, 0, 50); p.stress = 0.0; p.speed = 0.0; p.weapon_out = false; p.pos = n.pos + Vector3(0, 0, 1); var back := t.odds(s, n); p.pos = n.pos + Vector3(0, 0, -1); var front := t.odds(s, n)
	ok("from behind is easier than from in front", back > front + .15, [back, front]); p.speed = 3.0; ok("and running past is not a way to do it", t.odds(s, n) < front, t.odds(s, n)); p.speed = 0.0; n.act = "sleep"; ok("asleep is easiest", t.odds(s, n) > .9, t.odds(s, n))
	# Homes: every drawer in the city, once.
	var got := 0; var worth := 0.0; var all := 0; var big := 0
	for b: Dictionary in s.map.buildings:
		if b.kind != "apts" or b.id == p.home or b.has("tower"): continue
		for i in b.plan.items.size():
			var it: Dictionary = b.plan.items[i]; if not t.can_search(s, b, i): continue
			var u := s.map.unit_at(b, CityMap.local(b, it.u, it.v)); if u < 0: continue
			if all > 700: break
			all += 1; p.gloves = true; var o := t.drawer(s, b, u, i); if o.things or o.cash > 0.0: got += 1
			for k: String in o.things: worth += Goods.worth(k); if Goods.two(k): big += 1
			if t.can_search(s, b, i): ok("a drawer is only full once", false, it.k)
	between("most drawers hold nothing worth having", float(got) / all, .15, .75); between("what one holds, on average, $", worth / all, 4.0, 60.0); ok("and there are televisions", big > 20, big)
func t_pawned() -> void:
	var s := CitySim.new(12); var p := s.player; var t := s.theft; var heard := []; s.event.connect(func(k: String, _a: Vector3, d: Dictionary) -> void: if k in ["THEFT", "THEFT_NOTICED"]: heard.append([k, d])); s.skip(60.0 * 12.0)
	var done := 0
	for b: Dictionary in s.map.buildings:
		if b.kind != "apts" or b.id == p.home or b.has("tower") or done >= 25: continue
		for i in b.plan.items.size(): var it: Dictionary = b.plan.items[i]; var u := s.map.unit_at(b, CityMap.local(b, it.u, it.v)); if u >= 0 and Theft.WHOLE.has(it.k) and not s.locks.household(s, b.id, u).is_empty(): t.drawer(s, b, u, i); done += 1; break
	s.skip(60.0 * 48.0); var called := t.reports.filter(func(q: Dictionary) -> bool: return q.get("filed", false)).size(); between("%d televisions gone, and in two days this many are reported" % done, called, done * .4, done)
	var sold := 0; while p.items.keys().any(func(k: String) -> bool: return Goods.two(k)): for k: String in p.items.keys(): if Goods.two(k): t.sell(s, k, 0, true); sold += 1
	ok("each sale is a slip", t.slips.size() == sold, [t.slips.size(), sold]); s.skip(60.0 * 24.0 * 21.0); var came := heard.filter(func(e: Array) -> bool: return e[0] == "THEFT").size(); between("and in three weeks the pawn detail has matched some of them", came, 1, sold * .7)
func t_shoplift() -> void:
	var s := CitySim.new(13); var p := s.player; var t := s.theft; s.skip(60.0 * 19.0); var shop: Dictionary = s.map.buildings.filter(func(b: Dictionary) -> bool: return b.kind == "mart" and s.is_open(b))[0]; p.pos = CityMap.local(shop, 3.0, 5.0); t.lift(s, shop, "chips"); ok("under his shirt it is still theirs", t.owed(shop.id) > 0.0, t.owed(shop.id)); t.put_back(s, shop.id); ok("and can go back", t.owed(shop.id) == 0.0 and not s.goods.has(p, "chips"), p.items)
	t.unpaid.append({"k": "camera", "b": shop.id, "price": 130.0, "seen": -1}); p.items["camera"] = 1; for m in s.people: if m.place == shop.id: t.unpaid[0].seen = m.id
	var out := t.walked_out(s, shop); ok("out of the door with a camera somebody saw", out.seen < 0 or t.barred.has(shop.id), out); var two := CitySim.new(13); two.load_state(s.save()); ok("in the save", two.theft.barred.size() == t.barred.size() and two.goods.hot.size() == s.goods.hot.size(), two.goods.hot.size())

## Cars that are not his.
func t_motor() -> void:
	var s := CitySim.new(21); var p := s.player; var m := s.motor; var heard := {}; s.event.connect(func(k: String, _a: Vector3, _d: Dictionary) -> void: heard[k] = heard.get(k, 0) + 1); s.skip(60.0 * 20.0); var own := p.car_pos; p.car_damage = .2
	m.take_parked(s, 3, "van", 2, Vector3(75.0, 0, 200.0), 0.0); ok("in another car, his own stands where it stood", p.car_type == "van" and m.rides.size() == 1 and m.rides[0].pos == own and m.rides[0].damage == .2, m.rides); ok("nobody is looking for it yet", not m.hot(s), m.cur)
	s.skip(60.0 * 15.0); ok("by the evening somebody is", m.hot(s), m.cur); var plain := m.knows(s); m.cur.plates = 1; m.cur.painted = true; ok("other plates and other paint", m.knows(s) < plain * .2, m.knows(s))
	var back: Dictionary = m.rides[0]; m.swap(s, back); ok("back in his own", p.car_type == "coupe" and p.car_damage == .2 and m.cur.own and m.rides[0].type == "van", p.car_type);
func t_found_car() -> void:
	var s := CitySim.new(22); var p := s.player; var m := s.motor; var heard := {}; s.event.connect(func(k: String, _a: Vector3, _d: Dictionary) -> void: heard[k] = heard.get(k, 0) + 1); s.skip(60.0 * 20.0); m.take_parked(s, 3, "van", 2, Vector3(75.0, 0, 200.0), 0.0); m.swap(s, m.rides[0])
	p.pos = Vector3(-300, 0, 0); p.car_pos = p.pos; m.rides[0].noticed = s.clock.seconds; s.skip(60.0 * 24.0 * 6.0); ok("and in a week the police have found the other one", m.rides.is_empty() and heard.get("CAR_FOUND", 0) == 1, heard)
	m.take_parked(s, 5, "aero", 1, p.pos, 0.0); var cash := p.money; m.cur.stolen = true; var got := m.sell(s); ok("sold for parts", p.money > cash + 100.0 and m.cur.own and got > 100.0, got)
func t_carjack() -> void:
	var s := CitySim.new(23); var p := s.player; var m := s.motor; s.skip(60.0 * 20.0)
	s.traffic.centre = Vector3(-130, 0, 100); for i in 900: s.tick()
	var c: Dictionary = {}
	for q: Dictionary in s.traffic.cars: if q.link < 0 and q.type != "bus" and not q.has("key"): c = q
	ok("there is traffic", not c.is_empty(), s.traffic.cars.size()); if c.is_empty(): return
	p.pos = c.pos + Vector3(2, 0, 0); var n := m.pull_out(s, c, c.pos + Vector3(2, 0, 0)); ok("the driver is somebody, standing in the road", n != null and not n.hidden and n.alarm != "" and not c in s.traffic.cars, n.name if n else "nobody")
	p.car_pos = Vector3(-600, 0, 100); p.pos = p.car_pos; s.skip(60.0 * 4.0); ok("who says so before the night is over", m.cur.reported >= 0.0 or s.police.stats.get("calls", 1) > 0 and n.called, m.cur); ok("and can say what he looks like", n.memories.any(func(x: Dictionary) -> bool: return x.kind == "carjack" and not x.attrs.is_empty()), n.memories.size())
	var two := CitySim.new(21); two.load_state(s.save()); ok("in the save", two.motor.cur.victim == m.cur.victim and two.player.car_type == p.car_type and two.motor.gone.size() == m.gone.size(), two.motor.cur)

func t_lure() -> void:
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 60
	var yes := {}; var asks := {}; var ends := {}; var stuck := 0; var bad := {}; var seen := 0; var named := 0; var led := 0
	for i in runs:
		for mood in 2:  # an ordinary year, and the worst one
			var s := CitySim.new(400 + i + 100 * int(OS.get_environment("SEED"))); s.player_active = true; s.event.connect(func(k: String, _p: Vector3, d: Dictionary) -> void: if k == "LURE": ends[d.what] = ends.get(d.what, 0) + 1)
			if mood == 1: s.media.stage = 3; for a: String in Media.AREAS: s.media.near[a] = .8
			if mood == 1: s.media.ways.ride = .7; s.media.ways.home = .5
			s.skip([60.0, 500.0, 840.0, 900.0][i / 4 % 4])
			if mood == 1: for n in s.people: n.fear = maxf(n.fear, s.media.at(CityMap.area_at(n.pos)) * (1.1 - n.bold * .5))
			var k: String = ["ride", "carry", "walk", "visit"][(i + int(OS.get_environment("SEED"))) % 4]; var got := -1
			for n in s.people:
				if n.place >= 0 or n.hidden or n.act in ["gone", "away"] or got >= 0: continue
				if k == "visit": n.trust = maxf(n.trust, .5)
				s.player.pos = n.pos + Vector3(1.0, 0, .4); s.player.car_pos = n.pos + Vector3(6, 0, 0)
				if k == "visit": s.player.home = s.player.home; s.player.pos = s.map.off_path(s.map.buildings[s.player.home].outside); n.pos = s.player.pos + Vector3(1, 0, 0)
				if not s.lure.may(s, n, k): continue
				var key := "%s %s" % [k, ["calm", "gripped"][mood]]; asks[key] = asks.get(key, 0) + 1
				if s.lure.ask(s, n.id, k).yes: yes[key] = yes.get(key, 0) + 1; got = n.id
				if asks[key] % 25 == 0: break
			if got < 0: continue
			led += 1; var n := s.people[got]; var way := i % 3   # home; the wrong way; and nothing said
			if k == "ride": s.player.inside_car = true; for t in 60: s.tick()
			if k == "ride": if not s.lure.get_in(s): bad["would not get in at %.1f" % n.pos.distance_to(s.player.pos)] = true
			var goal: Vector3 = s.lure.goal if way == 0 else s.map.off_path(CityMap.ground(s.player.pos) + Vector3(0, 0, 330.0 if s.player.pos.z < 200.0 else -330.0)); var path := s.map.route(s.player.pos, goal); var pi_ := 0; var t := 0; var far_ := 0
			while not s.lure.idle() and t < 30 * 240:
				t += 1; var left := (12.0 if k == "ride" else 1.6) / 30.0; s.player.speed = 0.0
				if way == 0 and pi_ < path.size() and t % 300 == 0: s.lure.chat(s)
				while left > 0.0 and pi_ < path.size():
					var d := path[pi_] - s.player.pos; d.y = 0.0
					if d.length() <= left or d.length() > 1500.0: s.player.pos = path[pi_]; left -= d.length() if d.length() < 1500.0 else left; pi_ += 1
					else: s.player.pos += d.normalized() * left; left = 0.0
					s.player.speed = 12.0 if k == "ride" else 1.6
				if k == "ride": s.player.car_pos = s.player.pos
				s.tick()
				if not s.lure.idle() and not s.lure.in_car and n.pos.distance_to(s.player.pos) > 9.0: far_ += 1
			seen += s.lure.seen.size()
			if t >= 30 * 240: stuck += 1; bad["still together after four minutes: %s way %d" % [k, way]] = true
			if far_ > t * .4 and t > 200: bad["left behind: %s %s %d of %d" % [k, n.pos, far_, t]] = true
			if n.hidden and s.lure.idle() and n.act == "led": bad["never got out"] = true
			for q in 900: s.tick()
			if n.act == "led" and n.alarm == "": bad["still led afterwards"] = true
			var d := s.save(); var b := CitySim.new(1); b.load_state(bytes_to_var(var_to_bytes(d))); if var_to_bytes(b.save()) != var_to_bytes(d): bad["save differs"] = true
			# and the other ending, with somebody having seen the two of them
			if not s.lure.seen.is_empty():
				var v := s.people[s.lure.seen[0].who]; if v.alive and not v.gone and not v.down():
					v.wound("head", "blunt", 2.0, s.clock.seconds); v.blood = 0.0; v.incident = s.cases.open_incident("assault", s.clock.seconds, v.pos, -1, v.id, "hammer"); v.alive = false; s._died(v)
					if s.lure.recalled(s, v.id, v.incident) > 0: named += 1
	print("    led %d asks %s yes %s ends %s seen %d remembered %d" % [led, asks, yes, ends, seen, named])
	ok("nobody is lost on the way", bad.is_empty(), bad); ok("they come, some of them", led > runs / 3, led)
	var rate := func(how: String) -> float:
		var y := 0; var a := 0; for k: String in ["ride", "carry", "walk"]: y += yes.get(k + how, 0); a += asks.get(k + how, 0)
		return y / float(maxi(1, a))
	ok("fear stops people", rate.call(" calm") > 2.0 * rate.call(" gripped"), [yes, asks])  # all three together: one kind alone is too few to tell
	ok("people remember who they were with", named > 0 and seen > 0, [seen, named]); ok("it ends more ways than one", ends.size() > 2 or runs < 8, ends)
	# raps on doors
	var how := {}; for i in runs * 2:
		var s := CitySim.new(900 + i); s.skip([700.0, 1000.0, 1300.0][i % 3]); if i % 2: s.media.ways.home = .8; for n in s.people: n.fear = maxf(n.fear, .6)
		var n := s.people[(i * 17) % s.people.size()]; if n.unit < 0 or n.home < 0: continue
		var r := s.lure.rap(s, n.home, n.unit); var kk := "%s %s" % [r.how, "scared" if i % 2 else "calm"]; how[kk] = how.get(kk, 0) + 1; for t in 2400: s.tick()
		if s.lure.noise >= 0: s.lure.noise = -1; how["still looking"] = 1
	print("    raps ", how); ok("a knock with nobody there works less on frightened people", how.get("look calm", 0) > 2 * how.get("look scared", 0) and not how.has("still looking"), how)

## The way he does it is the way they are afraid.
func t_ways() -> void:
	var out := {}
	for way: String in ["home", "street", "gun", "ride"]:
		var o := {"locked": 0.0, "crowd": 0.0, "dogs": 0.0, "fear": 0.0, "bars": 0.0, "ends": 0.0, "news": 0.0}; out[way] = o
		for sd in (int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 6):
			var s := CitySim.new(700 + sd); s.player_active = false; var r := RandomNumberGenerator.new(); r.seed = sd
			for k in 4:
				var v := s.people[(sd * 31 + k * 47) % s.people.size()]
				s.media.report("homicide", {"id": v.id, "job": "office", "area": "South Beach", "how": "pistol" if way == "gun" else "knife", "asleep": way == "home", "home": way == "home", "lured": way == "ride", "late": true, "name": v.name, "age": v.age, "sex": v.sex, "where": "Collins Ave", "when": "last night", "pos": Vector3(60, 0, 100)})
				if k == 0: s.clock.seconds += 86400.0; s.media.step_day(s, s.rng.media); o.fear += s.media.fear
				for dd in 3: s.clock.seconds += 86400.0; s.media.step_day(s, s.rng.media)
			s.clock.seconds += 3600.0; s._hourly()
			for e: Dictionary in s.media.editions: for q: Dictionary in e.stories: for w: Array in News.WAYS[way]: if q.title == w[0]: o.news += 1.0
			for b: Dictionary in s.map.buildings:
				if b.kind != "apts" or b.area != "South Beach": continue
				for u in b.plan.units.size(): o.locked += float(s.locks.locked(s, b.id, u)); o.dogs += float(s.unease.has_dog(s, b.id, u)); o.bars += float(s.locks.barred(s, b.id, u))
			o.crowd += s.media.ways.street; 
			s.skip(maxf(1.0, fposmod(22.0 - s.clock.hour(), 24.0) * 60.0)); for n in s.people: if n.act == "away" and n.taste != "visitor" and n.home >= 0: o.ends += 1.0
	for w: String in out: print("    %-7s %s" % [w, out[w]])
	ok("bedrooms make people lock up more than alleys do", out.home.locked > out.street.locked * 1.05, [out.home.locked, out.street.locked]); ok("and get dogs and bars", out.home.dogs > out.street.dogs and out.home.bars > 0 and out.street.bars == 0, [out.home.dogs, out.street.dogs])
	ok("some sleep somewhere else", out.home.ends > out.street.ends, [out.home.ends, out.street.ends]); ok("bedrooms frighten the most", out.home.fear > out.street.fear, [out.home.fear, out.street.fear]); for w: String in out: ok("the paper notices: " + w, out[w].news > 0.0, out[w].news)

## Shoes, barrels, buttons, gloves and a rag.
func t_proof() -> void:
	var score := func(setup: Callable) -> float:
		var s := CitySim.new(12); var v := s.people[40]; var inc := s.cases.open_incident("assault", 0.0, v.pos, v.home, v.id, "knife"); s.cases.assign_case(inc, s); var c := s.cases.case_of(inc); setup.call(s, inc, v.pos); s.clock.seconds = 30.0 * 86400.0
		return s.cases.fits(c, [-1], s)[-1]
	var none: float = score.call(func(_s: CitySim, _i: int, _p: Vector3) -> void: pass)
	var foot := func(s: CitySim, i: int, p: Vector3) -> void: s.cases.add_evidence("footprint", .8, 0.0, p, i, "x", {"owner": -1, "pair": "canvas sneakers"})
	var shoe: float = score.call(foot); var worn: float = score.call(func(s: CitySim, i: int, p: Vector3) -> void: foot.call(s, i, p); s.cases.soles.append("canvas sneakers")); var other: float = score.call(func(s: CitySim, i: int, p: Vector3) -> void: foot.call(s, i, p); s.cases.soles.append("work boots"))
	print("    shoes: none %.2f size %.2f same pair %.2f other pair %.2f" % [none, shoe, worn, other]); ok("a print fits a size, and a pair", shoe > none and worn > shoe + 2.0 and is_equal_approx(other, shoe))
	var brass := func(s: CitySim, i: int, p: Vector3) -> void: s.cases.add_evidence("casing", .8, 0.0, p, i, "x", {"owner": -1, "gun": 1})
	var c0: float = score.call(brass); var c1: float = score.call(func(s: CitySim, i: int, p: Vector3) -> void: brass.call(s, i, p); s.cases.guns.append(1)); ok("a casing means nothing without the gun, and everything with it", is_equal_approx(c0, none) and c1 > none + 5.0, [none, c0, c1])
	var link := [0, 0]
	var one := CitySim.new(3000)
	for m in 2: for sd in 90:
		var s := one; s.cases.incidents.clear(); s.cases.evidence.clear(); s.cases.cases.clear()
		for k in 2: var v := s.people[sd % 100 + k * 90]; var i := s.cases.open_incident("assault", 0.0, Vector3(40 + k * 60, 0, k * 300), -1, v.id, "pistol"); s.cases.add_evidence("casing", .8, 0.0, Vector3.ZERO, i, "x", {"owner": -1, "gun": 1 + k * m}); s.cases.assign_case(i, s)
		s.clock.seconds = 5.0 * 86400.0; s.cases.try_link(s, s.rng.case); link[m] += int(s.cases.cases[1].status == "merged")
	ok("the same barrel ties two cases together", link[0] > link[1] + 18, link)
	var prints := [0, 0]; var left := 0
	for m in 2: for sd in 3:
		var s := CitySim.new(5000 + sd); var hit := 0
		for v in s.people:
			if v.place < 0 or v.act == "sleep" or v.hidden or v.down() or hit >= 45: continue
			hit += 1; s.traces.clear(); s.player.pos = v.pos + Vector3(.8, 0, 0); s.player.gloves = m == 1; s.player.items["knife"] = 1
			for k in 4: s.attack(v.id, "knife", 1.0)
			for t: Dictionary in s.traces: prints[m] += int(t.type == "print")
			if m == 0: for k in 40: s.wipe(.05)
			if m == 0: left += s.traces.filter(func(t: Dictionary) -> bool: return t.type == "print" and t.pos.distance_to(s.player.pos) < 6.0).size()
	print("    prints bare %d gloved %d after a rag %d" % [prints[0], prints[1], left]); ok("gloves leave none, and a rag takes them away", prints[0] > 6 and prints[1] == 0 and left == 0, [prints, left])
	var s := CitySim.new(9); s.player.pairs = ["canvas sneakers", "work boots"]; s.player.soaked["canvas sneakers"] = .6; s.player.kills = 1; s.cases.open_incident("assault", 0.0, Vector3.ZERO, -1, 3, "knife"); s.leavings.box(s, "canvas sneakers"); ok("shoes go in the bag", s.leavings.has_bag(s) and s.player.pair == "work boots" and s.leavings.bag.inc == 0, s.leavings.bag)
	s.leavings.throw(s, "bag", "water", Vector3(120, 0, 100)); ok("and into the water", s.leavings.thrown.size() == 1)
	var hot := 0; for sd in 2:
		var z := CitySim.new(6000 + sd); z.player.gloves = true; z.skip(720.0); var tried := 0
		for n in z.people:
			if n.place >= 0 or n.hidden or n.speed > 0.0 or n.alarm != "" or tried >= 8: continue
			tried += 1; z.stats.gloves = 0
			for t in 240: z.weather.temp_c = 30.0; z.player.pos = n.pos + Vector3(-sin(n.heading), 0, -cos(n.heading)) * 3.0; z.tick()
			hot += int(z.stats.gloves > 0)
	ok("people notice leather gloves in the heat", hot > 4, hot)

## Hundreds of times in the front seat: it ends, nobody is lost, and a body in plain view is seen sooner than one in the trunk.
func t_seat() -> void:
	var runs := int(OS.get_environment("RUNS")) if OS.has_environment("RUNS") else 200; var seed_ := int(OS.get_environment("SEED")); var bad := {}; var out := {}; var seen := {"seat street": 0, "seat dark": 0}; var of := {"seat street": 0, "seat dark": 0}
	var s := CitySim.new(700 + seed_); s.player_active = true; s.skip(300); var noticed := [0]; s.event.connect(func(k: String, _p: Vector3, d: Dictionary) -> void: if k == "NOTICED" and d.get("seat", false): noticed[0] += 1)
	var pool := s.people.filter(func(n: Npc) -> bool: return n.alive and not n.minor and not n.hidden and not n.gone and n.home >= 0)
	for i in mini(runs, pool.size() / 2):
		var n: Npc = pool[i * 2]; if not n.alive or n.gone or n.down(): continue
		var w: String = ["knife", "hammer", "hands", "pistol"][i % 4]; var k := "car_" + w; var where: String = ["street", "dark"][i / 4 % 2]
		s.clock.seconds = 86400.0 * 2 + (13.0 if where == "street" else 27.0) * 3600.0; s.police.pursuing = false; s.player.wanted = false; s.player.stamina = 1.0; s.player.stress = .2; s.player.blood = 0.0; s.player.wounds.clear(); s.player.rounds = 6
		s.player.inside_car = true; s.player.car_pos = Vector3(-15.6, 0, 60) if where == "street" else Vector3(-1080, 0, -120); s.player.pos = s.player.car_pos; s.player.speed = 0.0; s._reach()
		s._release(n); n.act = "led"; n.alarm = ""; n.hidden = true; n.place = -2; n.pos = s.player.pos; s.lure.who = n.id; s.lure.kind = "ride"; s.lure.in_car = true; s.lure.ease = 1.0; s.lure.since = s.clock.seconds; s.lure.goal = Vector3(-300, 0, 300)
		var plan := s.deed_plan(n.id, k); s.gripped = n.id
		if plan.fails: s.gripped = -1; s.deed_failed(n.id, k)
		elif w == "hands": var guard := 0; while n.alive and guard < 900: guard += 1; s.deed_press(n.id, k, 1.0 / 30.0)
		else: for q in 3: s.deed_strike(n.id, k, q + 1, 3)
		s.gripped = -1; var key := w + (" away" if plan.fails else " down" if n.down() else " awake"); out[key] = out.get(key, 0) + 1
		if plan.fails:
			if n.hidden or s.lure.who >= 0 or s.lure.in_car: bad["still in the seat after %s" % k] = true
		elif not n.down(): bad["finished and awake after %s" % k] = true
		else:
			s.seat(n.id); var was: int = noticed[0]; of["seat " + where] += 1
			for t in 30 * 20: s.tick(); if s.player.seat < 0 or s.police.pursuing: break
			if noticed[0] > was or s.police.pursuing: seen["seat " + where] += 1
			if s.player.seat == n.id:
				if n.stash != "seat" or not n.hidden: bad["not where it was put"] = true
				if i % 9 == 0: var d := s.save(); if d.player.seat != n.id: bad["the save forgets the seat"] = true
				s.unseat()
			if n.stash != "" or n.hidden and not n.gone or CityMap.ground(n.pos).distance_to(CityMap.ground(s.player.car_pos)) > 6.0 and n.down() and not n.gone: bad["not beside the car: %s %s %.0f" % [n.stash, n.hidden, n.pos.distance_to(s.player.car_pos)]] = true
		n.gone = true; n.hidden = true; n.alarm = ""; n.path.clear()
	ok("in the front seat it always ends", bad.is_empty(), "%s %s" % [out, bad]); if of["seat street"] > 6 and of["seat dark"] > 6: ok("noon on Collins is not three in the morning", float(seen["seat street"]) / maxi(1, of["seat street"]) > float(seen["seat dark"]) / maxi(1, of["seat dark"]), "%s of %s" % [seen, of])
	var night := CitySim.new(801); var v: Npc = night.people[40]; night.player.car_pos = Vector3(-15.6, 0, 60); night.player.pos = night.home_pos(-1); night.player.inside_car = false; v.alive = false; v.died = night.clock.seconds; night.cases.open_incident("assault", night.clock.seconds, v.pos, -1, v.id, "knife"); v.incident = night.cases.incidents.size() - 1; night._bodies.append(v.id); night.seat(v.id); night.skip(60 * 40)
	ok("nobody leaves one parked for two days", v.found and night.player.seat < 0, "found %s seat %d" % [v.found, night.player.seat])
