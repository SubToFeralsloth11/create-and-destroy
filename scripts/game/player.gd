class_name Player
extends CharacterBody3D
## The voxel hero: movement, powers, camera, weapons, entering vehicles.

const WALK := 6.5
const RUN := 11.0
const JUMP := 7.5
const GRAV := 24.0

var game: Node
var model: ModelKit.Person
var rig: Node3D
var pitch_node: Node3D
var arm: SpringArm3D
var cam: Camera3D
var arsenal: Arsenal
var gun: MeshInstance3D
var yaw := 0.0
var pitch := -0.15
var first_person := false
var vehicle: Node = null
var titan_t := 0.0
var titan_scale := 1.0
var jet_fuel := 1.0
var dash_cd := 0.0
var dash_t := 0.0
var slamming := false
var air_time := 0.0
var step_t := 0.0
var creating := false
var build_color := 0
var build_size := 2
var shake_amt := 0.0
var _look_t := 0.0
var gliding := false
var bt_t := 0.0       # bullet time left (real seconds)
var bt_cd := 0.0
var eyes_on := false   # seconds since the mouse last moved (vehicle camera auto-follow)
var _shape: CollisionShape3D
var _jet_snd: AudioStreamPlayer3D
var _prev_on_floor := true
var _rng := RandomNumberGenerator.new()

func setup(g: Node, pos: Vector3) -> void:
	game = g
	position = pos
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(50)
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.75
	_shape.shape = cap
	_shape.position.y = 0.875
	add_child(_shape)
	# The body moves on physics ticks and is drawn interpolated between them;
	# visuals and camera are top-level and placed from the interpolated transform.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	model = ModelKit.Person.new(Vector4(1, 9, 13, 19))
	model.top_level = true
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	gun = MeshInstance3D.new()
	model.arm_r.add_child(gun)
	gun.position = Vector3(0, -0.5, 0.12)
	rig = Node3D.new()
	rig.top_level = true
	rig.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(rig)
	pitch_node = Node3D.new()
	rig.add_child(pitch_node)
	arm = SpringArm3D.new()
	arm.spring_length = 4.2
	arm.collision_mask = 1
	arm.margin = 0.25
	var sph := SphereShape3D.new()
	sph.radius = 0.25
	arm.shape = sph
	arm.add_excluded_object(get_rid())
	pitch_node.add_child(arm)
	cam = Camera3D.new()
	cam.far = 3000.0
	cam.near = 0.08
	cam.fov = Save.settings.fov
	arm.add_child(cam)
	cam.current = true
	arsenal = Arsenal.new()
	arsenal.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(arsenal)
	arsenal.setup(g)
	equip(Save.equipped if Save.level(Save.equipped) > 0 else "hammer")
	first_person = Save.settings.first_person
	_jet_snd = null

func equip(id: String) -> void:
	if Save.level(id) <= 0:
		return
	arsenal.weapon_id = id
	Save.equipped = id
	var d := Catalog.weapon(id)
	var c := 0
	var len := 6
	var boxes: Array = []
	match id:
		"hammer":
			boxes = [[0, 0, -1, 1, 1, 7, Pal.WOOD], [-1, -1, 5, 3, 3, 3, Pal.GOLD if Save.perk("golden") > 0 else Pal.METAL_D]]
		"rocket":
			boxes = [[-1, -1, -2, 3, 3, 9, Pal.OLIVE], [0, -2, 1, 1, 1, 1, Pal.BLACK], [-1, -1, 7, 3, 3, 1, Pal.RED]]
		"minigun":
			boxes = [[-1, -1, 0, 3, 3, 4, Pal.METAL_D], [-1, -1, 4, 1, 1, 5, Pal.METAL], [1, 1, 4, 1, 1, 5, Pal.METAL], [1, -1, 4, 1, 1, 5, Pal.METAL], [-1, 1, 4, 1, 1, 5, Pal.METAL]]
		"laser":
			boxes = [[0, 0, 0, 1, 2, 6, Pal.WHITE], [0, 0, 6, 1, 1, 2, Pal.NEON_R], [0, -1, 1, 1, 1, 1, Pal.BLACK]]
		"blackhole":
			boxes = [[-1, -1, 0, 3, 3, 5, Pal.PURPLE], [-1, -1, 5, 3, 3, 1, Pal.NEON_P], [0, -2, 1, 1, 1, 1, Pal.BLACK]]
		"nuke", "meteor", "airstrike":
			boxes = [[-1, 0, 0, 3, 2, 3, Pal.CHARCOAL], [0, 2, 1, 1, 1, 1, Pal.NEON_R]]
		"grenade", "c4":
			boxes = [[0, 0, 0, 2, 2, 2, Pal.GREEN if id == "grenade" else Pal.PURPLE]]
		_:
			boxes = [[0, 0, 0, 1, 2, 5, Pal.CHARCOAL], [0, -1, 1, 1, 1, 1, Pal.BLACK], [0, 1, 4, 1, 1, 1, Pal.NEON_B if id == "blaster" else Pal.ORANGE]]
	gun.mesh = ModelKit.build(boxes, 0.1, Vector3(0, 0, 0))
	gun.material_override = ModelKit.material()

# ---------------------------------------------------------------- input

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = 0.0025 * Save.settings.sensitivity
		yaw -= e.relative.x * s
		pitch -= e.relative.y * s * (-1.0 if Save.settings.invert_y else 1.0)
		pitch = clampf(pitch, -1.45, 1.3)
		_look_t = 0.0

func _physics_process(dt: float) -> void:
	if not Prof.on:
		_p__physics_process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__physics_process(dt)
	Prof.add("player_phys", Time.get_ticks_usec() - _t)

func _p__physics_process(dt: float) -> void:
	if vehicle != null:
		return
	if position.y < -30.0:
		position = game.safe_spawn()
		reset_physics_interpolation()
		velocity = Vector3.ZERO
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_y := Basis(Vector3.UP, yaw)
	var wish := basis_y * Vector3(inp.x, 0, inp.y)
	var speed := (RUN if Input.is_action_pressed("sprint") else WALK) * (1.0 + 0.1 * Save.level("speed")) * titan_scale * (0.75 if titan_scale > 1.0 else 1.0)
	var on_floor := is_on_floor()
	var in_water: bool = game.world.in_water(position + Vector3(0, 0.6, 0))
	# horizontal
	var accel := 14.0 if on_floor else 4.0
	var hv := Vector3(velocity.x, 0, velocity.z)
	if dash_t > 0.0:
		dash_t -= dt
	else:
		hv = hv.lerp(wish * speed * time_comp(), clampf(accel * dt * time_comp(), 0.0, 1.0))
	velocity.x = hv.x
	velocity.z = hv.z
	# vertical
	if in_water:
		velocity.y = lerpf(velocity.y, (3.5 if Input.is_action_pressed("jump") else -1.0), dt * 3.0)
	elif not on_floor:
		velocity.y -= GRAV * dt * titan_scale * (0.6 if titan_scale > 1.0 else 1.0)
		air_time += dt
	else:
		air_time = 0.0
	if on_floor and Input.is_action_just_pressed("jump"):
		var j := JUMP * (1.9 if Save.level("superjump") > 0 else 1.0) * sqrt(titan_scale)
		velocity.y = j
		Sfx.play("jump", position, -6.0)
	# jetpack
	var jetting := false
	if Save.level("jetpack") > 0 and not on_floor and Input.is_action_pressed("jump") and air_time > 0.25 and jet_fuel > 0.0:
		velocity.y = minf(velocity.y + 40.0 * dt, 12.0)
		jet_fuel = maxf(jet_fuel - dt * 0.16, 0.0)
		jetting = true
		if randf() < 0.7:
			game.fx.puff(position + Vector3(0, 0.6, 0) - basis_y.z * -0.3, Vector3(0, -8, 0), 0, 0.25, 0.25)
	elif on_floor:
		jet_fuel = minf(jet_fuel + dt * 0.35, 1.0)
	_jet_sound(jetting)
	# wingsuit glide
	gliding = false
	if Save.level("wingsuit") > 0 and not on_floor and not jetting and Input.is_action_pressed("jump") and air_time > 0.35 and velocity.y < 0.0 and titan_scale <= 1.0:
		gliding = true
		var look := -(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, minf(pitch, 0.2))).z
		var flat := Vector3(look.x, 0, look.z).normalized()
		var spd := clampf(22.0 - look.y * 20.0, 12.0, 34.0)
		velocity.x = lerpf(velocity.x, flat.x * spd, dt * 2.0)
		velocity.z = lerpf(velocity.z, flat.z * spd, dt * 2.0)
		velocity.y = maxf(velocity.y, -2.5 + minf(look.y, 0.0) * 18.0)
	# dash
	dash_cd = maxf(dash_cd - dt, 0.0)
	if Input.is_action_just_pressed("power") and Save.level("dash") > 0 and dash_cd <= 0.0:
		var fwd := -(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch * 0.5)).z
		velocity = fwd * 34.0 + Vector3(0, 3, 0)
		dash_t = 0.35
		dash_cd = 1.2
		Sfx.play("dash", position)
		game.shake(0.15)
	if dash_t > 0.0:
		var hit: Dictionary = game.world.raycast(position + Vector3(0, 0.9, 0), velocity, 1.6)
		if hit.hit:
			game.explode(hit.point, 1.6, {"fx": "hit", "sound": "hammer"})
		game.hit_entities(position + Vector3(0, 0.9, 0), 1.8, 14.0)
	# slam
	if Input.is_action_just_pressed("slam") and Save.level("slam") > 0 and not on_floor and not slamming:
		slamming = true
		velocity = Vector3(velocity.x * 0.2, -48.0, velocity.z * 0.2)
		Sfx.play("dash", position, 0.0, 0.6)
	var fall_speed := -velocity.y
	move_and_slide()
	if is_on_floor() and not _prev_on_floor:
		if slamming:
			slamming = false
			game.explode(position, 3.6 * (1.0 + 0.12 * Save.level("radius")) * titan_scale, {"fx": "boom"})
			game.hit_entities(position, 9.0, 22.0)
			game.shake(0.6)
		elif fall_speed > 12.0:
			Sfx.play("land", position)
			if titan_scale > 1.0 or Save.level("superjump") > 0 and fall_speed > 25.0:
				game.explode(position, 1.5 * titan_scale, {"fx": "hit"})
				game.shake(0.25)
	_prev_on_floor = is_on_floor()
	# safety net: never end up buried in (or fallen through) the voxel ground
	var fix: float = game.world.surface_fix(position, 0.3)
	if not is_nan(fix) and fix - position.y < 8.0:
		position.y = fix + 0.02
		velocity.y = maxf(velocity.y, 0.0)
	# titan stomps
	if titan_t > 0.0:
		titan_t -= dt
		step_t -= dt * hv.length() / 6.0
		if step_t <= 0.0 and is_on_floor() and hv.length() > 1.0:
			step_t = 1.0
			var side := basis_y.x * (_rng.randf_range(-1.0, 1.0) * 2.0)
			game.explode(position + side + basis_y.z * -3.0 + Vector3(0, 1.5, 0), 3.2, {"fx": "boom", "sound": "boom"})
			game.hit_entities(position, 8.0, 20.0)
			game.shake(0.45)
		# shove through buildings in front of the titan's chest
		var chest := position + Vector3(0, 6.0, 0) + (basis_y * Vector3(0, 0, -3.0))
		if hv.length() > 2.0 and _rng.randf() < dt * 6.0:
			game.explode(chest, 4.0, {"fx": "hit", "sound": "hammer"})
		if titan_t <= 0.0:
			_set_titan(false)

func _jet_sound(on: bool) -> void:
	if on and _jet_snd == null:
		_jet_snd = Sfx.loop_player("wind", self, -2.0)
		_jet_snd.pitch_scale = 1.8
	elif not on and _jet_snd != null:
		_jet_snd.queue_free()
		_jet_snd = null

func _set_titan(on: bool) -> void:
	titan_scale = 6.0 if on else 1.0
	model.scale = Vector3.ONE * titan_scale
	var cap: CapsuleShape3D = _shape.shape
	cap.radius = 0.36 * titan_scale
	cap.height = 1.75 * titan_scale
	_shape.position.y = 0.875 * titan_scale
	if on:
		titan_t = 20.0
		game.banner("TITAN MODE", "Stomp everything!")
		Sfx.play("rebirth", null, -2.0, 0.6)
	else:
		position.y += 0.5

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("player", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	if game == null or game.paused:
		return
	if Input.is_action_just_pressed("camera"):
		first_person = not first_person
		Save.settings.first_person = first_person
	if vehicle != null:
		_vehicle_camera(dt)
		if Input.is_action_just_pressed("interact"):
			exit_vehicle()
		return
	# weapons
	for i in 12:
		if Input.is_action_just_pressed("slot%d" % (i + 1)):
			var owned := owned_weapons()
			if i < owned.size():
				equip(owned[i])
				Sfx.play("click")
	if Input.is_action_just_pressed("next_weapon") or Input.is_action_just_pressed("prev_weapon"):
		if not creating:
			var owned := owned_weapons()
			var k := owned.find(arsenal.weapon_id)
			k = (k + (1 if Input.is_action_just_pressed("next_weapon") else -1) + owned.size()) % owned.size()
			equip(owned[k])
	if Input.is_action_just_pressed("titan") and Save.level("titan") > 0 and titan_t <= 0.0:
		_set_titan(true)
	_bullet_time(dt)
	var eyes: bool = Input.is_action_pressed("laser_eyes") and Save.level("laser_eyes") > 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if eyes or eyes_on:
		eyes_on = eyes
		var head := get_global_transform_interpolated().origin + Vector3(0, 1.5 * titan_scale, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.2)
		arsenal.eyes(eyes, head, cam.global_position, -cam.global_basis.z)
	if Input.is_action_just_pressed("interact"):
		var v: Node = game.nearest_vehicle(global_position, 5.0)
		if v:
			enter_vehicle(v)
			return
	# camera
	var ip := get_global_transform_interpolated().origin
	model.position = ip
	rig.global_position = ip + Vector3(0, 1.55 * titan_scale, 0)
	rig.rotation = Vector3(0, yaw, 0)
	pitch_node.rotation = Vector3(pitch, 0, 0)
	if first_person and titan_scale <= 1.0:
		arm.spring_length = 0.0
		arm.position = Vector3.ZERO
		model.visible = false
	else:
		arm.spring_length = 4.2 * (titan_scale * 0.8 if titan_scale > 1.0 else 1.0)
		arm.position = Vector3(0.75 * minf(titan_scale, 2.0), 0.15, 0)
		model.visible = true
	_apply_shake(dt)
	model.rotation.y = lerp_angle(model.rotation.y, yaw + PI, clampf(dt * 14.0, 0.0, 1.0))
	var hv := Vector3(velocity.x, 0, velocity.z)
	var firing := Input.is_action_pressed("fire")
	model.animate(hv.length() / titan_scale, dt, not is_on_floor(), firing or Input.is_action_pressed("alt_fire"))
	# fire
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or (game.hud and game.hud.wheel.visible):
		return
	var aim_from := cam.global_position
	var aim_dir := -cam.global_basis.z
	if creating:
		game.creator.tool(aim_from, aim_dir)
		return
	var muzzle := global_position + Basis(Vector3.UP, yaw) * Vector3(0.45, 1.25, -0.6) * titan_scale
	if first_person:
		muzzle = aim_from + Basis(Vector3.UP, yaw) * Vector3(0.25, -0.25, -0.4)
	arsenal.trigger(firing, Input.is_action_just_pressed("fire"), Input.is_action_just_pressed("alt_fire"), muzzle, aim_from, aim_dir)

func owned_weapons() -> Array:
	var out := []
	for w in Catalog.WEAPONS:
		if Save.level(w.id) > 0:
			out.append(w.id)
	return out

func _apply_shake(dt: float) -> void:
	shake_amt = maxf(shake_amt - dt * 1.8, 0.0)
	var s := shake_amt * shake_amt
	cam.h_offset = _rng.randf_range(-1, 1) * s * 0.5
	cam.v_offset = _rng.randf_range(-1, 1) * s * 0.5

func shake(a: float) -> void:
	if has_meta("noshake"):
		return
	shake_amt = clampf(maxf(shake_amt, a), 0.0, 1.4)

# ---------------------------------------------------------------- vehicles

func enter_vehicle(v: Node) -> void:
	vehicle = v
	if v is PhysicsBody3D:
		add_collision_exception_with(v)
	v.enter(self)
	visible = false
	model.visible = false
	_shape.disabled = true
	velocity = Vector3.ZERO
	arsenal.beam.visible = false
	Sfx.play("click")

func exit_vehicle() -> void:
	if vehicle == null:
		return
	var p: Vector3 = vehicle.exit_point()
	var v := vehicle
	v.exit()
	vehicle = null
	global_position = p
	reset_physics_interpolation()
	model.position = p
	rig.global_position = p + Vector3(0, 1.55, 0)
	visible = true
	velocity = Vector3.ZERO
	# re-enable our capsule only after the teleport has reached the physics
	# server, and keep ignoring the vehicle briefly so nothing gets launched
	_shape.set_deferred("disabled", false)
	if v is PhysicsBody3D:
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(v):
				remove_collision_exception_with(v))

func _vehicle_camera(dt: float) -> void:
	var t: Node3D = vehicle
	_look_t += dt
	if _look_t > 1.2 and not (vehicle is Aircraft):
		var f := t.global_basis.z
		if Vector2(f.x, f.z).length() > 0.3:
			yaw = lerp_angle(yaw, atan2(-f.x, -f.z), clampf(dt * 2.5, 0.0, 1.0))
	var dist: float = vehicle.cam_distance()
	var tp: Vector3 = t.get_global_transform_interpolated().origin if t is PhysicsBody3D else t.global_position
	var target := tp + Vector3(0, vehicle.cam_height(), 0)
	global_position = t.global_position
	rig.global_position = rig.global_position.lerp(target, clampf(dt * 12.0, 0.0, 1.0))
	rig.rotation = Vector3(0, yaw, 0)
	pitch_node.rotation = Vector3(pitch, 0, 0)
	arm.spring_length = dist
	arm.position = Vector3.ZERO
	_apply_shake(dt)

func _bullet_time(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05)
	bt_cd = maxf(bt_cd - real, 0.0)
	if Input.is_action_just_pressed("bullet_time") and Save.level("bullet_time") > 0 and bt_cd <= 0.0 and bt_t <= 0.0:
		bt_t = 6.0
		bt_cd = 20.0
		Sfx.play("rebirth", null, -4.0, 0.5)
		game.banner("BULLET TIME", "")
	if bt_t > 0.0:
		bt_t -= real
		Engine.time_scale = 0.3 if bt_t > 0.0 else 1.0
		AudioServer.playback_speed_scale = Engine.time_scale
		game.env.env.adjustment_saturation = 0.45 if bt_t > 0.0 else 1.12
		if bt_t <= 0.0:
			bt_t = 0.0

func time_comp() -> float:
	## Player-only speed compensation while bullet time slows the world.
	return 1.0 / maxf(Engine.time_scale, 0.05) if bt_t > 0.0 else 1.0
