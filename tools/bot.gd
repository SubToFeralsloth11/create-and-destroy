extends Node
## Automated playtest driver (run with: -- --autoplay --bot). Unlocks gear,
## blows things up, drives, flies, takes screenshots and prints timings.
## Screenshots go to /tmp/cad_shots/play_*.png.

var game: Game
var t := 0.0
var step := 0
var log_t := 0.0
var frames := 0
var ft := 0.0
var worst := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	DirAccess.make_dir_recursive_absolute("/tmp/cad_shots")

func _menu_shot() -> void:
	get_viewport().get_texture().get_image().save_png("/tmp/cad_shots/play_menu.png")
	get_parent().start_game()

func _shot(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("/tmp/cad_shots/play_%s.png" % name)
	print("BOT shot %s at %.1fs  fps=%d chunks=%d" % [name, t, Engine.get_frames_per_second(), game.world.chunks.size()])

func _aim_at(p: Vector3) -> void:
	var pl := game.player
	var d := p - pl.cam.global_position
	pl.yaw = atan2(-d.x, -d.z)
	pl.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _fire(id: String) -> void:
	var pl := game.player
	pl.equip(id)
	pl.arsenal.cooldown = 0.0
	var from := pl.cam.global_position
	var dir := -pl.cam.global_basis.z
	pl.arsenal.trigger(true, true, false, pl.global_position + Vector3(0, 1.3, 0), from, dir)

func _nearest_building() -> Dictionary:
	var best := {}
	var bd := INF
	for b in game.city.buildings:
		var c := (Vector3(b.min) + Vector3(b.max)) * 0.5 * Vox.VS
		var d := c.distance_to(game.player.global_position)
		if d < bd and d > 12.0 and (b.max.y - b.min.y) > 30:
			bd = d
			best = b
	return best

func _process(dt: float) -> void:
	game = Game.inst
	if "--menu" in OS.get_cmdline_user_args():
		t += dt
		if t > 4.0 and step == 0:
			_menu_shot()
			step = 1
		elif t > 6.5 and step == 1:
			var img := get_viewport().get_texture().get_image()
			img.save_png("/tmp/cad_shots/play_loading.png")
			get_tree().quit()
		return
	if game == null or not game.is_loaded:
		return
	t += dt
	frames += 1
	ft += dt
	worst = maxf(worst, dt)
	if dt > 0.08:
		print("BOT long frame %.0f ms at %.1fs (physics %.1f ms, process %.1f ms)" % [dt * 1000.0, t, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	log_t += dt
	if log_t > 3.0:
		var pl := game.player
		var gy := game.world.ground_y(pl.global_position.x, pl.global_position.z, 200.0)
		if pl.vehicle == null and pl.global_position.y < gy - 1.0:
			print("BOT !!! player below ground: y %.2f ground %.2f" % [pl.global_position.y, gy])
		var vr := get_viewport().get_viewport_rid()
		print("BOT perf: process %.1f ms physics %.1f ms  render cpu %.1f gpu %.1f ms  draws %d objects %d prims %dk" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(vr), RenderingServer.viewport_get_measured_render_time_gpu(vr), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		print("BOT prof ms/frame: " + Prof.report(frames))
		print("BOT t=%.1f avg %.1f ms worst %.1f ms chunks %d vehicles %d crowd %d traffic %d chaos %d" % [t, ft / frames * 1000.0, worst * 1000.0, game.world.chunks.size(), game.vehicles.size(), game.crowd.n, game.traffic.cars.size(), int(Save.chaos)])
		log_t = 0.0
		frames = 0
		ft = 0.0
		worst = 0.0
	match step:
		0:
			for list in [Catalog.WEAPONS, Catalog.POWERS, Catalog.VEHICLES]:
				for it in list:
					Save.owned[it.id] = 1
			step = 1
		1:
			if t > 2.0:
				_shot("arrive")
				step = 2
		2:
			var b := _nearest_building()
			if not b.is_empty():
				var base := Vector3((b.min.x + b.max.x) * 0.5, b.min.y + 6, b.min.z) * Vox.VS
				_aim_at(base)
				if fmod(t, 0.9) < dt:
					_fire("rocket")
			if t > 9.0:
				_shot("rockets")
				step = 3
		3:
			_fire("minigun")
			if t > 12.0:
				_shot("minigun")
				step = 4
		4:
			var b := _nearest_building()
			if not b.is_empty():
				_aim_at(Vector3((b.min.x + b.max.x) * 0.5, b.min.y + 4, b.min.z) * Vox.VS)
				_fire("nuke")
			step = 5
		5:
			if t > 17.0:
				_shot("nuke")
				step = 6
		6:
			if t > 19.0:
				_shot("aftermath")
				game.creator.spawn("barrels")
				game.creator.spawn("tower")
				step = 7
		7:
			if t > 21.0:
				_shot("created")
				var v := VehicleSpawner.spawn(game, "monster", game.player.global_position + Vector3(4, 1, 0), 0.0)
				game.player.enter_vehicle(v)
				Input.action_press("move_forward")
				step = 8
		8:
			if t > 26.0:
				_shot("driving")
				Input.action_release("move_forward")
				var v = game.player.vehicle
				game.player.exit_vehicle()
				get_tree().create_timer(0.5).timeout.connect(func():
					print("BOT after exit: vehicle speed %.1f m/s, player y %.2f ground %.2f" % [v.linear_velocity.length(), game.player.global_position.y, game.world.ground_y(game.player.global_position.x, game.player.global_position.z, game.player.global_position.y + 2.0)]))
				game.env.time_of_day = 21.0
				step = 9
		9:
			if t > 28.0:
				_shot("night")
				game.hud.shop.open(0)
				step = 10
		10:
			if t > 29.0:
				_shot("shop")
				game.hud.shop.close()
				print("BOT done. chaos=%d buildings=%d voxels=%d" % [int(Save.chaos), int(Save.stats.buildings), int(Save.stats.voxels)])
				get_tree().quit()
