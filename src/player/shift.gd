class_name NightShift
extends Node3D
## A night behind the counter of the Night Owl: people come in, choose, pay, and leave. Between them there is only the light.

const ITEMS := {"cigarettes": [1.35, "b03028", Vector3(.055, .088, .024)], "a coffee": [.55, "e8e0d0", Vector3(.075, .10, .075)], "a six-pack": [3.79, "c89a30", Vector3(.22, .13, .15)], "one egg": [.10, "efe6d6", Vector3(.05, .045, .045)], "aspirin": [1.89, "e4e4dc", Vector3(.05, .08, .05)],
	"a map of the Beach": [2.25, "5f92a8", Vector3(.11, .015, .20)], "cat food": [.45, "7a5aa0", Vector3(.085, .05, .085)], "bread and milk": [2.05, "dfd2b0", Vector3(.12, .22, .12)], "a flashlight": [4.50, "3a3a3e", Vector3(.05, .05, .20)], "a lottery ticket": [1.0, "e09a40", Vector3(.10, .004, .06)]}
## what they want, first line, [answer, change in steadiness, their reply] x2
const PEOPLE := [
	["one egg", "Just this. Just the one.", [["\"Ten cents.\"", .01, "Thank you. Thank you, that's fair."], ["\"Why one?\"", .02, "Because I only need one."]]],
	["cat food", "She doesn't like the fish kind. She's very clear about it.", [["\"What's her name?\"", .03, "Eleanor. After nobody."], ["\"Forty-five cents.\"", .0, "You have a good night now."]]],
	["a six-pack", "You look at everybody like that, or is it me?", [["Look away", .01, "That's what I thought."], ["Keep looking", -.02, "...Keep the change."]]],
	["aspirin", "Is it always this bright in here?", [["\"All night.\"", .01, "I don't know how you stand it."], ["\"You get used to it.\"", .02, "Do you? Good. That's good."]]],
	["cigarettes", "Pack of the red ones. And a light, if you've got it.", [["Give them a light", .02, "You're all right."], ["\"There's no smoking in here.\"", .0, "Since when?"]]],
	["a map of the Beach", "We've been past this corner three times.", [["Show them on the map", .03, "Oh! It's right there. It was right there the whole time."], ["\"It's a grid.\"", -.01, "Well. Thank you anyway."]]],
	["bread and milk", "My shift just ended. What time is it, even?", [["Tell them", .02, "Then it's tomorrow. I hate when it's tomorrow."], ["Point at the clock", .0, "Right. Sorry."]]],
	["a lottery ticket", "Pick me a number. Go on. Any number.", [["\"Eleven.\"", -.01, "Eleven. You said that fast."], ["\"I'm not lucky.\"", .02, "Honey, nobody in here is."]]],
	["a coffee", "Four dollars of this is nickels. I'm sorry. I'm so sorry.", [["Count them together", .03, "We lost our place. That's the first time I've laughed all week."], ["\"I trust you.\"", .02, "You shouldn't. But thank you."]]],
	["a flashlight", "The bulb's out on my stairs. I don't like the stairs any more.", [["\"Get home safe.\"", .02, "I live on the third floor. I count them."], ["\"What's on the stairs?\"", -.03, "Nothing. That's what I don't like."]]]]
const CHORES := ["mop", "box", "phone", "cooler", ""]

var g: Game
var b: Dictionary
var on := false            ## customers and chores are live
var served := 0
var walked_out := false
var left_time := 0.0
var line := ""             ## what E does right now
var _do := Callable()
var _who: Npc
var _h: Human
var _path := PackedVector3Array()
var _i := 0
var _step := ""
var _wait := 0.0
var _goods: MeshInstance3D
var _want: Array = []
var _chore := ""
var _chore_at := Vector3.ZERO
var _spill: MeshInstance3D
var _box: MeshInstance3D
var _carry := false
var _done := {}
var _flick := 0.0
var _ring := 0.0
var _t := 0.0
var idle := 0.0            ## how long the current chore has been left
var robot := false        ## tests can let the night work itself

func at(u: float, v: float, y := 0.0) -> Vector3:
	return CityMap.local(b, u, v, y)

func begin(game: Game) -> void:
	g = game; robot = g.auto; b = g.sim.map.buildings[g.sim.player.job_b]
	_goods = MeshInstance3D.new(); _goods.layers = 3; add_child(_goods)
	_spill = MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(1.3, 1.1); var m := StandardMaterial3D.new(); m.albedo_color = Color(.18, .09, .05, .75); m.albedo_texture = Fx.soft(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.roughness = .08; q.material = m; _spill.mesh = q; _spill.layers = 3; _spill.visible = false; add_child(_spill)
	_box = MeshInstance3D.new(); var s := Shape.new(); s.box("i.wood", Vector3.ZERO, Vector3(.42, .30, .32), Shape.tint("a98458")); s.box("i.label", Vector3(0, .151, 0), Vector3(.43, .004, .07), Shape.tint("d8c8a0")); _box.mesh = s.mesh(); _box.layers = 3; _box.visible = false; add_child(_box)

func over() -> void:
	_send_off(); on = false; g.player.pose = ""; g.actors.skip_place = -1; queue_free()

## --- one person ---
func visit(k: int, order: Array) -> void:
	var sim := g.sim; var r := RandomNumberGenerator.new(); r.seed = sim.clock.day_index() * 97 + k * 13 + sim.seed_value
	var pool := sim.people.filter(func(n: Npc) -> bool: return n.alive and not n.gone and not n.down() and n.stash == "" and not n.in_custody and n.alarm == "" and not n.minor)
	_step = "none"; _who = null
	if pool.is_empty(): return
	_who = pool[r.randi() % pool.size()]; _want = PEOPLE[order[k % order.size()]]
	_h = Human.new(); _h.dress(_who.look); add_child(_h); _h.habit = _who.id; _h.elderly = 1.0 if _who.age > 72 else .5 if _who.age > 62 else 0.0
	_h.body_mesh.layers = 2; _h.head_mesh.layers = 2
	_h.position = at(b.plan.door, -.6); _h.rotation.y = CityMap.heading(b, 2); _h.animate(.01, 0.0)
	_h.stepped.connect(func(_l: bool) -> void: Sound.step("tile", _h.position, -14.0, 0.0))
	var spots: Array = b.plan.spots.filter(func(s: Dictionary) -> bool: return s.t == "browse"); var s: Dictionary = spots[r.randi() % spots.size()]
	_go(at(s.u, s.v)); _step = "in"; _wait = 40.0; Sound.at("door_open", b.door, -6.0)

## Whoever had the evening: coat on, keys out, one thing to say.
func relief(w: Dictionary) -> void:
	_step = "none"; _who = null
	if w.is_empty(): return
	if w.has("gone"): g.hud.say("", w.line, 6.0); return
	_who = w.who; _h = Human.new(); _h.dress(_who.look); add_child(_h); _h.habit = _who.id; _h.body_mesh.layers = 2; _h.head_mesh.layers = 2; _h.position = at(3.3, 3.7); _h.position.y = StreetArt.ground(_h.position); _h.rotation.y = CityMap.heading(b, 3.0)
	_h.stepped.connect(func(_l: bool) -> void: Sound.step("tile", _h.position, -14.0, 0.0)); _step = "relief"; _wait = 2.6; g.sim.player.talked[str(_who.id)] = g.sim.clock.seconds
	g.hud.say(_who.first_name(), w.line, 6.0); Sound.voice(_who.sex, _h.position + Vector3(0, 1.6, 0), 0.0); _relief = w

var _relief := {}
func _hand_over() -> void:
	_step = "talk"; g._hold(); var o := []; var n := _who
	for a: Array in _relief.say: o.append({"text": a[0], "fn": func() -> void:
		Work.answer(g.sim, n, a); g.hud.say(n.first_name(), a[1]); Sound.at("cloth", _h.position, -8.0); _leave(); g.player.control = true
		if not g.auto: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED})
	g.hud.choose(n.name, o, _relief.line, false)

func _go(to: Vector3) -> void:
	_path = g.sim.map.inside_route(b, _h.position, to); _i = 0
	if _path.is_empty(): _path = PackedVector3Array([to])

func waiting() -> bool: return _step not in ["none", "gone"]

func _send_off() -> void:
	if _h: _h.queue_free(); _h = null
	_step = "gone"; _goods.visible = false

func _walk(dt: float) -> bool:
	if _i >= _path.size(): _h.animate(dt, 0.0); return true
	var to := _path[_i]; to.y = _h.position.y; var d := to - _h.position; var sp := 1.05 if _h.elderly > .4 else 1.35
	if d.length() < sp * dt + .05: _i += 1; return false
	_h.position += d.normalized() * sp * dt; _h.position.y = StreetArt.ground(_h.position)
	_h.rotation.y = lerp_angle(_h.rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-9.0 * dt)); _h.act(""); _h.animate(dt, sp); return false

func _face(p: Vector3, dt: float) -> void:
	_h.rotation.y = lerp_angle(_h.rotation.y, atan2(-(p.x - _h.position.x), -(p.z - _h.position.z)), 1.0 - exp(-7.0 * dt)); _h.look_target = g.player.cam.global_position

func say(t: String) -> void:
	g.hud.say(_who.first_name() if _who.trust > .1 else "Customer", t); Sound.voice(_who.sex, _h.position + Vector3(0, 1.6, 0), 0.0)

func _customer(dt: float) -> void:
	_wait -= dt
	match _step:
		"relief":
			_face(g.player.position, dt); _h.act("talk"); _h.animate(dt, 0.0)
			if _wait < 0.0:
				if g.sim.map.building_at(g.player.position) == b.id: _hand_over()
				else: _leave()  # nobody left to hand over to
		"in": if _walk(dt) or _wait < 0.0: _step = "look"; _wait = 3.2
		"look":
			_h.act("work"); _h.animate(dt, 0.0)
			if _wait < 0.0: _go(at(3.4, 4.0)); _step = "line"; _wait = 40.0
		"line":
			if _walk(dt) or _wait < 0.0:
				_step = "pay"; _h.position = at(3.4, 4.0); _h.position.y = StreetArt.ground(_h.position); _h.use(); _wait = 75.0
				var it: Array = ITEMS[_want[0]]; var s := Shape.new(); s.box("i.label", Vector3(0, it[2].y * .5, 0), it[2], Shape.tint(it[1])); _goods.mesh = s.mesh(); _goods.position = at(2.2, 4.62, .98); _goods.visible = true; Sound.at("cloth", _goods.position, -10.0)
				var uneasy: bool = g.sim.media.stage >= 1 and g.talk_r.randf() < .25 + .5 * g.sim.media.fear
				if uneasy: _want = [_want[0], Voices.counter(g.sim, g.talk_r), [["Watch them to their car", .03, "Thank you. You're good. You're a good person."], ["\"It'll be all right.\"", .01, "You don't know that."], ["Say nothing", -.02, "...Okay. Goodnight."]]]
				say(_want[1])
		"pay":
			_face(g.player.position, dt); _h.act("talk" if _wait > 72.0 else ""); _h.animate(dt, 0.0)
			if _wait < 0.0: g.hud.say("Customer", "Hello? ...Forget it."); g.sim.player.stability = maxf(0.0, g.sim.player.stability - .02); _leave()
		"leave":
			if _walk(dt) or _wait < 0.0: Sound.at("door_close", b.door, -8.0); _send_off()

func _leave() -> void:
	_goods.visible = false; _h.look_target = Vector3.INF; _go(at(b.plan.door, -.6)); _step = "leave"; _wait = 25.0

func ring_up() -> void:
	var it: Array = ITEMS[_want[0]]; Sound.ui("register", -6.0); _step = "talk"; g._hold(); var o := []
	for q: Array in _want[2]: o.append({"text": q[0], "fn": func() -> void: _answer(q)})
	g.hud.choose("%s   $%.2f" % [(_want[0] as String).capitalize(), it[0]], o, "", false)

func _answer(q: Array) -> void:
	var p := g.sim.player; p.stability = clampf(p.stability + q[1], 0.0, 1.0); _who.trust = minf(1.0, _who.trust + .06 + maxf(0.0, q[1])); p.talked[str(_who.id)] = g.sim.clock.seconds
	say(q[2]); served += 1; _leave(); g.player.control = true
	if not g.auto: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# A face that has been in the paper is looked at twice.
	if g.sim.identity_pressure() > .22 and not g.fx.notice.is_empty() and _who.suspicion > .4: g.hud.say("", "They stop at the door and look at the notice. Then at me."); g.sim.player.stress = minf(1.0, g.sim.player.stress + .12); _who.trust = 0.0

## --- the hours between ---
func chore(k: int) -> void:
	_chore = CHORES[k % CHORES.size()]; idle = 0.0
	match _chore:
		"mop": _chore_at = at(b.plan.door + 1.2, 2.4); _spill.position = _chore_at + Vector3(0, .012, 0); _spill.position.y = StreetArt.ground(_chore_at) + .012; _spill.transparency = 0.0; _spill.visible = true; g.hud.say("", "Somebody dropped a cola by the door.")
		"box": _chore_at = at(b.plan.door + 1.9, 9.9); _box.position = _chore_at + Vector3(0, .15, 0); _box.position.y = StreetArt.ground(_chore_at) + .15; _box.visible = true; g.hud.say("", "The delivery's by the cooler. It goes on the shelf behind me.")
		"phone": _chore_at = at(1.0, 5.6, 1.0); g.hud.say("", "Nobody calls here.")
		"cooler": _chore_at = at(b.room * .5, 10.2, 1.0); g.hud.say("", "The cooler stopped humming.")

func _chores(dt: float) -> void:
	if _chore == "": return
	var p := g.player.position
	match _chore:
		"mop":
			if Vector2(p.x - _chore_at.x, p.z - _chore_at.z).length() < 1.5:
				line = "Mop it up  (hold)"; var held := Input.is_action_pressed("use") and g.player.control
				g.player.pose = "scrub" if held else ""
				if held: _spill.transparency += dt * .42; if int(_t * 1.4) != int((_t - dt) * 1.4): Sound.at("scrub", p, -10.0)
				if _spill.transparency >= 1.0: _finish("Clean. You could never tell.")
			elif g.player.pose == "scrub": g.player.pose = ""
		"box":
			if not _carry and p.distance_to(_chore_at) < 1.5: line = "Pick up the box"; _do = func() -> void: _carry = true; Sound.at("cloth", p, -4.0)
			elif _carry:
				var f := g.player.forward(); g.player.pose = "carry"; _box.position = p + f * .42 + Vector3(0, 1.02, 0); _box.rotation.y = g.player.yaw
				if p.distance_to(at(1.35, 4.2)) < 1.6: line = "Stack the shelf"; _do = func() -> void: _carry = false; _box.visible = false; g.player.pose = ""; Sound.at("thud", p, -12.0); _finish("Labels out. All of them facing me.")
		"phone":
			_ring -= dt
			if _ring < 0.0: _ring = 3.2; Sound.at("phone_ring", _chore_at, -2.0)
			if p.distance_to(Vector3(_chore_at.x, p.y, _chore_at.z)) < 2.0: line = "Answer it"; _do = _answer_phone
		"cooler": if p.distance_to(Vector3(_chore_at.x, p.y, _chore_at.z)) < 2.2: line = "Hit the cooler"; _do = func() -> void: Sound.at("hit", _chore_at, -8.0, .7); _finish("It shudders and starts again. It sounds almost grateful.")

func _robot(dt: float) -> void:
	if g.hud.busy(): g.hud._take(served % 2); return
	if _chore != "" and not _h:
		g.player.place(Vector3(_chore_at.x, 0, _chore_at.z) if not _carry else at(1.35, 4.2), 0.0)
		if _chore == "mop": _spill.transparency += dt * .42; if _spill.transparency >= 1.0: _finish("Clean.")
	elif _step == "pay": g.player.place(at(1.35, 4.2), 0.0)
	if _do_last.is_valid(): var f := _do_last; _do_last = Callable(); f.call()

var _do_last := Callable()

func _finish(t: String) -> void:
	_done[_chore] = true; _chore = ""; _spill.visible = false; g.player.pose = ""; g.hud.say("", t); g.sim.player.stability = minf(1.0, g.sim.player.stability + .012)

func _answer_phone() -> void:
	var p := g.sim.player
	g.hud.say("", "\"Night Owl.\""); g.hud.say("Voice", "Breathing. Then a woman laughs. \"Sorry, honey. Wrong number.\"" if p.kills == 0 else "Is this the man who works nights? ...No. No, never mind."); _finish("I hold the phone until the tone comes back.")

func tick(dt: float) -> void:
	if get_tree().paused: return
	if robot: dt *= 4.0
	_t += dt; idle += dt; line = ""; _do = Callable()
	if not on: return
	if robot: _robot(dt)
	if _h: _customer(dt)
	if _step == "pay" and g.player.position.distance_to(at(1.35, 4.2)) < 1.9: line = "Ring it up"; _do = ring_up
	elif not _h: _chores(dt)
	if g.sim.player.stability < .35:
		_flick -= dt
		if _flick < 0.0: _flick = randf_range(4.0, 14.0); g.hud.black = .55; Sound.ui("tick", -10.0)
	if robot: _do_last = _do
	if g.hud.busy(): g.hud.prompt.text = ""; return
	g.hud.prompt.text = "" if line == "" else "%s   %s" % [Settings.key_name("use"), line]
	if g.player.control and _do.is_valid() and Input.is_action_just_pressed("use"): g.player.human.use(); _do.call()
	if g.sim.map.building_at(g.player.position) != b.id:
		left_time += dt
		if left_time > 1.0 and left_time - dt <= 1.0: g.hud.note("The store is open and there is nobody in it.", 4.0)
		if left_time > 9.0: walked_out = true
	else: left_time = 0.0
