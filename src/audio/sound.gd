extends Node
## Positional sound with walls in the way, ambience beds and music. The same wall count the residents hear through.

var map: CityMap
var pool: Array[AudioStreamPlayer3D] = []
var flat: Array[AudioStreamPlayer] = []
var beds := {}         ## key -> {p, want}
var _next := 0
var _flat := 0
var _cache := {}
var log: Array = []    ## last sounds, for tests

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for b: String in ["Sfx", "Ambience", "Music", "Voice"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 7500.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Music"), lp)
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for i in 32:
		var p := AudioStreamPlayer3D.new(); p.bus = "Sfx"; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; add_child(p); pool.append(p)
	for i in 8: var p := AudioStreamPlayer.new(); p.bus = "Sfx"; add_child(p); flat.append(p)

func has(name: String) -> bool: return ResourceLoader.exists("res://assets/audio/%s.ogg" % name)

func stream(name: String) -> AudioStream:
	if not _cache.has(name):
		var f := "res://assets/audio/%s.ogg" % name
		_cache[name] = load(f) if ResourceLoader.exists(f) else null
		if _cache[name] == null: push_error("missing sound " + name)
	return _cache[name]

func _loop(name: String) -> AudioStream:
	var key := name + "@loop"
	if not _cache.has(key):
		var s := stream(name).duplicate() as AudioStreamOggVorbis; s.loop = true; _cache[key] = s
	return _cache[key]

func _ear() -> Vector3:
	var c := get_viewport().get_camera_3d()
	return c.global_position if c else Vector3.ZERO

## How far off the small sounds are gone altogether, in metres. The rest carry as far as they are loud.
const REACH := {"cloth": 9.0, "coin": 9.0, "paper": 7.0, "eat": 7.0, "dishes": 14.0, "bedspring": 9.0, "door_open": 20.0, "door_close": 24.0, "door_locked": 16.0, "screen_door": 28.0, "shop_bell": 20.0, "knock": 26.0, "thud": 30.0, "drag": 14.0, "stab": 12.0, "hit": 22.0,
	"gasp": 14.0, "groan": 18.0, "sob": 14.0, "squelch": 32.0, "car_door": 45.0, "register": 16.0, "scrub": 10.0, "reload": 12.0, "dry_fire": 12.0, "vomit": 18.0, "shutter": 40.0, "break": 45.0, "elevator": 20.0, "phone_dial": 8.0}
func at(name: String, pos: Vector3, db := 0.0, pitch := 1.0, unit := 4.0, bus := "Sfx", reach := 0.0) -> AudioStreamPlayer3D:
	var ear := _ear(); var d := ear.distance_to(pos); if reach <= 0.0: reach = REACH.get(name, unit * 45.0)
	if d > minf(reach, unit * 45.0): return null
	log.append(name)
	if log.size() > 40: log.pop_front()
	var walls := 0
	if map and d > 1.0: walls = map.barrier(ear, pos).walls
	var p := pool[_next]; _next = (_next + 1) % pool.size()
	p.stream = stream(name); p.position = pos; p.volume_db = db - 9.0 * mini(walls, 3); p.pitch_scale = pitch * randf_range(.96, 1.04); p.unit_size = unit; p.max_distance = reach; p.bus = bus
	p.attenuation_filter_cutoff_hz = 20500.0 if walls == 0 else 1100.0 if walls == 1 else 520.0
	p.attenuation_filter_db = -4.0 if walls == 0 else -30.0
	p.play()
	return p

func ui(name: String, db := 0.0, pitch := 1.0) -> void:
	log.append(name)
	if log.size() > 40: log.pop_front()
	var p := flat[_flat]; _flat = (_flat + 1) % flat.size()
	p.stream = stream(name); p.volume_db = db; p.pitch_scale = pitch; p.play()

func step(surface: String, pos: Vector3, db: float, wet: float) -> void:
	var s := surface if FileAccess.file_exists("res://assets/audio/step_%s_0.ogg.import" % surface) or ResourceLoader.exists("res://assets/audio/step_%s_0.ogg" % surface) else "concrete"
	at("step_%s_%d" % [s, randi() % 4], pos, db, 1.0, 2.4)
	if wet > .35 and surface in ["concrete", "asphalt", "grass"]: at("step_wet_%d" % (randi() % 4), pos, db - 7.0 + 5.0 * wet, 1.0, 2.0)

func voice(sex: int, pos: Vector3, db := -4.0) -> void:
	# Two people talking are a murmur at ten metres and nothing at fifteen. Somebody shouting carries down the block.
	var loud := smoothstep(0.0, 5.0, db); at("voice_%s_%d" % ["f" if sex == 1 else "m", randi() % 4], pos, db, 1.0, lerpf(1.7, 4.5, loud), "Voice", lerpf(15.0, 60.0, loud))

## A steady layer whose loudness is steered every frame. db below -50 stops it.
func bed(key: String, name: String, db: float, pitch := 1.0, bus := "Ambience") -> void:
	if not beds.has(key):
		if db < -50.0: return
		var p := AudioStreamPlayer.new(); p.bus = bus; p.volume_db = -60.0; add_child(p); beds[key] = {"p": p, "want": db, "name": ""}
	var b: Dictionary = beds[key]
	b.want = db; if db < -50.0 and b.name == "": return  # silent, and already stopped
	b.p.pitch_scale = maxf(pitch, .05)
	if b.name != name: b.name = name; b.p.stream = _loop(name); b.p.play(randf() * 3.0)

func quiet() -> void:
	for k: String in beds: beds[k].want = -80.0

func _process(dt: float) -> void:
	for k: String in beds:
		var b: Dictionary = beds[k]
		b.p.volume_db = move_toward(b.p.volume_db, maxf(b.want, -62.0), dt * (55.0 if b.want < b.p.volume_db else 40.0))
		if b.p.volume_db < -60.0 and b.p.playing: b.p.stop(); b.name = ""
