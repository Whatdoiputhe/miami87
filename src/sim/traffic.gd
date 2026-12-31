class_name Traffic
extends RefCounted
## Cars on a lane graph. Following uses the Intelligent Driver Model, lane choice uses MOBIL,
## and signals run on fixed timing. Nobody enters a junction they cannot clear.
## Some cars are driven by somebody in the story (police, an ambulance): they have a key, a goal and a plan of lanes to it,
## and are otherwise in the same traffic. lat is how far a car is out of the middle of its lane, to the kerb (+) or to the
## centre line (-): that is how people pull over for a siren and go round whatever is stopped in the road.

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
		lanes.append({"a": a, "b": b, "len": a.distance_to(b), "node": to, "from": from, "axis": axis, "dir": dir, "speed": v, "sib": -1, "next": [], "cars": [], "outer": outer, "off": 0.0, "half": 4.5, "room": 0.0, "opp": [], "stuck": [], "yield": [0.0, -1.0]})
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
			var wide := 6.0; for a in CityMap.AVENUES: if absf(a.x - s.line) < .1: wide = a.w * .5
			for side in 2: for k: int in s.lanes: var l: Dictionary = lanes[pair[side][k]]; l.off = 1.9 + k * 3.3; l.half = wide; l.opp = pair[1 - side]; l.room = clampf(wide - 1.05 - l.off, 0.0, 1.1) if s.lanes == 2 and k == 1 else .9 if s.lanes == 2 else clampf(wide - 2.05 - .97 - l.off, 0.0, 1.1)
		else:
			var x0: float = s.p + (r.nodes[s.from].w * .5 + 4.6 if s.from >= 0 else 0.0); var x1: float = s.q - r.nodes[s.to].w * .5 - 4.6
			add.call(Vector3(x0, 0, s.line + 2.2), Vector3(x1, 0, s.line + 2.2), s.from, s.to, 1, 1, s.speed, false)
			add.call(Vector3(x1, 0, s.line - 2.2), Vector3(x0, 0, s.line - 2.2), s.to, s.from, 1, -1, s.speed, false)
			for k in 2: var l: Dictionary = lanes[lanes.size() - 1 - k]; l.off = 2.2; l.half = CityMap.STREET_W * .5; l.room = 1.2; l.opp = [lanes.size() - 2 + k]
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

	for hot in 2:
		var n := AStar2D.new(); nets.append(n)
		for i in lanes.size(): n.add_point(i, Vector2(lanes[i].a.x, lanes[i].a.z))
		for i in lanes.size():
			for l: Dictionary in ([lanes[i]] if lanes[i].sib < 0 else [lanes[i], lanes[lanes[i].sib]]): for k: int in l.next: n.connect_points(i, links[k].to, false)
			if hot and lanes[i].len > 44.0: n.connect_points(i, lanes[i].opp[-1], false)

var nets: Array[AStar2D] = []   ## which lane leads to which; the second one allows turning round in the road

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
		var d: Vector3 = l.b - l.a; if c.lat != 0.0: c.pos += Vector3(-d.z, 0, d.x) / l.len * c.lat
		c.heading = lerp_angle(c.heading, atan2(-d.x, -d.z) - atan2(c.lat_v, maxf(c.v, 1.0)), .3)
	else:
		var k: Dictionary = links[c.link]
		var t: float = clampf(c.s / k.len, 0.0, 1.0)
		c.pos = _bez(k.p0, k.p1, k.p2, t)
		var d := _bez(k.p0, k.p1, k.p2, minf(t + .05, 1.0)) - _bez(k.p0, k.p1, k.p2, maxf(t - .05, 0.0))
		if c.lat != 0.0: c.pos += Vector3(-d.z, 0, d.x).normalized() * c.lat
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
	var spot: Vector3 = l.a.lerp(l.b, s / l.len); for o: Dictionary in cars: if (o.link >= 0 or absf(o.lat) > .9) and o.pos.distance_squared_to(spot) < 64.0: return false  # nor on top of somebody changing lane
	var mood: String = ["normal", "normal", "normal", "aggressive", "timid", "elderly"][rng.randi() % 6]
	if rng.randf() < drunk_odds: mood = "drunk"
	var c := {"id": next_id, "lane": lane, "link": -1, "s": s, "v": l.speed * .6, "type": _make_of(rng), "color": rng.randi() % 8, "mood": mood,
		"v0": {"normal": 1.0, "aggressive": 1.18, "timid": .85, "elderly": .72, "drunk": .95}[mood] * rng.randf_range(.94, 1.06), "headway": {"normal": 1.5, "aggressive": 1.0, "timid": 1.9, "elderly": 2.0, "drunk": 1.3}[mood],
		"polite": {"normal": .4, "aggressive": .1, "timid": .7, "elderly": .6, "drunk": .1}[mood], "choice": -1, "wait": 0.0, "pos": l.a, "heading": 0.0, "shift": 0.0, "shift_s": 0.0, "from_pos": l.a, "brake": false, "blink": 0, "len": 5.2, "lat": 0.0, "lat_to": 0.0, "lat_v": 0.0, "aside": 0.0}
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
	var way: Array = c.get("route", []); var at := way.find(c.lane)
	if at < 0 or at + 1 >= way.size(): return
	for k: int in lanes[c.lane].next: if links[k].to == way[at + 1]: c.choice = k; c.blink = {"straight": 0, "left": -1, "right": 1}[links[k].kind]

func may_enter(c: Dictionary) -> bool:
	var k: Dictionary = links[c.choice]; var l: Dictionary = lanes[c.lane]
	var g := green(k.node, l.axis); if c.get("let", -1.0) > time: g = 2
	var to: Dictionary = lanes[k.to]
	if c.get("hot", false):  # on the siren: through a red, once nobody is in the way
		for j: int in at_node[k.node]: var o: Dictionary = links[j]; if j != c.choice and not o.cars.is_empty() and (lanes[o.from].axis != l.axis or o.kind == "left" or k.kind == "left" or o.to == k.to) and o.from != c.lane: return false
		return to.cars.is_empty() or to.cars[-1].s - to.cars[-1].len * .5 > 3.0 + c.len * .5 or to.cars[-1].lat > .6
	for h: Dictionary in hots:
		if h.id != c.id and h.lane != c.lane and (h.link < 0 and lanes[h.lane].node == k.node and lanes[h.lane].len - h.s < 55.0 or h.link >= 0 and links[h.link].node == k.node): return false
	if c.len > 8.0 and k.kind != "straight" and to.sib >= 0: for o: Dictionary in lanes[to.sib].cars: if o.s < 15.0: return false
	if not to.cars.is_empty() and to.cars[-1].s - to.cars[-1].len * .5 < 2.8 + c.len * .5: return false
	for q: Array in to.stuck: if q[0] < 11.0 and absf(q[1] - to.off) < 1.9: return false
	if k.cars.size() * 7.0 + 7.0 > k.len + 7.0: return false
	if l.sib >= 0 and k.kind != "straight":  # a bus takes the whole corner, and nobody turns beside one
		for j: int in lanes[l.sib].next: for o: Dictionary in links[j].cars: if links[j].kind == k.kind and (c.len > 8.0 or o.len > 8.0): return false
		if c.len > 8.0: for o: Dictionary in lanes[l.sib].cars: if lanes[l.sib].len - o.s < 7.0 and o.v > .5: return false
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
		if k.kind == "left" and lanes[o.from].dir != l.dir : return false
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

var hots: Array = []       ## on the siren, this tick
var odds: Array = []       ## anything not simply keeping to its lane
const SLIP := .32          ## how far across for each metre on
func _slip(c: Dictionary) -> float: return (.55 if c.get("back", -99.0) > time - 10.0 else SLIP) * clampf(6.4 / c.len, .5 if c.v > 3.0 else .85, 1.0)  # full lock, after backing off for it; forty feet of bus takes longer over it
const WIDE := 1.95         ## middle to middle, for two cars to get past each other

func step(dt: float, rng: RandomNumberGenerator) -> void:
	time += dt; hots.clear(); odds.clear(); var plain := 0
	for c: Dictionary in cars:
		if not c.has("key"): plain += 1
		if c.get("hot", false) and not c.get("still", false): hots.append(c)
		if absf(c.lat) > 1.25 or c.has("turn") or c.get("hot", false) or c.link >= 0 and c.wait > 3.0: odds.append(c)
	if plain < target and rng.randf() < dt * 1.6: spawn(rng)
	var grip := lerpf(1.0, .7, wet)
	for c: Dictionary in cars.duplicate():
		if c.has("turn"): _turning(c, dt); continue
		var seg: Dictionary = lanes[c.lane] if c.link < 0 else links[c.link]
		var hot: bool = c.get("hot", false); var mine: bool = c.has("key")
		if mine: _keyed(c, dt); if c.has("turn"): continue
		if mine and c.link < 0: seg = lanes[c.lane]  # it may just have changed
		if c.get("still", false): c.v = 0.0; c.brake = false; c.wait = 0.0; place(c); continue
		var i: int = seg.cars.find(c)
		var speed_limit: float = lanes[c.lane].speed * c.v0 * (1.0 - .18 * wet)
		if hot: speed_limit = minf(19.0, lanes[c.lane].speed * 1.4) * (1.0 - .22 * wet)
		if mine and c.has("vmax"): speed_limit = minf(speed_limit, c.vmax) if not hot else c.vmax * (1.0 - .22 * wet)
		if c.link >= 0 and seg.kind != "straight": speed_limit = minf(speed_limit, 6.5 if hot else 5.0)
		var gap := 1e3; var dv := 0.0; var s0 := 2.0; var lead := {}; c.by = ""
		for j in range(i - 1, -1, -1):
			var o: Dictionary = seg.cars[j]; if _beside(c, o): continue
			gap = o.s - c.s - (c.len + o.len) * .5; dv = c.v - o.v; lead = o; break
		if c.link < 0:
			for q: Array in seg.stuck:  # somebody has left a car standing here
				if q[0] > c.s and absf(q[1] - (seg.off + c.lat)) < WIDE and q[0] - c.s - (c.len + q[2]) * .5 < gap and not _clears(c, q[0] - c.s - (c.len + q[2]) * .5, q[1] - seg.off): gap = q[0] - c.s - (c.len + q[2]) * .5; dv = c.v; lead = {"still": true, "s": q[0], "len": q[2], "lat": q[1] - seg.off, "v": 0.0}
		if lead.is_empty() or c.link < 0 and gap > seg.len - c.s:
			var ahead: Dictionary = {}; var left: float = seg.len - c.s
			if c.link < 0:
				if c.choice >= 0:
					if left < 45.0 and not may_enter(c): c.by = "corner"; gap = minf(gap, left - (1.2 if seg.sib >= 0 and links[c.choice].kind != "straight" else .2) - (c.len - 5.2) * .5); dv = c.v
					else:
						ahead = links[c.choice]
						if ahead.kind != "straight" and left < 25.0: speed_limit = minf(speed_limit, 5.0 + left * .35)
						elif hot and left < 22.0 and green(ahead.node, seg.axis) == 0: speed_limit = minf(speed_limit, 6.0 + left * .3)
			else: ahead = lanes[seg.to]
			if not ahead.is_empty():
				for j in range(ahead.cars.size() - 1, -1, -1):
					var o: Dictionary = ahead.cars[j]; if _beside(c, o): continue
					if left + o.s - (c.len + o.len) * .5 < gap: gap = left + o.s - (c.len + o.len) * .5; dv = c.v - o.v
					break
		if c.link < 0 and not hot and absf(c.lat) > .9: gap = _over(c, seg, gap); if c.by == "between": dv = c.over_dv
		if c.link >= 0 or seg.len - c.s < 30.0:  # somebody going another way out of the same lane still has a tail in it
			for j: int in lanes[c.lane].next:
				if j == c.link: continue
				for o: Dictionary in links[j].cars:
					if j == c.choice and c.link < 0 and _beside(c, o): continue
					var d: float = o.s - c.s if c.link >= 0 else seg.len - c.s + o.s
					if d > 0.0 and o.s - o.len * .5 < 8.4 + absf(c.lat) * 3.0 and d - (c.len + o.len) * .5 < gap: c.by = "tail"; gap = maxf(.1, d - (c.len + o.len) * .5); dv = c.v - o.v
		if c.link < 0 and seg.sib >= 0 and seg.len - c.s < 34.0:  # a bus is swinging round the corner next to him: its tail comes this way
			for j: int in lanes[seg.sib].next:
				if links[j].kind != "straight": for o: Dictionary in links[j].cars: if o.len > 8.0 and o.s < 13.0 and seg.len - c.s - .4 < gap: c.by = "corner"; gap = maxf(.1, seg.len - c.s - .4); dv = c.v
		if c.link < 0 and seg.yield[1] > time and c.get("fair", -1.0) < time:
			var room: float = seg.yield[0] - c.s - c.len * .5; if room > c.v * c.v / 5.0 - .5 and room + 2.0 < gap: c.by = "yield"; gap = maxf(.2, room + 2.0); dv = c.v
		if c.has("round") and c.get("hold_", []): lanes[c.hold_[0]].yield = [c.hold_[1], time + .5]
		if c.has("halt") and c.halt > c.s - 3.0 and c.halt - c.s + 2.0 < gap: gap = maxf(.2, c.halt - c.s + 2.0); dv = c.v
		var fwd := Vector3(-sin(c.heading), 0, -cos(c.heading)); var nose: float = 3.4 + (c.len - 5.2) * .5
		for o: Vector3 in obstacles:
			var r: Vector3 = o - c.pos
			var f := r.dot(fwd)
			if f > 0.0 and f < 26.0 and absf(r.x * fwd.z - r.z * fwd.x) < 1.7 and f - nose < gap: c.by = "somebody"; gap = f - nose; dv = c.v
		for o: Dictionary in odds:
			if o.id == c.id or o.lane == c.lane and o.link == c.link and not o.has("turn"): continue
			var r: Vector3 = o.pos - c.pos; var f := r.dot(fwd); if f <= 0.0 or f > 34.0: continue
			var side := absf(r.x * fwd.z - r.z * fwd.x); var tight := (3.6 if c.link >= 0 or o.lane != c.lane and o.lane != seg.sib and o.lane not in seg.opp else 12.0) if o.has("turn") else 1.85 if not o.get("still", false) else 1.76; var x := 0.0
			if c.link < 0:  # everything between where he is across the road and where he is going to be, not where his nose points this moment
				var run: Vector3 = (seg.b - seg.a) / seg.len; var on := absf(run.dot(Vector3(-sin(o.heading), 0, -cos(o.heading)))) > .8
				if on and o.link < 0: f = r.dot(run); x = r.x * -run.z + r.z * run.x + c.lat; side = maxf(0.0, maxf(minf(c.lat, c.lat_to) - x, x - maxf(c.lat, c.lat_to)))
				if f <= 0.0 or on and o.link < 0 and not c.get("boxed", false) and absf(c.lat_to - x) >= 1.85 and maxf(0.0, WIDE - absf(c.lat - x)) / _slip(c) < f - (c.len + o.len) * .5 - .4: continue  # room to swing out of its way
			if side < tight and f - (c.len + o.len) * .5 < gap:
				c.by = "odd"; gap = f - (c.len + o.len) * .5; dv = c.v + o.v * maxf(0.0, -fwd.dot(Vector3(-sin(o.heading), 0, -cos(o.heading))))
				if o.get("still", false) and c.link < 0 and o.link < 0: lead = {"still": true, "s": c.s + f, "len": o.len, "lat": x, "v": 0.0}
		c.lat_v = 0.0
		if hot:
			gap = _siren(c, seg, gap)
			if c.get("scan_v", 0.0) != 0.0 and gap < 60.0: dv = c.v + c.scan_v
		elif not mine or not c.has("berth"): speed_limit = _aside(c, seg, speed_limit, fwd)
		if not lead.is_empty() and lead.get("still", false) and c.link < 0 and not hot and not c.has("round"): s0 = 7.6 + (c.len - 5.2) * .6; if gap < 26.0: _round(c, seg, lead, gap)  # once he is out he goes on up to it: stopping short would leave him in the wrong lane for good
		if c.has("round") and lead.get("still", false) and c.link < 0 and c.wait > 2.0 and c.lat_to < 0.0 and lead.lat - c.lat_to < WIDE and lead.lat - c.lat_to > WIDE - .8 and seg.off + lead.lat - WIDE - .08 > 1.0 - seg.half:  # the next one stands a little further out than the last
			c.lat_to = lead.lat - WIDE - .08; c.round = maxf(c.round, lead.s + (lead.len + c.len) * .5 + .9)
		if c.has("round") and not c.has("retreat") and c.wait > 10.0 and c.by in ["odd", "between"] and c.lat < -.3 and c.link < 0: c["retreat"] = 0.0
		if c.has("retreat") and _retreat(c, seg, i, dt): continue
		if c.has("round") and (c.link >= 0 or c.s > c.round or c.wait > 8.0 and time > c.get("round_at", 0.0) + 8.0 and c.s + c.len * .5 < c.get("round_from", -1.0) - 2.0): c.erase("round"); c.lat_to = 0.0  # past it, or not there yet and somebody has filled the gap
		if s0 > 6.0 and seg.sib >= 0 and c.link < 0 and (mine or c.type == "bus") and c.wait > 1.5 and _other_lane(c, seg, lead, gap): place(c); continue
		c["gap"] = gap; var over: bool = absf(c.lat - c.lat_to) > .001; c["boxed"] = over and not _room_beside(c, seg)
		if c.boxed and (c.lat < -1.0 or c.lat > .5) and not c.has("round") and not hot: speed_limit = minf(speed_limit, 1.5)  # somebody alongside where he wants to be: he drops in behind
		if over and not c.boxed: var was: float = c.lat; c.lat = move_toward(c.lat, c.lat_to, clampf(c.v * _lean(c, seg), 0.0, 2.6) * dt); c.lat_v = (c.lat - was) / dt
		var acc := clampf(idm(c.v, speed_limit, gap, dv, c.headway, 2.6 if hot else 1.6, 2.2, s0), -7.8 * grip, 3.0 if hot else 2.0)
		if c.link < 0 and not mine and c.pos.distance_squared_to(centre) > FAR * FAR: seg.cars.erase(c); cars.erase(c); continue
		if c.mood == "drunk": acc += sin(time * .9 + c.id) * .5
		if c.link < 0 and c.wait > 5.0 and gap < s0 - .2 - (0.0 if s0 > 6.0 else -5.6) and lead.get("still", false) and (not c.has("round") or c.lat > c.lat_to and maxf(0.0, WIDE - absf(c.lat - lead.lat)) / _slip(c) > gap - .4) and c.s > 4.0:  # too close to get round it: back a little, or show whoever is behind that he would
			c["back"] = time
			if _behind(c, seg, i, 1.2): c.s -= .9 * dt; _sort(seg.cars); c.v = 0.0; c.wait += dt; place(c); continue
		if c.link < 0 and c.s > 4.0 and (c.by in ["odd", "between"] and c.wait > 4.0 and gap < 6.4 and absf(c.lat - c.lat_to) > .3 or lead.get("back", -1.0) > time - .3 and gap < 2.4) and _behind(c, seg, i, .7):  # nose to nose: somebody has to give some road back
			c["back"] = time; c.s -= .9 * dt; _sort(seg.cars); c.v = 0.0; c.wait += dt; place(c); continue
		c.brake = acc < -.6
		c.v = maxf(0.0, c.v + acc * dt)
		c.wait = c.wait + dt if c.v < .3 else 0.0; if c.by == "yield" and c.wait > 16.0: c["fair"] = time + 12.0  # he has been let out, and has not come: that is as long as anybody waits
		if not mine and c.aside < time and not c.has("stood"): worst_wait = maxf(worst_wait, c.wait)
		if c.wait > 32.0 and not (c.has("berth") or c.has("merge") or c.has("uturn")) and c.link < 0 and c.choice >= 0 and links[c.choice].kind == "left" and fmod(c.wait, 8.0) < dt:  # nobody lets him across: he goes round the block
			for k: int in seg.next: if links[k].kind != "left": c.choice = k; c.blink = 0 if links[k].kind == "straight" else 1; break
		c.s += c.v * dt
		if i > 0 and c.s > seg.cars[i - 1].s: _sort(seg.cars)
		c.shift = maxf(0.0, c.shift - dt * .7); c.shift_s += c.v * dt
		if c.link < 0 and seg.sib >= 0 and seg.len - c.s > 30.0 and c.shift <= 0.0 and c.type != "bus" and not mine and c.lat == 0.0 and rng.randf() < dt * (.8 if s0 < 6.0 else 3.0): _mobil(c, acc, gap)
		if c.s >= seg.len:
			seg.cars.erase(c)
			c.s -= seg.len
			if c.link < 0:
				if c.choice < 0: cars.erase(c); continue
				c.link = c.choice; links[c.link].cars.append(c); _sort(links[c.link].cars)
			else:
				c.lane = seg.to; c.link = -1; lanes[c.lane].cars.append(c); _sort(lanes[c.lane].cars); _choose(c, rng); if c.type == "bus": choose_on(c)
				if mine: _steer(c)
		place(c)

## How sharply he can steer across with somebody alongside: the back corner swings out as far as the front one goes in.
func _lean(c: Dictionary, l: Dictionary) -> float:
	var most := _slip(c); if c.link >= 0: return most
	var x: float = l.off + c.lat
	for j: int in [c.lane] + ([l.sib] if l.sib >= 0 else []) + l.opp:
		var m: Dictionary = lanes[j]; var with: bool = j == c.lane or j == l.sib
		for o: Dictionary in m.cars:
			if o.id != c.id: most = minf(most, _swing(c, (o.s if with else m.len - o.s) - c.s, (m.off + o.lat if with else -m.off - o.lat) - x, o.len, absf(o.lat_v) / maxf(o.v, 1.0) * o.len * .5))
	for q: Array in l.stuck: most = minf(most, _swing(c, q[0] - c.s, q[1] - x, q[2]))
	return most
func _swing(c: Dictionary, ds: float, dx: float, length: float, his := 0.0) -> float:
	if absf(ds) > (c.len + length) * .5 + .8: return 1.0
	if dx * (c.lat_to - c.lat) > 0.0 and ds + length * .5 < -.3 or dx * (c.lat_to - c.lat) < 0.0 and ds - length * .5 > .3: return 1.0  # behind the nose that goes in, or ahead of the tail that comes out
	return maxf(.05, (absf(dx) - his - 1.84) / (c.len * .5))

## Is the road clear for this far behind him?
func _behind(c: Dictionary, seg: Dictionary, i: int, room: float) -> bool:
	for k in range(i + 1, seg.cars.size()):
		var o: Dictionary = seg.cars[k]; if absf(o.lat - c.lat) >= 1.8: continue
		return c.s - o.s > (c.len + o.len) * .5 + room
	return true

## Out on the wrong side and facing somebody who cannot move either: he goes back the way he came, and lets them through first.
func _retreat(c: Dictionary, seg: Dictionary, i: int, dt: float) -> bool:
	c["retreat"] += dt; c["back"] = time
	if c.link < 0 and c.s > 4.0 and c.retreat < 40.0 and not (c.s + c.len * .5 < c.get("round_from", 0.0) - 1.0 and absf(c.lat) < .05):
		if _behind(c, seg, i, .8):
			c.s -= 1.1 * dt; if i + 1 < seg.cars.size() and seg.cars[i + 1].s > c.s: _sort(seg.cars)
			if c.s + c.len * .5 < c.get("round_from", 0.0) - .3: c.lat = move_toward(c.lat, 0.0, .45 * dt)
		c.v = 0.0; c.lat_v = 0.0; c.wait += dt; place(c); return true
	c.erase("retreat"); c.erase("round"); c.lat_to = 0.0; c["calm"] = time + 8.0 + fposmod(c.id * .618, 1.0) * 10.0; return false

## Out of his lane: whoever is ahead in the one he is over is in the way as well, going his way or coming.
func _over(c: Dictionary, l: Dictionary, gap: float) -> float:
	for j: int in ([l.sib] if l.sib >= 0 else []) + l.opp:
		var m: Dictionary = lanes[j]; var with: bool = j == l.sib
		for o: Dictionary in m.cars:
			var d: float = (o.s if with else m.len - o.s) - c.s; if d <= 0.0 or d > 40.0: continue
			var x: float = (m.off + o.lat if with else -m.off - o.lat) - l.off; var clear: float = d - (c.len + o.len) * .5
			if clear >= gap or absf(x - c.lat) >= 1.85: continue
			if not c.get("boxed", false) and absf(c.lat_to - x) >= 1.84 and (WIDE - absf(x - c.lat)) / _slip(c) < clear - .4: continue
			c.by = "between"; gap = maxf(.1, clear); c["over_dv"] = c.v - o.v if with else c.v + o.v
	return gap

## Nobody comes across on top of whoever is alongside.
func _room_beside(c: Dictionary, l: Dictionary) -> bool:
	var way := signf(c.lat_to - c.lat); var x: float = c.lat + (l.off if c.link < 0 else 0.0)
	var near := func(ds: float, ox: float, length: float) -> bool: return absf(ds) < (c.len + length) * .5 + .7 and (ox - x) * way > 0.0 and absf(ox - x) < WIDE + .7 and absf(ox - x - c.lat_to + c.lat) < 1.84
	for o: Dictionary in l.cars: if o.id != c.id and near.call(o.s - c.s, o.lat + (l.off if c.link < 0 else 0.0), o.len): return false
	if c.link >= 0:
		var m: Dictionary = lanes[l.from]; for o: Dictionary in m.cars: if near.call(o.s - m.len - c.s, o.lat, o.len): return false
		return true
	for q: Array in l.stuck: if near.call(q[0] - c.s, q[1], q[2]): return false
	if l.len - c.s < 12.0: for j: int in l.next: for o: Dictionary in links[j].cars: if near.call(l.len + o.s - c.s, o.lat + l.off, o.len): return false
	if l.sib >= 0: var m: Dictionary = lanes[l.sib]; for o: Dictionary in m.cars: if near.call(o.s - c.s, m.off + o.lat, o.len): return false
	if way < 0.0 and x < 2.6 or x < 0.0:
		for j: int in l.opp:
			var m: Dictionary = lanes[j]
			for o: Dictionary in m.cars: if near.call(m.len - o.s - c.s, -m.off - o.lat, o.len + minf(o.v + c.v, 20.0) * .9): return false
	return true

## Would these two pass without touching, as they are?
func _beside(c: Dictionary, o: Dictionary) -> bool:
	if o.has("turn"): return false
	if c.link < 0 and c.choice >= 0 and links[c.choice].kind != "straight" and lanes[c.lane].len - c.s < 15.0 and o.s > c.s + 2.0: return false  # nobody turns the corner from alongside
	var apart: float = absf(c.lat - o.lat)
	if o.get("still", false) and c.v < 2.5 and minf(apart, absf(c.lat_to - o.lat)) >= 1.86: return true  # squeezing by at a crawl
	if apart >= WIDE: return absf(c.lat_to - o.lat) >= WIDE - .15 or o.lane == c.lane and o.link == c.link and o.s - c.s < (c.len + o.len) * .5  # on the way in behind somebody is behind them already
	return c.lat_to != c.lat and _clears(c, o.s - c.s - (c.len + o.len) * .5 if o.lane == c.lane and o.link == c.link else 99.0, o.lat)
## Will it be clear of something at this lateral place by the time it gets there?
func _clears(c: Dictionary, gap: float, lat: float) -> bool:
	if absf(c.lat_to - lat) < WIDE or gap < .35: return false
	return maxf(0.0, WIDE - absf(c.lat - lat)) / _slip(c) < gap - .3

## How far the road is free ahead along a line this far right of the centre: [metres, how fast whatever ends it is coming].
func _free(c: Dictionary, l: Dictionary, x: float, reach := 60.0) -> Array:
	var best := reach; var v := 0.0; var by := 9.0  # and how far off that line it stands
	for o: Dictionary in l.cars: if o.id != c.id and o.s > c.s and absf(l.off + o.lat - x) < WIDE and o.s - c.s - (c.len + o.len) * .5 < best: best = o.s - c.s - (c.len + o.len) * .5; v = -o.v; by = absf(l.off + o.lat - x)
	if l.sib >= 0: var m: Dictionary = lanes[l.sib]; for o: Dictionary in m.cars: if o.s > c.s - 3.0 and absf(m.off + o.lat - x) < WIDE and o.s - c.s - (c.len + o.len) * .5 < best: best = o.s - c.s - (c.len + o.len) * .5; v = -o.v; by = absf(m.off + o.lat - x)
	for j: int in l.opp:
		var m: Dictionary = lanes[j]
		for o: Dictionary in m.cars: var d: float = m.len - o.s - c.s; if d > -3.0 and absf(-m.off - o.lat - x) < WIDE and d - (c.len + o.len) * .5 < best: best = d - (c.len + o.len) * .5; v = o.v; by = absf(-m.off - o.lat - x)
		for q: Array in m.stuck: var d: float = m.len - q[0] - c.s; if d > 0.0 and absf(-q[1] - x) < WIDE and d - (c.len + q[2]) * .5 < best: best = d - (c.len + q[2]) * .5; v = 0.0; by = absf(-q[1] - x)
	for q: Array in l.stuck: if q[0] > c.s and absf(q[1] - x) < WIDE and q[0] - c.s - (c.len + q[2]) * .5 < best: best = q[0] - c.s - (c.len + q[2]) * .5; v = 0.0; by = absf(q[1] - x)
	return [maxf(best, .1), v, by]

## A siren goes wherever the road is open: its own lane, down the middle, or the wrong side.
func _siren(c: Dictionary, l: Dictionary, gap: float) -> float:
	c.scan_v = 0.0
	if c.link >= 0: c.lat_to = 0.0; return gap
	if c.has("berth") and c.halt - c.s < 26.0 and c.wait < 4.0 and _open_kerb(c, l): c.lat_to = l.room; return gap
	var x: float = l.off + c.lat; var here := _free(c, l, x); var best: float = l.off; var most := -1e9
	for q: Array in [[l.off, 0.0], [0.0, 4.0], [-1.9 if l.sib >= 0 else -l.off, 16.0]] + ([[1.9, 1.0]] if l.off > 3.0 else []):
		var f := _free(c, l, q[0]); var worth: float = f[0] - maxf(0.0, f[1]) * 1.5 - q[1] - absf(q[0] - x) * 1.5
		if worth > most: most = worth; best = q[0]
	for h: Dictionary in hots: if h.id != c.id and h.lane in l.opp and l.len - h.s - c.s < 70.0 and l.len - h.s - c.s > -4.0 and best < 1.3: best = 1.3  # two of them, nose to nose
	c.lat_to = best - l.off; c.scan_v = here[1]; var line := _free(c, l, best)
	if absf(best - x) > .05 and here[0] < line[0] and not c.get("boxed", false) and maxf(0.0, WIDE - here[2]) / _slip(c) < here[0] - .4: c.scan_v = line[1]; return minf(gap, line[0])  # it is swinging clear of that already
	if here[0] < gap: c.by = "odd"
	return minf(gap, here[0])

## Everybody else hears it, pulls over and stops till it is by.
func _aside(c: Dictionary, l: Dictionary, limit: float, fwd: Vector3) -> float:
	for h: Dictionary in hots:
		if c.link < 0 and h.lane == c.lane and l.room < .5: continue  # nowhere to pull over, and it is behind him: the kindest thing is to get along
		var r: Vector3 = c.pos - h.pos; var hf := Vector3(-sin(h.heading), 0, -cos(h.heading)); var f := r.dot(hf)
		if f > 0.0 and h.has("berth") and h.v < 2.5 and absf(h.halt - h.s) < 10.0: continue  # it is stopping there: on you go, it wants the space
		if (h.v > 1.0 or h.wait < 5.0) and f > -6.0 and f < 58.0 and absf(r.x * hf.z - r.z * hf.x) < 9.0 and absf(hf.dot(fwd)) > .7: c.aside = time + .9; break
	if c.aside < time:
		if c.lat_to > 0.0 and not c.has("round"): c.lat_to = 0.0
		return limit
	if c.link >= 0: return limit  # not in the middle of the junction
	if l.len - c.s < 14.0 and l.cars[0] == c:  # first at a red with a siren stuck behind: he creeps out and gives it the corner
		for h: Dictionary in hots: if h.lane == c.lane and h.link < 0 and h.wait > 1.6 and c.s - h.s < 34.0: c["let"] = time + 4.0
		if c.get("let", -1.0) > time: c.lat_to = 0.0; return minf(limit, 5.0)
	if c.has("round"): return limit
	c.lat_to = l.room; return 2.6 if absf(c.lat - l.room) > .15 else 0.0 if c.v < 1.0 else .4

## Two lanes, and something standing in this one: buses and those with somewhere to be go over into the other when there is a space.
func _other_lane(c: Dictionary, l: Dictionary, lead: Dictionary, gap: float) -> bool:
	if gap < WIDE / _slip(c) + .3 or c.has("halt") and c.halt < lead.s: return false
	var to: Dictionary = lanes[l.sib]
	for o: Dictionary in to.cars: if absf(o.s - c.s) < (o.len + c.len) * .5 + 1.4 + (maxf(0.0, o.v - c.v) * 1.6 if o.s < c.s else 0.0) or o.get("still", false) and o.s > c.s and o.s < lead.s + 12.0: return false
	for q: Array in to.stuck: if q[0] > c.s and q[0] < lead.s + 12.0 and absf(q[1] - to.off) < WIDE: return false
	l.cars.erase(c); c.lat = l.off + c.lat - to.off; c.lat_to = 0.0; c.lane = l.sib; to.cars.append(c); _sort(to.cars)
	if c.has("key"): _steer(c)
	else: choose_on(c)
	return true

## Something is standing in the lane. Round it, giving it no more room than it needs, if nothing is coming that would mind.
func _round(c: Dictionary, l: Dictionary, lead: Dictionary, gap: float) -> void:
	if c.has("round") or l.sib >= 0 or c.aside > time or c.get("calm", -1.0) > time or c.lat > .05 and c.wait < 5.0: return
	if lead.lat < -.4 and lead.lat + WIDE + .05 <= l.room and gap > (lead.lat + WIDE + .05) / _slip(c) + .4:  # half over the line from the other side: along the kerb
		if not l.cars.any(func(o: Dictionary) -> bool: return o.id != c.id and o.get("still", false) and o.s > c.s and o.s < lead.s + 14.0 and o.lat > .5): c.round = lead.s + (lead.len + c.len) * .5 + 2.5; c["round_from"] = lead.s - lead.len * .5; c["round_at"] = time; c.lat_to = lead.lat + WIDE + .05; c.hold_ = []; return
	var past: float = lead.s + (lead.len + c.len) * .5 + .9; var edge: float = l.off + lead.lat; var more := true
	while more:  # and whatever else is standing there in front of it
		more = false
		for o: Dictionary in l.cars: if o.get("still", false) and o.lat < WIDE and o.s + (o.len + c.len) * .5 + 2.5 > past + .1 and o.s - o.len * .5 < past + c.len * .5 + 6.0: past = o.s + (o.len + c.len) * .5 + 2.5; edge = minf(edge, l.off + o.lat); more = true
		for q: Array in l.stuck: if absf(q[1] - l.off) < WIDE and q[0] + (q[2] + c.len) * .5 + 2.5 > past + .1 and q[0] - q[2] * .5 < past + c.len * .5 + 6.0 and q[0] > c.s: past = q[0] + (q[2] + c.len) * .5 + 2.5; edge = minf(edge, q[1]); more = true
	var x := edge - WIDE - .08
	if past + (c.len + 3.0 if c.wait < 12.0 else .5) > l.len or gap < 7.0 and c.v < .5 and gap < (l.off - x) / _slip(c): return
	for o: Dictionary in l.cars: if o.id != c.id and o.s > lead.s + .1 and not o.get("still", false) and o.s - o.len * .5 < past + c.len + 1.0 - o.v: return
	var m: Dictionary = lanes[l.opp[0]]; var back := func(d: float, long: float, ox: float) -> bool: return d - long * .5 - (past - c.s + c.len * .5) > maxf(0.0, WIDE - absf(ox - x)) / _slip(c) + .6 and l.off - ox >= WIDE  # standing far enough on to be back in lane before it
	var need: float = past - c.s + 8.0; var t := need / 5.0
	if x < -l.half + 1.0: return
	for o: Dictionary in m.cars:
		var d: float = m.len - o.s - c.s
		if d > -6.0 and d < need + (o.v + 2.0) * t and absf(-m.off - o.lat_to - x) < (1.84 if o.v < .6 else WIDE + .45):
			if o.get("still", false) and back.call(d, o.len, -m.off - o.lat): continue
			if o.v < .6 and not o.get("still", false) and m.yield[1] > time and o.s < m.yield[0] + 1.0: continue  # he has stopped to let us by
			if c.wait > 9.0 and l.yield[1] < time: m.yield = [m.len - past - c.len * .5 - 3.0, time + 5.0]  # somebody lets him out
			return
	for q: Array in m.stuck: var d: float = m.len - q[0] - c.s; if d > -4.0 and d < need and absf(-q[1] - x) < WIDE and not back.call(d, q[2], -q[1]): return
	if l.len - c.s < need + 45.0 and absf(-m.off - x) < WIDE: for j: int in at_node[l.node]:  # somebody coming round the corner into it
		if links[j].to != l.opp[0] or links[j].cars.is_empty() or m.yield[1] > time and m.yield[0] > 14.0: continue
		if c.wait > 9.0 and l.yield[1] < time and m.len - past - c.len * .5 - 3.0 > 14.0: m.yield = [m.len - past - c.len * .5 - 3.0, time + 5.0]
		return
	c.round = past; c["round_from"] = lead.s - lead.len * .5; c["round_at"] = time; c.lat_to = x - l.off; c.hold_ = [l.opp[0], m.len - past - c.len * .5 - 3.0] if absf(-m.off - x) < WIDE else []

## A car left in the road by somebody who has got out. Everything on that street knows where it is.
func block(p: Vector3, length := 5.0) -> bool:
	var any := false
	for l: Dictionary in lanes:
		var d: Vector3 = (l.b - l.a) / l.len; var r: Vector3 = p - l.a; var s := r.dot(d); if s < 0.0 or s > l.len: continue
		var x: float = l.off + r.dot(Vector3(-d.z, 0, d.x)); if absf(x) < l.half: l.stuck.append([s, x, length]); any = true
	return any
func unblock() -> void: for l: Dictionary in lanes: if not l.stuck.is_empty(): l.stuck = []

## --- cars with somebody in particular at the wheel ---
func keyed(key: int) -> Dictionary:
	for c: Dictionary in cars: if c.get("key", -1) == key: return c
	return {}
func leave(key: int) -> void:
	var c := keyed(key); if c.is_empty(): return
	(lanes[c.lane] if c.link < 0 else links[c.link]).cars.erase(c); cars.erase(c)

## Whoever it was has no more business here: one more car going somewhere.
func let_go(key: int) -> void:
	var c := keyed(key); if c.is_empty(): return
	for k: String in ["key", "still", "halt", "berth", "goal", "plan", "vmax", "hot", "merge", "uturn"]: c.erase(k)
	c.lat_to = 0.0
## In to the kerb, just ahead.
func pull_in(c: Dictionary) -> void:
	if c.is_empty() or c.link >= 0 or c.has("turn") or c.get("still", false) or c.has("berth"): return
	var l: Dictionary = lanes[c.lane]; var s: float = minf(c.s + maxf(8.0, c.v * c.v / 3.0 + 4.0), l.len - 11.0); if s < c.s + 3.0: return
	for k: String in ["merge", "uturn"]: c.erase(k)
	c.halt = s; c.goal_s = s; c.berth = true; c.goal = l.a.lerp(l.b, s / l.len); c.plan = [c.lane]

## The place on the road nearest here: [lane, s, how far off]. The kerb side, going either way.
func berth(p: Vector3, other := false) -> Array:
	p = CityMap.ground(p); var best := [-1, 0.0, 1e9]; var second := best
	for i in lanes.size():
		var l: Dictionary = lanes[i]; if l.sib >= 0 and not l.outer: continue
		var d: Vector3 = (l.b - l.a) / l.len; var s := clampf((p - l.a).dot(d), minf(26.0, l.len * .4), maxf(minf(26.0, l.len * .4), l.len - 27.0)); var off: float = (l.a + d * s).distance_to(p)
		if off < best[2]: second = best; best = [i, s, off]
		elif off < second[2]: second = [i, s, off]
	return second if other and second[0] >= 0 else best

func summon(rng: RandomNumberGenerator, key: int, p: Vector3, type: String, color: int, away := Vector3.INF) -> Dictionary:
	leave(key); var at := berth(p); var lane: int = at[0]; var s: float = at[1]
	if away != Vector3.INF:  # from somewhere nobody is looking
		var bd := 1e9
		for i in lanes.size(): var l: Dictionary = lanes[i]; var m: Vector3 = l.a.lerp(l.b, .4); var d := m.distance_to(p) + (900.0 if m.distance_to(away) < NEAR + 20.0 else 0.0); if d < bd and d > 90.0 and l.len > 30.0: bd = d; lane = i; s = l.len * .4
	for go in 12:
		if spawn(rng, lane, s): break
		s += 7.0 if go % 2 == 0 else -7.0 * (go + 1); if s < 6.0 or s > lanes[lane].len - 8.0: lane = lanes[lane].next.map(func(k: int) -> int: return links[k].to)[0]; s = 12.0 + go
		if go == 11: return {}
	var c: Dictionary = cars[-1]; c.key = key; c.type = type; c.color = color; c.mood = "normal"; c.v0 = .95; c.headway = 1.3; c.polite = .4; c.plan = []; c.len = 6.0 if type == "ambulance" else 5.2; return c

## Off you go. Afterwards arrived() says when.
func send(c: Dictionary, goal: Vector3, hot := false, vmax := 0.0) -> void:
	if c.is_empty(): return
	c.hot = hot; c.goal = goal; c.tries = c.get("tries", 0) + 1; c.erase("berth"); c.erase("halt"); c.erase("merge"); c.erase("uturn")
	if vmax > 0.0: c.vmax = vmax
	else: c.erase("vmax")
	if c.get("still", false): c.still = false; c.lat_to = 0.0
	_plan(c)

func arrived(c: Dictionary) -> bool: return not c.is_empty() and c.get("still", false)

func _cost(path: PackedInt64Array) -> float:
	var n := 0.0; for i in range(1, path.size()): n += lanes[path[i - 1]].len + (70.0 if path[i] in lanes[path[i - 1]].opp else 0.0)
	return n

func _plan(c: Dictionary) -> void:
	if not c.has("goal"): c.plan = []; return  # let go in the middle of turning round
	var net: AStar2D = nets[1 if c.get("hot", false) or c.get("nimble", false) else 0]; var best := []; var bd := 1e9; var first := berth(c.goal)
	for k in 2:
		var g := first if k == 0 else berth(c.goal, true); if k == 1 and g[2] > first[2] + 9.0: continue
		var s: float = g[1]; var l: Dictionary = lanes[g[0]]
		var taken := []
		for o: Dictionary in cars:  # behind another of them, not nose to tail on top; nor straight across from one
			if o.id == c.id or not o.has("key"): continue
			var there: int = o.lane if o.get("still", false) else o.plan[-1] if o.has("goal") and not o.get("plan", []).is_empty() else -1; var at: float = o.s if o.get("still", false) else o.get("goal_s", 0.0)
			if there == g[0]: taken.append(at)
			elif there in l.opp: for e: float in [-7.0, 0.0, 7.0]: taken.append(l.len - at + e)
		for off: float in [0.0, -7.6, 7.6, -15.2, 15.2, -22.8, 22.8, -30.4, 30.4, -38.0, 38.0]:  # behind the one already there, or in front, never in the mouth of the street
			var at: float = g[1] + off; if at >= (25.0 if l.len > 60.0 else 17.0) and at <= l.len - 20.0 and not taken.any(func(q: float) -> bool: return absf(q - at) < 7.4): s = at; break
		var path := PackedInt64Array(); var cost := 0.0
		if (g[0] == c.lane or g[0] == lanes[c.lane].sib) and s > c.s + 4.0 and c.link < 0: path = [c.lane] if g[0] == c.lane else [c.lane, g[0]]; cost = s - c.s
		elif g[0] == c.lane or g[0] == lanes[c.lane].sib:  # just gone by it: round the block, or round in the road
			var bc := 1e9
			for n in net.get_point_connections(c.lane): var p := net.get_id_path(n, g[0]); if p.size() > 0 and _cost(p) + (70.0 if n in lanes[c.lane].opp else 0.0) < bc: bc = _cost(p) + (70.0 if n in lanes[c.lane].opp else 0.0); path = PackedInt64Array([c.lane]); path.append_array(p)
			cost = bc + lanes[c.lane].len
		else: path = net.get_id_path(c.lane, g[0]); cost = _cost(path) + s - c.s
		if path.is_empty(): continue
		if cost + g[2] * 3.0 < bd: bd = cost + g[2] * 3.0; best = [Array(path), s]
	if best.is_empty(): c.plan = []; return
	c.plan = best[0]; c.goal_s = best[1]; if c.link < 0: _steer(c)

## Which way at the end of this lane, and which lane to be in for it.
func _steer(c: Dictionary) -> void:
	c.erase("merge"); c.erase("uturn")
	if c.choice not in lanes[c.lane].next and not lanes[c.lane].next.is_empty(): c.choice = lanes[c.lane].next[0]; choose_on(c)  # the way on belongs to the lane he was in
	if not c.has("goal"): return
	while c.plan.size() > 0 and c.plan[0] != c.lane and c.plan.has(c.lane): c.plan.pop_front()
	if c.plan.is_empty() or c.plan[0] != c.lane:
		if c.plan.size() > 0 and c.plan[0] == lanes[c.lane].sib: c.plan[0] = c.lane
		else: _plan(c); if c.plan.is_empty() or c.plan[0] != c.lane: return
	if c.plan.size() == 1: c.halt = c.goal_s; c.berth = true; return
	var to: int = c.plan[1]; var l: Dictionary = lanes[c.lane]
	if to == l.sib: c.merge = to; return
	if to in l.opp: c.uturn = to; return
	for k: int in l.next: if links[k].to == to: c.choice = k; c.blink = {"straight": 0, "left": -1, "right": 1}[links[k].kind]; return
	if l.sib >= 0: c.merge = l.sib

func _open_kerb(c: Dictionary, l: Dictionary) -> bool:
	for o: Dictionary in l.cars: if o.id != c.id and o.get("still", false) and o.s > c.s - 6.0 and o.s < c.halt + (o.len + c.len) * .5: return false
	for o: Dictionary in l.cars: if o.id != c.id and o.s > c.s and o.s - c.s < (o.len + c.len) * .5 + 6.0 and o.v < c.v + 1.0 and o.lat > c.lat + .5: return false  # somebody is still pulling over in front of him
	return true

func _keyed(c: Dictionary, _dt: float) -> void:
	if c.link >= 0 or not c.has("goal"): return
	var l: Dictionary = lanes[c.lane]
	if c.has("berth"):
		if c.s > c.halt + 2.0: c.halt = minf(c.s + 9.0, l.len - 6.0)  # had to go round somebody: a little further on, then
		if c.halt - c.s < 4.0 and minf(c.lat, c.lat_to) < -.3:  # nobody leaves it standing out in the middle: on until it is straight, past whoever is in the way of that
			var h: float = maxf(c.s + 4.0, c.get("round", 0.0) + 3.5); for k in range(l.cars.size() - 1, -1, -1): var o: Dictionary = l.cars[k]; if o.get("still", false) and o.s > c.s and o.s - (o.len + c.len) * .5 - .6 < h: h = o.s + (o.len + c.len) * .5 + 4.5
			if h < l.len - 8.0: c.halt = h
		if c.halt - c.s < 20.0 and not c.get("hot", false) and not c.has("round"):
			if _open_kerb(c, l): c.lat_to = l.room; c.blink = 1
		if c.v < .25 and absf(c.halt - c.s) < 3.0 and (c.lat > -.3 or c.wait > 45.0) or c.wait > 9.0 and c.halt - c.s < 26.0 and c.s > 23.0 and (c.lat > -.3 or c.wait > 45.0): c.still = true; c.blink = 0; c.v = 0.0; c.lat_to = c.lat; c.erase("round"); c.erase("retreat"); c.erase("goal")
	elif c.has("merge"):
		var to: Dictionary = lanes[c.merge]; if c.shift > 0.0: return
		for o: Dictionary in to.cars: if absf(o.s - c.s) < (o.len + c.len) * .5 + 1.4 + (maxf(0.0, o.v - c.v) * .8 if o.s < c.s else 0.0) or o.get("still", false) and o.s > c.s and o.s - c.s < 22.0: return
		l.cars.erase(c); c.lat = l.off + c.lat - to.off; c.lat_to = 0.0; c.lane = c.merge; to.cars.append(c); _sort(to.cars); _steer(c)
	elif c.has("uturn"): _turn_round(c, l)

## Round in the road: as many goes as the road is narrow. Worked out beforehand as arcs, then driven.
func _turn_round(c: Dictionary, l: Dictionary) -> void:
	c.vmax = 5.0; var m: Dictionary = lanes[c.uturn]
	if c.s < 9.0 or c.v > 6.0: return
	if c.s > l.len - 13.0: c.erase("uturn"); c.erase("vmax"); _plan_on(c); return
	for o: Dictionary in l.cars: if o.id != c.id and o.s > c.s - 1.0 and o.s - c.s < 14.0 or o.id != c.id and o.s <= c.s and c.s - o.s < 9.0 and o.v > 1.0: return
	for j: int in l.opp: for o: Dictionary in lanes[j].cars: var d: float = l.len - o.s - c.s; if d > -9.0 and d < 13.0 + o.v * 5.0: return
	var arcs := three_point(l.off + c.lat, -m.off, l.half); if arcs.is_empty(): c.erase("uturn"); c.erase("vmax"); _plan_on(c); return
	c.erase("vmax"); c.turn = {"t": 0.0, "arcs": arcs, "i": 0, "x": l.off + c.lat, "s": c.s, "a": 0.0, "wait": .3, "lane": c.uturn}; c.erase("uturn"); c.v = 0.0

func _plan_on(c: Dictionary) -> void:  # no room to turn here: by the streets, then
	var h: bool = c.get("hot", false); var q: bool = c.get("nimble", false); c.hot = false; c.nimble = false; _plan(c); c.hot = h; c.nimble = q

const RADIUS := 5.3
## [[radians turned, +1 forwards or -1 back], ...] that bring a car from x facing up the road to about x1 facing down it.
static func three_point(x0: float, x1: float, half: float) -> Array:
	var best := []; var least := 1e9
	for i in 15:
		var a1 := deg_to_rad(40.0 + i * 10.0)
		for k in 12:
			var a2 := deg_to_rad(k * 10.0); if a1 + a2 > PI - .15: break
			var arcs := [[a1, 1.0], [a2, -1.0], [PI - a1 - a2, 1.0]]; var x := x0; var a := 0.0; var over := 0.0
			for q: Array in arcs:
				for n in 6:
					var h: float = q[0] / 6.0; x -= RADIUS * (cos(a) - cos(a + h)) * q[1]; a += h  # to the left going forwards; backing with the wheel the other way
					for e: float in [2.4, -2.4]: for w: float in [.9, -.9]: over = maxf(over, absf(x - sin(a) * e + cos(a) * w) - half)
			if over > 1.0 or absf(x - x1) > 1.5: continue
			var cost := a2 + absf(x - x1) * .6 + maxf(over, 0.0) * 1.5
			if cost < least: least = cost; best = arcs.filter(func(q: Array) -> bool: return q[0] > .01)
	return best

func _turning(c: Dictionary, dt: float) -> void:
	var u: Dictionary = c.turn; var l: Dictionary = lanes[c.lane]; var d: Vector3 = (l.b - l.a) / l.len; var side := Vector3(-d.z, 0, d.x); c.brake = u.wait > 0.0
	if u.wait > 0.0: u.wait -= dt; c.v = 0.0
	else:
		var q: Array = u.arcs[u.i]; var v := 3.4 if q[1] > 0.0 else 2.1; c.v = move_toward(c.v, v, 3.0 * dt); var h: float = minf(c.v * dt / RADIUS, q[0] - u.t)
		u.x -= RADIUS * (cos(u.a) - cos(u.a + h)) * q[1]; u.s += RADIUS * (sin(u.a + h) - sin(u.a)) * q[1]; u.a += h; u.t += h
		if u.t >= q[0] - 1e-5: u.i += 1; u.t = 0.0; u.wait = .45; if u.i < u.arcs.size(): c.v = 0.0
	c.s = clampf(u.s, .5, l.len - .5); c.pos = l.a + d * u.s + side * (u.x - l.off); c.heading = atan2(-d.x, -d.z) + u.a
	if u.i >= u.arcs.size():
		l.cars.erase(c); var m: Dictionary = lanes[u.lane]; c.lane = u.lane; c.s = clampf(m.len - u.s, .5, m.len - .5); c.lat = -u.x - m.off; c.lat_to = 0.0; c.v = 2.0; c.shift = 0.0; c.erase("turn"); m.cars.append(c); _sort(m.cars)
		c.choice = m.next[0]; _plan(c); place(c)
	else: _sort(l.cars)

## Change lanes when it helps enough and nobody behind has to brake hard.
func _mobil(c: Dictionary, acc: float, gap: float) -> void:
	var own: Array = lanes[c.lane].cars; var i := own.find(c)
	if i > 0 and gap < 1.0 + maxf(0.0, c.v - own[i - 1].v * .8) * WIDE / maxf(.6, c.v * _slip(c)): return  # his nose would catch the one in front on the way out
	var to: Dictionary = lanes[lanes[c.lane].sib]
	var lead := {}; var rear := {}
	for o: Dictionary in to.cars:
		if o.s > c.s: lead = o
		elif rear.is_empty(): rear = o
	var mine := idm(c.v, to.speed * c.v0, lead.s - c.s - c.len if lead else 1e3, c.v - lead.v if lead else 0.0, c.headway)
	if lead and lead.s - c.s < 1.8 + (c.len + lead.len) * .5: return
	for o: Dictionary in to.cars: if o.get("still", false) and o.s > c.s and o.s - c.s < 60.0: return
	for q: Array in to.stuck: if q[0] > c.s and q[0] - c.s < 60.0 and absf(q[1] - to.off) < WIDE: return
	var cost := 0.0
	if rear:
		if c.s - rear.s < 2.3 + (c.len + rear.len) * .5: return
		var after := idm(rear.v, to.speed * rear.v0, c.s - rear.s - c.len, rear.v - c.v, rear.headway)
		if after < -2.5: return
		cost = maxf(0.0, -after)
	if mine - acc - c.polite * cost > .25:
		lanes[c.lane].cars.erase(c)
		c.lat = lanes[c.lane].off - to.off; c.lat_to = 0.0
		c.lane = lanes[c.lane].sib; to.cars.append(c); _sort(to.cars)
		for k: int in to.next:
			c.choice = k
			if links[k].kind == "straight": break
