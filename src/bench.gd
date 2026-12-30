class_name Bench
extends Node
## "Test this PC": six places, a few seconds each, then a plain text report. Nothing is sent anywhere.
## From a command line: Miami87.exe -- bench   (writes the report and quits)

const HOLD := 7.0
var g: Game
var rows: Array = []
var folder := ""

func run(game: Game) -> void:
	g = game; var was_auto := g.auto; g.auto = true; g.hud.close(false); g.hud.black_want = 1.0; Sound.quiet()
	var vs := DisplayServer.window_get_vsync_mode(); var cap := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	var desk := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP); folder = (desk if desk != "" and DirAccess.dir_exists_absolute(desk) else OS.get_user_data_dir()).path_join("Miami87 test")
	if DirAccess.make_dir_recursive_absolute(folder) != OK: folder = OS.get_user_data_dir().path_join("Miami87 test"); DirAccess.make_dir_recursive_absolute(folder)
	var t := Time.get_ticks_msec(); await g.load_city(); var load_s := (Time.get_ticks_msec() - t) / 1000.0
	g._start(); g.player.control = false; g.hud.black = 0.0; g.hud.black_want = 0.0
	var m := g.sim.map; var mart: Dictionary = m.buildings[g.sim.player.job_b]; var home := g.sim.home_pos(-1)
	await _look("Street at noon", 12.0, Vector3(73.5, 0, 110), 0.0, 0.0)
	await _look("Ocean Drive at night", 21.5, Vector3(73.5, 0, 200), PI, 0.0)
	await _look("Street in a storm", 22.0, Vector3(-28.5, 0, 150), 0.0, 1.0)
	await _look("Inside the Night Owl", 23.0, CityMap.local(mart, 1.35, 4.2), CityMap.heading(mart, 1.0), 0.0)
	await _look("My room", 20.0, home, 0.0, 0.0)
	g.player.place(g.sim.player.car_pos + Vector3(-2.5, 0, 0), 0.0); g.player.enter_car(); g.player.car.position = Vector3(CityMap.AVENUES[1].x + 2.2, 0, 300); g.player.car.rotation.y = 0.0; g.player.yaw = 0.0
	await _look("Driving at night", 22.5, Vector3.INF, 0.0, 0.0)
	Input.action_release("forward"); _report(load_s)
	DisplayServer.window_set_vsync_mode(vs); Engine.max_fps = cap; g.auto = was_auto; g.state = "title"; Sound.quiet()
	if "bench" in OS.get_cmdline_user_args(): get_tree().quit(); return
	await g.title(); g.hud.note("Saved in the folder \"Miami87 test\"%s." % (" on your desktop" if folder.begins_with(desk) and desk != "" else ""), 12.0); OS.shell_open(folder); queue_free()

func _look(what: String, hour: float, at: Vector3, yaw: float, rain: float) -> void:
	var p := g.player; g.sim.clock.seconds = 86400.0 + fposmod(hour - 19.6667, 24.0) * 3600.0; g.sim.skip(4.0); g.visit = {}; g.hud.close(false); g.hud.hush(); p.control = false
	if at != Vector3.INF: p.place(at, yaw); p.first = true
	var warm := 1.6; var times := PackedFloat32Array(); var t0 := Time.get_ticks_usec(); var last := t0; var calls := 0.0; var loud := -80.0; var seen := 0; var first := 0.0; var from := 0.0
	while true:
		await get_tree().process_frame
		if rain > 0.0: g.sim.weather.rain = rain; g.sim.weather.wetness = 1.0
		if at == Vector3.INF: p.control = false; p.car.position.z -= 9.0 * get_process_delta_time(); p.car_v = 9.0
		else: p.yaw += get_process_delta_time() * .5
		var now := Time.get_ticks_usec(); var run_ := (now - t0) / 1e6
		seen += 1
		if from == 0.0:
			first = maxf(first, (now - last) / 1000.0)
			if run_ > warm and seen > 12: from = run_
		else: times.append((now - last) / 1000.0); calls = maxf(calls, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)); loud = maxf(loud, maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)))
		last = now
		if from > 0.0 and run_ - from > HOLD - warm and times.size() > 3: break
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(folder.path_join("%d %s.jpg" % [rows.size() + 1, what]), .85)
	var s := times.duplicate(); s.sort(); var sum := 0.0; for x in s: sum += x
	var tail := maxi(1, s.size() / 100); var worst := 0.0; for i in tail: worst += s[s.size() - 1 - i]
	rows.append([what, 1000.0 * s.size() / sum, 1000.0 / (worst / tail), s[-1], first, calls, loud])

func _report(load_s: float) -> void:
	var v := OS.get_video_adapter_driver_info(); var mem := OS.get_memory_info()
	var l := ["MIAMI 87 test", "", "System       %s %s" % [OS.get_name(), OS.get_version()], "Processor    %s, %d threads" % [OS.get_processor_name(), OS.get_processor_count()], "Memory       %.1f GB" % (float(mem.physical) / 1073741824.0),
		"Graphics     %s" % RenderingServer.get_video_adapter_name(), "Driver       %s" % (" ".join(v) if not v.is_empty() else RenderingServer.get_video_adapter_api_version()), "Window       %d x %d" % [get_window().size.x, get_window().size.y], "Shadows      %s" % ("on" if int(Settings.v.shadows) == 1 else "off"), "Sound        %s, %d Hz" % [AudioServer.get_driver_name(), int(AudioServer.get_mix_rate())], "Loading      %.1f s" % load_s, "",
		"%-24s %9s %10s %10s %11s %7s %10s" % ["place", "avg fps", "worst 1%", "longest", "first look", "draws", "loudest"]]
	for r: Array in rows: l.append("%-24s %9.0f %10.0f %7.1f ms %8.0f ms %7d %7.1f dB" % r)
	var low := 1e9; for r: Array in rows: low = minf(low, r[2])
	l.append(""); l.append("Smooth everywhere." if low >= 55.0 else "Playable, with dips." if low >= 28.0 else "Too slow somewhere. Turn shadows off in Settings.")
	var f := FileAccess.open(folder.path_join("report.txt"), FileAccess.WRITE)
	if f: f.store_string("\r\n".join(l) + "\r\n"); f.close()
	print("\n".join(l))
