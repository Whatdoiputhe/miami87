class_name Furniture
## One function per thing in a floor plan. Local frame: item centred, its front toward -z' as the plan's r says.

## A straight flight in a hall: the wall on its left, a rail on its right. It starts at +z and climbs toward -z.
## On the top floor there is only the hole it comes up through.
static func _stairs(s: Shape, b: Dictionary, w: float, d: float) -> void:
	var p: Dictionary = b.plan; if p.stair.out: return  # drawn with the street
	var wood: bool = b.style == "rooming"; var step := "i.wood" if wood else "i.terrazzo"; var tone := Shape.tint("7a5638" if wood else "a89a84"); var riser := BuildingArt._k(tone, .72); var x := w * .5
	var iron := Shape.tint("5a3c26" if wood else "3a3a3c"); var side := Shape.tint("8a7a62" if wood else "b8ac90")
	if p.level > 0:  # nobody falls down it
		HomeArt._rail(s, Vector3(x, 0, d * .5 if p.top else -d * .02), Vector3(x, 0, -d * .5), iron, .95, .16)
		if p.top: HomeArt._rail(s, Vector3(-x, 0, d * .5), Vector3(x, 0, d * .5), iron, .95, .16); s.solid(Vector3(0, .55, d * .5), Vector3(w, 1.1, .06)); s.solid(Vector3(x, .55, 0), Vector3(.06, 1.1, d)); return
	var rise: float = BuildingArt.UP if p.level > 0 else BuildingArt.H; var n := roundi(rise / .185); var up := rise / n; var run := d / n
	for k in n:
		var z := d * .5 - (k + .5) * run; var y := (k + 1) * up; var under := 0.0 if p.level == 0 else maxf(0.0, y - .42)
		s.box(step, Vector3(0, y - .02, z + .01), Vector3(w, .04, run + .02), tone, "xXyYzZ"); s.box(step, Vector3(0, y - up * .5, z + run * .5 - .01), Vector3(w, up, .02), riser, "Z")
		s.quad("i.plaster", Vector3(x, under, z + run * .5), Vector3(x, under, z - run * .5), Vector3(x, y - .02, z - run * .5), Vector3(x, y - .02, z + run * .5), side)
		s.quad("i.plaster", Vector3(-x, under, z - run * .5), Vector3(-x, under, z + run * .5), Vector3(-x, y - .02, z + run * .5), Vector3(-x, y - .02, z - run * .5), side)
	if p.level > 0: var a := minf(d * .5, d * .5 - run * 1.3); s.quad("i.plaster", Vector3(-x, rise - .42, -d * .5), Vector3(x, rise - .42, -d * .5), Vector3(x, 0, a), Vector3(-x, 0, a), BuildingArt._k(side, .7)); s.quad("i.plaster", Vector3(x, rise - .42, -d * .5), Vector3(-x, rise - .42, -d * .5), Vector3(-x, rise - .04, -d * .5), Vector3(x, rise - .04, -d * .5), side)
	else:
		s.quad("i.plaster", Vector3(x, 0, -d * .5), Vector3(-x, 0, -d * .5), Vector3(-x, rise - .04, -d * .5), Vector3(x, rise - .04, -d * .5), BuildingArt._k(side, .8), [], side)
		s.box("i.wood", Vector3(x + .01, .85, -d * .5 + .62), Vector3(.03, 1.7, .72), Shape.tint("6a4a34"), "XzZY"); s.rod("i.metal", Vector3(x + .02, .85, -d * .5 + .92), Vector3(x + .07, .85, -d * .5 + .92), .02, .025, 6, Shape.tint("c8b070"))  # the cupboard under it
	HomeArt._rail(s, Vector3(x, up, d * .5 - run * .5), Vector3(x, rise, -d * .5), iron, .92, run)
	s.box("i.wood", Vector3(x, .55, d * .5 - .02), Vector3(.1, 1.3, .1), iron, "xXYzZ")
	s.solid(Vector3(x, rise * .5 + .5, -.08), Vector3(.06, rise + 1.0, d - .16)); if p.level == 0: s.solid(Vector3(0, rise * .5 - .3, -d * .5 + .05), Vector3(w, rise - .6, .1))

static func return_(s: Shape, xf: Transform3D) -> void: s.xf = xf
static func put(s: Shape, b: Dictionary, i: Dictionary, r: RandomNumberGenerator, lights: Array) -> void:
	var old := s.xf
	var w: float = i.w; var d: float = i.d
	# Items are authored facing the street (+z); r turns them in quarter-turns toward +u.
	if int(i.r) % 2 == 1: var t := w; w = d; d = t
	s.xf = old * Transform3D(Basis(Vector3.UP, int(i.r) * PI * .5), Vector3(i.u, 0, -i.v))
	var T := func(h: String, k := 1.0, g := 0.0) -> Color: return Shape.tint(h, k, g)
	match i.k:
		"gondola", "shelf", "rack":
			var h := 1.55 if i.k == "gondola" else 2.0
			var back: bool = i.k == "gondola"
			s.box("i.metal", Vector3(0, h * .5, 0.0 if back else -d * .5 + .025), Vector3(w, h, .05), T.call("b8b29c"), "xXyYzZ")
			for side: float in ([-1.0, 1.0] if back else [1.0]):
				for k in 4:
					var y := .14 + k * (h - .1) / 4.0
					var depth := d * .46 if back else d * .8
					var z := side * depth * .5 if back else -d * .5 + depth * .5 + .02
					s.box("i.metal", Vector3(0, y, z), Vector3(w, .035, depth), T.call("c8c2ac"), "xXyYzZ")
					goods(s, Vector3(0, y + .02, z + side * depth * .22), w - .06, (h - .1) / 4.0 - .07, side, r)
			if back:
				for e: float in [-1.0, 1.0]: s.box("i.label", Vector3(e * (w * .5 + .01), h * .5, 0), Vector3(.03, h, d * .92), T.call(["b8483a", "c9a23c", "3f7f8f"][r.randi() % 3], .8), "xXYzZ")
			s.solid(Vector3(0, h * .5, 0), Vector3(w, h, d))
		"cooler":
			s.box("i.metal", Vector3(0, 1.1, -d * .2), Vector3(w, 2.2, d * .6), T.call("4a4a4c"), "xXyYzZ", true)
			s.box("i.label", Vector3(0, 2.08, d * .12), Vector3(w, .26, .06), T.call("dff4ff", 1.0, .75), "yYZ")
			var n := int(w / .85)
			for k in n:
				var x := -w * .5 + w * (k + .5) / n
				s.quad("i.label", Vector3(x - .38, .2, d * .105), Vector3(x + .38, .2, d * .105), Vector3(x + .38, 1.9, d * .105), Vector3(x - .38, 1.9, d * .105), T.call("9fc4cc", .35, .35))
				for q in 4: goods(s, Vector3(x, .28 + q * .41, d * .16), .7, .3, 1.0, r, .35)
				s.box("i.metal", Vector3(x + .41, 1.05, d * .24), Vector3(.05, 1.8, .06), T.call("c9ccce"), "xXZ")
				s.box("i.metal", Vector3(x + .33, 1.05, d * .29), Vector3(.03, .5, .04), T.call("e8e8e8"), "xXyYZ")
				s.quad("glass", Vector3(x - .38, .2, d * .25), Vector3(x + .38, .2, d * .25), Vector3(x + .38, 1.9, d * .25), Vector3(x - .38, 1.9, d * .25), Color.WHITE)
			lights.append({"p": s.xf * Vector3(0, 1.4, .9), "c": Color(.75, .93, 1.0), "e": .9, "r": 4.5, "k": "cooler", "world": true})
		"counter":
			var top: String = {"bar": "5a3018", "club": "17141f", "diner": "c9c2b4", "cafe": "7a4a2c", "pawn": "8a8272"}.get(b.kind, "b59a72")
			var front: String = {"bar": "3a1e14", "club": "2c2140", "diner": "a83a34", "cafe": "5e3520", "mart": "9a4a34"}.get(b.kind, "8a7a5e")
			s.box("i.wood" if b.kind in ["bar", "cafe", "hotel"] else "i.label", Vector3(0, .5, 0), Vector3(w, 1.0, d - .1), T.call(front), "xXzZ", true, .6)
			s.box("i.terrazzo" if b.kind == "diner" else "i.wood", Vector3(0, 1.03, 0), Vector3(w + .08, .06, d + .06), T.call(top), "xXyYzZ")
			if b.kind == "diner": s.box("i.metal", Vector3(0, 1.03, d * .5 + .04), Vector3(w + .1, .05, .02), T.call("dcdcdc"), "yYZ")
			if i.get("register", false):
				var x := w * .5 - .7
				s.box("i.metal", Vector3(x, 1.16, 0), Vector3(.42, .2, .42), T.call("6b665c"), "xXyYzZ")
				s.box("i.metal", Vector3(x, 1.32, -.06), Vector3(.36, .16, .2), T.call("85806f"), "xXyYzZ")
				s.box("i.label", Vector3(x, 1.45, .0), Vector3(.24, .1, .04), T.call("6affb0", .6, .8), "Zz")
				if b.kind in ["mart", "pharmacy", "hardware"]:
					for k in 5:  # open boxes of a thing for a quarter, tipped at the customer
						var c := Vector3(x - .8 - k * .22, 1.06, .10); var card: Color = T.call(["a83a2e", "c8a040", "3a6a98", "b86888", "4a8450"][k], .85); var bar_: Color = T.call(["e8d8b0", "8a3a24", "e8e0d0", "6a3a24", "d8b860"][k], .9)
						s.box("i.label", c + Vector3(0, .02, 0), Vector3(.18, .04, .25), card, "xXZz"); s.box("i.label", c + Vector3(0, .10, -.12), Vector3(.18, .20, .008), card, "xXYzZ")
						for e: float in [-1.0, 1.0]: s.quad("i.label", c + Vector3(e * .09, 0, .125), c + Vector3(e * .09, 0, -.125), c + Vector3(e * .09, .20, -.125), c + Vector3(e * .09, .05, .125), card); s.quad("i.label", c + Vector3(e * .088, 0, -.125), c + Vector3(e * .088, 0, .125), c + Vector3(e * .088, .05, .125), c + Vector3(e * .088, .20, -.125), card)
						for q in 5: s.box("i.label", c + Vector3(0, .045 + q * .018, .09 - q * .045), Vector3(.15, .028, .04), bar_, "xXYZ"); s.box("i.label", c + Vector3(0, .0455 + q * .018, .1105 - q * .045), Vector3(.10, .012, .002), card, "Z")
			if b.kind in ["diner", "cafe", "bar"]:
				for k in int(w / 1.3):
					var x := -w * .5 + .5 + k * 1.3
					s.rod("i.label", Vector3(x, 1.06, .1), Vector3(x, 1.2, .1), .035, .04, 7, T.call("d8d4c8")); s.rod("i.label", Vector3(x + .16, 1.06, .14), Vector3(x + .16, 1.22, .14), .025, .02, 6, T.call("b83a2a"))
		"bottles":
			for k in 3:
				s.box("i.wood", Vector3(0, 1.1 + k * .42, 0), Vector3(w, .04, d * .8), T.call("4a2a18"), "xXyYzZ")
				for q in int(w / .13):
					var x := -w * .5 + .1 + q * .13
					var c: String = ["6a3a14", "2f5a30", "c8a050", "d8d0c0", "8a2a20"][r.randi() % 5]
					s.rod("i.label", Vector3(x, 1.12 + k * .42, 0), Vector3(x, 1.30 + k * .42, 0), .04, .036, 6, T.call(c, 1.0, .12), false); s.rod("i.label", Vector3(x, 1.30 + k * .42, 0), Vector3(x, 1.39 + k * .42, 0), .02, .014, 5, T.call(c), false)
			s.quad("i.label", Vector3(-w * .5, 1.0, -.12), Vector3(w * .5, 1.0, -.12), Vector3(w * .5, 2.4, -.12), Vector3(-w * .5, 2.4, -.12), T.call("5a6470", .5, .1))
			s.solid(Vector3(0, 1, 0), Vector3(w, 2, d))
		"stool":
			s.solid(Vector3(0, .34, 0), Vector3(.3, .68, .3))
			s.rod("i.metal", Vector3(0, 0, 0), Vector3(0, .62, 0), .035, .03, 7, T.call("b8b8b8")); s.rod("i.metal", Vector3(0, 0, 0), Vector3(0, .04, 0), .19, .16, 10, T.call("a8a8a8"))
			s.rod("i.fabric", Vector3(0, .60, 0), Vector3(0, .68, 0), .18, .18, 10, T.call("a02a2a"))
		"booth":
			for e: float in [-1.0, 1.0]:
				s.box("i.fabric", Vector3(e * .66, .25, 0), Vector3(.56, .42, d - .1), T.call("9a2c30"), "xXYzZ", false, .6); s.box("i.fabric", Vector3(e * .93, .7, 0), Vector3(.16, .9, d - .1), T.call("9a2c30"), "xXYzZ")
				s.solid(Vector3(e * .93, .6, 0), Vector3(.16, 1.1, d - .1))
			s.box("i.label", Vector3(0, .74, 0), Vector3(.62, .05, d - .25), T.call("d8d0c0"), "xXyYzZ"); s.rod("i.metal", Vector3(0, 0, 0), Vector3(0, .72, 0), .04, .04, 6, T.call("b0b0b0"))
			s.solid(Vector3(0, .4, 0), Vector3(.62, .8, d - .25))
			s.rod("i.label", Vector3(0, .77, -.3), Vector3(0, .9, -.3), .03, .025, 6, T.call("c03a2a")); s.box("i.metal", Vector3(.05, .82, -.42), Vector3(.12, .12, .08), T.call("d0d0d0"), "xXYzZ")
		"table", "lowtable":
			var h := .74 if i.k == "table" else .42
			s.box("i.wood", Vector3(0, h, 0), Vector3(w, .05, d), T.call("8a5c38"), "xXyYzZ")
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]: s.box("i.wood", Vector3(x * (w * .5 - .05), h * .5, z * (d * .5 - .05)), Vector3(.05, h, .05), T.call("5e3e26"), "xXzZ")
			s.solid(Vector3(0, h * .5, 0), Vector3(w, h, d))
			if r.randf() < .6: s.rod("i.label", Vector3(.1, h + .03, .1), Vector3(.1, h + .13, .1), .035, .04, 7, T.call("d8d4c8"))
			if r.randf() < .5: s.box("i.label", Vector3(-.15, h + .035, -.05), Vector3(.22, .015, .3), T.call("cfc8b4"), "xXYzZ")
		"chair":
			s.solid(Vector3(0, .24, 0), Vector3(w * .85, .47, d * .85)); s.solid(Vector3(0, .72, -d * .45), Vector3(w * .85, .5, .05))
			s.box("i.wood", Vector3(0, .45, 0), Vector3(w, .05, d), T.call("7a5030"), "xXyYzZ"); s.box("i.wood", Vector3(0, .72, -d * .45), Vector3(w, .5, .04), T.call("7a5030"), "xXyYzZ")
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]: s.box("i.wood", Vector3(x * w * .43, .22, z * d * .43), Vector3(.04, .45, .04), T.call("5a3a20"), "xXzZ")
		"stove", "kitchenette":
			s.box("i.label", Vector3(0, .45, 0), Vector3(w, .9, d), T.call("d6d2c0" if i.k != "stove" else "8c8c8a"), "xXzZ", true, .6)
			s.box("i.metal", Vector3(0, .92, 0), Vector3(w + .02, .04, d + .04), T.call("b0aca0"), "xXyYzZ")
			for k in 2: s.rod("i.metal", Vector3(-w * .5 + .25 + k * .3, .94, 0), Vector3(-w * .5 + .25 + k * .3, .96, 0), .1, .1, 10, T.call("222222"))
			s.box("i.metal", Vector3(.25, .93, 0), Vector3(.5, .05, .36), T.call("707474"), "Y"); s.tube("i.metal", [Vector3(.25, .94, -.2), Vector3(.25, 1.15, -.2), Vector3(.25, 1.15, -.05)], .014, T.call("d0d0d0"))
			s.box("i.wood", Vector3(0, 1.85, -d * .22), Vector3(w, .65, .34), T.call("a8845a"), "xXyYZ")
			for k in 3: s.box("i.wood", Vector3(-w * .5 + w * (k + .5) / 3.0, 1.85, -d * .22 + .18), Vector3(w / 3.0 - .05, .58, .02), T.call("b8946a"), "xXyYZ")
			if i.k == "kitchenette": s.box("i.label", Vector3(w * .5 - .32, .8, .02), Vector3(.62, 1.6, d + .02), T.call("dcd8c4"), "xXYzZ"); s.box("i.metal", Vector3(w * .5 - .56, 1.15, d * .5 + .05), Vector3(.03, .3, .04), T.call("c0c0c0"), "xXyYZ")
		"jukebox":
			s.box("i.wood", Vector3(0, .6, 0), Vector3(w, 1.2, d), T.call("4a2418"), "xXzZ", true); s.box("i.label", Vector3(0, 1.0, d * .5 + .01), Vector3(w * .8, .5, .02), T.call("ffb050", 1.0, .7), "Z")
			s.rod("i.label", Vector3(-w * .5, 1.2, 0), Vector3(w * .5, 1.2, 0), d * .5, d * .5, 14, T.call("ff7a50", 1.0, .35)); s.tube("neon", [Vector3(-w * .45, .2, d * .52), Vector3(-w * .45, 1.2, d * .52), Vector3(w * .45, 1.2, d * .52), Vector3(w * .45, .2, d * .52)], .02, T.call("ff4fd0"))
			lights.append({"p": s.xf * Vector3(0, 1.0, .8), "c": Color(1, .5, .35), "e": .9, "r": 3.2, "k": "juke", "world": true})
		"phone":
			s.box("i.metal", Vector3(0, 1.45, -.02), Vector3(.24, .52, .16), T.call("3a3c40"), "xXyYZ"); s.box("i.metal", Vector3(0, 1.52, .07), Vector3(.12, .16, .02), T.call("c0c4c4"), "Z")
			s.tube("i.label", [Vector3(-.09, 1.65, .09), Vector3(-.09, 1.36, .09)], .025, T.call("121214")); s.tube("i.metal", [Vector3(-.09, 1.36, .09), Vector3(-.03, 1.1, .08), Vector3(.05, 1.2, .06)], .008, T.call("909090"))
			s.box("i.label", Vector3(0, 1.82, 0), Vector3(.3, .18, .06), T.call("3a6ab8", 1.0, .35), "xXyYZ")
		"dancefloor":
			for x in 7:
				for z in 6:
					var g := .3 if (x + z) % 2 == 0 else .06
					s.quad("i.label", Vector3(-w * .5 + x * w / 7, .03, -d * .5 + (z + 1) * d / 6), Vector3(-w * .5 + (x + 1) * w / 7, .03, -d * .5 + (z + 1) * d / 6), Vector3(-w * .5 + (x + 1) * w / 7, .03, -d * .5 + z * d / 6), Vector3(-w * .5 + x * w / 7, .03, -d * .5 + z * d / 6), T.call(["c02a8a", "2a6ac0", "8a2ac0", "20a0a0"][(x * 3 + z) % 4], .8, g))
			s.rod("i.metal", Vector3(0, 3.3, 0), Vector3(0, 2.9, 0), .01, .01, 4, T.call("888888")); s.rod("i.metal", Vector3(0, 2.92, 0), Vector3(0, 2.72, 0), .12, .17, 10, T.call("e8e8f0", 1.0, .2)); s.rod("i.metal", Vector3(0, 2.72, 0), Vector3(0, 2.55, 0), .17, .10, 10, T.call("e8e8f0", 1.0, .2))
		"speaker":
			s.box("i.fabric", Vector3(0, .85, 0), Vector3(w, 1.7, d), T.call("17151a"), "xXYzZ", true)
			for y: float in [.45, 1.1]: s.rod("i.metal", Vector3(0, y, d * .5), Vector3(0, y, d * .5 + .03), .28, .24, 14, T.call("34323a"))
		"pool":
			s.box("i.wood", Vector3(0, .68, 0), Vector3(w, .28, d), T.call("5a3018"), "xXyYzZ", true); s.box("i.carpet", Vector3(0, .825, 0), Vector3(w - .24, .01, d - .24), T.call("1f6a48"), "Y")
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]: s.box("i.wood", Vector3(x * (w * .5 - .12), .28, z * (d * .5 - .12)), Vector3(.14, .56, .14), T.call("46240f"), "xXzZ")
			for k in 9: ball(s, Vector3(r.randf_range(-.5, .5), .86, r.randf_range(-1, 1)), .03, T.call(["e8c030", "2a4ab8", "c02a20", "1a1a1a", "e8e4d8"][k % 5]))
			s.box("i.fabric", Vector3(0, 2.3, 0), Vector3(.4, .2, 1.4), T.call("2a6a3a", 1.0, .1), "xXYzZ"); s.box("i.label", Vector3(0, 2.2, 0), Vector3(.36, .02, 1.36), T.call("ffe0a0", 1.0, .9), "y")
		"keys":
			s.box("i.wood", Vector3(0, 1.75, 0), Vector3(w, 1.1, d), T.call("6a4426"), "xXyYZ")
			for x in 10:
				for y in 4: s.box("i.wood", Vector3(-w * .5 + .2 + x * (w - .4) / 9, 1.4 + y * .25, d * .5), Vector3(.2, .17, .02), T.call("2e1c10"), "Z"); if r.randf() < .6: s.box("i.metal", Vector3(-w * .5 + .2 + x * (w - .4) / 9, 1.38 + y * .25, d * .5 + .02), Vector3(.03, .08, .01), T.call("d0b060"), "Z")
		"mattress":
			s.box("i.fabric", Vector3(0, .1, 0), Vector3(w, .2, d), T.call("c8bfa4"), "xXYzZ"); s.box("i.fabric", Vector3(.06, .215, .2), Vector3(w * .96, .05, d * .62), T.call(["6a7a5a", "7a5a50", "56667a"][int(i.get("hue", 0)) % 3], .9), "xXYzZ"); s.box("i.fabric", Vector3(0, .25, -d * .38), Vector3(.5, .1, .32), T.call("d8d0b8"), "xXYzZ")
			s.solid(Vector3(0, .1, 0), Vector3(w, .2, d))
		"toilet":
			var c: Color = T.call(["e4e2d6", "c8a8a0", "a8bcae"][int(i.u * 3.0) % 3]); s.box("i.label", Vector3(0, .58, -d * .5 + .1), Vector3(.42, .4, .18), c, "xXYZ"); s.rod("i.label", Vector3(0, 0, .02), Vector3(0, .38, .06), .12, .2, 12, c); s.rod("i.label", Vector3(0, .39, .08), Vector3(0, .42, .08), .21, .21, 14, c); s.box("i.metal", Vector3(-.15, .68, -d * .5 + .2), Vector3(.08, .02, .03), T.call("c0c0b8")); s.solid(Vector3(0, .3, 0), Vector3(.42, .6, d))
		"tub":
			var c: Color = T.call(["e4e2d6", "c8a8a0", "a8bcae"][int(i.u * 3.0) % 3])
			s.box("i.label", Vector3(0, .26, d * .5 - .03), Vector3(w, .52, .06), c, "zZY", false, .8); s.box("i.label", Vector3(0, .26, -d * .5 + .03), Vector3(w, .52, .06), c, "ZY"); for e: float in [-1.0, 1.0]: s.box("i.label", Vector3(e * (w * .5 - .04), .26, 0), Vector3(.08, .52, d), c, "xXY")
			s.box("i.label", Vector3(0, .1, 0), Vector3(w - .1, .02, d - .1), T.call("d0ccbc"), "Y"); s.rod("i.metal", Vector3(w * .42, .7, -d * .3), Vector3(w * .30, .66, -d * .3), .025, .02, 6, T.call("c4c4bc")); s.rod("i.metal", Vector3(-w * .5, 1.95, d * .46), Vector3(w * .5, 1.95, d * .46), .012, .012, 5, T.call("b8b8b0"))
			for k in 7: s.box("i.fabric", Vector3(-w * .46 + k * .055, 1.15, d * .46 + .02 * (k % 2)), Vector3(.06, 1.56, .012), T.call(["c8b8a0", "8ab0b0", "c89a94"][int(i.u * 7.0) % 3], .9 + .1 * (k % 2)), "zZ")
			s.solid(Vector3(0, .26, 0), Vector3(w, .52, d))
		"basin":
			s.box("i.label", Vector3(0, .8, 0), Vector3(w, .14, d), T.call("e4e2d6"), "xXyYZ"); s.box("i.label", Vector3(0, .871, .02), Vector3(w * .7, .004, d * .6), T.call("a8a698"), "Y"); s.rod("i.metal", Vector3(0, .1, -.05), Vector3(0, .74, -.05), .03, .03, 6, T.call("a8a8a0")); s.rod("i.metal", Vector3(0, .87, -.12), Vector3(0, .98, -.06), .015, .015, 5, T.call("c4c4bc"))
			s.box("i.metal", Vector3(0, 1.55, -d * .5 + .06), Vector3(.45, .6, .1), T.call("c8c8c0"), "xXyYZ"); s.box("i.label", Vector3(0, 1.55, -d * .5 + .115), Vector3(.4, .54, .004), T.call("8a9aa4", .8, .06), "Z"); s.rod("i.label", Vector3(-.12, 2.0, -d * .5 + .1), Vector3(.12, 2.0, -d * .5 + .1), .035, .035, 7, T.call("fff0d0", 1.0, .8)); s.solid(Vector3(0, .5, 0), Vector3(w, 1.0, d))
		"mailboxes":
			var n := int(w / .18); s.box("i.metal", Vector3(0, 1.35, 0), Vector3(w, .42, .1), T.call("a88c50"), "xXyYZ"); for k in n: s.box("i.metal", Vector3(-w * .5 + (k + .5) * w / n, 1.35, .052), Vector3(w / n - .02, .36, .01), T.call("b89a5c", .85 + .1 * (k % 3)), "Z"); s.box("i.label", Vector3(-w * .5 + (k + .5) * w / n, 1.42, .058), Vector3(.08, .03, .002), T.call("e8e0c8"), "Z")
		"fountain":
			s.rod("concrete", Vector3.ZERO, Vector3(0, .42, 0), w * .5, w * .5, 16, T.call("c8bca4")); s.rod("concrete", Vector3(0, .42, 0), Vector3(0, .425, 0), w * .42, w * .42, 16, T.call("3c5a58")); s.rod("concrete", Vector3(0, .4, 0), Vector3(0, 1.05, 0), .12, .09, 8, T.call("c8bca4")); s.rod("concrete", Vector3(0, 1.05, 0), Vector3(0, 1.2, 0), .12, .42, 12, T.call("c8bca4")); s.solid(Vector3(0, .5, 0), Vector3(w, 1.0, d))
		"palmbed":
			s.box("plaster", Vector3(0, .18, 0), Vector3(w, .36, d), T.call("d8ccb4"), "xXYzZ", true, .7); s.box("bark", Vector3(0, .365, 0), Vector3(w - .2, .02, d - .2), T.call("4a3a28"), "Y"); BuildingArt.hedge(s, Vector3(0, .36, 0), w - .4, .5, r)
			for k in 3: var a := k * 2.1; var top := Vector3(cos(a) * .5, 2.6 + k * .5, sin(a) * .5); s.rod("bark", Vector3(cos(a) * .3, .3, sin(a) * .3), top, .07, .05, 6, T.call("8a7a5c")); fronds(s, top, 1.35, 9, r)
		"clothesline":
			for e: float in [-1.0, 1.0]: s.solid(Vector3(e * w * .5, .95, 0), Vector3(.1, 1.9, .1))
			for e: float in [-1.0, 1.0]: s.rod("metal", Vector3(e * w * .5, 0, 0), Vector3(e * w * .5, 1.9, 0), .03, .03, 6, T.call("8a8e88")); s.rod("metal", Vector3(e * w * .5, 1.88, -.4), Vector3(e * w * .5, 1.88, .4), .02, .02, 5, T.call("8a8e88"))
			for z: float in [-.35, .35]:
				s.rod("label", Vector3(-w * .5, 1.88, z), Vector3(w * .5, 1.88, z), .006, .006, 3, T.call("d0d0c8"), false); var x := -w * .5 + .15
				while x < w * .5 - .4:
					var cw := r.randf_range(.3, .7); var ch := r.randf_range(.45, 1.1); var c := Shape.tint(Color.from_hsv(r.randf(), r.randf_range(.05, .45), r.randf_range(.5, .95)))
					s.quad("fabric", Vector3(x, 1.88 - ch, z + .02), Vector3(x + cw, 1.88 - ch, z - .02), Vector3(x + cw, 1.88, z), Vector3(x, 1.88, z), c); s.quad("fabric", Vector3(x + cw, 1.88 - ch, z - .02), Vector3(x, 1.88 - ch, z + .02), Vector3(x, 1.88, z), Vector3(x + cw, 1.88, z), c); x += cw + .08
		"lawnchair":
			s.solid(Vector3(0, .3, 0), Vector3(w * .85, .6, .6))
			var c: Color = T.call(["3f8a7a", "c8683a", "d8c060"][int(i.u) % 3]); for k in 5: s.box("fabric", Vector3(0, .4, -.2 + k * .11), Vector3(w - .08, .012, .09), c, "yY"); s.box("fabric", Vector3(0, .5 + k * .1, -.28 - k * .035), Vector3(w - .08, .085, .012), c, "zZ")
			for e: float in [-1.0, 1.0]: s.tube("metal", [Vector3(e * w * .45, 0, .28), Vector3(e * w * .45, .4, .26), Vector3(e * w * .45, .4, -.26), Vector3(e * w * .45, .98, -.46)], .014, T.call("c4c8c8")); s.tube("metal", [Vector3(e * w * .45, 0, -.34), Vector3(e * w * .45, .62, .18), Vector3(e * w * .45, .62, -.32)], .014, T.call("c4c8c8"))
		"planter":
			s.box("concrete", Vector3(0, .2, 0), Vector3(w, .4, d), T.call("c0a488"), "xXYzZ", true, .75); s.xf = s.xf * Transform3D(Basis(Vector3.UP, PI * .5 if d > w else 0.0), Vector3.ZERO); BuildingArt.hedge(s, Vector3(0, .38, 0), maxf(w, d) - .1, .5, r)
		"nightstand":
			s.box("i.wood", Vector3(0, .27, 0), Vector3(w, .54, d), T.call("70482c"), "xXYzZ", true); s.box("i.wood", Vector3(0, .36, d * .5 + .008), Vector3(w - .08, .18, .015), T.call("82583a"), "Z"); s.rod("i.label", Vector3(0, .54, -.04), Vector3(0, .72, -.04), .045, .03, 8, T.call(["6a8a88", "b87a5a", "d0c8a8"][int(i.u * 5.0) % 3])); s.rod("i.fabric", Vector3(0, .72, -.04), Vector3(0, .92, -.04), .15, .09, 10, T.call("e8c890", 1.0, .35), false)
			s.box("i.label", Vector3(-.12, .58, .1), Vector3(.12, .08, .06), T.call("2a2624"), "xXYZ"); s.box("i.label", Vector3(-.12, .58, .131), Vector3(.09, .04, .002), T.call("ff4a30", 1.0, .9), "Z")
		"vanity":
			s.box("i.wood", Vector3(0, .7, 0), Vector3(w, .06, d), T.call("c8b8a0"), "xXyYZ"); for e: float in [-1.0, 1.0]: s.box("i.wood", Vector3(e * (w * .5 - .14), .35, 0), Vector3(.26, .7, d), T.call("c0b098"), "xXzZ")
			s.box("i.label", Vector3(0, 1.25, -d * .5 + .05), Vector3(w * .7, .9, .02), T.call("8a9aa4", .85, .08), "Z"); for e: float in [-1.0, 1.0]: for k in 4: ball(s, Vector3(e * w * .39, .95 + k * .21, -d * .5 + .08), .035, T.call("ffe8b8", 1.0, .9))
			for k in 6: s.rod("i.label", Vector3(-w * .4 + k * .14, .73, .05 * (k % 2)), Vector3(-w * .4 + k * .14, .73 + r.randf_range(.05, .14), .05 * (k % 2)), .02, .018, 6, Shape.tint(Color.from_hsv(r.randf(), .5, .8))); s.solid(Vector3(0, .37, 0), Vector3(w, .74, d))
		"weights":
			var z := d * .5 - .15; s.box("i.fabric", Vector3(0, .42, z), Vector3(w * .8, .08, .28), T.call("2a2a30"), "xXyYzZ"); for e: float in [-.32, .32]: s.box("i.metal", Vector3(e * w, .2, z), Vector3(.05, .4, .28), T.call("6a6c70"), "xXzZ")
			z = -d * .5 + .18; s.rod("i.metal", Vector3(-w * .5, .62, z), Vector3(w * .5, .62, z), .014, .014, 6, T.call("b8b8bc"))  # the bar along the wall on its two posts
			for e: float in [-1.0, 1.0]: s.rod("i.metal", Vector3(e * w * .42, .62, z), Vector3(e * w * .47, .62, z), .17, .17, 12, T.call("303034")); s.box("i.metal", Vector3(e * w * .28, .30, z), Vector3(.05, .60, .05), T.call("6a6c70"), "xXzZ")
			s.solid(Vector3(0, .3, 0), Vector3(w, .6, d))
		"wardrobe":
			var c: Color = T.call(["6a4228", "8a6a44", "50301e"][int(i.u * 3.0) % 3]); s.box("i.wood", Vector3(0, 1.0, 0), Vector3(w, 2.0, d), c, "xXYzZ", true, .8); for k in 2: s.box("i.wood", Vector3((k - .5) * w * .5, 1.04, d * .5 + .01), Vector3(w * .5 - .03, 1.84, .02), T.call(["7a5032", "9a7850", "5c3a26"][int(i.u * 3.0) % 3]), "xXyYZ"); s.rod("i.metal", Vector3((k - .5) * .1, 1.0, d * .5 + .02), Vector3((k - .5) * .1, 1.0, d * .5 + .05), .018, .018, 6, T.call("c8b070"))
			s.box("i.label", Vector3(.15, 2.12, 0), Vector3(.5, .24, .34), T.call("a89878"), "xXYzZ")
		"ironing":
			s.box("i.fabric", Vector3(0, .86, 0), Vector3(w, .04, .3), T.call("8ab0b8"), "xXyYzZ"); for e: float in [-1.0, 1.0]: s.rod("i.metal", Vector3(-e * w * .35, 0, .1), Vector3(e * w * .3, .84, 0), .014, .014, 5, T.call("b8b8b8")); s.box("i.metal", Vector3(w * .3, .93, 0), Vector3(.2, .1, .1), T.call("c8c8c8"), "xXYzZ"); s.box("i.fabric", Vector3(-.15, .885, .0), Vector3(.5, .015, .34), T.call("d8d0c0"), "xXYzZ"); s.solid(Vector3(0, .45, 0), Vector3(w, .9, .3))
		"boxes":
			var y := 0.0; for k in 3: var bw := w * r.randf_range(.6, .95); var h := r.randf_range(.22, .36); s.box("i.label", Vector3(r.randf_range(-.05, .05), y + h * .5, 0), Vector3(bw, h, d * .85), T.call("a07c50", r.randf_range(.8, 1.05)), "xXYzZ"); s.box("i.label", Vector3(0, y + h + .002, 0), Vector3(bw, .002, .05), T.call("c8b080"), "Y"); y += h
			s.solid(Vector3(0, .45, 0), Vector3(w, .9, d))
		"hotplate":
			s.box("i.wood", Vector3(0, .4, 0), Vector3(w, .8, d), T.call("7a6448"), "xXYzZ", true); s.box("i.metal", Vector3(-.12, .85, 0), Vector3(.34, .09, .28), T.call("d0ccc0"), "xXYzZ"); s.rod("i.metal", Vector3(-.12, .895, 0), Vector3(-.12, .91, 0), .1, .1, 12, T.call("3a3432")); s.rod("i.metal", Vector3(-.12, .91, 0), Vector3(-.12, 1.04, 0), .09, .1, 10, T.call("9a9c98"), false); goods(s, Vector3(.2, .8, 0), .26, .22, 1.0, r)
		"fan":
			s.rod("i.metal", Vector3.ZERO, Vector3(0, .04, 0), .16, .15, 12, T.call("6a7a80")); s.rod("i.metal", Vector3(0, .04, 0), Vector3(0, .85, 0), .018, .018, 6, T.call("8a9498")); for k in 9: var a := TAU * k / 9; s.rod("i.metal", Vector3(0, 1.02, .05), Vector3(cos(a) * .2, 1.02 + sin(a) * .2, .07), .003, .003, 3, T.call("c0c4c4"), false)
			for k in 4: var a := TAU * k / 4; var c := Vector3(cos(a), sin(a), 0) * .1 + Vector3(0, 1.02, .03); var e := Vector3(-sin(a), cos(a), .5) * .05; s.quad("i.metal", c - e * 1.2, c + e * 1.2, c + e + Vector3(cos(a), sin(a), 0) * .08, c - e + Vector3(cos(a), sin(a), 0) * .08, T.call("7aa0b0"))
			s.solid(Vector3(0, .5, 0), Vector3(.3, 1.0, .3))
		"fridge":
			var c: Color = T.call(["d8d4c4", "b89a50", "7a8458", "c8b490"][int(i.u * 3.0 + i.v) % 4]); s.box("i.label", Vector3(0, .82, 0), Vector3(w, 1.64, d), c, "xXYzZ", true, .8); s.box("i.label", Vector3(0, 1.18, d * .5 + .002), Vector3(w, .02, .01), T.call("3a3830"), "Z"); s.box("i.metal", Vector3(-w * .38, 1.36, d * .5 + .03), Vector3(.03, .26, .04), T.call("c8c8c0")); s.box("i.metal", Vector3(-w * .38, .9, d * .5 + .03), Vector3(.03, .4, .04), T.call("c8c8c0"))
			for k in 5: s.box("i.label", Vector3(r.randf_range(-.2, .25), r.randf_range(.8, 1.5), d * .5 + .006), Vector3(r.randf_range(.05, .16), r.randf_range(.05, .18), .003), Shape.tint(Color.from_hsv(r.randf(), .35, .9)), "Z"); s.box("i.label", Vector3(.1, 1.7, 0), Vector3(.3, .12, .2), T.call("c8a058"), "xXYzZ")
		"armchair":
			var c: Color = T.call(["7a5a3c", "5a6a4c", "8a4a3a", "6a5a6a"][int(i.u * 2.0 + i.v) % 4]); s.box("i.fabric", Vector3(0, .24, .04), Vector3(w * .7, .4, d * .85), c, "xXYzZ"); s.box("i.fabric", Vector3(0, .62, -d * .38), Vector3(w * .8, .85, .2), c, "xXYzZ"); for e: float in [-1.0, 1.0]: s.box("i.fabric", Vector3(e * w * .42, .32, 0), Vector3(w * .16, .62, d * .9), c, "xXYzZ")
			if i.get("taste", "") == "old": s.box("i.fabric", Vector3(0, .95, -d * .27), Vector3(.4, .22, .012), T.call("ece6d4"), "YZ")
			s.solid(Vector3(0, .35, 0), Vector3(w, .7, d))
		"china":
			s.box("i.wood", Vector3(0, .42, 0), Vector3(w, .84, d), T.call("5c3a24"), "xXYzZ"); s.box("i.wood", Vector3(0, 1.4, -d * .18), Vector3(w, 1.12, d * .6), T.call("4a2e1c"), "xXYz"); for k in 3: s.box("i.wood", Vector3(0, .95 + k * .36, d * .06), Vector3(w - .06, .02, d * .4), T.call("6a452c"), "YZ"); for q in 5: s.rod("i.label", Vector3(-w * .38 + q * w * .19, .96 + k * .36, d * .08), Vector3(-w * .38 + q * w * .19, .98 + k * .36 + r.randf_range(.02, .16), d * .08), .05, r.randf_range(.03, .07), 8, T.call(["e8e4d8", "a8bcd0", "d8b0a0"][(k + q) % 3]))
			s.solid(Vector3(0, .98, 0), Vector3(w, 1.96, d))
		"sewing":
			s.box("i.wood", Vector3(0, .74, 0), Vector3(w, .05, d), T.call("8a5c38"), "xXyYzZ"); for e: float in [-1.0, 1.0]: s.box("i.metal", Vector3(e * w * .4, .36, 0), Vector3(.04, .72, d * .8), T.call("2a2624"), "xXzZ"); s.box("i.label", Vector3(.05, .82, 0), Vector3(.36, .1, .16), T.call("1c1a1a"), "xXYzZ"); s.box("i.label", Vector3(.17, .95, 0), Vector3(.09, .22, .1), T.call("1c1a1a"), "xXYzZ"); s.box("i.label", Vector3(.02, 1.04, 0), Vector3(.36, .08, .09), T.call("1c1a1a"), "xXyYzZ"); s.box("i.fabric", Vector3(-.3, .78, .05), Vector3(.26, .03, .3), T.call("c87a8a"), "xXYzZ"); s.solid(Vector3(0, .4, 0), Vector3(w, .8, d))
		"radio", "stereo":
			var big: bool = i.k == "stereo"; s.box("i.wood", Vector3(0, .34 if big else .36, 0), Vector3(w, .68 if big else .72, d), T.call("6a4428"), "xXYzZ", true)
			if i.has("gone"): pass
			elif big:
				s.box("i.metal", Vector3(0, .77, 0), Vector3(.46, .17, .32), T.call("b8b8b4"), "xXYzZ"); s.box("i.label", Vector3(-.06, .80, .162), Vector3(.26, .05, .002), T.call("50e0a0", 1.0, .75), "Z"); s.rod("i.label", Vector3(0, .855, 0), Vector3(0, .87, 0), .14, .14, 14, T.call("1a1a1c")); for e: float in [-1.0, 1.0]: s.box("i.wood", Vector3(e * w * .36, .93, 0), Vector3(.24, .5, .26), T.call("3a281c"), "xXYzZ"); s.rod("i.label", Vector3(e * w * .36, .87, .13), Vector3(e * w * .36, .87, .135), .08, .08, 12, T.call("16161a")); s.rod("i.label", Vector3(e * w * .36, 1.06, .13), Vector3(e * w * .36, 1.06, .135), .04, .04, 10, T.call("16161a"))
				for k in 14: s.box("i.label", Vector3(-w * .42 + k * .05, .2, d * .5 + .004), Vector3(.03, .3, .002), Shape.tint(Color.from_hsv(r.randf(), .5, .7)), "Z")
			else: s.box("i.wood", Vector3(0, .86, 0), Vector3(.42, .28, .2), T.call("7a4a28"), "xXYzZ"); s.box("i.label", Vector3(-.06, .86, .102), Vector3(.24, .18, .002), T.call("c8b080"), "Z"); s.rod("i.label", Vector3(.14, .86, .1), Vector3(.14, .86, .12), .045, .045, 10, T.call("ffcf80", 1.0, .5))
		"toolbox": s.box("i.metal", Vector3(0, .14, 0), Vector3(w * .9, .26, d * .8), T.call("a83a2a"), "xXYzZ", true); s.rod("i.metal", Vector3(-.12, .31, 0), Vector3(.12, .31, 0), .012, .012, 5, T.call("c0c0c0")); s.box("i.metal", Vector3(0, .24, d * .4 + .005), Vector3(.08, .05, .01), T.call("c0c0c0"), "Z")
		"cooler_box": s.box("i.label", Vector3(0, .17, 0), Vector3(w * .9, .34, d * .9), T.call("2f6aa0"), "xXzZ", true); s.box("i.label", Vector3(0, .37, 0), Vector3(w * .94, .07, d * .95), T.call("e8e6dc"), "xXYzZ")
		"surfboard":
			for k in 6: var y := .05 + k * .36; var hw: float = [.10, .22, .26, .26, .2, .08][k]; var hw2: float = [.22, .26, .26, .2, .08, .02][k]; s.quad("i.label", Vector3(-hw, y, -.05 - k * .02), Vector3(hw, y, -.05 - k * .02), Vector3(hw2, y + .36, -.07 - k * .02), Vector3(-hw2, y + .36, -.07 - k * .02), T.call(["e8c84a", "e8e0d0", "d85a3a"][k % 3]))
			s.solid(Vector3(0, 1.0, -.08), Vector3(.5, 2.0, .12))
		"bookcase":
			s.box("i.wood", Vector3(0, .95, -d * .45), Vector3(w, 1.9, .03), T.call("6a452c"), "Z"); for e: float in [-1.0, 1.0]: s.box("i.wood", Vector3(e * w * .49, .95, 0), Vector3(.03, 1.9, d), T.call("7a5234"), "xXzZ")
			for k in 6:
				s.box("i.wood", Vector3(0, .04 + k * .37, 0), Vector3(w, .03, d), T.call("7a5234"), "yYZ"); if k == 5: break
				var x := -w * .46
				while x < w * .42: var bw := r.randf_range(.025, .06); var h := r.randf_range(.2, .31); if r.randf() < .9: s.box("i.label", Vector3(x + bw * .5, .06 + k * .37 + h * .5, .02), Vector3(bw * .92, h, d * .6), Shape.tint(Color.from_hsv(r.randf(), r.randf_range(.1, .6), r.randf_range(.3, .8))), "xXYZ"); x += bw
			s.solid(Vector3(0, .95, 0), Vector3(w, 1.9, d))
		"papers": for k in 7: s.box("i.label", Vector3(r.randf_range(-.04, .04), .03 + k * .06, -d * .12), Vector3(w * .7, .055, d * .7), T.call("c8bfa4", r.randf_range(.75, 1.0)), "xXYzZ"); s.solid(Vector3(0, .22, 0), Vector3(w * .7, .44, d * .7))
		"barcart":
			for y: float in [.3, .75]: s.box("i.metal", Vector3(0, y, 0), Vector3(w, .02, d), T.call("c8a850"), "xXyYzZ"); for a: float in [-1.0, 1.0]: for e: float in [-1.0, 1.0]: s.rod("i.metal", Vector3(a * w * .46, 0, e * d * .42), Vector3(a * w * .46, .85, e * d * .42), .012, .012, 5, T.call("c8a850"))
			for k in 7: var h := r.randf_range(.18, .3); var at := Vector3(-w * .4 + k * w * .13, .76, r.randf_range(-.1, .1)); s.rod("i.label", at, at + Vector3(0, h * .65, 0), .035, .035, 7, T.call(["6a3a18", "2c5a34", "c8c8b8", "8a2a20"][k % 4])); s.rod("i.label", at + Vector3(0, h * .65, 0), at + Vector3(0, h, 0), .014, .012, 5, T.call("3a3028"))
			s.solid(Vector3(0, .4, 0), Vector3(w, .8, d))
		"easel":
			for e: float in [-1.0, 0.0, 1.0]: s.rod("i.wood", Vector3(e * .32, 0, .1 if e != 0.0 else -.3), Vector3(e * .05, 1.75, -.05), .018, .015, 5, T.call("a07c50")); s.box("i.wood", Vector3(0, .85, .08), Vector3(.7, .04, .06), T.call("a07c50")); s.box("i.label", Vector3(0, 1.27, .05), Vector3(.66, .8, .03), T.call("e8e0d0"), "xXyYZz")
			for k in 9: s.box("i.label", Vector3(r.randf_range(-.22, .22), r.randf_range(1.0, 1.55), .067), Vector3(r.randf_range(.06, .22), r.randf_range(.04, .2), .003), Shape.tint(Color.from_hsv(fmod(.05 + r.randf() * .16 + (.5 if k % 4 == 0 else 0.0), 1.0), .6, .8)), "Z"); s.solid(Vector3(0, .8, 0), Vector3(.6, 1.6, .4))
		"typewriter": s.box("i.wood", Vector3(0, .72, 0), Vector3(w, .04, d), T.call("80583a"), "xXyYzZ"); for a: float in [-1.0, 1.0]: for e: float in [-1.0, 1.0]: s.box("i.wood", Vector3(a * w * .45, .35, e * d * .42), Vector3(.05, .7, .05), T.call("70482e"), "xXzZ"); s.box("i.metal", Vector3(0, .80, 0), Vector3(.36, .12, .32), T.call("4a6a68"), "xXYzZ"); s.box("i.label", Vector3(0, .98, -.08), Vector3(.22, .26, .004), T.call("ece6d6"), "zZ"); s.box("i.label", Vector3(.35, .77, 0), Vector3(.22, .06, .28), T.call("e4dcc8"), "xXYzZ"); s.solid(Vector3(0, .38, 0), Vector3(w, .76, d))
		"phone_table":
			s.box("i.wood", Vector3(0, .33, 0), Vector3(w, .66, d), T.call("6a4428"), "xXYzZ", true); s.box("i.label", Vector3(0, .69, 0), Vector3(.2, .07, .2), T.call(["2a2624", "d8ccac", "8a3a2c"][int(i.u * 3.0) % 3]), "xXYzZ"); s.tube("i.label", [Vector3(-.11, .76, 0), Vector3(.11, .76, 0)], .024, T.call(["2a2624", "d8ccac", "8a3a2c"][int(i.u * 3.0) % 3])); s.box("i.label", Vector3(.02, .2, d * .5 + .02), Vector3(.24, .3, .05), T.call("e0c040"), "xXYZ")
		"sconce": s.box("i.metal", Vector3(0, 1.72, -.03), Vector3(.10, .22, .03), T.call("c0a050")); s.rod("i.metal", Vector3(0, 1.68, 0), Vector3(0, 1.72, .07), .012, .012, 5, T.call("c0a050")); s.rod("i.label", Vector3(0, 1.72, .07), Vector3(0, 1.92, .07), .045, .085, 9, T.call("ffd49a", 1.0, .8), false)
		"ashstand": s.solid(Vector3(0, .27, 0), Vector3(.2, .54, .2)); s.rod("i.metal", Vector3.ZERO, Vector3(0, .52, 0), .11, .11, 10, T.call("8a8478")); s.rod("i.concrete", Vector3(0, .52, 0), Vector3(0, .54, 0), .10, .10, 10, T.call("d8cfb8")); for k in 3: s.rod("i.label", Vector3(-.03 + k * .03, .535, .02 - k * .02), Vector3(-.02 + k * .025, .575, .025 - k * .025), .005, .005, 4, T.call("e8dcc0"))
		"floorlamp": s.solid(Vector3(0, .8, 0), Vector3(.2, 1.6, .2)); s.rod("i.metal", Vector3.ZERO, Vector3(0, .03, 0), .14, .13, 10, T.call("a88c48")); s.rod("i.metal", Vector3(0, .03, 0), Vector3(0, 1.4, 0), .012, .012, 5, T.call("a88c48")); s.rod("i.fabric", Vector3(0, 1.36, 0), Vector3(0, 1.66, 0), .21, .13, 12, T.call("e8c088", 1.0, .45), false)
		"pew": s.box("i.wood", Vector3(0, .44, .05), Vector3(w, .05, d * .8), T.call("6a4024"), "xXyYzZ"); s.box("i.wood", Vector3(0, .7, -d * .42), Vector3(w, .55, .05), T.call("6a4024"), "xXyYzZ"); for e: float in [-1.0, 1.0]: s.box("i.wood", Vector3(e * w * .5, .48, 0), Vector3(.06, .96, d), T.call("5a341c"), "xXYzZ"); s.solid(Vector3(0, .5, -d * .2), Vector3(w, 1.0, .3))
		"altar": s.box("i.wood", Vector3(0, .5, 0), Vector3(w, 1.0, d), T.call("8a6a4a"), "xXYzZ", true); s.box("i.fabric", Vector3(0, .78, .01), Vector3(w * .5, .46, d + .02), T.call("e8e0d0"), "YZz"); s.box("i.fabric", Vector3(0, 1.005, 0), Vector3(w + .04, .01, d + .04), T.call("ece6d8"), "xXYzZ"); s.box("i.wood", Vector3(0, 2.3, -1.2), Vector3(.12, 1.7, .08), T.call("4a2a18")); s.box("i.wood", Vector3(0, 2.6, -1.2), Vector3(.9, .12, .08), T.call("4a2a18"))
		"lectern": s.box("i.wood", Vector3(0, .55, 0), Vector3(w * .7, 1.1, d * .6), T.call("6a4024"), "xXYzZ", true); s.box("i.wood", Vector3(0, 1.14, 0), Vector3(w, .06, d), T.call("7a4c2c")); s.box("i.label", Vector3(0, 1.18, 0), Vector3(.4, .03, .28), T.call("ece6d6"), "xXYzZ")
		"candles":
			for y in 2:
				s.box("i.metal", Vector3(0, .55 + y * .16, -y * .2), Vector3(w, .02, .22), T.call("8a7440"), "xXyYZ")
				for k in 6: var at := Vector3(-w * .4 + k * w * .16, .56 + y * .16, -y * .2); s.rod("i.label", at, at + Vector3(0, .09, 0), .03, .035, 7, T.call("c03028" if (k + y) % 3 else "d8a030", 1.0, .35 if (k * 7 + y) % 4 else .02))
			s.solid(Vector3(0, .4, 0), Vector3(w, .8, d))
		"ring":
			s.box("i.wood", Vector3(0, .3, 0), Vector3(w, .6, d), T.call("3a4a6a"), "xXzZ", true); s.box("i.fabric", Vector3(0, .605, 0), Vector3(w, .01, d), T.call("b8b0a0"), "Y"); for k in 3: var y := 1.0 + k * .35; var e := w * .5 - .25; s.tube("i.label", [Vector3(-e, y, -e), Vector3(e, y, -e), Vector3(e, y, e), Vector3(-e, y, e), Vector3(-e, y, -e)], .022, T.call(["c03a30", "e0dcd0", "3050a0"][k]))
			for a: float in [-1.0, 1.0]: for e: float in [-1.0, 1.0]: s.rod("i.metal", Vector3(a * (w * .5 - .2), .6, e * (d * .5 - .2)), Vector3(a * (w * .5 - .2), 1.85, e * (d * .5 - .2)), .05, .05, 8, T.call("2a2c30"))
		"bag": s.rod("i.fabric", Vector3(0, .75, 0), Vector3(0, 1.8, 0), .19, .19, 12, T.call("6a2a20")); s.rod("i.metal", Vector3(0, 1.8, 0), Vector3(0, 3.3, 0), .01, .01, 4, T.call("8a8a8a")); s.solid(Vector3(0, 1.2, 0), Vector3(.34, 1.2, .34))
		"carlift":
			for e: float in [-1.0, 1.0]: s.box("i.metal", Vector3(e * w * .52, 1.3, 0), Vector3(.16, 2.6, .3), T.call("b8842a"), "xXYzZ", true); s.box("i.metal", Vector3(0, .05, e * d * .3), Vector3(w * .9, .08, .3), T.call("4a4c50"), "xXYzZ")
			s.box("i.metal", Vector3(.4, .03, 1.0), Vector3(1.0, .01, .8), T.call("1c1a1c"), "Y"); s.box("i.metal", Vector3(0, .5, 0), Vector3(1.6, .5, d * .86), T.call(["6a2a24", "2c4a6a", "7a7468"][int(i.u) % 3]), "xXYzZ", true); s.box("i.metal", Vector3(0, .98, -.1), Vector3(1.4, .5, d * .42), T.call("20262a"), "xXYzZ")
		"toolchest": s.box("i.metal", Vector3(0, .6, 0), Vector3(w, 1.2, d), T.call("a02c22"), "xXYzZ", true); for k in 6: s.box("i.metal", Vector3(0, .2 + k * .18, d * .5 + .01), Vector3(w - .08, .15, .02), T.call("b83a2c"), "Z"); s.box("i.metal", Vector3(0, .25 + k * .18, d * .5 + .025), Vector3(w - .2, .02, .01), T.call("c8c8c8"), "yYZ")
		"tires":
			for q in 3: for k in 4: s.rod("i.fabric", Vector3(-w * .3 + (q % 2) * w * .55, .02 + k * .2, -d * .3 + (q / 2) * d * .55), Vector3(-w * .3 + (q % 2) * w * .55, .2 + k * .2, -d * .3 + (q / 2) * d * .55), .3, .3, 12, T.call("1e1e20"))
			s.solid(Vector3(0, .4, 0), Vector3(w, .8, d))
		"pallet":
			s.box("i.wood", Vector3(0, .07, 0), Vector3(w, .14, d), T.call("a8844c"), "xXYzZ"); for a in 3: for k in 2: for y in 1 + r.randi() % 4: s.box("i.label", Vector3(-w * .34 + a * w * .34, .34 + y * .4, -d * .24 + k * d * .48), Vector3(w * .32, .39, d * .46), T.call("a8865a", r.randf_range(.8, 1.05)), "xXYzZ"); s.box("i.label", Vector3(-w * .34 + a * w * .34, .36 + y * .4, -d * .24 + k * d * .48 + d * .232), Vector3(.2, .12, .002), T.call("e0d8c0"), "Z")
			s.solid(Vector3(0, .9, 0), Vector3(w, 1.8, d))
		"lockers": s.box("i.metal", Vector3(0, .95, 0), Vector3(w, 1.9, d), T.call("8a8458"), "xXYzZ", true); for a in int(w / .36): for y in 4: s.box("i.metal", Vector3(-w * .5 + .18 + a * .36, .25 + y * .46, d * .5 + .008), Vector3(.33, .42, .012), T.call("a09a68"), "Z"); s.rod("i.label", Vector3(-w * .5 + .28 + a * .36, .25 + y * .46, d * .5 + .014), Vector3(-w * .5 + .28 + a * .36, .25 + y * .46, d * .5 + .04), .02, .02, 6, T.call("d86a2a"))
		"rug":
			s.box("i.carpet", Vector3(0, .016, 0), Vector3(w, .012, d), T.call(["7a2f2f", "2f4f5a", "8a6a3a"][b.id % 3]), "xXYzZ"); s.box("i.carpet", Vector3(0, .023, 0), Vector3(w - .5, .004, d - .5), T.call(["b0803a", "a89a70", "5a2f2a"][b.id % 3]), "Y")
		"sofa":
			var c: Color = T.call(["b8785a", "6a8a86", "a89060"][b.id % 3])
			s.box("i.fabric", Vector3(0, .26, .05), Vector3(w, .36, d - .1), c, "xXYzZ", false, .6); s.box("i.fabric", Vector3(0, .62, -d * .38), Vector3(w, .5, .2), c, "xXYzZ")
			for e: float in [-1.0, 1.0]: s.box("i.fabric", Vector3(e * (w * .5 - .09), .48, 0), Vector3(.18, .32, d), c, "xXYzZ")
			s.solid(Vector3(0, .3, 0), Vector3(w, .6, d))
		"plant":
			s.rod("i.plaster", Vector3(0, 0, 0), Vector3(0, .42, 0), .18, .24, 10, T.call("b0603a"))
			for k in 11:
				var a := TAU * k / 11.0 + r.randf() * .3; var l := r.randf_range(.5, .95)
				var o := Vector3(cos(a), 0, sin(a)); var e := Vector3(-sin(a), 0, cos(a)) * .09; var g: Color = T.call("3a6a30", r.randf_range(.7, 1.1))
				var lim := func(q: Vector3) -> Vector3: return Vector3(clampf(q.x, -w * .5 + .1, w * .5 - .1), q.y, clampf(q.z, -d * .5 + .1, d * .5 + .15))  # it grew up beside a wall
				var p1: Vector3 = lim.call(Vector3(0, .42 + l * .8, 0) + o * l * .35); var p2: Vector3 = lim.call(Vector3(0, .42 + l * .95, 0) + o * l * .8)
				for q in 2:
					var f := e if q == 0 else -e
					s.quad("i.fabric", Vector3(0, .42, 0) - f * .3, Vector3(0, .42, 0) + f * .3, p1 + f, p1 - f, g); s.quad("i.fabric", p1 - f, p1 + f, p2 + f * .1, p2 - f * .1, g)
			s.solid(Vector3(0, .5, 0), Vector3(.45, 1, .45))
		"elevator":
			s.box("i.metal", Vector3(0, 1.1, 0), Vector3(w, 2.2, d), T.call("a8925a"), "xXYZ", true); s.box("i.metal", Vector3(0, 1.05, d * .5 + .01), Vector3(.02, 2.05, .02), T.call("3a3020"), "xXZ"); s.box("i.label", Vector3(0, 2.4, d * .4), Vector3(.7, .2, .04), T.call("ffb050", 1.0, .7), "Z")
		"stairs": _stairs(s, b, w, d)
		"vending":
			s.box("i.metal", Vector3(0, .95, 0), Vector3(w, 1.9, d), T.call("a82a28"), "xXYzZ", true); s.box("i.label", Vector3(-.1, 1.3, d * .5 + .01), Vector3(w * .65, .9, .02), T.call("fff0e0", 1.0, .75), "Z"); StrokeFont.draw(s, "i.label", "COLA", Vector3(-.1, 1.4, d * .5 + .03), .17, .012, T.call("b01a18"))
			lights.append({"p": s.xf * Vector3(0, 1.2, .9), "c": Color(1, .85, .75), "e": .7, "r": 3.0, "k": "vending", "world": true})
		"bed":
			var c: Color = T.call("d8dcd8" if i.get("cot", false) else ["7a8aa0", "a07060", "8a9a78"][int(i.v) % 3])
			s.box("i.wood", Vector3(0, .17, 0), Vector3(w, .24, d), T.call("5a3c26"), "xXzZ"); s.box("i.fabric", Vector3(0, .37, 0), Vector3(w - .04, .2, d - .04), T.call("d8d2c0"), "xXYzZ"); s.box("i.fabric", Vector3(0, .40, .18), Vector3(w, .17, d * .7), c, "xXYzZ")
			for k in (2 if w > 1.2 else 1): s.soft("i.fabric", Vector3((-.35 + k * .7) if w > 1.2 else 0.0, .53, -d * .37), Vector3(.58, .17, .38), T.call("e8e4d8"))
			s.box("i.wood", Vector3(0, .5, -d * .5), Vector3(w, .9, .06), T.call("5a3c26"), "xXYzZ"); s.solid(Vector3(0, .25, 0), Vector3(w, .5, d))
		"dresser":
			s.box("i.wood", Vector3(0, .45, 0), Vector3(w, .9, d), T.call("7a5232"), "xXYzZ", true)
			for k in 3: s.box("i.wood", Vector3(0, .2 + k * .27, d * .5 + .01), Vector3(w - .08, .23, .02), T.call("8c6240"), "xXyYZ"); s.box("i.metal", Vector3(0, .2 + k * .27, d * .5 + .03), Vector3(.12, .02, .02), T.call("c8b070"), "xXyYZ")
			s.quad("i.label", Vector3(-.3, 1.1, -d * .3), Vector3(.3, 1.1, -d * .3), Vector3(.3, 1.8, -d * .3), Vector3(-.3, 1.8, -d * .3), T.call("8a9aa4", .7, .06)); s.box("i.label", Vector3(.3, .95, 0), Vector3(.18, .1, .12), T.call("2a2420"), "xXYzZ")
		"tv":
			s.box("i.wood", Vector3(0, .3, 0), Vector3(w, .6, d), T.call("5a3c24"), "xXYzZ", true)
			if i.has("gone"): return_(s, old); return
			s.box("i.wood", Vector3(0, .85, 0), Vector3(w * .9, .5, d * .9), T.call("4a2e1a"), "xXYzZ"); s.box("i.label", Vector3(-.07, .86, d * .45 + .01), Vector3(w * .6, .38, .02), T.call("1a2226", 1.0, .02), "Z"); s.box("i.metal", Vector3(.23, .86, d * .45 + .01), Vector3(.12, .38, .02), T.call("8a8478"), "Z")
			s.tube("i.metal", [Vector3(-.2, 1.45, 0), Vector3(0, 1.1, 0), Vector3(.24, 1.5, 0)], .006, T.call("c0c0c0"))
		"washer":
			var dr: bool = i.get("dryer", false); var h := 1.7 if dr else .95
			s.box("i.label", Vector3(0, h * .5, 0), Vector3(w * .97, h, d), T.call("dcdcd2" if not dr else "c8ccc0"), "xXYzZ", true, .7)
			s.rod("i.metal", Vector3(0, h * .5, d * .5), Vector3(0, h * .5, d * .5 + .04), .25, .23, 16, T.call("b0b4b4")); s.rod("i.label", Vector3(0, h * .5, d * .5 + .041), Vector3(0, h * .5, d * .5 + .045), .18, .18, 16, T.call("151a20")); s.box("i.metal", Vector3(0, h - .1, d * .5 + .01), Vector3(w * .85, .13, .02), T.call("8c9494"), "Z")
		"bench":
			s.box("i.wood", Vector3(0, .43, 0), Vector3(w, .06, d), T.call("a07a4c"), "xXyYzZ"); s.box("i.wood", Vector3(0, .72, -d * .45), Vector3(w, .4, .04), T.call("a07a4c"), "xXyYzZ")
			for e: float in [-1.0, 1.0]: s.box("i.metal", Vector3(e * (w * .5 - .2), .21, 0), Vector3(.05, .42, d * .9), T.call("55524c"), "xXzZ")
			s.solid(Vector3(0, .3, 0), Vector3(w, .6, d))
		"barberchair":
			s.rod("i.metal", Vector3.ZERO, Vector3(0, .4, 0), .07, .07, 8, T.call("c0c0c0")); s.rod("i.metal", Vector3.ZERO, Vector3(0, .05, 0), .28, .26, 12, T.call("b0b0b0")); s.box("i.fabric", Vector3(0, .46, 0), Vector3(.55, .12, .52), T.call("8a2a28"), "xXyYzZ"); s.box("i.fabric", Vector3(0, .8, -.27), Vector3(.5, .62, .1), T.call("8a2a28"), "xXyYzZ")
			for e: float in [-1.0, 1.0]: s.box("i.metal", Vector3(e * .31, .66, .02), Vector3(.06, .06, .44), T.call("d0d0d0"), "xXyYzZ")
		"mirror": s.box("i.wood", Vector3(0, 1.55, 0), Vector3(w, 1.0, .05), T.call("5a4028"), "xXyYzZ"); s.box("i.label", Vector3(0, 1.55, .03), Vector3(w - .1, .9, .02), T.call("9aa8b0", .8, .12), "Z"); s.box("i.wood", Vector3(0, .95, .12), Vector3(w, .05, .26), T.call("7a5a38"), "xXyYZ")
		"clothes":
			s.tube("i.metal", [Vector3(-w * .5, 0, 0), Vector3(-w * .5, 1.5, 0), Vector3(w * .5, 1.5, 0), Vector3(w * .5, 0, 0)], .02, T.call("b0b0b0"))
			for k in int(w / .075):
				var x := -w * .5 + .08 + k * .075; var c: Color = T.call(["a84a3a", "3a5a7a", "d0b870", "5a7a5a", "8a5a80", "d8d0c0", "3a3636", "c07a4a"][r.randi() % 8], .85); var l := r.randf_range(.65, 1.0)
				s.box("i.fabric", Vector3(x, 1.44 - l * .5, 0), Vector3(.045, l, .46), c, "xXyYzZ")
			s.solid(Vector3(0, .8, 0), Vector3(w, 1.6, .5))
		"cabinet":
			s.box("i.metal", Vector3(0, .5, 0), Vector3(w, 1.0, d), T.call("6e6a58"), "xXzZ", true, .6); s.box("i.label", Vector3(0, 1.1, 0), Vector3(w - .04, .2, d - .04), T.call("ffe8b0", .5, .12), "xXYzZ")
			for k in int(w / .24): s.box("i.metal", Vector3(-w * .5 + .16 + k * .24, 1.22, r.randf_range(-.2, .2)), Vector3(r.randf_range(.06, .18), .05, r.randf_range(.06, .16)), T.call(["d0b050", "c0c4c8", "3a3634", "8a4a2a"][r.randi() % 4]), "xXYzZ")
		"bins":
			s.box("i.wood", Vector3(0, .45, 0), Vector3(w, .9, d), T.call("6a4a30"), "xXzZ", true, .6)
			for z: float in [-1.0, 1.0]:
				for k in int(w / .05): s.box("i.label", Vector3(-w * .5 + .05 + k * .05, 1.02, z * d * .24), Vector3(.012, .3, .3), T.call(["c04a3a", "3a6a9a", "d8b850", "2a2628", "7a9a6a", "b06a9a", "d8d4c8"][r.randi() % 7], .9), "xXYzZ")
		"desk":
			s.box("i.wood", Vector3(0, .74, 0), Vector3(w, .05, d), T.call("8a6a44"), "xXyYzZ"); s.box("i.metal", Vector3(-w * .5 + .22, .36, 0), Vector3(.4, .72, d - .06), T.call("6e7068"), "xXzZ"); s.box("i.metal", Vector3(w * .5 - .03, .36, 0), Vector3(.04, .72, d - .06), T.call("6e7068"), "xXzZ"); s.solid(Vector3(0, .4, 0), Vector3(w, .8, d))
			s.box("i.metal", Vector3(.1, .84, .05), Vector3(.4, .14, .32), T.call("4a5450"), "xXYzZ"); s.box("i.label", Vector3(.1, .95, .16), Vector3(.24, .18, .01), T.call("e8e4d8"), "zZ"); s.box("i.label", Vector3(-.45, .775, 0), Vector3(.24, .02, .3), T.call("d8cfa8"), "xXYzZ")
			s.rod("i.metal", Vector3(.62, .76, -.2), Vector3(.62, 1.15, -.2), .015, .015, 5, T.call("3a5a44")); s.rod("i.metal", Vector3(.62, 1.2, -.2), Vector3(.62, 1.08, -.14), .04, .11, 9, T.call("3a6a4a", 1.0, .15), false)
		"crates":
			var cd := minf(d * .8, .5); for k in 4: s.box("i.wood" if k % 2 else "i.label", Vector3((k % 2 - .5) * w * .5, .28 + (k / 2) * .52, -d * .5 + cd * .5 + .02 + (k % 3) * (d - cd) * .3), Vector3(w * .47, .5, cd), T.call("a8865a", .8 + .1 * k), "xXYzZ")
			s.solid(Vector3(0, .5, 0), Vector3(w, 1.1, d))
		"freezer":
			s.box("i.label", Vector3(0, .43, 0), Vector3(w, .86, d), T.call("d8dcdc"), "xXzZ", true, .7); s.box("i.metal", Vector3(0, .88, 0), Vector3(w + .02, .05, d + .02), T.call("a8b0b4"), "xXYzZ"); s.quad("i.label", Vector3(-w * .45, .91, d * .42), Vector3(w * .45, .91, d * .42), Vector3(w * .45, .91, -d * .42), Vector3(-w * .45, .91, -d * .42), T.call("b8e4f0", .8, .3)); StrokeFont.draw(s, "i.label", "ICE CREAM", Vector3(0, .5, d * .5 + .01), .22, .014, T.call("c03a5a"))
		"caseboard":
			s.box("i.wood", Vector3(0, 1.6, 0), Vector3(w, 1.3, d), T.call("8a6844"), "xXyYZ")
			for k in 14: s.quad("i.label", Vector3(-1.3 + (k % 7) * .4, 1.2 + (k / 7) * .5, d * .5 + .01), Vector3(-1.08 + (k % 7) * .4, 1.2 + (k / 7) * .5, d * .5 + .01), Vector3(-1.08 + (k % 7) * .4, 1.5 + (k / 7) * .5, d * .5 + .01), Vector3(-1.3 + (k % 7) * .4, 1.5 + (k / 7) * .5, d * .5 + .01), T.call("ddd6c0", r.randf_range(.6, 1.0)))
		"calendar": s.box("i.label", Vector3(0, 1.72, 0), Vector3(.34, .24, .012), T.call("2b4d66"), "xXyYzZ"); s.box("i.label", Vector3(0, 1.45, 0), Vector3(.34, .30, .012), T.call("ddd3b8"), "xXyYzZ"); for q in 5: s.box("i.label", Vector3(0, 1.36 + q * .045, .008), Vector3(.29, .004, .002), T.call("4a4034"), "Z")
		"poster" when i.has("art"): _art(s, i.art, int(i.u * 7.0 + i.v * 13.0), T)
		"poster": s.box("i.label", Vector3(0, 1.7, 0), Vector3(w, 1.2, .03), T.call("d8d0b8"), "xXyYzZ")
	s.xf = old

static func _art(s: Shape, kind: int, k: int, T: Callable) -> void:
	match kind:
		0:  # window with bent blinds, street light behind
			s.box("i.wood", Vector3(0, 1.65, 0), Vector3(1.24, 1.34, .06), T.call("9a8a70"), "xXyYZ"); s.box("i.label", Vector3(0, 1.65, .032), Vector3(1.08, 1.18, .004), T.call("e08a3c", .55, .22), "Z")
			for j in 15: s.box("i.label", Vector3(.012 * sin(j * 2.3 + k), 1.12 + j * .076, .055), Vector3(1.1, .046, .012), T.call("cbbf9c", .72 + .12 * sin(j * 1.7)), "ZyY")
			s.rod("i.fabric", Vector3(-.72, 2.32, .09), Vector3(.72, 2.32, .09), .014, .014, 6, T.call("6a5238"))
			for e: float in [-1.0, 1.0]: for j in 4: s.box("i.fabric", Vector3(e * (.56 + j * .05), 1.6, .08 + .02 * (j % 2)), Vector3(.05, 1.42, .03), T.call(["7a4030", "5a5a3c", "6a4a5c"][k % 3], .8 + .1 * (j % 2)), "ZxX")
		1:  # framed seaside print
			s.box("i.wood", Vector3(0, 1.62, 0), Vector3(.78, .56, .035), T.call("5a4028"), "xXyYZ"); s.box("i.label", Vector3(0, 1.62, .019), Vector3(.70, .48, .003), T.call("d8a878"), "Z"); s.box("i.label", Vector3(0, 1.50, .021), Vector3(.70, .24, .003), T.call("3f7a80"), "Z"); s.rod("i.label", Vector3(.14, 1.66, .022), Vector3(.14, 1.66, .024), .06, .06, 12, T.call("f0d8a0"))
			s.tube("i.label", [Vector3(-.2, 1.40, .025), Vector3(-.17, 1.56, .025), Vector3(-.12, 1.74, .025)], .008, T.call("2a2018")); for j in 5: s.rod("i.label", Vector3(-.12, 1.74, .025), Vector3(-.12 + .1 * cos(j * 1.25), 1.74 + .06 * sin(j * 1.25), .025), .008, .002, 4, T.call("28402a"))
		2:  # calendar
			s.box("i.label", Vector3(0, 1.55, 0), Vector3(.34, .48, .012), T.call("e0d8c0"), "xXyYZ"); s.box("i.label", Vector3(0, 1.67, .008), Vector3(.30, .20, .003), T.call("7a9aa0"), "Z"); StrokeFont.draw(s, "i.label", "JUNE", Vector3(0, 1.535, .009), .035, .004, T.call("8a2a20"))
			for j in 28: s.box("i.label", Vector3(-.126 + (j % 7) * .042, 1.49 - (j / 7) * .038, .009), Vector3(.026, .022, .002), T.call("8a8474" if j != 11 else "a02a20"), "Z")
		3:  # gig poster
			var c: String = ["b0406a", "30707a", "b8782a", "4a4a7a"][k % 4]
			s.box("i.label", Vector3(0, 1.6, 0), Vector3(.60, .86, .008), T.call(c), "xXyYZ"); for j in 5: s.box("i.label", Vector3(0, 1.45 + j * .07, .006), Vector3(.50 - j * .06, .03, .002), T.call("f0c878", 1.0 - j * .08), "Z")
			StrokeFont.draw(s, "i.label", ["FREESTYLE", "SALSA", "BASS NITE", "ROLLER"][k % 4], Vector3(0, 1.93, .007), .07, .009, T.call("f4ead0")); StrokeFont.draw(s, "i.label", "SAT 10 PM", Vector3(0, 1.27, .007), .05, .006, T.call("f4ead0"))
		4:  # wall clock
			s.rod("i.label", Vector3(0, 2.05, 0), Vector3(0, 2.05, .03), .15, .145, 18, T.call("3a2a20")); s.rod("i.label", Vector3(0, 2.05, .03), Vector3(0, 2.05, .034), .125, .125, 18, T.call("e8e0c8")); s.box("i.label", Vector3(.02, 2.08, .037), Vector3(.012, .08, .002), T.call("181410"), "Z"); s.box("i.label", Vector3(-.035, 2.05, .037), Vector3(.09, .010, .002), T.call("181410"), "Z")

## Arching palm leaves from a crown.
static func fronds(s: Shape, top: Vector3, length: float, n: int, r: RandomNumberGenerator, mat := "leaf") -> void:
	for k in n:
		var a := TAU * k / n + r.randf_range(-.2, .2); var out := Vector3(cos(a), 0, sin(a)); var side := Vector3(-sin(a), 0, cos(a)); var up := r.randf_range(-.1, .9); var g := Shape.tint(["4a7434", "3c6430", "5c8440"][r.randi() % 3], .8); var prev := top; var pw := .04
		for q in 4:
			var t := (q + 1) / 4.0; var p := top + out * length * t * (1.0 - .2 * t * t) + Vector3.UP * (up * length * t - length * .6 * t * t); var w: float = [.24, .3, .2, .02][q] * length / 2.4
			for e: float in [-1.0, 1.0]: s.quad(mat, prev, p, p + side * e * w - Vector3(0, w * .4, 0), prev + side * e * pw - Vector3(0, pw * .4, 0), g, [Vector2(0, t - .25), Vector2(0, t), Vector2(1, t), Vector2(1, t - .25)])
			prev = p; pw = w

static func ball(s: Shape, at: Vector3, r: float, c: Color) -> void:
	s.rod("i.label", at - Vector3(0, r, 0), at, r * .3, r, 7, c, false); s.rod("i.label", at, at + Vector3(0, r, 0), r, r * .3, 7, c)

## Boxes, cans and bottles along a shelf, in runs of the same product.
static func goods(s: Shape, at: Vector3, w: float, h: float, side: float, r: RandomNumberGenerator, glow := 0.0) -> void:
	var x := -w * .5
	while x < w * .5 - .15:  # the widest product must fit, or this would never end
		var c := Color.from_hsv(r.randf(), r.randf_range(.15, .62), r.randf_range(.5, .95))
		var iw := r.randf_range(.06, .14); var ih := h * r.randf_range(.5, .95); var round_ := r.randf() < .4
		var col := Shape.tint(c, .8, glow); var lab := Shape.tint(Color.WHITE.lerp(c, .2), .8, glow)
		for k in r.randi_range(2, 5):
			if x + iw > w * .5: break
			if r.randf() < .93:
				var p := at + Vector3(x + iw * .5, 0, 0)
				if round_:
					s.rod("i.label", p, p + Vector3(0, ih, 0), iw * .42, iw * .42, 6, col); s.rod("i.label", p + Vector3(0, ih * .3, 0), p + Vector3(0, ih * .7, 0), iw * .43, iw * .43, 6, lab, false)
				else:
					var f := "xXY" + ("Z" if side > 0 else "z")
					s.box("i.label", p + Vector3(0, ih * .5, 0), Vector3(iw * .92, ih, .12), col, f); s.box("i.label", p + Vector3(0, ih * .55, side * .062), Vector3(iw * .7, ih * .35, .004), lab, "Z" if side > 0 else "z")
					for q: Array in [[.62, .52, .10, c.darkened(.45)], [.50, .40, .05, c.darkened(.2)], [.45, .30, .03, c.darkened(.3)]]: var z := side * .065; var a := p + Vector3(-iw * q[1] * .5 * side, ih * (q[0] - q[2] * .5), z); var b := p + Vector3(iw * q[1] * .5 * side, ih * (q[0] - q[2] * .5), z); var up := Vector3(0, ih * q[2], 0); s.quad("i.label", a, b, b + up, a + up, Shape.tint(q[3], .9, glow))
			x += iw
