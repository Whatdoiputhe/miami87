class_name Above
extends Node3D
## What moves that nobody can walk up to: the elevated highway, gulls, planes into the airport, boats going somewhere,
## the ship on the horizon, and, when the city is frightened enough, a helicopter with a light.

var sim: CitySim
var eye := Vector3.ZERO
var road: Array = []     ## {n, z, v, lane, lamp}
var birds: Array = []    ## {n, l, r, c, rad, h, t, w}
var craft: Array = []    ## {n, a, b, t, v, lights}
var plane: Node3D
var chopper: Node3D
var beam: SpotLight3D
var pool: MeshInstance3D
var _plane_t := 40.0
var _fly := -1.0
var _t := 0.0
var _hunt := Vector3.ZERO
var _r := RandomNumberGenerator.new()

static func _light(c: Color, size := .5) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(size, size); var s := StandardMaterial3D.new(); s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.albedo_color = c; s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; s.disable_fog = true; s.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = s; m.mesh = q; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return m

static func _far(s: Shape, reach: float) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = s.mesh(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visibility_range_end = reach; return n

func setup(sim_: CitySim) -> void:
	sim = sim_; _r.seed = 870; var kinds := ["sedan", "sedan", "wagon", "coupe", "compact", "pickup", "van", "taxi"]
	for i in 26:
		var m := CarArt.meshes(kinds[i % 8], _r.randi() % CarArt.PAINT.size()); var n := Node3D.new(); var b := MeshInstance3D.new(); b.mesh = m.body; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.visibility_range_end = 260.0; n.add_child(b); add_child(n)
		if i % 4 == 3:  # something tall enough to see from the street
			var t := Shape.new(); var c := Shape.tint(["d8d4c8", "8a3a2e", "c8ccd0", "3a5a7a", "b8a070", "6a7a6a"][i % 6]); t.box("i.label", Vector3(0, 2.45, 2.6), Vector3(2.4, 2.7, 11.0), c); t.box("i.label", Vector3(0, .75, 2.6), Vector3(1.6, .6, 11.0), Shape.tint("26282a")); t.box("i.label", Vector3(0, 1.7, -4.8), Vector3(2.3, 2.6, 2.4), Shape.tint(["7a2a24", "34506a", "d0ccc0"][i % 3])); t.box("glass", Vector3(0, 2.35, -6.02), Vector3(2.0, .8, .05), Color.WHITE)
			b.mesh = t.mesh(); m = {"len": 12.6}
		var head := _light(Color(1.6, 1.45, 1.1), .42); head.position = Vector3(0, .7, -m.len * .5 - .1); var tail := _light(Color(1.3, .08, .05), .3); tail.position = Vector3(0, .8, m.len * .5 + .1); n.add_child(head); n.add_child(tail)
		road.append({"n": n, "z": _r.randf_range(-480, 740), "v": _r.randf_range(21, 28), "lane": i % 4, "lamps": [head, tail], "was": 1e9})
	var white := Shape.tint("dcdcd6"); var grey := Shape.tint("9a9ea2")
	for i in 14:  # a body and two wings that hinge
		var n := Node3D.new(); var s := Shape.new(); s.rod("i.label", Vector3(0, 0, .20), Vector3(0, .01, -.16), .02, .055, 5, white); s.rod("i.label", Vector3(0, .01, -.16), Vector3(0, .02, -.25), .055, .012, 5, white); n.add_child(_far(s, 170.0)); var wings := []
		for e: float in [-1.0, 1.0]:
			var w := Shape.new(); w.quad("i.label", Vector3(0, 0, .08), Vector3(0, 0, -.10), Vector3(e * .34, .05, -.13), Vector3(e * .34, .05, .03), grey); w.quad("i.label", Vector3(0, 0, -.10), Vector3(0, 0, .08), Vector3(e * .34, .05, .03), Vector3(e * .34, .05, -.13), white)
			w.quad("i.label", Vector3(e * .34, .05, .03), Vector3(e * .34, .05, -.13), Vector3(e * .62, .0, .04), Vector3(e * .60, .0, .07), Shape.tint("3a3c3e")); w.quad("i.label", Vector3(e * .34, .05, -.13), Vector3(e * .34, .05, .03), Vector3(e * .60, .0, .07), Vector3(e * .62, .0, .04), grey); var q := _far(w, 170.0); n.add_child(q); wings.append(q)
		add_child(n); var home: Vector3 = [Vector3(128, 0, 90), Vector3(135, 0, 240), Vector3(-412, 0, 160), Vector3(-820, 0, 262), Vector3(-645, 0, 90)][i % 5]
		birds.append({"n": n, "l": wings[0], "r": wings[1], "c": home + Vector3(_r.randf_range(-14, 14), 0, _r.randf_range(-22, 22)), "rad": _r.randf_range(7, 19), "h": _r.randf_range(7, 17), "t": _r.randf() * TAU, "w": _r.randf_range(.22, .42) * (1 if i % 3 else -1), "f": _r.randf() * 9.0})
	for q: Array in [[0, Vector3(214, -.95, -150), Vector3(222, -.95, 520), 6.5], [1, Vector3(268, -.95, 500), Vector3(262, -.95, -160), 3.2], [2, Vector3(-560, -.95, 150), Vector3(-560, -.95, 236), 2.4], [2, Vector3(-642, -.95, 262), Vector3(-795, -.95, 262), 1.7], [1, Vector3(150, -.95, 520), Vector3(-390, -.95, 516), 3.4], [2, Vector3(-380, -.95, 500), Vector3(130, -.95, 498), 4.1], [2, Vector3(-385, -.95, -134), Vector3(-30, -.95, -134), 1.5]]:
		var n := _far(StreetArt.boat(q[0], _r), 330.0); add_child(n); var l := _light(Color(1.3, 1.2, 1.0), .3); l.position = Vector3(0, 3.2, 0); var g := _light(Color(.1, 1.2, .3), .22); g.position = Vector3(1.0, 1.3, -2.5); n.add_child(l); n.add_child(g); craft.append({"n": n, "a": q[1], "b": q[2], "t": _r.randf(), "v": q[3], "lights": [l, g], "d": 1.0})
	var ship := Shape.new(); ship.box("i.label", Vector3(0, 6, 0), Vector3(16, 12, 118), Shape.tint("2c3440")); ship.box("i.label", Vector3(0, 17, 42), Vector3(14, 12, 16), Shape.tint("c8c4b8")); ship.box("i.label", Vector3(0, 26, 45), Vector3(5, 7, 6), Shape.tint("8a3a2e"))
	for k in 5: ship.box("i.label", Vector3(0, 14, -46 + k * 17), Vector3(13, 5, 13), Shape.tint(["8a4a34", "3a5a6a", "7a7a6a", "5a6a4a", "9a7a4a"][k]))
	var sn := _far(ship, 900.0); add_child(sn); var sl := []; for p: Vector3 in [Vector3(0, 30, 45), Vector3(0, 22, -54), Vector3(-7, 19, 38), Vector3(-7, 16, 44)]: var l := _light(Color(1.4, 1.25, .95), 1.3); l.position = p; sn.add_child(l); sl.append(l)
	craft.append({"n": sn, "a": Vector3(540, -1.5, -420), "b": Vector3(560, -1.5, 820), "t": .35, "v": 2.6, "lights": sl, "d": 1.0})
	var p := Shape.new(); p.rod("i.label", Vector3(0, 0, 17), Vector3(0, 0, -16), 1.1, 1.9, 9, white); p.rod("i.label", Vector3(0, 0, -16), Vector3(0, -.3, -19.5), 1.9, .3, 9, white); p.box("i.label", Vector3(0, 3.4, 15.5), Vector3(.3, 5.4, 3.4), Shape.tint("b84a34"))
	for e: float in [-1.0, 1.0]: for up in 2: var a := [Vector3(0, -.6, -4), Vector3(0, -.6, 3), Vector3(e * 16, .7, 7.5), Vector3(e * 16, .7, 5)]; if (e > 0) == (up == 0): a.reverse(); p.quad("i.label", a[0], a[1], a[2], a[3], grey)
	for e: float in [-1.0, 1.0]: p.rod("metal", Vector3(e * 5.4, -1.5, 1.0), Vector3(e * 5.4, -1.5, -3.6), .8, .9, 8, grey); p.box("i.label", Vector3(e * 3, 5.9, 16.6), Vector3(6, .2, 2.2), grey)
	plane = Node3D.new(); plane.add_child(_far(p, 1200.0)); add_child(plane); plane.visible = false; plane.set_meta("heard", true); plane.set_meta("z", 0.0)
	for q: Array in [[Vector3(-16, .8, 6), Color(1.6, .1, .05)], [Vector3(16, .8, 6), Color(.1, 1.5, .3)], [Vector3(0, -2, 0), Color(2, 2, 2)], [Vector3(0, -1.5, -18), Color(2, 1.9, 1.6)]]: var l := _light(q[1], 2.0); l.position = q[0]; plane.add_child(l)
	var h := Shape.new(); var blue := Shape.tint("2a3a56"); h.rod("i.label", Vector3(0, 0, .9), Vector3(0, .05, -1.1), .85, .75, 9, blue); h.rod("glass", Vector3(0, .05, -1.1), Vector3(0, -.1, -2.0), .75, .25, 9, Color.WHITE); h.rod("i.label", Vector3(0, .3, .9), Vector3(0, .55, 6.0), .42, .12, 7, white); h.box("i.label", Vector3(0, 1.1, 6.0), Vector3(.08, 1.4, .6), blue)
	for e: float in [-1.0, 1.0]: h.rod("metal", Vector3(e * .9, -1.35, 1.4), Vector3(e * .9, -1.35, -1.6), .05, .05, 5, grey); for z: float in [-.7, .8]: h.rod("metal", Vector3(e * .5, -.6, z), Vector3(e * .9, -1.35, z), .04, .04, 5, grey)
	chopper = Node3D.new(); chopper.add_child(_far(h, 420.0)); var ro := Shape.new(); ro.box("metal", Vector3.ZERO, Vector3(10.0, .03, .18), Shape.tint("3a3c3e")); ro.box("metal", Vector3.ZERO, Vector3(.18, .03, 10.0), Shape.tint("3a3c3e"))
	var rn := _far(ro, 420.0); rn.position.y = 1.15; rn.name = "rotor"; chopper.add_child(rn)
	for q: Array in [[Vector3(0, -.95, .6), Color(1.8, .1, .05)], [Vector3(0, 1.8, 6), Color(1.6, 1.6, 1.6)]]: var l := _light(q[1], .7); l.position = q[0]; chopper.add_child(l)
	beam = SpotLight3D.new(); beam.spot_range = 90.0; beam.spot_angle = 6.5; beam.light_color = Color(.9, .95, 1.0); beam.light_energy = 30.0; beam.spot_attenuation = .35; beam.light_cull_mask = 5; beam.shadow_enabled = false; chopper.add_child(beam); chopper.visible = false; add_child(chopper)
	var cone := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = .25; cy.bottom_radius = 5.2; cy.height = 1.0; cy.cap_top = false; cy.cap_bottom = false; cy.radial_segments = 14; var cm := StandardMaterial3D.new(); cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; cm.albedo_color = Color(.55, .62, .75, .035); cm.cull_mode = BaseMaterial3D.CULL_DISABLED; cy.material = cm; cone.mesh = cy; cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; pool = cone; add_child(cone); cone.visible = false

## How busy the highway is, by the hour.
static func rush(h: float) -> float: return clampf(.12 + .88 * exp(-pow((h - 8.0) / 1.6, 2)) + .95 * exp(-pow((h - 17.4) / 2.0, 2)) + .55 * smoothstep(6.0, 10.0, h) * (1.0 - smoothstep(19.0, 24.0, h)), 0.0, 1.0)

func step(dt: float, eye_: Vector3, inside: bool) -> void:
	eye = eye_; _t += dt; var h := sim.clock.hour(); var night := sim.clock.daylight() < .34; var w := sim.weather
	var near := absf(eye.x - CityData.RAIL_X) < 250.0; var many := int(road.size() * rush(h)) + 1
	for i in road.size():
		var c: Dictionary = road[i]; c.n.visible = near and i < many
		if not c.n.visible: continue
		var south: bool = c.lane < 2; c.z += c.v * dt * (1.0 if south else -1.0)
		if c.z > 740.0 or c.z < -480.0: c.z = -480.0 if south else 740.0; c.v = _r.randf_range(20, 28); c.lane = (0 if south else 2) + _r.randi() % 2
		c.n.position = Vector3(CityData.RAIL_X + [-6.0, -2.4, 2.4, 6.0][c.lane], 7.68, c.z); c.n.rotation.y = PI if south else 0.0
		for l: MeshInstance3D in c.lamps: l.visible = night
	var sky: bool = not night and w.rain < .3
	for b: Dictionary in birds:
		b.n.visible = sky and eye.distance_squared_to(b.c) < 32000.0
		if not b.n.visible: continue
		b.t += b.w * dt; var a: float = b.t; var at: Vector3 = b.c + Vector3(cos(a) * b.rad, b.h + sin(a * 1.7 + b.f) * 1.6, sin(a) * b.rad * 1.5); var d: Vector3 = at - b.n.position; b.n.position = at
		if d.length() > .001 and d.length() < 3.0: b.n.rotation.y = lerp_angle(b.n.rotation.y, atan2(-d.x, -d.z), .2); b.n.rotation.z = -.35 * signf(b.w)
		var glide: bool = sin(_t * .4 + b.f * 3.0) > -.1; var f: float = .10 if glide else sin(_t * 15.0 + b.f) * .62; b.l.rotation.z = -f; b.r.rotation.z = f
	for c: Dictionary in craft:
		var L: float = c.a.distance_to(c.b); c.t += c.v * dt / L * c.d
		if c.t > 1.0 or c.t < 0.0: c.d = -c.d; c.t = clampf(c.t, 0.0, 1.0)
		var at: Vector3 = (c.a as Vector3).lerp(c.b, c.t); c.n.visible = eye.distance_squared_to(at) < 810000.0; if not c.n.visible: continue
		c.n.position = at + Vector3(0, sin(_t * .7 + L) * .05, 0); var d: Vector3 = (c.b - c.a) * c.d; c.n.rotation = Vector3(0, atan2(-d.x, -d.z), sin(_t * .55 + L) * .02)
		for l: MeshInstance3D in c.lights: l.visible = night
	_plane_t -= dt
	if _plane_t <= 0.0 and _fly < 0.0 and w.state != Weather.STORM: _fly = 0.0; _plane_t = _r.randf_range(110, 260) if h > 6.0 and h < 23.5 else _r.randf_range(300, 700); plane.set_meta("z", eye.z + _r.randf_range(-160, 160)); plane.set_meta("heard", false)
	plane.visible = _fly >= 0.0
	if _fly >= 0.0:  # over the beach, over the bay, and down toward the airport in the west
		_fly += dt; var x := 900.0 - _fly * 62.0; plane.position = Vector3(x, 150.0 + maxf(0.0, x + 500.0) * .11, plane.get_meta("z")); plane.rotation = Vector3(0, PI * .5, 0)
		if not plane.get_meta("heard") and x - eye.x < 640.0: plane.set_meta("heard", true); Sound.ui("plane", -21.0 if not inside else -33.0)
		for i in range(1, 5): var l: MeshInstance3D = plane.get_child(i); l.visible = night and (i != 3 or fmod(_t, 1.1) < .12)
		if x < -1500.0: _fly = -1.0
	_helicopter(dt, night, inside); _fireworks(dt, inside)

const COLOURS := ["ff5a48", "ffd070", "78d8ff", "a8ff90", "ff90e0", "fff4e0", "c8a0ff", "ffb040"]
var last := Vector3.ZERO  ## where everybody is looking
var show: MultiMeshInstance3D
var shells: Array = []   ## {p, v, t, up, c, kind, i, n, seed, big, heard}
var glow: OmniLight3D
var _next := 0.0
const SPARKS := 151  ## the last one is the light on its own smoke
const SHELLS := 9

static func _spot() -> GradientTexture2D:
	var g := Gradient.new(); g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, .55), Color(1, 1, 1, 0)]); g.offsets = PackedFloat32Array([0, .3, 1]); var t := GradientTexture2D.new(); t.gradient = g; t.width = 32; t.height = 32; t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(.5, .5); t.fill_to = Vector2(1, .5); return t

func _fireworks(dt: float, inside: bool) -> void:
	var k := sim.clock.fireworks() if sim.weather.rain < .4 else 0.0
	if k <= 0.0 and shells.is_empty():
		if show != null: show.queue_free(); show = null; glow.queue_free(); glow = null; last = Vector3.ZERO
		return
	if show == null:
		show = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; var q := QuadMesh.new(); q.size = Vector2(1, 1); var s := StandardMaterial3D.new(); s.albedo_texture = _spot()
		s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; s.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; s.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; s.billboard_keep_scale = true; s.vertex_color_use_as_albedo = true; s.disable_fog = true; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		q.material = s; mm.mesh = q; mm.instance_count = SPARKS * SHELLS; show.multimesh = mm; show.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; show.custom_aabb = AABB(Vector3(-3000, -50, -3000), Vector3(6000, 900, 6000)); add_child(show)
		for i in mm.instance_count: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * .001), Vector3(0, -40, 0)))
		glow = OmniLight3D.new(); glow.omni_range = 420.0; glow.shadow_enabled = false; glow.light_energy = 0.0; add_child(glow)
	_next -= dt
	if _next <= 0.0 and shells.size() < SHELLS and k > 0.0:
		var used := shells.map(func(x: Dictionary) -> int: return x.i); var slot := 0
		while used.has(slot): slot += 1
		var big := k >= 1.0 and _r.randf() < .85
		var from := Vector3(-330.0 + _r.randf_range(-30, 30), 0, 160.0 + _r.randf_range(-40, 40)) if big else Vector3(eye.x + _r.randf_range(-260, 260), 5, eye.z + _r.randf_range(-260, 260))  # barge on the bay, or a neighbour's roof
		if big and _r.randf() < .4: from = Vector3(262.0, 0, 130.0 + _r.randf_range(-50, 50))
		if not big and from.distance_to(eye) < 70.0: from = eye + (from - eye).normalized() * 90.0
		shells.append({"p": from, "v": Vector3(_r.randf_range(-7, 7), _r.randf_range(82, 104) if big else _r.randf_range(52, 66), _r.randf_range(-7, 7)), "t": 0.0, "up": _r.randf_range(2.1, 2.7) if big else _r.randf_range(1.3, 1.7), "c": Color(COLOURS[_r.randi() % 8]), "c2": Color(COLOURS[_r.randi() % 8]), "kind": _r.randi() % 4, "i": slot, "seed": _r.randi(), "big": big, "heard": 0, "lag": 0.0})
		if not big and from.distance_to(eye) < 260.0: Sound.at("rocket", from, 2.0, _r.randf_range(.9, 1.2), 14.0)
		_next = _r.randf_range(.25, .9) if k >= 1.0 else _r.randf_range(1.6, 5.0) / maxf(k, .1) * .4
	var lit := 0.0; var mm := show.multimesh; var up := Vector3(0, -9.8, 0)
	for s: Dictionary in shells.duplicate():
		s.t += dt; var a: float = s.t - s.up; var life := (3.4 if s.kind == 2 else 2.3) if s.big else 1.5; var o: int = s.i * SPARKS
		var top: Vector3 = s.p + s.v * minf(s.t, s.up) + Vector3(0, -17.0, 0) * minf(s.t, s.up) ** 2 * .9
		if a >= 0.0 and s.heard == 0: s.heard = 1; s.lag = top.distance_to(eye) / 343.0
		if s.heard == 1:  # you see it, then you hear it
			s.lag -= dt
			if s.lag <= 0.0: s.heard = 2; var far := top.distance_to(eye); Sound.ui("firework" if s.kind != 1 or not s.big else "firework_crackle", clampf(-2.0 - 14.0 * log(maxf(far, 90.0) / 90.0) / log(10.0) - (3.0 if not s.big else 0.0) - (11.0 if inside else 0.0), -30.0, -2.0), _r.randf_range(.8, 1.1) if s.big else _r.randf_range(1.2, 1.5))
		if a > life:
			for j in SPARKS: mm.set_instance_transform(o + j, Transform3D(Basis().scaled(Vector3.ONE * .001), Vector3(0, -40, 0)))
			if s.heard == 2 or a > life + 3.0: shells.erase(s)
			continue
		var rr := RandomNumberGenerator.new(); rr.seed = s.seed; var size := maxf(top.distance_to(eye) * .0098, .5); var speed: float = (rr.randf_range(66, 92) if s.big else 24.0)
		if s.big and a > -.6: last = top
		if a >= 0.0: lit = maxf(lit, maxf(0.0, 1.0 - a * 1.6) * (1.0 if s.big else .3)); if a < .4: glow.position = top; glow.light_color = s.c
		for j in SPARKS:
			var d := Vector3(rr.randfn(), rr.randfn(), rr.randfn()).normalized(); var w := rr.randf(); var at := Vector3(0, -40, 0); var c: Color = s.c; var z := size
			if a < 0.0:
				if j > 7: z = .001
				else: at = s.p + s.v * maxf(0.0, s.t - j * .035) + Vector3(0, -17.0, 0) * maxf(0.0, s.t - j * .035) ** 2 * .9; c = Color("ffcf88") * (1.0 - j * .11); z = size * .6
			else:
				var e := a; match int(s.kind):
					0: w = 1.0                                     # a round one
					1: w = .35 + .65 * w                            # full, and it crackles
					2: w = .55 + .45 * w; e = a                     # a willow, hanging
					3: d.y *= .12; d = d.normalized(); w = 1.0 if j % 3 else .55; if j % 3 == 0: c = s.c2  # a ring with a heart
				var trail := (j % 5) * .05 if s.kind != 1 else 0.0; e = maxf(0.0, e - trail)
				var drag := (1.0 - exp(-2.1 * e)) / 2.1; at = top + d * speed * w * drag * (1.35 if s.kind == 2 else 1.0) + up * (e * e * (.42 if s.kind == 2 else .20))
				var f := clampf(1.0 - a / life, 0.0, 1.0); c = Color.WHITE.lerp(c, smoothstep(0.0, .28, a)) * (f ** .8) * (1.0 - trail * 4.0); if s.kind == 2: c = Color("ffc860") * (f ** .6)
				if s.kind == 1 and a > .8: c = Color.WHITE * (f if sin(_t * 41.0 + j * 7.3) > .55 else .08)
				z = size * (1.0 - .4 * a / life)
			c *= 2.2
			if j == SPARKS - 1: at = top + up * a * .3; z = (speed * .9) if a >= 0.0 else .001; c = (s.c as Color) * .40 * maxf(0.0, 1.0 - a * .8) if a > .05 else Color.WHITE * .8
			mm.set_instance_transform(o + j, Transform3D(Basis().scaled(Vector3.ONE * z), at)); c.a = 1.0; mm.set_instance_color(o + j, c)
	glow.light_energy = lit * 2.2 * (0.0 if inside else 1.0)

func _helicopter(dt: float, night: bool, inside: bool) -> void:
	var m := sim.media; var chase := sim.police.pursuing and sim.player.kills > 0; var patrol := night and m.stage >= 3 and sim.weather.rain < .4 and int(sim.clock.seconds / 2400.0) % 7 == 3
	var on := chase or sim.police.alert > 0.0 and night and m.stage >= 2 or patrol
	if on and not chopper.visible: _hunt = eye + Vector3(-160, 0, -140); chopper.position = _hunt + Vector3(0, 46, 0)
	chopper.visible = on or chopper.visible and chopper.position.distance_to(eye) < 380.0
	pool.visible = chopper.visible and night; beam.visible = chopper.visible and night and chopper.position.distance_to(eye) < 200.0
	Sound.bed("chopper", "chopper", clampf(-8.0 - 20.0 * log(maxf(chopper.position.distance_to(eye), 45.0) / 45.0) / log(10.0), -60.0, -6.0) - (10.0 if inside else 0.0) if chopper.visible else -80.0)
	if not chopper.visible: return
	var want: Vector3 = sim.police.last_known if chase else sim.police.alert_pos if sim.police.alert > 0.0 else m.hot_spot + Vector3(sin(_t * .05) * 90.0, 0, cos(_t * .037) * 120.0)
	if not on: want = chopper.position + Vector3(-400, 0, -300)
	var ring := want + Vector3(cos(_t * .22) * 34.0, 0, sin(_t * .22) * 34.0); var d := ring - chopper.position; d.y = 0.0; var v := d.limit_length(24.0)
	chopper.position += v * dt * minf(1.0, d.length() / 18.0); chopper.position.y = 46.0 + sin(_t * .5) * 1.2
	if v.length() > 1.0: chopper.rotation.y = lerp_angle(chopper.rotation.y, atan2(-v.x, -v.z), 1.0 - exp(-dt * .9)); chopper.rotation.x = -.12 * minf(1.0, v.length() / 20.0)
	(chopper.get_node("rotor") as Node3D).rotation.y = fmod(_t * 31.0, TAU)
	_hunt = _hunt.lerp(want + Vector3(sin(_t * .7) * 9.0, 0, cos(_t * .53) * 9.0), 1.0 - exp(-dt * .8)); _hunt.y = 0.0
	var from := chopper.position + Vector3(0, -1.2, 0); beam.global_transform = Transform3D(Basis.looking_at(_hunt - from, Vector3.RIGHT), from)
	var dir := (_hunt - from); var y := -dir.normalized(); var x := y.cross(Vector3.FORWARD).normalized(); pool.global_transform = Transform3D(Basis(x, y * dir.length(), x.cross(y)), from + dir * .5)
