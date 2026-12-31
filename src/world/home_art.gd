class_name HomeArt
## Houses and apartment buildings: outside walls with real windows, roofs, porches, yards, and rooms that differ with who lives there.
## Local frame as in BuildingArt: x = u along the front, z = -v, street toward +z.

const H := BuildingArt.H
const UP := BuildingArt.UP
const WALLS := {"walkup": "plaster", "court": "plaster", "gallery": "plaster", "motel": "block", "rooming": "siding", "bungalow": "siding", "spanish": "plaster", "block": "block", "shotgun": "siding", "duplex": "block", "rows": "block", "tower": "concrete"}
const PALETTE := {"old": [["wallpaper", "d8c49a"], ["wallpaper", "c8b0a0"], ["plaster", "cdbf9a"]], "worker": [["plank", "9a7450"], ["plaster", "b8b49c"], ["plaster", "a8b4ac"]], "young": [["plaster", "c8b8a8"], ["plaster", "8fa8b4"], ["plank", "a8845c"]],
	"family": [["stripes", "d4bc94"], ["wallpaper", "c4c8a8"], ["plaster", "d8c0a8"]], "poor": [["plaster", "a49c84"], ["plaster", "9a9688"], ["wallpaper", "a89c7c"]], "rich": [["stripes", "dcc8b4"], ["plaster", "e4d8c8"], ["wallpaper", "d0c4b8"]],
	"night": [["plaster", "a0687c"], ["plaster", "5c5478"], ["plaster", "b09080"]], "artist": [["plaster", "e0dccc"], ["plaster", "c89868"], ["plaster", "a8b8a0"]]}
const FLOORS := {"old": [["carpet", "8a7a50"], ["wood", "8a6040"]], "worker": [["lino", "b0a488"], ["wood", "7a5438"]], "young": [["wood", "8a6040"], ["carpet", "6a5a58"]], "family": [["carpet", "a07850"], ["terrazzo", "c0ac90"], ["wood", "8a6040"]], "poor": [["lino", "8e8670"], ["concrete", "8e8a80"], ["wood", "5e4632"]],
	"rich": [["terrazzo", "d0c4b0"], ["carpet", "c0b098"]], "night": [["carpet", "7a3a44"], ["lino", "a89c90"]], "artist": [["wood", "9a7048"], ["concrete", "a09888"]]}

## What somebody has carried off, as "building:item"; the stand it stood on is still there.
static var gone := {}

static func P(u: float, y: float, v: float) -> Vector3: return Vector3(u, y, -v)

## One face of a wall between two plan points, seen from the side n points to. holes: [t0, t1, y0, y1] measured from a.
static func face(s: Shape, mat: String, a: Vector2, b: Vector2, n: Vector2, y0: float, y1: float, holes: Array, low: Color, high: Color, off := 0.0) -> void:
	var e := Vector2(-n.y, n.x) * -1.0  # left to right as seen from the front, in plan coordinates
	var n3 := Vector3(n.x, 0, -n.y); var e3 := Vector3.UP.cross(n3); e = Vector2(e3.x, -e3.z)
	var len := a.distance_to(b); var cut := []
	if len < .02: return
	if (b - a).dot(e) < 0.0: a = b; for h: Array in holes: cut.append([len - h[1], len - h[0], h[2], h[3]])
	else: cut = holes
	var ts := [0.0, len]
	for h: Array in cut: ts.append(clampf(h[0], 0, len)); ts.append(clampf(h[1], 0, len))
	ts.sort(); var o := a + n * off
	var shade := func(y: float) -> Color: return low.lerp(high, clampf(y / 1.3, 0.0, 1.0))
	for i in ts.size() - 1:
		var t0: float = ts[i]; var t1: float = ts[i + 1]
		if t1 - t0 < .01: continue
		var m := (t0 + t1) * .5; var ys := [y0]
		var over := cut.filter(func(h: Array) -> bool: return m > h[0] and m < h[1]); over.sort_custom(func(p: Array, q: Array) -> bool: return p[2] < q[2])
		for h: Array in over: ys.append(clampf(h[2], y0, y1)); ys.append(clampf(h[3], y0, y1))
		ys.append(y1)
		var p0 := o + e * t0; var p1 := o + e * t1
		for k in range(0, ys.size(), 2):
			var lo: float = ys[k]; var hi: float = ys[k + 1]
			if hi - lo < .01: continue
			var bands := [lo, hi] if lo > 1.2 or hi < 1.4 else [lo, 1.3, hi]
			for q in bands.size() - 1:
				var l: float = bands[q]; var g: float = bands[q + 1]
				s.quad(mat, P(p0.x, l, p0.y), P(p1.x, l, p1.y), P(p1.x, g, p1.y), P(p0.x, g, p0.y), shade.call(l), [], shade.call(g))

static func _box(s: Shape, mat: String, a: Vector2, b: Vector2, n: Vector2, out0: float, out1: float, y0: float, y1: float, col: Color) -> void:
	var p := a + n * out0; var q := b + n * out1; var c := (p + q) * .5; var d := (p - q).abs()
	s.box(mat, P(c.x, (y0 + y1) * .5, c.y), Vector3(maxf(d.x, .01), y1 - y0, maxf(d.y, .01)), col)

static func _door_holes(b: Dictionary, a: Vector2, z: Vector2) -> Array:
	var o := []; var e := (z - a).normalized()
	for d: Dictionary in b.doors:
		var q := Vector2(d.u, 0)
		if absf(a.y) < .01 and absf(z.y) < .01 and q.x > a.x and q.x < z.x: o.append([(q - a).dot(e) - .55, (q - a).dot(e) + .55, 0.0, 2.32])
	var p: Dictionary = b.plan
	if not p.open.is_empty() or p.get("front", 0.0) > 0.0:  # flats and the hall open onto the court, or a gallery
		for u: Dictionary in p.units:
			var t := (u.door as Vector2 - a).dot(e)
			if absf((u.door as Vector2 - a).cross(e)) < .15 and t > .3 and t < a.distance_to(z) - .3: o.append([t - .5, t + .5, 0.0, 2.15])
		var c: Rect2 = p.open[0] if not p.open.is_empty() else Rect2()
		if c.size.y > 0.0 and absf(a.y - c.end.y) < .01 and absf(z.y - c.end.y) < .01: var t := (Vector2(b.width * .5, c.end.y) - a).dot(e); o.append([t - .9, t + .9, 0.0, 2.6])
	return o

static func _window_holes(p: Dictionary, a: Vector2, z: Vector2, n: Vector2) -> Array:
	var o := []; var e := (z - a).normalized()
	for w: Dictionary in p.windows:
		if (w.n as Vector2).dot(n) > .9 and absf((w.m - a).dot(n)) < .1:
			var t: float = (w.m - a).dot(e)
			if t > 0.0 and t < a.distance_to(z): o.append([t - w.half, t + w.half, w.y0, w.y1])
	return o

static func facade(b: Dictionary) -> Shape:
	var s := Shape.new(); s.xf = BuildingArt.frame(b)
	var r := BuildingArt.rng(b); var p: Dictionary = b.plan; var st: String = b.style; var w: float = b.width; var d: float = b.depth
	var tint := Color(b.tint); var wall := Shape.tint(tint, r.randf_range(.86, .98)); var low := BuildingArt._k(wall, .66); var trim := Shape.tint(tint.lerp(Color.WHITE, .6)); var dark := Shape.tint(tint.darkened(.5))
	if st in ["bungalow", "shotgun", "rooming", "block", "duplex"]: trim = Shape.tint(["ece6d6", "e4dcc4", "5a7a70", "8a4a3c", "4a6478", "d8c8a0"][r.randi() % 6])
	var accent := Shape.tint(["5fa8a0", "d88a78", "7a98b8", "c8a050", "b87a90", "7a9a6a"][r.randi() % 6]); var mat: String = WALLS[st]
	if st in ["duplex", "rows"] and r.randf() < .4: mat = "plaster"
	var flat: bool = st in ["walkup", "court", "gallery", "motel", "rows", "tower"] or st == "block" and b.id % 3 == 0
	var eave: float = H + (b.floors - 1) * UP + .02; var top := eave + (.75 if flat else 0.0)
	if st == "tower": _tower(s, b, r, wall, trim); _yard(s, b, r, trim); return s
	var ups: Array = b.get("uppers", []); var lid: float = H if not ups.is_empty() else top
	_walls(s, b, mat, lid, wall, low, trim)
	for k in ups.size(): _storey(s, ups[k], mat, (top - ups[k].base) if k == ups.size() - 1 else UP, wall, trim, accent, r)
	for e: Array in Homes.edges(p, w, d):
		var a: Vector2 = e[0]; var z: Vector2 = e[1]; var n: Vector2 = e[2]
		var len := a.distance_to(z); var along := (z - a) / len
		if flat: face(s, mat, a, z, -n, eave, top, [], wall, wall, .2)
		if not ups.is_empty(): continue
		# Upstairs: the same rhythm of windows, one floor up.
		for f in b.floors - 1:
			var y: float = H + f * UP + .8; var bays := maxi(1, int(len / 3.1))
			for i in bays:
				var c := a + along * len * (i + .5) / bays; _window(s, c, along, n, .55 if i % 3 != 1 else .75, y, y + 1.35, trim, r, st, true)
	for o: Dictionary in p.windows: _window(s, o.m, o.along, o.n, o.half, o.y0, o.y1, trim, r, st, false, o.bath, p.door)
	# Roof.
	var hall := Rect2(0, 0, w, d)
	if flat:
		var pieces := [hall]
		if not p.open.is_empty(): var c: Rect2 = p.open[0]; pieces = [Rect2(0, 0, c.position.x, d), Rect2(c.end.x, 0, w - c.end.x, d), Rect2(c.position.x, c.end.y, c.size.x, d - c.end.y)]
		for q: Rect2 in pieces: s.quad("concrete", P(q.position.x, eave, q.position.y), P(q.end.x, eave, q.position.y), P(q.end.x, eave, q.end.y), P(q.position.x, eave, q.end.y), Shape.tint("8d8981"))
		for e: Array in Homes.edges(p, w, d): _box(s, "plaster", e[0], e[1], e[2], .06, -.24, top - .02, top + .1, trim)
		for k in 1 + r.randi() % 3: s.box("metal", P(r.randf_range(1.5, 4.0) if k % 2 else r.randf_range(w - 4.0, w - 1.5), eave + .45, r.randf_range(2.0, d - 2.0)), Vector3(1.0, .9, .9), Shape.tint("8f938f"), "xXYzZ")
		if st != "motel": aerial(s, P(w * .3, eave, d * .7), r)
	else:
		var rmat := "rooftile" if st == "spanish" or st == "block" and b.id % 2 == 0 else "shingle"; var rc := Shape.tint(["b0603c", "a8583a", "b87048"][r.randi() % 3]) if rmat == "rooftile" else Shape.tint(["6a6058", "5a5a56", "7a6a58", "54604f", "6e4e44"][r.randi() % 5])
		if st in ["shotgun", "bungalow", "rooming"]: gable(s, hall, eave, w * (.24 if st == "bungalow" else .30), false, .5, rmat, rc, mat, wall, trim)
		elif st == "duplex": gable(s, hall, eave, d * .22, true, .5, rmat, rc, mat, wall, trim)
		else: hip(s, hall, eave, minf(w, d) * .20, .6, rmat, rc, trim)
		if st in ["bungalow", "rooming", "shotgun"] and r.randf() < .5: s.box("brick", P(w * .72, eave + 1.0, d * .6), Vector3(.6, 2.4, .6), Shape.tint("8a5a48"), "xXYzZ")
		aerial(s, P(w * .3, eave + .6, d * .6), r)
	match st:
		"walkup": _walkup(s, b, r, top, trim, accent, wall, mat)
		"court": _court(s, b, r, top, trim, accent, wall, mat)
		"gallery", "motel": _gallery(s, b, r, trim, accent, wall)
		"rows": _stoops(s, b, r, trim, accent)
		"duplex", "block": _stoops(s, b, r, trim, accent)
		"bungalow", "shotgun", "rooming": _porch(s, b, r, trim, accent, wall)
		"spanish": _arcade(s, b, r, trim, wall)
	_yard(s, b, r, trim)
	var at := number_spot(b); StrokeFont.draw(s, "i.label", b.address.get_slice(" ", 0), P(at.x, at.y, -at.z), .16, .012, Shape.tint("2a2622" if wall.get_luminance() > .2 else "e8e0cc"))
	return s

## The outside walls of one floor, cut for its windows and doors, and solid but for the doors.
static func _walls(s: Shape, b: Dictionary, mat: String, top: float, wall: Color, low: Color, trim: Color) -> void:
	var p: Dictionary = b.plan
	for e: Array in Homes.edges(p, b.width, b.depth):
		var a: Vector2 = e[0]; var z: Vector2 = e[1]; var n: Vector2 = e[2]; var len := a.distance_to(z); var along := (z - a) / len
		var gaps := _door_holes(b, a, z); face(s, mat, a, z, n, 0.0, top, _window_holes(p, a, z, n) + gaps, low, wall)
		gaps.sort_custom(func(x: Array, q: Array) -> bool: return x[0] < q[0]); var t := 0.0
		for g: Array in gaps + [[len, len, 0, 0]]:
			if g[0] - t > .05:
				var m: Vector2 = a + along * (t + g[0]) * .5 - n * .1; s.solid(P(m.x, top * .5, m.y), Vector3(absf(along.x) * (g[0] - t) + absf(n.x) * .2, top, absf(along.y) * (g[0] - t) + absf(n.y) * .2))
			t = g[1]
		for g: Array in gaps:
			var m: Vector2 = a + along * (g[0] + g[1]) * .5 - n * .1; s.solid(P(m.x, (top + g[3]) * .5, m.y), Vector3(absf(along.x) * (g[1] - g[0]) + absf(n.x) * .2, top - g[3], absf(along.y) * (g[1] - g[0]) + absf(n.y) * .2))
			for q: float in [g[0], g[1]]: var c := a + along * q; _box(s, "wood", c - along * .05, c + along * .05, n, .03, -.22, 0.0, g[3], trim)  # frame round the doorway
			_box(s, "wood", a + along * (g[0] - .05), a + along * (g[1] + .05), n, .03, -.22, g[3] - .02, g[3] + .1, trim)

## A floor over the first: its own windows, and a walkway where it has one.
static func _storey(s: Shape, b: Dictionary, mat: String, top: float, wall: Color, trim: Color, accent: Color, r: RandomNumberGenerator) -> void:
	var old := s.xf; s.xf = BuildingArt.frame(b); var p: Dictionary = b.plan; var iron := Shape.tint("e4dcc8" if b.on % 2 else "3a4a4c"); var slab := Shape.tint("b8b0a0")
	_walls(s, b, mat, top, wall, wall, trim)
	for o: Dictionary in p.windows: _window(s, o.m, o.along, o.n, o.half, o.y0, o.y1, trim, r, b.style, false, o.bath)
	if b.style == "walkup": for x: float in [0.0, b.width]: for k in 3: _window(s, Vector2(x, 17.2 + k * 3.6), Vector2(0, 1), Vector2(-1.0 if x < 1.0 else 1.0, 0), .6, .92, 2.1, trim, r, b.style, true)
	for q: Rect2 in p.decks: s.box("concrete", P(q.get_center().x, -.08, q.get_center().y), Vector3(q.size.x, .16, q.size.y), slab)
	if p.front > 0.0:
		var v: float = p.front - Homes.DECK; var q: Rect2 = p.stair.r; var cut: Array = p.cuts
		if not p.top: _flight(s, q, UP, slab, iron, false)
		for e: Array in p.rails: fence(s, P(e[0].x, 0, e[0].y), P(e[1].x, 0, e[1].y), iron)
		for c: Vector2 in cut:  # the landings, on posts
			fence(s, P(c.x, 0, .05), P(c.y, 0, .05), iron); var e: float = c.y - .05 if c.x > q.position.x else c.x + .05; fence(s, P(e, 0, .05), P(e, 0, v + .05), iron)
			for x: float in ([c.x + .1, c.y - .1] if c.x > q.position.x else [c.x + .1]): var drop: float = b.base - Homes.base_of(b.level - 1); s.box("concrete", P(x, -drop * .5 - .08, .02), Vector3(.14, drop - .16, .14), trim, "xXzZ", true)
		for u: Dictionary in p.units: s.rod("i.label", P(u.door.x + .62, 1.8, p.front - .02), P(u.door.x + .62, 1.95, p.front - .08), .05, .05, 6, Shape.tint("ffd890", 1.0, .75))
	elif not p.decks.is_empty():
		var c: Rect2 = p.open[0]; var k: float = p.decks[0].size.x - .05; var x0 := c.position.x + k; var x1 := c.end.x - k; var y := c.end.y - k
		fence(s, P(x0, 0, .05), P(x0, 0, y), iron); fence(s, P(x1, 0, .05), P(x1, 0, y), iron); fence(s, P(x0, 0, y), P(x1, 0, y), iron)
		fence(s, P(c.position.x, 0, .05), P(x0, 0, .05), iron); fence(s, P(x1, 0, .05), P(c.end.x, 0, .05), iron)
		for u: Dictionary in p.units: if u.door.y < c.end.y - .1: var n := 1.0 if u.door.x < c.get_center().x else -1.0; s.rod("i.label", P(u.door.x + n * .06, 1.95, u.door.y + .72), P(u.door.x + n * .06, 2.12, u.door.y + .72), .05, .06, 7, Shape.tint("ffd090", 1.0, .8))
	s.xf = old

## A railing nobody walks through.
static func fence(s: Shape, a: Vector3, b: Vector3, col: Color) -> void:
	if a.distance_to(b) < .15: return
	_rail(s, a, b, col, 1.0, .16); var d := (b - a).abs(); s.solid((a + b) * .5 + Vector3(0, .55, 0), Vector3(maxf(d.x, .06), 1.1, maxf(d.z, .06)))

## Concrete steps along a front, between two stringers, with a rail on either side. It climbs toward +u.
static func _flight(s: Shape, q: Rect2, rise: float, slab: Color, iron: Color, ground: bool) -> void:
	var n := roundi(rise / .185); var run := q.size.x / n; var up := rise / n; var mid := q.get_center().y; var deep := q.size.y
	for k in n: s.box("concrete", P(q.position.x + (k + .5) * run, (k + 1) * up - .035, mid), Vector3(run + .04, .07, deep - .06), slab); s.box("concrete", P(q.position.x + k * run + .02, (k + .5) * up, mid), Vector3(.03, up, deep - .08), BuildingArt._k(slab, .75), "xX")
	# The slab the steps are cast on: without it the flight is a stack of boards seen from behind.
	var tilt := Basis(Vector3.BACK, atan2(rise, q.size.x)); var long := Vector2(q.size.x, rise).length(); var c := P(q.get_center().x, rise * .5, mid); var old := s.xf
	s.xf = old * Transform3D(tilt, c + Vector3(.08, -.20, 0)); s.box("concrete", Vector3.ZERO, Vector3(long - .1, .12, deep - .1), BuildingArt._k(slab, .92)); s.xf = old
	for e: float in [-1.0, 1.0]:
		s.xf = old * Transform3D(tilt, c + Vector3(0, -.06, e * (deep * .5 - .02))); s.box("concrete", Vector3.ZERO, Vector3(long, .32, .07), BuildingArt._k(slab, .88)); s.xf = old
		var z := mid - e * (deep * .5 - .02); var a := P(q.position.x + .1, up, z); var b := P(q.end.x, rise, z); _rail(s, a, b, iron, .95, .2)
		s.solid(P(q.get_center().x + .1, rise * .5 + .5, z), Vector3(q.size.x - .2, rise + 1.0, .06))
	if ground: s.solid(P(q.end.x - .05, rise * .5 - .3, mid), Vector3(.1, rise - .6, deep))
	if ground: s.box("concrete", P(q.position.x - .35, .012, mid), Vector3(.9, .024, deep), slab, "xXYzZ")

## Where the house number hangs: on wall beside the door, clear of every window and lamp, or over the door when there is none.
static func number_spot(b: Dictionary) -> Vector3:
	var p: Dictionary = b.plan; var du: float = b.doors[0].u; var y := 1.86; var half := StrokeFont.width(b.address.get_slice(" ", 0), .16) * .5
	if p.has("gate"): return Vector3(du + p.gate * .5 - .35, y, .165)  # on the pier of the gateway
	for x: float in [du + .72 + half, du - .98 - half, du + 1.0 + half, du - 1.3 - half]:
		var clear: bool = x - half > .12 and x + half < b.width - .12
		for o: Dictionary in p.windows: if absf(o.m.y) < .1 and absf(o.m.x - x) < o.half + half + .12: clear = false
		for d: Dictionary in b.doors: if absf(d.u - x) < .62 + half: clear = false
		if clear: return Vector3(x, y, .012)
	return Vector3(du, 2.54, .012)

## A window from outside: frame, sill, glass, and whatever that house does against sun and thieves.
static func _window(s: Shape, c: Vector2, along: Vector2, n: Vector2, half: float, y0: float, y1: float, trim: Color, r: RandomNumberGenerator, style: String, blind: bool, bath := false, door := -99.0) -> void:
	var a := c - along * half; var b := c + along * half
	for q: Vector2 in [a, b]: _box(s, "wood", q - along * .045, q + along * .045, n, .035, -.2, y0, y1, trim)
	_box(s, "wood", a - along * .045, b + along * .045, n, .035, -.2, y1 - .02, y1 + .07, trim); _box(s, "wood", a - along * .1, b + along * .1, n, .10, -.2, y0 - .07, y0 + .01, trim)
	var n3 := Vector3(n.x, 0, -n.y); var e3 := Vector3.UP.cross(n3); var o := P(c.x, 0, c.y) - n3 * .09
	if blind:
		o = P(c.x, 0, c.y) + n3 * .012; s.quad("window", o - e3 * half + Vector3(0, y0, 0), o + e3 * half + Vector3(0, y0, 0), o + e3 * half + Vector3(0, y1, 0), o - e3 * half + Vector3(0, y1, 0), trim, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf(), 0))
	else:
		s.quad("glass", o - e3 * half + Vector3(0, y0, 0), o + e3 * half + Vector3(0, y0, 0), o + e3 * half + Vector3(0, y1, 0), o - e3 * half + Vector3(0, y1, 0), Color.WHITE)
		if bath: s.quad("i.label", o - n3 * .02 - e3 * half + Vector3(0, y0, 0), o - n3 * .02 + e3 * half + Vector3(0, y0, 0), o - n3 * .02 + e3 * half + Vector3(0, y1, 0), o - n3 * .02 - e3 * half + Vector3(0, y1, 0), Shape.tint("8a9498", .5, .02))
	_box(s, "wood", a, b, n, -.06, -.1, (y0 + y1) * .5 - .02, (y0 + y1) * .5 + .02, trim)
	if style in ["block", "duplex", "gallery", "motel", "rows"] and not bath and not blind and r.randf() < .5:  # jalousies, cranked half open
		for k in 9: var y := y0 + .06 + k * (y1 - y0) / 9.0; s.box("metal", P(c.x, y, c.y) + n3 * .02, Vector3(absf(along.x) * (half * 2 - .1) + absf(n.x) * .05, .012, absf(along.y) * (half * 2 - .1) + absf(n.y) * .05), Shape.tint("b8c4c4"), "yYxXzZ")
	if style in ["walkup", "court"]: _box(s, "plaster", a - along * .25, b + along * .25, n, .5, 0.0, y1 + .16, y1 + .26, trim)
	elif style in ["bungalow", "rooming", "spanish"] and r.randf() < .5 and not (n.y < -.5 and absf(c.x - door) < half + 1.15):
		for q: float in [-1.0, 1.0]: var m := c + along * q * (half + .27); _box(s, "wood", m - along * .19, m + along * .19, n, .05, .0, y0 - .02, y1 + .02, Shape.tint(["3f5a52", "5a3a2c", "34506a", "e4dcc8"][int(c.x * 3.0 + 1.0) % 4 if style == "spanish" else 0], .9))
	if r.randf() < (.10 if blind else .16) and not bath: s.box("metal", P(c.x, y0 + .22, c.y) + n3 * .18, Vector3(.62, .42, .45) if absf(n.y) > .5 else Vector3(.45, .42, .62), Shape.tint("a8a69a"))
	elif style in ["shotgun", "block", "rows", "duplex"] and r.randf() < .35 and not blind and not bath: bars(s, c, along, n, half, y0, y1, Shape.tint("e4dcc8" if r.randf() < .5 else "2a2a2c"))

static func bars(s: Shape, c: Vector2, along: Vector2, n: Vector2, half: float, y0: float, y1: float, col: Color) -> void:
	for k in 6: var m := c + along * lerpf(-half, half, k / 5.0) + n * .09; s.rod("metal", P(m.x, y0, m.y), P(m.x, y1, m.y), .011, .011, 4, col, false)
	for y: float in [y0 + .08, (y0 + y1) * .5, y1 - .08]: var p := c - along * half + n * .09; var q := c + along * half + n * .09; s.rod("metal", P(p.x, y, p.y), P(q.x, y, q.y), .011, .011, 4, col, false)

static func aerial(s: Shape, at: Vector3, r: RandomNumberGenerator) -> void:
	var c := Shape.tint("9a9c98"); s.rod("metal", at, at + Vector3(0, 2.4, 0), .018, .014, 4, c, false); var y := Basis(Vector3.UP, r.randf() * TAU)
	s.rod("metal", at + Vector3(0, 2.3, 0) + y * Vector3(-.7, 0, 0), at + Vector3(0, 2.3, 0) + y * Vector3(.7, 0, 0), .01, .01, 3, c, false)
	for k in 6: s.rod("metal", at + Vector3(0, 2.3, 0) + y * Vector3(-.6 + k * .24, 0, -.45 + k * .04), at + Vector3(0, 2.3, 0) + y * Vector3(-.6 + k * .24, 0, .45 - k * .04), .006, .006, 3, c, false)

## --- roofs ---
static func _slope(s: Shape, mat: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	# a, b along the eave, c, d along the ridge: tiles run down the slope.
	var w := a.distance_to(b); var h := ((a + b) * .5).distance_to((c + d) * .5); var e := (b - a) / maxf(w, .01)
	s.quad(mat, a, b, c, d, col, [Vector2(0, h), Vector2(w, h), Vector2((c - a).dot(e), 0), Vector2((d - a).dot(e), 0)]); s.quad("wood", b - Vector3(0, .06, 0), a - Vector3(0, .06, 0), d - Vector3(0, .06, 0), c - Vector3(0, .06, 0), Shape.tint("4a4038", .7))

static func gable(s: Shape, q: Rect2, y: float, rise: float, across: bool, over: float, mat: String, col: Color, wmat: String, wall: Color, trim: Color) -> void:
	var g := q.grow(over); var drop := rise * over / ((q.size.y if across else q.size.x) * .5); var c := q.get_center(); var lo := y - drop; var hi := y + rise
	if across:
		_slope(s, mat, P(g.position.x, lo, g.position.y), P(g.end.x, lo, g.position.y), P(g.end.x, hi, c.y), P(g.position.x, hi, c.y), col); _slope(s, mat, P(g.end.x, lo, g.end.y), P(g.position.x, lo, g.end.y), P(g.position.x, hi, c.y), P(g.end.x, hi, c.y), col)
		s.quad(wmat, P(q.position.x, y, q.end.y), P(q.position.x, y, q.position.y), P(q.position.x, hi, c.y), P(q.position.x, hi, c.y + .001), wall); s.quad(wmat, P(q.end.x, y, q.position.y), P(q.end.x, y, q.end.y), P(q.end.x, hi, c.y + .001), P(q.end.x, hi, c.y), wall)
		for v: float in [g.position.y, g.end.y]: s.box("wood", P(c.x, lo - .06, v), Vector3(g.size.x, .16, .04), trim)
	else:
		_slope(s, mat, P(g.position.x, lo, g.end.y), P(g.position.x, lo, g.position.y), P(c.x, hi, g.position.y), P(c.x, hi, g.end.y), col); _slope(s, mat, P(g.end.x, lo, g.position.y), P(g.end.x, lo, g.end.y), P(c.x, hi, g.end.y), P(c.x, hi, g.position.y), col)
		s.quad(wmat, P(q.position.x, y, q.position.y), P(q.end.x, y, q.position.y), P(c.x + .001, hi, q.position.y), P(c.x, hi, q.position.y), wall); s.quad(wmat, P(q.end.x, y, q.end.y), P(q.position.x, y, q.end.y), P(c.x, hi, q.end.y), P(c.x + .001, hi, q.end.y), wall)
		for e: float in [-1.0, 1.0]:  # barge boards, and a louvred vent
			for v: float in [g.position.y, g.end.y]: var a := P(c.x + e * g.size.x * .5, lo - .08, v); var z := P(c.x, hi - .08, v); s.quad("wood", a if e < 0 else z, z if e < 0 else a, (z if e < 0 else a) + Vector3(0, .16, 0), (a if e < 0 else z) + Vector3(0, .16, 0), trim); s.quad("wood", z if e < 0 else a, a if e < 0 else z, (a if e < 0 else z) + Vector3(0, .16, 0), (z if e < 0 else a) + Vector3(0, .16, 0), trim)
		for k in 5: s.box("wood", P(c.x, y + rise * .42 + k * .09, q.position.y - .03), Vector3(.7 - k * .08, .05, .05), trim)

static func hip(s: Shape, q: Rect2, y: float, rise: float, over: float, mat: String, col: Color, trim: Color) -> void:
	var g := q.grow(over); var half := minf(q.size.x, q.size.y) * .5; var lo := y - rise * over / half; var hi := y + rise; var c := q.get_center(); var long := q.size.x >= q.size.y; var k := absf(q.size.x - q.size.y) * .5
	var a := P(c.x - (k if long else 0.0), hi, c.y - (0.0 if long else k)); var b := P(c.x + (k if long else 0.0), hi, c.y + (0.0 if long else k))  # ridge ends
	var fl := P(g.position.x, lo, g.position.y); var fr := P(g.end.x, lo, g.position.y); var bl := P(g.position.x, lo, g.end.y); var br := P(g.end.x, lo, g.end.y); var t := Vector3(.001, 0, .001)
	if long: _slope(s, mat, fl, fr, b, a, col); _slope(s, mat, br, bl, a, b, col); _slope(s, mat, bl, fl, a, a - t, col); _slope(s, mat, fr, br, b + t, b, col)
	else: _slope(s, mat, fl, fr, a + t, a, col); _slope(s, mat, br, bl, b, b + t, col); _slope(s, mat, bl, fl, a, b, col); _slope(s, mat, fr, br, b, a, col)
	for v: float in [g.position.y, g.end.y]: s.box("wood", P(c.x, lo - .05, v), Vector3(g.size.x, .14, .04), trim)
	for u: float in [g.position.x, g.end.x]: s.box("wood", P(u, lo - .05, c.y), Vector3(.04, .14, g.size.y), trim)

## --- what gives each kind its face ---
static func _walkup(s: Shape, b: Dictionary, r: RandomNumberGenerator, top: float, trim: Color, accent: Color, wall: Color, mat: String) -> void:
	var w: float = b.width; var du: float = b.plan.door
	for k in 3: var ww: float = [6.2, 4.2, 2.2][k]; s.box(mat, P(du, top + .3 + k * .42, .1), Vector3(ww, .5, .4), wall, "xXYzZ")
	for k in 3: s.box("plaster", P(du - .7 + k * .7, top * .5 + 1.6, -.06), Vector3(.16, top - 3.4, .18), accent if k == 1 else trim, "xXYyZ")
	for f in b.floors - 1: for q in 3: s.box("plaster", P(w * .5, H + f * UP - .1 + q * .12, -.03), Vector3(w + .06, .05, .08), accent, "xXyYZ")
	if b.id % 2 == 0: for e: float in [.9, w - .9]: s.rod("plaster", P(e, top - 1.2, -.02), P(e, top - 1.2, -.08), .42, .42, 16, trim); s.rod("window", P(e, top - 1.2, -.08), P(e, top - 1.2, -.09), .32, .32, 16, Shape.tint("30404a"))
	s.box("plaster", P(du, 2.74, -1.0), Vector3(4.2, .16, 2.0), trim); s.box("plaster", P(du, 2.74, -2.01), Vector3(4.24, .07, .02), accent, "Z")
	for e: float in [-1.0, 1.0]: s.rod("metal", P(du + e * 1.85, 0, -1.6), P(du + e * 1.85, 2.68, -1.6), .05, .05, 8, trim); s.solid(P(du + e * 1.85, 1.3, -1.6), Vector3(.12, 2.6, .12))
	StrokeFont.draw(s, "i.label", b.name, P(du, 3.05, -1.9), minf(.30, 4.0 / StrokeFont.width(b.name, 1.0)), .017, Shape.tint("3b342c"))

static func _court(s: Shape, b: Dictionary, r: RandomNumberGenerator, top: float, trim: Color, accent: Color, wall: Color, mat: String) -> void:
	var c: Rect2 = b.plan.open[0]; var u := c.get_center().x; var g := c.size.x
	# A gateway with the name over it, and flagstones running back past the fountain.
	for e: float in [-1.0, 1.0]: s.box(mat, P(u + e * (g * .5 - .35), 1.45, .1), Vector3(.7, 2.9, .5), wall, "xXyYzZ", true, .7)
	s.box(mat, P(u, 3.05, .1), Vector3(g, .5, .5), wall); s.box("plaster", P(u, 3.34, .1), Vector3(g + .2, .1, .62), trim); StrokeFont.draw(s, "i.label", b.name, P(u, 3.05, -.17), minf(.28, (g - .8) / StrokeFont.width(b.name, 1.0)), .016, Shape.tint("3b342c"))
	s.quad("grass", P(c.position.x, .012, 0), P(c.end.x, .012, 0), P(c.end.x, .012, c.end.y), P(c.position.x, .012, c.end.y), Shape.tint("5a8040"))
	for k in int(c.end.y / 1.1): s.box("concrete", P(u, .016, .55 + k * 1.1), Vector3(1.7, .02, 1.0), Shape.tint("c4b498", r.randf_range(.85, 1.05)), "Y")
	for un: Dictionary in b.plan.units:
		if un.door.y < c.end.y - .1: s.box("concrete", P((un.door.x + u) * .5, .017, un.door.y), Vector3(absf(un.door.x - u), .02, .9), Shape.tint("bcae94"), "Y"); var n := 1.0 if un.door.x < u else -1.0; s.box("plaster", P(un.door.x + n * .35, 2.42, un.door.y), Vector3(.7, .08, 1.5), trim); s.rod("i.label", P(un.door.x + n * .06, 1.95, un.door.y + .72), P(un.door.x + n * .06, 2.12, un.door.y + .72), .05, .06, 7, Shape.tint("ffd090", 1.0, .8))
	if not b.has("uppers"): for f in b.floors - 1: for e: float in [-1.0, 1.0]: s.box("plaster", P(u + e * (g * .5 - .02), H + f * UP - .1, c.end.y * .5), Vector3(.12, .12, c.end.y), accent)

static func _rail(s: Shape, a: Vector3, b: Vector3, col: Color, h := .95, gap := .22) -> void:
	s.rod("metal", a + Vector3(0, h, 0), b + Vector3(0, h, 0), .022, .022, 5, col, false); s.rod("metal", a + Vector3(0, .08, 0), b + Vector3(0, .08, 0), .014, .014, 4, col, false)
	var n := maxi(1, int(a.distance_to(b) / gap)); for k in n + 1: var p := a.lerp(b, float(k) / n); s.rod("metal", p, p + Vector3(0, h, 0), .009, .009, 3, col, false)

static func _gallery(s: Shape, b: Dictionary, r: RandomNumberGenerator, trim: Color, accent: Color, wall: Color) -> void:
	var w: float = b.width; var motel: bool = b.style == "motel"; var walk := 1.5; var iron := Shape.tint("e4dcc8" if b.id % 2 else "3a4a4c")
	var stair: Rect2 = b.plan.get("stair", {}).get("r", Rect2()); var tall: float = H + (b.floors - 1) * UP - .1
	s.box("concrete", P(w * .5, tall - .08, -walk * .5), Vector3(w, .16, walk), Shape.tint("b8b0a0"))
	if stair.size.x > 0.0: _flight(s, stair, H, Shape.tint("b8b0a0"), iron, true)
	elif not b.has("uppers"): for f in b.floors - 1: s.box("concrete", P(w * .5, H + f * UP - .18, -walk * .5), Vector3(w, .16, walk), Shape.tint("b8b0a0")); _rail(s, P(.05, H + f * UP - .1, -walk + .05), P(w - .05, H + f * UP - .1, -walk + .05), iron, 1.0, .3)
	for k in int(w / 5.6) + 1:
		var u := minf(w - .12, .12 + k * 5.6); for d: Dictionary in b.doors: if absf(u - d.u) < .8: u += 1.0
		for q: Vector2 in [Vector2(stair.position.x - Homes.LANDING, stair.position.x), Vector2(stair.end.x, stair.end.x + Homes.LANDING)]: if stair.size.x > 0.0 and u > q.x - .2 and u < q.y + .2: u = q.x - .3 if q.x < stair.position.x else q.y + .3
		s.box("concrete", P(u, (tall - .1) * .5, -walk + .12), Vector3(.18, tall - .1, .18), trim, "xXzZ", true)
	if motel:
		var neon := Shape.tint(b.neon); var set: float = b.setback; s.quad("asphalt", P(-1.4, .008, -set), P(w + 1.4, .008, -set), P(w + 1.4, .008, -walk - .1), P(-1.4, .008, -walk - .1), Shape.tint("6a686c"))
		for k in int((w - 6.0) / 2.9): if 7.8 + k * 2.9 < stair.position.x - 2.6 or 7.8 + k * 2.9 > stair.end.x + 2.0: s.box("concrete", P(6.4 + k * 2.9, .012, -4.2), Vector3(.1, .01, 4.6), Shape.tint("d0ccbc"), "Y"); s.box("concrete", P(7.8 + k * 2.9, .1, -2.1), Vector3(1.7, .13, .18), Shape.tint("b8b0a0"), "xXYzZ")
		var at := P(2.0, 0, -set + 1.0); s.box("metal", at + Vector3(0, 3.6, 0), Vector3(.3, 7.2, .5), Shape.tint("5a6a70"), "xXYzZ"); s.box("metal", at + Vector3(1.6, 5.9, 0), Vector3(3.6, 1.7, .4), Shape.tint("243038")); s.solid(at + Vector3(0, 1.5, 0), Vector3(.4, 3, .6))
		var words: PackedStringArray = b.name.split(" ")
		for e: float in [-1.0, 1.0]:
			var old := s.xf; s.xf = old * Transform3D(Basis(Vector3.UP, 0.0 if e > 0 else PI), at + Vector3(1.6, 0, 0)); StrokeFont.draw(s, "neon", words[0], Vector3(0, 6.2, .24), minf(.62, 3.0 / StrokeFont.width(words[0], 1.0)), .032, neon); StrokeFont.draw(s, "neon", " ".join(words.slice(1)), Vector3(0, 5.45, .24), minf(.38, 3.2 / StrokeFont.width(" ".join(words.slice(1)), 1.0)), .022, Shape.tint("5ad0ff")); StrokeFont.draw(s, "neon", "VACANCY", Vector3(0, 4.75, .1), .26, .014, Shape.tint("ff4f3a")); s.xf = old
	else: StrokeFont.draw(s, "i.label", b.name, P(w * .5, H + (b.floors - 1) * UP + .28, -.05), .34, .022, Shape.tint("3b342c"))

static func _stoops(s: Shape, b: Dictionary, r: RandomNumberGenerator, trim: Color, accent: Color) -> void:
	var stair: Rect2 = b.plan.get("stair", {}).get("r", Rect2()); if stair.size.x > 0.0 and b.has("uppers"): _flight(s, stair, H, Shape.tint("b8b0a0"), Shape.tint("e4dcc8" if b.id % 2 else "3a4a4c"), true)
	for d: Dictionary in b.doors:
		var u: float = d.u; s.box("concrete", P(u, .012, -.6), Vector3(1.7, .024, 1.2), Shape.tint("b0a898"), "xXYZ")
		match r.randi() % 3:
			0: s.box("metal", P(u, 2.62, -.55), Vector3(1.8, .05, 1.1), accent); for e: float in [-.8, .8]: s.rod("metal", P(u + e, 0.1, -1.0), P(u + e, 2.6, -1.0), .025, .025, 5, trim, false)
			1: for k in 6: var x0 := u - .8 + k * .267; s.quad("fabric", P(x0, 2.35, -.95), P(x0 + .267, 2.35, -.95), P(x0 + .267, 2.75, -.02), P(x0, 2.75, -.02), accent if k % 2 else Shape.tint("e4dccc")); s.quad("fabric", P(x0 + .267, 2.34, -.95), P(x0, 2.34, -.95), P(x0, 2.74, -.02), P(x0 + .267, 2.74, -.02), BuildingArt._k(accent, .5))
			_: s.box("plaster", P(u, 2.6, -.5), Vector3(1.8, .12, 1.0), trim)
		if r.randf() < .4: Furniture.put(s, b, {"k": "lawnchair", "u": u + 1.5, "v": -.7, "w": .6, "d": .7, "r": 0}, r, [])
		s.rod("i.label", P(u - .72, 1.95, -.02), P(u - .72, 2.1, -.08), .05, .05, 6, Shape.tint("ffd890", 1.0, .75))
	if b.style == "rows":
		StrokeFont.draw(s, "i.label", "BLDG %s" % char(65 + b.id % 8), P(b.width * .5, H + 1.0, -.05), .5, .035, Shape.tint("4a463e")); for k in b.doors.size() - 1: var u: float = (b.doors[k].u + b.doors[k + 1].u) * .5; _rail(s, P(u, 0, -.1), P(u, 0, -2.2), Shape.tint("5a5e58"), .9, .2)

static func _porch(s: Shape, b: Dictionary, r: RandomNumberGenerator, trim: Color, accent: Color, wall: Color) -> void:
	var w: float = b.width; var full: bool = b.style != "bungalow" or r.randf() < .4; var du: float = b.plan.door; var deep := 1.9
	var u0 := 0.0 if full else clampf(du - 2.4, 0.0, w - 4.8); var u1 := w if full else u0 + 4.8; var c := (u0 + u1) * .5; var eave := H - .45
	s.box("wood", P(c, .014, -deep * .5), Vector3(u1 - u0, .028, deep), Shape.tint("8a7a64"), "xXYZ"); s.box("wood", P(c, .027, -deep * .5), Vector3(u1 - u0 - .1, .01, deep - .06), Shape.tint(["7a6a58", "5a6a68", "8a4a3a"][r.randi() % 3]), "Y")
	_slope(s, "shingle", P(u0 - .3, eave - .42, -deep - .35), P(u1 + .3, eave - .42, -deep - .35), P(u1 + .3, eave + .12, 0.0), P(u0 - .3, eave + .12, 0.0), Shape.tint("6a6058")); s.box("wood", P(c, eave - .5, -deep - .05), Vector3(u1 - u0 + .1, .18, .1), trim)
	var n := 3 if u1 - u0 > 5.5 else 2 if u1 - u0 > 4.0 else 2
	for k in n:
		var u := lerpf(u0 + .12, u1 - .12, float(k) / (n - 1)); if absf(u - du) < .75: u = du + (.85 if u >= du else -.85)
		if b.style == "bungalow": s.box("brick", P(u, .5, -deep + .15), Vector3(.42, 1.0, .42), Shape.tint("9a7058"), "xXYzZ", true); s.box("wood", P(u, (eave + .5) * .5 - .02, -deep + .15), Vector3(.22, eave - 1.45, .22), trim, "xXzZ")
		else: s.box("wood", P(u, eave * .5 - .15, -deep + .12), Vector3(.12, eave - .5, .12), trim, "xXzZ", true)
	for side: Vector2 in [Vector2(u0 + .1, du - .7), Vector2(du + .7, u1 - .1)]: if side.y - side.x > .6: _rail(s, P(side.x, .02, -deep + .12), P(side.y, .02, -deep + .12), trim, .85, .16); s.solid(P((side.x + side.y) * .5, .45, -deep + .12), Vector3(side.y - side.x, .9, .08))
	if b.style == "rooming":
		s.box("label", P(du + 1.9, 1.5, -.04), Vector3(.7, .4, .03), Shape.tint("e4dcc4")); StrokeFont.draw(s, "i.label", "ROOMS", P(du + 1.9, 1.58, -.06), .12, .01, Shape.tint("8a2a20")); StrokeFont.draw(s, "i.label", "BY WEEK", P(du + 1.9, 1.4, -.06), .08, .007, Shape.tint("2a2622"))
	for k in 1 + r.randi() % 2: var u := (u0 + .8) if k == 0 else (u1 - .8); if absf(u - du) > 1.1: Furniture.put(s, b, {"k": "lawnchair", "u": u, "v": -.75, "w": .6, "d": .7, "r": 0}, r, [])
	s.rod("i.label", P(du - .75, 1.95, -.02), P(du - .75, 2.1, -.08), .05, .05, 6, Shape.tint("ffd890", 1.0, .75))

static func _arcade(s: Shape, b: Dictionary, r: RandomNumberGenerator, trim: Color, wall: Color) -> void:
	# A stepped-out entrance with an arch under its own tiled roof.
	var du: float = b.plan.door; var d := 1.8; var hw := 1.7; var tile := Shape.tint("b0603c")
	for e: float in [-1.0, 1.0]: s.box("plaster", P(du + e * (hw - .3), 1.4, -d), Vector3(.6, 2.8, .4), wall, "xXYzZ", true, .7); s.box("plaster", P(du + e * (hw - .1), 1.4, -d * .5), Vector3(.2, 2.8, d), wall, "xXzZ", true, .7)
	for k in 9: var a := PI * k / 8.0; s.box("plaster", P(du + cos(a) * 1.22, 2.05 + sin(a) * .72 + .15, -d), Vector3(.5, .42, .4), wall)
	s.box("plaster", P(du, 3.15, -d), Vector3(hw * 2, .5, .4), wall)
	var y := 3.35; _slope(s, "rooftile", P(du - hw - .3, y - .3, 0), P(du - hw - .3, y - .3, -d - .5), P(du, y + .7, -d - .5), P(du, y + .7, 0), tile); _slope(s, "rooftile", P(du + hw + .3, y - .3, -d - .5), P(du + hw + .3, y - .3, 0), P(du, y + .7, 0), P(du, y + .7, -d - .5), tile)
	s.quad("plaster", P(du - hw, y - .15, -d - .2), P(du + hw, y - .15, -d - .2), P(du + .001, y + .65, -d - .2), P(du, y + .65, -d - .2), wall); s.box("tile", P(du, .012, -d * .5), Vector3(hw * 2, .024, d), Shape.tint("a8583a"), "xXYZ")
	for u: float in [1.2, b.width - 1.2]: if absf(u - du) > 2.2: s.box("wood", P(u, 2.62, -.3), Vector3(1.6, .08, .7), Shape.tint("4a3020")); for k in 5: s.box("wood", P(u - .6 + k * .3, 2.5, -.35), Vector3(.07, .1, .75), Shape.tint("4a3020"))
	s.rod("i.label", P(du + .8, 2.1, -.1), P(du + .8, 2.4, -.1), .08, .1, 6, Shape.tint("ffc070", 1.0, .8))

static func _tower(s: Shape, b: Dictionary, r: RandomNumberGenerator, wall: Color, trim: Color) -> void:
	var w: float = b.width; var d: float = b.depth; var top: float = 4.2 + (b.floors - 1) * 2.9; var du: float = b.plan.door; var core := Shape.tint(b.tint, .8)
	var glass := Shape.tint("c8d0d0"); var base := 4.2
	# Lobby: glass between piers.
	for e: Array in [[.0, du - .62], [du + .62, w]]:
		var len: float = e[1] - e[0]; var c: float = (e[0] + e[1]) * .5; s.quad("glass", P(e[0], .1, .06), P(e[1], .1, .06), P(e[1], H, .06), P(e[0], H, .06), Color.WHITE); s.solid(P(c, H * .5, .1), Vector3(len, H, .2)); for k in int(len / 2.4) + 1: s.box("metal", P(e[0] + minf(len, k * 2.4), H * .5, .06), Vector3(.08, H, .12), Shape.tint("8a7a50"), "xXZz")
	s.box("concrete", P(w * .5, (H + base) * .5, .1), Vector3(w, base - H, .4), wall, "yZ"); s.solid(P(du, 2.9, .1), Vector3(1.24, 1.0, .2)); s.box("metal", P(du, 2.85, .06), Vector3(1.3, 1.1, .1), Shape.tint("8a7a50"), "zZ")
	for u: float in [.15, w - .15]: s.box("concrete", P(u, base * .5, d * .5), Vector3(.3, base, d), core, "xXzZ", true, .7)
	s.box("concrete", P(w * .5, base * .5, d - .15), Vector3(w, base, .3), core, "zZ", true, .7); s.solid(P(w * .5, (base + top) * .5, d * .5), Vector3(w, top - base, d))
	s.box("concrete", P(w * .5, (base + top) * .5, d * .5), Vector3(w - 1.6, top - base, d - 1.6), core, "xXzZY")
	var bays := 6; var curved: bool = b.id % 2 == 0
	for f in b.floors - 1:
		var y: float = base + f * 2.9
		s.box("concrete", P(w * .5, y + .08, d * .5), Vector3(w, .16, d), trim, "xXyYzZ")
		for side in 4:
			var len := w if side < 2 else d; var n := bays if side < 2 else 5
			for i in n:
				var t := len * (i + .5) / n; var half := len / n * .5 - .25; var c: Vector2 = [Vector2(t, .8), Vector2(t, d - .8), Vector2(.8, t), Vector2(w - .8, t)][side]; var nn: Vector2 = [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)][side]
				var n3 := Vector3(nn.x, 0, -nn.y); var e3 := Vector3.UP.cross(n3); var o := P(c.x, y, c.y) + n3 * .02; s.quad("window", o - e3 * half + Vector3(0, .3, 0), o + e3 * half + Vector3(0, .3, 0), o + e3 * half + Vector3(0, 2.6, 0), o - e3 * half + Vector3(0, 2.6, 0), glass, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf() * 1.2, 0))
				if side < 2 and i % 3 != 1: s.box("metal", P(c.x, y + .62, 0.03 if side == 0 else d - .03), Vector3(half * 2 + .3, .85, .04), Shape.tint("b8c4c4" if curved else "e0d8c8"), "xXYyzZ")
	s.box("concrete", P(w * .5, top + .4, d * .5), Vector3(w, .8, d), trim, "xXYzZ"); s.box("concrete", P(w * .5, top + 2.2, d * .5), Vector3(8, 3.6, 6), core, "xXYzZ")
	s.box("concrete", P(du, 3.6, -3.2), Vector3(7.0, .22, 6.4), trim); for e: float in [-3.0, 3.0]: s.box("concrete", P(du + e, 1.75, -5.8), Vector3(.4, 3.5, .4), trim, "xXzZ", true)
	StrokeFont.draw(s, "i.label", b.name, P(du, 3.95, -6.2), .42, .03, Shape.tint("8a6a30"))

## The lot round the house: grass or gravel, a path, a drive, fences, trash cans, and what grows here by itself.
static func _yard(s: Shape, b: Dictionary, r: RandomNumberGenerator, trim: Color) -> void:
	var w: float = b.width; var d: float = b.depth; var set: float = b.setback; var m: float = (b.lot.y - b.lot.x - w) * .5; var back: float = b.deep - set; var st: String = b.style; var big: bool = st in ["walkup", "court", "gallery", "motel", "tower"]
	var u0 := -m; var u1 := w + m; var worn := st in ["shotgun", "rows", "rooming"]; var green := Shape.tint(["5a8040", "6a8444", "7a8450"][r.randi() % 3] if not worn else ["8a8458", "7a8450", "948860"][r.randi() % 3])
	var ground := func(mat: String, a: Vector2, z: Vector2, y: float, col: Color) -> void: s.quad(mat, P(a.x, y, a.y), P(z.x, y, a.y), P(z.x, y, z.y), P(a.x, y, z.y), col)
	if st != "motel": ground.call("grass" if st != "tower" else "concrete", Vector2(u0, -set), Vector2(u1, 0), .006, green if st != "tower" else Shape.tint("c0b8a8"))
	if back > d + 1.0: ground.call("grass" if not big else "concrete", Vector2(u0, d), Vector2(u1, back), .006, green if not big else Shape.tint("98928a"))
	if m > .6 and st != "tower": for e: Vector2 in [Vector2(u0, 0), Vector2(w, u1)]: ground.call("grass" if not big else "concrete", Vector2(e.x, 0), Vector2(e.y, d), .005, BuildingArt._k(green, .8) if not big else Shape.tint("8e887e"))
	rear(s, b, r, Shape.tint(Color(b.tint), .9), trim)
	if st in ["motel", "tower"]: return
	for dd: Dictionary in b.doors: s.box("concrete", P(dd.u, .012, -set * .5), Vector3(1.15, .012, set), Shape.tint("b4aa9a", r.randf_range(.9, 1.05)), "Y")
	var drive: bool = m > 1.4 and not big
	if drive: for e: float in [-.75, .75]: s.box("concrete", P(w + m * .5 + .3 + e * .8, .011, -set * .5 + d * .2), Vector3(.6, .012, set + d * .4), Shape.tint("a8a094"), "Y")
	if big:
		for e: Vector2 in [Vector2(.3, b.plan.door - (2.4 if st != "court" else b.plan.gate * .5 + .2)), Vector2(b.plan.door + (2.4 if st != "court" else b.plan.gate * .5 + .2), w - .3)]:
			if st == "gallery" or e.y - e.x < 1.0: continue
			s.box("plaster", P((e.x + e.y) * .5, .2, -set + .5), Vector3(e.y - e.x, .4, .7), trim, "xXYZz", true, .7); BuildingArt.hedge(s, P((e.x + e.y) * .5, .4, -set + .5), e.y - e.x - .15, .6, r)
		return
	# Front edge: chain link, a low wall, a hedge or nothing.
	var kind: String = ["chain", "none", "hedge", "wall", "chain"][r.randi() % 5] if st != "spanish" else ["wall", "hedge"][r.randi() % 2]; var gates := []; for dd: Dictionary in b.doors: gates.append(Vector2(dd.u - .75, dd.u + .75))
	if b.has("uppers") and b.plan.stair.out:  # and one for the stair, with a path to it
		var su := CityMap.to_local(b, b.uppers[0].foot).x; gates.append(Vector2(su - .7, su + .7)); gates.sort(); s.box("concrete", P(su, .0125, -set * .5 - 1.0), Vector3(1.1, .012, set - 2.0), Shape.tint("b0a696"), "Y")
	if drive: gates.append(Vector2(w + .1, u1))
	var at := u0 + .1
	for g: Vector2 in gates + [Vector2(u1 - .1, u1)]:
		if g.x - at > .5: _fence(s, kind, P(at, 0, -set + .25), P(g.x, 0, -set + .25), r, trim)
		at = maxf(at, g.y)
	if back > d + 4.0:
		var side: String = ["chain", "board", "hedge"][r.randi() % 3]
		_fence(s, side, P(u0 + .12, 0, d * .6), P(u0 + .12, 0, back - .3), r, trim); if b.id % 2 == 0 and not b.lane: _fence(s, side, P(u0 + .12, 0, back - .3), P(w * .5, 0, back - .3), r, trim)
		if r.randf() < .6: Furniture.put(s, b, {"k": "clothesline", "u": w * .35, "v": d + 2.6, "w": 3.4, "d": .8, "r": 0}, r, [])
		if r.randf() < .5 and not b.lane: var c := P(w * .8, 0, back - 2.4); _tin_shed(s, c, Shape.tint(["8a9a8a", "a89878", "b0b4b0"][r.randi() % 3]))
		tree(s, P(w * r.randf_range(.1, .6), 0, back - r.randf_range(2.2, 4.5) - (6.0 if b.lane else 0.0)), r)
	if set > 5.0: var u := w * (.16 if b.plan.door > w * .5 else .84); tree(s, P(u, 0, -set * .55), r)
	for k in 2 + r.randi() % 4: var u := r.randf_range(.3, w - .3); _bush(s, P(u, 0, -.45), r) if st not in ["bungalow", "shotgun", "rooming", "spanish"] and not b.doors.any(func(e: Dictionary) -> bool: return absf(e.u - u) < 1.4) else null
	# Small signs of who lives here.
	for k in 1 + r.randi() % 2: var c := P(u1 - .5 - k * .62, 0, d * .35); s.rod("metal", c, c + Vector3(0, .68, 0), .23, .27, 10, Shape.tint("8a9290")); s.rod("metal", c + Vector3(0, .68, 0), c + Vector3(0, .78, 0), .29, .08, 10, Shape.tint("9aa2a0"))
	var mb := P(b.doors[0].u + 1.15, 0, -set + .45); s.rod("wood", mb, mb + Vector3(0, 1.0, 0), .035, .035, 5, Shape.tint("6a5a48")); s.box("metal", mb + Vector3(0, 1.1, 0), Vector3(.17, .2, .42), Shape.tint(["d8d4c8", "2a2a2c", "4a6a80"][r.randi() % 3]))
	match r.randi() % 6:
		0: for k in 2: var c := P(w * (.2 + k * .12), 0, -set * .6 - k * .5); s.rod("metal", c, c + Vector3(0, .55, 0), .008, .008, 3, Shape.tint("8a8a8a"), false); s.rod("i.label", c + Vector3(-.16, .62, 0), c + Vector3(.14, .66, 0), .05, .11, 7, Shape.tint("e87a98")); s.tube("i.label", [c + Vector3(.14, .68, 0), c + Vector3(.24, .85, 0), c + Vector3(.2, 1.0, 0), c + Vector3(.29, .94, 0)], .02, Shape.tint("e87a98"))
		1: var c := P(w * .24, 0, -set * .62); s.box("concrete", c + Vector3(0, .3, 0), Vector3(.6, .6, .5), Shape.tint("e0dccc"), "xXYzZ", true); s.rod("concrete", c + Vector3(0, .6, 0), c + Vector3(0, 1.0, 0), .09, .04, 7, Shape.tint("8aa8c8")); for k in 7: var a := PI * k / 6.0; s.box("concrete", c + Vector3(cos(a) * .27, .75 + sin(a) * .42, -.06), Vector3(.14, .14, .3), Shape.tint("d8d4c4"))
		2: var c := P(w * .8, 0, -set * .45); s.tube("metal", [c + Vector3(-.5, .3, 0), c + Vector3(0, .55, 0), c + Vector3(.5, .3, 0)], .022, Shape.tint("a83a34")); for e: float in [-.52, .52]: for k in 10: var a := TAU * k / 10.0; s.rod("metal", c + Vector3(e + cos(a) * .3, .32 + sin(a) * .3, 0), c + Vector3(e + cos(a + .63) * .3, .32 + sin(a + .63) * .3, 0), .015, .015, 3, Shape.tint("1c1c1e"), false)

## Where a lot meets the alley: garages with their doors on it, a wall or a fence, and a way through for the cans.
static func rear(s: Shape, b: Dictionary, r: RandomNumberGenerator, wall: Color, trim: Color) -> void:
	var w: float = b.width; var d: float = b.depth; var back: float = b.deep - b.setback; var room := back - d; if not b.lane or room < 1.4: return
	var m: float = (b.lot.y - b.lot.x - w) * .5; var u0 := -m; var u1 := w + m; var st: String = b.style; var big: bool = st in ["walkup", "court", "gallery", "motel", "tower", ""]; var block := Shape.tint(["b8b0a0", "a8a498", "c4bca8", "a89c8a"][b.id % 4])
	var wall_ := func(a: Vector2, z: Vector2, h: float) -> void:
		if a.distance_to(z) < .3: return
		var c := P((a.x + z.x) * .5, h * .5, (a.y + z.y) * .5); var x := absf(z.x - a.x) > .1; var len := a.distance_to(z); s.box("plaster", c, Vector3(len if x else .2, h, .2 if x else len), block, "xXYzZ", true, .7); s.box("concrete", c + Vector3(0, h * .5 + .03, 0), Vector3(len + .04 if x else .27, .06, .27 if x else len + .04), BuildingArt._k(block, 1.12))
	if st == "":  # a loading bay
		s.box("concrete", P(w * .5, .006, d + room * .5), Vector3(w, .012, room), Shape.tint("8a867e"), "Y"); wall_.call(Vector2(.1, d), Vector2(.1, back), 2.1); wall_.call(Vector2(w - .1, d), Vector2(w - .1, back), 2.1); return
	var gate := 2.9 if big else 1.3; var left: bool = b.id % 2 == 0; var bay := 3.05; var deep := 5.6; var n := 0
	if room > deep + 2.0: n = clampi(int((u1 - u0 - gate - .3) / bay), 0, 6 if big else 1 + b.id % 2)
	if st in ["shotgun", "rooming"] and b.id % 3 == 0: n = 0
	var g0 := u1 - .1 - n * bay if left else u0 + .1; var g1 := g0 + n * bay; var at := u0 + .1 if left else g1; var end := g0 if left else u1 - .1; var v := back - .12
	var kind: String = "" if big else ["board", "chain", "board", "wall"][r.randi() % 4]; var gap := at + (.4 if not big else 0.0)
	for e: Vector2 in [Vector2(at, gap), Vector2(gap + gate, end)]:
		if e.y - e.x < .35: continue
		if big: wall_.call(Vector2(e.x, v), Vector2(e.y, v), 1.95)
		else: _fence(s, kind, P(e.x, 0, v), P(e.y, 0, v), r, trim)
	if big: wall_.call(Vector2(u0 + .1, d + .1), Vector2(u0 + .1, back - .1), 1.95)
	if b.ends.y > 0: if big: wall_.call(Vector2(u1 - .1, d + .1), Vector2(u1 - .1, back - .1), 1.95)
	if n == 0: return
	var q := Rect2(g0, back - deep - .06, g1 - g0, deep); var h := 2.55; var c := q.get_center(); var mat := "plaster" if big or b.id % 3 else "siding"
	s.box(mat, P(c.x, h * .5, c.y), Vector3(q.size.x, h, q.size.y), wall, "xXzZ", true, .72)
	if big: s.box("concrete", P(c.x, h + .02, c.y), Vector3(q.size.x + .1, .1, q.size.y + .1), trim, "xXYzZ"); s.quad("concrete", P(q.position.x, h + .08, q.position.y), P(q.end.x, h + .08, q.position.y), P(q.end.x, h + .08, q.end.y), P(q.position.x, h + .08, q.end.y), Shape.tint("8d8981"))
	else: gable(s, q, h, .9 + .3 * n, n > 1, .3, "shingle", Shape.tint(["6a6058", "5a5a56", "7a6a58"][b.id % 3]), mat, wall, trim)
	for k in n:
		var x := g0 + (k + .5) * bay; var z := q.end.y + .012; var col := Shape.tint(["d8d2c2", "8a9a94", "a08a6a", "c8c0b0", "7a6a58"][(b.id + (0 if big else k)) % 5], r.randf_range(.86, 1.02))
		s.box("wood", P(x, 1.08, z), Vector3(2.44, 2.16, .05), col, "xXYzZ")
		for y: float in [.55, 1.08, 1.61]: s.box("wood", P(x, y, z + .028), Vector3(2.44, .025, .01), BuildingArt._k(col, .55), "zZ")
		for e: float in [-1.0, 1.0]: s.box("wood", P(x + e * 1.27, 1.12, z + .01), Vector3(.1, 2.26, .07), trim, "xXzZ")
		s.box("wood", P(x, 2.22, z + .01), Vector3(2.64, .1, .07), trim, "yYzZ"); s.box("metal", P(x, .35, z + .04), Vector3(.18, .03, .03), Shape.tint("4a4a4a"))
		if big: var old := s.xf; s.xf = old * Transform3D(Basis(Vector3.UP, PI), P(x, 2.36, z + .06)); StrokeFont.draw(s, "i.label", str(k + 1), Vector3.ZERO, .14, .012, Shape.tint("3a3630")); s.xf = old

static func _fence(s: Shape, kind: String, a: Vector3, b: Vector3, r: RandomNumberGenerator, trim: Color) -> void:
	var len := a.distance_to(b); var d := (b - a) / maxf(len, .01); var x := absf(d.x) > .5
	if len < .4: return
	var solid := func(h: float) -> void: s.solid((a + b) * .5 + Vector3(0, h * .5, 0), Vector3(len if x else .12, h, .12 if x else len))
	match kind:
		"chain":
			var c := Shape.tint("8e9490"); s.rod("metal", a + Vector3(0, 1.1, 0), b + Vector3(0, 1.1, 0), .018, .018, 4, c, false); var n := maxi(1, int(len / 2.2)); for k in n + 1: var p := a.lerp(b, float(k) / n); s.rod("metal", p, p + Vector3(0, 1.14, 0), .025, .025, 5, c)
			var step := .16; var t := 0.0
			while t < len: var p := a + d * t; var q := a + d * minf(len, t + .55); s.rod("metal", p, q + Vector3(0, 1.08, 0), .0035, .0035, 3, c, false); s.rod("metal", q, p + Vector3(0, 1.08, 0), .0035, .0035, 3, c, false); t += step * 2.0
			solid.call(1.1)
		"wall": s.box("plaster", (a + b) * .5 + Vector3(0, .32, 0), Vector3(len if x else .22, .64, .22 if x else len), trim, "xXYzZ", true, .7); s.box("plaster", (a + b) * .5 + Vector3(0, .67, 0), Vector3(len if x else .3, .07, .3 if x else len), trim)
		"board": s.box("plank", (a + b) * .5 + Vector3(0, .9, 0), Vector3(len if x else .04, 1.8, .04 if x else len), Shape.tint("8a7458"), "xXYzZ", true, .75)
		"hedge":
			if x: BuildingArt.hedge(s, (a + b) * .5, len, .95, r)
			else: var old := s.xf; s.xf = old * Transform3D(Basis(Vector3.UP, PI * .5), (a + b) * .5); BuildingArt.hedge(s, Vector3.ZERO, len, .95, r); s.xf = old
			solid.call(.8)

static func _bush(s: Shape, at: Vector3, r: RandomNumberGenerator) -> void:
	var bloom: Color = [Color("c0435a"), Color("d070a0"), Color("e0a040"), Color("4a7238"), Color("4a7238")][r.randi() % 5]; var tone := Color(["3f6b34", "557a3c", "2f5a2c", "5a6a38"][r.randi() % 4]); var big := r.randf_range(.32, .55)
	for k in 26:
		var up := r.randf_range(-.2, 1.0); var a := r.randf() * TAU; var ring := sqrt(1.0 - up * up); var d := Vector3(cos(a) * ring, up * 1.15 + .35, sin(a) * ring)
		s.spray(at + d * big * r.randf_range(.7, 1.0), r.randf_range(.24, .36), d, r, Shape.tint(bloom if k % 6 == 0 else tone, lerpf(.6, 1.15, clampf(up, 0.0, 1.0))), .3)

## Mango, avocado, sea grape: a round dark crown. Or a banana clump, or a slim palm.
static func tree(s: Shape, at: Vector3, r: RandomNumberGenerator, kind := -1) -> void:
	match r.randi() % 5 if kind < 0 else kind:
		0:
			for k in 3: var a := k * 2.2; var p := at + Vector3(cos(a), 0, sin(a)) * .35; var top := p + Vector3(cos(a) * .3, 2.1 + k * .3, sin(a) * .3); s.rod("bark", p, top, .11, .07, 6, Shape.tint("8a8a58")); Furniture.fronds(s, top, 1.7, 7, r)
			s.solid(at + Vector3(0, 1, 0), Vector3(.7, 2, .7))
		1: var h := r.randf_range(4.0, 6.5); s.rod("bark", at, at + Vector3(.2, h, .1), .13, .09, 7, Shape.tint("8a7a66")); Furniture.fronds(s, at + Vector3(.2, h, .1), 2.1, 13, r); s.solid(at + Vector3(0, 1, 0), Vector3(.3, 2, .3))
		_:
			var h := r.randf_range(1.7, 2.4); s.rod("bark", at, at + Vector3(0, h, 0), .2, .13, 7, Shape.tint("6a5a48")); var crown := r.randf_range(1.5, 2.3); s.solid(at + Vector3(0, 1, 0), Vector3(.4, 2, .4))
			for k in 4: var a := k * 1.57 + r.randf(); s.rod("bark", at + Vector3(0, h - .1, 0), at + Vector3(cos(a) * crown * .5, h + crown * .6, sin(a) * crown * .5), .09, .03, 5, Shape.tint("6a5a48"), false)
			var tone: Color = Color(["4a7a3a", "3f6e38", "5b7f3c", "4d6f44"][r.randi() % 4]); var mid := at + Vector3(0, h + crown * .62, 0); var lumps := []
			for k in 7: var a := k * TAU / 7.0 + r.randf(); lumps.append([mid + Vector3(cos(a) * r.randf_range(.35, .62), r.randf_range(-.18, .42), sin(a) * r.randf_range(.35, .62)) * crown, crown * r.randf_range(.42, .60)])
			lumps.append([mid + Vector3(0, .32, 0) * crown, crown * .58])
			for l: Array in lumps:
				for k in 21:
					var up := r.randf_range(-.75, 1.0); var a := r.randf() * TAU; var ring := sqrt(1.0 - up * up); var dir := Vector3(cos(a) * ring, up, sin(a) * ring); var p: Vector3 = l[0] + dir * l[1] * r.randf_range(.72, 1.0)
					var deep := clampf((p.y - mid.y) / crown * .55 + .62 + .2 * up, .34, 1.12); s.spray(p, crown * r.randf_range(.40, .58), (p - mid).normalized() + dir * .7 + Vector3(0, .25, 0), r, Shape.tint(tone.lerp(Color("8a9a48"), r.randf() * .22), deep))

## A floor in the sky has no outside, only something solid behind the wallpaper.
static func landing(b: Dictionary, s: Shape) -> void:
	var w: float = b.width; var d: float = b.depth
	for e: Array in [[P(w * .5, H * .5, .05), Vector3(w, H, .1)], [P(w * .5, H * .5, d - .05), Vector3(w, H, .1)], [P(.05, H * .5, d * .5), Vector3(.1, H, d)], [P(w - .05, H * .5, d * .5), Vector3(.1, H, d)], [P(w * .5, -1.0, d * .5), Vector3(w + 4.0, 2.0, d + 4.0)]]: s.solid(e[0], e[1])

## --- inside ---
## Parts: the shared hall first, then one per home, so only what is near needs drawing and lighting.
static func interior(b: Dictionary) -> Array:
	var p: Dictionary = b.plan; var out := []; var r := BuildingArt.rng(b, 5); var w: float = b.room; var d: float = p.depth
	var hall := Shape.new(); hall.xf = BuildingArt.room_frame(b); var lights := []; var H: float = BuildingArt.H if b.level == 0 else UP
	for h: Rect2 in p.halls:
		_shell(hall, b, h, ["plaster", "c2b48c" if b.style != "rooming" else "a89c84"], ["terrazzo" if b.style in ["walkup", "court"] else "carpet" if b.style == "landing" else "wood", "b8a48e" if b.style != "rooming" else "6a4a34"], -1)
		var long := maxf(h.size.x, h.size.y); var n := maxi(1, int(long / 5.0)); if h.size.x * h.size.y < 40.0 and h.size.y < 14.0 and b.style != "rooming": n = 1
		for i in n: var c := h.position + h.size * (Vector2(.5, (i + .5) / n) if h.size.y > h.size.x else Vector2((i + .5) / n, .5)); hall.rod("i.label", P(c.x, H - .1, c.y), P(c.x, H - .2, c.y), .16, .12, 10, Shape.tint("ffd9a0", 1.0, .85)); lights.append({"p": P(c.x, H - .5, c.y), "c": Color(1, .74, .42), "e": .95, "r": 5.0, "k": "hall"})
	if p.has("office"): _shell(hall, b, p.office, ["plank", "9a7450"], ["lino", "b0a488"], -1); lights.append({"p": P(2.6, 2.6, 2.6), "c": Color(.9, 1, .85), "e": 1.2, "r": 6.0, "k": "hall"})
	for q: Dictionary in p.walls:  # solid walls, whoever they belong to
		var a: Vector2 = q.a; var z: Vector2 = q.b; var dir := (z - a).normalized(); var base := a.x if absf(dir.x) > .5 else a.y; var runs := [[a, z, 0.0, H]]
		if q.gap >= 0.0: var g0: Vector2 = a + dir * (q.gap - .5 - base); var g1: Vector2 = a + dir * (q.gap + .5 - base); runs = [[a, g0, 0.0, H], [g1, z, 0.0, H], [g0, g1, 2.15, H]]
		for k: Array in runs: var c: Vector2 = (k[0] + k[1]) * .5; var len: float = (k[1] - k[0]).dot(dir); if len > .05: hall.solid(P(c.x, (k[2] + k[3]) * .5, c.y), Vector3(len if absf(dir.x) > .5 else .12, k[3] - k[2], len if absf(dir.y) > .5 else .12))
	var parts := {-1: hall}; var open: Array = p.open
	for u: Dictionary in p.units:
		var s := Shape.new(); s.xf = hall.xf; parts[u.id] = s; var ur := RandomNumberGenerator.new(); ur.seed = b.id * 131 + u.id * 17
		var pal: Array = PALETTE[u.taste]; var fl: Array = FLOORS[u.taste]; _shell(s, b, Rect2(u.u0, u.v0, u.u1 - u.u0, u.v1 - u.v0), pal[ur.randi() % pal.size()], fl[ur.randi() % fl.size()], u.id)
		var ul := []
		for room: Dictionary in p.rooms:
			if room.unit != u.id: continue
			var c: Vector2 = room.r.get_center(); if room.k == "studio": c = Vector2((u.u0 + u.u1) * .5, (u.v0 + u.v1) * .5)
			var warm: Color = {"old": Color(1, .74, .44), "night": Color(1, .55, .5), "poor": Color(1, .82, .56), "young": Color(.95, .7, .6)}.get(u.taste, Color(1, .76, .48)); if room.k == "bath": warm = Color(.95, 1, .92)
			if room.k != "bath": s.rod("i.label", P(c.x, H - .1, c.y), P(c.x, H - .22, c.y), .19, .14, 10, Shape.tint("ffd8a0", 1.0, .8))
			ul.append({"p": P(c.x, H - .65, c.y), "c": warm, "e": .55 if room.k == "bath" else 1.2, "r": 3.4 if room.k == "bath" else 5.8, "k": "unit", "room": room.k})
		out.append({"shape": s, "unit": u.id, "lights": ul})
	for at_ in p.items.size():
		var i: Dictionary = p.items[at_]; if gone.has("%d:%d" % [b.id, at_]): i = i.duplicate(); i["gone"] = true
		var at := Vector2(i.u, i.v); var who := -1
		for u: Dictionary in p.units: if at.x >= u.u0 - .1 and at.x <= u.u1 + .1 and at.y >= u.v0 - .1 and at.y <= u.v1 + .1: who = u.id
		if who < 0 and not open.is_empty() and (open[0] as Rect2).has_point(at): continue  # the court is drawn with the street
		Furniture.put(parts[who], b, i, r, lights if who < 0 else out[who].lights)
	out.push_front({"shape": hall, "unit": -1, "lights": lights})
	return out

## What stands in the open court belongs outdoors.
static func court(b: Dictionary, s: Shape) -> void:
	if b.plan.get("open", []).is_empty(): return
	var o: Rect2 = b.plan.open[0]; var r := BuildingArt.rng(b, 9); s.xf = BuildingArt.room_frame(b)
	for i: Dictionary in b.plan.items: if o.has_point(Vector2(i.u, i.v)): Furniture.put(s, b, i, r, [])

## A rectangle with another cut out of it.
static func without(q: Rect2, hole: Rect2) -> Array:
	var c := q.intersection(hole); if c.size.x < .01 or c.size.y < .01: return [q]
	var o := []
	for r: Rect2 in [Rect2(q.position.x, q.position.y, q.size.x, c.position.y - q.position.y), Rect2(q.position.x, c.end.y, q.size.x, q.end.y - c.end.y), Rect2(q.position.x, c.position.y, c.position.x - q.position.x, c.size.y), Rect2(c.end.x, c.position.y, q.end.x - c.end.x, c.size.y)]: if r.size.x > .01 and r.size.y > .01: o.append(r)
	return o

## Floor, ceiling and the four walls of a rectangle as seen from inside it, with partitions standing in it.
static func _shell(s: Shape, b: Dictionary, q: Rect2, wall: Array, floor_: Array, who: int) -> void:
	var p: Dictionary = b.plan; var hi := Shape.tint(wall[1]); var lo := BuildingArt._k(hi, .62); var wm: String = "i." + wall[0]; var fc := Shape.tint(floor_[1]); var cc := Shape.tint("cdc8b8")
	var nx := maxi(1, int(q.size.x / 2.6)); var ny := maxi(1, int(q.size.y / 2.6)); var H: float = BuildingArt.H if b.level == 0 else UP
	var well: Rect2 = p.stair.r if p.has("stair") and not p.stair.out and who < 0 else Rect2(); var sunk: bool = p.level > 0 and well.size.x > 0.0; var over: bool = not p.top and well.size.x > 0.0
	if sunk:  # the edge of the floor, seen from the stairs
		for e: Array in [[well.position, Vector2(well.end.x, well.position.y), Vector2(0, 1)], [Vector2(well.position.x, well.end.y), well.end, Vector2(0, -1)], [Vector2(well.end.x, well.position.y), well.end, Vector2(-1, 0)], [well.position, Vector2(well.position.x, well.end.y), Vector2(1, 0)]]: face(s, "i.plaster", e[0], e[1], e[2], -.14, .02, [], cc, cc)
	for i in nx:
		for j in ny:
			var x0 := lerpf(q.position.x, q.end.x, float(i) / nx); var x1 := lerpf(q.position.x, q.end.x, float(i + 1) / nx); var y0 := lerpf(q.position.y, q.end.y, float(j) / ny); var y1 := lerpf(q.position.y, q.end.y, float(j + 1) / ny)
			var bit := Rect2(x0, y0, x1 - x0, y1 - y0)
			for c: Rect2 in (without(bit, well) if sunk else [bit]): s.quad("i." + floor_[0], P(c.position.x, .02, c.position.y), P(c.end.x, .02, c.position.y), P(c.end.x, .02, c.end.y), P(c.position.x, .02, c.end.y), fc)
			for c: Rect2 in (without(bit, well) if over else [bit]): s.quad("i.ceiling" if who < 0 else "i.plaster", P(c.position.x, H - .1, c.end.y), P(c.end.x, H - .1, c.end.y), P(c.end.x, H - .1, c.position.y), P(c.position.x, H - .1, c.position.y), cc)
	for room: Dictionary in p.rooms:
		if room.unit != who or room.k not in ["bath", "kitchen"]: continue
		var k: Rect2 = room.r.grow(.05); s.quad("i.tile" if room.k == "bath" else "i.lino", P(k.position.x, .026, k.position.y), P(k.end.x, .026, k.position.y), P(k.end.x, .026, k.end.y), P(k.position.x, .026, k.end.y), Shape.tint(["d8c8b8", "a8c0b8", "e0d8c0", "c8a8a0"][(b.id + who) % 4]))
	var c0 := q.position; var c1 := q.end
	for e: Array in [[c0, Vector2(c1.x, c0.y), Vector2(0, 1)], [Vector2(c0.x, c1.y), c1, Vector2(0, -1)], [c0, Vector2(c0.x, c1.y), Vector2(1, 0)], [Vector2(c1.x, c0.y), c1, Vector2(-1, 0)]]:
		var a: Vector2 = e[0]; var z: Vector2 = e[1]; var n: Vector2 = e[2]; var along := (z - a).normalized(); var len := a.distance_to(z); var holes := []; var outer := false
		for x: Array in Homes.edges(p, b.width, p.depth): if absf((x[0] - a).dot(n)) < .05 and (x[2] as Vector2).dot(n) < -.9 and minf(len, maxf((x[0] - a).dot(along), (x[1] - a).dot(along))) - maxf(0.0, minf((x[0] - a).dot(along), (x[1] - a).dot(along))) > .2: outer = true
		if outer:
			for o: Dictionary in p.windows: if absf((o.m - a).dot(n)) < .05: var t: float = (o.m - a).dot(along); if t > 0.0 and t < len: holes.append([t - o.half, t + o.half, o.y0, o.y1])
			if absf(a.y) < .01 and absf(n.y) > .5: for g: Dictionary in b.doors: var t: float = g.u - a.x; if t > 0.0 and t < len: holes.append([t - .55, t + .55, 0.0, 2.32])
			if not p.open.is_empty() and who < 0 and absf(a.y - p.open[0].end.y) < .05 and n.y > .5: holes.append([0.0, len, 0.0, 2.6])
		for u: Dictionary in p.units: if absf((u.door - a).dot(n)) < .08 and (u.id == who or who < 0): var t: float = (u.door - a).dot(along); if t > .2 and t < len - .2 and (holes.is_empty() or not holes.any(func(h: Array) -> bool: return h[2] == 0.0 and t > h[0] and t < h[1])): holes.append([t - .5, t + .5, 0.0, 2.15])
		for g: Dictionary in p.walls:
			if g.gap < 0.0 or g.get("door", "").begins_with("unit"): continue
			var dir: Vector2 = (g.b - g.a).normalized(); var m: Vector2 = Vector2(g.gap, g.a.y) if absf(dir.x) > .5 else Vector2(g.a.x, g.gap)
			if absf(dir.dot(along)) > .9 and absf((m - a).dot(n)) < .05: var t := (m - a).dot(along); if t > 0.0 and t < len: holes.append([t - .5, t + .5, 0.0, 2.15])
		var off := .205 if outer else .06
		face(s, wm, a, z, n, 0.0, H, holes, lo, hi, off)
		for h: Array in holes:  # the thickness of the wall at every opening
			for t: float in [h[0], h[1]]: var m := a + along * t; _box(s, "i.wood", m - along * .03, m + along * .03, n, off + .02, 0.0, h[2], h[3], Shape.tint("8a7a62"))
			_box(s, "i.wood", a + along * h[0], a + along * h[1], n, off + .02, 0.0, h[3] - .02, h[3] + .05, Shape.tint("8a7a62")); if h[2] > .1: _box(s, "i.wood", a + along * (h[0] - .05), a + along * (h[1] + .05), n, off + .06, 0.0, h[2] - .04, h[2] + .005, Shape.tint("b0a48c"))
		var from := 0.0; holes.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for h: Array in holes.filter(func(x: Array) -> bool: return x[2] < .1) + [[len, len]]: if h[0] - from > .1: _box(s, "i.wood", a + along * from, a + along * h[0], n, off + .012, off, .02, .13, Shape.tint("6a5642")); from = h[1]
	var inside := q.grow(-.1); var tile := Shape.tint(["d8d4c8", "b8ccc4", "d8b8b0", "c8c8a8"][(b.id + who) % 4], .9)
	for g: Dictionary in p.walls:
		var m: Vector2 = (g.a + g.b) * .5; if not inside.has_point(m): continue
		var dir: Vector2 = (g.b - g.a).normalized(); var side := Vector2(-dir.y, dir.x); var len: float = g.a.distance_to(g.b); var holes := []
		if g.gap >= 0.0: var t: float = g.gap - (g.a.x if absf(dir.x) > .5 else g.a.y); holes = [[t - .5, t + .5, 0.0, 2.15]]
		for e: float in [-1.0, 1.0]:
			var bath := false; for room: Dictionary in p.rooms: if room.k == "bath" and room.unit == who and room.r.grow(.12).has_point(m + side * e * .3): bath = true
			face(s, "i.tile" if bath else wm, g.a, g.b, side * e, 0.0, H, holes, BuildingArt._k(tile, .7) if bath else lo, tile if bath else hi, .06)
		for h: Array in holes:
			for t: float in [h[0], h[1]]: var c: Vector2 = g.a + dir * t; _box(s, "i.wood", c - dir * .04, c + dir * .04, side, -.08, .08, 0.0, 2.17, Shape.tint("a89a80"))
			_box(s, "i.wood", g.a + dir * h[0], g.a + dir * h[1], side, -.08, .08, 2.13, 2.2, Shape.tint("a89a80"))

## Flat stand-ins behind the glass, for when the rooms themselves are too far off to build.
static func cards(b: Dictionary) -> Shape:
	var s := Shape.new(); s.xf = BuildingArt.frame(b); var r := BuildingArt.rng(b, 21); var p: Dictionary = b.plan
	for o: Dictionary in p.windows:
		var n3 := Vector3(o.n.x, 0, -o.n.y); var e3 := Vector3.UP.cross(n3); var c := P(o.m.x, 0, o.m.y) - n3 * .16; var h: float = o.half
		s.quad("window", c - e3 * h + Vector3(0, o.y0, 0), c + e3 * h + Vector3(0, o.y0, 0), c + e3 * h + Vector3(0, o.y1, 0), c - e3 * h + Vector3(0, o.y1, 0), Shape.tint("8a8478"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf(), 0))
	return s

## Sears, some Saturday: ribbed sheet, a low roof, two sliding doors and one of them off its track.
static func _tin_shed(s: Shape, c: Vector3, col: Color) -> void:
	var trim := Shape.tint("e4e0d4"); var dark := Shape.tint("5e625c"); s.solid(c + Vector3(0, 1.05, 0), Vector3(2.2, 2.1, 1.7))
	s.box("metal", c + Vector3(0, .9, 0), Vector3(2.2, 1.8, 1.7), col, "xXzZ")
	for k in 11: for e: float in [-1.0, 1.0]: s.box("metal", c + Vector3(-1.05 + k * .21, .9, e * .858), Vector3(.05, 1.78, .02), Shape.tint(col, .93), "xXZz")
	for k in 8: for e: float in [-1.0, 1.0]: s.box("metal", c + Vector3(e * 1.108, .9, -.75 + k * .21), Vector3(.02, 1.78, .05), Shape.tint(col, .93), "xXZz")
	for e: float in [-1.0, 1.0]:
		s.box("metal", c + Vector3(e * .25, .9, .876), Vector3(.5, 1.72, .02), Shape.tint(col, 1.12), "xXZ"); s.box("metal", c + Vector3(e * .06, .95, .895), Vector3(.025, .2, .03), dark)
		s.quad("metal", c + Vector3(-1.2, 1.76, .95) if e > 0.0 else c + Vector3(1.2, 1.76, -.95), c + Vector3(1.2, 1.76, .95) if e > 0.0 else c + Vector3(-1.2, 1.76, -.95), c + Vector3(e * 1.2, 2.14, 0), c + Vector3(e * -1.2, 2.14, 0), Shape.tint("c8c8c0"))
		s.quad("metal", c + Vector3(e * 1.1, 1.78, e * .85), c + Vector3(e * 1.1, 1.78, e * -.85), c + Vector3(e * 1.1, 2.12, e * -.02), c + Vector3(e * 1.1, 2.12, e * .02), col); s.box("metal", c + Vector3(e * 1.1, .9, .86), Vector3(.05, 1.8, .04), trim)
	s.box("metal", c + Vector3(0, 1.79, .88), Vector3(2.24, .07, .06), trim)
