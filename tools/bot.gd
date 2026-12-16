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

var _f0 := 0
var _scripts_us := 0
var _d0 := 0
var _draw_us := 0
var _end: Node

class EndMark extends Node:
	var bot
	func _process(_dt: float) -> void:
		bot._scripts_us = Time.get_ticks_usec() - bot._f0

func _ready() -> void:
	process_priority = -1000
	_end = EndMark.new()
	_end.bot = self
	_end.process_priority = 1000
	_end.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_end)
	RenderingServer.frame_pre_draw.connect(func(): _d0 = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): _draw_us = Time.get_ticks_usec() - _d0)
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
		if "--aim2" in OS.get_cmdline_user_args() and b.label == "City Hall":
			continue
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
	if "--featuretest" in OS.get_cmdline_user_args():
		_feature_test(dt)
		return
	if "--supporttest" in OS.get_cmdline_user_args():
		_support_test(dt)
		return
	if "--restarttest" in OS.get_cmdline_user_args():
		_restart_test(dt)
		return
	if "--sfxtest" in OS.get_cmdline_user_args():
		_sfx_test(dt)
		return
	t += dt
	frames += 1
	ft += dt
	worst = maxf(worst, dt)
	var now := Time.get_ticks_usec()
	if dt > 0.06:
		print("BOT long frame %.0f ms at %.1fs: scripts %.1f ms, rest %.1f ms (draw %.1f)" % [dt * 1000.0, t, _scripts_us / 1000.0, (now - _f0 - _scripts_us) / 1000.0, _draw_us / 1000.0])
	_f0 = now
	log_t += dt
	if log_t > 3.0:
		var pl := game.player
		var gy := game.world.ground_y(pl.global_position.x, pl.global_position.z, 200.0)
		if pl.vehicle == null and pl.global_position.y < gy - 1.0:
			print("BOT !!! player below ground: y %.2f ground %.2f" % [pl.global_position.y, gy])
		var vr := get_viewport().get_viewport_rid()
		print("BOT perf: process %.1f ms physics %.1f ms  render cpu %.1f gpu %.1f ms  draws %d objects %d prims %dk" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(vr), RenderingServer.viewport_get_measured_render_time_gpu(vr), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		print("BOT prof ms/frame: " + Prof.report(frames) + "  | jobs far/gen/mesh/edit " + str(game.world.stat_jobs) + " wrecked " + str(game.chaos.wrecked.size()))
		print("BOT phys monitor %.1f ms, active bodies %d, steps/frame est" % [Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
		print("BOT t=%.1f avg %.1f ms worst %.1f ms chunks %d vehicles %d crowd %d traffic %d chaos %d" % [t, ft / frames * 1000.0, worst * 1000.0, game.world.chunks.size(), game.vehicles.size(), game.crowd.n, game.traffic.cars.size(), int(Save.chaos)])
		log_t = 0.0
		frames = 0
		ft = 0.0
		worst = 0.0
	match step:
		0:
			var args := OS.get_cmdline_user_args()
			if "--noshadow" in args:
				game.env.sun.shadow_enabled = false
			if "--nofx" in args:
				game.fx.visible = false
			if "--noglow" in args:
				game.env.env.glow_enabled = false
			if "--nofar" in args:
				for c in game.world.cells:
					if c.far:
						c.far.queue_free()
						c.far = null
			if "--nocrowd" in args:
				game.crowd.visible = false
				game.traffic.visible = false
			if "--noshake" in args:
				game.player.set_meta("noshake", true)
			if "--nocycle" in args:
				game.env.cycle = false
				game.env.set_process(false)
			if "--nohud" in args:
				game.hud.root.visible = false
			if "--quit10" in args:
				get_tree().create_timer(10.5).timeout.connect(get_tree().quit)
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
				if fmod(t, 0.9) < dt and not "--nofire" in OS.get_cmdline_user_args():
					_fire("rocket")
			if t > 9.0:
				_shot("rockets")
				step = 3
		3:
			_fire("minigun")
			if t > 12.0:
				_shot("minigun")
				step = 30
		30:
			var seq := ["railgun", "cluster", "drill", "wreckball", "tornado", "lightning", "orbital"]
			var k := int((t - 12.0) / 2.0)
			if k < seq.size():
				if fmod(t - 12.0, 2.0) < dt:
					var b := _nearest_building()
					if not b.is_empty():
						_aim_at(Vector3((b.min.x + b.max.x) * 0.5, b.min.y + 8, b.min.z) * Vox.VS)
					game.player.arsenal.cooldown = 0.0
					_fire(seq[k])
					print("BOT fired ", seq[k])
				if fmod(t - 12.0, 2.0) > 1.6 and fmod(t - 12.0, 2.0) < 1.6 + dt * 1.5:
					_shot("w_" + seq[k])
			else:
				step = 4
		4:
			var b := _nearest_building()
			if not b.is_empty():
				_aim_at(Vector3((b.min.x + b.max.x) * 0.5, b.min.y + 4, b.min.z) * Vox.VS)
				_fire("nuke")
			step = 5
		5:
			if t > 31.0:
				_shot("nuke")
				step = 6
		6:
			if t > 33.0:
				_shot("aftermath")
				game.creator.spawn("barrels")
				game.creator.spawn("tower")
				step = 7
		7:
			if t > 35.0:
				_shot("created")
				var v := VehicleSpawner.spawn(game, "monster", game.player.global_position + Vector3(4, 1, 0), 0.0)
				game.player.enter_vehicle(v)
				Input.action_press("move_forward")
				step = 8
		8:
			if t > 40.0:
				_shot("driving")
				Input.action_release("move_forward")
				var v = game.player.vehicle
				game.player.exit_vehicle()
				get_tree().create_timer(0.5).timeout.connect(func():
					print("BOT after exit: vehicle speed %.1f m/s, player y %.2f ground %.2f" % [v.linear_velocity.length(), game.player.global_position.y, game.world.ground_y(game.player.global_position.x, game.player.global_position.z, game.player.global_position.y + 2.0)]))
				game.env.time_of_day = 21.0
				step = 9
		9:
			if t > 42.0:
				_shot("night")
				game.hud.shop.open(0)
				step = 10
		10:
			if t > 43.0:
				_shot("shop")
				game.hud.shop.close()
				print("BOT done. chaos=%d buildings=%d voxels=%d" % [int(Save.chaos), int(Save.stats.buildings), int(Save.stats.voxels)])
				get_tree().quit()

var _tower := Vector3.ZERO

func _support_test(dt: float) -> void:
	t += dt
	var pl := game.player
	match step:
		0:
			pl.yaw = PI
			pl.pitch = 0.15
			game.creator.spawn("tower")
			var fwd := Basis(Vector3.UP, pl.yaw) * Vector3(0, 0, -1)
			_tower = pl.global_position + fwd * 14.0
			step = 1
		1:
			if t > 3.0:
				_shot("support_before")
				var base := Vector3(_tower.x, game.world.ground_y(_tower.x, _tower.z, _tower.y + 3.0) + 1.5, _tower.z)
				for i in 12:
					var a := TAU * i / 12.0
					game.explode(base + Vector3(cos(a), 0, sin(a)) * 4.0, 3.0, {"fx": "boom"})
				print("BOT cut tower base at ", base)
				step = 2
		2:
			if t > 5.0:
				pl.pitch = 0.5
				_shot("support_falling")
				step = 3
		3:
			if t > 9.0:
				_shot("support_after")
				print("BOT support test done, falling nodes: ", get_tree().get_nodes_in_group("x").size())
				get_tree().quit()

# ---------------------------------------------------------------- feature test

var _ft_t := 0.0
var _ft_chaos := 0.0
var _fails := 0
var _front := Vector3.ZERO

func _check(name: String, ok: bool, info := "") -> void:
	print("BOT %s %s %s" % ["PASS" if ok else "FAIL", name, info])
	if not ok:
		_fails += 1

func _aim_front(h := 2.0) -> void:
	_aim_at(_front + Vector3(0, h, 0))

func _wall(c: int) -> void:
	## A fresh 8 m tall block wall in front of the player to test against.
	var v := Vox.w2v(_front)
	game.world.stamp(Vox.SH_BOX, Vox.F_SOLID, v.x - 16, Vox.WALK, v.z - 2, 32, 32, 6, c)

func _feature_test(dt: float) -> void:
	t += dt
	_ft_t += dt
	var pl := game.player
	var a := pl.arsenal
	match step:
		0:
			for list in [Catalog.WEAPONS, Catalog.POWERS, Catalog.VEHICLES]:
				for it in list:
					Save.owned[it.id] = 1
			game.events.next_in = 9999.0
			pl.yaw = PI
			_front = pl.global_position + Basis(Vector3.UP, pl.yaw) * Vector3(0, 0, -9)
			_front.y = game.world.ground_y(_front.x, _front.z, _front.y + 3.0)
			var v := Vox.w2v(_front)
			# wooden hut with a leafy roof to burn
			game.world.stamp(Vox.SH_BOX, Vox.F_SOLID, v.x - 8, Vox.WALK, v.z - 8, 16, 24, 16, Pal.WOOD)
			game.world.stamp(Vox.SH_BOX, Vox.F_SOLID, v.x - 10, Vox.WALK + 24, v.z - 10, 20, 6, 20, Pal.LEAF)
			step = 1
			_ft_t = 0.0
		1:
			_aim_front(2.0)
			a.weapon_id = "flamethrower"
			a.trigger(true, false, false, pl.global_position + Vector3(0, 1.3, 0), pl.cam.global_position, -pl.cam.global_basis.z)
			if _ft_t > 3.0:
				a.trigger(false, false, false, Vector3.ZERO, Vector3.ZERO, Vector3.FORWARD)
				_check("fire_spreads", game.fire.burning() > 0, "burning=%d" % game.fire.burning())
				_shot("ft_fire")
				step = 2
				_ft_t = 0.0
		2:
			if _ft_t > 8.0:
				_shot("ft_fire_later")
				_check("fire_burns_blocks", game.fire.burning() > 0 or Save.stats.voxels > 200, "burning=%d voxels=%d" % [game.fire.burning(), Save.stats.voxels])
				_front += Basis(Vector3.UP, pl.yaw) * Vector3(12, 0, 0)
				step = 3
				_ft_t = 0.0
				_wi = 0
		3:
			var ws := ["megahammer", "acid", "gravity_skip", "shock", "swarm"]
			if _ft_t > 0.4 and _wi < ws.size():
				var id: String = ws[_wi]
				if id != "gravity_skip":
					if id == "megahammer":
						pl.global_position = _front + Basis(Vector3.UP, pl.yaw) * Vector3(0, 0, 3.5) + Vector3(0, 0.3, 0)
						pl.reset_physics_interpolation()
					_wall(Pal.CONC)
					var before: int = int(Save.stats.voxels)
					_aim_front(3.0)
					pl.equip(id)
					a.cooldown = 0.0
					var from := pl.cam.global_position
					a.trigger(true, true, false, pl.global_position + Vector3(0, 1.3, 0), from, -pl.cam.global_basis.z)
					_pending = [id, before]
				_wi += 1
				_ft_t = -2.0
			elif _ft_t > 0.3 and _pending.size() > 0:
				var gained := int(Save.stats.voxels) - int(_pending[1])
				_check("weapon_" + _pending[0], gained > 0, "voxels=%d" % gained)
				_shot("ft_" + _pending[0])
				_pending = []
			elif _wi >= ws.size() and _pending.is_empty():
				step = 4
				_ft_t = 0.0
		4:
			# gravity gun: spawn a car, grab it, throw it
			if _ft_t < 0.1:
				var car := VehicleSpawner.spawn(game, "sedan", pl.global_position + Basis(Vector3.UP, pl.yaw) * Vector3(0, 0.6, -9), pl.yaw)
				_pending = [car]
			elif _ft_t > 1.0 and _once("grab"):
				_aim_at(_pending[0].global_position)
				pl.equip("gravity")
				a.cooldown = 0.0
				a.trigger(false, true, false, Vector3.ZERO, pl.cam.global_position, -pl.cam.global_basis.z)
				_check("gravity_grab", a.held_obj != null)
			elif _ft_t > 2.5 and _once("throw"):
				_shot("ft_gravity_hold")
				pl.pitch = 0.0
				a.cooldown = 0.0
				a.trigger(false, true, false, Vector3.ZERO, pl.cam.global_position, -pl.cam.global_basis.z)
				_check("gravity_throw", a.held_obj == null and a.thrown.size() > 0)
			elif _ft_t > 4.0:
				step = 5
				_ft_t = 0.0
				_pending = []
		5:
			# wingsuit
			if _ft_t < 0.1:
				pl.global_position += Vector3(0, 60, 0)
				pl.reset_physics_interpolation()
				pl.velocity = Vector3.ZERO
				pl.pitch = -0.3
				pl.jet_fuel = 0.0
			elif _ft_t > 1.0 and _ft_t < 3.0:
				Input.action_press("jump")
			elif _ft_t >= 3.0 and _once("glide"):
				_check("wingsuit_glide", pl.gliding, "vy=%.1f" % pl.velocity.y)
				_shot("ft_wingsuit")
				Input.action_release("jump")
			elif _ft_t > 7.0:
				step = 6
				_ft_t = 0.0
		6:
			# bullet time + laser eyes
			if _ft_t < 0.1:
				Input.action_press("bullet_time")
			elif _ft_t > 0.3 and _once("bt"):
				Input.action_release("bullet_time")
				_check("bullet_time", Engine.time_scale < 0.9, "scale=%.2f" % Engine.time_scale)
				_aim_front(2.0)
				Input.action_press("laser_eyes")
			elif _ft_t > 1.0 and _once("eyes"):
				_check("laser_eyes", a.eye_beam != null and a.eye_beam.visible)
				_shot("ft_eyes_bullettime")
				Input.action_release("laser_eyes")
			elif _ft_t > 3.0:
				step = 7
				_ft_t = 0.0
				_wi = 0
		7:
			var kinds := ["frenzy", "golden", "rampage", "supply", "blimps"]
			if _wi < kinds.size() and _ft_t > 0.5:
				var k: String = kinds[_wi]
				game.events.start(k)
				var ok: bool = game.events.active() and game.events.kind == k
				if k == "frenzy":
					ok = ok and game.chaos.multiplier() >= 3.0
				_check("event_" + k, ok, game.events.detail)
				_pending = [k]
				_wi += 1
				_ft_t = -1.5
			elif _ft_t > 0.0 and _pending.size() > 0:
				var k: String = _pending[0]
				_check("event_panel_" + k, game.hud.ev_box.visible)
				_shot("ft_event_" + k)
				if k == "supply" and game.events._crate:
					Save.owned.erase("orbital")
					game.events._crate.position = pl.global_position + Vector3(0, 0.2, 0)
					game.events._tick_crate(0.016)
					_check("supply_trial", game.events.trial_id != "" and Save.level(game.events.trial_id) > 0, game.events.trial_id)
				if k == "blimps":
					var b: Array = game.events._blimps[0]
					for i in 3:
						game.explode(b[0].position, 3.0, {"fx": "boom"})
					_check("blimp_shot", b[1] <= 0 and game.events.progress >= 1.0, "hp=%d" % b[1])
				_pending = []
			elif _wi >= kinds.size() and _pending.is_empty() and _ft_t > 0.5:
				_shot("ft_final")
				print("BOT feature test done: %d failures" % _fails)
				get_tree().quit()

## Pause menu RESTART CITY then NEW GAME, pressing the real buttons and dialogs.
var _rt_game: Game
var _rt_v := Vector3i.ZERO
var _rt_seed := 0

func _press_menu(text: String) -> void:
	var pm := game.hud.pause
	pm.open()
	for b in pm.panel.get_children():
		if b is Button and b.text == text:
			b.pressed.emit()
	pm._dialog.get_ok_button().pressed.emit()

func _restart_test(dt: float) -> void:
	t += dt
	if game == _rt_game:
		return  # old game still being torn down / new one loading
	match step:
		0:
			Save.add_chaos(12345.0)
			Save.owned["rocket"] = 1
			_rt_seed = Save.city_seed
			_rt_v = Vox.w2v(game.player.global_position + Vector3(0, 0, -9))
			_rt_v.y = Vox.WALK + 40
			game.world.stamp(Vox.SH_BOX, Vox.F_SOLID, _rt_v.x, _rt_v.y, _rt_v.z, 4, 4, 4, Pal.WOOD)
			_check("stamp_placed", game.world.get_voxel(_rt_v.x + 1, _rt_v.y + 1, _rt_v.z + 1) != 0)
			_rt_game = game
			_press_menu("RESTART CITY")
			step = 1
		1:
			_check("restart_same_city", Save.city_seed == _rt_seed, "seed=%d" % Save.city_seed)
			_check("restart_edits_gone", game.world.get_voxel(_rt_v.x + 1, _rt_v.y + 1, _rt_v.z + 1) == 0)
			_check("restart_keeps_progress", Save.chaos >= 12345.0 and Save.level("rocket") == 1, "chaos=%d" % Save.chaos)
			_check("restart_unpaused", not get_tree().paused and not game.hud.pause.visible)
			_rt_game = game
			_press_menu("NEW GAME")
			step = 2
		2:
			_check("new_game_new_city", Save.city_seed != _rt_seed, "seed=%d" % Save.city_seed)
			_check("new_game_wipes_progress", Save.chaos < 1.0 and Save.level("rocket") == 0 and Save.lifetime_chaos < 1.0, "chaos=%d" % Save.chaos)
			_check("new_game_unpaused", not get_tree().paused and not game.hud.pause.visible)
			print("BOT restart test done: %d failures" % _fails)
			get_tree().quit()

## Looping sounds played as one-shots must end; held beams/flames must go quiet
## as soon as the player stops driving them (e.g. gets in a car).
func _sfx_looping_count() -> int:
	var n := 0
	for p in Sfx.get_children():
		if (p is AudioStreamPlayer3D or p is AudioStreamPlayer) and p.playing and p.stream is AudioStreamWAV and p.stream.loop_mode != AudioStreamWAV.LOOP_DISABLED and p.bus == "SFX":
			n += 1
	return n

func _sfx_test(dt: float) -> void:
	if not Sfx.is_ready:
		if DisplayServer.get_name() == "headless" and Sfx._task < 0:
			Sfx._generate_all()  # headless skips synthesis; the dummy driver still plays
			Sfx.is_ready = true
		return
	t += dt
	var pl := game.player
	var a := pl.arsenal
	match step:
		0:
			Sfx.play("blackhole", pl.global_position, -4.0, 2.0)
			Sfx.play("laser", null, 0.0, 0.5, 0.08, 0.6)
			_check("loop_oneshots_start", _sfx_looping_count() == 2, "n=%d" % _sfx_looping_count())
			Save.owned["laser"] = 1
			Save.owned["flamethrower"] = 1
			pl.equip("laser")
			t = 0.0
			step = 1
		1:
			if t < 0.3:
				_fire("laser")  # held beam, called every frame like the player does
			else:
				_check("beam_sound_on", a.beam_on and a.beam_sound != null)
				t = 0.0
				step = 2
		2:
			# no trigger this frame (as when the player is in a vehicle)
			_check("beam_stops_without_trigger", not a.beam_on and a.beam_sound == null)
			pl.equip("flamethrower")
			step = 3
		3:
			if t < 0.3:
				_fire("flamethrower")
			else:
				pl.equip("laser")  # switch weapon while still "holding" fire
				_fire("laser")
				t = 0.0
				step = 4
		4:
			_fire("laser")
			_check("flame_stops_on_switch", a._flame_snd == null)
			step = 5
		5:
			if t > 1.8:
				_check("loop_oneshots_end", _sfx_looping_count() == 0, "n=%d" % _sfx_looping_count())
				print("BOT sfx test done: %d failures" % _fails)
				get_tree().quit()

var _wi := 0
var _pending: Array = []
var _done_once := {}

func _once(n: String) -> bool:
	if _done_once.has(n):
		return false
	_done_once[n] = true
	return true
