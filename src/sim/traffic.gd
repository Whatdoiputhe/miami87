class_name Traffic
extends RefCounted
## Cars on a lane graph. Following uses the Intelligent Driver Model, lane choice uses MOBIL,
## and signals run on fixed timing. Nobody enters a junction they cannot clear.

const CYCLE := 38.0
var lanes: Array = []       ## {a, b, len, node, from, axis, dir, speed, sib, next: [connector index], cars: []}
var links: Array = []       ## {p0, p1, p2, len, to, kind, node, from, cars: []}
var cars: Array = []
var time := 0.0
var wet := 0.0
var target := 26
var obstacles: Array = []   ## positions of people and cars standing in the road
var next_id := 0
var at_node := {}          ## connectors through each junction
var into := {}             ## lanes arriving at each junction
var centre := Vector3.ZERO ## cars only exist around here: far streets are empty until somebody looks
const NEAR := 150.0
const FAR := 330.0
var worst_wait := 0.0
const TYPES := ["sedan", "sedan", "wagon", "coupe", "pickup", "taxi", "van", "compact"]

func setup() -> void:
	var by_from := {}
	var add := func(a: Vector3, b: Vector3, from: int, to: int, axis: int, dir: int, v: float, outer: bool) -> int:
		var id := lanes.size()
		lanes.append({"a": a, "b": b, "len": a.distance_to(b), "node": to, "from": from, "axis": axis, "dir": dir, "speed": v, "sib": -1, "next": [], "cars": [], "outer": outer})
		if from >= 0: by_from.get_or_add(from, []).append(id)
		if to >= 0: into.get_or_add(to, []).append(id)
		return id
	var r := CityMap.roads()
	for s: Dictionary in r.spans:
		if s.axis == 0:
			var stop := CityMap.STREET_W * .5 + 4.6; var z0: float = s.p + (stop if s.from >= 0 else 0.0); var z1: float = s.q - (stop if s.to >= 0 else 0.0); var pair := [[], []]
			for lane: int in s.lanes:
				var off := 1.9 + lane * 3.3
				pair[0].append(add.call(Vector3(s.line - off, 0, z0), Vector3(s.line - off, 0, z1), s.from, s.to, 0, 1, s.speed, lane == 1))
				pair[1].append(add.call(Vector3(s.line + off, 0, z1), Vector3(s.line + off, 0, z0), s.to, s.from, 0, -1, s.speed, lane == 1))
			if s.lanes == 2: for q: Array in pair: lanes[q[0]].sib = q[1]; lanes[q[1]].sib = q[0]
		else:
			var x0: float = s.p + (r.nodes[s.from].w * .5 + 4.6 if s.from >= 0 else 0.0); var x1: float = s.q - r.nodes[s.to].w * .5 - 4.6
			add.call(Vector3(x0, 0, s.line + 2.2), Vector3(x1, 0, s.line + 2.2), s.from, s.to, 1, 1, s.speed, false)
			add.call(Vector3(x1, 0, s.line - 2.2), Vector3(x0, 0, s.line - 2.2), s.to, s.from, 1, -1, s.speed, false)
	for go in lanes.size() * 2:  # the second time round, for a lane left with no way out where its avenue stops at a corner
		var i := go % lanes.size(); var l: Dictionary = lanes[i]; var strict := go < lanes.size()
		if l.node < 0 or not strict and not l.next.is_empty(): continue
		for j: int in by_from[l.node]:
			var m: Dictionary = lanes[j]
			var d0: Vector3 = (l.b - l.a).normalized(); var d1: Vector3 = (m.b - m.a).normalized()
			var dot := d0.dot(d1)
			if dot < -.5: continue
			var kind := "straight"
			if dot < .5: kind = "right" if d0.cross(d1).y < 0.0 else "left"
			var lateral: Vector3 = m.a - l.b
			if kind == "straight" and absf(lateral.dot(Vector3(d0.z, 0, -d0.x))) > 1.0: continue
			if strict and l.sib >= 0 and ((kind == "left" and l.outer) or (kind == "right" and not l.outer)): continue  # inner lane turns left, outer lane right
			if kind != "straight" and m.sib >= 0 and (m.outer != l.outer if not strict and l.sib >= 0 else (kind == "left") == m.outer): continue
			var mid: Vector3 = l.b + d0 * absf(lateral.dot(d0)) if kind != "straight" else (l.b + m.a) * .5
			var length := 0.0; var prev: Vector3 = l.b
			for t in 10:
				var q := _bez(l.b, mid, m.a, (t + 1) / 10.0); length += prev.distance_to(q); prev = q
			l.next.append(links.size()); at_node.get_or_add(l.node, []).append(links.size())
			links.append({"p0": l.b, "p1": mid, "p2": m.a, "len": length, "to": j, "kind": kind, "node": l.node, "from": i, "cars": []})

static func _bez(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)

func green(node: int, axis: int) -> int:
	## 2 green, 1 yellow, 0 red
	var t := fposmod(time + (node % 5) * 8.0 + (node / 5) * 5.0, CYCLE)
	if axis == 0: return 2 if t < 17.0 else 1 if t < 20.0 else 0
	return 2 if t >= 21.5 and t < 33.0 else 1 if t >= 33.0 and t < 36.0 else 0

static func idm(v: float, v0: float, gap: float, dv: float, headway: float, a := 1.6, b := 2.2, s0 := 2.0) -> float:
	var s := s0 + maxf(0.0, v * headway + v * dv / (2.0 * sqrt(a * b)))
	return a * (1.0 - pow(v / maxf(v0, .1), 4.0) - pow(s / maxf(gap, .1), 2.0))

func place(c: Dictionary) -> void:
	if c.link < 0:
		var l: Dictionary = lanes[c.lane]
		c.pos = l.a.lerp(l.b, c.s / l.len)
		if c.shift > 0.0: c.pos = c.pos.lerp(c.from_pos + (l.b - l.a).normalized() * c.shift_s, c.shift)
		var d: Vector3 = l.b - l.a
		c.heading = lerp_angle(c.heading, atan2(-d.x, -d.z), .3)
	else:
		var k: Dictionary = links[c.link]
		var t: float = clampf(c.s / k.len, 0.0, 1.0)
		c.pos = _bez(k.p0, k.p1, k.p2, t)
		var d := _bez(k.p0, k.p1, k.p2, minf(t + .05, 1.0)) - _bez(k.p0, k.p1, k.p2, maxf(t - .05, 0.0))
		c.heading = lerp_angle(c.heading, atan2(-d.x, -d.z), .4)

## The year's traffic: rounder every autumn.
static func late(year: int) -> float: return clampf(.05 + .08 * (year - 1987), 0.0, .42)
var year := 1987
func _make_of(rng: RandomNumberGenerator) -> String:
	var t: String = TYPES[rng.randi() % TYPES.size()]
	return ["aero", "aero", "minivan"][next_id % 3] if t not in ["taxi", "pickup"] and fposmod(next_id * .618034, 1.0) < late(year) else t

func spawn(rng: RandomNumberGenerator, lane := -1, s := 0.0, drunk_odds := 0.0) -> bool:
	if lane < 0:  # out of sight, but close enough to come by
		for go in 12:
			var i := rng.randi() % lanes.size(); var q: Dictionary = lanes[i]; var at := rng.randf_range(4.0, maxf(5.0, q.len - 16.0)); var d := centre.distance_to(q.a.lerp(q.b, at / q.len))
			if d > NEAR and d < FAR - 40.0: lane = i; s = at; break
		if lane < 0: return false
	var l: Dictionary = lanes[lane]
	for o: Dictionary in l.cars: if absf(o.s - s) < 11.0 + (o.len - 5.2): return false
	var mood: String = ["normal", "normal", "normal", "aggressive", "timid", "elderly"][rng.randi() % 6]
	if rng.randf() < drunk_odds: mood = "drunk"
	var c := {"id": next_id, "lane": lane, "link": -1, "s": s, "v": l.speed * .6, "type": _make_of(rng), "color": rng.randi() % 8, "mood": mood,
		"v0": {"normal": 1.0, "aggressive": 1.18, "timid": .85, "elderly": .72, "drunk": .95}[mood] * rng.randf_range(.94, 1.06), "headway": {"normal": 1.5, "aggressive": 1.0, "timid": 1.9, "elderly": 2.0, "drunk": 1.3}[mood],
		"polite": {"normal": .4, "aggressive": .1, "timid": .7, "elderly": .6, "drunk": .1}[mood], "choice": -1, "wait": 0.0, "pos": l.a, "heading": 0.0, "shift": 0.0, "shift_s": 0.0, "from_pos": l.a, "brake": false, "blink": 0, "len": 5.2}
	next_id += 1
	var d: Vector3 = l.b - l.a
	c.pos = l.a + d.normalized() * s
	c.heading = atan2(-d.x, -d.z)
	_choose(c, rng)
	cars.append(c); l.cars.append(c); _sort(l.cars)
	return true

func _sort(a: Array) -> void:
	a.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.s > y.s)

func _choose(c: Dictionary, rng: RandomNumberGenerator) -> void:
	var l: Dictionary = lanes[c.lane]
	c.choice = -1 if l.next.is_empty() else l.next[rng.randi() % l.next.size()]
	for k: int in l.next: if links[k].kind == "straight" and rng.randf() < .5: c.choice = k
	c.blink = 0 if c.choice < 0 else {"straight": 0, "left": -1, "right": 1}[links[c.choice].kind]

## A bus goes where it says on the front.
func choose_on(c: Dictionary) -> void:
	for k: int in lanes[c.lane].next: if links[k].kind == "straight": c.choice = k; c.blink = 0

func may_enter(c: Dictionary) -> bool:
	var k: Dictionary = links[c.choice]; var l: Dictionary = lanes[c.lane]
	var g := green(k.node, l.axis)
	var to: Dictionary = lanes[k.to]
	if not to.cars.is_empty() and to.cars[-1].s - to.cars[-1].len * .5 < 2.8 + c.len * .5: return false
	if k.cars.size() * 7.0 + 7.0 > k.len + 7.0: return false
	if l.sib >= 0:  # both lanes turn into the one road here: like a zip, whoever is nearer first
		var left: float = l.len - c.s
		for o: Dictionary in lanes[l.sib].cars:
			var off: float = lanes[l.sib].len - o.s
			if off < 45.0 and o.choice >= 0 and links[o.choice].to == k.to and (off < left or off == left and o.id < c.id): return false
	for j: int in at_node[k.node]:  # cars already crossing our path
		var o: Dictionary = links[j]
		if j == c.choice or o.from == c.lane or o.cars.is_empty(): continue
		if o.to == k.to: return false
		if lanes[o.from].axis != l.axis: return false
		if k.kind == "left" and lanes[o.from].dir != l.dir and o.kind != "left": return false
		if o.kind == "left" and lanes[o.from].dir != l.dir and k.kind != "left": return false
	if g == 0:
		if k.kind != "right" or c.v > 1.2 or c.wait < 1.5: return false
		for i: int in into[k.node]:  # right on red, after stopping, into a real gap
			var m: Dictionary = lanes[i]
			if m.axis != l.axis:
				for o: Dictionary in m.cars: if m.len - o.s < 30.0 and o.v > 1.0: return false
		return true
	if g == 1 and l.len - c.s > c.v * c.v / 5.0 + .5: return false
	if k.kind == "left":
		for i: int in into[k.node]:
			var m: Dictionary = lanes[i]
			if m.axis == l.axis and m.dir != l.dir:
				for o: Dictionary in m.cars:
					var away: float = m.len - o.s
					if o.choice >= 0 and links[o.choice].kind != "left" and away < maxf(9.0, o.v * 3.6) and (o.v > .5 or g == 2 and away < 3.0 and o.wait < 1.0): return false
	return true

func step(dt: float, rng: RandomNumberGenerator) -> void:
	time += dt
	if cars.size() < target and rng.randf() < dt * 1.6: spawn(rng)
	var grip := lerpf(1.0, .7, wet)
	for c: Dictionary in cars.duplicate():
		var seg: Dictionary = lanes[c.lane] if c.link < 0 else links[c.link]
		var i: int = seg.cars.find(c)
		var speed_limit: float = lanes[c.lane].speed * c.v0 * (1.0 - .18 * wet)
		if c.link >= 0 and seg.kind != "straight": speed_limit = 5.0
		var gap := 1e3; var dv := 0.0
		if i > 0: gap = seg.cars[i - 1].s - c.s - (c.len + seg.cars[i - 1].len) * .5; dv = c.v - seg.cars[i - 1].v
		else:
			var ahead: Dictionary = {}; var left: float = seg.len - c.s
			if c.link < 0:
				if c.choice >= 0:
					if left < 45.0 and not may_enter(c): gap = left - .6 + 1.4; dv = c.v
					else:
						ahead = links[c.choice]
						if ahead.kind != "straight" and left < 25.0: speed_limit = minf(speed_limit, 5.0 + left * .35)
			else: ahead = lanes[seg.to]
			if not ahead.is_empty() and not ahead.cars.is_empty(): gap = left + ahead.cars[-1].s - (c.len + ahead.cars[-1].len) * .5; dv = c.v - ahead.cars[-1].v
		if c.link >= 0 or seg.len - c.s < 30.0:  # somebody going another way out of the same lane still has a tail in it
			for j: int in lanes[c.lane].next:
				if j == c.link or j == c.choice and c.link < 0: continue
				for o: Dictionary in links[j].cars:
					var d: float = o.s - c.s if c.link >= 0 else seg.len - c.s + o.s
					if d > 0.0 and o.s - o.len * .5 < 7.0 and d - (c.len + o.len) * .5 < gap: gap = maxf(.1, d - (c.len + o.len) * .5); dv = c.v - o.v
		if c.has("halt") and c.halt > c.s - 3.0 and c.halt - c.s + 2.0 < gap: gap = maxf(.2, c.halt - c.s + 2.0); dv = c.v
		var fwd := Vector3(-sin(c.heading), 0, -cos(c.heading)); var nose: float = 3.4 + (c.len - 5.2) * .5
		for o: Vector3 in obstacles:
			var r: Vector3 = o - c.pos
			var f := r.dot(fwd)
			if f > 0.0 and f < 26.0 and absf(r.x * fwd.z - r.z * fwd.x) < 1.7 and f - nose < gap: gap = f - nose; dv = c.v
		var acc := clampf(idm(c.v, speed_limit, gap, dv, c.headway), -7.8 * grip, 2.0)
		if c.link < 0 and c.pos.distance_squared_to(centre) > FAR * FAR: seg.cars.erase(c); cars.erase(c); continue
		if c.mood == "drunk": acc += sin(time * .9 + c.id) * .5
		c.brake = acc < -.6
		c.v = maxf(0.0, c.v + acc * dt)
		c.wait = c.wait + dt if c.v < .3 else 0.0
		worst_wait = maxf(worst_wait, c.wait)
		if c.wait > 32.0 and c.link < 0 and c.choice >= 0 and links[c.choice].kind == "left" and fmod(c.wait, 8.0) < dt:  # nobody lets him across: he goes round the block
			for k: int in seg.next: if links[k].kind != "left": c.choice = k; c.blink = 0 if links[k].kind == "straight" else 1; break
		c.s += c.v * dt
		c.shift = maxf(0.0, c.shift - dt * .7); c.shift_s += c.v * dt
		if c.link < 0 and seg.sib >= 0 and seg.len - c.s > 30.0 and c.shift <= 0.0 and c.type != "bus" and rng.randf() < dt * .8: _mobil(c, acc, gap)
		if c.s >= seg.len:
			seg.cars.erase(c)
			c.s -= seg.len
			if c.link < 0:
				if c.choice < 0: cars.erase(c); continue
				c.link = c.choice; links[c.link].cars.append(c); _sort(links[c.link].cars)
			else:
				c.lane = seg.to; c.link = -1; lanes[c.lane].cars.append(c); _sort(lanes[c.lane].cars); _choose(c, rng); if c.type == "bus": choose_on(c)
		place(c)

## Change lanes when it helps enough and nobody behind has to brake hard.
func _mobil(c: Dictionary, acc: float, _gap: float) -> void:
	var to: Dictionary = lanes[lanes[c.lane].sib]
	var lead := {}; var rear := {}
	for o: Dictionary in to.cars:
		if o.s > c.s: lead = o
		elif rear.is_empty(): rear = o
	var mine := idm(c.v, to.speed * c.v0, lead.s - c.s - c.len if lead else 1e3, c.v - lead.v if lead else 0.0, c.headway)
	if lead and lead.s - c.s < 1.8 + (c.len + lead.len) * .5: return
	var cost := 0.0
	if rear:
		if c.s - rear.s < 2.3 + (c.len + rear.len) * .5: return
		var after := idm(rear.v, to.speed * rear.v0, c.s - rear.s - c.len, rear.v - c.v, rear.headway)
		if after < -2.5: return
		cost = maxf(0.0, -after)
	if mine - acc - c.polite * cost > .25:
		lanes[c.lane].cars.erase(c)
		c.from_pos = c.pos; c.shift = 1.0; c.shift_s = 0.0
		c.lane = lanes[c.lane].sib; to.cars.append(c); _sort(to.cars)
		for k: int in to.next:
			c.choice = k
			if links[k].kind == "straight": break
