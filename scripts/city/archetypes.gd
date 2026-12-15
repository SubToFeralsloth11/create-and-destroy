class_name Archetypes
## Fills ordinary city blocks: subdivides each block into lots that face a
## street, then builds one archetype per lot. Every archetype draws in its
## lot's local frame (CityFrame), so it works for all four street sides.

const Y := Vox.WALK

const WALLS_RES := [Pal.BRICK, Pal.BRICK_D, Pal.CREAM, Pal.BEIGE, Pal.TAN, Pal.PEACH, Pal.SALMON, Pal.MINT,
	Pal.SKY, Pal.LAVENDER, Pal.WHITE, Pal.TERRACOTTA, Pal.CONC_L, Pal.GREY_L, Pal.YELLOW]
const WALLS_SHOP := [Pal.BRICK, Pal.BRICK_D, Pal.CREAM, Pal.BEIGE, Pal.TAN, Pal.CONC_L, Pal.GREY_L, Pal.WHITE,
	Pal.TERRACOTTA, Pal.SALMON, Pal.SLATE, Pal.MAROON, Pal.PEACH, Pal.TEAL, Pal.OLIVE]
const WALLS_OFFICE := [Pal.CONC_L, Pal.CONC, Pal.GREY_L, Pal.WHITE, Pal.SLATE, Pal.CHARCOAL, Pal.NAVY, Pal.BEIGE, Pal.GREY]
const WALLS_GLASS := [Pal.GLASS_D, Pal.NAVY, Pal.CHARCOAL, Pal.SLATE, Pal.METAL_D, Pal.TEAL, Pal.BLACK]
const GLASSES := [Pal.GLASS, Pal.GLASS_D, Pal.GLASS_T, Pal.SKY]
const ROOFS := [Pal.ROOF_R, Pal.ROOF_G, Pal.ROOF_B, Pal.SLATE, Pal.TERRACOTTA, Pal.CHARCOAL, Pal.BRICK_D, Pal.NAVY, Pal.FOREST]
const TRIMS := [Pal.WHITE, Pal.CREAM, Pal.CONC_L, Pal.CONC_D, Pal.CHARCOAL, Pal.GOLD, Pal.WOOD_D]
const DOORS := [Pal.RED, Pal.NAVY, Pal.FOREST, Pal.WOOD_D, Pal.YELLOW, Pal.TEAL, Pal.BLACK, Pal.MAROON, Pal.BLUE]
const FOOD := ["PIZZA", "BURGERS", "CAFE", "SUSHI", "TACOS", "NOODLES", "THAI", "DELI", "BAR", "KEBAB", "DINER", "DONUTS", "ICE CREAM"]

## Cars parked per eligible bay; tuned so the whole city gets ~150 parked cars.
const CAR_RATE := 0.04

static func fill_block(b: CityBuilder, r: Rect2i, district: String, rng: RandomNumberGenerator) -> void:
	# blocks on the coast road (east edge touching the harbour strip) get seaside buildings
	if (district == "residential" or district == "commercial") and r.end.x + CityBuilder.RW >= b.water_x - 150 and rng.randf() < 0.75:
		district = "waterfront"
	match district:
		"downtown": _downtown(b, r, rng)
		"commercial": _commercial(b, r, rng)
		"residential": _residential(b, r, rng)
		"industrial": _industrial(b, r, rng)
		_: _waterfront(b, r, rng)

# ================================================================ lots

static func _split(total: int, lo: int, hi: int, rng: RandomNumberGenerator) -> Array[int]:
	## Random segment lengths in roughly [lo, hi] that sum to total.
	var n := maxi(1, int(round(float(total) / rng.randf_range(lo, hi))))
	while n > 1 and total / n < lo:
		n -= 1
	var out: Array[int] = []
	var left := total
	for i in n:
		var rem := n - i
		if rem == 1:
			out.append(left)
			break
		var s := int(float(left) / rem * rng.randf_range(0.8, 1.2))
		s = clampi(s, lo, maxi(left - lo * (rem - 1), lo))
		out.append(s)
		left -= s
	return out

static func _rows(r: Rect2i, lo: int, hi: int, rng: RandomNumberGenerator, split := 0.5) -> Array:
	## Two rows of lots back to back, each facing its own street. Returns [[Rect2i, face], ...].
	var lots := []
	var along_x := r.size.x >= r.size.y
	var long := r.size.x if along_x else r.size.y
	var short := r.size.y if along_x else r.size.x
	var d0 := int(short * split)
	for row in 2:
		var off := 0 if row == 0 else d0
		var d := d0 if row == 0 else short - d0
		var p := 0
		var segs := _split(long, lo, hi, rng)
		for s in segs:
			if along_x:
				lots.append([Rect2i(r.position.x + p, r.position.y + off, s, d), "-z" if row == 0 else "+z"])
			else:
				lots.append([Rect2i(r.position.x + off, r.position.y + p, d, s), "-x" if row == 0 else "+x"])
			p += s
	return lots

static func _strips(r: Rect2i, lo: int, hi: int, rng: RandomNumberGenerator) -> Array:
	## Full-depth strips across the block, each facing one of the two long streets.
	var lots := []
	var along_x := r.size.x >= r.size.y
	var p := 0
	for s in _split(r.size.x if along_x else r.size.y, lo, hi, rng):
		var face: String
		if along_x:
			face = "-z" if rng.randf() < 0.5 else "+z"
			lots.append([Rect2i(r.position.x + p, r.position.y, s, r.size.y), face])
		else:
			face = "-x" if rng.randf() < 0.5 else "+x"
			lots.append([Rect2i(r.position.x, r.position.y + p, r.size.x, s), face])
		p += s
	return lots

static func _quads(r: Rect2i, rng: RandomNumberGenerator) -> Array:
	## 1-4 big lots for downtown blocks.
	var lots := []
	var x := r.position.x
	var z := r.position.y
	var w := r.size.x
	var d := r.size.y
	var mode := rng.randi() % 10
	if w < 200 and d < 200:
		mode = mini(mode, 3) if rng.randf() < 0.5 else mode
	if mode < 3:
		lots.append([r, CityProps.pick(rng, ["-z", "+z", "-x", "+x"])])
	elif mode < 6:
		if w >= d:
			var s := int(w * rng.randf_range(0.42, 0.58))
			lots.append([Rect2i(x, z, s, d), "-x"])
			lots.append([Rect2i(x + s, z, w - s, d), "+x"])
		else:
			var s := int(d * rng.randf_range(0.42, 0.58))
			lots.append([Rect2i(x, z, w, s), "-z"])
			lots.append([Rect2i(x, z + s, w, d - s), "+z"])
	elif mode < 8:
		var sx := int(w * rng.randf_range(0.42, 0.58))
		var sz := int(d * rng.randf_range(0.42, 0.58))
		lots.append([Rect2i(x, z, sx, sz), "-z" if rng.randf() < 0.5 else "-x"])
		lots.append([Rect2i(x + sx, z, w - sx, sz), "-z" if rng.randf() < 0.5 else "+x"])
		lots.append([Rect2i(x, z + sz, sx, d - sz), "+z" if rng.randf() < 0.5 else "-x"])
		lots.append([Rect2i(x + sx, z + sz, w - sx, d - sz), "+z" if rng.randf() < 0.5 else "+x"])
	else:
		var sx := int(w * rng.randf_range(0.45, 0.6))
		var sz := int(d * 0.5)
		lots.append([Rect2i(x, z, sx, d), "-x"])
		lots.append([Rect2i(x + sx, z, w - sx, sz), "-z"])
		lots.append([Rect2i(x + sx, z + sz, w - sx, d - sz), "+z"])
	return lots

static func _frame(b: CityBuilder, lot: Array) -> CityFrame:
	return CityFrame.new(b, lot[0], lot[1])

# ================================================================ districts

static func _downtown(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.CONC_L)
	var t := clampf(1.0 - Vector2(r.get_center()).distance_to(CityLayout.DOWNTOWN) / 650.0, 0.0, 1.0)
	var lots := _quads(r, rng)
	var plaza_done := false
	for lot in lots:
		var f := _frame(b, lot)
		if lots.size() >= 3 and not plaza_done and rng.randf() < 0.25:
			plaza_done = true
			plaza(f, rng)
			continue
		var k := rng.randi() % 9
		if mini(f.W, f.D) < 110:
			k = [0, 1, 4, 7, 8, 8][rng.randi() % 6]
		match k:
			0: glass_tower(f, rng, t)
			1: deco_tower(f, rng, t)
			2:
				if f.W >= 150:
					twin_towers(f, rng, t)
				else:
					glass_tower(f, rng, t)
			3: cyl_tower(f, rng, t)
			4: office_slab(f, rng, t)
			5: podium_tower(f, rng, t)
			6: pyramid_tower(f, rng, t)
			7: condo_tower(f, rng, t)
			_: wedge_tower(f, rng, t)

static func _commercial(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.SIDEWALK)
	var lots := _rows(r, 50, 110, rng, rng.randf_range(0.42, 0.58))
	for lot in lots:
		var f := _frame(b, lot)
		var k := rng.randi() % 20
		if f.W < 60:
			k = [0, 0, 0, 1, 1, 9, 10][rng.randi() % 7]
		match k:
			0, 1, 2, 3, 4, 5: shop_block(f, rng)
			6, 7: restaurant(f, rng)
			8: diner(f, rng)
			9, 10: office_mid(f, rng)
			11, 12:
				if f.W >= 70:
					strip_mall(f, rng)
				else:
					shop_block(f, rng)
			13: drive_thru(f, rng)
			14: arcade(f, rng)
			15, 16: hotel_small(f, rng)
			17: market_hall(f, rng)
			_: apartments(f, rng, true)

static func _residential(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.GRASS)
	var along_x := r.size.x >= r.size.y
	var long := r.size.x if along_x else r.size.y
	var short := r.size.y if along_x else r.size.x
	var d0 := short / 2
	for row in 2:
		var off := 0 if row == 0 else d0
		var d := d0 if row == 0 else short - d0
		var segs := _split(long, 36, 58, rng)
		var p := 0
		var i := 0
		while i < segs.size():
			var span := 1
			var kind := ""
			var roll := rng.randf()
			if roll < 0.10 and i + 2 < segs.size():
				span = 3
				kind = "townhouses"
			elif roll < 0.17 and i + 1 < segs.size():
				span = 2
				kind = "apartments"
			elif roll < 0.21:
				kind = "park"
			var s := 0
			for k in span:
				s += segs[i + k]
			var rect: Rect2i
			var face: String
			if along_x:
				rect = Rect2i(r.position.x + p, r.position.y + off, s, d)
				face = "-z" if row == 0 else "+z"
			else:
				rect = Rect2i(r.position.x + off, r.position.y + p, d, s)
				face = "-x" if row == 0 else "+x"
			var f := CityFrame.new(b, rect, face)
			match kind:
				"townhouses": townhouses(f, rng)
				"apartments": apartments(f, rng, false)
				"park": park_lot(f, rng)
				_: house(f, rng, rng.randi() % 7)
			p += s
			i += span

static func _industrial(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.CONC)
	var lots := _strips(r, 60, 130, rng)
	for lot in lots:
		var f := _frame(b, lot)
		if not b.has_meta("bus_depot") and f.W >= 80:
			b.set_meta("bus_depot", true)
			bus_depot(f, rng)
			continue
		match rng.randi() % 8:
			0, 1: warehouse(f, rng)
			2: factory(f, rng)
			3: container_yard(f, rng)
			4: workshop(f, rng)
			5: tank_farm(f, rng)
			6: scrapyard(f, rng)
			_:
				if rng.randf() < 0.5:
					factory(f, rng)
				else:
					warehouse(f, rng)

static func _waterfront(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.SIDEWALK)
	var lots := _rows(r, 70, 140, rng)
	for lot in lots:
		var f := _frame(b, lot)
		match rng.randi() % 7:
			0, 1: beach_hotel(f, rng)
			2: seafood_restaurant(f, rng)
			3, 4: waterfront_apartments(f, rng)
			5: surf_shop(f, rng)
			_: restaurant(f, rng)

# ================================================================ shared building parts

static func hollow(f: CityFrame, u: int, y: int, v: int, w: int, h: int, d: int, floor_c: int, fh := 12) -> void:
	## Carves an interior and adds floor slabs (for solid-filled walls like stripes/bands).
	f.air(u + 2, y + 1, v + 2, w - 4, h - 2, d - 4)
	var fy := y + fh
	while fy < y + h - 2:
		f.box(u + 2, fy, v + 2, w - 4, 1, d - 4, floor_c)
		fy += fh
	f.box(u + 2, y, v + 2, w - 4, 1, d - 4, floor_c)

static func pick_shop(rng: RandomNumberGenerator, max_w: int, only := []) -> Array:
	for tries in 12:
		var s: Array = CityProps.SHOPS[rng.randi() % CityProps.SHOPS.size()]
		if not only.is_empty() and not only.has(s[0]):
			continue
		if CityBuilder.text_width(s[0]) <= max_w:
			return s
	return CityProps.SHOPS[2] # CAFE fits anywhere

static func shop_label(s: Array, rng: RandomNumberGenerator) -> String:
	var pat: String = s[1]
	return pat % CityProps.person(rng)

static func storefront(f: CityFrame, u: int, v: int, w: int, s: Array, rng: RandomNumberGenerator, gf := 16) -> void:
	## Ground-floor shop on a wall whose street face is at v (wall already drawn, 2 thick).
	var neon := rng.randf() < 0.35
	var bg: int = Pal.BLACK if neon else s[2]
	var fg: int = s[6] if neon else s[3]
	var top := gf - 6
	f.box(u + 2, Y + 1, v, w - 4, top - 1, 2, Pal.GLASS)
	var k := u + 8
	while k < u + w - 4:
		f.box(k, Y + 1, v, 1, top - 1, 1, Pal.METAL_D)
		k += 8
	f.box(u + 1, Y, v - 1, w - 2, 1, 1, Pal.CONC_D)
	var du := u + w / 2 - 2 + (rng.randi_range(-1, 1) * (w / 4) if w > 30 else 0)
	f.air(du, Y + 1, v, 4, 8, 2)
	f.box(du - 1, Y + 9, v - 1, 6, 1, 1, Pal.METAL_D)
	f.box(u, Y + top, v - 1, w, 7, 1, bg)
	f.text_c(u + w / 2, Y + top + 1, v - 2, s[0], fg)
	if neon:
		f.box(u + 1, Y + top + 6, v - 2, w - 2, 1, 1, s[6])
	if rng.randf() < 0.75:
		CityProps.awning(f, u + 1, Y + top - 1, v, w - 2, s[4], s[5], 5)
	else:
		f.box(du - 2, Y + top - 1, v - 4, 8, 1, 4, s[4])

static func balconies(f: CityFrame, u: int, y0: int, v: int, w: int, floors: int, fh: int, rail: int, deep := 3, bay := 0) -> void:
	## Balcony slabs + rails on the street face (v), one row per floor; bay > 0 splits into separate balconies.
	for i in floors:
		var y := y0 + i * fh
		if bay <= 0:
			f.box(u, y, v - deep, w, 1, deep, Pal.CONC_L)
			f.box(u, y + 1, v - deep, w, 3, 1, rail)
		else:
			var k := u
			while k + bay - 2 <= u + w:
				f.box(k + 1, y, v - deep, bay - 4, 1, deep, Pal.CONC_L)
				f.box(k + 1, y + 1, v - deep, bay - 4, 3, 1, rail)
				k += bay * 2

static func cornice(f: CityFrame, u: int, y: int, v: int, w: int, d: int, c: int) -> void:
	f.box(u - 1, y, v - 1, w + 2, 2, d + 2, c)

static func trees_row(f: CityFrame, u: int, v: int, w: int, step: int, kind := -1) -> void:
	var k := u
	while k <= u + w:
		f.box(k - 2, 16, v - 2, 4, 1, 4, Pal.DIRT)
		f.tree(k, v, kind)
		k += step

static func planter(f: CityFrame, u: int, v: int, w: int, d: int) -> void:
	f.box(u, Y, v, w, 3, d, Pal.CONC)
	f.noise(u + 1, Y + 3, v + 1, w - 2, 2, d - 2, Pal.LEAF, Pal.FLOWER_Y, 50)

# ================================================================ downtown

static func _glass(rng: RandomNumberGenerator, wall: int) -> int:
	## Window colour that contrasts with the wall.
	if wall in [Pal.GLASS_D, Pal.NAVY, Pal.CHARCOAL, Pal.SLATE, Pal.METAL_D, Pal.BLACK, Pal.TEAL, Pal.GREY]:
		return CityProps.pick(rng, [Pal.GLASS, Pal.GLASS_T, Pal.SKY])
	var g: int = CityProps.pick(rng, GLASSES)
	return Pal.GLASS_D if g == wall else g

static func _tower_h(rng: RandomNumberGenerator, t: float, lo := 150, hi := 500) -> int:
	return clampi(lo + int((hi - lo) * t * rng.randf_range(0.55, 1.0)) + rng.randi_range(-20, 20), 90, 540)

static func _crown(f: CityFrame, u: int, y: int, v: int, w: int, d: int, rng: RandomNumberGenerator, wall: int, glass: int) -> void:
	## Roof treatment of a tall tower; (u, v, w, d) = top footprint, y = first air above it.
	var cu := u + w / 2
	var cv := v + d / 2
	match rng.randi() % 6:
		0: # spire
			var s := maxi(w / 3, 8)
			f.box(cu - s / 2, y, cv - s / 2, s, 12, s, wall)
			f.box(cu - s / 4 - 1, y + 12, cv - s / 4 - 1, s / 2 + 2, 10, s / 2 + 2, Pal.METAL)
			f.box(cu - 1, y + 22, cv - 1, 2, mini(60, 620 - y - 22), 2, Pal.METAL)
			f.box(cu - 1, mini(y + 82, 620), cv - 1, 2, 1, 2, Pal.NEON_R)
		1: # helipad
			CityProps.rooftop(f, u, y, v, w, d, rng, 0)
			var s := mini(mini(w, d) - 6, 36)
			f.box(cu - s / 2 - 1, y + 6, cv - s / 2 - 1, s + 2, 1, s + 2, Pal.METAL_D)
			for k in 4:
				f.box(cu - s / 2 + (k % 2) * (s - 2), y, cv - s / 2 + (k / 2) * (s - 2), 2, 6, 2, Pal.METAL_D)
			CityProps.helipad(f, cu - s / 2, y + 8, cv - s / 2, s)
			f.box(cu - s / 2 - 1, y + 8, cv - s / 2 - 1, 1, 1, 1, Pal.NEON_R)
			f.box(cu + s / 2, y + 8, cv + s / 2, 1, 1, 1, Pal.NEON_R)
		2: # antennas
			CityProps.rooftop(f, u, y, v, w, d, rng, 3)
			CityProps.antenna(f, cu - w / 4, y, cv, mini(40, 620 - y))
			CityProps.antenna(f, cu + w / 4, y, cv - 4, mini(28, 620 - y))
		3: # glowing crown frame
			f.box(u, y, v, w, 14, d, glass)
			f.air(u + 2, y, v + 2, w - 4, 14, d - 4)
			f.bands(u, y + 2, v, w, 10, d, glass, Pal.WIN_LIT, 2, 2)
			f.air(u + 2, y, v + 2, w - 4, 14, d - 4)
			f.box(u, y + 14, v, w, 1, d, Pal.LAMP)
			f.air(u + 1, y + 14, v + 1, w - 2, 1, d - 2)
			f.box(cu - 6, y, cv - 6, 12, 10, 12, Pal.CONC)
		4: # slanted glass top
			f.wedge("+v", u, y, v, w, mini(d / 2, 40), d, glass)
		_: # stepped mechanical penthouse
			f.box(u + 4, y, v + 4, w - 8, 10, d - 8, wall)
			f.stripes(u + 4, y + 2, v + 3, w - 8, 6, 1, Pal.METAL_D, wall, 2)
			f.box(u + w / 4, y + 10, v + d / 4, w / 2, 8, d / 2, Pal.CONC_D)
			CityProps.antenna(f, cu, y + 18, cv, mini(24, 620 - y - 18))

static func _plaza_front(f: CityFrame, depth: int, rng: RandomNumberGenerator) -> void:
	## Paved forecourt with trees/benches/planters/flags over v in [0, depth).
	if depth < 10:
		return
	var pat := rng.randi() % 3
	match pat:
		0: f.checker(0, 16, 0, f.W, 1, depth, Pal.CONC_L, Pal.GREY_L, 4)
		1: f.stripes(0, 16, 0, f.W, 1, depth, Pal.SIDEWALK, Pal.CONC_L, 3)
		_: f.pave(0, 0, f.W, depth, Pal.GREY_L)
	if depth >= 20:
		trees_row(f, 8, 6, f.W - 16, rng.randi_range(18, 28), 2 if rng.randf() < 0.5 else 0)
	if depth >= 30:
		f.bench(f.W / 2 - 20, depth / 2, true)
		f.bench(f.W / 2 + 12, depth / 2, true)
		match rng.randi() % 3:
			0: CityProps.fountain(f, f.W / 2, depth / 2 + 2, mini(depth / 3, 12))
			1: CityProps.statue(f, f.W / 2, depth / 2, CityProps.pick(rng, [Pal.GOLD, Pal.METAL, Pal.TEAL, Pal.RUST]))
			_:
				planter(f, f.W / 2 - 10, depth / 2 - 4, 20, 8)
		if depth >= 40:
			f.zone(4, 2, f.W - 8, depth - 4)

static func _lobby(f: CityFrame, u: int, v: int, w: int, d: int, wall: int, name: String, rng: RandomNumberGenerator, h := 24) -> void:
	f.shell(u, Y, v, w, h, d, wall, Pal.GLASS_T, Pal.CONC_D, h, 10, 8, 2, h - 6, 2)
	var cu := u + w / 2
	var cw := mini(w - 10, rng.randi_range(24, 40))
	f.air(cu - 5, Y + 1, v, 10, 12, 2)
	f.box(cu - cw / 2, Y + 14, v - 10, cw, 2, 10, Pal.METAL)
	f.box(cu - cw / 2, Y, v - 10, 2, 14, 2, Pal.METAL_D)
	f.box(cu + cw / 2 - 2, Y, v - 10, 2, 14, 2, Pal.METAL_D)
	var nm := name.to_upper()
	var sc := 2 if CityBuilder.text_width(nm, 2) <= w - 8 else 1
	if CityBuilder.text_width(nm, sc) <= w - 4:
		f.text_c(cu, Y + h - 5 * sc - 1, v - 1, nm, CityProps.pick(rng, [Pal.GOLD, Pal.WHITE, Pal.METAL, Pal.LAMP]), sc)

static func glass_tower(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := CityProps.tower_name(rng)
	var m := rng.randi_range(8, 18)
	var tw := clampi(rng.randi_range(70, 150), 40, f.W - 2 * m)
	var td := clampi(rng.randi_range(60, 140), 40, f.D - m - 24)
	var u0 := (f.W - tw) / 2
	var v0 := f.D - td - m
	_plaza_front(f, v0, rng)
	var wall: int = CityProps.pick(rng, WALLS_GLASS)
	var glass := _glass(rng, wall)
	var trim: int = CityProps.pick(rng, [Pal.METAL, Pal.CONC_L, Pal.WHITE, Pal.GOLD])
	var h := _tower_h(rng, t)
	f.b.begin_building("tower", name)
	_lobby(f, u0, v0, tw, td, wall, name, rng)
	var nsec := rng.randi_range(1, 3)
	var y := Y + 24
	var su := u0
	var sv := v0
	var sw := tw
	var sd := td
	var style := rng.randi() % 3
	for s in nsec:
		var sh := (h - 24) / nsec
		match style:
			0: f.shell(su, y, sv, sw, sh, sd, wall, glass, Pal.CONC_D, 12, 6, 6, 3, 8, 6)
			1: f.shell(su, y, sv, sw, sh, sd, wall, glass, Pal.CONC_D, 12, 5, 3, 2, 9, 5)
			_: f.shell(su, y, sv, sw, sh, sd, glass, Pal.GLASS_D, Pal.CONC_D, 12, 8, 6, 1, 10, 4)
		if sh > 60 and rng.randf() < 0.6:
			var ky := y + 48
			while ky < y + sh - 12:
				f.box(su, ky, sv, sw, 2, sd, trim)
				f.air(su + 2, ky, sv + 2, sw - 4, 2, sd - 4)
				ky += 48
		y += sh
		f.box(su - 1, y - 2, sv - 1, sw + 2, 2, sd + 2, trim)
		var inset := rng.randi_range(6, 14)
		if sw - 2 * inset < 30 or sd - 2 * inset < 30:
			break
		su += inset
		sv += inset
		sw -= 2 * inset
		sd -= 2 * inset
	_crown(f, su, y, sv, sw, sd, rng, wall, glass)
	f.b.end_building()

static func deco_tower(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := CityProps.tower_name(rng)
	var m := rng.randi_range(6, 14)
	var tw := clampi(rng.randi_range(80, 140), 50, f.W - 2 * m)
	var td := clampi(rng.randi_range(70, 130), 50, f.D - m - 16)
	var u0 := (f.W - tw) / 2
	var v0 := f.D - td - m
	_plaza_front(f, v0, rng)
	var wall: int = CityProps.pick(rng, [Pal.CREAM, Pal.BEIGE, Pal.TAN, Pal.BRICK, Pal.GREY_L, Pal.CONC_L, Pal.TERRACOTTA])
	var pier: int = CityProps.pick(rng, [Pal.CONC_D, Pal.BRICK_D, Pal.WOOD_D, Pal.SLATE, Pal.CHARCOAL])
	var gold: int = CityProps.pick(rng, [Pal.GOLD, Pal.METAL, Pal.GREEN, Pal.TEAL])
	var h := _tower_h(rng, t, 140, 420)
	f.b.begin_building("tower", name)
	# grand entrance
	f.shell(u0, Y, v0, tw, 28, td, pier, Pal.GLASS_D, Pal.CONC_D, 28, 8, 4, 3, 18, 2)
	var cu := u0 + tw / 2
	f.box(cu - 12, Y, v0 - 2, 24, 30, 3, wall)
	f.air(cu - 8, Y + 1, v0 - 2, 16, 20, 5)
	f.box(cu - 8, Y + 21, v0 - 2, 16, 4, 1, gold)
	f.box(cu - 6, Y + 1, v0 + 1, 12, 16, 1, Pal.GLASS_D)
	var nm := name.to_upper()
	if CityBuilder.text_width(nm) <= tw - 30:
		f.text_c(cu, Y + 32, v0 - 1, nm, gold)
	var tiers := rng.randi_range(3, 5)
	var y := Y + 28
	var su := u0
	var sv := v0
	var sw := tw
	var sd := td
	var left := h - 28
	for i in tiers:
		var th := int(left * (0.5 if i < tiers - 1 else 1.0))
		th = maxi(th, 24)
		f.shell(su, y, sv, sw, th, sd, wall, Pal.GLASS_D, Pal.CONC_D, 12, 4, 2, 1, 10, 5)
		# corner piers
		for c in 4:
			var pu := su + (0 if c % 2 == 0 else sw - 4)
			var pv := sv + (0 if c < 2 else sd - 4)
			f.box(pu, y, pv, 4, th + 2, 4, pier)
		f.box(su - 1, y + th - 3, sv - 1, sw + 2, 3, sd + 2, pier)
		y += th
		left -= th
		var inset := rng.randi_range(7, 12)
		if sw - 2 * inset < 20 or sd - 2 * inset < 20:
			break
		su += inset
		sv += inset
		sw -= 2 * inset
		sd -= 2 * inset
	# crown: stacked gold steps and a needle
	var k := 0
	while sw > 10 and sd > 10 and k < 4:
		f.box(su, y, sv, sw, 6, sd, gold if k % 2 == 1 else wall)
		y += 6
		su += 4
		sv += 4
		sw -= 8
		sd -= 8
		k += 1
	f.hip(su, y, sv, maxi(sw, 4), maxi(sw, sd) / 2 + 2, maxi(sd, 4), gold)
	var cu2 := su + sw / 2
	var cv2 := sv + sd / 2
	f.box(cu2, y, cv2, 1, mini(50, 625 - y), 1, gold)
	f.b.end_building()

static func twin_towers(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var base := CityProps.pick(rng, CityProps.TOWER_WORDS) as String
	var m := rng.randi_range(8, 14)
	var gap := rng.randi_range(24, 50)
	var tw := clampi((f.W - 2 * m - gap) / 2, 40, 100)
	var td := clampi(rng.randi_range(50, 100), 40, f.D - m - 30)
	var u0 := (f.W - 2 * tw - gap) / 2
	var v0 := f.D - td - m
	_plaza_front(f, v0, rng)
	var wall: int = CityProps.pick(rng, WALLS_GLASS + [Pal.METAL, Pal.CONC_L])
	var glass := _glass(rng, wall)
	var h := _tower_h(rng, t, 200, 480)
	var bridge_y := Y + int(h * rng.randf_range(0.45, 0.65))
	bridge_y -= (bridge_y - Y) % 12
	for side in 2:
		var u := u0 + side * (tw + gap)
		var hh := h if side == 0 else h - rng.randi_range(0, 2) * 12
		f.b.begin_building("tower", "%s Twin Tower %s" % [base, "West" if side == 0 else "East"])
		_lobby(f, u, v0, tw, td, wall, base if side == 0 else "", rng)
		f.shell(u, Y + 24, v0, tw, hh - 24, td, wall, glass, Pal.CONC_D, 12, 4, 2, 1, 10, 6)
		for c in 2:
			f.box(u + (0 if c == 0 else tw - 3), Y + 24, v0 - 1, 3, hh - 24, td + 2, Pal.METAL)
		var top := Y + hh
		f.box(u + 4, top, v0 + 4, tw - 8, 8, td - 8, wall)
		f.box(u + 10, top + 8, v0 + 10, tw - 20, 8, td - 20, Pal.METAL)
		CityProps.antenna(f, u + tw / 2, top + 16, v0 + td / 2, mini(48, 620 - top - 16))
		if side == 0:
			# skybridge (two floors) between the towers
			f.box(u + tw, bridge_y, v0 + td / 2 - 8, gap, 24, 16, Pal.METAL)
			f.box(u + tw, bridge_y + 2, v0 + td / 2 - 8, gap, 20, 16, glass)
			f.air(u + tw, bridge_y + 3, v0 + td / 2 - 6, gap, 18, 12)
			f.box(u + tw, bridge_y + 12, v0 + td / 2 - 6, gap, 1, 12, Pal.CONC_D)
		f.b.end_building()

static func cyl_tower(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := CityProps.tower_name(rng)
	var dia := clampi(rng.randi_range(60, 120), 40, mini(f.W, f.D) - 30)
	var u0 := (f.W - dia) / 2
	var v0 := maxi(f.D - dia - 16, 16)
	_plaza_front(f, v0, rng)
	var band: int = CityProps.pick(rng, [Pal.WHITE, Pal.CONC_L, Pal.METAL, Pal.CHARCOAL, Pal.NAVY])
	var glass := _glass(rng, band)
	var h := _tower_h(rng, t, 160, 460)
	f.b.begin_building("tower", name)
	# podium ring
	f.cyl(u0 - 8, Y, v0 - 8, dia + 16, 20, dia + 16, band)
	f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, u0 - 6, Y + 2, v0 - 6, dia + 12, 14, dia + 12, Pal.GLASS_T, band, Vox.bands_param(12, 2))
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, u0 - 4, Y + 1, v0 - 4, dia + 8, 17, dia + 8, 0)
	f.air(u0 + dia / 2 - 5, Y + 1, v0 - 8, 10, 10, 6)
	# shaft
	var a := rng.randi_range(7, 10)
	var bb := rng.randi_range(2, 5)
	f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, u0, Y + 20, v0, dia, h - 20, dia, glass, band, Vox.bands_param(a, bb))
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, u0 + 2, Y + 21, v0 + 2, dia - 4, h - 22, dia - 4, 0)
	var fy := Y + 20 + a + bb
	while fy < Y + h - 2:
		f.cyl(u0 + 2, fy, v0 + 2, dia - 4, 1, dia - 4, Pal.CONC_D)
		fy += a + bb
	# fins
	if rng.randf() < 0.5:
		f.box(u0 + dia / 2 - 1, Y + 20, v0 - 2, 2, h - 20, dia + 4, band)
		f.box(u0 - 2, Y + 20, v0 + dia / 2 - 1, dia + 4, h - 20, 2, band)
	# cap
	var y := Y + h
	var dd := dia
	var k := 0
	while dd > 12 and k < 5:
		f.cyl(u0 + (dia - dd) / 2, y, v0 + (dia - dd) / 2, dd, 4, dd, band if k % 2 == 0 else glass)
		y += 4
		dd -= rng.randi_range(8, 16)
		k += 1
	CityProps.antenna(f, u0 + dia / 2, y, v0 + dia / 2, mini(50, 620 - y))
	f.b.end_building()

static func office_slab(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := CityProps.tower_name(rng)
	var m := rng.randi_range(6, 14)
	var sw := f.W - 2 * m
	var sd := clampi(rng.randi_range(40, 70), 30, f.D - 30)
	var v0 := rng.randi_range(14, maxi(f.D - sd - 8, 14))
	var wall: int = CityProps.pick(rng, WALLS_OFFICE)
	var glass := _glass(rng, wall)
	var h := clampi(_tower_h(rng, t, 90, 300), 70, 320)
	_plaza_front(f, v0, rng)
	f.b.begin_building("office", name)
	# pilotis ground floor: recessed glass with columns in front
	f.shell(m + 6, Y, v0 + 6, sw - 12, 20, sd - 12, Pal.GLASS_T, Pal.GLASS_T, Pal.CONC_D, 20, 6, 6, 1, 18, 0)
	f.air(m + sw / 2 - 5, Y + 1, v0 + 6, 10, 10, 2)
	var k := m
	while k < m + sw - 3:
		f.box(k, Y, v0, 3, 20, 3, wall)
		f.box(k, Y, v0 + sd - 3, 3, 20, 3, wall)
		k += 14
	f.box(m + sw - 3, Y, v0, 3, 20, 3, wall)
	f.box(m + sw - 3, Y, v0 + sd - 3, 3, 20, 3, wall)
	var style := rng.randi() % 3
	match style:
		0: f.shell(m, Y + 20, v0, sw, h - 20, sd, wall, glass, Pal.CONC_D, 12, 6, 4, 3, 7, 6)
		1: f.shell(m, Y + 20, v0, sw, h - 20, sd, wall, glass, Pal.CONC_D, 12, 7, 7, 4, 6, 6)
		_: f.shell(m, Y + 20, v0, sw, h - 20, sd, wall, glass, Pal.CONC_D, 12, 4, 2, 2, 8, 5)
	if style == 1:
		var ky := Y + 20
		while ky < Y + h:
			f.box(m - 1, ky, v0 - 1, sw + 2, 1, 1, wall)
			ky += 12
	var nm := name.to_upper()
	if CityBuilder.text_width(nm, 2) < sw - 10:
		f.text_c(m + sw / 2, Y + h - 14, v0 - 1, nm, Pal.WHITE if wall != Pal.WHITE else Pal.NAVY, 2)
	CityProps.rooftop(f, m, Y + h, v0, sw, sd, rng)
	f.box(m + sw / 3, Y + h, v0 + 6, sw / 3, 12, sd - 12, Pal.CONC)
	f.stripes(m + sw / 3, Y + h + 2, v0 + 5, sw / 3, 8, 1, Pal.METAL_D, Pal.CONC, 2)
	f.b.end_building()
	# back parking court
	if f.D - (v0 + sd) > 40:
		CityProps.car_park(f, 4, v0 + sd + 6, f.W - 8, f.D - v0 - sd - 8, rng, CAR_RATE, 4)

static func podium_tower(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := CityProps.tower_name(rng)
	var m := 4
	var pw := f.W - 2 * m
	var pd := f.D - 2 * m - 6
	var ph := rng.randi_range(3, 4) * 12 + 4
	var wall: int = CityProps.pick(rng, WALLS_SHOP)
	var twall: int = CityProps.pick(rng, WALLS_GLASS)
	var glass := _glass(rng, twall)
	f.pave(0, 0, f.W, 10, Pal.GREY_L)
	f.b.begin_building("tower", name)
	f.shell(m, Y, 10, pw, ph, pd, wall, Pal.GLASS, Pal.CONC_D, 16, 8, 6, 2, 9, 3)
	# shops along the street face
	var u := m
	for s in _split(pw, 30, 60, rng):
		var shop := pick_shop(rng, s - 6)
		storefront(f, u, 10, s, shop, rng)
		u += s
	f.box(m - 1, Y + ph, 9, pw + 2, 2, pd + 2, Pal.CONC_L)
	# roof garden on the podium
	CityProps.roof_garden(f, m + 4, Y + ph + 2, 14, pw - 8, pd / 3, rng)
	var tw := clampi(int(pw * rng.randf_range(0.45, 0.7)), 40, 130)
	var td := clampi(int(pd * rng.randf_range(0.45, 0.6)), 40, 120)
	var tu := m + rng.randi_range(4, maxi(pw - tw - 4, 4))
	var tv := 10 + pd - td - 4
	var h := _tower_h(rng, t, 150, 460)
	f.shell(tu, Y + ph + 2, tv, tw, h - ph, td, twall, glass, Pal.CONC_D, 12, 6, 5, 2, 9, 6)
	_crown(f, tu, Y + h + 2, tv, tw, td, rng, twall, glass)
	f.b.end_building()

static func pyramid_tower(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := CityProps.tower_name(rng)
	var s := clampi(mini(f.W, f.D) - rng.randi_range(30, 60), 50, 130)
	var u0 := (f.W - s) / 2
	var v0 := f.D - s - 12
	_plaza_front(f, v0, rng)
	var wall: int = CityProps.pick(rng, [Pal.WHITE, Pal.CONC_L, Pal.GLASS_D, Pal.SLATE, Pal.BEIGE])
	var glass := _glass(rng, wall)
	var cap: int = CityProps.pick(rng, [Pal.GOLD, Pal.GLASS_T, Pal.METAL, Pal.GREEN, Pal.TEAL])
	var h := _tower_h(rng, t, 160, 420)
	var ch := rng.randi_range(6, 12)
	f.b.begin_building("tower", name)
	_lobby(f, u0, v0, s, s, wall, name, rng, 20)
	f.shell(u0, Y + 20, v0, s, h - 20, s, wall, glass, Pal.CONC_D, 12, 5, 3, 2, 8, 6)
	for c in 4:
		var cu := u0 + (0 if c % 2 == 0 else s - ch)
		var cv := v0 + (0 if c < 2 else s - ch)
		f.air(cu, Y + 20, cv, ch, h - 20, ch)
		f.box(cu + (ch - 2 if c % 2 == 0 else 0), Y + 20, cv + (ch - 2 if c < 2 else 0), 2, h - 20, 2, glass)
	var top := Y + h
	var ph := mini(s / 2, 620 - top - 30)
	f.hip(u0 - 2, top, v0 - 2, s + 4, ph, s + 4, cap)
	f.box(u0 + s / 2 - 1, top + ph - 2, v0 + s / 2 - 1, 2, mini(30, 625 - top - ph), 2, Pal.METAL)
	f.b.end_building()

static func wedge_tower(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := CityProps.tower_name(rng)
	var tw := clampi(rng.randi_range(60, 120), 40, f.W - 16)
	var td := clampi(rng.randi_range(50, 110), 40, f.D - 30)
	var u0 := (f.W - tw) / 2
	var v0 := f.D - td - 8
	_plaza_front(f, v0, rng)
	var wall: int = CityProps.pick(rng, WALLS_GLASS + WALLS_OFFICE)
	var glass := _glass(rng, wall)
	var h := _tower_h(rng, t, 130, 420)
	var slope := clampi(td, 20, 80)
	f.b.begin_building("tower", name)
	_lobby(f, u0, v0, tw, td, wall, name, rng)
	f.shell(u0, Y + 24, v0, tw, h - 24, td, wall, glass, Pal.CONC_D, 12, 6, 4, 2, 9, 6)
	# vertical accent ribs
	var k := u0 + 12
	while k < u0 + tw - 8:
		f.box(k, Y + 24, v0 - 1, 1, h - 24, 1, Pal.METAL)
		k += 12
	var dir := "+v" if rng.randf() < 0.5 else ("+u" if rng.randf() < 0.5 else "-u")
	f.wedge(dir, u0, Y + h, v0, tw, slope, td, glass)
	f.b.end_building()

static func condo_tower(f: CityFrame, rng: RandomNumberGenerator, t: float) -> void:
	var name := "%s Residences" % CityProps.pick(rng, CityProps.TOWER_WORDS)
	var tw := clampi(rng.randi_range(50, 100), 40, f.W - 20)
	var td := clampi(rng.randi_range(40, 80), 36, f.D - 40)
	var u0 := (f.W - tw) / 2
	var v0 := maxi((f.D - td) / 2, 20)
	_plaza_front(f, v0, rng)
	var wall: int = CityProps.pick(rng, [Pal.WHITE, Pal.CREAM, Pal.CONC_L, Pal.GREY_L, Pal.PEACH, Pal.SKY, Pal.MINT])
	var rail: int = CityProps.pick(rng, [Pal.GLASS_T, Pal.METAL, Pal.WHITE, Pal.CHARCOAL])
	var h := clampi(_tower_h(rng, t, 120, 380), 100, 400)
	h -= h % 12
	f.b.begin_building("apartments", name)
	_lobby(f, u0, v0, tw, td, wall, name, rng, 20)
	f.shell(u0, Y + 20, v0, tw, h - 20, td, wall, Pal.GLASS, Pal.CONC_D, 12, 8, 4, 3, 7, 7)
	var floors := (h - 20) / 12 - 1
	var wavy := rng.randf() < 0.5
	for i in floors:
		var y := Y + 32 + i * 12
		var inset := 0
		if wavy:
			inset = [0, 3, 6, 3][i % 4]
		f.box(u0 + inset, y, v0 - 4, tw - 2 * inset, 1, 4, Pal.CONC_L)
		f.box(u0 + inset, y + 1, v0 - 4, tw - 2 * inset, 3, 1, rail)
		f.box(u0 + inset, y, v0 + td, tw - 2 * inset, 1, 4, Pal.CONC_L)
		f.box(u0 + inset, y + 1, v0 + td + 3, tw - 2 * inset, 3, 1, rail)
	CityProps.rooftop(f, u0, Y + h, v0, tw, td, rng, 2)
	f.b.end_building()
	if f.D - (v0 + td) > 40:
		CityProps.pool(f, u0 + 6, v0 + td + 10, mini(tw - 12, 40), 14)

static func plaza(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	f.checker(0, 16, 0, f.W, 1, f.D, Pal.CONC_L, Pal.GREY_L, rng.randi_range(3, 8))
	var cu := f.W / 2
	var cv := f.D / 2
	# sunken pool with jets
	var pw := mini(f.W, f.D) / 2
	f.box(cu - pw / 2, 14, cv - pw / 2, pw, 3, pw, Pal.CONC)
	f.box(cu - pw / 2 + 2, 14, cv - pw / 2 + 2, pw - 4, 2, pw - 4, Pal.WATER_T)
	f.air(cu - pw / 2 + 2, 16, cv - pw / 2 + 2, pw - 4, 1, pw - 4)
	var k := cu - pw / 2 + 6
	while k < cu + pw / 2 - 4:
		f.box(k, 16, cv, 1, rng.randi_range(4, 9), 1, Pal.WATER_T)
		k += 6
	match rng.randi() % 3:
		0: CityProps.statue(f, cu, cv - pw / 2 - 12)
		1:
			# abstract sculpture
			f.box(cu - 2, Y, cv - pw / 2 - 14, 4, 24, 4, Pal.RED)
			f.box(cu - 10, Y + 18, cv - pw / 2 - 13, 20, 3, 2, Pal.RED)
			f.ell(cu - 5, Y + 24, cv - pw / 2 - 16, 10, 10, 8, Pal.METAL)
		_: CityProps.flag(f, cu, cv - pw / 2 - 10, Pal.BLUE, Pal.WHITE, 36)
	for i in 4:
		var tu := 12 if i % 2 == 0 else f.W - 12
		var tv := 12 if i < 2 else f.D - 12
		f.box(tu - 3, Y, tv - 3, 7, 2, 7, Pal.CONC)
		f.tree(tu, tv, 0)
	f.bench(cu - 30, cv - 4, false)
	f.bench(cu + 27, cv - 4, false)
	# kiosk / food truck
	if f.W > 90:
		f.b.begin_building("kiosk", "%s Coffee Kiosk" % CityProps.person(rng))
		f.box(8, Y, cv - 6, 14, 12, 12, Pal.WOOD)
		f.air(8, Y + 4, cv - 5, 1, 5, 10)
		f.box(6, Y + 12, cv - 8, 18, 1, 16, Pal.GREEN)
		f.text(9, Y + 13, cv - 9, "COFFEE", Pal.WHITE)
		f.b.end_building()
	f.zone(4, 4, f.W - 8, f.D - 8)

# ================================================================ commercial

static func shop_block(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var sv := rng.randi_range(0, 4)
	var side := rng.randi_range(0, 3)
	var w := f.W - 2 * side
	var d := clampi(rng.randi_range(int(f.D * 0.4), int(f.D * 0.75)), 24, f.D - sv - 10)
	var floors := rng.randi_range(1, 5)
	var gf := 16
	var h := gf + floors * 12
	var wall: int = CityProps.pick(rng, WALLS_SHOP)
	var trim: int = CityProps.pick(rng, TRIMS)
	var glass := _glass(rng, wall)
	var shops := []
	for s in _split(w, 28, 56, rng):
		shops.append([s, pick_shop(rng, s - 6)])
	var label := shop_label(shops[0][1], rng)
	if shops.size() > 1:
		label = "%s Street Shops" % CityProps.street(rng) if rng.randf() < 0.4 else label
	f.b.begin_building("shop", label)
	f.shell(side, Y, sv, w, gf, d, wall, Pal.GLASS, Pal.CONC_D, gf, 8, 4, 3, 8, 2)
	f.shell(side, Y + gf, sv, w, floors * 12, d, wall, glass, Pal.WOOD, 12, rng.randi_range(6, 9), rng.randi_range(3, 4), 4, 6, 6)
	f.box(side, Y + gf, sv - 1, w, 1, 1, trim)
	var u := side
	for e in shops:
		storefront(f, u, sv, e[0], e[1], rng, gf)
		u += e[0]
	if floors >= 2 and rng.randf() < 0.5:
		balconies(f, side + 2, Y + gf + 12, sv, w - 4, floors - 1, 12, Pal.METAL_D if rng.randf() < 0.5 else trim, 3, rng.randi_range(8, 12))
	cornice(f, side, Y + h - 1, sv, w, d, trim)
	if rng.randf() < 0.3:
		# decorative stepped parapet / pediment
		f.box(side + w / 2 - 8, Y + h + 1, sv - 1, 16, 4, 2, trim)
		f.box(side + w / 2 - 4, Y + h + 5, sv - 1, 8, 3, 2, trim)
	CityProps.rooftop(f, side, Y + h + 1, sv, w, d, rng)
	f.b.end_building()
	# back yard: parking or service yard
	var by := sv + d + 2
	if f.D - by > 30 and rng.randf() < 0.5:
		CityProps.car_park(f, side + 2, by + 2, w - 4, f.D - by - 4, rng, CAR_RATE * 0.6, 3)
	else:
		f.pave(0, by, f.W, f.D - by, Pal.CONC)
		for i in rng.randi_range(1, 3):
			f.box(side + 4 + i * 9, Y, by + 2, 7, 6, 5, CityProps.pick(rng, [Pal.FOREST, Pal.BLUE, Pal.METAL_D]))
		if f.D - by > 24:
			if rng.randf() < 0.5:
				# little courtyard garden
				f.pave(4, by + 10, f.W - 8, f.D - by - 14, Pal.GRASS)
				f.tree(f.W / 2, by + (f.D - by) / 2 + 4, rng.randi() % 3)
				f.bench(8, f.D - 10, true)
			else:
				f.box(f.W - 20, Y, f.D - 18, 14, 10, 12, Pal.CONC_D) # storage shed
				f.box(f.W - 21, Y + 10, f.D - 19, 16, 1, 14, Pal.METAL_D)

static func restaurant(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var s := pick_shop(rng, f.W - 10, FOOD)
	var label := shop_label(s, rng)
	var patio := clampi(rng.randi_range(20, 34), 16, f.D / 2)
	var side := rng.randi_range(2, 8)
	var w := f.W - 2 * side
	var d := clampi(rng.randi_range(30, 50), 24, f.D - patio - 8)
	var floors := rng.randi_range(1, 2)
	var h := 16 + (floors - 1) * 12
	var wall: int = CityProps.pick(rng, WALLS_SHOP + [Pal.WOOD, Pal.WOOD_D])
	var deck: int = CityProps.pick(rng, [Pal.WOOD, Pal.TERRACOTTA, Pal.SAND_D, Pal.CONC_L])
	f.pave(0, 0, f.W, patio, deck)
	f.b.begin_building("restaurant", label)
	f.shell(side, Y, patio, w, h, d, wall, Pal.GLASS, Pal.WOOD_D, 16, 8, 5, 3, 8, 6)
	f.box(side + 3, Y + 1, patio, w - 6, 10, 2, Pal.GLASS)
	f.air(side + w / 2 - 3, Y + 1, patio, 6, 9, 2)
	var roof := rng.randi() % 3
	match roof:
		0: f.gable_u(side - 2, Y + h, patio - 2, w + 4, d / 2 + 2, d + 4, CityProps.pick(rng, ROOFS))
		1: f.box(side - 3, Y + h, patio - 3, w + 6, 2, d + 6, s[4])
		_: f.hip(side - 2, Y + h, patio - 2, w + 4, mini(w, d) / 3, d + 4, CityProps.pick(rng, ROOFS))
	# big sign on the front
	var sc := 2 if CityBuilder.text_width(s[0], 2) < w - 6 else 1
	var sy := Y + h + (2 if roof == 1 else 0)
	if roof == 1:
		f.box(side + w / 2 - CityBuilder.text_width(s[0], sc) / 2 - 2, sy, patio - 2, CityBuilder.text_width(s[0], sc) + 4, 5 * sc + 4, 1, s[2])
		f.text_c(side + w / 2, sy + 2, patio - 3, s[0], s[3], sc)
	else:
		f.box(side + 1, Y + 11, patio - 1, w - 2, 5 * sc + 2, 1, s[2])
		f.text_c(side + w / 2, Y + 12, patio - 2, s[0], s[3], sc)
	if roof != 1:
		CityProps.awning(f, side + 2, Y + 10, patio, w - 4, s[4], s[5], 6)
	f.b.end_building()
	# patio tables with umbrellas
	var k := 8
	while k < f.W - 6:
		CityProps.patio_table(f, k, patio / 2, s[4], s[5])
		k += rng.randi_range(13, 18)
	f.fence(1, 1, f.W - 2, true, Pal.WOOD_D, 3)
	f.air(f.W / 2 - 3, Y, 1, 6, 3, 1)
	if rng.randf() < 0.5:
		f.box(2, Y + 13, patio / 2, f.W - 4, 1, 1, Pal.LAMP) # string lights
	if f.D - (patio + d) > 30:
		CityProps.car_park(f, 2, patio + d + 4, f.W - 4, f.D - patio - d - 6, rng, CAR_RATE, 3)

static func diner(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var label := "%s's Diner" % CityProps.person(rng)
	var w := clampi(f.W - 20, 30, 70)
	var d := 22
	var u0 := (f.W - w) / 2
	var v0 := clampi(f.D / 2 - 6, 30, f.D - d - 6)
	var c: int = CityProps.pick(rng, [Pal.RED, Pal.MINT, Pal.SKY, Pal.PINK, Pal.YELLOW])
	CityProps.car_park(f, 2, 2, f.W - 4, v0 - 6, rng, CAR_RATE * 1.2, 4)
	f.b.begin_building("restaurant", label)
	f.box(u0, Y, v0, w, 14, d, Pal.METAL)
	f.bands(u0, Y + 1, v0, w, 12, d, Pal.METAL, c, 2, 2)
	f.box(u0 + 4, Y + 4, v0, w - 8, 6, d, Pal.GLASS)
	f.air(u0 + 2, Y + 1, v0 + 2, w - 4, 12, d - 4)
	f.box(u0 + 2, Y, v0 + 2, w - 4, 1, d - 4, Pal.WHITE)
	f.checker(u0 + 2, Y, v0 + 2, w - 4, 1, d - 4, Pal.WHITE, Pal.BLACK, 2)
	f.cyl(u0 - d / 2, Y, v0, d, 14, d, Pal.METAL)
	f.cyl(u0 + w - d / 2, Y, v0, d, 14, d, Pal.METAL)
	f.box(u0 - d / 2, Y + 14, v0 - 1, w + d, 2, d + 2, c)
	f.air(u0 + w / 2 - 3, Y + 1, v0, 6, 9, 2)
	# roof sign on posts
	f.box(u0 + w / 2 - 14, Y + 16, v0 + d / 2, 1, 8, 1, Pal.METAL_D)
	f.box(u0 + w / 2 + 13, Y + 16, v0 + d / 2, 1, 8, 1, Pal.METAL_D)
	f.box(u0 + w / 2 - 22, Y + 24, v0 + d / 2, 44, 14, 1, Pal.BLACK)
	f.text_c(u0 + w / 2, Y + 26, v0 + d / 2 - 1, "DINER", Pal.NEON_R, 2)
	f.box(u0 + w / 2 - 22, Y + 37, v0 + d / 2 - 1, 44, 1, 1, Pal.NEON_Y)
	f.b.end_building()

static func office_mid(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := CityProps.tower_name(rng)
	var side := rng.randi_range(2, 10)
	var w := f.W - 2 * side
	var sv := rng.randi_range(6, 16)
	var d := clampi(rng.randi_range(40, 80), 30, f.D - sv - 8)
	var h := rng.randi_range(5, 14) * 12 + 20
	var wall: int = CityProps.pick(rng, WALLS_OFFICE + WALLS_GLASS)
	var glass := _glass(rng, wall)
	f.pave(0, 0, f.W, sv, Pal.GREY_L)
	planter(f, 3, 2, 10, 4)
	planter(f, f.W - 13, 2, 10, 4)
	f.b.begin_building("office", name)
	_lobby(f, side, sv, w, d, wall, name, rng, 20)
	match rng.randi() % 3:
		0: f.shell(side, Y + 20, sv, w, h - 20, d, wall, glass, Pal.CONC_D, 12, 6, 4, 3, 7, 6)
		1: f.shell(side, Y + 20, sv, w, h - 20, d, wall, glass, Pal.CONC_D, 12, 5, 5, 3, 7, 6)
		_: f.shell(side, Y + 20, sv, w, h - 20, d, wall, glass, Pal.CONC_D, 12, 9, 6, 2, 9, 5)
	if rng.randf() < 0.5:
		f.box(side - 1, Y + 20, sv - 1, 3, h - 20, d + 2, Pal.CONC_L)
		f.box(side + w - 2, Y + 20, sv - 1, 3, h - 20, d + 2, Pal.CONC_L)
	cornice(f, side, Y + h, sv, w, d, CityProps.pick(rng, TRIMS))
	CityProps.rooftop(f, side, Y + h + 2, sv, w, d, rng)
	f.b.end_building()
	if f.D - (sv + d) > 34:
		CityProps.car_park(f, 2, sv + d + 4, f.W - 4, f.D - sv - d - 6, rng, CAR_RATE, 3)

static func strip_mall(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var lot := clampi(f.D / 2, 30, 60)
	var d := clampi(rng.randi_range(30, 44), 24, f.D - lot - 4)
	var wall: int = CityProps.pick(rng, [Pal.BEIGE, Pal.TAN, Pal.CREAM, Pal.SAND_D, Pal.PEACH, Pal.GREY_L])
	var canopy: int = CityProps.pick(rng, [Pal.TERRACOTTA, Pal.TEAL, Pal.NAVY, Pal.MAROON, Pal.GREEN])
	var name := "%s Plaza" % CityProps.street(rng)
	CityProps.car_park(f, 2, 2, f.W - 4, lot - 4, rng, CAR_RATE, 5)
	f.b.begin_building("shop", name)
	f.shell(2, Y, lot, f.W - 4, 20, d, wall, Pal.GLASS, Pal.CONC_D, 20, 8, 4, 4, 8, 2)
	var u := 2
	var names := []
	for s in _split(f.W - 4, 26, 44, rng):
		var shop := pick_shop(rng, s - 6)
		names.append(shop[0])
		storefront(f, u, lot, s, shop, rng, 18)
		f.box(u, Y, lot - 1, 2, 20, 1, wall)
		u += s
	f.box(0, Y + 18, lot - 8, f.W, 2, 8, canopy)
	f.box(2, Y + 20, lot - 1, f.W - 4, 4, 2, canopy)
	CityProps.rooftop(f, 2, Y + 20, lot, f.W - 4, d, rng, 0)
	f.b.end_building()
	# pylon sign listing tenants
	f.b.begin_building("sign", name + " Sign")
	var pu := f.W - 18
	f.box(pu + 5, Y, 4, 3, 30, 3, Pal.METAL_D)
	var ty := Y + 30
	f.box(pu - 2, ty, 4, 18, 9, 2, canopy)
	f.text_c(pu + 7, ty + 2, 3, "PLAZA", Pal.WHITE)
	for i in mini(names.size(), 3):
		var nm: String = names[i]
		var tw := CityBuilder.text_width(nm)
		f.box(pu + 7 - tw / 2 - 2, ty - 8 * (i + 1), 4, tw + 4, 7, 2, Pal.WHITE)
		f.text_c(pu + 7, ty - 8 * (i + 1) + 1, 3, nm, canopy)
	f.b.end_building()

static func drive_thru(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var s := pick_shop(rng, 40, ["BURGERS", "DONUTS", "TACOS", "PIZZA", "CAFE"])
	var label := shop_label(s, rng)
	f.pave(0, 0, f.W, f.D, Pal.ASPHALT)
	var w := mini(f.W - 30, 40)
	var d := 26
	var u0 := (f.W - w) / 2
	var v0 := clampi(f.D / 2 - d / 2, 20, f.D - d - 16)
	# drive lane loop markings
	f.box(u0 - 12, 16, v0 - 10, w + 24, 1, 1, Pal.LINE_Y)
	f.box(u0 - 12, 16, v0 + d + 10, w + 24, 1, 1, Pal.LINE_Y)
	f.box(u0 - 12, 16, v0 - 10, 1, 1, d + 21, Pal.LINE_Y)
	f.box(u0 + w + 11, 16, v0 - 10, 1, 1, d + 21, Pal.LINE_Y)
	f.b.begin_building("restaurant", label)
	f.shell(u0, Y, v0, w, 16, d, s[2], Pal.GLASS, Pal.WHITE, 16, 8, 6, 3, 8, 6)
	f.box(u0 - 2, Y + 16, v0 - 2, w + 4, 3, d + 4, s[4])
	f.box(u0 - 2, Y + 19, v0 - 2, w + 4, 1, d + 4, s[5])
	f.air(u0 + w / 2 - 3, Y + 1, v0, 6, 9, 2)
	f.box(u0 + w, Y + 5, v0 + d / 2 - 3, 1, 5, 6, Pal.GLASS)
	f.box(u0 + w, Y + 11, v0 + d / 2 - 5, 5, 1, 10, s[4])
	f.text_c(u0 + w / 2, Y + 21, v0, s[0], s[3])
	f.b.end_building()
	# pole sign
	f.b.begin_building("sign", label + " Sign")
	var pu := 8
	f.box(pu, Y, 8, 3, 40, 3, Pal.METAL_D)
	var tw := CityBuilder.text_width(s[0], 2)
	f.box(pu + 1 - tw / 2 - 3, Y + 40, 8, tw + 6, 16, 3, s[2])
	f.text_c(pu + 1, Y + 43, 7, s[0], s[3], 2)
	f.box(pu + 1 - tw / 2 - 3, Y + 55, 7, tw + 6, 1, 1, s[6])
	f.b.end_building()
	# menu board + parked cars
	f.box(u0 + w + 4, Y, v0 - 6, 2, 10, 6, Pal.BLACK)
	for i in 3:
		CityProps.parked(f, 6.5 + i * 12, f.D - 12.0, 0, 1, rng, CAR_RATE * 1.5)

static func arcade(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var kind: String = CityProps.pick(rng, ["ARCADE", "BOWLING", "KARAOKE", "CASINO", "CLUB"])
	var label := "%s %s" % [CityProps.pick(rng, ["Neon", "Pixel", "Galaxy", "Retro", "Starlight", "Lucky", "Cosmic"]), kind.capitalize()]
	var side := 2
	var w := f.W - 4
	var sv := rng.randi_range(2, 8)
	var d := clampi(rng.randi_range(40, 70), 30, f.D - sv - 6)
	var h := rng.randi_range(2, 3) * 12 + 10
	var neon: int = CityProps.pick(rng, [Pal.NEON_P, Pal.NEON_B, Pal.NEON_R, Pal.NEON_G, Pal.NEON_Y])
	var neon2: int = CityProps.pick(rng, [Pal.NEON_P, Pal.NEON_B, Pal.NEON_Y])
	f.b.begin_building("entertainment", label)
	f.shell(side, Y, sv, w, h, d, Pal.CHARCOAL, Pal.PURPLE, Pal.BLACK, 12, 10, 6, 3, 6, 4)
	f.bands(side, Y + 18, sv - 1, w, h - 18, 1, Pal.CHARCOAL, neon, 5, 1)
	f.box(side + 4, Y + 1, sv, w - 8, 10, 2, Pal.GLASS_D)
	f.air(side + w / 2 - 5, Y + 1, sv, 10, 9, 2)
	# marquee with chaser lights
	f.box(side + 2, Y + 12, sv - 8, w - 4, 4, 8, Pal.BLACK)
	f.stripes(side + 2, Y + 11, sv - 8, w - 4, 1, 1, Pal.LAMP, Pal.BLACK, 2)
	var sc := 2 if CityBuilder.text_width(kind, 2) < w - 10 else 1
	f.box(side + w / 2 - CityBuilder.text_width(kind, sc) / 2 - 3, Y + h, sv, CityBuilder.text_width(kind, sc) + 6, 5 * sc + 6, 2, Pal.BLACK)
	f.text_c(side + w / 2, Y + h + 3, sv - 1, kind, neon2, sc)
	f.box(side + w / 2 - CityBuilder.text_width(kind, sc) / 2 - 3, Y + h + 5 * sc + 5, sv - 1, CityBuilder.text_width(kind, sc) + 6, 1, 1, neon)
	f.b.end_building()
	f.pave(0, 0, f.W, sv, Pal.CHARCOAL)
	if f.D - sv - d > 30:
		CityProps.car_park(f, 2, sv + d + 4, f.W - 4, f.D - sv - d - 6, rng, CAR_RATE, 3)

static func hotel_small(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var sur := CityProps.surname(rng)
	var label := "Hotel %s" % sur
	var side := rng.randi_range(2, 8)
	var w := f.W - 2 * side
	var sv := rng.randi_range(10, 18)
	var d := clampi(rng.randi_range(36, 60), 30, f.D - sv - 10)
	var floors := rng.randi_range(5, 10)
	var h := 20 + floors * 12
	var wall: int = CityProps.pick(rng, [Pal.CREAM, Pal.WHITE, Pal.BRICK, Pal.BEIGE, Pal.MAROON, Pal.NAVY, Pal.SALMON])
	var accent: int = CityProps.pick(rng, [Pal.GOLD, Pal.RED, Pal.NAVY, Pal.FOREST, Pal.MAROON])
	f.pave(0, 0, f.W, sv, Pal.GREY_L)
	f.b.begin_building("hotel", label)
	f.shell(side, Y, sv, w, 20, d, wall, Pal.GLASS_T, Pal.CONC_D, 20, 9, 7, 2, 14, 3)
	f.shell(side, Y + 20, sv, w, floors * 12, d, wall, Pal.GLASS, Pal.CONC_D, 12, 7, 3, 4, 6, 8)
	# entrance canopy with columns and red carpet
	var cu := side + w / 2
	f.air(cu - 5, Y + 1, sv, 10, 12, 2)
	f.box(cu - 10, Y + 14, sv - 10, 20, 2, 10, accent)
	f.box(cu - 10, Y, sv - 10, 2, 14, 2, Pal.GOLD)
	f.box(cu + 8, Y, sv - 10, 2, 14, 2, Pal.GOLD)
	f.pave(cu - 3, 0, 6, sv, Pal.RED)
	# vertical blade sign "HOTEL"
	f.box(side + 3, Y + 24, sv - 7, 1, 30, 7, accent)
	f.box(side + 2, Y + 24, sv - 7, 1, 30, 1, Pal.NEON_Y)
	f.box(side + 2, Y + 24, sv - 1, 1, 30, 1, Pal.NEON_Y)
	# roof sign
	var nm := "HOTEL " + sur.to_upper()
	var sc := 2 if CityBuilder.text_width(nm, 2) < w - 4 else 1
	f.box(cu - CityBuilder.text_width(nm, sc) / 2, Y + h, sv + 4, 1, 4, 1, Pal.METAL_D)
	f.box(cu + CityBuilder.text_width(nm, sc) / 2, Y + h, sv + 4, 1, 4, 1, Pal.METAL_D)
	f.text_c(cu, Y + h + 4, sv + 4, nm, Pal.NEON_R if rng.randf() < 0.5 else Pal.LAMP, sc, 1)
	cornice(f, side, Y + h - 1, sv, w, d, accent)
	f.b.end_building()
	CityProps.flag(f, 4, 3, accent, Pal.WHITE, 26)
	CityProps.flag(f, f.W - 5, 3, accent, Pal.WHITE, 26)
	if f.D - sv - d > 30:
		CityProps.pool(f, side + 6, sv + d + 6, mini(w - 12, 36), mini(f.D - sv - d - 12, 18))

static func market_hall(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var label := "%s Market Hall" % CityProps.street(rng)
	var side := 4
	var w := f.W - 2 * side
	var sv := rng.randi_range(18, 26)
	var d := clampi(rng.randi_range(50, 80), 36, f.D - sv - 6)
	var wall: int = CityProps.pick(rng, [Pal.BRICK, Pal.BRICK_D, Pal.CREAM, Pal.TERRACOTTA])
	f.pave(0, 0, f.W, sv, Pal.SIDEWALK)
	f.b.begin_building("market", label)
	f.shell(side, Y, sv, w, 24, d, wall, Pal.GLASS, Pal.CONC_D, 24, 10, 6, 6, 14, 3)
	f.gable_v(side - 2, Y + 24, sv - 2, w + 4, w / 2 + 2, d + 4, Pal.METAL_D)
	f.gable_v(side + 2, Y + 24, sv - 2, w - 4, w / 2 - 2, 1, Pal.GLASS)
	f.air(side + w / 2 - 6, Y + 1, sv, 12, 14, 2)
	f.box(side + w / 2 - 8, Y + 15, sv - 1, 16, 2, 1, Pal.WHITE)
	f.sign_c(side + w / 2, Y + 17, sv - 1, "MARKET", Pal.FOREST, Pal.CREAM, 1)
	f.b.end_building()
	# stalls with striped canopies
	var k := 4
	var cols := [Pal.RED, Pal.GREEN, Pal.BLUE, Pal.ORANGE, Pal.PURPLE]
	while k < f.W - 14:
		var c: int = cols[rng.randi() % cols.size()]
		f.box(k, Y, sv / 2 - 3, 10, 4, 5, Pal.WOOD)
		f.noise(k + 1, Y + 4, sv / 2 - 2, 8, 1, 3, Pal.FLOWER_Y, Pal.FLOWER_R, 120)
		f.box(k, Y, sv / 2 - 4, 1, 10, 1, Pal.WOOD_D)
		f.box(k + 9, Y, sv / 2 - 4, 1, 10, 1, Pal.WOOD_D)
		f.stripes(k - 1, Y + 10, sv / 2 - 5, 12, 1, 8, c, Pal.WHITE, 2)
		k += 16
	f.zone(2, 1, f.W - 4, sv - 2)

# ================================================================ residential

static func house(f: CityFrame, rng: RandomNumberGenerator, style: int) -> void:
	f.ground(Pal.GRASS)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.GRASS, Pal.GRASS2, 50)
	var wall: int = CityProps.pick(rng, WALLS_RES)
	var roof: int = CityProps.pick(rng, ROOFS)
	var glass := _glass(rng, wall)
	var side := rng.randi_range(3, 5)
	var garage := f.W >= 44 and rng.randf() < 0.5
	var lane := 16 if garage else 11
	var left := rng.randf() < 0.5
	var hw := clampi(rng.randi_range(24, 40), 16, f.W - 2 * side - lane - 2)
	var hu := side + lane + 2 if left else side
	var du := side if left else hu + hw + 2
	var sv := rng.randi_range(10, 20)
	var hd := clampi(rng.randi_range(24, 36), 20, f.D - sv - 20)
	var floors := 2 if (style == 1 or style == 4 or rng.randf() < 0.4) else 1
	if style == 5:
		floors = 1
	var hh := floors * 12 + 1
	var label := "%s House" % CityProps.surname(rng) if rng.randf() < 0.7 else "%d %s Street" % [rng.randi_range(2, 199), CityProps.street(rng)]
	var door_c: int = CityProps.pick(rng, DOORS)
	var door_u := hu + hw / 2 - 2 + rng.randi_range(-hw / 5, hw / 5)
	f.b.begin_building("house", label)
	f.shell(hu, Y, sv, hw, hh, hd, wall, glass, Pal.WOOD, 12, rng.randi_range(7, 10), rng.randi_range(3, 5), 4, 5, 3)
	# window shutters / sills
	if rng.randf() < 0.4:
		f.box(hu + 1, Y + 3, sv - 1, hw - 2, 1, 1, CityProps.pick(rng, TRIMS))
	# roof
	match style:
		0, 1:
			f.gable_u(hu - 2, Y + hh, sv - 2, hw + 4, hd / 2 + 3, hd + 4, roof)
			if rng.randf() < 0.5:
				# dormer
				f.box(hu + hw / 2 - 4, Y + hh + 2, sv + 2, 8, 7, 6, wall)
				f.box(hu + hw / 2 - 2, Y + hh + 3, sv + 1, 4, 4, 1, glass)
				f.gable_v(hu + hw / 2 - 5, Y + hh + 9, sv + 1, 10, 5, 8, roof)
		2, 3:
			f.gable_v(hu - 2, Y + hh, sv - 2, hw + 4, hw / 2 + 3, hd + 4, roof)
			f.box(hu + hw / 2 - 2, Y + hh + 3, sv - 1, 4, 4, 1, glass)
		4:
			f.hip(hu - 2, Y + hh, sv - 2, hw + 4, mini(hw, hd) / 2 + 2, hd + 4, roof)
		5:
			# L-shaped bungalow: wing towards the street
			var ww := hw / 2
			f.shell(hu, Y, sv - 10, ww, hh, 12, wall, glass, Pal.WOOD, 12, 7, 4, 4, 5, 3)
			f.hip(hu - 2, Y + hh, sv - 2, hw + 4, mini(hw, hd) / 2 + 2, hd + 4, roof)
			f.hip(hu - 2, Y + hh, sv - 12, ww + 4, ww / 2 + 2, 16, roof)
		_:
			# modern flat roof with an upper box offset
			f.box(hu - 2, Y + hh, sv - 2, hw + 4, 2, hd + 4, Pal.CHARCOAL)
			if floors == 1 or rng.randf() < 0.6:
				f.shell(hu + hw / 3, Y + hh + 2, sv + 4, hw * 2 / 3 + 2, 13, hd - 6, Pal.WHITE if wall != Pal.WHITE else Pal.CHARCOAL, Pal.GLASS_D, Pal.WOOD, 12, 10, 8, 3, 7, 3)
				f.box(hu + hw / 3 - 1, Y + hh + 15, sv + 3, hw * 2 / 3 + 4, 1, hd - 4, Pal.CHARCOAL)
			f.box(hu + 2, Y + 2, sv, hw / 2, 9, 1, Pal.GLASS_D)
	# door + porch
	if style != 5:
		f.box(door_u, Y + 1, sv, 4, 8, 1, door_c)
		f.box(door_u - 3, Y, sv - 4, 10, 1, 4, Pal.CONC_L)
		if style < 4 and rng.randf() < 0.6:
			f.box(door_u - 3, Y + 10, sv - 5, 10, 1, 5, roof)
			f.box(door_u - 3, Y + 1, sv - 5, 1, 9, 1, Pal.WHITE)
			f.box(door_u + 6, Y + 1, sv - 5, 1, 9, 1, Pal.WHITE)
	else:
		f.box(hu + hw / 2 + 2, Y + 1, sv, 4, 8, 1, door_c)
	# chimney
	if style < 5 and rng.randf() < 0.6:
		var cu := hu + (3 if rng.randf() < 0.5 else hw - 7)
		f.box(cu, Y + hh - 2, sv + hd / 2 - 2, 4, hd / 2 + 6, 4, Pal.BRICK_D if wall != Pal.BRICK_D else Pal.STONE)
	# garage
	if garage:
		f.box(du, Y, sv + 2, lane, 13, 22, wall)
		f.air(du + 2, Y + 1, sv + 4, lane - 4, 11, 18)
		f.bands(du + 2, Y + 1, sv + 2, lane - 4, 10, 1, Pal.WHITE, Pal.GREY_L, 1, 1)
		f.box(du - 1, Y + 13, sv + 1, lane + 2, 2, 24, roof if style < 6 else Pal.CHARCOAL)
	f.b.end_building()
	# driveway + car
	f.pave(du + 1, 0, lane - 2, sv + 2, Pal.CONC)
	CityProps.parked(f, du + lane * 0.5, sv * 0.5 + 1.0, 0, -1, rng, CAR_RATE * 1.4)
	# path, fence, mailbox, front garden
	f.pave(door_u, 0, 4, sv - 4, Pal.SIDEWALK)
	match rng.randi() % 3:
		0:
			if left:
				f.fence(du + lane, 0, door_u - du - lane, true, Pal.WHITE, 4)
				f.fence(door_u + 4, 0, f.W - door_u - 4, true, Pal.WHITE, 4)
			else:
				f.fence(0, 0, door_u, true, Pal.WHITE, 4)
				f.fence(door_u + 4, 0, du - door_u - 4, true, Pal.WHITE, 4)
		1:
			if left:
				CityProps.hedge(f, door_u + 5, 0, maxi(f.W - door_u - 6, 1), 3)
			else:
				CityProps.hedge(f, 1, 0, maxi(door_u - 2, 1), 3)
		_:
			if door_u - hu > 8:
				f.flowerbed(hu + 1, sv - 5, door_u - hu - 4, 3)
	f.box(door_u + 6, Y, 1, 1, 4, 1, Pal.WOOD_D)
	f.box(door_u + 5, Y + 4, 1, 3, 2, 2, CityProps.pick(rng, [Pal.RED, Pal.BLACK, Pal.BLUE, Pal.METAL]))
	if rng.randf() < 0.5:
		f.tree(hu + hw - 4 if left else 6, sv / 2, 4)
	# back garden
	var by := sv + hd + 2
	var bd := f.D - by - 1
	f.fence(0, by, bd, false, Pal.WOOD, 5)
	f.fence(f.W - 1, by, bd, false, Pal.WOOD, 5)
	f.fence(0, f.D - 1, f.W, true, Pal.WOOD, 5)
	f.box(hu + 2, Y, by - 2, 10, 1, 6, Pal.WOOD) # deck
	var extra := rng.randi() % 6
	if extra == 0 and bd > 26 and f.W > 34:
		CityProps.pool(f, 6, by + 6, mini(f.W - 12, 26), 14)
		f.box(6, Y, by + 22, 4, 1, 8, Pal.WHITE)
	elif extra == 1 and bd > 20:
		# shed
		f.box(f.W - 14, Y, f.D - 14, 10, 9, 10, Pal.WOOD_D)
		f.gable_u(f.W - 15, Y + 9, f.D - 15, 12, 6, 12, roof)
		f.box(f.W - 11, Y + 1, f.D - 15, 4, 7, 1, Pal.WOOD)
	elif extra == 2 and bd > 20:
		# vegetable patch
		f.stripes(4, 16, by + 8, mini(f.W - 8, 20), 1, 14, Pal.DIRT, Pal.LEAF, 2)
		f.noise(4, Y, by + 8, mini(f.W - 8, 20), 2, 14, Pal.AIR, Pal.LIME, 50)
	elif extra == 3 and bd > 20:
		# trampoline
		f.cyl(f.W / 2 - 7, Y + 3, by + 10, 14, 1, 14, Pal.BLACK)
		f.cyl(f.W / 2 - 8, Y + 3, by + 9, 16, 1, 16, Pal.BLUE)
		f.cyl(f.W / 2 - 7, Y + 3, by + 10, 14, 1, 14, Pal.BLACK)
		f.box(f.W / 2 - 6, Y, by + 16, 1, 3, 1, Pal.METAL_D)
		f.box(f.W / 2 + 5, Y, by + 16, 1, 3, 1, Pal.METAL_D)
	elif extra == 4 and bd > 16:
		# washing line
		f.box(4, Y, by + 8, 1, 10, 1, Pal.METAL)
		f.box(f.W - 5, Y, by + 8, 1, 10, 1, Pal.METAL)
		f.box(4, Y + 9, by + 8, f.W - 8, 1, 1, Pal.WHITE)
		f.noise(6, Y + 5, by + 8, f.W - 12, 4, 1, Pal.AIR, Pal.PINK, 90)
	var nt := clampi(bd / 30, 0, 3)
	for i in nt:
		f.tree(rng.randi_range(6, f.W - 7), f.D - 8 - i * 22, rng.randi() % 3)

static func townhouses(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.GRASS)
	var n := clampi(f.W / rng.randi_range(18, 26), 3, 8)
	var uw := f.W / n
	var sv := rng.randi_range(6, 12)
	var hd := clampi(rng.randi_range(30, 40), 24, f.D - sv - 16)
	var floors := rng.randi_range(2, 3)
	var hh := floors * 12 + 1
	var uniform := rng.randf() < 0.4
	var base_wall: int = CityProps.pick(rng, WALLS_RES)
	var roof: int = CityProps.pick(rng, ROOFS)
	var label := "%s Row" % CityProps.street(rng)
	f.b.begin_building("townhouses", label)
	for i in n:
		var u := i * uw
		var w := uw if i < n - 1 else f.W - u
		var wall: int = base_wall if uniform else CityProps.pick(rng, WALLS_RES)
		f.shell(u, Y, sv, w, hh, hd, wall, Pal.GLASS, Pal.WOOD, 12, 6, 3, 4, 6, 4)
		f.box(u, Y, sv, 1, hh, hd, Pal.WHITE if uniform else wall)
		var dc: int = CityProps.pick(rng, DOORS)
		f.box(u + 3, Y + 3, sv, 4, 8, 1, dc)
		f.box(u + 2, Y, sv - 4, 6, 3, 4, Pal.CONC_L) # stoop
		f.box(u + 2, Y + 2, sv - 4, 6, 1, 1, Pal.CONC_L)
		f.box(u + 2, Y + 1, sv - 2, 6, 1, 2, Pal.CONC_L)
		if rng.randf() < 0.5:
			f.box(u + w - 9, Y + 13, sv - 2, 6, 1, 2, Pal.WHITE)
			f.box(u + w - 9, Y + 14, sv - 2, 6, 2, 1, Pal.METAL_D)
		f.gable_u(u, Y + hh, sv - 1, w, hd / 2 + 1, hd + 2, roof if uniform else CityProps.pick(rng, ROOFS))
		if rng.randf() < 0.4:
			f.box(u + w / 2 - 3, Y + hh + 1, sv + 1, 6, 6, 5, wall)
			f.box(u + w / 2 - 2, Y + hh + 2, sv, 4, 3, 1, Pal.GLASS)
			f.box(u + w / 2 - 4, Y + hh + 7, sv, 8, 1, 7, roof)
		f.box(u + w - 4, Y + hh + 2, sv + hd / 2 - 2, 3, hd / 2 + 2, 3, Pal.BRICK_D)
		# front railings
		f.fence(u + 9, 1, w - 10, true, Pal.BLACK, 3)
	f.b.end_building()
	for i in n:
		var u := i * uw
		f.fence(u, sv + hd, f.D - sv - hd, false, Pal.WOOD, 5)
		if rng.randf() < 0.5:
			f.tree(u + uw / 2, f.D - 10, rng.randi() % 3)
	f.fence(0, f.D - 1, f.W, true, Pal.WOOD, 5)

static func apartments(f: CityFrame, rng: RandomNumberGenerator, shops: bool) -> void:
	var label := "%s %s" % [CityProps.pick(rng, CityProps.STREETS + CityProps.SURNAMES), CityProps.pick(rng, ["Court", "Apartments", "Mansions", "House", "Lofts", "Gardens"])]
	var side := rng.randi_range(4, 10)
	var w := f.W - 2 * side
	var sv := rng.randi_range(6, 16)
	var d := clampi(rng.randi_range(34, 56), 28, f.D - sv - 10)
	var floors := rng.randi_range(4, 8)
	var gf := 16 if shops else 14
	var h := gf + floors * 12
	var wall: int = CityProps.pick(rng, [Pal.BRICK, Pal.BRICK_D, Pal.TAN, Pal.CREAM, Pal.CONC_L, Pal.GREY_L, Pal.TERRACOTTA, Pal.SALMON])
	var trim: int = CityProps.pick(rng, TRIMS)
	f.ground(Pal.GRASS if not shops else Pal.SIDEWALK)
	f.pave(0, 0, f.W, sv, Pal.SIDEWALK)
	f.b.begin_building("apartments", label)
	f.shell(side, Y, sv, w, gf, d, wall, Pal.GLASS, Pal.CONC_D, gf, 8, 4, 4, 7, 3)
	f.shell(side, Y + gf, sv, w, floors * 12, d, wall, Pal.GLASS, Pal.WOOD, 12, 8, 4, 4, 6, 6)
	if shops:
		var u := side
		for s in _split(w, 28, 50, rng):
			storefront(f, u, sv, s, pick_shop(rng, s - 6), rng, gf)
			u += s
	else:
		var cu := side + w / 2
		f.air(cu - 4, Y + 1, sv, 8, 10, 2)
		f.box(cu - 7, Y + 11, sv - 6, 14, 1, 6, trim)
		var num := str(rng.randi_range(1, 99))
		f.text_c(cu, Y + 13, sv - 1, num, Pal.WHITE if wall != Pal.WHITE else Pal.BLACK)
	var bal := rng.randi() % 3
	if bal == 0:
		balconies(f, side + 2, Y + gf + 12, sv, w - 4, floors - 1, 12, Pal.METAL_D, 3, 10)
	elif bal == 1:
		balconies(f, side + 2, Y + gf + 12, sv, w - 4, floors - 1, 12, Pal.GLASS_T, 4, 0)
	# brick banding
	if wall == Pal.BRICK or wall == Pal.BRICK_D:
		var ky := Y + gf + 11
		while ky < Y + h - 2:
			f.box(side, ky, sv - 1, w, 1, 1, Pal.CONC_L)
			ky += 24
	cornice(f, side, Y + h - 1, sv, w, d, trim)
	CityProps.rooftop(f, side, Y + h + 1, sv, w, d, rng, 1 if rng.randf() < 0.5 else -1)
	f.b.end_building()
	var by := sv + d + 4
	if f.D - by > 30:
		CityProps.car_park(f, 2, by, f.W - 4, f.D - by - 2, rng, CAR_RATE, 4)
	else:
		trees_row(f, 8, f.D - 6, f.W - 16, 20, 0)

static func park_lot(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.GRASS)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.GRASS, Pal.GRASS2, 70)
	f.pave(f.W / 2 - 3, 0, 6, f.D, Pal.SIDEWALK)
	if f.W >= 44 and f.D >= 40:
		CityProps.playground(f, 2, f.D / 2 - 15)
		f.zone(2, 2, f.W - 4, f.D - 4)
	for i in rng.randi_range(2, 5):
		f.tree(rng.randi_range(5, f.W - 6), rng.randi_range(6, f.D - 7), rng.randi() % 3)
	f.bench(f.W / 2 + 4, 10, false)
	CityProps.hedge(f, 0, 0, f.W / 2 - 4, 2, 3)
	CityProps.hedge(f, f.W / 2 + 4, 0, f.W / 2 - 4, 2, 3)

# ================================================================ industrial

static func _company(rng: RandomNumberGenerator, words: Array) -> String:
	return "%s %s" % [CityProps.surname(rng), CityProps.pick(rng, words)]

static func warehouse(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := _company(rng, ["Logistics", "Freight", "Storage", "Distribution", "Imports", "Supply Co"])
	f.pave(0, 0, f.W, f.D, Pal.CONC)
	var side := 4
	var w := f.W - 2 * side
	var yard := clampi(rng.randi_range(30, 50), 24, f.D / 2)
	var d := f.D - yard - 8
	var h := rng.randi_range(28, 44)
	var c: int = CityProps.pick(rng, [Pal.METAL, Pal.BLUE, Pal.GREY_L, Pal.TEAL, Pal.CONC_L, Pal.RUST, Pal.WHITE, Pal.OLIVE])
	var c2: int = CityProps.SHADE.get(c, Pal.METAL_D)
	f.b.begin_building("warehouse", name)
	f.stripes(side, Y, yard, w, h, d, c, c2, 2)
	hollow(f, side, Y, yard, w, h, d, Pal.CONC_D, 100)
	f.box(side, Y, yard, w, 3, d, Pal.CONC_D)
	if rng.randf() < 0.5:
		f.gable_u(side - 1, Y + h, yard - 1, w + 2, mini(10, d / 2), d + 2, Pal.METAL_D)
	else:
		f.box(side - 1, Y + h, yard - 1, w + 2, 2, d + 2, Pal.METAL_D)
	# loading docks
	var nd := clampi(w / 24, 1, 8)
	var step := w / nd
	for i in nd:
		var du := side + i * step + step / 2 - 7
		f.box(du - 1, Y, yard - 6, 16, 4, 6, Pal.CONC_D)
		f.bands(du, Y + 4, yard, 14, 14, 1, Pal.GREY_L, Pal.METAL_D, 1, 1)
		f.hazard(du - 2, Y + 4, yard - 1, 1, 15, 1, Pal.YELLOW, Pal.BLACK, 2)
		f.hazard(du + 15, Y + 4, yard - 1, 1, 15, 1, Pal.YELLOW, Pal.BLACK, 2)
		f.box(du + 6, Y + 19, yard - 1, 2, 1, 1, Pal.LAMP)
	var nm := name.to_upper()
	var sc := 2 if CityBuilder.text_width(nm, 2) < w - 8 else 1
	if CityBuilder.text_width(nm, sc) < w - 4:
		f.box(side + w / 2 - CityBuilder.text_width(nm, sc) / 2 - 2, Y + h - 5 * sc - 6, yard - 1, CityBuilder.text_width(nm, sc) + 4, 5 * sc + 4, 1, Pal.WHITE)
		f.text_c(side + w / 2, Y + h - 5 * sc - 4, yard - 2, nm, Pal.NAVY, sc)
	f.air(side + 4, Y + 1, yard, 4, 8, 2) # staff door
	f.b.end_building()
	# yard: trucks, pallets, fence
	f.box(0, 16, yard / 2, f.W, 1, 1, Pal.LINE_Y)
	for i in rng.randi_range(1, 2):
		f.spawn("truck", side + step * (i + 0.5), yard * 0.6, 0, 1)
	for i in rng.randi_range(2, 5):
		var pu := rng.randi_range(2, f.W - 8)
		f.box(pu, Y, rng.randi_range(2, 6), 6, rng.randi_range(2, 6), 6, Pal.WOOD)
	f.fence(0, 0, f.W / 2 - 10, true, Pal.METAL, 8)
	f.fence(f.W / 2 + 10, 0, f.W / 2 - 10, true, Pal.METAL, 8)

static func factory(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := _company(rng, ["Steelworks", "Manufacturing", "Works", "Industries", "Foundry", "Plastics", "Motors", "Chemicals"])
	f.pave(0, 0, f.W, f.D, Pal.CONC_D)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.CONC_D, Pal.CONC, 60)
	var side := 4
	var sv := rng.randi_range(14, 24)
	var w := clampi(int(f.W * rng.randf_range(0.6, 0.8)), 40, f.W - 2 * side)
	var d := clampi(int(f.D * rng.randf_range(0.45, 0.65)), 40, f.D - sv - 20)
	var h := rng.randi_range(26, 40)
	var wall: int = CityProps.pick(rng, [Pal.BRICK, Pal.BRICK_D, Pal.CONC, Pal.METAL, Pal.TAN])
	f.b.begin_building("factory", name)
	f.shell(side, Y, sv, w, h, d, wall, Pal.GLASS_D, Pal.CONC_D, 100, 8, 5, 8, 14, 3)
	# sawtooth roof (teeth along u, glazing faces the street side)
	var tooth := rng.randi_range(10, 16)
	var k := 0
	while k + tooth <= d:
		f.wedge("+v", side, Y + h, sv + k, w, tooth / 2 + 2, tooth, Pal.METAL_D)
		f.box(side, Y + h, sv + k, w, tooth / 2 + 1, 1, Pal.GLASS)
		k += tooth
	f.bands(side + w / 2 - 10, Y + 1, sv, 20, 18, 1, Pal.GREY, Pal.METAL_D, 1, 1)
	var nm := name.to_upper()
	if CityBuilder.text_width(nm) < w - 8:
		f.text_c(side + w / 2, Y + h - 8, sv - 1, nm, Pal.WHITE)
	f.b.end_building()
	# chimneys
	var nch := rng.randi_range(1, 3)
	for i in nch:
		var cu := side + w + 4 + (i % 2) * 12
		var cv := sv + 6 + i * 16
		if cu + 10 > f.W:
			cu = side + 6 + i * 14
			cv = sv + d + 6
		var ch := rng.randi_range(80, 160)
		f.b.begin_building("chimney", "%s Chimney" % name)
		f.cyl(cu, Y, cv, 10, 6, 10, Pal.CONC)
		if rng.randf() < 0.5:
			f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, cu + 1, Y + 6, cv + 1, 8, ch, 8, Pal.WHITE, Pal.RED, Vox.bands_param(10, 10))
		else:
			f.cyl(cu + 1, Y + 6, cv + 1, 8, ch, 8, Pal.BRICK_D)
		f.prim(Vox.SH_CYL_Y, Vox.F_AIR, cu + 3, Y + ch - 4, cv + 3, 4, 10, 4, 0)
		f.box(cu + 4, Y + ch + 6, cv + 4, 1, 1, 1, Pal.NEON_R)
		f.b.end_building()
	# silos
	if f.D - sv - d > 34 or rng.randf() < 0.5:
		var ns := rng.randi_range(2, 4)
		var sd := 14
		for i in ns:
			var su := side + 4 + i * (sd + 3)
			var svv := mini(sv + d + 6, f.D - sd - 3)
			if su + sd > f.W:
				break
			var sh := rng.randi_range(40, 64)
			f.b.begin_building("silo", "%s Silo %d" % [name, i + 1])
			f.cyl(su, Y, svv, sd, sh, sd, Pal.METAL if i % 2 == 0 else Pal.GREY_L)
			f.ell(su, Y + sh - 5, svv, sd, 10, sd, Pal.METAL_D)
			f.box(su + sd / 2, Y, svv - 1, 1, sh, 1, Pal.METAL_D)
			f.b.end_building()
	# pipes and yard props
	f.cyl_u(side, Y + 18, sv - 4, w, 3, 3, Pal.METAL_D)
	f.box(side + 4, Y, sv - 4, 2, 18, 2, Pal.METAL_D)
	f.box(side + w - 6, Y, sv - 4, 2, 18, 2, Pal.METAL_D)
	f.spawn("truck", side + w * 0.5, sv * 0.45, 1, 0)
	f.fence(0, 0, f.W, true, Pal.METAL, 8)
	f.air(f.W / 2 - 10, Y, 0, 20, 8, 1)

static func container_yard(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := _company(rng, ["Container Depot", "Shipping", "Intermodal"])
	f.pave(0, 0, f.W, f.D, Pal.ASPHALT)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.ASPHALT, Pal.CONC_D, 30)
	var along := f.W >= 60
	var cols := (f.W - 12) / (26 if along else 11)
	var rows := (f.D - 40) / (11 if along else 26)
	CityProps.container_stack(f, 6, 30, cols, mini(rows, 8), 4, along, rng)
	# portacabin office
	f.b.begin_building("office", name + " Office")
	f.box(4, Y, 6, 24, 10, 10, Pal.WHITE)
	f.box(4, Y + 10, 6, 24, 1, 10, Pal.METAL_D)
	f.box(8, Y + 3, 5, 6, 4, 1, Pal.GLASS)
	f.box(18, Y + 1, 5, 4, 8, 1, Pal.BLUE)
	f.b.end_building()
	# gantry crane straddling the stacks
	if f.W > 50:
		var gu := rng.randi_range(4, f.W - 10)
		f.b.begin_building("crane", name + " Gantry")
		var gv0 := 26
		var gv1 := mini(30 + rows * (11 if along else 26) + 4, f.D - 4)
		f.box(gu, Y, gv0, 4, 52, 4, Pal.ORANGE)
		f.box(gu, Y, gv1 - 4, 4, 52, 4, Pal.ORANGE)
		f.box(gu, Y + 52, gv0, 4, 4, gv1 - gv0, Pal.ORANGE)
		f.box(gu - 2, Y + 56, gv0 + (gv1 - gv0) / 2 - 4, 8, 6, 8, Pal.ORANGE)
		f.box(gu + 1, Y + 44, gv0 + (gv1 - gv0) / 2, 1, 8, 1, Pal.BLACK)
		f.b.end_building()
	f.spawn("truck", f.W * 0.6, 14, 1, 0)
	f.fence(0, 0, f.W / 2 - 12, true, Pal.METAL, 8)
	f.fence(f.W / 2 + 12, 0, f.W / 2 - 12, true, Pal.METAL, 8)
	CityProps.light_mast(f, f.W - 8, 20, 50)

static func workshop(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var kind: String = CityProps.pick(rng, ["AUTO REPAIR", "GARAGE", "TYRES", "BODY SHOP", "MOTORS"])
	var label := "%s %s" % [CityProps.surname(rng), kind.capitalize()]
	f.pave(0, 0, f.W, f.D, Pal.CONC)
	var side := 4
	var w := f.W - 2 * side
	var sv := rng.randi_range(16, 26)
	var d := clampi(rng.randi_range(30, 46), 24, f.D - sv - 10)
	var wall: int = CityProps.pick(rng, [Pal.CONC_L, Pal.WHITE, Pal.METAL, Pal.YELLOW, Pal.BLUE, Pal.RED])
	f.b.begin_building("workshop", label)
	f.shell(side, Y, sv, w, 22, d, wall, Pal.GLASS, Pal.CONC_D, 22, 8, 4, 12, 5, 2)
	var nb := clampi(w / 22, 1, 5)
	for i in nb:
		var bu := side + 4 + i * 22
		f.air(bu, Y + 1, sv, 16, 15, 2)
		f.hazard(bu - 1, Y + 1, sv - 1, 1, 15, 1, Pal.YELLOW, Pal.BLACK, 2)
		if rng.randf() < 0.6:
			f.spawn("car", bu + 8.0, sv + d * 0.5, 0, -1)
	f.box(side, Y + 22, sv - 1, w, 2, d + 2, Pal.CHARCOAL)
	f.sign_c(side + w / 2, Y + 24, sv, kind, Pal.WHITE, Pal.RED, 1 if CityBuilder.text_width(kind, 2) > w - 8 else 2)
	f.b.end_building()
	# tyre stacks + cars waiting
	for i in rng.randi_range(2, 4):
		var tu := rng.randi_range(2, f.W - 8)
		for k in rng.randi_range(2, 5):
			f.cyl(tu, Y + k * 2, 3, 6, 2, 6, Pal.BLACK)
	for i in 2:
		CityProps.parked(f, 10.0 + i * 14, sv * 0.5, 0, -1, rng, CAR_RATE * 2.0)
	# back yard: car storage lot or containers + sheds
	var by := sv + d + 6
	if f.D - by > 36:
		if rng.randf() < 0.5:
			CityProps.car_park(f, 4, by, f.W - 8, f.D - by - 4, rng, CAR_RATE, 3)
		else:
			var along := f.W >= 60
			CityProps.container_stack(f, 6, by + 4, (f.W - 12) / (26 if along else 11), mini((f.D - by - 8) / (11 if along else 26), 6), 2, along, rng)
		f.fence(0, f.D - 1, f.W, true, Pal.METAL, 8)

static func tank_farm(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := _company(rng, ["Fuel Depot", "Oil Terminal", "Chemical Storage", "Gas Co"])
	f.pave(0, 0, f.W, f.D, Pal.CONC_D)
	var rad := rng.randi_range(12, 20)
	var s := rad * 2 + 10
	var nu := maxi((f.W - 8) / s, 1)
	var nv := maxi((f.D - 30) / s, 1)
	var k := 0
	for i in nu:
		for j in nv:
			var cu := 4 + i * s + 5
			var cv := 24 + j * s + 5
			f.box(cu - 4, Y, cv - 4, rad * 2 + 8, 3, rad * 2 + 8, Pal.CONC)
			f.box(cu - 2, Y, cv - 2, rad * 2 + 4, 3, rad * 2 + 4, Pal.CONC_D)
			var th := rng.randi_range(20, 36)
			f.b.begin_building("tank", "%s Tank %d" % [name, k + 1])
			f.cyl(cu, Y, cv, rad * 2, th, rad * 2, Pal.WHITE if rng.randf() < 0.6 else Pal.GREY_L)
			f.ell(cu, Y + th - 3, cv, rad * 2, 6, rad * 2, Pal.GREY_L)
			f.box(cu + rad - 1, Y, cv - 1, 2, th, 1, Pal.METAL_D)
			if rad > 14:
				f.text_c(cu + rad, Y + th / 2, cv - 1, str(k + 1), Pal.RED, 2)
			f.b.end_building()
			k += 1
	f.cyl_u(4, Y + 4, 18, f.W - 8, 2, 2, Pal.YELLOW)
	f.cyl_u(4, Y + 7, 18, f.W - 8, 2, 2, Pal.METAL_D)
	f.spawn("truck", f.W * 0.5, 9.0, 1, 0)
	f.fence(0, 0, f.W, true, Pal.METAL, 8)
	f.air(f.W / 2 - 10, Y, 0, 20, 8, 1)

static func scrapyard(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := "%s Scrap & Salvage" % CityProps.surname(rng)
	f.pave(0, 0, f.W, f.D, Pal.DIRT)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.DIRT, Pal.CONC_D, 80)
	for i in rng.randi_range(4, 8):
		var pw := rng.randi_range(16, 34)
		var pu := rng.randi_range(2, maxi(f.W - pw - 2, 2))
		var pv := rng.randi_range(24, maxi(f.D - pw - 2, 24))
		f.ell_noise(pu, Y - 4, pv, pw, rng.randi_range(14, 26), pw, Pal.RUST, Pal.METAL_D, 110)
	# crushed car cubes
	for i in rng.randi_range(4, 10):
		var cols := [Pal.RED, Pal.BLUE, Pal.GREEN, Pal.YELLOW, Pal.WHITE, Pal.RUST]
		var cu := 6 + (i % 5) * 9
		f.box(cu, Y + (i / 5) * 5, 8, 8, 5, 6, cols[rng.randi() % cols.size()])
	f.b.begin_building("crane", name + " Crane")
	var cu2 := f.W - 16
	f.box(cu2, Y, f.D / 2, 10, 8, 14, Pal.YELLOW)
	f.box(cu2 + 2, Y + 8, f.D / 2 + 2, 6, 6, 6, Pal.GLASS)
	f.box(cu2 + 4, Y + 8, f.D / 2 - 20, 2, 2, 22, Pal.YELLOW)
	f.wedge("+v", cu2 + 4, Y + 10, f.D / 2 - 20, 2, 24, 22, Pal.YELLOW)
	f.b.end_building()
	f.b.begin_building("office", name)
	f.box(f.W - 26, Y, 4, 22, 10, 10, Pal.METAL)
	f.box(f.W - 26, Y + 10, 4, 22, 1, 10, Pal.RUST)
	f.sign_c(f.W - 15, Y + 11, 4, "SCRAP", Pal.YELLOW, Pal.BLACK)
	f.b.end_building()
	f.box(0, Y, 0, f.W / 2 - 10, 8, 1, Pal.METAL_D)
	f.stripes(0, Y, 0, f.W / 2 - 10, 8, 1, Pal.METAL_D, Pal.RUST, 4)
	f.stripes(f.W / 2 + 10, Y, 0, f.W / 2 - 10, 8, 1, Pal.METAL_D, Pal.RUST, 4)
	f.spawn("truck", f.W * 0.5, 14, 0, -1)

static func bus_depot(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.pave(0, 0, f.W, f.D, Pal.ASPHALT)
	var side := 4
	var w := f.W - 2 * side
	var sv := 30
	var d := clampi(f.D - sv - 10, 40, 80)
	f.b.begin_building("depot", "City Bus Depot")
	f.box(side, Y, sv, w, 30, d, Pal.CONC_L)
	f.air(side + 2, Y, sv, w - 4, 26, d - 2)
	var k := side
	while k < side + w - 2:
		f.box(k, Y, sv, 2, 28, 2, Pal.CONC_D)
		k += 20
	f.box(side - 2, Y + 28, sv - 6, w + 4, 2, d + 6, Pal.METAL_D)
	f.sign_c(side + w / 2, Y + 30, sv - 4, "BUS DEPOT", Pal.BLUE, Pal.WHITE, 2)
	f.b.end_building()
	var n := clampi((w - 8) / 20, 1, 5)
	for i in n:
		var bu := side + 10 + i * 20
		f.box(bu - 6, 16, sv + 4, 1, 1, d - 10, Pal.LINE_W)
		f.spawn("bus", bu + 4.0, sv + d * 0.5, 0, -1)
	f.fence(0, 0, f.W / 2 - 14, true, Pal.METAL, 8)
	f.fence(f.W / 2 + 14, 0, f.W / 2 - 14, true, Pal.METAL, 8)

# ================================================================ waterfront

static func beach_hotel(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := "%s %s" % [CityProps.pick(rng, ["Seaview", "Ocean", "Coral", "Bayside", "Sunset", "Palm", "Lagoon", "Marina"]), CityProps.pick(rng, ["Resort", "Hotel", "Suites", "Inn"])]
	f.ground(Pal.SAND_D)
	var side := 6
	var w := f.W - 2 * side
	var sv := rng.randi_range(14, 22)
	var d := clampi(rng.randi_range(36, 56), 30, f.D - sv - 30)
	var floors := rng.randi_range(4, 9)
	var wall: int = CityProps.pick(rng, [Pal.WHITE, Pal.CREAM, Pal.PEACH, Pal.MINT, Pal.SKY, Pal.SALMON])
	var accent: int = CityProps.pick(rng, [Pal.TEAL, Pal.CYAN, Pal.ORANGE, Pal.NAVY, Pal.SALMON])
	f.pave(0, 0, f.W, sv, Pal.CONC_L)
	f.b.begin_building("hotel", name)
	var steps := rng.randf() < 0.5
	for i in floors:
		var inset := (i / 2) * 6 if steps else 0
		if d - inset < 14:
			break
		var ly := Y + i * 12
		f.shell(side, ly, sv + inset, w, 13 if i == floors - 1 else 12, d - inset, wall, Pal.GLASS_T, Pal.CONC_L, 12, 8, 6, 2, 8, 6)
		if i > 0:
			f.box(side, ly, sv + inset - 4, w, 1, 4, Pal.WHITE)
			f.box(side, ly + 1, sv + inset - 4, w, 3, 1, Pal.GLASS_T)
	var top := Y + floors * 12 + 1
	f.box(side, top, sv + (floors / 2) * 6 * (1 if steps else 0), w, 1, 4, accent)
	var nm := name.to_upper()
	if CityBuilder.text_width(nm, 2) < w - 6:
		f.text_c(side + w / 2, Y + 14 if steps else top + 1, sv - 1 if steps else sv + 4, nm, accent, 2)
	f.box(side + w / 2 - 12, Y + 12, sv - 8, 24, 2, 8, accent)
	f.air(side + w / 2 - 5, Y + 1, sv, 10, 10, 2)
	f.b.end_building()
	# pool deck at the back with palms and loungers
	var pv := sv + d + 6
	if f.D - pv > 24:
		f.pave(2, pv - 2, f.W - 4, f.D - pv, Pal.WOOD)
		CityProps.pool(f, 8, pv + 2, mini(f.W - 16, 50), mini(f.D - pv - 8, 18))
		if f.D - pv > 34:
			for i in 3:
				f.box(10 + i * 10, Y, f.D - 12, 4, 2, 8, Pal.WHITE)
	for i in 2:
		f.tree(4 + i * (f.W - 8), sv / 2, 3)
	f.zone(2, 2, f.W - 4, maxi(sv - 4, 6))

static func seafood_restaurant(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var sign: String = CityProps.pick(rng, ["SEAFOOD", "FISH & CHIPS", "OYSTERS", "LOBSTER", "CRAB SHACK"])
	var label := "%s's %s" % [CityProps.person(rng), sign.capitalize()]
	f.ground(Pal.SAND_D)
	var side := 4
	var w := f.W - 2 * side
	var deck := clampi(rng.randi_range(24, 36), 20, f.D / 2)
	var d := clampi(rng.randi_range(30, 44), 24, f.D - deck - 8)
	f.box(0, 14, 0, f.W, 4, deck, Pal.WOOD)
	f.stripes(0, 17, 0, f.W, 1, deck, Pal.WOOD, Pal.WOOD_D, 3)
	f.b.begin_building("restaurant", label)
	f.box(side, Y, deck, w, 18, d, Pal.WOOD_D)
	f.stripes(side, Y + 1, deck, w, 16, d, Pal.WOOD, Pal.WOOD_D, 3)
	hollow(f, side, Y, deck, w, 18, d, Pal.WOOD, 100)
	f.box(side + 4, Y + 4, deck, w - 8, 8, 2, Pal.GLASS)
	f.air(side + w / 2 - 3, Y + 1, deck, 6, 9, 2)
	f.gable_u(side - 2, Y + 18, deck - 2, w + 4, d / 2 + 2, d + 4, Pal.TEAL if rng.randf() < 0.5 else Pal.WHITE)
	var sc := 2 if CityBuilder.text_width(sign, 2) < w - 8 else 1
	f.sign_c(side + w / 2, Y + 19, deck - 3, sign, Pal.NAVY, Pal.WHITE, sc)
	# giant crab/fish on the roof
	f.ell(side + w / 2 - 8, Y + 18 + d / 2, deck + d / 2 - 4, 16, 8, 8, Pal.RED)
	f.box(side + w / 2 - 12, Y + 20 + d / 2, deck + d / 2 - 1, 4, 2, 2, Pal.RED)
	f.box(side + w / 2 + 8, Y + 20 + d / 2, deck + d / 2 - 1, 4, 2, 2, Pal.RED)
	f.b.end_building()
	var k := 8
	while k < f.W - 6:
		CityProps.patio_table(f, k, deck / 2, Pal.BLUE, Pal.WHITE)
		k += 15
	f.zone(2, 2, f.W - 4, deck - 4)

static func waterfront_apartments(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var name := "%s %s" % [CityProps.pick(rng, ["Harbour", "Pier", "Tide", "Bay", "Quay", "Anchor", "Driftwood"]), CityProps.pick(rng, ["Lofts", "Residences", "Quarters", "Terraces"])]
	f.ground(Pal.GRASS)
	var side := 4
	var w := f.W - 2 * side
	var sv := 10
	var d := clampi(rng.randi_range(40, 60), 30, f.D - sv - 12)
	var floors := rng.randi_range(5, 10)
	f.pave(0, 0, f.W, sv, Pal.SIDEWALK)
	f.b.begin_building("apartments", name)
	var n := clampi(w / 30, 2, 5)
	var uw := w / n
	for i in n:
		var u := side + i * uw
		var fl := floors - rng.randi_range(0, 3)
		var c: int = CityProps.pick(rng, [Pal.WHITE, Pal.SKY, Pal.MINT, Pal.PEACH, Pal.LAVENDER, Pal.YELLOW, Pal.SALMON, Pal.TEAL])
		f.shell(u, Y, sv, uw, fl * 12 + 1, d, c, Pal.GLASS_T, Pal.WOOD, 12, 7, 5, 2, 8, 6)
		balconies(f, u + 2, Y + 12, sv, uw - 4, fl - 1, 12, Pal.GLASS_T, 4, 0)
		f.box(u - 1, Y + fl * 12 + 1, sv - 1, uw + 2, 2, d + 2, Pal.WHITE)
		if rng.randf() < 0.5:
			CityProps.roof_garden(f, u + 2, Y + fl * 12 + 3, sv + 2, uw - 4, d - 4, rng)
	f.air(side + w / 2 - 4, Y + 1, sv, 8, 10, 2)
	f.b.end_building()
	trees_row(f, 6, sv + d + 8, f.W - 12, 18, 3)

static func surf_shop(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.SAND)
	var s := pick_shop(rng, 40, ["SURF", "ICE CREAM", "CAFE", "BIKES", "TACOS"])
	var label := shop_label(s, rng)
	var w := clampi(f.W / 2, 30, 50)
	var d := 30
	var u0 := 6
	var v0 := 12
	f.b.begin_building("shop", label)
	f.shell(u0, Y, v0, w, 16, d, s[2], Pal.GLASS, Pal.WOOD, 16, 8, 5, 3, 8, 5)
	f.box(u0 - 2, Y + 16, v0 - 6, w + 4, 2, d + 8, Pal.WOOD)
	storefront(f, u0, v0, w, s, rng)
	# surfboards leaning on the front
	var cols := [Pal.RED, Pal.YELLOW, Pal.CYAN, Pal.LIME, Pal.ORANGE]
	for i in 4:
		f.box(u0 + w + 2 + i * 3, Y, v0 + 2, 2, 12, 1, cols[i % cols.size()])
	f.b.end_building()
	# ice cream kiosk
	var ku := u0 + w + 20
	if ku + 16 < f.W:
		f.b.begin_building("kiosk", "%s Ice Cream Kiosk" % CityProps.person(rng))
		f.box(ku, Y, v0, 14, 10, 12, Pal.PINK)
		f.air(ku + 2, Y + 4, v0, 10, 4, 1)
		f.stripes(ku - 1, Y + 10, v0 - 3, 16, 1, 15, Pal.PINK, Pal.WHITE, 2)
		f.ell(ku + 4, Y + 11, v0 + 3, 6, 8, 6, Pal.CREAM)
		f.box(ku + 6, Y + 18, v0 + 5, 2, 2, 2, Pal.RED)
		f.b.end_building()
	for i in 3:
		CityProps.umbrella(f, 10 + i * 16, f.D - 16, CityProps.pick(rng, [Pal.RED, Pal.BLUE, Pal.YELLOW, Pal.GREEN]))
	f.tree(f.W - 8, f.D - 10, 3)
	f.zone(2, 2, f.W - 4, f.D - 4)
