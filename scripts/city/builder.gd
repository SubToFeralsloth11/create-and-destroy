class_name CityBuilder
extends RefCounted
## Collects the city as a list of primitives ("prims"). Chunks are rasterised
## lazily from these prims, so the whole 1 km city costs only a few MB.
##
## All coordinates are voxel integers. Boxes are given as origin + size
## (x, y, z, w, h, d); y is up. Later prims overwrite earlier ones.

const STRIDE := 11 # x0 y0 z0 x1 y1 z1 c c2 pattern param building

var prims := PackedInt32Array()
var count := 0
var buildings: Array[Dictionary] = []
var cur_building := 0
var spawns: Array[Dictionary] = []
var road_x: Array[Vector3i] = []   # north-south roads: (x, z_from, z_to)
var road_z: Array[Vector3i] = []   # east-west roads: (z, x_from, x_to)
var blocks: Array[Dictionary] = [] # {rect: Rect2i, district: String, landmark: String}
var player_spawn := Vector3(2048, Vox.WALK, 2048)
var water_x := 4000 # sea starts here (x >= water_x), surface at Vox.WATER_Y
var rng := RandomNumberGenerator.new()

# spatial index (CSR) built by finalize()
var cell_start := PackedInt32Array()
var cell_items := PackedInt32Array()
var cell_top := PackedInt32Array()

const RW := 52       # road strip width (sidewalk + asphalt + sidewalk)
const SW := 10       # sidewalk width
const LANE_A := 18   # lane centre offsets inside the strip
const LANE_B := 34

# ---------------------------------------------------------------- prims

func prim(shape: int, fill: int, x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2 := 0, param := 0) -> void:
	if w <= 0 or h <= 0 or d <= 0:
		return
	var x0 := maxi(x, 0)
	var y0 := maxi(y, 0)
	var z0 := maxi(z, 0)
	var x1 := mini(x + w, Vox.WX)
	var y1 := mini(y + h, Vox.WY)
	var z1 := mini(z + d, Vox.WZ)
	if x1 <= x0 or y1 <= y0 or z1 <= z0:
		return
	# Shapes depend on the unclipped box only for curved prims near the world
	# edge; nothing important is placed there, so clipping is fine.
	prims.append_array([x0, y0, z0, x1, y1, z1, c, c2, shape | (fill << 4), param, cur_building])
	count += 1

func box(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_BOX, Vox.F_SOLID, x, y, z, w, h, d, c)

func air(x: int, y: int, z: int, w: int, h: int, d: int) -> void:
	prim(Vox.SH_BOX, Vox.F_AIR, x, y, z, w, h, d, 0)

func cyl(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_CYL_Y, Vox.F_SOLID, x, y, z, w, h, d, c)

func cyl_air(x: int, y: int, z: int, w: int, h: int, d: int) -> void:
	prim(Vox.SH_CYL_Y, Vox.F_AIR, x, y, z, w, h, d, 0)

func cyl_x(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_CYL_X, Vox.F_SOLID, x, y, z, w, h, d, c)

func cyl_z(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_CYL_Z, Vox.F_SOLID, x, y, z, w, h, d, c)

func ell(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_ELL, Vox.F_SOLID, x, y, z, w, h, d, c)

func ell_noise(x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2: int, chance256: int) -> void:
	prim(Vox.SH_ELL, Vox.F_NOISE, x, y, z, w, h, d, c, c2, chance256)

func gable_x(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	## Pitched roof, ridge along x. Height is capped by h; slope is 1:1.
	prim(Vox.SH_GABLE_X, Vox.F_SOLID, x, y, z, w, h, d, c)

func gable_z(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_GABLE_Z, Vox.F_SOLID, x, y, z, w, h, d, c)

func hip(x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_HIP, Vox.F_SOLID, x, y, z, w, h, d, c)

func wedge(dir: String, x: int, y: int, z: int, w: int, h: int, d: int, c: int) -> void:
	## Ramp rising towards dir ("+x", "-x", "+z", "-z").
	var s: int = {"+x": Vox.SH_WEDGE_PX, "-x": Vox.SH_WEDGE_NX, "+z": Vox.SH_WEDGE_PZ, "-z": Vox.SH_WEDGE_NZ}[dir]
	prim(s, Vox.F_SOLID, x, y, z, w, h, d, c)

func noise(x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2: int, chance256: int) -> void:
	prim(Vox.SH_BOX, Vox.F_NOISE, x, y, z, w, h, d, c, c2, chance256)

func bands(x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2: int, a: int, b: int) -> void:
	## Horizontal bands: a rows of c then b rows of c2, from y upwards.
	prim(Vox.SH_BOX, Vox.F_BANDS, x, y, z, w, h, d, c, c2, Vox.bands_param(a, b))

func stripes(x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2: int, width: int) -> void:
	## Vertical stripes alternating every `width` voxels along x+z (awnings, barriers).
	prim(Vox.SH_BOX, Vox.F_STRIPES, x, y, z, w, h, d, c, c2, maxi(width, 1))

func checker(x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2: int, cell: int) -> void:
	prim(Vox.SH_BOX, Vox.F_CHECK, x, y, z, w, h, d, c, c2, maxi(cell, 1))

func hazard(x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2: int, width: int) -> void:
	## Diagonal stripes.
	prim(Vox.SH_BOX, Vox.F_HAZARD, x, y, z, w, h, d, c, c2, maxi(width, 1))

func facade(x: int, y: int, z: int, w: int, h: int, d: int, wall: int, glass: int, param: int) -> void:
	## Solid box whose outer 2-voxel shell gets a window grid (see Vox.facade_param).
	prim(Vox.SH_BOX, Vox.F_FACADE, x, y, z, w, h, d, wall, glass, param)

func shell(x: int, y: int, z: int, w: int, h: int, d: int, wall: int, glass: int, floor_c: int,
		floor_h := 12, spacing := 6, win_w := 3, sill := 4, win_h := 5, lit := 5) -> void:
	## A hollow, floored building block with windows: facade, carved interior, slabs.
	facade(x, y, z, w, h, d, wall, glass, Vox.facade_param(floor_h, spacing, win_w, sill, win_h, lit))
	if w > 6 and d > 6 and h > 3:
		air(x + 2, y + 1, z + 2, w - 4, h - 2, d - 4)
		var fy := y + floor_h
		while fy < y + h - 2:
			box(x + 2, fy, z + 2, w - 4, 1, d - 4, floor_c)
			fy += floor_h
		box(x + 2, y, z + 2, w - 4, 1, d - 4, floor_c)

# ---------------------------------------------------------------- buildings & spawns

func begin_building(kind: String, label: String) -> int:
	## Every prim until end_building() belongs to this building. Buildings can
	## collapse once their base is damaged enough, so only group things that
	## stand on their own (one tower, one house, one hangar...).
	buildings.append({"id": buildings.size() + 1, "kind": kind, "label": label, "p0": count, "p1": count})
	cur_building = buildings.size()
	return cur_building

func end_building() -> void:
	if cur_building == 0:
		return
	var b: Dictionary = buildings[cur_building - 1]
	b.p1 = count
	var mn := Vector3i(1 << 30, 1 << 30, 1 << 30)
	var mx := Vector3i(-1, -1, -1)
	for i in range(b.p0, b.p1):
		var o := i * STRIDE
		if (prims[o + 8] >> 4) == Vox.F_AIR:
			continue
		mn = Vector3i(mini(mn.x, prims[o]), mini(mn.y, prims[o + 1]), mini(mn.z, prims[o + 2]))
		mx = Vector3i(maxi(mx.x, prims[o + 3]), maxi(mx.y, prims[o + 4]), maxi(mx.z, prims[o + 5]))
	b.min = mn
	b.max = mx
	cur_building = 0
	if mx.x < 0:
		buildings.pop_back()

func spawn(type: String, pos: Vector3, yaw := 0.0, extra := {}) -> void:
	## pos is in voxel units (float). Types used by the game: "plane", "jet",
	## "heli", "car", "bus", "truck", "boat", "tank", "npc_zone" (extra.rect).
	var d := {"type": type, "pos": pos, "yaw": yaw}
	d.merge(extra)
	spawns.append(d)

# ---------------------------------------------------------------- props

func tree(x: int, y: int, z: int, kind := -1) -> void:
	## x,z = trunk centre. kind 0 round, 1 pine, 2 tall poplar, 3 palm, 4 bush.
	if kind < 0:
		kind = rng.randi_range(0, 2)
	match kind:
		0:
			var th := rng.randi_range(8, 12)
			box(x - 1, y, z - 1, 2, th, 2, Pal.TRUNK)
			var r := rng.randi_range(5, 7)
			ell_noise(x - r, y + th - 2, z - r, r * 2, r * 2 - 1, r * 2, Pal.LEAF, Pal.LEAF_D, 70)
		1:
			box(x - 1, y, z - 1, 2, 6, 2, Pal.TRUNK)
			var ly := y + 4
			var r := 6
			while r > 0:
				box(x - r, ly, z - r, r * 2, 3, r * 2, Pal.FOREST if r % 2 == 0 else Pal.LEAF_D)
				ly += 3
				r -= 2
			box(x - 1, ly, z - 1, 2, 3, 2, Pal.FOREST)
		2:
			box(x - 1, y, z - 1, 2, 5, 2, Pal.TRUNK)
			ell_noise(x - 3, y + 4, z - 3, 6, 18, 6, Pal.LEAF_D, Pal.LEAF, 60)
		3:
			var th := 18
			var lean := rng.randi_range(-2, 2)
			for i in 6:
				box(x - 1 + (lean * i) / 5, y + i * 3, z - 1, 2, 3, 2, Pal.TRUNK if i % 2 == 0 else Pal.WOOD_D)
			var tx := x + lean
			var ty := y + th
			box(tx - 7, ty, z - 1, 14, 1, 2, Pal.LEAF)
			box(tx - 1, ty, z - 7, 2, 1, 14, Pal.LEAF)
			box(tx - 2, ty, z - 2, 4, 2, 4, Pal.LEAF_D)
			box(tx - 7, ty - 1, z - 1, 2, 1, 2, Pal.LEAF)
			box(tx + 5, ty - 1, z - 1, 2, 1, 2, Pal.LEAF)
			box(tx - 1, ty - 1, z - 7, 2, 1, 2, Pal.LEAF)
			box(tx - 1, ty - 1, z + 5, 2, 1, 2, Pal.LEAF)
		_:
			ell_noise(x - 3, y, z - 3, 6, 4, 6, Pal.LEAF, Pal.FLOWER_R if rng.randf() < 0.4 else Pal.LEAF_D, 40)

func lamp(x: int, y: int, z: int, arm_dir := Vector2i(1, 0)) -> void:
	## Street lamp, 6 m tall, arm reaching towards arm_dir.
	box(x, y, z, 1, 24, 1, Pal.METAL_D)
	box(x - 1, y, z - 1, 3, 2, 3, Pal.METAL_D)
	var ax := x + arm_dir.x * 4
	var az := z + arm_dir.y * 4
	box(mini(x, ax), y + 23, mini(z, az), absi(arm_dir.x) * 4 + 1, 1, absi(arm_dir.y) * 4 + 1, Pal.METAL_D)
	box(ax - 1, y + 22, az - 1, 3, 1, 3, Pal.LAMP)

func traffic_light(x: int, y: int, z: int) -> void:
	box(x, y, z, 1, 14, 1, Pal.CHARCOAL)
	box(x - 1, y + 14, z - 1, 3, 6, 3, Pal.BLACK)
	box(x - 1, y + 18, z - 1, 3, 1, 3, Pal.NEON_R)
	box(x - 1, y + 16, z - 1, 3, 1, 3, Pal.NEON_Y)
	box(x - 1, y + 14, z - 1, 3, 1, 3, Pal.NEON_G)

func bench(x: int, y: int, z: int, along_x := true) -> void:
	var w := 8 if along_x else 3
	var d := 3 if along_x else 8
	box(x, y + 2, z, w, 1, d, Pal.WOOD)
	box(x, y, z, 1, 2, 1, Pal.METAL_D)
	box(x + w - 1, y, z + d - 1, 1, 2, 1, Pal.METAL_D)
	box(x + w - 1, y, z, 1, 2, 1, Pal.METAL_D)
	box(x, y, z + d - 1, 1, 2, 1, Pal.METAL_D)
	if along_x:
		box(x, y + 3, z + d - 1, w, 2, 1, Pal.WOOD)
	else:
		box(x + w - 1, y + 3, z, 1, 2, d, Pal.WOOD)

func hydrant(x: int, y: int, z: int) -> void:
	box(x, y, z, 2, 3, 2, Pal.RED)
	box(x - 1, y + 1, z, 4, 1, 2, Pal.RED)
	box(x, y + 3, z, 2, 1, 2, Pal.YELLOW)

func bin(x: int, y: int, z: int) -> void:
	box(x, y, z, 2, 4, 2, Pal.FOREST)
	box(x, y + 4, z, 2, 1, 2, Pal.METAL_D)

func fence(x: int, y: int, z: int, length: int, along_x: bool, c := Pal.WHITE, h := 4) -> void:
	if along_x:
		box(x, y + h - 1, z, length, 1, 1, c)
		box(x, y + 1, z, length, 1, 1, c)
		var i := 0
		while i < length:
			box(x + i, y, z, 1, h, 1, c)
			i += 3
	else:
		box(x, y + h - 1, z, 1, 1, length, c)
		box(x, y + 1, z, 1, 1, length, c)
		var i := 0
		while i < length:
			box(x, y, z + i, 1, h, 1, c)
			i += 3

func flowerbed(x: int, y: int, z: int, w: int, d: int) -> void:
	box(x, y, z, w, 2, d, Pal.BRICK_D)
	noise(x + 1, y + 1, z + 1, w - 2, 1, d - 2, Pal.DIRT, Pal.FLOWER_R, 40)
	noise(x + 1, y + 2, z + 1, w - 2, 1, d - 2, Pal.AIR, Pal.LEAF, 120)

# ---------------------------------------------------------------- text

const FONT := {
	"A": ["010", "101", "111", "101", "101"], "B": ["110", "101", "110", "101", "110"],
	"C": ["011", "100", "100", "100", "011"], "D": ["110", "101", "101", "101", "110"],
	"E": ["111", "100", "110", "100", "111"], "F": ["111", "100", "110", "100", "100"],
	"G": ["011", "100", "101", "101", "011"], "H": ["101", "101", "111", "101", "101"],
	"I": ["111", "010", "010", "010", "111"], "J": ["001", "001", "001", "101", "010"],
	"K": ["101", "101", "110", "101", "101"], "L": ["100", "100", "100", "100", "111"],
	"M": ["101", "111", "111", "101", "101"], "N": ["110", "101", "101", "101", "101"],
	"O": ["010", "101", "101", "101", "010"], "P": ["110", "101", "110", "100", "100"],
	"Q": ["010", "101", "101", "110", "011"], "R": ["110", "101", "110", "101", "101"],
	"S": ["011", "100", "010", "001", "110"], "T": ["111", "010", "010", "010", "010"],
	"U": ["101", "101", "101", "101", "111"], "V": ["101", "101", "101", "101", "010"],
	"W": ["101", "101", "111", "111", "101"], "X": ["101", "101", "010", "101", "101"],
	"Y": ["101", "101", "010", "010", "010"], "Z": ["111", "001", "010", "100", "111"],
	"0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"],
	"2": ["110", "001", "010", "100", "111"], "3": ["110", "001", "010", "001", "110"],
	"4": ["101", "101", "111", "001", "001"], "5": ["111", "100", "110", "001", "110"],
	"6": ["011", "100", "111", "101", "111"], "7": ["111", "001", "010", "010", "010"],
	"8": ["111", "101", "111", "101", "111"], "9": ["111", "101", "111", "001", "110"],
	"&": ["010", "101", "010", "101", "011"], "!": ["010", "010", "010", "000", "010"],
	"-": ["000", "000", "111", "000", "000"], ".": ["000", "000", "000", "000", "010"],
	"'": ["010", "010", "000", "000", "000"], "$": ["011", "110", "010", "011", "110"],
	"+": ["000", "010", "111", "010", "000"], " ": ["000", "000", "000", "000", "000"],
	"?": ["110", "001", "010", "000", "010"], "/": ["001", "001", "010", "100", "100"],
}

static func text_width(s: String, scale := 1) -> int:
	return maxi(s.length() * 4 - 1, 0) * scale

func text(x: int, y: int, z: int, s: String, c: int, facing: String, scale := 1, depth := 1) -> void:
	## Voxel letters 5*scale tall. (x, y, z) is the bottom-left corner as seen
	## by someone standing on the `facing` side ("+x", "-x", "+z", "-z"); the
	## letters occupy `depth` voxels behind that plane.
	var dir := Vector2i(1, 0)
	match facing:
		"+z": dir = Vector2i(1, 0)
		"-z": dir = Vector2i(-1, 0)
		"-x": dir = Vector2i(0, 1)
		"+x": dir = Vector2i(0, -1)
	var along_x := dir.x != 0
	var col := 0
	for ch in s.to_upper():
		var g: Array = FONT.get(ch, FONT["?"])
		for gy in 5:
			var row: String = g[4 - gy]
			for gx in 3:
				if row[gx] == "1":
					var o := (col + gx) * scale
					var px := x + dir.x * o
					var pz := z + dir.y * o
					if dir.x < 0:
						px -= scale - 1
					if dir.y < 0:
						pz -= scale - 1
					var dx := scale if along_x else depth
					var dz := depth if along_x else scale
					if facing == "+z":
						pz -= depth - 1
					elif facing == "+x":
						px -= depth - 1
					box(px, y + gy * scale, pz, dx, scale, dz, c)
		col += 4

func sign_board(x: int, y: int, z: int, s: String, bg: int, fg: int, facing: String, scale := 1) -> void:
	## Board with centred letters. (x,y,z) = bottom-left like text(); board is 1 voxel deep
	## and the letters sit one voxel in front of it.
	var tw := text_width(s, scale)
	var w := tw + 2 * scale + 2
	var h := 5 * scale + 2 * scale
	var dir: Vector2i = {"+z": Vector2i(1, 0), "-z": Vector2i(-1, 0), "-x": Vector2i(0, 1), "+x": Vector2i(0, -1)}[facing]
	var bx := x if dir.x >= 0 else x - w + 1
	var bz := z if dir.y >= 0 else z - w + 1
	var front: Vector2i = {"+z": Vector2i(0, 1), "-z": Vector2i(0, -1), "-x": Vector2i(-1, 0), "+x": Vector2i(1, 0)}[facing]
	if dir.x != 0:
		box(bx, y, z, w, h, 1, bg)
	else:
		box(x, y, bz, 1, h, w, bg)
	var o: int = scale + 1
	text(x + dir.x * o + front.x, y + scale, z + dir.y * o + front.y, s, fg, facing, scale, 1)

# ---------------------------------------------------------------- index

func finalize() -> void:
	## Builds the per-cell prim index used by chunk rasterisation.
	var nc := Vox.CELLS * Vox.CELLS
	var counts := PackedInt32Array()
	counts.resize(nc + 1)
	cell_top = PackedInt32Array()
	cell_top.resize(nc)
	for i in count:
		var o := i * STRIDE
		var cx0 := prims[o] >> 7
		var cz0 := prims[o + 2] >> 7
		var cx1 := (prims[o + 3] - 1) >> 7
		var cz1 := (prims[o + 5] - 1) >> 7
		var top := prims[o + 4]
		var is_air := (prims[o + 8] >> 4) == Vox.F_AIR
		for cz in range(cz0, cz1 + 1):
			for cx in range(cx0, cx1 + 1):
				var c := cx + cz * Vox.CELLS
				counts[c] += 1
				if not is_air and top > cell_top[c]:
					cell_top[c] = top
	cell_start = PackedInt32Array()
	cell_start.resize(nc + 1)
	var acc := 0
	for c in nc:
		cell_start[c] = acc
		acc += counts[c]
	cell_start[nc] = acc
	cell_items = PackedInt32Array()
	cell_items.resize(acc)
	var fillp := cell_start.duplicate()
	for i in count:
		var o := i * STRIDE
		var cx0 := prims[o] >> 7
		var cz0 := prims[o + 2] >> 7
		var cx1 := (prims[o + 3] - 1) >> 7
		var cz1 := (prims[o + 5] - 1) >> 7
		for cz in range(cz0, cz1 + 1):
			for cx in range(cx0, cx1 + 1):
				var c := cx + cz * Vox.CELLS
				cell_items[fillp[c]] = i
				fillp[c] += 1
