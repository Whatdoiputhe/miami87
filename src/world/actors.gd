class_name Actors
extends Node3D
## Puts simulated people, traffic and police on screen near the camera. The simulation never depends on this.

const RANGE := 105.0
const MAX_PEOPLE := 64
var sim: CitySim
var above: Above
var map: CityMap
var marks: Marks
var people := {}      ## id -> {h, pos, yaw, speed, doll, blob, talk}
var cars := {}        ## key -> {node, brake, body, type, pos, yaw}
var officers := {}
var talking := -1     ## npc held in conversation with the player
var headlights: Array[SpotLight3D] = []
var beacons: Array[OmniLight3D] = []
var parked: Array = []
var fx: Fx
var skip_place := -1    ## the player is the one working here tonight
var steps := 0
var _scan := 0.0
var _t := 0.0
var _frame := 0
var _blob: Mesh

func setup(s: CitySim, m: Marks) -> void:
	sim = s; map = s.map; marks = m
	var q := PlaneMesh.new(); q.size = Vector2(.95, .95)
	var sm := ShaderMaterial.new(); var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, depth_draw_never, shadows_disabled; void fragment(){ float d = length(UV-.5)*2.0; ALBEDO = vec3(0.0); ALPHA = pow(max(1.0-d,0.0),1.5)*.62; }"
	sm.shader = sh; q.material = sm; _blob = q
	for i in 6:
		var l := SpotLight3D.new(); l.spot_range = 26.0; l.spot_angle = 34.0; l.light_color = Color(1, .87, .62); l.light_energy = 5.0; l.visible = false; l.light_cull_mask = 1; add_child(l); headlights.append(l)
	for i in 3:
		var l := OmniLight3D.new(); l.omni_range = 17.0; l.light_energy = 3.5; l.visible = false; l.light_cull_mask = 1; add_child(l); beacons.append(l)
	_park()

func blob() -> MeshInstance3D:
	var b := MeshInstance3D.new(); b.mesh = _blob; b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; b.layers = 3
	return b

## Cars at the kerb and in driveways. Only those nearby have a body.
func _park() -> void:
	var r := RandomNumberGenerator.new(); r.seed = 1987; var types := ["sedan", "wagon", "coupe", "compact", "pickup", "sedan", "van"]
	for a in CityMap.AVENUES.size():
		var av: Dictionary = CityMap.AVENUES[a]; if av.lanes > 1: continue
		for e: float in [-1.0, 1.0]:
			var z: float = av.z0 + 8.0
			while z < av.z1 - 14.0:
				z += 6.4
				var bad: bool = r.randf() > .34 or a == 1 and e > 0 and absf(z - 72.0) < 9.0 or CityMap.in_water(av.x, z, 6.0)
				for s in CityMap.STREETS: if absf(z - s.z) < 14.0 and av.x > s.x0 - 1.0 and av.x < s.x1 + 1.0: bad = true
				if bad: continue
				parked.append([Vector3(av.x + e * (av.w * .5 - 1.1), 0, z), PI if e < 0 else 0.0, types[r.randi() % 7], r.randi() % 8])
	for p in 4:  # and on past the edge, as far as anybody can make one out
		for a: int in Beyond.PATCHES[p].aves:
			var av: Dictionary = CityMap.AVENUES[a]; if av.lanes > 1: continue
			for row in 2: for k in 13:
				var z: float = Beyond.PATCHES[p].rows[row][0] + 5.0 + k * 6.6
				for e: float in [-1.0, 1.0]: if z < Beyond.PATCHES[p].rows[row][1] - 3.0 and r.randf() < .36: parked.append([Vector3(av.x + e * (av.w * .5 - 1.1), 0, z), PI if e < 0 else 0.0, types[r.randi() % 7], r.randi() % 8])
	for l: Dictionary in CityData.ALLEYS:
		var z: float = l.z0 + 20.0
		while z < l.z1 - 8.0:
			if r.randf() < .5: parked.append([Vector3(l.x - 1.95, 0, z), PI if r.randf() < .5 else 0.0, ["sedan", "van", "pickup", "coupe"][r.randi() % 4], r.randi() % 8])
			z += 34.0
	for b in map.buildings:
		if b.style == "motel":  # beside each door, for about half the rooms
			for q: Dictionary in b.doors:
				var u: float = q.u + (1.75 if q.unit % 2 == 0 else -1.75); if q.unit < 0 or r.randf() < .5 or u > b.plan.stair.r.position.x - 2.4 and u < b.plan.stair.r.end.x + 1.6: continue  # nor across the foot of the stairs
				parked.append([CityMap.local(b, u, -4.6), CityMap.heading(b, 0) + (PI if r.randf() < .3 else 0.0), types[r.randi() % 7], r.randi() % 8])
		elif b.style in ["bungalow", "spanish", "duplex", "block", "shotgun"] and r.randf() < .5:
			var m: float = (b.lot.y - b.lot.x - b.width) * .5; if m > 1.4: parked.append([CityMap.local(b, b.width + m * .5 + .3, -b.setback * .5 + .6), CityMap.heading(b, 0), types[r.randi() % 7], r.randi() % 8])
		elif b.kind == "garage": for k in 2: parked.append([CityMap.local(b, 3.0 + k * (b.width - 7.0), -3.2), CityMap.heading(b, 0) + PI * r.randi_range(0, 1), types[r.randi() % 7], r.randi() % 8])

func _curbs(eye: Vector3) -> void:
	for i in range(_frame % 10, parked.size(), 10):
		if sim.motor.gone.has(i): continue
		var key := "p%d" % i; var d := (parked[i][0] as Vector3).distance_squared_to(eye)
		if cars.has(key):
			if d > 210.0 * 210.0: cars[key].node.queue_free(); cars.erase(key)
		elif d < 170.0 * 170.0: car(key, _of_year(i), parked[i][3], parked[i][0], parked[i][1], 0.0, false)

## His own and the borrowed, wherever he left them; and what he has driven away is not at the kerb.
func settle_cars() -> void:
	for key: String in cars.keys():
		if key[0] == "p" and sim.motor.gone.has(int(key.substr(1))) or key[0] == "r": cars[key].node.queue_free(); cars.erase(key)
	for r: Dictionary in sim.motor.rides: if r.pos.distance_to(sim.player.pos) < 190.0: car("r%d" % r.id, r.type, r.color, r.pos, r.yaw, 0.0, false)
func _rides(eye: Vector3) -> void:
	if _frame % 20: return
	for r: Dictionary in sim.motor.rides: if r.pos.distance_squared_to(eye) < 190.0 * 190.0: car("r%d" % r.id, r.type, r.color, r.pos, r.yaw, 0.0, false)
	for key: String in cars.keys(): if key[0] == "r" and not sim.motor.rides.any(func(r: Dictionary) -> bool: return "r%d" % r.id == key and r.pos.distance_squared_to(eye) < 230.0 * 230.0): cars[key].node.queue_free(); cars.erase(key)

func _of_year(i: int) -> String:  # somebody on this street has bought a new one
	var t: String = parked[i][2]; return ("minivan" if i % 3 == 0 else "aero") if t not in ["pickup", "aero", "minivan"] and fposmod(i * .618034, 1.0) < Traffic.late(sim.clock.date().year) else t

func car(key: String, type: String, color: int, pos: Vector3, yaw: float, dt: float, brake: bool, blink := 0) -> Node3D:
	var c: Dictionary
	if not cars.has(key):
		var m := CarArt.meshes(type, color)
		var n := Node3D.new(); add_child(n)
		var sprung := Node3D.new(); n.add_child(sprung); var wh := MeshInstance3D.new(); wh.mesh = m.wheels; Mats.own(wh); wh.visibility_range_end = 120.0; n.add_child(wh)
		var b := MeshInstance3D.new(); b.mesh = m.body; sprung.add_child(b); Mats.power(b, 0.0 if key[0] in ["p", "r"] else 1.0); b.visibility_range_end = 230.0
		var k := MeshInstance3D.new(); k.mesh = m.brake; k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sprung.add_child(k)
		var bl := []; for q: ArrayMesh in m.blink: var i := MeshInstance3D.new(); i.mesh = q; i.visible = false; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sprung.add_child(i); bl.append(i)
		var dr: MeshInstance3D = null; if key[0] in ["t", "u"]: dr = MeshInstance3D.new(); dr.mesh = CarArt.driver(type, key.hash()); dr.visibility_range_end = 45.0; dr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; sprung.add_child(dr)
		var s := StaticBody3D.new(); s.collision_layer = 1 | 4; var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = m.size * Vector3(.96, .9, .97); cs.shape = bx; cs.position.y = m.roof * .5; s.add_child(cs); n.add_child(s)
		n.position = pos; n.rotation.y = yaw
		c = {"node": n, "brake": k, "body": s, "type": type, "seen": 0, "sprung": sprung, "wheels": wh, "blink": bl, "roll": 0.0, "v": 0.0, "tilt": Vector2.ZERO, "driver": dr}
		cars[key] = c
	c = cars[key]; c.seen = _frame
	var node: Node3D = c.node
	var k2 := 1.0 - exp(-16.0 * dt) if dt > 0.0 and node.position.distance_to(pos) < 8.0 else 1.0
	var g := StreetArt.ground(pos)
	var was := node.position; var yaw0 := node.rotation.y
	node.position = node.position.lerp(Vector3(pos.x, g, pos.z), k2); node.rotation.y = lerp_angle(node.rotation.y, yaw, k2)
	c.brake.visible = brake
	if dt > 0.0 and key[0] not in ["p", "r"] and was.distance_to(node.position) < 4.0:
		var v := (node.position - was).dot(-node.global_basis.z) / dt; var turn := wrapf(node.rotation.y - yaw0, -PI, PI) / dt
		ride(c, dt, v, clampf(turn * 2.6 / maxf(absf(v), 1.5), -.6, .6), v * turn)
	for i in 2: c.blink[i].visible = blink == i * 2 - 1 and fmod(_t * 1.4 + key.hash() % 10 * .1, 1.0) < .55
	return node

## Wheels turn with the road; the body squats, dives and leans on its springs.
static func ride(c: Dictionary, dt: float, v: float, steer: float, side: float) -> void:
	c.roll = fmod(c.roll - v * dt / .32, TAU); var acc := clampf((v - c.v) / dt, -9.0, 9.0); c.v = lerpf(c.v, v, 1.0 - exp(-10.0 * dt))
	c.tilt = (c.tilt as Vector2).lerp(Vector2(acc * .0045, clampf(-side * .0055, -.05, .05)), 1.0 - exp(-5.0 * dt))
	c.sprung.rotation = Vector3(c.tilt.x, 0, c.tilt.y); Mats.put(c.wheels, "roll", c.roll); Mats.put(c.wheels, "steer", steer)

func human(id: int) -> Human:
	return people[id].h if people.has(id) else null

func update(dt: float, eye: Vector3) -> void:
	_t += dt; _frame += 1; _scan -= dt
	if _scan <= 0.0:
		_scan = .2; _pick(eye); _close.clear()
		for id: int in people: if people[id].h.position.distance_to(eye) < 26.0: _close.append(id)
	wet = sim.weather.rain > .2
	var cam := get_viewport().get_camera_3d(); var fwd := -cam.global_basis.z if cam else Vector3.FORWARD
	for id: int in people:  # who is behind him, or a long way off, can be looked in on less often
		var v: Dictionary = people[id]; var to: Vector3 = v.h.position - eye; var d := to.length(); v.late = v.get("late", 0.0) + dt
		var each := 1 if v.doll != null or id == sim.gripped or id == talking or d < 7.0 else 4 if to.dot(fwd) < -.05 * d else 2 if d > 52.0 else 1
		v.each = each; if (_frame + id) % each == 0: v.go = v.get("go", 0) + 1; _person(id, v, v.late, eye); v.late = 0.0
	_curbs(eye); _rides(eye)
	_traffic(dt, eye)
	_police(dt, eye)

## Months have gone by: nobody is who was standing there.
var _close: Array = []

## A towel under somebody on the sand, and what they brought.
static var _kits := {}
func _kit(n: Npc, v: Dictionary, h: Human) -> void:
	var k := (n.id * 7) % 12
	if not _kits.has(k):
		var s := Shape.new(); var c: Array = [["c8402e", "f0e8d8"], ["2f7fa8", "f0e0a8"], ["e8a838", "a83a4a"], ["3a8f7a", "f4efe0"], ["d86a8a", "4a5aa0"], ["e8e0c8", "3a6a9a"]][k % 6]
		for i in 7: s.box("fabric", Vector3(-.44 + i * .125, .012, -.02), Vector3(.126, .016, 1.86), Shape.tint(c[int(i % 3 == 1)]), "Y")
		if k % 3 == 0: s.box("trimmat", Vector3(.78, .19, .5), Vector3(.52, .34, .32), Shape.tint(["b83a2e", "3a6a9a"][k % 2])); s.box("trimmat", Vector3(.78, .385, .5), Vector3(.54, .06, .34), Shape.tint("ece8dc"))
		if k % 3 == 1: s.box("trimmat", Vector3(.72, .12, .7), Vector3(.44, .20, .12), Shape.tint("2a2a2e")); s.rod("chrome", Vector3(.61, .12, .635), Vector3(.61, .12, .63), .07, .07, 9, Shape.tint("8a8e92")); s.rod("chrome", Vector3(.83, .12, .635), Vector3(.83, .12, .63), .07, .07, 9, Shape.tint("8a8e92")); s.rod("chrome", Vector3(.90, .22, .70), Vector3(1.05, .62, .70), .004, .003, 4, Shape.tint("c8ccd0"))
		if k % 4 == 2: s.box("fabric", Vector3(-.74, .13, .6), Vector3(.34, .26, .20), Shape.tint(c[0])); s.box("trimmat", Vector3(-.72, .035, .1), Vector3(.10, .05, .26), Shape.tint("b08a58")); s.box("trimmat", Vector3(-.60, .035, .06), Vector3(.10, .05, .26), Shape.tint("b08a58"))
		_kits[k] = s.mesh()
	var m := MeshInstance3D.new(); m.mesh = _kits[k]; add_child(m); m.position = Vector3(h.position.x, StreetArt.ground(h.position), h.position.z); m.rotation.y = h.rotation.y; v.kit = m; m.layers = 1

func forget() -> void:
	for id: int in people: if people[id].has("kit"): people[id].kit.queue_free()
	for id: int in people: if people[id].has("sheet"): people[id].sheet.queue_free()
	for id: int in people: people[id].h.queue_free(); people[id].blob.queue_free(); if people[id].doll: people[id].doll = null
	people.clear(); _scan = 0.0

func _pick(eye: Vector3) -> void:
	var feet := sim.player.pos if eye.distance_squared_to(sim.player.pos) < 36.0 else eye; var inside := map.building_at(feet)
	var list := []
	for n in sim.people:
		if n.hidden or n.gone or n.stash != "" or n.act == "away" or skip_place >= 0 and n.place == skip_place: continue
		var d := n.pos.distance_to(eye)
		if d > RANGE: continue
		if n.place >= 0 and n.place != inside and (d > 34.0 or d > 15.0 and absf(n.pos.y - feet.y) > 2.4): continue
		list.append([d - (30.0 if n.id == talking else 0.0), n.id])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var want := {}
	for i in mini(list.size(), MAX_PEOPLE): want[list[i][1]] = true
	for id: int in people.keys():
		if not want.has(id):
			if people[id].has("kit"): people[id].kit.queue_free()
			if people[id].has("sheet"): people[id].sheet.queue_free()
			people[id].h.queue_free(); people[id].blob.queue_free(); people.erase(id)
	var many := people.size() < 4; var made := 0  # nobody yet: a cut, so everybody at once
	for id: int in want:
		if not people.has(id):
			if not many and made >= 3: _scan = .04; break
			made += 1
			var n := sim.people[id]; var h := Human.new(); h.dress(Wardrobe.of(sim, n, Wardrobe.key(sim, n))); add_child(h)
			h.position = Vector3(n.pos.x, _height(n), n.pos.z); h.rotation.y = n.heading; h.animate(.01, 0.0)
			var b := blob(); add_child(b)
			var v := {"h": h, "pos": n.pos, "speed": 0.0, "doll": null, "blob": b, "was": n.down(), "pool": null, "murmur": randf() * 9.0, "off": Vector3.ZERO, "prop": Player.grip(h), "held": "", "dress": Wardrobe.key(sim, n)}; h.habit = id
			people[id] = v
			h.stepped.connect(func(_l: bool) -> void:
				if h.position.distance_to(_ear()) < 16.0: steps += 1; Sound.step(StreetArt.surface(map, h.position), h.position, -15.0 + minf(v.speed, 5.0) * 1.6, sim.weather.wetness))
			if n.down():
				_fall(id, v, Vector3.ZERO)
				for i in 260: v.doll.step(); if v.doll.asleep: break
				v.doll.pose()  # already lying there when he comes into sight

func _ear() -> Vector3:
	var c := get_viewport().get_camera_3d(); return c.global_position if c else Vector3.ZERO

func _height(n: Npc) -> float:
	var y := StreetArt.ground(n.pos)
	if n.place >= 0 and n.spot >= 0 and n.speed < .1:
		var b := map.buildings[n.place]
		if n.spot < b.plan.spots.size() and map.spot_pos(b, n.spot).distance_to(n.pos) < .3:
			var s: Dictionary = b.plan.spots[n.spot]
			if s.t.begins_with("bed") and n.pose == "lie":
				for i: Dictionary in b.plan.items: if i.k == "mattress" and Vector2(i.u - s.u, i.v - s.v).length() < .8: return y + .12
				return y + .36
			if s.t == "seat":
				for i: Dictionary in b.plan.items:
					if i.k == "stool" and absf(i.u - s.u) < .3 and absf(i.v - s.v) < .3: return y + .20
	return y

## Nobody goes from flat to walking. Legs over the side, a while with the face in the hands, and up; and the same thing backwards at night.
func _bedtime(n: Npc, v: Dictionary, h: Human, a: String, dt: float) -> String:
	var lying: bool = v.get("lying", a == "lie"); if n.pose == "lie" and n.act == "sleep" and not lying: a = "lie"  # still sliding in from the walk over
	var up_: bool = lying and a != "lie" and v.has("lie_at"); var down_: bool = not lying and a == "lie" and v.get("up_for", 0.0) > .8 and n.act == "sleep" and n.spot >= 0
	if not v.has("bed_t") and n.alarm == "" and n.has_meta("bed") and (up_ or down_):
		var b := map.buildings[n.get_meta("bed")[0]]; var spot: int = n.get_meta("bed")[1]
		var bed := map.bedside(b, spot, n.pos if lying else h.position) if spot >= 0 and spot < b.plan.spots.size() else {}
		if not bed.is_empty() and h.position.distance_to(bed.c) < 1.9: v.bed = bed; v.bed_t = 0.0; v.bed_up = lying; v.bed_from = [h.position, h.rotation.y]
	v.lying = a == "lie"; v.up_for = 0.0 if a == "lie" else v.get("up_for", 0.0) + dt
	if a == "lie": v.lie_at = h.position
	if not v.has("bed_t"): return a
	if n.alarm != "" or n.down() or v.bed_t > (3.0 if v.bed_up else 2.3) or v.bed_up and n.pos.distance_to(v.bed.floor) > .5: v.erase("bed_t"); return a
	v.bed_t += dt; var t: float = v.bed_t; var g := StreetArt.ground(v.bed.c); var lay := Vector3(v.bed.c.x, g + .36, v.bed.c.z); var seat: Vector3 = v.bed.c + v.bed.side * (v.bed.edge - .20); seat.y = g + .06; var floor_ := Vector3(v.bed.floor.x, g, v.bed.floor.z)
	var out_: float = atan2(-v.bed.side.x, -v.bed.side.z); var act_ := "sit"
	if v.bed_up:
		var k := smoothstep(.6, 1.25, t); var u := smoothstep(2.2, 2.8, t); h.position = lay.lerp(seat, k).lerp(floor_, u); h.rotation.y = lerp_angle(v.bed.yaw, out_, k); act_ = "sit" if t < 2.25 else ""
		if t < .7: h.rise()  # knees up first, then the shoulders
	else:
		var k := smoothstep(.18, .75, t); var u := smoothstep(1.35, 2.2, t); h.position = (v.bed_from[0] as Vector3).lerp(seat, k).lerp(lay, u); h.rotation.y = lerp_angle(lerp_angle(v.bed_from[1], out_, smoothstep(0.0, .45, t)), v.bed.yaw, u); act_ = "" if t < .25 else "sit" if t < 1.45 else "lie"
	if act_ == "lie": h.fold()
	v.speed = 0.0; v.off = Vector3.ZERO; return act_

func shove(id: int, push: Vector3) -> void:
	if people.has(id) and people[id].doll == null: _fall(id, people[id], push)

## Hit, and still up: the head goes the way it was knocked, and he gives half a step if there is anywhere to give it.
func rock(id: int, way: Vector3, by: float, to: Array) -> void:
	if not people.has(id): return
	var v: Dictionary = people[id]; var n := sim.people[id]; v.h.flinch(to[0], to[1]); v.hurt = n.pain() + float(n.wounds.size())
	if n.pose in ["sit", "lie", "eat"] or sim.map.barrier(n.pos, n.pos + way * (by + .3)).walls > 0 or sim.map.building_at(n.pos + way * by) != sim.map.building_at(n.pos): return
	n.pos += Vector3(way.x, 0, way.z) * by

func _fall(id: int, v: Dictionary, push: Vector3) -> void:
	var n := sim.people[id]
	var d := Ragdoll.new(); d.space = get_world_3d().direct_space_state
	var f := Vector3(-sin(v.h.rotation.y), 0, -cos(v.h.rotation.y))
	d.start(v.h, f * v.speed, push if push != Vector3.ZERO else f * .5 + Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4)))
	v.doll = d
	if n.bleed_rate() > .0005: marks.add(1, n.pos, .7, .7, randf() * TAU, .9)

var wet := false
func _person(id: int, v: Dictionary, dt: float, eye: Vector3) -> void:
	var n := sim.people[id]; var h: Human = v.h
	var far := h.position.distance_to(eye)
	var inside := map.indoors(h.position)
	var layer := 2 if inside else 1
	if h.body_mesh.layers != layer: h.body_mesh.layers = layer; h.head_mesh.layers = layer
	h.set_far(far > 17.0); h.visible = far > 2.2 or h.position.distance_to(Vector3(eye.x, h.position.y, eye.z)) > .55 or sim.player.pos.distance_to(h.position) < .5 or eye.y - h.position.y > 2.1
	h.set_blood(clampf(_cut(n) * .55 + (1.0 - n.blood) * .55, 0.0, .72) * (1.0 if Settings.v.gore == 1 else .4))
	var hurt := n.pain() + float(n.wounds.size())
	if hurt > v.get("hurt", hurt): h.flinch()
	v.hurt = hurt
	var gripped := id == sim.gripped and v.doll == null  # held up by someone: no falling yet
	if not gripped: v.erase("was_a")
	if n.down() and not gripped:
		if v.held != "": v.held = ""; v.prop.mesh = null
		if v.has("sheet") and v.sheet.scale.y > .4: v.sheet.scale.y = .32; v.sheet.position += v.sheet.basis.z.normalized() * .22  # dragged down with them
		if v.doll == null: _fall(id, v, Vector3.ZERO); Sound.at("thud", h.position, -6.0)
		v.doll.update(dt); v.blob.visible = false
		if not n.alive and (_frame + id) % 30 == 0:
			var rot := sim.decay(n); v.doll.stiffen(rot.stiff > .45); h.material.set_shader_parameter("gone", rot.gone if Settings.v.gore == 1 else 0.0); v.rot = rot
		h.material.set_shader_parameter("pallor", clampf((1.0 - n.blood) * 1.4, 0.0, .8) if n.alive else lerpf(.45, .85, clampf(sim.clock.seconds - n.died, 0.0, 5400.0) / 5400.0)); h.material.set_shader_parameter("lids", 0.0 if n.alive and v.doll.age < 2.0 else .8)
		if v.doll.asleep or not v.doll.pins.is_empty(): n.pos = CityMap.flat(v.doll.p[2])
		if n.bleed_rate() > .0005 and n.blood > .30 and v.doll.still > .2 and v.doll.pins.is_empty():  # a pool spreads while there is blood to lose
			if v.pool == null: v.pool = marks.add(2, v.doll.p[2], .15, .13, randf() * TAU, 1.0); sim.trace("blood", n.pos, n.incident, .7, {"abo": n.blood_type, "owner": id})
			if v.pool[2] < 1.5: v.pool[2] += dt * n.bleed_rate() * 2.6; v.pool[3] = v.pool[2] * .86
		return
	if v.doll != null:  # got back up
		v.doll = null; v.pool = null; h.skeleton.reset_bone_poses(); h.position = n.pos; h.rise(); h.material.set_shader_parameter("lids", 0.0)
	# The simulation lets people share a point; on screen they step around each other.
	var push := Vector3.ZERO
	if far < 24.0 and n.pose not in ["sit", "eat", "lie"] and not gripped:
		if (v.get("go", 0) + id) % 6 == 0 or not v.has("by"):  # who is near enough to matter, looked up now and then
			var by := []; var at := h.position
			for k: int in _close: if k != id and people.has(k) and absf(people[k].h.position.x - at.x) < 1.6 and absf(people[k].h.position.z - at.z) < 1.6 and absf(people[k].h.position.y - at.y) < 1.6: by.append(k)
			v.by = by
		for k: int in v.by:
			if not people.has(k) or people[k].doll: continue
			var d: Vector3 = h.position - people[k].h.position; d.y = 0.0
			var l := d.length()
			if l < .55: push += (d / l if l > .02 else Vector3(cos(id), 0, sin(id))) * (.55 - l)
	v.off = (v.off + push * dt * 7.0 - v.off * dt * .5).limit_length(.8)
	if n.pose in ["sit", "eat", "lie"]: v.off = v.off.lerp(Vector3.ZERO, 1.0 - exp(-4.0 * dt))
	var want := Vector3(n.pos.x + v.off.x, _height(n), n.pos.z + v.off.z)
	var before := h.position
	if before.distance_to(want) > 6.0: h.position = want; before = want
	else:
		var gap := Vector2(want.x - before.x, want.z - before.z).length()
		var sp: float = 0.0 if n.speed < .02 or n.has_meta("wait") else n.speed
		if n.pose in ["sit", "eat"] and gap < .4: v.sat = .95
		elif v.get("sat", 0.0) > 0.0 and n.alarm == "" and not gripped: v.sat -= dt; sp = 0.0; if v.sat > .12: gap = 0.0  # up first, then away
		# Nobody is at a stroll in one frame, and nobody sets off backwards: turn first, then a slow step, then the pace.
		var calm := n.alarm == ""; var pace := clampf(sp + (gap - .36 if calm else gap - .11) * 2.2, 0.0, 9.0) if sp > 0.0 else minf(sqrt(4.4 * gap) + .04, 9.0 if gap > 1.5 else 2.2)  # half a stride behind the thought, which is the room it takes to stop
		if calm and gap < 3.0 and sp > 0.0: pace = minf(pace, sp * 1.28 + .10)
		if calm and v.speed < .35 and sp > 0.0 and absf(wrapf(n.heading - h.rotation.y, -PI, PI)) > 1.0 and gap < 2.5: pace = 0.0
		v.pace = move_toward(v.get("pace", 0.0), pace, dt * ((2.4 if calm else 8.0) if pace > v.get("pace", 0.0) else 4.5 if calm else 12.0))
		var go_: float = v.pace * dt
		var flat := Vector3(before.x, 0, before.z).move_toward(Vector3(want.x, 0, want.z), go_)
		h.position = Vector3(flat.x, lerpf(before.y, want.y, 1.0 - exp(-10.0 * dt)), flat.z)
	var moved := Vector2(h.position.x - before.x, h.position.z - before.z).length() / maxf(dt, .001)
	v.speed = lerpf(v.speed, moved, 1.0 - exp(-12.0 * dt))
	if v.speed < .06: v.speed = 0.0
	var yaw := n.heading
	if id == talking: yaw = atan2(-(sim.player.pos.x - h.position.x), -(sim.player.pos.z - h.position.z)) if n.pose not in ["sit", "eat"] else yaw
	var off := wrapf(yaw - h.rotation.y, -PI, PI); var by_ := off * (1.0 - exp(-8.0 * dt)); var most := (3.4 if v.speed < .3 else 4.6) * dt if n.alarm == "" else 11.0 * dt
	h.rotation.y += clampf(by_, -most, most)
	if (_frame + id) % 40 == 0 and n.alarm == "" and (far > 24.0 or (h.position - eye).dot(-get_viewport().get_camera_3d().global_basis.z) < -.5):  # nobody is seen changing
		var dk := Wardrobe.key(sim, n); if dk != v.dress: v.dress = dk; h.dress(Wardrobe.of(sim, n, dk))
	h.scared = 1.0 if n.alarm in ["flee", "hide", "freeze", "struggle"] else n.fear * .4
	h.narrow = inside or n.has_meta("chat")
	h.elderly = 1.0 if n.age > 72 else .5 if n.age > 62 else 0.0
	var leg := 0.0; var arm := 0.0
	for w: Dictionary in n.wounds: if w.region == "leg": leg += w.severity
	elif w.region == "arm": arm += w.severity
	h.hurt_leg = minf(leg * 2.0, 1.0); h.hurt_arm = minf(arm * 2.0, 1.0); h.tired = .5 if n.trauma == "impaired" else 0.0
	h.drunk = .6 if n.act in ["bar", "club"] and id % 3 == 0 and sim.clock.hour() < 5.0 else 0.0
	var a: String = "talk" if id == talking and n.pose not in ["sit", "eat"] else {"phone": "phone", "sit": "sit", "eat": "eat", "work": "work", "smoke": "smoke", "lie": "lie", "freeze": "hands_up", "dead": "dead"}.get(n.pose, "")
	a = _habit_of(n, v, a, far)
	h.against = 1.0 if n.has_meta("against") and v.speed == 0.0 and n.alarm == "" and not n.down() and n.path_i >= n.path.size() and id != talking and not n.has_meta("chat") and not gripped else 0.0
	if h.against > 0.0: v.off = v.off.lerp(Vector3.ZERO, 1.0 - exp(-4.0 * dt))
	h.grieving = clampf(n.grief * 1.4, 0.0, 1.0) if n.alarm == "" else 0.0
	if v.speed > .4 and a in ["sit", "eat", "lie", "work", "smoke"]: a = ""
	if n.act == "club" and n.spot >= 0 and a == "" and v.speed == 0.0 and n.place >= 0 and map.buildings[n.place].plan.spots[n.spot].t == "dance":
		h.rotation.y += sin(_t * 3.1 + id) * .5 * dt * 6.0; h.position.y += absf(sin(_t * 6.2 + id)) * .035; a = "work" if id % 3 == 0 else ""
	if gripped: if not v.has("was_a"): v.was_a = a if a in ["sit", "eat", "lie"] else ""
	if gripped: a = v.was_a
	h.ready_hand = n.alarm == "struggle" and not gripped
	if h.ready_hand and v.speed < .5:
		v.jab = v.get("jab", .4) - dt
		if v.jab < 0.0: v.jab = randf_range(.7, 1.5); h.action_time = 0.0
		if h.action_time < h.swing_time: a = "swing"
	a = _bedtime(n, v, h, a, dt)
	h.act(a)
	var held: String = {"phone": "handset", "smoke": "cigarette", "eat": "fork", "sweep": "broom", "mop": "mop", "wipe": "rag"}.get(a, "") if far < 25.0 else ""
	if n.act == "vigil" and n.place < 0 and a == "" and v.speed < .3 and not gripped and h.deed.is_empty() or v.get("candle", false) and n.act == "vigil" and v.speed < .3:
		v.candle = true; held = "candle"; var fw := -h.global_basis.z; var rt := h.global_basis.x; var up_ := h.global_position + Vector3(0, 1.16 * h.height, 0) + fw * .27
		h.deed = {"w": 1.0, "hips": Vector3.ZERO, "lean": .03, "twist": 0.0, "roll": .02 * sin(id * 1.7), "nod": .22 + .10 * sin(id * 2.1), "r": up_ + rt * .05, "l": up_ - rt * .03 - Vector3(0, .05, 0), "lw": 1.0 if id % 3 else 0.0, "rp": Vector3(.6, -1, .2), "lp": Vector3(-.6, -1, .2)}
	elif v.get("candle", false): v.candle = false; h.deed = {}
	if wet and far < 60.0 and not inside and held == "" and h.deed.is_empty() != v.get("brolly", false) and a == "" and v.speed < 2.3 and n.alarm == "" and not gripped and (id * 7 + 3) % 10 in [0, 2, 4, 6, 8]:
		v.brolly = true; held = "newspaper" if (id * 7 + 3) % 10 == 6 else "umbrella%d" % (id % 9 % 4 if id % 3 == 0 else 0); var fw := -h.global_basis.z; var rt := h.global_basis.x; var up_ := h.global_position + Vector3(0, (1.24 if held != "newspaper" else 1.80) * h.height, 0) + fw * (.17 if held != "newspaper" else .02)
		h.deed = {"w": 1.0, "hips": Vector3.ZERO, "lean": .05, "twist": 0.0, "roll": 0.0, "nod": .12, "r": up_ + rt * (.09 if held != "newspaper" else .17), "l": up_ - rt * .17, "lw": 1.0 if held == "newspaper" else 0.0, "rp": Vector3(.7, -1, .1), "lp": Vector3(-.7, -1, .1)}
	elif v.get("brolly", false): v.brolly = false; h.deed = {}
	if held != v.held: v.held = held; v.prop.mesh = Player.prop_mesh(held); v.prop.transform = Transform3D(Basis(Quaternion(Vector3.BACK, PI * .25)), Vector3.ZERO)
	v.prop.layers = layer
	h.look_target = eye if id == talking or (far < 4.5 and n.alarm == "" and (id + int(_t * .3)) % 3 == 0) else Vector3.INF
	if n.act == "watch" and v.speed == 0.0 and above != null and above.last != Vector3.ZERO: h.look_target = above.last; n.heading = lerp_angle(n.heading, atan2(-(above.last.x - n.pos.x), -(above.last.z - n.pos.z)), minf(1.0, dt * 1.5))
	if n.glance > 0.0: n.glance -= dt; h.look_target = sim.player.pos + Vector3(0, 1.6, 0) if n.glance_at == Vector3.INF else n.glance_at + Vector3(0, 1.5, 0)
	elif n.glance_at != Vector3.INF: n.glance_at = Vector3.INF
	if n.has_meta("chat"): var o := sim.people[n.get_meta("chat")]; h.look_target = Vector3(o.pos.x, h.position.y + 1.58, o.pos.z)
	elif n.has_meta("gawk") and v.speed == 0.0 and sim.clock.seconds < n.get_meta("gawk")[0]: h.look_target = sim.people[n.get_meta("gawk")[1]].pos + Vector3(0, .2, 0)
	var every := 1 if far < 22.0 or v.each == 4 else 2 if far < 38.0 or v.each == 2 else 3  # a body the height of a fingernail does not need every frame
	v.lag = v.get("lag", 0.0) + dt
	if v.go % every == 0: h.animate(v.lag, v.speed); v.lag = 0.0
	if held in ["broom", "mop"]:  # both hands on one pole, and the other end on the floor
		var r_: Vector3 = h.hand_right.global_transform * Vector3(-.022, -.083, 0); var l_: Vector3 = h.hand_left.global_transform * Vector3(.022, -.083, 0); var hi: Vector3 = r_ if r_.y > l_.y else l_; var lo: Vector3 = l_ if r_.y > l_.y else r_
		var dir: Vector3 = lo - hi; if dir.length() < .12 or dir.normalized().y > -.45: dir = h.global_basis.z * -.45 + Vector3.DOWN
		dir = dir.normalized(); var tip: Vector3 = hi + dir * ((hi.y - h.position.y - .02) / -dir.y); var x_: Vector3 = dir.cross(h.global_basis.z).normalized(); v.prop.global_transform = Transform3D(Basis(x_, -dir, x_.cross(-dir)), tip)
	if held == "newspaper": v.prop.global_transform = Transform3D(h.global_basis.orthonormalized() * Basis(Vector3.RIGHT, .12), h.global_position + Vector3(0, 1.80 * h.height, 0) - h.global_basis.z * .04)
	elif v.get("brolly", false): v.prop.global_transform = Transform3D(Basis(h.global_basis.x.normalized(), .10 * h.height) * Basis(Vector3.UP, h.rotation.y), h.hand_right.global_transform * Vector3(-.022, -.075, 0))
	if held == "candle": v.prop.global_transform = Transform3D(Basis.IDENTITY, h.hand_right.global_transform * Vector3(-.022, -.075, 0))
	v.blob.visible = far < 26.0 and h.action != "lie"
	v.blob.position = Vector3(h.position.x, StreetArt.ground(h.position) + (.03 if inside else .015), h.position.z)
	if h.bleeding_step(v.speed * dt) and n.bleed_rate() > .0012: marks.add(0, h.position, .5, .5, randf() * TAU, .85)
	if a == "smoke" and far < 14.0 and fx:
		v.puff = v.get("puff", randf() * 3.0) - dt
		if v.puff < 0.0: v.puff = randf_range(2.2, 4.0); fx.burst("smoke", h.position + Vector3(0, 1.58 * h.height, 0) + Vector3(-sin(h.rotation.y), 0, -cos(h.rotation.y)) * .16, Vector3(-sin(h.rotation.y), .5, -cos(h.rotation.y)), .7)
	if not v.has("bed_t"): _covers(n, v, h, inside)
	if n.act == "beach" and v.speed == 0.0 and not v.has("kit") and h.action == "lie": _kit(n, v, h)
	elif v.has("kit") and n.act != "beach": v.kit.queue_free(); v.erase("kit")
	v.murmur -= dt
	if v.murmur < 0.0:
		v.murmur = randf_range(5.0, 16.0)
		if far < 14.0 and n.act in ["bar", "club", "eat", "lobby", "work"] and n.alarm == "": Sound.voice(n.sex, h.position + Vector3(0, 1.6, 0), -14.0)

## Which of the things a body can be doing: the simulation says "at work", the eye wants a broom.
var force := {}  ## id -> action, for pictures
func _habit_of(n: Npc, v: Dictionary, a: String, far: float) -> String:
	if force.has(n.id): return force[n.id]
	if n.has_meta("chat"):
		var o: int = n.get_meta("chat"); var arg := false
		for c: Dictionary in sim.manners.chats: if c.a == n.id or c.b == n.id: arg = c.kind == "argue"
		var lo := mini(n.id, o); var turn := int((_t + lo * 1.7) / (3.5 + lo % 4)); var mine: bool = (turn + int(n.id == lo)) % 2 == 0; v.h.nod = 0.0 if mine or arg else 1.0
		if arg: return "argue" if n.id == lo else "argue_b"
		if mine and far < 13.0 and v.get("turn", -1) != turn: v.turn = turn; Sound.voice(n.sex, v.h.position + Vector3(0, 1.6, 0), -15.0)
		if turn % 7 == 5 and n.social > .5: return "laugh"
		return "talk" if mine else ""
	v.h.nod = 0.0
	var beat := int(_t / 14.0 + n.id * .618)
	if a == "work" and v.speed < .1: return ["work", "work", "sweep", "work", "wipe", "", "mop", "work"][(beat + n.id) % 8]
	if a != "" or v.speed > .1 or n.alarm != "": return a
	if n.has_meta("gawk"): return "cry_low" if n.id % 9 == 0 else a
	if n.act == "funeral": return "cry" if n.grief > .4 or n.id % 6 == 0 else a
	if n.act == "vigil": return a
	if n.grief > .55 and (beat + n.id) % 5 < 2: return "cry" if n.id % 2 else "cry_low"
	if n.place >= 0 and n.act == "home":
		if (beat + n.id) % 11 == 3 and n.unit >= 0: return "sweep"
		if (beat + n.id) % 13 == 6: return "wipe"
	var h := sim.clock.hour(); if (h > 21.5 or h < 7.5) and (beat * 7 + n.id) % 9 == 0 and fmod(_t / 14.0 + n.id * .618, 1.0) < .48: return "yawn"
	return a

## A sheet with somebody under it: up over the hips and legs, down at the edges, rising and falling a little.
static var _cloth: ArrayMesh
static func cloth() -> ArrayMesh:
	if _cloth: return _cloth
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var U := 14; var V := 14; var r := RandomNumberGenerator.new(); r.seed = 5; var at := []
	for j in V + 1:
		for i in U + 1:
			var x := (i / float(U) - .5) * .80; var z := j / float(V) * 1.22; var body := exp(-pow(absf(x) / lerpf(.25, .19, z / 1.22), 3.2)); var y := lerpf(.285, .165, smoothstep(.1, .9, z)) + .07 * exp(-pow((z - 1.09) / .07, 2))  # toes
			y = y * body + .012 + .010 * sin(x * 31.0 + z * 9.0) * (1.0 - body) + .008 * sin(z * 24.0 + x * 13.0) + r.randf_range(-.003, .003); if j == 0: y = maxf(0.0, y - .02)
			at.append(Vector3(x, y, z))
	for j in V:
		for i in U:
			var q := j * (U + 1) + i
			for k: int in [q, q + 1, q + U + 1, q + 1, q + U + 2, q + U + 1]: s.set_smooth_group(0); s.set_uv(Vector2(at[k].x, at[k].z) * 2.0); s.add_vertex(at[k])
	s.generate_normals(); _cloth = s.commit(); return _cloth

func _covers(n: Npc, v: Dictionary, h: Human, inside: bool) -> void:
	var want: bool = inside and h.action == "lie" and n.act == "sleep"
	h.flat = want
	if want and not v.has("sheet"):
		var m := MeshInstance3D.new(); m.mesh = cloth(); m.layers = 2; m.visibility_range_end = 22.0; var c := StandardMaterial3D.new(); c.roughness = 1.0; c.cull_mode = BaseMaterial3D.CULL_DISABLED; c.albedo_color = Color(["b9b4a2", "a8b3b8", "c2ad9c", "b7bda6", "cdc6b4", "9c8f9e"][n.id % 6]); m.material_override = c; add_child(m); v.sheet = m; h.material.set_shader_parameter("lids", .95)
	if v.has("sheet"):
		if not want or n.alarm != "": h.material.set_shader_parameter("lids", 0.0)
		if not want: v.sheet.queue_free(); v.erase("sheet"); return
		var hips := h.skeleton.global_transform * h.skeleton.get_bone_global_pose(Human.HIPS).origin; var feet := h.skeleton.global_transform * (h.skeleton.get_bone_global_pose(Human.FOOT_L).origin + h.skeleton.get_bone_global_pose(Human.FOOT_R).origin) * .5
		var d := feet - hips; d.y = 0.0; if d.length() < .3: return
		d = d.normalized(); v.sheet.transform = Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d).scaled_local(Vector3(1, 1.0 + .035 * sin(_t * 1.3 + n.id), 1)), Vector3(hips.x, hips.y - .115, hips.z) - d * .22)

func _traffic(dt: float, eye: Vector3) -> void:
	var night := sim.clock.daylight() < .4
	var lights := []
	for c: Dictionary in sim.traffic.cars:
		var key := "t%d" % c.id
		if c.pos.distance_to(eye) > 210.0: continue
		var n := car(key, c.type, c.color, c.pos, c.heading, dt, c.brake, c.get("blink", 0) if c.link >= 0 or lanes_left(c) < 32.0 else 0)
		var by: int = c.get("key", -1); if by >= 0 and cars[key].driver: cars[key].driver.visible = not (c.get("still", false) and (by == Police.MEDIC and sim.police.ambulance.medics.size() > 0 or by < sim.police.units.size() and not sim.police.units[by].cops.is_empty())); n.set_meta("dark", by == Shadow.KEY and c.v < .1)
		var f := Vector3(-sin(c.heading), 0, -cos(c.heading))
		if night: lights.append([n.position.distance_to(eye) - (8.0 if (eye - n.position).dot(f) > 0 else 0.0), n])
		if c.brake and c.v > 7.0 and not c.get("skid", false) and sim.weather.wetness > .5: c.skid = true; Sound.at("skid", n.position, -10.0)
	lights.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in 5:
		var on: bool = i < lights.size() and lights[i][0] < 70.0
		headlights[i].visible = on
		if on: headlights[i].global_transform = lights[i][1].global_transform * Transform3D(Basis(Vector3.RIGHT, -.10), Vector3(0, .75, -2.3))
	var near := 1e9; var sp := 0.0
	for c: Dictionary in sim.traffic.cars:
		var d: float = c.pos.distance_to(eye)
		if d < near: near = d; sp = c.v
	var bus := 1e9; var bv := 0.0
	for c: Dictionary in sim.traffic.cars: if c.type == "bus" and c.pos.distance_to(eye) < bus: bus = c.pos.distance_to(eye); bv = c.v
	Sound.bed("bus", "bus_idle", linear_to_db(clampf(8.0 / maxf(bus, 5.0), 0.0, 1.0)) - 6.0 - (14.0 if map.indoors(CityMap.under(eye)) else 0.0) if bus < 90.0 else -80.0, .85 + minf(bv, 12.0) * .055)
	Sound.bed("traffic", "tyres", linear_to_db(clampf(9.0 / maxf(near, 4.0), 0.0, 1.0) * clampf(sp / 12.0, .05, 1.0)) - 12.0 - (14.0 if map.indoors(CityMap.under(eye)) else 0.0) if near < 60.0 else -80.0, .8 + sp * .03)
	for key: String in cars.keys():
		var c: Dictionary = cars[key]
		if key[0] in ["p", "r"]:
			c.seen = _frame; var vis: bool = c.node.position.distance_to(eye) < 200.0
			if c.node.visible != vis: c.node.visible = vis
	for key: String in cars.keys():
		if cars[key].seen < _frame - 2: cars[key].node.queue_free(); cars.erase(key)

func lanes_left(c: Dictionary) -> float: return sim.traffic.lanes[c.lane].len - c.s

func _police(dt: float, eye: Vector3) -> void:
	var b := 0; var loud := 1e9; var at_scene := {}; for u: Dictionary in sim.police.units: at_scene[u.id] = u.state in ["scene", "pursuit"] or u.state == "back" and u.get("after", "") != "patrol"
	var lit := []
	for c: Dictionary in sim.traffic.cars:
		var k: int = c.get("key", -1); if k < 0 or k > Police.MEDIC or c.pos.distance_to(eye) > 240.0: continue
		var hot: bool = c.get("hot", false)
		if hot and not c.get("still", false): loud = minf(loud, c.pos.distance_to(eye))
		if (hot or at_scene.get(k, c.get("still", false) and k == Police.MEDIC)) and cars.has("t%d" % c.id): lit.append([c.pos.distance_to(eye), c])
	lit.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for q: Array in lit:
		if b >= 3: break
		var n: Node3D = cars["t%d" % q[1].id].node; beacons[b].visible = true; beacons[b].position = n.position + Vector3(0, 1.9, 0); beacons[b].light_color = Color(1, .08, .05) if fmod(_t * 2.6 + q[1].id * .3, 1.0) < .5 else Color(.12, .25, 1); b += 1
	for i in range(b, 3): beacons[i].visible = false
	Sound.bed("siren", "siren", clampf(-6.0 - 20.0 * log(maxf(loud, 12.0) / 12.0) / log(10.0), -60.0, -6.0) - (10.0 if map.indoors(CityMap.under(eye)) else 0.0) if loud < 400.0 else -80.0)
	var here := {}
	for u: Dictionary in sim.police.units:
		for k: Dictionary in u.cops: if k.pos.distance_to(eye) < 150.0: var id := "%d/%d" % [u.id, k.i]; here[id] = true; _officer(id, k, u, dt)
	if sim.shadow.on and not sim.shadow.foot.is_empty() and sim.shadow.foot.pos.distance_to(eye) < 150.0: here["tail"] = true; _officer("tail", sim.shadow.foot, {}, dt)
	for k: Dictionary in sim.police.ambulance.medics: if k.pos.distance_to(eye) < 150.0: var id := "m%d" % k.i; here[id] = true; _officer(id, k, {}, dt)
	for id: String in officers.keys(): if not here.has(id): officers[id].queue_free(); officers.erase(id)
	_gurney(); _tape(eye)

func _officer(id: String, k: Dictionary, u: Dictionary, dt: float) -> void:
	var medic := u.is_empty(); var fresh := not officers.has(id)
	if fresh:
		var n: int = k.get("of", 1) * 2 + k.get("i", 0); var h := Human.new(); add_child(h); var look := {"body": "m_cop", "head": "m_cop", "skin": ["d59f7c", "7a4c32", "c48a62", "5a3522", "e0b08e"][n % 5], "top": "c9c2a8", "top2": "3a3a30", "bottom": "2c3a2c", "hair": ["241a14", "4a3422", "15110e"][n % 3], "shoe": "0e0e0e", "height": 1.74 + .03 * (n % 5)}
		if medic: look.merge({"body": "m_tee", "head": ["m_short", "m_mullet", "m_slick", "m_glasses"][n % 4], "top": "e8e6e0", "top2": "e8e6e0", "bottom": "26304a"}, true)
		if id == "tail": look.merge({"body": "m_guayabera", "head": "m_glasses", "top": "a8987a", "top2": "8a7a60", "bottom": "4a4238", "badge": false}, true)
		h.dress(look); h.position = Vector3(k.pos.x, StreetArt.ground(k.pos) if k.pos.y < .5 else k.pos.y, k.pos.z); h.rotation.y = k.heading; officers[id] = h; h.weapon = "hands"; h.set_meta("gun", Player.grip(h)); h.habit = n
		h.stepped.connect(func(_l: bool) -> void: Sound.step(StreetArt.surface(map, h.position), h.position, -10.0, sim.weather.wetness))
	var h: Human = officers[id]; var before := h.position; var on: bool = CityMap.aloft(k.pos) or k.pos.y > .5
	h.position = h.position.lerp(Vector3(k.pos.x, k.pos.y if on else StreetArt.ground(k.pos), k.pos.z), 1.0 - exp(-12.0 * dt)); var v := Vector2(h.position.x - before.x, h.position.z - before.z).length() / maxf(dt, .001); if v > 9.0: v = 0.0
	h.rotation.y = lerp_angle(h.rotation.y, k.heading, 1.0 - exp(-12.0 * dt))
	var layer := 2 if map.indoors(h.position) else 1; h.body_mesh.layers = layer; h.head_mesh.layers = layer
	var drawn: bool = not medic and u.state == "pursuit" and k.get("sees", false); var gun: MeshInstance3D = h.get_meta("gun"); var what := "pistol" if drawn else "flashlight" if not medic and k.act == "" and sim.clock.daylight() < .4 and k.job in ["look", "walk_search", "search", "chase"] else ""
	if gun.get_meta("what", "") != what: gun.set_meta("what", what); gun.mesh = Player.prop_mesh(what) if what != "" else null; h.weapon = "pistol" if drawn else "hands"
	h.ready_hand = drawn; h.aim_pitch = 0.0
	h.act("aim" if drawn and v < .4 else k.act if v < .4 or k.act == "carry" else ""); h.animate(dt, v if v > .06 else 0.0)

## Two rails, four wheels and a sheet.
var _cot: Node3D
func _gurney() -> void:
	var g: Dictionary = sim.police.ambulance.gurney
	if g.is_empty(): if _cot: _cot.visible = false
	if g.is_empty(): return
	if _cot == null:
		var s := Shape.new(); var steel := Shape.tint("a8acae")
		for e: float in [-.28, .28]: s.rod("metal", Vector3(e, .78, -.98), Vector3(e, .78, .98), .018, .018, 6, steel); for z: float in [-.7, .7]: s.rod("metal", Vector3(e, .78, z), Vector3(e, .10, -z * .8), .014, .014, 5, steel); s.rod("trimmat", Vector3(e - .02, .08, z), Vector3(e + .02, .08, z), .08, .08, 9, Shape.tint("1c1c1e"))
		s.box("trimmat", Vector3(0, .82, 0), Vector3(.54, .08, 1.9), Shape.tint("d8d4c8")); _cot = s.node(3); add_child(_cot)
		var c := MeshInstance3D.new(); c.mesh = cloth(); c.scale = Vector3(.8, 1.0, 1.46); c.position = Vector3(0, .80, -.86); var m := StandardMaterial3D.new(); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 1.0; m.albedo_color = Color("dedbd0"); c.material_override = m; _cot.add_child(c)
	_cot.visible = true; _cot.position = Vector3(g.pos.x, StreetArt.ground(g.pos) if g.pos.y < .5 else g.pos.y, g.pos.z); _cot.rotation.y = g.heading

## Yellow tape, a side at a time as somebody walks it round.
var _tapes := {}
func _tape(eye: Vector3) -> void:
	for id: int in sim.police.scenes:
		var s: Dictionary = sim.police.scenes[id]; if s.tape.is_empty() or s.pos.distance_to(eye) > 120.0 or _tapes.has(id) and _tapes[id][1] == s.up: continue
		if _tapes.has(id): _tapes[id][0].queue_free()
		var g := Shape.new(); var yellow := Shape.tint("f0c420"); var n: int = s.tape.size()
		for i in mini(s.up, n): var p: Vector3 = s.tape[i]; g.rod("metal", p, p + Vector3(0, 1.04, 0), .02, .02, 5, Shape.tint("5a5a58")); g.rod("trimmat", p, p + Vector3(0, .05, 0), .14, .12, 8, Shape.tint("26262a"))
		for i in (n if s.up >= n else maxi(s.up - 1, 0)):
			var a: Vector3 = s.tape[i] + Vector3(0, .98, 0); var z: Vector3 = s.tape[(i + 1) % n] + Vector3(0, .98, 0)
			for k in 6:  # it sags, and twists over once or twice
				var t0 := k / 6.0; var t1 := (k + 1) / 6.0; var p := a.lerp(z, t0) - Vector3(0, .5 * t0 * (1.0 - t0), 0); var q := a.lerp(z, t1) - Vector3(0, .5 * t1 * (1.0 - t1), 0); var w := Vector3(0, .038, 0)
				g.quad("trimmat", p - w, q - w, q + w, p + w, yellow); g.quad("trimmat", q - w, p - w, p + w, q + w, yellow)
				if k % 2 == 0: var m := p.lerp(q, .5); var d := (q - p).normalized() * .16; var o := d.cross(Vector3.UP).normalized() * .004; g.quad("trimmat", m - d - w * .5 + o, m + d - w * .5 + o, m + d + w * .5 + o, m - d + w * .5 + o, Shape.tint("1c1c1c")); g.quad("trimmat", m + d - w * .5 - o, m - d - w * .5 - o, m - d + w * .5 - o, m + d + w * .5 - o, Shape.tint("1c1c1c"))
		var node := g.node(); add_child(node); _tapes[id] = [node, s.up]
	for id: int in _tapes.keys(): if not sim.police.scenes.has(id) or sim.police.scenes[id].tape.is_empty(): _tapes[id][0].queue_free(); _tapes.erase(id)

## Nearest standing or fallen person along a view ray. Used for aiming.
func hit_scan(from: Vector3, dir: Vector3, reach: float) -> Dictionary:
	var best := {}; var bd := reach
	for id: int in people:
		var v: Dictionary = people[id]; var h: Human = v.h
		var pts: Array = [[h.position + Vector3(0, .25, 0), h.position + Vector3(0, .85, 0), .17, "leg"], [h.position + Vector3(0, .95, 0), h.position + Vector3(0, 1.45, 0), .23, "torso"], [h.position + Vector3(0, 1.58, 0), h.position + Vector3(0, 1.72, 0), .13, "head"]]
		if h.action in ["sit", "eat"]: for q: Array in pts: q[0] -= Vector3(0, .42, 0); q[1] -= Vector3(0, .42, 0)
		if v.doll: pts = [[v.doll.p[0], v.doll.p[2], .2, "torso"], [v.doll.p[3], v.doll.p[4], .15, "head"]]
		for q: Array in pts:
			var c := Geometry3D.get_closest_points_between_segments(from, from + dir * reach, q[0], q[1])
			if c[0].distance_to(c[1]) < q[2] and from.distance_to(c[0]) < bd: bd = from.distance_to(c[0]); best = {"id": id, "at": c[0], "region": q[3], "dist": bd}
	return best

## How much of what was done to them shows on the cloth: a fist does not do what a blade does.
static func _cut(n: Npc) -> float:
	var o := 0.0; for w: Dictionary in n.wounds: o += float(w.severity) * (.22 if w.type in ["blunt", "fall"] and float(w.severity) < .6 else .6 if w.type in ["blunt", "fall"] else 1.0)
	return minf(1.0, o)
