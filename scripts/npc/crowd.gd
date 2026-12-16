class_name Crowd
extends Node3D
## Little voxel people. They stroll around block sidewalks and parks, panic
## and run from explosions, and get flung through the air by blasts (then
## dust themselves off and keep running). Drawn with MultiMeshes.

const MAX := 200
const RANGE := 130.0

enum { WALK, FLEE, FLUNG, DAZED }

var game: Node
var n := 0
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var yaw := PackedFloat32Array()
var state := PackedByteArray()
var timer := PackedFloat32Array()
var phase := PackedFloat32Array()
var speed := PackedFloat32Array()
var spin := PackedVector3Array()
var rot := PackedVector3Array()
var ring := []          # per NPC: Rect2 (metres) of the sidewalk ring or wander zone
var ring_s := PackedFloat32Array()
var ring_dir := PackedFloat32Array()
var mode := PackedByteArray()   # 0 ring, 1 zone
var target := PackedVector3Array()
var picks := []
var _mm := {}
var _buf := {}
var cust := PackedColorArray()
var _rng := RandomNumberGenerator.new()
var _zones: Array = []
var _scream_cd := 0.0
var _spawn_t := 0.0
var _frame := 0

func setup(g: Node) -> void:
	game = g
	for a in [pos, vel, spin, rot, target]:
		a.resize(MAX)
	for a in [yaw, timer, phase, speed, ring_s, ring_dir]:
		a.resize(MAX)
	state.resize(MAX)
	mode.resize(MAX)
	ring.resize(MAX)
	picks.resize(MAX)
	cust.resize(MAX)
	var m := ModelKit.person()
	for part in ["body", "leg_l", "leg_r", "arm_l", "arm_r"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = m.body if part == "body" else (m.leg if part.begins_with("leg") else m.arm)
		mm.instance_count = MAX
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = ModelKit.material()
		mmi.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 2000, 10000))
		add_child(mmi)
		_mm[part] = mm
		var b := PackedFloat32Array()
		b.resize(MAX * 16)
		_buf[part] = b
	for s in game.city.spawns:
		if s.type == "npc_zone" and s.has("rect"):
			var r: Rect2i = s.rect
			_zones.append(Rect2(Vector2(r.position) * Vox.VS, Vector2(r.size) * Vox.VS))
	for i in MAX:
		_spawn_one(true)

func _spawn_one(initial: bool) -> void:
	if n >= MAX:
		return
	var p: Vector3 = game.player.global_position if game.player else game.city.player_spawn * Vox.VS
	var i := n
	# choose a nearby block ring or zone
	var use_zone := not _zones.is_empty() and _rng.randf() < 0.3
	var r := Rect2()
	if use_zone:
		var best: Array = []
		for z in _zones:
			if z.get_center().distance_to(Vector2(p.x, p.z)) < RANGE:
				best.append(z)
		if best.is_empty():
			use_zone = false
		else:
			r = best[_rng.randi() % best.size()]
	if not use_zone:
		var cand: Array = []
		for blk in game.city.blocks:
			var br: Rect2i = blk.rect
			var c := Vector2(br.get_center()) * Vox.VS
			if c.distance_to(Vector2(p.x, p.z)) < RANGE:
				cand.append(br)
		if cand.is_empty():
			return
		var br: Rect2i = cand[_rng.randi() % cand.size()]
		r = Rect2(Vector2(br.position) * Vox.VS, Vector2(br.size) * Vox.VS).grow(1.2)
	ring[i] = r
	mode[i] = 1 if use_zone else 0
	var per := 2.0 * (r.size.x + r.size.y)
	ring_s[i] = _rng.randf() * per
	ring_dir[i] = 1.0 if _rng.randf() < 0.5 else -1.0
	var xz := _ring_point(r, ring_s[i]) if not use_zone else Vector2(_rng.randf_range(r.position.x, r.end.x), _rng.randf_range(r.position.y, r.end.y))
	var gy: float = game.world.ground_y(xz.x, xz.y, 30.0)
	var wp := Vector3(xz.x, gy, xz.y)
	if not initial and wp.distance_to(p) < 35.0:
		return
	pos[i] = wp
	target[i] = wp
	vel[i] = Vector3.ZERO
	yaw[i] = 0.0
	state[i] = WALK
	timer[i] = 0.0
	phase[i] = _rng.randf() * TAU
	speed[i] = _rng.randf_range(1.0, 1.8)
	rot[i] = Vector3.ZERO
	spin[i] = Vector3.ZERO
	var pk := ModelKit.random_pick(_rng)
	picks[i] = pk
	var cd := Color(pk.x / 255.0, pk.y / 255.0, pk.z / 255.0, pk.w / 255.0)
	cust[i] = cd
	n += 1

func _ring_point(r: Rect2, s: float) -> Vector2:
	var w := r.size.x
	var h := r.size.y
	s = fposmod(s, 2.0 * (w + h))
	if s < w:
		return Vector2(r.position.x + s, r.position.y)
	s -= w
	if s < h:
		return Vector2(r.end.x, r.position.y + s)
	s -= h
	if s < w:
		return Vector2(r.end.x - s, r.end.y)
	s -= w
	return Vector2(r.position.x, r.end.y - s)

func _remove(i: int) -> void:
	n -= 1
	if i == n:
		return
	pos[i] = pos[n]; vel[i] = vel[n]; yaw[i] = yaw[n]; state[i] = state[n]; timer[i] = timer[n]
	phase[i] = phase[n]; speed[i] = speed[n]; spin[i] = spin[n]; rot[i] = rot[n]; ring[i] = ring[n]
	ring_s[i] = ring_s[n]; ring_dir[i] = ring_dir[n]; mode[i] = mode[n]; target[i] = target[n]; picks[i] = picks[n]
	var pk: Vector4 = picks[i]
	var cd := Color(pk.x / 255.0, pk.y / 255.0, pk.z / 255.0, pk.w / 255.0)
	cust[i] = cd

# ---------------------------------------------------------------- reactions

func blast(p: Vector3, r: float, force: float) -> void:
	var flung := 0
	for i in n:
		var d := pos[i].distance_to(p)
		if d < r:
			if force > 0.0:
				var dir := (pos[i] - p + Vector3(0, 0.5, 0)).normalized()
				vel[i] = dir * force * _rng.randf_range(0.7, 1.3) + Vector3(0, force * 0.6 + 4.0, 0)
			else:
				vel[i] = (p - pos[i]).normalized() * -force
			spin[i] = Vector3(_rng.randf_range(-12, 12), _rng.randf_range(-6, 6), _rng.randf_range(-12, 12))
			if state[i] != FLUNG and state[i] != DAZED:
				flung += 1
				game.chaos.event("person", pos[i])
			state[i] = FLUNG
			timer[i] = 0.0
		elif d < r * 3.5 + 12.0 and state[i] == WALK:
			state[i] = FLEE
			timer[i] = _rng.randf_range(4.0, 8.0)
			var away := (pos[i] - p)
			away.y = 0
			yaw[i] = atan2(away.x, away.z)
	if flung > 0 or _scream_cd <= 0.0:
		if _scream_cd <= 0.0:
			Sfx.play("scream", p, -4.0, 1.0, 0.25)
			_scream_cd = 1.2

func scare(p: Vector3, r: float) -> void:
	## Walkers near p run away (fire, sirens...).
	for i in n:
		if state[i] == WALK and pos[i].distance_to(p) < r:
			state[i] = FLEE
			timer[i] = _rng.randf_range(4.0, 7.0)
			var away := pos[i] - p
			yaw[i] = atan2(away.x, away.z)

# ---------------------------------------------------------------- update

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("crowd", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	if game.player == null or game.paused:
		return
	dt = minf(dt, 0.05)
	_scream_cd -= dt
	var pp: Vector3 = game.player.global_position
	if game.player.vehicle:
		pp = game.player.vehicle.global_position
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 0.25
		if n < MAX:
			_spawn_one(false)
	var w: VoxelWorld = game.world
	_frame += 1
	var i := 0
	while i < n:
		var dist := pos[i].distance_to(pp)
		if dist > RANGE + 25.0:
			_remove(i)
			continue
		# distant walkers think every third frame (with 3x the time step)
		var calm := state[i] == WALK or state[i] == FLEE
		if calm and dist > 45.0 and (i + _frame) % 3 != 0:
			i += 1
			continue
		var sdt := dt * 3.0 if calm and dist > 45.0 else dt
		match state[i]:
			WALK:
				_walk(i, sdt, w)
			FLEE:
				_flee(i, sdt, w)
			FLUNG:
				_flung(i, dt, w)
			DAZED:
				timer[i] -= dt
				if timer[i] <= 0.0:
					state[i] = FLEE
					timer[i] = 5.0
					rot[i] = Vector3.ZERO
		_draw(i, sdt)
		i += 1
	for part in _mm:
		_mm[part].buffer = _buf[part]
		_mm[part].visible_instance_count = n

func _walk(i: int, dt: float, w: VoxelWorld) -> void:
	var p := pos[i]
	var np: Vector3
	if mode[i] == 0:
		ring_s[i] += speed[i] * dt * ring_dir[i]
		var xz := _ring_point(ring[i], ring_s[i])
		np = Vector3(xz.x, p.y, xz.y)
	else:
		var t := target[i]
		if Vector2(t.x - p.x, t.z - p.z).length() < 0.6:
			var r: Rect2 = ring[i]
			target[i] = Vector3(_rng.randf_range(r.position.x, r.end.x), p.y, _rng.randf_range(r.position.y, r.end.y))
			t = target[i]
		var dir := Vector3(t.x - p.x, 0, t.z - p.z).normalized()
		np = p + dir * speed[i] * dt
		if w.is_solid_at(np + Vector3(0, 0.8, 0)):
			target[i] = p
			np = p
	var mv := np - p
	if mv.length_squared() > 0.000001:
		yaw[i] = lerp_angle(yaw[i], atan2(mv.x, mv.z), clampf(dt * 10.0, 0.0, 1.0))
	np.y = _ground(np, w, i)
	pos[i] = np
	phase[i] += dt * speed[i] * 6.0

func _flee(i: int, dt: float, w: VoxelWorld) -> void:
	timer[i] -= dt
	var p := pos[i]
	var dir := Vector3(sin(yaw[i]), 0, cos(yaw[i]))
	var sp := speed[i] * 3.0
	var np := p + dir * sp * dt
	if w.is_solid_at(np + Vector3(0, 0.8, 0)):
		yaw[i] += _rng.randf_range(1.5, 3.0)
		np = p
	np.y = _ground(np, w, i)
	pos[i] = np
	phase[i] += dt * sp * 4.0
	if timer[i] <= 0.0:
		state[i] = WALK
		if mode[i] == 0:
			# rejoin the nearest point of the ring
			var r: Rect2 = ring[i]
			var best := 0.0
			var bd := INF
			var per := 2.0 * (r.size.x + r.size.y)
			for k in 24:
				var s := per * k / 24.0
				var d := _ring_point(r, s).distance_to(Vector2(np.x, np.z))
				if d < bd:
					bd = d
					best = s
			if bd > 6.0:
				ring[i] = Rect2(Vector2(np.x, np.z) - Vector2(6, 6), Vector2(12, 12))
				mode[i] = 1
				target[i] = np
			else:
				ring_s[i] = best

func _ground(p: Vector3, w: VoxelWorld, i: int) -> float:
	## Follows the surface; starts a fall when the ground has been blown away.
	var gy := w.ground_y(p.x, p.z, p.y + 0.6)
	if p.y - gy > 0.6:
		state[i] = FLUNG
		vel[i] = Vector3.ZERO
		spin[i] = Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3))
		return p.y
	return gy

func _flung(i: int, dt: float, w: VoxelWorld) -> void:
	var v := vel[i]
	v.y -= 22.0 * dt
	var p := pos[i]
	var np := p + v * dt
	rot[i] += spin[i] * dt
	if w.is_solid_at(np + Vector3(0, 0.2, 0)):
		if not w.is_solid_at(Vector3(p.x, np.y + 0.2, p.z)):
			v.x *= -0.4; v.z *= -0.4
			np = Vector3(p.x, np.y, p.z)
		else:
			np = Vector3(np.x, p.y, np.z)
			if w.is_solid_at(np + Vector3(0, 0.2, 0)):
				np = p
			if v.y < -3.0:
				v.y *= -0.3
				v.x *= 0.5
				v.z *= 0.5
				spin[i] *= 0.5
			else:
				state[i] = DAZED
				timer[i] = _rng.randf_range(1.5, 3.0)
				rot[i] = Vector3(-PI * 0.5, 0, 0)
				v = Vector3.ZERO
				np.y = w.ground_y(np.x, np.z, np.y + 0.6)
	if w.in_water(np):
		v *= 0.9
		v.y = maxf(v.y, -1.0)
		if np.y < Vox.WATER_Y * Vox.VS - 1.0:
			np.y = Vox.WATER_Y * Vox.VS - 1.0
	vel[i] = v
	pos[i] = np

func _draw(i: int, dt: float) -> void:
	var st := state[i]
	var b := Basis(Vector3.UP, yaw[i])
	if st == FLUNG or st == DAZED:
		b = Basis.from_euler(rot[i]) * b
	var base := Transform3D(b, pos[i])
	var sw := sin(phase[i]) * (0.9 if st == FLEE else 0.6)
	if st == FLUNG:
		sw = sin(phase[i] * 3.0 + Time.get_ticks_msec() * 0.02) * 1.2
	var arm_up := -2.8 if st == FLEE or st == FLUNG else 0.0
	var o := i * 16
	var cd := cust[i]
	MMBuf.put(_buf.body, o, base)
	MMBuf.put(_buf.leg_l, o, base * Transform3D(Basis(Vector3.RIGHT, sw), ModelKit.LEG_L))
	MMBuf.put(_buf.leg_r, o, base * Transform3D(Basis(Vector3.RIGHT, -sw), ModelKit.LEG_R))
	MMBuf.put(_buf.arm_l, o, base * Transform3D(Basis(Vector3.RIGHT, arm_up - sw * 0.8 if arm_up == 0.0 else arm_up + sw * 0.3), ModelKit.ARM_L))
	MMBuf.put(_buf.arm_r, o, base * Transform3D(Basis(Vector3.RIGHT, arm_up + sw * 0.8 if arm_up == 0.0 else arm_up - sw * 0.3), ModelKit.ARM_R))
	for part in _buf:
		MMBuf.put4(_buf[part], o + 12, cd)
