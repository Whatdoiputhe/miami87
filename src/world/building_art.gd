class_name BuildingArt
## Turns a building record and its floor plan into a facade, a furnished interior and lights.
## Local frame: x runs along the front, y up, +z toward the street, so plan depth v is -z.

const H := 3.4      ## ground floor height
const UP := 3.1     ## upper floor height

static func frame(b: Dictionary) -> Transform3D:
	var out := Vector3(b.face, 0, 0)
	var u := Vector3(0, 0, -b.face)
	return Transform3D(Basis(u, Vector3.UP, out), Vector3(b.front, 0, b.zb if b.face > 0 else b.za))

## The same frame, starting at the room's own side wall.
static func room_frame(b: Dictionary) -> Transform3D:
	return frame(b) * Transform3D(Basis.IDENTITY, Vector3(b.off, 0, 0))

static func rng(b: Dictionary, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = b.id * 977 + salt + 3
	return r

static func facade(b: Dictionary) -> Shape:
	var s := Shape.new(); s.xf = frame(b)
	var r := rng(b)
	var w: float = b.width; var d: float = b.depth
	var wall := Shape.tint(b.tint, .95)
	var trim := Shape.tint(Color(b.tint).lerp(Color.WHITE, .55), 1.0)
	var accent := Shape.tint(Color(b.neon).lerp(Color("d8cfc0"), .55), .8)
	var neon := Shape.tint(b.neon, 1.0)
	var top: float = H + (b.floors - 1) * UP + .9
	var deco: bool = b.kind in ["hotel", "apts", "cafe", "club"]
	var m := "plaster" if r.randf() < .78 or deco else "brick"
	var door: float = b.plan.door + b.off
	var r0: float = b.off; var r1: float = b.off + b.room
	var glass: bool = b.plan.glass
	# Side, back and roof.
	s.box(m, Vector3(.1, top * .5, -d * .5), Vector3(.2, top, d), wall, "xXY", true, .72)
	s.box(m, Vector3(w - .1, top * .5, -d * .5), Vector3(.2, top, d), wall, "xXY", true, .72)
	s.box(m, Vector3(w * .5, top * .5, -d + .1), Vector3(w, top, .2), wall, "zZY", true, .72)
	s.box("concrete", Vector3(w * .5, top - .65, -d * .5), Vector3(w, .2, d), Shape.tint("8d8981"), "Y")
	for k in 2 + r.randi() % 2:
		s.box("metal", Vector3(r.randf_range(3, w - 3), top - .1, r.randf_range(-d + 3, -5)), Vector3(1.4, 1.0, 1.1), Shape.tint("8f938f"), "xXYzZ")
	if b.floors > 2 and r.randf() < .5:
		s.box(m, Vector3(w * .7, top + .9, -d * .6), Vector3(3.2, 2.9, 3.4), wall, "xXYzZ")
	# Upper floors.
	var face_h := top - H
	s.box(m, Vector3(w * .5, H + face_h * .5, -.1), Vector3(w, face_h, .2), wall, "Z")
	s.solid(Vector3(w * .5, H + face_h * .5, -.1), Vector3(w, face_h, .2))
	var bays := int((w - 1.6) / 2.9)
	var step := (w - 1.6) / bays
	var mid := bays / 2
	for f in b.floors - 1:
		var y: float = H + f * UP + .75
		for i in bays:
			var x := .8 + step * (i + .5)
			var ww := 1.25 if not (deco and i == mid) else 1.7
			var hh := 1.45
			var lit := r.randf()
			s.box("window", Vector3(x, y + hh * .5, .0), Vector3(ww, hh, .02), Color.WHITE, "")
			s.quad("window", Vector3(x - ww * .5, y, .012), Vector3(x + ww * .5, y, .012), Vector3(x + ww * .5, y + hh, .012), Vector3(x - ww * .5, y + hh, .012), trim, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(lit, 0))
			s.box("plaster", Vector3(x, y - .05, .07), Vector3(ww + .2, .1, .2), trim, "xXyYZ")
			if deco: s.box("plaster", Vector3(x, y + hh + .16, .25), Vector3(ww + .7, .11, .52), trim, "xXyYZ")
			elif r.randf() < .35: s.box("metal", Vector3(x, y + .22, .22), Vector3(.62, .42, .45), Shape.tint("a8a69a"), "xXyYZ")
			if deco and r.randf() < .18: s.box("metal", Vector3(x + ww * .2, y + .2, .2), Vector3(.6, .4, .42), Shape.tint("b0ada2"), "xXyYZ")
		if deco: s.box("plaster", Vector3(w * .5, y - .55, .04), Vector3(w, .16, .1), accent, "xXyYZ")
	# Parapet and centrepiece.
	s.box("plaster", Vector3(w * .5, top + .06, -.05), Vector3(w + .1, .14, .5), trim, "xXyYZz")
	if deco and b.floors > 1:
		for k in 3:
			var ww: float = [5.4, 3.6, 1.8][k]
			s.box(m, Vector3(w * .5, top + .35 + k * .5, -.05), Vector3(ww, .62, .5), wall, "xXYZz")
		for k in 3: s.box("plaster", Vector3(w * .5 - .8 + k * .8, H + face_h * .5 + .8, .09), Vector3(.18, face_h + .2, .2), trim, "xXYyZ")
		if b.kind == "hotel":
			for side: float in [-1.0, 1.0]:
				var e := .28
				s.tube("neon", [Vector3(w * .5 + side * 2.9, H + .3, e), Vector3(w * .5 + side * 2.9, top + .2, e), Vector3(w * .5 + side * 1.9, top + .7, e), Vector3(w * .5 + side * 1.9, top + 1.2, e), Vector3(w * .5 + side * 1.0, top + 1.2, e), Vector3(w * .5 + side * 1.0, top + 1.72, e), Vector3(w * .5, top + 1.72, e)], .032, neon)
	# Ground floor front.
	var gap := .62
	var front := func(x0: float, x1: float) -> void:
		if x1 - x0 < .05: return
		var c := (x0 + x1) * .5; var len := x1 - x0
		s.solid(Vector3(c, H * .5, -.1), Vector3(len, H, .2))
		if glass:
			s.box("tile" if not deco else "terrazzo", Vector3(c, .25, -.08), Vector3(len, .5, .24), accent, "ZzY")
			s.box(m, Vector3(c, H - .3, -.1), Vector3(len, .6, .2), wall, "Zzy")
			s.quad("glass", Vector3(x0, .5, -.06), Vector3(x1, .5, -.06), Vector3(x1, H - .6, -.06), Vector3(x0, H - .6, -.06), Color.WHITE)
			var n := maxi(1, int(len / 1.9))
			for k in n + 1: s.box("metal", Vector3(lerpf(x0, x1, float(k) / n), 1.62, -.06), Vector3(.07, 2.3, .09), Shape.tint("b9b6ac"), "xXZz")
			s.box("metal", Vector3(c, .53, -.06), Vector3(len, .06, .1), Shape.tint("b9b6ac"), "yYZz")
		else:
			s.box(m, Vector3(c, H * .5, -.1), Vector3(len, H, .2), wall, "Zz", false, .72)
			var n := int(len / 3.2)
			for k in n:
				var x := x0 + len * (k + .5) / n
				if b.kind in ["bar", "club"]:
					s.box("plaster", Vector3(x, 1.75, .01), Vector3(1.5, .9, .08), trim, "xXyYZ")
					s.box("metal", Vector3(x, 1.75, .03), Vector3(1.34, .74, .06), Shape.tint("0c0b10"), "Z")
				else:
					s.quad("window", Vector3(x - .65, 1.0, .02), Vector3(x + .65, 1.0, .02), Vector3(x + .65, 2.45, .02), Vector3(x - .65, 2.45, .02), trim, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf(), 0))
					s.box("plaster", Vector3(x, .95, .08), Vector3(1.5, .1, .2), trim, "xXyYZ")
	front.call(maxf(.2, r0), door - gap); front.call(door + gap, minf(w - .2, r1))
	for side: Vector2 in [Vector2(.2, r0), Vector2(r1, w - .2)]:  # the unit next door, closed for good
		var len := side.y - side.x
		if len < .3: continue
		var c := (side.x + side.y) * .5
		s.box(m, Vector3(c, H * .5, -.1), Vector3(len, H, .2), wall, "Zz", true, .72)
		var n := int(len / 3.4)
		for k in n:
			var x := side.x + len * (k + .5) / n
			if (b.id + k) % 3 == 0:
				s.quad("window", Vector3(x - .9, .9, .02), Vector3(x + .9, .9, .02), Vector3(x + .9, 2.5, .02), Vector3(x - .9, 2.5, .02), trim, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf_range(.6, 1.5), 0))
			else: s.box("siding", Vector3(x, 1.3, .03), Vector3(2.5, 2.6, .08), Shape.tint(["8b8f8c", "7a8088", "94866e"][k % 3], .9), "xXYZ")
			s.box("metal", Vector3(x, 2.68, .08), Vector3(2.6, .2, .16), Shape.tint("6f716c"), "xXyYZ")
	s.box(m, Vector3(door, 2.86, -.1), Vector3(gap * 2, 1.08, .2), wall, "Zzy"); s.solid(Vector3(door, 2.86, -.1), Vector3(gap * 2, 1.08, .2))
	for side: float in [-1.0, 1.0]: s.box("metal", Vector3(door + side * (gap + .02), 1.16, -.08), Vector3(.08, 2.32, .26), Shape.tint("8c8a84"), "xXZz")
	# Canopy, awning or porch.
	if b.kind in ["hotel", "apts"]:
		s.box("plaster", Vector3(door, 2.72, .9), Vector3(4.4, .16, 1.9), trim, "xXyYZ")
		s.box("plaster", Vector3(door, 2.72, 1.86), Vector3(4.44, .07, .02), accent, "Z")
		for side: float in [-1.0, 1.0]: s.rod("metal", Vector3(door + side * 1.95, 0, 1.6), Vector3(door + side * 1.95, 2.66, 1.6), .05, .05, 8, trim); s.solid(Vector3(door + side * 1.95, 1.3, 1.6), Vector3(.12, 2.6, .12))
	elif b.kind != "office" and b.kind != "police":
		var a := Shape.tint(Color(b.neon).darkened(.35), .7); var c := Shape.tint("d9d2c2", .85)
		var aw := r1 - r0 - .4; var n := int(aw / .5)
		for k in n:
			var x := r0 + .2 + aw * k / n; var x2 := r0 + .2 + aw * (k + 1) / n
			var col := a if k % 2 == 0 else c
			s.quad("fabric", Vector3(x, 2.45, 1.15), Vector3(x2, 2.45, 1.15), Vector3(x2, 2.95, .02), Vector3(x, 2.95, .02), col)
			s.quad("fabric", Vector3(x, 2.25, 1.15), Vector3(x2, 2.25, 1.15), Vector3(x2, 2.45, 1.15), Vector3(x, 2.45, 1.15), col)
			s.quad("fabric", Vector3(x2, 2.44, 1.15), Vector3(x, 2.44, 1.15), Vector3(x, 2.94, .02), Vector3(x2, 2.94, .02), Color(col.r * .5, col.g * .5, col.b * .5, 1))
	sign_(s, b, w, top, r)
	# House number beside the door.
	StrokeFont.draw(s, "i.label", b.address.get_slice(" ", 0), Vector3(door + 1.15, 2.05, .08), .2, .013, Shape.tint("2a2622"))
	if b.setback > 0.0:
		s.box("concrete", Vector3(w * .5, .004, b.setback * .5), Vector3(w, .01, b.setback), Shape.tint("b7aea0"), "Y")
		for side: float in [-1.0, 1.0]:
			var x := w * .5 + side * (w * .25 + 1.3)
			var len := w * .5 - 3.2
			s.box("plaster", Vector3(x, .22, b.setback - .5), Vector3(len, .44, .8), trim, "xXYZz", true, .7)
			hedge(s, Vector3(x, .44, b.setback - .5), len - .15, .62, r)
	return s

static func hedge(s: Shape, at: Vector3, len: float, h: float, r: RandomNumberGenerator) -> void:
	var n := int(len * 30)
	for i in n:
		var c := at + Vector3(r.randf_range(-.5, .5) * len, r.randf_range(.05, h), r.randf_range(-.3, .3))
		var a := r.randf() * TAU; var l := r.randf_range(.14, .27)
		var d := Vector3(cos(a), r.randf_range(.2, .9), sin(a)) * l; var e := Vector3(-sin(a), .1, cos(a)) * l * .4
		var g := Shape.tint(["2f5a2c", "3f6b34", "24491f", "557a3c"][r.randi() % 4], r.randf_range(1.0, 1.9))
		s.quad("fabric", c - e, c + e, c + d + e * .4, c + d - e * .4, g); s.quad("fabric", c + e, c - e, c + d - e * .4, c + d + e * .4, g)

static func sign_(s: Shape, b: Dictionary, w: float, top: float, r: RandomNumberGenerator) -> void:
	var neon := Shape.tint(b.neon, 1.0)
	var dark := Shape.tint("1c1a20")
	var flick := Color(neon.r, neon.g, neon.b, r.randf_range(.05, .45)) if r.randf() < .16 else neon
	var t: String = b.name
	var mid: float = b.off + b.room * .5
	match b.kind:
		"hotel", "cafe", "club", "bar", "mart", "diner", "records", "pawn", "laundry":
			if b.kind == "hotel" and b.floors > 2:
				var word := t.trim_prefix("Hotel ").trim_prefix("The ").get_slice(" ", 0)
				var size := minf(.86, (top - H - .6) / (word.length() * 1.32))
				s.box("metal", Vector3(1.0, H + (top - H) * .5, .62), Vector3(.18 + size * .9, word.length() * size * 1.32 + .5, .3), dark, "xXyYZz")
				StrokeFont.draw(s, "neon", word, Vector3(1.0, H + (top - H) * .5 + .05, .82), size, size * .052, flick, true)
				StrokeFont.draw(s, "neon", "HOTEL", Vector3((b.plan.door + b.off), 3.12, 1.7), .42, .02, neon)
			else:
				var size := minf(.72, (b.room - 1.6) / StrokeFont.width(t, 1.0))
				var y := H + .42 if b.floors > 1 else top - .55
				var word_w := StrokeFont.width(t, size)
				s.box("metal", Vector3(mid, y, .1), Vector3(word_w + .8, size + .42, .2), dark, "xXyYZ")
				StrokeFont.draw(s, "neon", t, Vector3(mid, y, .27), size, size * .055, flick)
				var e := word_w * .5 + .3; var q := size * .5 + .12
				s.tube("neon", [Vector3(mid - e, y - q, .24), Vector3(mid + e, y - q, .24), Vector3(mid + e, y + q, .24), Vector3(mid - e, y + q, .24), Vector3(mid - e, y - q, .24)], .017, Shape.tint(Color(b.neon).lerp(Color.WHITE, .5), .8))
		_:
			var board := Shape.tint("e4dcc6", .9)
			var ink := Shape.tint(Color(b.neon).darkened(.55) if b.kind != "apts" else Color("3b342c"))
			var size := minf(.40, (b.room - 2.0) / StrokeFont.width(t, 1.0))
			if b.kind == "apts": StrokeFont.draw(s, "i.label", t, Vector3((b.plan.door + b.off), 3.02, 1.8), minf(.30, 4.2 / StrokeFont.width(t, 1.0)), .017, ink)
			else:
				s.box("label", Vector3(mid, H - .28, .09), Vector3(StrokeFont.width(t, size) + .7, size + .28, .1), board, "xXyYZ")
				StrokeFont.draw(s, "i.label", t, Vector3(mid, H - .28, .15), size, size * .06, ink)
	if b.kind in ["bar", "mart", "diner", "laundry", "pharmacy", "pawn"]:
		var word: String = {"bar": "COLD BEER", "mart": "OPEN 24 HRS", "diner": "EAT", "laundry": "WASH", "pharmacy": "RX", "pawn": "LOANS"}[b.kind]
		StrokeFont.draw(s, "neon", word, Vector3((b.plan.door + b.off) + minf(3.6, b.room * .25), 1.95, -.02 if b.plan.glass else .1), .24, .012, Shape.tint(["ff4f5e", "5ad0ff", "ffb03f"][b.id % 3]))

## --- inside ---
static func interior(b: Dictionary) -> Dictionary:
	var s := Shape.new(); s.xf = room_frame(b)
	var r := rng(b, 5)
	var w: float = b.room; var d := Plans.DEPTH; var p: Dictionary = b.plan
	var lights := []
	var wall_c: Color = Shape.tint({"mart": "cfcab4", "diner": "d8b9a0", "cafe": "c9a884", "bar": "4a2f33", "club": "2a2038", "hotel": "d9b8a0", "apts": "c2b48c", "laundry": "b9c9c4", "barber": "c8cdbb", "thrift": "b8a588", "pawn": "8f8266", "hardware": "b0a88c", "pharmacy": "ccd3c6", "records": "85607a", "police": "a9ae9e", "clinic": "b9ccc6", "office": "bdb5a0"}[b.kind])
	var floor_mat: String = {"check": "i.tile"}.get(p.floor, "i." + p.floor)
	var floor_c: Color = Shape.tint({"mart": "b6ae98", "check": "c8c0b0", "wood": "7a5236", "carpet": "7c3a34", "terrazzo": "b8a48e", "concrete": "8e8a80", "tile": "aeb0a4"}.get(p.floor if b.kind != "mart" else "mart", "a8a294"))
	# Floor and ceiling in patches, so nearby lights stay accurate and corners sit darker.
	var nx := int(w / 3.0); var nv := 5
	for i in nx:
		for j in nv:
			var x0 := w * i / nx; var x1 := w * (i + 1) / nx; var z0 := -d * j / nv; var z1 := -d * (j + 1) / nv
			var e0 := .62 if i == 0 else 1.0; var e1 := .62 if i == nx - 1 else 1.0; var back := .62 if j == nv - 1 else 1.0
			var cc: Color = Shape.tint("c9c4b4" if b.kind not in ["bar", "club"] else "5a4a4e")
			for half: Array in [[x0, (x0 + x1) * .5, e0, 1.0], [(x0 + x1) * .5, x1, 1.0, e1]]:
				var k0: float = (half[2] + half[3]) * .5
				s.quad(floor_mat, Vector3(half[0], .01, z0), Vector3(half[1], .01, z0), Vector3(half[1], .01, z1), Vector3(half[0], .01, z1), _k(floor_c, k0), [], _k(floor_c, k0 * back))
				s.quad("i.ceiling", Vector3(half[0], H - .1, z1), Vector3(half[1], H - .1, z1), Vector3(half[1], H - .1, z0), Vector3(half[0], H - .1, z0), _k(cc, k0 * back), [], _k(cc, k0))
	if p.floor == "check":
		for i in int(w / .9):
			for j in int(d / .9):
				if (i + j) % 2 == 0: s.quad("i.tile", Vector3(i * .9, .014, -j * .9), Vector3(i * .9 + .9, .014, -j * .9), Vector3(i * .9 + .9, .014, -j * .9 - .9), Vector3(i * .9, .014, -j * .9 - .9), Shape.tint("5a1f22"))
	var wm := "i.siding" if b.kind in ["bar", "pawn"] else "i.tile" if b.kind in ["laundry", "clinic"] else "i.plaster"
	var wall := func(a: Vector2, z: Vector2, h0: float, h1: float) -> void:
		# A wall with thickness: two faces, skirting, darker at the bottom.
		var along := (z - a).normalized(); var len := a.distance_to(z); var c := (a + z) * .5
		var t := Vector2(-along.y, along.x)
		var size := Vector3(len if absf(along.x) > .5 else .12, h1 - h0, len if absf(along.y) > .5 else .12)
		s.box(wm, Vector3(c.x, (h0 + h1) * .5, -c.y), size, wall_c, "xXzZ" + ("y" if h0 > .1 else ""), true, .66 if h0 < .1 else 1.0)
		if h0 < .1: s.box("i.wood", Vector3(c.x, .06, -c.y), size * Vector3(1, 0, 1) + Vector3(.03, .12, .03), Shape.tint("5a4636"), "xXzZY")
	# Shell faces (the facade supplies the outside).
	var inset := .21
	s.quad(wm, Vector3(inset, 0, 0), Vector3(inset, 0, -d), Vector3(inset, H, -d), Vector3(inset, H, 0), _k(wall_c, .66), [], wall_c)
	s.quad(wm, Vector3(w - inset, 0, -d), Vector3(w - inset, 0, 0), Vector3(w - inset, H, 0), Vector3(w - inset, H, -d), _k(wall_c, .66), [], wall_c)
	s.quad(wm, Vector3(0, 0, -d + .05), Vector3(w, 0, -d + .05), Vector3(w, H, -d + .05), Vector3(0, H, -d + .05), _k(wall_c, .66), [], wall_c)
	s.solid(Vector3(w * .5, H * .5, -d), Vector3(w, H, .1))
	if not p.glass:
		for x: Vector2 in [Vector2(0, p.door - .62), Vector2(p.door + .62, w)]: s.quad(wm, Vector3(x.y, 0, -.21), Vector3(x.x, 0, -.21), Vector3(x.x, H, -.21), Vector3(x.y, H, -.21), _k(wall_c, .66), [], wall_c)
	for q: Dictionary in p.walls:
		var a: Vector2 = q.a; var z: Vector2 = q.b
		if q.gap < 0.0: wall.call(a, z, 0.0, H); continue
		var dir := (z - a).normalized()
		var base := a.x if absf(dir.x) > .5 else a.y
		var g0: Vector2 = a + dir * (q.gap - .5 - base); var g1: Vector2 = a + dir * (q.gap + .5 - base)
		if g0.distance_to(a) > .05: wall.call(a, g0, 0.0, H)
		if g1.distance_to(z) > .05: wall.call(g1, z, 0.0, H)
		wall.call(g0, g1, 2.15, H)
	for i: Dictionary in p.items: Furniture.put(s, b, i, r, lights)
	_ceiling(s, b, w, d, lights)
	_posters(s, b, w, r)
	return {"shape": s, "lights": lights}

static func _k(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)

static func _ceiling(s: Shape, b: Dictionary, w: float, d: float, lights: Array) -> void:
	var kind: String = b.plan.lit
	var glow := Shape.tint("eaf4e8", 1.0, .92)
	match kind:
		"fluoro":
			for i in 3:
				for j in 3:
					var x := w * (i + .5) / 3.0; var v := 2.2 + j * 3.9
					s.box("i.metal", Vector3(x, H - .13, -v), Vector3(1.9, .08, .34), Shape.tint("d8d8cf"), "xXyzZ")
					for k: float in [-.08, .08]: s.rod("i.label", Vector3(x - .88, H - .19, -v + k), Vector3(x + .88, H - .19, -v + k), .024, .024, 6, glow if not (i == 2 and j == 1) else Shape.tint("8a9088", 1.0, .5))
			for i in 2:
				for j in 2: lights.append({"p": Vector3(w * (.27 + .46 * i), H - .55, -3.2 - j * 5.2), "c": Color(.86, 1.0, .84), "e": 1.45, "r": 9.0, "k": "fluoro"})
			lights.append({"p": Vector3(w * .5, H - .6, -13.2), "c": Color(.9, 1, .85), "e": .7, "r": 5.0, "k": "back"})
		"neon":
			var tone := Color(b.neon)
			for i in 3:
				var x := w * (.24 + .28 * i)
				s.rod("i.metal", Vector3(x, H, -6), Vector3(x, 2.35, -6), .012, .012, 4, Shape.tint("222222"))
				s.rod("i.metal", Vector3(x, 2.5, -6), Vector3(x, 2.25, -6), .05, .22, 10, Shape.tint("3a2a1c"), false)
				s.rod("i.label", Vector3(x, 2.36, -6), Vector3(x, 2.26, -6), .06, .08, 8, Shape.tint("ffc070", 1.0, .9))
			s.tube("neon", [Vector3(.35, 2.6, -2.6), Vector3(.35, 2.6, -9.4)], .025, Shape.tint(tone))
			s.tube("neon", [Vector3(w - .3, 2.9, -1.0), Vector3(w - .3, 2.9, -11.0)], .025, Shape.tint("4fa8ff"))
			lights.append({"p": Vector3(1.6, 2.3, -5.6), "c": tone.lerp(Color(1, .6, .3), .4), "e": 2.6, "r": 10.0, "k": "neon"})
			lights.append({"p": Vector3(w * .55, 2.2, -5.6), "c": Color(1, .62, .32) if b.kind == "bar" else Color(.9, .25, 1), "e": 2.6, "r": 11.0, "k": "disco" if b.kind == "club" else "neon"})
			lights.append({"p": Vector3(w - 1.8, 2.5, -8.5), "c": Color(.3, .55, 1), "e": 2.2, "r": 10.0, "k": "neon"})
			lights.append({"p": Vector3(w * .5, H - .6, -13.2), "c": Color(1, .85, .6), "e": .6, "r": 5.0, "k": "back"})
		"hall":
			for i in 3:
				var v := 2.4 + i * 5.0
				s.rod("i.label", Vector3(w * .5, H - .1, -v), Vector3(w * .5, H - .2, -v), .16, .12, 10, Shape.tint("ffd9a0", 1.0, .85))
				lights.append({"p": Vector3(w * .5, H - .5, -v), "c": Color(1, .74, .42), "e": .95, "r": 4.6, "k": "hall"})
			for u: Dictionary in b.plan.units:
				var x: float = (u.u0 + u.u1) * .5; var v: float = (u.v0 + u.v1) * .5
				s.rod("i.label", Vector3(x, H - .1, -v), Vector3(x, H - .22, -v), .19, .14, 10, Shape.tint("ffd8a0", 1.0, .8))
				lights.append({"p": Vector3(x, H - .6, -v), "c": Color(1, .72, .42), "e": 1.15, "r": 5.6, "k": "unit"})
		_:
			for i in 3:
				for j in 2:
					var x := w * (i + .5) / 3.0; var v := 3.2 + j * 5.0
					s.rod("i.metal", Vector3(x, H, -v), Vector3(x, 2.75, -v), .012, .012, 4, Shape.tint("333028"))
					s.rod("i.fabric", Vector3(x, 2.86, -v), Vector3(x, 2.58, -v), .10, .24, 10, Shape.tint("e6a860", 1.0, .25), false)
					s.rod("i.label", Vector3(x, 2.70, -v), Vector3(x, 2.60, -v), .07, .07, 8, Shape.tint("ffd9a0", 1.0, .95))
			for i in 2: lights.append({"p": Vector3(w * (.28 + .44 * i), 2.35, -3.6), "c": Color(1, .73, .43), "e": 1.45, "r": 8.0, "k": "warm"}); lights.append({"p": Vector3(w * (.28 + .44 * i), 2.35, -8.8), "c": Color(1, .70, .40), "e": 1.2, "r": 7.0, "k": "warm"})
			lights.append({"p": Vector3(w * .5, H - .6, -13.2), "c": Color(1, .85, .6), "e": .6, "r": 5.0, "k": "back"})

static func _posters(s: Shape, b: Dictionary, w: float, r: RandomNumberGenerator) -> void:
	if b.kind == "apts": return
	var words := ["SALE", "NO CREDIT", "THANK YOU", "SUMMER 87", "EXIT", "SMILE", "SPECIAL", "BINGO FRI"]
	for i in 5:
		var side := i % 2
		var v := 1.6 + i * 1.9
		var x := .23 if side == 0 else w - .23
		var n := Vector3(1, 0, 0) if side == 0 else Vector3(-1, 0, 0)
		var old := s.xf
		s.xf = old * Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP, n), Vector3(x, r.randf_range(1.75, 2.2), -v))
		var c := Shape.tint(["c84a3a", "e0b040", "3a7a9a", "d9d0b8", "5a8a5a", "b85a8a"][r.randi() % 6], .85)
		s.quad("i.label", Vector3(-.32, -.42, 0), Vector3(.32, -.42, 0), Vector3(.32, .42, 0), Vector3(-.32, .42, 0), c)
		var t: String = words[r.randi() % words.size()]
		StrokeFont.draw(s, "i.label", t, Vector3(0, .22, .006), minf(.16, .54 / StrokeFont.width(t, 1.0)), .007, Shape.tint("1f1a18"))
		for k in 4: s.quad("i.label", Vector3(-.24, .02 - k * .09, .004), Vector3(r.randf_range(.05, .24), .02 - k * .09, .004), Vector3(.2, .045 - k * .09, .004), Vector3(-.24, .045 - k * .09, .004), Shape.tint("3a332c"))
		s.xf = old
