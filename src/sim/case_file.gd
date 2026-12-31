class_name CaseFile
extends RefCounted
## The detective: evidence in, beliefs out. Every shift in belief names the evidence behind it.

const LAB_DAYS := {"blood": [3.0, 9.0], "print": [1.0, 4.0], "casing": [4.0, 12.0], "object": [1.0, 5.0], "tool": [2.0, 6.0], "footprint": [1.0, 5.0]}
var soles: Array = []    ## what the player has been seen, or found, to own for shoes
var guns: Array = []     ## barrels the lab has fired into a tank

var detective := {"full": "Alan Reyes", "skill": .62, "since": 0.0}
var bicycles := -1          ## the day they took it off the first one
var incidents: Array = []   ## {id, kind, time, pos, b, victim, weapon, reported, scene_done, hidden}
var evidence: Array = []    ## {id, type, quality, time, pos, incident, source, data, ready, used, truth}
var cases: Array = []       ## {id, incidents, beliefs, trail, suspects, status, serial}
var interviews: Array = []  ## {who, time, result}
var cleared := {}           ## people ruled out; key as string
var printed := {}           ## whose fingerprints are on file
var orders: Array = []      ## pending actions: {kind, who, at, case}
var arrested := -2          ## -2 nobody, -1 the player, else npc id
var hours_free := 0.0
var watched_clean := 0      ## times they sat outside his door and he did nothing at all
var mistaken := 0           ## people they have had to let go
var last_arrest := -1e9
var last_hour := -1

func open_incident(kind: String, time: float, pos: Vector3, b: int, victim: int, weapon: String) -> int:
	var i := {"id": incidents.size(), "kind": kind, "time": time, "pos": pos, "b": b, "victim": victim, "weapon": weapon, "reported": -1.0, "scene_done": false, "case": -1}
	incidents.append(i)
	return i.id

func add_evidence(type: String, quality: float, time: float, pos: Vector3, incident: int, source: String, data: Dictionary, delay := 0.0) -> int:
	var e := {"id": evidence.size(), "type": type, "quality": clampf(quality, 0.0, 1.0), "time": time, "pos": pos, "incident": incident, "source": source, "data": data, "ready": time + delay, "used": false}
	evidence.append(e)
	return e.id

func case_of(incident: int) -> Dictionary:
	var c: int = incidents[incident].case
	return cases[c] if c >= 0 else {}

static func flat() -> Dictionary:
	var b := {}
	for a: String in Senses.ATTRS:
		var n: int = Senses.ATTRS[a].size()
		var p := []; p.resize(n); p.fill(1.0 / n)
		b[a] = p
	return b

func assign_case(incident: int, sim: CitySim) -> void:
	var inc: Dictionary = incidents[incident]
	if inc.case >= 0: return
	var c := {"id": cases.size(), "incidents": [incident], "beliefs": flat(), "trail": [], "suspects": [], "status": "open", "serial": false, "home": [0.0, 0.0, 0.0], "sketch": {}, "opened": sim.clock.seconds, "cold": false}
	cases.append(c)
	inc.case = c.id

func _newest(c: Dictionary) -> float:
	var t := -1e9
	for i: int in c.incidents: t = maxf(t, maxf(incidents[i].time, incidents[i].reported))
	return t

func _side(c: Dictionary) -> bool: return CityMap.mainland(incidents[c.incidents[0]].pos)

## Shared features between two incidents, 0..1.
func similarity(a: Dictionary, b: Dictionary, sim: CitySim) -> float:
	var s := 0.0
	if a.weapon == b.weapon: s += .30 if a.weapon != "hands" else .15
	var va: Npc = sim.people[a.victim] if a.victim >= 0 else null; var vb: Npc = sim.people[b.victim] if b.victim >= 0 else null
	if va and vb:
		if va.job == vb.job: s += .16
		if va.sex == vb.sex: s += .06
		if absi(va.age - vb.age) < 12: s += .06
	var ha := fposmod(a.time / 3600.0, 24.0); var hb := fposmod(b.time / 3600.0, 24.0)
	var dh := absf(ha - hb); dh = minf(dh, 24.0 - dh)
	s += .16 * (1.0 - smoothstep(1.0, 5.0, dh))
	s += .16 * (1.0 - smoothstep(30.0, 160.0, CityMap.ground(a.pos).distance_to(CityMap.ground(b.pos))))
	if (a.b >= 0) == (b.b >= 0): s += .06
	if a.has("robbed") != b.has("robbed"): s -= .10  # one looks like a robbery
	s += .12 * (1.0 - smoothstep(4.0, 60.0, absf(a.time - b.time) / 86400.0))
	return s

## The same barrel twice. The lab does not need a feeling about it.
func _same_gun(a: Dictionary, b: Dictionary, now: float) -> bool:
	var g := {}
	for e: Dictionary in evidence: if e.type == "casing" and e.ready <= now and e.data.get("gun", 0) > 0 and e.incident in a.incidents: g[e.data.gun] = true
	for e: Dictionary in evidence: if e.type == "casing" and e.ready <= now and e.incident in b.incidents and g.has(e.data.get("gun", 0)): return true
	return false

func try_link(sim: CitySim, rng: RandomNumberGenerator) -> void:
	for i in cases.size():
		for j in range(i + 1, cases.size()):
			var a: Dictionary = cases[i]; var b: Dictionary = cases[j]
			if a.status != "open" or b.status != "open": continue
			var best := 0.0
			for x: int in a.incidents:
				for y: int in b.incidents: best = maxf(best, similarity(incidents[x], incidents[y], sim))
			# A new body gets everybody's old files out. After a month they go back in the drawer, and the drawer is
			# opened on slow afternoons. Two departments across a bay do not read each other's mail.
			var now := sim.clock.seconds; var fresh: float = minf(now - _newest(a), now - _newest(b)) / 86400.0
			var chance: float = smoothstep(.42, .95, best) * detective.skill * (.46 if fresh < 30.0 else .014) * (2.0 if a.serial or b.serial else 1.0)
			if _side(a) != _side(b) and not (a.serial or b.serial): chance *= .3
			if _same_gun(a, b, now): chance = maxf(chance, .55 if _side(a) == _side(b) else .22)
			if rng.randf() < chance:
				var years_old := fresh > 30.0 or absf(_newest(a) - _newest(b)) > 120.0 * 86400.0
				if years_old and sim.media.stage >= 1: var v: Npc = sim.people[incidents[b.incidents[0]].victim]; sim.media.report("linked_old", {"name": v.name, "area": CityMap.area_at(incidents[b.incidents[0]].pos)})
				a.cold = false
				for y: int in b.incidents: a.incidents.append(y); incidents[y].case = a.id
				b.status = "merged"
				a.trail.append({"evidence": -1, "attr": "link", "text": "Linked incident %s to case %d (shared features %.2f)" % [str(b.incidents), a.id, best], "time": sim.clock.seconds})
				for e: Dictionary in evidence: if e.used and e.incident in b.incidents: absorb(a, e, sim)
				if a.incidents.size() >= 3 and not a.serial:
					a.serial = true
					sim.emit("SERIAL", Vector3.ZERO, {"case": a.id})

## Bayesian update of one case from one piece of evidence.
func absorb(c: Dictionary, e: Dictionary, sim: CitySim) -> void:
	var seen: Dictionary = e.data.get("attrs", {})
	for a: String in seen:
		if a == "face":
			if c.sketch.is_empty() or seen.face[1] > c.sketch.conf: c.sketch = {"face": seen.face[0], "conf": seen.face[1], "evidence": e.id}
			continue
		var value: int = seen[a][0]
		var p_right: float = clampf(.30 + .70 * seen[a][1] * e.quality, 1.0 / Senses.ATTRS[a].size() + .02, .93)
		var bel: Array = c.beliefs[a]; var n := bel.size(); var total := 0.0
		var before := bel.find(bel.max())
		for k in n:
			var like := p_right if k == value else (1.0 - p_right) / (n - 1)
			if Senses.BINS.has(a) and absi(k - value) == 1: like *= 1.5
			# Witnesses share the same scene, light and gossip, so statements are not independent proof.
			bel[k] *= pow(like, .55); total += bel[k]
		for k in n: bel[k] = maxf(bel[k] / total, .03)
		var after := bel.find(bel.max())
		c.trail.append({"evidence": e.id, "attr": a, "text": "%s: %s says %s (weight %.2f)%s" % [a, e.source, Senses.ATTRS[a][value], p_right, "" if before == after else ", now favours " + Senses.ATTRS[a][after]], "time": sim.clock.seconds})
	c.home[0] += e.pos.x; c.home[1] += e.pos.z; c.home[2] += 1.0
	e.used = true

## Log-odds that a given person fits the case, for everybody at once. Key: npc id, or -1 for the player.
func fits(c: Dictionary, keys: Array, sim: CitySim) -> Dictionary:
	var out := {}; var table := {}; var at: Vector2; var placed: bool = c.home[2] > 0.0; var by := {}; var tips := {}; var stains := []; var lifted := []; var tools := 0.0; var steps := []; var mine := 0.0
	if placed: at = Vector2(c.home[0], c.home[1]) / c.home[2]
	for a: String in Senses.ATTRS:  # clothes change daily and cars can be borrowed, so they count for less against a person
		var w: float = {"top": .25, "car": .45}.get(a, 1.0); var bel: Array = c.beliefs[a]; table[a] = bel.map(func(x: float) -> float: return w * log(x * bel.size()))
	for e: Dictionary in _about(c, sim):
		match e.type:
			"blood": if e.data.has("abo"): stains.append(e)
			"print": lifted.append(e)
			"tool": tools += .9 * e.quality
			"footprint": if e.data.has("pair"): steps.append(e)
			"casing":
				if e.data.get("gun", 0) in guns: mine += 9.0 * e.quality
				elif sim.player.items.get("pistol", 0) > 0 or sim.player.records.any(func(q: Dictionary) -> bool: return q.what == "pistol"): mine += .8 * e.quality
			"object": mine += e.quality * ((1.8 if e.data.get("outfit", "") in sim.player.closet else 0.0) if e.data.get("outfit", "") != "" else .7 if e.data.has("owner") else 0.0)
			"named":
				if e.data.get("tip", false): tips[e.data.who] = tips.get(e.data.who, 0.0) + 3.2 * e.quality
				else: by[e.data.who] = by.get(e.data.who, 0.0) + 7.0 * e.quality
			"field": by[e.data.who] = by.get(e.data.who, 0.0) + 2.4 * e.quality
			"record": by[e.data.who] = by.get(e.data.who, 0.0) + 2.0 * e.quality
	var new_test: bool = sim.clock.date().year >= 1989; var names: Array = table.keys(); var rows: Array = table.values(); var n := names.size()
	for key: int in keys:
		var look: Dictionary = sim.player.attrs() if key < 0 else sim.people[key].attrs; var s := 0.0; var filed := printed.has(str(key))
		for i in n: s += rows[i][look[names[i]]]
		if placed:
			var hb: int = sim.player.home if key < 0 else sim.people[key].home; var home: Vector3 = sim.map.buildings[hb].door if hb >= 0 else sim.home_pos(key)
			s += .8 * (1.0 - smoothstep(60.0, 260.0, Vector2(home.x, home.z).distance_to(at))) - .3
		if not stains.is_empty():
			var type: String = sim.player.blood_type if key < 0 else sim.people[key].blood_type
			for e: Dictionary in stains: s += e.quality * ((10.0 if e.data.owner == key else -4.0) if new_test and filed else 1.4 if type == e.data.abo else -3.5)
		if filed: for e: Dictionary in lifted: s += e.quality * (9.0 if e.data.owner == key else -.6)
		if key < 0 and sim.player.items.get("hammer", 0) > 0: s += tools
		if key < 0: s += mine
		if not steps.is_empty():
			var ten: bool = key < 0 or sim.people[key].sex == 0 and Unease.mark(key, 81) < .17; var k := 0.0
			for e: Dictionary in steps: k += e.quality * ((5.0 if key < 0 and e.data.pair in soles else .8) if ten else -1.6)
			s += clampf(k, -2.2, 5.0)
		s += by.get(key, 0.0) + 5.0 * (1.0 - exp(-tips.get(key, 0.0) / 5.0))  # the tenth caller adds less than the first
		if cleared.has(str(key)): s -= 3.0
		if key < 0: s -= .7 * minf(watched_clean, 2.0)
		s += c.get("lean", {}).get(str(key), 0.0)
		out[key] = s
	return out

static func last_day(sim: CitySim) -> int: return sim.clock.day_index()

func _about(c: Dictionary, sim: CitySim) -> Array:
	return evidence.filter(func(e: Dictionary) -> bool: return e.incident in c.incidents and e.ready <= sim.clock.seconds and e.type in ["blood", "print", "tool", "named", "field", "record", "footprint", "casing", "object"])

func rank(c: Dictionary, sim: CitySim) -> Array:
	var sign := "%d/%d/%d/%d/%d/%d" % [soles.size() + 10 * guns.size() + sim.player.closet.size() * 100, c.trail.size(), _about(c, sim).size(), cleared.size(), printed.size(), last_day(sim) / 10]
	if c.get("ranked", ["", []])[0] == sign: return c.ranked[1]
	var keys := [-1]; var list := []
	for n in sim.people: if n.alive and not n.gone and n.job != "tourist": keys.append(n.id)
	var sc := fits(c, keys, sim); for k: int in sc: list.append([k, sc[k]])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
	# Softmax against an "unknown outsider" who fits moderately well.
	var total := exp(4.6)
	for x: Array in list: total += exp(x[1])
	for x: Array in list: x.append(exp(x[1]) / total)
	c.ranked = [sign, list.slice(0, 40)]
	return c.ranked[1]

## Somebody new, who has no favourites yet and reads every page. What was believed is loosened; what was found is not.
func hand_over(sim: CitySim) -> void:
	detective = {"full": "Walter Kinney", "skill": .74, "since": sim.clock.seconds}; bicycles = sim.clock.day_index(); mistaken = mini(mistaken, 1); hours_free = 12.0
	for c in cases:
		if c.has("lean"): c.lean = {}; c.erase("ranked")
		if c.status == "open": c.cold = false
	cleared.erase("-1")

## One hour of detective work.
func hour(sim: CitySim, rng: RandomNumberGenerator) -> void:
	var now := sim.clock.seconds
	var h := sim.clock.hour()
	for e: Dictionary in evidence:
		if e.used or e.ready > now or incidents[e.incident].reported < 0.0: continue
		assign_case(e.incident, sim)
		absorb(case_of(e.incident), e, sim)
		sim.emit("LEAD", e.pos, {"evidence": e.id})
	if h < 8.0 or h > 20.0: return
	if int(h) == 14: try_link(sim, rng)
	var serial := false
	for c in cases: if c.serial: serial = true
	hours_free = minf(24.0, hours_free) + (1.0 + (1.5 if serial else 0.0) + sim.media.pressure * .8)
	for c: Dictionary in cases:
		if c.status != "open": continue
		if c.cold and rng.randf() > .04: continue
		if not c.cold and now - _newest(c) > (100.0 if c.serial else 38.0) * 86400.0 and rng.randf() < .01:
			c.cold = true; var v: int = incidents[c.incidents[0]].victim
			if v >= 0 and rng.randf() < .5: sim.media.report("cold", {"name": sim.people[v].name})
			continue
		if hours_free >= 3.0 and rng.randf() < .35:
			hours_free -= 3.0
			_canvass(c, sim, rng)
		if not c.trail.is_empty() and hours_free >= 2.0 and rng.randf() < .14 + .1 * float(c.serial):
			hours_free -= 2.0
			_consider(c, sim, rng)

## Door to door near a scene. Statements come only from what neighbours actually hold in memory.
func _canvass(c: Dictionary, sim: CitySim, rng: RandomNumberGenerator) -> void:
	var inc: Dictionary = incidents[c.incidents[rng.randi() % c.incidents.size()]]
	var asked := 0
	for n in sim.people:
		if asked > 14: break
		if not n.alive or n.gone or n.home < 0 or sim.map.buildings[n.home].door.distance_squared_to(CityMap.ground(inc.pos)) > 25000.0 or sim.home_pos(n.id).distance_to(inc.pos) > 95.0 or rng.randf() > .4: continue
		asked += 1
		sim.take_statement(n, inc.id, "canvass")

func _consider(c: Dictionary, sim: CitySim, rng: RandomNumberGenerator) -> void:
	var list := rank(c, sim)
	c.suspects = list.slice(0, 5)
	var top: Array = list[0]
	for o: Dictionary in orders: if o.who == top[0]: return
	var seen := 0
	for i: Dictionary in interviews: if i.who == top[0]: seen += 1
	var threshold := .30 - .12 * minf(sim.media.pressure, 1.0)
	# They bring people in. Anyone near the top of the list will do for a first talk, more of them when the papers are shouting.
	if rng.randf() < .30 + .35 * minf(sim.media.pressure, 1.0):
		for x: Array in list.slice(0, 6):
			if x[0] < 0 or x[2] < .035 or printed.has(str(x[0])) or orders.any(func(o: Dictionary) -> bool: return o.who == x[0]): continue
			orders.append({"kind": "interview", "who": x[0], "at": sim.clock.seconds + rng.randf_range(2.0, 14.0) * 3600.0, "case": c.id}); break
	# And once they have settled on somebody, everything starts to point that way.
	if top[0] >= 0 and seen > 0 and not cleared.has(str(top[0])): _lean(c, top[0], .30 * minf(sim.media.pressure, 1.2))
	if top[0] < 0 and seen > 0 and top[2] > threshold * .8 and not sim.shadow.on: sim.shadow.begin(sim, c.id)
	if top[0] < 0 and seen in [1, 2] and top[2] > threshold * 1.25 and sim.clock.seconds - interviews.filter(func(i: Dictionary) -> bool: return i.who == -1)[-1].time > (9.0 + 12.0 * seen) * 86400.0:
		orders.append({"kind": "interview", "who": -1, "at": sim.clock.seconds + rng.randf_range(2.0, 14.0) * 3600.0, "case": c.id}); return
	if top[2] > threshold and seen == 0:
		orders.append({"kind": "interview", "who": top[0], "at": sim.clock.seconds + rng.randf_range(2.0, 14.0) * 3600.0, "case": c.id})
	elif top[2] > minf(.97, .80 - .22 * minf(sim.media.pressure, 1.0) + .07 * mistaken) and seen > 0 and (top[0] < 0 or sim.clock.seconds - last_arrest > 40.0 * 86400.0):
		orders.append({"kind": "arrest", "who": top[0], "at": sim.clock.seconds + rng.randf_range(3.0, 20.0) * 3600.0, "case": c.id})

## Orders whose time has come. The player's are handed to the game as events.
func run_orders(sim: CitySim, rng: RandomNumberGenerator) -> void:
	for i in range(orders.size() - 1, -1, -1):
		var o: Dictionary = orders[i]
		if o.at > sim.clock.seconds: continue
		if o.who < 0:
			if o.get("sent", false): continue
			o.sent = true
			sim.emit("WARRANT" if o.kind == "arrest" else "DETECTIVE", sim.home_pos(-1), {"case": o.case})
			continue
		orders.remove_at(i)
		var n := sim.people[o.who]
		if not n.alive or n.gone: continue
		if o.kind == "interview":
			printed[str(n.id)] = true
			interviews.append({"who": n.id, "time": sim.clock.seconds, "result": "questioned"})
			if rng.randf() < .55: cleared[str(n.id)] = true  # a solid alibi
			else: _lean(cases[o.case], n.id, rng.randf_range(.4, 1.3) + .6 * minf(sim.media.pressure, 1.2))  # was home alone, and sweated
		else:
			last_arrest = sim.clock.seconds; arrested = n.id; n.in_custody = true; n.hidden = true
			cases[o.case].status = "charged"
			sim.emit("ARREST", n.pos, {"who": n.id, "case": o.case})

## New violence while someone sits in a cell clears them.
func new_violence(sim: CitySim) -> void:
	if arrested >= 0:
		var n := sim.people[arrested]
		n.in_custody = false; n.hidden = false; cleared[str(arrested)] = true
		for c in cases: if c.status == "charged": c.status = "open"
		sim.emit("RELEASED", n.pos, {"who": n.id})
		arrested = -2; mistaken += 1

## How far they have talked themselves into somebody.
func _lean(c: Dictionary, who: int, by: float) -> void:
	if not c.has("lean"): c.lean = {}
	c.lean[str(who)] = minf(2.6, c.lean.get(str(who), 0.0) + by); c.erase("ranked")

func describe(c: Dictionary) -> String:
	var bits := []
	for a in ["sex", "height", "build", "hair", "beard", "glasses"]:
		var bel: Array = c.beliefs[a]
		var top: float = bel.max()
		if top > 1.0 / bel.size() + .20: bits.append(Senses.ATTRS[a][bel.find(top)])
	return ", ".join(bits) if bits else "no useful description"
