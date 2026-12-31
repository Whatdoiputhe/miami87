class_name Goods
extends RefCounted
## Things: what they are called, what they are worth, what can be done with them, whose they were, and where he put them down.

## name with its article; use is what the left button does; pocket is false for what only a hand (or two) can carry;
## doses is how often it can be used; worth is what an honest shop would ask; rest is how far the grip is above whatever it stands on.
const ALL := {
	"newspaper": {"name": "newspaper", "use": "read", "rest": .015, "kg": .3},
	"coffee": {"name": "cup of coffee", "use": "drink", "doses": 5, "pocket": false, "rest": .055, "kg": .3},
	"soda": {"name": "can of soda", "use": "drink", "doses": 5, "rest": .062, "kg": .35},
	"beer": {"name": "bottle of beer", "use": "drink", "doses": 6, "rest": .09, "kg": .6},
	"liquor": {"name": "pint of rum", "use": "drink", "doses": 8, "worth": 7.0, "rest": .09, "kg": .8},
	"sandwich": {"name": "sandwich", "use": "eat", "doses": 4, "rest": .03, "kg": .3},
	"candy bar": {"name": "candy bar", "use": "eat", "doses": 2, "worth": .4, "rest": .012, "kg": .06},
	"chips": {"name": "bag of chips", "use": "eat", "doses": 4, "worth": .6, "rest": .07, "kg": .1},
	"cigarettes": {"name": "pack of cigarettes", "use": "smoke", "doses": 20, "worth": 1.1, "rest": .012, "kg": .03},
	"bandage": {"name": "bandages", "use": "bandage", "rest": .03, "kg": .1},
	"aspirin": {"name": "bottle of aspirin", "use": "pill", "doses": 10, "worth": 2.0, "rest": .035, "kg": .05},
	"rags": {"name": "rag", "use": "wipe", "rest": .02, "kg": .1},
	"bleach": {"name": "jug of bleach", "use": "", "rest": .14, "kg": 2.0},
	"gloves": {"name": "leather gloves", "use": "wear", "rest": .02, "kg": .2},
	"umbrella": {"name": "umbrella", "use": "open", "worth": 6.0, "rest": .02, "kg": .5},
	"magazine": {"name": "magazine", "use": "look", "worth": 1.5, "rest": .01, "kg": .2},
	"flashlight": {"name": "flashlight", "use": "light", "worth": 5.0, "rest": .025, "kg": .5},
	"book": {"name": "paperback", "use": "look", "worth": 3.0, "rest": .02, "kg": .2},
	"record": {"name": "record", "use": "look", "worth": 8.0, "rest": .01, "kg": .2, "pocket": false},
	"wallet": {"name": "wallet", "use": "look", "worth": 2.0, "rest": .012, "kg": .1, "marked": true},
	"purse": {"name": "purse", "use": "look", "worth": 14.0, "pocket": false, "rest": .12, "kg": .8, "marked": true},
	"watch": {"name": "wristwatch", "use": "look", "worth": 45.0, "rest": .01, "kg": .08},
	"gold watch": {"name": "gold watch", "use": "look", "worth": 380.0, "rest": .01, "kg": .1, "marked": true},
	"ring": {"name": "ring", "use": "look", "worth": 160.0, "rest": .008, "kg": .01, "marked": true},
	"necklace": {"name": "necklace", "use": "look", "worth": 120.0, "rest": .008, "kg": .03, "marked": true},
	"earrings": {"name": "pair of earrings", "use": "look", "worth": 70.0, "rest": .008, "kg": .01},
	"silverware": {"name": "roll of silverware", "use": "look", "worth": 140.0, "rest": .03, "kg": 1.6},
	"camera": {"name": "camera", "use": "look", "worth": 130.0, "rest": .05, "kg": .8, "marked": true},
	"cassette player": {"name": "cassette player", "use": "look", "worth": 60.0, "rest": .02, "kg": .3},
	"radio": {"name": "table radio", "use": "look", "worth": 40.0, "pocket": false, "two": true, "rest": .09, "kg": 2.0},
	"stereo": {"name": "stereo", "use": "look", "worth": 210.0, "pocket": false, "two": true, "rest": .09, "kg": 8.0, "marked": true},
	"television": {"name": "television", "use": "look", "worth": 260.0, "pocket": false, "two": true, "rest": .20, "kg": 16.0, "marked": true},
	"video recorder": {"name": "video recorder", "use": "look", "worth": 280.0, "pocket": false, "two": true, "rest": .07, "kg": 7.0, "marked": true},
	"typewriter": {"name": "typewriter", "use": "look", "worth": 90.0, "pocket": false, "two": true, "rest": .08, "kg": 8.0},
	"drill": {"name": "electric drill", "use": "look", "worth": 55.0, "rest": .07, "kg": 1.8},
	"empty cup": {"name": "empty cup", "use": "", "pocket": false, "rest": .055, "kg": .02, "trash": true},
	"empty can": {"name": "empty can", "use": "", "rest": .062, "kg": .02, "trash": true},
	"empty bottle": {"name": "empty bottle", "use": "", "rest": .09, "kg": .3, "trash": true},
	"knife": {"name": "knife", "use": "", "rest": .01, "kg": .3}, "hammer": {"name": "hammer", "use": "", "rest": .02, "kg": .9}, "pistol": {"name": "revolver", "use": "", "rest": .02, "kg": 1.0},
	"bag": {"name": "grocery bag with clothes in it", "use": "", "pocket": false, "rest": .16, "kg": 1.0}, "groceries": {"name": "groceries", "use": "", "kg": 0.0},
}
const VERB := {"read": "open it", "drink": "drink", "eat": "eat", "smoke": "light one", "bandage": "use it", "pill": "take two", "wipe": "clean", "wear": "put them on", "open": "open it", "look": "look at it", "light": "switch it on"}
const EMPTY := {"coffee": "empty cup", "soda": "empty can", "beer": "empty bottle", "liquor": "empty bottle"}
const WEAPONS := ["knife", "hammer", "pistol"]

var left := {}           ## thing -> how much of the open one is left, in doses
var hot: Array = []      ## [{k, who, b, unit, t, inc}] taken from somebody: who is -1 for a shop
var loose: Array = []    ## [{k, pos, yaw, t, hot, n, left}] put down somewhere
var next_id := 0
var paper := {}          ## the edition he is carrying

static func of(k: String) -> Dictionary: return ALL.get(k, {"name": k, "use": "", "rest": .02, "kg": .4})
static func a(k: String) -> String:
	var n: String = of(k).name
	return n if k in ["bandage", "gloves", "groceries"] else ("an " if n[0] in "aeiou" else "a ") + n
static func pockets(k: String) -> bool: return of(k).get("pocket", true)
static func two(k: String) -> bool: return of(k).get("two", false)
static func worth(k: String) -> float: return of(k).get("worth", 0.0)

func has(p: PlayerState, k: String) -> bool: return p.items.get(k, 0) > 0
func give(p: PlayerState, k: String, n := 1, whose := {}) -> void:
	p.items[k] = p.items.get(k, 0) + n
	if not whose.is_empty(): for i in n: var h := whose.duplicate(); h["k"] = k; hot.append(h)
func take(p: PlayerState, k: String, n := 1) -> void:
	p.items[k] = p.items.get(k, 0) - n
	if p.items[k] <= 0:
		p.items.erase(k); left.erase(k)
		if p.hand == k: p.hand = ""
		if p.weapon == k: p.weapon = "hands"; p.weapon_out = false
		if p.tucked == k: p.tucked = ""

## Whose the next one of these out of his pocket was, or nothing at all.
func whose(k: String) -> Dictionary:
	for h: Dictionary in hot: if h.k == k: return h
	return {}

## One use of what is in his hand. Returns true while there is some left.
func use(p: PlayerState, k: String) -> bool:
	var all: int = of(k).get("doses", 1); var now: int = left.get(k, all) - 1
	match k:
		"coffee": p.fatigue = maxf(0.0, p.fatigue - .016); p.hunger = maxf(0.0, p.hunger - .004); p.stress = minf(1.0, p.stress + .003)
		"soda": p.fatigue = maxf(0.0, p.fatigue - .006); p.hunger = maxf(0.0, p.hunger - .014)
		"beer": p.stress = maxf(0.0, p.stress - .024); p.fatigue = minf(1.0, p.fatigue + .007); p.stability = minf(1.0, p.stability + .0015); p.drunk = minf(1.0, p.drunk + .035)
		"liquor": p.stress = maxf(0.0, p.stress - .04); p.fatigue = minf(1.0, p.fatigue + .012); p.drunk = minf(1.0, p.drunk + .09)
		"sandwich": p.hunger = maxf(0.0, p.hunger - .10)
		"candy bar": p.hunger = maxf(0.0, p.hunger - .05)
		"chips": p.hunger = maxf(0.0, p.hunger - .03)
		"cigarettes": p.stress = maxf(0.0, p.stress - .05); p.stamina = maxf(0.0, p.stamina - .04)
		"aspirin": for w: Dictionary in p.wounds: w.severity *= .96
	if now > 0: left[k] = now; return true
	left.erase(k); take(p, k); drop_hot(k)
	if EMPTY.has(k): give(p, EMPTY[k]); p.hand = EMPTY[k]
	return false
## Everything on him that is somebody else's goes into a paper bag with a number on it.
func seize(p: PlayerState) -> void:
	for h: Dictionary in hot.duplicate(): take(p, h.k)
	hot.clear()
func drop_hot(k: String) -> void:
	for i in hot.size(): if hot[i].k == k: hot.remove_at(i); return

## Out of his hand and onto whatever is there.
func put_down(sim: CitySim, k: String, pos: Vector3, yaw: float) -> Dictionary:
	var p := sim.player; if not has(p, k): return {}
	var h := whose(k); next_id += 1; var o := {"id": next_id, "k": k, "pos": pos, "yaw": yaw, "t": sim.clock.seconds, "hot": h, "left": left.get(k, -1)}
	if k in WEAPONS or k == "bag": sim.leavings.lay(sim, k, pos, o)
	if not h.is_empty(): hot.erase(h)
	if k == "pistol": o["rounds"] = p.rounds; o["gun"] = p.gun; p.rounds = 0
	take(p, k); loose.append(o)
	if loose.size() > 90: loose.pop_front()
	return o
func pick_up(sim: CitySim, o: Dictionary) -> void:
	if not o in loose: return
	var p := sim.player; loose.erase(o); p.items[o.k] = p.items.get(o.k, 0) + 1
	if not o.hot.is_empty(): hot.append(o.hot)
	if o.left > 0: left[o.k] = o.left
	if o.k in WEAPONS or o.k == "bag": sim.leavings.lift(sim, o)
	if o.k == "pistol": p.rounds += int(o.get("rounds", 0)); p.gun = o.get("gun", p.gun)
	elif o.has("paper"): paper = o.paper

## What is left lying about does not stay there: the street sweeper, the tide, and people who can use a radio.
func hourly(sim: CitySim) -> void:
	var r: RandomNumberGenerator = sim.rng.world; var now := sim.clock.seconds; var home: int = sim.player.home
	for i in range(loose.size() - 1, -1, -1):
		var o: Dictionary = loose[i]; var age: float = (now - o.t) / 3600.0; var b := sim.map.building_at(o.pos)
		if b >= 0 and b == home and sim.map.unit_at(sim.map.buildings[b], o.pos) == sim.player.unit: continue
		if o.pos.distance_to(sim.player.pos) < 30.0: continue
		var odds := .10 if of(o.k).get("trash", false) or worth(o.k) < 3.0 else .14 + worth(o.k) * .0012
		if b >= 0: odds *= .4
		if age > 1.0 and r.randf() < odds and not o.has("inc"): loose.remove_at(i)
