class_name CaseFile
extends RefCounted
## The detective: evidence in, beliefs out. Every shift in belief names the evidence behind it.

const LAB_DAYS := {"blood": [3.0, 9.0], "print": [1.0, 4.0], "casing": [4.0, 12.0], "object": [1.0, 5.0], "tool": [2.0, 6.0]}

var detective := {"name": "Det. Alan Reyes", "skill": .62, "stubborn": .5}
var incidents: Array = []   ## {id, kind, time, pos, b, victim, weapon, reported, scene_done, hidden}
var evidence: Array = []    ## {id, type, quality, time, pos, incident, source, data, ready, used, truth}
var cases: Array = []       ## {id, incidents, beliefs, trail, suspects, status, serial}
var interviews: Array = []  ## {who, time, result}
var cleared := {}           ## people ruled out; key as string
var printed := {}           ## whose fingerprints are on file
var orders: Array = []      ## pending actions: {kind, who, at, case}
var arrested := -2          ## -2 nobody, -1 the player, else npc id
var hours_free := 0.0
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
	var c := {"id": cases.size(), "incidents": [incident], "beliefs": flat(), "trail": [], "suspects": [], "status": "open", "serial": false, "home": [0.0, 0.0, 0.0], "sketch": {}, "opened": sim.clock.seconds}
	cases.append(c)
	inc.case = c.id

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
	s += .16 * (1.0 - smoothstep(30.0, 160.0, a.pos.distance_to(b.pos)))
	if (a.b >= 0) == (b.b >= 0): s += .06
	s += .10 * (1.0 - smoothstep(3.0, 21.0, absf(a.time - b.time) / 86400.0))
	return s

func try_link(sim: CitySim, rng: RandomNumberGenerator) -> void:
	for i in cases.size():
		for j in range(i + 1, cases.size()):
			var a: Dictionary = cases[i]; var b: Dictionary = cases[j]
			if a.status != "open" or b.status != "open": continue
			var best := 0.0
			for x: int in a.incidents:
				for y: int in b.incidents: best = maxf(best, similarity(incidents[x], incidents[y], sim))
			if rng.randf() < smoothstep(.42, .95, best) * detective.skill * .22:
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

## Log-odds that a given person fits the case. key: npc id, or -1 for the player.
func fit(c: Dictionary, key: int, sim: CitySim) -> float:
	var at: Dictionary = sim.player.attrs() if key < 0 else sim.people[key].attrs
	var s := 0.0
	for a: String in Senses.ATTRS:
		var bel: Array = c.beliefs[a]
		# Clothes change daily and cars can be borrowed, so they count for less against a person.
		var w: float = {"top": .25, "car": .45}.get(a, 1.0)
		s += w * log(bel[at[a]] * bel.size())
	if c.home[2] > 0.0:
		var home := sim.home_pos(key)
		var d := Vector2(home.x, home.z).distance_to(Vector2(c.home[0], c.home[1]) / c.home[2])
		s += .8 * (1.0 - smoothstep(60.0, 260.0, d)) - .3
	for e: Dictionary in evidence:
		if not e.incident in c.incidents or e.ready > sim.clock.seconds: continue
		match e.type:
			"blood":
				if e.data.has("abo"):
					var t: String = sim.player.blood_type if key < 0 else sim.people[key].blood_type
					s += e.quality * (1.4 if t == e.data.abo else -3.5)
			"print":
				if printed.has(str(key)): s += e.quality * (9.0 if e.data.owner == key else -.6)
			"tool":
				if key < 0 and sim.player.items.get("hammer", 0) > 0: s += .9 * e.quality
			"named":
				if e.data.who == key: s += 7.0 * e.quality
			"field":
				if e.data.who == key: s += 2.4 * e.quality
			"record":
				if e.data.who == key: s += 2.0 * e.quality
	if cleared.has(str(key)): s -= 3.0
	return s

func rank(c: Dictionary, sim: CitySim) -> Array:
	var list := []
	for n in sim.people:
		if n.alive and not n.gone and n.job != "tourist": list.append([n.id, fit(c, n.id, sim)])
	list.append([-1, fit(c, -1, sim)])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
	# Softmax against an "unknown outsider" who fits moderately well.
	var total := exp(4.6)
	for x: Array in list: total += exp(x[1])
	for x: Array in list: x.append(exp(x[1]) / total)
	return list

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
	try_link(sim, rng)
	var serial := false
	for c in cases: if c.serial: serial = true
	hours_free += (1.0 + (1.5 if serial else 0.0) + sim.media.pressure * .8)
	for c: Dictionary in cases:
		if c.status != "open": continue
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
		if not n.alive or n.gone or sim.home_pos(n.id).distance_to(inc.pos) > 95.0 or rng.randf() > .4: continue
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
	if top[2] > threshold and seen == 0:
		orders.append({"kind": "interview", "who": top[0], "at": sim.clock.seconds + rng.randf_range(2.0, 14.0) * 3600.0, "case": c.id})
	elif top[2] > .80 - .22 * minf(sim.media.pressure, 1.0) and seen > 0:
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
			if rng.randf() < .5: cleared[str(n.id)] = true  # a solid alibi
		else:
			arrested = n.id; n.in_custody = true; n.hidden = true
			cases[o.case].status = "charged"
			sim.emit("ARREST", n.pos, {"who": n.id, "case": o.case})

## New violence while someone sits in a cell clears them.
func new_violence(sim: CitySim) -> void:
	if arrested >= 0:
		var n := sim.people[arrested]
		n.in_custody = false; n.hidden = false; cleared[str(arrested)] = true
		for c in cases: if c.status == "charged": c.status = "open"
		sim.emit("RELEASED", n.pos, {"who": n.id})
		arrested = -2

func describe(c: Dictionary) -> String:
	var bits := []
	for a in ["sex", "height", "build", "hair", "beard", "glasses"]:
		var bel: Array = c.beliefs[a]
		var top: float = bel.max()
		if top > 1.0 / bel.size() + .20: bits.append(Senses.ATTRS[a][bel.find(top)])
	return ", ".join(bits) if bits else "no useful description"
