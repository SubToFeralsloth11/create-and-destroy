class_name VehicleModels
## Voxel vehicle models (0.25 m voxels, front = +z, origin = ground centre).
## Returns {"body": Mesh, "wheel": Mesh, "wheels": [Vector3...], "size": Vector3, "rotor": Mesh?, "turret": Mesh?}

const S := 0.25
static var _cache := {}

static func get_model(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var m: Dictionary
	match kind:
		"hatchback": m = _car(13, 8, false, [])
		"sedan": m = _car(15, 8, false, [])
		"taxi": m = _car(15, 8, false, [[3, 8, 6, 2, 1, 3, Pal.NEON_Y]])
		"police": m = _car(15, 8, false, [[2, 8, 7, 2, 1, 2, Pal.NEON_R], [4, 8, 7, 2, 1, 2, Pal.NEON_B]])
		"sports": m = _car(15, 8, true, [[0, 6, 0, 8, 1, 2, Pal.BLACK], [1, 5, 1, 1, 1, 1, Pal.BLACK], [6, 5, 1, 1, 1, 1, Pal.BLACK]])
		"van": m = _van()
		"bus": m = _bus()
		"truck": m = _truck()
		"monster": m = _monster()
		"tank": m = _tank()
		"plane": m = _plane()
		"jet": m = _jet()
		"heli": m = _heli()
		"boat": m = _boat()
		_: m = _car(19, 8, false, [])
	_cache[kind] = m
	return m

static func _wheel(r: int, w: int) -> Mesh:
	var d := r * 2
	var boxes := [[0, 1, 0, w, d - 2, d, "tyre"], [0, 0, 1, w, d, d - 2, "tyre"], [0, r - 1, r - 1, w, 2, 2, Pal.METAL]]
	return ModelKit.build(boxes, S, Vector3(w * 0.5, r, r))

static func _car(len: int, width: int, low: bool, extra: Array) -> Dictionary:
	## Chunky toy-like proportions: tall body, short wheelbase.
	var hc := 2 if low else 3
	var cab0 := 2 if len < 14 else 3
	var cab1 := len - (3 if low else 5)
	var b := [
		[0, 1, 0, width, 3, len, "paint"],
		[0, 1, len - 1, width, 1, 1, Pal.CHARCOAL],
		[0, 1, 0, width, 1, 1, Pal.CHARCOAL],
		[1, 4, cab0, width - 2, hc, cab1 - cab0, "paint"],
		[1, 4 + hc - 2 if not low else 4, cab0, width - 2, 1, cab1 - cab0, "glass"],
		[1, 4, cab1 - 1, width - 2, hc - 1 if hc > 2 else 1, 1, "glass"],
		[1, 3, len - 1, 2, 1, 1, "light"],
		[width - 3, 3, len - 1, 2, 1, 1, "light"],
		[1, 3, 0, 2, 1, 1, "tail"],
		[width - 3, 3, 0, 2, 1, 1, "tail"],
		[2, 2, len - 1, width - 4, 1, 1, Pal.CHARCOAL],
	]
	b.append_array(extra)
	var wz := 3.0 * S
	var wx := width * 0.5 * S
	return {
		"body": ModelKit.build(b, S, Vector3(width * 0.5, 0, len * 0.5)),
		"wheel": _wheel(2, 1),
		"wheels": [Vector3(-wx, 0.5, len * 0.5 * S - wz), Vector3(wx, 0.5, len * 0.5 * S - wz), Vector3(-wx, 0.5, -len * 0.5 * S + wz), Vector3(wx, 0.5, -len * 0.5 * S + wz)],
		"size": Vector3(width, 7, len) * S,
		"wheel_r": 0.5,
	}

static func _van() -> Dictionary:
	var b := [
		[0, 1, 0, 8, 8, 16, "paint"],
		[1, 6, 15, 6, 2, 1, "glass"],
		[0, 6, 11, 8, 2, 4, "glass"],
		[1, 3, 15, 2, 1, 1, "light"], [5, 3, 15, 2, 1, 1, "light"],
		[1, 3, 0, 2, 1, 1, "tail"], [5, 3, 0, 2, 1, 1, "tail"],
		[0, 1, 15, 8, 1, 1, Pal.CHARCOAL],
	]
	return {"body": ModelKit.build(b, S, Vector3(4, 0, 8)), "wheel": _wheel(2, 1),
		"wheels": [Vector3(-1.0, 0.5, 1.2), Vector3(1.0, 0.5, 1.2), Vector3(-1.0, 0.5, -1.2), Vector3(1.0, 0.5, -1.2)],
		"size": Vector3(8, 9, 16) * S, "wheel_r": 0.5}

static func _bus() -> Dictionary:
	var b := [
		[0, 1, 0, 10, 12, 36, "paint"],
		[0, 7, 2, 10, 3, 32, "glass"],
		[1, 4, 35, 8, 6, 1, "glass"],
		[0, 1, 0, 10, 2, 36, Pal.WHITE],
		[1, 2, 35, 2, 1, 1, "light"], [7, 2, 35, 2, 1, 1, "light"],
		[1, 3, 0, 2, 2, 1, "tail"], [7, 3, 0, 2, 2, 1, "tail"],
		[2, 13, 8, 6, 1, 16, Pal.GREY],
	]
	return {"body": ModelKit.build(b, S, Vector3(5, 0, 18)), "wheel": _wheel(3, 2),
		"wheels": [Vector3(-1.2, 0.75, 3.0), Vector3(1.2, 0.75, 3.0), Vector3(-1.2, 0.75, -3.0), Vector3(1.2, 0.75, -3.0)],
		"size": Vector3(10, 13, 36) * S, "wheel_r": 0.75}

static func _truck() -> Dictionary:
	var b := [
		[0, 2, 30, 10, 9, 10, "paint"],
		[1, 6, 39, 8, 3, 1, "glass"],
		[0, 6, 31, 10, 2, 7, "glass"],
		[0, 2, 0, 10, 12, 29, Pal.WHITE],
		[0, 1, 0, 10, 1, 40, Pal.CHARCOAL],
		[1, 3, 39, 2, 1, 1, "light"], [7, 3, 39, 2, 1, 1, "light"],
		[1, 3, 0, 2, 1, 1, "tail"], [7, 3, 0, 2, 1, 1, "tail"],
	]
	return {"body": ModelKit.build(b, S, Vector3(5, 0, 20)), "wheel": _wheel(3, 2),
		"wheels": [Vector3(-1.2, 0.75, 3.6), Vector3(1.2, 0.75, 3.6), Vector3(-1.2, 0.75, -3.5), Vector3(1.2, 0.75, -3.5)],
		"size": Vector3(10, 14, 40) * S, "wheel_r": 0.75}

static func _monster() -> Dictionary:
	var b := [
		[0, 7, 0, 10, 3, 20, "paint"],
		[1, 10, 6, 8, 4, 9, "paint"],
		[1, 12, 6, 8, 1, 9, "glass"],
		[1, 10, 14, 8, 3, 1, "glass"],
		[2, 5, 2, 6, 2, 16, Pal.CHARCOAL],
		[1, 8, 19, 2, 1, 1, "light"], [7, 8, 19, 2, 1, 1, "light"],
		[2, 14, 8, 6, 1, 2, Pal.NEON_Y],
	]
	return {"body": ModelKit.build(b, S, Vector3(5, 0, 10)), "wheel": _wheel(5, 3),
		"wheels": [Vector3(-1.75, 1.25, 1.9), Vector3(1.75, 1.25, 1.9), Vector3(-1.75, 1.25, -1.9), Vector3(1.75, 1.25, -1.9)],
		"size": Vector3(14, 15, 20) * S, "wheel_r": 1.25}

static func _tank() -> Dictionary:
	var b := [
		[0, 1, 0, 14, 4, 26, Pal.OLIVE],
		[0, 0, 0, 3, 3, 26, Pal.CHARCOAL], [11, 0, 0, 3, 3, 26, Pal.CHARCOAL],
		[1, 5, 1, 12, 1, 24, Pal.FOREST],
		[2, 3, 25, 2, 1, 1, "light"], [10, 3, 25, 2, 1, 1, "light"],
	]
	var t := [
		[0, 0, 0, 10, 4, 12, Pal.OLIVE],
		[2, 4, 3, 4, 2, 4, Pal.FOREST],
		[4, 1, 12, 2, 2, 16, Pal.CHARCOAL],
	]
	return {"body": ModelKit.build(b, S, Vector3(7, 0, 13)), "turret": ModelKit.build(t, S, Vector3(5, 0, 6)),
		"wheel": _wheel(1, 1), "wheels": [Vector3(-1.4, 0.4, 2.2), Vector3(1.4, 0.4, 2.2), Vector3(-1.4, 0.4, -2.2), Vector3(1.4, 0.4, -2.2)],
		"size": Vector3(14, 10, 26) * S, "wheel_r": 0.45, "turret_y": 6 * S}

static func _plane() -> Dictionary:
	var b := [
		[0, 2, 0, 6, 6, 34, "paint"],
		[1, 6, 22, 4, 2, 6, "glass"],
		[-24, 5, 18, 54, 1, 7, Pal.WHITE],
		[-24, 5, 18, 3, 1, 7, Pal.NEON_R], [27, 5, 18, 3, 1, 7, Pal.NEON_G],
		[-9, 6, 0, 24, 1, 5, Pal.WHITE],
		[2, 7, 0, 2, 7, 5, "paint"],
		[1, 3, 34, 4, 4, 1, Pal.CHARCOAL],
		[2, 0, 24, 1, 2, 1, Pal.CHARCOAL], [3, 0, 24, 1, 2, 1, Pal.CHARCOAL],
		[0, 1, 22, 1, 2, 1, Pal.CHARCOAL], [5, 1, 22, 1, 2, 1, Pal.CHARCOAL],
	]
	var prop := [[-6, 0, 0, 13, 1, 1, Pal.CHARCOAL], [0, -6, 0, 1, 13, 1, Pal.CHARCOAL]]
	return {"body": ModelKit.build(b, S, Vector3(3, 0, 17)), "rotor": ModelKit.build(prop, S, Vector3(0.5, 0.5, 0.5)),
		"rotor_pos": Vector3(0, 5 * S, 18.2 * S), "rotor_axis": Vector3(0, 0, 1),
		"size": Vector3(54, 14, 35) * S, "wheel": null, "wheels": []}

static func _jet() -> Dictionary:
	var b := [
		[0, 3, 0, 12, 12, 96, "paint"],
		[0, 9, 4, 12, 2, 86, Pal.WHITE],
		[2, 11, 88, 8, 2, 4, "glass"],
		[0, 3, 0, 12, 3, 96, Pal.GREY_L],
		[-38, 5, 40, 88, 2, 14, Pal.GREY_L],
		[-30, 1, 44, 6, 5, 10, Pal.GREY], [36, 1, 44, 6, 5, 10, Pal.GREY],
		[-38, 5, 40, 3, 2, 3, Pal.NEON_R], [47, 5, 40, 3, 2, 3, Pal.NEON_G],
		[-14, 14, 0, 40, 2, 9, Pal.GREY_L],
		[5, 15, 0, 2, 18, 10, "paint"],
		[5, 0, 80, 2, 3, 2, Pal.CHARCOAL], [2, 0, 44, 2, 3, 2, Pal.CHARCOAL], [8, 0, 44, 2, 3, 2, Pal.CHARCOAL],
	]
	return {"body": ModelKit.build(b, S, Vector3(6, 0, 48)), "size": Vector3(88, 33, 96) * S, "wheel": null, "wheels": []}

static func _heli() -> Dictionary:
	var b := [
		[0, 2, 6, 8, 8, 14, "paint"],
		[1, 5, 19, 6, 4, 2, "glass"],
		[0, 6, 10, 8, 3, 8, "glass"],
		[3, 6, -14, 2, 2, 20, "paint"],
		[3, 8, -14, 2, 5, 3, "paint"],
		[-1, 0, 7, 1, 1, 12, Pal.CHARCOAL], [8, 0, 7, 1, 1, 12, Pal.CHARCOAL],
		[-1, 1, 9, 1, 1, 1, Pal.CHARCOAL], [8, 1, 9, 1, 1, 1, Pal.CHARCOAL], [-1, 1, 16, 1, 1, 1, Pal.CHARCOAL], [8, 1, 16, 1, 1, 1, Pal.CHARCOAL],
		[3, 10, 11, 2, 2, 2, Pal.METAL_D],
		[-2, 4, 12, 2, 2, 5, Pal.CHARCOAL], [8, 4, 12, 2, 2, 5, Pal.CHARCOAL],
	]
	var rotor := [[-22, 0, 0, 45, 1, 2, Pal.CHARCOAL], [0, 0, -22, 2, 1, 45, Pal.CHARCOAL]]
	return {"body": ModelKit.build(b, S, Vector3(4, 0, 8)), "rotor": ModelKit.build(rotor, S, Vector3(1, 0, 1)),
		"rotor_pos": Vector3(0, 12 * S, 4 * S), "rotor_axis": Vector3(0, 1, 0),
		"size": Vector3(10, 13, 36) * S, "wheel": null, "wheels": []}

static func _boat() -> Dictionary:
	var b := [
		[0, 0, 0, 10, 3, 28, "paint"],
		[1, 0, 28, 8, 3, 2, "paint"], [3, 0, 30, 4, 3, 2, "paint"],
		[0, 3, 0, 10, 1, 28, Pal.WHITE],
		[2, 4, 8, 6, 4, 8, Pal.WHITE],
		[2, 6, 15, 6, 2, 1, "glass"],
		[1, 4, 0, 8, 2, 2, Pal.CHARCOAL],
	]
	return {"body": ModelKit.build(b, S, Vector3(5, 1, 14)), "size": Vector3(10, 8, 32) * S, "wheel": null, "wheels": []}

const PAINTS := ["d83a34", "3a72d8", "3fae5a", "f4f4f0", "1d1d21", "8d9096", "ef8a2e", "8a4fd0", "2f8f8a", "f5cf3a", "7a2a35", "9fd4f0"]

static func random_paint(rng: RandomNumberGenerator) -> Color:
	return Color.html(PAINTS[rng.randi() % PAINTS.size()]).srgb_to_linear()

static func paint_for(kind: String, rng: RandomNumberGenerator) -> Color:
	match kind:
		"taxi": return Color.html("f5cf3a").srgb_to_linear()
		"police": return Color.html("f4f4f0").srgb_to_linear()
		"bus": return Color.html("ef8a2e").srgb_to_linear()
		"tank": return Color.html("7d8a3a").srgb_to_linear()
		"jet": return Color.html("3a72d8").srgb_to_linear()
		"heli": return Color.html("d83a34").srgb_to_linear()
	return random_paint(rng)
