class_name Arsenal
extends Node3D
## All weapons: firing, projectiles, beams, sticky charges, black holes,
## airstrikes, meteors and the nuke. Owned by the player.

var game: Node
var weapon_id := "hammer"
var cooldown := 0.0
var projectiles: Array = []   # dictionaries
var charges: Array = []       # C4: [MeshInstance3D, Vector3]
var beam: MeshInstance3D
var beam_sound: AudioStreamPlayer3D
var beam_on := false
var _rng := RandomNumberGenerator.new()
var _mats := {}

func setup(g: Node) -> void:
	game = g
	beam = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 1.0)
	beam.mesh = bm
	beam.material_override = _glow_mat(Color(1.0, 0.15, 0.25), 6.0)
	beam.visible = false
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)

func _glow_mat(c: Color, e: float) -> StandardMaterial3D:
	var key := "%s_%s" % [c.to_html(), e]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	_mats[key] = m
	return m

func def() -> Dictionary:
	return Catalog.weapon(weapon_id)

func radius_mult() -> float:
	var m := (1.0 + 0.12 * Save.level("radius")) * (1.0 + 0.08 * Save.perk("mega_radius"))
	if weapon_id == "hammer" and Save.perk("golden") > 0:
		m *= 2.0
	return m

func rate_mult() -> float:
	return 1.0 + 0.1 * Save.level("rate")

# ---------------------------------------------------------------- input from player

var _trig_frame := -1
var _eye_frame := -1

func trigger(held: bool, just: bool, alt_just: bool, muzzle: Vector3, aim_from: Vector3, aim_dir: Vector3) -> void:
	_trig_frame = Engine.get_process_frames()
	var d := def()
	var mode: String = d.mode
	if mode == "beam":
		_beam(held, muzzle, aim_from, aim_dir)
		return
	if mode == "flame":
		_flame(held, muzzle, aim_from, aim_dir)
		return
	if mode == "gravity":
		_gravity_input(just, alt_just, aim_from, aim_dir)
		return
	if alt_just and mode == "c4":
		detonate_charges()
	if cooldown > 0.0:
		return
	var auto := mode in ["hitscan", "bolt"]
	if not (just or (held and auto)):
		return
	cooldown = d.cooldown / rate_mult()
	var target := _aim_point(aim_from, aim_dir, d.get("range", 400.0))
	var dir := (target - muzzle).normalized()
	var r: float = d.radius * radius_mult()
	match mode:
		"melee":
			# swing from the hero, not the (third-person) camera
			var swing_from: Vector3 = game.player.global_position + Vector3(0, 1.2 * game.player.titan_scale, 0)
			var hit: Dictionary = game.world.raycast(swing_from, aim_dir, d.range * game.player.titan_scale)
			var p: Vector3 = hit.point if hit.hit else swing_from + aim_dir * d.range
			game.hit_entities(p, 1.6, 9.0)
			if hit.hit:
				game.explode(p, r, {"fx": "hit", "sound": "hammer"})
				game.shake(0.12)
			else:
				Sfx.play("throw", muzzle, -6.0)
		"bolt":
			_spawn("bolt", muzzle, dir * d.speed, r)
			Sfx.play("blaster", muzzle, -4.0)
		"scatter":
			for i in d.pellets:
				var sd := (dir + Vector3(_rng.randfn(0, d.spread), _rng.randfn(0, d.spread), _rng.randfn(0, d.spread))).normalized()
				_spawn("pellet", muzzle, sd * 120.0, r)
			Sfx.play("shotgun", muzzle)
			game.shake(0.2)
		"throw":
			_spawn("grenade", muzzle, dir * d.speed + Vector3(0, 4.0, 0), r)
			Sfx.play("throw", muzzle)
		"rocket":
			_spawn("rocket", muzzle, dir * d.speed, r)
			Sfx.play("rocket", muzzle)
			game.shake(0.15)
		"hitscan":
			var sd := (aim_dir + Vector3(_rng.randfn(0, d.spread), _rng.randfn(0, d.spread), _rng.randfn(0, d.spread))).normalized()
			var hit: Dictionary = game.world.raycast(aim_from, sd, d.range)
			Sfx.play("minigun", muzzle, -6.0, 1.0, 0.15)
			var bt: float = game.events.ray_blimp(aim_from, sd, d.range)
			if bt < (hit.dist if hit.hit else INF):
				hit = {"hit": true, "point": aim_from + sd * bt}
			_tracer(muzzle, hit.point if hit.hit else aim_from + sd * d.range)
			if hit.hit:
				game.explode(hit.point, r, {"fx": "hit", "sound": ""})
				game.hit_entities(hit.point, 1.2, 6.0)
			game.shake(0.04)
		"c4":
			if charges.size() >= d.max:
				Sfx.play("error")
				return
			_spawn("c4", muzzle, dir * 24.0 + Vector3(0, 3, 0), r)
			Sfx.play("throw", muzzle)
		"blackhole":
			_spawn("blackhole", muzzle + dir * 2.0, dir * d.speed, r)
			Sfx.play("rocket", muzzle, 0.0, 0.5)
		"airstrike":
			_airstrike(target, dir, r)
		"meteor":
			_meteors(target, r)
		"nuke":
			_spawn("nuke", muzzle, dir * 30.0 + Vector3(0, 6, 0), r)
			Sfx.play("throw", muzzle, 0.0, 0.7)
		"rail":
			_rail(muzzle, aim_from, aim_dir, d.range, r)
		"cluster":
			_spawn("cluster", muzzle, dir * d.speed + Vector3(0, 5.0, 0), r)
			Sfx.play("throw", muzzle, 0.0, 0.8)
		"drill":
			_spawn("drill", muzzle + dir, dir * d.speed, r)
			Sfx.play("rocket", muzzle, 0.0, 0.6)
		"wreckball":
			_spawn("ball", muzzle + dir * 3.0 + Vector3(0, 1.5, 0), dir * d.speed + Vector3(0, 6.0, 0), r)
			Sfx.play("throw", muzzle, 2.0, 0.4)
			game.shake(0.2)
		"tornado":
			var flat := Vector3(dir.x, 0, dir.z).normalized()
			var at := target if target.distance_to(muzzle) < 60.0 else muzzle + flat * 25.0
			at.y = game.world.ground_y(at.x, at.z, at.y + 4.0)
			var tp := _spawn("tornado", at, flat * 7.0, r)
			tp.sound = Sfx.loop_player("wind", tp.mi, 6.0)
			game.banner("TORNADO!", "")
		"lightning":
			_storm(target, r)
		"orbital":
			_orbital(target, r)
		"acid":
			_spawn("acid", muzzle, dir * d.speed + Vector3(0, 3.0, 0), r)
			Sfx.play("throw", muzzle, -2.0, 1.4)
		"swarm":
			for i in 12:
				get_tree().create_timer(i * 0.06).timeout.connect(func():
					var side := Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1)).normalized()
					var m := _spawn("mini", muzzle, (dir + side * 0.9).normalized() * 26.0, r)
					m["target"] = target + Vector3(randf_range(-3, 3), randf_range(0, 2), randf_range(-3, 3))
					Sfx.play("rocket", muzzle, -6.0, 1.6))
		"shock":
			_shock(muzzle, dir, r)

func _aim_point(from: Vector3, dir: Vector3, rng: float) -> Vector3:
	var hit: Dictionary = game.world.raycast(from, dir, rng)
	if hit.hit:
		return hit.point
	return from + dir * rng

# ---------------------------------------------------------------- projectiles

func _spawn(kind: String, pos: Vector3, vel: Vector3, r: float) -> Dictionary:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var col := Color.WHITE
	var e := 0.0
	match kind:
		"bolt": bm.size = Vector3(0.18, 0.18, 0.6); col = Color(0.3, 0.75, 1.0); e = 5.0
		"pellet": bm.size = Vector3(0.1, 0.1, 0.3); col = Color(1.0, 0.7, 0.3); e = 4.0
		"grenade": bm.size = Vector3(0.3, 0.3, 0.3); col = Color(0.25, 0.45, 0.2)
		"rocket": bm.size = Vector3(0.25, 0.25, 0.9); col = Color(0.85, 0.2, 0.15)
		"c4": bm.size = Vector3(0.4, 0.25, 0.3); col = Color(0.55, 0.3, 0.8); e = 0.5
		"blackhole": bm.size = Vector3(1.2, 1.2, 1.2); col = Color(0.05, 0.0, 0.1)
		"bomb": bm.size = Vector3(0.5, 0.5, 1.4); col = Color(0.3, 0.32, 0.35)
		"meteor": bm.size = Vector3(2.2, 2.2, 2.2); col = Color(1.0, 0.45, 0.1); e = 3.0
		"nuke": bm.size = Vector3(0.5, 0.5, 0.8); col = Color(0.65, 0.85, 0.25); e = 1.5
		"cluster": bm.size = Vector3(0.45, 0.45, 0.45); col = Color(0.94, 0.5, 0.69); e = 0.8
		"bomblet": bm.size = Vector3(0.2, 0.2, 0.2); col = Color(1.0, 0.6, 0.3); e = 2.0
		"drill": bm.size = Vector3(0.6, 0.6, 1.6); col = Color(0.77, 0.6, 0.42); e = 0.3
		"ball": bm.size = Vector3(2.6, 2.6, 2.6); col = Color(0.36, 0.39, 0.42)
		"tornado": bm.size = Vector3(2.0, 18.0, 2.0); col = Color(0.72, 0.68, 0.78)
		"acid": bm.size = Vector3(0.35, 0.35, 0.35); col = Color(0.36, 1.0, 0.48); e = 3.0
		"mini": bm.size = Vector3(0.15, 0.15, 0.5); col = Color(1.0, 0.25, 0.35); e = 2.0
	mi.mesh = bm
	mi.material_override = _glow_mat(col, e) if e > 0.0 else _glow_mat(col, 0.0)
	mi.position = pos
	if vel.length_squared() > 0.01:
		mi.look_at_from_position(pos, pos + vel, Vector3.UP if absf(vel.normalized().y) < 0.99 else Vector3.RIGHT)
	game.add_child(mi)
	var p := {"kind": kind, "pos": pos, "vel": vel, "r": r, "mi": mi, "t": 0.0, "stuck": false}
	projectiles.append(p)
	return p

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("arsenal", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	cooldown = maxf(cooldown - dt / maxf(Engine.time_scale, 0.05), 0.0)
	_gravity_tick(dt)
	# Held beams/flames/eyes stop the moment the player stops driving them this
	# frame (weapon switch, vehicle, create mode, wheel, menus), sound included.
	var frame := Engine.get_process_frames()
	var mode: String = def().mode
	if beam_on and (_trig_frame != frame or mode != "beam"):
		_beam(false, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	if _flame_snd and (_trig_frame != frame or mode != "flame"):
		_flame(false, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	if _eye_snd and _eye_frame != frame:
		eyes(false, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	if weapon_id != "gravity" and held_obj:
		_release(Vector3.ZERO)
	for i in range(projectiles.size() - 1, -1, -1):
		var p: Dictionary = projectiles[i]
		if _step(p, dt):
			if is_instance_valid(p.mi):
				p.mi.queue_free()
			projectiles.remove_at(i)

func _step(p: Dictionary, dt: float) -> bool:
	## Returns true when the projectile is finished.
	p.t += dt
	var kind: String = p.kind
	var w: VoxelWorld = game.world
	if p.stuck:
		if kind == "blackhole":
			return _blackhole_tick(p, dt)
		if kind == "acid":
			return _acid_tick(p, dt)
		return false
	match kind:
		"drill": return _drill_tick(p, dt)
		"ball": return _ball_tick(p, dt)
		"tornado": return _tornado_tick(p, dt)
	var grav := 0.0
	match kind:
		"grenade", "c4", "nuke", "cluster", "bomblet", "acid": grav = 22.0
		"bomb": grav = 14.0
		"pellet": grav = 4.0
		"meteor": grav = 0.0
	p.vel.y -= grav * dt
	var v: Vector3 = p.vel
	var step := v * dt
	var hit: Dictionary = w.raycast(p.pos, v, step.length() + 0.05) if step.length() > 0.0001 else {"hit": false}
	if kind == "mini":
		var to: Vector3 = p.target - p.pos
		var want := to.normalized() * 48.0
		p.vel = p.vel.lerp(want, clampf(dt * (2.0 + p.t * 4.0), 0.0, 1.0))
		v = p.vel
		step = v * dt
		hit = w.raycast(p.pos, v, step.length() + 0.05)
		if randf() < 0.6:
			game.fx.puff(p.pos, Vector3.ZERO, 1, 0.25, 0.5)
		if to.length() < 1.0:
			hit = {"hit": true, "point": p.pos}
	var ent: bool = kind in ["bolt", "pellet", "rocket", "meteor", "bomb", "nuke", "mini"] and game.entity_at(p.pos, 1.3)
	if kind == "rocket" or kind == "meteor":
		if randf() < 0.8:
			game.fx.puff(p.pos - v.normalized() * 0.6, -v * 0.05 + Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5), 0 if kind == "rocket" else 0, 0.35 if kind == "rocket" else 1.4, 0.25)
			game.fx.puff(p.pos - v.normalized() * 0.9, Vector3(0, 0.8, 0), 1, 0.4 if kind == "rocket" else 1.8, 1.2)
	if kind == "blackhole":
		if hit.hit or p.t > 1.2:
			p.stuck = true
			p.pos = hit.point if hit.hit else p.pos
			p.mi.position = p.pos
			p.sound = Sfx.loop_player("blackhole", p.mi, 2.0)
			return false
	if hit.hit or ent:
		var hp: Vector3 = hit.point if hit.hit else p.pos
		match kind:
			"grenade":
				var n: Vector3 = Vector3(hit.normal) if hit.hit else Vector3.UP
				if n == Vector3.ZERO:
					n = Vector3.UP
				p.vel = v.bounce(n) * 0.45
				p.pos = hp + n * 0.15
				if p.vel.length() > 3.0:
					Sfx.play("land", p.pos, -10.0, 2.0)
				p.mi.position = p.pos
				return _fuse(p, 2.0)
			"c4":
				p.stuck = true
				p.pos = hp
				p.mi.position = hp
				charges.append(p)
				Sfx.play("beep", hp, -4.0)
				return false
			"nuke":
				nuke(hp, p.r)
				return true
			"cluster":
				_burst(hp + Vector3(0, 0.5, 0), p.r)
				return true
			"acid":
				p.stuck = true
				p.pos = hp
				p.mi.position = hp
				Sfx.play("glass", hp, -8.0, 0.5)
				return false
			_:
				var big := kind == "meteor"
				game.explode(hp, p.r, {"fx": "boom" if p.r > 1.5 else "pop", "big": big})
				if kind != "pellet" and kind != "bolt":
					game.shake(clampf(p.r * 0.15, 0.1, 0.8))
				return true
	p.pos += step
	p.mi.position = p.pos
	if v.length_squared() > 1.0:
		p.mi.look_at(p.pos + v, Vector3.UP if absf(v.normalized().y) < 0.99 else Vector3.RIGHT)
	if kind == "grenade":
		return _fuse(p, 2.0)
	if kind == "cluster" and p.t > 1.1:
		_burst(p.pos, p.r)
		return true
	return p.t > (12.0 if kind != "blackhole" else 30.0) or p.pos.y < -20.0

func _fuse(p: Dictionary, t: float) -> bool:
	if p.t >= t:
		game.explode(p.pos, p.r, {"fx": "boom"})
		game.shake(0.3)
		return true
	return false

func detonate_charges() -> void:
	var list := projectiles.filter(func(p): return p.kind == "c4" and p.stuck)
	var delay := 0.0
	for p in list:
		get_tree().create_timer(delay).timeout.connect(func():
			if is_instance_valid(p.mi):
				p.mi.queue_free()
			game.explode(p.pos, p.r, {"fx": "boom"})
			game.shake(0.35))
		delay += 0.12
		projectiles.erase(p)
	charges.clear()

func _blackhole_tick(p: Dictionary, dt: float) -> bool:
	var life := 6.0
	var f: float = clampf((p.t - 1.2) / life, 0.0, 1.0)
	var r: float = lerpf(1.0, p.r, minf(f * 1.6, 1.0))
	p.mi.scale = Vector3.ONE * (r * 0.8)
	p.mi.rotate_y(dt * 6.0)
	p["acc"] = p.get("acc", 0.0) + dt
	if p.acc >= 0.15:
		p.acc = 0.0
		game.explode(p.pos, r, {"fx": "suck", "sound": ""})
		game.pull_entities(p.pos, r * 4.0, 18.0)
	if f >= 1.0:
		game.explode(p.pos, p.r * 1.2, {"fx": "boom", "big": true})
		game.shake(0.8)
		return true
	return false

func nuke(p: Vector3, r: float) -> void:
	Sfx.play("nuke", null, 4.0)
	game.flash_screen(1.0)
	game.explode(p, r, {"fx": "boom", "big": true, "sound": ""})
	game.shake(1.6)
	for k in 3:
		get_tree().create_timer(0.25 * (k + 1)).timeout.connect(func():
			game.fx.ring(p + Vector3(0, k * 2.0, 0), r * (4.0 + k * 2.0), 1.5 + k * 0.4))
	# mushroom cloud
	for i in 60:
		var a := randf() * TAU
		var rr := randf() * r * 0.6
		game.fx.puff(p + Vector3(cos(a) * rr, randf() * 4.0, sin(a) * rr), Vector3(0, randf_range(10.0, 22.0), 0), 0, randf_range(3.0, 6.0), randf_range(1.5, 3.0))
		game.fx.puff(p + Vector3(cos(a) * rr, 30.0 + randf() * 10.0, sin(a) * rr), Vector3(cos(a) * 6.0, randf_range(2.0, 6.0), sin(a) * 6.0), 1, randf_range(5.0, 9.0), randf_range(5.0, 9.0))

func _airstrike(target: Vector3, dir: Vector3, r: float) -> void:
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	if flat.length_squared() < 0.01:
		flat = Vector3.FORWARD
	Sfx.play("rocket", null, 0.0, 0.6)
	game.banner("AIRSTRIKE INBOUND", "")
	for i in 7:
		var off := flat * (i - 3) * 9.0
		var start := target + off - flat * 60.0 + Vector3(0, 110, 0)
		get_tree().create_timer(0.8 + i * 0.18).timeout.connect(func():
			_spawn("bomb", start, flat * 34.0 + Vector3(0, -40, 0), r))

func _meteors(target: Vector3, r: float) -> void:
	game.banner("METEOR SHOWER", "")
	for i in 12:
		var off := Vector3(randf_range(-28, 28), 0, randf_range(-28, 28))
		var start := target + off + Vector3(randf_range(-80, 80), 220, randf_range(-80, 80))
		var end := target + off
		get_tree().create_timer(0.3 + i * 0.35).timeout.connect(func():
			_spawn("meteor", start, (end - start).normalized() * 85.0, r * randf_range(0.7, 1.2)))

# ---------------------------------------------------------------- beam

func _beam(held: bool, muzzle: Vector3, from: Vector3, dir: Vector3) -> void:
	if not held:
		if beam_on:
			beam_on = false
			beam.visible = false
			if beam_sound:
				beam_sound.queue_free()
				beam_sound = null
		return
	var d := def()
	var hit: Dictionary = game.world.raycast(from, dir, d.range)
	var end: Vector3 = hit.point if hit.hit else from + dir * d.range
	if not beam_on:
		beam_on = true
		beam.visible = true
		beam_sound = Sfx.loop_player("laser", self, -2.0)
	if beam_sound:
		beam_sound.global_position = muzzle
	var len := muzzle.distance_to(end)
	beam.global_position = (muzzle + end) * 0.5
	if len > 0.01:
		beam.look_at(end, Vector3.UP if absf((end - muzzle).normalized().y) < 0.99 else Vector3.RIGHT)
	beam.scale = Vector3(1.0 + randf() * 0.5, 1.0 + randf() * 0.5, len)
	if cooldown <= 0.0:
		cooldown = d.cooldown / rate_mult()
		if hit.hit:
			game.explode(hit.point, d.radius * radius_mult(), {"fx": "laser", "sound": ""})
		game.hit_entities(end, 1.5, 8.0)

func _tracer(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.05, 1.0)
	mi.mesh = bm
	mi.material_override = _glow_mat(Color(1.0, 0.85, 0.4), 4.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)
	var len := a.distance_to(b)
	mi.global_position = (a + b) * 0.5
	if len > 0.01:
		mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(1, 1, len)
	get_tree().create_timer(0.04).timeout.connect(mi.queue_free)

# ---------------------------------------------------------------- new weapons

func _rail(muzzle: Vector3, from: Vector3, dir: Vector3, rng: float, r: float) -> void:
	## Piercing slug: carves every solid stretch along the line.
	Sfx.play("blaster", muzzle, 4.0, 0.45)
	game.shake(0.3)
	var end := from + dir * rng
	var carves := 0
	var t := 1.0
	while t < rng and carves < 40:
		var p := from + dir * t
		if game.world.is_solid_at(p):
			game.explode(p, r, {"fx": "hit", "sound": ""})
			carves += 1
			t += r * 1.2
		else:
			t += 0.6
	game.hit_entities_line(from, end, 1.5, 18.0)
	var tr := _beam_flash(muzzle, end, Color(0.6, 1.0, 0.85), 0.25, 0.3)
	tr.scale.x = 2.0

func _burst(p: Vector3, r: float) -> void:
	game.explode(p, r * 0.8, {"fx": "pop"})
	for i in 10:
		var v := Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1)).normalized() * randf_range(9.0, 16.0)
		_spawn("bomblet", p + Vector3(0, 0.4, 0), v, r)

func _drill_tick(p: Dictionary, dt: float) -> bool:
	p.pos += p.vel * dt
	p.mi.position = p.pos
	p.mi.rotate_object_local(Vector3.FORWARD, dt * 20.0)
	p["acc"] = p.get("acc", 0.0) + dt
	if p.acc > 0.1:
		p.acc = 0.0
		if game.world.is_solid_at(p.pos):
			game.explode(p.pos, p.r, {"fx": "hit", "sound": "hammer" if randf() < 0.3 else ""})
			game.shake(0.08)
		game.hit_entities(p.pos, 2.0, 10.0)
	if p.t > 4.0:
		game.explode(p.pos, p.r * 2.2, {"fx": "boom"})
		game.shake(0.5)
		return true
	return false

func _ball_tick(p: Dictionary, dt: float) -> bool:
	var v: Vector3 = p.vel
	v.y -= 24.0 * dt
	var w: VoxelWorld = game.world
	var nxt: Vector3 = p.pos + v * dt
	var hit: Dictionary = w.raycast(p.pos, v, v.length() * dt + p.r * 0.5)
	if hit.hit:
		var hp: Vector3 = hit.point
		var n := Vector3(hit.normal)
		if n == Vector3.ZERO:
			n = Vector3.UP
		var spd := v.length()
		if spd > 6.0:
			game.explode(hp, p.r * clampf(spd / 30.0, 0.5, 1.2), {"fx": "hit", "sound": "hammer"})
			game.shake(clampf(spd / 60.0, 0.05, 0.4))
		# smash through walls, bounce off the ground
		if n.y > 0.5:
			v.y = absf(v.y) * 0.35
			v.x *= 0.97
			v.z *= 0.97
			nxt = Vector3(nxt.x, maxf(nxt.y, hp.y + p.r * 0.4), nxt.z)
		else:
			v *= 0.82
	game.hit_entities(nxt, p.r + 1.0, v.length() * 0.6)
	p.vel = v
	p.pos = nxt
	p.mi.position = nxt
	p.mi.rotate(Vector3.UP.cross(v.normalized()).normalized() if Vector2(v.x, v.z).length() > 0.5 else Vector3.RIGHT, v.length() * dt / maxf(p.r * 0.4, 0.5))
	return p.t > 9.0 or v.length() < 0.8 and p.t > 2.0 or p.pos.y < -10.0

func _tornado_tick(p: Dictionary, dt: float) -> bool:
	var w: VoxelWorld = game.world
	# wander slowly
	p.vel = p.vel.rotated(Vector3.UP, sin(p.t * 0.7) * dt * 0.6)
	p.pos += p.vel * dt
	p.pos.y = lerpf(p.pos.y, w.ground_y(p.pos.x, p.pos.z, p.pos.y + 10.0), clampf(dt * 3.0, 0.0, 1.0))
	p.mi.position = p.pos + Vector3(0, 9.0, 0)
	p.mi.rotate_y(dt * 9.0)
	p.mi.scale = Vector3(1.0 + sin(p.t * 5.0) * 0.15, 1.0, 1.0 + cos(p.t * 4.0) * 0.15)
	for i in 3:
		var a: float = p.t * 6.0 + i * TAU / 3.0
		var hgt := randf() * 20.0
		var rad := 1.0 + hgt * 0.25
		game.fx.puff(p.pos + Vector3(cos(a) * rad, hgt, sin(a) * rad), Vector3(-sin(a), 0.4, cos(a)) * 8.0, 2, randf_range(0.6, 1.6), 0.7)
	p["acc"] = p.get("acc", 0.0) + dt
	if p.acc > 0.18:
		p.acc = 0.0
		var hgt := randf_range(0.5, 22.0)
		var a := randf() * TAU
		var off := Vector3(cos(a), 0, sin(a)) * randf_range(0.0, 2.0 + hgt * 0.15)
		game.explode(p.pos + off + Vector3(0, hgt, 0), p.r, {"fx": "suck", "sound": ""})
		game.pull_entities(p.pos + Vector3(0, 3, 0), 14.0, 20.0)
	if p.t > 12.0:
		return true
	return false

func _storm(target: Vector3, r: float) -> void:
	game.banner("THUNDER STORM", "")
	game.env.flash_sky(1.5)
	for i in 12:
		var off := Vector3(randf_range(-22, 22), 0, randf_range(-22, 22)) if i > 0 else Vector3.ZERO
		get_tree().create_timer(0.15 + i * 0.28 + randf() * 0.1).timeout.connect(func():
			var top := target + off + Vector3(0, 160, 0)
			var hit: Dictionary = game.world.raycast(top, Vector3.DOWN, 260.0)
			var hp: Vector3 = hit.point if hit.hit else target + off
			_bolt(top, hp)
			game.explode(hp, r, {"fx": "boom"})
			Sfx.play("blaster", hp, 6.0, 0.3)
			game.flash_screen(0.25)
			game.shake(0.3))

func _bolt(a: Vector3, b: Vector3) -> void:
	## Jagged lightning made of glowing segments.
	var n := 8
	var prev := a
	for k in n:
		var t := float(k + 1) / n
		var p := a.lerp(b, t)
		if k < n - 1:
			p += Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		_beam_flash(prev, p, Color(0.75, 0.85, 1.0), 0.18, 0.5)
		prev = p

func _orbital(target: Vector3, r: float) -> void:
	game.banner("ORBITAL STRIKE", "Targeting...")
	Sfx.play("beep", null, 0.0, 0.8)
	var marker := _beam_flash(target + Vector3(0, 100, 0), target, Color(0.2, 0.7, 1.0), 1.5, 0.4)
	marker.scale.x = 0.5
	get_tree().create_timer(1.6).timeout.connect(func():
		Sfx.play("laser", null, 6.0, 0.5, 0.08, 2.6)
		Sfx.play("boom_big", target, 6.0, 0.7)
		game.flash_screen(0.6)
		var beam := _beam_flash(target + Vector3(0, 160, 0), target + Vector3(0, -6, 0), Color(0.35, 0.8, 1.0), 2.6, 6.0)
		beam.scale.x = r * 4.0
		beam.scale.y = r * 4.0
		for k in 14:
			get_tree().create_timer(k * 0.14).timeout.connect(func():
				var hgt := 60.0 - k * 4.8
				game.explode(target + Vector3(0, hgt, 0), r, {"fx": "boom" if k % 3 == 0 else "laser", "sound": "boom" if k % 4 == 0 else ""})
				game.shake(0.5)))

func _beam_flash(a: Vector3, b: Vector3, col: Color, dur: float, e: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.15, 0.15, 1.0)
	mi.mesh = bm
	mi.material_override = _glow_mat(col, maxf(e, 3.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(mi)
	var len := a.distance_to(b)
	mi.global_position = (a + b) * 0.5
	if len > 0.01:
		mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	mi.scale = Vector3(1, 1, len)
	get_tree().create_timer(dur).timeout.connect(mi.queue_free)
	return mi

# ---------------------------------------------------------------- update 2 weapons

var _flame_snd: AudioStreamPlayer3D
var _flame_acc := 0.0

func _flame(held: bool, muzzle: Vector3, from: Vector3, dir: Vector3) -> void:
	if not held:
		if _flame_snd:
			_flame_snd.queue_free()
			_flame_snd = null
		return
	if _flame_snd == null:
		_flame_snd = Sfx.loop_player("wind", self, 2.0)
		_flame_snd.pitch_scale = 0.7
	_flame_snd.global_position = muzzle
	for i in 3:
		var sp := (dir + Vector3(randf_range(-0.12, 0.12), randf_range(-0.08, 0.12), randf_range(-0.12, 0.12))).normalized()
		game.fx.puff(muzzle + sp * 0.5, sp * randf_range(12.0, 18.0), 0, randf_range(0.15, 0.35), randf_range(0.5, 0.9))
	_flame_acc += get_process_delta_time()
	if _flame_acc < 0.12:
		return
	_flame_acc = 0.0
	var d := def()
	var hit: Dictionary = game.world.raycast(from, dir, d.range)
	var end: Vector3 = hit.point if hit.hit else from + dir * d.range
	if hit.hit:
		game.fire.ignite_area(hit.point, 1.4, 8)
		game.explode(hit.point, d.radius * radius_mult(), {"fx": "laser", "sound": ""})
	game.hit_entities(end, 3.0, 4.0)
	game.crowd.scare(end, 14.0)

func _acid_tick(p: Dictionary, dt: float) -> bool:
	p["acc"] = p.get("acc", 0.0) + dt
	p["life"] = p.get("life", 0.0) + dt
	if randf() < 0.6:
		game.fx.puff(p.pos + Vector3(randf_range(-0.6, 0.6), 0.2, randf_range(-0.6, 0.6)), Vector3(0, 1.5, 0), 4, 0.35, 0.8)
	if p.acc > 0.22:
		p.acc = 0.0
		game.explode(p.pos + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), p.r, {"fx": "suck", "sound": ""})
		var below: float = game.world.ground_y(p.pos.x, p.pos.z, p.pos.y + 0.2)
		p.pos.y = maxf(below, p.pos.y - 0.5)
		p.mi.position = p.pos
		if randf() < 0.3:
			Sfx.play("glass", p.pos, -14.0, 0.4)
	return p.life > 6.0

func _shock(muzzle: Vector3, dir: Vector3, r: float) -> void:
	Sfx.play("boom", muzzle, 2.0, 1.4)
	game.shake(0.4)
	game.fx.ring(muzzle + dir * 2.0, 6.0, 0.35)
	for i in 6:
		var dist := 2.5 + i * 3.0
		var spread := 0.15 + i * 0.05
		for s in [-1, 0, 1]:
			var dd := dir.rotated(Vector3.UP, s * spread)
			var p := muzzle + dd * dist
			if game.world.is_solid_at(p) or i % 2 == 0:
				game.explode(p, r * (1.0 + i * 0.25) * radius_mult(), {"fx": "pop", "sound": ""})
		game.hit_entities(muzzle + dir * dist, 3.0 + i, 26.0)

# ---- gravity gun

var held_obj: Node3D
var thrown: Array = []     # [node, time]

func _gravity_input(grab: bool, drop: bool, from: Vector3, dir: Vector3) -> void:
	if drop and held_obj:
		_release(Vector3.ZERO)
		return
	if not grab or cooldown > 0.0:
		return
	cooldown = 0.3
	if held_obj:
		_release(dir * 55.0)
		Sfx.play("dash", from, 4.0, 0.7)
		game.shake(0.2)
		return
	# grab whatever is closest to the aim ray
	var best: Node3D = null
	var bd := 4.0
	for v in game.vehicles:
		if not is_instance_valid(v) or v.wrecked or v.is_driven_by_player():
			continue
		var to: Vector3 = v.global_position - from
		var t := to.dot(dir)
		if t < 0.0 or t > def().range:
			continue
		var miss: float = (from + dir * t).distance_to(v.global_position) - v.size_radius() * 0.5
		if miss < bd:
			bd = miss
			best = v
	if best == null:
		for i in 16:
			var car: Node = game.traffic.take_car_near(from + dir * (4.0 + i * 3.0), 3.5)
			if car:
				best = car
				break
	if best == null:
		Sfx.play("error", null, -6.0)
		return
	held_obj = best
	if held_obj is RigidBody3D:
		held_obj.freeze = false
		held_obj.sleeping = false
		held_obj.gravity_scale = 0.0
	Sfx.play("blackhole", held_obj.global_position, -4.0, 2.0)

func _release(vel: Vector3) -> void:
	var o := held_obj
	held_obj = null
	if not is_instance_valid(o):
		return
	if o is RigidBody3D:
		o.gravity_scale = 1.0
		o.linear_velocity = vel
		o.angular_velocity = Vector3(randf_range(-3, 3), randf_range(-3, 3), randf_range(-3, 3))
	if vel != Vector3.ZERO:
		thrown.append([o, 0.0, vel])

func _gravity_tick(dt: float) -> void:
	if held_obj:
		if not is_instance_valid(held_obj) or held_obj.wrecked:
			held_obj = null
		else:
			var cam: Camera3D = game.player.cam
			var target: Vector3 = cam.global_position - cam.global_basis.z * (7.0 + held_obj.size_radius())
			if held_obj is RigidBody3D:
				held_obj.linear_velocity = (target - held_obj.global_position) * 8.0
				held_obj.angular_velocity *= 0.9
			else:
				held_obj.global_position = held_obj.global_position.lerp(target, clampf(dt * 8.0, 0.0, 1.0))
			if randf() < 0.4:
				game.fx.puff(held_obj.global_position, Vector3.ZERO, 4, 0.4, 0.4)
	for i in range(thrown.size() - 1, -1, -1):
		var th: Array = thrown[i]
		var o: Node3D = th[0]
		th[1] += dt
		if not is_instance_valid(o) or th[1] > 5.0:
			thrown.remove_at(i)
			continue
		var v: Vector3 = o.linear_velocity if o is RigidBody3D else th[2]
		if not (o is RigidBody3D):
			th[2].y -= 22.0 * dt
			o.global_position += th[2] * dt
		var hit: Dictionary = game.world.raycast(o.global_position, v, v.length() * dt * 2.0 + o.size_radius() * 0.6)
		if hit.hit and v.length() > 8.0:
			game.explode(hit.point, def().radius * radius_mult(), {"fx": "boom"})
			o.blast(hit.point, 30.0)
			if o.has_method("wreck"):
				o.wreck()
			elif o.has_method("crash"):
				o.crash(hit.point, 40.0)
			thrown.remove_at(i)

# ---- laser eyes power

var eye_beam: MeshInstance3D
var _eye_snd: AudioStreamPlayer3D
var _eye_acc := 0.0

func eyes(on: bool, head: Vector3, from: Vector3, dir: Vector3) -> void:
	if on:
		_eye_frame = Engine.get_process_frames()
	if eye_beam == null:
		eye_beam = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.08, 1.0)
		eye_beam.mesh = bm
		eye_beam.material_override = _glow_mat(Color(1.0, 0.1, 0.1), 8.0)
		eye_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye_beam.top_level = true
		add_child(eye_beam)
	eye_beam.visible = on
	if not on:
		if _eye_snd:
			_eye_snd.queue_free()
			_eye_snd = null
		return
	if _eye_snd == null:
		_eye_snd = Sfx.loop_player("laser", self, 0.0)
		_eye_snd.pitch_scale = 1.4
	_eye_snd.global_position = head
	var hit: Dictionary = game.world.raycast(from, dir, 200.0)
	var end: Vector3 = hit.point if hit.hit else from + dir * 200.0
	var len := head.distance_to(end)
	eye_beam.global_position = (head + end) * 0.5
	if len > 0.01:
		eye_beam.look_at(end, Vector3.UP if absf((end - head).normalized().y) < 0.99 else Vector3.RIGHT)
	eye_beam.scale = Vector3(1.0 + randf() * 0.6, 1.0 + randf() * 0.6, len)
	_eye_acc += get_process_delta_time()
	if _eye_acc > 0.05:
		_eye_acc = 0.0
		if hit.hit:
			game.explode(hit.point, 1.0 * radius_mult(), {"fx": "laser", "sound": "", "ignite": true})
		game.hit_entities(end, 1.5, 8.0)
