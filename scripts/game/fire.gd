class_name Fire
extends Node
## Spreading fire. Wood, leaves, trunks and wooden roofs burn away block by
## block; grass burns to dirt. Burnt-out structures lose support and fall.

const MAX := 700

static var FLAMMABLE := {
	Pal.WOOD: 1.6, Pal.WOOD_D: 1.8, Pal.LEAF: 0.9, Pal.LEAF_D: 0.9, Pal.FOREST: 1.0, Pal.TRUNK: 2.2,
	Pal.ROOF_B: 2.0, Pal.FLOWER_R: 0.6, Pal.FLOWER_Y: 0.6, Pal.FLOWER_P: 0.6, Pal.GRASS: 0.7, Pal.GRASS2: 0.7,
	Pal.TAN: 2.4, Pal.OLIVE: 1.2,
}

var game: Node
var fires := {}            # packed voxel key -> seconds left
var _acc := 0.0
var _bbox_lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
var _bbox_hi := Vector3i(-1, -1, -1)
var _support_t := 0.0
var _burnt: Array[Vector3i] = []
var _snd: AudioStreamPlayer3D
var _rng := RandomNumberGenerator.new()

static func key(v: Vector3i) -> int:
	return v.x | (v.z << 12) | (v.y << 24)

static func unkey(k: int) -> Vector3i:
	return Vector3i(k & 4095, (k >> 24) & 1023, (k >> 12) & 4095)

func setup(g: Node) -> void:
	game = g

func burning() -> int:
	return fires.size()

func ignite(v: Vector3i) -> bool:
	if fires.size() >= MAX or fires.has(key(v)):
		return false
	var c: int = game.world.get_voxel(v.x, v.y, v.z)
	if not FLAMMABLE.has(c):
		return false
	fires[key(v)] = FLAMMABLE[c] * _rng.randf_range(0.6, 1.4)
	return true

func ignite_area(p: Vector3, r: float, tries: int) -> int:
	## Light flammable blocks around p (explosions, flamethrower, meteors).
	var n := 0
	for i in tries:
		var q := p + Vector3(_rng.randf_range(-r, r), _rng.randf_range(-r, r), _rng.randf_range(-r, r))
		if ignite(Vox.w2v(q)):
			n += 1
	return n

func _process(dt: float) -> void:
	if game.paused or fires.is_empty():
		if _snd and fires.is_empty():
			_snd.queue_free()
			_snd = null
		return
	_acc += dt
	if _acc < 0.1:
		return
	var step := _acc
	_acc = 0.0
	var w: VoxelWorld = game.world
	var done: Array[int] = []
	var spread: Array[Vector3i] = []
	var shown := 0
	var centre := Vector3.ZERO
	for k: int in fires:
		var left: float = fires[k] - step
		fires[k] = left
		var v := unkey(k)
		var wp := Vox.vc(v)
		centre += wp
		if shown < 40 and _rng.randf() < 0.35:
			shown += 1
			game.fx.puff(wp + Vector3(0, 0.2, 0), Vector3(_rng.randf_range(-0.4, 0.4), 2.5, _rng.randf_range(-0.4, 0.4)), 0, _rng.randf_range(0.25, 0.5), _rng.randf_range(0.3, 0.6))
			if _rng.randf() < 0.3:
				game.fx.puff(wp + Vector3(0, 0.8, 0), Vector3(0, 2.0, 0), 1, 0.6, 2.5)
		if left <= 0.0:
			done.append(k)
	for k in done:
		fires.erase(k)
		var v := unkey(k)
		var c := w.get_voxel(v.x, v.y, v.z)
		if c == Pal.GRASS or c == Pal.GRASS2:
			w.set_voxel(v.x, v.y, v.z, Pal.DIRT)
		elif c != 0:
			w.set_voxel(v.x, v.y, v.z, 0)
			_bbox_lo = Vector3i(mini(_bbox_lo.x, v.x), mini(_bbox_lo.y, v.y), mini(_bbox_lo.z, v.z))
			_bbox_hi = Vector3i(maxi(_bbox_hi.x, v.x), maxi(_bbox_hi.y, v.y), maxi(_bbox_hi.z, v.z))
			if _burnt.size() < 40:
				_burnt.append(v)
		game.chaos.award(3.0, Vox.vc(v))
		Save.stats.voxels += 1
		# spread to neighbours (upwards more eagerly, like real fire)
		for d in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1), Vector3i(0, 1, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0)]:
			if _rng.randf() < 0.55:
				spread.append(v + d)
		if _rng.randf() < 0.3:
			spread.append(v + Vector3i(_rng.randi_range(-2, 2), _rng.randi_range(0, 3), _rng.randi_range(-2, 2)))
	for v in spread:
		ignite(v)
	# sound + panic near the flames
	if not fires.is_empty():
		centre /= fires.size()
		if _snd == null:
			_snd = Sfx.loop_player("wind", game, 0.0)
			_snd.pitch_scale = 0.45
		_snd.global_position = centre
		if game.crowd:
			game.crowd.scare(centre, 18.0)
	# burnt-out wood may leave things hanging
	_support_t -= step
	if _support_t <= 0.0 and _bbox_hi.x >= 0:
		_support_t = 1.0
		var seeds := PackedInt32Array()
		for b in _burnt:
			for d in [Vector3i(0, 1, 0), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var s: Vector3i = b + d
				seeds.append_array([s.x, s.y, s.z])
		_burnt.clear()
		var pad := Vector3i(24, 24, 24)
		var mx := _bbox_hi + pad
		mx.y = maxi(mx.y, w.column_top(_bbox_lo - pad, _bbox_hi + pad) + 2)
		w.request_support(_bbox_lo - pad, mx, seeds)
		_bbox_lo = Vector3i(1 << 30, 1 << 30, 1 << 30)
		_bbox_hi = Vector3i(-1, -1, -1)
