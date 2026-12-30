class_name StreetArt
## Ground, roads, beach and everything standing on them.

const CURB := .13

## Height of whatever is underfoot. Characters and cars stand on this, so nobody can fall through the world.
static func ground(p: Vector3) -> float:
	var road := 0.0
	for a in CityMap.AVENUES: road = maxf(road, 1.0 - smoothstep(-.0, .16, absf(p.x - a.x) - a.w * .5))
	if p.x < CityMap.AVENUES[2].x:
		for s in CityMap.STREETS: road = maxf(road, 1.0 - smoothstep(0.0, .16, absf(p.z - s.z) - CityMap.STREET_W * .5))
	if road > 0.0:
		var ramp := 0.0  # curb cuts at crossings
		for s in CityMap.STREETS:
			var dz := absf(absf(p.z - s.z) - (CityMap.STREET_W * .5 + CityMap.WALK * .5))
			if dz < 1.3: ramp = 1.0
		return -CURB * road * (1.0 if ramp < .5 else .6)
	if p.x > 106.0: return -.05 - 1.25 * smoothstep(126.0, 166.0, p.x) + sin(p.x * .7 + p.z * .13) * .035 * smoothstep(106, 112, p.x)
	return 0.0

## What it sounds and stains like underfoot.
static func surface(map: CityMap, p: Vector3) -> String:
	var b := map.building_at(p)
	if b >= 0: return {"check": "tile", "terrazzo": "tile"}.get(map.buildings[b].plan.floor, map.buildings[b].plan.floor)
	if ground(p) < -.02 and p.x < 90.0: return "asphalt"
	if p.x > 106.0: return "sand"
	if p.x > 89.0 and absf(p.x - 96.0) > 1.6: return "grass"
	for i in 2: if absf(p.x - CityMap.alley_x(i)) < 5.0: return "asphalt"
	return "concrete"

static func ground_shapes() -> Array[Shape]:
	var out: Array[Shape] = []
	var con := Shape.tint("a39c90"); var road := Shape.tint("6a686e"); var alley := Shape.tint("8a8480")
	var z := CityMap.NORTH - 30.0
	# Slabs in 22 m rows keep each mesh under the light limit.
	while z < CityMap.SOUTH + 30.0:
		var z1 := z + 22.0
		var xs := [CityMap.WEST - 22.0, -156.0]
		for a in CityMap.AVENUES: xs.append_array([a.x - a.w * .5, a.x, a.x + a.w * .5])
		xs.append_array([-100.0, CityMap.alley_x(0) - 5.0, CityMap.alley_x(0) + 5.0, -48.0, 5.0, CityMap.alley_x(1) - 6.0, CityMap.alley_x(1) + 6.0, 55.0, 89.0, 94.4, 97.6, 106.0])
		xs.sort()
		for i in xs.size() - 1:
			var x0: float = xs[i]; var x1: float = xs[i + 1]
			var s := Shape.new(); var c := (x0 + x1) * .5
			var avenue := false
			for a in CityMap.AVENUES: if absf(c - a.x) < a.w * .5: avenue = true
			var cuts := [z, z1]
			if c < 85.0:
				for q in CityMap.STREETS:
					for e: float in [-1.0, 1.0]:
						var v: float = q.z + e * CityMap.STREET_W * .5
						if v > z and v < z1: cuts.append(v)
			cuts.sort()
			for k in cuts.size() - 1:
				var a0: float = cuts[k]; var a1: float = cuts[k + 1]; var m := (a0 + a1) * .5
				var street := false
				if c < 85.0:
					for q in CityMap.STREETS: if absf(m - q.z) < CityMap.STREET_W * .5: street = true
				var y := -CURB if avenue or street else 0.0
				var mat := "asphalt" if avenue or street else "concrete"; var col := road if avenue or street else con
				if not (avenue or street):
					for q in 2: if absf(c - CityMap.alley_x(q)) < 5.5: mat = "asphalt"; col = alley
					if (c > 89.0 and c < 94.4) or (c > 97.6 and c < 106.0): mat = "grass"; col = Shape.tint("4f7a38")
				s.quad(mat, Vector3(x0, y, a1), Vector3(x1, y, a1), Vector3(x1, y, a0), Vector3(x0, y, a0), col)
				if avenue or street:  # curbs around this patch
					var cc := Shape.tint("b5ad9e")
					for e: float in [-1.0, 1.0]:
						var bx := x0 if e < 0 else x1
						if not _road(Vector2(bx + e * .3, m)): s.box("concrete", Vector3(bx - e * .001, -CURB * .5, m), Vector3(.02, CURB, a1 - a0), cc, "X" if e < 0 else "x")
						var bz := a0 if e < 0 else a1
						if not _road(Vector2(c, bz + e * .3)): s.box("concrete", Vector3(c, -CURB * .5, bz), Vector3(x1 - x0, CURB, .02), cc, "Z" if e < 0 else "z")
			out.append(s)
		var sand := Shape.new()
		for i in 14:
			for k in 2:
				var x0 := 106.0 + i * 5.0; var a0 := z + k * 11.0
				var q := func(x: float, zz: float) -> Vector3: return Vector3(x, ground(Vector3(x, 0, zz)), zz)
				var c0 := Shape.tint("d8c39a").lerp(Shape.tint("8d7a5e"), smoothstep(148, 158, x0)); var c1 := Shape.tint("d8c39a").lerp(Shape.tint("8d7a5e"), smoothstep(148, 158, x0 + 5.0))
				sand.quad("sand", q.call(x0, a0 + 11.0), q.call(x0, a0), q.call(x0 + 5.0, a0), q.call(x0 + 5.0, a0 + 11.0), c0, [], c1)
		for p: Shape.Part in sand.parts.values():  # wound for the other handedness: flip to face up
			for k in range(0, p.i.size(), 3): var t := p.i[k + 1]; p.i[k + 1] = p.i[k + 2]; p.i[k + 2] = t
			for k in p.n.size(): p.n[k] = Vector3(.02, 1, 0).normalized()
			for k in p.v.size(): p.uv[k] = Vector2(p.v[k].x, p.v[k].z)
		out.append(sand)
		z = z1
	return out

static func _road(p: Vector2) -> bool:
	for a in CityMap.AVENUES: if absf(p.x - a.x) < a.w * .5: return true
	if p.x < 80.0: for s in CityMap.STREETS: if absf(p.y - s.z) < CityMap.STREET_W * .5: return true
	return false

static func markings() -> Shape:
	var s := Shape.new()
	var white := Shape.tint("c9c6bb", .8); var yellow := Shape.tint("c89a2c", .85); var y := -CURB + .006
	var strip := func(x: float, z: float, w: float, l: float, c: Color) -> void: s.quad("concrete", Vector3(x - w * .5, y, z + l * .5), Vector3(x + w * .5, y, z + l * .5), Vector3(x + w * .5, y, z - l * .5), Vector3(x - w * .5, y, z - l * .5), c)
	for a in CityMap.AVENUES:
		var z := CityMap.NORTH - 24.0
		while z < CityMap.SOUTH + 24.0:
			var cross := false
			for q in CityMap.STREETS: if absf(z - q.z) < 10.5: cross = true
			if not cross:
				for e: float in [-.13, .13]: strip.call(a.x + e, z, .1, 2.0, yellow)
				if a.lanes == 2 and fmod(absf(z), 8.0) < 3.0: for e: float in [-3.55, 3.55]: strip.call(a.x + e, z, .11, 2.0, white)
			z += 2.0
		for q in CityMap.STREETS:
			for e: float in [-1.0, 1.0]:
				var cz: float = q.z + e * (CityMap.STREET_W * .5 + CityMap.WALK * .5)
				var n := int(a.w / 1.0)
				for k in n: strip.call(a.x - a.w * .5 + (k + .5) * a.w / n, cz, .5, 2.4, white)
				strip.call(a.x - e * a.w * .25, cz + e * 2.0, a.w * .46, .35, white)
	for q in CityMap.STREETS:
		var x := CityMap.WEST - 20.0
		while x < 74.0:
			var cross := false
			for a in CityMap.AVENUES: if absf(x - a.x) < a.w * .5 + 5.0: cross = true
			if not cross: strip.call(x, q.z, 1.8, .11, yellow)
			x += 3.2
		for a in CityMap.AVENUES:
			for e: float in [-1.0, 1.0]:
				if a.x + e * 8 > 80.0: continue
				var cx: float = a.x + e * (a.w * .5 + CityMap.WALK * .5)
				for k in 9: strip.call(cx, q.z - 4.0 + k, 2.4, .5, white)
	# Oil stains where cars stop, patches where the road was dug up.
	var r := RandomNumberGenerator.new(); r.seed = 41
	for k in 160:
		var a: Dictionary = CityMap.AVENUES[r.randi() % 3]
		strip.call(a.x + r.randf_range(-.4, .4) * a.w, r.randf_range(-20, 350), r.randf_range(.6, 2.6), r.randf_range(.8, 4.0), Shape.tint("3a393c", r.randf_range(.7, 1.2)))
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
	s.box("label", Vector3(1.8, 7.385, 0), Vector3(.45, .04, .2), Shape.tint("ffb868", 1.0, .97), "xXyzZ")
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
