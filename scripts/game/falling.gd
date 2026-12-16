class_name FallingChunk
extends Node3D
## A piece of the city that lost its support. It falls under gravity, smashes
## through whatever it lands on, and comes to rest as blocks again: small
## pieces keep their exact voxels, big ones break into piles of block rubble.

var game: Node
var isl: Dictionary
var vel := Vector3.ZERO
var start: Vector3
var t := 0.0
var mi: MeshInstance3D
var pivot: Node3D
var tilt := Vector3.ZERO
var smashes := 0
var mass := 1.0
var _done := false

func setup(g: Node, island: Dictionary) -> void:
	game = g
	isl = island
	var mn: Vector3i = isl.min
	start = Vector3(mn) * Vox.VS
	position = start
	mass = float(isl.count)
	var arr: Array = isl.mesh
	pivot = Node3D.new()
	var mx: Vector3i = isl.max
	var half := Vector3(mx - mn) * Vox.VS * 0.5
	pivot.position = Vector3(half.x, 0, half.z)
	add_child(pivot)
	if not arr.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = arr[0]
		a[Mesh.ARRAY_NORMAL] = arr[1]
		a[Mesh.ARRAY_COLOR] = arr[2]
		a[Mesh.ARRAY_INDEX] = arr[3]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mi = MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = game.world.material
		mi.position = -Vector3(half.x, 0, half.z)
		pivot.add_child(mi)
	# big pieces lean as they go
	if mass > EXACT:
		tilt = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(0.05, 0.18)
	Sfx.play("crumble", start + half, clampf(log(mass) - 4.0, -8.0, 6.0))

const EXACT := Support.EXACT_MAX

func _process(dt: float) -> void:
	if _done or game.paused:
		return
	dt = minf(dt, 0.05)
	t += dt
	vel.y = maxf(vel.y - 22.0 * dt, -45.0)
	position += vel * dt
	if tilt != Vector3.ZERO:
		pivot.rotation = pivot.rotation.lerp(tilt * clampf(t * 0.8, 0.0, 1.0) * 3.0, dt * 2.0)
	# contacts under the bottom of the piece
	var w: VoxelWorld = game.world
	var samples: PackedVector3Array = isl.bottom
	var hits: Array[Vector3] = []
	for s in samples:
		var p := position + s - Vector3(0, 0.06, 0)
		if w.is_solid_at(p):
			hits.append(p)
	if randf() < 0.3:
		game.fx.puff(position + samples[randi() % samples.size()], Vector3(0, 1, 0), 2, 0.6 + sqrt(mass) * 0.01, 1.2)
	if position.y < -5.0 or (w.in_water(position) and position.y < Vox.WATER_Y * Vox.VS - 2.0):
		_settle(hits)
		return
	if hits.is_empty():
		return
	var speed := -vel.y
	var crush: float = clampf(1.2 + sqrt(mass) / 60.0, 1.2, 4.0)
	if speed > 5.0 and smashes < 40 and mass > 300:
		# smash through what we landed on
		hits.shuffle()
		for i in mini(hits.size(), 3 if mass > 20000 else 2):
			game.explode(hits[i] - Vector3(0, crush * 0.4, 0), crush, {"fx": "hit", "sound": "hammer" if i == 0 else "", "falling": true})
		smashes += 1
		vel.y *= 0.5 if mass < 20000 else 0.75
		game.shake(clampf(mass / 200000.0, 0.05, 0.6) / maxf(game.player.global_position.distance_to(position) * 0.03, 1.0))
		position.y += 0.06
		return
	_settle(hits)

func _settle(hits: Array) -> void:
	_done = true
	var w: VoxelWorld = game.world
	var ctr := position + (Vector3(isl.max - isl.min) * Vox.VS * Vector3(0.5, 0.0, 0.5))
	var dy := roundi((position.y - start.y) / Vox.VS)
	game.chaos.award(clampf(mass * 0.15, 20.0, 50000.0), ctr, "", 0)
	if isl.voxels.size() > 0 and tilt == Vector3.ZERO:
		# put the exact blocks back, shifted down to where they landed
		var v: PackedInt32Array = isl.voxels
		for i in range(0, v.size(), 4):
			var y := v[i + 1] + dy
			if w.get_voxel(v[i], y, v[i + 2]) == 0:
				w.set_voxel(v[i], y, v[i + 2], v[i + 3])
		Sfx.play("land", ctr, 0.0, 0.6)
		game.fx.dust(ctr, Vector3(2, 1, 2), 6)
	else:
		# big pieces break into piles of blocks
		var mn: Vector3i = isl.min
		var mx: Vector3i = isl.max
		var wdt := mx.x - mn.x
		var dep := mx.z - mn.z
		var base := Vox.w2v(position).y
		var cols: PackedInt32Array = isl.colors
		var vol := mass
		var piles := clampi(int(vol / 4000.0), 1, 14)
		for k in piles:
			var rw := clampi(int(pow(vol / piles, 1.0 / 3.0) * 1.6), 6, 70)
			var rh := clampi(rw / 2, 4, 40)
			var px := mn.x + randi_range(0, maxi(wdt - rw, 0))
			var pz := mn.z + randi_range(0, maxi(dep - rw, 0))
			var c1 := cols[randi() % cols.size()]
			var c2 := cols[randi() % cols.size()]
			w.stamp_async(Vox.SH_ELL, Vox.F_NOISE, px, base - rh / 3, pz, rw, rh, rw, c1, c2 if c2 != c1 else Pal.CONC_D, 110)
		game.fx.dust(ctr, Vector3(wdt, 6, dep) * Vox.VS, clampi(int(vol / 800.0), 10, 120))
		for i in mini(hits.size(), 4):
			game.fx.chunk_burst(hits[i] + Vector3(0, 0.5, 0), Pal.SRGB[cols[0]], 10, 9.0, 0.5)
		Sfx.play("boom_big", ctr, 4.0, 0.5)
		Sfx.play("crumble", ctr, 6.0)
		game.shake(clampf(vol / 100000.0, 0.15, 0.9) / maxf(game.player.global_position.distance_to(ctr) * 0.02, 1.0))
		game.hit_entities(ctr, maxf(wdt, dep) * Vox.VS * 0.6, 14.0)
	queue_free()
