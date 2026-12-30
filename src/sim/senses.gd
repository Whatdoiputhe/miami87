class_name Senses
## Human hearing, sight, memory and danger responses as formulas with units.

const WALL_DB := 22.0
const SPEECH_DB := 60.0; const SCREAM_DB := 105.0; const GUNSHOT_DB := 155.0

## Loudness in dB after distance (6 dB per doubling from 1 m), walls, and city clutter past 20 m.
static func heard_db(source_db: float, metres: float, walls: int) -> float:
	return source_db - 20.0 * log(maxf(metres, 1.0)) / log(10.0) - WALL_DB * walls - .05 * maxf(metres - 20.0, 0.0)

static func ambient_db(hour: float, rain: float, indoors_loud: float) -> float:
	var day := smoothstep(6.0, 9.0, hour) * (1.0 - smoothstep(20.0, 24.0, hour))
	return maxf(maxf(38.0 + 17.0 * day, 40.0 + 28.0 * rain), indoors_loud)

## Chance that a sound is noticed over the background.
static func p_hear(db: float, ambient: float) -> float:
	return 1.0 / (1.0 + exp(-(db - ambient - 3.0) / 4.0))

## Metres at which a face can be made out. About 3 m unlit, 15 m under a streetlamp, 45 m by day.
static func face_range(light: float, rain: float) -> float:
	return (3.0 + 29.0 * light + 13.0 * smoothstep(.5, 1.0, light)) * (1.0 - .45 * rain)

static func figure_range(light: float, rain: float) -> float:
	return face_range(light, rain) * 3.2

## Quality of the view of a target, 0..1. angle is radians off the viewer's facing; attention 0..1.
static func view_quality(metres: float, light: float, rain: float, angle: float, attention: float) -> float:
	var cone := deg_to_rad(60.0) * lerpf(.55, 1.0, attention)
	var side := deg_to_rad(120.0) * lerpf(.6, 1.0, attention)
	if angle > side or metres > figure_range(light, rain): return 0.0
	var q := clampf(1.15 - metres / face_range(light, rain) * .75, .06, 1.0)
	return q if angle <= cone else q * .30

## Fraction of a memory left after some hours: fast loss first, then slow.
static func retention(hours: float) -> float:
	return .32 + .68 / pow(1.0 + maxf(hours, 0.0) / 5.0, .55)

## Attribute tables. Witnesses think in these bins.
const ATTRS := {
	"sex": ["man", "woman"], "height": ["very short", "short", "average height", "tall", "very tall"], "build": ["slim", "average build", "heavyset"],
	"hair": ["black hair", "brown hair", "fair hair", "grey hair", "bald"], "hairlen": ["short", "medium-length", "long"], "beard": ["clean-shaven", "moustache or beard"], "glasses": ["no glasses", "glasses"],
	"top": ["white top", "black top", "red top", "blue top", "green top", "yellow top", "brown top", "grey top"], "car": ["on foot", "dark sedan", "light sedan", "red car", "blue car", "brown wagon", "pickup"],
}
const EASE := {"sex": 1.25, "height": .85, "build": .90, "hair": .85, "hairlen": .80, "beard": .65, "glasses": .65, "top": 1.05, "car": .95}
const BINS := {"height": true, "build": true, "hairlen": true}

## What a witness stores about a person, attribute by attribute, errors included.
static func observe(rng: RandomNumberGenerator, truth: Dictionary, quality: float, stress: float, weapon: bool, light: float) -> Dictionary:
	var m := {}
	for a: String in ATTRS:
		if not truth.has(a): continue
		var c: float = quality * EASE[a] * (1.0 - .35 * stress)
		if weapon and a in ["beard", "glasses", "hair", "hairlen"]: c *= .6
		if a == "top" or a == "hair": c *= lerpf(.6, 1.0, smoothstep(.05, .5, light))
		c = clampf(c * rng.randf_range(.8, 1.1), 0.0, .97)
		if c < .12: continue
		m[a] = [blur(rng, a, truth[a], c), c]
	var fc := clampf(quality * .75 * (1.0 - .4 * stress) * (.5 if weapon else 1.0), 0.0, .9)
	if fc > .15 and truth.has("face"):
		var f := []
		for v: float in truth.face: f.append(clampf(v + rng.randfn(0.0, (1.0 - fc) * .5), 0.0, 1.0))
		m["face"] = [f, fc]
	return m

## A correct value with probability that rises with confidence; mistakes land on neighbours where there are any.
static func blur(rng: RandomNumberGenerator, attr: String, value: int, conf: float) -> int:
	if rng.randf() < .30 + .70 * conf: return value
	var n: int = ATTRS[attr].size()
	if BINS.has(attr): return clampi(value + (1 if rng.randf() < .5 else -1), 0, n - 1)
	return rng.randi_range(0, n - 1)

## Danger response weights by personality and circumstances.
static func reaction(rng: RandomNumberGenerator, who: Dictionary, metres: float, armed_threat: bool, alone: bool, victim_down: bool) -> String:
	var near := 1.0 - smoothstep(3.0, 22.0, metres)
	var w := {
		"freeze": .25 + .55 * near * (1.0 - who.bold), "flee": .9 + 1.1 * near + (.6 if armed_threat else 0.0) - .5 * who.bold,
		"hide": .35 + .4 * (1.0 - near), "fight": maxf(0.0, who.bold * 1.1 - .55) * near * (.35 if armed_threat else 1.0) * (.7 if alone else 1.2),
		"help": (who.empathy * .9 if victim_down else 0.0) * (1.0 - near * .8), "get_help": .35 + 1.2 * who.civic * (1.0 - near * .6)}
	var total := 0.0
	for k: String in w: total += w[k]
	var r := rng.randf() * total
	for k: String in w:
		r -= w[k]
		if r <= 0.0: return k
	return "flee"

## Chance that one particular witness phones the police. Falls as the crowd grows.
static func p_call(civic: float, empathy: float, crowd: int, severity: float) -> float:
	return clampf((.25 + .55 * civic + .25 * empathy) * severity / (1.0 + .22 * maxf(crowd - 1, 0)), 0.0, .97)
