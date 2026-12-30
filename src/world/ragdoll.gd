class_name Ragdoll
extends RefCounted
## Position-based body: joints are particles, bones are rods. Cannot explode, settles, then sleeps.

const RADIUS := [.12, .11, .12, .07, .10, .06, .045, .04, .06, .045, .04, .08, .06, .05, .08, .06, .05]
var human: Human
var p: Array[Vector3] = []
var o: Array[Vector3] = []
var sticks: Array = []     ## [a, b, length, stiffness, min_only]
var pins := {}
var still := 0.0
var asleep := false
var space: PhysicsDirectSpaceState3D
var _carry := 0.0
var age := 0.0

func start(h: Human, velocity: Vector3, push: Vector3) -> void:
	human = h
	var sk := h.skeleton; var g := sk.global_transform
	for i in Human.BONES.size():
		var q: Vector3 = g * sk.get_bone_global_pose(i).origin
		var kick := push * (1.0 if i in [Human.CHEST, Human.HEAD, Human.NECK] else .35)
		p.append(q); o.append(q - (velocity + kick) / 60.0)
	for i in range(1, Human.BONES.size()): _stick(i, Human.PARENT[i], 1.0)
	var core := [Human.HIPS, Human.SPINE, Human.CHEST, Human.NECK, Human.ARM_L, Human.ARM_R, Human.LEG_L, Human.LEG_R]
	for a in core.size():
		for b in range(a + 1, core.size()): _stick(core[a], core[b], .8)
	_stick(Human.HEAD, Human.CHEST, .5)
	for s in 2:
		var arm := Human.ARM_L if s == 0 else Human.ARM_R; var leg := Human.LEG_L if s == 0 else Human.LEG_R
		sticks.append([arm, arm + 2, .30, .5, true]); sticks.append([leg, leg + 2, .50, .6, true]); sticks.append([Human.CHEST, leg + 1, .42, .4, true]); sticks.append([arm + 2, Human.SPINE, .20, .3, true])
	sticks.append([Human.SHIN_L, Human.SHIN_R, .17, .5, true]); sticks.append([Human.FOOT_L, Human.FOOT_R, .15, .5, true])

func _stick(a: int, b: int, k: float) -> void:
	sticks.append([a, b, p[a].distance_to(p[b]), k, false])

func update(dt: float) -> void:
	if asleep and pins.is_empty(): return
	_carry = minf(_carry + dt, .1)
	while _carry >= 1.0 / 60.0: _carry -= 1.0 / 60.0; step()
	pose()

func step() -> void:
	age += 1.0 / 60.0
	var moved := 0.0
	for i in p.size():
		if pins.has(i): o[i] = p[i]; p[i] = p[i].lerp(pins[i], .35); continue
		var v := (p[i] - o[i]) * .985
		if v.length() > .25: v = v.normalized() * .25
		o[i] = p[i]; p[i] += v + Vector3(0, -9.8 / 3600.0, 0)
	for it in 8:
		for s: Array in sticks:
			var d := p[s[1]] - p[s[0]]; var l := d.length()
			if l < 1e-5 or s[4] and l > s[2]: continue
			var c: Vector3 = d * ((l - s[2]) / l * .5 * s[3])
			var pa := pins.has(s[0]); var pb := pins.has(s[1])
			if not pa: p[s[0]] += c * (2.0 if pb else 1.0)
			if not pb: p[s[1]] -= c * (2.0 if pa else 1.0)
		for i in p.size():
			var floor_y: float = StreetArt.ground(p[i]) + RADIUS[i]
			if p[i].y < floor_y:
				p[i].y = floor_y
				if it == 7:  # friction and no bounce
					var h := p[i] - o[i]; o[i] = Vector3(p[i].x - h.x * .55, p[i].y, p[i].z - h.z * .55)
	if space:
		for i in p.size():
			if o[i].distance_squared_to(p[i]) < 4e-6: continue
			var dir := (p[i] - o[i]).normalized()
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o[i], p[i] + dir * RADIUS[i], 1))
			if hit and hit.normal.y < .7: p[i] = hit.position + hit.normal * (RADIUS[i] + .005); o[i] = p[i]
			elif hit: p[i].y = maxf(p[i].y, hit.position.y + RADIUS[i]); o[i] = o[i].lerp(p[i], .5)
		# A limb caught on the far side of something thin goes back to its own side.
		for i in range(1, p.size()):
			var q: int = Human.PARENT[i]
			if absf(p[i].distance_to(p[q]) - sticks[i - 1][2]) < .03: continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p[q], p[i], 1))
			if hit: p[i] = hit.position + hit.normal * .02 if hit.normal != Vector3.ZERO else p[q]
			p[i] = p[q] + (p[i] - p[q]).limit_length(sticks[i - 1][2]); o[i] = p[i]
	for i in p.size(): moved = maxf(moved, p[i].distance_to(o[i]))
	still = still + 1.0 / 60.0 if moved < .0035 else 0.0
	if (still > .5 or age > 9.0) and pins.is_empty(): asleep = true

func wake() -> void:
	asleep = false; still = 0.0; age = 0.0

func pose() -> void:
	var sk := human.skeleton
	sk.rotation = Vector3.ZERO; sk.position = Vector3.ZERO
	var inv := sk.global_transform.affine_inverse()
	var l: Array[Vector3] = []
	for q in p: l.append(inv * q)
	var g: Array[Quaternion] = []; g.resize(17)
	var hip_up := (l[Human.SPINE] - l[Human.HIPS]).normalized(); var hip_x := (l[Human.LEG_R] - l[Human.LEG_L]).normalized()
	g[0] = _basis(hip_up, hip_x)
	var top := _basis((l[Human.NECK] - l[Human.CHEST]).normalized(), (l[Human.ARM_R] - l[Human.ARM_L]).normalized())
	g[Human.SPINE] = g[0].slerp(top, .5); g[Human.CHEST] = top; g[Human.NECK] = top
	for i: int in [Human.HEAD]: g[i] = _arc(top, Vector3.UP, l[Human.HEAD] - l[Human.NECK])
	for b: int in [Human.ARM_L, Human.ARM_R, Human.LEG_L, Human.LEG_R]:
		var base := top if b in [Human.ARM_L, Human.ARM_R] else g[0]
		g[b] = _arc(base, (Human.JOINT[b + 1] - Human.JOINT[b]).normalized(), l[b + 1] - l[b])
		g[b + 1] = _arc(g[b], (Human.JOINT[b + 2] - Human.JOINT[b + 1]).normalized(), l[b + 2] - l[b + 1])
		g[b + 2] = g[b + 1]
	sk.set_bone_pose_position(0, l[0])
	for i in 17:
		var q: int = Human.PARENT[i]
		sk.set_bone_pose_rotation(i, g[i].normalized() if q < 0 else (g[q].inverse() * g[i]).normalized())

static func _basis(up: Vector3, x: Vector3) -> Quaternion:
	var z := x.cross(up)
	if z.length() < .01: z = Vector3.BACK if absf(up.z) < .9 else Vector3.RIGHT
	z = z.normalized(); return Basis(up.cross(z).normalized(), up, z).orthonormalized().get_rotation_quaternion()

static func _arc(base: Quaternion, rest: Vector3, dir: Vector3) -> Quaternion:
	var from := (base * rest).normalized(); var to := dir.normalized()
	if from.dot(to) < -.9995: return Quaternion((base * Vector3.RIGHT).normalized(), PI) * base
	return Quaternion(from, to) * base

## How far any joint sits below the ground, for tests.
func sunk() -> float:
	var s := 0.0
	for i in p.size(): s = maxf(s, StreetArt.ground(p[i]) - p[i].y)
	return s
