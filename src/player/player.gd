class_name Player
extends CharacterBody3D
## The body you live in: on foot in third or first person, and behind the wheel.

signal struck(result: Dictionary, who: int)
signal fired
signal crashed(speed: float)
var fx: Fx

var sim: CitySim
var st: PlayerState
var world: World
var actors: Actors
var human := Human.new()
var cam := Camera3D.new()
var torch := SpotLight3D.new()
var first := false
var yaw := 0.0
var pitch := -.08
var control := true       ## false while a menu or scene has the floor
var driving := false
var car: Node3D
var car_v := 0.0
var car_steer := 0.0
var car_on := false
var wheel_node: MeshInstance3D
var lamp := SpotLight3D.new()
var swing_t := -1.0
var recoil := 0.0
var last_crash := ""
var _cool := 0.0
var _hit := false
var _boom := 2.4
var _bob := 0.0
var _shape := CollisionShape3D.new()
var _prop: MeshInstance3D
var _prop_name := ""
var _blob: MeshInstance3D
var _shoe_steps := 0
var _breath := 0.0
var _needles: Array[MeshInstance3D] = []
var sprung: Node3D
var _brake: MeshInstance3D
var _ride := {}
var _car_shape: BoxShape3D
var _car_art: Dictionary

func setup(s: CitySim, w: World, a: Actors) -> void:
	sim = s; st = s.player; world = w; actors = a
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING; collision_layer = 2; collision_mask = 1
	var c := CapsuleShape3D.new(); c.radius = .27; c.height = 1.5; _shape.shape = c; _shape.position.y = .95; add_child(_shape)
	add_child(human); human.dress(st.look()); human.stepped.connect(_step)
	cam.near = .05; cam.far = 700.0; cam.top_level = true; add_child(cam); cam.make_current()
	torch.spot_range = 17.0; torch.spot_angle = 27.0; torch.spot_attenuation = .8; torch.light_energy = 4.5; torch.light_color = Color(1, .93, .76); torch.visible = false; torch.top_level = true; torch.light_cull_mask = 3; add_child(torch)
	_blob = a.blob(); add_child(_blob); _blob.position.y = .02
	_prop = grip(human); add_child(held); held.setup(self)
	car = Node3D.new(); world.add_child(car); paint_car()
	lamp.spot_range = 34.0; lamp.spot_angle = 36.0; lamp.light_energy = 7.0; lamp.light_color = Color(1, .88, .66); lamp.position = Vector3(0, .75, -2.4); lamp.rotation.x = -.09; lamp.visible = false; lamp.light_cull_mask = 1; car.add_child(lamp)
	place(st.pos, st.heading)
	car.position = Vector3(st.car_pos.x, StreetArt.ground(st.car_pos), st.car_pos.z); car.rotation.y = st.car_heading

func paint_car() -> void:
	for c in car.get_children(): if c != lamp: c.queue_free()
	_car_art = CarArt.meshes(st.car_type, st.car_color); _how = Motor.drive(st.car_type)
	sprung = Node3D.new(); car.add_child(sprung); var wh := MeshInstance3D.new(); wh.mesh = _car_art.wheels; Mats.own(wh); car.add_child(wh)
	var b := MeshInstance3D.new(); b.mesh = _car_art.body; sprung.add_child(b); _ride = {"sprung": sprung, "wheels": wh, "roll": 0.0, "v": 0.0, "tilt": Vector2.ZERO, "body": b}; Mats.own(b); Mats.put(b, "power", 0.0); Mats.put(b, "dent", st.car_damage)
	var k := MeshInstance3D.new(); k.mesh = _car_art.brake; k.name = "Brake"; k.visible = false; sprung.add_child(k); _brake = k
	wheel_node = MeshInstance3D.new(); wheel_node.mesh = CarArt.steering(); wheel_node.position = _car_art.wheel; wheel_node.rotation.x = -.45; sprung.add_child(wheel_node)
	_needles = []
	for x: float in [-.5, -.3]: var m := MeshInstance3D.new(); m.mesh = CarArt.needle(); m.position = _car_art.dash + Vector3(x, 0, 0); sprung.add_child(m); _needles.append(m)
	var s := StaticBody3D.new(); s.name = "Hull"; s.collision_layer = 1; var cs := CollisionShape3D.new(); _car_shape = BoxShape3D.new(); _car_shape.size = _car_art.size * Vector3(.96, .85, .97); cs.shape = _car_shape; cs.position.y = _car_art.roof * .5; s.add_child(cs); car.add_child(s)

func place(p: Vector3, h: float) -> void:
	position = Vector3(p.x, StreetArt.ground(p), p.z); yaw = h; human.rotation.y = h; st.pos = CityMap.flat(position); st.heading = h

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func look_dir() -> Vector3:
	return -cam.global_basis.z

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and control:
		var k: float = .0022 * Settings.v.sens * (.6 if Input.is_action_pressed("aim") else 1.0)
		yaw -= e.relative.x * k; pitch = clampf(pitch - e.relative.y * k * (-1.0 if Settings.v.invert else 1.0), -1.25, 1.2)

func tick(dt: float) -> void:
	_cool = maxf(0.0, _cool - dt); recoil = lerpf(recoil, 0.0, 1.0 - exp(-9.0 * dt))
	if control:
		var j := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if j.length() > .15: yaw -= j.x * 2.6 * dt * Settings.v.sens; pitch = clampf(pitch - j.y * 1.9 * dt * Settings.v.sens, -1.25, 1.2)
		if Input.is_action_just_pressed("view"): first = not first
		if Input.is_action_just_pressed("light") and not driving: torch.visible = not torch.visible; Sound.ui("tick", -8.0)
	if deed: deed.step(dt)
	elif driving: _drive(dt)
	else: _walk(dt)
	held.tick(dt); _camera(dt)
	_body(dt)

func _walk(dt: float) -> void:
	var i := Input.get_vector("left", "right", "forward", "back") if control else Vector2.ZERO
	var f := forward(); var r := Vector3(-f.z, 0, f.x)
	var want := (f * -i.y + r * i.x)
	var aiming := control and Input.is_action_pressed("aim") and st.weapon != "hands" and st.dragging < 0
	st.sneaking = control and Input.is_action_pressed("sneak")
	var hurt := 0.0
	for w: Dictionary in st.wounds: hurt += w.severity * (1.0 if w.region == "leg" else .3)
	st.running = control and Input.is_action_pressed("run") and i.length() > .3 and st.stamina > .06 and st.dragging < 0 and not aiming and not st.sneaking and hurt < .55 and not held.still()
	var top := 5.3 if st.running else .85 if st.sneaking else 1.1 if aiming else 1.55
	if st.dragging >= 0: top = .75
	top *= clampf(1.0 - hurt * .7, .35, 1.0) * lerpf(1.0, .8, st.fatigue) * lerpf(.75, 1.0, smoothstep(.45, .8, st.blood_level))
	top *= held.slow()
	if swing_t > .32: top *= .4  # a lunge carries, then costs
	var goal := want.limit_length(1.0) * top
	velocity = velocity.lerp(goal, 1.0 - exp(-(10.0 if goal.length() > .1 else 14.0) * dt)); velocity.y = 0.0
	# People are solid, but they give a little, and on a flight barely wide enough for one they turn their shoulders and let each other by.
	var stair := sim.map.on_stair(position); var wide := .52 if not stair else .24
	for id: int in actors.people:
		var v: Dictionary = actors.people[id]
		if v.doll or id == st.dragging: continue
		var d: Vector3 = position - v.h.position; if absf(d.y) > 1.6: continue  # on another floor
		d.y = 0
		if d.length() < wide and d.length() > .001:
			var off := d.normalized() * (wide - d.length()) * 9.0; if stair and want.length() > .1: off -= want.normalized() * minf(0.0, off.dot(want.normalized()))  # past him, not back down
			velocity += off
		if d.length() < .62 and want.length() > .3 and want.normalized().dot(-d.normalized()) > .3: _excuse(sim.people[id], want.normalized(), dt)
	move_and_slide()
	position.y = StreetArt.ground(position)
	st.speed = Vector2(get_real_velocity().x, get_real_velocity().z).length()
	if st.speed < .05: st.speed = 0.0
	st.pos = CityMap.flat(position)
	var face := yaw if aiming or first or swing_t >= 0.0 else atan2(-velocity.x, -velocity.z) if st.speed > .15 and want.length() > .1 else human.rotation.y
	if st.dragging >= 0 and st.speed > .1: face = atan2(velocity.x, velocity.z)
	human.rotation.y = lerp_angle(human.rotation.y, face, 1.0 - exp(-(16.0 if first or aiming else 9.0) * dt))
	st.heading = human.rotation.y
	if control: _fight(dt, aiming)
	_drag()

## Somebody standing in the way shuffles aside, as people do.
func _excuse(n: Npc, way: Vector3, dt: float) -> void:
	if n.down() or n.speed > .2 or n.pose in ["sit", "lie", "eat"] or n.id == sim.held or n.alarm != "": return
	var side := Vector3(-way.z, 0, way.x); if side.dot(n.pos - position) < 0.0: side = -side
	for s: Vector3 in [side, -side, way]:
		if sim.map.barrier(n.pos, n.pos + s * .7).walls == 0 and sim.map.building_at(n.pos + s * .5) == sim.map.building_at(n.pos): n.pos += s * dt * 1.1; return

func _fight(dt: float, aiming: bool) -> void:
	var w: Dictionary = PlayerState.WEAPONS[st.weapon]
	st.weapon_out = st.weapon != "hands"
	if swing_t >= 0.0:
		swing_t += dt
		if not _hit and swing_t > w.time * .42: _hit = true; _land()
		if swing_t > w.time: swing_t = -1.0
		return
	if st.dragging >= 0 or not Input.is_action_just_pressed("attack") or _cool > 0.0: return
	if held.what() != "" and st.hand != "": held.use(); return
	if st.weapon == "pistol":
		if not aiming and not first: return
		_cool = w.time
		if st.rounds <= 0: Sound.ui("dry_fire", -6.0); return
		st.rounds -= 1; recoil = .09; human.kick = 1.0; fired.emit()
		Sound.at("gunshot", position + Vector3(0, 1.4, 0), 9.0, 1.0, 26.0)
		var spread := (.006 + st.speed * .008 + st.stress * .016 + (1.0 - st.stamina) * .012) * (1.0 if aiming else 2.4)
		var d := (look_dir() + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spread).normalized()
		var hit := actors.hit_scan(cam.global_position, d, 60.0)
		var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + d * 60.0, 1))
		if hit and wall and cam.global_position.distance_to(wall.position) < hit.dist: hit = {}
		fx.flash(_prop.global_transform * Vector3(-.022, -.29, -.05) if human.visible else cam.global_position + d * .5, d)
		if hit: fx.wound(hit.at, d, .8, actors.marks)
		elif wall: fx.burst("dust", wall.position, wall.normal, .8); actors.marks.wall(7, wall.position, wall.normal, .05) if absf(wall.normal.y) < .3 and not (wall.collider as Node).get_parent().get_parent() is Actors else null
		if hit: struck.emit(sim.attack(hit.id, "pistol", 1.0, hit.region), hit.id); actors.shove(hit.id, d * 1.6) if sim.people[hit.id].down() else null
		else: sim.disturb("gunshot", st.pos, 155.0, -1, true, -1)
	else:
		if st.stamina < .08: return
		swing_t = 0.0; _hit = false; st.stamina = maxf(0.0, st.stamina - w.tire * 1.6)
		human.act("swing"); human.blow = _next_blow(); human.action_time = 0.0; human.swing_time = w.time
		Sound.at("whoosh", position + Vector3(0, 1.3, 0), -8.0)

var _combo := 0
## One, two, and then whatever is open. Going for somebody on the ground is always down at them.
func _next_blow() -> int:
	_combo += 1; if st.weapon != "hands": return _combo
	return [1, 0, 2, 0, 3, 2, 4][_combo % 7]

func _land() -> void:
	var w: Dictionary = PlayerState.WEAPONS[st.weapon]; var best := -1; var bd := 1e9
	for id: int in actors.people:
		var v: Dictionary = actors.people[id]; var p: Vector3 = v.doll.p[2] if v.doll else v.h.position
		var d := p - position; if absf(v.h.position.y - position.y) > 1.6: continue
		d.y = 0; var l := d.length()
		if l < w.reach + .15 and (d.normalized().dot(forward()) > .55 or l < .5) and l < bd: bd = l; best = id
	if best < 0: return
	var res := sim.attack(best, st.weapon, 1.0)
	if not res.hit: return
	var n := sim.people[best]; var at: Vector3 = actors.people[best].h.position + Vector3(0, 1.2, 0)
	Sound.at("stab" if st.weapon == "knife" else "hit", at, -2.0)
	if st.weapon != "hands" or res.get("severity", 0.0) > .15: actors.marks.add(0, n.pos + forward() * .4, .9, .9, randf() * TAU, .9)
	if st.weapon != "hands": fx.wound(at + forward() * .1, forward() + human.global_basis.x * randf_range(-.5, .5), res.get("severity", .3), actors.marks)
	if n.down(): actors.shove(best, forward() * 1.1)
	else: var to: Array = Human.LANDS[human.throws()]; actors.rock(best, forward(), .16 if st.weapon == "hands" else .10, to)
	struck.emit(res, best)

func _drag() -> void:
	if st.dragging < 0: return
	var id := st.dragging
	if not actors.people.has(id) or actors.people[id].doll == null: st.dragging = -1; return
	var doll: Ragdoll = actors.people[id].doll
	var b := human.global_transform.basis.z
	var at := position - b * .42 + Vector3(0, .62, 0); var side := human.global_transform.basis.x * .2
	doll.pins = {Human.HAND_L: at - side, Human.HAND_R: at + side}; doll.asleep = false; doll.age = 0.0
	if doll.p[0].distance_to(position) > 3.2: drop()
	elif st.speed > .3 and sim.people[id].pain() > .3 and randf() < .09 and sim.people[id].blood > .2 and sim.clock.seconds - sim.people[id].died < 7200.0: actors.marks.add(5, doll.p[0], .4, .9, atan2(velocity.x, velocity.z), .55)
	st.stamina = maxf(0.0, st.stamina - .0009 * minf(st.speed, 1.0))

func grab(id: int) -> void:
	st.dragging = id; actors.people[id].doll.wake(); Sound.at("cloth", position, -4.0)

func drop() -> void:
	if st.dragging >= 0 and actors.people.has(st.dragging) and actors.people[st.dragging].doll: actors.people[st.dragging].doll.pins = {}; actors.people[st.dragging].doll.wake()
	st.dragging = -1

func _step(left: bool) -> void:
	var s := StreetArt.surface(sim.map, position)
	Sound.step(s, position, -22.0 + st.speed * 2.6 - (9.0 if st.sneaking else 0.0), sim.weather.wetness)
	sim.footfall(30.0 if st.sneaking else 62.0 if st.running else 46.0)
	if st.running: sim.disturb("noise", st.pos, 58.0, -1, true, -1) if int(sim.ticks) % 90 == 0 else null
	if actors.marks.near(st.pos, .12) > .5 and _wet_pool(): st.shoes = 1.0; _shoe_steps = 0
	if st.shoes > .06:
		var r := Vector3(cos(human.rotation.y), 0, -sin(human.rotation.y)) * (-.1 if left else .1)
		actors.marks.add(3 if left else 4, st.pos + r, .14, .33, human.rotation.y, st.shoes * .9)
		if _shoe_steps == 1: sim.trace("footprint", st.pos, sim._recent_incident(st.pos), .5 * st.shoes, {"owner": -1, "pair": st.pair}); st.soaked[st.pair] = maxf(st.soaked.get(st.pair, 0.0), st.shoes)
		_shoe_steps += 1; st.shoes *= .72

func _wet_pool() -> bool:
	for m: Array in sim.marks: if m[0] in [1, 2] and sim.clock.seconds - m[5] < 5400.0 and Vector2(m[1].x - st.pos.x, m[1].z - st.pos.z).length() < m[2] * .42: return true
	return false

func enter_car(wires := 0.0) -> void:
	cold = wires
	drop(); driving = true; st.inside_car = true; st.seats = maxf(st.seats, .5 * st.blood); car_v = 0.0; _shape.disabled = true; torch.visible = false
	(car.get_node("Hull") as StaticBody3D).collision_layer = 0
	yaw = car.rotation.y; pitch = -.05
	Sound.at("car_door", car.position, -2.0); car_on = cold <= 0.0
	if car_on: Sound.at("car_start", car.position, -3.0)

var _guest: Human; var _guest_id := -1
## Somebody in the other seat, hands in their lap, looking out of the window and sometimes not.
func rider(n: Npc, dt: float) -> void:
	if n == null:
		if _guest: _guest.queue_free(); _guest = null; _guest_id = -1
		return
	if _guest_id != n.id:
		if _guest: _guest.queue_free()
		_guest = Human.new(); (_ride.sprung as Node3D).add_child(_guest); _guest_id = n.id; _guest.dress(n.look); _guest.position = Vector3(.4, _car_art.eye.y - 1.32, _car_art.eye.z + .02)
	if n.down() and deed == null: _guest.deed = CarDeed.slump(1.0); _guest.set_blood(clampf(n.wounds.size() * .35, 0.0, 1.0) * (1.0 if Settings.v.gore == 1 else .25))
	_guest.act("sit"); _guest.animate(dt, 0.0)

func leave_car() -> bool:
	if absf(car_v) > 2.0: return false
	var space := get_world_3d().direct_space_state
	for s: float in [-1.0, 1.0]:
		var side := car.global_basis.x * s
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(car.position + Vector3(0, .8, 0), car.position + Vector3(0, .8, 0) + side * 1.9, 1)).is_empty():
			driving = false; st.inside_car = false; car_v = 0.0; _shape.disabled = false; car_on = false; lamp.visible = false; _brake.visible = false; Mats.put(_ride.body, "power", 0.0)
			(car.get_node("Hull") as StaticBody3D).collision_layer = 1
			position = car.position + side * 1.5; position.y = StreetArt.ground(position); st.pos = Vector3(position.x, 0, position.z); velocity = Vector3.ZERO; human.rotation.y = car.rotation.y; st.speed = 0.0
			Sound.at("car_door", car.position, -2.0)
			return true
	return false

func _drive(dt: float) -> void:
	var gas := Input.get_action_strength("forward") if control else 0.0
	var brk := Input.get_action_strength("back") if control else 1.0
	var steer := Input.get_axis("right", "left") if control else 0.0
	var hand := control and Input.is_action_pressed("handbrake")
	var wet := sim.weather.wetness; var grip: float = _how[2] * (1.0 - .32 * wet) * (.55 if StreetArt.surface(sim.map, car.position) in ["sand", "grass"] else 1.0)
	if cold > 0.0:
		var was_ := cold; cold -= dt; gas = 0.0; brk = 1.0; if int(was_ * 1.7) != int(cold * 1.7): Sound.at("tick", car.position + Vector3(0, .8, 0), -4.0)
		if cold <= 0.0: car_on = true; Sound.at("car_start", car.position, -1.0)
	if st.gas <= 0.0: gas = 0.0
	var damage := 1.0 - st.car_damage * .55
	var acc := 0.0
	if car_v >= -.2:
		acc += gas * _how[0] * damage * (1.0 - car_v / _how[1])
		acc -= brk * (grip if car_v > .5 else 1.8)
	else: acc += gas * grip; acc -= brk * 1.8 * (1.0 + car_v / 7.0)
	acc -= signf(car_v) * (.25 + .0011 * car_v * car_v + (grip * .75 if hand else 0.0))
	var before := car_v; var was := car.transform; var was_free := _car_fits()
	car_v += acc * dt
	if absf(car_v) < .12 and gas < .05 and (brk < .05 or hand or not control) or before * car_v < 0.0 and (hand or gas + brk < .05): car_v = 0.0
	if not control and before > 0.0 and car_v < 0.0: car_v = 0.0
	var limit := minf(.62, atan(_how[3] * grip * 1.15 / maxf(car_v * car_v, 1.0)))
	car_steer = move_toward(car_steer, steer * limit, dt * (_how[4] if steer != 0.0 else 2.6))
	car.rotation.y += car_v / _how[3] * tan(car_steer) * dt * (1.35 if hand and car_v > 5.0 else 1.0)
	var f := Vector3(-sin(car.rotation.y), 0, -cos(car.rotation.y))
	var motion := f * car_v * dt
	# Sweep the hull; slide along what it meets and pay for it.
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _car_shape; q.collision_mask = 1; q.transform = Transform3D(Basis(Vector3.UP, car.rotation.y), car.position + Vector3(0, _car_art.roof * .5 + .16, 0)); q.motion = motion
	var space := get_world_3d().direct_space_state
	var cast := space.cast_motion(q)
	var travel: float = cast[0] if cast.size() == 2 else 1.0
	car.position += motion * travel
	if travel < 1.0:
		q.motion = motion.normalized() * .3; q.transform.origin = car.position + Vector3(0, _car_art.roof * .5 + .16, 0)
		q.transform.origin += q.motion; var into := space.intersect_shape(q, 1); last_crash = str(into[0].collider.get_path()) if into else "?"
		q.transform.origin -= q.motion
		var hit_v := absf(car_v)
		if hit_v > 3.0:
			fx.burst("spark", car.position + motion.normalized() * _car_art.len * .5 + Vector3(0, .5, 0), -motion.normalized() + Vector3.UP * .4, hit_v / 12.0); if hit_v > 9.0: fx.burst("glass", car.position + motion.normalized() * _car_art.len * .4 + Vector3(0, .8, 0), -motion.normalized() + Vector3.UP)
			crashed.emit(hit_v); st.car_damage = minf(1.0, st.car_damage + hit_v * .012); Sound.at("hit", car.position, 2.0, .6, 9.0)
			if hit_v > 9.0: Sound.at("glass", car.position, 0.0, 1.0, 7.0); st.hurt("torso", "blunt", (hit_v - 8.0) * .02, sim.clock.seconds)
			sim.disturb("noise", car.position, 80.0 + hit_v, -1, false, -1)
		car_v *= -.18
		car.position -= motion.normalized() * .04
	q.motion = Vector3.ZERO; q.transform.origin = car.position + Vector3(0, _car_art.roof * .5 + .16, 0)
	var rest := space.get_rest_info(q)
	if rest: var out: Vector3 = car.position - rest.point; out.y = 0; car.position += out.normalized() * dt * 1.2
	if was_free and not _car_fits():  # turning can swing a corner into a wall: that pose is never accepted
		var turned := car.rotation.y; car.rotation.y = was.basis.get_euler().y; var ok := false
		for back: float in [0.0, .06, .15]:  # keep moving straight, or slide off what the corner touched
			for side: Vector3 in [Vector3.ZERO, car.global_basis.x, -car.global_basis.x, car.global_basis.z * signf(car_v)]:
				for yaw_: float in [turned, was.basis.get_euler().y]:
					if ok: continue
					var keep := car.transform; car.rotation.y = yaw_; car.position += side * back; ok = _car_fits()
					if not ok: car.transform = keep
		if not ok: car.transform = was
		car_v *= .94
	var beach := car.position.x > -520.0
	car.position.x = clampf(car.position.x, CityMap.WEST + 1.5, 154.0); car.position.z = clampf(car.position.z, World.BEACH_N + 2.0 if beach else CityMap.NORTH + 2.0, World.BEACH_S - 2.0 if beach else CityMap.SOUTH - 2.0)
	car.position.y = lerpf(car.position.y, StreetArt.ground(car.position), 1.0 - exp(-14.0 * dt))
	st.gas = maxf(0.0, st.gas - absf(car_v) * dt * .000018)
	_brake.visible = brk > .1 and car_v > .3 or hand
	lamp.visible = car_on and sim.clock.daylight() < .4
	wheel_node.rotation.z = car_steer * 3.2; Actors.ride(_ride, dt, car_v, car_steer, car_v * car_v / 2.6 * tan(car_steer))
	Mats.put(_ride.body, "power", 1.0 if car_on else 0.0)
	_needles[0].rotation.z = lerpf(PI * 1.2, -PI * .2, clampf(absf(car_v) * 2.237 / 80.0, 0.0, 1.0)); _needles[1].rotation.z = lerpf(PI * 1.2, -PI * .2, st.gas)
	Mats.put(_ride.body, "dent", st.car_damage)
	_vent -= dt
	if _vent <= 0.0:
		_vent = .28
		if st.car_damage > .45: fx.burst("steam", car.global_transform * Vector3(randf_range(-.4, .4), .95, -1.5), Vector3.UP, st.car_damage)
		if hand and car_v > 5.0 or brk > .8 and car_v > 9.0: for e: float in [-.7, .7]: fx.burst("tyre", car.global_transform * Vector3(e, .1, 1.3), Vector3.UP, .7)
	if hand and car_v > 6.0 and _cool <= 0.0: Sound.at("skid", car.position, -6.0); _cool = .9
	for id: int in actors.people:
		var v: Dictionary = actors.people[id]
		if v.doll or absf(car_v) < 2.5: continue
		var l := car.to_local(v.h.position)
		if absf(l.x) < _car_art.w * .5 + .2 and absf(l.z) < _car_art.len * .5 + .25:
			if sim.run_over(id, absf(car_v)):
				Sound.at("thud", v.h.position, 2.0); actors.shove(id, f * car_v * .55 + Vector3(0, 1.4, 0)); car_v *= .82; struck.emit({"hit": true, "car": true}, id)
	st.car_pos = Vector3(car.position.x, 0, car.position.z); st.car_heading = car.rotation.y; st.pos = st.car_pos; st.speed = absf(car_v); st.running = false; st.sneaking = false
	position = car.position
	if control and absf(car_v) > 1.5 and Input.get_last_mouse_velocity().length() < 40.0: yaw = lerp_angle(yaw, car.rotation.y, 1.0 - exp(-2.2 * dt))

func _car_fits() -> bool:
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _car_shape; q.collision_mask = 1; q.margin = 0.0
	q.transform = Transform3D(Basis(Vector3.UP, car.rotation.y), car.position + Vector3(0, _car_art.roof * .5 + .16, 0))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

var _vent := 0.0; var _how: Array = Motor.DRIVE.coupe; var cold := 0.0  ## seconds of wires under the dash before it goes
var _mode := -1; var _ease := 0.0; var _from := Transform3D.IDENTITY
## Changing view, getting in or out: the camera travels there instead of cutting.
func _camera(dt: float) -> void:
	var mode := int(first) + 2 * int(driving); var last := cam.global_transform
	if _mode >= 0 and mode != _mode and last.origin.distance_to(position) < 9.0: _from = last; _ease = 1.0
	_mode = mode; _aim_camera(dt); shake = maxf(0.0, shake - dt * 2.2)
	_scene = move_toward(_scene, 1.0 if deed else 0.0, dt / (.55 if deed else .7))
	if _scene > 0.0:
		var w := _scene * _scene * (3.0 - 2.0 * _scene); var j := shake * .02; cam.global_transform = _swing(cam.global_transform, scene_cam, w); cam.global_position += Vector3(randf_range(-j, j), randf_range(-j, j), randf_range(-j, j)); cam.fov = lerpf(cam.fov, scene_fov, w); human.visible = true; human.head_mesh.visible = w > .3 or not first
	if _ease > 0.0:
		_ease = maxf(0.0, _ease - dt / .38); var w := _ease * _ease * (3.0 - 2.0 * _ease)
		cam.global_transform = cam.global_transform.interpolate_with(_from, w)
		if first and _ease > .35: human.head_mesh.visible = true
		if human.visible and _ease > 0.0 and cam.global_position.distance_to(position + Vector3(0, 1.6, 0)) < .35: human.head_mesh.visible = false

func _aim_camera(dt: float) -> void:
	var fov: float = Settings.v.fov
	var aiming := control and not driving and Input.is_action_pressed("aim")
	cam.fov = lerpf(cam.fov, fov - (16.0 if aiming else 0.0) + (minf(absf(car_v) * .35, 9.0) if driving else 0.0), 1.0 - exp(-9.0 * dt))
	var b := Basis.from_euler(Vector3(pitch + recoil, yaw, 0))
	_bob += st.speed * dt
	var shake := Vector3(sin(_bob * 4.2) * .012, absf(sin(_bob * 4.2)) * .02, 0) * clampf(st.speed, 0, 3) if not driving else Vector3.ZERO
	var tremor := (st.stress * .004 + (1.0 - st.stability) * .003) * Vector3(sin(Time.get_ticks_msec() * .011), sin(Time.get_ticks_msec() * .017), 0)
	human.visible = true
	if driving:
		if first:
			cam.global_transform = Transform3D(b, sprung.global_transform * (_car_art.eye as Vector3))
			human.head_mesh.visible = false
		else:
			human.head_mesh.visible = true; var eye := car.position + Vector3(0, 1.55, 0); var to := eye + b * Vector3(0, .5, 5.6)
			cam.global_transform = Transform3D(b, _clear(eye, to))
		return
	human.head_mesh.visible = not first
	if first:
		var e := human.global_transform * Vector3(0, 0, -.13); var y := (1.20 if st.sneaking else 1.66) * human.height
		cam.global_transform = Transform3D(b, Vector3(e.x, position.y + y, e.z) + shake + tremor)
	else:
		var pivot := position + Vector3(0, 1.25 if st.sneaking else 1.52, 0) + shake * .5
		var side := .46 if not aiming else .52
		if sim.map.on_stair(position): side = 0.0  # no room beside him there
		var shoulder := _clear(pivot, pivot + b * Vector3(side, .08, 0))
		_boom = lerpf(_boom, 1.15 if aiming else 2.35, 1.0 - exp(-8.0 * dt))
		var back := b * Vector3(0, 0, _boom); var lo := position.y + .22; var hi := position.y + 2.95 if st.pos.y > .5 or sim.map.indoors(st.pos) else INF  # neither through the floor nor through the ceiling
		if shoulder.y + back.y < lo: back *= (lo - shoulder.y) / back.y
		elif shoulder.y + back.y > hi: back *= maxf(.05, (hi - shoulder.y) / back.y)
		cam.global_transform = Transform3D(b, _clear_in(shoulder, shoulder + back) + tremor)
		if cam.global_position.distance_to(pivot) < .55: human.visible = false
	torch.global_transform = Transform3D(b, cam.global_position - b.z * .3 + b * Vector3(.18, -.15, 0)) if first else Transform3D(b, position + Vector3(0, 1.35, 0) - b.z * .35)

## The same, and not from behind a lampshade: standing lamps stop nobody, but they fill a picture.
func _clear_in(a: Vector3, b: Vector3) -> Vector3:
	var c := _clear(a, b); var bi := sim.map.building_at(position); if bi < 0: return c
	var pb := sim.map.buildings[bi]; var qa := CityMap.to_local(pb, a); var qc := CityMap.to_local(pb, c); var cut := 1.0; var long := qa.distance_to(qc); if long < .05: return c
	for i: Dictionary in pb.plan.items:
		if i.k != "floorlamp" or absf(i.u - qa.x) > 4.0 or absf(i.v - qa.y) > 4.0: continue
		var l := Vector2(i.u, i.v) - qa; var along := l.dot(qc - qa) / (long * long); if along < .08 or along > 1.0 + .3 / long: continue
		if absf(l.cross((qc - qa) / long)) < .34: cut = minf(cut, along - .34 / long)
	return a.lerp(c, maxf(cut, .12))

## The way to face in a room where there is most to see and most room behind him.
func open_yaw() -> float:
	var eye := position + Vector3(0, 1.55, 0); var best := yaw; var top := -1.0
	for k in 16:
		var y := k * TAU / 16.0; var ahead := Basis(Vector3.UP, y) * Vector3.FORWARD; var score := minf(2.6, eye.distance_to(_clear_in(eye, eye - ahead * 2.6))) + .3 * minf(6.0, eye.distance_to(_clear(eye, eye + ahead * 6.0)))
		if score > top: top = score; best = y
	return best

func _clear(a: Vector3, b: Vector3) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b + (b - a).normalized() * .18, 1))
	return hit.position - (b - a).normalized() * .18 if hit else b

func _body(dt: float) -> void:
	_blob.visible = not driving
	if driving:
		human.position = car.global_transform * Vector3(-.4, _car_art.eye.y - 1.40, _car_art.eye.z + .02) - position; human.rotation.y = car.rotation.y; human.act("sit_car"); var held_ := deed.weapon() if deed else "hands"; human.weapon = held_; human.ready_hand = false; human.look_target = CarDeed._bone(_guest, Human.HEAD) if deed and _guest else Vector3.INF
		if _prop_name != held_: _prop_name = held_; _prop.mesh = prop_mesh(held_); _prop.layers = 3
		human.wheel = (_car_art.wheel - Vector3(-.4, _car_art.eye.y - 1.40, _car_art.eye.z + .02)) / human.height; human.steer = wheel_node.rotation.z; human.animate(dt, 0.0); return
	human.position = Vector3.ZERO
	var a := ""
	if swing_t >= 0.0: a = "swing"
	elif st.dragging >= 0: a = "drag"
	elif scrubbing: a = "scrub"
	elif Input.is_action_pressed("aim") and st.weapon == "pistol" and control: a = "aim"
	elif pose != "": a = pose
	human.act(a)
	human.tired = st.fatigue; human.sneaking = 1.0 if st.sneaking else 0.0; human.scared = st.stress * .4
	var leg := 0.0
	for w: Dictionary in st.wounds: if w.region == "leg": leg += w.severity
	human.hurt_leg = minf(leg * 2.0, 1.0)
	human.set_blood(st.blood * (1.0 if Settings.v.gore == 1 else .4))
	human.look_target = Vector3.INF; human.anchored = first and st.dragging < 0 and not scrubbing and _scene < .3
	human.weapon = st.weapon if st.dragging < 0 and not scrubbing and pose == "" else "hands"; human.aim_pitch = pitch
	human.ready_hand = control and st.weapon != "hands" and st.dragging < 0 and (first and not st.running or Input.is_action_pressed("aim"))
	var go := human.global_transform.basis.orthonormalized().inverse() * velocity
	if st.speed > .15 and go.length() > .1: human.travel = human.travel.lerp(Vector2(go.x, go.z).normalized(), 1.0 - exp(-10.0 * dt))
	held.pose(dt); human.drunk = st.drunk; human.animate(dt, st.speed); held.place()
	var layer := 2 if sim.map.indoors(position) else 1
	human.body_mesh.layers = layer; human.head_mesh.layers = layer; _prop.layers = 3
	var holds := "rag" if scrubbing else "handset" if pose == "phone" else human.weapon
	if _prop_name != holds: _prop_name = holds; _prop.mesh = prop_mesh(holds)
	_breath -= dt
	if _breath <= 0.0 and st.stamina < .45: _breath = 1.7; Sound.ui("breath_hard", -16.0 + (0.5 - st.stamina) * 14.0)

var scrubbing := false
var held := Held.new()    ## what is in his hand when it is not a weapon
var hud: Hud
signal told_him(line: String)
var deed: Deed            ## while it lasts, it decides where everybody is
## From one place to look from to another without going through his head on the way: round him, not across.
func _swing(from: Transform3D, to: Transform3D, w: float) -> Transform3D:
	if w >= .999: return to
	var mid := global_position + Vector3(0, 1.35, 0); var p := from.origin - mid; var q := to.origin - mid; var o := from.interpolate_with(to, w)
	var a := Vector2(p.x, p.z); var b := Vector2(q.x, q.z); if a.length() < .35 or b.length() < .35: return o
	var flat := Vector2.from_angle(lerp_angle(a.angle(), b.angle(), w)) * lerpf(a.length(), b.length(), w); var at := mid + Vector3(flat.x, lerpf(p.y, q.y, w), flat.y)
	o.origin = o.origin.lerp(_clear(mid, at), sin(w * PI) if a.length() > .6 else w * (1.0 - w) * 4.0); return o
var scene_fov := 50.0; var scene_cam := Transform3D.IDENTITY; var _scene := 0.0; var shake := 0.0
var pose := ""

## Held things are built for a hanging fist: fingers point down (-Y), the thumb forward (-Z).
static func prop_mesh(w: String) -> Mesh:
	var s := Shape.new(); var at := Vector3(-.022, -.083, 0)
	match w:
		"knife":
			var d := Vector3(0, -.62, -.78)
			s.rod("i.wood", at - d * .055, at + d * .06, .013, .012, 7, Shape.tint("3a2416")); s.rod("chrome", at + d * .06, at + d * .07, .02, .02, 7, Shape.tint("8a8e92"))
			s.rod("chrome", at + d * .07, at + d * .21, .013, .010, 4, Shape.tint("c8ccd0")); s.rod("chrome", at + d * .21, at + d * .27, .010, .001, 4, Shape.tint("dfe3e6"))
		"hammer":
			var d := Vector3(0, -.36, -.93); var n := Vector3(0, -.93, .36)
			s.rod("i.wood", at - d * .07, at + d * .25, .015, .012, 7, Shape.tint("8a6038")); s.rod("chrome", at + d * .25 - n * .035, at + d * .25 + n * .055, .016, .021, 8, Shape.tint("6a6e72")); s.rod("chrome", at + d * .25 - n * .035, at + d * .25 - n * .085, .013, .004, 6, Shape.tint("5a5e62"))
		"pistol":
			s.rod("trimmat", at + Vector3(0, .012, .055), at + Vector3(0, -.008, -.03), .019, .017, 6, Shape.tint("3a2a20")); s.box("trimmat", at + Vector3(0, -.075, -.045), Vector3(.026, .20, .034), Shape.tint("26282c"))
			s.rod("trimmat", at + Vector3(0, -.17, -.05), at + Vector3(0, -.205, -.05), .009, .009, 7, Shape.tint("17181a")); s.box("trimmat", at + Vector3(0, -.165, -.066), Vector3(.005, .012, .010), Shape.tint("17181a"))
		"handset":
			s.rod("trimmat", at + Vector3(0, .06, .0), at + Vector3(0, -.10, .0), .013, .013, 7, Shape.tint("1a1a1c")); s.rod("trimmat", at + Vector3(.0, -.09, 0), at + Vector3(-.035, -.10, 0), .024, .028, 9, Shape.tint("1a1a1c")); s.rod("trimmat", at + Vector3(.0, .05, 0), at + Vector3(-.035, .065, 0), .024, .028, 9, Shape.tint("1a1a1c"))
		"cigarette":
			s.rod("paint", Vector3(-.01, -.128, -.012), Vector3(-.055, -.13, -.012), .0045, .0045, 5, Shape.tint("e8e2d2")); s.rod("paint", Vector3(.02, -.127, -.012), Vector3(-.01, -.128, -.012), .0045, .0045, 5, Shape.tint("c8702a"))
		"candle":
			s.rod("label", Vector3(0, -.06, 0), Vector3(0, .11, 0), .011, .011, 7, Shape.tint("efe6cc")); s.rod("label", Vector3(0, .035, 0), Vector3(0, .05, 0), .012, .05, 9, Shape.tint("e8e4d8")); s.rod("i.label", Vector3(0, .115, 0), Vector3(0, .155, 0), .009, .002, 5, Shape.tint("ffc060", 1.0, .97))
		"fork": s.rod("chrome", at + Vector3(0, .03, .05), at + Vector3(0, -.02, -.10), .004, .006, 5, Shape.tint("c8ccd0"))
		"broom":  # the origin is the end on the floor
			s.rod("i.wood", Vector3(0, .22, 0), Vector3(0, 1.42, 0), .012, .012, 6, Shape.tint("b08a58")); s.box("fabric", Vector3(0, .02, 0), Vector3(.30, .20, .05), Shape.tint("c8a860")); s.box("trimmat", Vector3(0, .19, 0), Vector3(.22, .05, .055), Shape.tint("8a3a30"))
		"mop":
			s.rod("i.wood", Vector3(0, .16, 0), Vector3(0, 1.42, 0), .012, .012, 6, Shape.tint("a88a60")); for k in 9: var a := TAU * k / 9.0; s.rod("fabric", Vector3(0, .17, 0), Vector3(cos(a) * .12, .008, sin(a) * .12), .016, .020, 4, Shape.tint("c8c2b0"))
		"umbrella0", "umbrella1", "umbrella2", "umbrella3", "newspaper":  # held upright at the origin
			if w == "newspaper": s.box("label", Vector3(0, .012, 0), Vector3(.40, .012, .30), Shape.tint("cfc8b4")); s.box("label", Vector3(0, .002, 0), Vector3(.37, .008, .28), Shape.tint("a8a290")); return s.mesh()
			var c: String = ["1e2024", "22304a", "7a2a2e", "c8b070"][int(w[-1])]; s.rod("trimmat", Vector3(0, -.06, 0), Vector3(0, .84, 0), .008, .006, 6, Shape.tint("8a8c90")); s.rod("i.wood", Vector3(0, -.12, 0), Vector3(0, .02, 0), .013, .013, 7, Shape.tint("3a2616"))
			var ring := func(k: int, r: float, y: float) -> Vector3: var a := TAU * k / 8.0; return Vector3(cos(a) * r, y, sin(a) * r)
			for k in 8:
				var top := Vector3(0, .84, 0); var a: Vector3 = ring.call(k, .30, .775); var b: Vector3 = ring.call(k + 1, .30, .775); var d: Vector3 = ring.call(k, .53, .63); var e: Vector3 = ring.call(k + 1, .53, .63); var t := Shape.tint(c, 1.0 if k % 2 else .86); var under := Shape.tint(c, .5); var low := Vector3(0, -.006, 0)
				s.quad("fabric", b, a, top, top, t); s.quad("fabric", e, d, a, b, t); s.quad("fabric", a + low, b + low, top + low, top + low, under); s.quad("fabric", d + low, e + low, b + low, a + low, under)
				s.rod("trimmat", ring.call(k, .53, .625), ring.call(k, .30, .765), .003, .003, 3, Shape.tint("6a6c70")); s.rod("trimmat", ring.call(k, .28, .765), Vector3(0, .56, 0), .003, .003, 3, Shape.tint("6a6c70"))
		"rag": s.box("fabric", Vector3(-.03, -.09, 0), Vector3(.03, .15, .13), Shape.tint("b8a890"))
		_: return null
	return s.mesh()

## A holder that lines a held thing up with the right palm.
static func grip(h: Human) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.basis = Basis(Quaternion(Vector3.BACK, PI * .25)); h.hand_right.add_child(m); return m
