class_name Ends
## Where the city he can walk in stops, and what is standing there: a canal with its bridges up, a beach being rebuilt,
## the harbour cut, a rail yard, the foot of an expressway and the airport fence. Nothing stops him that he cannot see.

static func _sh(out: Array, reach: float) -> Shape: var s := Shape.new(); out.append([s, reach]); return s

## Eight feet of chain link with three strands along the top.
static func link(out: Array, a: Vector3, b: Vector3) -> void:
	var len := a.distance_to(b); var d := (b - a) / len; var x := absf(d.x) > .5; var c := Shape.tint("8e9490"); var at := 0.0; var h := 2.3
	while at < len - .1:
		var u := minf(30.0, len - at); var p := a + d * at; var q := p + d * u; var s := _sh(out, 150.0)
		for y: float in [.06, h]: s.rod("metal", p + Vector3(0, y, 0), q + Vector3(0, y, 0), .022, .022, 4, c, false)
		for k in 3: s.rod("metal", p + Vector3(0, h + .12 + k * .11, 0), q + Vector3(0, h + .12 + k * .11, 0), .007, .007, 3, c, false)
		var n := maxi(1, int(u / 3.0)); for k in n: var e := p + d * (u * k / n); s.rod("metal", e, e + Vector3(0, h + .38, 0), .035, .035, 5, c)
		var t := 0.0
		while t < u: var e := p + d * t; var w := p + d * minf(u, t + 1.1); s.rod("metal", e + Vector3(0, .06, 0), w + Vector3(0, h, 0), .0045, .0045, 3, c, false); s.rod("metal", w + Vector3(0, .06, 0), e + Vector3(0, h, 0), .0045, .0045, 3, c, false); t += .42
		s.solid((p + q) * .5 + Vector3(0, 1.4, 0), Vector3(u if x else .14, 2.8, .14 if x else u)); at += u

## A board on two posts. facing: which way it is read from, radians.
static func board(out: Array, at: Vector3, facing: float, lines: Array, w: float, bg: String, fg: String, high := 1.5) -> void:
	var s := _sh(out, 160.0); var h := .16 + .27 * lines.size(); s.xf = Transform3D(Basis(Vector3.UP, facing), at)
	for e: float in [-1.0, 1.0]: s.box("wood", Vector3(e * (w * .5 - .12), (high + h) * .5, -.05), Vector3(.09, high + h, .09), Shape.tint("7a6e5c"), "xXzZ")
	s.box("i.label", Vector3(0, high + h * .5, 0), Vector3(w, h, .05), Shape.tint(bg)); s.solid(Vector3(0, high * .5 + h * .5, 0), Vector3(w, high + h, .14))
	for k in lines.size(): StrokeFont.draw(s, "i.label", lines[k], Vector3(0, high + h - .21 - k * .27, .03), minf(.17, (w - .3) / StrokeFont.width(lines[k], 1.0)), .014, Shape.tint(fg))

static func all() -> Array:
	var out := []; var r := RandomNumberGenerator.new(); r.seed = 8700
	_canal(out, r); _sands(out, r); _point(out, r); _yard(out, r); _express(out, r); _airport(out, r); return out

## Dade Boulevard and its canal. Both bridges have been up since July.
static func _canal(out: Array, r: RandomNumberGenerator) -> void:
	var con := Shape.tint("b0a898"); var steel := Shape.tint("6f8078")
	for q: Array in [[-342.0, 14.0, "ALTON"], [-20.0, 12.0, "COLLINS"]]:
		var x: float = q[0]; var w: float = q[1]
		var s := _sh(out, 500.0); s.quad("asphalt", Vector3(x - w * .5, .012, -118.0), Vector3(x + w * .5, .012, -118.0), Vector3(x + w * .5, .012, -122.0), Vector3(x - w * .5, .012, -122.0), Shape.tint("888680"))
		for side: float in [1.0, -1.0]:  # both leaves standing on end
			var z := -121.6 if side > 0.0 else -146.2; s.xf = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(68.0) * side), Vector3(x, .1, z)); var L := 12.6
			s.box("asphalt", Vector3(0, .1, -side * L * .5), Vector3(w, .3, L), Shape.tint("8c8a86"), "xXyYzZ"); for e: float in [-1.0, 1.0]: s.box("metal", Vector3(e * w * .5, -.25, -side * L * .5), Vector3(.35, 1.1, L), steel); s.box("metal", Vector3(e * (w * .5 + .02), .75, -side * L * .5), Vector3(.08, .1, L), steel)
			for k in 7: s.box("metal", Vector3(0, -.35, -side * (.8 + k * 1.8)), Vector3(w, .5, .22), steel)
			for e: float in [-.13, .13]: s.quad("concrete", Vector3(e - .05, .262, -side * (0.0 if side > 0.0 else L)), Vector3(e + .05, .262, -side * (0.0 if side > 0.0 else L)), Vector3(e + .05, .262, -side * (L if side > 0.0 else 0.0)), Vector3(e - .05, .262, -side * (L if side > 0.0 else 0.0)), Shape.tint("c89a2c"))
			s.xf = Transform3D.IDENTITY; s.box("concrete", Vector3(x, -.9, z + side * .4), Vector3(w + 1.6, 2.2, 2.6), con)
		s.solid(Vector3(x, 3.0, -121.2), Vector3(w + .6, 6.0, 1.0))
		for e: float in [-1.0, 1.0]:  # arms down across the lanes, lamps lit
			var g := Vector3(x + e * (w * .5 + .5), 0, -118.8); s.box("metal", g + Vector3(0, .6, 0), Vector3(.5, 1.2, .5), Shape.tint("c8a030"), "xXYzZ", true)
			for k in 6: s.box("i.label", g + Vector3(-e * (.5 + k * w * .078), 1.05, 0), Vector3(w * .078, .12, .07), Shape.tint("c83428" if k % 2 else "ece8dc"))
			s.rod("metal", g + Vector3(0, 1.2, 0), g + Vector3(0, 2.9, 0), .06, .06, 6, Shape.tint("3a3e3c")); for f: float in [-.28, .28]: s.rod("i.label", g + Vector3(f, 2.6, .02), g + Vector3(f, 2.6, .16), .13, .13, 9, Shape.tint("ff3a22", 1.0, .9))
		s.solid(Vector3(x, .6, -118.8), Vector3(w, 1.4, .3))
		var hut := Vector3(x + w * .5 + 4.0, 0, -120.0); s.box("plaster", hut + Vector3(0, 1.5, 0), Vector3(2.6, 3.0, 2.6), Shape.tint("d8cdb0"), "xXzZ", true, .7); s.xf = Transform3D(Basis.IDENTITY, hut + Vector3(-1.3, 0, 1.3)); HomeArt.hip(s, Rect2(0, 0, 2.6, 2.6), 3.0, .9, .35, "rooftile", Shape.tint("b0603c"), Shape.tint("e8e0cc")); s.xf = Transform3D.IDENTITY
		s.quad("window", hut + Vector3(-.9, 1.2, 1.31), hut + Vector3(.9, 1.2, 1.31), hut + Vector3(.9, 2.3, 1.31), hut + Vector3(-.9, 2.3, 1.31), Shape.tint("e8e0cc"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(.3, 0))
		board(out, Vector3(x - w * .5 - 2.6, 0, -118.6), 0.0, ["BRIDGE CLOSED", "SPAN WILL NOT SEAT", "USE JULIA TUTTLE CSWY", "CITY OF MIAMI BEACH"], 3.2, "d8902c", "1a1816")
	var t := -388.0  # a rail along the promenade, and somewhere to fish from
	while t < 86.0:
		if absf(t + 341.0) > 11.0 and absf(t + 19.0) > 11.0:
			var s := _sh(out, 130.0); for y: float in [.55, 1.02]: s.rod("metal", Vector3(t, y + .9, -121.7), Vector3(t + 6.0, y + .9, -121.7), .03, .03, 5, steel, false)
			s.rod("metal", Vector3(t, .8, -121.7), Vector3(t, 1.95, -121.7), .035, .035, 5, steel)
		t += 6.0

## North of here the Army is putting the beach back.
static func _sands(out: Array, r: RandomNumberGenerator) -> void:
	link(out, Vector3(90.0, 0, -121.3), Vector3(165.0, -1.0, -121.3)); board(out, Vector3(101.0, 0, -120.2), 0.0, ["BEACH RENOURISHMENT", "U.S. ARMY ENGINEERS", "DREDGE PIPE - KEEP OUT"], 3.4, "e8e4d8", "23303c")
	var s := _sh(out, 420.0); var rust := Shape.tint("7a4a34")
	for k in 9: var z := -126.0 - k * 12.0; s.rod("metal", Vector3(132.0 + sin(k * .7) * 2.0, .25, z), Vector3(132.0 + sin((k + 1) * .7) * 2.0, .25, z - 12.0), .42, .42, 9, rust if k % 3 else Shape.tint("6a5a50")); s.rod("metal", Vector3(132.0 + sin(k * .7) * 2.0, .25, z - .15), Vector3(132.0 + sin(k * .7) * 2.0, .25, z + .15), .52, .52, 9, Shape.tint("3a3430"))
	for q: Array in [[Vector3(120, 0, -146), .5], [Vector3(143, -.3, -178), -1.1]]:  # dozers
		s.xf = Transform3D(Basis(Vector3.UP, q[1]), q[0]); var y := Shape.tint("c89a2c"); s.box("i.label", Vector3(0, 1.25, .4), Vector3(1.5, 1.1, 3.0), y); s.box("i.label", Vector3(0, 2.2, 1.1), Vector3(1.4, 1.2, 1.3), Shape.tint("3a3c38"), "xXzZ"); s.box("i.label", Vector3(0, 2.85, 1.1), Vector3(1.7, .08, 1.6), y); s.box("i.label", Vector3(0, .8, -2.3), Vector3(3.2, 1.2, .2), y)
		for e: float in [-1.0, 1.0]: s.box("i.label", Vector3(e * 1.05, .45, .2), Vector3(.5, .9, 3.6), Shape.tint("26282a")); s.rod("metal", Vector3(e * .9, .7, 0), Vector3(e * .9, .6, -2.2), .09, .09, 5, y)
	s.xf = Transform3D.IDENTITY
	for k in 7: var p := Vector3(r.randf_range(112, 150), 0, r.randf_range(-200, -135)); var h := r.randf_range(1.2, 2.8); s.rod("sand", p + Vector3(0, -.4, 0), p + Vector3(0, h, 0), h * 2.1, .3, 9, Shape.tint("d8c39a"))
	var dredge := Vector3(232, 0, -210); s.box("i.label", dredge + Vector3(0, .2, 0), Vector3(13, 2.6, 42), Shape.tint("5a3a30")); s.box("i.label", dredge + Vector3(0, 4.0, 9), Vector3(9, 5, 14), Shape.tint("d0ccc0")); s.rod("metal", dredge + Vector3(0, 1, -18), dredge + Vector3(0, 13, -30), .5, .3, 6, Shape.tint("c89a2c")); s.rod("metal", dredge + Vector3(0, 6, 9), dredge + Vector3(0, 14, 9), .9, .7, 8, Shape.tint("2a2c2e"))

## The point: a park nobody mows, rocks, and the ships going by close enough to read.
static func _point(out: Array, r: RandomNumberGenerator) -> void:
	var stone := ["8e887c", "7c786e", "9a9486", "6e6a64"]; var x := 84.0
	while x < 236.0:
		var s := _sh(out, 260.0)
		for k in 15:
			var p := Vector3(x + r.randf() * 14.0, r.randf_range(-1.0, .35) - maxf(0.0, x - 150.0) * .008, 474.0 + r.randf_range(-1.6, 4.6)); var q := Vector3(r.randf_range(1.2, 2.4), r.randf_range(.9, 1.7), r.randf_range(1.1, 2.2)); var old := s.xf
			s.xf = Transform3D(Basis.from_euler(Vector3(r.randf_range(-.4, .4), r.randf() * TAU, r.randf_range(-.4, .4))), p); s.box("concrete", Vector3.ZERO, q, Shape.tint(stone[k % 4]), "xXyYzZ", false, .6); s.xf = old
		if x < 170.0: s.solid(Vector3(x + 7.0, .6, 474.6), Vector3(14.0, 2.6, 1.6))
		x += 14.0
	var lamp := _sh(out, 700.0); var end := Vector3(228, 0, 477); lamp.rod("metal", end, end + Vector3(0, 7.0, 0), .5, .3, 8, Shape.tint("c83428")); lamp.box("i.label", end + Vector3(0, 7.3, 0), Vector3(.7, .6, .7), Shape.tint("ff4030", 1.0, 1.0))
	board(out, Vector3(-60.0, 0, 470.0), PI, ["GOVERNMENT CUT", "STRONG CURRENT", "NO SWIMMING"], 2.6, "2c5a3c", "ece8d8", 1.1); board(out, Vector3(-68.0, 0, 449.6), PI, ["SOUTH POINTE PARK", "SUNRISE TO MIDNIGHT"], 3.0, "5a3a28", "ecd8a0", .7)
	for k in 7:  # tables, and the grills nobody took home
		var p := Vector3(-330.0 + k * 58.0, 0, 458.5 + (k % 3) * 2.0); var s := _sh(out, 110.0); s.box("wood", p + Vector3(0, .74, 0), Vector3(1.9, .07, .8), Shape.tint("8a7048"), "xXyYzZ"); for e: float in [-1.0, 1.0]: s.box("wood", p + Vector3(0, .44, e * .72), Vector3(1.9, .06, .28), Shape.tint("8a7048")); s.box("wood", p + Vector3(e * .7, .37, 0), Vector3(.09, .74, 1.3), Shape.tint("6a5638"), "xXzZ")
		s.solid(p + Vector3(0, .4, 0), Vector3(1.9, .8, 1.6)); s.rod("metal", p + Vector3(2.4, 0, .4), p + Vector3(2.4, .8, .4), .05, .05, 6, Shape.tint("2a2a2c")); s.box("metal", p + Vector3(2.4, .95, .4), Vector3(.6, .3, .45), Shape.tint("2a2a2c")); s.solid(p + Vector3(2.4, .5, .4), Vector3(.6, 1.0, .5))
	# Across the water: tanks and cranes, and the island where the boats come from.
	var far := _sh(out, 900.0); for k in 5: var p := Vector3(-330.0 + k * 34.0, 0, 585.0 + (k % 2) * 16.0); far.rod("plaster", p + Vector3(0, -.5, 0), p + Vector3(0, 9.0, 0), 9.0, 9.0, 16, Shape.tint("d4d0c4")); far.rod("i.label", p + Vector3(0, 9.0, 0), p + Vector3(0, 10.4, 0), 9.0, .4, 16, Shape.tint("b8b4a8"))

## Behind the wire on Eleventh Street: twelve tracks and whatever came in overnight.
static func _yard(out: Array, r: RandomNumberGenerator) -> void:
	link(out, Vector3(-1171.0, 0, -228.6), Vector3(-640.0, 0, -228.6)); var steel := Shape.tint("7a7672"); var tie := Shape.tint("4a4038")
	for x: float in [-1104.0, -992.0, -902.0, -745.0]: board(out, Vector3(x, 0, -227.9), 0.0, ["FLORIDA COAST RAILWAY", "HIALEAH - BUENA VISTA YARD", "NO TRESPASSING"], 3.2, "1f4a3a", "f0d878", 1.2)
	var x := -1180.0
	while x < -640.0:
		var s := _sh(out, 330.0); s.quad("sand", Vector3(x, .005, -228.7), Vector3(x + 60, .005, -228.7), Vector3(x + 60, .005, -334), Vector3(x, .005, -334), Shape.tint("6e665c", .8))
		for k in 9:
			var z := -240.0 - k * 9.5
			for e: float in [-.72, .72]: s.box("metal", Vector3(x + 30, .2, z + e), Vector3(60, .12, .07), steel, "Yz")
			for j in 25: s.box("wood", Vector3(x + 1.2 + j * 2.4, .08, z), Vector3(.24, .13, 2.5), tie, "YZ")
		x += 60.0
	var paint := ["8a3a2c", "6a4a34", "3a5a48", "a8742c", "4a5a6a", "8c8478"]; var road := ["F.C.R.", "SEABOARD", "SOUTHERN", "CITRUS LINE", "F.C.R."]
	for k in 40:
		var row := k % 8; var at := Vector3(-1160.0 + fmod(k * 77.0, 500.0), 0, -240.0 - row * 9.5); var s := _sh(out, 460.0); var c := Shape.tint(paint[r.randi() % 6], r.randf_range(.8, 1.0)); var tank := r.randf() < .2
		s.box("metal", at + Vector3(0, 1.0, 0), Vector3(15.4, .35, 2.7), Shape.tint("2c2a2a")); for e: float in [-1.0, 1.0]: s.box("metal", at + Vector3(e * 5.4, .62, 0), Vector3(2.6, .8, 2.0), Shape.tint("1e1e20"))
		if tank: s.rod("i.label", at + Vector3(-7.2, 2.6, 0), at + Vector3(7.2, 2.6, 0), 1.45, 1.45, 12, Shape.tint("2a2a2c")); s.rod("i.label", at + Vector3(0, 3.9, 0), at + Vector3(0, 4.6, 0), .6, .6, 8, Shape.tint("2a2a2c"))
		else:
			s.box("siding", at + Vector3(0, 2.75, 0), Vector3(15.0, 3.2, 2.9), c, "xXzZ", false, .7); s.box("metal", at + Vector3(0, 4.38, 0), Vector3(15.1, .1, 3.0), Shape.tint("8a8680")); s.box("metal", at + Vector3(0, 2.6, 1.48), Vector3(2.6, 2.8, .06), Shape.tint(paint[r.randi() % 6], .7), "xXZ"); s.box("metal", at + Vector3(0, 2.6, -1.48), Vector3(2.6, 2.8, .06), c, "xXz")
			StrokeFont.draw(s, "i.label", road[r.randi() % 5], at + Vector3(-4.6, 3.3, 1.47), .55, .05, Shape.tint("e8e0cc"))
	for k in 5:  # masts of light over all of it
		var p := Vector3(-1140.0 + k * 115.0, 0, -276.0); var s := _sh(out, 900.0); for e: float in [-1.0, 1.0]: s.rod("metal", p + Vector3(e * 1.2, 0, 0), p + Vector3(e * .4, 24, 0), .12, .08, 5, steel)
		for j in 10: s.rod("metal", p + Vector3((1.2 - j * .08) * (1 if j % 2 else -1), j * 2.4, 0), p + Vector3((1.12 - j * .08) * (-1 if j % 2 else 1), (j + 1) * 2.4, 0), .05, .05, 4, steel)
		s.box("metal", p + Vector3(0, 24.4, 0), Vector3(3.4, .8, .4), Shape.tint("3a3c3e")); for j in 4: s.box("i.label", p + Vector3(-1.2 + j * .8, 24.4, .22), Vector3(.6, .55, .08), Shape.tint("fff0d0", 1.0, 1.0))
	var o := _sh(out, 400.0); var h := Vector3(-820, 0, -236.5); o.box("plank", h + Vector3(0, 1.6, 0), Vector3(9, 3.2, 4), Shape.tint("b0a888"), "xXzZ"); o.box("shingle", h + Vector3(0, 3.3, 0), Vector3(9.8, .2, 4.8), Shape.tint("4a4640")); for e: float in [-2.6, 0.0, 2.6]: o.quad("window", h + Vector3(e - .6, 1.2, 2.02), h + Vector3(e + .6, 1.2, 2.02), h + Vector3(e + .6, 2.4, 2.02), h + Vector3(e - .6, 2.4, 2.02), Shape.tint("d8d0b8"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(.95, 0))

## South of Fifteenth Road the ground goes up to the expressway.
static func _express(out: Array, r: RandomNumberGenerator) -> void:
	link(out, Vector3(-1171.0, 0, 548.6), Vector3(-640.0, 0, 548.6)); var x := -1700.0; var con := Shape.tint("a49c8e")
	while x < -644.0:
		var w := minf(70.0, -644.0 - x); var s := _sh(out, 620.0); var a := Shape.tint("6c7a44"); var b := Shape.tint("7a8450")
		s.quad("grass", Vector3(x, 0, 549), Vector3(x, 4.6, 566), Vector3(x + w, 4.6, 566), Vector3(x + w, 0, 549), a, [], b); s.quad("grass", Vector3(x, 4.6, 586), Vector3(x, 0, 602), Vector3(x + w, 0, 602), Vector3(x + w, 4.6, 586), b, [], a)
		s.quad("asphalt", Vector3(x, 4.6, 586), Vector3(x + w, 4.6, 586), Vector3(x + w, 4.6, 566), Vector3(x, 4.6, 566), Shape.tint("6a686e"))
		for z: float in [566.4, 576.0, 585.6]: s.box("concrete", Vector3(x + w * .5, 5.0, z), Vector3(w, .85, .3), con)
		var t := 0.0
		while t < w:
			for z: float in [571.2, 580.8]: s.quad("concrete", Vector3(x + t, 4.63, z + .08), Vector3(x + t + 3, 4.63, z + .08), Vector3(x + t + 3, 4.63, z - .08), Vector3(x + t, 4.63, z - .08), Shape.tint("d8d4c8"))
			t += 9.0
		for k in 2: var p := Vector3(x + 17.0 + k * 35.0, 4.6, 576.0); s.rod("metal", p, p + Vector3(0, 9, 0), .12, .08, 6, Shape.tint("8a8e8c")); for e: float in [-1.0, 1.0]: s.box("i.label", p + Vector3(0, 9.0, e * 1.6), Vector3(.4, .16, 1.0), Shape.tint("ffb060", 1.0, 1.0))
		x += 70.0
	for q: Array in [[-1010.0, ["DOLPHIN EXPY", "AIRPORT", "EXIT 1 MILE"]], [-780.0, ["DOWNTOWN", "MIAMI BEACH", "KEY WEST 158"]]]:  # signs over the lanes
		var s := _sh(out, 500.0); for z: float in [565.6, 576.6]: s.rod("metal", Vector3(q[0], 4.6, z), Vector3(q[0], 12.4, z), .18, .18, 7, con)
		s.rod("metal", Vector3(q[0], 12.2, 565.6), Vector3(q[0], 12.2, 576.6), .16, .16, 7, con); s.box("i.label", Vector3(q[0], 11.0, 571.0), Vector3(.12, 3.2, 8.0), Shape.tint("1f5a3c")); s.xf = Transform3D(Basis(Vector3.UP, PI * .5), Vector3(q[0] + .08, 0, 571.0)); for k in 3: StrokeFont.draw(s, "i.label", q[1][k], Vector3(0, 12.0 - k * .95, 0), .62, .06, Shape.tint("ecece4"))
	for p: float in [-1106.0, -988.0, -745.0]: board(out, Vector3(p, 0, 547.8), PI, ["STATE ROAD DEPT.", "LIMITED ACCESS", "NO PEDESTRIANS"], 2.6, "e8e4d8", "1a1816", 1.1)

static func jet(s: Shape, at: Vector3, yaw: float, tail: String, stripe: String) -> void:
	var w := Shape.tint("dcdcd6"); var g := Shape.tint("a8acb0"); s.xf = Transform3D(Basis(Vector3.UP, yaw), at); var y := 3.4
	s.rod("i.label", Vector3(0, y, -13), Vector3(0, y, 11), 1.75, 1.75, 11, w, false); s.rod("i.label", Vector3(0, y, -13), Vector3(0, y - .35, -16.6), 1.75, .35, 11, w); s.rod("i.label", Vector3(0, y, 11), Vector3(0, y + .7, 19), 1.75, .3, 11, w)
	for e: float in [-1.0, 1.0]:
		s.box("i.label", Vector3(e * 1.76, y + .15, -1), Vector3(.03, .34, 23), Shape.tint("23282c")); s.box("i.label", Vector3(e * 1.75, y - .3, -1), Vector3(.03, .4, 24), Shape.tint(stripe))
		for up in 2: var a := [Vector3(e * 1.2, y - .8, -3.5), Vector3(e * 1.2, y - .8, 3), Vector3(e * 15, y - .2, 7.4), Vector3(e * 15, y - .2, 5)]; if (e > 0) == (up == 0): a.reverse(); s.quad("i.label", a[0], a[1], a[2], a[3], g)
		for up in 2: var a := [Vector3(e * .4, y + .9, 14.5), Vector3(e * .4, y + .9, 17.8), Vector3(e * 5.4, y + 1.1, 19), Vector3(e * 5.4, y + 1.1, 17.4)]; if (e > 0) == (up == 0): a.reverse(); s.quad("i.label", a[0], a[1], a[2], a[3], g)
		s.rod("metal", Vector3(e * 4.8, y - 1.5, 2.6), Vector3(e * 4.8, y - 1.5, -2.4), .75, .85, 9, g); s.rod("i.label", Vector3(e * 2.4, 0.5, 2.0), Vector3(e * 2.4, y - 1.0, 2.0), .1, .1, 5, g); s.rod("i.label", Vector3(e * 2.4 - .3, .5, 2.0), Vector3(e * 2.4 + .3, .5, 2.0), .5, .5, 9, Shape.tint("1c1c1e"))
	s.box("i.label", Vector3(0, y + 4.4, 16.8), Vector3(.25, 5.8, 3.4), Shape.tint(tail)); s.box("i.label", Vector3(0, y + .55, -14.6), Vector3(2.0, .5, .9), Shape.tint("23282c")); s.rod("i.label", Vector3(0, .4, -11), Vector3(0, y - 1.0, -11), .1, .1, 5, g); s.xf = Transform3D.IDENTITY

## West of Seventeenth Avenue: the airport fence, and everything that lands over his head.
static func _airport(out: Array, r: RandomNumberGenerator) -> void:
	link(out, Vector3(-1171.6, 0, -228.0), Vector3(-1171.6, 0, 548.0)); var z := -334.0; var con := Shape.tint("a8a49a")
	while z < 602.0:
		var s := _sh(out, 700.0)
		for q: Array in ([[z, minf(z + 78.0, 241.0)], [281.0, z + 78.0]] if z < 241.0 and z + 78.0 > 281.0 else [[z, minf(z + 78.0, 241.0)]] if z < 241.0 else [[maxf(z, 281.0), z + 78.0]]):
			if q[1] - q[0] > .5: s.quad("grass", Vector3(-1240, 0, q[1]), Vector3(-1171, 0, q[1]), Vector3(-1171, 0, q[0]), Vector3(-1240, 0, q[0]), Shape.tint("76804c"))
		s.quad("concrete", Vector3(-1330, .0, z + 78), Vector3(-1240, .0, z + 78), Vector3(-1240, .0, z), Vector3(-1330, .0, z), con); s.quad("grass", Vector3(-1700, 0, z + 78), Vector3(-1330, 0, z + 78), Vector3(-1330, 0, z), Vector3(-1700, 0, z), Shape.tint("76804c"))
		s.quad("asphalt", Vector3(-1425, .03, z + 78), Vector3(-1380, .03, z + 78), Vector3(-1380, .03, z), Vector3(-1425, .03, z), Shape.tint("5a585c")); s.quad("concrete", Vector3(-1403, .05, z + 45), Vector3(-1402, .05, z + 45), Vector3(-1402, .05, z + 12), Vector3(-1403, .05, z + 12), Shape.tint("d8d4c8"))
		for k in 3: for e: Array in [[-1427.0, "ffe8b0"], [-1378.0, "ffe8b0"], [-1331.0, "4a80ff"], [-1238.0, "4a80ff"]]: s.box("i.label", Vector3(e[0], .35, z + 13 + k * 26), Vector3(.28, .5, .28), Shape.tint(e[1], 1.0, 1.0))
		z += 78.0
	var head := _sh(out, 200.0); head.box("concrete", Vector3(-1240.6, -.3, 261), Vector3(1.2, 2.4, 42), con); link(out, Vector3(-1172.0, -.2, 241.0), Vector3(-1172.0, -.2, 281.0))
	for k in 3:  # hangars, their doors to the east
		var c := Vector3(-1294.0, 0, -150.0 + k * 74.0); var s := _sh(out, 800.0); s.box("siding", c + Vector3(0, 7, 0), Vector3(46, 14, 56), Shape.tint(["b8bcb8", "a8b4bc", "c0b8a4"][k]), "xXzZ", false, .75); s.box("metal", c + Vector3(0, 14.4, 0), Vector3(47, .9, 57), Shape.tint("8c9090"))
		s.box("i.label", c + Vector3(23.05, 5.2, 0), Vector3(.1, 10.4, 40), Shape.tint("34383a"), "X"); s.xf = Transform3D(Basis(Vector3.UP, PI * .5), c + Vector3(23.2, 0, 0)); StrokeFont.draw(s, "i.label", ["PAN CARIB CARGO", "EVERGLADES AIR", "HANGAR 9"][k], Vector3(0, 12.2, 0), 1.9, .17, Shape.tint(["a83428", "23507a", "34383a"][k])); s.xf = Transform3D.IDENTITY
		for j in 4: s.box("i.label", c + Vector3(23.4, 13.2, -18 + j * 12.0), Vector3(.5, .4, 1.2), Shape.tint("ffd8a0", 1.0, 1.0))
	for q: Array in [[Vector3(-1252, 0, -112), .5, "23507a", "3a78a8"], [Vector3(-1262, 0, 78), 2.2, "a83428", "c8a030"], [Vector3(-1250, 0, 152), -.9, "2a5a48", "e0a030"], [Vector3(-1268, 0, 340), .2, "a83428", "c8a030"], [Vector3(-1258, 0, 420), 1.4, "5a3a6a", "d87a3a"]]: jet(_sh(out, 800.0), q[0], q[1], q[2], q[3])
	var t := Vector3(-1306, 0, 214); var tower := _sh(out, 1100.0); tower.rod("concrete", t, t + Vector3(0, 32, 0), 3.4, 2.8, 12, Shape.tint("c8c0ac")); tower.rod("window", t + Vector3(0, 32, 0), t + Vector3(0, 36, 0), 4.6, 5.6, 8, Shape.tint("8ab0a8")); tower.rod("concrete", t + Vector3(0, 36, 0), t + Vector3(0, 37, 0), 5.9, 5.9, 8, Shape.tint("c8c0ac")); tower.box("i.label", t + Vector3(0, 38.2, 0), Vector3(.8, .8, .8), Shape.tint("60ff90", 1.0, 1.0)); tower.rod("metal", t + Vector3(1.5, 37, 0), t + Vector3(1.5, 43, 0), .08, .05, 5, con)
	var hall := Vector3(-1300, 0, 410); var s := _sh(out, 1000.0); s.box("concrete", hall + Vector3(0, 6, 0), Vector3(34, 12, 190), Shape.tint("c8c0ac"), "xXYzZ", false, .8); s.box("i.label", hall + Vector3(17.06, 5.4, 0), Vector3(.1, 3.0, 180), Shape.tint("ffe0a8", .7, .5), "X"); s.xf = Transform3D(Basis(Vector3.UP, PI * .5), hall + Vector3(17.2, 0, 0)); StrokeFont.draw(s, "i.label", "MIAMI INTERNATIONAL", Vector3(0, 9.6, 0), 3.0, .28, Shape.tint("2a4a6a"))
	for z_: float in [-60.0, 60.0, 160.0, 380.0, 490.0]: board(out, Vector3(-1170.9, 0, z_), PI * .5, ["AIR OPERATIONS AREA", "DADE COUNTY AVIATION", "NO ENTRY - NO STOPPING"], 3.0, "e8e4d8", "8a2a20", 1.2)
	var far := _sh(out, 1200.0); for k in 40: var p := Vector3(r.randf_range(-1690, -1480), 0, r.randf_range(-600, 800)); var h := r.randf_range(4, 14); far.box("plaster", p + Vector3(0, h * .5, 0), Vector3(r.randf_range(14, 34), h, r.randf_range(14, 40)), Shape.tint(["c8c0ac", "b8bcb8", "a8a094", "d8d0c0"][k % 4], .9), "xXYzZ", false, .8)
