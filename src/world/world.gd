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
var rooms: Array[Dictionary] = []    ## per building: {id, far, front, inside, doors, lights...}; most of it only exists near the player
var ajar := {}      ## Locks.key -> how far somebody is holding it, whoever walks up to it
var doors: Array[Dictionary] = []    ## every door leaf standing right now
var lamps: Array[OmniLight3D] = []
var _posts_on := true
var _post_mesh: ArrayMesh; var _post_mats: Array[Material] = []
var halos: Array[MeshInstance3D] = []
var signals: Array = []
var rain: GPUParticles3D
var flash := 0.0
var beam := 0
var eager := false      ## finish everything in reach at once: loading screens and cuts
var warden := func(_d: Dictionary, _p: Vector3) -> bool: return true  ## may whoever stands at p open this door?
const GAIN := 2.1
const FRONT_IN := 150.0
const FRONT_OUT := 185.0
const ROOM_IN := 58.0
const ROOM_OUT := 84.0
const SEEN := 46.0
var _t := 0.0
var _n := 0
var _eye := Vector3.ZERO
var _shadow_range := 60.0
var _jobs: Array = []    ## {task, room, kind, out}
var _families := {}      ## Vector2i(building, unit) -> residents
var _cloth: Array = []

## The parts of the city that are the same in every life. Built once: a second "New life" does not pour the concrete again.
static var _city := {}

func build(sim_: CitySim) -> void:
	sim = sim_; map = sim.map
	_sky()
	progress.emit(.05, "Pouring concrete")
	await get_tree().process_frame
	if _city.is_empty():
		var marks := StreetArt.markings(); var squares := StreetArt.squares(); var got := []; got.resize(squares.size()); _city.flat = StreetArt.distance().keep(); _city.put = []; _city.plain = []
		_group = WorkerThreadPool.add_group_task(func(i: int) -> void: got[i] = StreetArt.ground_square(squares[i]).bake(), squares.size())
		while not WorkerThreadPool.is_group_task_completed(_group): await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(_group); _group = -1
		for i in squares.size():
			var q := squares[i]; var key := Vector2i(roundi((q.position.x - StreetArt.X0) / StreetArt.SQ), roundi((q.position.y - StreetArt.Z0) / StreetArt.SQ))
			if not got[i].parts.is_empty(): _city.put.append([got[i].keep(), q.get_center(), 340.0, true])
			if marks.has(key): _city.put.append([marks[key].keep(), q.get_center(), 150.0, false])
		for s: Shape in StreetArt.sand() + StreetArt.shores() + StreetArt.highway(): _city.plain.append(s.keep())
		_city.ends = []; for e: Array in Ends.all(): _city.ends.append([e[0].keep(), e[1]])
	var flat: MeshInstance3D = _city.flat.node(); flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(flat)
	for q: Array in _city.put: var n := _put(q[0], q[1], q[2]); if not q[3]: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for s: Shape in _city.plain:
		add_child(s.node()); if not s.solids.is_empty(): add_child(s.body())
	for e: Array in _city.ends:
		var n: MeshInstance3D = e[0].node(); n.visibility_range_end = e[1]; add_child(n)
		if not e[0].solids.is_empty(): add_child(e[0].body())
	_ground_body()
	progress.emit(.2, "Raising the city")
	await get_tree().process_frame
	var all := map.buildings
	if not _city.has("fars"):
		var made_ := []; made_.resize(all.size())
		_group = WorkerThreadPool.add_group_task(func(i: int) -> void: made_[i] = BuildingArt.far(all[i]).bake() if not all[i].has("tower") and not all[i].has("on") else null, made_.size())
		while not WorkerThreadPool.is_group_task_completed(_group): await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(_group); _group = -1
		for s: Shape in made_: if s: s.keep()
		_city.fars = made_
	var fars: Array = _city.fars
	for f in DirAccess.get_files_at("res://assets/people"): if f.ends_with(".mesh.bin"): Human.mesh_for(f.trim_suffix(".mesh.bin"))
	var cars := CarArt.all(); var made := []; made.resize(cars.size())
	if not cars.is_empty():
		_group = WorkerThreadPool.add_group_task(func(i: int) -> void: made[i] = CarArt._make(cars[i][0], cars[i][1]), cars.size())
		while not WorkerThreadPool.is_group_task_completed(_group): await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(_group); _group = -1
		for i in cars.size(): CarArt._raw["%s%d" % cars[i]] = made[i]
	for b in map.buildings:
		var n: MeshInstance3D = fars[b.id].node() if fars[b.id] else MeshInstance3D.new(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
		rooms.append({"id": b.id, "b": b, "far": n, "front": null, "inside": null, "busy": "", "near": false, "lights": [], "parts": [], "doors": [], "fresh": true}); if not b.has("tower") and not b.has("on") and not b.has("uppers"): _occlude(b)
	for c: String in ["b8a88c", "a87860", "7a8a80", "c8c0a8", "8a6a78"]: var m := StandardMaterial3D.new(); m.albedo_texture = preload("res://assets/textures/fabric.png"); m.albedo_color = Color(c); m.uv1_scale = Vector3(1.5, 1.5, 1); m.roughness = 1.0; m.cull_mode = BaseMaterial3D.CULL_DISABLED; _cloth.append(m)
	await _beyond()
	tenants()
	progress.emit(.35, "Planting palms")
	await get_tree().process_frame
	_outdoors()
	_rain()
	await get_tree().process_frame
	await settle(sim.player.pos, func(k: float) -> void: progress.emit(lerpf(.45, .97, k), "Turning on the neon"))

func tenants() -> void:
	_families = {}
	for n in sim.people: if n.unit >= 0: _families.get_or_add(Vector2i(n.home, n.unit), []).append(n)

func _put(s: Shape, _c: Vector2, far: float) -> MeshInstance3D:
	var n := s.node(); n.visibility_range_end = far; add_child(n); return n

func _ground_body() -> void:
	var s := Shape.new()
	s.solid(Vector3(-470, -1.0 - StreetArt.CURB * .5, 165), Vector3(1700, 2.0, 1400))
	add_child(s.body(8))  # only loose things (bodies, casings) use this; walkers use StreetArt.ground()
	var w := Shape.new()
	for q: Array in [[Vector3(CityMap.WEST - 1, 3, 160), Vector3(1, 8, 790)], [Vector3(164.5, 2, 176), Vector3(1, 8, 600)], [Vector3(127, 3, BEACH_N - .5), Vector3(76, 8, 1)], [Vector3(127, 3, BEACH_S + .5), Vector3(76, 8, 1)],
		[Vector3(-905, 3, CityMap.NORTH - 1), Vector3(534, 8, 1)], [Vector3(-905, 3, CityMap.SOUTH + 1), Vector3(534, 8, 1)]]: w.solid(q[0], q[1])
	add_child(w.body())

const BEACH_N := CityMap.BEACH_N
const BEACH_S := CityMap.BEACH_S

## --- streaming: a building's front and rooms are made on worker threads as somebody comes near, and dropped behind them ---
func settle(at: Vector3, tell := Callable()) -> void:
	eager = true; _eye = at; var start := 0
	for guard in 1200:
		for room in rooms: _want(room, at)
		if start == 0: start = maxi(1, _jobs.size())
		_collect(6)
		if tell.is_valid(): tell.call(1.0 - float(_jobs.size()) / start)
		if _jobs.is_empty():
			var left := false
			for room in rooms: _want(room, at); left = left or room.busy != ""
			if not left: break
		await get_tree().process_frame
	eager = false

func _gap(b: Dictionary, at: Vector3) -> float:
	var r: Rect2 = b.rect; return Vector2(maxf(0.0, maxf(r.position.x - at.x, at.x - r.end.x)), maxf(0.0, maxf(r.position.y - at.z, at.z - r.end.y))).length()

## The same, for what is worth furnishing: an upper floor only matters to somebody on it, on the stairs, or right underneath.
func _reach(b: Dictionary, at: Vector3) -> float:
	var d := _gap(b, at); if not b.has("on"): return d
	var y: float = sim.player.pos.y if at.distance_squared_to(sim.player.pos) < 36.0 else at.y; return d * 3.0 + (0.0 if absf(y - b.base) < 3.7 else 30.0)

func _want(room: Dictionary, at: Vector3) -> void:
	var b: Dictionary = room.b; var d := _gap(b, at); room.d = d
	if room.busy != "": return
	if room.front == null:
		if d < (90.0 if b.has("beyond") else FRONT_IN): _job(room, "front")
	elif d > FRONT_OUT: _drop(room, "front")
	if room.front == null: return
	if b.has("beyond"): return
	if room.inside == null:
		if _reach(b, at) < ROOM_IN: _job(room, "inside")
	elif _reach(b, at) > ROOM_OUT: _drop(room, "inside")

## Nearest first, and nearest to where he is about to be: at forty miles an hour that is not the same place.
var _was := Vector3.INF
func _queue(eye: Vector3) -> void:
	var go := Vector3.ZERO if _was == Vector3.INF or _was.distance_to(eye) > 20.0 else (eye - _was) * 12.0; _was = eye  # two seconds on
	var ahead := eye + go.limit_length(45.0); var free := maxi(2, OS.get_processor_count() - 2) - _jobs.size(); var wait_ := []
	for room in rooms:
		var b: Dictionary = room.b; var d := _gap(b, eye); room.d = d; if room.busy != "": continue
		if room.front == null:
			if d < (90.0 if b.has("beyond") else FRONT_IN): wait_.append([minf(d, _gap(b, ahead)) - 40.0, room, "front"])
		elif d > FRONT_OUT: _drop(room, "front")
		elif b.has("beyond"): pass
		elif room.inside == null:
			var k := _reach(b, eye); if k < ROOM_IN: wait_.append([minf(k, _reach(b, ahead)), room, "inside"])
		elif _reach(b, eye) > ROOM_OUT: _drop(room, "inside")
	if free <= 0 or wait_.is_empty(): return
	wait_.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for i in mini(free, wait_.size()): _job(wait_[i][1], wait_[i][2])

func _job(room: Dictionary, kind: String) -> void:
	if not eager and _jobs.size() >= maxi(2, OS.get_processor_count() - 2): return
	var b: Dictionary = room.b; var j := {"room": room, "kind": kind, "out": null}; room.busy = kind
	j.task = WorkerThreadPool.add_task(func() -> void:
		if kind == "front":
			if b.has("tower"): var box := Shape.new(); box.xf = BuildingArt.frame(b); HomeArt.landing(b, box); j.out = {"front": box}; return
			if b.has("on"): j.out = {"cards": HomeArt.cards(b).bake()}; return
			var f := BuildingArt.facade(b).bake(); var o := {"front": f}
			if b.style != "" and b.style != "tower": o.cards = HomeArt.cards(b).bake(); var c := Shape.new(); HomeArt.court(b, c); if not c.parts.is_empty(): o.court = c.bake()
			j.out = o
		else:
			var r := BuildingArt.rooms(b); for q: Dictionary in r: q.shape.bake()
			j.out = r)
	_jobs.append(j)

## Something big has been carried out of there.
func taken(b: int, i: int) -> void:
	HomeArt.gone["%d:%d" % [b, i]] = true
	for r: Dictionary in rooms: if r.id == b and r.inside != null and r.busy == "": _job(r, "again")

func _collect(most: int) -> void:
	var done := 0
	for j: Dictionary in _jobs.duplicate():
		if done >= most: return
		if not WorkerThreadPool.is_task_completed(j.task): continue
		WorkerThreadPool.wait_for_task_completion(j.task); _jobs.erase(j); j.room.busy = ""; done += 1
		if j.kind == "front": _front(j.room.b, j.room, j.out)
		elif j.kind == "again":
			if j.room.inside:
				var was := {}; for d: Dictionary in doors: if d.b == j.room.id and d.part == "inside": was[d.unit] = [d.swing, d.want]
				var seen: bool = j.room.inside.visible; j.room.inside.visible = false; _drop(j.room, "inside"); _inside(j.room.b, j.room, j.out); j.room.inside.visible = seen
				for d: Dictionary in doors: if d.b == j.room.id and d.part == "inside" and was.has(d.unit): d.swing = was[d.unit][0]; d.want = was[d.unit][1]
		else: _inside(j.room.b, j.room, j.out)
		j.room.fresh = true

var _group := -1
func _exit_tree() -> void:
	if _group >= 0: WorkerThreadPool.wait_for_group_task_completion(_group); _group = -1
	for j: Dictionary in _jobs: WorkerThreadPool.wait_for_task_completion(j.task)
	_jobs = []

func _drop(room: Dictionary, kind: String) -> void:
	if kind == "front" and room.inside: _drop(room, "inside")
	var n: Node3D = room[kind]; room[kind] = null; n.queue_free()
	if kind == "inside": room.lights = []; room.parts = []; room.erase("fan"); room.erase("drapes")
	else: room.far.visible = true; room.erase("card"); room.erase("spill")
	doors = doors.filter(func(d: Dictionary) -> bool: return d.b != room.id or d.part != kind); room.fresh = true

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

## The outside: walls, street doors, light spilling on the sidewalk, and cards for when the inside is out of range.
func _front(b: Dictionary, room: Dictionary, o: Dictionary) -> void:
	var h := Node3D.new(); add_child(h); room.front = h; room.far.visible = false
	if b.has("tower"): h.add_child(o.front.body()); h.add_child(o.front.body(8)); return
	if o.has("front"): h.add_child(o.front.node()); h.add_child(o.front.body())
	if o.has("court"): h.add_child(o.court.node()); h.add_child(o.court.body())
	var xf := BuildingArt.room_frame(b); var open: bool = not b.plan.get("open", []).is_empty() or b.plan.get("front", 0.0) > 0.0
	for k in b.doors.size() if not b.has("on") else 0:
		var d: Dictionary = b.doors[k]; if open and d.unit < 0 and b.plan.has("gate"): continue  # a gateway has no leaf
		_door(b, "front", h, xf * Transform3D(Basis.IDENTITY, Vector3(d.u - .55, 0, -.1)), 1.1, d.unit, "glass" if b.plan.glass else "wood", 1.0)
	if open: for u: Dictionary in b.plan.get("units", []): _unit_door(b, u, "front", h)
	if not b.has("on") and (b.kind != "apts" or b.style in ["walkup", "court", "rooming", "tower", "motel"]):
		var spill := OmniLight3D.new()
		spill.position = xf * Vector3(b.plan.door, 2.2, 1.7); spill.light_color = Color(b.neon).lerp(Color(1, .85, .6), .35); spill.omni_range = 8.0; spill.light_energy = 1.0; spill.light_cull_mask = 1; spill.light_specular = 1.2
		h.add_child(spill); room.spill = spill
	if b.plan.glass:
		var s := Shape.new(); s.xf = xf
		s.quad("i.goods", Vector3(.25, .5, -.35), Vector3(b.room - .25, .5, -.35), Vector3(b.room - .25, 2.75, -.35), Vector3(.25, 2.75, -.35), Shape.tint("8a7a60", .5, .25))
		room.card = s.node(1); h.add_child(room.card)
	elif o.has("cards"): room.card = o.cards.node(1); h.add_child(room.card)

func _unit_door(b: Dictionary, u: Dictionary, part: String, into: Node3D) -> void:
	for d: Dictionary in b.doors: if d.unit == u.id: return  # straight onto the street
	var dir := Vector2(1, 0)
	for w: Dictionary in b.plan.walls: if w.get("door", "") == "unit%d" % u.id: dir = (w.b - w.a).normalized().abs()
	var inward: float = signf((Vector2((u.u0 + u.u1) * .5, (u.v0 + u.v1) * .5) - u.door).dot(Vector2(-dir.y, dir.x))); var turn := Basis(Vector3.UP, 0.0 if dir.x > .5 else PI * .5); var at := Vector3(u.door.x, 0, -u.door.y)
	_door(b, part, into, BuildingArt.room_frame(b) * Transform3D(turn, at) * Transform3D(Basis.IDENTITY, Vector3(-.49, 0, 0)), .98, u.id, "flat", inward if dir.x > .5 else inward)

func _door(b: Dictionary, part: String, into: Node3D, xf: Transform3D, w: float, unit: int, kind: String, inward: float) -> void:
	var pivot := Node3D.new(); pivot.transform = xf; into.add_child(pivot); var d := Shape.new(); var h := 2.3 if kind != "flat" else 2.14
	if kind == "glass":
		for y: float in [.06, 1.1, 2.24]: d.box("i.metal", Vector3(w * .5, y, 0), Vector3(w - .02, .1, .05), Shape.tint("b5b2a8"))
		for x: float in [.05, w - .05]: d.box("i.metal", Vector3(x, 1.15, 0), Vector3(.08, 2.28, .05), Shape.tint("b5b2a8"))
		d.quad("glass", Vector3(.05, .1, 0), Vector3(w - .05, .1, 0), Vector3(w - .05, 2.2, 0), Vector3(.05, 2.2, 0), Color.WHITE)
	else:
		var k: int = b.id * 3 + unit + 1; var col := Shape.tint(["5a3a2a", "3d5560", "6a5038", "4a3440", "8a4a3a", "3f5a48", "d8ccb0", "7a6a58"][k % 8]); var dark := BuildingArt._k(col, .7)
		d.box("i.wood", Vector3(w * .5, h * .5, 0), Vector3(w - .02, h, .05), col)
		match k % 4:  # panelled, flush with a peephole, louvred, glazed at the top
			0: for e: float in [-1.0, 1.0]: for q: Array in [[.55, .7], [1.5, .9]]: d.box("i.wood", Vector3(w * .5 + e * w * .21, q[0], 0), Vector3(w * .3, q[1], .062), dark, "zZ")
			1: d.rod("i.metal", Vector3(w * .5, 1.5, -.035), Vector3(w * .5, 1.5, .035), .014, .014, 6, Shape.tint("c8b070"))
			2: for q in 14: d.box("i.wood", Vector3(w * .5, .4 + q * .115, 0), Vector3(w * .74, .03, .075), dark, "yYzZ")
			3: for q in 3: d.box("i.label", Vector3(w * .5, 1.35 + q * .27, 0), Vector3(w * .5, .18, .056), Shape.tint("b8c4b8", .6, .1), "zZ")
		for e: float in [-1.0, 1.0]: d.rod("i.metal", Vector3(w - .1, 1.02, e * .03), Vector3(w - .1, 1.02, e * .085), .03, .034, 8, Shape.tint("c8b070"))
		if unit >= 0 and b.plan.units.size() > 1: d.box("i.metal", Vector3(w * .5, 1.70, 0), Vector3(.30, .17, .086), Shape.tint("1c1a18")); for e: float in [-1.0, 1.0]: var old := d.xf; d.xf = Transform3D(Basis(Vector3.UP, 0.0 if e > 0 else PI), Vector3(w * .5, 1.66, 0)); StrokeFont.draw(d, "i.label", "%d" % CityMap.number(b, unit), Vector3(0, 0, .046), .1 if not b.has("nth") else .085, .009 if not b.has("nth") else .0065, Shape.tint("d8c078")); d.xf = old
	pivot.add_child(d.node(3))
	var col := StaticBody3D.new(); col.collision_layer = 1; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(w, h, .08); cs.shape = bx; cs.position = Vector3(w * .5, h * .5, 0); col.add_child(cs); pivot.add_child(col)
	if not b.has("beyond"): doors.append({"b": b.id, "unit": unit, "part": part, "kind": kind, "node": pivot, "block": cs, "pos": xf * Vector3(w * .5, 0, 0), "yaw": pivot.rotation.y, "way": inward, "swing": 0.0, "want": 0.0, "street": part == "front" and kind != "flat"})

func _inside(b: Dictionary, room: Dictionary, parts: Array) -> void:
	var h := Node3D.new(); add_child(h); room.inside = h; h.visible = false; room.near = false; room.fan = null
	if b.kind in ["diner", "cafe", "bar", "barber", "thrift", "pawn", "hotel", "books"]:
		var fan := MeshInstance3D.new(); fan.mesh = BuildingArt.fan(); fan.layers = 2; fan.position = BuildingArt.room_frame(b) * Vector3(b.room * .5, BuildingArt.H - .1, -6.3); h.add_child(fan); room.fan = fan
	for q: Dictionary in parts:
		var m: MeshInstance3D = q.shape.node(2); h.add_child(m); if not q.shape.solids.is_empty(): h.add_child(q.shape.body())
		room.parts.append({"mesh": m, "unit": q.unit, "lit": null})
		for l: Dictionary in q.lights:
			var o := OmniLight3D.new()
			o.position = l.p if l.get("world", false) else BuildingArt.room_frame(b) * (l.p as Vector3)
			o.light_color = l.c; o.light_energy = l.e * GAIN; o.omni_range = l.r; o.omni_attenuation = 1.1; o.light_specular = .35; o.visible = false
			o.light_cull_mask = 2; h.add_child(o); room.lights.append({"o": o, "e": l.e * GAIN, "k": l.k, "unit": q.unit, "room": l.get("room", "")})
	if b.plan.get("open", []).is_empty() and b.plan.get("front", 0.0) == 0.0: for u: Dictionary in b.plan.get("units", []): _unit_door(b, u, "inside", h)
	room.drapes = []
	for o: Dictionary in b.plan.get("windows", []):  # curtains, drawn or not as that household likes
		if o.bath: continue
		var c := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(o.half * 2.0 + .24, o.y1 - o.y0 + .16); q.material = _cloth[(b.id + o.unit * 3) % 5]; c.mesh = q; c.layers = 3; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.transform = BuildingArt.room_frame(b) * Transform3D(Basis(Vector3.UP, atan2(o.n.x, -o.n.y)), Vector3(o.m.x, (o.y0 + o.y1) * .5, -o.m.y) - Vector3(o.n.x, 0, -o.n.y) * .235); h.add_child(c); room.drapes.append([c, o])

## Solid walls hide what stands behind them: both sides, the back, and everything above the shop.
func _occlude(b: Dictionary) -> void:
	var home: bool = b.style != "" and b.style != "tower"; if home and b.floors < 2 or b.kind == "church": return
	var f := BuildingArt.frame(b); var top: float = maxf(4.0, b.floors * (3.0 if b.style == "tower" else 3.15)); var v := PackedVector3Array(); var idx := PackedInt32Array()
	var quad := func(a: Vector3, c: Vector3, d: Vector3, e: Vector3) -> void:
		var k := v.size(); v.append_array([a, c, d, e]); idx.append_array([k, k + 1, k + 2, k, k + 2, k + 3])
	var w: float = b.width - .3; var z: float = -b.depth + .3
	var low := 3.6 if home else 0.0
	if not b.plan.get("open", []).is_empty(): return
	for x: float in [.3, w]: quad.call(Vector3(x, low, -.3), Vector3(x, low, z), Vector3(x, top - .3, z), Vector3(x, top - .3, -.3))
	quad.call(Vector3(.3, 3.6, z), Vector3(w, 3.6, z), Vector3(w, top - .3, z), Vector3(.3, top - .3, z))
	quad.call(Vector3(.3, 3.6, -.3), Vector3(w, 3.6, -.3), Vector3(w, top - .3, -.3), Vector3(.3, top - .3, -.3))
	quad.call(Vector3(.3, 3.6, -.3), Vector3(w, 3.6, -.3), Vector3(w, 3.6, z), Vector3(.3, 3.6, z))
	var o := ArrayOccluder3D.new(); o.set_arrays(v, idx); var n := OccluderInstance3D.new(); n.occluder = o; n.transform = f; add_child(n)

func _outdoors() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 87
	var halo := ShaderMaterial.new(); halo.shader = preload("res://shaders/halo.gdshader")
	var quad := QuadMesh.new(); quad.size = Vector2(3.4, 3.4); quad.material = halo
	var lamp_mesh := StreetArt.lamp().mesh(); _post_mesh = lamp_mesh; for i in lamp_mesh.get_surface_count(): _post_mats.append(lamp_mesh.surface_get_material(i))
	var solids := Shape.new()
	for at in map.lamps:
		var p := map.off_path(at, .5); var q := CityMap.on_road(p); var toward := (Vector3(q.pos.x, 0, q.pos.z) - Vector3(p.x, 0, p.z)).normalized() if q.d < 14.0 else Vector3(1, 0, 0)
		toward = Vector3(signf(toward.x), 0, 0) if absf(toward.x) > absf(toward.z) else Vector3(0, 0, signf(toward.z))
		var n := MeshInstance3D.new(); n.mesh = lamp_mesh; n.position = Vector3(p.x, 0, p.z); n.rotation.y = atan2(-toward.z, toward.x); n.visibility_range_end = 190.0; add_child(n)
		solids.solid(Vector3(p.x, 1.5, p.z), Vector3(.24, 3, .24))
		var l := OmniLight3D.new(); l.position = Vector3(p.x, 6.9, p.z) + toward * 1.75; l.light_color = Color(1.0, .60, .25); l.omni_range = 16.5; l.omni_attenuation = .75; l.light_cull_mask = 1; l.light_specular = 1.4; l.visible = false
		l.distance_fade_enabled = true; l.distance_fade_begin = 75.0; l.distance_fade_length = 25.0; add_child(l); lamps.append(l)
		var h := MeshInstance3D.new(); h.mesh = quad; h.position = l.position + Vector3(0, .4, 0); h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(h); halos.append(h)
	for b in map.buildings:  # bare bulbs over back doors
		if b.id % 2 == 0 or b.style in ["bungalow", "spanish", "tower", "landing"]: continue
		var p := BuildingArt.frame(b) * Vector3(b.width * .5, 3.1, -b.depth - .35)
		var bulb := OmniLight3D.new(); bulb.position = p; bulb.light_color = Color(1.0, .78, .48) if b.id % 3 else Color(.65, .9, 1.0); bulb.omni_range = 11.0; bulb.light_cull_mask = 1; bulb.set_meta("bulb", true); bulb.visible = false
		add_child(bulb); lamps.append(bulb)
		var h := MeshInstance3D.new(); h.mesh = quad; h.position = p; h.scale = Vector3.ONE * .4; h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(h); halos.append(h)
	# Palms and shade trees: a few shapes instanced many times.
	var kinds := []; var trees := []
	for k in 5: kinds.append(StreetArt.palm(r))
	for k in 5: var t := Shape.new(); HomeArt.tree(t, Vector3.ZERO, r, 4); trees.append(t)
	var spots: Array = [[], [], [], [], []]; var shade: Array = [[], [], [], [], []]
	var clear := func(p: Vector3, gap: float) -> bool:
		for s in CityMap.STREETS: if p.x > s.x0 - 4.0 and p.x < s.x1 + 4.0 and absf(p.z - s.z) < gap: return false
		return CityMap.kind_at(p.x, p.z) not in ["road", "bridge", "span", "water", "alley"] and map.building_at(p) < 0 and not map.blocks_door(p, 1.3)
	var z := -100.0
	while z < 430.0:
		var here := z
		if clear.call(Vector3(70, 0, z), 9.0): spots[r.randi() % 5].append(Vector3(86.1, 0, here + r.randf_range(-1, 1)))
		if r.randf() < .8: spots[r.randi() % 5].append(Vector3(r.randf_range(91, 93), 0, z + 5 + r.randf_range(-3, 3)))
		if r.randf() < .8: spots[r.randi() % 5].append(Vector3(r.randf_range(99, 104.5), 0, z + r.randf_range(-3, 3)))
		z += 11.5
	for k in CityMap.AVENUES.size():
		var a: Dictionary = CityMap.AVENUES[k]; if k == 2: continue
		var every: float = [27.5, 27.5, 0, 19.0, 21.0, 12.0, 33.0, 24.0, 22.0, 23.0][k]; var at: float = a.z0 + 6.0
		while at < a.z1:
			for e: float in [-1.0, 1.0]:
				var p := Vector3(a.x + e * (a.w * .5 + .75), 0, at + r.randf_range(-1.5, 1.5)); if r.randf() > [.7, .7, 0, .7, .75, .95, .3, .4, .55, .5][k] or not clear.call(p, 13.0): continue
				if k in [3, 7, 8, 9] and r.randf() < .65 or k == 6: shade[r.randi() % 5].append(p)
				else: spots[r.randi() % 5].append(p)
			at += every
	for k in 84:  # Bayfront Park, and the grass along the river
		var p := Vector3(r.randf_range(-677, -645), 0, r.randf_range(-224, 225)); if absf(p.x + 661.0) < 3.0 or not clear.call(p, 7.0): continue
		if r.randf() < .55: spots[r.randi() % 5].append(p)
		else: shade[r.randi() % 5].append(p)
	for k in 64:  # the park at the point, clear of the tables
		var p := Vector3(-384.0 + k * 7.5 + r.randf_range(-2, 2), 0, r.randf_range(450.5, 467.5)); if absf(fposmod(p.x + 330.0, 58.0) - 1.0) < 4.5 or absf(p.x + 330.0 - 58.0 * round((p.x + 330.0) / 58.0)) < 4.5 or CityMap.kind_at(p.x, p.z) != "grass" or not clear.call(p, 8.0): continue
		if r.randf() < .6: spots[r.randi() % 5].append(p)
		else: shade[r.randi() % 5].append(p)
	for k in 32: var p := Vector3(r.randf_range(-845, -650), 0, r.randf_range(286, 540)); if clear.call(p, 8.0) and CityMap.kind_at(p.x, p.z) == "lot": shade[r.randi() % 5].append(p)
	for k in 5:
		var trunk: ArrayMesh = kinds[k].trunk.mesh(); var leaves: ArrayMesh = kinds[k].leaves.mesh()
		for at: Vector3 in spots[k]:
			var p := map.off_path(at); var yaw := r.randf() * TAU; var sc := r.randf_range(.85, 1.15) * (1.25 if p.x > -720.0 and p.x < -640.0 else 1.0)
			for m: ArrayMesh in [trunk, leaves]: var n := MeshInstance3D.new(); n.mesh = m; n.position = p; n.rotation.y = yaw; n.scale = Vector3.ONE * sc; n.visibility_range_end = 280.0; add_child(n)
			solids.solid(p + Vector3(0, 1.5, 0), Vector3(.35, 3, .35))
		var crown: ArrayMesh = trees[k].mesh()
		for at: Vector3 in shade[k]: var p := map.off_path(at, .8); var n := MeshInstance3D.new(); n.mesh = crown; n.position = p; n.rotation.y = r.randf() * TAU; n.scale = Vector3.ONE * r.randf_range(1.1, 1.6); n.visibility_range_end = 200.0; add_child(n); solids.solid(p + Vector3(0, 1.5, 0), Vector3(.5, 3, .5))
	var place := func(s: Shape, p: Vector3, yaw := 0.0, far := 90.0) -> Node3D:
		var n := MeshInstance3D.new(); n.mesh = s.get_meta("mesh") if s.has_meta("mesh") else s.mesh(); s.set_meta("mesh", n.mesh)
		n.position = p; n.rotation.y = yaw; n.visibility_range_end = far; add_child(n)
		for q: Array in s.solids: solids.solids.append([Transform3D(Basis(Vector3.UP, yaw), p) * (q[0] as Transform3D), q[1]])
		return n
	var phone := StreetArt.payphone(); var bench := StreetArt.bench(); var dump := StreetArt.dumpster(); var pole := StreetArt.small("pole"); var umb := StreetArt.small("umbrella"); var tower := StreetArt.small("tower"); var sig := StreetArt.small("signal"); var stop := StreetArt.small("stop"); var table := StreetArt.small("domino"); var props := {}
	for k: String in ["news", "trash", "hydrant", "mailbox"]: props[k] = StreetArt.small(k)
	for p: Dictionary in map.payphones: if p.b < 0: place.call(phone, p.pos, PI * .5 if _side(p.pos) < 0 else -PI * .5)
	for p: Dictionary in map.benches: place.call(bench, p.pos, p.f); if p.has("bus"): place.call(stop, p.pos + Vector3(0, 0, 2.2), p.f)
	for p in map.dumpsters:
		var near := 0; for i in CityData.ALLEYS.size(): if absf(p.x - CityMap.alley_x(i)) < absf(p.x - CityMap.alley_x(near)): near = i
		var cross := CityData.CROSS.filter(func(l: Dictionary) -> bool: return absf(l.z - p.z) < 3.0 and p.x > l.x0 and p.x < l.x1)
		if not cross.is_empty(): place.call(dump, p, 0.0 if p.z < cross[0].z else PI); continue
		place.call(dump, p, PI * .5 if p.x < CityMap.alley_x(near) else -PI * .5)
	for q: Array in map.props: place.call(props[q[0]], q[1], q[2])
	for d: Dictionary in map.domino: place.call(table, d.pos, 0.0, 120.0)
	var roof := Shape.new(); var mid := Vector3(-903.6, 0, 300.0)  # the shelter over the domino tables
	for x: float in [-13.0, 0.0, 13.0]: for e: float in [-2.6, 2.6]: roof.rod("metal", mid + Vector3(x, 0, e), mid + Vector3(x, 2.9, e), .07, .07, 7, Shape.tint("2f5a4c")); roof.solid(mid + Vector3(x, 1.5, e), Vector3(.2, 3, .2))
	roof.xf = Transform3D(Basis.IDENTITY, mid + Vector3(-14, 2.85, 3.4)); HomeArt.gable(roof, Rect2(0, 0, 28, 6.8), 0.0, 1.3, true, .3, "rooftile", Shape.tint("a8583a"), "wood", Shape.tint("e0d4b8"), Shape.tint("2f5a4c")); add_child(roof.node()); solids.solids.append_array(roof.solids)
	for a in CityData.ALLEYS.size():
		var l: Dictionary = CityData.ALLEYS[a]; var prev := Vector3.INF; var at: float = l.z0 + 8.0; var wires := Shape.new()
		while at < l.z1:
			var p := Vector3(l.x + 2.72, 0, at); if not clear.call(p, 7.0) and CityMap.kind_at(p.x, p.z) != "alley": p.z += 13.0
			for s in CityMap.STREETS: if absf(p.z - s.z) < 7.0 and s.x0 < p.x and s.x1 > p.x: p.z = s.z + 9.0
			place.call(pole, p, PI * .5, 140.0)
			if prev != Vector3.INF:
				for e: float in [-1.0, 0.0, 1.0]:
					var pts := []
					for q in 7: var t := q / 6.0; pts.append(prev.lerp(p, t) + Vector3(e, 9.1 - 4.0 * t * (1.0 - t) * .9, 0))
					wires.tube("label", pts, .014, Shape.tint("101010"), 3)
			prev = p; at += 27.0
		add_child(wires.node())
	for l: Dictionary in CityData.CROSS:
		var prev := Vector3.INF; var at: float = l.x0 + 20.0; var wires := Shape.new()
		while at < l.x1 - 10.0:
			var p := Vector3(at, 0, l.z - 2.72)
			for a in CityMap.AVENUES: if absf(p.x - a.x) < a.w * .5 + 5.0: p.x = a.x + a.w * .5 + 5.5
			if absf(p.x - CityData.RAIL_X) < 12.0: p.x = CityData.RAIL_X + 13.0
			if not clear.call(p, 7.0) and CityMap.kind_at(p.x, p.z) != "alley": at += 9.0; continue
			place.call(pole, p, 0.0, 140.0)
			if prev != Vector3.INF:
				for e: float in [-1.0, 0.0, 1.0]:
					var pts := []
					for q in 7: var t := q / 6.0; pts.append(prev.lerp(p, t) + Vector3(0, 9.1 - 4.0 * t * (1.0 - t) * .9, e))
					wires.tube("label", pts, .014, Shape.tint("101010"), 3)
			prev = p; at = p.x + 27.0
		add_child(wires.node())
	for i in range(0, 56, 3): place.call(umb, map.off_path(map.beach_spots[i] + Vector3(1.4, StreetArt.ground(map.beach_spots[i]), 0), .7), r.randf() * TAU)
	var junk := Clutter.layout(map, r); var made := {}
	for q: Array in junk.items:
		var key: String = q[0] + str(r.randi() % 2); if not made.has(key): made[key] = Clutter.item(q[0], r)
		place.call(made[key], q[1], q[2], 70.0 if q[0] in ["weeds", "rubble"] else 130.0)
	for q: Array in junk.lights:
		var l := OmniLight3D.new(); l.position = q[0]; l.light_color = q[1]; l.omni_range = q[2]; l.light_cull_mask = 1; l.shadow_enabled = false; l.visible = false; l.set_meta("k", 3.0 if q[0].y > 3.0 else 2.2); add_child(l); underneath.append(l)
	for i in 5: place.call(tower, Vector3(133, StreetArt.ground(Vector3(131, 0, 0)), -63 + i * 118.0), PI * .5, 200.0)
	var nodes: Array = CityMap.roads().nodes
	for i in nodes.size():
		for e: float in [-1.0, 1.0]:
			var p := Vector3(nodes[i].x + e * (nodes[i].w * .5 + .5), 0, nodes[i].z - e * (CityMap.STREET_W * .5 + .5))
			p = map.off_path(p, .5); var yaw := 0.0 if e < 0 else PI
			place.call(sig, p, yaw, 200.0)
			var bulbs := []
			for k in 3:
				var m := MeshInstance3D.new(); var sp := SphereMesh.new(); sp.radius = .1; sp.height = .1; sp.radial_segments = 8; sp.rings = 4; m.mesh = sp
				var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.visibility_range_end = 200.0
				m.position = p + Vector3(4.4, 5.4 - k * .3, .16).rotated(Vector3.UP, yaw); add_child(m); bulbs.append(mat)
			signals.append([i, 0, bulbs, -1])
	# Low sea wall, boats, ocean and bay, and blocks of haze where the map ends.
	var q := -120.0
	while q < 470.0:
		var gap := false
		for i in range(-4, 16): if absf(q + 5.0 - i * 30.0) < 6.0: gap = true
		if not gap: var wall := Shape.new(); wall.box("concrete", Vector3(106, .27, q + 5.0), Vector3(.5, .7, 10.0), Shape.tint("c9bfa8"), "xXYzZ", true, .75); add_child(wall.node()); solids.solids.append_array(wall.solids)
		q += 10.0
	var fleet := []; for k in 6: fleet.append(StreetArt.boat(k % 3, r))
	for k in 11: _float(fleet[k % 6], Vector3(-404.0 - (k % 2) * 13.0, -1.1, 126.0 + k * 8.4), PI * .5 + r.randf_range(-.06, .06))
	for k in 9:  # tied up along the river, clear of the bridges
		var at := -1060.0 + k * 44.0; for a in CityMap.AVENUES: if absf(at - a.x) < a.w * .5 + CityMap.WALK + 9.0: at = a.x + (a.w * .5 + CityMap.WALK + 9.0) * (1.0 if at >= a.x else -1.0)
		_float(fleet[2 if k % 2 else 5], Vector3(at, -1.1, 244.6), PI * .5)
	for k in 7: _float(fleet[k % 5], Vector3(r.randf_range(-610, -430), -1.1, r.randf_range(-120, 60) if k % 2 else r.randf_range(160, 440)), r.randf() * TAU)
	for k in 4:  # docks at the yacht basin
		var dock := Shape.new(); var at := 122.0 + k * 25.2; dock.box("wood", Vector3(-409, -.12, at), Vector3(26, .14, 1.8), Shape.tint("8a7860")); for e in 6: dock.rod("bark", Vector3(-398.5 - e * 4.6, -2.4, at + .95), Vector3(-398.5 - e * 4.6, .6, at + .95), .13, .12, 7, Shape.tint("5a4a3c"))
		add_child(dock.node())
	add_child(solids.body())
	for w: Array in [[Vector2(420, 2000), Vector3(366, -1.12, 165), 90, 130], [Vector2(244, 2200), Vector3(-518, -1.12, 200), 8, 60], [Vector2(600, 40), Vector3(-940, -1.12, 261), 40, 2], [Vector2(486, 26), Vector3(-153, -1.12, -134), 30, 2], [Vector2(556, 86), Vector3(-118, -1.12, 516), 40, 6]]:
		var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = w[0]; pm.subdivide_width = w[2]; pm.subdivide_depth = w[3]
		var wm := ShaderMaterial.new(); wm.shader = preload("res://shaders/water.gdshader"); wm.set_shader_parameter("noise_tex", preload("res://assets/textures/noise.png")); pm.material = wm
		sea.mesh = pm; sea.position = w[1]; sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(sea)
	for p in Beyond.PATCHES.size():  # trees and lamps down every road that leaves
		var got := Beyond.planted(p); var palm_: Array = [[], [], [], [], []]; var shade_: Array = [[], [], [], [], []]
		for at: Vector3 in got.palms: palm_[r.randi() % 5].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(.85, 1.2)), at))
		for at: Vector3 in got.shade: shade_[r.randi() % 5].append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(1.1, 1.6)), at))
		for k in 5:
			var a: Array[Transform3D] = []; a.assign(palm_[k]); if not a.is_empty(): add_child(Beyond.many(kinds[k].trunk.mesh(), a, 700.0)); add_child(Beyond.many(kinds[k].leaves.mesh(), a, 700.0))
			var b: Array[Transform3D] = []; b.assign(shade_[k]); if not b.is_empty(): add_child(Beyond.many(trees[k].mesh(), b, 700.0))
		var stand: Array[Transform3D] = []; var glow: Array[Transform3D] = []; var pool: Array[Transform3D] = []
		for l: Array in got.lamps:
			var t: Vector3 = l[1]; var head: Vector3 = l[0] + t * 1.75; stand.append(Transform3D(Basis(Vector3.UP, atan2(-t.z, t.x)), l[0])); glow.append(Transform3D(Basis.IDENTITY, head + Vector3(0, 7.3, 0))); pool.append(Transform3D(Basis(Vector3.RIGHT, -PI * .5), Vector3(head.x, .03, head.z)))
		if _pool == null:
			_pool = QuadMesh.new(); _pool.size = Vector2(19, 19); var pm := StandardMaterial3D.new(); pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; pm.disable_fog = true
			var tex := GradientTexture2D.new(); tex.fill = GradientTexture2D.FILL_RADIAL; tex.fill_from = Vector2(.5, .5); tex.fill_to = Vector2(1, .5); tex.width = 64; tex.height = 64; var g := Gradient.new(); g.set_color(0, Color(.30, .15, .05)); g.set_color(1, Color(0, 0, 0)); g.add_point(.45, Color(.12, .06, .02)); tex.gradient = g; pm.albedo_texture = tex; _pool.material = pm
		var poles := Beyond.many(lamp_mesh, stand, 420.0); add_child(poles)
		for q_: Array in [[quad, glow], [_pool, pool]]: var a: Array[Transform3D] = []; a.assign(q_[1]); var n := Beyond.many(q_[0], a, 700.0); add_child(n); distant.append(n)

var _pool: QuadMesh
var distant: Array[Node3D] = []   ## what the street lamps past the edge look like when they are on

## The blocks past the edge. The first row gets real fronts when he is close; the rest is one shape a block.
func _beyond() -> void:
	if not _city.has("beyond"):
		var jobs := Beyond.jobs(); var got_ := []; got_.resize(jobs.size()); var land := []; land.resize(Beyond.PATCHES.size()); var tall := []; tall.resize(1); var most := jobs.size() + land.size() + 1
		_group = WorkerThreadPool.add_group_task(func(i: int) -> void:
			if i < jobs.size(): got_[i] = Beyond.raise(i, jobs[i])
			elif i < jobs.size() + land.size(): land[i - jobs.size()] = Beyond.land(i - jobs.size()).bake()
			else: tall[0] = Beyond.skyline(), most)
		while not WorkerThreadPool.is_group_task_completed(_group): await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(_group); _group = -1
		for s: Shape in land + (tall[0] as Array): s.keep()
		for o: Dictionary in got_: for q: Array in o.near: q[1].keep()
		for o: Dictionary in got_: for q: Array in o.far: q[0].keep()
		_city.beyond = got_; _city.land = land + (tall[0] as Array)
	var got: Array = _city.beyond
	for s: Shape in _city.land: var n := s.node(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)
	for o: Dictionary in got:
		for q: Array in o.near:
			var n: MeshInstance3D = q[1].node(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); _occlude(q[0])
			rooms.append({"id": q[0].id, "b": q[0], "far": n, "front": null, "inside": null, "busy": "", "near": false, "lights": [], "parts": [], "doors": [], "fresh": true})
		for q: Array in o.far: var n: MeshInstance3D = q[0].node(); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n)

func _float(s: Shape, at: Vector3, yaw: float) -> void:
	var n := MeshInstance3D.new(); n.mesh = s.get_meta("mesh") if s.has_meta("mesh") else s.mesh(); s.set_meta("mesh", n.mesh); n.position = at; n.rotation.y = yaw; n.visibility_range_end = 260.0; add_child(n); boats.append(n)
var boats: Array[Node3D] = []
var underneath: Array[OmniLight3D] = []  ## under the highway, and fires in drums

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
	# The ground floor is what anybody sees: a loading door, a steel door, a pipe, a name.
	var q := func(x: float, y0: float, w2: float, h: float, mat: String, c: Color, off := 0.0) -> void: var p := o + t * x + n * off; s.quad(mat, p - t * w2 * .5 + Vector3(0, y0, 0), p + t * w2 * .5 + Vector3(0, y0, 0), p + t * w2 * .5 + Vector3(0, y0 + h, 0), p - t * w2 * .5 + Vector3(0, y0 + h, 0), c)
	q.call(0.0, 0.0, w, .55, "concrete", Shape.tint("6a665e", .7), .01)
	if w > 9.0:
		var side := 1.0 if r.randf() < .5 else -1.0; q.call(side * w * .22, 0.0, 3.4, 3.0, "metal", Shape.tint(["6a7478", "7a5a3a", "4a5a4e", "8a8478"][r.randi() % 4]), .02)
		for k in 9: q.call(side * w * .22, .2 + k * .32, 3.4, .03, "trimmat", Shape.tint("2a2c2e"), .03)
		q.call(-side * w * .24, 0.0, 1.1, 2.15, "trimmat", Shape.tint(["5a3a2e", "3a4a5a", "3a3a3c"][r.randi() % 3]), .02); q.call(-side * w * .24, 2.2, 1.7, .14, "concrete", Shape.tint("9a948a"), .10)
	for k in 1 + r.randi() % 2: var x := r.randf_range(-w * .46, w * .46); s.rod("metal", o + t * x + n * .09, o + t * x + n * .09 + Vector3(0, size.y - .1, 0), .05, .05, 6, Shape.tint("7a6a5a"))
	s.box("concrete", at + Vector3(0, size.y + .16, 0), Vector3(size.x + .3, .34, size.z + .3), Shape.tint("a8a094", .75), "xXzZY")

func _rain() -> void:
	rain = GPUParticles3D.new()
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(13, .5, 13); m.direction = Vector3(.1, -1, 0); m.spread = 1.5; m.initial_velocity_min = 13; m.initial_velocity_max = 16; m.gravity = Vector3(0, -4, 0)
	rain.process_material = m; rain.amount = 1500; rain.lifetime = .75; rain.local_coords = false; rain.visibility_aabb = AABB(Vector3(-16, -14, -16), Vector3(32, 18, 32))
	var q := QuadMesh.new(); q.size = Vector2(.012, .5); var sm := StandardMaterial3D.new(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.albedo_color = Color(.7, .75, .85, .22); sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y; sm.cull_mode = BaseMaterial3D.CULL_DISABLED; q.material = sm
	rain.draw_pass_1 = q; rain.emitting = false; rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

func set_shadow_range(m: float) -> void:
	_shadow_range = m; sun.shadow_enabled = m > 1.0; sun.directional_shadow_max_distance = maxf(m, 10.0)

## Nobody opens a door on a room that is not there yet: the walls and the furniture behind it come first.
func _built(q: Dictionary) -> bool: return rooms[q.b].inside != null

## Called every frame with the camera's position and the people near doors (the player first).
func update(dt: float, eye: Vector3, walkers: Array) -> void:
	_t += dt; _n += 1; var leap := eye.distance_squared_to(_eye) > 1600.0; _eye = eye
	_light(dt)
	var h := sim.clock.hour(); var day := sim.clock.daylight()
	if leap: eager = true  # a cut: catch up at once, behind the black
	if eager: for room in rooms: _want(room, eye)
	elif _n % 3 == 0: _queue(eye)
	_collect(8 if eager else 1)
	if eager and _jobs.is_empty(): eager = false
	for room in rooms:
		if room.front == null or not room.fresh and (_n + room.id) % 4 != 0 and room.get("d", 99.0) > 1.0: continue
		var b: Dictionary = room.b; var d := _gap(b, eye); room.d = d; var open := sim.is_open(b)
		if room.inside:
			d = _reach(b, eye); var near: bool = d < SEEN
			if near != room.near or room.fresh: room.near = near; room.inside.visible = near; if room.has("card"): room.card.visible = not near
			if near: _room_lights(room, b, open, h, d, day)
		elif room.fresh and room.has("card"): room.card.visible = true
		room.fresh = false
		if room.has("spill"): room.spill.visible = d < 60.0 and (open or b.kind == "apts") and day < .6; room.spill.light_energy = 1.25 * (1.0 - day)
	for i in range(_n % 3, doors.size(), 3):
		var q: Dictionary = doors[i]; q.want = 0.0
		if absf(q.pos.x - eye.x) + absf(q.pos.z - eye.z) > 50.0: continue
		for k in walkers.size():
			var p: Vector3 = walkers[k]
			if p.distance_squared_to(q.pos) < 2.4 and (q.swing > .3 or _built(q) and warden.call(q, p) if k == 0 else true): q.want = 1.0; break
		if not ajar.is_empty(): q.want = ajar.get(Locks.key(q.b, q.unit), q.want)
	for q in doors:
		if q.swing == q.want: continue
		if q.swing == 0.0 and q.pos.distance_squared_to(eye) < 200.0: Sound.at("door_open", q.pos, -14.0)
		if q.swing == 0.0 and q.want > 0.0 and q.street and q.unit < 0 and q.pos.distance_squared_to(eye) < 200.0 and map.buildings[q.b].kind in ["mart", "thrift", "pawn", "hardware", "pharmacy", "records", "books", "barber", "electronics"]: Sound.at("shop_bell", q.pos + Vector3(0, 2.2, 0), -12.0, randf_range(.98, 1.03))
		q.swing = move_toward(q.swing, q.want, dt * 2.6); q.node.rotation.y = q.yaw + q.swing * 1.7 * q.way; q.block.disabled = q.swing > .25
		if q.swing == 0.0 and q.pos.distance_squared_to(eye) < 200.0: Sound.at("door_close", q.pos, -14.0)
	if _n % 6 == 0:
		for g: Array in signals:
			var s := sim.traffic.green(g[0], g[1]); if s == g[3]: continue
			g[3] = s; for k in 3: g[2][k].albedo_color = [Color(1, .12, .06), Color(1, .68, .1), Color(.15, 1, .5)][k] * (1.0 if k == s else .10)
	for i in range(_n % 3, boats.size(), 3): boats[i].position.y = -1.1 + sin(_t * .8 + i) * .06; boats[i].rotation.z = sin(_t * .6 + i * 2.0) * .025

## Who is up, and in which rooms.
func _awake(b: Dictionary, unit: int) -> Dictionary:
	var o := {}
	if b.id == sim.player.home and unit == sim.player.unit: return {"all": true} if home_light else {}
	for n: Npc in _families.get(Vector2i(b.id, unit), []):
		if n.place != b.id or n.gone or n.down() or n.act == "sleep" or n.hidden: continue
		o.up = true; var q := CityMap.to_local(b, n.pos); for room: Dictionary in b.plan.rooms: if room.unit == unit and (room.r as Rect2).has_point(q): o[room.k] = true
	return o
var home_light := true

func _room_lights(room: Dictionary, b: Dictionary, open: bool, h: float, d: float, day: float) -> void:
	if room.fan: room.fan.rotation.y += get_process_delta_time() * (4.4 if open else 0.0) * (1.0 if d < 1.0 else 4.0)
	var home: bool = not b.plan.get("units", []).is_empty(); var up := {}
	for q: Dictionary in room.parts:
		var on: bool
		if q.unit >= 0: up[q.unit] = _awake(b, q.unit); on = not up[q.unit].is_empty() and (day < .75 or b.id % 3 == 0)
		else: on = open or home
		if q.lit != on: q.lit = on; Mats.power(q.mesh, 1.0 if on else .05)
	for i in room.lights.size():
		var l: Dictionary = room.lights[i]; var o: OmniLight3D = l.o; var k: String = l.k; var on: bool = open or home and l.unit < 0
		if l.unit >= 0:
			var who: Dictionary = up[l.unit]; on = who.has("all") or who.has(l.room) or who.has("up") and l.room in ["live", "studio", "livekitchen"]
			if day > .75 and not who.has("all"): on = on and l.room == "bath"
		elif k == "cooler" or k == "vending": on = true
		o.visible = on and d < 30.0
		if not o.visible: continue
		var e: float = l.e
		if k == "fluoro" and i == room.id % 4 and room.id % 3 == 0: e *= .35 if fmod(_t * 1.7 + sin(_t * 9.0), 5.3) < .22 else 1.0
		if k == "disco": o.light_color = Color.from_hsv(fmod(_t * .23, 1.0), .75, 1.0); e *= .6 + .7 * absf(sin(_t * 6.2))
		o.light_energy = e
	if _n % 60 < 4 or room.fresh: for c: Array in room.get("drapes", []): c[0].visible = b.has("tower") or not map.curtains.call(b, c[1])

func _feet() -> Vector3: return sim.player.pos if _eye.distance_squared_to(sim.player.pos) < 36.0 else _eye
var _wide := 0.0
var _spill: OmniLight3D; var _spill_t := 0.0; var _spill_to := Vector3.INF
func _lit_near(p: Vector3) -> bool:
	for room: Dictionary in rooms:
		for l: Dictionary in room.get("lights", []): if is_instance_valid(l.o) and l.o.is_visible_in_tree() and l.o.global_position.distance_squared_to(p) < 36.0: return true
	return false

## The street, coming in round the curtain: one cold light at the nearest window of the room he is in.
func _window_light(dt: float, on: bool) -> void:
	if _spill == null: _spill = OmniLight3D.new(); _spill.light_color = Color(.50, .60, .92); _spill.omni_range = 5.2; _spill.omni_attenuation = 1.3; _spill.light_cull_mask = 2; _spill.light_energy = 0.0; add_child(_spill)
	_spill_t -= dt
	if on and _spill_t <= 0.0:
		_spill_t = .7; var bi := map.building_at(_feet()); var best := 30.0
		if bi >= 0:
			var b := map.buildings[bi]; var u := map.unit_at(b, _eye); var lp := CityMap.to_local(b, _eye); _spill_to = Vector3.INF
			for w: Dictionary in b.plan.get("windows", []):
				var d: float = lp.distance_squared_to(w.m)
				if w.unit == u and not w.bath and d < best and map.barrier(CityMap.local(b, w.m.x - w.n.x * .4, w.m.y - w.n.y * .4), _eye).walls == 0: best = d; _spill_to = CityMap.local(b, w.m.x - w.n.x * .55, w.m.y - w.n.y * .55, 1.75)
	var want := on and _spill_to != Vector3.INF
	if want and _spill.light_energy < .02: _spill.position = _spill_to
	elif want and _spill.position.distance_to(_spill_to) > .1: want = false
	_spill.light_energy = move_toward(_spill.light_energy, .85 if want else 0.0, dt * 1.2); _spill.visible = _spill.light_energy > .01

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
	sun.light_energy = (1.22 * smoothstep(0.0, .12, elev) if use_sun else .055) * (1.0 - .82 * w.cloud) + flash * 1.6
	var night := Color(.30, .29, .42); var noon := Color(.590, .632, .690); var rose := Color(.46, .34, .40)
	var amb := night.lerp(noon, day).lerp(rose, dusk * .7)
	env.ambient_light_color = amb; env.ambient_light_energy = lerpf(1.32, 1.85, day) * (1.0 - .25 * w.cloud * day) + flash * .5
	# Eyes get used to a dark room in a few seconds, and stop being used to it at once.
	var room_dark := day < .5 and map.indoors(_feet()) and not _lit_near(_eye)
	_wide = move_toward(_wide, 1.0 if room_dark else 0.0, dt * (.28 if room_dark else 1.6)); env.ambient_light_energy *= 1.0 + 1.5 * _wide * _wide
	_window_light(dt, room_dark or _wide > .05)
	var haze := Color(.048, .036, .052).lerp(Color(.56, .66, .72), day).lerp(Color(.60, .34, .30), dusk * .75)
	env.fog_light_color = haze; env.fog_density = .0022 + .010 * w.rain + .0012 * w.cloud + (1.0 - day) * .0022
	env.fog_light_energy = 1.0
	var h := cl.hour()
	var share := .52 * smoothstep(17.2, 20.0, h) * (1.0 - .75 * smoothstep(22.2, 24.0, h)) + .10 * (1.0 if h < 5.0 else 0.0) + .2 * exp(-pow((h - 6.6) / .7, 2))
	RenderingServer.global_shader_parameter_set("lit_share", share); RenderingServer.global_shader_parameter_set("day", day); RenderingServer.global_shader_parameter_set("wetness", w.wetness); RenderingServer.global_shader_parameter_set("sky_tint", haze.lerp(Color(.3, .5, .8), .4 * day))
	(Mats.get_mat("leaf") as ShaderMaterial).set_shader_parameter("wind", w.wind); (Mats.get_mat("foliage") as ShaderMaterial).set_shader_parameter("wind", w.wind)
	var on := day < .34
	if on != _posts_on:
		_posts_on = on
		for i in _post_mats.size(): _post_mesh.surface_set_material(i, _post_mats[i] if on else Mats.twin(_post_mats[i], "power", .04))
		for q in distant: q.visible = on
	for i in range(_n % 4, lamps.size(), 4) if _n > 8 else range(lamps.size()):
		var near := lamps[i].position.distance_squared_to(_eye) < 10000.0
		lamps[i].visible = on and near; lamps[i].light_energy = (3.4 if lamps[i].has_meta("bulb") else 8.0) * (1.0 if i % 17 != 5 else (.2 if fmod(_t * .9 + i, 4.0) < .5 else 1.0)); halos[i].visible = on
	for i in range(_n % 4, underneath.size(), 4) if _n > 8 else range(underneath.size()):
		var u := underneath[i]; u.visible = on and u.position.distance_squared_to(_eye) < 6400.0 and i % 5 != 3; if u.visible: u.light_energy = (u.get_meta("k") as float) * (1.0 if u.position.y > 3.0 else .75 + .25 * sin(_t * 11.0 + i) * sin(_t * 7.3))
	rain.emitting = w.rain > .04; rain.amount_ratio = clampf(w.rain * 1.4, .05, 1.0); rain.position = _eye + Vector3(0, 7, 0)
	rain.visible = not map.indoors(CityMap.under(_eye))
