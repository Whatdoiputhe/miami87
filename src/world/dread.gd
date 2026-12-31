class_name Dread
extends Node3D
## What a frightened town puts up and leaves on: papers on poles, candles, bars, bulbs, signs, flares.
## And what any town puts up: lights in December, flags in July, plywood when the glass drops.
## Only what is near the eye exists; the rest is worked out again when somebody walks there.

const NEAR := 62.0
const GONE := 84.0
var sim: CitySim
var fx: Fx
var made := {}          ## key -> Node3D
var _t := 0.0; var _scan := 0.0
var _queue: Array = []  ## [key, Callable]
var _sheets := {}       ## who is missing -> [viewport, material]
var _flame: Array = []  ## [light, base]
var _bulbs: Array = []
var _hands := {}        ## which lamp posts: [position, outward]

func setup(s: CitySim) -> void: sim = s

func _process(dt: float) -> void:
	if sim == null: return
	_t += dt; _scan -= dt
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var eye := cam.global_position
	if _scan <= 0.0: _scan = .8; _look(eye)
	if _queue: var q: Array = _queue.pop_front(); if not made.has(q[0]): var n: Node3D = (q[1] as Callable).call(); if n: add_child(n); made[q[0]] = n; n.set_meta("at", n.position)
	for f: Array in _flame: if is_instance_valid(f[0]) and f[0].is_inside_tree(): f[0].light_energy = f[1] * (.82 + .12 * sin(_t * 11.0 + f[0].position.x) + .10 * sin(_t * 23.7 + f[0].position.z * 3.0))
	var on := sim.clock.daylight() < .34
	for b: Array in _bulbs: if is_instance_valid(b[0]): b[0].visible = on

func settle(eye: Vector3) -> void:
	_look(eye); for k in 400: if _queue.is_empty(): break
	else: var q: Array = _queue.pop_front(); if not made.has(q[0]): var n: Node3D = (q[1] as Callable).call(); if n: add_child(n); made[q[0]] = n; n.set_meta("at", n.position)

func _want(want: Dictionary, key: String, at: Vector3, eye: Vector3, fn: Callable) -> void:
	var d := maxf(absf(at.x - eye.x), absf(at.z - eye.z))
	if d > (GONE if made.has(key) else NEAR): return
	want[key] = true
	if not made.has(key): _queue.append([key, fn])

func _look(eye: Vector3) -> void:
	var want := {}; _queue = []; var m := sim.media; var date := sim.clock.date(); var day := sim.clock.day_index(); var map := sim.map
	# Papers on lamp posts, thickest where the person was last seen.
	for f: Dictionary in m.flyers.slice(-5):
		for i in map.lamps.size():
			var p: Vector3 = map.lamps[i]; if absf(p.x - eye.x) > GONE or absf(p.z - eye.z) > GONE: continue
			var d := p.distance_to(f.pos); var k := .62 if d < 90.0 else .30 if d < 220.0 else .08
			k *= clampf(1.15 - (day - f.day) / 110.0, .2, 1.0)
			if Unease.mark(i, f.id * 3 + 5) < k: _want(want, "f%d_%d" % [f.id, i], p, eye, _flyer.bind(f, i, m.flyers.find(f)))
	if m.ways.street > .3: for q in Unease.floods(eye, NEAR): _want(want, "l%d_%d" % [int(q.x), int(q.z)], q, eye, _flood.bind(q))
	var warn: Array = [["DO NOT", "GET IN", "MIAMI BEACH POLICE"], ["HE WILL", "SEEM NICE", "DO NOT GO WITH HIM"]] if m.ways.ride > .2 and m.ways.ride >= m.ways.street else [["WALK", "TOGETHER", "MIAMI BEACH POLICE"], ["NOT THROUGH", "THE ALLEY", "USE THE LIGHTS"]] if m.ways.street > .25 else [["LOCK IT", "THEN CHECK IT", "MIAMI BEACH POLICE"], ["WHO HAS", "YOUR KEY?", "CHANGE THE LOCK"]] if m.ways.home > .25 else []
	if warn: for i in map.lamps.size():
		var p: Vector3 = map.lamps[i]; if absf(p.x - eye.x) < GONE and absf(p.z - eye.z) < GONE and Unease.mark(i, 613) < .3: _want(want, "c%d%s" % [i, warn[0][0].left(4)], p, eye, _warning.bind(i, warn[i % 2]))
	for s: Dictionary in m.shrines: _want(want, "s%d_%d" % [int(s.pos.x * 3.0), int(s.pos.z * 3.0)], s.pos, eye, _shrine.bind(s, day - s.day))
	var u := sim.unease
	if u.on(sim) and u.gathering.kind == "vigil": _want(want, "vigil", u.gathering.pos, eye, _candles.bind(u.gathering.pos))
	if not u.post.is_empty() and sim.clock.seconds > u.post.from - 600.0 and sim.clock.seconds < u.post.to: _want(want, "post", u.post.pos, eye, _post.bind(u.post))
	var xmas: bool = date.month == 12 or date.month == 1 and date.day < 7; var pumpkins: bool = date.month == 10 and date.day > 19 or date.month == 11 and date.day < 3
	var flags: bool = date.month == 7 and date.day < 6 or date.month == 5 and date.day > 27 or date.month == 11 and date.day == 11
	var storm: int = 0 if m.watch.is_empty() else 2 if m.watch.get("hits", false) and m.watch.day - day <= 1 else 1 if m.watch.day - day <= 2 else 0
	for b: Dictionary in map.buildings:
		if b.has("tower") or b.has("on"): continue
		if absf(b.door.x - eye.x) > GONE or absf(b.door.z - eye.z) > GONE: continue
		var scared := m.at(b.area) if m.stage >= 1 else 0.0; var home: bool = b.kind == "apts"; var mk := Unease.mark(b.id, 31)
		if home and b.style != "tower":
			for d: Dictionary in b.doors.slice(0, 8):
				if Unease.mark(b.id * 9 + d.unit, 3) < .22 + .75 * scared + .4 * m.ways.home: _want(want, "p%d_%d" % [b.id, b.doors.find(d)], d.outside, eye, _porch.bind(b, d))
			if b.floors <= 2 and mk < .5 * m.wary + .25 * scared + .6 * m.ways.home: _want(want, "b%d" % b.id, b.door, eye, _barred.bind(b))
			if m.ways.home > .15 and Unease.mark(b.id, 77) < .9 * m.ways.home: _want(want, "d%d" % b.id, b.door, eye, _sign.bind(b, [["BEWARE", "OF DOG", "HE IS LARGE"], ["THIS HOUSE", "IS ARMED", "ASK ANYONE"], ["KNOCK", "THEN STEP BACK", "WHERE I SEE YOU"], ["NO SALES", "NO SURVEYS", "NO"]][b.id % 4]))
		elif not home:
			var words := _words(b, scared, m)
			if words: _want(want, "w%d%s" % [b.id, words[0].left(6)], b.door, eye, _sign.bind(b, words))
		var fest := Unease.mark(b.id, 47)
		if xmas and fest < (.45 if home else .4): _want(want, "x%d" % b.id, b.door, eye, _lights.bind(b))
		if pumpkins and home and fest < .3: _want(want, "k%d" % b.id, b.door, eye, _pumpkin.bind(b))
		if flags and fest < .35: _want(want, "g%d" % b.id, b.door, eye, _flag.bind(b))
		if storm and b.kind not in ["police"] and b.style != "tower" and (storm == 2 and fest < .8 or fest < .35): _want(want, "o%d_%d" % [b.id, storm], b.door, eye, _board.bind(b, storm))
	for k: String in made.keys():
		if want.has(k): continue
		if made[k]: made[k].queue_free()
		made.erase(k)
	_flame = _flame.filter(func(f: Array) -> bool: return is_instance_valid(f[0]) and not f[0].is_queued_for_deletion()); _bulbs = _bulbs.filter(func(f: Array) -> bool: return is_instance_valid(f[0]) and not f[0].is_queued_for_deletion())

static func _node(s: Shape, at: Transform3D, far := 70.0) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = s.mesh(); n.transform = at; n.visibility_range_end = far; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n

func _fire(at: Vector3, e: float, r: float, col := Color(1.0, .62, .28)) -> OmniLight3D:
	var l := OmniLight3D.new(); l.position = at; l.light_color = col; l.omni_range = r; l.omni_attenuation = .9; l.light_energy = e; l.light_cull_mask = 1; l.light_specular = .4; l.distance_fade_enabled = true; l.distance_fade_begin = 38.0; l.distance_fade_length = 14.0; return l

func _flyer(f: Dictionary, i: int, nth: int) -> Node3D:
	if not _sheets.has(f.id): _sheets[f.id] = _sheet(f)
	var p := sim.map.off_path(sim.map.lamps[i], .5); var q := CityMap.on_road(p); var to := (q.pos - p) as Vector3; to.y = 0.0; to = to.normalized() if to.length() > .1 else Vector3.RIGHT
	var n := Node3D.new(); n.position = Vector3(p.x, 0, p.z)
	var quad := QuadMesh.new(); quad.size = Vector2(.215, .28); quad.material = _sheets[f.id][1]
	for e: float in ([1.0, -1.0] if Unease.mark(i, f.id) < .5 else [-1.0]):
		var o := MeshInstance3D.new(); o.mesh = quad; var dir := to.rotated(Vector3.UP, PI * .5 * (nth % 2)) * e; var tilt := (Unease.mark(i, nth + 7) - .5) * .22
		o.position = dir * .125 + Vector3(0, 1.52 + .10 * (nth % 3) + tilt * .3, 0); o.rotation = Vector3(0, atan2(dir.x, dir.z), tilt); o.visibility_range_end = 42.0; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(o)
	return n

## A photocopy of a photocopy of somebody's best picture.
func _sheet(f: Dictionary) -> Array:
	var v := SubViewport.new(); v.size = Vector2i(200, 260); v.render_target_update_mode = SubViewport.UPDATE_ONCE; v.disable_3d = true; add_child(v)
	var bg := ColorRect.new(); bg.color = Color("d9d6c8"); bg.size = Vector2(200, 260); v.add_child(bg)
	var who: Npc = sim.people[f.id] if f.id >= 0 else null
	var pic := Snapshot.new(); pic.look = who.look if who else {}; pic.sex = f.sex; pic.seed_ = f.id; pic.position = Vector2(48, 46); pic.size = Vector2(104, 118); v.add_child(pic)
	var date := SimClock.new(); date.seconds = f.day * 86400.0; var short: String = date.date_text().get_slice(",", 1).strip_edges()
	for q: Array in [["MISSING", 4, 34], [str(f.name), 166, 19], ["Age %d. Last seen %s" % [f.age, short], 192, 13], ["near %s." % sim.map.street_name_at(f.pos), 208, 13], ["Please call. Any hour.", 228, 14]]:
		var l := Label.new(); l.text = q[0]; l.position = Vector2(0, q[1]); l.size = Vector2(200, 26); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size", q[2]); l.add_theme_color_override("font_color", Color("1e1c1a")); v.add_child(l)
	var m := StandardMaterial3D.new(); m.albedo_texture = v.get_texture(); m.roughness = .95; m.albedo_color = Color(.84, .82, .76); m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return [v, m]

class Snapshot extends Control:
	var look := {}; var sex := 0; var seed_ := 0
	func _draw() -> void:
		var r := RandomNumberGenerator.new(); r.seed = seed_ + 91; var s := size; var g := func(k: float) -> Color: return Color(k, k * .98, k * .94)
		draw_rect(Rect2(Vector2.ZERO, s), g.call(.62)); var dim := func(c: Variant) -> float: return Color(str(c)).get_luminance()
		var skin: float = .30 + .55 * dim.call(look.get("skin", "c08a64")); var hair: float = .08 + .8 * dim.call(look.get("hair", "2a1a12")); var top: float = .12 + .75 * dim.call(look.get("top", "6a7a8a")); var m := Vector2(s.x * .5, s.y * .46); var w := s.x * r.randf_range(.17, .21); var h := w * 1.32
		draw_rect(Rect2(Vector2(0, s.y * .1), Vector2(s.x, s.y * .22)), g.call(.70))
		if sex == 1: draw_circle(m + Vector2(0, h * .12), w * 1.42, g.call(hair)); draw_rect(Rect2(m + Vector2(-w * 1.38, 0), Vector2(w * 2.76, h * r.randf_range(.7, 1.5))), g.call(hair))
		var sh := PackedVector2Array([Vector2(s.x * .06, s.y), Vector2(s.x * .16, s.y * .82), Vector2(m.x - w * .55, s.y * .75), Vector2(m.x + w * .55, s.y * .75), Vector2(s.x * .84, s.y * .82), Vector2(s.x * .94, s.y)]); draw_colored_polygon(sh, g.call(top))
		draw_rect(Rect2(Vector2(m.x - w * .42, m.y + h * .5), Vector2(w * .84, s.y * .80 - m.y - h * .5)), g.call(skin * .8))
		var o := PackedVector2Array(); for i in 24: var a := TAU * i / 24.0; o.append(m + Vector2(cos(a) * w * (1.0 - .18 * maxf(0.0, sin(a))), sin(a) * h))
		draw_colored_polygon(o, g.call(skin)); var cap := PackedVector2Array(); for i in 13: var a := PI + PI * i / 12.0; cap.append(m + Vector2(cos(a) * w * 1.08, sin(a) * h * 1.1))
		cap.append(m + Vector2(w * .9, -h * .42)); cap.append(m + Vector2(-w * .3, -h * .55)); draw_colored_polygon(cap, g.call(hair))
		for e: float in [-1.0, 1.0]: var x := m + Vector2(e * w * .42, -h * .08); draw_circle(x, w * .10, g.call(.1)); draw_line(x + Vector2(-w * .2, -h * .15), x + Vector2(w * .2, -h * .16), g.call(hair * .8), 2)
		draw_line(m + Vector2(0, h * .02), m + Vector2(-w * .1, h * .28), g.call(skin * .7), 1.5); draw_arc(m + Vector2(0, h * .38), w * .36, .35, PI - .35, 8, g.call(skin * .42), 2.5)
		for i in 46: draw_line(Vector2(0, r.randf() * s.y), Vector2(s.x, r.randf() * s.y), Color(0, 0, 0, .035), 1)
		for i in 180: draw_rect(Rect2(Vector2(r.randf() * s.x, r.randf() * s.y), Vector2.ONE * 1.5), Color(1, 1, 1, .28) if r.randf() < .5 else Color(0, 0, 0, .22))

func _candle(s: Shape, at: Vector3, h: float, lit := true) -> void:
	s.rod("label", at, at + Vector3(0, h, 0), .021, .021, 7, Shape.tint(["e9dfc4", "c9453f", "4a6aa0", "e9dfc4"][int(absf(at.x) * 40.0) % 4])); if lit: s.rod("i.label", at + Vector3(0, h + .008, 0), at + Vector3(0, h + .045, 0), .009, .002, 5, Shape.tint("ffc060", 1.0, .97))

func _shrine(d: Dictionary, age: int) -> Node3D:
	var r := RandomNumberGenerator.new(); r.seed = int(d.pos.x * 31.0 + d.pos.z * 17.0); var s := Shape.new(); var at := _edge(d.pos); var fresh := clampf(1.0 - age / 30.0, 0.0, 1.0)
	for k in 4 + r.randi() % 5: var a := r.randf() * TAU; _candle(s, Vector3(cos(a) * r.randf_range(.12, .42), .0, sin(a) * r.randf_range(.10, .28)), r.randf_range(.07, .22), r.randf() < .25 + .75 * fresh)
	for k in 3 + r.randi() % 3:  # flowers in cellophane, browning from the edge in
		var x := r.randf_range(-.5, .5); var yaw := r.randf() * TAU; var dir := Vector3(cos(yaw), .10, sin(yaw)); var c := Vector3(x, .03, r.randf_range(-.2, .3)); s.rod("label", c, c + dir * .30, .012, .035, 6, Shape.tint("5f7a48" if fresh > .4 else "7a6a40"))
		for q in 6: var p := c + dir * .32 + Vector3(r.randf_range(-.05, .05), r.randf_range(.0, .05), r.randf_range(-.05, .05)); s.box("label", p, Vector3.ONE * .032, Shape.tint(["d8536a", "f0e4d8", "e0b040", "b866a0"][(k + q % 2) % 4], lerpf(.45, 1.0, fresh)))
	s.box("wood", Vector3(.02, .17, -.30), Vector3(.24, .30, .02), Shape.tint("5a4030")); s.box("label", Vector3(.02, .17, -.287), Vector3(.19, .25, .006), Shape.tint("cfc8b8")); s.box("label", Vector3(.02, .19, -.282), Vector3(.07, .10, .004), Shape.tint("8a6a54")); s.box("label", Vector3(.02, .10, -.282), Vector3(.13, .07, .004), Shape.tint("4a5a70"))
	if r.randf() < .5: s.box("label", Vector3(-.34, .09, -.1), Vector3(.12, .17, .10), Shape.tint("a8764a")); s.box("label", Vector3(-.34, .22, -.1), Vector3(.10, .10, .09), Shape.tint("a8764a"))  # a bear
	var n := Node3D.new(); n.position = at; n.rotation.y = _face(at); n.add_child(_node(s, Transform3D.IDENTITY, 50.0))
	if fresh > .25: var l := _fire(Vector3(0, .5, .1), .9 * fresh, 3.2); n.add_child(l); _flame.append([l, .9 * fresh]); _bulbs.append([l])
	return n

## Somewhere out of the way of feet: the foot of a wall or the kerb side of the pavement.
func _edge(p: Vector3) -> Vector3:
	var q := Vector3(p.x, 0, p.z); var bi := sim.map.building_at(q)
	if bi >= 0: var w := sim.map.way_in(sim.map.buildings[bi], q); q = w.outside + sim.map.buildings[bi].uu * 1.35
	else:
		if CityMap.kind_at(q.x, q.z) in ["road", "span", "alley", "lot"]: var on := CityMap.on_road(q); var o: Vector3 = q - on.pos; o.y = 0.0; q = on.pos + (o.normalized() if o.length() > .1 else Vector3.RIGHT) * ((CityMap.ave(on.span.name).w if on.span.axis == 0 else CityMap.STREET_W) * .5 + CityMap.WALK - .55)
		q = sim.map.off_path(q, .55)
	q.y = StreetArt.ground(q); return q

func _face(p: Vector3) -> float: var on := CityMap.on_road(p); var d: Vector3 = on.pos - p; return atan2(d.x, d.z)

func _candles(at: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = Vector3(at.x, StreetArt.ground(at), at.z); var s := Shape.new(); var r := RandomNumberGenerator.new(); r.seed = 5
	for k in 22: var a := r.randf() * TAU; var q := r.randf_range(.1, .8); _candle(s, Vector3(cos(a) * q, 0, sin(a) * q), r.randf_range(.06, .24))
	n.add_child(_node(s, Transform3D.IDENTITY, 60.0)); var l := _fire(Vector3(0, 1.0, 0), 5.5, 9.5); n.add_child(l); _flame.append([l, 5.5]); return n

func _post(p: Dictionary) -> Node3D:
	var n := Node3D.new(); n.position = p.pos; n.rotation.y = p.yaw; var s := Shape.new()
	for k in 7:
		var at := Vector3(-2.6 + k * .85, 0, -7.0 + k * 2.1); s.rod("label", at + Vector3(0, .03, 0), at + Vector3(0, .70, 0), .15, .03, 9, Shape.tint("e06a24")); s.box("label", at + Vector3(0, .015, 0), Vector3(.36, .03, .36), Shape.tint("2a2a2a")); s.rod("label", at + Vector3(0, .36, 0), at + Vector3(0, .48, 0), .102, .080, 9, Shape.tint("e8e4da"))
	var old := s.xf; s.xf = Transform3D(Basis.IDENTITY, Vector3(3.9, 0, 1.0)); s.box("label", Vector3(0, 1.15, 0), Vector3(1.3, .7, .04), Shape.tint("e8c23a")); for e: float in [-.5, .5]: s.rod("metal", Vector3(e, 0, 0), Vector3(e, 1.5, 0), .02, .02, 5, Shape.tint("55585a"))
	StrokeFont.draw(s, "label", "POLICE", Vector3(0, 1.22, .03), .2, .016, Shape.tint("1c1c1e")); StrokeFont.draw(s, "label", "CHECK", Vector3(0, .94, .03), .2, .016, Shape.tint("1c1c1e")); s.xf = old
	for x: float in [-3.6, 3.4]: s.xf = Transform3D(Basis(Vector3.UP, .15 * signf(x)), Vector3(x, 0, 9.0)); for y: float in [.55, .9]: s.box("label", Vector3(0, y, 0), Vector3(2.2, .2, .04), Shape.tint("e4dfd0")); for q in 4: s.box("label", Vector3(-.8 + q * .54, y, .022), Vector3(.24, .2, .01), Shape.tint("d86a28"), "Z")
	s.xf = old
	for z: float in [-9.0, -4.0, 1.0, 6.0]:
		s.rod("i.label", Vector3(2.9, .05, z), Vector3(3.12, .05, z), .014, .014, 5, Shape.tint("ff3a2a", 1.0, .97)); var l := _fire(Vector3(3.0, .5, z), 2.6, 7.5, Color(1.0, .22, .14)); n.add_child(l); _flame.append([l, 2.6])
	n.add_child(_node(s, Transform3D.IDENTITY, 120.0)); return n

func _porch(b: Dictionary, d: Dictionary) -> Node3D:
	var f := BuildingArt.frame(b); var wall: Vector3 = d.door
	var n := Node3D.new(); n.position = wall + (f.basis * Vector3(.72, 2.18, .10)); n.basis = f.basis; var s := Shape.new(); var warm := Unease.mark(b.id, d.unit + 3) < .75
	s.box("metal", Vector3(0, 0, -.04), Vector3(.12, .16, .05), Shape.tint("3a342c")); var bulb := Shape.new(); bulb.rod("i.label", Vector3(0, -.06, .05), Vector3(0, .05, .05), .045, .04, 8, Shape.tint("ffd890" if warm else "fff4c0", 1.0, .97)); n.add_child(_node(s, Transform3D.IDENTITY)); var lit := _node(bulb, Transform3D.IDENTITY, 80.0); n.add_child(lit)
	var l := _fire(Vector3(0, .1, .5), 1.5, 5.5, Color(1.0, .80, .48) if warm else Color(1.0, .92, .62)); l.distance_fade_begin = 26.0; n.add_child(l); _bulbs.append([l]); _bulbs.append([lit]); return n

## A police notice, wired to the post at reading height.
func _warning(i: int, words: Array) -> Node3D:
	var p := sim.map.off_path(sim.map.lamps[i], .5); p.y = 0.0; var s := Shape.new(); s.box("label", Vector3.ZERO, Vector3(.50, .66, .014), Shape.tint("e8dcb0"), "xXyYZz"); s.box("label", Vector3(0, .25, .009), Vector3(.46, .11, .004), Shape.tint("8c2420"), "Z"); StrokeFont.draw(s, "label", "WARNING", Vector3(0, .222, .013), .06, .006, Shape.tint("f0e6c8"))
	for k in 3: StrokeFont.draw(s, "label", words[k], Vector3(0, [.08, -.06, -.24][k], .012), minf([.10, .10, .045][k], .43 / StrokeFont.width(words[k], 1.0)), .007 if k < 2 else .004, Shape.tint("26221e"))
	return _node(s, Transform3D(Basis(Vector3.UP, _face(p) + PI), p + Vector3(0, 1.72, 0) + Vector3(sin(_face(p) + PI), 0, cos(_face(p) + PI)) * .10), 52.0)

func _flood(at: Vector3) -> Node3D:
	var n := Node3D.new(); n.position = at; var s := Shape.new(); var pole := Shape.tint("8f8a7c"); s.rod("wood", Vector3.ZERO, Vector3(0, 5.2, 0), .11, .085, 8, Shape.tint("8a7250")); var side := 1.0
	s.box("metal", Vector3(0, 5.0, 0), Vector3(.5, .07, .09), pole); s.box("metal", Vector3(0, 4.86, .12), Vector3(.44, .22, .16), pole); s.box("label", Vector3(0, 1.5, .115), Vector3(.24, .3, .01), Shape.tint("e0d8a0"), "Zz"); s.rod("trimmat", Vector3(.05, 5.0, 0), Vector3(.05, .4, .10), .012, .012, 4, Shape.tint("1c1a18"), false)
	var bulb := Shape.new(); bulb.box("i.label", Vector3(0, 4.84, .205), Vector3(.36, .15, .01), Shape.tint("e8f4ff", 1.0, .97), "Z"); n.add_child(_node(s, Transform3D.IDENTITY)); var lit := _node(bulb, Transform3D.IDENTITY, 80.0); n.add_child(lit)
	var l := _fire(Vector3(0, 4.6, .7), 2.6, 15.0, Color(.80, .90, 1.0)); l.distance_fade_begin = 44.0; n.add_child(l); _bulbs.append([l]); _bulbs.append([lit]); n.rotation.y = PI * .5 * (side if int(at.z) % 88 >= 44 else -side)
	if _glow == null:
		var m := ShaderMaterial.new(); m.shader = preload("res://shaders/halo.gdshader"); _glow = QuadMesh.new(); _glow.size = Vector2(3.0, 3.0); _glow.material = m
		_wash = QuadMesh.new(); _wash.size = Vector2(17, 17); var pm := StandardMaterial3D.new(); pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var tex := GradientTexture2D.new(); tex.fill = GradientTexture2D.FILL_RADIAL; tex.fill_from = Vector2(.5, .5); tex.fill_to = Vector2(1, .5); tex.width = 64; tex.height = 64; var g := Gradient.new(); g.set_color(0, Color(.13, .15, .17)); g.set_color(1, Color(0, 0, 0)); g.add_point(.5, Color(.05, .058, .066)); tex.gradient = g; pm.albedo_texture = tex; _wash.material = pm
	for q: Array in [[_glow, Vector3(0, 4.84, .3), 0.0], [_wash, Vector3(0, .05, 1.8), -PI * .5]]: var h := MeshInstance3D.new(); h.mesh = q[0]; h.position = q[1]; h.rotation.x = q[2]; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; h.visibility_range_end = 90.0; n.add_child(h); _bulbs.append([h])
	return n
var _glow: QuadMesh; var _wash: QuadMesh

func _barred(b: Dictionary) -> Node3D:
	var s := Shape.new(); var some := false; var col := Shape.tint("e4dcc8" if b.id % 2 else "26282a")
	for w: Dictionary in b.plan.get("windows", []):
		if w.bath or w.m.y < -b.depth * .75: continue
		HomeArt.bars(s, w.m, w.along, w.n, w.half, w.y0, w.y1, col); some = true
	return _node(s, BuildingArt.frame(b)) if some else null

func _words(b: Dictionary, scared: float, m: Media) -> Array:
	if sim.unease.shuts(sim, b, 23.5): return ["WE CLOSE", "AT SUNSET", "GET HOME SAFE"]
	if b.kind == "hardware" and m.stage >= 2 and scared > .25: return ["NO MORE", "DEADBOLTS", "TRY TUESDAY"]
	if b.kind in ["mart", "diner", "laundry"] and m.stage >= 2 and scared > .3 and Unease.mark(b.id, 8) < .6: return [["LADIES:", "ASK FOR A WALK", "TO YOUR CAR"], ["WE BUZZ", "YOU IN", "AFTER 9"], ["KNOW SOMETHING?", "555-0142", "DAY OR NIGHT"]][b.id % 3]
	if b.kind in ["bar", "club"] and m.stage >= 2 and scared > .3: return ["LEAVE WITH", "THE FRIENDS", "YOU CAME WITH"]
	if b.kind == "church" and m.stage >= 1: return ["OPEN ALL NIGHT", "COME IN", "AND SIT"]
	return []

func _sign(b: Dictionary, words: Array) -> Node3D:
	var s := Shape.new(); s.box("label", Vector3.ZERO, Vector3(.62, .46, .012), Shape.tint(["e8e2cc", "e8d480", "e0e4e0"][b.id % 3]), "xXyYZ")
	for k in 3: StrokeFont.draw(s, "label", words[k], Vector3(0, .10 - k * .13, .010), minf(.082, .54 / StrokeFont.width(words[k], 1.0)), .0055, Shape.tint("a02a22" if k == 1 else "26221e"))
	for e: float in [-1.0, 1.0]: s.box("label", Vector3(e * .29, .21, .009), Vector3(.09, .035, .004), Shape.tint("c8b87a"), "Z")
	var f := BuildingArt.frame(b); return _node(s, f * Transform3D(Basis(Vector3.BACK, (Unease.mark(b.id, 12) - .5) * .08), Vector3(b.plan.door + b.off - 1.05, 1.62, .06)), 48.0)

func _lights(b: Dictionary) -> Node3D:
	var s := Shape.new(); var w: float = b.width; var y := 2.72; var i := 0; var x := .4; var z := .16 if b.kind != "apts" else .3
	var cols := ["ff4030", "40c050", "4080ff", "ffc030", "ff60c0"]; if Unease.mark(b.id, 5) < .3: cols = ["fff0c0"]
	while x < minf(w - .4, 24.0):
		var sag := .10 * sin(fmod(x, 2.0) * PI * .5); s.box("i.label", Vector3(x, y - sag, z), Vector3(.035, .055, .035), Shape.tint(cols[i % cols.size()], 1.0, .96)); x += .28; i += 1
	var n := Node3D.new(); n.transform = BuildingArt.frame(b); var lit := _node(s, Transform3D.IDENTITY, 90.0); n.add_child(lit); _bulbs.append([lit])
	var t := Shape.new(); var c := Vector3(b.plan.door + b.off, 1.62, .07)  # a wreath
	for k in 14: var a := TAU * k / 14.0; var e := TAU * (k + 1.1) / 14.0; t.rod("label", c + Vector3(cos(a), sin(a), 0) * .19, c + Vector3(cos(e), sin(e), 0) * .19, .045, .045, 5, Shape.tint("2f5a34" if k % 2 else "386a3a"))
	t.box("label", c + Vector3(0, -.19, .05), Vector3(.14, .08, .03), Shape.tint("b83030")); if b.kind == "apts": n.add_child(_node(t, Transform3D.IDENTITY, 50.0))
	return n

func _pumpkin(b: Dictionary) -> Node3D:
	var s := Shape.new(); for k in 3: s.rod("label", Vector3(0, .02 + k * .085, 0), Vector3(0, .105 + k * .085, 0), [.13, .17, .16][k], [.17, .16, .08][k], 10, Shape.tint("d8702a", [.8, 1.0, .95][k]))
	s.rod("label", Vector3(0, .27, 0), Vector3(.02, .34, 0), .02, .015, 5, Shape.tint("5a6a30")); for e: float in [-.06, .06]: s.box("i.label", Vector3(e, .18, .155), Vector3(.045, .04, .02), Shape.tint("ffb040", 1.0, .95)); s.box("i.label", Vector3(0, .10, .16), Vector3(.13, .025, .02), Shape.tint("ffb040", 1.0, .95))
	var at: Vector3 = b.doors[0].door + b.uu * .85 + b.out * .42; at.y = .02; return _node(s, Transform3D(BuildingArt.frame(b).basis, at), 45.0)

func _flag(b: Dictionary) -> Node3D:
	var s := Shape.new(); s.rod("metal", Vector3.ZERO, Vector3(0, .62, 1.0), .014, .012, 6, Shape.tint("d8d4c8")); var o := Vector3(0, .60, .97)
	for k in 7: s.box("label", o + Vector3(.012 * (k % 2), -.05 - k * .075, -.38), Vector3(.012, .075, .74), Shape.tint("b83a3a" if k % 2 == 0 else "e8e4da")); s.box("label", o + Vector3(.006, -.16, -.15), Vector3(.03, .29, .30), Shape.tint("34487a"))
	return _node(s, BuildingArt.frame(b) * Transform3D(Basis(Vector3.UP, -.55), Vector3(b.plan.door + b.off + .82, 1.86, .10)), 70.0)

## Two days out it is tape. The last day it is plywood, and somebody has written on it.
func _board(b: Dictionary, storm: int) -> Node3D:
	var s := Shape.new(); var r := RandomNumberGenerator.new(); r.seed = b.id
	var sheet := func(a: Vector3, z: Vector3, y0: float, y1: float, out: Vector3) -> void:
		if storm == 2: s.quad("wood", a + out + Vector3(0, y0, 0), z + out + Vector3(0, y0, 0), z + out + Vector3(0, y1, 0), a + out + Vector3(0, y1, 0), Shape.tint("c0a070", r.randf_range(.8, 1.05)))
		else:
			for q: Array in [[a + Vector3(0, y0, 0), z + Vector3(0, y1, 0)], [z + Vector3(0, y0, 0), a + Vector3(0, y1, 0)]]: s.rod("label", q[0] + out, q[1] + out, .03, .03, 3, Shape.tint("d8cc9c"), false)
	if b.plan.glass:
		var door: float = b.plan.door + b.off; var x := .4
		while x < b.width - 1.0:
			var z := minf(x + 1.75, b.width - .35)
			if z < door - .75 or x > door + .75: sheet.call(Vector3(x, 0, .05), Vector3(z, 0, .05), .52, 2.62, Vector3.ZERO)
			x = z + .1 if not (x < door + .75 and z > door - .75) else door + .8
		if storm == 2: StrokeFont.draw(s, "label", ["GO AWAY %s" % str(sim.media.watch.get("name", "")), "OPEN MONDAY MAYBE", "STILL HERE", "BE NICE %s" % str(sim.media.watch.get("name", ""))][b.id % 4], Vector3(b.width * .5 + (2.2 if absf(b.width * .5 - door) < 1.8 else 0.0), 1.7, .075), .26, .02, Shape.tint("2a2a30"))
	else:
		for w: Dictionary in b.plan.get("windows", []):
			if w.m.y < -b.depth * .8: continue
			var c := HomeArt.P(w.m.x, 0, w.m.y); var e: Vector3 = Vector3(w.along.x, 0, -w.along.y) * (w.half + (.08 if storm == 2 else 0.0)); var out := Vector3(w.n.x, 0, -w.n.y); if e.cross(Vector3.UP).dot(out) < 0.0: e = -e
			sheet.call(c - e, c + e, w.y0 - .06, w.y1 + .06, out * (.07 if storm == 2 else -.02))
	return _node(s, BuildingArt.frame(b), 95.0)
