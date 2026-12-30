class_name Marks
extends MultiMeshInstance3D
## Draws sim.marks: [kind, position, size x, size z, yaw, time, seed, strength, indoors]. The data lives in the simulation so it saves and ages.

const MAX := 700
var sim: CitySim
var _shown := -1
var _t := 0.0

func setup(s: CitySim) -> void:
	sim = s
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_custom_data = true
	var q := PlaneMesh.new(); q.size = Vector2.ONE; var m := ShaderMaterial.new(); m.shader = preload("res://shaders/blood.gdshader"); m.set_shader_parameter("noise_tex", preload("res://assets/textures/noise.png")); m.render_priority = 1; q.material = m
	multimesh.mesh = q; multimesh.instance_count = MAX; cast_shadow = SHADOW_CASTING_SETTING_OFF; layers = 3; custom_aabb = AABB(Vector3(-250, -5, -60), Vector3(460, 12, 480))
	refresh()

func add(kind: int, pos: Vector3, sx: float, sz: float, yaw := 0.0, strength := 1.0) -> Array:
	var inside := sim.map.building_at(pos) >= 0
	var m := [kind, Vector3(pos.x, StreetArt.ground(pos) + (.022 if inside else .012), pos.z), sx, sz, yaw, sim.clock.seconds, randf(), strength, inside]
	sim.marks.append(m)
	if sim.marks.size() > MAX: sim.marks.pop_front()
	return m

## On a wall: 6 spatter with runs, 7 a bullet hole.
func wall(kind: int, pos: Vector3, n: Vector3, size: float, strength := 1.0) -> void:
	sim.marks.append([kind, pos + n * .012, size, size * (1.25 if kind == 6 else 1.0), atan2(n.x, n.z), sim.clock.seconds, randf(), strength, sim.map.building_at(pos + n * .3) >= 0])
	if sim.marks.size() > MAX: sim.marks.pop_front()

func refresh() -> void:
	var n := mini(sim.marks.size(), MAX); multimesh.visible_instance_count = n
	for i in n:
		var m: Array = sim.marks[i]
		if m[0] >= 6: var up := Basis(Vector3.UP, m[4]); multimesh.set_instance_transform(i, Transform3D(Basis(up.x * m[2], up.z, Vector3.DOWN * m[3]), m[1] + up.z * .0004 * (i % 12)))
		else: multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, m[4]).scaled_local(Vector3(m[2], 1, m[3])), m[1] + Vector3(0, .0004 * (i % 12), 0)))
		var age := clampf((sim.clock.seconds - m[5]) / (3600.0 * 5.0), 0.0, 1.0)
		multimesh.set_instance_custom_data(i, Color(m[0], m[6], age, m[7]))

func _process(dt: float) -> void:
	_t += dt
	if sim and _t > .1: _t = 0.0; refresh()

## Strength of blood close to a point.
func near(p: Vector3, r: float) -> float:
	var s := 0.0
	for m: Array in sim.marks: if m[0] != 7 and Vector2(m[1].x - p.x, m[1].z - p.z).length() < r + m[2] * .4: s += m[7]
	return s

func scrub(p: Vector3, r: float, amount: float) -> bool:
	var any := false
	for i in range(sim.marks.size() - 1, -1, -1):
		var m: Array = sim.marks[i]
		if m[0] != 7 and Vector2(m[1].x - p.x, m[1].z - p.z).length() < r + m[2] * .4:
			m[7] -= amount; any = true
			if m[7] <= .04: sim.marks.remove_at(i)
	if any:
		for t: Dictionary in sim.traces: if t.type in ["blood", "footprint"] and t.pos.distance_to(p) < 3.0: t.quality *= 1.0 - amount * .5
	return any
