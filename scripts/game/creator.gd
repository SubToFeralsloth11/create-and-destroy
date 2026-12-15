class_name Creator
extends Node3D
## CREATE mode: paint voxels into the world, erase them, and drop in
## vehicles, explosive props and whole prefab structures to destroy.

const BRUSHES := [1, 2, 4, 8]

const SPAWNS := [
	{"id": "barrel", "name": "Explosive Barrel", "group": "Props", "need": ""},
	{"id": "barrels", "name": "Barrel Pyramid", "group": "Props", "need": ""},
	{"id": "gastank", "name": "Gas Tank", "group": "Props", "need": ""},
	{"id": "tower", "name": "Voxel Tower", "group": "Structures", "need": ""},
	{"id": "cottage", "name": "Cottage", "group": "Structures", "need": ""},
	{"id": "pyramid", "name": "Pyramid", "group": "Structures", "need": ""},
	{"id": "castle", "name": "Castle", "group": "Structures", "need": ""},
	{"id": "dominoes", "name": "Domino Run", "group": "Structures", "need": ""},
	{"id": "ramp", "name": "Stunt Ramp", "group": "Structures", "need": ""},
	{"id": "wall", "name": "Mega Wall", "group": "Structures", "need": ""},
	{"id": "hatchback", "name": "Hatchback", "group": "Vehicles", "need": "car"},
	{"id": "sports", "name": "Sports Car", "group": "Vehicles", "need": "sports"},
	{"id": "monster", "name": "Monster Truck", "group": "Vehicles", "need": "monster"},
	{"id": "heli", "name": "Helicopter", "group": "Vehicles", "need": "heli"},
	{"id": "tank", "name": "Tank", "group": "Vehicles", "need": "tank"},
	{"id": "jet", "name": "Fighter Jet", "group": "Vehicles", "need": "jet"},
]

var game: Node
var color_i := 0
var brush_i := 1
var ghost: MeshInstance3D
var _cd := 0.0

func setup(g: Node) -> void:
	game = g
	ghost = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	ghost.mesh = bm
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1, 1, 1, 0.35)
	ghost.material_override = m
	ghost.visible = false
	add_child(ghost)

func color() -> int:
	return Pal.BUILD[color_i]

func brush() -> int:
	return BRUSHES[brush_i]

func set_active(on: bool) -> void:
	ghost.visible = false
	game.player.creating = on

func _process(dt: float) -> void:
	_cd = maxf(_cd - dt, 0.0)
	if game.player == null or not game.player.creating:
		ghost.visible = false
		return
	if Input.is_action_just_pressed("next_weapon"):
		color_i = (color_i + 1) % Pal.BUILD.size()
	if Input.is_action_just_pressed("prev_weapon"):
		color_i = (color_i - 1 + Pal.BUILD.size()) % Pal.BUILD.size()
	if Input.is_action_just_pressed("reload"):
		brush_i = (brush_i + 1) % BRUSHES.size()

func tool(from: Vector3, dir: Vector3) -> void:
	var hit: Dictionary = game.world.raycast(from, dir, 60.0)
	if not hit.hit:
		ghost.visible = false
		return
	var b := brush()
	var place: Vector3i = hit.voxel + hit.normal
	var origin := Vector3i(place.x - b / 2, place.y if hit.normal.y > 0 else place.y - b / 2, place.z - b / 2)
	if hit.normal.y < 0:
		origin.y = place.y - b + 1
	var erase_origin := Vector3i(hit.voxel.x - b / 2, hit.voxel.y - b / 2, hit.voxel.z - b / 2)
	var rmb := Input.is_action_pressed("alt_fire")
	var o := erase_origin if rmb else origin
	ghost.visible = true
	ghost.global_position = (Vector3(o) + Vector3.ONE * b * 0.5) * Vox.VS
	ghost.scale = Vector3.ONE * b * Vox.VS * 1.02
	(ghost.material_override as StandardMaterial3D).albedo_color = Color(1, 0.2, 0.2, 0.35) if rmb else Color(Pal.SRGB[color()], 0.55)
	if _cd > 0.0:
		return
	if Input.is_action_pressed("fire"):
		if game.player.global_position.distance_to(ghost.global_position) < 0.9 + b * Vox.VS:
			return
		game.world.stamp(Vox.SH_BOX, Vox.F_SOLID, o.x, o.y, o.z, b, b, b, color())
		Sfx.play("click", ghost.global_position, -6.0, 0.7)
		_cd = 0.12
	elif rmb:
		game.world.stamp(Vox.SH_BOX, Vox.F_AIR, o.x, o.y, o.z, b, b, b, 0)
		Sfx.play("hover", ghost.global_position, -6.0, 0.5)
		_cd = 0.1

# ---------------------------------------------------------------- spawning

func can_spawn(item: Dictionary) -> bool:
	return item.need == "" or Save.level(item.need) > 0

func spawn(id: String) -> void:
	var p: Player = game.player
	var fwd := Basis(Vector3.UP, p.yaw) * Vector3(0, 0, -1)
	var at := p.global_position + fwd * 14.0
	at.y = game.world.ground_y(at.x, at.z, at.y + 6.0)
	var face := p.yaw + PI   # objects face the player
	match id:
		"barrel":
			_barrel(at + Vector3(0, 0.05, 0), false)
		"barrels":
			for row in 3:
				for k in 3 - row:
					_barrel(at + Vector3((k - (2 - row) * 0.5) * 1.1, row * 1.2 + 0.05, 0).rotated(Vector3.UP, p.yaw), false)
		"gastank":
			_barrel(at + Vector3(0, 0.05, 0), true)
		"hatchback", "sports", "monster", "tank":
			VehicleSpawner.spawn(game, id, at + Vector3(0, 0.6, 0), face + PI)
		"heli":
			VehicleSpawner.spawn(game, id, at + Vector3(0, 0.1, 0), face + PI)
		"jet":
			var j := VehicleSpawner.spawn(game, "jet", p.global_position + Vector3(0, 60, 0) - fwd * 30.0, p.yaw + PI)
			j.on_ground = false
			j.speed = 70.0
			j.throttle = 0.8
			p.enter_vehicle(j)
		_:
			_prefab(id, Vox.w2v(at), fwd)
	Sfx.play("unlock", null, -8.0)

func _barrel(pos: Vector3, big: bool) -> void:
	var b := Barrel.new()
	game.add_child(b)
	b.setup(game, pos, big)

func _prefab(id: String, v: Vector3i, fwd: Vector3) -> void:
	var b := CityBuilder.new()
	b.rng.randomize()
	var x := v.x
	var y := v.y
	var z := v.z
	var along_x := absf(fwd.x) > absf(fwd.z)
	match id:
		"tower":
			b.shell(x - 16, y, z - 16, 32, 160, 32, Pal.BUILD[b.rng.randi() % Pal.BUILD.size()], Pal.GLASS, Pal.CONC)
			b.box(x - 17, y + 160, z - 17, 34, 2, 34, Pal.CONC_D)
		"cottage":
			b.shell(x - 14, y, z - 12, 28, 20, 24, Pal.CREAM, Pal.GLASS, Pal.WOOD, 10, 6, 3, 3, 4, 3)
			b.gable_x(x - 16, y + 20, z - 14, 32, 16, 28, Pal.ROOF_R)
			b.box(x + 6, y + 24, z - 4, 4, 14, 4, Pal.BRICK)
			b.air(x - 2, y + 1, z + 10, 4, 8, 2)
		"pyramid":
			b.hip(x - 40, y, z - 40, 80, 40, 80, Pal.SAND_D)
			b.prim(Vox.SH_HIP, Vox.F_BANDS, x - 40, y, z - 40, 80, 40, 80, Pal.SAND, Pal.SAND_D, Vox.bands_param(3, 1))
		"castle":
			b.box(x - 30, y, z - 30, 60, 28, 6, Pal.STONE)
			b.box(x - 30, y, z + 24, 60, 28, 6, Pal.STONE)
			b.box(x - 30, y, z - 30, 6, 28, 60, Pal.STONE)
			b.box(x + 24, y, z - 30, 6, 28, 60, Pal.STONE)
			for cx in [-30, 22]:
				for cz in [-30, 22]:
					b.cyl(x + cx - 2, y, z + cz - 2, 12, 44, 12, Pal.GREY)
					b.prim(Vox.SH_HIP, Vox.F_SOLID, x + cx - 3, y + 44, z + cz - 3, 14, 10, 14, Pal.ROOF_R)
			b.box(x - 8, y, z - 8, 16, 52, 16, Pal.STONE)
			b.hip(x - 9, y + 52, z - 9, 18, 12, 18, Pal.NAVY)
			b.air(x - 4, y, z - 31, 8, 14, 8)
		"dominoes":
			for i in 14:
				var o := i * 9 - 60
				if along_x:
					b.box(x + o, y, z - 6, 2, 22, 12, Pal.BUILD[i % Pal.BUILD.size()])
				else:
					b.box(x - 6, y, z + o, 12, 22, 2, Pal.BUILD[i % Pal.BUILD.size()])
		"ramp":
			var dir := "+x" if fwd.x > 0.5 else ("-x" if fwd.x < -0.5 else ("+z" if fwd.z > 0 else "-z"))
			if along_x:
				b.wedge(dir, x - 30, y, z - 12, 60, 20, 24, Pal.YELLOW)
				b.hazard(x - 30, y, z - 13, 60, 1, 1, Pal.YELLOW, Pal.BLACK, 3)
			else:
				b.wedge(dir, x - 12, y, z - 30, 24, 20, 60, Pal.YELLOW)
		"wall":
			if along_x:
				b.bands(x - 6, y, z - 60, 12, 60, 120, Pal.BRICK, Pal.CONC_L, 4, 1)
			else:
				b.bands(x - 60, y, z - 6, 120, 60, 12, Pal.BRICK, Pal.CONC_L, 4, 1)
	for i in b.count:
		var o := i * CityBuilder.STRIDE
		var pr := b.prims
		game.world.stamp(pr[o + 8] & 15, pr[o + 8] >> 4, pr[o], pr[o + 1], pr[o + 2], pr[o + 3] - pr[o], pr[o + 4] - pr[o + 1], pr[o + 5] - pr[o + 2], pr[o + 6], pr[o + 7], pr[o + 9])
	game.fx.dust(Vector3(v) * Vox.VS, Vector3(8, 1, 8), 30)

class Barrel extends Node3D:
	## Explosive prop: blows up when hit, chaining into nearby barrels.
	var game: Node
	var wrecked := false
	var enterable := false
	var big := false
	var mi: MeshInstance3D

	func setup(g: Node, pos: Vector3, is_big: bool) -> void:
		game = g
		big = is_big
		position = pos
		var boxes := [[0, 0, 0, 4, 5, 4, Pal.RED], [0, 1, 0, 4, 1, 4, Pal.YELLOW], [0, 3, 0, 4, 1, 4, Pal.YELLOW], [1, 5, 1, 2, 1, 2, Pal.METAL_D]]
		if big:
			boxes = [[0, 0, 0, 10, 2, 22, Pal.METAL_D], [1, 2, 0, 8, 8, 22, Pal.WHITE], [1, 5, 0, 8, 1, 22, Pal.RED], [3, 10, 8, 4, 1, 4, Pal.METAL_D]]
		mi = ModelKit.mesh_instance(ModelKit.build(boxes, 0.25 if big else 0.22, Vector3(2 if not big else 5, 0, 2 if not big else 11)))
		add_child(mi)
		game.add_vehicle(self)

	func size_radius() -> float: return 2.5 if big else 0.6
	func is_driven_by_player() -> bool: return false
	func exit_point() -> Vector3: return global_position
	func cam_distance() -> float: return 6.0
	func cam_height() -> float: return 2.0
	func enter(_p: Node) -> void: pass
	func exit() -> void: pass

	func blast(_from: Vector3, _force: float) -> void:
		if wrecked:
			return
		wrecked = true
		var t := get_tree().create_timer(randf_range(0.08, 0.25))
		t.timeout.connect(_boom)

	func _boom() -> void:
		var p := global_position + Vector3(0, 0.6, 0)
		game.remove_vehicle(self)
		game.explode(p, 5.5 if big else 3.2, {"fx": "boom", "big": big})
		game.chaos.event("car", p)
		game.shake(0.5 if big else 0.3)
		queue_free()
