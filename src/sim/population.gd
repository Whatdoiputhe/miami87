class_name Population
## Generates residents. Demographic weights follow South Beach's 1980s mix: many retirees,
## long-time residents and recent Cuban arrivals. Behaviour never depends on background.

const FIRST := {"en": [["Harold", "Frank", "Dennis", "Walter", "Ray", "Eddie", "Gary", "Leonard", "Curtis", "Russell", "Morris", "Stan", "Vernon", "Keith", "Howard"], ["Doris", "Linda", "Carol", "Gloria", "Denise", "Shirley", "Paula", "Ruth", "Brenda", "Sheila", "Irene", "Donna", "Estelle", "Tina", "Joyce"]],
	"es": [["Rolando", "Ernesto", "Lázaro", "Jorge", "Orlando", "Raúl", "Osvaldo", "Tomás", "Reinaldo", "Félix"], ["Marisol", "Caridad", "Mercedes", "Lourdes", "Yolanda", "Teresa", "Xiomara", "Ofelia", "Ileana", "Raquel"]],
	"ht": [["Jean-Robert", "Wilner", "Emmanuel", "Fritz", "Yves"], ["Marie-Ange", "Guerda", "Nadège", "Rose", "Yolette"]]}
const LAST := {"en": ["Kessler", "Dorsey", "Whitfield", "Pruitt", "Lindqvist", "Marsh", "Tolliver", "Abrams", "Haskell", "Boyd", "Greer", "Novak", "Feldman", "Langley", "Sutter", "Weiss", "Coates"],
	"es": ["Valdés", "Iglesias", "Quintana", "Perdomo", "Machado", "Fuentes", "Barrios", "Montalvo", "Cárdenas", "Sosa", "Arencibia"], "ht": ["Baptiste", "Desrosiers", "Toussaint", "Laguerre", "Pierre-Louis", "Celestin"]}
const SKIN := {"en": ["e0b08e", "d59f7c", "c98f6c", "7a4c32", "5a3522"], "es": ["d8a57e", "c48a62", "a66d48", "7d5036"], "ht": ["5b3623", "4a2b1c", "6b4129"]}
const HAIR := ["15100e", "3d2617", "a07a48", "a8a39a", "8b8378"]
const TOPS := ["e6e0d0", "24242a", "8e2f2c", "3f6585", "4a6b4c", "d2b45c", "6a4a34", "85858a"]
const TOPS2 := ["7fa3b0", "7a2f3a", "e0d2b0", "d9d2c0", "d9c28a", "a85a3a", "c8a878", "4a4a58"]
const BOTTOMS := ["34343c", "4a5a78", "8f8468", "5c4a3a", "c3b696", "2a3548"]
const BLOOD := {"O+": .38, "A+": .34, "B+": .09, "O-": .07, "A-": .06, "AB+": .03, "B-": .02, "AB-": .01}
## archetype -> [weight, workplace kinds, min age, max age]
const JOBS := {"retiree": [30, [], 63, 84], "office": [10, ["office"], 24, 58], "clerk": [14, ["mart", "thrift", "pawn", "hardware", "pharmacy", "records", "laundry", "barber"], 20, 62], "cook": [9, ["diner", "cafe"], 21, 60],
	"hotel": [13, ["hotel"], 21, 61], "bartender": [5, ["bar", "club"], 22, 50], "nurse": [4, ["clinic"], 25, 57], "labor": [9, [], 20, 55], "nightlife": [8, [], 21, 38], "student": [5, [], 19, 25], "tourist": [10, [], 22, 66], "homeless": [3, [], 30, 65]}

static func pick(rng: RandomNumberGenerator, w: Dictionary) -> Variant:
	var total := 0.0
	for k in w: total += w[k] if not w[k] is Array else w[k][0]
	var r := rng.randf() * total
	for k in w:
		r -= w[k] if not w[k] is Array else w[k][0]
		if r <= 0.0: return k
	return w.keys()[0]

static func generate(map: CityMap, rng: RandomNumberGenerator, count: int, reserved: Dictionary) -> Array[Npc]:
	var out: Array[Npc] = []
	var slots := []  # every ground-floor home first, then upstairs
	for b: int in map.by_kind["apts"]:
		for u in 6: if reserved.get("home") != b or reserved.get("unit") != u: slots.append([b, u])
	for i in range(slots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i); var t: Array = slots[i]; slots[i] = slots[j]; slots[j] = t
	var staff := {}
	for i in count:
		var n := Npc.new()
		n.id = i
		n.job = pick(rng, JOBS)
		# Every business that opens must have someone behind the counter: fill those first.
		if i < 44:
			var need := _next_job(map, i)
			n.job = need[0]; n.work = need[1]
		var spec: Array = JOBS[n.job]
		n.age = rng.randi_range(spec[2], spec[3])
		n.sex = rng.randi_range(0, 1)
		n.lang = pick(rng, {"en": .56, "es": .37, "ht": .07})
		if n.job == "tourist": n.lang = "en"
		n.name = "%s %s" % [FIRST[n.lang][n.sex][rng.randi() % FIRST[n.lang][n.sex].size()], LAST[n.lang][rng.randi() % LAST[n.lang].size()]]
		for t: String in ["bold", "empathy", "suspicion", "social", "civic"]: n.set(t, clampf(rng.randfn(.5, .2), .02, .98))
		n.shift = rng.randf_range(-.33, .33)
		n.blood_type = pick(rng, BLOOD)
		if n.job == "tourist" or (n.job == "retiree" and rng.randf() < .35):
			var hs: Array = map.by_kind["hotel"]; n.home = hs[rng.randi() % hs.size()]
		elif n.job != "homeless":
			if not slots.is_empty():
				var s: Array = slots.pop_back(); n.home = s[0]; n.unit = s[1]
			else:
				var hs: Array = map.by_kind["apts"]; n.home = hs[rng.randi() % hs.size()]
		if n.work < 0 and not spec[1].is_empty():
			var kinds: Array = spec[1]; var k: String = kinds[rng.randi() % kinds.size()]
			n.work = map.by_kind[k][rng.randi() % map.by_kind[k].size()]
		dress(n, rng)
		out.append(n)
	for n in out:
		for k in rng.randi_range(1, 4):
			var o := out[rng.randi() % count]
			if o != n and not o.id in n.friends: n.friends.append(o.id); if not n.id in o.friends: o.friends.append(n.id)
	return out

static func _next_job(map: CityMap, i: int) -> Array:
	var need := []
	for b in map.buildings:
		var j: String = {"mart": "clerk", "thrift": "clerk", "pawn": "clerk", "hardware": "clerk", "pharmacy": "clerk", "records": "clerk", "laundry": "clerk", "barber": "clerk", "diner": "cook", "cafe": "cook", "bar": "bartender", "club": "bartender", "hotel": "hotel", "clinic": "nurse"}.get(b.kind, "")
		if j != "": need.append([j, b.id])
	return need[i % need.size()]

static func dress(n: Npc, rng: RandomNumberGenerator) -> void:
	var old := n.age > 61
	var bodies: Array = [["m_guayabera", "m_tee", "m_tee", "m_track", "m_jacket"], ["f_blouse", "f_dress", "f_tee", "f_jacket"]][n.sex]
	match n.job:
		"office": bodies = [["m_suit"], ["f_blouse", "f_dress"]][n.sex]
		"retiree": bodies = [["m_guayabera", "m_guayabera", "m_heavy"], ["f_dress", "f_heavy", "f_blouse"]][n.sex]
		"tourist", "student": bodies = [["m_tank", "m_tee", "m_guayabera"], ["f_tank", "f_dress", "f_tee"]][n.sex]
		"nightlife", "bartender": bodies = [["m_jacket", "m_suit", "m_guayabera"], ["f_dress", "f_jacket", "f_tank"]][n.sex]
	var body: String = bodies[rng.randi() % bodies.size()]
	if rng.randf() < .16: body = ["m_heavy", "f_heavy"][n.sex]
	var hair := 3 if old and rng.randf() < .8 else int(pick(rng, {0: .5, 1: .4, 2: .12, 3: .03}))
	if n.lang == "ht" and not old: hair = 0
	var heads: Array = [["m_short", "m_short", "m_slick", "m_mullet", "m_beard", "m_glasses", "m_cap"], ["f_long", "f_perm", "f_bob", "f_perm"]][n.sex]
	var skin: String = SKIN[n.lang][rng.randi() % SKIN[n.lang].size()]
	var dark := Color(skin).get_luminance() < .32
	if dark: heads = [["m_short", "m_afro", "m_beard", "m_cap"], ["f_afro", "f_bob", "f_perm"]][n.sex]; hair = 3 if old else 0
	if old: heads = [["m_bald", "m_bald", "m_glasses", "m_short", "m_cap"], ["f_bun", "f_bob", "f_bun"]][n.sex]
	var head: String = heads[rng.randi() % heads.size()]
	var h := clampf(rng.randfn(1.755 if n.sex == 0 else 1.62, .065) - (.03 if old else 0.0), 1.48, 1.96)
	var top := rng.randi_range(0, 7)
	var pattern := 0
	if body in ["m_tee", "m_tank", "f_tee", "f_tank"]: pattern = [0, 0, 1, 1][rng.randi() % 4]
	elif body in ["m_guayabera", "m_heavy", "f_dress", "f_heavy"]: pattern = [0, 0, 2, 3][rng.randi() % 4]
	if body == "m_suit": top = [1, 7, 6, 0][rng.randi() % 4]
	n.look = {"body": body, "head": head, "skin": skin, "hair": HAIR[hair], "top": TOPS[top], "top2": TOPS2[top], "bottom": BOTTOMS[rng.randi() % 6], "shoe": ["1c1815", "3c2a1e", "8a8278"][rng.randi() % 3], "pattern": pattern, "height": h}
	n.attrs = {"sex": n.sex, "height": height_bin(h), "build": 2 if "heavy" in body else (0 if rng.randf() < .3 else 1), "hair": 4 if head == "m_bald" else hair,
		"hairlen": {"f_long": 2, "f_perm": 2, "m_mullet": 1, "f_bob": 1, "m_afro": 1}.get(head, 0), "beard": 1 if head in ["m_beard", "m_slick"] else 0, "glasses": 1 if head in ["m_glasses", "m_bald", "f_bun"] else 0, "top": top, "car": 0,
		"face": [rng.randf(), rng.randf(), rng.randf(), rng.randf()]}

static func height_bin(h: float) -> int:
	return 0 if h < 1.57 else 1 if h < 1.68 else 2 if h < 1.79 else 3 if h < 1.88 else 4

## What someone does at an hour: [activity, hours to spend].
static func plan(n: Npc, hour: float, weekend: bool, rng: RandomNumberGenerator, outdoors_ok: bool, fear: float) -> Array:
	var h := fposmod(hour + n.shift, 24.0)
	var a := "home"; var d := 1.0
	match n.job:
		"retiree":
			if h < 7 or h >= 21.5: a = "sleep"; d = 2
			elif h < 8.5: a = "home"
			elif h < 11: a = ["bench", "stroll", "eat"][rng.randi() % 3]; d = .9
			elif h < 13: a = "eat"; d = .8
			elif h < 16: a = "home"; d = 1.5
			elif h < 20: a = ["bench", "stroll", "lobby", "shop"][rng.randi() % 4]; d = .8
		"office":
			if h < 7 or h >= 23.3: a = "sleep"; d = 2
			elif h < 8.6: a = "home"
			elif not weekend and h < 17.3: a = "eat" if h > 12 and h < 12.9 else "work"; d = .8
			elif weekend and h < 18: a = ["beach", "shop", "stroll", "eat"][rng.randi() % 4]; d = 1.2
			else: a = ["home", "eat", "bar"][rng.randi() % 3]; d = 1.2
		"clerk", "cook", "hotel", "nurse":
			var night := n.id % 3 == 0 and n.job != "clerk"
			var s := 15.0 if night else 7.6
			if h >= s and h < s + 8.6: a = "work"; d = 1.5
			elif (h < 6.5) or (night and h < 9) or h >= 23.7: a = "sleep"; d = 1.5
			else: a = ["home", "eat", "shop", "stroll", "home"][rng.randi() % 5]; d = 1.0
		"bartender":
			if h >= 18 or h < 3.4: a = "work"; d = 2
			elif h < 12: a = "sleep"; d = 2
			else: a = ["home", "eat", "beach"][rng.randi() % 3]
		"labor":
			if h < 5.6 or h >= 22.5: a = "sleep"; d = 1.5
			elif not weekend and h < 16.5: a = "away"; d = 2
			else: a = ["bar", "home", "eat", "stroll"][rng.randi() % 4]; d = 1.2
		"nightlife":
			if h < 3.2 or h >= 21.5: a = "club" if rng.randf() < .65 else "bar"; d = 1.6
			elif h < 12: a = "sleep"; d = 2
			else: a = ["beach", "home", "shop", "eat", "stroll"][rng.randi() % 5]
		"student":
			if h < 7.5 or (h > 1 and h < 7.5): a = "sleep"; d = 2
			elif h < 14 and not weekend: a = "away"; d = 2
			else: a = ["beach", "records", "eat", "home", "bar" if n.age >= 21 else "stroll"][rng.randi() % 5]
		"tourist":
			if h < 8 or (h >= 1 and h < 8): a = "sleep"; d = 2
			elif h < 17: a = ["beach", "beach", "eat", "shop", "stroll"][rng.randi() % 5]; d = 1.3
			else: a = ["stroll", "eat", "bar", "lobby", "club" if h > 21 else "stroll"][rng.randi() % 5]
		"homeless":
			a = "alley" if h < 7 or h > 22 else ["bench", "stroll", "alley", "beach"][rng.randi() % 4]; d = 1.5
	# The city adapts: rain and fear keep people in.
	if a in ["bench", "stroll", "beach"] and not outdoors_ok: a = "home"
	var night_out := h > 21 or h < 5
	if night_out and a in ["stroll", "bar", "club", "eat", "beach"] and rng.randf() < fear * (1.15 - n.bold): a = "home"
	return [a, d * rng.randf_range(.75, 1.25)]
