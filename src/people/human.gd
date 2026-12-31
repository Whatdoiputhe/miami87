class_name Human
extends Node3D
## A person on screen: generated mesh, shared skeleton, recorded movement (motion.gd) and hands that do things.
## Legs are solved from where the feet are planted, so feet cannot slide on straight walks.

const BONES := ["hips", "spine", "chest", "neck", "head", "arm_l", "fore_l", "hand_l", "arm_r", "fore_r", "hand_r",
	"leg_l", "shin_l", "foot_l", "leg_r", "shin_r", "foot_r", "knuckle_l", "tip_l", "knuckle_r", "tip_r"]
const PARENT := [-1, 0, 1, 2, 3, 2, 5, 6, 2, 8, 9, 0, 11, 12, 0, 14, 15, 7, 17, 10, 19]
const CORE := 17        ## bones that have weight of their own; the rest are fingers
const JOINT: Array[Vector3] = [Vector3(0, .95, 0), Vector3(0, 1.08, 0), Vector3(0, 1.24, 0), Vector3(0, 1.48, .015), Vector3(0, 1.56, 0),
	Vector3(-.172, 1.400, .01), Vector3(-.371, 1.201, .01), Vector3(-.548, 1.024, .01),
	Vector3(.172, 1.400, .01), Vector3(.371, 1.201, .01), Vector3(.548, 1.024, .01),
	Vector3(-.092, .92, 0), Vector3(-.100, .50, -.005), Vector3(-.105, .085, .015),
	Vector3(.092, .92, 0), Vector3(.100, .50, -.005), Vector3(.105, .085, .015),
	Vector3(-.599, .973, .01), Vector3(-.624, .948, .01), Vector3(.599, .973, .01), Vector3(.624, .948, .01)]
const HIPS := 0; const SPINE := 1; const CHEST := 2; const NECK := 3; const HEAD := 4
const ARM_L := 5; const FORE_L := 6; const HAND_L := 7; const ARM_R := 8; const FORE_R := 9; const HAND_R := 10
const LEG_L := 11; const SHIN_L := 12; const FOOT_L := 13; const LEG_R := 14; const SHIN_R := 15; const FOOT_R := 16

static var _meshes := {}
static var _skin: Skin

## How the body feels, 0..1 each. They reshape one gait instead of swapping clips.
var tired := 0.0
var drunk := 0.0
var grieving := 0.0
var nod := 0.0             ## how much the head agrees with whoever is speaking
var hurt_leg := 0.0
var hurt_arm := 0.0
var scared := 0.0
var elderly := 0.0
var flat := false            ## asleep on the back, legs straight, so a sheet can lie over them
var narrow := false          ## no room to shuffle about: only the ways of standing that stay on the spot
var against := 0.0         ## a wall a third of a metre behind, and his weight on it
var sneaking := 0.0
## Current action: "", sit, sit_car, talk, phone, carry, drag, aim, swing, hands_up, scrub, smoke, lean, lie, eat, work, dead.
var action := ""
var weapon := "hands"       ## what the right hand holds; shapes grip and attacks
var swing_time := .55       ## seconds one attack takes
var aim_pitch := 0.0
var kick := 0.0             ## recoil, 0..1
var ready_hand := false     ## weapon held up in view
var habit := 0              ## how this person stands when nothing is happening
var wheel := Vector3(0, 1.0, -.45)
var steer := 0.0
var travel := Vector2(0, -1)  ## direction of movement in body space, for backing up and side steps
var action_time := 0.0
var speed := 0.0
var look_target := Vector3.INF
var height := 1.0
var material: ShaderMaterial
var skeleton: Skeleton3D
var hand_right: BoneAttachment3D; var hand_left: BoneAttachment3D
var body_mesh: MeshInstance3D
var head_mesh: MeshInstance3D
var foot_world: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var foot_planted: Array[bool] = [true, true]
signal stepped(left: bool)

var motion := Motion.new()
var gait := ""            ## this person's own walk; empty picks one by habit
var anchored := false      ## seen through these eyes: the neck stays under the camera however the body moves
var deed := {}             ## two bodies at once, set every frame by deed.gd: hips, lean, twist, roll, nod, and where the hands are (world)
var _deed := {}; var _dw := 0.0
var _shift := Vector3.ZERO
var _wall := 0.0
var _run := 0.0; var _running := false; var _rest: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _real := 0.0           ## how much of the pose is recorded rather than worked out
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
	# Fingers bend at two joints: hand vertices past the knuckles move to their own bones. The thumb stays.
	for i in count:
		for side in 2:
			var hand := HAND_L if side == 0 else HAND_R
			if b[i * 4] != hand or weight[i * 4] < .5: continue
			var q := v[i] - JOINT[hand]; var along := (absf(q.x) - q.y) * .7071 if signf(q.x) == (-1.0 if side == 0 else 1.0) else 0.0
			if along < .064 or q.z < -.047 and along < .1: continue
			var k := 17 + side * 2; var t := smoothstep(.064, .080, along); var u := smoothstep(.100, .114, along)
			b[i * 4] = hand; b[i * 4 + 1] = k; b[i * 4 + 2] = k + 1; b[i * 4 + 3] = 0
			weight[i * 4] = 1.0 - t; weight[i * 4 + 1] = t * (1.0 - u); weight[i * 4 + 2] = t * u; weight[i * 4 + 3] = 0.0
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
		skeleton.set_bone_pose_position(bone, JOINT[bone] - JOINT[CHEST] + Vector3(-side * .021, -.044, 0))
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
	hand_left = BoneAttachment3D.new(); hand_left.bone_name = "hand_l"; skeleton.add_child(hand_left)


## look: {body, head, skin, top, top2, bottom, hair, shoe, pattern, height}
func dress(look: Dictionary) -> void:
	_look_data = look; _skirt = str(look.body) in ["f_dress", "f_heavy"]
	_apply_meshes()
	for key: String in ["skin", "top", "top2", "bottom", "hair", "shoe"]:
		if look.has(key):
			var v: Variant = look[key]
			material.set_shader_parameter(key, v if v is Color else Color(str(v)))
	# A shirt the colour of its wearer looks like no shirt.
	var skin := Color(str(look.get("skin", "c58c6a")))
	for key: String in ["top", "top2", "bottom"]:
		if not look.has(key): continue
		var c := Color(str(look[key])) if not look[key] is Color else look[key] as Color; var hue := absf(c.h - skin.h); hue = minf(hue, 1.0 - hue)
		if absf(c.v - skin.v) < .22 and absf(c.s - skin.s) < .28 and (hue < .07 or c.s < .12 and skin.s < .3): material.set_shader_parameter(key, Color.from_hsv(fposmod(skin.h + .52, 1.0), .35, .85 if skin.v < .7 else .42))
	material.set_shader_parameter("seed", randf() * 50.0)
	material.set_shader_parameter("pattern", int(look.get("pattern", 0)))
	height = float(look.get("height", 1.75)) / 1.75
	skeleton.scale = Vector3.ONE * height

var _look_data := {}
var _skirt := false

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
	var sv := maxf(_smooth_speed, 0.0) / height
	var moving := smoothstep(0.05, 0.6, sv)
	# Nobody half runs: past a certain speed the body changes over, and changes back a little lower.
	_running = sv > (2.2 if _running else 2.6); _run = move_toward(_run, 1.0 if _running else 0.0, delta * 4.5) if _time > delta * 1.5 else 1.0 if _running else 0.0
	var run := _run * _run * (3.0 - 2.0 * _run)
	var yaw_now := global_rotation.y if is_inside_tree() else 0.0
	var turn := clampf(wrapf(yaw_now - _yaw, -PI, PI) / maxf(delta, .001), -6.0, 6.0); _yaw = yaw_now
	_turn = lerpf(_turn, turn, 1.0 - exp(-8.0 * delta))
	_push = lerpf(_push, clampf((velocity - _was) / maxf(delta, .001), -6.0, 6.0), 1.0 - exp(-6.0 * delta)); _was = velocity
	_march = move_toward(_march, 1.0 if v < .1 and absf(_turn) > .7 else 0.0, delta * 5.0)
	_still = 0.0 if v > .05 or action != "" else _still + delta
	_flinch = maxf(0.0, _flinch - delta * 2.4); kick = maxf(0.0, kick - delta * 6.0); _use = maxf(0.0, _use - delta * 1.7)
	var walk := _walk_clip(); var wc: Motion.Clip = Motion.clips[walk]; var rc: Motion.Clip = Motion.clips["run_a" if habit % 2 == 0 else "run_b"]
	var stride := lerpf(wc.stride * clampf(pow(maxf(v, .05) / wc.pace, .5), .35, 1.45), rc.stride * clampf(pow(maxf(v, .05) / rc.pace, .6), .5, 1.6), run)
	var duty := lerpf(0.62, 0.36, run) + .05 * elderly
	var before := _phase
	if v > 0.03:
		_phase = fposmod(_phase + v / stride * delta, 1.0)
	else:
		# Standing: ease both feet home by finishing the half step.
		_phase = fposmod(_phase + delta * 1.5 * _march, 1.0)
	var crouch := _weight("sneak", sneaking > .5, delta, 5.0)
	var sway := sin(_time * 1.1) * .012 * (1.0 - moving) + drunk * sin(_time * 1.7) * .07
	var bob := (cos(_phase * TAU * 2.0) * .018 * (1.0 - run) - cos(_phase * TAU * 2.0 + .9) * .035 * run) * moving
	var breath := sin(_time * (1.6 + 2.5 * scared + 2.0 * run)) * (.012 + .012 * scared)
	# Standing still, the weight rests on one leg and changes over now and then.
	var rest_ := _weight("rest", _still > 1.2 and sneaking < .5 and scared < .5, delta, 1.1)
	_side = lerpf(_side, 1.0 if sin(_time * .21 + habit * 1.7) > 0.0 else -1.0, 1.0 - exp(-1.6 * delta))
	var hip_roll := _side * .055 * rest_
	var hips_pos := JOINT[HIPS] + Vector3(sway + sin(_phase * TAU) * -.018 * moving + _side * .035 * rest_,
		-.004 - .004 * rest_ - .043 * moving - .02 * run + bob - .20 * crouch - .035 * elderly, 0)

	var sit := _weight("sit", action == "sit" or action == "sit_car" or action == "eat", delta, 3.0)
	var kneel := _weight("scrub", action == "scrub", delta, 4.0)
	var lie := _weight("lie", action == "lie" or action == "dead", delta, 2.2)
	var drag := _weight("drag", action == "drag", delta, 4.0)
	_real = move_toward(_real, 0.0 if action in ["scrub", "drag", "sit_car"] or sneaking > .5 else 1.0, delta * 4.0) if _time > delta * 1.5 else 1.0
	var real := _real * _real * (3.0 - 2.0 * _real)
	var seated := action == "sit" or action == "eat"
	if seated and _time <= delta * 1.5: _blend["sit"] = 1.0; sit = 1.0
	if action == "lie" and _time <= delta * 2.5: _blend["lie"] = 1.0; lie = 1.0
	if real > 0.0:
		motion.stay(_stay_clip(seated), habit % 2 == 1 and action not in ["eat", "lie"], delta, habit * .37, moving > .995, _far)
		motion.go(walk, _phase, moving * (1.0 - run), stride / wc.stride, travel); motion.go(rc.name, _phase, moving * run, stride / rc.stride, travel)
	hips_pos.y = lerpf(hips_pos.y, .52, sit)
	hips_pos.y = lerpf(hips_pos.y, .38, kneel)
	var hit := _attack(delta)
	var aim_w := _weight("aim", action == "aim", delta, 7.0)
	_stance = _weight("stance", action == "swing" or action == "aim" or ready_hand, delta, 6.0) * (1.0 - moving) * (1.0 - sit)
	hips_pos += Vector3(0, -.055 * _stance - .03 * absf(hit.y), -.10 * maxf(hit.y, 0.0) + .05 * maxf(-hit.y, 0.0))
	hips_pos.y -= .05 * _flinch
	hips_pos.y -= .18 * drag

	var lean := .03 + .05 * moving + .16 * run + .22 * crouch + .20 * elderly + .10 * tired + .12 * scared - .10 * sit + 1.45 * kneel + .55 * drag
	var fold_ := .55 if _high < 0.0 else lerpf(.95, -.38, clampf(_high, 0.0, 1.0)); var spin := .3 if _high < 0.0 else -_snap * .45
	lean += hit.y * .30 + _flinch * fold_ + clampf(_push * .025, -.12, .14) * (1.0 - sit)
	lean *= lerpf(1.0, -.5, clampf(travel.y, 0.0, 1.0) * moving * (1.0 - drag))
	var twist := sin(_phase * TAU) * (.10 + .10 * run) * moving - hit.x * 1.0 - _flinch * spin
	var bank := clampf(-_turn * sv * .018, -.16, .16)
	_pose(HIPS, Quaternion(Vector3.UP, twist * .6) * Quaternion(Vector3.BACK, sin(_phase * TAU) * .03 * moving + drunk * sin(_time * 1.3) * .06 + hip_roll + bank) * Quaternion(Vector3.RIGHT, -lean * .25))
	_pose(SPINE, _global[HIPS] * Quaternion(Vector3.RIGHT, -lean * .4) * Quaternion(Vector3.BACK, -hip_roll * .9) * Quaternion(Vector3.UP, -twist * .5))
	_pose(CHEST, _global[SPINE] * Quaternion(Vector3.RIGHT, -lean * .45 - breath) * Quaternion(Vector3.BACK, -hip_roll * .7) * Quaternion(Vector3.UP, -twist * .9))

	var jolt := -(_flinch * fold_ * .9 + clampf(_push * .02, -.10, .12) * (1.0 - sit) + .34 * sin(motion.fade * PI) * motion.rise + .10 * scared * moving) - hit.y * .22
	var add := Quaternion(Vector3.RIGHT, jolt) * Quaternion(Vector3.BACK, bank + drunk * sin(_time * 1.3) * .09) * Quaternion(Vector3.UP, -hit.x * .8 - _flinch * spin)
	if real > 0.0:
		var hp := motion.hips + Vector3(drunk * sin(_time * 1.7) * .06, -.05 * _flinch - .05 * _stance - .03 * absf(hit.y), -.10 * maxf(hit.y, 0.0) + .05 * maxf(-hit.y, 0.0))
		for i in 2:  # never let a leg run out of length
			var d := hp + motion.bones[HIPS] * (JOINT[LEG_L + i * 3] - JOINT[HIPS]) - motion.feet[i]; var flat := d.x * d.x + d.z * d.z
			hp.y -= maxf(0.0, d.y - sqrt(maxf(.6948 - flat, .01)))
		hips_pos = hips_pos.lerp(hp, real)
		_pose(HIPS, _global[HIPS].slerp(Quaternion.IDENTITY.slerp(add, .25) * motion.bones[HIPS], real))
		_pose(SPINE, _global[SPINE].slerp(Quaternion.IDENTITY.slerp(add, .6) * motion.bones[SPINE], real))
		_pose(CHEST, _global[CHEST].slerp(add * Quaternion(Vector3.RIGHT, -breath) * motion.bones[CHEST], real))

	_wall = _weight("wall", against > .5 and velocity < .1 and _flinch <= 0.0, delta, 3.5) if _time > delta * 1.5 else against
	if _wall > 0.0:
		hips_pos = hips_pos.lerp(Vector3(.015 * _side, .905, .165), _wall)
		for i in 3: _pose(i, _global[i].slerp(Quaternion(Vector3.UP, .06 * _side) * Quaternion(Vector3.RIGHT, [-.10, .02, .10][i] - breath * float(i == 2)), _wall))
	if not deed.is_empty(): _deed = deed
	_dw = _weight("deed", not deed.is_empty(), delta, 5.0) * (_deed.get("w", 0.0) as float)
	if _dw > 0.0:
		hips_pos += (_deed.hips as Vector3) * _dw
		for i in 3: _pose(i, Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, _deed.twist * [.35, .7, 1.0][i]) * Quaternion(Vector3.RIGHT, -_deed.lean * [.3, .65, 1.0][i]) * Quaternion(Vector3.BACK, _deed.roll * [.4, .7, 1.0][i]), _dw) * _global[i])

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
	var phone_tilt := 0.0
	var upright := Quaternion(Vector3.RIGHT, -lean * .25 * (1.0 - .6 * elderly - .5 * kneel) - .35 * phone_tilt)
	_pose(NECK, upright * Quaternion(Vector3.UP, _look.x * .45) * Quaternion(Vector3.RIGHT, _look.y * .4))
	_pose(HEAD, upright * Quaternion(Vector3.UP, _look.x) * Quaternion(Vector3.RIGHT, _look.y - .10 * tired - .12 * scared))

	if real > 0.0:  # with nothing to look at, the head does what the recorded one did
		var free_ := real * (1.0 - _weight("watch", look_target != Vector3.INF or scared > .5, delta, 3.0))
		var half := Quaternion.IDENTITY.slerp(add, .4)
		_pose(NECK, _global[NECK].slerp(half * motion.bones[NECK], maxf(free_, real * .5))); _pose(HEAD, _global[HEAD].slerp(half * motion.bones[HEAD], free_))

	if nod > .01 or _agree > .01:
		_agree = move_toward(_agree, nod, delta * 2.0); var yes := maxf(0.0, sin(_time * 1.1 + habit)) * sin(_time * 9.0) * .07 * _agree
		_pose(HEAD, Quaternion(Vector3.RIGHT, -yes - .03 * _agree) * _global[HEAD])
	if _flinch > 0.0 and _high >= 0.0:  # the neck goes further than the rest of him
		var hard := _flinch * _flinch * clampf(_high, 0.0, 1.6); _pose(HEAD, Quaternion(Vector3.UP, _snap * .75 * hard) * Quaternion(Vector3.BACK, _snap * .30 * hard) * Quaternion(Vector3.RIGHT, .55 * hard - .5 * _flinch * (1.0 - minf(_high, 1.0))) * _global[HEAD])
	if _dw > 0.0:
		var bow := Quaternion(Vector3.UP, _deed.twist * .5 * _dw) * Quaternion(Vector3.RIGHT, -(_deed.lean * .6 + _deed.nod * .5) * _dw) * Quaternion(Vector3.BACK, _deed.roll * .8 * _dw)
		_pose(NECK, bow * _global[NECK]); _pose(HEAD, Quaternion(Vector3.RIGHT, -_deed.nod * .5 * _dw) * bow * _global[HEAD])
	_shift = Vector3.ZERO
	if anchored: var n := _chest(hips_pos) + _global[CHEST] * (JOINT[NECK] - JOINT[CHEST]); _shift = Vector3(-n.x, 0, .045 - n.z)
	_arms(delta, hips_pos, moving, run, crouch, sit, kneel, drag, hit, aim_w)

	for side in 2:
		_leg(side, hips_pos, v, stride, duty, run, moving, crouch, sit, kneel)
	_steps(before, duty, v)
	if not _far: _face(delta)

	skeleton.set_bone_pose_position(HIPS, hips_pos)
	for i in BONES.size():
		var p: int = PARENT[i]
		skeleton.set_bone_pose_rotation(i, _global[i] if p < 0 else _global[p].inverse() * _global[i])
	skeleton.rotation.x = lie * PI * .5
	skeleton.position = Vector3(0, .13 * lie, -.85 * lie * height) + _shift * height


func _pose(bone: int, q: Quaternion) -> void:
	_global[bone] = q.normalized()


## Something struck this person and they are still standing.
## side is the way the head is knocked, high whether it was the head or the body.
func flinch(side := 0.0, high := -1.0) -> void: _flinch = 1.0; _snap = side; _high = high
var _snap := 0.0; var _high := -1.0

## Get up off the floor instead of appearing on both feet.
## Between lying and sitting there is no standing.
func fold() -> void: _blend["sit"] = 1.0

func rise() -> void: _blend["lie"] = 1.0

var _speaks := 0.0; var _agree := 0.0
func _face(delta: float) -> void:
	var on := 1.0 if action in ["talk", "phone", "argue", "argue_b", "laugh"] and fmod(_time * .23 + habit * .31, 1.0) < .7 else 0.0
	var want := on * maxf(0.0, sin(_time * 13.0) * .5 + sin(_time * 8.3 + 1.0) * .5 + .15)
	if absf(want - _speaks) > .04 or want == 0.0 and _speaks != 0.0: _speaks = want; material.set_shader_parameter("mouth", want)

## A short reach forward: doors, switches, counters, things on the ground.
func use() -> void: _use = 1.0

## A man in a fight does not throw the same one twice running: cross, jab, hook, one to the body, one from underneath.
var blow := 0
const BLOWS := {"hands": ["", "1", "2", "3", "4"], "knife": ["", "1"], "hammer": ["", "1"]}
## [which side the head goes, how high it lands]
const LANDS := {"hands": [1.0, 1.0], "hands1": [-.6, 1.0], "hands2": [-1.0, 1.0], "hands3": [.3, 0.0], "hands4": [.1, 1.6], "knife": [.2, 0.0], "knife1": [.6, .7], "hammer": [.4, 1.0], "hammer1": [1.0, 1.0]}
func throws() -> String: var w: String = weapon if BLOWS.has(weapon) else "hands"; return w + BLOWS[w][blow % BLOWS[w].size()]
const KEYS := {  # time, right hand (from the chest), left hand, twist, drive
	"knife": [[0.0, Vector3(.20, -.06, -.26), Vector3(-.16, .04, -.26), 0.0, 0.0], [.24, Vector3(.30, -.10, .06), Vector3(-.12, .10, -.34), -.55, -.5], [.42, Vector3(.02, .02, -.52), Vector3(-.20, .02, -.10), .55, 1.0], [.58, Vector3(.04, -.02, -.44), Vector3(-.20, .0, -.12), .45, .8], [1.0, Vector3(.20, -.06, -.26), Vector3(-.16, .04, -.26), 0.0, 0.0]],
	"hammer": [[0.0, Vector3(.24, .06, -.22), Vector3(-.16, .02, -.26), 0.0, 0.0], [.27, Vector3(.26, .46, .08), Vector3(-.14, .14, -.36), -.5, -.6], [.42, Vector3(.0, .10, -.50), Vector3(-.22, -.02, -.10), .4, 1.0], [.56, Vector3(-.14, -.20, -.36), Vector3(-.22, -.04, -.08), .55, .9], [1.0, Vector3(.24, .06, -.22), Vector3(-.16, .02, -.26), 0.0, 0.0]],
	"hands": [[0.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0], [.22, Vector3(.20, .16, -.06), Vector3(-.10, .22, -.30), -.45, -.4], [.42, Vector3(.0, .21, -.53), Vector3(-.10, .20, -.20), .55, .8], [.52, Vector3(.02, .20, -.46), Vector3(-.10, .20, -.20), .45, .6], [1.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0]],
	"hands1": [[0.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0], [0.2, Vector3(.12, .19, -.20), Vector3(-.17, .19, -.16), .22, -.2], [0.42, Vector3(.12, .22, -.20), Vector3(-.01, .22, -.53), -.42, .5], [0.52, Vector3(.12, .21, -.21), Vector3(-.03, .21, -.46), -.35, .4], [1.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0]],
	"hands2": [[0.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0], [0.24, Vector3(.11, .22, -.22), Vector3(-.40, .14, -.10), .60, -.3], [0.42, Vector3(.10, .20, -.20), Vector3(.03, .22, -.40), -.75, .5], [0.55, Vector3(.10, .19, -.20), Vector3(.14, .20, -.30), -.80, .4], [1.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0]],
	"hands3": [[0.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0], [0.24, Vector3(.24, -.16, -.04), Vector3(-.10, .22, -.26), -.50, -.1], [0.42, Vector3(.03, -.12, -.48), Vector3(-.09, .22, -.20), .55, 1.15], [0.54, Vector3(.05, -.11, -.42), Vector3(-.09, .22, -.20), .48, .9], [1.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0]],
	"hands4": [[0.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0], [0.25, Vector3(.20, -.24, -.12), Vector3(-.10, .21, -.26), -.35, .7], [0.42, Vector3(.03, .28, -.40), Vector3(-.12, .14, -.18), .35, -.15], [0.56, Vector3(.02, .38, -.32), Vector3(-.12, .14, -.18), .40, -.3], [1.0, Vector3(.11, .20, -.24), Vector3(-.12, .20, -.28), 0.0, 0.0]],
	"knife1": [[0.0, Vector3(.20, -.06, -.26), Vector3(-.16, .04, -.26), 0.0, 0.0], [0.25, Vector3(.26, .38, .04), Vector3(-.14, .16, -.34), -.45, -.5], [0.42, Vector3(.02, .16, -.48), Vector3(-.20, .02, -.12), .45, .9], [0.58, Vector3(-.06, -.06, -.38), Vector3(-.20, .0, -.12), .55, .9], [1.0, Vector3(.20, -.06, -.26), Vector3(-.16, .04, -.26), 0.0, 0.0]],
	"hammer1": [[0.0, Vector3(.24, .06, -.22), Vector3(-.16, .02, -.26), 0.0, 0.0], [0.28, Vector3(.42, .24, .06), Vector3(-.12, .10, -.34), -.75, -.4], [0.42, Vector3(.04, .18, -.48), Vector3(-.24, .0, -.08), .55, .8], [0.58, Vector3(-.26, .08, -.30), Vector3(-.24, .0, -.08), .75, .7], [1.0, Vector3(.24, .06, -.22), Vector3(-.16, .02, -.26), 0.0, 0.0]]}
var _right := Vector3.ZERO; var _left := Vector3.ZERO

## Where an attack is right now. Returns twist and drive; the hands go to _right and _left.
func _attack(delta: float) -> Vector2:
	var w := _weight("swing", action == "swing", delta, 9.0)
	if w <= 0.0: return Vector2.ZERO
	var k: Array = KEYS[throws()]; var t := clampf(action_time / swing_time, 0.0, 1.0) if action == "swing" else 1.0; var i := 0
	while i < k.size() - 2 and t > k[i + 1][0]: i += 1
	var u: float = clampf((t - k[i][0]) / (k[i + 1][0] - k[i][0]), 0.0, 1.0)
	u = u * u if i == 1 else u * u * (3.0 - 2.0 * u)  # the blow itself accelerates
	_right = (k[i][1] as Vector3).lerp(k[i + 1][1], u); _left = (k[i][2] as Vector3).lerp(k[i + 1][2], u)
	return Vector2(lerpf(k[i][3], k[i + 1][3], u), lerpf(k[i][4], k[i + 1][4], u)) * w

## Put a wrist at a point (body space). pole is where the elbow goes; fingers and palm are optional directions.
func _reach(side: int, hips_pos: Vector3, to: Vector3, w: float, pole: Vector3, fingers := Vector3.ZERO, palm := Vector3.ZERO, wrist := 0.0) -> void:
	if w <= .001: return
	var s := -1.0 if side == 0 else 1.0; var arm := ARM_L if side == 0 else ARM_R
	var from := _chest(hips_pos) + _global[CHEST] * (JOINT[arm] - JOINT[CHEST] + Vector3(-s * .021, -.044, 0))
	var d := to - from; var l := clampf(d.length(), .16, .528); var dir := d.normalized()
	var p := (pole - dir * pole.dot(dir)).normalized(); var along := (UPPER * UPPER - LOWER * LOWER + l * l) / (2.0 * l)
	var elbow := dir * along + p * sqrt(maxf(UPPER * UPPER - along * along, 0.0)); var axis := p.cross(dir).normalized()
	var down := Quaternion(Vector3.BACK, -s * PI * .25)
	var bone := func(y: Vector3) -> Quaternion: var o := -y.normalized(); return Basis(axis, o, axis.cross(o)).get_rotation_quaternion()
	var up: Quaternion = bone.call(elbow); var fore: Quaternion = bone.call(dir * l - elbow)
	var hand := fore * Quaternion(Vector3.RIGHT, wrist)
	if fingers != Vector3.ZERO:
		var f := fingers.normalized(); var x := -(palm - f * palm.dot(f)).normalized() * s; hand = Basis(x, -f, x.cross(-f)).get_rotation_quaternion()
		# The forearm rolls half way with the hand, as two bones do.
		var axis_ := (dir * l - elbow).normalized(); var x2 := hand * Vector3.RIGHT; x2 = (x2 - axis_ * x2.dot(axis_)).normalized()
		if x2.length() > .5: fore = Quaternion(axis_, axis.signed_angle_to(x2, axis_) * .55) * fore
	_pose(arm, _global[arm].slerp(up * down, w)); _pose(arm + 1, _global[arm + 1].slerp(fore * down, w)); _pose(arm + 2, _global[arm + 2].slerp(hand * down, w))

const UPPER := .2814
const LOWER := .2503
func _chest(hips_pos: Vector3) -> Vector3:
	return hips_pos + _global[HIPS] * (JOINT[SPINE] - JOINT[HIPS]) + _global[SPINE] * (JOINT[CHEST] - JOINT[SPINE])

func _arms(delta: float, hips_pos: Vector3, moving: float, run: float, crouch: float, sit: float, kneel: float, drag: float, _hit: Vector2, aim: float) -> void:
	var talk := _weight("talk", action == "talk", delta, 4.0)
	var phone := _weight("phone", action == "phone", delta, 3.0)
	var up := _weight("up", action == "hands_up", delta, 5.0)
	var carry := _weight("carry", action == "carry", delta)
	var work := _weight("work", action == "work", delta, 4.0)
	var smoke := _weight("smoke", action == "smoke", delta, 3.0)
	var eat := _weight("eat", action == "eat", delta, 3.0)
	var drive := _weight("drive", action == "sit_car", delta)
	var swing := _weight("swing_", action == "swing", delta, 9.0)
	var ready := _weight("ready", ready_hand and action == "", delta, 5.0)
	var armed := weapon != "hands"
	var chest := _chest(hips_pos); var c := _global[CHEST]; var level := Quaternion(Vector3.UP, c.get_euler().y)
	var head := chest + c * (JOINT[NECK] - JOINT[CHEST]) + _global[NECK] * (JOINT[HEAD] - JOINT[NECK]); var hq := _global[HEAD]
	var idle := _weight("idle", _still > 2.5 and not armed and scared < .4 and (against > .5 or fmod(_time * .045 + habit * .37, 1.0) < .62), delta, 1.4) * (1.0 - moving)
	var curl := [.35 + .5 * run, .35 + .5 * run]
	for side in 2:
		var s := -1.0 if side == 0 else 1.0
		var arm := ARM_L if side == 0 else ARM_R
		var phase := sin(_phase * TAU + (0.0 if side == 0 else PI))
		var hold := armed and side == 1
		var reach := phase * (.40 + .45 * run) * moving * (1.0 - .8 * crouch) * (1.0 - .5 * elderly) * (.45 if hold else 1.0) + .04
		# The forearm lags the upper arm: it folds on the way forward and opens on the way back.
		var bend := .16 + (.22 + .16 * sin(_phase * TAU + (0.0 if side == 0 else PI) - .6)) * moving + 1.30 * run + .5 * crouch + .25 * elderly + .6 * scared * (1.0 - moving)
		var out := .05 + .05 * run
		if side == 0 and hurt_arm > .1: reach *= .2; bend = lerpf(bend, 1.7, hurt_arm)
		var q := c * Quaternion(Vector3.BACK, s * out) * Quaternion(Vector3.RIGHT, reach)
		var down := Quaternion(Vector3.BACK, -s * PI * .25)  # the mesh is sculpted with arms 45 degrees out
		var fore := q * Quaternion(Vector3.UP, s * .25) * Quaternion(Vector3.RIGHT, bend)
		_pose(arm, q * down); _pose(arm + 1, fore * down); _pose(arm + 2, fore * Quaternion(Vector3.RIGHT, .06 + .08 * sin(_phase * TAU + (0.0 if side == 0 else PI) - 1.1) * moving) * down)
		var real := _real * (1.0 - hurt_arm * .9 if side == 0 else 1.0 - .5 * moving if hold else 1.0) * (1.0 - .28 * talk) * (1.0 - _wall)
		if real > 0.0:
			var turn_ := c * (motion.bones[CHEST] as Quaternion).inverse()
			for i in 3: _pose(arm + i, _global[arm + i].slerp(turn_ * motion.bones[arm + i], real))
		var out_dir := Vector3(s, 0, 0)
		if idle > 0.0:
			match habit % 4:
				1: _reach(side, hips_pos, chest + c * (Vector3(.115, .00, -.185) if side == 0 else Vector3(-.12, .035, -.215)), idle, Vector3(s * .8, -1, .1), c * Vector3(-s, .12, .1), c * Vector3(0, 0, 1))  # folded arms
				2: if side == 1 and (_real < .5 or _wall > .5): _reach(side, hips_pos, hips_pos + _global[HIPS] * Vector3(.20, .075, .02), idle, Vector3(1, 0, .7), Vector3(-.5, -.5, -.8), Vector3(-1, 0, .3))  # hand on hip
				3: _reach(side, hips_pos, hips_pos + _global[HIPS] * Vector3(s * .185, -.01, -.05), idle, Vector3(s * .7, 0, 1), Vector3(-s * .25, -1, -.25), Vector3(-s, 0, 0))  # pockets
		if talk * (1.0 - _real) > 0.0:
			var a := maxf(0.0, sin(_time * 1.9 + s * .8) * sin(_time * .7 + habit)) * (1.0 if side == 1 else .75)
			_reach(side, hips_pos, chest + level * Vector3(s * (.15 + .06 * a), -.13 + .17 * a + .02 * sin(_time * 7.0), -.24 - .07 * a), talk * smoothstep(.05, .35, a), Vector3(s * .5, -1, .5), level * Vector3(-s * .25, .35, -1), level * Vector3(-s * .6, .8, 0)); curl[side] = lerpf(curl[side], .15, talk)
		curl[side] = lerpf(curl[side], .22, talk * _real)
		if work > 0.0:
			var t := _time * 2.3 + (0.0 if side == 0 else 2.2)
			_reach(side, hips_pos, chest + level * Vector3(s * .13 + .05 * sin(t), -.17 + .035 * maxf(0.0, sin(t * 1.7)), -.36 + .05 * cos(t)), work, Vector3(s, -.6, .4), level * Vector3(-s * .3, -.25, -1), Vector3.DOWN); curl[side] = lerpf(curl[side], .45, work)
		if sit * (1.0 - _real) > 0.0 and drive < 1.0:
			_reach(side, hips_pos, hips_pos + Vector3(s * .115, .105, -.27), sit * (1.0 - drive) * (1.0 - _real), Vector3(s, -.2, .5), Vector3(-s * .25, -.18, -1), Vector3.DOWN)
		if sit > 0.0 and real > 0.0:  # hands rest on the legs, not in them
			var wrist := chest + c * (JOINT[arm] - JOINT[CHEST] + Vector3(-s * .021, -.044, 0)) + _global[arm] * (JOINT[arm + 1] - JOINT[arm]) + _global[arm + 1] * (JOINT[arm + 2] - JOINT[arm + 1]); var push := Vector3.ZERO
			for k: int in [LEG_L, LEG_R]:
				var a := hips_pos + _global[HIPS] * (JOINT[k] - JOINT[HIPS]); var b := a + (motion.bones[k] as Quaternion) * (JOINT[k + 1] - JOINT[k]); var u := clampf((wrist - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.05)
				var d := wrist - a.lerp(b, u); var room := lerpf(.135, .098, u) + (.055 if _skirt else 0.0) - d.length()
				if room > 0.0 and d.y > -.09: push += (d.normalized() + Vector3(0, 1.2, 0)).normalized() * room
			_rest[side] = _rest[side].lerp(push.limit_length(.16), 1.0 - exp(-7.0 * delta)) if _time > delta * 1.5 else push.limit_length(.16)
			var touch := smoothstep(.0, .05, _rest[side].length())
			if touch > .01: _reach(side, hips_pos, wrist + _rest[side], sit * real * touch, _global[arm] * Vector3(s * .5, 0, 1) + Vector3(s * .4, -.2, .2), _global[arm + 2] * down.inverse() * Vector3(0, -1, 0), _global[arm + 2] * down.inverse() * Vector3(-s, 0, 0))
		if side == 1 and eat > 0.0:
			var bite := smoothstep(.1, .8, sin(_time * 1.1 + habit))
			_reach(side, hips_pos, (chest + Vector3(.10, -.10, -.36)).lerp(head + hq * Vector3(.05, -.02, -.20), bite), eat, Vector3(1, -.8, .2), Vector3(-.45, .2 + .4 * bite, -.8 + .7 * bite), Vector3(-.4, -.6 + .5 * bite, bite * .8)); curl[1] = lerpf(curl[1], .9, eat)
		if drive > 0.0:
			var r := Quaternion(Vector3.RIGHT, -.45) * Quaternion(Vector3.BACK, clampf(steer, -1.5, 1.5)); var rim := wheel + r * Vector3(s * .165, .05, 0)
			_reach(side, hips_pos, rim + Vector3(s * .035, -.035, .075), drive, Vector3(s * .6, -1, 0), Vector3(-s * .45, .35, -.8), Vector3(-s * .7, -.1, -.7)); curl[side] = lerpf(curl[side], 1.25, drive)
		if phone > 0.0 and side == 1:
			_reach(side, hips_pos, head + hq * Vector3(.135, -.035, -.055), phone, Vector3(.8, -1, -.3), hq * Vector3(-.12, .95, .25), hq * Vector3(-1, 0, 0)); curl[1] = lerpf(curl[1], .8, phone)
		if smoke > 0.0 and side == 1:
			var puff := smoothstep(.35, .85, sin(_time * .7 + habit)); var mouth := head + hq * Vector3(.066, -.035, -.180)
			_reach(side, hips_pos, (chest + c * Vector3(.20, -.16, -.20)).lerp(mouth, puff), smoke, Vector3(.7, -1, .2), (c * Vector3(-.2, -.2, -1)).lerp(hq * Vector3(-.6, .75, -.1), puff), (c * Vector3(-1, 0, 0)).lerp(hq * Vector3(0, 0, 1), puff)); curl[1] = lerpf(curl[1], .12, smoke)
		if carry > 0.0: _reach(side, hips_pos, chest + c * Vector3(s * .14, -.10, -.33), carry, Vector3(s * .5, -1, .2), c * Vector3(-s * .2, .1, -1), Vector3(-s * .3, 1, 0))
		if kneel > 0.0:
			var t := _time * 6.0
			var floor_ := Vector3(-.17, .075, -.48) if side == 0 else Vector3(.08 + .11 * sin(t), .075, -.56 + .09 * cos(t))
			_reach(side, hips_pos, floor_, kneel, Vector3(s, .2, .5), Vector3(0, -.1, -1), Vector3.DOWN)
		if drag > 0.0: _reach(side, hips_pos, Vector3(s * .19, .66, -.40), drag, Vector3(s * .6, 0, 1)); curl[side] = lerpf(curl[side], 1.3, drag)
		if ready > 0.0:
			var at := chest + level * (Vector3(.17, .155, -.40) if side == 1 else Vector3(-.16, .06, -.28))
			if weapon == "pistol": at = chest + level * (Vector3(.10, .175, -.40) if side == 1 else Vector3(.02, .13, -.37))
			_reach(side, hips_pos, at + Vector3(0, sin(_time * 1.6) * .006, 0), ready, Vector3(s * .7, -1, .3), level * (Vector3(0, .05, -1) if side == 1 else Vector3(.5, .1, -.85)) if weapon == "pistol" else Vector3.ZERO, level * Vector3(-s, 0, 0))
		if aim > 0.0:
			var tilt := Quaternion(Vector3.RIGHT, aim_pitch + kick * .16); var hold_at := Vector3(.055, 1.555, .02) - _shift
			_reach(side, hips_pos, hold_at + tilt * (Vector3(0, -.03, -.46 + kick * .05) if side == 1 else Vector3(-.065, -.055, -.43 + kick * .05)), aim, Vector3(s * .7, -1, .2), tilt * (Vector3(0, 0, -1) if side == 1 else Vector3(.5, .1, -.85)), tilt * Vector3(-s, 0, 0)); curl[side] = lerpf(curl[side], 1.35, aim)
		if swing > 0.0:
			_reach(side, hips_pos, chest + level * ((_right + (Vector3(.05, .15, 0) if ready_hand else Vector3.ZERO)) if side == 1 else _left), swing, Vector3(s * .8, -.8, .4), Vector3.ZERO, Vector3.ZERO, -.35 if armed and side == 1 else 0.0); curl[side] = lerpf(curl[side], 1.4, swing)
		if up > 0.0: _reach(side, hips_pos, chest + c * Vector3(s * .33, .40, -.06), up, Vector3(s, -.8, .2), Vector3(s * .12, 1, 0), Vector3(0, .1, -1)); curl[side] = lerpf(curl[side], .05, up)
		if _use > 0.0 and side == 1:
			_reach(side, hips_pos, chest + level * Vector3(.10, .02, -.46), sin(minf(_use, 1.0) * PI), Vector3(.6, -1, .2), level * Vector3(-.1, .1, -1), Vector3(-.4, -.9, 0)); curl[1] = lerpf(curl[1], .3, _use)
		if _dw > 0.0 and _deed.has("l" if side == 0 else "r"):
			var key := "l" if side == 0 else "r"; var here := skeleton.global_transform.affine_inverse(); var turn_ := here.basis.orthonormalized(); var fw: Vector3 = turn_ * _deed[key + "f"] if _deed.has(key + "f") else Vector3.ZERO
			_reach(side, hips_pos, here * (_deed[key] as Vector3), clampf(_dw * (_deed.get(key + "w", 1.0) as float), 0.0, 1.0), _deed.get(key + "p", Vector3(s * .8, -.7, .3)), fw, Vector3(-s, 0, 0)); curl[side] = lerpf(curl[side], 1.1, _dw)
		if hold: curl[1] = 1.4
		var h := _global[arm + 2] * down.inverse(); var k := 17 + side * 2
		_pose(k, h * Quaternion(Vector3.BACK, -s * curl[side] * .95) * down); _pose(k + 1, h * Quaternion(Vector3.BACK, -s * curl[side] * 2.0) * down)

var _yaw := 0.0; var _turn := 0.0; var _march := 0.0; var _still := 0.0; var _flinch := 0.0; var _use := 0.0
var _side := 1.0; var _stance := 0.0; var _push := 0.0; var _was := 0.0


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
	pitch *= clampf(-travel.y, .25, 1.0) if travel.y < 0.0 else .25
	var target := Vector3(rest.x * (1.0 + .5 * drunk + .3 * elderly) - travel.x * z * .75, rest.y + lift * (1.0 - limp) + roll, -travel.y * z + rest.z)
	var free := clampf(-_side * s, 0.0, 1.0) * (_blend.get("rest", 0.0) as float)  # the leg the weight is off
	var idle := Vector3(rest.x * (1.12 + .35 * free) , rest.y, rest.z + s * .03 - .07 * free)
	idle = idle.lerp(Vector3(rest.x * 1.45, rest.y, rest.z + s * .17), _stance)
	idle.y += maxf(0.0, sin(ph * TAU)) * .05 * _march
	target = idle.lerp(target, moving)
	pitch *= moving
	planted = planted or moving < .5
	var real := _real * _real * (3.0 - 2.0 * _real)
	target = target.lerp(motion.feet[side].lerp(Vector3(rest.x * 1.45, rest.y, rest.z + s * .17), _stance * .8), real)
	if _wall > 0.0:
		var up := side == habit % 2 and habit % 3 != 1  # one sole flat on the wall, or ankles crossed
		target = target.lerp(Vector3(rest.x * 1.05, .40, .225) if up else Vector3(rest.x * (1.1 if habit % 3 != 1 else 1.0 if side == 0 else -.35), rest.y, -.12 if habit % 3 != 1 or side == 0 else -.22), _wall)
		pitch = lerpf(pitch, 1.25 if up else 0.0, _wall)
	foot_planted[side] = planted
	if sit > 0.0:
		target = target.lerp(Vector3(rest.x * 1.1, rest.y, -.42 if action != "sit_car" else -.62), sit * (1.0 - real)); pitch *= 1.0 - sit
	if kneel > 0.0:
		target = target.lerp(Vector3(rest.x * 1.4, .10, .40), kneel)
		pitch = lerpf(pitch, 1.1, kneel)
	var hip := hips_pos + _global[HIPS] * (JOINT[leg] - JOINT[HIPS])
	var a := (JOINT[leg + 1] - JOINT[leg]).length()
	var b := (JOINT[leg + 2] - JOINT[leg + 1]).length()
	var to := target - hip
	var d := clampf(to.length(), .12, (a + b) * .9995)
	var dir := to.normalized()
	var pole := Vector3(s * .06, 0, -1)
	if real > 0.0: pole = pole.lerp(motion.bones[leg] * Vector3(0, 0, -1), real)
	var side_axis := (pole - dir * pole.dot(dir)).normalized()
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var knee := hip + dir * along + side_axis * sqrt(maxf(a * a - along * along, 0.0))
	var ankle := hip + dir * d
	_pose(leg, _aim_bone(JOINT[leg + 1] - JOINT[leg], knee - hip, side_axis))
	_pose(leg + 1, _aim_bone(JOINT[leg + 2] - JOINT[leg + 1], ankle - knee, side_axis))
	_pose(leg + 2, Quaternion(Vector3.UP, -s * (.12 + .15 * _stance)) * Quaternion(Vector3.RIGHT, -pitch))
	if real > 0.0: _pose(leg + 2, _global[leg + 2].slerp(motion.bones[leg + 2], real * (1.0 - _stance * .6) * (1.0 - _wall)))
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

## Which recording suits this body right now.
func _walk_clip() -> String:
	if hurt_leg > .25: return "walk_limp"
	if action == "carry": return "walk_carry"
	if grieving > .5 and scared < .5: return "walk_sad"
	if scared > .6: return "walk_scared"
	if elderly > .7: return "walk_old"
	if drunk > .5: return "walk_drunk"
	if drunk > .3 or tired > .55 or elderly > .3: return "walk_low"
	return gait if gait != "" else Motion.WALK[habit % Motion.WALK.size()]

func _stay_clip(seated: bool) -> String:
	if action == "lie" or action == "dead": return "lie_knees" if habit % 2 == 0 and action == "lie" and not flat else "lie_back"
	var shift := int(_time / (24.0 + habit % 13) + habit * .61)  # people do not hold one pose all evening
	if action == "eat": return Motion.EAT[(habit + shift) % Motion.EAT.size()]
	if seated and grieving > .5: return "sit_head"
	if seated: return Motion.SIT_SKIRT[(habit + shift) % Motion.SIT_SKIRT.size()] if _skirt else Motion.SIT[(habit + shift) % Motion.SIT.size()]
	if action == "talk": return "talk_a" if (habit + shift) % 2 == 0 else "talk_b"
	if action in Motion.WHOLE: return Motion.WHOLE[action]
	if weapon != "hands" or not deed.is_empty(): return "calm_stand_rest"
	if scared > .5: return "stand_scared" if (habit + shift) % 3 else Motion.STAND[[0, 2, 4][habit % 3]]  # only somebody frightened walks up and down
	if narrow or against > .5: return Motion.STILL[(habit + shift) % Motion.STILL.size()]
	return Motion.CALM[(habit + shift) % Motion.CALM.size()]
