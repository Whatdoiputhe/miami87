class_name Game
extends Node3D
## Ties the simulation, the world and the player together: things to do, work, home, the law and how it ends.

static var SAVE := "user://miami87.save"
var sim: CitySim
var world: World
var marks: Marks
var actors: Actors
var player: Player
var dread: Dread
var street := Street.new()
var fx: Fx
var hud := Hud.new()
var state := "title"       ## title, loading, play, scene, end
var used: Dictionary = {}  ## what the prompt points at
var acts: Array = []
var talk_r := RandomNumberGenerator.new()
var visit := {}            ## a detective or officer waiting to speak
var visit_t := 0.0
var station := 0
var paper_unread := false
var hints := {}
var _slow := 0.0
var _heart := 0.0
var _whisper := 40.0
var _warrant_t := 0.0
var _wake_t := 0.0
var _title_cam: Camera3D
var _t := 0.0
var taking := Taking.new(); var wheels := Wheels.new(); var way := Guide.new()
var auto := false          ## tests drive the game without a person

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	talk_r.randomize(); add_child(hud); hud.closed.connect(_closed)
	hud.black = 1.0; hud.black_want = 1.0
	Settings.changed.connect(_settings)
	if not auto: (test_pc if "bench" in OS.get_cmdline_user_args() else title).call_deferred()

func _settings() -> void:
	if sim: sim.passers.crowd = Settings.v.crowd
	hud.film.set_shader_parameter("grain", .06 * float(Settings.v.grain)); hud.film.set_shader_parameter("bright", Settings.v.bright)
	if world: world.set_shadow_range(55.0 if int(Settings.v.shadows) == 1 else 0.0)

## --- starting ---
func load_city(from := {}) -> void:
	state = "loading"; get_tree().paused = false
	if world: world.queue_free(); world = null; await get_tree().process_frame
	sim = CitySim.new(int(from.seed) if from else 87 if auto else randi() % 100000 + 1)
	if from: sim.load_state(from)
	sim.passers.crowd = Settings.v.crowd
	Sound.map = sim.map
	HomeArt.gone = {}; for k: String in sim.theft.searched: var kb := int(k.get_slice(":", 0)); var ki := int(k.get_slice(":", 1)); if Theft.WHOLE.has(sim.map.buildings[kb].plan.items[ki].k): HomeArt.gone[k] = true
	world = World.new(); add_child(world); world.process_mode = PROCESS_MODE_PAUSABLE
	world.progress.connect(func(s: float, t: String) -> void: hud.sub.text = "%s...  %d%%" % [t, int(s * 100)])
	await world.build(sim)
	marks = Marks.new(); world.add_child(marks); marks.setup(sim)
	actors = Actors.new(); world.add_child(actors); actors.setup(sim, marks)
	player = Player.new(); world.add_child(player); player.setup(sim, world, actors)
	taking = Taking.new(); taking.g = self; wheels = Wheels.new(); wheels.g = self; way = Guide.new(); way.g = self; player.hud = hud; player.told_him.connect(func(l: String) -> void: hud.note(l, 4.0)); player.held.told.connect(taking.hand_note)
	var lie := Lying.new(); lie.sim = sim; world.add_child(lie)
	fx = Fx.new(); world.add_child(fx); fx.setup(sim); player.fx = fx; actors.fx = fx
	dread = Dread.new(); world.add_child(dread); dread.setup(sim)
	above = Above.new(); world.add_child(above); above.setup(sim); actors.above = above; scape = Scape.new(); scape.g = self
	player.struck.connect(_struck); player.fired.connect(_bang); player.crashed.connect(func(_v: float) -> void: pass)
	sim.event.connect(_event); story.g = self; street.g = self; opened = {}; doorstep = Doorstep.new(); doorstep.g = self
	world.warden = _may_open
	_settings(); hud.sub.text = ""

func title() -> void:
	if night: night.over(); night = null
	await load_city()
	state = "title"; sim.player_active = false; player.control = false; player.visible = false
	sim.clock.seconds = 86400.0 * 1 + 1.6 * 3600.0
	_title_cam = Camera3D.new(); _title_cam.fov = 58; _title_cam.far = 700; world.add_child(_title_cam); _title_cam.make_current(); _title_cam.look_at_from_position(Vector3(85.5, 1.6, 58), Vector3(73, 4.6, 14))
	hud.black_want = 0.0; Sound.bed("music", "music_lounge", -9.0, 1.0, "Music")
	title_menu()

func test_pc() -> void:
	var b := Bench.new(); add_child(b); b.run(self)

func title_menu() -> void:
	var o := [{"text": "New life", "fn": begin}, {"text": "Continue", "off": not FileAccess.file_exists(SAVE), "fn": resume}, {"text": "Settings", "fn": func() -> void: settings_menu(title_menu)}, {"text": "Controls", "fn": func() -> void: controls_menu(title_menu)}, {"text": "Test this PC   (about a minute)", "fn": test_pc}, {"text": "Quit", "fn": func() -> void: get_tree().quit()}]
	hud.choose("MIAMI 87", o, "A work of fiction about consequence. For adults.\nViolence, blood, fear. No real people or crimes are shown.", false)

func begin() -> void:
	Sound.quiet(); hud.black_want = 1.0
	await load_city()
	_start()
	hud.black = 1.0
	for l: String in ["June 12th, 1987. A Friday.", "I pay sixty dollars a week for a room four blocks from the water.", "I work nights at the Night Owl. Ten until six. People buy cigarettes and don't look at my face.", "Something in me has been quiet for eleven months.", "I would like it to stay quiet. I should say that somewhere. I would like it to."]: hud.say("", l, 4.2)
	await wait(8.6); player.yaw = player.open_yaw(); player.human.rotation.y = player.yaw; player.pitch = -.06; await wait(.4); hud.black_want = 0.0
	hint("walk", "%s to move, mouse to look, %s to use things, %s for the notebook." % ["W A S D" if Settings.keys.forward == KEY_W else "Your movement keys", Settings.key_name("use"), Settings.key_name("notebook")], 9.0)

func _start() -> void:
	state = "play"; sim.player_active = true; player.visible = true; player.cam.make_current(); player.control = true; hud.black_want = 0.0
	if not auto: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func resume() -> void:
	var d := read_save()
	if d.is_empty(): hud.note("The save could not be read."); title_menu(); return
	if d.get("city", 0) != city_mark(): hud.note("That life was saved in an older version of the city. Its streets have changed, so it can't go on. Start a new life."); title_menu(); return
	Sound.quiet(); hud.black_want = 1.0
	await load_city(d.sim)
	hints = d.hints; visit = d.visit; station = d.station; paper_unread = d.paper
	_start(); hud.note(sim.clock.date_text() + "\n" + sim.clock.time_text())

func save_game(quiet := false) -> bool:
	if sim == null or state != "play" and state != "scene": return false
	if night: hud.note("Not in the middle of a shift."); return false
	var d := {"v": 2, "city": city_mark(), "sim": sim.save(), "hints": hints, "visit": visit, "station": station, "paper": paper_unread}
	var f := FileAccess.open(SAVE + ".new", FileAccess.WRITE)
	if f == null: hud.note("Could not save: the disk refused."); return false
	var raw := var_to_bytes(d); f.store_32(raw.size()); f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD)); f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".new"), ProjectSettings.globalize_path(SAVE))  # never leaves half a file behind
	if not quiet: hud.note("Saved.")
	return true

## A save only fits the city it was made in: people live in numbered buildings.
static func city_mark() -> int:
	var o := PackedStringArray(); for b: Dictionary in CityMap.shared().buildings: o.append("%s %d %d" % [b.name, int(b.outside.x), int(b.outside.z)])
	return hash("|".join(o))

func read_save() -> Dictionary:
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() < 16: return {}
	var n := f.get_32()
	if n < 100 or n > 80_000_000: return {}
	var raw := f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != n: return {}
	var d: Variant = bytes_to_var(raw)
	return d if d is Dictionary and d.get("v", 0) == 2 else {}

func wait(t: float) -> void:
	if auto: await get_tree().process_frame; return
	await get_tree().create_timer(t, false).timeout

func hint(key: String, t: String, hold := 7.0) -> void:
	if hints.has(key): return
	hints[key] = true; hud.note(t, hold)

## --- every frame ---
func _process(dt: float) -> void:
	_t += dt
	if state in ["loading", "end"] or sim == null or world == null or get_tree().paused: return
	dt = minf(dt, .1)
	var eye := get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else Vector3.ZERO
	if state != "scene" or night and night.on: sim.step(dt)
	if state != "title": player.tick(dt)
	actors.update(dt, eye)
	var walkers := [player.position] if state != "title" else []
	for id: int in actors.people: walkers.append(actors.people[id].h.position)
	world.update(dt, eye, walkers); above.step(dt, eye, sim.map.indoors(CityMap.under(eye)))
	_sound(eye)
	if state == "title": return
	_feel(dt); _air(dt)
	if guest: guest.look_target = eye; guest.act("talk" if fmod(_t, 7.0) < 3.0 else ""); guest.animate(dt, 0.0)
	if night and state == "scene": night.tick(dt)
	hud.up_close(player.held.page.get_texture() if state == "play" and player.held.reading() and player.held.page and Input.is_action_pressed("aim") and not hud.busy() else null)
	if state == "play":
		if sim.held >= 0 and (sim.people[sim.held].alarm != "" or sim.people[sim.held].down()): hud.close()
		doorstep.step(dt); _look()
		taking.step(dt); _keys()
		way.step(dt); _law(dt)
		story.update(dt); street.update(dt); scape.ones(dt); scape.close(dt)

var chance := {}           ## what the moment offers: {id, kind}
var auto_hold := false
func act_on(id: int, k: String) -> Deed:
	var d: Deed = CarDeed.new() if k.begins_with("car") else Deed.new(); add_child(d); used = {}; hud.prompt.text = ""; d.begin(self, id, k); return d

func _keys() -> void:
	if player.driving and not sim.lure.idle() and not sim.lure.in_car and absf(player.car_v) < 1.0 and sim.lure.get_in(sim): Sound.at("car_door", player.car.position, -3.0)
	player.rider(sim.people[sim.lure.who] if sim.lure.in_car else sim.people[sim.player.seat] if sim.player.seat >= 0 else null, get_process_delta_time())
	if hud.busy() or not player.control: return
	if Input.is_action_just_pressed("deed") and not chance.is_empty(): act_on(chance.id, chance.kind); chance = {}; return
	if Input.is_action_just_pressed("use") and not used.is_empty():
		if not str(used.text).begins_with("Talk"): player.human.use()
		(used.fn as Callable).call()
	elif Input.is_action_just_pressed("take"): taking.act()
	elif Input.is_action_just_pressed("stow"): taking.stow()
	elif Input.is_action_just_pressed("drop"): taking.drop()
	elif Input.is_action_just_pressed("notebook"): notebook()
	elif Input.is_action_just_pressed("map"): _hold(); hud.map_sheet(sim)
	elif Input.is_action_just_pressed("holster"): weapons()
	elif Input.is_action_just_pressed("radio") and player.driving: station = (station + 1) % 5; Sound.ui("tick", -8.0); hud.note(["Radio off", "Freestyle 96", "Bass FM", "Radio Mambo Nuevo", "Beach News AM"][station], 2.0)
	if Input.is_action_pressed("watch"): hud.note(way.glance(), .5)
	player.scrubbing = _wiping() and not player.driving and sim.player.items.get("rags", 0) > 0 and marks.near(sim.player.pos, .9) > .05
	if player.scrubbing and marks.scrub(sim.player.pos + player.forward() * .5, 1.0, get_process_delta_time() * .22):
		if int(_t * 1.4) != int((_t - get_process_delta_time()) * 1.4): Sound.at("scrub", player.position, -8.0)
	elif _wiping() and not player.driving and sim.player.items.get("rags", 0) > 0 and _to_wipe():
		player.scrubbing = true; var left := sim.wipe(get_process_delta_time() / 11.0)
		if int(_t * 1.1) != int((_t - get_process_delta_time()) * 1.1): Sound.at("cloth", player.position, -10.0); hud.note("The door. The lamp. The back of the chair." if left > .55 else "The glass. The light switch." if left > .05 else "Everything I remember touching.", 1.2)

func _wiping() -> bool: return Input.is_action_pressed("scrub") or sim.player.hand == "rags" and Input.is_action_pressed("attack")
func _to_wipe() -> bool:
	var i := sim._recent_incident(sim.player.pos); return i >= 0 and sim.map.building_at(sim.player.pos) >= 0 and sim.cases.incidents[i].pos.distance_to(sim.player.pos) < 9.0 and sim.cases.incidents[i].get("wiped", 0.0) < 1.0

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and (state == "play" or night and night.on) and not hud.busy(): pause_menu(); get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and not auto and not hud.busy(): pause_menu()

func hold() -> void: _hold()
func _hold() -> void:
	player.control = false; used = {}; hud.prompt.text = ""

func _closed() -> void:
	if (state == "play" or night and night.on) and not get_tree().paused: _release.call_deferred()

func _release() -> void:
	if state != "play" and not (night and night.on) or hud.busy(): return
	guest_out(); actors.talking = -1; sim.held = -1; player.control = true; player.pose = ""
	if not auto: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

var above: Above
var scape: Scape
## What is on: a station has a few records and the years add to them.
const RECORDS := [[], [["music_freestyle", 1987], ["music_freestyle_b", 1987], ["music_house", 1989]], [["music_bass", 1987], ["music_bass_b", 1987], ["music_swing", 1989]], [["music_salsa", 1987], ["music_merengue", 1987], ["music_bolero", 1987]], [["voice_radio", 1987]]]
func record(on: int) -> String:
	var y: int = sim.clock.date().year; var l: Array = RECORDS[on].filter(func(r: Array) -> bool: return r[1] <= y)
	return l[(int(Time.get_ticks_msec() / 118000) + on + sim.clock.day_index()) % l.size()][0]
var _music := ["", -80.0]
var _music_t := 0.0
func _sound(eye: Vector3) -> void:
	var b := sim.map.building_at(CityMap.under(eye)); var inside := b >= 0 and not sim.map.open_air(CityMap.under(eye)); var h := sim.clock.hour()
	var muffle := -13.0 if inside else 0.0
	Sound.bed("surf", "amb_surf", lerpf(-34.0, -9.0, smoothstep(20.0, 150.0, eye.x)) + muffle)
	Sound.bed("city", "amb_city", (-17.0 if h > 7.0 and h < 23.5 else -24.0) + muffle)
	Sound.bed("night", "amb_night", lerpf(-15.0, -70.0, sim.clock.daylight()) + muffle)
	scape.beds(get_process_delta_time(), eye, inside)
	Sound.bed("rain", "amb_rain", (linear_to_db(sim.weather.rain) - 5.0 if sim.weather.rain > .02 else -80.0) + muffle * .8)
	Sound.bed("wind", "amb_wind", linear_to_db(maxf(sim.weather.wind, .01)) - 14.0 + muffle)
	if world.flash > .98 and state != "title": Sound.ui("thunder", -8.0 + muffle * .5)
	var lit: String = sim.map.buildings[b].plan.lit if inside and sim.is_open(sim.map.buildings[b]) else ""
	Sound.bed("hum", "hum_fluoro" if lit == "fluoro" else "hum_neon", -20.0 if lit in ["fluoro", "neon"] else -80.0)
	Sound.bed("aircon", "hum_aircon", -27.0 if inside and lit != "neon" and (sim.map.buildings[b].kind != "apts" or b == sim.player.home and sim.weather.temp_c > 25.5) else -80.0)
	Sound.bed("fridge", "hum_fridge", -25.0 if inside and sim.map.buildings[b].kind in ["mart", "apts", "diner"] else -80.0)
	if state == "title": return
	var music := ""; var db := -80.0
	if player.driving and station > 0: music = record(station); db = -10.0
	else:
		var near := 1e9; _music_t -= get_process_delta_time()
		if _music_t > 0.0: music = _music[0]; db = _music[1]
		else:
			for x in sim.map.buildings:
				if x.kind in ["bar", "club", "diner", "records"] and sim.is_open(x):
					var d := 0.0 if x.id == b else eye.distance_to(x.door)
					if d < near: near = d; music = {"bar": "music_lounge", "club": "music_club", "diner": record(3), "records": record(1)}[x.kind]; db = (-8.0 if x.kind == "club" else -15.0) if x.id == b else -19.0 - d * .7 if d < 30.0 else -80.0
			_music = [music, db]; _music_t = .3
	if sim.police.pursuing: music = "music_dread"; db = -8.0
	elif sim.player.stability < .28 and db < -40.0: music = "music_dread"; db = -20.0
	Sound.bed("music", music if music != "" else "music_lounge", db, 1.0, "Music")
	Sound.bed("flies", "flies", linear_to_db(clampf(_rot * (1.0 - _rot_at / 9.0), .0001, 1.0)) - 13.0 if _rot > 0.0 else -80.0)
	Sound.bed("engine", "engine", -14.0 + absf(player.car_v) * .22 if player.driving else -80.0, .75 + fposmod(absf(player.car_v), 9.0) * .07 + absf(player.car_v) * .008)

var _rot := 0.0            ## what is in the air here
var _rot_at := 99.0
var _rot_t := 0.0
var _smelt := {}
const SMELL := ["There's something in here that wasn't, before.", "You stop noticing after a minute. That's the worst part of it.", "Sweet, and then not sweet.", "Somebody is going to say something about the smell."]
func _air(dt: float) -> void:
	_rot_t -= dt; if _rot_t > 0.0: return
	_rot_t = .5; _rot = 0.0; _rot_at = 99.0; var who := -1; var at := Vector3.ZERO; var me := player.global_position
	for i: int in sim._bodies:
		var v := sim.people[i]; if v.gone or v.stash == "ocean": continue
		var where: Vector3 = v.pos if v.stash not in ["trunk", "seat"] else player.car.global_position; var d := where.distance_to(me); if d > 9.0: continue
		var k := clampf(sim.decay(v).smell / 30.0, 0.0, 1.0); if v.stash != "": k *= .5
		if k > .04 and k * (9.0 - d) > _rot * (9.0 - _rot_at): _rot = k; _rot_at = d; who = i; at = actors.people[i].doll.p[Human.CHEST] if actors.people.has(i) and actors.people[i].doll != null else where + Vector3(0, .5, 0)
	fx.flies(at, _rot)
	if who >= 0 and _rot > .15 and _rot_at < 5.0 and not _smelt.has(who): _smelt[who] = true; hud.note(SMELL[who % 4 if sim.map.building_at(me) >= 0 else 1 + who % 3]); sim.player.stability = maxf(0.0, sim.player.stability - .02)

## What he has to say about the canal, the harbour cut, the airport fence, the rail yard and the expressway when he is up against them.
const EDGE := {"up": ["Both bridges have been up since July. Everybody drives round.", "The canal. You can hear the pumps from here."], "down": ["That's the cut. The ships come through here, close enough to read the names.", "End of the island. There's nothing after this but Cuba."],
	"west": ["The airport. Somebody is always leaving.", "Barbed wire, and then a runway."], "uptown": ["The rail yard. They run dogs in there after dark.", "Twelve tracks. None of them go anywhere I need to be."], "bay": ["The expressway. You can't cross it on foot. People have tried.", "It never stops up there. Not even at four in the morning."]}
var _edge_t := 0.0
func _edges(dt: float) -> void:
	_edge_t -= dt
	if _edge_t > 0.0 or not player.control or hud.busy() or sim.police.pursuing or CityMap.aloft(player.position): return
	var at := player.car.position if player.driving else player.position; var f := -(player.car.global_basis.z if player.driving else Vector3(player.forward()) * -1.0); var near := 4.5 if player.driving else 1.6; var beach := at.x > -520.0
	if not player.driving and sim.player.speed < .2 and not Input.is_action_pressed("forward"): return
	var side := "up" if beach and at.z < World.BEACH_N + near + 1.2 and f.z < -.5 else "down" if beach and at.z > World.BEACH_S - near and f.z > .5 else "west" if at.x < CityMap.WEST + near + 1.0 and f.x < -.5 else "uptown" if not beach and at.z < CityMap.NORTH + near and f.z < -.5 else "bay" if not beach and at.z > CityMap.SOUTH - near and f.z > .5 else ""
	if side != "": _edge_t = 40.0; hud.say("", EDGE[side][randi() % EDGE[side].size()])

## The body speaks through picture and sound.
func _feel(dt: float) -> void:
	var p := sim.player; _edges(dt)
	var strain := clampf(maxf(maxf(p.stress - .55, 0.0) * 1.3, maxf(.40 - p.stability, 0.0) * 2.0) + maxf(0.0, p.fatigue - .8) * 2.0, 0.0, 1.0)
	hud.film.set_shader_parameter("strain", strain); hud.film.set_shader_parameter("pain", clampf(p.pain() * .7 + maxf(0.0, .8 - p.blood_level) * 2.0, 0.0, 1.0)); hud.film.set_shader_parameter("black", smoothstep(.60, .42, p.blood_level))
	_heart -= dt
	if _heart <= 0.0 and (p.stress > .62 or p.blood_level < .75 or sim.police.pursuing): _heart = lerpf(1.0, .45, clampf(p.stress, 0, 1)); Sound.ui("heart", -20.0 + p.stress * 14.0)
	_whisper -= dt
	if _whisper < 0.0:
		_whisper = randf_range(45.0, 100.0)
		if p.stability < .30: hud.say("", ["It's not quiet any more.", "Everyone on this street has a door. Doors are only wood.", "Eat something. Sleep. Be a person.", "They can tell. Look at them. They can tell."][randi() % 4])
		elif p.hunger > .75: hud.say("", "I should eat.")
		elif p.fatigue > .85: hud.say("", "I can feel my own eyes. I need to lie down.")
	hud.meters.text = "Hunger %d   Tired %d\nNerves %d   Steady %d\n$%.2f" % [p.hunger * 100, p.fatigue * 100, p.stress * 100, p.stability * 100, p.money] if Settings.v.meters else ""
	hud.dot.visible = player.control and (player.first or Input.is_action_pressed("aim"))
	if p.stability <= .02 and state == "play" and player.control: breakdown()
	elif p.fatigue >= .995 and state == "play" and player.control: collapse()
	elif p.blood_level < .43 and state == "play": die()

## --- what can be done right here ---
func _look() -> void:
	acts = []; used = {}
	if hud.busy() or not player.control: hud.prompt.text = ""; taking.best = {}; return
	if not taking.task.is_empty(): chance = {}; taking.best = {}; return
	var p := sim.player; var here := player.position
	if player.driving:
		if absf(player.car_v) < 2.0: _add("Get out", here, _get_out)
		elif sim.lure.in_car: _add("Say something", here, func() -> void: sim.lure.chat(sim); hud.say(sim.people[sim.lure.who].first_name(), Talk.fresh(Talk.LED.talk, talk_r), 5.0); Sound.voice(sim.people[sim.lure.who].sex, player.car.position + Vector3(0, 1.2, 0), -6.0))
	elif p.dragging >= 0:
		_add("Let go", here - player.human.global_basis.z * -.5, player.drop, 3.0)
		for d in sim.map.dumpsters: if d.distance_to(p.pos) < 2.4: _add("Lift into the dumpster", d, stash.bind("dumpster", d), -5.0)
		var tr := player.car.global_transform * Vector3(0, 0, 2.7)
		if tr.distance_to(here) < 1.8 and p.trunk.size() < 1: _add("Put in the trunk", tr, stash.bind("trunk", tr), -5.0)
		var sea := CityMap.water_by(here) if sim.map.building_at(here) < 0 else Vector3.INF
		if sea != Vector3.INF: _add("Let the water have it", here, stash.bind("ocean", sea), -5.0)
	else:
		for id: int in actors.people:
			var n := sim.people[id]; var at: Vector3 = actors.people[id].doll.p[0] if actors.people[id].doll else actors.people[id].h.position
			if at.distance_to(here) > 2.1: continue
			if n.down(): _add("Drag", at, player.grab.bind(id))
			elif n.alarm == "" and n.act != "sleep": _add("Talk to %s" % (n.first_name() if n.knows_player or n.trust > 0.0 else "them"), at + Vector3(0, 1.2, 0), talk.bind(id))
		if player.car.to_local(here).length() < 2.7:
			var l := player.car.to_local(here)
			if p.seat >= 0 and l.x > .4: _add("Take them out of the seat", player.car.global_transform * Vector3(1.0, .9, 0), func() -> void: Sound.at("car_door", player.car.position, -2.0); sim.unseat(), -4.0)
			if l.z > 2.2 and not p.trunk.is_empty(): _add("Open the trunk", player.car.global_transform * Vector3(0, .8, 2.3), unload)
			if p.seats > .05 and p.items.get("bleach", 0) > 0 and p.trunk.is_empty() and p.seat < 0: _add("Wash out the car", player.car.global_transform * Vector3(0, .9, 1.6), func() -> void: p.items["bleach"] -= 1; p.seats = 0.0; pass_time(40.0, "Bleach and the windows down. It will smell like a swimming pool until March."))
			_add("Drive" if sim.motor.cur.own else "Drive the %s" % Motor.NAME.get(p.car_type, "car"), player.car.position + Vector3(0, .8, 0), player.enter_car)
		wheels.offers(here)
		for o: Dictionary in sim.goods.loose: if o.pos.distance_to(here + Vector3(0, .5, 0)) < 1.5: _add("Pick up the %s" % Goods.of(o.k).name, o.pos, lift_up.bind(o), .1)
		for c: Dictionary in sim.map.payphones: if c.pos.distance_to(p.pos) < 1.5: _add("Use the phone", c.pos + Vector3(0, 1.4, 0), phone)
		var st := sim.buses.near(p.pos)
		if st >= 0: _add("Wait for the bus", sim.buses.stops[st].sign + Vector3(0, 1.3, 0), bus.bind(st), .3)
		for b in sim.map.benches: if b.pos.distance_to(p.pos) < 1.7: _add("Sit a while", b.pos, bench)
		for q: Array in sim.map.props:
			if q[0] == "news" and q[1].distance_to(p.pos) < 1.7: _add("Buy a paper  (25 cents)", q[1] + Vector3(0, .8, 0), paper)
		for t: Dictionary in sim.traces:
			if t.type in ["casing", "object"] and not t.found and t.quality > .02 and fx.spot(t).distance_to(here) < 1.3: _add("Pick it up", fx.spot(t), pick_up.bind(t), -.6)
		if not fx.notice.is_empty():
			for q: Vector3 in fx.notices: if Vector2(q.x - here.x, q.z - here.z).length() < 1.6: _add("Read the notice", q, notice, .3)
		if not sim.leavings.can_throw(sim).is_empty() and bi_out(p.pos):
			for d in sim.map.dumpsters: if d.distance_to(p.pos) < 2.2: _add("Throw something away", d + Vector3(0, 1.1, 0), throw_away.bind("dumpster", d), .4)
			var sea := CityMap.water_by(here, 2.6)
			if sea != Vector3.INF: _add("Throw something in the water", sea, throw_away.bind("water", sea), .4)
		_doorstep(here)
		var bi := sim.map.building_at(p.pos)
		if bi >= 0: _inside(sim.map.buildings[bi])
		elif p.weapon == "hands":
			for q in sim.map.buildings:
				if absf(q.door.x - p.pos.x) < 4.0 and q.kind != "apts" and q.outside.distance_to(p.pos) < 3.2 and q.door.distance_to(p.pos) < 1.9 and not sim.is_open(q): _add("Closed", q.door + Vector3(0, 1.2, 0), func() -> void: Sound.at("door_locked", q.door); hud.note("Closed until later.", 2.0))
	if p.items.get("rags", 0) > 0 and _to_wipe(): hint("wipe", "Hold %s to wipe down what you touched. It takes a while." % Settings.key_name("scrub"))
	if marks.near(p.pos, .9) > .3 and p.items.get("rags", 0) > 0: hint("scrub", "Hold %s to clean." % Settings.key_name("scrub"))
	var best := 1e9; var look := player.look_dir(); var eye := player.cam.global_position
	for a: Dictionary in acts:
		var s: float = a.at.distance_to(here + Vector3(0, 1, 0)) + a.bias - (a.at - eye).normalized().dot(look) * 1.6
		if s < best: best = s; used = a
	hud.prompt.text = "" if used.is_empty() else "%s   %s" % [Settings.key_name("use"), used.text]
	chance = {}
	if player.driving and absf(player.car_v) < .3 and sim.lure.in_car:
		var k := CarDeed.offer_car(sim); if k != "": chance = {"id": sim.lure.who, "kind": k}; hud.prompt.text += "\n%s   %s%s" % [Settings.key_name("deed"), "Reach across", "  (hold)" if k == "car_hands" else ""]
	if not player.driving and p.dragging < 0 and player.swing_t < 0.0:  # somebody within reach
		var near := 1e9
		for id: int in actors.people:
			var d: float = actors.people[id].h.position.distance_to(here); if d > 2.2 or d > near: continue
			var k := Deed.offer(sim, actors, id, here); if k != "" and (actors.people[id].h.position - here).normalized().dot(player.forward()) > (.35 if p.at_hand() == "hands" and not p.sneaking else -.2): near = d; chance = {"id": id, "kind": k}
		if not chance.is_empty() and p.stamina <= .25: hud.prompt.text += ("\n" if hud.prompt.text != "" else "") + "Out of breath"; chance = {}
		if not chance.is_empty(): hint("deed", "%s when you are close enough to somebody. From behind, sitting down or asleep they have less of a chance. Clicking still just hits them." % Settings.key_name("deed"), 8.0); hud.prompt.text += ("\n" if hud.prompt.text != "" else "") + "%s   %s%s" % [Settings.key_name("deed"), Deed.label(chance.kind), "  (hold)" if chance.kind in Deed.LONG else ""]
	taking.look()
	if not taking.best.is_empty(): hud.prompt.text += ("\n" if hud.prompt.text != "" else "") + "%s   %s" % [Settings.key_name("take"), taking.best.text]

func lift_up(o: Dictionary) -> void:
	if taking.full(): return
	sim.goods.pick_up(sim, o); Sound.at("cloth", player.position, -12.0)
	if o.k in Goods.WEAPONS: sim.player.weapon = o.k
	elif o.k != "bag": player.held.take_out(o.k)

## --- doors ---
var doorstep := Doorstep.new()
var opened := {}   ## doors he has pushed open himself
func _may_open(d: Dictionary, _p: Vector3) -> bool:
	if state == "title" or auto and all_open: return true
	if opened.has(Locks.key(d.b, d.unit)): return true
	var bd := sim.map.buildings[d.b]
	if d.unit < 0 or bd.kind != "apts": return sim.locks.lets_in(sim, d.b, d.unit)
	return d.b == sim.player.home and d.unit == sim.player.unit and not sim.player.evicted or Locks.key(d.b, d.unit) in sim.locks.keys or sim.clock.seconds < sim.locks.welcome.get(Locks.key(d.b, d.unit), -1.0)
var all_open := true       ## the walk-through test opens every door

func _doorstep(here: Vector3) -> void:
	for k: String in opened.keys():
		var b := sim.map.buildings[int(k.get_slice("/", 0))]; if absf(b.door.x - CityMap.ground(here).x) + absf(b.door.z - CityMap.ground(here).z) > 60.0: opened.erase(k)
	for d: Dictionary in world.doors:
		if doorstep.phase not in ["", "shut"] and doorstep.d.pos == d.pos: continue
		if d.swing > .2 or absf(d.pos.x - here.x) > 1.7 or absf(d.pos.z - here.z) > 1.7 or _may_open(d, here): continue
		var b := sim.map.buildings[d.b]; if b.kind != "apts" or d.pos.distance_to(here) > 1.7: continue
		var q := CityMap.to_local(b, here); if d.unit >= 0 and sim.map.unit_at(b, here) == d.unit: opened[Locks.key(d.b, d.unit)] = true; continue  # from the inside there is a latch
		_add("The door" if d.unit < 0 else "Number %d" % CityMap.number(b, d.unit), d.pos + Vector3(0, 1.3, 0), door_menu.bind(d), .2 if q.y > 0 else .0)

func door_menu(d: Dictionary) -> void:
	_hold(); var p := sim.player; var k := Locks.key(d.b, d.unit); var tool: bool = p.items.get("hammer", 0) > 0; var b := sim.map.buildings[d.b]
	hud.choose(b.name if d.unit < 0 else "%s, number %d" % [b.name, CityMap.number(b, d.unit)], [
		{"text": "Knock", "off": d.unit < 0, "fn": knock.bind(d)},
		{"text": "Knock, and step away", "off": d.unit < 0, "fn": rap.bind(d)},
		{"text": "Listen", "off": d.unit < 0, "fn": listen.bind(d)},
		{"text": "Try the handle", "fn": func() -> void:
			if sim.locks.lets_in(sim, d.b, d.unit): opened[k] = true; Sound.at("door_open", d.pos, -16.0); sim.footfall(38.0); hint("inside", "Hold %s to go softly. Boards talk." % Settings.key_name("sneak"), 6.0)
			else: Sound.at("door_locked", d.pos, -10.0); sim.footfall(44.0); hud.note("Locked.", 2.0)},
		{"text": "Force it with the hammer" if tool else "Put a shoulder to it", "off": p.stamina < .2, "fn": force_door.bind(d, tool)}, {"text": "Leave it"}])

func force_door(d: Dictionary, tool: bool) -> void:
	if sim.locks.lets_in(sim, d.b, d.unit): opened[Locks.key(d.b, d.unit)] = true; Sound.at("door_open", d.pos, -10.0); hud.say("", "It wasn't locked."); return
	Sound.at("thud", d.pos, 4.0, .8, 12.0); player.recoil = .03
	if sim.locks.force(sim, d.b, d.unit, tool): opened[Locks.key(d.b, d.unit)] = true; Sound.at("break", d.pos, 2.0) if Sound.has("break") else Sound.at("hit", d.pos, 3.0, .6); hud.say("", "The frame gives. That was loud.")
	elif sim.locks.barred(sim, d.b, d.unit): hud.say("", ["There's a bar across it. On the inside.", "New wood in the frame. New steel behind it."][randi() % 2], 3.0)
	else: hud.say("", ["It holds.", "The wood complains and holds.", "Something cracked. It wasn't enough."][randi() % 3], 2.0)

func listen(d: Dictionary) -> void:
	var folk := sim.locks.household(sim, d.b, d.unit).filter(func(n: Npc) -> bool: return n.place == d.b and not n.hidden); var l := ""
	var up := folk.filter(func(n: Npc) -> bool: return n.act != "sleep")
	if folk.is_empty(): l = ["Nothing. A tap dripping.", "Nothing. The hum of an icebox.", "No one. You can hear a clock."][(d.b + d.unit) % 3]
	elif up.is_empty(): l = "Somebody breathing, slow. Asleep." if folk.size() == 1 else "Two people asleep. One of them snores."
	elif up.size() > 1: l = "Voices. %s." % ["A television under them", "Plates", "Somebody laughs"][(d.b + d.unit) % 3]
	else: l = {"eat": "A fork on a plate.", "sit": "A television, turned low.", "phone": "One half of a telephone call.", "cook": "A pan. Water running."}.get(up[0].pose, "Somebody moving around.")
	hud.say("", l, 3.0)

func knock(d: Dictionary) -> void:
	Sound.at("knock", d.pos, 0.0); var res := sim.locks.knock(sim, d.b, d.unit); var n: Npc = res.who
	await wait(1.2)
	if state != "play": return
	match res.how:
		"silence": hud.say("", "The light under the door goes out." if sim.clock.hour() > 21.5 or sim.clock.hour() < 7.5 else "A board creaks. Nobody says anything.", 3.0)
		"empty": hud.say("", "Nobody comes.", 2.5)
		_: doorstep.begin(d, res)

func rap(d: Dictionary) -> void:
	Sound.at("knock", d.pos, 0.0); var res := sim.lure.rap(sim, d.b, d.unit); await wait(2.2)
	if state != "play": return
	match res.how:
		"look": opened[Locks.key(d.b, d.unit)] = true; Sound.at("door_open", d.pos, -12.0); hud.say("Someone", ["Hello?", "Who is it? ...Hello?", "Very funny."][randi() % 3], 2.5)
		"lock": Sound.at("door_locked", d.pos, -6.0); hud.say("", ["A bolt goes across. Then another one.", "The light goes off. Somebody is standing very still."][randi() % 2], 3.0)
		"call": Sound.at("door_locked", d.pos, -6.0); hud.say("Through the door", "I'm calling the police. I'm dialing it right now.", 3.0)
		_: hud.say("", "Nobody comes.", 2.5)

func _get_out() -> void:
	if not player.leave_car(): hud.note("No room to open the door.", 2.0)
	elif sim.lure.in_car: sim.lure.get_out(sim); Sound.at("car_door", player.car.position, -4.0)

func _add(t: String, at: Vector3, fn: Callable, bias := 0.0) -> void:
	acts.append({"text": t, "at": at, "fn": fn, "bias": bias})

func _inside(b: Dictionary) -> void:
	var p := sim.player; var q := CityMap.to_local(b, p.pos)
	if b.kind == "apts":
		if b.has("tower") or b.has("landing"):
			for i: Dictionary in b.plan.items:
				if i.k == "elevator" and Vector2(i.u, i.v).distance_to(q) < 1.7: var up := b.has("landing"); _add("Elevator to %d" % sim.map.buildings[b.landing].nth if up else "Elevator to the lobby", CityMap.local(b, i.u, i.v, 1.2), elevator.bind(sim.map.buildings[b.landing] if up else b, up), .2); break
		if b.id != p.home or p.evicted: return
		var u: Dictionary = b.plan.units[p.unit]
		if q.x < u.u0 or q.x > u.u1 or q.y < u.v0 or q.y > u.v1: return
		for i: Dictionary in b.plan.items:
			if i.u < u.u0 or i.u > u.u1 or i.v < u.v0 or i.v > u.v1 or Vector2(i.u, i.v).distance_to(q) > 1.9: continue
			var at := CityMap.local(b, i.u, i.v, .8)
			match i.k:
				"calendar": _add("The calendar", at + Vector3(0, .7, 0), calendar)
				"bed", "mattress": _add("Lie down", at, bed)
				"dresser": _add("Change clothes", at, wardrobe)
				"kitchenette": _add("Sink and icebox", at, kitchen)
				"tv": _add("Turn on the television", at, tv)
				"table": _add("Rent envelope", at, rent)
		return
	for i in b.plan.spots.size():
		var s: Dictionary = b.plan.spots[i]
		if s.t == "queue" and Vector2(s.u, s.v).distance_to(q) < 1.7: _add("Counter", CityMap.local(b, s.u, s.v - .8, 1.1), counter.bind(b), .1); break
		if b.kind == "hotel" and s.t == "seat" and Vector2(s.u, s.v).distance_to(q) < 1.0: _add("Sit a while", CityMap.local(b, s.u, s.v, .5), bench); break
		if b.kind in ["bar", "diner", "cafe"] and s.t == "seat" and Vector2(s.u, s.v).distance_to(q) < 1.1: _add("Order", CityMap.local(b, s.u, s.v, .8), counter.bind(b)); break
	if b.kind == "laundry":
		for i: Dictionary in b.plan.items: if i.k == "washer" and Vector2(i.u, i.v).distance_to(q) < 1.6: _add("Wash clothes  ($1.25)", CityMap.local(b, i.u, i.v, .8), laundry); break
	if b.kind == "police":
		for i: Dictionary in b.plan.items: if i.k == "caseboard" and Vector2(i.u, i.v).distance_to(q) < 2.2: _add("Look at the board", CityMap.local(b, i.u, i.v, 1.5), board)

## Doors, a hum, numbers over the door. Whoever he is dragging comes too, and whoever is after him takes the next one.
const RIDERS := ["A man got in at four and we both watched the numbers.", "A woman with a dog. The dog looked at me the whole way.", "Somebody's perfume, still in here. Somebody's cigarettes.", "The inspection card is signed by a man named Ruiz. Every year, the same Ruiz.", "The mirror in the back wall is so people don't have to look at each other.", "It stopped at six. Nobody there. The doors took their time about it."]
func elevator(b: Dictionary, up: bool) -> void:
	if state == "scene": return
	state = "scene"; _hold(); var p := sim.player; var with_ := p.dragging; Sound.ui("elevator", -9.0); await wait(.9); hud.black_want = 1.0; await wait(.8)
	if state != "scene": return
	var to := sim.map.lift(b) if up else sim.map.lobby_lift(b); p.dragging = -1; actors.forget(); player.place(to, CityMap.heading(b, 2) if up else CityMap.heading(sim.map.buildings[b.tower], 0))
	if with_ >= 0: var v := sim.people[with_]; v.pos = to + Vector3(.75, 0, 0); v.place = b.id if up else b.tower
	for i in 45: sim.tick()
	await world.settle(player.position); await wait(2.6)
	if state != "scene": return
	_back()
	if with_ < 0 and not sim.police.pursuing and randf() < .3: hud.say("", RIDERS[randi() % RIDERS.size()])

## --- people ---
var _asked := {}           ## what has been said in this conversation
func talk(id: int) -> void:
	var n := sim.people[id]; var p := sim.player
	if id == sim.lure.who: led_menu(id); return
	_hold(); actors.talking = id; sim.held = id; player.pose = "" if player.first else "talk"; _asked = {}
	var first := not p.talked.has(str(id)); var last: float = p.talked.get(str(id), -1.0)
	p.talked[str(id)] = sim.clock.seconds
	var l := Talk.hello(n, sim, talk_r, last); var b := Lives.book(sim, n); b.n += 1
	if l[1] == "" and _easy(n) and talk_r.randf() < .30 + .35 * n.social: var o := Lives.opener(sim, n, talk_r); if o != "": l[0] = o
	Sound.voice(n.sex, n.pos + Vector3(0, 1.6, 0), 0.0)
	hud.hush(); hud.say(n.first_name(), l[0], 0.0, l[1])
	n.trust = minf(1.0, n.trust + (.10 if first else .02)); n.knows_player = n.knows_player or not first or n.trust > .15
	p.stability = minf(1.0, p.stability + (.012 if first else .002)); p.stress = maxf(0.0, p.stress - .02)
	_talk_menu(id)

## In a mood to tell a stranger anything at all.
func _easy(n: Npc) -> bool: return n.grief < .15 and sim.player.blood < .3 and (n.fear < .5 or n.knows_player and n.fear < .75)

## Nobody stands on a pavement for ever: the talkative last longer, and so do friends.
func _patience(n: Npc) -> int: return 2 + int(4.0 * n.social + 4.0 * n.trust - 2.5 * n.fear * float(not n.knows_player))

func _talk_menu(id: int) -> void:
	var n := sim.people[id]; var o := []
	var ask := func(key: String, text: String, line: Callable) -> void:
		if not _asked.has(key): o.append({"text": text, "fn": func() -> void: _asked[key] = true; _answer(id, line.call())})
	if _easy(n): for q: Array in Lives.asks(sim, n, _asked, talk_r).slice(0, 3): ask.call(q[0], q[0], q[1])
	if n.trust > .2: ask.call("how", "\"How have you been?\"", func() -> String: var l := Lives.opener(sim, n, talk_r) if _easy(n) and talk_r.randf() < .7 else ""; return l if l != "" else Talk.how(n, sim, talk_r))
	else: ask.call("do", "\"What do you do?\"", func() -> String: return Talk.does(n, sim, talk_r))
	ask.call("news", "\"What's the news?\"", func() -> String: return Talk.news(n, sim, talk_r))
	ask.call("saw", "\"See anything strange lately?\"", func() -> String: return Talk.saw(n, sim))
	ask.call("home", "\"You live around here?\"", func() -> String: n.suspicion = minf(1.0, n.suspicion + .04 * float(n.fear > .3)); return Talk.home(n, sim, talk_r))
	if not _asked.has("tell") and _easy(n):
		var t: Array = Lives.TELL[(id + sim.clock.day_index()) % Lives.TELL.size()]; ask.call("tell", t[0], func() -> String: n.trust = minf(1.0, n.trust + .03); return t[1][(id * 7 + sim.clock.day_index()) % t[1].size()])
	if n.job == "homeless" and not _asked.has("dollar"): o.append({"text": "Give a dollar", "off": sim.player.money < 1.0, "fn": func() -> void: _asked["dollar"] = true; sim.player.pay(1.0); n.trust = minf(1.0, n.trust + .2); sim.player.stability = minf(1.0, sim.player.stability + .02); _answer(id, "God bless you. I mean it.")})
	if Lure.ASKS.keys().any(func(k: String) -> bool: return sim.lure.may(sim, n, k)): o.append({"text": "Ask them to come along", "fn": ask_along.bind(id)})
	o.append({"text": "Leave them be"}); hud.choose(n.name if n.trust > 0.0 else "Stranger", o)

func _answer(id: int, line: String) -> void:
	var n := sim.people[id]; hud.hush(); if line == "": line = Talk.fresh(Talk.HOW, talk_r)
	if actors.people.has(id): Sound.voice(n.sex, actors.people[id].h.position + Vector3(0, 1.6, 0), 0.0)
	n.trust = minf(1.0, n.trust + .008); _asked["_"] = int(_asked.get("_", 0)) + 1
	if int(_asked["_"]) > _patience(n):  # they have somewhere to be
		hud.say(n.first_name(), line + "  " + Talk.fresh(Lives.DONE, talk_r), 7.0); return
	hud.say(n.first_name(), line); player.pose = "" if player.first else "talk"; actors.talking = id; sim.held = id; _talk_menu(id)

func ask_along(id: int) -> void:
	_hold(); var n := sim.people[id]; actors.talking = id; sim.held = id; var o := []
	for k: String in Lure.ASKS: if sim.lure.may(sim, n, k): o.append({"text": Lure.ASKS[k], "fn": func() -> void:
		var res := sim.lure.ask(sim, id, k); var l: Array = Talk.LED["yes_" + k] if res.yes else Talk.LED.no_fear if n.fear > .4 else Talk.LED.no; hud.hush(); hud.say(n.first_name(), l[talk_r.randi() % l.size()]); Sound.voice(n.sex, n.pos + Vector3(0, 1.6, 0), 0.0)
		if res.yes: hint("led", {"ride": "They walk with you to the car. Drive them home, or don't. Talk to them now and then.", "carry": "They follow you to the car.", "visit": "They follow you up to your room.", "walk": "They walk with you. It's the quiet that people remember."}[k], 8.0)})
	o.append({"text": "Never mind"}); hud.choose(n.name if n.trust > 0.0 else "Stranger", o)

func led_menu(id: int) -> void:
	_hold(); var n := sim.people[id]; actors.talking = id
	hud.choose(n.first_name(), [{"text": "Say something", "fn": func() -> void: sim.lure.chat(sim); hud.say(n.first_name(), Talk.fresh(Talk.LED.talk, talk_r), 5.0); Sound.voice(n.sex, player.position + Vector3(.6, 1.2, 0), -4.0)},
		{"text": "\"Get home safe.\"", "fn": func() -> void: sim.lure.part(sim, sim.lure.ease > .3 and not sim.lure.in_car or sim.lure._far(sim) < 60.0); hud.say(n.first_name(), "Okay. Good night, then.")}, {"text": "Say nothing"}])

## What the one beside him says when it changes.
func _led(pos: Vector3, data: Dictionary) -> void:
	var n := sim.people[data.who]; var l: Array = Talk.LED[data.what]; hud.say(n.first_name(), l[talk_r.randi() % l.size()], 4.0); Sound.voice(n.sex, pos + Vector3(0, 1.5, 0), 0.0 if data.what != "bolt" else 5.0)
	if data.what in ["home", "leave", "bolt"] and player.driving: Sound.at("car_door", player.car.position, -2.0)
	if data.what in ["home", "thanks"]: sim.player.stability = minf(1.0, sim.player.stability + .02); sim.player.notes.append({"home": "I took %s home. I waited until the light came on.", "thanks": "%s was here. Then they went home. That was all it was."}[data.what] % n.first_name())
	if data.what == "bolt": Sound.at("scream_f" if n.sex == 1 else "scream_m", pos + Vector3(0, 1.6, 0), 0.0, 1.0, 10.0)

## --- places ---
func _buy(what: String, cost: float, label: String, b: Dictionary, fn: Callable, off := false) -> Dictionary:
	return {"text": "%s   $%.2f" % [label, cost], "off": off or sim.player.money < cost, "fn": func() -> void: if sim.player.pay(cost, "cash", what, sim.clock.seconds): Sound.ui("register", -10.0); fn.call(); if state == "play" and not hud.busy(): counter(b)}

## Over the counter and into his hand.
func _hand(k: String, n := 1) -> Callable:
	return func() -> void: sim.goods.give(sim.player, k, n); player.held.take_out(k)

func _item(k: String, n := 1) -> Callable:
	return func() -> void: sim.player.items[k] = sim.player.items.get(k, 0) + n

func _eat(food: float, cheer := .0) -> Callable:
	return func() -> void: sim.player.hunger = maxf(0.0, sim.player.hunger - food); sim.player.stability = minf(1.0, sim.player.stability + cheer); Sound.ui("eat", -10.0)

func counter(b: Dictionary) -> void:
	var p := sim.player; var c := sim.prices(); var o := []; var body := "You have $%.2f." % p.money
	if not sim.is_open(b): hud.note("Nobody is serving.", 2.0); return
	_hold()
	match b.kind:
		"mart":
			o = [_buy("coffee", c.coffee, "Coffee to go", b, _hand("coffee")), _buy("sandwich", c.sandwich, "Cuban sandwich", b, _hand("sandwich")), _buy("soda", c.soda, "Soda", b, _hand("soda")), _buy("candy bar", c["candy bar"], "Candy bar", b, _hand("candy bar")), _buy("chips", c.chips, "Bag of chips", b, _hand("chips")), _buy("cigarettes", c.cigarettes, "Cigarettes", b, _hand("cigarettes")), {"text": "Newspaper   $%.2f" % sim.price("paper"), "off": sim.media.editions.is_empty() or p.money < sim.price("paper"), "fn": paper}, _buy("rags", c.rags, "Rags", b, _item("rags", 2)), _buy("bandage", c.bandage, "Bandages", b, _item("bandage")), _buy("gas", 6.0, "Can of gas for the car", b, func() -> void: p.gas = minf(1.0, p.gas + .35), p.gas > .9)]
			if Work.hiring(sim, b): o.push_front({"text": "Ask about the card in the window", "fn": Work.ask.bind(self, b)})
			elif b.id == p.job_b and not p.fired: var so := _shift_option(); o.push_front(so); o.insert(1, {"text": "Let the night go by", "off": so.off, "fn": shift.bind(true)})
		"diner", "cafe": o = [_buy("coffee", c.coffee, "Coffee", b, func() -> void: p.fatigue = maxf(0.0, p.fatigue - .07); Sound.ui("eat", -12.0)), _buy("breakfast", c.breakfast, "Eggs and toast", b, _eat(.6, .01)), _buy("dinner", c.dinner, "Plate of the day", b, _eat(.85, .02)), {"text": "Sit for an hour", "fn": pass_time.bind(60.0, "The ceiling fan turns.")}]
		"bar", "club": o = [_buy("beer", c.beer, "Beer", b, _hand("beer")), {"text": "The man by the jukebox", "off": sim.clock.hour() > 3.0 and sim.clock.hour() < 21.0, "fn": func() -> void: taking.selling(b, false)}, {"text": "Listen to the room for an hour", "fn": func() -> void: p.stability = minf(1.0, p.stability + .03); pass_time(60.0, "Voices. Glass. Nobody asks me anything.")}]
		"pharmacy": o = [_buy("aspirin", c.aspirin, "Aspirin", b, _hand("aspirin")), _buy("magazine", c.magazine, "Magazine", b, _hand("magazine")), _buy("umbrella", c.umbrella, "Umbrella", b, _hand("umbrella"), p.items.has("umbrella")), _buy("bandage", c.bandage, "Bandages", b, _item("bandage")), _buy("bleach", c.bleach, "Bleach", b, _item("bleach")), _buy("dye", c.dye, "Hair dye, brown", b, func() -> void: p.hair = 1; _dress()), _buy("dye", c.dye, "Hair dye, black", b, func() -> void: p.hair = 0; _dress()), _buy("glasses", c.glasses, "Reading glasses", b, func() -> void: p.glasses = true; _dress(), p.glasses)]
		"hardware": o = [_buy("flashlight", c.flashlight, "Flashlight", b, _hand("flashlight"), p.items.has("flashlight")), _buy("gloves", c.gloves, "Leather work gloves", b, _item("gloves"), p.items.has("gloves")), _buy("rags", c.rags, "Rags", b, _item("rags", 2)), _buy("hammer", c.hammer, "Claw hammer", b, _item("hammer"), p.items.has("hammer")), _buy("knife", c.knife, "Utility knife", b, _item("knife"), p.items.has("knife")), _buy("paint", c.paint, "Have the car painted grey", b, func() -> void: p.car_color = 7; sim.motor.cur.painted = true; player.paint_car())]
		"garage": body = "A man under a lift. His feet say hello."; o = wheels.garage(b)
		"pawn": o = [{"text": "Sell something", "fn": func() -> void: taking.selling(b, true)}, _buy("pistol", c.pistol, "Revolver, papers signed", b, func() -> void: _item("pistol").call(); p.gun += 1; p.records.append({"what": "pistol", "cost": c.pistol, "time": sim.clock.seconds, "by": "form"}), p.items.has("pistol")), _buy("rounds", c.rounds, "Box of cartridges", b, func() -> void: p.rounds += 12), {"text": "Sell your watch?   $18", "off": hints.has("watch_sold"), "fn": func() -> void: hints["watch_sold"] = true; p.money += 18.0; counter(b)}]
		"thrift":
			for k: String in PlayerState.OUTFITS: if not k in p.closet: o.append(_buy(k, c.jacket if "jacket" in k or "suit" in k else c.shirt, k.capitalize(), b, func() -> void: p.closet.append(k)))
			for k: String in PlayerState.SOLES: if not k in p.pairs: o.append(_buy("shoes", c.shoes, k.capitalize() + ", size ten", b, func() -> void: p.pairs.append(k)))
		"barber": o = [_buy("haircut", c.haircut, "Cut and shave", b, func() -> void: p.beard = 0.0; p.hairlen = 0; p.stability = minf(1.0, p.stability + .015); _dress())]
		"clinic": o = [_buy("checkup", c.checkup, "See the doctor", b, func() -> void: _treat(1.0); if p.pain() > .15: p.records.append({"what": "clinic", "cost": 45.0, "time": sim.clock.seconds, "by": "chart"}); hud.say("Doctor", "And how did you say this happened?"))]
		"laundry": o = [{"text": "Wash clothes   $1.25", "off": p.money < 1.25, "fn": laundry}]
		"hotel": o = [_buy("room", 28.0, "A room until morning", b, func() -> void: sleep_until(8.0))]
		"records": o = [{"text": "Listen to a record", "fn": func() -> void: p.stress = maxf(0.0, p.stress - .08); pass_time(20.0, "Side B is always better.")}]
		"office":
			if b.name == "Biscayne Travel": o = [{"text": "One-way ticket, new name   $%.2f" % c.ticket, "off": p.money < c.ticket, "fn": leave_town}]; body += "\nPosters of places where nobody knows you."
			elif b.name == "Alton Labor Hall": o = [{"text": "Take a day's work   (until 5 PM, about $33)", "off": sim.clock.hour() > 11.0 or p.worked_today == sim.clock.day_index(), "fn": labor}]
			else: body = "\"Do you have an appointment?\""
		"police": body = "The desk sergeant looks up, then down again."; o = [{"text": "Ask if there's any news", "fn": func() -> void: hud.say("Sergeant", "If there was, you'd read it in the paper like I do.")}]
	var due := sim.theft.owed(b.id)
	if due > 0.0: o.push_front({"text": "Put it back", "fn": func() -> void: sim.theft.put_back(sim, b.id); player.held.told.emit(); hud.say("The clerk", "Uh-huh.", 2.0)}); o.push_front({"text": "Pay for what's under your shirt   $%.2f" % due, "off": p.money < due, "fn": func() -> void: if p.pay(due): sim.theft.settle(b.id); Sound.ui("register", -10.0); counter(b)})
	if b.kind != "police" and sim.clock.seconds < sim.theft.barred.get(b.id, -1.0): o = []; body = "\"Not you. Out.\""
	o.append({"text": "Never mind"})
	hud.choose(b.name, o, body)

func _dress() -> void:
	player.human.dress(sim.player.look())

func _treat(k: float) -> void:
	for w: Dictionary in sim.player.wounds: w.treated = true; w.severity *= 1.0 - .5 * k

func wardrobe() -> void:
	_hold(); var o := []
	for k: String in sim.player.closet:
		var d: float = sim.player.dirty.get(k, 0.0)
		o.append({"text": k.capitalize() + ("   (stained)" if d > .05 else "") + ("   (wearing)" if k == sim.player.outfit else ""), "fn": change.bind(k)})
	if not sim.player.dirty.values().filter(func(x: float) -> bool: return x > .05).is_empty(): o.append({"text": "Put the stained ones in a grocery bag", "fn": func() -> void: sim.leavings.pack(sim); Sound.ui("paper", -8.0); hud.say("", "Rolled up, under a loaf of bread. I don't have that many shirts.", 3.5)})
	for k: String in sim.player.pairs:
		var worn: bool = k == sim.player.pair
		if sim.player.pairs.size() > 1: o.append({"text": k.capitalize() + ("   (wearing)" if worn else "") + ("   (something in the stitching)" if sim.player.soaked.get(k, 0.0) > .05 else ""), "fn": func() -> void: _shoes(k)})
	o.append({"text": "Leave it"}); hud.choose("Clothes", o)

func _shoes(k: String) -> void:
	_hold(); hud.choose(k.capitalize(), [{"text": "Put them on", "off": k == sim.player.pair, "fn": func() -> void: sim.player.pair = k; sim.player.shoes = 0.0; Sound.ui("cloth", -6.0)}, {"text": "Into the grocery bag with them", "fn": func() -> void: sim.leavings.box(sim, k); Sound.ui("paper", -8.0); hud.say("", "Good shoes. They only did what I did.", 3.0)}, {"text": "Leave them"}])

func change(k: String) -> void:
	var p := sim.player
	p.dirty[p.outfit] = p.blood
	p.outfit = k; p.blood = p.dirty.get(k, 0.0); p.dirty.erase(k); _dress(); Sound.ui("cloth", -4.0)

func kitchen() -> void:
	_hold(); var p := sim.player
	hud.choose("Kitchen", [{"text": "Eat what there is", "off": p.items.get("groceries", 3) <= 0, "fn": func() -> void: p.items["groceries"] = p.items.get("groceries", 3) - 1; _eat(.35).call(); hud.say("", "Beans, cold. It counts.")}, {"text": "Wash your hands and face", "fn": func() -> void: Sound.ui("scrub", -6.0); p.shoes = 0.0; p.stress = maxf(0.0, p.stress - .04); p.blood = maxf(0.0, p.blood - .35); if p.blood > .05: hud.say("", "It's off my hands. It's still in the cloth.")},
		{"text": "Soak the clothes in bleach", "off": p.items.get("bleach", 0) < 1, "fn": func() -> void: p.items["bleach"] -= 1; p.dirty.clear(); p.soaked.clear(); p.blood = 0.0; pass_time(30.0, "The smell stays in the room.")}, {"text": "Bandage yourself", "off": p.items.get("bandage", 0) < 1 or p.wounds.is_empty(), "fn": func() -> void: p.items["bandage"] -= 1; _treat(.4); Sound.ui("cloth", -4.0)}, {"text": "Nothing"}])

func laundry() -> void:
	if not sim.player.pay(1.25): hud.note("Not enough change.", 2.0); return
	Sound.ui("coin"); sim.player.dirty.clear()
	if sim.player.blood > .1: for n in sim.people: if n.place == sim.map.building_at(sim.player.pos) and not n.hidden and randf() < .7: sim.remember(n, "blood_person", sim.player.pos, Senses.observe(sim.rng.witness, sim.player.attrs(), .8, .2, false, 1.0), .8, .2, sim._recent_incident(sim.player.pos))
	sim.player.blood = 0.0; pass_time(40.0, "Around and around.")

func tv() -> void:
	_hold(); Sound.ui("radio_static", -14.0)
	var l: Array = sim.media.radio if not sim.media.radio.is_empty() else ["Tonight's lottery numbers are four, nineteen, twenty-two.", "Eighty-four degrees at the airport."]
	for x: String in l.slice(0, 3): hud.say("Television", x)
	pass_time(15.0, "")

func rent() -> void:
	_hold(); var p := sim.player; var due := p.rent_due_day - sim.clock.day_index()
	hud.choose("Rent", [{"text": "Put $%.0f in the envelope" % sim.rent(), "off": p.money < sim.rent(), "fn": func() -> void: p.pay(sim.rent()); p.rent_due_day += 7; p.rent_late = 0; Sound.ui("paper"); hud.say("", "Another week with a door that locks.")}, {"text": "Not today"}], "Due %s." % ("in %d days" % due if due > 0 else "now. %d days late" % p.rent_late if p.rent_late > 0 else "today"))

func paper() -> void:
	if sim.media.editions.is_empty(): hud.note("Yesterday's edition. Come back in the morning.", 3.0); return
	if not sim.player.pay(sim.price("paper")): hud.note("Not even a quarter.", 2.0); return
	Sound.ui("coin"); Sound.ui("paper"); paper_unread = false; sim.goods.paper = sim.media.editions[-1]
	if not sim.goods.has(sim.player, "newspaper"): sim.goods.give(sim.player, "newspaper")
	player.held.take_out("newspaper"); hint("read", "%s opens it. Hold %s to read it closely; you can walk while you do. %s puts it away." % [Settings.key_name("attack"), Settings.key_name("aim"), Settings.key_name("stow")], 7.0)

func bench() -> void:
	_hold(); hud.choose("Sit a while", [{"text": "Half an hour", "fn": pass_time.bind(30.0, "")}, {"text": "Two hours", "fn": pass_time.bind(120.0, "")}, {"text": "Get up"}])

## Seventy-five cents, exact change, and everybody on it looks at you once.
func bus(from: int) -> void:
	_hold(); var p := sim.player; var b := sim.buses; var h := sim.clock.hour()
	if not Buses.running(h): _back(); hud.say("", "The last one went at one. There won't be another till five."); return
	var o := []; var here: Dictionary = b.stops[from]
	for i in b.stops.size():
		var q: Dictionary = b.stops[i]; if q.pos.distance_to(here.pos) < 120.0 or o.any(func(x: Dictionary) -> bool: return x.text.begins_with(_stop_name(q))): continue
		o.append({"text": "%s   (75 cents)" % _stop_name(q), "off": p.money < Buses.FARE, "fn": _ride_bus.bind(from, i)})
	o.append({"text": "Walk"}); hud.choose("Bus stop", o, "%s. One comes every %d minutes or so." % [_stop_name(here), int(Buses.gap(h) / 3.0)])

func _stop_name(q: Dictionary) -> String: return "%s, %s" % [q.name, {"South Beach": "the Beach", "Flamingo": "the Beach", "Alton Road": "the Bay side"}.get(q.area, q.area)]

func _ride_bus(from: int, to: int) -> void:
	var p := sim.player; var a: Dictionary = sim.buses.stops[from]; var z: Dictionary = sim.buses.stops[to]
	if p.blood > .22 or p.weapon_out and p.weapon != "hands" or p.evidently():
		hud.say("Driver", "No. Nope. Not on my bus."); Sound.at("bus_door", player.position + player.forward() * 2.0, -2.0); sim.police.call_in(sim, "suspicious", p.pos, -1, Senses.observe(sim.rng.witness, p.attrs(), .8, .4, p.weapon_out, 1.0), "a bus driver"); p.stress = minf(1.0, p.stress + .2); return
	p.pay(Buses.FARE); Sound.ui("coin", -8.0)
	state = "scene"; player.control = false; used = {}; hud.prompt.text = ""; hud.black_want = 1.0; await wait(.7); Sound.ui("bus_brake", -8.0); await wait(1.0); Sound.ui("bus_door", -6.0)
	var minutes: float = Buses.gap(sim.clock.hour()) / 3.0 * sim.rng.world.randf_range(.15, .9) + a.pos.distance_to(z.pos) / 6.5 * CitySim.SCALE / 60.0 * .30 + 6.0 + (9.0 if a.name != z.name else 0.0)
	while minutes > 0.0 and state == "scene": var m: float = minf(minutes, 30.0); minutes -= m; sim.skip(m); await get_tree().process_frame
	if state != "scene": return
	var out_: float = signf((CityMap.on_road(z.sign).pos - z.sign).x); player.place(z.sign + Vector3(out_ * .5, 0, 1.0), -out_ * PI * -.5); await world.settle(player.position); Sound.ui("bus_door", -4.0); _back()
	var late := sim.clock.hour() > 21.5 or sim.clock.hour() < 5.8; hud.note("%s\n%s" % [_stop_name(z), sim.clock.time_text()], 4.0)
	hud.say("", (["Four of us. Everybody sat where they could see the doors.", "The driver watched me in the big mirror the whole way.", "A woman moved up to the front when I sat down."] if sim.media.stage >= 2 else ["Just me and a man asleep against the glass.", "The lights inside make mirrors of all the windows."] if late else ["Somebody's radio. Somebody's groceries. Nobody's looking at anybody.", "I stood the whole way. Nobody asked me to.", "You can see into the second floors from a bus."])[randi() % 2], 4.0)

func phone() -> void:
	_hold(); player.pose = "phone"; var p := sim.player; var broke := p.money < .25
	hud.choose("Payphone", [{"text": "Call in sick", "off": broke or p.fired, "fn": func() -> void: p.pay(.25); Sound.ui("phone_dial"); p.worked_today = sim.clock.day_index(); p.warned += 1; hud.say(Work.boss(Work.place(sim)), "Again? Fine. It's your paycheck.") if p.warned < 4 else _fire()}, {"text": "Time and temperature", "off": broke, "fn": func() -> void: p.pay(.25); Sound.ui("phone_dial"); hud.say("Recording", "At the tone, %s. %d degrees. %s." % [sim.clock.time_text(), int(sim.weather.temp_c * 1.8 + 32), Weather.NAMES[sim.weather.state].capitalize()])},
		{"text": "Call the police and say nothing", "off": broke, "fn": func() -> void: p.pay(.25); Sound.ui("phone_dial"); sim.police.call_in(sim, "suspicious", p.pos, -1, {}, "a silent caller"); hud.say("Dispatcher", "Beach Police. Hello? Hello?")}, {"text": "Hang up"}])

func _fire() -> void:
	sim.player.fired = true; sim.player.work["last"] = sim.player.job_b; hud.say(Work.boss(Work.place(sim)), "Don't bother coming in. Any night.")

func weapons() -> void:
	_hold(); var p := sim.player; var o := [{"text": "Empty hands", "fn": func() -> void: p.weapon = "hands"; p.tucked = ""; p.weapon_out = false; player.held.put_away()}]
	if p.weapon != "hands": o.append({"text": "Put the %s away, but close" % p.weapon, "fn": func() -> void: p.tucked = p.weapon; p.weapon = "hands"; p.weapon_out = false; Sound.at("cloth", player.position, -8.0)})
	else: for k: String in ["knife", "hammer", "pistol"]: if p.items.get(k, 0) > 0 and p.tucked != k: o.append({"text": "Keep the %s close, out of sight" % k, "fn": func() -> void: p.tucked = k; hud.note("Under the shirt, where a hand finds it.", 2.5)})
	for k: String in ["knife", "hammer", "pistol"]: if p.items.get(k, 0) > 0: o.append({"text": k.capitalize() + ("   (%d rounds)" % p.rounds if k == "pistol" else "") + ("   shows under this shirt" if p.shows(k) else ""), "fn": func() -> void: player.held.put_away(); p.weapon = k})
	for k: String in p.items: if p.items[k] > 0 and k not in Goods.WEAPONS and k not in ["groceries", "bag", "gloves"] and k != p.hand: o.append({"text": "Take out the %s%s" % [Goods.of(k).name, "   (%d)" % p.items[k] if p.items[k] > 1 else ""], "fn": func() -> void: player.held.take_out(k)})
	if p.items.get("gloves", 0) > 0: o.append({"text": "Take the gloves off" if p.gloves else "Put the gloves on", "fn": func() -> void: p.gloves = not p.gloves; Sound.at("cloth", player.position, -8.0); hud.note("Off." if not p.gloves else "On. It is too warm for them, and anybody can see that." if sim.weather.temp_c > 18.0 else "On.", 3.0)})
	if p.items.get("bandage", 0) > 0 and not p.wounds.is_empty(): o.append({"text": "Use a bandage", "fn": func() -> void: p.items["bandage"] -= 1; _treat(.3)})
	o.append({"text": "Leave it"}); hud.choose("Pockets", o, "Carrying: " + (", ".join(p.items.keys().filter(func(k: String) -> bool: return p.items[k] > 0 and k != "groceries").map(func(k: String) -> String: return Goods.a(k) if p.items[k] == 1 else "%s x%d" % [Goods.of(k).name, p.items[k]]))) if p.items.keys().any(func(k: String) -> bool: return p.items[k] > 0 and k != "groceries") else "nothing" + ". $%.2f." % p.money)

func board() -> void:
	_hold()
	if sim.cases.cases.is_empty(): hud.notebook("Case board", [["", "Stolen bicycles. A lost parrot. Nothing with string on it."]]); return
	var s := []
	for c: Dictionary in sim.cases.cases:
		if c.status == "merged": continue
		s.append(["Case %d%s" % [c.id + 1, "  (linked: %d)" % c.incidents.size() if c.incidents.size() > 1 else ""], "Looking for: %s.\n%s" % [sim.cases.describe(c), "\n".join(c.trail.slice(-3).map(func(t: Dictionary) -> String: return "- " + t.text))]])
	hud.notebook("Case board", s.slice(-3))

func notebook() -> void:
	_hold(); Sound.ui("paper", -8.0); var p := sim.player; var wd := sim.clock.weekday()
	var feel := []
	feel.append("I'm starving." if p.hunger > .8 else "I could eat." if p.hunger > .5 else "I've eaten."); feel.append("I can barely stand." if p.fatigue > .8 else "Tired." if p.fatigue > .5 else "Awake enough.")
	feel.append("It is very loud in here." if p.stability < .3 else "It comes and goes." if p.stability < .6 else "Mostly quiet inside."); if p.pain() > .1: feel.append("I'm hurt.")
	var know := []
	if sim.media.killings > 0: know.append("The paper counts %d." % sim.media.killings)
	for e: Dictionary in sim.media.editions.slice(-2): know.append("%s: %s" % [e.date.get_slice(",", 0), e.headline])
	for x: String in p.notes.slice(-3): know.append(x)
	hud.notebook("%s, %s" % [SimClock.DAYS[wd], sim.clock.time_text()], [["Me", " ".join(feel)]] + way.page() + [ ["Money", "$%.2f. Rent is $%.0f, due %s." % [p.money, sim.rent(), "in %d days" % (p.rent_due_day - sim.clock.day_index()) if p.rent_due_day > sim.clock.day_index() else "now"]], ["Outside", "\n".join(know) if know else "Nothing about me."], ["", "A ticket out, with a new name, is $640 at Biscayne Travel."]])

## --- letting time go ---
## Why he can't just let the days run yet, or "".
func unfinished() -> String:
	var p := sim.player
	if p.evicted: return "There is no wall to hang it on."
	if sim.police.pursuing or p.wanted: return "They're looking for me now."
	if p.dragging >= 0 or p.seat >= 0 or not p.trunk.is_empty(): return "Not with somebody in the car."
	if p.blood > .12: return "There's blood on me. Wash first."
	if p.pain() > .35: return "I'm bleeding. That first."
	if not visit.is_empty(): return "A man wants to talk to me. He'll be back."
	for i: int in sim._bodies:
		var v := sim.people[i]
		if not v.gone and v.stash == "" and sim.map.building_at(v.pos) == p.home and sim.map.unit_at(sim.map.buildings[p.home], v.pos) == p.unit: return "There is someone on my floor."
	return ""

func season_left() -> int:
	var d := sim.clock.date(); var m: int = d.month; var to: int = [3, 3, 6, 6, 6, 9, 9, 9, 12, 12, 12, 3][m - 1]; var y: int = d.year + (1 if m == 12 else 0)
	return maxi(8, int((Time.get_unix_time_from_datetime_dict({"year": y, "month": to, "day": 1, "hour": 0, "minute": 0, "second": 0}) - sim.clock.unix()) / 86400.0) + 1)

func calendar() -> void:
	_hold(); var no := unfinished(); var o := []; var p := sim.player; var s := season_left()
	for a: Array in [["Let a few days go", 3], ["Let a week go", 7], ["Let two weeks go", 14], ["Let a month go", 30], ["Until the season turns   (%d days)" % s, s]]: o.append({"text": a[0], "off": no != "", "fn": let_go.bind(a[1])})
	o.append({"text": "Leave it"})
	var mood := "It's quiet in here. It could stay quiet for a while." if p.urge < .25 else "I go to work. I come home. That's all anybody does." if p.urge < .55 else "The days are getting harder to be inside of." if p.urge < .8 else "I don't trust myself with a whole week."
	hud.choose("The calendar", o, no if no != "" else sim.clock.date_text() + ".\n" + mood)

const STOPS := {"DETECTIVE": "A detective's card under the door. Beach Police. \"Will try again.\"", "WARRANT": "The same car has been across the street since morning. Two men in it.", "RENT": "The landlord stood in the doorway until I looked up. Rent.", "EVICTED": "My things were on the landing. The lock was new.", "FIRED": "The manager had my last envelope ready.",
	"BROKE": "Three days on crackers. I can't let this run.", "SERIAL": "It was on every front page this morning. One man, they said.", "BODY_FOUND": "It's in the paper. They found somebody.", "PURSUIT": "There were sirens and they were for me.", "STOPPED": "A patrolman wrote my name down."}

func let_go(days: int) -> void:
	if state == "scene": return
	state = "scene"; player.control = false; used = {}; hud.prompt.text = ""; hud.hush(); hud.black_want = 1.0
	await wait(.9)
	var al := hud.almanac(sim); hud.black_want = 0.0; hud.black = 0.0; Sound.quiet(); var pace := .34 if days <= 7 else .16 if days <= 14 else .085; var stop := ""; var from := sim.clock.day_index()
	for d in days:
		var t0 := Time.get_ticks_msec(); stop = sim.years.pass_day(sim)
		if d % 7 == 0: Sound.ui("paper", -16.0)
		while (Time.get_ticks_msec() - t0) / 1000.0 < pace * (.15 if auto or Input.is_action_pressed("ui_accept") else 1.0): await get_tree().process_frame
		if state != "scene": hud.almanac_off(); return
		if stop != "" or sim.over != "": break
	if stop != "": al.why = STOPS.get(stop, ""); Sound.ui("sting", -8.0); await wait(3.6)
	else: await wait(1.0)
	sim.years.land(sim); hud.black = 1.0; hud.black_want = 1.0; hud.almanac_off()
	actors.forget(); var at: Vector3 = sim.home_pos(-1) if not sim.player.evicted else sim.map.buildings[sim.player.home].outside; player.place(at, player.yaw); await world.settle(at); fx.refresh_notices(); _dress()
	if state != "scene": return
	_back(); hud.note("%s\n%s" % [sim.clock.date_text(), sim.clock.time_text()], 6.0)
	if stop == "": hud.say("", ["%d days. I could tell you what I had for dinner on every one." % (sim.clock.day_index() - from), "The light's different. That's how I know.", "Nobody said anything the whole time. That's the good kind of nothing."][randi() % 3] if sim.player.urge < .7 else "I made it this far. It costs more every time.")
	if not sim.player.evicted: save_game(true)

## --- time passing ---
func pass_time(minutes: float, line: String, sleeping := false) -> void:
	if state == "scene": return
	state = "scene"; player.control = false; used = {}; hud.prompt.text = ""; hud.black_want = 1.0
	await wait(.8)
	var left := minutes
	while left > 0.0 and state == "scene":
		var m := minf(left, 60.0); left -= m
		sim.skip(m, sleeping); await get_tree().process_frame
	if state != "scene": return
	_back()
	if line != "": hud.say("", line)
	hud.note(sim.clock.time_text(), 3.0)

func _back() -> void:
	state = "play"; hud.black_want = 0.0
	if not hud.busy(): _release()

func bed() -> void:
	_hold(); hud.choose("Bed", [{"text": "Sleep until rested   (saves)", "fn": sleep_until.bind(-1.0)}, {"text": "Sleep until evening   (saves)", "fn": sleep_until.bind(20.5)}, {"text": "Lie awake an hour", "fn": pass_time.bind(60.0, "The ceiling has a stain shaped like a hand.")}, {"text": "Let the days go...", "fn": calendar}, {"text": "Not yet"}])

func sleep_until(h: float) -> void:
	var minutes := clampf(sim.player.fatigue * 8.0 + 1.0, 3.0, 9.5) * 60.0 if h < 0.0 else fposmod(h - sim.clock.hour(), 24.0) * 60.0
	var before := sim.clock.day_index()
	await pass_time(minutes, "", true)
	if state != "play": return
	hud.note("%s\n%s" % [sim.clock.date_text(), sim.clock.time_text()])
	hud.say("", "I dreamed about the water." if sim.player.stability > .5 else "I don't think I slept. I think I waited.")
	if sim.clock.day_index() > before: hint("paper", "The morning paper is out. Boxes on every avenue, a quarter.")
	save_game(true)

func _shift_option() -> Dictionary:
	var p := sim.player; var h := sim.clock.hour(); var day := sim.clock.weekday() if h > 12.0 else posmod(sim.clock.weekday() - 1, 7)
	var early := h < 21.0 and h > 3.0
	return {"text": "Start the shift" + ("   (you were fired)" if p.fired else "   (off tonight)" if day in [0, 3] else "   (starts at ten)" if early else "   (done)" if p.worked_today == sim.clock.day_index() else ""), "off": p.fired or day in [0, 3] or early or p.worked_today == sim.clock.day_index(), "fn": shift.bind(false)}

const NIGHTS := [["A man buys one egg.", [["Ring it up", .0, "Ten cents. He thanks me twice."], ["Ask why one", .02, "\"Because I only need one,\" he says. I think about that until two."]]], ["A woman stands in aisle two for eleven minutes.", [["Leave her", .0, "She buys nothing. She says goodnight like she means it."], ["Ask if she's all right", .03, "\"I just like the light in here,\" she says. Me too."]]],
	["The cooler hum stops. Then it starts again.", [["Check the back room", .01, "Boxes. A mop. The door is locked, like it was."], ["Stay at the register", -.01, "I watch the back room door for an hour. It's a door."]]], ["Someone calls the store and doesn't speak.", [["Hang up", .0, "It rings once more. Then it doesn't."], ["Say something", -.01, "\"Night Owl,\" I say. Breathing. Then a woman laughs and says wrong number."]]],
	["A boy's father is asleep in the car outside, engine running.", [["Knock on the window", .03, "He says thank you and drives home slowly."], ["Mind the store", -.02, "The car is gone when I look again."]]], ["A customer counts out four dollars in nickels.", [["Count them with him", .02, "We lose our place. He laughs. I hear myself laugh."], ["Take his word", .01, "He's eleven cents over. I put it in the dish."]]],
	["A drunk leans on the glass and looks at me.", [["Look back", -.02, "I look back a long time. He goes away sober."], ["Mop the floor", .01, "When I'm done he's on the curb, singing."]]]]


## quick: let the night go by instead of working it on your feet.
func shift(quick := false) -> void:
	var p := sim.player
	if p.blood > .2: hud.say(Work.boss(Work.place(sim)), "What's on your shirt? Go change. Now."); p.stress = minf(1.0, p.stress + .1); return
	p.worked_today = sim.clock.day_index(); p.on_shift = true; p.shift_start = sim.clock.seconds
	p.weapon = "hands"; p.weapon_out = false
	state = "scene"; player.control = false; used = {}; hud.prompt.text = ""; hud.black_want = 1.0
	await wait(1.0)
	var total := fposmod(6.0 - sim.clock.hour(), 24.0); var worked := total
	if quick: await _night_passes(total)
	else: worked = await _night(total)
	if state != "scene" or worked < 0.0: return
	var pay := snappedf(worked * sim.wage() * .82, .01); p.money += pay; p.on_shift = false
	if worked >= total - .1: p.shifts += 1; p.missed = maxi(0, p.missed - 1) if p.shifts % 5 == 0 else p.missed
	else: p.missed += 1; p.notes.append("I walked out of the store in the middle of the night.")
	p.records.append({"what": "shift", "cost": 0.0, "time": p.shift_start, "end": sim.clock.seconds, "by": "time card"})
	Sound.ui("register", -8.0); _back(); hud.say("", "%s. $%.2f in an envelope. The sky is going grey." % [sim.clock.time_text(), pay] if worked >= total - .1 else "I left the lights on and the door open. $%.2f for the hours I stood there." % pay)
	var word := Work.payday(sim) if worked >= total - .1 else []
	if not word.is_empty(): hud.say(Work.boss(Work.place(sim)), word[0]); p.notes.append(word[1])

func _night_passes(total: float) -> void:
	var p := sim.player; var order := range(NIGHTS.size()); order.shuffle()
	for k in 3:
		sim.skip(total / 3.0 * 60.0); await get_tree().process_frame
		if state != "scene": return
		hud.black_want = .55; var q: Array = NIGHTS[order[k]]; var picked := [-1]; var o := []
		for i in 2: o.append({"text": q[1][i][0], "fn": func() -> void: picked[0] = i})
		hud.choose(sim.clock.time_text(), o, q[0], false)
		if auto: hud._take(k % 2)
		while picked[0] < 0 and state == "scene": await get_tree().process_frame
		if state != "scene": return
		var r: Array = q[1][picked[0]]; p.stability = clampf(p.stability + r[1], 0.0, 1.0); hud.black_want = 1.0; hud.say("", r[2], 3.0); await wait(3.0)

var night: NightShift
var story := Story.new()
var guest: Human           ## whoever has come to speak to him, standing there

## Someone at the door of the room, or stopping him in the street.
func guest_in(look: Dictionary, age := 45, door := false) -> void:
	guest_out(); guest = Human.new(); add_child(guest); guest.dress(look); guest.elderly = 1.0 if age > 72 else .4 if age > 62 else 0.0; guest.habit = 1
	var at := Vector3.INF
	if door and story.at_home():
		var b: Dictionary = sim.map.buildings[sim.player.home]; var u: Dictionary = b.plan.units[sim.player.unit]; var q: Vector2 = u.door - u["in"] * .22; var me2: Vector2 = u.door + u["in"] * 1.25; world.ajar[Locks.key(b.id, p_unit())] = 1.0
		at = CityMap.local(b, q.x, q.y); var me := CityMap.local(b, me2.x, me2.y); player.place(me, atan2(-(at.x - me.x), -(at.z - me.z))); player.pitch = -.04
	else:
		at = player.position + player.forward() * 1.6; var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(player.position + Vector3(0, 1, 0), at + player.forward() * .3 + Vector3(0, 1, 0), 1))
		if hit: at = CityMap.flat(hit.position) - player.forward() * .35
	guest.position = Vector3(at.x, StreetArt.ground(at), at.z); guest.rotation.y = atan2(-(player.position.x - at.x), -(player.position.z - at.z)); player.human.rotation.y = player.yaw
	var l := 2 if sim.map.building_at(at) >= 0 else 1; guest.body_mesh.layers = l; guest.head_mesh.layers = l; guest.act("talk"); guest.animate(.01, 0.0)

func guest_out() -> void:
	if guest: guest.queue_free(); guest = null; world.ajar.erase(Locks.key(sim.player.home, p_unit()))

func p_unit() -> int: return sim.player.unit

func _release_soon() -> void:
	_closed()

const KINNEY := {"body": "m_suit", "head": "m_glasses", "skin": "d2a184", "hair": "8e8a84", "top": "6e7278", "top2": "4a2a2a", "bottom": "5e6268", "shoe": "14100e", "height": 1.84}
func surname() -> String: return sim.cases.detective.full.get_slice(" ", 1)
func det() -> String: return "Det. " + surname()
func first_det() -> bool: return surname() == "Reyes"
func _enter_det() -> void:
	if first_det(): guest_in(REYES, 45, true)
	else: guest_in(KINNEY, 58, true)

## They took it off him and gave it to somebody else. He comes once more, on his own time.
func farewell() -> void:
	var p := sim.player; visit = {}; _hold(); Sound.at("knock", player.position + player.forward() * 2.5, -2.0); guest_in(REYES, 48, true)
	hud.say("Alan Reyes", "I'm not here. They gave me stolen bicycles. I've got four hundred and six bicycles.", 6.0)
	var bye := func(line: String, note: String, calm: float) -> void: hud.say("Alan Reyes", line, 6.0); p.notes.append(note); sim.years.write(sim, note); p.stress = clampf(p.stress - calm, 0.0, 1.0)
	hud.choose("Alan Reyes", [
		{"text": "\"Do you want to come in?\"", "fn": func() -> void: bye.call("No. ...That's the first time anyone's asked. No. Thank you.", "Reyes came by with no badge on. I asked him in. He thought about it for longer than he should have.", .05)},
		{"text": "\"Do you miss it?\"", "fn": func() -> void: bye.call("I miss sleeping. I thought it'd come back when they took it off me.", "Reyes says he doesn't sleep either. We stood there like two men who don't sleep.", .02)},
		{"text": "\"Was it somebody, in the end?\"", "off": p.kills == 0 and p.stability > .8, "fn": func() -> void: sim.cases.add_evidence("named", .35, sim.clock.seconds, p.pos, sim.cases.incidents.size() - 1, "Reyes, on his own time", {"who": -1}); p.stability = maxf(0.0, p.stability - .05); bye.call("It's always somebody. That's what's so... yeah. It's always just somebody.", "I asked Reyes who it was. He looked at me the whole time he wasn't answering.", -.12)},
		{"text": "Say nothing", "fn": func() -> void: bye.call("Yeah. Okay. I just wanted to see if you'd still be here.", "Reyes came by to see if I was still here. I was.", -.03)}],
		"He is in a short-sleeved shirt and a jacket that used to go with a badge.", false)

const REYES := {"body": "m_jacket", "head": "m_short", "skin": "a8764e", "hair": "1d1613", "top": "6a4a30", "top2": "c8bda0", "bottom": "3a342c", "shoe": "1a1410", "height": 1.76}
## Four stretches of the night, each lived for a few minutes. Returns hours worked.
func _night(total: float) -> float:
	var n := NightShift.new(); night = n; add_child(n); n.begin(self); actors.skip_place = sim.player.job_b
	var order := range(NightShift.PEOPLE.size()); order.shuffle(); var chores := range(NightShift.CHORES.size()); chores.shuffle(); var gone := 0.0; var parts := 4; var start := sim.clock.seconds
	player.place(n.at(1.35, 4.2), CityMap.heading(n.b, 1.0)); player.pitch = -.05; player.first = true
	for k in parts:
		sim.skip(maxf(0.0, start + total * [.04, .32, .60, .86][k] * 3600.0 - sim.clock.seconds) / 60.0); await get_tree().process_frame
		if not _working(n): break
		hud.note(sim.clock.time_text(), 4.0); hud.black_want = 0.0; n.on = true; player.control = true
		if not auto: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if k == 0: hint("shift", "Stay behind the counter. Ring people up when they come to it.", 8.0)
		if k == 0:
			n.relief(Work.handover(sim, talk_r))
			while _working(n) and n.waiting(): await get_tree().process_frame
			if not _working(n): break
		n.chore(chores[k])
		while _working(n) and n._chore != "" and n.idle < 60.0: await get_tree().process_frame
		for i in 2 if k in [1, 2] else 1:
			if not _working(n): break
			n.visit(k * 2 + i, order)
			while _working(n) and n.waiting(): await get_tree().process_frame
		if not _working(n): break
		await wait(1.2)
		if not _working(n): break
		n.on = false; player.control = false; player.pose = ""; hud.close(false); hud.prompt.text = ""; hud.black_want = 1.0; await wait(1.0)
	if state != "scene" or not is_instance_valid(n): return -1.0
	gone = minf(total, (sim.clock.seconds - start) / 3600.0)
	if not n.walked_out: sim.skip(maxf(0.0, total - gone) * 60.0); gone = total; player.place(n.b.outside, player.yaw)
	hud.close(false); night = null; n.over(); hud.prompt.text = ""
	return gone

## n is untyped on purpose: leaving for the title frees the night while this is still waiting on it.
func _working(n: Variant) -> bool:
	return state == "scene" and is_instance_valid(n) and not n.walked_out

func labor() -> void:
	var h := sim.clock.hour(); var p := sim.player; p.worked_today = sim.clock.day_index()
	await pass_time((17.0 - h) * 60.0, "I carried things up stairs and then carried them down.")
	p.money += snappedf((17.0 - h) * 4.0, .01); p.fatigue = minf(1.0, p.fatigue + .15); p.stability = minf(1.0, p.stability + .02)

func breakdown() -> void:
	hud.say("", "Quiet. Quiet. Quiet."); Sound.ui("sting", -4.0)
	sim.player.stability = .22; sim.player.money = snappedf(sim.player.money * .6, .01)
	await pass_time(randf_range(300, 480), "")
	if state != "play": return
	player.drop(); if player.driving: player.driving = false; sim.player.inside_car = false; player._shape.disabled = false; player.car_v = 0.0; (player.car.get_node("Hull") as StaticBody3D).collision_layer = 1
	player.place(sim.map.beach_spots[randi() % sim.map.beach_spots.size()], randf() * TAU)
	hud.say("", "Sand. My shoes are gone and then they're not. I don't know what I did with the hours.")

func collapse() -> void:
	hud.say("", "My legs stop."); sim.player.fatigue = .9
	if player.driving: player.car_v = 0.0
	await pass_time(360.0, "I slept where I fell.", true)
	sim.player.money = snappedf(sim.player.money * .85, .01); sim.player.stress = minf(1.0, sim.player.stress + .15)

## --- what violence leaves ---
func _bang() -> void: hud.black = 0.0

func _struck(res: Dictionary, who: int) -> void:
	if res.get("hurt_back", {}): Sound.ui("hit", -4.0); hud.film.set_shader_parameter("pain", 1.0)
	var n := sim.people[who]
	if not hints.has("first") and n.down(): hints["first"] = true; hud.say("", "It's quiet.", 3.5); hud.say("", "It's quiet, and there is a person on the ground.", 4.5)

func pick_up(t: Dictionary) -> void:
	sim.traces.erase(t); Sound.ui("coin" if t.type == "casing" else "cloth", -14.0); hud.note("A brass casing. Still smells." if t.type == "casing" else "%s. Mine." % str(t.get("what", "something small")).capitalize(), 3.0)

func notice() -> void:
	_hold(); hud.notice(fx.notice); Sound.ui("paper", -10.0)
	var like := sim.identity_pressure()
	hud.say("", "It could be me. It could be anyone. It could be me." if like > .15 else "Some other man's face." if sim.player.kills == 0 or like < .02 else "They have the jaw wrong.")

func stash(where: String, at: Vector3) -> void:
	var id := sim.player.dragging
	if id < 0: return
	player.drop(); var n := sim.people[id]
	n.stash = where; n.pos = CityMap.flat(at); n.path.clear()
	if n.alive: n.wound("torso", "blunt", .2, sim.clock.seconds)
	if where == "trunk": sim.player.trunk.append(id); sim.player.seats = maxf(sim.player.seats, .7)
	if where == "ocean": fx.burst("water", Vector3(at.x, .1, at.z), Vector3.UP)
	Sound.at({"dumpster": "thud", "trunk": "car_door", "ocean": "splash"}[where], player.position); sim.player.stamina = .1

func bi_out(at: Vector3) -> bool: return sim.map.building_at(at) < 0

## The arm knows how. It is the walking away that takes practice.
func throw_away(where: String, at: Vector3) -> void:
	_hold(); var o := []
	for k: String in sim.leavings.can_throw(sim):
		o.append({"text": {"bag": "The grocery bag", "knife": "The knife", "hammer": "The hammer", "pistol": "The pistol"}[k], "fn": func() -> void:
			var spotted := sim.people.filter(func(n: Npc) -> bool: return n.alive and not n.hidden and n.act != "sleep" and n.pos.distance_to(player.position) < 16.0 and sim.sees(n, player.position)); var hot: bool = sim.leavings.used.has(k) or k == "bag"
			sim.leavings.throw(sim, k, where, at); if where == "water": fx.burst("water", Vector3(at.x, .1, at.z), Vector3.UP)
			Sound.at("splash" if where == "water" else "thud", at, -6.0); sim.player.stress = maxf(0.0, sim.player.stress - (.05 if hot else 0.0))
			if hot and spotted: sim.remember(spotted[0], "odd", player.position, Senses.observe(sim.rng.witness, sim.player.attrs(), .4, .1, false, 1.0), .4, .15, -1); hud.say("", "Somebody saw me throw it. People see people throw things.", 3.5)
			else: hud.say("", ["It goes down slowly, turning over.", "One splash. Then it's the ocean's."][randi() % 2] if where == "water" else ["Under the lettuce, under the boxes. The truck comes Tuesdays and Fridays.", "The lid comes down. It's just a lid."][randi() % 2], 3.5)})
	o.append({"text": "Keep it"}); hud.choose("The water" if where == "water" else "Dumpster", o)

func unload() -> void:
	var id: int = sim.player.trunk.pop_back(); var n := sim.people[id]
	n.stash = ""; n.pos = sim.player.pos + player.forward() * .4; Sound.at("car_door", player.car.position)

## --- the law ---
func _event(kind: String, pos: Vector3, data: Dictionary) -> void:
	if sim.years.passing and kind in ["SCREAM", "WOKE", "WHO", "SURPRISED", "INTRUDER", "PURSUIT", "PURSUIT_LOST", "POLICE_ARRIVE", "CAR_DOOR", "RADIO", "POLICE_KNOCK", "UNFOUNDED", "NOTICED", "LURE", "DOG", "VIGIL", "FUNERAL", "CHECKPOINT", "HOUSE_SHOT", "CLOCKED", "SLIPPED", "UNWATCHED", "BUS", "BUS_GO"]: return
	match kind:
		"BODY_FOUND": scape.found(pos)
		"SCREAM": Sound.at("scream_f" if data.sex == 1 else "scream_m", pos + Vector3(0, 1.6, 0), 4.0, 1.0, 14.0)
		"WOKE": Sound.at("bedspring", pos, -8.0) if Sound.has("bedspring") else Sound.at("cloth", pos, -4.0)
		"WHO": var n := sim.people[data.who]; Sound.voice(n.sex, pos + Vector3(0, 1.5, 0), 0.0); hud.say(n.first_name() if n.knows_player else "A voice", ["Hello? Who's there?", "Is somebody there?", "...Is that you?"][randi() % 3], 3.0)
		"SURPRISED": hud.say(sim.people[data.who].first_name(), "Lord, you scared me. You could knock.", 3.5)
		"INTRUDER": hud.say(sim.people[data.who].first_name() if sim.people[data.who].knows_player else "A voice", ["Get out! Get out of my house!", "Who are you? Who are you?", "There's somebody in here!"][randi() % 3], 3.0)
		"LURE": _led(pos, data)
		"PAPER": paper_unread = true; fx.refresh_notices()
		"RENT": if data.late == 1: sim.player.notes.append("The landlord slid a note under the door.")
		"EVICTED": sim.player.notes.append("The lock on my door has been changed."); hud.say("", "The key doesn't turn.")
		"MISSED_SHIFT": sim.player.notes.append("The manager called the hall phone. I missed a shift.")
		"FIRED": sim.player.notes.append("Fired from %s." % Work.place(sim).name)
		"DETECTIVE": if visit.is_empty(): visit = {"kind": "detective", "case": data.case, "since": sim.clock.seconds}
		"WARRANT": sim.player.wanted = true; sim.player.notes.append("A car has been parked across from the Seabreeze all day.")
		"THEFT": if visit.is_empty() and not sim.player.evicted: visit = {"kind": "theft", "what": data.what, "how": data.kind, "since": sim.clock.seconds, "case": -1}
		"THEFT_NOTICED": if pos.distance_to(sim.player.pos) < 40.0: hud.say("A voice", ["Somebody's been in here! Somebody's been in my things!", "Where's my... no. No, no, no."][randi() % 2], 3.5)
		"CAR_FOUND": sim.player.notes.append("The police have the %s I left. They were looking at the seats." % Motor.NAME.get(data.type, "car"))
		"FAREWELL": if visit.is_empty() and not sim.player.evicted: visit = {"kind": "farewell", "since": sim.clock.seconds, "case": -1}
		"STOPPED": if visit.is_empty(): visit = {"kind": "stop", "reason": data.reason, "since": sim.clock.seconds, "case": -1}
		"PURSUIT": hud.say("Police", "You! Stay where you are!"); Sound.at("squelch", pos, 0.0)
		"PURSUIT_LOST": hud.say("", "No footsteps. No radio. Just me breathing.")
		"NOTICED", "DOG", "HOUSE_SHOT", "VIGIL", "FUNERAL", "CHECKPOINT", "CANVASS", "CLOCKED", "SLIPPED", "WATCHED", "UNWATCHED", "BUS", "BUS_GO": street.event(kind, pos, data)
		"CAR_DOOR": if pos.distance_to(sim.player.pos) < 45.0: Sound.at("car_door", pos + Vector3(0, .9, 0), -6.0, randf_range(.94, 1.06))
		"RADIO": if pos.distance_to(sim.player.pos) < 30.0: Sound.at("squelch", pos + Vector3(0, 1.3, 0), -9.0); if data.get("say", "") != "": hud.say("Police radio", data.say, 4.0)
		"POLICE_KNOCK": Sound.at("knock", pos + Vector3(0, 1.4, 0), 0.0); if pos.distance_to(sim.player.pos) < 22.0: hud.say("Officer", ["Beach Police. Anybody home?", "Police. We had a call about some noise.", "Police. Could somebody come to the door?"][randi() % 3], 3.5)
		"UNFOUNDED": if pos.distance_to(sim.player.pos) < 26.0: hud.say("Officer", ["Nothing here. Mark it unfounded.", "Quiet as anything. Show us clear.", "Somebody's television, probably. We're clear."][randi() % 3], 4.0)
		"POLICE_ARRIVE": if pos.distance_to(sim.player.pos) < 60.0: Sound.at("squelch", pos, -2.0)

func _law(dt: float) -> void:
	var p := sim.player
	if p.caught_t > 1.4: p.caught_t = 0.0; seized(); return
	p.caught_t = maxf(0.0, p.caught_t - dt * .3)
	if p.wanted and not sim.police.pursuing:
		_warrant_t -= dt
		var home := p.pos.distance_to(sim.home_pos(-1)) < 7.0
		if home: _warrant_t -= dt * 3.0
		if _warrant_t <= 0.0:
			_warrant_t = 70.0; sim.police.call_in(sim, "officer", p.pos if home else sim.home_pos(-1), -1, {}, det())
			if home and hints.has("knocked"): Sound.at("knock", sim.home_pos(-1), 4.0); sim.police.begin_pursuit(sim, "warrant"); hud.say("Voice outside", "Beach Police. We have a warrant. Open the door.")
			elif home: hints["knocked"] = true; Sound.at("knock", sim.home_pos(-1), 2.0)
	if not visit.is_empty() and player.control and not player.driving and not hud.busy() and not sim.police.pursuing and p.dragging < 0:
		visit_t += dt
		if visit.kind == "stop": stopped()
		elif visit_t > 4.0 and (p.pos.distance_to(sim.home_pos(-1)) < 7.0 and sim.clock.hour() > 7.5 and sim.clock.hour() < 22.0 or sim.clock.seconds - visit.since > 86400.0): visit_t = 0.0; _visitor()

func _visitor() -> void:
	if visit.kind == "farewell":
		if sim.player.pos.distance_to(sim.home_pos(-1)) < 7.0: farewell()
		return
	if visit.kind == "theft":
		if sim.player.pos.distance_to(sim.home_pos(-1)) < 7.0: var t := visit; visit = {}; booked(t)
		return
	if visit.kind != "canvass": interview(); return
	var v := visit; visit = {}
	if sim.player.pos.distance_to(sim.home_pos(-1)) < 7.0: street.canvass(v)

func stopped() -> void:
	var why: String = visit.reason; visit = {}; _hold(); var p := sim.player
	var found := "blood" if p.blood > .12 else "weapon" if p.items.get("pistol", 0) + p.items.get("knife", 0) + p.items.get("hammer", 0) > 0 and (p.shows("pistol") or p.shows("knife") or p.shows("hammer")) else ""
	guest_in({"body": "m_cop", "head": "m_cop", "skin": "7a4c32", "top": "c9c2a8", "top2": "3a3a30", "bottom": "2c3a2c", "hair": "241a14", "shoe": "0e0e0e", "height": 1.80})
	hud.say("Officer", "Hold on there. You fit somebody's description." if why == "description" else "In a hurry?"); Sound.voice(0, player.position + player.forward() * 2.0, 0.0)
	var name_taken := func(q: float) -> void:
		if not sim.cases.incidents.is_empty(): sim.cases.add_evidence("field", q, sim.clock.seconds, p.pos, sim._recent_incident(p.pos) if sim._recent_incident(p.pos) >= 0 else sim.cases.incidents.size() - 1, "an officer's field card", {"who": -1})
	hud.choose("A flashlight in your eyes" if sim.clock.daylight() < .4 else "An officer, in front of you", [{"text": "\"Just walking home.\"", "fn": func() -> void: if found != "": hud.say("Officer", "What is that on your %s?" % ("shirt" if found == "blood" else "belt")); sim.police.begin_pursuit(sim, found) else: name_taken.call(.5); p.stress = minf(1.0, p.stress + .1); hud.say("Officer", "Walk faster. It's not a night for it.")},
		{"text": "Give your name and address", "fn": func() -> void: name_taken.call(.7); hud.say("Officer", "All right. I'll write it down.") if found == "" else sim.police.begin_pursuit(sim, found)}, {"text": "Run", "fn": func() -> void: name_taken.call(.9); sim.police.begin_pursuit(sim, "running")}], "He has one hand on his belt.", false)

## The second time and the third time are not the same conversation.
func again(c: Dictionary, times: int) -> void:
	var p := sim.player; var inc: Dictionary = sim.cases.incidents[c.incidents[-1]]; var now := sim.clock.seconds; var victim: String = sim.people[inc.victim].name.get_slice(" ", 0) if inc.victim >= 0 else "somebody"
	var add := func(type: String, q: float, from: String) -> void: sim.cases.add_evidence(type, q, now, inc.pos, inc.id, from, {"who": -1})
	var bye := func(line: String, result: String, note: String) -> void: hud.say(det(), line); sim.cases.interviews.append({"who": -1, "time": now, "result": result}); p.notes.append(note)
	Sound.at("knock", player.position + player.forward() * 2.5, 2.0); _enter_det(); _sees_shoes()
	# He asks about the thing he actually has.
	var best := {}; for e: Dictionary in sim.cases._about(c, sim): if e.type in ["blood", "print", "tool", "casing", "object", "named", "record", "field", "footprint", "sighting"] and (best.is_empty() or e.quality > best.quality): best = e
	var has: String = best.get("type", ""); var ask: String = {"blood": "\"Whoever did this cut himself. Did you know that? They nearly always do. How's your hand?\"", "print": "\"There's a print on a door. It's not a good one. It's good enough to rule people out.\"", "tool": "\"The examiner says hammer. You open crates at that store, don't you? What do you open them with?\"", "casing": "\"We found a casing. Little brass thing. You ever own a pistol?\"",
		"object": "\"Somebody dropped something. I'm not going to tell you what. Are you missing anything?\"", "named": "\"Your name came up. I can't say who said it. Can you think why anyone would?\"", "record": "\"I wrote down what you told me. Then I checked it. That's all the job is.\"", "footprint": "\"Size ten. Whoever it was stood there a while. What are you, a ten?\"", "sighting": "\"Somebody saw a man walking with %s. Talking. Nobody saw anything wrong with it.\"" % victim, "field": "\"You know how many times you're in my notebook? It's not a crime. It's just a number.\""}.get(has, "\"I don't have anything. I'm telling you that. I just keep ending up on this street.\"")
	if times >= 2:
		hud.say(det(), ("My wife says I talk about you." if times > 2 else "I'm not writing anything down today.") if first_det() else "I don't like people. It saves time. Look at this.", 5.0); ask = "%s is looking up from the table. It's a birthday. Somebody has cut the person next to them out of the picture." % victim
	else: hud.say(det(), "It's me again. I was in the neighborhood. I'm always in the neighborhood." if first_det() else "Reyes left me nine boxes. You're in two of them.")
	var o := []
	if times < 2:
		o.append({"text": "Answer him", "fn": func() -> void:
			var shaky := p.stress * .5 + p.fatigue * .3 + .3 * float(has in ["record", "named"]) + (.4 if has == "blood" and p.wounds.size() > 0 else 0.0) - p.stability * .35
			if sim.rng.police.randf() < shaky: add.call("field", .45, "an answer that took too long"); p.stress = minf(1.0, p.stress + .15); bye.call("Okay. ...You said that very carefully.", "careful", surname() + " came back. I answered carefully. He noticed that it was careful.")
			else: bye.call("Okay. That's what I figured you'd say. Thanks for the time.", "answered", surname() + " came back. I said what a person would say.")})
	else:
		o.append({"text": "Look at it", "fn": func() -> void:
			p.stability = maxf(0.0, p.stability - .08 * float(p.kills > 0)); p.stress = minf(1.0, p.stress + .12)
			if p.stability < .4 and p.kills > 0 and sim.rng.police.randf() < .5: add.call("field", .6, "what his face did"); bye.call("...There it is.", "a look", "He showed me %s. I don't know what my face did. He knows." % victim)
			else: bye.call("Most people say something. When I show them. Good or bad, they say something.", "said nothing", "He showed me %s. I looked at the cake." % victim)})
	o.append({"text": "\"You can look around, if you want.\"", "fn": func() -> void:
		var bad: String = "a grocery bag with a shirt in it" if p.items.get("bag", 0) > 0 else "a shirt in the bottom of the closet" if not p.dirty.is_empty() else "a dark place in the carpet of the car" if p.seats > .1 else "a place on the floor that has been washed more than the rest of the floor" if sim.cases.incidents.any(func(q: Dictionary) -> bool: return q.pos.distance_to(sim.home_pos(-1)) < 6.0 and q.get("wiped", 0.0) < 1.0) else "shoes, with something in the stitching" if p.soaked.values().any(func(x: float) -> bool: return x > .05) else "a pistol in a drawer" if p.items.get("pistol", 0) > 0 else "a hammer, washed" if p.items.get("hammer", 0) > 0 and inc.weapon == "hammer" else "a knife that does not match the others" if p.items.get("knife", 0) > 0 and inc.weapon == "knife" else ""
		if bad != "" and p.kills > 0 and sim.rng.police.randf() < .62: add.call("record", .95, bad); bye.call("Huh. ...Mind if I borrow this?", "a search", "I let him look around. He found %s. He was very polite about it." % bad); _sees_shoes(true); sim.cases.guns.append(p.gun if "pistol" in bad else -9)
		elif sim.rng.police.randf() < .75: sim.cases.watched_clean += 1; bye.call("It's a clean room. My mother kept a room like this.", "a search, nothing", "I let him look around. He opened the icebox. He looked at the calendar for a while.")
		else: bye.call("No. No, that's all right. If you're asking me, I don't need to.", "an offer", "I offered. He didn't look. I can't tell which of us won that.")})
	o.append({"text": "\"I'd like to talk to a lawyer.\"", "off": hints.has("lawyer"), "fn": func() -> void: hints["lawyer"] = true; add.call("field", .15, "a request for a lawyer"); bye.call("That's your right. I'd do the same. I'd do exactly the same.", "a lawyer", "I said the word lawyer. He closed the notebook. He'll have to bring paper next time.")})
	o.append({"text": "Close the door", "fn": func() -> void: Sound.at("door_close", player.position, 0.0); add.call("field", .24, "a closed door"); p.stress = minf(1.0, p.stress + .05); sim.cases.interviews.append({"who": -1, "time": now, "result": "a closed door"}); p.notes.append("I closed the door on him. He stood there for a minute and forty seconds."); hud.say("", "His shoes are still there, under the door.")})
	hud.choose("Detective " + sim.cases.detective.full, o, ask, false)

func interview() -> void:
	var c: Dictionary = sim.cases.cases[visit.case]; visit = {}; _hold()
	var times := sim.cases.interviews.filter(func(i: Dictionary) -> bool: return i.who == -1).size()
	if times > 0 and hints.has("lawyer") and times < 5: sim.cases.orders = sim.cases.orders.filter(func(o: Dictionary) -> bool: return o.who >= 0 or o.kind == "arrest"); sim.cases.interviews.append({"who": -1, "time": sim.clock.seconds, "result": "turned away"}); _release(); hud.say("", "He gets as far as the bottom step. Then he remembers, and goes back to his car."); return
	if times > 0: sim.cases.orders = sim.cases.orders.filter(func(o: Dictionary) -> bool: return o.who >= 0 or o.kind == "arrest"); again(c, times); return
	sim.cases.orders = sim.cases.orders.filter(func(o: Dictionary) -> bool: return o.who >= 0)
	var inc: Dictionary = sim.cases.incidents[c.incidents[-1]]; var then := SimClock.new(); then.seconds = inc.time
	Sound.at("knock", player.position + player.forward() * 2.5, 2.0)
	_enter_det(); _sees_shoes()
	hud.say(det(), "Alan Reyes, Beach Police. We're talking to everybody. You're part of everybody." if first_det() else "Walter Kinney. I've got the homicides now. I'm starting over, so I'm starting with everybody.")
	var where := func(claim: String) -> void:
		var truth := sim.alibi_check(inc.time); var card := false
		for r: Dictionary in sim.player.records: if r.what == "shift" and r.time <= inc.time and r.get("end", 0.0) >= inc.time: card = true
		var spot: Vector3 = {"home": sim.home_pos(-1), "work": sim.map.buildings[sim.player.job_b].door, "walk": inc.pos}[claim] if claim != "none" else Vector3.INF
		if claim == "work" and card or not truth.is_empty() and claim != "none" and claim != "walk" and truth.pos.distance_to(spot) < 40.0: sim.cases.cleared["-1"] = true; hud.say(det(), "That checks. %s remembers you." % ("The time card" if card else truth.by))
		elif claim == "work" or not truth.is_empty() and claim == "home": sim.cases.add_evidence("record", .8, sim.clock.seconds, inc.pos, inc.id, "a lie about that night, caught by %s" % ("the time card" if claim == "work" else truth.by), {"who": -1}); hud.say(det(), "Huh. That's not what I have written here."); sim.player.stress = minf(1.0, sim.player.stress + .2)
		elif claim == "walk": sim.cases.add_evidence("field", .5, sim.clock.seconds, inc.pos, inc.id, "the player's own statement", {"who": -1}); hud.say(det(), "Walking. By yourself. Sure.")
		elif claim == "home" and story.vouch(): sim.cases.cleared["-1"] = true; hud.say(det(), "Your neighbor says you walk the floor all night. Says it's a comfort. Okay.")
		else: hud.say(det(), "Nobody to vouch for that? Okay. Okay.")
		_prints(inc)
	hud.choose("Detective " + sim.cases.detective.full, [{"text": "\"Home. Asleep.\"", "fn": where.bind("home")}, {"text": "\"Working. " + Work.place(sim).name + ".\"", "fn": where.bind("work")}, {"text": "\"Out walking. I don't sleep well.\"", "fn": where.bind("walk")}, {"text": "\"I'd rather not say.\"", "fn": where.bind("none")}],
		"\"%s, around %s. Near %s. Where were you?\"" % [then.date_text().get_slice(",", 0), then.time_text(), sim.map.street_name_at(inc.pos)], false)

## He looks down before he looks up. It is a habit.
func _sees_shoes(all := false) -> void:
	for k: String in (sim.player.pairs if all else [sim.player.pair]): if not k in sim.cases.soles: sim.cases.soles.append(k)

func _prints(inc: Dictionary) -> void:
	_hold()
	var done := func(result: String) -> void: sim.cases.interviews.append({"who": -1, "time": sim.clock.seconds, "result": result}); sim.player.notes.append("Reyes. Brown jacket, kind voice. He wrote slowly." if first_det() else "Kinney. Gray suit. He did not write anything. He looked at my shoes."); hud.say(det(), "Get some sleep. You look like you need it.")
	hud.choose("An ink pad in a tin", [{"text": "Give your fingerprints", "fn": func() -> void: sim.cases.printed["-1"] = true; done.call("printed")}, {"text": "\"Do I have to?\"", "fn": func() -> void: sim.cases.add_evidence("field", .35, sim.clock.seconds, inc.pos, inc.id, "a refusal to give prints", {"who": -1}); hud.say(det(), "No. You don't have to."); done.call("refused prints")}], "\"Rules you out, mostly. That's what it's for.\"", false)

## Two uniforms about a thing, not a person.
func booked(v: Dictionary) -> void:
	_hold(); var p := sim.player; Sound.at("knock", player.position + player.forward() * 2.5, 2.0); guest_in(Street.COP, 40, true); var what: String = "a %s" % (Goods.of(v.what).name if Goods.ALL.has(v.what) else str(v.what)) if v.what != "" else "some things"
	var by: String = {"car": "There's a car over on the lot with your fingers all over the wheel.", "burglary": "There's %s that belongs to somebody. The pawn slip has your name on it. You printed it very neatly." % what}.get(v.how, "Somebody wants %s back. The man at the pawn shop remembers you." % what)
	if v.what == "" : by = "Somebody went through an apartment. They left ten fingers behind, and so did you, once."
	hud.say("Officer", by, 5.0); var fine := 60.0 + 90.0 * sim.theft.booked
	var lied := func() -> void:
		if sim.rng.police.randf() < .30 - .12 * sim.theft.booked and v.what != "": p.stress = minf(1.0, p.stress + .12); hud.say("Officer", "You found it. Okay. We'll take it anyway. Don't find anything else."); sim.goods.seize(p); p.notes.append("Two officers came about %s. I said I found it." % what)
		else: hud.say("Officer", "Sure you did. Get your shoes."); _cell(fine, 1)
	hud.choose("Two officers in the hall", [{"text": "Get your shoes", "fn": func() -> void: _cell(fine, 0)}, {"text": "\"I found it.\"", "fn": lied}, {"text": "Run", "fn": func() -> void: guest_out.call_deferred(); sim.police.begin_pursuit(sim, "theft")}], "\"You want to come talk about it?\"", false)

func _cell(fine: float, more: int) -> void:
	var p := sim.player; var t := sim.theft; _sees_shoes(true); guest_out(); t.booked += 1; sim.goods.seize(p); player.held.told.emit()
	if p.items.get("pistol", 0) > 0: sim.cases.guns.append(p.gun)
	for w: String in Goods.WEAPONS: p.items.erase(w)
	p.weapon = "hands"; p.weapon_out = false; sim.cases.printed["-1"] = true; p.stress = minf(1.0, p.stress + .25); var nights := 1 + more + maxi(0, t.booked - 1) * 3; fine = minf(fine, p.money); p.money = snappedf(p.money - fine, .01)
	p.records.append({"what": "booking", "cost": fine, "time": sim.clock.seconds, "by": "the desk sergeant"}); await pass_time(nights * 1440.0 - 300.0, "%s in a cell for stealing. A fine, $%.0f. They rolled my fingers one at a time." % ["A night" if nights == 1 else "%d nights" % nights, fine])
	if state == "play": player.place(sim.map.named("Beach Police").outside, 0.0)

func seized() -> void:
	if player.deed: player.deed.finish()  # hands on his collar in the middle of it
	var p := sim.player; player.drop()
	if p.wanted or p.kills > 0 and (p.blood > .15 or p.dragging >= 0 or sim.identity_pressure() > .15) or sim.people.any(func(n: Npc) -> bool: return n.incident >= 0 and n.pain() > .3 and sim.clock.seconds - sim.cases.incidents[n.incident].time < 7200.0): ending("arrested"); return
	sim.police.pursuing = false; for u: Dictionary in sim.police.units: if u.state == "pursuit": sim.police._back(sim, u, "patrol")
	hud.say("Officer", "Hands on the hood."); _sees_shoes()
	if p.items.get("pistol", 0) > 0: sim.cases.guns.append(p.gun)
	p.gloves = false; for w: String in ["pistol", "knife", "hammer"]: p.items.erase(w)
	sim.goods.seize(p); if sim.motor.cur.stolen: sim.motor.impound(sim); player.paint_car(); player.car.position = Vector3(p.car_pos.x, StreetArt.ground(p.car_pos), p.car_pos.z); player.car.rotation.y = p.car_heading; actors.settle_cars()
	p.weapon = "hands"; p.weapon_out = false; p.money = maxf(0.0, p.money - 50.0); sim.cases.printed["-1"] = true; p.stress = minf(1.0, p.stress + .3)
	await pass_time(720.0, "A night in a cell. Fifty dollars. They kept what was in my pockets, and my fingerprints.")
	player.place(sim.map.named("Beach Police").outside, 0.0)

func die() -> void: ending("dead")
func leave_town() -> void: sim.player.pay(sim.price("ticket")); ending("left")

func ending(how: String) -> void:
	if state == "end": return
	if player.deed: player.deed.finish()
	guest_out()
	if night: night.over(); night = null
	state = "end"; sim.over = how; player.control = false; used = {}; hud.prompt.text = ""; Sound.quiet(); hud.hush(); hud.black_want = 1.0
	var p := sim.player; var days := sim.clock.day_index()
	Sound.bed("music", "music_dread", -10.0, 1.0, "Music")
	for l: String in {"arrested": ["They ask me to sit. They bring me water.", "He puts the file on the table and turns it around so I can read it."], "dead": ["The ground is still warm from the day.", "It's quiet."], "left": ["The bus smells of oranges. Nobody looks at my face.", "Eleven months, I tell myself. Maybe this time longer." if p.kills > 0 else "It stayed quiet. Nobody will ever know what that took."], "quiet": ["Somebody knocks. There's too much rice again.", "I open the door." if story.bond() >= 2 else "I listen to it. Then I get up."], "cold": ["The building on Flagler where the boxes were is a parking lot now.", "I drive past it. I drive past all of them."]}[how]: hud.say("", l, 4.0)
	await wait(7.5)
	var body := [["%d days on the Beach. %d shifts. $%.2f." % [days, p.shifts, p.money], 19]]
	if p.kills == 0 and sim.cases.incidents.is_empty(): body.append(["Nobody was hurt.", 19])
	for c: Dictionary in sim.cases.incidents:
		if c.kind == "homicide" and c.has("name"): body.append(["%s, %d. %s. %s" % [c.name, c.age, {"retiree": "Retired", "nightlife": "Worked nights", "labor": "Day laborer", "homeless": "No fixed address"}.get(c.job, c.job.capitalize()), "Found." if c.found else "Never found."], 17])
	var mine := 0
	for c: Dictionary in sim.cases.cases:
		if c.status == "merged": continue
		body.append(["Case %d: %s" % [c.id + 1, sim.cases.describe(c)], 20])
		for t: Dictionary in c.trail.slice(0, 40): body.append(["   " + t.text, 15])
	for e: Dictionary in sim.cases.evidence:
		if e.data.get("who", 0) == -1 or e.type in ["blood", "print", "casing", "object", "footprint", "tool"] and e.data.has("owner") and e.data.owner == -1: mine += 1; body.append(["Pointing at you: %s." % e.source.replace("the player", "you"), 16])
	if sim.cases.arrested >= 0: body.append(["%s is still in a cell for it." % sim.people[sim.cases.arrested].name, 20])
	if how == "quiet": body.append(["One year.", 24]); body.append(["Ellen came down that weekend. She said the water was smaller than she remembered." if hints.get("beat", 0) >= Story.BEATS.size() and story.bond() >= 5 else "The rent is due on Wednesday.", 17])
	if mine == 0 and p.kills > 0: body.append(["Nothing in the file has your name on it.", 19])
	hud.file({"arrested": "BEACH POLICE  ·  case file", "dead": "BEACH POLICE  ·  closed on death of subject" if p.kills > 0 else "A line in the paper", "quiet": "Nothing on file", "cold": "BEACH POLICE  ·  inactive, storage", "left": "BEACH POLICE  ·  open, no suspect" if p.kills > 0 else "Nothing on file"}[how], body)
	if not auto: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if FileAccess.file_exists(SAVE): DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	await hud.closed
	Sound.quiet(); title()

## --- menus ---
func pause_menu() -> void:
	get_tree().paused = true; _hold()
	hud.choose("Paused", [{"text": "Back", "fn": _unpause}, {"text": "Save", "fn": func() -> void: save_game(); pause_menu()}, {"text": "Settings", "fn": func() -> void: settings_menu(pause_menu)}, {"text": "Controls", "fn": func() -> void: controls_menu(pause_menu)}, {"text": "Return to title   (tonight is lost)" if night else "Save and return to title", "fn": func() -> void: save_game(true); get_tree().paused = false; Sound.quiet(); title()}], "", false)

func _unpause() -> void:
	get_tree().paused = false; _release()

func settings_menu(back: Callable) -> void:
	var v := Settings.v; var o := []
	var cyc := func(label: String, k: String, vals: Array, names: Array) -> void:
		var i := 0
		for q in vals.size(): if absf(float(vals[q]) - float(v[k])) < .001: i = q
		o.append({"text": "%s:   %s" % [label, names[i]], "fn": func() -> void: Settings.put(k, vals[(i + 1) % vals.size()]); settings_menu(back)})
	cyc.call("Picture detail", "scale", [.5, .75, 1.0], ["low (fastest)", "tape", "sharp"]); cyc.call("Sun shadows", "shadows", [0, 1], ["off", "on"]); cyc.call("People on the street", "crowd", [.4, .7, 1.0, 1.35], ["few", "some", "as it was", "crowded"]); cyc.call("Full screen", "fullscreen", [false, true], ["off", "on"]); cyc.call("Brightness", "bright", [.85, 1.0, 1.2, 1.45], ["dark", "normal", "bright", "very bright"]); cyc.call("Film grain", "grain", [0.0, .5, 1.0], ["none", "light", "full"])
	cyc.call("Field of view", "fov", [60.0, 68.0, 78.0, 90.0], ["60", "68", "78", "90"]); cyc.call("Sound", "master", [0.0, .3, .6, .9], ["off", "low", "medium", "full"]); cyc.call("Music", "music", [0.0, .35, .7, 1.0], ["off", "low", "medium", "full"]); cyc.call("Look speed", "sens", [.5, .75, 1.0, 1.5, 2.0], ["slowest", "slow", "normal", "fast", "fastest"])
	cyc.call("Invert look", "invert", [false, true], ["off", "on"]); cyc.call("Subtitle size", "sub_size", [20, 24, 30, 38], ["small", "normal", "large", "largest"]); cyc.call("Blood", "gore", [0, 1], ["reduced", "standard"]); cyc.call("Show needs as numbers", "meters", [false, true], ["off", "on"])
	o.append({"text": "Back", "fn": back}); hud.choose("Settings", o, "", false)

func controls_menu(back: Callable) -> void:
	var o := []
	for a: String in Settings.NAMES: o.append({"text": "%s:   %s" % [Settings.NAMES[a], Settings.key_name(a)], "fn": _rebind.bind(a, back)})
	o.append({"text": "Back", "fn": back}); hud.choose("Controls", o, "Choose one, then press the new key. A gamepad also works.", false)

func _rebind(a: String, back: Callable) -> void:
	hud.note("Press a key or button for: " + Settings.NAMES[a], 60.0); await get_tree().process_frame
	_catch = [a, back]

var _catch: Array = []
func _input(e: InputEvent) -> void:
	if _catch.is_empty(): return
	var code := 0
	if e is InputEventKey and e.pressed and not e.echo: code = e.physical_keycode
	elif e is InputEventMouseButton and e.pressed: code = -e.button_index
	if code == 0: return
	var c := _catch; _catch = []; get_viewport().set_input_as_handled(); hud.note("", 0.0)
	if code != KEY_ESCAPE: Settings.rebind(c[0], code)
	controls_menu(c[1])
