class_name Car
extends VehicleBody3D
## Drivable wheeled vehicle (cars, vans, buses, trucks, monster truck, tank).
## Rams through walls, gets flung by blasts and explodes when wrecked.

var game: Node
var kind := "sedan"
var driver: Node = null
var wrecked := false
var health := 100.0
var paint := Color.RED
var model: Dictionary
var body_mi: MeshInstance3D
var turret: MeshInstance3D
var fire_cd := 0.0
var wreck_t := 0.0
var _snd: AudioStreamPlayer3D
var _radius := 2.5
var _wheels: Array[VehicleWheel3D] = []
var _max_force := 2200.0
var _ram_cd := 0.0

func setup(g: Node, k: String, xform: Transform3D, col: Color) -> void:
	game = g
	kind = k
	paint = col
	model = VehicleModels.get_model(k)
	var size: Vector3 = model.size
	_radius = size.length() * 0.5
	collision_layer = 4
	collision_mask = 1 | 4   # the player can't shove cars around
	mass = {"bus": 4500.0, "truck": 5000.0, "monster": 3500.0, "tank": 9000.0, "sports": 1100.0, "hatchback": 1000.0}.get(k, 1300.0)
	_max_force = {"bus": 7000.0, "truck": 8000.0, "monster": 9000.0, "tank": 16000.0, "sports": 4200.0}.get(k, 2400.0)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, size.y * 0.25, 0)
	can_sleep = true
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var clear: float = model.get("wheel_r", 0.5) * 0.9
	bs.size = Vector3(size.x * 0.95, size.y - clear, size.z * 0.95)
	cs.shape = bs
	cs.position = Vector3(0, clear + bs.size.y * 0.5, 0)
	add_child(cs)
	body_mi = ModelKit.mesh_instance(model.body)
	body_mi.set_instance_shader_parameter("paint", Vector3(col.r, col.g, col.b))
	body_mi.visibility_range_end = 260.0
	add_child(body_mi)
	if model.has("turret"):
		turret = ModelKit.mesh_instance(model.turret)
		turret.position.y = model.turret_y
		add_child(turret)
	var wr: float = model.get("wheel_r", 0.5)
	var i := 0
	for wp: Vector3 in model.wheels:
		var w := VehicleWheel3D.new()
		w.position = Vector3(wp.x, wp.y + 0.15, wp.z)
		w.wheel_radius = wr
		w.wheel_rest_length = 0.35 if k != "monster" else 0.7
		w.suspension_travel = 0.3 if k != "monster" else 0.6
		w.suspension_stiffness = 40.0
		w.damping_compression = 2.0
		w.damping_relaxation = 3.0
		w.wheel_friction_slip = {"sports": 3.2, "tank": 6.0, "monster": 4.0}.get(k, 2.6)
		w.wheel_roll_influence = 0.15
		w.use_as_steering = i < 2
		w.use_as_traction = k in ["monster", "tank"] or i >= 2
		if model.wheel != null and k != "tank":
			var wm := ModelKit.mesh_instance(model.wheel)
			wm.visibility_range_end = 120.0
			w.add_child(wm)
		add_child(w)
		_wheels.append(w)
		i += 1
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = xform
	game.add_vehicle(self)
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = true

func size_radius() -> float:
	return _radius

func is_driven_by_player() -> bool:
	return driver != null

func cam_distance() -> float:
	return {"bus": 13.0, "truck": 14.0, "monster": 10.0, "tank": 11.0}.get(kind, 7.5)

func cam_height() -> float:
	return {"bus": 4.0, "truck": 4.5, "monster": 4.0, "tank": 3.5}.get(kind, 2.2)

func enter(p: Node) -> void:
	driver = p
	freeze = false
	sleeping = false
	_snd = Sfx.loop_player("engine", self, -4.0)

func exit() -> void:
	driver = null
	engine_force = 0.0
	brake = 30.0
	if _snd:
		_snd.queue_free()
		_snd = null

func exit_point() -> Vector3:
	var side: Vector3 = global_basis.x * (model.size.x * 0.5 + 1.0)
	return global_position + side + Vector3(0, 0.5, 0)

func _sync_interp() -> void:
	## Interpolate only moving cars; hundreds of parked ones would cost frame time.
	var want := Node.PHYSICS_INTERPOLATION_MODE_ON if not freeze and not sleeping else Node.PHYSICS_INTERPOLATION_MODE_OFF
	if physics_interpolation_mode != want:
		physics_interpolation_mode = want
		reset_physics_interpolation()

func _physics_process(dt: float) -> void:
	_sync_interp()
	if not Prof.on:
		_p__physics_process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__physics_process(dt)
	Prof.add("cars_phys", Time.get_ticks_usec() - _t)

func _p__physics_process(dt: float) -> void:
	if wrecked:
		wreck_t += dt
		if wreck_t > 30.0 and (game.player == null or game.player.global_position.distance_to(global_position) > 60.0):
			game.remove_vehicle(self)
			queue_free()
		return
	var near: bool = game.player != null and game.world.focus.distance_to(global_position) < 42.0
	if driver == null:
		# parked: frozen unless close enough to have ground collision
		if freeze != (not near):
			freeze = not near
		if not freeze:
			_unbury()
		engine_force = 0.0
		brake = 8.0
		return
	freeze = false
	_unbury()
	fire_cd = maxf(fire_cd - dt, 0.0)
	_ram_cd = maxf(_ram_cd - dt, 0.0)
	var fwd := global_basis.z
	var spd := linear_velocity.dot(fwd)
	var thr := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	var st := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	var top: float = {"sports": 52.0, "bus": 22.0, "truck": 24.0, "tank": 16.0, "monster": 30.0}.get(kind, 34.0)
	if thr > 0.0 and spd < top:
		engine_force = thr * _max_force
		brake = 0.0
	elif thr < 0.0:
		if spd > 1.0:
			engine_force = 0.0
			brake = 25.0
		else:
			engine_force = thr * _max_force * 0.6
			brake = 0.0
	else:
		engine_force = 0.0
		brake = 2.0
	if Input.is_action_pressed("jump"):
		brake = 40.0
	var steer_max := lerpf(0.6, 0.18, clampf(absf(spd) / 40.0, 0.0, 1.0))
	steering = move_toward(steering, st * steer_max, dt * 2.5)
	if _snd:
		_snd.pitch_scale = 0.6 + absf(spd) / top * 1.6
	if Input.is_action_just_pressed("horn"):
		Sfx.play("horn", global_position)
	# flip back over
	if global_basis.y.y < 0.3 and linear_velocity.length() < 3.0 and Input.is_action_just_pressed("reload"):
		global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), global_position + Vector3(0, 1.5, 0))
		reset_physics_interpolation()
	# ramming: punch through voxels at speed
	var v := linear_velocity
	if v.length() > 9.0 and _ram_cd <= 0.0:
		var front := global_position + Vector3(0, model.size.y * 0.45, 0)
		var hit: Dictionary = game.world.raycast(front, v, model.size.z * 0.5 + v.length() * dt * 2.0 + 0.4)
		if hit.hit:
			var r: float = clampf(0.9 + v.length() * 0.05, 1.0, 3.5) * (1.8 if kind in ["monster", "tank", "bus", "truck"] else 1.0)
			game.explode(hit.point, r, {"fx": "hit", "sound": "hammer"})
			linear_velocity = v * (0.9 if kind in ["tank", "monster", "truck", "bus"] else 0.75)
			game.shake(0.2)
			_ram_cd = 0.06
	if v.length() > 6.0:
		for o in game.vehicles:
			if o != self and is_instance_valid(o) and not o.wrecked and o.global_position.distance_to(global_position) < _radius + o.size_radius() * 0.8:
				o.blast(global_position, v.length() * (1.5 if kind in ["monster", "tank"] else 0.6))
		game.crowd.blast(global_position + v.normalized() * 1.5, _radius + 0.5, v.length() * 0.6)
	# tank cannon
	if turret:
		var cam_yaw: float = game.player.yaw
		turret.global_rotation.y = lerp_angle(turret.global_rotation.y, cam_yaw + PI, dt * 3.0)
		if Input.is_action_pressed("fire") and fire_cd <= 0.0:
			fire_cd = 1.1
			var dir := Basis(Vector3.UP, cam_yaw) * Vector3(0, 0, -1)
			dir.y = (-game.player.cam.global_basis.z).y
			var muzzle := turret.global_position + Vector3(0, 0.4, 0) + dir.normalized() * 4.5
			game.player.arsenal._spawn("rocket", muzzle, dir.normalized() * 70.0, 3.6 * game.player.arsenal.radius_mult())
			Sfx.play("boom", muzzle, 0.0, 1.4)
			game.fx.explosion(muzzle, 0.6)
			apply_central_impulse(-dir * mass * 2.0)
			game.shake(0.3)
	if global_position.y < -20.0 or game.world.in_water(global_position + Vector3(0, 1.0, 0)):
		wreck()

func _unbury() -> void:
	## Safety net: if the car sinks into voxels (collision not ready yet), lift it out.
	var fix: float = game.world.surface_fix(global_position, 0.35)
	if not is_nan(fix) and fix - global_position.y < 8.0:
		global_position.y = fix + 0.1
		if linear_velocity.y < 0.0:
			linear_velocity.y = 0.0

func blast(from: Vector3, force: float) -> void:
	if wrecked:
		return
	freeze = false
	sleeping = false
	var dir := (global_position - from + Vector3(0, 1.0, 0)).normalized()
	var k := clampf(force, -40.0, 40.0)
	apply_impulse(dir * mass * k * 0.35 + Vector3(0, mass * absf(k) * 0.25, 0), Vector3(randf_range(-0.5, 0.5), 0.5, randf_range(-0.5, 0.5)))
	health -= absf(force) * (1.0 if kind != "tank" else 0.25) * 4.0
	if health <= 0.0:
		wreck()

func wreck() -> void:
	if wrecked:
		return
	wrecked = true
	var p := global_position + Vector3(0, 1.0, 0)
	if driver:
		var d := driver
		d.exit_vehicle()
		d.velocity = Vector3(0, 14, 0)
	body_mi.set_instance_shader_parameter("paint", Vector3(0.04, 0.035, 0.03))
	engine_force = 0.0
	if _snd:
		_snd.queue_free()
		_snd = null
	game.chaos.event("car", p)
	game.explode(p, 2.8, {"fx": "boom"})
	apply_central_impulse(Vector3(randf_range(-2, 2), 9.0, randf_range(-2, 2)) * mass)
	apply_torque_impulse(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * mass * 3.0)
	for i in 8:
		game.fx.puff(p + Vector3(randf_range(-1, 1), randf(), randf_range(-1, 1)), Vector3(0, 2, 0), 1, 1.0, 4.0)
