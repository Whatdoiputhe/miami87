class_name Wardrobe
## What somebody has on, for what they are doing. People own more than one shirt.

const NIGHT_TOP := ["d8d4c8", "b8c4cc", "c8b8b0", "9aa8b4", "cfc6a4", "a8a8a4", "d4bcc0"]
const NIGHT_LOW := ["8a94a4", "a49a8c", "70788a", "b0a898", "6a6258"]
const BRIGHT := ["d8543a", "2f8fa8", "e0a83a", "c84a78", "3a9a7a", "f0ece0", "5a5ab0", "e07a4a"]
const LOUD := ["f0e0b0", "e8d0c0", "f4f0e4", "f0c8a0", "e4ecd8", "2a4a6a", "d8d0f0", "a8302a"]
## kind of place -> body for a man, body for a woman, shirt, second colour
const UNIFORM := {"diner": ["m_guayabera", "f_dress", "e8b8b0", "f4efe4"], "cafe": ["m_guayabera", "f_blouse", "f0ebdc", "8a2a26"], "clinic": ["m_guayabera", "f_dress", "f2f2ee", "d8e4e8"], "mart": ["m_tee", "f_tee", "3a7a58", "e8e4d0"],
	"garage": ["m_heavy", "f_blouse", "3a4a64", "c8b890"], "gas": ["m_guayabera", "f_blouse", "a83a2a", "f0ead8"], "hotel": ["m_suit", "f_blouse", "6a2a30", "d8b868"], "bank": ["m_suit", "f_blouse", "2c3444", "e8e4d8"], "pharmacy": ["m_guayabera", "f_blouse", "eef0ee", "a8c4c8"],
	"gym": ["m_track", "f_tank", "2a5a9a", "f0f0e8"], "laundry": ["m_tee", "f_tee", "a8c4d0", "f0f0ea"], "barber": ["m_guayabera", "f_blouse", "c4dce0", "4a8a94"], "warehouse": ["m_tee", "f_tee", "6a6e60", "d8a830"], "depot": ["m_guayabera", "f_blouse", "7a8a9a", "2a3a5a"]}

## Which outfit it is right now: "" for their own clothes.
static func key(sim: CitySim, n: Npc) -> String:
	var h := sim.clock.hour()
	if n.act == "sleep": return "night"
	if n.act == "beach": return "beach"
	if n.act == "work" and n.work >= 0 and UNIFORM.has(sim.map.buildings[n.work].kind) and n.job != "pastor": return "work"
	if n.act == "home" and n.home >= 0 and n.place == n.home and (h > 22.3 - Unease.mark(n.id, 31) or h < 7.0 + Unease.mark(n.id, 33) * 1.5): return "night"
	return ""

static func of(sim: CitySim, n: Npc, k: String) -> Dictionary:
	if k == "": return n.look
	var l := n.look.duplicate(); var id := n.id; var wide := "heavy" in str(l.body)
	match k:
		"night":
			var top: String = NIGHT_TOP[id % 7]
			if n.sex == 1: l.body = "f_heavy" if wide else ["f_dress", "f_dress", "f_tee"][id % 3]; l.pattern = [0, 0, 2][id % 3]
			else: l.body = "m_heavy" if wide else ["m_tee", "m_tank", "m_guayabera"][id % 3]; l.pattern = 0
			l.top = top; l.top2 = Color(top).lightened(.12); l.bottom = NIGHT_LOW[id % 5] if l.body != "m_tank" else ["c8c4bc", "7088a0", "a85048"][id % 3]; l.shoe = l.skin
		"beach":
			l.body = ("m_heavy" if wide and id % 2 else "m_tank") if n.sex == 0 else ("f_heavy" if wide else ["f_tank", "f_tank", "f_dress"][id % 3])
			l.top = LOUD[id % 8] if id % 3 else BRIGHT[id % 8]; l.top2 = BRIGHT[(id + 3) % 8]; l.bottom = BRIGHT[(id * 5 + 1) % 8]; l.pattern = [1, 0, 2, 3][id % 4] if l.body not in ["m_tank", "f_tank"] else [0, 1][id % 2]; l.shoe = l.skin
		"work":
			var u: Array = UNIFORM[sim.map.buildings[n.work].kind]; l.body = u[n.sex]; if wide and u[n.sex] not in ["m_suit"]: l.body = "f_heavy" if n.sex == 1 and u[1] == "f_dress" else "m_heavy" if n.sex == 0 else u[1]
			l.top = u[2]; l.top2 = u[3]; l.pattern = 0; l.bottom = "e8e8e4" if u[2].begins_with("f2") else "24262c" if n.sex == 0 or u[1] != "f_dress" else l.bottom
	return l
