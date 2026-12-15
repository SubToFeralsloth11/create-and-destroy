class_name Aircraft
extends Node3D
## Arcade aircraft: "plane" (prop), "jet" (airliner / bomber) and "heli".
## Planes fly towards where the camera looks; W/S throttle. Helicopters
## strafe with WASD, Space/Ctrl for altitude. Crashing is spectacular.

var game: Node
var kind := "plane"
var driver: Node = null
var wrecked := false
var health := 100.0
var model: Dictionary
var body: MeshInstance3D
var rotor: MeshInstance3D
var speed := 0.0
var vspeed := 0.0
var throttle := 0.0
var on_ground := true
var bank := 0.0
var fire_cd := 0.0
var vel := Vector3.ZERO
var _snd: AudioStreamPlayer3D
var _radius := 5.0
var _rotor_spin := 0.0
var _wreck_t := 0.0

func setup(g: Node, k: String, xform: Transform3D, col: Color) -> void:
	game = g
	kind = k
	model = VehicleModels.get_model(k)
	_radius = model.size.length() * 0.35
	body = ModelKit.mesh_instance(model.body)
	body.set_instance_shader_parameter("paint", Vector3(col.r, col.g, col.b))
	add_child(body)
	if model.has("rotor"):
		rotor = ModelKit.mesh_instance(model.rotor)
		rotor.position = model.rotor_pos
		add_child(rotor)
	global_transform = xform
	game.add_vehicle(self)

func size_radius() -> float:
	return _radius

func is_driven_by_player() -> bool:
	return driver != null

func cam_distance() -> float:
	return {"jet": 34.0, "heli": 15.0}.get(kind, 15.0)

func cam_height() -> float:
	return {"jet": 8.0, "heli": 4.0}.get(kind, 4.0)

func enter(p: Node) -> void:
	driver = p
	_snd = Sfx.loop_player("heli" if kind == "heli" else ("wind" if kind == "jet" else "prop"), self, 2.0)

func exit() -> void:
	driver = null
	if _snd:
		_snd.queue_free()
		_snd = null

func exit_point() -> Vector3:
	var p: Vector3 = global_position + global_basis.x * (model.size.x * 0.25 + 2.0)
	if not on_ground:
		p.y += 2.0
	return p + Vector3(0, 0.5, 0)

func _max_speed() -> float:
	return {"jet": 95.0, "heli": 34.0}.get(kind, 60.0)

func _stall() -> float:
	return {"jet": 42.0}.get(kind, 24.0)

func _process(dt: float) -> void:
	if wrecked:
		_wreck_t += dt
		if _wreck_t > 25.0:
			game.remove_vehicle(self)
			queue_free()
		return
	_rotor_spin += dt * (throttle * 40.0 + (8.0 if driver else 0.0))
	if rotor:
		rotor.rotation = model.rotor_axis * _rotor_spin
	if driver == null:
		if not on_ground:
			# unmanned: glide down and crash
			vspeed -= 9.8 * dt
			_move(global_basis.z * speed * 0.98 + Vector3(0, vspeed, 0), dt)
		return
	fire_cd = maxf(fire_cd - dt, 0.0)
	if kind == "heli":
		_heli(dt)
	else:
		_plane(dt)
	if _snd:
		_snd.pitch_scale = 0.6 + throttle * 0.9
	# weapons
	if Input.is_action_pressed("fire") and fire_cd <= 0.0:
		var ars: Arsenal = game.player.arsenal
		var aim: Vector3 = -game.player.cam.global_basis.z
		match kind:
			"heli":
				fire_cd = 0.35
				var side := global_basis.x * (1.2 if randf() < 0.5 else -1.2)
				ars._spawn("rocket", global_position + side + Vector3(0, 0.8, 0) + aim * 3.0, aim * 70.0 + vel, 3.0 * ars.radius_mult())
				Sfx.play("rocket", global_position)
			"jet":
				fire_cd = 0.25
				ars._spawn("bomb", global_position - Vector3(0, 2.0, 0), vel * 0.9, 4.8 * ars.radius_mult())
				Sfx.play("throw", global_position, 0.0, 0.5)
			_:
				fire_cd = 0.08
				var hit: Dictionary = game.world.raycast(global_position + global_basis.z * 5.0, global_basis.z, 220.0)
				if hit.hit:
					game.explode(hit.point, 0.8 * ars.radius_mult(), {"fx": "hit", "sound": ""})
				Sfx.play("minigun", global_position, -4.0)

func _plane(dt: float) -> void:
	var thr := Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	throttle = clampf(throttle + thr * dt * 0.6, 0.0, 1.0)
	var target_speed := throttle * _max_speed()
	speed = move_toward(speed, target_speed, dt * (12.0 if target_speed > speed else 8.0))
	var aim: Vector3 = -game.player.cam.global_basis.z
	var fwd := global_basis.z
	var stall := _stall()
	if on_ground:
		# taxi: turn on the ground, lift off past stall speed when pulling up
		var flat := Vector3(aim.x, 0, aim.z).normalized()
		var steer := Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		var yaw := atan2(fwd.x, fwd.z) + steer * dt * 1.2
		if speed < 8.0:
			yaw = lerp_angle(yaw, atan2(flat.x, flat.z), dt * 1.5)
		var pitch := 0.0
		if speed > stall and aim.y > 0.05:
			on_ground = false
			pitch = -0.25
		global_basis = Basis.from_euler(Vector3(pitch, yaw, 0))
		vspeed = 0.0
		_move(global_basis.z * speed, dt)
		return
	# flying: rotate towards the aim direction with a turn-rate limit
	var turn := 1.3 if kind == "plane" else 0.75
	var q_from := global_basis.get_rotation_quaternion()
	var roll_in := (Input.get_action_strength("move_left") - Input.get_action_strength("move_right"))
	var tb := Basis.looking_at(-aim, Vector3.UP)
	var q_to := tb.get_rotation_quaternion()
	var ang := q_from.angle_to(q_to)
	var w := clampf(turn * dt / maxf(ang, 0.001), 0.0, 1.0)
	var nb := Basis(q_from.slerp(q_to, w))
	# bank into the turn
	var yaw_rate := fwd.cross(nb.z).y / maxf(dt, 0.001)
	bank = lerpf(bank, clampf(-yaw_rate * 0.9 + roll_in * 0.6, -1.1, 1.1), dt * 3.0)
	global_basis = nb
	body.rotation.z = bank
	var lift := clampf((speed - stall * 0.7) / (stall * 0.6), 0.0, 1.0)
	vspeed = lerpf(vspeed - 9.8 * dt, 0.0, lift * dt * 4.0)
	var v := global_basis.z * speed + Vector3(0, vspeed * (1.0 - lift), 0)
	_move(v, dt)

func _heli(dt: float) -> void:
	var yaw: float = game.player.yaw + PI
	var inp := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var up := Input.get_action_strength("jump") - Input.get_action_strength("crouch")
	throttle = move_toward(throttle, 1.0, dt * 0.6)
	var hb := Basis(Vector3.UP, yaw)
	var want := (hb.z * inp.y + -hb.x * inp.x) * _max_speed() + Vector3(0, up * 12.0, 0)
	if throttle < 0.5:
		want = Vector3(0, -2.0, 0)
	vel = vel.lerp(want, clampf(dt * 1.6, 0.0, 1.0))
	var tilt_f := clampf(vel.dot(hb.z) / _max_speed(), -1.0, 1.0) * 0.35
	var tilt_s := clampf(vel.dot(-hb.x) / _max_speed(), -1.0, 1.0) * 0.35
	global_basis = Basis.from_euler(Vector3(tilt_f, yaw, -tilt_s))
	speed = vel.length()
	on_ground = false
	_move(vel, dt)

func _move(v: Vector3, dt: float) -> void:
	var p := global_position
	var step := v * dt
	var len := step.length()
	if len < 0.0001:
		return
	var w: VoxelWorld = game.world
	var probe := p + Vector3(0, 0.6, 0)
	var hit: Dictionary = w.raycast(probe, step, len + model.size.z * 0.35)
	if hit.hit:
		var impact := v.length()
		if impact > 14.0 or (not on_ground and impact > 7.0):
			crash(hit.point, impact)
			return
		if on_ground:
			speed *= 0.5
			return
	var np := p + step
	# ground contact
	var gy := w.ground_y(np.x, np.z, np.y + 1.5)
	if np.y < gy:
		if kind == "heli" or (on_ground or (v.y > -6.0 and v.length() < _max_speed() * 0.8 and global_basis.z.y > -0.2)):
			np.y = gy
			if kind != "heli":
				on_ground = true
			vel.y = maxf(vel.y, 0.0)
		else:
			crash(np, v.length())
			return
	if w.in_water(np) and kind != "heli":
		crash(np, v.length())
		return
	global_position = np

func crash(p: Vector3, impact: float) -> void:
	if wrecked:
		return
	wrecked = true
	var r: float = {"jet": 7.5, "heli": 4.0}.get(kind, 4.5) * (0.7 + clampf(impact / 60.0, 0.0, 0.8))
	if driver:
		var d := driver
		d.exit_vehicle()
		d.global_position = p + Vector3(0, r + 4.0, 0)
		d.velocity = Vector3(0, 16, 0)
	if _snd:
		_snd.queue_free()
		_snd = null
	game.chaos.event("plane", p)
	game.explode(p, r, {"fx": "boom", "big": kind == "jet"})
	game.shake(1.0)
	for i in 3:
		get_tree().create_timer(0.15 * (i + 1)).timeout.connect(func():
			game.explode(p + Vector3(randf_range(-4, 4), randf_range(0, 3), randf_range(-4, 4)), r * 0.6, {"fx": "boom"}))
	body.set_instance_shader_parameter("paint", Vector3(0.04, 0.035, 0.03))
	visible = false

func blast(from: Vector3, force: float) -> void:
	if wrecked:
		return
	health -= absf(force) * 3.0
	if health <= 0.0:
		crash(global_position, 30.0)
