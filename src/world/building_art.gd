class_name BuildingArt
## Turns a building record and its floor plan into a facade, a furnished interior and lights.
## Local frame: x runs along the front, y up, +z toward the street, so plan depth v is -z.

const H := 3.4      ## ground floor height
const UP := 3.1     ## upper floor height

static func frame(b: Dictionary) -> Transform3D:
	return Transform3D(Basis(b.uu, Vector3.UP, b.out), b.corner)

## The same frame, starting at the room's own side wall.
static func room_frame(b: Dictionary) -> Transform3D:
	return frame(b) * Transform3D(Basis.IDENTITY, Vector3(b.off, 0, 0))

static func rng(b: Dictionary, salt := 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new(); r.seed = b.id * 977 + salt + 3
	return r

static func facade(b: Dictionary) -> Shape:
	if b.style != "": return HomeArt.facade(b)
	var s := Shape.new(); s.xf = frame(b)
	if b.kind == "church": _church(s, b); return s
	var r := rng(b)
	var w: float = b.width; var d: float = b.depth
	var wall := Shape.tint(b.tint, .95)
	var trim := Shape.tint(Color(b.tint).lerp(Color.WHITE, .55), 1.0)
	var accent := Shape.tint(Color(b.neon).lerp(Color("d8cfc0"), .55), .8)
	var neon := Shape.tint(b.neon, 1.0)
	var top: float = H + (b.floors - 1) * UP + .9
	var deco: bool = b.kind in ["hotel", "apts", "cafe", "club"]
	var m := "plaster" if r.randf() < .78 or deco else "brick"
	var modern: bool = b.floors >= 5 and b.kind in ["office", "bank", "police"] or b.kind == "bank"
	if modern: m = "concrete"
	elif b.kind in ["warehouse", "depot", "gym"] or b.floors >= 4 and not deco: m = "brick" if b.id % 3 else "concrete"
	elif b.kind in ["garage", "gas"]: m = "block"
	if m == "brick": wall = Shape.tint(["a8684e", "96584a", "b4866a", "a87858"][b.id % 4], 1.10)
	var door: float = b.plan.door + b.off
	var r0: float = b.off; var r1: float = b.off + b.room
	var glass: bool = b.plan.glass
	# Side, back and roof.
	s.box(m, Vector3(.1, top * .5, -d * .5), Vector3(.2, top, d), wall, "xXY", true, .72)
	s.box(m, Vector3(w - .1, top * .5, -d * .5), Vector3(.2, top, d), wall, "xXY", true, .72)
	s.box(m, Vector3(w * .5, top * .5, -d + .1), Vector3(w, top, .2), wall, "zZY", true, .72)
	for x: float in [.1, w - .1]: s.box(m, Vector3(x, H * .5, -.1), Vector3(.2, H, .2), wall, "Z", false, .72)  # the ends of the side walls, seen from the street
	s.box("concrete", Vector3(w * .5, top - .65, -d * .5), Vector3(w, .2, d), Shape.tint("8d8981"), "Y")
	for k in 2 + r.randi() % 2:
		s.box("metal", Vector3(r.randf_range(3, w - 3), top - .1, r.randf_range(-d + 3, -5)), Vector3(1.4, 1.0, 1.1), Shape.tint("8f938f"), "xXYzZ")
	if b.floors > 2 and r.randf() < .5:
		s.box(m, Vector3(w * .7, top + .9, -d * .6), Vector3(3.2, 2.9, 3.4), wall, "xXYzZ")
	# Upper floors.
	var face_h := top - H
	s.box(m, Vector3(w * .5, H + face_h * .5, -.1), Vector3(w, face_h, .2), wall, "Z")
	s.solid(Vector3(w * .5, H + face_h * .5, -.1), Vector3(w, face_h, .2))
	var bays := int((w - 1.6) / (2.9 if not modern else 2.2))
	var step := (w - 1.6) / bays
	var mid := bays / 2
	for f in b.floors - 1:
		var y: float = H + f * UP + .75
		for i in bays:
			var x := .8 + step * (i + .5)
			var ww := 1.25 if not (deco and i == mid) else 1.7
			var hh := 1.45
			if modern:  # ribbons of glass between concrete fins
				y = H + f * UP + .5; hh = 2.0; ww = step - .22
				s.quad("window", Vector3(x - ww * .5, y, .012), Vector3(x + ww * .5, y, .012), Vector3(x + ww * .5, y + hh, .012), Vector3(x - ww * .5, y + hh, .012), Shape.tint("6a6c6a"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf() * 1.3, 0))
				if f == 0: s.box("concrete", Vector3(x - step * .5, H + (top - H) * .5, .16), Vector3(.24, top - H, .34), trim, "xXZ")
				if i == 0: s.box("concrete", Vector3(w * .5, y - .22, .06), Vector3(w, .3, .12), wall, "yYZ")
				continue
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
		if b.kind == "garage":  # roll-up doors, one of them never quite shut
			var n := maxi(1, int(len / 3.6))
			for k in n:
				var x := x0 + len * (k + .5) / n; var ww := len / n - .5; var up := .9 if k == 0 and x0 < 1.0 else 0.0
				s.box(m, Vector3(x - ww * .5 - .125, H * .5, -.1), Vector3(.25, H, .24), wall, "Zz"); s.box(m, Vector3(x + ww * .5 + .125, H * .5, -.1), Vector3(.25, H, .24), wall, "Zz")
				for q in 7: var y := up + .19 + q * .38; if y < 2.9: s.box("metal", Vector3(x, y, -.1), Vector3(ww, .38, .05 if q % 2 else .035), Shape.tint("b0b4ae" if b.id % 2 else "7a96a0", .8 + .05 * (q % 3)), "Zzy")
				s.box("metal", Vector3(x, 2.8, -.1), Vector3(ww, .42, .2), Shape.tint("6a6e6c"), "Zzy")  # the drum it rolls up on
				s.quad("window", Vector3(x - ww * .3, 1.75, -.06), Vector3(x + ww * .3, 1.75, -.06), Vector3(x + ww * .3, 2.1, -.06), Vector3(x - ww * .3, 2.1, -.06), trim, [], null, Vector2(.4, 0))
			s.box(m, Vector3(c, H - .22, -.1), Vector3(len, .44, .26), wall, "Zzy")
		elif glass:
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
				if b.kind == "warehouse":  # loading doors with bumpers
					s.box("metal", Vector3(x, 1.5, .03), Vector3(minf(2.7, len / n - .3), 2.9, .07), Shape.tint(["6f7a74", "8a5a44", "5c6a78"][(b.id + k) % 3]), "xXYZ"); for q in 6: s.box("metal", Vector3(x, .3 + q * .46, .075), Vector3(minf(2.6, len / n - .4), .04, .03), Shape.tint("4a4e4a"), "yYZ")
					for e: float in [-1.0, 1.0]: s.box("label", Vector3(x + e * minf(1.5, len / n * .5 - .1), .6, .1), Vector3(.18, .5, .16), Shape.tint("1c1c1e"))
				elif b.kind in ["bar", "club"]:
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
		for side: float in [-1.0, 1.0]: s.rod("metal", Vector3(door + side * 1.95, 0, 1.3), Vector3(door + side * 1.95, 2.66, 1.3), .05, .05, 8, trim); s.solid(Vector3(door + side * 1.95, 1.3, 1.3), Vector3(.12, 2.6, .12))
	elif b.kind in ["depot", "gym"] or modern:
		s.box("concrete", Vector3(door, 2.98, .9), Vector3(5.4 if b.kind != "depot" else b.room - 1.0, .2, 1.8), trim, "xXyYZ")
	elif b.kind not in ["office", "police", "garage", "gas", "warehouse"]:
		var a := Shape.tint(Color(b.neon).darkened(.35), .7); var c := Shape.tint("d9d2c2", .85)
		var aw := r1 - r0 - .4; var n := int(aw / .5)
		for k in n:
			var x := r0 + .2 + aw * k / n; var x2 := r0 + .2 + aw * (k + 1) / n
			var col := a if k % 2 == 0 else c
			s.quad("fabric", Vector3(x, 2.45, 1.15), Vector3(x2, 2.45, 1.15), Vector3(x2, 2.95, .02), Vector3(x, 2.95, .02), col)
			s.quad("fabric", Vector3(x, 2.25, 1.15), Vector3(x2, 2.25, 1.15), Vector3(x2, 2.45, 1.15), Vector3(x, 2.45, 1.15), col)
			s.quad("fabric", Vector3(x2, 2.44, 1.15), Vector3(x, 2.44, 1.15), Vector3(x, 2.94, .02), Vector3(x2, 2.94, .02), Color(col.r * .5, col.g * .5, col.b * .5, 1))
	# The shell is solid even while nothing inside has been built yet.
	var deep: float = b.plan.depth
	s.solid(Vector3(b.off * .5 - .05, 1.7, -d * .5), Vector3(b.off + .1, 3.4, d)); s.solid(Vector3((b.off + b.room + w) * .5 + .05, 1.7, -d * .5), Vector3(w - b.off - b.room + .1, 3.4, d))
	s.solid(Vector3(w * .5, 1.7, -(deep + d) * .5 - .05), Vector3(w, 3.4, maxf(.12, d - deep) + .1))
	if b.kind not in ["warehouse", "depot"]: sign_(s, b, w, top, r)
	_sides(s, b, w, d, top, m, trim)
	_extras(s, b, w, top, trim, r)
	# House number on the wall over the door: the front beside it is glass.
	StrokeFont.draw(s, "i.label", b.address.get_slice(" ", 0), Vector3(door, 2.5, .012), .17, .012, Shape.tint("2a2622" if wall.get_luminance() > .2 else "e8e0cc"))
	HomeArt.rear(s, b, r, wall, trim)
	if b.setback > 0.0 and b.kind in ["gas", "garage"]: s.box("asphalt" if b.kind == "garage" else "concrete", Vector3(w * .5, .004, b.setback * .5), Vector3(w, .01, b.setback), Shape.tint("76747a" if b.kind == "garage" else "a8a296"), "Y")
	elif b.setback > 0.0:
		s.box("concrete", Vector3(w * .5, .004, b.setback * .5), Vector3(w, .01, b.setback), Shape.tint("b7aea0"), "Y")
		for side: Vector2 in [Vector2(.4, door - 1.5), Vector2(door + 1.5, w - .4)]:
			var x := (side.x + side.y) * .5; var len := side.y - side.x; if len < 1.0: continue
			s.box("plaster", Vector3(x, .22, b.setback - .5), Vector3(len, .44, .8), trim, "xXYZz", true, .7)
			hedge(s, Vector3(x, .44, b.setback - .5), len - .15, .62, r)
	return s

## What only one trade has out front or on the roof.
static func _extras(s: Shape, b: Dictionary, w: float, top: float, trim: Color, r: RandomNumberGenerator) -> void:
	var neon := Shape.tint(b.neon)
	match b.kind:
		"gas":
			var z: float = b.setback * .5 + .6; var c: float = b.off + b.room * .5
			s.box("metal", Vector3(c, 4.7, z), Vector3(11.0, .5, 6.4), Shape.tint("e4e0d4")); s.box("metal", Vector3(c, 4.7, z), Vector3(11.06, .16, 6.46), neon, "xXzZ")
			for e: float in [-2.6, 2.6]:
				s.box("concrete", Vector3(c + e, .09, z), Vector3(1.1, .18, 4.2), Shape.tint("b0a898")); s.box("metal", Vector3(c + e, 2.3, z), Vector3(.24, 4.4, .24), Shape.tint("d0ccc0")); s.solid(Vector3(c + e, .9, z), Vector3(.9, 1.8, 3.6)); s.box("i.label", Vector3(c + e, 4.43, z), Vector3(1.6, .03, .3), Shape.tint("f0f8ff", 1.0, .9), "y")
				for q: float in [-1.2, 1.2]:
					s.box("metal", Vector3(c + e, .95, z + q), Vector3(.52, 1.5, .8), Shape.tint("d8d4c8")); s.box("metal", Vector3(c + e, 1.78, z + q), Vector3(.56, .2, .84), neon); for g: float in [-1.0, 1.0]: s.box("i.label", Vector3(c + e + g * .262, 1.25, z + q), Vector3(.01, .4, .6), Shape.tint("20242a"), "xX"); StrokeFont.draw(s, "i.label", "0.89", Vector3(c + e, 1.3, z + q + .41), .13, .01, Shape.tint("20242a")); s.tube("label", [Vector3(c + e + g * .28, 1.2, z + q - .3), Vector3(c + e + g * .36, .5, z + q - .36), Vector3(c + e + g * .3, .95, z + q - .42)], .02, Shape.tint("18181a"))
			var at := Vector3(1.6, 0, b.setback - 1.2); s.rod("metal", at, at + Vector3(0, 6.0, 0), .1, .08, 8, Shape.tint("8a8e88")); s.box("metal", at + Vector3(0, 6.3, 0), Vector3(2.4, 1.3, .3), Shape.tint("e8e4d8")); s.box("metal", at + Vector3(0, 5.2, 0), Vector3(1.9, .8, .2), Shape.tint("20242a")); s.solid(at + Vector3(0, 1.5, 0), Vector3(.3, 3, .3))
			for e: float in [-1.0, 1.0]: var old := s.xf; s.xf = old * Transform3D(Basis(Vector3.UP, 0.0 if e > 0.0 else PI), at); StrokeFont.draw(s, "neon", "ALTON", Vector3(0, 6.45, .18), .42, .026, neon); StrokeFont.draw(s, "neon", "SERVICE", Vector3(0, 5.98, .18), .24, .014, Shape.tint("5ad0ff")); StrokeFont.draw(s, "i.label", "REG 89.9", Vector3(0, 5.2, .12), .28, .02, Shape.tint("f0e8d0", 1.0, .4)); s.xf = old
			for k in 4: for q in 3: s.rod("label", Vector3(b.off + b.room + 1.4 + k * .75, q * .22, .7), Vector3(b.off + b.room + 1.4 + k * .75, q * .22 + .2, .7), .31, .31, 12, Shape.tint("1a1a1c"))
		"garage":
			for k in 5: s.rod("label", Vector3(.6, k * .22, .8), Vector3(.6, k * .22 + .2, .8), .32, .32, 12, Shape.tint("1a1a1c"))
			s.quad("asphalt", Vector3(w * .5 - 1.6, .012, 3.6), Vector3(w * .5 + .8, .012, 3.6), Vector3(w * .5 + .5, .012, 1.4), Vector3(w * .5 - 1.3, .012, 1.4), Shape.tint("2a282a")); s.box("metal", Vector3(w - 1.2, .55, .9), Vector3(1.2, 1.1, .8), Shape.tint("8a3a30"), "xXYzZ", true)
		"warehouse":
			s.box("concrete", Vector3(w * .5, .02, .4), Vector3(w, .04, .8), Shape.tint("a09a90"), "YZ"); var t: String = b.name.to_upper(); var y: float = H - .08 if b.floors > 1 else top - .5
			StrokeFont.draw(s, "plaster", t, Vector3(w * .5, y, .03), minf(.5 if b.floors > 1 else 1.0, (w - 3.0) / StrokeFont.width(t, 1.0)), .07, Shape.tint("e8e0cc", .7)); if b.floors > 2: _tank(s, Vector3(w * .75, top - .5, -7.0))
		"depot":
			for k in 4: var x := 1.6 + k * 1.9; s.box("wood", Vector3(x, .42, 1.0), Vector3(1.6, .06, .42), Shape.tint("8a7048")); s.box("wood", Vector3(x, .7, .8), Vector3(1.6, .3, .05), Shape.tint("8a7048")); for e: float in [-.6, .6]: s.box("metal", Vector3(x + e, .2, 1.0), Vector3(.05, .4, .4), Shape.tint("3c4440"))
			s.box("metal", Vector3(w * .5, top + 1.2, -.4), Vector3(9.0, 1.7, .3), Shape.tint("243a5a")); StrokeFont.draw(s, "neon", "SUNLINER BUS", Vector3(w * .5, top + 1.2, -.22), .8, .045, neon)
		"gym": StrokeFont.draw(s, "plaster", "BOXING", Vector3(w * .5, 2.75, .04), .5, .05, Shape.tint("a83428", .8))
		"hotel":
			if b.floors >= 5: _tank(s, Vector3(w * .3, top - .5, -10.0)); _roof_sign(s, b, w, top, b.name.trim_prefix("Hotel ").to_upper(), neon)
	if b.floors >= 7:
		s.box("concrete", Vector3(w * .5, top + 1.6, -11.0), Vector3(w * .5, 3.4, 9.0), Shape.tint(b.tint, .8), "xXYzZ"); s.rod("metal", Vector3(w * .4, top + 3.2, -11.0), Vector3(w * .4, top + 11.0, -11.0), .1, .03, 6, Shape.tint("b0483a")); s.rod("i.label", Vector3(w * .4, top + 11.0, -11.0), Vector3(w * .4, top + 11.2, -11.0), .12, .12, 6, Shape.tint("ff3020", 1.0, .9))
		if b.kind in ["bank", "office"]: _roof_sign(s, b, w, top, {"bank": "TRUST"}.get(b.kind, b.name.get_slice(" ", 0).to_upper()), neon)

static func _roof_sign(s: Shape, _b: Dictionary, w: float, top: float, t: String, neon: Color) -> void:
	var size := minf(2.2, (w - 4.0) / StrokeFont.width(t, 1.0)); var dark := Shape.tint("3a3c3a"); var half := StrokeFont.width(t, size) * .5
	for k in 5: var x := w * .5 + lerpf(-half, half, k / 4.0); s.rod("metal", Vector3(x, top, -1.0), Vector3(x, top + size + 1.0, -1.0), .05, .05, 5, dark, false); s.rod("metal", Vector3(x, top, -3.0), Vector3(x, top + size * .8, -1.0), .04, .04, 5, dark, false)
	for y: float in [.7, size + .9]: s.rod("metal", Vector3(w * .5 - half - .3, top + y, -1.0), Vector3(w * .5 + half + .3, top + y, -1.0), .05, .05, 5, dark, false)
	StrokeFont.draw(s, "neon", t, Vector3(w * .5, top + .85 + size * .5, -.9), size, size * .05, neon)

static func _tank(s: Shape, at: Vector3) -> void:
	for x: float in [-1.0, 1.0]: for z: float in [-1.0, 1.0]: s.rod("metal", at + Vector3(x, 0, z), at + Vector3(x * .8, 2.4, z * .8), .06, .06, 5, Shape.tint("5a4a40"), false)
	s.rod("plank", at + Vector3(0, 2.4, 0), at + Vector3(0, 5.0, 0), 1.35, 1.35, 14, Shape.tint("8a6a50")); s.rod("shingle", at + Vector3(0, 5.0, 0), at + Vector3(0, 5.9, 0), 1.5, .05, 14, Shape.tint("5a5048"))

## A white church: gable front, tower over the door, tall windows. The nave is higher than any shop.
static func _church(s: Shape, b: Dictionary) -> void:
	var r := rng(b); var wall := Shape.tint(b.tint, .95); var low := _k(wall, .7); var trim := Shape.tint("f0ece0"); var x0: float = b.off; var w: float = b.room; var d := 23.0; var top := 5.6; var door: float = b.plan.door + x0; var m := "siding" if b.id % 2 else "plaster"; var P := HomeArt.P
	var q := Rect2(x0, 0, w, d); var glass := Shape.tint("5a7aa8")
	HomeArt.face(s, m, Vector2(x0, 0), Vector2(x0 + w, 0), Vector2(0, -1), 0, top, [[door - x0 - .62, door - x0 + .62, 0.0, 2.32]], low, wall)
	HomeArt.face(s, m, Vector2(x0, 0), Vector2(x0, d), Vector2(-1, 0), 0, top, [], low, wall); HomeArt.face(s, m, Vector2(x0 + w, 0), Vector2(x0 + w, d), Vector2(1, 0), 0, top, [], low, wall); HomeArt.face(s, m, Vector2(x0, d), Vector2(x0 + w, d), Vector2(0, 1), 0, top, [], low, wall)
	HomeArt.gable(s, q, top, 3.4, false, .5, "shingle", Shape.tint("5a5650"), m, wall, trim)
	for e: Array in [[x0 + .1, d * .5, Vector3(.2, top, d)], [x0 + w - .1, d * .5, Vector3(.2, top, d)], [x0 + w * .5, d - .1, Vector3(w, top, .2)], [(x0 + door - .62) * .5, .1, Vector3(door - .62 - x0, top, .2)], [(door + .62 + x0 + w) * .5, .1, Vector3(x0 + w - door - .62, top, .2)], [door, .1, Vector3(1.24, 0, .2)]]: if e[2].y > 0.0: s.solid(P.call(e[0], top * .5, e[1]), e[2])
	for side: float in [x0 - .01, x0 + w + .01]:
		for k in 5:  # coloured glass down both sides
			var v := 3.0 + k * 4.2; var n := -1.0 if side < x0 + 1.0 else 1.0; s.box("wood", P.call(side + n * .03, 2.9, v), Vector3(.08, 3.0, 1.2), trim, "xXyYzZ"); s.box("i.label", P.call(side + n * .06, 2.9, v), Vector3(.06, 2.8, 1.0), Shape.tint(["a8483a", "3a6aa8", "c89a3a", "4a8a5a"][k % 4], .5, .12), "xX")
			for y: float in [2.1, 2.9, 3.7]: s.box("wood", P.call(side + n * .1, y, v), Vector3(.03, .05, 1.0), trim, "xX")
	# Tower, louvres, spire and cross.
	s.box(m, P.call(door, 4.6, .1), Vector3(3.0, 4.4, 2.2), wall, "xXYyzZ"); s.box(m, P.call(door, 8.4, .1), Vector3(2.6, 3.4, 2.0), wall, "xXYzZ"); s.box("wood", P.call(door, 6.85, .1), Vector3(3.2, .16, 2.4), trim); s.box("wood", P.call(door, 10.1, .1), Vector3(2.9, .18, 2.3), trim)
	for k in 7: s.box("wood", P.call(door, 7.7 + k * .22, -.94), Vector3(1.3, .09, .1), Shape.tint("6a6458"))
	s.rod("shingle", P.call(door, 10.15, .1), P.call(door, 14.6, .1), 1.55, .06, 4, Shape.tint("4e4a46"), false); s.box("metal", P.call(door, 15.2, .1), Vector3(.09, 1.5, .09), trim); s.box("metal", P.call(door, 15.4, .1), Vector3(.7, .09, .09), trim)
	s.box("wood", P.call(door, 2.42, -.1), Vector3(1.7, .16, .3), trim); for e: float in [-1.0, 1.0]: s.box("wood", P.call(door + e * .7, 1.2, -.06), Vector3(.16, 2.4, .2), trim)
	for e: float in [-1.0, 1.0]: s.box("wood", P.call(door + e * w * .3, 2.7, -.02), Vector3(1.2, 2.6, .08), trim); s.box("i.label", P.call(door + e * w * .3, 2.7, -.05), Vector3(1.0, 2.4, .06), Shape.tint(["a8483a", "3a6aa8"][int(e > 0.0)], .5, .12), "Z")
	s.quad("grass", P.call(0, .006, -b.setback), P.call(b.width, .006, -b.setback), P.call(b.width, .006, 0), P.call(0, .006, 0), Shape.tint("5a8040")); s.box("concrete", P.call(door, .012, -b.setback * .5), Vector3(2.2, .014, b.setback), Shape.tint("b4aa9a"), "Y"); s.quad("grass", P.call(0, .005, 0), P.call(b.width, .005, 0), P.call(b.width, .005, b.depth), P.call(0, .005, b.depth), Shape.tint("5a7a40"))
	var at: Vector3 = P.call(door + 3.4, 0, -b.setback + 1.2); for e: float in [-.8, .8]: s.box("wood", at + Vector3(e, .7, 0), Vector3(.09, 1.4, .09), trim)
	s.box("i.label", at + Vector3(0, 1.15, 0), Vector3(1.7, .95, .08), Shape.tint("20302a")); StrokeFont.draw(s, "i.label", b.name, at + Vector3(0, 1.42, .05), minf(.15, 1.25 / StrokeFont.width(b.name, 1.0)), .011, Shape.tint("f0ece0")); StrokeFont.draw(s, "i.label", "SUNDAY 10 AM", at + Vector3(0, 1.14, .05), .11, .008, Shape.tint("f0ece0")); StrokeFont.draw(s, "i.label", "ALL ARE WELCOME", at + Vector3(0, .9, .05), .09, .007, Shape.tint("f0ece0")); s.solid(at + Vector3(0, .7, 0), Vector3(1.8, 1.4, .15))

## The same building from a long way off: walls, roof and rows of windows, nothing else.
static func far(b: Dictionary) -> Shape:
	var s := Shape.new(); s.xf = frame(b); var r := rng(b, 77); var st: String = b.style; var wall := Shape.tint(b.tint, .88); var w: float = b.width; var d: float = b.depth
	var pitched: bool = st in ["bungalow", "shotgun", "rooming", "spanish", "duplex", "block"] or b.kind == "church"
	var top: float = H + (b.floors - 1) * UP + (.05 if pitched else .8); if st == "tower": top = 5.0 + (b.floors - 1) * 2.9
	if b.kind == "church": top = 5.6
	var bits := [Rect2(0, 0, w, d)]
	if not b.plan.get("open", []).is_empty(): var c: Rect2 = b.plan.open[0]; bits = [Rect2(0, 0, c.position.x, d), Rect2(c.end.x, 0, w - c.end.x, d), Rect2(c.position.x, c.end.y, c.size.x, d - c.end.y)]
	for q: Rect2 in bits: var c := q.get_center(); s.box("plaster", Vector3(c.x, top * .5, -c.y), Vector3(q.size.x, top, q.size.y), wall, "xXzZ" + ("" if pitched else "Y"), false, .7)
	if pitched: var col := Shape.tint("b0603c" if st == "spanish" else "5e5852"); HomeArt.gable(s, bits[0], top, 3.4 if b.kind == "church" else (d if st == "duplex" else w) * .2, st == "duplex", .4, "rooftile" if st == "spanish" else "shingle", col, "plaster", wall, wall)
	if b.kind == "church": s.box("plaster", Vector3(b.plan.door + b.off, 6.4, -.7), Vector3(2.6, 7.6, 2.0), wall, "xXYzZ"); s.rod("shingle", Vector3(b.plan.door + b.off, 10.1, -.7), Vector3(b.plan.door + b.off, 14.6, -.7), 1.5, .05, 4, Shape.tint("4e4a46"), false)
	var bay := 2.9 if b.floors < 5 else 2.4
	for side in 4:
		var len := w if side < 2 else d; var n := maxi(1, int(len / bay)); var n3: Vector3 = [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(1, 0, 0)][side]; var e3 := Vector3.UP.cross(n3)
		for f in b.floors:
			for i in n:
				if f == 0 and side > 1 and st == "": continue
				var t := len * (i + .5) / n; if side == 0 and bits.size() > 1 and t > bits[0].size.x - .9 and t < bits[1].position.x + .9: continue
				var c: Vector3 = [Vector3(t, 0, .02), Vector3(t, 0, -d - .02), Vector3(-.02, 0, -t), Vector3(w + .02, 0, -t)][side]; var y: float = 1.0 if f == 0 else H + (f - 1) * UP + .7; if st == "tower" and f > 0: y = 4.6 + (f - 1) * 2.9
				var shop: bool = f == 0 and side == 0 and b.plan.glass; var h := 1.4 if not shop else 2.0; var half := .55 if not shop and b.floors < 5 else len / n * .5 - .2
				s.quad("window", c - e3 * half + Vector3(0, y, 0), c + e3 * half + Vector3(0, y, 0), c + e3 * half + Vector3(0, y + h, 0), c - e3 * half + Vector3(0, y + h, 0), Shape.tint("8a867c"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf() * (1.0 if not shop else .4), 0))
	return s

static func hedge(s: Shape, at: Vector3, len: float, h: float, r: RandomNumberGenerator) -> void:
	s.box("fabric", at + Vector3(0, h * .38, 0), Vector3(len - .16, h * .62, .24), Shape.tint("2f5526", .75), "xXYZz")
	var tone := Color(["3f6b34", "4a7238", "38603a"][r.randi() % 3]); var n := int(len * 17)
	for i in n:
		var u := r.randf_range(-.5, .5) * len; var side := -1.0 if i % 5 < 2 else 1.0; var top := i % 5 == 4; var y := h * (r.randf_range(.9, 1.02) if top else r.randf_range(.12, .92)); var out := Vector3(0, 1, 0) if top else Vector3(r.randf_range(-.3, .3), .35, side)
		s.spray(at + Vector3(u, y, r.randf_range(-.18, .18) if top else side * r.randf_range(.14, .22)), r.randf_range(.40, .60), out, r, Shape.tint(tone.lerp(Color("8a9a48"), r.randf() * .25), lerpf(.62, 1.15, y / h)), .25, true)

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
static func height(b: Dictionary) -> float:
	return {"church": 5.5, "garage": 4.1, "gym": 3.9}.get(b.kind, H)

## Everything inside a building as separate pieces: [{shape, unit, lights}], unit -1 for what is shared.
static func rooms(b: Dictionary) -> Array:
	if b.style != "" and b.style != "tower": return HomeArt.interior(b)
	var i := interior(b); return [{"shape": i.shape, "unit": -1, "lights": i.lights}]

static func interior(b: Dictionary) -> Dictionary:
	var s := Shape.new(); s.xf = room_frame(b)
	var r := rng(b, 5)
	var w: float = b.room; var p: Dictionary = b.plan; var d: float = p.depth; var H := height(b)
	var lights := []
	var wall_c: Color = Shape.tint({"mart": "cfcab4", "diner": "d8b9a0", "cafe": "c9a884", "bar": "4a2f33", "club": "2a2038", "hotel": "d9b8a0", "apts": "c2b48c", "laundry": "b9c9c4", "barber": "c8cdbb", "thrift": "b8a588", "pawn": "8f8266", "hardware": "b0a88c", "pharmacy": "ccd3c6", "records": "85607a", "police": "a9ae9e", "clinic": "b9ccc6", "office": "bdb5a0", "bank": "c8bca0", "depot": "b4b4a4", "gas": "cfcab4", "garage": "a8a498", "warehouse": "a49a88", "gym": "b49c80", "electronics": "a8a4b0", "books": "b8a078", "church": "e0d4ba"}[b.kind])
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
	if H > 3.5 and b.kind != "church": s.quad("i.concrete", Vector3(0, 3.0, -.21), Vector3(0, H, -.21), Vector3(w, H, -.21), Vector3(w, 3.0, -.21), wall_c)  # the front wall above the doors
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
	_dress(s, b, w, r)
	return {"shape": s, "lights": lights}

static func _k(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)

static func _ceiling(s: Shape, b: Dictionary, w: float, d: float, lights: Array) -> void:
	var kind: String = b.plan.lit; var H := height(b)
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
		"church":
			for i in 3:
				var v := 3.0 + i * 4.2
				for e: float in [.3, .7]: s.rod("i.metal", Vector3(w * e, H, -v), Vector3(w * e, 3.5, -v), .012, .012, 4, Shape.tint("3a3228")); s.rod("i.label", Vector3(w * e, 3.5, -v), Vector3(w * e, 3.2, -v), .1, .17, 9, Shape.tint("ffd9a0", 1.0, .9))
				lights.append({"p": Vector3(w * .5, 3.4, -v), "c": Color(1, .76, .46), "e": 1.5, "r": 9.0, "k": "warm"})
			for side: float in [.24, w - .24]: for k in 3: var n := 1.0 if side < 1.0 else -1.0; s.box("i.label", Vector3(side + n * .02, 2.9, -3.0 - k * 4.2), Vector3(.03, 2.8, 1.0), Shape.tint(["a8483a", "3a6aa8", "c89a3a"][k], .8, .35), "xX")
			for k in 5: s.box("i.wood", Vector3(w * .5, H - .3, -1.5 - k * 3.0), Vector3(w, .24, .2), Shape.tint("5a3a24"), "yzZ")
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
	if b.kind in ["apts", "church", "bank"]: return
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

static var _fan: ArrayMesh
static func fan() -> ArrayMesh:
	if _fan == null:
		var s := Shape.new(); var c := Shape.tint("5a4028")
		s.rod("i.metal", Vector3.ZERO, Vector3(0, -.28, 0), .015, .015, 6, Shape.tint("6a6050")); s.rod("i.metal", Vector3(0, -.28, 0), Vector3(0, -.42, 0), .09, .07, 10, Shape.tint("8a7c5c"))
		for k in 5:
			s.xf = Transform3D(Basis(Vector3.UP, TAU * k / 5.0) * Basis(Vector3.RIGHT, .16), Vector3(0, -.34, 0)); s.box("i.wood", Vector3(.40, 0, 0), Vector3(.52, .012, .13), c)
		_fan = s.mesh()
	return _fan

## Side and back walls: windows, plumbing, meters, painted advertising. Nothing here can be walked into.
static func _sides(s: Shape, b: Dictionary, w: float, d: float, top: float, m: String, trim: Color) -> void:
	var r := rng(b, 11); var old := s.xf; var pipe := Shape.tint("8c8478"); var dark := Shape.tint("4a4640")
	for face in 3:
		var len := d if face < 2 else w
		s.xf = old * [Transform3D(Basis(Vector3.UP, -PI * .5), Vector3(-.005, 0, -d)), Transform3D(Basis(Vector3.UP, PI * .5), Vector3(w + .005, 0, 0)), Transform3D(Basis(Vector3.UP, PI), Vector3(w, 0, -d - .005))][face]
		var ad := -10.0
		if face < 2 and (b.id + face) % 3 == 0:  # a sign painter's wall, years ago
			ad = len * .5; var q: Array = [["COLA SOL", "ICE COLD", "a8382c", "f0e2c0"], ["ROOMS", "DAY - WEEK", "2c5a6a", "e8dcc0"], ["FLAMINGO", "LAUNDRY SOAP", "b8567a", "f4e6d0"], ["ORO CAFE", "ALWAYS FRESH", "5a3a24", "e8b860"], ["RADIO 96", "FREESTYLE", "3a3466", "f0a0c0"]][(b.id / 3) % 5]
			var h := minf(top - 1.6, 3.6); var y := maxf(1.2, (top - h) * .55); var u := minf(4.4, len * .4)
			s.quad(m, Vector3(ad - u, y, .012), Vector3(ad + u, y, .012), Vector3(ad + u, y + h, .012), Vector3(ad - u, y + h, .012), Shape.tint(q[2], .72))
			var z := minf(h * .42, u * 1.8 / StrokeFont.width(q[0], 1.0)); StrokeFont.draw(s, m, q[0], Vector3(ad, y + h * .46, .02), z, .045, Shape.tint(q[3], .8)); StrokeFont.draw(s, m, q[1], Vector3(ad, y + h * .16, .02), minf(z * .5, u * 1.6 / StrokeFont.width(q[1], 1.0)), .026, Shape.tint(q[3], .7))
		var n := int(len / 3.6)
		for f in range(0 if face == 2 else 1, b.floors):
			for i in n:
				var x := len * (i + .5) / n; var y := f * UP + (H - UP) + .85 if f > 0 else 1.35
				if absf(x - ad) < 5.2 or r.randf() < .16 or f == 0 and i % 2 == 0: continue
				var ww := .95; var hh := 1.25 if f > 0 else .8
				s.quad("window", Vector3(x - ww * .5, y, .015), Vector3(x + ww * .5, y, .015), Vector3(x + ww * .5, y + hh, .015), Vector3(x - ww * .5, y + hh, .015), trim, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf(), 0))
				s.box("concrete", Vector3(x, y - .05, .05), Vector3(ww + .2, .09, .13), trim, "xXyYZ")
				if f == 0: for k in 6: s.rod("metal", Vector3(x - .4 + k * .16, y, .06), Vector3(x - .4 + k * .16, y + hh, .06), .009, .009, 4, dark, false)
				elif r.randf() < .3: s.box("metal", Vector3(x, y + .22, .2), Vector3(.62, .42, .42), Shape.tint("a8a69a"), "xXyYZ")
		if face < 2 and not b.has("beyond"):  # the blind part of a wall is where a street keeps its mind
			for i in int(len / 3.0):
				var x := 1.6 + 3.0 * i; if absf(x - ad) < 5.4 or x > len - 1.2: continue
				var k := r.randi() % 9; var y := 1.0
				if k == 0:  # a window somebody bricked up
					s.quad("block", Vector3(x - .55, y, .006), Vector3(x + .55, y, .006), Vector3(x + .55, y + 1.35, .006), Vector3(x - .55, y + 1.35, .006), Shape.tint("a89a88", r.randf_range(.7, .95))); s.box("concrete", Vector3(x, y - .05, .04), Vector3(1.3, .1, .1), trim, "xXyYZ"); s.box("concrete", Vector3(x, y + 1.42, .03), Vector3(1.3, .15, .06), trim, "xXyYZ")
				elif k < 3:  # paper, paste, more paper
					for q in r.randi_range(2, 5):
						var pw := r.randf_range(.38, .55); var u := x - .9 + q * .47; var v := 1.25 + r.randf_range(-.12, .18); var lean := r.randf_range(-.02, .02); var ink := Shape.tint(["26201c", "7a2430", "24406a", "3a3a3a"][r.randi() % 4], .9); var paper := Shape.tint(["e0d4b4", "d8b860", "c8d0c4", "d89a8a"][r.randi() % 4], r.randf_range(.65, .95)); var z := .007 + q * .0015
						s.quad("label", Vector3(u, v + lean, z), Vector3(u + pw, v - lean, z), Vector3(u + pw - lean, v + .72, z), Vector3(u + lean, v + .72 + lean, z), paper)
						var words: Array = [["VOTE", "SUAREZ", "NOV 3"], ["LUCHA", "SABADO", "8 PM"], ["LIVE", "LOS TRES", "$5"], ["BOXING", "FRIDAY", "AUDITORIUM"], ["LOST", "DOG", "REWARD"], ["ROOM", "FOR RENT", "NO PETS"]][r.randi() % 6]
						for e in 3: StrokeFont.draw(s, "label", words[e], Vector3(u + pw * .5, v + .50 - e * .20, z + .002), minf([.16, .13, .08][e], pw * .86 / StrokeFont.width(words[e], 1.0)), .012 if e < 2 else .008, ink)
				elif k == 3:  # paint over paint, a shade off
					var a := r.randf_range(.8, 1.3); var h := r.randf_range(.7, 1.3); s.quad(m, Vector3(x - a, .5, .004), Vector3(x + a, .55, .004), Vector3(x + a * .94, .5 + h, .004), Vector3(x - a * .97, .56 + h, .004), Shape.tint(["8c8478", "9a8a72", "7a8a84"][r.randi() % 3], .85))
				elif k == 4: s.box("metal", Vector3(x, 2.5, .05), Vector3(.5, .4, .1), Shape.tint("77746a"), "xXyYZ"); for q in 4: s.box("metal", Vector3(x, 2.36 + q * .09, .105), Vector3(.44, .03, .02), dark, "yYZ")
				elif k == 5: s.quad(m, Vector3(x - .12, .05, .004), Vector3(x + .3, .05, .004), Vector3(x + .12, minf(top - .3, 3.4), .004), Vector3(x, minf(top - .3, 3.4), .004), Shape.tint("4a4238", .8))  # where the gutter gives up
		# Downpipes, conduit, gas meters, vents.
		for k in 1 + int(len > 12.0):
			var x := .7 if k == 0 else len - .9
			s.rod("metal", Vector3(x, .15, .09), Vector3(x, top - .2, .09), .05, .05, 7, pipe, false); for y: float in [.9, 2.8, 4.9]: if y < top: s.box("metal", Vector3(x, y, .05), Vector3(.17, .04, .1), dark, "xXyYZ")
			s.box("metal", Vector3(x, top - .22, .11), Vector3(.24, .2, .2), pipe, "xXyYZ")
		if face == 2:
			var x := w * .5
			for k in 3:
				var u := x + 1.9 + k * .42; s.box("metal", Vector3(u, 1.25, .10), Vector3(.30, .42, .18), Shape.tint("8f938f"), "xXyYZ"); s.rod("glass", Vector3(u, 1.33, .19), Vector3(u, 1.33, .25), .09, .08, 9, Shape.tint("c8d0d0")); s.rod("metal", Vector3(u, .2, .08), Vector3(u, 1.05, .08), .018, .018, 5, dark, false)
			s.box("metal", Vector3(x, 1.03, .03), Vector3(.98, 2.06, .08), Shape.tint(["5a4a3c", "44584c", "6a3a30"][b.id % 3], .8), "xXYZ"); s.rod("chrome", Vector3(x + .38, 1.0, .08), Vector3(x + .38, 1.0, .14), .03, .03, 7, Shape.tint("b0aa98")); s.box("concrete", Vector3(x, 2.12, .08), Vector3(1.2, .12, .22), trim, "xXyYZ")
			if b.kind in ["diner", "cafe", "bar", "club", "mart"]:  # kitchen fan and its years of grease
				s.box("metal", Vector3(x - 2.6, 2.5, .22), Vector3(.8, .8, .44), Shape.tint("6e6a60"), "xXyYZ"); s.quad(m, Vector3(x - 2.95, .8, .010), Vector3(x - 2.25, .8, .010), Vector3(x - 2.2, 2.2, .010), Vector3(x - 3.0, 2.2, .010), Shape.tint("3a3028", .8))
			if b.floors > 1 and b.id % 2 == 0:  # iron stair up the back
				for f in b.floors - 1:
					var y: float = H + f * UP; var x0 := x - 5.6; var x1 := x - 3.4
					if x0 < .8: break
					s.box("metal", Vector3((x0 + x1) * .5, y, .5), Vector3(x1 - x0, .06, .95), dark); for u: float in [x0, x1]: s.rod("metal", Vector3(u, y, .95), Vector3(u, y + 1.0, .95), .02, .02, 4, dark, false); s.rod("metal", Vector3(u, y - .5, .04), Vector3(u, y, .9), .02, .02, 4, dark, false)
					for q: float in [.5, 1.0]: s.rod("metal", Vector3(x0, y + q, .95), Vector3(x1, y + q, .95), .018, .018, 4, dark, false)
					if f > 0: for e: float in [.35, .85]: s.rod("metal", Vector3(x0 + .2, y - UP, e), Vector3(x1 - .2, y, e), .03, .03, 4, dark, false)
					if f > 0: for k in 9: s.box("metal", Vector3(lerpf(x0 + .2, x1 - .2, (k + .5) / 9.0), y - UP + UP * (k + .5) / 9.0, .6), Vector3(.2, .02, .5), dark, "yYxX")
	s.xf = old

## What hangs on the wall behind the counter, by trade. Kept above head height of the furniture, so nothing blocks a path.
static func _dress(s: Shape, b: Dictionary, w: float, r: RandomNumberGenerator) -> void:
	if b.kind in ["apts", "church"]: return
	var v := 12.0 if b.kind in ["diner", "cafe"] else 11.5; var old := s.xf; var ink := Shape.tint("f0e6cc")
	s.xf = old * Transform3D(Basis.IDENTITY, Vector3(0, 0, -v + .065))
	var shelf := func(x0: float, x1: float, y: float, depth: float) -> void:
		s.box("i.wood", Vector3((x0 + x1) * .5, y, depth * .5), Vector3(x1 - x0, .03, depth), Shape.tint("7a5a3c")); Furniture.goods(s, Vector3((x0 + x1) * .5, y + .015, depth * .5), x1 - x0 - .1, .34, 1.0, r)
		for k in 3: s.box("i.metal", Vector3(lerpf(x0 + .2, x1 - .2, k / 2.0), y - .08, .06), Vector3(.03, .14, .1), Shape.tint("4a4640"), "xXyZ")
	var board := func(x: float, y: float, bw: float, h: float, lines: Array, back: String, fore: String) -> void:
		s.box("i.label", Vector3(x, y, .015), Vector3(bw, h, .03), Shape.tint(back), "xXyYZ")
		for k in lines.size(): StrokeFont.draw(s, "i.label", lines[k], Vector3(x, y + h * .5 - (k + .85) * h / (lines.size() + .5), .035), minf(h * .62 / lines.size(), bw * .86 / StrokeFont.width(lines[k], 1.0)), .007, Shape.tint(fore))
	var wide := w - 3.2; var c := w * .5 + 1.1
	match b.kind:
		"diner":
			for k in 3: board.call(w * .5 + (k - 1) * 1.75, 2.66, 1.62, .62, [["EGGS 1.25", "PANCAKES 1.75", "GRITS .60"], ["TODAY", "MEAT LOAF 3.95", "PIE .95"], ["COFFEE .50", "SHAKE 1.40", "COLA .65"]][k], "26201c", "f0dca8")
		"cafe":
			for k in 2: board.call(w * .5 + (k - .5) * 1.9, 2.66, 1.76, .62, [["CAFECITO .35", "COLADA .75", "CORTADITO .60"], ["PASTELITOS .50", "MEDIANOCHE 2.75", "BATIDOS 1.50"]][k], "5a2418", "f4e0b0")
		"hardware":  # pegboard: one of everything, with its outline painted behind it so it goes back
			var x0 := c - wide * .5 + .5; var span := wide - 1.0; s.box("i.wood", Vector3(c, 1.9, .012), Vector3(span, 1.35, .024), Shape.tint("b08a58"), "xXyYZ"); var iron := Shape.tint("7c8084"); var grip := ["8a2a22", "c09a5a", "24406a", "c8a030"]
			for y in 7: for x in int(span / .16): s.quad("i.label", Vector3(x0 + .08 + x * .16 - .006, 1.32 + y * .19, .026), Vector3(x0 + .08 + x * .16 + .006, 1.32 + y * .19, .026), Vector3(x0 + .08 + x * .16 + .006, 1.332 + y * .19, .026), Vector3(x0 + .08 + x * .16 - .006, 1.332 + y * .19, .026), Shape.tint("5a4428"))
			for k in int(span / .30):
				var x := x0 + .18 + k * .30; var g := Shape.tint(grip[(k * 3 + b.id) % 4])
				match k % 6:
					0: s.box("i.wood", Vector3(x, 2.1, .05), Vector3(.032, .34, .028), g); s.box("i.metal", Vector3(x, 2.29, .05), Vector3(.15, .045, .04), iron)
					1: s.quad("i.metal", Vector3(x - .07, 1.75, .045), Vector3(x + .05, 1.75, .045), Vector3(x + .11, 2.3, .045), Vector3(x - .07, 2.3, .045), iron); s.box("i.wood", Vector3(x + .02, 2.36, .05), Vector3(.17, .13, .03), g)
					2: for q in 5: s.box("i.metal", Vector3(x - .08 + q * .042, 2.25 - q * .02, .04), Vector3(.018, .26 - q * .035, .012), iron); s.rod("i.metal", Vector3(x - .08 + q * .042, 2.38 - q * .002, .034), Vector3(x - .08 + q * .042, 2.38 - q * .002, .046), .018, .018, 7, iron)
					3: s.rod("i.fabric", Vector3(x, 2.2, .03), Vector3(x, 2.2, .10), .13, .13, 14, Shape.tint(["d8c89a", "c86a28"][k / 6 % 2])); s.rod("i.fabric", Vector3(x, 2.2, .101), Vector3(x, 2.2, .103), .06, .06, 12, Shape.tint("6a5a40"))
					4: for q in 3: s.rod("i.metal", Vector3(x - .08 + q * .08, 2.12, .05), Vector3(x - .08 + q * .08, 2.28, .05), .006, .006, 5, iron); s.rod("i.label", Vector3(x - .08 + q * .08, 2.28, .05), Vector3(x - .08 + q * .08, 2.38, .05), .016, .013, 7, g)
					5: s.box("i.metal", Vector3(x, 2.24, .045), Vector3(.05, .24, .03), iron); s.box("i.metal", Vector3(x + .02, 2.37, .045), Vector3(.12, .05, .03), g)
				var low := k % 3  # below: locks, chain, tape
				if low == 0: s.box("i.label", Vector3(x, 1.5, .03), Vector3(.13, .19, .012), Shape.tint("e8e0c8"), "xXyYZ"); s.box("i.metal", Vector3(x, 1.47, .05), Vector3(.06, .055, .03), Shape.tint("b89a48")); for e: float in [-.02, .02]: s.rod("i.metal", Vector3(x + e, 1.49, .05), Vector3(x + e, 1.54, .05), .006, .006, 5, iron)
				elif low == 1: for q in 3: s.rod("i.metal", Vector3(x - .07 + q * .07, 1.36, .035), Vector3(x - .07 + q * .07, 1.64, .035), .013, .013, 5, Shape.tint("8c8e90"))
				else: for q in 2: s.rod("i.label", Vector3(x - .06 + q * .12, 1.5, .03), Vector3(x - .06 + q * .12, 1.5, .075), .055, .055, 12, Shape.tint(["8a8c8e", "26282a"][q])); s.rod("i.label", Vector3(x - .06 + q * .12, 1.5, .076), Vector3(x - .06 + q * .12, 1.5, .078), .032, .032, 10, Shape.tint("d8c8a0"))
			board.call(c, 2.78, 2.6, .24, ["KEYS CUT"], "8a3a28", "f0e6cc")
		"thrift", "pharmacy":
			for y: float in [1.35, 1.82, 2.29]: shelf.call(c - wide * .5 + .6, c + wide * .5 - .6, y, .26)
			board.call(c, 2.78, 2.6, .24, [{"thrift": "ALL SALES FINAL", "pharmacy": "PRESCRIPTIONS"}[b.kind]], "2f5a52" if b.kind == "pharmacy" else "8a3a28", "f0e6cc")
		"pawn":
			for k in 5:  # guitars somebody meant to come back for
				var x := c - 2.6 + k * .62; var g := Shape.tint(["8a3a1c", "c08a40", "2a2624", "a8482a", "d8c8a0"][k]); s.rod("i.wood", Vector3(x, 1.62, .03), Vector3(x, 1.62, .09), .17, .17, 12, g); s.rod("i.wood", Vector3(x, 1.86, .03), Vector3(x, 1.86, .09), .125, .125, 12, g); s.box("i.wood", Vector3(x, 2.2, .07), Vector3(.045, .6, .03), Shape.tint("3a281a")); s.rod("i.label", Vector3(x, 1.75, .09), Vector3(x, 1.75, .093), .045, .045, 8, Shape.tint("14100c")); s.box("i.wood", Vector3(x, 2.54, .07), Vector3(.075, .13, .03), Shape.tint("3a281a"))
			shelf.call(c + 1.0, c + 3.6, 1.45, .3); shelf.call(c + 1.0, c + 3.6, 2.0, .3); board.call(c, 2.82, 2.4, .24, ["LOANS - WE BUY GOLD"], "1e1c1a", "e8b840")
		"records":
			for k in 24: var x := c - 2.6 + (k % 12) * .46; var y := 1.75 + (k / 12) * .48; var q := Color.from_hsv(r.randf(), r.randf_range(.3, .75), r.randf_range(.35, .9)); s.box("i.label", Vector3(x, y, .012), Vector3(.38, .38, .02), Shape.tint(q, .8), "xXyYZ"); s.box("i.label", Vector3(x, y + r.randf_range(-.1, .1), .024), Vector3(.30, r.randf_range(.03, .16), .002), Shape.tint(Color.from_hsv(r.randf(), .5, 1.0), .8), "Z")
			board.call(c, 2.72, 2.8, .26, ["NEW IN - FREESTYLE AND BASS"], "2a1c38", "ff9ac8")
		"barber": board.call(w * .6, 2.3, 1.5, .9, ["CUT 6.00", "SHAVE 4.00", "FLAT TOP 7.00", "KIDS 4.50"], "f0ead8", "8a2a20"); shelf.call(w * .6 - 2.6, w * .6 - 1.0, 1.7, .2)
		"laundry": board.call(w * .5, 2.55, 3.4, .52, ["WASH .75   DRY .25", "LAST LOAD 9 PM"], "2c5a78", "f0f0e4")
		"hotel": board.call(w * .5 + 3.0, 2.72, 1.9, .28, ["RECEPTION"], "4a2c20", "e8c070"); for k in 2: Furniture._art(s, 1, k, func(h: String, q := 1.0, g := 0.0) -> Color: return Shape.tint(h, q, g)); s.xf = s.xf * Transform3D(Basis.IDENTITY, Vector3(4.6, 0, 0))
		"clinic": board.call(w * .3, 1.9, .5, .8, ["E", "F P", "T O Z", "L P E D"], "f0eee4", "1a1a1a"); board.call(w * .6, 2.6, 2.6, .28, ["PLEASE TAKE A NUMBER"], "3a6a6a", "f0f0e4")
		"office": board.call(w * .5, 2.0, 1.8, 1.0, ["PAST DUE", "IS TOO LATE"], "d8cca8", "4a3a2c"); shelf.call(w * .72, w * .72 + 2.6, 1.7, .28)
		"bar": board.call(w * .6, 2.3, 1.8, .7, ["HAPPY HOUR", "4 TO 7", "NO TABS"], "14100e", "ffb040")
		"bank": board.call(w * .5, 2.7, 3.4, .3, ["TELLERS     NEW ACCOUNTS"], "3a2c20", "e8c878")
		"depot": board.call(w * .5, 2.6, 5.0, .9, ["TO            LEAVES   GATE", "KEY WEST       7:15    2", "ORLANDO        9:40    1", "ATLANTA       11:05    3"], "14181c", "f0e0b0")
		"gas": board.call(w * .5, 2.6, 3.0, .3, ["OIL - MAPS - CIGARETTES"], "a83428", "f8ecd0")
		"garage": board.call(w * .6, 2.6, 2.6, .5, ["ESTIMATES FREE", "CASH ONLY"], "e0b040", "1a1a1a"); for k in 8: s.rod("i.metal", Vector3(w * .25 + k * .22, 2.2, .04), Vector3(w * .25 + k * .22, 1.85 - (k % 3) * .08, .04), .018, .012, 5, Shape.tint("8a8e90"))
		"gym": board.call(w * .3, 2.6, 2.4, .7, ["NO SPITTING", "NO QUITTING"], "f0e6cc", "8a2a20"); for k in 4: board.call(w * .55 + k * 1.1, 2.4, .8, 1.1, [["FRI", "BOUT", "8 PM"], ["TITLE", "NIGHT"], ["GOLDEN", "GLOVES"], ["10", "ROUNDS"]][k], ["b83428", "e0b040", "2a5aa0", "d8d0b8"][k], "1a1816")
		"electronics": shelf.call(c - wide * .5 + .6, c + wide * .5 - .6, 1.6, .3); board.call(c, 2.7, 2.8, .28, ["VCR - STEREO - EASY TERMS"], "20242c", "5ad0ff")
		"books":
			for y: float in [1.1, 1.5, 1.9, 2.3]:
				s.box("i.wood", Vector3(c, y, .13), Vector3(wide - .8, .03, .26), Shape.tint("6a4a30")); var x := c - wide * .5 + .5
				while x < c + wide * .5 - .6: var t := r.randf_range(.025, .055); var h := r.randf_range(.2, .32); s.box("i.label", Vector3(x, y + .015 + h * .5, .12), Vector3(t, h, .19), Shape.tint(Color.from_hsv(r.randf(), r.randf_range(.2, .6), r.randf_range(.25, .7))), "xYZ"); x += t + .004
		"mart": board.call(w * .5, 2.72, 5.0, .34, ["COLD BEER - ICE - SANDWICHES"], "a83428", "f8ecd0")
	s.xf = old
	# A painted dado and rail, and a trail of wear where hands and chairs touch.
	if b.kind in ["diner", "cafe", "bar", "barber", "hotel", "police", "office", "records", "thrift"]:
		var tone := Shape.tint({"diner": "7a3a34", "cafe": "6a3a24", "bar": "2a1814", "barber": "4a6a64", "hotel": "8a6a5a", "police": "5a6a58", "office": "8a8068", "records": "3a2a44", "thrift": "7a6a50"}[b.kind], 1.9)
		for e: float in [.216, w - .216]:
			var n := 1.0 if e < 1.0 else -1.0
			var z0 := 0.0 if n < 0 else -11.4; var z1 := -11.4 if n < 0 else 0.0
			s.quad("i.plaster", Vector3(e, .1, z1), Vector3(e, .1, z0), Vector3(e, 1.0, z0), Vector3(e, 1.0, z1), Color(tone.r * .75, tone.g * .75, tone.b * .75, 1), [], tone)
			s.box("i.wood", Vector3(e + n * .012, 1.02, -5.7), Vector3(.035, .06, 11.4), Shape.tint("5a4030"), "xXyY")
