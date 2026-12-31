class_name CarArt
## Boxy 1970s-80s cars, all invented. Nose points to -Z, origin on the road under the centre.

const PAINT := ["c9c4b4", "24262b", "8a2a26", "34588a", "3f6a4a", "a08a5a", "d8a83c", "7f8488"]
const TYPES := {"sedan": {"len": 5.2, "w": 1.86, "hood": 1.45, "trunk": 1.15, "roof": 1.42, "belt": .92}, "taxi": {"len": 5.2, "w": 1.86, "hood": 1.45, "trunk": 1.15, "roof": 1.42, "belt": .92}, "police": {"len": 5.3, "w": 1.9, "hood": 1.5, "trunk": 1.2, "roof": 1.42, "belt": .92},
	"wagon": {"len": 5.3, "w": 1.88, "hood": 1.5, "trunk": .12, "roof": 1.46, "belt": .94}, "coupe": {"len": 4.7, "w": 1.8, "hood": 1.55, "trunk": .85, "roof": 1.28, "belt": .86}, "compact": {"len": 4.0, "w": 1.62, "hood": 1.05, "trunk": .15, "roof": 1.38, "belt": .90},
	"pickup": {"len": 5.2, "w": 1.92, "hood": 1.45, "trunk": 2.1, "roof": 1.72, "belt": 1.06}, "van": {"len": 5.0, "w": 1.95, "hood": .55, "trunk": .06, "roof": 2.05, "belt": 1.12}, "ambulance": {"len": 5.6, "w": 2.05, "hood": .9, "trunk": .05, "roof": 2.4, "belt": 1.15}}
static var _cache := {}

static func meshes(type: String, color: int) -> Dictionary:
	var key := "%s%d" % [type, color]
	if not _cache.has(key): _cache[key] = _make(type, color)
	return _cache[key]

static func _make(type: String, color: int) -> Dictionary:
	var t: Dictionary = TYPES[type]; var s := Shape.new()
	var body := Shape.tint({"taxi": "e0b030", "police": "e4e2da" if color == 0 else "20304e", "ambulance": "e8e6e0"}.get(type, PAINT[color]), .9)
	var ws := Shape.new(); var dark := Shape.tint("17181a"); var chrome := Shape.tint("c4c8c8"); var trim := Shape.tint("3a2a22")
	var L: float = t.len * .5; var w: float = t.w * .5; var b: float = t.belt; var nose := -L; var tail := L
	var z_hood: float = nose + t.hood; var z_trunk: float = tail - t.trunk
	# Lower body as a run of cross-sections: z, half width, sill, belt height.
	var st := [[nose, w * .93, .42, b - .17], [nose + .12, w * .98, .34, b - .11], [z_hood, w, .28, b], [z_trunk, w, .28, b], [tail - .1, w * .97, .34, b - .04], [tail, w * .92, .42, b - .12]]
	if type == "pickup": st[3][0] = z_trunk
	for i in st.size() - 1:
		var p: Array = st[i]; var q: Array = st[i + 1]
		for e: float in [-1.0, 1.0]:
			var mid0: float = lerpf(p[2], p[3], .55); var mid1: float = lerpf(q[2], q[3], .55)
			var a := Vector3(e * p[1] * .96, p[2], p[0]); var c := Vector3(e * q[1] * .96, q[2], q[0]); var a1 := Vector3(e * p[1] * 1.0, mid0, p[0]); var c1 := Vector3(e * q[1], mid1, q[0]); var a2 := Vector3(e * p[1] * .95, p[3], p[0]); var c2 := Vector3(e * q[1] * .95, q[3], q[0])
			if e > 0: s.quad("paint", c, a, a1, c1, body); s.quad("paint", c1, a1, a2, c2, body)
			else: s.quad("paint", a, c, c1, a1, body); s.quad("paint", a1, c1, c2, a2, body)
		if i != 2 and not (type == "pickup" and i >= 3): s.quad("paint", Vector3(-q[1] * .95, q[3], q[0]), Vector3(q[1] * .95, q[3], q[0]), Vector3(p[1] * .95, p[3], p[0]), Vector3(-p[1] * .95, p[3], p[0]), body)
		s.quad("trimmat", Vector3(p[1], p[2], p[0]), Vector3(q[1], q[2], q[0]), Vector3(-q[1], q[2], q[0]), Vector3(-p[1], p[2], p[0]), dark)
	s.quad("paint", Vector3(w * .93, .42, nose), Vector3(-w * .93, .42, nose), Vector3(-w * .88, b - .17, nose), Vector3(w * .88, b - .17, nose), body); s.quad("paint", Vector3(-w * .92, .42, tail), Vector3(w * .92, .42, tail), Vector3(w * .88, b - .12, tail), Vector3(-w * .88, b - .12, tail), body)
	if type == "pickup":
		s.box("trimmat", Vector3(0, .62, (z_trunk + tail) * .5), Vector3(w * 1.84, .04, t.trunk - .1), Shape.tint("4a4a48"), "Y")
		s.quad("paint", Vector3(-w * .9, .6, tail - .06), Vector3(-w * .9, .6, z_trunk), Vector3(-w * .9, b, z_trunk), Vector3(-w * .9, b, tail - .06), body); s.quad("paint", Vector3(w * .9, .6, z_trunk), Vector3(w * .9, .6, tail - .06), Vector3(w * .9, b, tail - .06), Vector3(w * .9, b, z_trunk), body); s.quad("paint", Vector3(w * .9, .6, tail - .06), Vector3(-w * .9, .6, tail - .06), Vector3(-w * .9, b, tail - .06), Vector3(w * .9, b, tail - .06), body)
	# Cabin.
	var rake: float = .62 if t.roof < 1.6 else .42; var back: float = .5 if t.trunk > .5 and type != "pickup" else .14
	var f0 := z_hood - .05; var f1: float = f0 + rake; var r0 := z_trunk + (.02 if type != "pickup" else 0.0); var r1 := r0 - back
	var rw := w * .74; var bw := w * .93; var h: float = t.roof
	var A := Vector3(-bw, b, f0); var B := Vector3(bw, b, f0); var C := Vector3(rw, h, f1); var D := Vector3(-rw, h, f1); var E := Vector3(-bw, b, r0); var F := Vector3(bw, b, r0); var G := Vector3(rw, h, r1); var H := Vector3(-rw, h, r1)
	s.quad("carglass", B, A, D, C, Color.WHITE); s.quad("carglass", E, F, G, H, Color.WHITE)
	var solid_side := type in ["van", "ambulance"]
	if solid_side:
		var k := .34
		for e: float in [-1.0, 1.0]:
			var a := A if e < 0 else B; var d := D if e < 0 else C; var ee := E if e < 0 else F; var hh := H if e < 0 else G
			var p := a.lerp(ee, k); var q := d.lerp(hh, k)
			if e < 0: s.quad("carglass", a, p, q, d, Color.WHITE); s.quad("paint", p, ee, hh, q, body)
			else: s.quad("carglass", p, a, d, q, Color.WHITE); s.quad("paint", ee, p, q, hh, body)
	else: s.quad("carglass", A, E, H, D, Color.WHITE); s.quad("carglass", F, B, C, G, Color.WHITE)
	s.box("paint", Vector3(0, h + .015, (f1 + r1) * .5), Vector3(rw * 2.04, .05, r1 - f1 + .06), body, "xXYzZ")
	s.box("trimmat", Vector3(0, h - .02, (f1 + r1) * .5), Vector3(rw * 1.96, .02, r1 - f1), Shape.tint("b8ab92", .5), "y")
	for pair: Array in [[A, D], [B, C], [E, H], [F, G]]: s.rod("paint", pair[0], pair[1], .035, .03, 5, body, false)
	for e: float in [-1.0, 1.0]:
		var m := (f0 + r0) * .5 + .05
		s.rod("paint", Vector3(e * bw, b, m), Vector3(e * rw, h, m), .035, .035, 5, body, false)
		s.box("trimmat", Vector3(e * (w + .005), b * .62, 0), Vector3(.02, .06, t.len * .8), Shape.tint("5a5a58") if type != "wagon" else trim, "xXyY")
		if type == "wagon": s.box("trimmat", Vector3(e * (w + .003), b * .8, .3), Vector3(.012, .24, t.len * .66), Shape.tint("6a4a2c"), "xX")
		s.box("trimmat", Vector3(e * (w + .07), b + .05, f0 + .30), Vector3(.13, .09, .07), Shape.tint("2a2a2c"), "xXyYzZ")
		for z: float in [nose + .85, tail - .95]:
			s.rod("trimmat", Vector3(e * (w - .02), .33, z), Vector3(e * (w + .008), .33, z), .39, .39, 14, Shape.tint("08080a"))
			_wheel(ws, Vector3(e * w, .32, z), e)
			s.box("trimmat", Vector3(e * (w + .008), .8 * b, m), Vector3(.012, .03, .16), chrome, "xX")
	# Bumpers, grille, lights, plates.
	for e: float in [-1.0, 1.0]: s.box("trimmat", Vector3(0, .46, e * (L + .05)), Vector3(t.w * .98, .15, .14), chrome, "xXyYzZ")
	s.box("trimmat", Vector3(0, b - .28, nose - .012), Vector3(t.w * .5, .16, .03), dark, "xXyYz"); for k in 5: s.box("trimmat", Vector3(0, b - .34 + k * .03, nose - .03), Vector3(t.w * .5, .006, .01), chrome, "zY")
	s.box("trimmat", Vector3(0, .62, L + .015), Vector3(.32, .16, .02), Shape.tint("d8d0b4"), "Z"); StrokeFont.draw(s, "trimmat", ["KVT 318", "BRN 604", "HMZ 227", "PLK 951"][color % 4], Vector3(0, .62, L + .03), .09, .006, Shape.tint("2a5a3a"))
	for e: float in [-1.0, 1.0]:
		s.box("headlamp", Vector3(e * w * .72, b - .28, nose - .01), Vector3(.32, .15, .04), Shape.tint("fff0d0"), "xXyYz"); s.box("headlamp", Vector3(e * w * .70, b - .27, L + .005), Vector3(.38, .14, .03), Shape.tint("700c06"), "xXyYZ")
	# Inside: seats, dash, wheel.
	var seat := Shape.tint(["6a3a2c", "4a4a52", "7a6a50"][color % 3]); var z0 := f0 + .95
	for e: float in [-.4, .4]: s.box("trimmat", Vector3(e, .52, z0 + .12), Vector3(.6, .2, .55), seat, "xXYzZ"); s.box("trimmat", Vector3(e, .85, z0 + .42), Vector3(.58, .62, .16), seat, "xXYzZ")
	if t.trunk > .5 and type != "pickup" or type in ["wagon", "compact"]: s.box("trimmat", Vector3(0, .52, z0 + 1.15), Vector3(1.4, .2, .5), seat, "xXYz"); s.box("trimmat", Vector3(0, .82, z0 + 1.42), Vector3(1.4, .56, .16), seat, "xXYz")
	s.box("trimmat", Vector3(0, b - .10, f0 + .30), Vector3(bw * 1.92, .24, .42), Shape.tint("2a2624"), "xXyYzZ"); _dash(s, Vector3(0, b - .06, f0 + .512))
	s.box("trimmat", Vector3(0, .42, z0 + .4), Vector3(bw * 1.9, .03, 2.0), Shape.tint("241f1c"), "Y")
	if type == "taxi": s.box("trimmat", Vector3(0, h + .13, (f1 + r1) * .5), Vector3(.62, .18, .2), Shape.tint("fff0b0", 1.0, .6)); StrokeFont.draw(s, "trimmat", "TAXI", Vector3(0, h + .13, (f1 + r1) * .5 + .11), .12, .009, dark)
	if type == "police":
		for e: float in [-1.0, 1.0]: s.box("trimmat", Vector3(e * (w + .012), b * .66, 0), Vector3(.012, .16 if color == 0 else .42, t.len * (.7 if color == 0 else .34)), Shape.tint("2a4a8a" if color == 0 else "dcdcd4"), "xX")
		for e: float in [-1.0, 1.0]:
			var was := s.xf; s.xf = was * Transform3D(Basis(Vector3.UP, PI * .5 * e), Vector3(e * (w + .022), b * .66 - .04, .15)); StrokeFont.draw(s, "trimmat", "BEACH POLICE" if color == 0 else "CITY POLICE", Vector3.ZERO, .085, .007, Shape.tint("f0ece0" if color == 0 else "20304e")); s.xf = was
		s.box("trimmat", Vector3(0, h + .07, (f1 + r1) * .5), Vector3(1.1, .05, .24), chrome)
	if type == "ambulance": for e: float in [-1.0, 1.0]: s.box("trimmat", Vector3(e * (w * .93 + .0), 1.5, .6), Vector3(.03, .16, 3.2), Shape.tint("c8501c"), "xX")
	var brake := Shape.new()
	for e: float in [-1.0, 1.0]: brake.box("neon", Vector3(e * w * .70, b - .27, L + .025), Vector3(.36, .12, .02), Shape.tint("ff2010"), "Z")
	var blink := [Shape.new(), Shape.new()]
	for k in 2:
		var e := -1.0 if k == 0 else 1.0
		blink[k].box("neon", Vector3(e * w * .955, b - .28, nose + .03), Vector3(.05, .13, .10), Shape.tint("ff8a10"), "xXyYz"); blink[k].box("neon", Vector3(e * w * .935, b - .27, L - .02), Vector3(.06, .12, .09), Shape.tint("ff8a10"), "xXyYZ")
	return {"wheels": ws.mesh(), "blink": [blink[0].mesh(), blink[1].mesh()], "body": s.mesh(), "brake": brake.mesh(), "len": t.len, "w": t.w, "dash": Vector3(0, b - .06, f0 + .522), "eye": Vector3(-.4, b + .27, z0 + .20), "wheel": Vector3(-.4, b - .06, f0 + .62), "roof": h, "size": Vector3(t.w, h, t.len)}

static func _wheel(s: Shape, hub: Vector3, e: float) -> void:
	var from := s.part("wheel").v.size(); var chrome := Shape.tint("b4b8b8"); var x := Vector3(e, 0, 0)
	s.rod("wheel", hub - x * .20, hub + x * .012, .32, .32, 16, Shape.tint("101012")); s.rod("wheel", hub + x * .012, hub + x * .022, .30, .285, 16, Shape.tint("1a1a1c")); s.rod("wheel", hub, hub + x * .030, .20, .19, 14, chrome); s.rod("wheel", hub + x * .03, hub + x * .046, .06, .045, 8, Shape.tint("8a8e90"))
	var old := s.xf
	for k in 6: s.xf = Transform3D(Basis(Vector3.RIGHT, TAU * k / 6.0), hub); s.box("wheel", Vector3(e * .031, .125, 0), Vector3(.004, .075, .045), Shape.tint("2a2c2e"), "xX")
	s.xf = old; var p := s.part("wheel")
	for i in range(from, p.v.size()): p.uv[i] = Vector2(hub.x, 0); p.uv2[i] = Vector2(hub.z, hub.y)

static func _dash(s: Shape, c: Vector3) -> void:
	var black := Shape.tint("0c0d0e"); var glow := Shape.tint("a8d8a0", .8, .42); var amber := Shape.tint("ff9a40", .9, .55)
	s.box("trimmat", c + Vector3(-.4, 0, 0), Vector3(.50, .15, .008), black, "Z")
	for g: Array in [[-.50, .058, 9, 2.2], [-.30, .058, 7, 3.6]]:
		var m := c + Vector3(g[0], 0, .008)
		for k in int(g[2]): var a := lerpf(PI * 1.2, -PI * .2, k / float(g[2] - 1)); s.rod("trimmat", m + Vector3(cos(a), sin(a), 0) * g[1] * .78, m + Vector3(cos(a), sin(a), 0) * g[1], .0022, .0022, 4, glow, false)
	StrokeFont.draw(s, "trimmat", "MPH", c + Vector3(-.50, -.032, .008), .014, .0014, glow); StrokeFont.draw(s, "trimmat", "FUEL", c + Vector3(-.30, -.032, .008), .013, .0014, glow)
	s.box("trimmat", c + Vector3(.02, -.04, 0), Vector3(.20, .055, .008), black, "Z"); s.box("trimmat", c + Vector3(.02, -.03, .005), Vector3(.15, .014, .004), Shape.tint("ffb060", .6, .35), "Z"); s.box("trimmat", c + Vector3(.045, -.03, .009), Vector3(.004, .018, .002), Shape.tint("e02010", 1.0, .7), "Z")
	for e: float in [-.08, .12]: s.rod("trimmat", c + Vector3(e, -.052, 0), c + Vector3(e, -.052, .016), .009, .009, 8, Shape.tint("6a6a68"))
	for e: float in [-.18, .26, .52]: for k in 3: s.box("trimmat", c + Vector3(e, .02 + k * .016, .002), Vector3(.10, .005, .006), Shape.tint("4a453e"), "Zy")
	s.box("trimmat", c + Vector3(.50, -.06, 0), Vector3(.40, .10, .012), Shape.tint("3a3430"), "ZYy"); s.box("trimmat", c + Vector3(.50, -.03, .01), Vector3(.05, .012, .012), Shape.tint("8a8478"), "ZYy")

## Somebody at the wheel, for cars that are only ever seen from outside.
static func driver(type: String, k: int) -> ArrayMesh:
	var key := "driver%s%d" % [type, k % 6]
	if not _cache.has(key):
		var m := meshes(type, 0); var e: Vector3 = m.eye; var s := Shape.new()
		var skin := Shape.tint(["c99a78", "7a4c32", "b98058", "5a3522", "d8ab8c", "96603e"][k % 6]); var top := Shape.tint(["6a7a8a", "8a4a3a", "d0c8b0", "3a5a4a", "40405a", "b8904a"][k % 6]) if type != "police" else Shape.tint("c9c2a8"); var hair := Shape.tint(["1c1410", "0e0a08", "4a3020", "8a8478", "2a1a10", "120c0a"][k % 6])
		s.rod("trimmat", e + Vector3(0, -.62, .03), e + Vector3(0, -.24, .03), .17, .19, 8, top); s.rod("trimmat", e + Vector3(-.17, -.27, .03), e + Vector3(.17, -.27, .03), .075, .075, 6, top); s.rod("trimmat", e + Vector3(0, -.24, .03), e + Vector3(0, -.10, .02), .055, .055, 6, skin)
		s.rod("trimmat", e + Vector3(0, -.12, -.01), e + Vector3(0, .06, .0), .070, .088, 8, skin); s.rod("trimmat", e + Vector3(0, .0, .025), e + Vector3(0, .115, .02), .097, .072, 8, hair)
		for q: float in [-1.0, 1.0]: s.rod("trimmat", e + Vector3(q * .2, -.29, .02), e + Vector3(q * .19, -.40, -.24), .05, .04, 6, top, false); s.rod("trimmat", e + Vector3(q * .19, -.40, -.24), e + Vector3(q * .13, -.30, -.42), .036, .032, 6, skin, false)
		_cache[key] = s.mesh()
	return _cache[key]

static func needle() -> ArrayMesh:
	var s := Shape.new(); s.rod("trimmat", Vector3.ZERO, Vector3(.042, 0, 0), .0026, .0012, 4, Shape.tint("ff9a40", .9, .7), false)
	return s.mesh()

static func steering() -> ArrayMesh:
	var s := Shape.new(); var pts := []; var c := Shape.tint("121113")
	for k in 29: var a := TAU * k / 28.0; pts.append(Vector3(cos(a) * .19, sin(a) * .19, 0))
	s.tube("trimmat", pts, .014, c, 6)
	for a: float in [0.0, PI, PI * 1.5]: s.rod("trimmat", Vector3.ZERO, Vector3(cos(a), sin(a), 0) * .19, .018, .012, 6, c)
	s.rod("trimmat", Vector3(0, 0, -.02), Vector3(0, 0, .02), .05, .038, 14, c)
	return s.mesh()
