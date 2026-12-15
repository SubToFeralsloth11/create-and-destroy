class_name Traffic
extends Node3D
## Lightweight AI traffic on the road grid (right-hand driving, random turns
## at intersections). A car becomes a real physics vehicle when the player
## takes it or something blows it up.

const MAX := 46
const RANGE := 210.0
const KINDS := ["hatchback", "sedan", "sedan", "taxi", "van", "bus", "truck", "police", "sports", "hatchback"]

var game: Node
var cars: Array = []   # {node, kind, paint, axis, road, dir, s, lat, lat_vis, speed, max}
var _cross := {}       # "x:i" / "z:j" -> Array of [coord_m, other_road_index]
var _rng := RandomNumberGenerator.new()
var _t := 0.0

func setup(g: Node) -> void:
	game = g
	var c: CityBuilder = g.city
	var half := CityBuilder.RW * 0.5
	for j in c.road_z.size():
		var rz: Vector3i = c.road_z[j]
		var list := []
		for i in c.road_x.size():
			var rx: Vector3i = c.road_x[i]
			if rz.x + half >= rx.y and rz.x + half <= rx.z and rx.x + half >= rz.y and rx.x + half <= rz.z:
				list.append([(rx.x + half) * Vox.VS, i])
		_cross["z:%d" % j] = list
	for i in c.road_x.size():
		var rx: Vector3i = c.road_x[i]
		var list := []
		for j in c.road_z.size():
			var rz: Vector3i = c.road_z[j]
			if rz.x + half >= rx.y and rz.x + half <= rx.z and rx.x + half >= rz.y and rx.x + half <= rz.z:
				list.append([(rz.x + half) * Vox.VS, j])
		_cross["x:%d" % i] = list
	for k in MAX:
		_spawn(true)

func _road_range(axis: int, road: int) -> Vector2:
	## Extent (metres) along the direction of travel.
	if axis == 0:
		var rz: Vector3i = game.city.road_z[road]
		return Vector2(rz.y, rz.z) * Vox.VS
	var rx: Vector3i = game.city.road_x[road]
	return Vector2(rx.y, rx.z) * Vox.VS

func _lane(axis: int, road: int, dir: int) -> float:
	if axis == 0:
		var z0: int = game.city.road_z[road].x
		return (z0 + (CityBuilder.LANE_B if dir > 0 else CityBuilder.LANE_A)) * Vox.VS
	var x0: int = game.city.road_x[road].x
	return (x0 + (CityBuilder.LANE_A if dir > 0 else CityBuilder.LANE_B)) * Vox.VS

func _spawn(initial: bool) -> void:
	if game.player == null and not initial:
		return
	var pp: Vector3 = game.city.player_spawn * Vox.VS if game.player == null else game.player.global_position
	for attempt in 12:
		var axis := _rng.randi() % 2
		var roads: Array = game.city.road_z if axis == 0 else game.city.road_x
		var road := _rng.randi() % roads.size()
		var dir := 1 if _rng.randf() < 0.5 else -1
		var rr := _road_range(axis, road)
		var s := _rng.randf_range(rr.x + 15.0, rr.y - 15.0)
		var lat := _lane(axis, road, dir)
		var p := Vector3(s, Vox.GROUND * Vox.VS, lat) if axis == 0 else Vector3(lat, Vox.GROUND * Vox.VS, s)
		var d := Vector2(p.x - pp.x, p.z - pp.z).length()
		if d > RANGE or (not initial and d < 70.0):
			continue
		var kind: String = KINDS[_rng.randi() % KINDS.size()]
		var paint := VehicleModels.paint_for(kind, _rng)
		var m := VehicleModels.get_model(kind)
		var node := ModelKit.mesh_instance(m.body)
		node.set_instance_shader_parameter("paint", Vector3(paint.r, paint.g, paint.b))
		for wp: Vector3 in m.wheels:
			var wm := ModelKit.mesh_instance(m.wheel)
			wm.visibility_range_end = 120.0
			wm.position = wp
			node.add_child(wm)
		add_child(node)
		var mx := _rng.randf_range(9.0, 15.0) * (0.75 if kind in ["bus", "truck"] else 1.0)
		cars.append({"node": node, "kind": kind, "paint": paint, "axis": axis, "road": road, "dir": dir, "s": s,
			"lat": lat, "lat_vis": lat, "speed": mx, "max": mx, "len": m.size.z, "last_cross": -1})
		_place(cars[-1])
		return

func _place(c: Dictionary) -> void:
	var n: MeshInstance3D = c.node
	var y := Vox.GROUND * Vox.VS
	if c.axis == 0:
		n.position = Vector3(c.s, y, c.lat_vis)
		n.rotation.y = PI * 0.5 if c.dir > 0 else -PI * 0.5
	else:
		n.position = Vector3(c.lat_vis, y, c.s)
		n.rotation.y = 0.0 if c.dir > 0 else PI

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("traffic", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	if game.player == null or game.paused:
		return
	dt = minf(dt, 0.05)
	var pp: Vector3 = game.world.focus
	_t -= dt
	if _t <= 0.0:
		_t = 0.4
		if cars.size() < MAX:
			_spawn(false)
	var w: VoxelWorld = game.world
	# bucket cars per lane so the "car ahead" check isn't all-pairs
	var lanes := {}
	for c in cars:
		var key: int = (c.road * 2 + c.axis) * 2 + (1 if c.dir > 0 else 0)
		if not lanes.has(key):
			lanes[key] = []
		lanes[key].append(c)
	for k in range(cars.size() - 1, -1, -1):
		var c: Dictionary = cars[k]
		var n: MeshInstance3D = c.node
		if n.position.distance_to(pp) > RANGE + 40.0:
			n.queue_free()
			cars.remove_at(k)
			continue
		# keep distance to the car ahead
		var want: float = c.max
		for o in lanes[(c.road * 2 + c.axis) * 2 + (1 if c.dir > 0 else 0)]:
			if o == c:
				continue
			var ahead: float = (o.s - c.s) * c.dir
			if ahead > 0.0 and ahead < c.len * 0.5 + o.len * 0.5 + 4.0:
				want = 0.0
				break
			elif ahead > 0.0 and ahead < 18.0:
				want = minf(want, o.speed)
		# blocked by voxels (rubble, player builds) or the player standing in the road
		var fwd := Vector3(c.dir, 0, 0) if c.axis == 0 else Vector3(0, 0, c.dir)
		var front: Vector3 = n.position + fwd * (c.len * 0.5 + 1.5) + Vector3(0, 0.7, 0)
		if w.is_solid_at(front) or game.player.global_position.distance_to(front) < 2.5:
			want = 0.0
		c.speed = move_toward(c.speed, want, dt * (8.0 if want < c.speed else 3.0))
		var prev: float = c.s
		c.s += c.speed * dt * c.dir
		c.lat_vis = move_toward(c.lat_vis, c.lat, dt * 3.0)
		# intersections
		if not c.has("xl") or c.xl_road != c.road * 2 + c.axis:
			c["xl"] = _cross["%s:%d" % ["z" if c.axis == 0 else "x", c.road]]
			c["xl_road"] = c.road * 2 + c.axis
		for cr in c.xl:
			var cc: float = cr[0]
			if (prev - cc) * (c.s - cc) <= 0.0 and c.last_cross != cr[1]:
				c.last_cross = cr[1]
				var r := _rng.randf()
				if r < 0.45:
					var naxis: int = 1 - c.axis
					var ndir := 1 if _rng.randf() < 0.5 else -1
					var rr := _road_range(naxis, cr[1])
					var ns: float = c.lat
					if ns + ndir * 30.0 > rr.x and ns + ndir * 30.0 < rr.y:
						var old_lat: float = c.s
						c.axis = naxis
						c.road = cr[1]
						c.dir = ndir
						c.s = ns
						c.lat = _lane(naxis, cr[1], ndir)
						c.lat_vis = old_lat
						c.last_cross = -1
						c.speed *= 0.5
				break
		var rr2 := _road_range(c.axis, c.road)
		if c.s < rr2.x + 6.0 or c.s > rr2.y - 6.0:
			c.dir = -c.dir
			c.lat = _lane(c.axis, c.road, c.dir)
			c.s = clampf(c.s, rr2.x + 6.0, rr2.y - 6.0)
		_place(c)
		# road blown away underneath: become a physics car and fall
		if not w.is_solid_at(n.position - Vector3(0, 0.15, 0)):
			_convert(k)

func _convert(k: int) -> Node:
	var c: Dictionary = cars[k]
	var n: MeshInstance3D = c.node
	var v := VehicleSpawner.spawn(game, c.kind, n.position + Vector3(0, 0.1, 0), n.rotation.y, c.paint)
	v.freeze = false
	var fwd := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	v.linear_velocity = fwd * c.speed
	n.queue_free()
	cars.remove_at(k)
	return v

func take_car_near(p: Vector3, r: float) -> Node:
	var best := -1
	var bd := r
	for k in cars.size():
		var d: float = cars[k].node.position.distance_to(p) - cars[k].len * 0.3
		if d < bd:
			bd = d
			best = k
	if best < 0:
		return null
	return _convert(best)

func blast(p: Vector3, r: float, force: float) -> void:
	for k in range(cars.size() - 1, -1, -1):
		var c: Dictionary = cars[k]
		if c.node.position.distance_to(p) < r + c.len * 0.4:
			var v := _convert(k)
			v.blast(p, force)
