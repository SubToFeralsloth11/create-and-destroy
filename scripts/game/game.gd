class_name Game
extends Node3D
## One play session in one city. Wires the world, player, systems and UI,
## and owns the shared destruction entry points (explode, collapse...).

signal loaded

static var inst: Game

var city: CityBuilder
var world: VoxelWorld
var env: GameEnv
var fx: Effects
var chaos: Chaos
var player: Player
var crowd: Crowd
var traffic: Traffic
var creator: Creator
var hud: Hud
var vehicles: Array[Node] = []
var paused := false
var is_loaded := false
var _proxies: Array = []
var _flash := 0.0

func setup(c: CityBuilder) -> void:
	inst = self
	city = c
	world = VoxelWorld.new()
	add_child(world)
	world.setup(city)
	world.building_cleared.connect(_on_building_cleared)
	env = GameEnv.new()
	add_child(env)
	env.setup(world, {"view": Save.settings.view, "shadows": Save.settings.shadows, "ssao": Save.settings.ssao})
	env.cycle = Save.settings.day_cycle
	fx = Effects.new()
	add_child(fx)
	fx.setup(world)
	chaos = Chaos.new()
	chaos.game = self
	add_child(chaos)
	world.focus = city.player_spawn * Vox.VS + Vector3(0, 2, 0)

func start_play() -> void:
	## Called by the loader once the area around the spawn is meshed.
	player = Player.new()
	add_child(player)
	player.setup(self, city.player_spawn * Vox.VS + Vector3(0, 0.5, 0))
	world.ensure_collision_now(player.position, 40.0)
	crowd = Crowd.new()
	add_child(crowd)
	crowd.setup(self)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(self)
	creator = Creator.new()
	add_child(creator)
	creator.setup(self)
	VehicleSpawner.spawn_city_vehicles(self)
	hud = Hud.new()
	add_child(hud)
	hud.setup(self)
	is_loaded = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.music("game")
	loaded.emit()

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("game", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	if player:
		var f: Vector3 = player.vehicle.global_position if player.vehicle else player.global_position
		world.focus = f
	if _flash > 0.0:
		_flash = maxf(_flash - dt * 1.5, 0.0)
		world.flash(_flash * 2.0)
	for i in range(_proxies.size() - 1, -1, -1):
		if _step_proxy(_proxies[i], dt):
			_proxies.remove_at(i)

func safe_spawn() -> Vector3:
	return city.player_spawn * Vox.VS + Vector3(0, 1.0, 0)

# ---------------------------------------------------------------- destruction API

func explode(pos: Vector3, radius: float, opts := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var st := _explode(pos, radius, opts)
	if world.debug_spikes and Time.get_ticks_usec() - t0 > 15000:
		print("EXPLODE SPIKE %d us r=%.1f removed=%d" % [Time.get_ticks_usec() - t0, radius, st.removed])
	return st

func _explode(pos: Vector3, radius: float, opts: Dictionary) -> Dictionary:
	var kind: String = opts.get("fx", "boom")
	var big: bool = opts.get("big", false)
	var samples := 70 if kind == "boom" else 16
	var st := world.carve_sphere(pos, radius, samples)
	match kind:
		"boom":
			fx.explosion(pos, radius, big)
		"pop":
			fx.explosion(pos, radius * 0.8, false)
		"hit":
			fx.puff(pos, Vector3(0, 1, 0), 2, 0.6, 0.8)
		"laser":
			fx.puff(pos, Vector3(0, 2, 0), 0, 0.3, 0.2)
		"suck":
			pass
	var force := 6.0 + radius * 2.5
	if kind == "suck":
		fx.debris(st.samples.slice(0, 10), pos + Vector3(0, -radius * 2.0, 0), -8.0)
	else:
		fx.debris(st.samples, pos, force)
	var snd: String = opts.get("sound", "boom_big" if big else ("boom" if radius >= 2.0 else "pop"))
	if snd != "":
		Sfx.play(snd, pos, 2.0 if big else 0.0)
	if st.glass > 30:
		Sfx.play("glass", pos, -2.0)
	if kind != "laser" and kind != "suck":
		hit_entities(pos, radius * 2.2, force * 1.3)
		if player and kind == "boom":
			var d := player.global_position.distance_to(pos)
			player.shake(clampf(radius * 0.25 / maxf(d * 0.08, 1.0), 0.0, 1.0))
	chaos.on_destroy(st, pos)
	return st

func hit_entities(pos: Vector3, radius: float, force: float) -> void:
	if crowd:
		crowd.blast(pos, radius * 1.6, force)
	if traffic:
		traffic.blast(pos, radius, force)
	for v in vehicles.duplicate():
		if is_instance_valid(v) and v.global_position.distance_to(pos) < radius + v.size_radius():
			v.blast(pos, force)

func hit_entities_line(a: Vector3, b: Vector3, radius: float, force: float) -> void:
	var n := int(a.distance_to(b) / 8.0) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if crowd:
			crowd.blast(p, radius * 2.0, force)
		for v in vehicles.duplicate():
			if is_instance_valid(v) and v.global_position.distance_to(p) < radius + v.size_radius():
				v.blast(p, force)

func pull_entities(pos: Vector3, radius: float, force: float) -> void:
	if crowd:
		crowd.blast(pos, radius, -force)
	for v in vehicles.duplicate():
		if is_instance_valid(v) and v.global_position.distance_to(pos) < radius:
			v.blast(pos, -force * 0.3)

func entity_at(pos: Vector3, r: float) -> bool:
	for v in vehicles.duplicate():
		if is_instance_valid(v) and not v.is_driven_by_player() and v.global_position.distance_to(pos) < r + v.size_radius() * 0.6:
			return true
	return false

func nearest_vehicle(pos: Vector3, r: float) -> Node:
	var best: Node = null
	var bd := r
	for v in vehicles.duplicate():
		if is_instance_valid(v) and not v.wrecked and v.get("enterable") != false:
			var d: float = v.global_position.distance_to(pos) - v.size_radius() * 0.5
			if d < bd:
				bd = d
				best = v
	if best == null and traffic:
		best = traffic.take_car_near(pos, r)
	return best

func add_vehicle(v: Node) -> void:
	vehicles.append(v)

func remove_vehicle(v: Node) -> void:
	vehicles.erase(v)

func shake(a: float) -> void:
	if player:
		player.shake(a)

func banner(title: String, sub: String) -> void:
	if hud:
		hud.banner(title, sub)

func flash_screen(a: float) -> void:
	_flash = a
	if hud:
		hud.flash(a)

# ---------------------------------------------------------------- collapse

func collapse_building(id: int) -> void:
	var b: Dictionary = city.buildings[id - 1]
	var mn: Vector3i = b.min
	var mx: Vector3i = b.max
	var arr := FarLod.build_prims(city, b.p0, b.p1, mn)
	var size := Vector3(mx - mn) * Vox.VS
	var base := Vector3(mn) * Vox.VS
	if not arr.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = arr[0]
		a[Mesh.ARRAY_NORMAL] = arr[1]
		a[Mesh.ARRAY_COLOR] = arr[2]
		a[Mesh.ARRAY_INDEX] = arr[3]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var pivot := Node3D.new()
		pivot.position = base + Vector3(size.x * 0.5, 0, size.z * 0.5)
		add_child(pivot)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = world.material
		mi.position = -Vector3(size.x * 0.5, 0, size.z * 0.5)
		pivot.add_child(mi)
		var tilt := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		_proxies.append({"node": pivot, "t": 0.0, "size": size, "tilt": tilt, "dur": clampf(2.0 + size.y * 0.03, 2.5, 6.0)})
	world.clear_building(id)
	Sfx.play("crumble", base + size * 0.5, 6.0)
	Sfx.play("boom_big", base + Vector3(size.x * 0.5, 0, size.z * 0.5), 0.0, 0.6)
	fx.dust(base + Vector3(size.x * 0.5, 0, size.z * 0.5), Vector3(size.x * 1.3, 4.0, size.z * 1.3), clampi(int(size.x * size.z * 0.05), 20, 160))
	shake(0.7)

func _step_proxy(p: Dictionary, dt: float) -> bool:
	p.t += dt
	var f: float = p.t / p.dur
	var n: Node3D = p.node
	var size: Vector3 = p.size
	n.position.y -= dt * (size.y * 0.35) * (0.3 + f * 1.6)
	var ax: Vector3 = p.tilt.cross(Vector3.UP)
	n.rotation = ax * f * 0.25
	if randf() < 0.5:
		fx.dust(n.position, Vector3(size.x * 1.1, 1.0, size.z * 1.1), 2)
	if randf() < 0.25:
		var e := Vector3(randf_range(-0.5, 0.5) * size.x, randf() * 3.0, randf_range(-0.5, 0.5) * size.z)
		fx.chunk_burst(n.position + e + Vector3(0, 1, 0), Color(0.6, 0.58, 0.55), 6, 6.0, 0.5)
	if f >= 1.0:
		n.queue_free()
		return true
	return false

func _on_building_cleared(id: int) -> void:
	## Rubble mounds in the footprint, coloured like the building.
	var b: Dictionary = city.buildings[id - 1]
	var mn: Vector3i = b.min
	var mx: Vector3i = b.max
	var cols: Array[int] = []
	for i in range(b.p0, mini(b.p1, b.p0 + 12)):
		var o := i * CityBuilder.STRIDE
		if (city.prims[o + 8] >> 4) != Vox.F_AIR:
			cols.append(city.prims[o + 6])
	if cols.is_empty():
		cols = [Pal.CONC]
	var w := mx.x - mn.x
	var d := mx.z - mn.z
	var h := clampi((mx.y - mn.y) / 8, 4, 24)
	var n := clampi(w * d / 3000, 2, 6)
	for k in n:
		var rw := randi_range(maxi(w / 4, 6), maxi(w / 2, 8))
		var rd := randi_range(maxi(d / 4, 6), maxi(d / 2, 8))
		var x := mn.x + randi_range(0, maxi(w - rw, 0))
		var z := mn.z + randi_range(0, maxi(d - rd, 0))
		var c1: int = cols[randi() % cols.size()]
		var c2: int = cols[randi() % cols.size()]
		world.stamp_async(Vox.SH_ELL, Vox.F_NOISE, x, mn.y - h / 2, z, rw, h, rd, c1, c2 if c2 != c1 else Pal.CONC_D, 90)
