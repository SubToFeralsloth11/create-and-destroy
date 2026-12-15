class_name CityLayout
## Lays out the whole city: ground, road grid, sidewalks, markings, street
## furniture, then hands every block to Archetypes / Landmarks.

const DOWNTOWN := Vector2(2000, 1800)

# name, target (x, z) in voxels, minimum block side
const LANDMARKS := [
	["city_hall", Vector2(2050, 1850), 170],
	["central_park", Vector2(2350, 1450), 200],
	["tv_tower", Vector2(1800, 1500), 150],
	["bank", Vector2(1900, 2050), 150],
	["hotel", Vector2(2250, 2150), 150],
	["museum", Vector2(2600, 1850), 170],
	["construction", Vector2(1650, 1900), 170],
	["stadium", Vector2(3050, 3150), 250],
	["hospital", Vector2(1350, 1200), 180],
	["police", Vector2(2450, 2450), 150],
	["fire_station", Vector2(1750, 2350), 150],
	["school", Vector2(900, 850), 180],
	["mall", Vector2(2750, 1100), 220],
	["cinema", Vector2(2150, 2700), 160],
	["church", Vector2(1150, 1900), 150],
	["power_plant", Vector2(3300, 3750), 230],
	["water_tower", Vector2(2900, 2800), 120],
	["gas_station", Vector2(1100, 2300), 150],
	["gas_station", Vector2(3100, 900), 150],
	["gas_station", Vector2(600, 1500), 150],
	["supermarket", Vector2(700, 2100), 180],
	["supermarket", Vector2(3300, 2300), 180],
	["car_dealer", Vector2(2700, 2850), 170],
	["parking_garage", Vector2(2350, 1900), 150],
	["skate_park", Vector2(1300, 650), 150],
	["fun_fair", Vector2(3450, 600), 200],
	["pocket_park", Vector2(500, 600), 120],
	["pocket_park", Vector2(1550, 2900), 120],
	["pocket_park", Vector2(2800, 2100), 120],
	["pocket_park", Vector2(3400, 1500), 120],
]

static func generate(seed: int) -> CityBuilder:
	var b := CityBuilder.new()
	b.rng.seed = seed
	var rng := b.rng
	# ---- grid lines (road strip start positions)
	var xs: Array[int] = []
	var x := 0
	while true:
		xs.append(x)
		var nx := x + CityBuilder.RW + _block_size(rng, x)
		if nx > 3700:
			break
		x = nx
	var harbor_x: int = xs[-1] + CityBuilder.RW
	var zs: Array[int] = []
	var z := 0
	while true:
		zs.append(z)
		var nz := z + CityBuilder.RW + _block_size(rng, z)
		if nz > Vox.WZ - CityBuilder.RW - 150:
			break
		z = nz
	zs.append(Vox.WZ - CityBuilder.RW)
	var ia := _nearest(xs, 1650)
	var ja := _nearest(zs, 2500)
	var airport := Rect2i(0, zs[ja] + CityBuilder.RW, xs[ia], Vox.WZ - zs[ja] - CityBuilder.RW)
	b.water_x = harbor_x + 150
	# ---- ground
	b.box(0, 0, 0, Vox.WX, 1, Vox.WZ, Pal.BEDROCK)
	b.box(0, 1, 0, Vox.WX, 13, Vox.WZ, Pal.DIRT)
	b.box(0, 14, 0, harbor_x, 2, Vox.WZ, Pal.ASPHALT)
	# ---- roads
	for i in xs.size():
		var z_to := Vox.WZ
		if i < ia:
			z_to = zs[ja] + CityBuilder.RW
		b.road_x.append(Vector3i(xs[i], 0, z_to))
	for j in zs.size():
		var x_from := 0
		if j > ja:
			x_from = xs[ia]
		b.road_z.append(Vector3i(zs[j], x_from, harbor_x))
	_markings(b, xs, zs)
	# ---- blocks
	for i in xs.size():
		for j in zs.size() - 1:
			var bx := xs[i] + CityBuilder.RW
			var bz := zs[j] + CityBuilder.RW
			var bw := (xs[i + 1] if i + 1 < xs.size() else harbor_x) - bx
			if i + 1 >= xs.size():
				break
			var bd := zs[j + 1] - bz
			var r := Rect2i(bx, bz, bw, bd)
			if airport.intersects(r):
				continue
			b.blocks.append({"rect": r, "district": _district(r, rng), "landmark": ""})
	_assign_landmarks(b)
	# ---- sidewalks, lots, contents
	for blk in b.blocks:
		var r: Rect2i = blk.rect
		_sidewalk(b, r)
		var lm: String = blk.landmark
		if lm != "":
			Landmarks.build(b, lm, r, rng)
		else:
			Archetypes.fill_block(b, r, blk.district, rng)
		_street_furniture(b, r, blk.district)
	Landmarks.airport(b, airport, rng)
	# ---- sea and harbour
	b.air(b.water_x, 6, 0, Vox.WX - b.water_x, 12, Vox.WZ)
	b.box(b.water_x, 1, 0, Vox.WX - b.water_x, 5, Vox.WZ, Pal.SEABED)
	Landmarks.harbor(b, Rect2i(harbor_x, 0, Vox.WX - harbor_x, Vox.WZ), rng)
	b.finalize()
	return b

static func _block_size(rng: RandomNumberGenerator, p: int) -> int:
	var d := absf(p - 2000.0)
	if d < 700:
		return [184, 216, 248, 280][rng.randi() % 4]
	return [168, 200, 232, 264, 296][rng.randi() % 5]

static func _nearest(a: Array[int], v: int) -> int:
	var best := 0
	for i in a.size():
		if absi(a[i] - v) < absi(a[best] - v):
			best = i
	return best

static func _district(r: Rect2i, rng: RandomNumberGenerator) -> String:
	var c := Vector2(r.get_center())
	var d := c.distance_to(DOWNTOWN) + rng.randf_range(-90, 90)
	if d < 560:
		return "downtown"
	if d < 1050:
		return "commercial"
	if c.x > 2500 and c.y > 2350:
		return "industrial"
	if c.x > 3350:
		return "waterfront"
	return "residential"

static func _assign_landmarks(b: CityBuilder) -> void:
	for lm in LANDMARKS:
		var target: Vector2 = lm[1]
		var best := -1
		var best_d := INF
		for i in b.blocks.size():
			var blk: Dictionary = b.blocks[i]
			var r: Rect2i = blk.rect
			if blk.landmark != "" or mini(r.size.x, r.size.y) < lm[2]:
				continue
			var d := Vector2(r.get_center()).distance_to(target)
			if d < best_d:
				best_d = d
				best = i
		if best >= 0:
			b.blocks[best].landmark = lm[0]

static func _sidewalk(b: CityBuilder, r: Rect2i) -> void:
	var s := CityBuilder.SW
	b.box(r.position.x - s, 14, r.position.y - s, r.size.x + 2 * s, 3, r.size.y + 2 * s, Pal.CURB)
	b.box(r.position.x - s + 1, 16, r.position.y - s + 1, r.size.x + 2 * s - 2, 1, r.size.y + 2 * s - 2, Pal.SIDEWALK)

static func _markings(b: CityBuilder, xs: Array[int], zs: Array[int]) -> void:
	var rw := CityBuilder.RW
	var sw := CityBuilder.SW
	for rx in b.road_x:
		var cx := rx.x + rw / 2
		var j := 0
		for zj in zs:
			if zj + rw >= rx.z:
				break
			var seg0 := zj + rw
			var seg1 := mini(zs[j + 1] if j + 1 < zs.size() else rx.z, rx.z)
			j += 1
			if seg1 - seg0 < 30:
				continue
			# dashed centre line + zebra crossings at both ends
			b.stripes(cx, 15, seg0 + 14, 1, 1, seg1 - seg0 - 28, Pal.LINE_Y, Pal.ASPHALT, 6)
			b.stripes(rx.x + sw, 15, seg0 + 2, rw - 2 * sw, 1, 8, Pal.LINE_W, Pal.ASPHALT, 3)
			b.stripes(rx.x + sw, 15, seg1 - 10, rw - 2 * sw, 1, 8, Pal.LINE_W, Pal.ASPHALT, 3)
	for rz in b.road_z:
		var cz := rz.x + rw / 2
		var i := 0
		for xi in xs:
			if xi < rz.y - rw:
				i += 1
				continue
			var seg0 := xi + rw
			var seg1 := mini(xs[i + 1] if i + 1 < xs.size() else rz.z, rz.z)
			i += 1
			if seg1 - seg0 < 30:
				continue
			b.stripes(seg0 + 14, 15, cz, seg1 - seg0 - 28, 1, 1, Pal.LINE_Y, Pal.ASPHALT, 6)
			b.stripes(seg0 + 2, 15, rz.x + sw, 8, 1, rw - 2 * sw, Pal.LINE_W, Pal.ASPHALT, 3)
			b.stripes(seg1 - 10, 15, rz.x + sw, 8, 1, rw - 2 * sw, Pal.LINE_W, Pal.ASPHALT, 3)

static func _street_furniture(b: CityBuilder, r: Rect2i, district: String) -> void:
	var rng := b.rng
	var s := CityBuilder.SW
	var y := Vox.WALK
	var x0 := r.position.x - s
	var z0 := r.position.y - s
	var x1 := r.end.x + s
	var z1 := r.end.y + s
	var trees := district != "industrial" and district != "downtown"
	# traffic lights on the four corners
	b.traffic_light(x0 + 2, y, z0 + 2)
	b.traffic_light(x1 - 3, y, z0 + 2)
	b.traffic_light(x0 + 2, y, z1 - 3)
	b.traffic_light(x1 - 3, y, z1 - 3)
	# lamps / trees / props along each side, 2 voxels in from the curb
	var sides := [
		[Vector2i(x0 + 16, z0 + 2), Vector2i(1, 0), r.size.x + 2 * s - 32, Vector2i(0, 1)],
		[Vector2i(x0 + 16, z1 - 3), Vector2i(1, 0), r.size.x + 2 * s - 32, Vector2i(0, -1)],
		[Vector2i(x0 + 2, z0 + 16), Vector2i(0, 1), r.size.y + 2 * s - 32, Vector2i(1, 0)],
		[Vector2i(x1 - 3, z0 + 16), Vector2i(0, 1), r.size.y + 2 * s - 32, Vector2i(-1, 0)],
	]
	for sd in sides:
		var p0: Vector2i = sd[0]
		var dir: Vector2i = sd[1]
		var n: int = sd[2]
		var t := 0
		var k := 0
		while t < n:
			var p := p0 + dir * t
			if k % 2 == 0:
				b.lamp(p.x, y, p.y, -sd[3])
			elif trees:
				var tp: Vector2i = p + sd[3] * 3
				b.box(tp.x - 2, y - 1, tp.y - 2, 4, 1, 4, Pal.DIRT)
				b.tree(tp.x, y, tp.y, 2 if district == "commercial" else 0)
			else:
				match rng.randi() % 3:
					0: b.hydrant(p.x, y, p.y)
					1: b.bin(p.x, y, p.y)
					_: b.bench(p.x - (4 if dir.x != 0 else 1), y, p.y + sd[3].y * 3, dir.x != 0)
			t += 22 + rng.randi() % 6
			k += 1
