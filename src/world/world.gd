class_name World
extends Node3D
## Everything you can see and bump into, driven by the simulation's clock, weather and opening hours.
## Physics layers: 1 world, 2 people, 4 cars. Render layers: 1 outdoors, 2 indoors, both for people.

signal progress(share: float, text: String)

var sim: CitySim
var map: CityMap
var env := Environment.new()
var sky_mat := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var rooms: Array[Dictionary] = []    ## per building: {node, lights, backdrop, door, open, swing}
var lamps: Array[OmniLight3D] = []
var halos: Array[MeshInstance3D] = []
var signals: Array = []
var facades: Array[MeshInstance3D] = []
var rain: GPUParticles3D
var flash := 0.0
var player_unit_door: Node3D
const GAIN := 2.1
var _t := 0.0
var _eye := Vector3.ZERO
var _shadow_range := 60.0

func build(sim_: CitySim) -> void:
	sim = sim_; map = sim.map
	_sky()
	for s in StreetArt.ground_shapes():
		if not s.parts.is_empty(): add_child(s.node())
	var mk := StreetArt.markings().node(); mk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mk)
	_ground_body()
	progress.emit(.1, "Pouring concrete")
	await get_tree().process_frame
	for b in map.buildings:
		var f := BuildingArt.facade(b); var n := f.node(); n.visibility_range_end = 0.0; add_child(n); add_child(f.body()); facades.append(n); _occlude(b)
		var i := BuildingArt.interior(b)
		var holder := Node3D.new(); add_child(holder)
		var inner: MeshInstance3D = i.shape.node(2); holder.add_child(inner); add_child(i.shape.body())
		var room := {"node": holder, "lights": [], "id": b.id, "swing": 0.0, "lit": true, "near": false, "mesh": inner, "fan": null}
		if b.kind in ["diner", "cafe", "bar", "barber", "thrift", "pawn", "hotel"]:
			var fan := MeshInstance3D.new(); fan.mesh = BuildingArt.fan(); fan.layers = 2; fan.position = BuildingArt.room_frame(b) * Vector3(b.room * .5, BuildingArt.H - .1, -6.3); holder.add_child(fan); room.fan = fan
		for l: Dictionary in i.lights:
			var o := OmniLight3D.new()
			o.position = l.p if l.get("world", false) else BuildingArt.room_frame(b) * (l.p as Vector3)
			o.light_color = l.c; o.light_energy = l.e * GAIN; o.omni_range = l.r; o.omni_attenuation = 1.1; o.light_specular = .35
			o.light_cull_mask = 2; o.set_meta("e", l.e * GAIN); o.set_meta("k", l.k)
			holder.add_child(o); room.lights.append(o)
		_front(b, room)
		rooms.append(room)
		if b.id % 6 == 5:
			progress.emit(.1 + .75 * (b.id + 1) / 60.0, "Opening %s" % b.name)
			await get_tree().process_frame
	_outdoors()
	_rain()
	progress.emit(.95, "Turning on the neon")
	await get_tree().process_frame

func _ground_body() -> void:
	var s := Shape.new()
	s.solid(Vector3(0, -1.0 - StreetArt.CURB * .5, 165), Vector3(700, 2.0, 700))
	var b := s.body(8)  # only loose things (bodies, casings) use this; walkers use StreetArt.ground()
	add_child(b)
	var w := Shape.new()
	for q: Array in [[Vector3(CityMap.WEST - 1, 3, 165), Vector3(1, 8, 460)], [Vector3(164.5, 2, 165), Vector3(1, 8, 460)], [Vector3(-8, 3, CityMap.NORTH - 1), Vector3(360, 8, 1)], [Vector3(-8, 3, CityMap.SOUTH + 1), Vector3(360, 8, 1)]]: w.solid(q[0], q[1])
	add_child(w.body())

func _sky() -> void:
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("noise_tex", preload("res://assets/textures/noise.png"))
	var sky := Sky.new(); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_64; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 3.2
	env.glow_enabled = true; env.glow_intensity = .55; env.glow_bloom = .04; env.glow_hdr_threshold = .85; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.fog_enabled = true; env.fog_sky_affect = .0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL; sun.directional_shadow_max_distance = _shadow_range
	sun.shadow_bias = .06; sun.shadow_normal_bias = 1.5; sun.shadow_blur = 1.2; sun.light_cull_mask = 1
	add_child(sun)

## The street side of a room: door leaf, spill light on the sidewalk, and a card for when the inside is out of range.
func _front(b: Dictionary, room: Dictionary) -> void:
	var xf := BuildingArt.room_frame(b)
	var pivot := Node3D.new(); pivot.transform = xf * Transform3D(Basis.IDENTITY, Vector3(b.plan.door - .6, 0, -.1)); add_child(pivot)
	var d := Shape.new()
	if b.plan.glass:
		for y: float in [.06, 1.1, 2.24]: d.box("i.metal", Vector3(.6, y, 0), Vector3(1.18, .1, .05), Shape.tint("b5b2a8"))
		for x: float in [.05, 1.15]: d.box("i.metal", Vector3(x, 1.15, 0), Vector3(.08, 2.28, .05), Shape.tint("b5b2a8"))
		d.quad("glass", Vector3(.05, .1, 0), Vector3(1.15, .1, 0), Vector3(1.15, 2.2, 0), Vector3(.05, 2.2, 0), Color.WHITE)
	else:
		d.box("i.wood", Vector3(.6, 1.15, 0), Vector3(1.18, 2.3, .05), Shape.tint(["5a3a2a", "3d5560", "6a5038", "4a3440"][b.id % 4])); d.box("i.metal", Vector3(1.06, 1.05, 0), Vector3(.05, .16, .12), Shape.tint("c8b070"))
	var leaf := d.node(3); pivot.add_child(leaf)
	var col := StaticBody3D.new(); col.collision_layer = 1; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.2, 2.3, .08); cs.shape = bx; cs.position = Vector3(.6, 1.15, 0); col.add_child(cs); pivot.add_child(col)
	room.door = pivot; room.block = cs; room.pos = xf * Vector3(b.plan.door, 0, 0); room.yaw = pivot.rotation.y
	var spill := OmniLight3D.new()
	spill.position = xf * Vector3(b.plan.door, 2.2, 1.7); spill.light_color = Color(b.neon).lerp(Color(1, .85, .6), .35); spill.omni_range = 8.0; spill.light_energy = 1.0; spill.light_cull_mask = 1; spill.light_specular = 1.2
	add_child(spill); room.spill = spill
	if b.plan.glass:
		var s := Shape.new(); s.xf = xf
		s.quad("i.goods", Vector3(.25, .5, -.35), Vector3(b.room - .25, .5, -.35), Vector3(b.room - .25, 2.75, -.35), Vector3(.25, 2.75, -.35), Shape.tint("8a7a60", .5, .25))
		room.card = s.node(1); add_child(room.card)

## Solid walls hide what stands behind them: both sides, the back, and everything above the shop.
func _occlude(b: Dictionary) -> void:
	var f := BuildingArt.frame(b); var top: float = maxf(4.0, b.floors * 3.3); var v := PackedVector3Array(); var idx := PackedInt32Array()
	var quad := func(a: Vector3, c: Vector3, d: Vector3, e: Vector3) -> void:
		var k := v.size(); v.append_array([a, c, d, e]); idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	var w: float = b.width - .3; var z: float = -b.depth + .3
	for x: float in [.3, w]: quad.call(Vector3(x, 0, -.3), Vector3(x, 0, z), Vector3(x, top - .3, z), Vector3(x, top - .3, -.3))
	quad.call(Vector3(.3, 3.6, z), Vector3(w, 3.6, z), Vector3(w, top - .3, z), Vector3(.3, top - .3, z))
	quad.call(Vector3(.3, 3.6, -.3), Vector3(w, 3.6, -.3), Vector3(w, top - .3, -.3), Vector3(.3, top - .3, -.3))
	quad.call(Vector3(.3, 3.6, -.3), Vector3(w, 3.6, -.3), Vector3(w, 3.6, z), Vector3(.3, 3.6, z))
	var o := ArrayOccluder3D.new(); o.set_arrays(v, idx); var n := OccluderInstance3D.new(); n.occluder = o; n.transform = f; add_child(n)

func _outdoors() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 87
	var halo := ShaderMaterial.new(); halo.shader = preload("res://shaders/halo.gdshader")
	var quad := QuadMesh.new(); quad.size = Vector2(3.4, 3.4); quad.material = halo
	var lamp_mesh := StreetArt.lamp().mesh(); var solids := Shape.new()
	for at in map.lamps:
		var p := map.off_path(at, .5); var toward := 1.0
		for a in CityMap.AVENUES: if absf(p.x - a.x) < a.w: toward = signf(a.x - p.x)
		var n := MeshInstance3D.new(); n.mesh = lamp_mesh; n.position = Vector3(p.x, 0, p.z); n.rotation.y = 0.0 if toward > 0 else PI; n.visibility_range_end = 170.0; add_child(n)
		solids.solid(Vector3(p.x, 1.5, p.z), Vector3(.24, 3, .24))
		var l := OmniLight3D.new(); l.position = Vector3(p.x + toward * 1.75, 6.9, p.z); l.light_color = Color(1.0, .60, .25); l.omni_range = 16.5; l.omni_attenuation = .75; l.light_cull_mask = 1; l.light_specular = 1.4
		l.distance_fade_enabled = true; l.distance_fade_begin = 75.0; l.distance_fade_length = 25.0; add_child(l); lamps.append(l)
		var h := MeshInstance3D.new(); h.mesh = quad; h.position = l.position + Vector3(0, .4, 0); h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(h); halos.append(h)
	for b in map.buildings:  # bare bulbs over back doors
		if b.id % 2 == 0 or b.ave == 0 and b.face > 0: continue
		var p := BuildingArt.frame(b) * Vector3(b.width * .5, 3.1, -b.depth - .35)
		var bulb := OmniLight3D.new(); bulb.position = p; bulb.light_color = Color(1.0, .78, .48) if b.id % 3 else Color(.65, .9, 1.0); bulb.omni_range = 11.0; bulb.light_cull_mask = 1; bulb.set_meta("bulb", true)
		add_child(bulb); lamps.append(bulb)
		var h := MeshInstance3D.new(); h.mesh = quad; h.position = p; h.scale = Vector3.ONE * .4; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(h); halos.append(h)
	# Palms: a few shapes instanced many times.
	var kinds := []
	for k in 5: kinds.append(StreetArt.palm(r))
	var spots: Array = [[], [], [], [], []]
	var z := -18.0
	while z < 352.0:
		var cross := false
		for s in CityMap.STREETS: if absf(z - s.z) < 9.0: cross = true
		if not cross: spots[r.randi() % 5].append(Vector3(86.1, 0, z + r.randf_range(-1, 1)))
		if r.randf() < .8: spots[r.randi() % 5].append(Vector3(r.randf_range(91, 93), 0, z + 5 + r.randf_range(-3, 3)))
		if r.randf() < .8: spots[r.randi() % 5].append(Vector3(r.randf_range(99, 104.5), 0, z + r.randf_range(-3, 3)))
		z += 11.5
	for a in 2:
		for s in 3:
			for e: float in [-1.0, 1.0]:
				for q: float in [32.5, 82.0]: if r.randf() < .75: spots[r.randi() % 5].append(Vector3(CityMap.AVENUES[a].x + e * (CityMap.AVENUES[a].w * .5 + .75), 0, s * 110.0 + q))
	for k in 5:
		var trunk: ArrayMesh = kinds[k].trunk.mesh(); var leaves: ArrayMesh = kinds[k].leaves.mesh()
		for at: Vector3 in spots[k]:
			var p := map.off_path(at)
			var yaw := r.randf() * TAU; var sc := r.randf_range(.85, 1.15)
			for m: ArrayMesh in [trunk, leaves]:
				var n := MeshInstance3D.new(); n.mesh = m; n.position = p; n.rotation.y = yaw; n.scale = Vector3.ONE * sc; add_child(n)
			solids.solid(p + Vector3(0, 1.5, 0), Vector3(.35, 3, .35))
	var place := func(s: Shape, p: Vector3, yaw := 0.0, far := 90.0) -> void:
		var n := MeshInstance3D.new(); n.mesh = s.get_meta("mesh") if s.has_meta("mesh") else s.mesh(); s.set_meta("mesh", n.mesh)
		n.position = p; n.rotation.y = yaw; n.visibility_range_end = far; add_child(n)
		for q: Array in s.solids: solids.solids.append([Transform3D(Basis(Vector3.UP, yaw), p) * (q[0] as Transform3D), q[1]])
	var phone := StreetArt.payphone(); var bench := StreetArt.bench(); var dump := StreetArt.dumpster(); var news := StreetArt.small("news"); var trash := StreetArt.small("trash"); var hyd := StreetArt.small("hydrant"); var pole := StreetArt.small("pole"); var umb := StreetArt.small("umbrella"); var tower := StreetArt.small("tower"); var sig := StreetArt.small("signal")
	for p: Dictionary in map.payphones: if p.b < 0: place.call(phone, p.pos, PI * .5 if _side(p.pos) < 0 else -PI * .5)
	for p: Dictionary in map.benches: place.call(bench, p.pos, -PI * .5)
	for p in map.dumpsters: place.call(dump, p, PI * .5 if p.x < CityMap.alley_x(0 if p.x < -40 else 1) else -PI * .5)
	for q: Array in map.props: place.call({"trash": trash, "news": news, "hydrant": hyd}[q[0]], q[1], q[2])
	var wires := Shape.new()
	for a in 2:
		var prev := Vector3.INF
		for k in 13:
			var p := Vector3(CityMap.alley_x(a) + 4.3, 0, 8.0 + k * 27.0)
			var bad := false
			for s in CityMap.STREETS: if absf(p.z - s.z) < 7.0: bad = true
			if bad: p.z += 13.0
			place.call(pole, p, PI * .5, 140.0)
			if prev != Vector3.INF:
				for e: float in [-1.0, 0.0, 1.0]:
					var pts := []
					for q in 7: var t := q / 6.0; pts.append(prev.lerp(p, t) + Vector3(e, 9.1 - 4.0 * t * (1.0 - t) * .9, 0))
					wires.tube("label", pts, .014, Shape.tint("101010"), 3)
			prev = p
	add_child(wires.node())
	for i in range(0, 40, 3): place.call(umb, map.off_path(map.beach_spots[i] + Vector3(1.4, StreetArt.ground(map.beach_spots[i]), 0), .7), r.randf() * TAU)
	for i in 3: place.call(tower, Vector3(133, StreetArt.ground(Vector3(131, 0, 0)), 55 + i * 118.0), PI * .5, 200.0)
	for a in 3:
		for s in 4:
			for e: float in [-1.0, 1.0]:
				var av: Dictionary = CityMap.AVENUES[a]
				var p := Vector3(av.x + e * (av.w * .5 + .5), 0, CityMap.STREETS[s].z - e * (CityMap.STREET_W * .5 + .5))
				p = map.off_path(p, .5); var yaw := 0.0 if e < 0 else PI
				place.call(sig, p, yaw, 200.0)
				var bulbs := []
				for k in 3:
					var m := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = .1; sp.height = .1; sp.radial_segments = 8; sp.rings = 4; m.mesh = sp
					var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					m.position = p + Vector3(4.4, 5.4 - k * .3, .16).rotated(Vector3.UP, yaw); add_child(m); bulbs.append(mat)
				signals.append([a * 4 + s, 0, bulbs])
	# Low sea wall, ocean, and a skyline of haze behind it all.
	var wall := Shape.new(); var q := CityMap.NORTH
	while q < CityMap.SOUTH:
		var gap := false
		for i in 12: if absf(q + 5.0 - i * 30.0) < 6.0: gap = true
		if not gap: wall.box("concrete", Vector3(106, .27, q + 5.0), Vector3(.5, .7, 10.0), Shape.tint("c9bfa8"), "xXYzZ", true, .75)
		q += 10.0
	add_child(wall.node())
	solids.solids.append_array(wall.solids); add_child(solids.body())
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(420, 900); pm.subdivide_width = 90; pm.subdivide_depth = 60
	var wm := ShaderMaterial.new(); wm.shader = preload("res://shaders/water.gdshader"); wm.set_shader_parameter("noise_tex", preload("res://assets/textures/noise.png")); pm.material = wm
	sea.mesh = pm; sea.position = Vector3(158 + 208, -1.12, 165); sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(sea)
	var back := Shape.new()
	for e: float in [-1.0, 1.0]:  # blocks beyond the map edges
		for i in 26:
			var h := r.randf_range(7, 26); var x := -190.0 + i * 11.0; var w := r.randf_range(8, 11)
			if [CityMap.AVENUES[0].x, CityMap.AVENUES[1].x, CityMap.AVENUES[2].x].any(func(v: float) -> bool: return absf(v - x) < 11.0): continue
			_block(back, Vector3(x, 0, 165 + e * 214), Vector3(w, h, 14), r, "z" if e > 0 else "Z")
	for i in 44: _block(back, Vector3(-214 - r.randf_range(0, 14), 0, -70 + i * 11.0), Vector3(12, r.randf_range(6, 24), 9.5), r, "X")
	add_child(back.node())

func _side(p: Vector3) -> float:
	var best := 1e9; var s := 1.0
	for a in CityMap.AVENUES: if absf(p.x - a.x) < best: best = absf(p.x - a.x); s = signf(p.x - a.x)
	return -s

func _block(s: Shape, at: Vector3, size: Vector3, r: RandomNumberGenerator, face: String) -> void:
	s.box("plaster", at + Vector3(0, size.y * .5, 0), size, Shape.tint(["c8b8a0", "a8b0ac", "c0a090", "b0a8b8"][r.randi() % 4], .8), "xXYzZ")
	var n := Vector3(0, 0, 1) if face == "Z" else Vector3(0, 0, -1) if face == "z" else Vector3(1, 0, 0)
	var t := Vector3.UP.cross(n); var w := size.x if n.z != 0 else size.z; var o := at + n * ((size.z if n.z != 0 else size.x) * .5 + .02)
	for f in int(size.y / 3.1) - 1:
		for k in int(w / 2.6):
			var p := o + t * (-w * .5 + 1.4 + k * 2.6) + Vector3(0, 1.6 + f * 3.1, 0)
			s.quad("window", p - t * .6, p + t * .6, p + t * .6 + Vector3(0, 1.4, 0), p - t * .6 + Vector3(0, 1.4, 0), Shape.tint("a8a098"), [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], null, Vector2(r.randf(), 0))

func _rain() -> void:
	rain = GPUParticles3D.new()
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(13, .5, 13); m.direction = Vector3(.1, -1, 0); m.spread = 1.5; m.initial_velocity_min = 13; m.initial_velocity_max = 16; m.gravity = Vector3(0, -4, 0)
	rain.process_material = m; rain.amount = 1500; rain.lifetime = .75; rain.local_coords = false; rain.visibility_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 18, 32))
	var q := QuadMesh.new(); q.size = Vector2(.012, .5); var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.albedo_color = Color(.7, .75, .85, .22); sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; sm.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = sm
	rain.draw_pass_1 = q; rain.emitting = false; rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func set_shadow_range(m: float) -> void:
	_shadow_range = m; sun.shadow_enabled = m > 1.0; sun.directional_shadow_max_distance = maxf(m, 10.0)

## Called every frame with the camera's position and the people near doors.
func update(dt: float, eye: Vector3, walkers: Array) -> void:
	_t += dt; _eye = eye
	_light(dt)
	var h := sim.clock.hour()
	for room in rooms:
		var b := map.buildings[room.id]
		var c := Vector3(clampf(eye.x, b.rect.position.x, b.rect.end.x), eye.y, clampf(eye.z, b.rect.position.y, b.rect.end.y))
		var d := eye.distance_to(c)
		var near: bool = d < 46.0
		var open := sim.is_open(b)
		if near != room.near or room.get("fresh", true):
			room.fresh = false; room.near = near; room.node.visible = near
			if room.has("card"): room.card.visible = not near
		room.spill.visible = d < 60.0 and (open or b.kind == "apts") and sim.clock.daylight() < .6
		room.spill.light_energy = 1.25 * (1.0 - sim.clock.daylight())
		if near: _room_lights(room, b, open, h, d)
		var want := 0.0
		if d < 40.0:
			for p: Vector3 in walkers:
				if p.distance_squared_to(room.pos) < 2.6: want = 1.0; break
		room.swing = move_toward(room.swing, want, dt * 2.6)
		room.door.rotation.y = room.yaw - room.swing * 1.75
		room.block.disabled = room.swing > .25 or (open and want > 0.0)
	for g: Array in signals:
		var s := sim.traffic.green(g[0], g[1])
		for k in 3: g[2][k].albedo_color = [Color(1, .12, .06), Color(1, .68, .1), Color(.15, 1, .5)][k] * (1.0 if k == s else .10)

func _room_lights(room: Dictionary, b: Dictionary, open: bool, h: float, d: float) -> void:
	if room.fan: room.fan.rotation.y += get_process_delta_time() * (4.4 if open else 0.0)
	if room.lit != open: room.lit = open; room.mesh.set_instance_shader_parameter("power", 1.0 if open or b.kind == "apts" else .05)
	for i in room.lights.size():
		var l: OmniLight3D = room.lights[i]
		var on := open
		var k: String = l.get_meta("k")
		if k == "unit":
			var n: int = i - 3
			on = h > 6.5 and h < 8.5 or h > 17.5 and h < 23.4 + (n % 3) * .7 or h < (n % 3) * .7
			if b.id == sim.player.home and n == sim.player.unit: on = room.get("home_light", true)
		elif k == "cooler" or k == "vending": on = true
		l.visible = on and d < 30.0
		var e: float = l.get_meta("e")
		if k == "fluoro" and i == room.id % 4 and room.id % 3 == 0: e *= .35 if fmod(_t * 1.7 + sin(_t * 9.0), 5.3) < .22 else 1.0
		if k == "disco": l.light_color = Color.from_hsv(fmod(_t * .23, 1.0), .75, 1.0); e *= .6 + .7 * absf(sin(_t * 6.2))
		l.light_energy = e

func _light(dt: float) -> void:
	var cl := sim.clock; var w := sim.weather
	var sv := cl.sun(); var elev := sv.x; var az := sv.y
	var day := cl.daylight()
	var dir := Vector3(sin(az) * cos(elev), sin(elev), -cos(az) * cos(elev))
	var dusk := exp(-pow((rad_to_deg(elev) - 1.0) / 7.0, 2)) * (1.0 - .7 * w.cloud)
	var moon := Vector3(-.45, .62, .35).normalized()
	if w.state == Weather.STORM and randf() < dt * .10: flash = 1.0
	flash = maxf(0.0, flash - dt * 3.2)
	sky_mat.set_shader_parameter("sun_dir", dir); sky_mat.set_shader_parameter("moon_dir", moon); sky_mat.set_shader_parameter("day", day); sky_mat.set_shader_parameter("dusk", dusk); sky_mat.set_shader_parameter("cloud", w.cloud); sky_mat.set_shader_parameter("flash", flash)
	var use_sun := elev > .01
	var l := dir if use_sun else moon
	sun.look_at_from_position(l * 50.0, Vector3.ZERO, Vector3.UP if absf(l.y) < .99 else Vector3.RIGHT)
	var warm := smoothstep(0.0, .45, elev)
	sun.light_color = Color(1.0, lerpf(.50, .95, warm), lerpf(.22, .84, warm)) if use_sun else Color(.45, .55, .85)
	sun.light_energy = (1.45 * smoothstep(0.0, .12, elev) if use_sun else .055) * (1.0 - .82 * w.cloud) + flash * 1.6
	var night := Color(.30, .29, .42); var noon := Color(.52, .62, .74); var rose := Color(.46, .34, .40)
	var amb := night.lerp(noon, day).lerp(rose, dusk * .7)
	env.ambient_light_color = amb; env.ambient_light_energy = lerpf(1.32, .95, day) * (1.0 - .25 * w.cloud * day) + flash * .5
	var haze := Color(.048, .036, .052).lerp(Color(.56, .66, .72), day).lerp(Color(.60, .34, .30), dusk * .75)
	env.fog_light_color = haze; env.fog_density = .0022 + .010 * w.rain + .0012 * w.cloud + (1.0 - day) * .0022
	env.fog_light_energy = 1.0
	var h := cl.hour()
	var share := .52 * smoothstep(17.2, 20.0, h) * (1.0 - .75 * smoothstep(22.2, 24.0, h)) + .10 * (1.0 if h < 5.0 else 0.0) + .2 * exp(-pow((h - 6.6) / .7, 2))
	RenderingServer.global_shader_parameter_set("lit_share", share); RenderingServer.global_shader_parameter_set("day", day); RenderingServer.global_shader_parameter_set("wetness", w.wetness); RenderingServer.global_shader_parameter_set("sky_tint", haze.lerp(Color(.3, .5, .8), .4 * day))
	(Mats.get_mat("leaf") as ShaderMaterial).set_shader_parameter("wind", w.wind)
	var on := day < .34
	for i in lamps.size():
		var near := lamps[i].position.distance_squared_to(_eye) < 10000.0
		lamps[i].visible = on and near; lamps[i].light_energy = (3.4 if lamps[i].has_meta("bulb") else 8.0) * (1.0 if i % 17 != 5 else (.2 if fmod(_t * .9 + i, 4.0) < .5 else 1.0)); halos[i].visible = on
	rain.emitting = w.rain > .04; rain.amount_ratio = clampf(w.rain * 1.4, .05, 1.0); rain.position = _eye + Vector3(0, 7, 0)
	rain.visible = map.building_at(_eye) < 0
