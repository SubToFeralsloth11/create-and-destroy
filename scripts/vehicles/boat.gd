class_name Boat
extends Node3D
## Speedboat on the harbour water. W/S throttle, A/D steer.

var game: Node
var kind := "boat"
var driver: Node = null
var wrecked := false
var health := 80.0
var body: MeshInstance3D
var speed := 0.0
var _snd: AudioStreamPlayer3D
var _t := 0.0

func setup(g: Node, _k: String, xform: Transform3D, col: Color) -> void:
	game = g
	body = ModelKit.mesh_instance(VehicleModels.get_model("boat").body)
	body.set_instance_shader_parameter("paint", Vector3(col.r, col.g, col.b))
	add_child(body)
	global_transform = xform
	global_position.y = Vox.WATER_Y * Vox.VS
	game.add_vehicle(self)

func size_radius() -> float: return 4.0
func is_driven_by_player() -> bool: return driver != null
func cam_distance() -> float: return 10.0
func cam_height() -> float: return 3.0

func enter(p: Node) -> void:
	driver = p
	_snd = Sfx.loop_player("engine", self, -2.0)

func exit() -> void:
	driver = null
	if _snd:
		_snd.queue_free()
		_snd = null

func exit_point() -> Vector3:
	return global_position + Vector3(0, 2.0, 0)

func _process(dt: float) -> void:
	if wrecked:
		global_position.y -= dt * 0.8
		if global_position.y < -2.0:
			game.remove_vehicle(self)
			queue_free()
		return
	_t += dt
	var thr := 0.0
	var st := 0.0
	if driver:
		thr = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back") * 0.5
		st = Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
	speed = move_toward(speed, thr * 26.0, dt * 9.0)
	rotation.y += st * dt * 1.4 * clampf(absf(speed) / 6.0, 0.0, 1.0)
	var fwd := global_basis.z
	var np := global_position + fwd * speed * dt
	np.y = Vox.WATER_Y * Vox.VS + sin(_t * 2.0) * 0.08
	if game.world.is_solid_at(np + fwd * 4.0 + Vector3(0, 0.5, 0)) or not game.world.in_water(np + fwd * 4.0 - Vector3(0, 0.5, 0)):
		if absf(speed) > 12.0:
			var hit: Dictionary = game.world.raycast(global_position + Vector3(0, 0.5, 0), fwd, 6.0)
			if hit.hit:
				game.explode(hit.point, 1.8, {"fx": "hit", "sound": "hammer"})
		speed = -speed * 0.3
		return
	body.rotation.x = -clampf(speed / 26.0, 0.0, 1.0) * 0.12
	body.rotation.z = -st * 0.1
	global_position = np
	if absf(speed) > 4.0 and randf() < 0.6:
		game.fx.puff(global_position - fwd * 4.0, Vector3(randf_range(-1, 1), 1.5, randf_range(-1, 1)), 2, 0.4, 0.6)
	if _snd:
		_snd.pitch_scale = 0.7 + absf(speed) / 26.0

func blast(from: Vector3, force: float) -> void:
	if wrecked:
		return
	health -= absf(force) * 4.0
	if health <= 0.0:
		wrecked = true
		if driver:
			driver.exit_vehicle()
		game.chaos.event("car", global_position)
		game.explode(global_position + Vector3(0, 1, 0), 2.5, {"fx": "boom"})
