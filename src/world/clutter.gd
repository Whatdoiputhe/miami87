class_name Clutter
extends RefCounted
## What people leave outdoors: the working river, the ground under the highway, and lots nobody mows.

const FLAT := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
static func item(kind: String, r: RandomNumberGenerator) -> Shape:
	var s := Shape.new(); var t := func(h: String, k := 1.0) -> Color: return Shape.tint(h, k)
	match kind:
		"traps":  # lobster traps, stacked as they always are
			for i in 11:
				var lay := i / 4; var x := -1.35 + (i % 4) * .9 + lay * .42; if lay == 2 and i % 4 > 2: break
				var y := .22 + lay * .42; var a := r.randf_range(-.06, .06); s.xf = Transform3D(Basis(Vector3.UP, a), Vector3(x, y, 0))
				for e: float in [-1.0, 1.0]:
					for k in 5: s.box("wood", Vector3(0, -.17 + k * .085, e * .3), Vector3(.82, .045, .02), t.call("9a8a6a", r.randf_range(.8, 1.1)), "XxYyZz")
					s.box("wood", Vector3(e * .4, 0, 0), Vector3(.03, .40, .58), t.call("8a7a5c"))
				for k in 5: s.box("wood", Vector3(0, .20, -.24 + k * .12), Vector3(.82, .02, .05), t.call("a09070", r.randf_range(.85, 1.1)))
			s.xf = Transform3D.IDENTITY; s.solid(Vector3(.2, .6, 0), Vector3(3.6, 1.2, .7))
		"net":  # a mound of green net and its floats
			for i in 26: var a := r.randf() * TAU; var d := sqrt(r.randf()) * 1.1; var h := (1.15 - d) * .55; s.rod("fabric", Vector3(cos(a) * d, h * .3, sin(a) * d), Vector3(cos(a + .5) * d * .8, h + .05, sin(a + .5) * d * .8), .22, .16, 6, t.call(["2f6a58", "386f5a", "28584c"][i % 3], r.randf_range(.7, 1.1)))
			for i in 9: var a := r.randf() * TAU; var d := r.randf_range(.5, 1.25); s.rod("trimmat", Vector3(cos(a) * d, .10 + (1.2 - d) * .45, sin(a) * d), Vector3(cos(a) * d + .14, .12 + (1.2 - d) * .45, sin(a) * d), .06, .06, 7, t.call("e8792a"))
			s.solid(Vector3(0, .3, 0), Vector3(1.7, .6, 1.7))
		"crates":
			for i in 7: var c := Vector3([-.62, .02, .66, -.3, .36, -.6, .7][i], [.17, .17, .17, .51, .51, .17, .17][i], [0, 0, 0, 0, .02, .56, .6][i]); s.box("trimmat", c, Vector3(.56, .32, .42), t.call(["d8d0bc", "4a6a8a", "a83a2e"][r.randi() % 3], .9)); s.box("trimmat", c + Vector3(0, .162, 0), Vector3(.48, .004, .34), t.call("2a2a26"), "Y")
			s.solid(Vector3(0, .35, .15), Vector3(1.9, .7, 1.1))
		"drums":
			for i in 4: var c := Vector3([-.62, 0, .64, .2][i], 0, [0, .1, -.05, .66][i]); var col: Color = t.call(["2a4a6a", "7a3a22", "4a4a48", "a8842a"][r.randi() % 4]); s.rod("metal", c, c + Vector3(0, .88, 0), .29, .29, 14, col); for y: float in [.02, .29, .58, .86]: s.rod("metal", c + Vector3(0, y - .012, 0), c + Vector3(0, y + .012, 0), .302, .302, 14, col, false)
			s.solid(Vector3(0, .45, .15), Vector3(1.8, .9, 1.1))
		"shack":  # fish, cash only
			s.box("siding", Vector3(0, 1.25, 0), Vector3(4.2, 2.5, 2.6), t.call("6fa8a0"), "xXyYzZ", true); s.box("wood", Vector3(0, 2.62, .35), Vector3(4.9, .10, 3.9), t.call("8a8a84")); s.quad("trimmat", Vector3(-1.5, 1.05, 1.31), Vector3(1.0, 1.05, 1.31), Vector3(1.0, 2.05, 1.31), Vector3(-1.5, 2.05, 1.31), t.call("14181a"))
			s.box("wood", Vector3(-.25, 1.0, 1.5), Vector3(2.7, .06, .46), t.call("c8b48a")); s.box("wood", Vector3(-.25, 2.35, 1.95), Vector3(3.2, .05, 1.3), t.call("d8d0b8")); s.box("trimmat", Vector3(1.6, 1.0, 1.31), Vector3(.8, 1.95, .04), t.call("3a5a68")); s.box("i.label", Vector3(0, 3.05, 1.1), Vector3(3.0, .62, .06), t.call("e8e0c8"))
			StrokeFont.draw(s, "i.label", "FRESH FISH", Vector3(0, 3.05, 1.14), .34, .035, t.call("1f4a78")); StrokeFont.draw(s, "i.label", "SHRIMP 2 LB 5.00", Vector3(-.25, .78, 1.32), .13, .014, t.call("a8322a"))
			for i in 3: s.box("trimmat", Vector3(-1.4 + i * .62, .22, 1.95), Vector3(.52, .40, .38), t.call("ece8dc"))
		"cart":
			for e: float in [-.26, .26]:
				for k in 5: s.rod("chrome", Vector3(-.42, .52 + k * .10, e), Vector3(.42, .48 + k * .12, e), .007, .007, 4, t.call("9a9ea2"))
			for k in 8: s.rod("chrome", Vector3(-.42 + k * .12, .50, -.26), Vector3(-.42 + k * .12, .50, .26), .006, .006, 4, t.call("9a9ea2")); s.rod("chrome", Vector3(-.42 + k * .12, .50, .26), Vector3(-.42 + k * .12, .95, .26), .006, .006, 4, t.call("9a9ea2")); s.rod("chrome", Vector3(-.42 + k * .12, .50, -.26), Vector3(-.42 + k * .12, .95, -.26), .006, .006, 4, t.call("9a9ea2"))
			s.rod("trimmat", Vector3(-.50, 1.0, -.27), Vector3(-.50, 1.0, .27), .018, .018, 6, t.call("a8322a")); for x: float in [-.35, .35]: for e: float in [-.22, .22]: s.rod("trimmat", Vector3(x, .07, e - .02), Vector3(x, .07, e + .02), .07, .07, 8, t.call("1c1c1e")); s.rod("chrome", Vector3(x, .10, e), Vector3(x, .5, e), .009, .009, 4, t.call("8a8e92"))
			s.box("fabric", Vector3(.02, .72, 0), Vector3(.74, .42, .46), t.call(["4a5a48", "6a5a4a", "3a4a5e"][r.randi() % 3])); s.box("fabric", Vector3(.1, .96, .04), Vector3(.5, .12, .36), t.call("8a8070")); s.solid(Vector3(0, .5, 0), Vector3(.95, 1.0, .6))
		"camp":  # somebody lives here
			s.box("fabric", Vector3(0, .10, 0), Vector3(1.95, .20, .95), t.call("b8b0a0", .8)); s.box("fabric", Vector3(-.2, .225, .02), Vector3(1.4, .07, .9), t.call(["5a4a6a", "4a5a48", "7a4a3a"][r.randi() % 3])); s.box("fabric", Vector3(.78, .25, 0), Vector3(.32, .10, .6), t.call("a09a88"))
			for k in 4: s.box("i.wood", Vector3(-.4 + k * .52, .52, -.78), Vector3(.5, 1.04, .02), t.call("a88a5a", r.randf_range(.75, 1.0)))
			for k in 5: s.rod("glass", Vector3(1.3 + k * .13, 0, .3 - k * .1), Vector3(1.3 + k * .13, .22, .3 - k * .1), .035, .03, 6, t.call(["4a6a3a", "6a4a22"][k % 2])); s.box("trimmat", Vector3(1.35, .16, -.4), Vector3(.40, .32, .30), t.call("3a6a9a"))
			s.solid(Vector3(.2, .3, -.6), Vector3(2.2, .6, .4))
		"couch":
			var c: Color = t.call(["6a4a3a", "5a6a4a", "7a6a4a"][r.randi() % 3], .8); s.box("fabric", Vector3(0, .28, 0), Vector3(1.9, .30, .82), c); s.box("fabric", Vector3(0, .62, -.34), Vector3(1.9, .56, .20), c); for e: float in [-.92, .92]: s.box("fabric", Vector3(e, .42, 0), Vector3(.20, .42, .84), c)
			s.box("fabric", Vector3(-.42, .46, .06), Vector3(.78, .12, .62), t.call("8a7a5a", .7)); s.solid(Vector3(0, .45, 0), Vector3(2.0, .9, .85))
		"tires":
			for i in 7: var c := Vector3([0, .04, -.02, .8, .76, .3, -.75][i], .10 + [0, 1, 2, 0, 1, 0, 0][i] * .20, [0, .03, -.04, .1, .06, .8, .3][i]); s.rod("trimmat", c - Vector3(0, .095, 0), c + Vector3(0, .095, 0), .33, .33, 13, t.call("1e1e20", r.randf_range(.8, 1.3))); s.rod("trimmat", c + Vector3(0, .096, 0), c + Vector3(0, .097, 0), .17, .17, 10, t.call("0c0c0d"))
			s.solid(Vector3(.1, .3, .2), Vector3(1.7, .6, 1.2))
		"rubble":
			for i in 15: var a := r.randf() * TAU; var d := sqrt(r.randf()) * 1.5; var z := r.randf_range(.10, .38); s.xf = Transform3D(Basis(Vector3(r.randf(), r.randf(), r.randf()).normalized(), r.randf() * 3.0), Vector3(cos(a) * d, z * .32, sin(a) * d)); s.box("concrete" if i % 3 else "brick", Vector3.ZERO, Vector3(z * 1.4, z * .7, z), t.call("a8a294" if i % 3 else "8a4a38"))
			s.xf = Transform3D.IDENTITY
		"weeds":
			for i in 17:  # tufts: blades from one root, longest in the middle, bent by their own weight
				var a := r.randf() * TAU; var d := sqrt(r.randf()) * 2.5; var root := Vector3(cos(a) * d, -.02, sin(a) * d); var h := r.randf_range(.16, .46); var col: Color = t.call(["6f7d3c", "8c8446", "5c7032", "a09458"][i % 4], r.randf_range(.8, 1.1))
				for b in 8:
					var g := b * TAU / 8.0 + r.randf() * .6; var out := Vector3(cos(g), 0, sin(g)); var side := Vector3(-out.z, 0, out.x) * r.randf_range(.010, .018); var l := h * r.randf_range(.65, 1.0); var fall := r.randf_range(.15, .55); var o := root + out * .02
					var mid := o + Vector3(0, l * .62, 0) + out * l * fall * .35; var tip := o + Vector3(0, l * (1.0 - fall * .35), 0) + out * l * fall; var c0 := Color(col.r * .55, col.g * .55, col.b * .55, 1.0); var c1 := Color(col.r, col.g, col.b, .8)
					s.quad("leaf", o - side, o + side, mid + side * .8, mid - side * .8, c0, FLAT, c1); s.quad("leaf", mid - side * .8, mid + side * .8, tip + side * .1, tip - side * .1, c1, FLAT, Color(col.r * 1.15, col.g * 1.1, col.b, .6))
				if i % 6 == 0: for b in 3: var st := root + Vector3(r.randf_range(-.05, .05), 0, r.randf_range(-.05, .05)); s.rod("trimmat", st, st + Vector3(r.randf_range(-.06, .06), h * 1.7, r.randf_range(-.06, .06)), .004, .003, 3, t.call("7a6a3a")); s.box("trimmat", st + Vector3(0, h * 1.7, 0), Vector3(.03, .03, .03), t.call(["e0c840", "e8e4da", "b87ab0"][i % 3]))
		"bollard": s.rod("metal", Vector3.ZERO, Vector3(0, .46, 0), .15, .12, 10, t.call("2a2c2e")); s.rod("metal", Vector3(0, .46, 0), Vector3(0, .58, 0), .20, .18, 10, t.call("2a2c2e")); s.solid(Vector3(0, .3, 0), Vector3(.35, .6, .35))
		"fire":  # a drum with holes punched in it
			s.rod("metal", Vector3.ZERO, Vector3(0, .84, 0), .28, .29, 12, t.call("4a3226"), false); s.rod("neon", Vector3(0, .78, 0), Vector3(0, .79, 0), .26, .26, 12, Shape.tint("ff8a30", 1.0, .8)); s.solid(Vector3(0, .42, 0), Vector3(.6, .84, .6))
			for k in 6: var a := TAU * k / 6.0; s.box("neon", Vector3(cos(a) * .286, .28, sin(a) * .286), Vector3(.05, .05, .05), Shape.tint("ff7a20", 1.0, .7))
		"nets_up":  # nets hung to dry between two poles
			for e: float in [-2.2, 2.2]: s.rod("bark", Vector3(e, 0, 0), Vector3(e, 2.7, 0), .07, .06, 7, t.call("6a5a48")); s.solid(Vector3(e, 1.3, 0), Vector3(.2, 2.6, .2))
			s.rod("bark", Vector3(-2.2, 2.55, 0), Vector3(2.2, 2.55, 0), .04, .04, 6, t.call("6a5a48"))
			for k in 24: var x := -2.1 + k * .183; var y := .5 + .35 * sin(k * .7); s.rod("fabric", Vector3(x, 2.55, 0), Vector3(x + .10, y, .08 * sin(k * 1.3)), .010, .008, 3, t.call("3f7a66")); s.rod("fabric", Vector3(x + .16, 2.55, 0), Vector3(x - .05, y + .1, .08 * sin(k * 1.3)), .010, .008, 3, t.call("3a7060"))
			for y: float in [.9, 1.3, 1.7, 2.1]: s.rod("fabric", Vector3(-2.1, y, .03), Vector3(2.1, y, .03), .008, .008, 3, t.call("3f7a66"))
	return s

## [kind, position, yaw] for everything, and lights as [position, colour, range].
static func layout(map: CityMap, r: RandomNumberGenerator) -> Dictionary:
	var out := []; var lights := []
	var free_ := func(p: Vector3, gap := 1.6) -> bool:
		for a in CityMap.AVENUES: if absf(p.x - a.x) < a.w * .5 + CityMap.WALK + 2.4 and p.z > 230.0 and p.z < 292.0 and p.x < -640.0: return false  # the bridges are wider than the road that reaches them
		if map.building_at(p) >= 0 or CityMap.kind_at(p.x, p.z) in ["road", "bridge", "walk", "span", "water", "alley"] or map.blocks_door(p, 2.5): return false
		for b in map.buildings: if b.rect.grow(gap).has_point(Vector2(p.x, p.z)): return false
		for q: Array in out: if q[1].distance_to(p) < 2.6 + gap: return false
		return map.off_path(p, 1.5).distance_to(p) < .05
	var quay := ["traps", "net", "crates", "nets_up", "traps", "bollard", "drums", "crates", "net"]
	for side: Array in [[238.6, PI], [283.6, 0.0]]:
		var x := -1078.0; var k := 0
		while x < -652.0:
			var p := Vector3(x, 0, side[0]); if free_.call(p): out.append([quay[(k * 5 + int(side[0])) % quay.size()], p, side[1] + r.randf_range(-.12, .12)]); k += 1
			x += r.randf_range(8.0, 17.0)
	for x: float in [-1022.0, -742.0]: for z: float in [234.5, 236.0]: var p := Vector3(x, 0, z); if free_.call(p, 3.0): out.append(["shack", p, 0.0]); break
	var under := ["camp", "tires", "cart", "rubble", "couch", "camp", "weeds", "drums", "fire", "rubble"]; var n := 0; var z := CityMap.NORTH + 8.0
	while z < CityMap.SOUTH - 6.0:
		var p := Vector3(CityData.RAIL_X + r.randf_range(-3.2, 3.2), 0, z); if free_.call(p, .8): out.append([under[n % under.size()], p, r.randf() * TAU]); n += 1; if under[(n - 1) % under.size()] == "fire": lights.append([p + Vector3(0, 1.2, 0), Color(1.0, .52, .2), 7.0])
		z += r.randf_range(7.0, 13.0)
	z = CityMap.NORTH + 14.0
	while z < CityMap.SOUTH:
		if not CityMap.in_water(CityData.RAIL_X, z): lights.append([Vector3(CityData.RAIL_X, 5.4, z), Color(1.0, .66, .34), 15.0])
		z += 30.0
	for k in 700:  # the edges of things, and lots waiting for somebody to build
		var p := Vector3(r.randf_range(CityMap.WEST + 3.0, -650.0), 0, r.randf_range(CityMap.NORTH + 4.0, CityMap.SOUTH - 4.0)) if k % 5 < 4 else Vector3(r.randf_range(-390.0, 100.0), 0, r.randf_range(-100.0, 440.0)); var kind := CityMap.kind_at(p.x, p.z)
		if kind not in ["lot", "grass", "dirt"] or not free_.call(p, 1.2): continue
		if CityMap.kind_at(p.x + 2.6, p.z) in ["walk", "road"] or CityMap.kind_at(p.x - 2.6, p.z) in ["walk", "road"] or CityMap.kind_at(p.x, p.z + 2.6) in ["walk", "road"] or CityMap.kind_at(p.x, p.z - 2.6) in ["walk", "road"]: continue
		var poor := kind != "grass" and CityMap.area_at(p) in ["Overtown", "Little Havana", "the River", "Downtown"]; if not poor and k % 3: continue
		out.append([["weeds", "weeds", "weeds", "rubble", "weeds", "tires"][r.randi() % 6] if poor else "weeds", p, r.randf() * TAU])
	return {"items": out, "lights": lights}
