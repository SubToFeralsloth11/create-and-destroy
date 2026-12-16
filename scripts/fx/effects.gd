class_name Effects
extends Node3D
## Voxel-style effects: flying debris cubes that bounce off the city, fire and
## smoke puffs, flash lights, shockwaves and collapse dust. All particles are
## simulated here and drawn with two MultiMeshes.

const MAX_DEBRIS := 1800
const MAX_PUFFS := 900

var world: VoxelWorld
var _deb_mm: MultiMesh
var _puff_mm: MultiMesh
var _dbuf := PackedFloat32Array()
var _pbuf := PackedFloat32Array()
# debris state
var _dp := PackedVector3Array()
var _dv := PackedVector3Array()
var _dr := PackedVector3Array()     # rotation axis * speed
var _da := PackedFloat32Array()     # angle
var _dl := PackedFloat32Array()     # life left
var _ds := PackedFloat32Array()     # size
var _dc := PackedColorArray()
var _drest := PackedByteArray()
var _dn := 0
# puffs
var _pp := PackedVector3Array()
var _pv := PackedVector3Array()
var _pl := PackedFloat32Array()
var _pmax := PackedFloat32Array()
var _ps := PackedFloat32Array()
var _pk := PackedByteArray()        # 0 fire, 1 smoke, 2 dust, 3 spark, 4 acid
var _pn := 0
var _lights: Array[OmniLight3D] = []
var _rings: Array = []
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial

func setup(w: VoxelWorld) -> void:
	world = w
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://scripts/fx/fx.gdshader")
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	_deb_mm = _make_mm(cube, MAX_DEBRIS)
	_puff_mm = _make_mm(cube, MAX_PUFFS)
	_dbuf.resize(MAX_DEBRIS * 16)
	_pbuf.resize(MAX_PUFFS * 16)
	for a in [_dp, _dv, _dr]:
		a.resize(MAX_DEBRIS)
	for a in [_da, _dl, _ds]:
		a.resize(MAX_DEBRIS)
	_dc.resize(MAX_DEBRIS)
	_drest.resize(MAX_DEBRIS)
	_pp.resize(MAX_PUFFS)
	_pv.resize(MAX_PUFFS)
	_pl.resize(MAX_PUFFS)
	_pmax.resize(MAX_PUFFS)
	_ps.resize(MAX_PUFFS)
	_pk.resize(MAX_PUFFS)

func _make_mm(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 2000, 10000))
	add_child(mmi)
	return mm

# ---------------------------------------------------------------- spawning

func debris(samples: Array, center: Vector3, force: float) -> void:
	## samples: [[Vector3 pos, Color colour], ...] from VoxelWorld.carve_sphere.
	for s in samples:
		var p: Vector3 = s[0]
		var dir := (p - center)
		var d := dir.length()
		dir = (dir / maxf(d, 0.01)) if d > 0.01 else Vector3.UP
		var v := (dir + Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.3, 1.1), _rng.randf_range(-0.4, 0.4))) * force * _rng.randf_range(0.4, 1.2)
		var col: Color = s[1]
		var size := Vox.VS * (2.0 if _rng.randf() < 0.18 else 1.0)
		_add_debris(p, v, col, size, _rng.randf_range(2.5, 5.5))

func _add_debris(p: Vector3, v: Vector3, col: Color, size: float, life: float) -> void:
	var i := _dn
	if _dn >= MAX_DEBRIS:
		i = _rng.randi() % MAX_DEBRIS
	else:
		_dn += 1
	_dp[i] = p
	_dv[i] = v
	_dr[i] = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(4.0, 14.0)
	_da[i] = 0.0
	_dl[i] = life
	_ds[i] = size
	_dc[i] = Color(col.r, col.g, col.b, 0.0)
	_drest[i] = 0

func chunk_burst(p: Vector3, col: Color, n: int, force: float, size := Vox.VS) -> void:
	for i in n:
		var v := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 1.4), _rng.randf_range(-1, 1)) * force
		_add_debris(p + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0, 0.4), _rng.randf_range(-0.3, 0.3)), v, col, size, _rng.randf_range(1.5, 3.5))

func puff(p: Vector3, v: Vector3, kind: int, size: float, life: float) -> void:
	var i := _pn
	if _pn >= MAX_PUFFS:
		i = _rng.randi() % MAX_PUFFS
	else:
		_pn += 1
	_pp[i] = p
	_pv[i] = v
	_pl[i] = life
	_pmax[i] = life
	_ps[i] = size
	_pk[i] = kind

func explosion(p: Vector3, radius: float, big := false) -> void:
	var n := clampi(int(radius * 7.0), 6, 90)
	for i in n:
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 1), _rng.randf_range(-1, 1)).normalized()
		puff(p + d * radius * _rng.randf_range(0.0, 0.5), d * radius * _rng.randf_range(1.5, 4.0), 0, radius * _rng.randf_range(0.35, 0.7), _rng.randf_range(0.35, 0.8))
	for i in n:
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.2, 1), _rng.randf_range(-1, 1)).normalized()
		puff(p + d * radius * 0.6, d * radius * _rng.randf_range(0.4, 1.2) + Vector3(0, 1.5, 0), 1, radius * _rng.randf_range(0.4, 0.9), _rng.randf_range(1.8, 4.0))
	for i in mini(n, 30):
		var d := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.1, 1), _rng.randf_range(-1, 1)).normalized()
		puff(p, d * _rng.randf_range(10.0, 25.0), 3, 0.12, _rng.randf_range(0.3, 0.8))
	if radius >= 1.5:
		flash_light(p, radius * 3.0, 10.0 if big else 6.0, 0.3 if not big else 0.8)
	if radius >= 2.5:
		ring(p, radius * (5.0 if big else 2.6), 0.5 if not big else 1.2)

func dust(p: Vector3, area: Vector3, n: int) -> void:
	## Collapse dust: big grey cubes rolling outwards from a building footprint.
	for i in n:
		var o := Vector3(_rng.randf_range(-0.5, 0.5) * area.x, _rng.randf_range(0.0, 0.3) * area.y, _rng.randf_range(-0.5, 0.5) * area.z)
		var out := Vector3(o.x, 0, o.z).normalized() * _rng.randf_range(2.0, 7.0)
		puff(p + o, out + Vector3(0, _rng.randf_range(0.5, 3.0), 0), 2, _rng.randf_range(1.5, 4.0), _rng.randf_range(3.0, 6.5))

func flash_light(p: Vector3, rng: float, energy: float, dur: float) -> void:
	var l: OmniLight3D
	if _lights.size() >= 3:
		l = _lights.pop_front()
	else:
		l = OmniLight3D.new()
		l.shadow_enabled = false
		add_child(l)
	_lights.append(l)
	l.position = p
	l.omni_range = minf(rng, 28.0)
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = energy
	l.set_meta("t", dur)
	l.set_meta("d", dur)
	l.set_meta("e", energy)
	l.visible = true

func ring(p: Vector3, radius: float, dur: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 4
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 0.9, 0.7, 0.6)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = p
	add_child(mi)
	_rings.append([mi, 0.0, dur, radius, m])

# ---------------------------------------------------------------- simulation

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("fx", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_sim_debris(dt)
	_sim_puffs(dt)
	for l in _lights:
		if not l.visible:
			continue
		var t: float = l.get_meta("t") - dt
		l.set_meta("t", t)
		l.light_energy = maxf(t / l.get_meta("d"), 0.0) * l.get_meta("e")
		if t <= 0.0:
			l.visible = false
	for i in range(_rings.size() - 1, -1, -1):
		var r: Array = _rings[i]
		r[1] += dt
		var f: float = r[1] / r[2]
		var mi: MeshInstance3D = r[0]
		var s: float = r[3] * ease(f, 0.4)
		mi.scale = Vector3(s, maxf(s * 0.15, 0.2), s)
		r[4].albedo_color.a = 0.6 * (1.0 - f)
		if f >= 1.0:
			mi.queue_free()
			_rings.remove_at(i)

func _sim_debris(dt: float) -> void:
	var g := Vector3(0, -22.0, 0)
	var i := 0
	var swapped := -1
	while i < _dn:
		_dl[i] -= dt
		if _dl[i] <= 0.0:
			_dn -= 1
			_dp[i] = _dp[_dn]; _dv[i] = _dv[_dn]; _dr[i] = _dr[_dn]; _da[i] = _da[_dn]
			_dl[i] = _dl[_dn]; _ds[i] = _ds[_dn]; _dc[i] = _dc[_dn]; _drest[i] = _drest[_dn]
			swapped = i
			continue
		if _drest[i] == 1 and _dl[i] > 0.5 and i != swapped:
			i += 1
			continue   # resting and not shrinking yet: transform unchanged
		if _drest[i] == 0:
			var v := _dv[i] + g * dt
			var p := _dp[i]
			var np := p + v * dt
			if world.is_solid_at(np):
				# bounce off the face we entered through
				if not world.is_solid_at(Vector3(p.x, np.y, p.z)):
					np = Vector3(np.x, p.y, np.z)
					v.x *= -0.3; v.z *= -0.3
				elif v.y < 0.0:
					np = Vector3(np.x, p.y, np.z)
					v.y *= -0.25
					v.x *= 0.55
					v.z *= 0.55
					_dr[i] *= 0.5
					if v.length_squared() < 1.0:
						_drest[i] = 1
				else:
					v *= -0.2
					np = p
				if world.is_solid_at(np):
					np = p
			if np.y < Vox.WATER_Y * Vox.VS and world.in_water(np):
				v *= 0.9
				_dl[i] = minf(_dl[i], 0.6)
			_dp[i] = np
			_dv[i] = v
			_da[i] += _dr[i].length() * dt
		var s := _ds[i] * clampf(_dl[i] * 2.0, 0.0, 1.0)
		var ax := _dr[i]
		var basis := Basis(ax.normalized(), _da[i]).scaled(Vector3(s, s, s)) if ax.length_squared() > 0.001 else Basis.from_scale(Vector3(s, s, s))
		MMBuf.put(_dbuf, i * 16, Transform3D(basis, _dp[i]))
		MMBuf.put4(_dbuf, i * 16 + 12, _dc[i])
		i += 1
	_deb_mm.buffer = _dbuf
	_deb_mm.visible_instance_count = _dn

const FIRE_COLS := [Color(1.0, 0.95, 0.5, 1.6), Color(1.0, 0.55, 0.12, 1.0), Color(0.45, 0.2, 0.1, 0.2)]

func _sim_puffs(dt: float) -> void:
	var i := 0
	while i < _pn:
		_pl[i] -= dt
		if _pl[i] <= 0.0:
			_pn -= 1
			_pp[i] = _pp[_pn]; _pv[i] = _pv[_pn]; _pl[i] = _pl[_pn]; _pmax[i] = _pmax[_pn]; _ps[i] = _ps[_pn]; _pk[i] = _pk[_pn]
			continue
		var k := _pk[i]
		var f := 1.0 - _pl[i] / _pmax[i]
		var v := _pv[i]
		match k:
			0: v *= 1.0 - 4.0 * dt; v.y += 3.0 * dt
			1: v *= 1.0 - 1.5 * dt; v.y += 1.2 * dt
			2: v *= 1.0 - 1.2 * dt; v.y += 0.3 * dt
			3: v.y -= 20.0 * dt
			4: v *= 1.0 - 2.0 * dt; v.y += 0.8 * dt
		_pv[i] = v
		_pp[i] += v * dt
		var s: float
		var col: Color
		match k:
			0:
				s = _ps[i] * (0.6 + f * 1.2) * (1.0 - f * f)
				col = FIRE_COLS[0].lerp(FIRE_COLS[1], minf(f * 2.0, 1.0)) if f < 0.5 else FIRE_COLS[1].lerp(FIRE_COLS[2], (f - 0.5) * 2.0)
			1:
				s = _ps[i] * (0.5 + f * 1.4) * (1.0 - f * f * f)
				var g := lerpf(0.32, 0.55, f)
				col = Color(g, g, g * 1.02, 0.0)
			2:
				s = _ps[i] * (0.6 + f) * (1.0 - f * f)
				col = Color(0.62, 0.58, 0.52, 0.0)
			4:
				s = _ps[i] * (0.7 + f * 0.6) * (1.0 - f * f)
				col = Color(0.35, 1.0, 0.45, 1.2)
			_:
				s = _ps[i] * (1.0 - f)
				col = Color(1.0, 0.8, 0.3, 3.0)
		MMBuf.put(_pbuf, i * 16, Transform3D(Basis.from_scale(Vector3(s, s, s)).rotated(Vector3.UP, f * 2.0 + i), _pp[i]))
		MMBuf.put4(_pbuf, i * 16 + 12, col)
		i += 1
	_puff_mm.buffer = _pbuf
	_puff_mm.visible_instance_count = _pn
