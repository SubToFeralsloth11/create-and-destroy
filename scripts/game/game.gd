class_name Game
extends Node3D
## One play session in one city. Wires the world, player, systems and UI,
## and owns the shared destruction entry points (explode, support checks...).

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
var fire: Fire
var events: Events
var hud: Hud
var vehicles: Array[Node] = []
var paused := false
var is_loaded := false
var _flash := 0.0

func setup(c: CityBuilder) -> void:
	inst = self
	city = c
	world = VoxelWorld.new()
	add_child(world)
	world.setup(city)
	world.island_broken.connect(_on_island_broken)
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
	fire = Fire.new()
	add_child(fire)
	fire.setup(self)
	events = Events.new()
	add_child(events)
	events.setup(self)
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
	var st := world.carve_sphere(pos, radius, samples, kind in ["boom", "pop", "laser"])
	if fire and (kind == "boom" and radius >= 2.0 or opts.get("ignite", false)):
		fire.ignite_area(pos, radius * 1.4, int(8 + radius * 4))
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
	if events and kind != "suck":
		events.blimp_hit(pos, radius)
	if st.removed > 0:
		_check_support(pos, radius, st)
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
	if events and events.blimp_near(pos, r):
		return true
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

# ---------------------------------------------------------------- structural support

func _check_support(pos: Vector3, radius: float, st: Dictionary) -> void:
	## After a hole is made, ask the world which blocks around it lost support.
	var c := Vox.w2v(pos)
	var r := int(radius / Vox.VS) + 2
	var seeds := PackedInt32Array()
	for dy in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				if dx == 0 and dy == 0 and dz == 0:
					continue
				var d := Vector3(dx, dy, dz).normalized() * r
				seeds.append_array([c.x + int(d.x), c.y + int(d.y), c.z + int(d.z)])
	seeds.append_array([c.x, c.y + r + 1, c.z])
	var mn := c - Vector3i(r + 40, r + 40, r + 40)
	var mx := c + Vector3i(r + 41, r + 41, r + 41)
	for id in st.buildings:
		var b: Dictionary = city.buildings[id - 1]
		var bmn: Vector3i = b.min
		var bmx: Vector3i = b.max
		mn = Vector3i(mini(mn.x, bmn.x - 2), mini(mn.y, bmn.y), mini(mn.z, bmn.z - 2))
		mx = Vector3i(maxi(mx.x, bmx.x + 2), maxi(mx.y, bmx.y + 8), maxi(mx.z, bmx.z + 2))
	# reach up to the top of anything standing in the region (incl. player builds)
	mx.y = maxi(mx.y, world.column_top(mn, mx) + 2)
	# keep the region bounded (~40M voxels); wider areas count as attached at the edge
	var sy := mx.y - mn.y
	var half := int(sqrt(40000000.0 / maxf(sy, 1))) / 2
	mn = Vector3i(maxi(mn.x, c.x - half), mn.y, maxi(mn.z, c.z - half))
	mx = Vector3i(mini(mx.x, c.x + half), mx.y, mini(mx.z, c.z + half))
	world.request_support(mn, mx, seeds)

func _on_island_broken(isl: Dictionary) -> void:
	var n: int = isl.count
	if n < 3:
		return
	var f := FallingChunk.new()
	add_child(f)
	f.setup(self, isl)
	var ctr := (Vector3(isl.min) + Vector3(isl.max)) * 0.5 * Vox.VS
	if n > 2000:
		chaos.bump_combo(3)
		chaos.award(minf(n * 0.25, 80000.0), ctr, "STRUCTURE FAILURE", 1 if n < 60000 else 2)
	chaos.add_structural_damage(ctr, isl.min, isl.max, n)
