class_name Human
extends Node3D
## A person on screen: generated mesh, shared skeleton and procedural movement.
## Legs are solved from where the feet are planted, so feet cannot slide on straight walks.

const BONES := ["hips", "spine", "chest", "neck", "head", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
	"leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r"]
const PARENT := [-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 0, 14, 15]
const JOINT: Array[Vector3] = [Vector3(0, .95, 0), Vector3(0, 1.08, 0), Vector3(0, 1.24, 0), Vector3(0, 1.48, .015), Vector3(0, 1.56, 0),
	Vector3(-.172, 1.400, .01), Vector3(-.371, 1.201, .01), Vector3(-.548, 1.024, .01),
	Vector3(.172, 1.400, .01), Vector3(.371, 1.201, .01), Vector3(.548, 1.024, .01),
	Vector3(-.092, .92, 0), Vector3(-.100, .50, -.005), Vector3(-.105, .085, .015),
	Vector3(.092, .92, 0), Vector3(.100, .50, -.005), Vector3(.105, .085, .015)]
const HIPS := 0; const SPINE := 1; const CHEST := 2; const NECK := 3; const HEAD := 4
const ARM_L := 5; const FORE_L := 6; const HAND_L := 7; const ARM_R := 8; const FORE_R := 9; const HAND_R := 10
const LEG_L := 11; const SHIN_L := 12; const FOOT_L := 13; const LEG_R := 14; const SHIN_R := 15; const FOOT_R := 16

static var _meshes := {}
static var _skin: Skin

## How the body feels, 0..1 each. They reshape one gait instead of swapping clips.
var tired := 0.0
var drunk := 0.0
var hurt_leg := 0.0
var hurt_arm := 0.0
var scared := 0.0
var elderly := 0.0
var sneaking := 0.0
## Current action: "", sit, sit_car, talk, phone, carry, drag, aim, swing, hands_up, scrub, smoke, lean, lie, eat, work, dead.
var action := ""
var action_time := 0.0
var speed := 0.0
var look_target := Vector3.INF
var height := 1.0
var material: ShaderMaterial
var skeleton: Skeleton3D
var hand_right: BoneAttachment3D
var body_mesh: MeshInstance3D
var head_mesh: MeshInstance3D
var foot_world: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var foot_planted: Array[bool] = [true, true]
signal stepped(left: bool)

var _phase := 0.0
var _time := 0.0
var _global: Array[Quaternion] = []
var _look := Vector2.ZERO
var _blend := {}
var _smooth_speed := 0.0
var _far := false


static func mesh_for(file: String) -> ArrayMesh:
	if _meshes.has(file):
		return _meshes[file]
	var f := FileAccess.open("res://assets/people/%s.mesh.bin" % file, FileAccess.READ)
	assert(f != null, "missing person mesh " + file)
	var count := f.get_32()
	var index_count := f.get_32()
	var pos := f.get_buffer(count * 12).to_float32_array()
	var nor := f.get_buffer(count * 12).to_float32_array()
	var col := f.get_buffer(count * 4)
	var region := f.get_buffer(count * 4).to_float32_array()
	var bone := f.get_buffer(count * 4)
	var weight := f.get_buffer(count * 16).to_float32_array()
	var index := f.get_buffer(index_count * 4).to_int32_array()
	var v := PackedVector3Array(); v.resize(count)
	var n := PackedVector3Array(); n.resize(count)
	var c := PackedColorArray(); c.resize(count)
	var uv := PackedVector2Array(); uv.resize(count)
	var uv2 := PackedVector2Array(); uv2.resize(count)
	var b := PackedInt32Array(); b.resize(count * 4)
	for i in count:
		v[i] = Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
		n[i] = Vector3(nor[i * 3], nor[i * 3 + 1], nor[i * 3 + 2])
		c[i] = Color8(col[i * 4], col[i * 4 + 1], col[i * 4 + 2])
		uv[i] = Vector2(region[i], v[i].y)
		uv2[i] = Vector2(v[i].x, v[i].z)
	for i in count * 4:
		b[i] = bone[i]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_BONES] = b; a[Mesh.ARRAY_WEIGHTS] = weight; a[Mesh.ARRAY_INDEX] = index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(-1, -.3, -1), Vector3(2, 2.4, 2))
	_meshes[file] = m
	return m


func _init() -> void:
	skeleton = Skeleton3D.new()
	add_child(skeleton)
	for i in BONES.size():
		skeleton.add_bone(BONES[i])
		if PARENT[i] >= 0:
			skeleton.set_bone_parent(i, PARENT[i])
		var rest := JOINT[i] - (JOINT[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY, rest))
	skeleton.reset_bone_poses()
	# Arms hang from slightly lower than they were sculpted, which keeps shoulders sloped.
	for bone: int in [ARM_L, ARM_R]:
		var side := -1.0 if bone == ARM_L else 1.0
		skeleton.set_bone_pose_position(bone, JOINT[bone] - JOINT[CHEST] + Vector3(-side * .016, -.030, 0))
	if _skin == null:
		_skin = Skin.new()
		for i in BONES.size():
			_skin.add_bind(i, Transform3D(Basis.IDENTITY, -JOINT[i]))
	_global.resize(BONES.size())
	_global.fill(Quaternion.IDENTITY)
	material = ShaderMaterial.new()
	material.shader = preload("res://shaders/person.gdshader")
	material.set_shader_parameter("noise_tex", preload("res://assets/textures/noise.png"))
	material.set_shader_parameter("cloth", preload("res://assets/textures/fabric.png"))
	body_mesh = MeshInstance3D.new()
	head_mesh = MeshInstance3D.new()
	for m: MeshInstance3D in [body_mesh, head_mesh]:
		m.skin = _skin
		m.material_override = material
		skeleton.add_child(m)
		m.skeleton = m.get_path_to(skeleton)
	hand_right = BoneAttachment3D.new()
	hand_right.bone_name = "hand_r"
	skeleton.add_child(hand_right)


## look: {body, head, skin, top, top2, bottom, hair, shoe, pattern, height}
func dress(look: Dictionary) -> void:
	_look_data = look
	_apply_meshes()
	for key: String in ["skin", "top", "top2", "bottom", "hair", "shoe"]:
		if look.has(key):
			var v: Variant = look[key]
			material.set_shader_parameter(key, v if v is Color else Color(str(v)))
	material.set_shader_parameter("pattern", int(look.get("pattern", 0)))
	height = float(look.get("height", 1.75)) / 1.75
	skeleton.scale = Vector3.ONE * height

var _look_data := {}

func set_far(far: bool) -> void:
	if far != _far:
		_far = far
		_apply_meshes()

func _apply_meshes() -> void:
	var sfx := "_far" if _far else ""
	body_mesh.mesh = mesh_for("body_" + str(_look_data.body) + sfx)
	head_mesh.mesh = mesh_for("head_" + str(_look_data.head) + sfx)


func set_blood(amount: float) -> void:
	material.set_shader_parameter("blood", amount)


func act(name: String) -> void:
	if action != name:
		action = name
		action_time = 0.0


func _weight(key: String, on: bool, delta: float, rate := 7.0) -> float:
	var w: float = move_toward(_blend.get(key, 0.0), 1.0 if on else 0.0, delta * rate)
	_blend[key] = w
	return w * w * (3.0 - 2.0 * w)


## Advance the pose. velocity is ground speed in m/s along the way the body faces.
func animate(delta: float, velocity: float) -> void:
	_time += delta
	action_time += delta
	speed = velocity
	_smooth_speed = lerpf(_smooth_speed, velocity, 1.0 - exp(-10.0 * delta))
	var v := maxf(velocity, 0.0) / height
	var moving := smoothstep(0.05, 0.5, v)
	var run := smoothstep(2.4, 3.8, v)
	var stride := (0.80 + 0.45 * v) * (1.0 - .22 * elderly - .15 * tired * (1.0 - run) - .12 * hurt_leg)
	var duty := lerpf(0.62, 0.36, run) + .05 * elderly
	var before := _phase
	if v > 0.03:
		_phase = fposmod(_phase + v / stride * delta, 1.0)
	else:
		# Standing: ease both feet home by finishing the half step.
		_phase = fposmod(_phase + delta * .0, 1.0)
	var crouch := _weight("sneak", sneaking > .5, delta, 5.0)
	var sway := sin(_time * 1.1) * .012 * (1.0 - moving) + drunk * sin(_time * 1.7) * .07
	var bob := (cos(_phase * TAU * 2.0) * .018 * (1.0 - run) - cos(_phase * TAU * 2.0 + .9) * .035 * run) * moving
	var breath := sin(_time * (1.6 + 2.5 * scared + 2.0 * run)) * (.012 + .012 * scared)
	var hips_pos := JOINT[HIPS] + Vector3(sway + sin(_phase * TAU) * -.018 * moving,
		-.022 - .025 * moving - .02 * run + bob - .20 * crouch - .035 * elderly, 0)

	var sit := _weight("sit", action == "sit" or action == "sit_car" or action == "eat", delta, 3.0)
	var kneel := _weight("scrub", action == "scrub", delta, 4.0)
	var lie := _weight("lie", action == "lie" or action == "dead", delta, 2.2)
	var drag := _weight("drag", action == "drag", delta, 4.0)
	hips_pos.y = lerpf(hips_pos.y, .52, sit)
	hips_pos.y = lerpf(hips_pos.y, .42, kneel)
	hips_pos.y -= .18 * drag

	var lean := .03 + .05 * moving + .16 * run + .22 * crouch + .20 * elderly + .10 * tired + .12 * scared - .10 * sit + .75 * kneel + .55 * drag
	var twist := sin(_phase * TAU) * (.10 + .10 * run) * moving
	_pose(HIPS, Quaternion(Vector3.UP, twist * .6) * Quaternion(Vector3.BACK, sin(_phase * TAU) * .03 * moving + drunk * sin(_time * 1.3) * .06) * Quaternion(Vector3.RIGHT, -lean * .25))
	_pose(SPINE, _global[HIPS] * Quaternion(Vector3.RIGHT, -lean * .4) * Quaternion(Vector3.UP, -twist * .5))
	_pose(CHEST, _global[SPINE] * Quaternion(Vector3.RIGHT, -lean * .45 - breath) * Quaternion(Vector3.UP, -twist * .9))

	# Head keeps level and tracks what matters.
	var want := Vector2.ZERO
	if look_target != Vector3.INF and is_inside_tree():
		var to := skeleton.global_transform.affine_inverse() * look_target - Vector3(0, 1.6, 0)
		want = Vector2(clampf(atan2(-to.x, -to.z), -1.15, 1.15), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -.5, .5))
		if absf(atan2(-to.x, -to.z)) > 2.0:
			want = Vector2.ZERO
	elif velocity < .1:
		want = Vector2(sin(_time * .37 + 2.0) * .35 * (sin(_time * .13) if scared < .5 else 2.0), 0)
	_look = _look.lerp(want, 1.0 - exp(-6.0 * delta))
	var upright := Quaternion(Vector3.RIGHT, -lean * .25 * (1.0 - .6 * elderly))
	_pose(NECK, upright * Quaternion(Vector3.UP, _look.x * .45) * Quaternion(Vector3.RIGHT, _look.y * .4))
	_pose(HEAD, upright * Quaternion(Vector3.UP, _look.x) * Quaternion(Vector3.RIGHT, _look.y - .10 * tired - .12 * scared))

	_arms(delta, moving, run, crouch, sit, kneel, drag)

	for side in 2:
		_leg(side, hips_pos, v, stride, duty, run, moving, crouch, sit, kneel)
	_steps(before, duty, v)

	skeleton.set_bone_pose_position(HIPS, hips_pos)
	for i in BONES.size():
		var p: int = PARENT[i]
		skeleton.set_bone_pose_rotation(i, _global[i] if p < 0 else _global[p].inverse() * _global[i])
	skeleton.rotation.x = lie * PI * .5
	skeleton.position = Vector3(0, .13 * lie, -.85 * lie * height)


func _pose(bone: int, q: Quaternion) -> void:
	_global[bone] = q.normalized()


func _arms(delta: float, moving: float, run: float, crouch: float, sit: float, kneel: float, drag: float) -> void:
	var talk := _weight("talk", action == "talk", delta)
	var phone := _weight("phone", action == "phone", delta)
	var aim := _weight("aim", action == "aim", delta, 9.0)
	var up := _weight("up", action == "hands_up", delta, 5.0)
	var carry := _weight("carry", action == "carry", delta)
	var work := _weight("work", action == "work", delta, 4.0)
	var smoke := _weight("smoke", action == "smoke" or action == "eat", delta, 3.0)
	var drive := _weight("drive", action == "sit_car", delta)
	var swing := 0.0
	if action == "swing":
		var t := clampf(action_time / .55, 0.0, 1.0)
		swing = sin(t * PI)
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var arm := ARM_L if side == 0 else ARM_R
		var phase := sin(_phase * TAU + (0.0 if side == 0 else PI))
		var reach := phase * (.40 + .45 * run) * moving * (1.0 - .8 * crouch) * (1.0 - .5 * elderly)
		var bend := .18 + .25 * moving + 1.35 * run + .5 * crouch + .25 * elderly + .7 * scared
		var out := .06 + .04 * run
		if side == 0 and hurt_arm > .1:
			reach *= .2; bend = lerpf(bend, 1.7, hurt_arm)
		if side == 1:
			var gesture := .5 + .5 * sin(_time * 3.1) * sin(_time * 1.3)
			reach = lerpf(reach, .45 + .15 * gesture, talk); bend = lerpf(bend, 1.2 + .5 * gesture, talk); out = lerpf(out, .25, talk)
			reach = lerpf(reach, .75, phone); bend = lerpf(bend, 2.35, phone); out = lerpf(out, .28, phone)
			var puff := smoothstep(.55, .75, sin(_time * .9))
			reach = lerpf(reach, .3 + .5 * puff, smoke); bend = lerpf(bend, .9 + 1.4 * puff, smoke)
			reach = lerpf(reach, 1.45, aim); bend = lerpf(bend, .10, aim); out = lerpf(out, -.10, aim)
			reach += swing * 1.7; bend = lerpf(bend, 1.1 - swing, clampf(swing * 1.5, 0, 1))
		else:
			reach = lerpf(reach, 1.25, aim); bend = lerpf(bend, .55, aim); out = lerpf(out, -.38, aim)
		reach = lerpf(reach, .55, sit * (1.0 - drive)); bend = lerpf(bend, .75, sit * (1.0 - drive))
		reach = lerpf(reach, .95, drive); bend = lerpf(bend, .60, drive)
		reach = lerpf(reach, .75, carry); bend = lerpf(bend, 1.15, carry); out = lerpf(out, .02, carry)
		reach = lerpf(reach, .85 + .18 * sin(_time * 4.0 + s), work); bend = lerpf(bend, .8, work)
		reach = lerpf(reach, 1.15 + .25 * sin(_time * 7.0) * (1.0 if side == 1 else .1), kneel); bend = lerpf(bend, .25, kneel)
		reach = lerpf(reach, .95, drag); bend = lerpf(bend, .15, drag)
		reach = lerpf(reach, .5, up); out = lerpf(out, 1.75, up); bend = lerpf(bend, 1.7, up)
		var q := _global[CHEST] * Quaternion(Vector3.BACK, s * out) * Quaternion(Vector3.RIGHT, reach)
		# The mesh is sculpted with arms 45 degrees out; bring them down first.
		var down := Quaternion(Vector3.BACK, -s * PI * .25)
		var fore := q * Quaternion(Vector3.RIGHT, bend)
		_pose(arm, q * down)
		_pose(arm + 1, fore * down)
		_pose(arm + 2, fore * Quaternion(Vector3.RIGHT, .08) * down)


func _leg(side: int, hips_pos: Vector3, v: float, stride: float, duty: float, run: float, moving: float, crouch: float, sit: float, kneel: float) -> void:
	var s := -1.0 if side == 0 else 1.0
	var leg := LEG_L if side == 0 else LEG_R
	var ph := fposmod(_phase + (0.0 if side == 0 else .5), 1.0)
	var half := stride * duty * .5
	var z: float
	var lift := 0.0
	var pitch := 0.0
	var planted := ph < duty
	if planted:
		var t := ph / duty
		z = lerpf(-half, half, t)
		pitch = -.30 * (1.0 - smoothstep(0.0, .14, t)) * (1.0 - run) + .75 * smoothstep(.62, 1.0, t)
	else:
		var t := (ph - duty) / (1.0 - duty)
		var e := t * t * (3.0 - 2.0 * t)
		z = lerpf(half, -half, e)
		lift = sin(t * PI) * (.055 + .20 * run) * (1.0 - .5 * elderly) + .05 * run * sin(t * PI)
		pitch = lerpf(.75, -.30 * (1.0 - run), smoothstep(0.0, .8, t))
	var rest := JOINT[leg + 2]
	var limp := hurt_leg * (.5 if side == 1 else 0.0)
	# Heel rises around the ball of the foot, 0.13 m ahead of the ankle.
	var roll := sin(maxf(pitch, 0.0)) * .13 + sin(maxf(-pitch, 0.0)) * .03
	var target := Vector3(rest.x * (1.0 + .5 * drunk + .3 * elderly), rest.y + lift * (1.0 - limp) + roll, z + rest.z)
	var idle := Vector3(rest.x * 1.12, rest.y, rest.z + s * .03)
	target = idle.lerp(target, moving)
	pitch *= moving
	planted = planted or moving < .5
	foot_planted[side] = planted
	if sit > 0.0:
		target = target.lerp(Vector3(rest.x * 1.1, rest.y, -.42 if action != "sit_car" else -.62), sit); pitch *= 1.0 - sit
	if kneel > 0.0:
		target = target.lerp(Vector3(rest.x * 1.4, .10, .36 if side == 0 else -.12), kneel)
		pitch = lerpf(pitch, .9 if side == 0 else 0.0, kneel)
	var hip := hips_pos + _global[HIPS] * (JOINT[leg] - JOINT[HIPS])
	var a := (JOINT[leg + 1] - JOINT[leg]).length()
	var b := (JOINT[leg + 2] - JOINT[leg + 1]).length()
	var to := target - hip
	var d := clampf(to.length(), .12, (a + b) * .9995)
	var dir := to.normalized()
	var pole := Vector3(s * .06, 0, -1)
	var side_axis := (pole - dir * pole.dot(dir)).normalized()
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var knee := hip + dir * along + side_axis * sqrt(maxf(a * a - along * along, 0.0))
	var ankle := hip + dir * d
	_pose(leg, _aim_bone(JOINT[leg + 1] - JOINT[leg], knee - hip, side_axis))
	_pose(leg + 1, _aim_bone(JOINT[leg + 2] - JOINT[leg + 1], ankle - knee, side_axis))
	_pose(leg + 2, Quaternion(Vector3.UP, -s * .12) * Quaternion(Vector3.RIGHT, -pitch))
	foot_world[side] = ankle


static func _aim_bone(rest: Vector3, dir: Vector3, forward: Vector3) -> Quaternion:
	var y0 := -rest.normalized()
	var x0 := y0.cross(Vector3.BACK).normalized()
	var y1 := -dir.normalized()
	var x1 := y1.cross(-forward).normalized()
	var from := Basis(x0, y0, x0.cross(y0))
	var to := Basis(x1, y1, x1.cross(y1))
	return (to * from.inverse()).get_rotation_quaternion()


func _steps(before: float, duty: float, v: float) -> void:
	if v < .1:
		return
	var moved := fposmod(_phase - before, 1.0)
	for side in 2:
		var now := fposmod(_phase + (0.0 if side == 0 else .5), 1.0)
		if now < moved:
			stepped.emit(side == 0)


var _trail := 0.0
## True once per stride-length walked: where a bleeding person leaves a drop.
func bleeding_step(moved: float) -> bool:
	_trail += moved
	if _trail > 1.3: _trail = 0.0; return true
	return false
