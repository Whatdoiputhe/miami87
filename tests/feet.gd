extends SceneTree
## Do feet slide, sink or snap? godot --headless -s tests/feet.gd
func _init() -> void: go.call_deferred()
func go() -> void:
	var out := []; var bad := 0
	for q: Array in [["walk", 1.35, {}], ["slow", .7, {}], ["run", 4.2, {}], ["old", .8, {"elderly": 1.0}], ["limp", .9, {"hurt_leg": 1.0}], ["scared", 3.0, {"scared": 1.0}], ["stand", 0.0, {}], ["sit", 0.0, {}]]:
		var slide := 0.0; var down := 0; var sink := 0.0; var jump := 0.0; var gap := 0.0
		for hb in 7:
			var h := Human.new(); h.dress({"body": "m_tee", "head": "m_short", "height": 1.75}); root.add_child(h); h.habit = hb; for k: String in q[2]: h.set(k, q[2][k])
			if q[0] == "sit": h.act("sit")
			var z := 0.0; var was := [Vector3.ZERO, Vector3.ZERO]; var wasl := [false, false]; var wasq: Array[Quaternion] = []
			for i in 900:
				h.animate(1.0 / 60.0, q[1]); z -= q[1] / 60.0
				for s in 2:
					var sk := h.skeleton; var ft := sk.get_bone_global_pose(Human.FOOT_L + s * 3); var p := ft.origin + Vector3(0, 0, z); var toe := (ft * Vector3(0, -.080, -.120)).y; var heel := (ft * Vector3(0, -.080, .05)).y
					sink = maxf(sink, -minf(toe, heel)); if i > 60:
						var low := minf(toe, heel) < .008; var held: bool = low and wasl[s]; wasl[s] = low
						if held: slide += Vector2(p.x - was[s].x, p.z - was[s].z).length(); down += 1
						gap = maxf(gap, minf(toe, heel) if s == 0 and q[1] == 0.0 and q[0] == "stand" else 0.0)
					was[s] = p
				if i > 60: for b in 17: jump = maxf(jump, rad_to_deg(wasq[b].angle_to(h._global[b])))
				wasq = h._global.duplicate()
			h.queue_free()
		if slide / maxi(down, 1) * 60.0 > .07 or sink > .004 or jump > 26.0: bad += 1
		out.append("FEET %-7s slide %.3f m/s  sinks %.3f m  fastest turn %.0f deg a frame" % [q[0], slide / maxi(down, 1) * 60.0, sink, jump])
	print("\n".join(out))
	var hs := []; for i in 60: var h := Human.new(); h.dress({"body": "m_tee", "head": "m_short", "height": 1.75}); root.add_child(h); h.habit = i; hs.append(h)
	var t := Time.get_ticks_usec(); for k in 60: for h: Human in hs: h.animate(.0166, 1.3 if h.habit % 2 else 0.0)
	print("COST %.0f us a person a frame" % (float(Time.get_ticks_usec() - t) / 3600.0)); print("FEET ", "ok" if bad == 0 else "FAIL %d" % bad); quit(bad)
