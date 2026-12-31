class_name StreetArt
## Ground, roads, beach and everything standing on them.

const CURB := .13

## Height of whatever is underfoot. Characters and cars stand on this, so nobody can fall through the world.
static func ground(p: Vector3) -> float:
	if p.x > 2000.0: return 0.0
	var up := CityMap.deck(p); if up > 0.0: return up
	var road := 0.0; var ramp := false
	for a in CityMap.AVENUES:
		var d: float = absf(p.x - a.x) - a.w * .5
		if d < .16 and p.z > a.z0 and p.z < a.z1: road = maxf(road, 1.0 - smoothstep(0.0, .16, d))
	for s in CityMap.STREETS:
		if p.x > s.x1 or p.x < s.x0: continue
		var d := absf(p.z - s.z)
		if d < CityMap.STREET_W * .5 + .16: road = maxf(road, 1.0 - smoothstep(0.0, .16, d - CityMap.STREET_W * .5))
		if absf(d - CityMap.STREET_W * .5 - CityMap.WALK * .5) < 1.3: ramp = true  # curb cuts at crossings
	if road > 0.0: return -CURB * road * (.6 if ramp else 1.0)
	if p.x < 106.0 and CityMap.in_water(p.x, p.z) and CityMap.kind_at(p.x, p.z) == "water": return -1.7
	if p.x > 106.0: return -.05 - 1.25 * smoothstep(126.0, 166.0, p.x) + sin(p.x * .7 + p.z * .13) * .035 * smoothstep(106, 112, p.x)
	return 0.0

## What it sounds and stains like underfoot.
static func surface(map: CityMap, p: Vector3) -> String:
	var b := map.building_at(p)
	if b >= 0 and not map.open_air(p): return {"check": "tile", "terrazzo": "tile"}.get(map.buildings[b].plan.floor, map.buildings[b].plan.floor)
	match CityMap.kind_at(p.x, p.z):
		"road", "bridge", "alley": return "asphalt"
		"sand": return "sand"
		"grass", "dirt", "yard", "verge": return "grass"
		"lot": return "grass" if green(p) else "concrete"
	return "concrete"

## Land between buildings: scrub and lawn where people live, paving where they trade.
static func green(p: Vector3) -> bool:
	return p.x < -858.0 or p.x > -292.0 and p.x < -188.0 or p.x < -640.0 and p.z > 286.0

const SQ := 36.0
const X0 := -1184.0
const Z0 := -250.0
## The ground in squares, so only what is near is drawn and each piece stays under the light limit.
static func squares() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var x := X0
	while x < 90.0:
		var z := Z0
		while z < 580.0:
			var q := Rect2(x, z, SQ, SQ); var land := false
			for l: Rect2 in CityData.LAND: if l.grow(20.0).intersects(q): land = true
			for s in CityMap.STREETS: if s.has("bridge") and absf(s.z - q.get_center().y) < 26.0 and x > -680.0 and x < -340.0: land = true
			if land: out.append(q)
			z += SQ
		x += SQ
	return out

static func ground_square(q: Rect2) -> Shape:
	var s := Shape.new(); var xs := [q.position.x, q.end.x]; var zs := [q.position.y, q.end.y]
	var cut := func(list: Array, a: float, b: float, v: float) -> void: if v > a + .05 and v < b - .05 and not list.any(func(o: float) -> bool: return absf(o - v) < .05): list.append(v)
	for a in CityMap.AVENUES:
		for v: float in [a.x - a.w * .5 - CityMap.WALK, a.x - a.w * .5, a.x, a.x + a.w * .5, a.x + a.w * .5 + CityMap.WALK]: cut.call(xs, q.position.x, q.end.x, v)
		if absf(a.x - q.get_center().x) < 40.0: for v: float in [a.z0 - CityMap.WALK, a.z0, a.z1, a.z1 + CityMap.WALK]: cut.call(zs, q.position.y, q.end.y, v)
	for t in CityMap.STREETS:
		if t.x1 < q.position.x - 12.0 or t.x0 > q.end.x + 40.0: continue
		for v: float in [t.z - 8.0, t.z - 4.5, t.z + 4.5, t.z + 8.0]: cut.call(zs, q.position.y, q.end.y, v)
		for v: float in [t.x0 - 10.5, t.x0, t.x1, t.x1 + 6.0]: cut.call(xs, q.position.x, q.end.x, v)
	for k in CityData.ALLEYS.size():
		var l: Dictionary = CityData.ALLEYS[k]; var h := CityMap.LANE
		if l.z1 > q.position.y and l.z0 < q.end.y: for v: float in [l.x - h, l.x + h]: cut.call(xs, q.position.x, q.end.x, v)
	for l: Dictionary in CityData.CROSS: if l.x1 > q.position.x and l.x0 < q.end.x: for v: float in [l.z - CityMap.LANE, l.z + CityMap.LANE]: cut.call(zs, q.position.y, q.end.y, v)
	for v: float in [CityMap.WEST]: cut.call(xs, q.position.x, q.end.x, v)
	for v: float in ([CityMap.NORTH, CityMap.SOUTH] if q.position.x < -640.0 else [-146.0, -121.5, 448.0, 469.0, 473.0, 474.0]): cut.call(zs, q.position.y, q.end.y, v)
	if q.end.y > 448.0: for v: float in [-76.6, -73.4]: cut.call(xs, q.position.x, q.end.x, v)
	for v: float in [89.0, 94.4, 97.6, 106.0, -879.0, -857.0, -678.5, -662.6, -659.4, -646.0, -640.0, -396.0, -292.0, -188.0]: cut.call(xs, q.position.x, q.end.x, v)
	for v: float in [228.0, 236.0, 241.0, 281.0, 286.0]: if q.position.x < -640.0: cut.call(zs, q.position.y, q.end.y, v)
	xs.sort(); zs.sort()
	var tone := 1.0 + .05 * sin(q.position.x * 1.7 + q.position.y * .9)
	var looks := {"road": ["asphalt", Shape.tint("888680", tone)], "bridge": ["asphalt", Shape.tint("8c8a86")], "span": ["concrete", Shape.tint("b0a89a")], "walk": ["concrete", Shape.tint("a39c90", tone)], "grass": ["grass", Shape.tint("4f7a38")], "alley": ["asphalt", Shape.tint("8a8480")], "dirt": ["sand", Shape.tint("7a6e58", .8)], "quay": ["concrete", Shape.tint("8e887c")], "yard": ["sand", Shape.tint("6e665c", .8)], "verge": ["grass", Shape.tint("7a8450")]}
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var x0: float = xs[i]; var x1: float = xs[i + 1]; var z0: float = zs[j]; var z1: float = zs[j + 1]; var c := Vector2((x0 + x1) * .5, (z0 + z1) * .5); var k := CityMap.kind_at(c.x, c.y)
			if k in ["water", "sand"]: continue
			var look: Array = looks.get(k, [])
			if k == "lot": look = ["grass", Shape.tint(["6a8444", "7a8450", "8a8458"][absi(int(c.x / 36.0) + int(c.y / 36.0)) % 3])] if green(Vector3(c.x, 0, c.y)) else ["concrete", Shape.tint("968f84", tone)]
			var low: bool = k in ["road", "bridge"]; var y := -CURB if low else 0.0
			s.quad(look[0], Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0), look[1])
			if low:  # curbs
				var cc := Shape.tint("b5ad9e")
				for e: float in [-1.0, 1.0]:
					var bx := x0 if e < 0 else x1; var bz := z0 if e < 0 else z1
					if not _road(bx + e * .3, c.y): s.box("concrete", Vector3(bx, -CURB * .5, c.y), Vector3(.02, CURB, z1 - z0), cc, "X" if e < 0 else "x")
					if not _road(c.x, bz + e * .3): s.box("concrete", Vector3(c.x, -CURB * .5, bz), Vector3(x1 - x0, CURB, .02), cc, "Z" if e < 0 else "z")
	return s

static func sand() -> Array[Shape]:
	var out: Array[Shape] = []; var z := -220.0
	while z < CityMap.BEACH_S - 1.0:
		var s := Shape.new()
		for i in 14:
			for k in 3:
				var x0 := 106.0 + i * 5.0; var a0 := z + k * 11.0
				var q := func(x: float, zz: float) -> Vector3: return Vector3(x, ground(Vector3(x, 0, zz)), zz)
				var c0 := Shape.tint("d8c39a").lerp(Shape.tint("8d7a5e"), smoothstep(148, 158, x0)); var c1 := Shape.tint("d8c39a").lerp(Shape.tint("8d7a5e"), smoothstep(148, 158, x0 + 5.0))
				s.quad("sand", q.call(x0, a0 + 11.0), q.call(x0, a0), q.call(x0 + 5.0, a0), q.call(x0 + 5.0, a0 + 11.0), c0, [], c1)
		for p: Shape.Part in s.parts.values():  # wound for the other handedness: flip to face up
			for k in range(0, p.i.size(), 3): var t := p.i[k + 1]; p.i[k + 1] = p.i[k + 2]; p.i[k + 2] = t
			for k in p.n.size(): p.n[k] = Vector3(.02, 1, 0).normalized()
			for k in p.v.size(): p.uv[k] = Vector2(p.v[k].x, p.v[k].z)
		out.append(s); z += 33.0
	return out

static func _road(x: float, z: float) -> bool:
	return CityMap.kind_at(x, z) in ["road", "bridge"]

## Land, roads and shore past the squares: a crude sheet a hand's width lower.
static func distance() -> Shape:
	var s := Shape.new()
	for q: Array in [[-396.0, 90.0, -900.0, -146.0, "8a867c"], [-396.0, 90.0, -121.0, 474.0, "8a867c"], [-396.0, 90.0, 558.0, 1300.0, "8a867c"], [90.0, 106.0, 558.0, 1300.0, "66804a"], [-1900.0, -640.0, -900.0, 241.0, "7c8068"], [-1900.0, -640.0, 281.0, 1300.0, "76805c"], [90.0, 106.0, -900.0, 474.0, "66804a"]]: s.quad("concrete", Vector3(q[0], -.5, q[3]), Vector3(q[1], -.5, q[3]), Vector3(q[1], -.5, q[2]), Vector3(q[0], -.5, q[2]), Shape.tint(q[4], .8))
	for a in CityMap.AVENUES: s.quad("asphalt", Vector3(a.x - a.w * .5, -.44, a.z1), Vector3(a.x + a.w * .5, -.44, a.z1), Vector3(a.x + a.w * .5, -.44, a.z0), Vector3(a.x - a.w * .5, -.44, a.z0), Shape.tint("5c5a60"))
	for t in CityMap.STREETS: var x0: float = t.x0; s.quad("asphalt", Vector3(x0, -.43, t.z + 4.5), Vector3(t.x1, -.43, t.z + 4.5), Vector3(t.x1, -.43, t.z - 4.5), Vector3(x0, -.43, t.z - 4.5), Shape.tint("5c5a60"))
	return s

## Paint on the road, filed under the ground square it lies in.
static func markings() -> Dictionary:
	var out := {}
	var white := Shape.tint("c9c6bb", .8); var yellow := Shape.tint("c89a2c", .85); var y := -CURB + .006
	var strip := func(x: float, z: float, w: float, l: float, c: Color) -> void:
		var key := Vector2i(floori((x - X0) / SQ), floori((z - Z0) / SQ)); if not out.has(key): out[key] = Shape.new()
		out[key].quad("concrete", Vector3(x - w * .5, y, z + l * .5), Vector3(x + w * .5, y, z + l * .5), Vector3(x + w * .5, y, z - l * .5), Vector3(x - w * .5, y, z - l * .5), c)
	var nodes: Array = CityMap.roads().nodes
	for a in CityMap.AVENUES:
		var z: float = a.z0 + 1.0
		while z < a.z1 - 1.0:
			if not nodes.any(func(n: Dictionary) -> bool: return absf(n.x - a.x) < 1.0 and absf(n.z - z) < 10.5):
				for e: float in [-.13, .13]: strip.call(a.x + e, z, .1, 2.0, yellow)
				if a.lanes == 2 and fposmod(z, 8.0) < 3.0: for e: float in [-3.55, 3.55]: strip.call(a.x + e, z, .11, 2.0, white)
			z += 2.0
	for n: Dictionary in nodes:
		var a: Dictionary = CityMap.AVENUES[n.ave]
		for e: float in [-1.0, 1.0]:
			var cz: float = n.z + e * (CityMap.STREET_W * .5 + CityMap.WALK * .5)
			if not _road(a.x, cz + e * 3.0): continue  # it stops here
			for k in int(a.w): strip.call(a.x - a.w * .5 + (k + .5) * a.w / int(a.w), cz, .5, 2.4, white)
			strip.call(a.x - e * a.w * .25, cz + e * 2.0, a.w * .46, .35, white)
			var cx: float = a.x + e * (a.w * .5 + CityMap.WALK * .5)
			if _road(cx + e * 3.0, n.z): for k in 9: strip.call(cx, n.z - 4.0 + k, 2.4, .5, white)
	for q in CityMap.STREETS:
		var x: float = q.x0 + 6.0
		while x < q.x1 - 6.0:
			if not nodes.any(func(n: Dictionary) -> bool: return absf(n.z - q.z) < 1.0 and absf(n.x - x) < n.w * .5 + 5.0): strip.call(x, q.z, 1.8, .11, yellow)
			x += 3.2
	# Oil stains where cars stop, patches where the road was dug up.
	var r := RandomNumberGenerator.new(); r.seed = 41
	var blot := func(x: float, z: float, rad: float, c: Color, lift: float) -> void:  # nothing that leaks is square
		var n := 9; var turn := r.randf() * TAU; var ring := []; var long := r.randf_range(.6, 1.7)
		for k in n: var a := turn + TAU * k / n; var q := rad * r.randf_range(.72, 1.15); ring.append(Vector3(x + cos(a) * q, y + lift, z + sin(a) * q * long))
		var key := Vector2i(floori((x - X0) / SQ), floori((z - Z0) / SQ)); if not out.has(key): out[key] = Shape.new()
		for k in range(1, n - 1, 2): var p0: Vector3 = ring[0]; var p1: Vector3 = ring[k]; var p2: Vector3 = ring[k + 1]; var p3: Vector3 = ring[mini(k + 2, n - 1)]; out[key].quad("asphalt", p0, p3, p2, p1, c)
	for k in 420:
		var a: Dictionary = CityMap.AVENUES[r.randi() % CityMap.AVENUES.size()]; var t: Dictionary = CityMap.STREETS[r.randi() % CityMap.STREETS.size()]
		var x: float = a.x + r.randf_range(-.4, .4) * a.w if k % 2 else r.randf_range(t.x0, t.x1 - 4.0); var z: float = r.randf_range(a.z0, a.z1) if k % 2 else t.z + r.randf_range(-3.2, 3.2); var tone := r.randf_range(.9, 1.1)
		if k % 5 < 3: var rad := r.randf_range(.18, .75); blot.call(x, z, rad, Shape.tint("747270", tone), 0.0); blot.call(x, z, rad * .55, Shape.tint("565456", tone), .002)
		elif k % 10 < 9:
			var w := r.randf_range(.7, 2.4); var l := r.randf_range(.8, 3.6); if k % 2 == 0: var o := w; w = l; l = o
			strip.call(x, z, w, l, Shape.tint("6f6d6b", tone))
			for e: Array in [[-.5, 0.0, .07, l], [.5, 0.0, .07, l], [0.0, -.5, w, .07], [0.0, .5, w, .07]]: strip.call(x + e[0] * w, z + e[1] * l, e[2], e[3], Shape.tint("48474a"))
		else: for m in 7: strip.call(x + sin(m * 1.7 + k) * .16 * float(k % 2) + (0.0 if k % 2 else m * .9), z + (m * .9 if k % 2 else sin(m * 1.7 + k) * .16), .06 if k % 2 else .95, .95 if k % 2 else .06, Shape.tint("4a494c"))  # tar along a crack
	return out

## Sea walls, bridge rails, pilings, the quay. Solids keep people and cars out of the water.
static func shores() -> Array[Shape]:
	var out: Array[Shape] = []; var stone := Shape.tint("a89f8c"); var steel := Shape.tint("8a9a98")
	var edge := func(a: Vector3, b: Vector3, n: Vector3) -> void:  # n points at the water
		var len := a.distance_to(b); var d := (b - a) / len; var t := 0.0
		while t < len:
			var u := 0.0; while t + u < len and u < 12.0:  # as far as there is water, and not across the foot of a bridge
				var e := a + d * (t + u + .25) + n * 1.5; if CityMap.kind_at(e.x, e.z) != "water": break
				u += .5
			if u == 0.0: t += .5; continue
			var m := a + d * (t + u * .5); t += u; var kind := CityMap.kind_at(m.x - n.x * .6, m.z - n.z * .6); if kind == "water": continue
			var s := Shape.new(); var size := Vector3(absf(d.x) * u + absf(n.x) * .5, 0, absf(d.z) * u + absf(n.z) * .5)
			s.box("concrete", m + n * .1 + Vector3(0, -.75, 0), size + Vector3(0, 2.3, 0), stone, "xXzZY", false, .5); s.solid(m + Vector3(0, .8, 0), size + Vector3(0, 1.6, 0))
			if kind == "quay": for k in 3: var p := m + d * (k - 1) * u * .33 + n * .5; s.rod("bark", p + Vector3(0, -2.0, 0), p + Vector3(0, 1.0, 0), .16, .15, 8, Shape.tint("5a4a3c"))
			out.append(s)
	for q: Rect2 in CityData.WATER:
		var lo := q.position.max(Vector2(CityMap.WEST - 12.0, CityMap.NORTH - 30.0)); var hi := q.end.min(Vector2(107.0, CityMap.SOUTH + 60.0))
		if q.position.y > lo.y - .1: edge.call(Vector3(lo.x, 0, q.position.y), Vector3(hi.x, 0, q.position.y), Vector3(0, 0, 1))
		if q.end.y < hi.y + .1: edge.call(Vector3(lo.x, 0, q.end.y), Vector3(hi.x, 0, q.end.y), Vector3(0, 0, -1))
		if q.position.x > lo.x - .1: edge.call(Vector3(q.position.x, 0, lo.y), Vector3(q.position.x, 0, hi.y), Vector3(1, 0, 0))
		if q.end.x < hi.x + .1: edge.call(Vector3(q.end.x, 0, lo.y), Vector3(q.end.x, 0, hi.y), Vector3(-1, 0, 0))
	# Bridges: the causeway, and four over the river.
	var deck := func(a: Vector3, b: Vector3, half: float, name: String) -> void:
		var len := a.distance_to(b); var d := (b - a) / len; var side := Vector3(-d.z, 0, d.x); var t := 0.0
		while t < len - .1:
			var u := minf(16.0, len - t); var p := a + d * t; var q := p + d * u; var m := (p + q) * .5; t += u; var s := Shape.new(); var x := absf(d.x) > .5
			s.box("concrete", m + Vector3(0, -.42, 0), Vector3(u if x else half * 2 + .3, .55, half * 2 + .3 if x else u), Shape.tint("9a9488"), "xXzZy"); s.solid(m + Vector3(0, .9, 0) + side * (half + .1), Vector3(u if x else .2, 1.8, .2 if x else u)); s.solid(m + Vector3(0, .9, 0) - side * (half + .1), Vector3(u if x else .2, 1.8, .2 if x else u))
			for e: float in [-1.0, 1.0]:
				var o := side * e * (half + .05); s.box("concrete", m + o + Vector3(0, .22, 0), Vector3(u if x else .28, .44, .28 if x else u), Shape.tint("b8b0a0")); for h: float in [.72, 1.02]: s.rod("metal", p + o + Vector3(0, h, 0), q + o + Vector3(0, h, 0), .035, .035, 5, steel, false)
				for k in 6: var z := p + d * (k * u / 6.0) + o; s.box("metal", z + Vector3(0, .74, 0), Vector3(.07, .62, .07), steel)
				s.rod("concrete", p + side * e * half * .7 + Vector3(0, -3.2, 0), p + side * e * half * .7 + Vector3(0, -.6, 0), .5, .5, 8, Shape.tint("8a8478"))
			out.append(s)
		if name == "river":  # a little bridge-tender's house, and lamps that flash when it lifts
			var s := Shape.new(); var at := a.lerp(b, .5) + side * (half + 1.6); s.rod("concrete", at + Vector3(0, -3, 0), at, 1.2, 1.2, 10, Shape.tint("8a8478")); s.box("plaster", at + Vector3(0, 1.4, 0), Vector3(2.4, 2.8, 2.4), Shape.tint("d8cdb0")); HomeArt.hip(_at(s, at), Rect2(-1.2, -1.2, 2.4, 2.4), 2.8, .9, .35, "rooftile", Shape.tint("b0603c"), Shape.tint("e8e0cc")); s.xf = Transform3D.IDENTITY; out.append(s)
			for e in 4:  # glass all round: he has to see the masts
				s.xf = Transform3D(Basis(Vector3.UP, PI * .5 * e), at)
				if signf(s.xf.basis.z.dot(side)) < 0.0 and absf(s.xf.basis.z.dot(side)) > .5: s.box("wood", Vector3(-.5, 1.02, 1.21), Vector3(.86, 2.04, .04), Shape.tint("3f6a62"), "xXYZ"); s.box("chrome", Vector3(-.2, 1.0, 1.25), Vector3(.05, .05, .05), Shape.tint("c8b070")); s.quad("window", Vector3(.2, 1.1, 1.215), Vector3(1.0, 1.1, 1.215), Vector3(1.0, 2.1, 1.215), Vector3(.2, 2.1, 1.215), Shape.tint("e8e0cc"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(.02, 0))
				else: s.quad("window", Vector3(-.95, 1.1, 1.215), Vector3(.95, 1.1, 1.215), Vector3(.95, 2.1, 1.215), Vector3(-.95, 2.1, 1.215), Shape.tint("e8e0cc"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(.02, 0)); s.box("concrete", Vector3(0, 1.06, 1.24), Vector3(2.1, .08, .12), Shape.tint("e8e0cc"), "xXyYZ")
				s.box("concrete", Vector3(0, .14, 1.21), Vector3(2.46, .28, .06), Shape.tint("8c8272"), "xXYZ")
			s.xf = Transform3D.IDENTITY
	deck.call(Vector3(-640, 0, 110), Vector3(-396, 0, 110), CityMap.STREET_W * .5 + CityMap.WALK, "bay")
	for a in CityMap.AVENUES: if a.x < -700.0: deck.call(Vector3(a.x, 0, 241), Vector3(a.x, 0, 281), a.w * .5 + CityMap.WALK, "river")
	return out

static func _at(s: Shape, p: Vector3) -> Shape:
	s.xf = Transform3D(Basis.IDENTITY, p); return s

## The highway on stilts: deck, parapets, columns, and the dark strip under it.
static func highway() -> Array[Shape]:
	var out: Array[Shape] = []; var con := Shape.tint("a49c8e"); var x := CityData.RAIL_X; var z := -490.0; var y := 7.2
	while z < 770.0:
		var s := Shape.new(); var m := z + 15.0
		s.box("concrete", Vector3(x, y, m), Vector3(17.0, .9, 30.0), con, "xXyY", false, .5); s.quad("asphalt", Vector3(x - 8.0, y + .47, m + 15), Vector3(x + 8.0, y + .47, m + 15), Vector3(x + 8.0, y + .47, m - 15), Vector3(x - 8.0, y + .47, m - 15), Shape.tint("6a686e"))
		for e: float in [-1.0, 1.0]: s.box("concrete", Vector3(x + e * 8.3, y + .9, m), Vector3(.3, 1.0, 30.0), con, "xXY"); s.box("concrete", Vector3(x + e * 5.0, y - .8, m), Vector3(.9, .8, 30.0), con, "xXy", false, .5)
		var at := z + 2.0; var clear := true
		for t in CityMap.STREETS: if t.x0 < x and t.x1 > x and absf(t.z - at) < 10.0: clear = false
		for l: Dictionary in CityData.CROSS: if l.x0 < x and l.x1 > x and absf(l.z - at) < 5.0: at += 9.0
		if not clear: at += 11.5
		if not CityMap.in_water(x, at):
			s.box("concrete", Vector3(x, y - 1.35, at), Vector3(15.0, 1.1, 1.4), con, "xXyzZ", false, .7)
			for e: float in [-1.0, 1.0]: s.rod("concrete", Vector3(x + e * 5.2, 0, at), Vector3(x + e * 5.2, y - 1.8, at), .62, .62, 12, con, false); s.solid(Vector3(x + e * 5.2, 1.5, at), Vector3(1.1, 3, 1.1))
			var r := RandomNumberGenerator.new(); r.seed = int(at)  # names on the columns
			var tag: String = ["REY 305", "SMOKE", "TONE", "LIL D", "CRES", "MUTTI"][r.randi() % 6]; var old := s.xf; s.xf = Transform3D(Basis(Vector3.UP, PI * .5 * (r.randi() % 4)), Vector3(x + 5.2, 0, at)); var turn := s.xf; var paint := Shape.tint(["b83a5a", "2a6aa8", "1c1c20", "c8a030"][r.randi() % 4]); var run := -StrokeFont.width(tag, .30) * .5
			for ch in tag: var w := (3.2 if ch in " I1" else 5.6) * .05; s.xf = turn * Transform3D(Basis(Vector3.UP, (run + w * .5) / .63), Vector3.ZERO); StrokeFont.draw(s, "concrete", ch, Vector3(0, 1.5 + r.randf_range(-.03, .03), .606), .30, .018, paint); run += w  # round the column, as an arm would
			s.xf = old
		out.append(s); z += 30.0
	return out

static func boat(kind: int, r: RandomNumberGenerator) -> Shape:
	var s := Shape.new(); var hull := Shape.tint(["e8e4d8", "3a5a78", "d8d0b8", "5a7a68", "8a3a34"][r.randi() % 5]); var L: float = [7.0, 9.5, 12.0][kind]; var w := L * .16; var white := Shape.tint("e4e0d4")
	var ring := []; for k in 9: var t := k / 8.0; ring.append([lerpf(-L * .5, L * .5, t), w * (1.0 if t < .55 else sqrt(maxf(0.0, 1.0 - pow((t - .55) / .45, 2.0))))])
	for k in 8:
		for e: float in [-1.0, 1.0]:
			var a := Vector3(ring[k][1] * e, .75 + ring[k][0] * .03, -ring[k][0]); var b := Vector3(ring[k + 1][1] * e, .75 + ring[k + 1][0] * .03, -ring[k + 1][0]); var a1 := Vector3(a.x * .55, -.4, a.z); var b1 := Vector3(b.x * .55, -.4, b.z)
			if e < 0: s.quad("i.label", b1, a1, a, b, hull)
			else: s.quad("i.label", a1, b1, b, a, hull)
		s.quad("wood", Vector3(-ring[k][1], .62, -ring[k][0]), Vector3(ring[k][1], .62, -ring[k][0]), Vector3(ring[k + 1][1] + .001, .62, -ring[k + 1][0]), Vector3(-ring[k + 1][1], .62, -ring[k + 1][0]), Shape.tint("b09468"))
	s.box("i.label", Vector3(0, .15, L * .5), Vector3(w * 1.7, 1.1, .08), hull)
	match kind:
		0: s.box("i.label", Vector3(0, 1.0, .4), Vector3(w * 1.2, .7, 1.2), white); s.quad("glass", Vector3(-w * .6, 1.3, -.2), Vector3(w * .6, 1.3, -.2), Vector3(w * .5, 1.8, .1), Vector3(-w * .5, 1.8, .1), Color.WHITE); s.box("metal", Vector3(0, .7, L * .5 + .25), Vector3(.45, 1.1, .4), Shape.tint("2a2a2c"))
		1: s.rod("metal", Vector3(0, .6, -.6), Vector3(0, 11.0, -.6), .07, .05, 6, white); s.rod("metal", Vector3(0, 1.8, -.6), Vector3(0, 1.7, L * .42), .05, .05, 6, white); s.rod("fabric", Vector3(0, 1.95, -.4), Vector3(0, 1.85, L * .38), .16, .1, 7, Shape.tint("3a6a8a")); s.box("i.label", Vector3(0, .9, -.8), Vector3(w * 1.1, .6, 2.6), white); for q: float in [-L * .48, L * .48]: s.rod("metal", Vector3(0, 10.9, -.6), Vector3(0, .8, q), .008, .008, 3, Shape.tint("8a8a8a"), false)
		2: s.box("i.label", Vector3(0, 1.7, -L * .12), Vector3(w * 1.3, 2.2, 3.0), white); s.box("i.label", Vector3(0, 2.9, -L * .12), Vector3(w * 1.6, .12, 3.6), Shape.tint("8a3a34")); s.box("window", Vector3(0, 2.1, -L * .12 - 1.52), Vector3(w * 1.1, .7, .02), Shape.tint("8a867c"), "z"); s.rod("metal", Vector3(0, 2.9, 0), Vector3(0, 6.5, .6), .06, .04, 5, Shape.tint("6a6e68")); for k in 6: s.box("wood", Vector3(w * (.4 if k % 2 else -.4), .85 + (k / 2) * .36, L * .28), Vector3(.7, .34, .9), Shape.tint("9a8260"))
	return s

static func barricade() -> Shape:
	var s := Shape.new()
	for k in 3: s.box("wood", Vector3(0, .55 + k * .38, 0), Vector3(3.0, .24, .05), Shape.tint("e4dfd0")); for q in 5: s.box("wood", Vector3(-1.2 + q * .6, .55 + k * .38, .03), Vector3(.26, .24, .01), Shape.tint("d86a28"), "Z")
	for e: float in [-1.3, 1.3]: s.box("wood", Vector3(e, .75, 0), Vector3(.09, 1.5, .09), Shape.tint("8a7a60")); s.box("wood", Vector3(e, .05, 0), Vector3(.09, .09, 1.1), Shape.tint("8a7a60"))
	s.rod("i.label", Vector3(1.3, 1.55, 0), Vector3(1.3, 1.78, 0), .1, .1, 8, Shape.tint("ffb030", 1.0, .7)); s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, .8, 0)), Vector3(3.0, 1.6, .3)])
	return s

static func palm(r: RandomNumberGenerator) -> Dictionary:
	var s := Shape.new(); var h := r.randf_range(6.5, 10.0); var lean := Vector3(r.randf_range(-.9, .9), 0, r.randf_range(-.9, .9))
	var pts := []
	for k in 8: var t := k / 7.0; pts.append(Vector3(0, h * t, 0) + lean * t * t)
	for k in 7: s.rod("bark", pts[k], pts[k + 1], lerpf(.21, .12, k / 7.0) + (.08 if k == 0 else 0.0), lerpf(.21, .12, (k + 1) / 7.0), 7, Shape.tint("8a7a66", .9), false)
	var top: Vector3 = pts[7]
	for k in 6: s.rod("bark", top - Vector3(0, .3, 0), top + Vector3(cos(k), -.35, sin(k)) * .28, .1, .1, 5, Shape.tint("6a5a2c"))
	var l := Shape.new()
	var n := 17
	for k in n:
		var a := TAU * k / n + r.randf_range(-.15, .15); var up := r.randf_range(-.35, .95); var length := r.randf_range(2.5, 3.5)
		var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a))
		var g := Shape.tint(["4a7434", "3c6430", "5c8440", "6d7a3a"][r.randi() % 4], .75 if up > -.1 else .55)
		if up < -.25 and r.randf() < .5: g = Shape.tint("8a7040", .7)
		var prev := top; var pw := .06
		for q in 5:
			var t := (q + 1) / 5.0
			var p := top + out * length * t * (1.0 - .18 * t * t) + Vector3.UP * (up * length * t - 1.9 * t * t)
			var w: float = [.36, .52, .5, .36, .05][q]
			for e: float in [-1.0, 1.0]:
				var drop := Vector3(0, -.16, 0)
				var c0 := Color(g.r, g.g, g.b, 1.0 - t * .8)
				var a0 := prev + side * e * pw + drop * (pw * 2.0); var a1 := p + side * e * w + drop * (w * 2.0)
				l.quad("leaf", prev, p, a1, a0, c0, [Vector2(0, t - .2), Vector2(0, t), Vector2(1, t), Vector2(1, t - .2)])
			prev = p; pw = w
	return {"trunk": s, "leaves": l}

static func lamp() -> Shape:
	var s := Shape.new(); var c := Shape.tint("7f8480")
	s.rod("metal", Vector3.ZERO, Vector3(0, .5, 0), .14, .11, 8, c); s.rod("metal", Vector3(0, .5, 0), Vector3(0, 7.2, 0), .085, .055, 8, c)
	s.tube("metal", [Vector3(0, 7.15, 0), Vector3(.5, 7.45, 0), Vector3(1.5, 7.5, 0)], .035, c); s.box("metal", Vector3(1.75, 7.47, 0), Vector3(.7, .14, .26), c)
	s.box("label", Vector3(1.8, 7.385, 0), Vector3(.45, .04, .2), Shape.tint("ffc890", 1.0, .97), "xXyzZ")
	return s

static func payphone() -> Shape:
	var s := Shape.new(); var steel := Shape.tint("a8acae"); var blue := Shape.tint("24559a")
	s.box("metal", Vector3(0, .55, -.1), Vector3(.12, 1.1, .12), steel, "xXzZ"); s.box("metal", Vector3(0, 1.45, -.24), Vector3(.72, 1.1, .04), steel); s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, 1, -.1)), Vector3(.7, 2, .4)])
	for e: float in [-1.0, 1.0]: s.box("metal", Vector3(e * .36, 1.45, .0), Vector3(.03, 1.1, .5), steel)
	s.box("metal", Vector3(0, 2.08, .0), Vector3(.78, .22, .56), blue); StrokeFont.draw(s, "i.label", "PHONE", Vector3(0, 2.08, .29), .13, .009, Shape.tint("f0f0ea", 1.0, .4))
	s.box("i.label", Vector3(0, 1.94, .0), Vector3(.5, .02, .3), Shape.tint("e8f4ff", 1.0, .85), "y")
	s.box("metal", Vector3(0, 1.45, -.14), Vector3(.3, .55, .16), Shape.tint("2c2e32")); s.box("i.metal", Vector3(.04, 1.5, -.05), Vector3(.13, .17, .02), Shape.tint("d0d4d4"), "Z")
	s.tube("i.label", [Vector3(-.11, 1.66, -.03), Vector3(-.11, 1.34, -.03)], .028, Shape.tint("0f0f12"))
	s.box("metal", Vector3(0, 1.02, .0), Vector3(.66, .03, .42), steel); s.box("i.label", Vector3(0, 1.08, .0), Vector3(.26, .06, .34), Shape.tint("d8b838"))
	return s

static func bench() -> Shape:
	var s := Shape.new(); var w := Shape.tint("8a7048")
	for k in 4: s.box("wood", Vector3(0, .44, -.2 + k * .13), Vector3(1.7, .04, .1), w)
	for k in 3: s.box("wood", Vector3(0, .62 + k * .14, .27 + k * .03), Vector3(1.7, .1, .03), w)
	for e: float in [-.75, .75]: s.box("metal", Vector3(e, .22, 0), Vector3(.06, .44, .45), Shape.tint("3c4440")); s.box("metal", Vector3(e, .65, .29), Vector3(.05, .5, .05), Shape.tint("3c4440"))
	s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, .3, .05)), Vector3(1.7, .6, .55)])
	return s

static func dumpster() -> Shape:
	var s := Shape.new(); var g := Shape.tint(["2f5a44", "35506a"][0])
	s.box("metal", Vector3(0, .68, 0), Vector3(1.9, 1.1, 1.15), g, "xXyzZ", true, .6)
	for k in 5: s.box("metal", Vector3(-.8 + k * .4, .68, .59), Vector3(.07, 1.0, .05), g, "xXZ")
	s.box("metal", Vector3(-.48, 1.27, 0), Vector3(.92, .05, 1.2), Shape.tint("23262a")); s.box("metal", Vector3(.48, 1.31, -.08), Vector3(.92, .05, 1.15), Shape.tint("23262a"))
	for x: float in [-.8, .8]: for z: float in [-.4, .4]: s.rod("metal", Vector3(x, .07, z - .03), Vector3(x, .07, z + .03), .07, .07, 7, Shape.tint("1a1a1a"))
	s.box("label", Vector3(.75, .25, .72), Vector3(.5, .5, .25), Shape.tint("1d1c20")); s.box("label", Vector3(-1.2, .28, .1), Vector3(.45, .55, .5), Shape.tint("222026"))
	return s

static func small(kind: String) -> Shape:
	var s := Shape.new()
	match kind:
		"news":
			for k in 2:
				var x := -.27 + k * .54; var c := Shape.tint(["b83228", "2a5aa0"][k])
				s.box("metal", Vector3(x, .78, 0), Vector3(.48, .62, .42), c); s.box("i.label", Vector3(x, .86, .215), Vector3(.36, .32, .01), Shape.tint("d8d4c4"), "Z"); s.box("i.label", Vector3(x, .95, .222), Vector3(.3, .05, .004), Shape.tint("1c1a18"), "Z"); s.box("metal", Vector3(x, .24, 0), Vector3(.1, .48, .1), Shape.tint("333333"))
			s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, .55, 0)), Vector3(1.0, 1.1, .4)])
		"trash":
			s.rod("metal", Vector3.ZERO, Vector3(0, .85, 0), .27, .3, 12, Shape.tint("5a7060")); s.rod("metal", Vector3(0, .85, 0), Vector3(0, 1.02, 0), .31, .16, 12, Shape.tint("48584c")); s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, .5, 0)), Vector3(.5, 1, .5)])
		"hydrant":
			s.rod("metal", Vector3.ZERO, Vector3(0, .55, 0), .12, .11, 9, Shape.tint("c8a02c")); s.rod("metal", Vector3(0, .55, 0), Vector3(0, .72, 0), .14, .04, 9, Shape.tint("c8a02c")); s.rod("metal", Vector3(-.2, .42, 0), Vector3(.2, .42, 0), .055, .055, 7, Shape.tint("a88420")); s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, .4, 0)), Vector3(.3, .8, .3)])
		"mailbox": s.box("metal", Vector3(0, .75, 0), Vector3(.5, .75, .5), Shape.tint("24447a")); s.rod("metal", Vector3(-.25, 1.12, 0), Vector3(.25, 1.12, 0), .25, .25, 14, Shape.tint("24447a")); for x: float in [-.2, .2]: for z: float in [-.2, .2]: s.box("metal", Vector3(x, .19, z), Vector3(.05, .38, .05), Shape.tint("1c3258")); s.box("i.label", Vector3(0, .85, .255), Vector3(.3, .16, .01), Shape.tint("e4e0d4"), "Z"); s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, .6, 0)), Vector3(.5, 1.2, .5)])
		"stop": s.rod("metal", Vector3.ZERO, Vector3(0, 2.6, 0), .035, .035, 6, Shape.tint("8a8e88")); s.box("metal", Vector3(0, 2.4, 0), Vector3(.5, .6, .03), Shape.tint("2a5a8a")); StrokeFont.draw(s, "i.label", "BUS", Vector3(0, 2.45, .02), .18, .016, Shape.tint("f0ece0")); s.xf = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO); StrokeFont.draw(s, "i.label", "BUS", Vector3(0, 2.45, .02), .18, .016, Shape.tint("f0ece0")); s.xf = Transform3D.IDENTITY
		"domino":
			s.box("i.wood", Vector3(0, .74, 0), Vector3(1.0, .05, 1.0), Shape.tint("e0d4b8")); s.rod("metal", Vector3.ZERO, Vector3(0, .74, 0), .06, .06, 7, Shape.tint("3a3c3a")); for k in 9: s.box("i.label", Vector3(-.3 + (k % 5) * .13, .775, -.1 + (k / 5) * .16 + (k % 2) * .05), Vector3(.05, .016, .1) if k % 2 else Vector3(.1, .016, .05), Shape.tint("f0ece0"))
			for k in 4: var a := k * PI * .5; var c := Vector3(sin(a), 0, cos(a)) * .85; s.box("wood", c + Vector3(0, .44, 0), Vector3(.42, .05, .42), Shape.tint("8a5a34")); for e: float in [-.17, .17]: for q: float in [-.17, .17]: s.box("wood", c + Vector3(e, .22, q), Vector3(.04, .44, .04), Shape.tint("6a4428"))
			s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, .4, 0)), Vector3(1.0, .8, 1.0)])
		"pole":
			s.rod("bark", Vector3.ZERO, Vector3(0, 9.5, 0), .16, .11, 7, Shape.tint("5f4c3a")); s.box("wood", Vector3(0, 8.9, 0), Vector3(2.4, .12, .1), Shape.tint("5a4736")); s.rod("metal", Vector3(.35, 7.4, .1), Vector3(.35, 8.3, .1), .22, .22, 9, Shape.tint("8a9090"))
			for x: float in [-1.0, 0.0, 1.0]: s.rod("label", Vector3(x, 8.95, 0), Vector3(x, 9.1, 0), .04, .03, 6, Shape.tint("4a6a5a"))
			s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)), Vector3(.3, 4, .3)])
		"umbrella":
			s.rod("wood", Vector3.ZERO, Vector3(0, 2.1, 0), .025, .025, 6, Shape.tint("d8d0c0"))
			for k in 10:
				var a := TAU * k / 10; var b := TAU * (k + 1) / 10; var c := Shape.tint("d8574a" if k % 2 else "e8dfc8", .9)
				var p := Vector3(cos(a) * 1.2, 1.8, sin(a) * 1.2); var q := Vector3(cos(b) * 1.2, 1.8, sin(b) * 1.2); var t := Vector3(0, 2.25, 0)
				s.quad("fabric", q, p, t, t + Vector3(.001, 0, 0), c); s.quad("fabric", p, q, t, t + Vector3(.001, 0, 0), Color(c.r * .5, c.g * .5, c.b * .5))
			for e: float in [-.8, .8]: s.box("fabric", Vector3(e, .28, .1), Vector3(.6, .05, 1.3), Shape.tint("4f8f98")); s.box("fabric", Vector3(e, .5, -.62), Vector3(.6, .5, .05), Shape.tint("4f8f98")); s.box("wood", Vector3(e, .13, .1), Vector3(.5, .26, 1.1), Shape.tint("cbbf9f"), "xXzZ")
		"tower":
			for x: float in [-1.2, 1.2]: for z: float in [-1.2, 1.2]: s.box("wood", Vector3(x, 1.0, z), Vector3(.16, 2.4, .16), Shape.tint("d9d0bc")); s.solids.append([Transform3D(Basis.IDENTITY, Vector3(x, 1, z)), Vector3(.2, 2.4, .2)])
			s.box("wood", Vector3(0, 2.15, 0), Vector3(3.4, .14, 3.4), Shape.tint("d9d0bc")); s.box("siding", Vector3(0, 3.3, .2), Vector3(2.2, 2.2, 2.0), Shape.tint("e8927c")); s.box("wood", Vector3(0, 4.5, 0), Vector3(3.0, .16, 3.0), Shape.tint("59b0b0")); s.quad("window", Vector3(-.6, 2.9, 1.21), Vector3(.6, 2.9, 1.21), Vector3(.6, 3.9, 1.21), Vector3(-.6, 3.9, 1.21), Shape.tint("ffffff"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(2, 0))
			for e: float in [-1.6, 1.6]: s.box("wood", Vector3(e, 2.75, 0), Vector3(.06, .06, 3.3), Shape.tint("d9d0bc")); s.box("wood", Vector3(e, 2.5, 1.6), Vector3(.06, .6, .06), Shape.tint("d9d0bc"))
			for k in 8: s.box("wood", Vector3(0, .25 * k, 3.2 - k * .2), Vector3(.9, .05, .18), Shape.tint("d9d0bc"))
		"signal":
			s.rod("metal", Vector3.ZERO, Vector3(0, 5.4, 0), .09, .07, 8, Shape.tint("6a6e68")); s.tube("metal", [Vector3(0, 5.3, 0), Vector3(4.6, 5.6, 0)], .05, Shape.tint("6a6e68")); s.solids.append([Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), Vector3(.22, 3, .22)])
			s.box("metal", Vector3(4.4, 5.1, 0), Vector3(.34, .95, .26), Shape.tint("c49a28"))
			for k in 3: s.rod("metal", Vector3(4.4, 5.4 - k * .3, .13), Vector3(4.4, 5.4 - k * .3, .15), .1, .1, 10, Shape.tint("101010"))
	return s
