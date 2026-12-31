class_name PlayerState
extends RefCounted
## Everything about the player that the city can know, and everything the body feels.

const PRICES := {"coffee": .55, "sandwich": 2.95, "breakfast": 3.50, "dinner": 5.75, "soda": .60, "beer": 1.75, "paper": .25, "call": .25, "haircut": 7.0, "dye": 4.29, "bandage": 2.19, "rags": 1.99, "bleach": 1.29, "shirt": 5.0, "jacket": 14.0, "gloves": 8.5, "shoes": 11.0, "glasses": 6.0, "knife": 8.99, "hammer": 7.49, "pistol": 165.0, "rounds": 11.0, "bus": .75, "candy bar": .40, "chips": .55, "cigarettes": 1.10, "umbrella": 5.95, "flashlight": 4.49, "aspirin": 1.89, "magazine": 1.50, "ticket": 640.0, "gas": 9.0, "laundry": 1.25, "checkup": 45.0, "paint": 140.0}
const RENT := 60.0
const WAGE := 4.15
## kg, litres, how hard to hide 0..1, dB of ordinary use, wound type, reach, tiring
const WEAPONS := {"hands": {"kg": 0.0, "bulk": 0.0, "type": "blunt", "power": .13, "reach": 1.35, "db": 62.0, "tire": .055, "time": .65}, "knife": {"kg": .3, "bulk": .25, "type": "sharp", "power": .34, "reach": 1.45, "db": 58.0, "tire": .06, "time": .70},
	"hammer": {"kg": .9, "bulk": .5, "type": "blunt", "power": .36, "reach": 1.55, "db": 72.0, "tire": .10, "time": .95}, "pistol": {"kg": 1.0, "bulk": .4, "type": "ballistic", "power": .62, "reach": 40.0, "db": 155.0, "tire": .0, "time": .5}}
const SOLES := {"canvas sneakers": "a waffle tread", "work boots": "a deep lug sole", "deck shoes": "fine wavy lines", "leather oxfords": "a smooth sole and a heel"}
const OUTFITS := {"work shirt": {"body": "m_tee", "top": 3, "hide": .35}, "white guayabera": {"body": "m_guayabera", "top": 0, "hide": .55}, "brown jacket": {"body": "m_jacket", "top": 6, "hide": .95}, "black tee": {"body": "m_tee", "top": 1, "hide": .35}, "red shirt": {"body": "m_guayabera", "top": 2, "hide": .55}, "green tee": {"body": "m_tee", "top": 4, "hide": .35}, "grey suit": {"body": "m_suit", "top": 7, "hide": .85}, "yellow shirt": {"body": "m_guayabera", "top": 5, "hide": .55}}

var pos := Vector3.ZERO
var heading := 0.0
var speed := 0.0
var home := -1; var unit := 2
var job_b := -1
var work := {}               ## what the job remembers: who hands over, what has been said, the raise
var inside_car := false; var running := false; var sneaking := false
var tucked := ""         ## carried where a hand can find it, out of sight
var hand := ""           ## what he is holding that is not a weapon: see Goods
var drunk := 0.0
var weapon := "hands"; var weapon_out := false; var rounds := 0; var dragging := -1
var wanted := false; var caught_t := 0.0; var last_stop := -1e9

var money := 62.0
var hunger := .25; var fatigue := .20; var stress := .25; var stability := .72; var stamina := 1.0
var blood_level := 1.0; var wounds: Array = []
var blood_type := "O+"
var blood := 0.0          ## blood on clothes, 0..1
var shoes := 0.0          ## wet blood on soles, 0..1
var items := {"rags": 1}
var gloves := false      ## on his hands
var pair := "canvas sneakers"; var pairs: Array = ["canvas sneakers"]
var seat := -1           ## who is in the passenger seat and not getting out
var seats := 0.0         ## what the car remembers, 0..1
var soaked := {}         ## pair -> blood in the stitching
var gun := 1             ## which pistol: barrels are like fingers
var outfit := "work shirt"
var closet: Array = ["work shirt", "white guayabera"]
var dirty := {}           ## outfit -> blood left in the cloth
var hair := 1; var beard := .15; var glasses := false; var hairlen := 0
var face := [.62, .35, .48, .71]
var car_type := "coupe"; var car_color := 5; var car_damage := 0.0; var gas := .55
var car_pos := Vector3.ZERO; var car_heading := 0.0; var trunk: Array = []
var shifts := 0; var missed := 0; var warned := 0; var fired := false
var on_shift := false; var shift_start := 0.0; var pay_due := 0.0; var worked_today := -1
var rent_due_day := 5; var rent_late := 0; var evicted := false
var kills := 0; var quiet := 0.0
var last_kill := -2.9e7     ## when; before the game it was July 1986
var urge := .35           ## 0 just after, 1 when it is all he can hear
var records: Array = []   ## checks, cards and pawn slips: a paper trail
var notes: Array = []
var talked := {}
var chats := {}           ## who has told him what about themselves: see Lives
var ate_at := 0.0; var acted_strange := 0.0

func attrs() -> Dictionary:
	return {"sex": 0, "height": 3, "build": 1, "hair": hair, "hairlen": hairlen, "beard": 1 if beard > .5 else 0, "glasses": 1 if glasses else 0,
		"top": OUTFITS[outfit].top, "car": Motor.look(car_type, car_color) if inside_car else 0, "face": face}

func look() -> Dictionary:
	var o: Dictionary = OUTFITS[outfit]
	var head := "m_beard" if beard > .5 else "m_glasses" if glasses else "m_short" if hairlen == 0 else "m_mullet"
	return {"body": o.body, "head": head, "skin": "cf9b78", "hair": Population.HAIR[hair], "top": Population.TOPS[o.top], "top2": Population.TOPS2[o.top], "bottom": "3a4660", "shoe": "2a211b", "pattern": 0, "height": 1.82}

func carried_kg() -> float:
	var k := 0.0
	for i: String in items: k += items[i] * Goods.of(i).kg
	return k

## What his hand would come out with.
func at_hand() -> String:
	return tucked if weapon == "hands" and tucked != "" and items.get(tucked, 0) > 0 else weapon

## Does a carried weapon show? Depends on its bulk against what the outfit can cover.
func shows(item: String) -> bool:
	return items.get(item, 0) > 0 and WEAPONS[item].bulk > OUTFITS[outfit].hide

## Anything about him a stranger would call somebody about.
func evidently() -> bool: return dragging >= 0 or shoes > .5

func overdressed(temp_c: float) -> bool:
	return outfit == "brown jacket" and temp_c > 27.0

func pay(cost: float, by := "cash", what := "", now := 0.0) -> bool:
	if by == "cash":
		if money < cost: return false
		money = snappedf(money - cost, .01)
	else: records.append({"what": what, "cost": cost, "time": now, "by": by})
	return true

## Real seconds dt, game seconds gs.
func live(dt: float, gs: float, temp_c: float, sleeping := false) -> void:
	var h := gs / 3600.0
	hunger = clampf(hunger + h * (.055 if not sleeping else .02), 0.0, 1.0)
	fatigue = clampf(fatigue + (h * .050 if not sleeping else -h * .125 * (1.0 - .45 * maxf(0.0, urge - .4))), 0.0, 1.0)
	stress = clampf(stress - h * (.05 if not sleeping else .10) + h * .06 * maxf(0.0, hunger - .7), 0.0, 1.0)
	stability = clampf(stability - h * .0035 * (.55 + 1.3 * urge) - h * .010 * maxf(0.0, stress - .55) - h * .008 * maxf(0.0, fatigue - .75) + (h * .013 if sleeping else 0.0), 0.0, 1.0)
	quiet = maxf(0.0, quiet - h / 60.0); drunk = maxf(0.0, drunk - h * .16)
	beard = minf(1.0, beard + h / 24.0 / 9.0)
	var heat := maxf(0.0, temp_c - 29.0) * .02
	stamina = clampf(stamina + dt * (.11 - .05 * fatigue - .03 * hunger - heat * .3) * (0.0 if running and speed > 3.5 else 1.0) - (dt * (.050 + .04 * fatigue + heat) if running and speed > 3.5 else 0.0), 0.0, 1.0)
	if not wounds.is_empty():
		var r := 0.0
		for w: Dictionary in wounds: if not w.treated: r += w.severity * (.0025 if w.type != "blunt" else .0002)
		blood_level = maxf(0.0, blood_level - r * dt)
		for i in range(wounds.size() - 1, -1, -1):
			wounds[i].severity -= h * (.02 if wounds[i].treated else .004)
			if wounds[i].severity <= 0.0: wounds.remove_at(i)
	else: blood_level = minf(1.0, blood_level + h * .02)

func pain() -> float:
	var p := 0.0
	for w: Dictionary in wounds: p += w.severity * (.5 if w.treated else 1.0)
	return clampf(p, 0.0, 1.0)

func hurt(region: String, type: String, severity: float, now: float) -> void:
	wounds.append({"region": region, "type": type, "severity": severity, "time": now, "treated": false})
	stress = minf(1.0, stress + severity * .8)

## Violence quiets him for a while, and each time the floor drops.
func after_killing() -> void:
	kills += 1; quiet = 1.0; urge = .02
	stability = clampf(stability + .16 - .03 * kills, 0.0, maxf(.25, .95 - .06 * kills))
	stress = minf(1.0, stress + .35)
