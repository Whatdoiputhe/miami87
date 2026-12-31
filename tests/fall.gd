extends SceneTree
## Numbers for falls: how high joints end up, and how badly joints bend. godot --headless -s tests/fall.gd
func _init() -> void: go.call_deferred()
func go() -> void:
	var planks := 0.0; var ropes := 9.0; var wild := 0.0
	var air := 0; var stiff := 0.0; var wrong := 0; var late := 0; var n := 48; var worst := 0.0; var t0 := Time.get_ticks_usec(); var steps := 0
	for c in n:
		var h := Human.new(); h.dress({"body": "m_tee", "head": "m_short", "height": 1.75}); root.add_child(h); h.position = Vector3(20, 0, 120); h.position.y = StreetArt.ground(h.position); h.habit = c; h.rotation.y = c * 1.1
		h.act(["", "sit", "talk", ""][c % 4]); for i in 30 + c * 7: h.animate(1.0 / 30.0, 1.4 if c % 4 == 3 else 0.0)
		var d := Ragdoll.new(); d.start(h, -h.global_basis.z * (1.4 if c % 4 == 3 else 0.0), Vector3(sin(c * 2.4), 0, cos(c * 2.4)) * (c % 5) * .5)
		var k := 0
		while k < 600 and not d.asleep: d.step(); k += 1
		steps += k; if k >= 540: late += 1
		var g := StreetArt.ground(h.position); var top := 0.0
		for j in 17: top = maxf(top, d.p[j].y - g); 
		for j: int in [Human.FOOT_L, Human.FOOT_R, Human.HAND_L, Human.HAND_R]: if d.p[j].y - g > .30: air += 1
		worst = maxf(worst, top); var up := (d.p[2] - d.p[0]).normalized()
		for s in 2:
			var a := Human.LEG_L + s * 3; var fore := up.cross(d.p[Human.LEG_R] - d.p[Human.LEG_L]).normalized(); var l := (d.p[a + 2] - d.p[a]).normalized(); var off := d.p[a + 1] - d.p[a]; off -= l * off.dot(l); if (fore - l * fore.dot(l)).length() > .35 and off.dot(fore) < -.05: wrong += 1
		if c % 4 == 0:  # twelve hours on, dragged by the wrists: it moves in one piece; two days on it does not
			var before := d.p[Human.FOOT_L].distance_to(d.p[Human.HAND_L])
			for on in [true, false]:
				d.stiffen(on); d.wake(); var from := d.p[Human.HAND_L]; var bent := 0.0; var fast := 0.0
				for q in 150: d.pins = {Human.HAND_L: from + Vector3(q * .012, minf(q * .02, .8), 0)}; d.step(); bent = maxf(bent, absf(d.p[Human.FOOT_L].distance_to(d.p[Human.HAND_L]) - before)); fast = maxf(fast, d.p[Human.HEAD].distance_to(d.o[Human.HEAD]))
				d.pins = {}; if on: planks = maxf(planks, bent)
				else: ropes = minf(ropes, bent)
				wild = maxf(wild, fast)
		h.queue_free()
	print("FALL stiff bends %.2f m at most, slack %.2f m at least, fastest %.2f m a step" % [planks, ropes, wild])
	print("FALL limbs in the air %d of %d, highest joint %.2f m, knees backwards %d of %d, not at rest in 9 s %d, %.0f us a step" % [air, n * 4, worst, wrong, n * 2, late, float(Time.get_ticks_usec() - t0) / maxi(steps, 1)]); var bad := air + wrong + int(late > 2) + int(planks > .06) + int(ropes < .10); print("FALL ", "ok" if bad == 0 else "FAIL"); quit(bad)
