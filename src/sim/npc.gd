class_name Npc
extends RefCounted
## One resident of the city. All adults; "minor" exists only so the damage guard can be tested.

var id := 0
var name := ""
var sex := 0
var age := 30
var minor := false
var job := ""            ## archetype
var lang := "en"
var home := -1; var unit := -1; var work := -1
var household := -1
var tie := ""            ## what they are to the others behind that door: spouse, parent, child, roommate
var taste := ""          ## kind of household: see Homes.TASTE
var week := {}           ## weekday (0 Sunday) -> [start hour, length] of that day's shift
var devout := .4
var far := false         ## out of the player's reach: thought about less often
var ride := {}           ## {to, until}: in a car or on a bus
var friends: Array = []
var bold := .5; var empathy := .5; var suspicion := .5; var social := .5; var civic := .5
var attrs := {}          ## what witnesses would see: see Senses.ATTRS
var look := {}           ## what the renderer draws
var blood_type := "O+"
var shift := 0.0         ## personal schedule offset, hours
var needs := {"hunger": .3, "rest": .2, "social": .3}

var pos := Vector3.ZERO
var heading := 0.0
var speed := 0.0
var path := PackedVector3Array()
var path_i := 0
var act := "home"        ## scheduled activity
var pose := ""           ## "", sit, talk, phone, smoke, lie, work, lean, hands_up, dead
var place := -1          ## building id, -1 outdoors
var spot := -1
var hidden := false      ## upstairs or in a back room: not on the street or ground floor
var until := 0.0         ## game seconds when the current activity is reconsidered
var alarm := ""          ## "", freeze, flee, hide, fight, help, get_help, call, follow
var alarm_t := 0.0       ## real seconds spent in the current alarm
var alarm_pos := Vector3.ZERO
var threat := false      ## knows the player is the threat
var called := false
var call_kind := ""; var call_pos := Vector3.ZERO
var memories: Array = []
var fear := 0.0
var grief := 0.0         ## someone of theirs is dead or missing
var trust := 0.0         ## toward the player
var knows_player := false
var in_custody := false
var log: Array = []

var wounds: Array = []   ## {region, type, severity, time}
var air := 1.0            ## breath left
var blood := 1.0; var shock := 0.0; var trauma := "steady"
var alive := true; var died := -1.0; var gone := false  ## gone: removed to hospital or morgue
var stash := ""          ## body hidden: "", dumpster, trunk, ocean
var found := false; var incident := -1
var stagger := 0.0
var choked := false
var glance_at := Vector3.INF  ## what the look is for; INF: the player
var glance := 0.0        ## real seconds of looking over a shoulder left

const TRAUMA := ["steady", "hurt", "impaired", "collapsing", "unconscious", "dying", "dead"]

func note(clock: SimClock, text: String) -> void:
	log.append("%s %s" % [clock.time_text(), text])
	if log.size() > 40: log.pop_front()

func down() -> bool:
	return trauma in ["collapsing", "unconscious", "dying", "dead"]

func pain() -> float:
	var p := 0.0
	for w: Dictionary in wounds: p += w.severity
	return p

## Tuned for drama, not medicine. Returns false when the target may not be harmed.
func wound(region: String, type: String, severity: float, now: float) -> bool:
	if minor or gone: return false
	wounds.append({"region": region, "type": type, "severity": severity, "time": now})
	shock = minf(1.0, shock + severity * {"blunt": .55, "sharp": .40, "ballistic": .75, "fall": .6}[type] * (1.45 if region == "head" else 1.0))
	_grade()
	return true

func bleed_rate() -> float:
	var r := 0.0
	for w: Dictionary in wounds:
		if w.type == "blunt" and w.region == "head" and w.severity > .5: r += (w.severity - .5) * .012  # inside, where nobody sees it
		r += w.severity * {"blunt": .0006, "sharp": .0060, "ballistic": .0085, "fall": .0012}[w.type]
	return r

## Advance injuries by real seconds. Returns true on the moment of death.
func suffer(dt: float, now: float) -> bool:
	if not alive: return false
	if air < 1.0:
		if not choked: air = minf(1.0, air + dt * .012)
		if air <= 0.0: alive = false; died = now; trauma = "dead"; return true
		if wounds.is_empty(): _grade(); return false
	if wounds.is_empty(): return false
	blood = maxf(0.0, blood - bleed_rate() * dt)
	shock = maxf(0.0, shock - .004 * dt)
	_grade()
	if blood < .42:
		alive = false; died = now; trauma = "dead"
		return true
	return false

func _grade() -> void:
	var load := shock + (1.0 - blood) * 1.35 + (1.0 - air) * 1.32
	var g := 0
	if load > .10: g = 1
	if load > .38: g = 2
	if load > .62: g = 3
	if load > .80: g = 4
	if blood < .58: g = 5
	if not alive: g = 6
	# Consciousness does not flicker back within seconds.
	var old := TRAUMA.find(trauma)
	trauma = TRAUMA[maxi(g, 3 if old == 4 and load > .5 else 0)]

func first_name() -> String:
	return name.get_slice(" ", 0)
