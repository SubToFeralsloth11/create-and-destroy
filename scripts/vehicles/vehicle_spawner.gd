class_name VehicleSpawner
## Creates vehicles of any kind, and populates the city's parked vehicles.

const CAR_KINDS := ["hatchback", "sedan", "sedan", "taxi", "van", "hatchback", "sports", "police"]

static func spawn(game: Node, kind: String, pos: Vector3, yaw: float, paint: Variant = null) -> Node:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var col: Color = paint if paint is Color else VehicleModels.paint_for(kind, rng)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	var v: Node
	match kind:
		"plane", "jet", "heli":
			v = Aircraft.new()
		"boat":
			v = Boat.new()
		_:
			v = Car.new()
	game.add_child(v)
	v.setup(game, kind, xf, col)
	return v

static func spawn_city_vehicles(game: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Save.city_seed + 7
	var w: VoxelWorld = game.world
	for s in game.city.spawns:
		var t: String = s.type
		if t == "npc_zone":
			continue
		var p: Vector3 = s.pos * Vox.VS
		var kind := t
		if t == "car":
			kind = CAR_KINDS[rng.randi() % CAR_KINDS.size()]
		elif not t in ["bus", "truck", "tank", "plane", "jet", "heli", "boat", "police", "taxi", "sports", "van", "monster"]:
			continue
		if kind != "boat":
			p.y = w.ground_y(p.x, p.z, p.y + 4.0) + 0.05
		var v := spawn(game, kind, p, s.yaw)
		if v is Car:
			v.global_position.y += 0.3
