class_name Furniture
## One function per thing in a floor plan. Local frame: item centred, its front toward -z' as the plan's r says.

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
			s.box("i.metal", Vector3(0, h * .5, 0 if back else -d * .3), Vector3(w, h, .05), T.call("b8b29c"), "xXyYzZ")
			for side: float in ([-1.0, 1.0] if back else [1.0]):
				for k in 4:
					var y := .14 + k * (h - .1) / 4.0
					var depth := d * .46 if back else d * .8
					var z := side * depth * .5 if back else -d * .3 + depth * .5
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
					for k in 5: s.box("i.label", Vector3(x - .8 - k * .22, 1.12, .12), Vector3(.17, .13, .24), T.call(["d84a3a", "e8c040", "4a8ac0", "d878a0", "60a060"][k]), "xXYzZ")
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
				var p1 := Vector3(0, .42 + l * .8, 0) + o * l * .35; var p2 := Vector3(0, .42 + l * .95, 0) + o * l * .8
				for q in 2:
					var f := e if q == 0 else -e
					s.quad("i.fabric", Vector3(0, .42, 0) - f * .3, Vector3(0, .42, 0) + f * .3, p1 + f, p1 - f, g); s.quad("i.fabric", p1 - f, p1 + f, p2 + f * .1, p2 - f * .1, g)
			s.solid(Vector3(0, .5, 0), Vector3(.45, 1, .45))
		"elevator":
			s.box("i.metal", Vector3(0, 1.1, 0), Vector3(w, 2.2, d), T.call("a8925a"), "xXYZ", true); s.box("i.metal", Vector3(0, 1.05, d * .5 + .01), Vector3(.02, 2.05, .02), T.call("3a3020"), "xXZ"); s.box("i.label", Vector3(0, 2.4, d * .4), Vector3(.7, .2, .04), T.call("ffb050", 1.0, .7), "Z")
		"stairs":
			for k in 7: s.box("i.terrazzo", Vector3(0, .09 + k * .18, .55 - k * .16), Vector3(w, .18, .3), T.call("a89a84"), "xXYZ")
			s.quad("i.plaster", Vector3(-w * .5, 1.2, -.4), Vector3(w * .5, 1.2, -.4), Vector3(w * .5, 3.2, -.4), Vector3(-w * .5, 3.2, -.4), T.call("241d18")); s.solid(Vector3(0, .6, 0), Vector3(w, 1.2, .8))
		"vending":
			s.box("i.metal", Vector3(0, .95, 0), Vector3(w, 1.9, d), T.call("a82a28"), "xXYzZ", true); s.box("i.label", Vector3(-.1, 1.3, d * .5 + .01), Vector3(w * .65, .9, .02), T.call("fff0e0", 1.0, .75), "Z"); StrokeFont.draw(s, "i.label", "COLA", Vector3(-.1, 1.4, d * .5 + .03), .17, .012, T.call("b01a18"))
			lights.append({"p": s.xf * Vector3(0, 1.2, .9), "c": Color(1, .85, .75), "e": .7, "r": 3.0, "k": "vending", "world": true})
		"bed":
			var c: Color = T.call("d8dcd8" if i.get("cot", false) else ["7a8aa0", "a07060", "8a9a78"][int(i.v) % 3])
			s.box("i.wood", Vector3(0, .17, 0), Vector3(w, .24, d), T.call("5a3c26"), "xXzZ"); s.box("i.fabric", Vector3(0, .37, 0), Vector3(w - .04, .2, d - .04), T.call("d8d2c0"), "xXYzZ"); s.box("i.fabric", Vector3(0, .40, .18), Vector3(w, .17, d * .7), c, "xXYzZ")
			for k in (2 if w > 1.2 else 1): s.box("i.fabric", Vector3((-.35 + k * .7) if w > 1.2 else 0.0, .51, -d * .38), Vector3(.55, .13, .34), T.call("e8e4d8"), "xXYzZ")
			s.box("i.wood", Vector3(0, .5, -d * .5), Vector3(w, .9, .06), T.call("5a3c26"), "xXYzZ"); s.solid(Vector3(0, .25, 0), Vector3(w, .5, d))
		"dresser":
			s.box("i.wood", Vector3(0, .45, 0), Vector3(w, .9, d), T.call("7a5232"), "xXYzZ", true)
			for k in 3: s.box("i.wood", Vector3(0, .2 + k * .27, d * .5 + .01), Vector3(w - .08, .23, .02), T.call("8c6240"), "xXyYZ"); s.box("i.metal", Vector3(0, .2 + k * .27, d * .5 + .03), Vector3(.12, .02, .02), T.call("c8b070"), "xXyYZ")
			s.quad("i.label", Vector3(-.3, 1.1, -d * .3), Vector3(.3, 1.1, -d * .3), Vector3(.3, 1.8, -d * .3), Vector3(-.3, 1.8, -d * .3), T.call("8a9aa4", .7, .06)); s.box("i.label", Vector3(.3, .95, 0), Vector3(.18, .1, .12), T.call("2a2420"), "xXYzZ")
		"tv":
			s.box("i.wood", Vector3(0, .3, 0), Vector3(w, .6, d), T.call("5a3c24"), "xXYzZ", true); s.box("i.wood", Vector3(0, .85, 0), Vector3(w * .9, .5, d * .9), T.call("4a2e1a"), "xXYzZ"); s.box("i.label", Vector3(-.07, .86, d * .45 + .01), Vector3(w * .6, .38, .02), T.call("1a2226", 1.0, .02), "Z"); s.box("i.metal", Vector3(.23, .86, d * .45 + .01), Vector3(.12, .38, .02), T.call("8a8478"), "Z")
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
			for k in 4: s.box("i.wood" if k % 2 else "i.label", Vector3((k % 2) * .6 - .3, .28 + (k / 2) * .52, (k % 3) * .12 - .1), Vector3(.56, .5, .5), T.call("a8865a", .8 + .1 * k), "xXYzZ")
			s.solid(Vector3(0, .5, 0), Vector3(w, 1.1, d))
		"freezer":
			s.box("i.label", Vector3(0, .43, 0), Vector3(w, .86, d), T.call("d8dcdc"), "xXzZ", true, .7); s.box("i.metal", Vector3(0, .88, 0), Vector3(w + .02, .05, d + .02), T.call("a8b0b4"), "xXYzZ"); s.quad("i.label", Vector3(-w * .45, .91, d * .42), Vector3(w * .45, .91, d * .42), Vector3(w * .45, .91, -d * .42), Vector3(-w * .45, .91, -d * .42), T.call("b8e4f0", .8, .3)); StrokeFont.draw(s, "i.label", "ICE CREAM", Vector3(0, .5, d * .5 + .01), .22, .014, T.call("c03a5a"))
		"caseboard":
			s.box("i.wood", Vector3(0, 1.6, 0), Vector3(w, 1.3, d), T.call("8a6844"), "xXyYZ")
			for k in 14: s.quad("i.label", Vector3(-1.3 + (k % 7) * .4, 1.2 + (k / 7) * .5, d * .5 + .01), Vector3(-1.08 + (k % 7) * .4, 1.2 + (k / 7) * .5, d * .5 + .01), Vector3(-1.08 + (k % 7) * .4, 1.5 + (k / 7) * .5, d * .5 + .01), Vector3(-1.3 + (k % 7) * .4, 1.5 + (k / 7) * .5, d * .5 + .01), T.call("ddd6c0", r.randf_range(.6, 1.0)))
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
			x += iw
