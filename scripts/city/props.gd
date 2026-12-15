class_name CityProps
## Shared decoration helpers (all drawn through a CityFrame so they follow the
## lot's orientation) and name tables.

# ---------------------------------------------------------------- text

static func text(b: CityBuilder, x: int, y: int, z: int, s: String, c: int, facing: String, scale := 1, depth := 1) -> void:
	## Same contract as CityBuilder.text() but merges horizontal glyph runs into
	## single boxes (about half the prims).
	var dir := Vector2i(1, 0)
	match facing:
		"-z": dir = Vector2i(-1, 0)
		"-x": dir = Vector2i(0, 1)
		"+x": dir = Vector2i(0, -1)
	var dz0 := 0
	if facing == "+z":
		dz0 = -(depth - 1)
	var dx0 := 0
	if facing == "+x":
		dx0 = -(depth - 1)
	var col := 0
	for ch in s.to_upper():
		var g: Array = CityBuilder.FONT.get(ch, CityBuilder.FONT["?"])
		for gy in 5:
			var row: String = g[4 - gy]
			var gx := 0
			while gx < 3:
				if row[gx] != "1":
					gx += 1
					continue
				var g1 := gx
				while g1 < 3 and row[g1] == "1":
					g1 += 1
				var a := (col + gx) * scale
				var L := (g1 - gx) * scale
				var yy := y + gy * scale
				if dir.x > 0:
					b.box(x + a, yy, z + dz0, L, scale, depth, c)
				elif dir.x < 0:
					b.box(x - a - L + 1, yy, z, L, scale, depth, c)
				elif dir.y > 0:
					b.box(x, yy, z + a, depth, scale, L, c)
				else:
					b.box(x + dx0, yy, z - a - L + 1, depth, scale, L, c)
				gx = g1
		col += 4

# ---------------------------------------------------------------- rooftop & small props

static func ac_unit(f: CityFrame, u: int, y: int, v: int) -> void:
	f.box(u, y, v, 6, 4, 5, Pal.GREY_L)
	f.box(u + 1, y + 4, v + 1, 3, 1, 3, Pal.METAL_D)
	f.box(u + 1, y + 1, v - 1, 4, 2, 1, Pal.METAL_D)

static func water_tank(f: CityFrame, u: int, y: int, v: int, rad := 5) -> void:
	var s := rad * 2
	for k in 4:
		var pu := u + (0 if k % 2 == 0 else s - 1)
		var pv := v + (0 if k < 2 else s - 1)
		f.box(pu, y, pv, 1, 7, 1, Pal.WOOD_D)
	f.box(u, y + 6, v, s, 1, s, Pal.WOOD_D)
	f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, u, y + 7, v, s, 10, s, Pal.WOOD, Pal.METAL_D, Vox.bands_param(3, 1))
	f.hip(u + 1, y + 17, v + 1, s - 2, 4, s - 2, Pal.WOOD_D)

static func antenna(f: CityFrame, u: int, y: int, v: int, h: int) -> void:
	f.box(u, y, v, 1, h, 1, Pal.METAL)
	f.box(u - 1, y, v - 1, 3, 2, 3, Pal.METAL_D)
	var k := 8
	while k < h - 4:
		f.box(u - 2, y + k, v, 5, 1, 1, Pal.METAL)
		k += 8
	f.box(u, y + h, v, 1, 1, 1, Pal.NEON_R)

static func dish(f: CityFrame, u: int, y: int, v: int) -> void:
	f.box(u + 2, y, v + 2, 1, 3, 1, Pal.METAL_D)
	f.ell(u, y + 2, v, 5, 3, 5, Pal.WHITE)

static func solar(f: CityFrame, u: int, y: int, v: int, w: int, d: int) -> void:
	f.box(u, y, v, w, 1, d, Pal.METAL_D)
	f.stripes(u, y + 1, v, w, 1, d, Pal.NAVY, Pal.GLASS_D, 3)

static func roof_garden(f: CityFrame, u: int, y: int, v: int, w: int, d: int, rng: RandomNumberGenerator) -> void:
	f.box(u, y, v, w, 1, d, Pal.GRASS)
	f.box(u, y, v, w, 2, 1, Pal.WOOD)
	f.box(u, y, v + d - 1, w, 2, 1, Pal.WOOD)
	var n := clampi(w * d / 300, 1, 6)
	for i in n:
		var tu := u + rng.randi_range(4, maxi(w - 5, 4))
		var tv := v + rng.randi_range(4, maxi(d - 5, 4))
		f.noise(tu - 2, y + 1, tv - 2, 4, 3, 4, Pal.LEAF, Pal.LEAF_D, 90)

static func rooftop(f: CityFrame, u: int, y: int, v: int, w: int, d: int, rng: RandomNumberGenerator, style := -1) -> void:
	## Random roof clutter on a flat roof (u, v, w, d) whose top surface is y - 1.
	if w < 14 or d < 14:
		return
	if style < 0:
		style = rng.randi() % 5
	# parapet
	f.box(u, y, v, w, 2, 1, Pal.CONC_D)
	f.box(u, y, v + d - 1, w, 2, 1, Pal.CONC_D)
	f.box(u, y, v, 1, 2, d, Pal.CONC_D)
	f.box(u + w - 1, y, v, 1, 2, d, Pal.CONC_D)
	match style:
		0:
			for i in clampi(w * d / 600, 1, 5):
				ac_unit(f, u + rng.randi_range(3, w - 10), y, v + rng.randi_range(3, d - 9))
			f.box(u + w / 2 - 4, y, v + d / 2 - 4, 8, 8, 8, Pal.CONC)
		1:
			if w >= 18 and d >= 18:
				water_tank(f, u + rng.randi_range(3, w - 14), y, v + rng.randi_range(3, d - 14), 5)
			ac_unit(f, u + 3, y, v + d - 8)
		2:
			if w >= 24 and d >= 24:
				roof_garden(f, u + 3, y, v + 3, w - 6, d - 6, rng)
			else:
				solar(f, u + 2, y, v + 2, w - 4, d - 4)
		3:
			antenna(f, u + rng.randi_range(4, w - 5), y, v + rng.randi_range(4, d - 5), rng.randi_range(14, 30))
			dish(f, u + 3, y, v + 3)
			ac_unit(f, u + w - 9, y, v + d - 8)
		_:
			if w >= 20 and d >= 16:
				solar(f, u + 3, y, v + 3, w - 6, (d - 6) / 2)
			f.box(u + w - 10, y, v + d - 10, 7, 9, 7, Pal.CONC)
			f.box(u + w - 9, y + 1, v + d - 11, 4, 6, 1, Pal.METAL_D)

static func awning(f: CityFrame, u: int, y: int, v: int, w: int, c: int, c2: int, depth := 5) -> void:
	## Striped sloped awning hanging from the facade at local v (towards the street).
	f.stripes(u, y, v - depth, w, 1, depth, c, c2, 2)
	f.stripes(u, y + 1, v - depth + 2, w, 1, depth - 2, c, c2, 2)
	f.stripes(u, y - 1, v - depth, w, 1, 1, c, c2, 2)

static func umbrella(f: CityFrame, u: int, v: int, c: int, c2 := Pal.WHITE) -> void:
	var y := Vox.WALK
	f.box(u, y, v, 1, 8, 1, Pal.WHITE)
	f.stripes(u - 4, y + 8, v - 4, 9, 1, 9, c, c2, 2)
	f.box(u - 2, y + 9, v - 2, 5, 1, 5, c)
	f.box(u - 2, y, v - 2, 5, 3, 1, Pal.WOOD) # table edge
	f.box(u - 1, y + 3, v - 1, 3, 1, 3, Pal.WHITE)

static func patio_table(f: CityFrame, u: int, v: int, c: int, c2: int) -> void:
	var y := Vox.WALK
	f.box(u, y, v, 1, 3, 1, Pal.METAL_D)
	f.box(u - 1, y + 3, v - 1, 3, 1, 3, Pal.WHITE)
	f.box(u - 3, y, v, 1, 2, 1, Pal.WOOD_D)
	f.box(u + 3, y, v, 1, 2, 1, Pal.WOOD_D)
	f.box(u, y + 4, v, 1, 5, 1, Pal.WHITE)
	f.stripes(u - 4, y + 9, v - 4, 9, 1, 9, c, c2, 3)
	f.box(u - 2, y + 10, v - 2, 5, 1, 5, c)

static func car_park(f: CityFrame, u: int, v: int, w: int, d: int, rng: RandomNumberGenerator, fill := 0.35, max_cars := 6) -> void:
	## Asphalt lot with bays facing +v (bays 12 wide along u, rows 22 deep) and parked car spawns.
	f.pave(u, v, w, d, Pal.ASPHALT)
	var rows := d / 26
	var cars := 0
	for rr in rows:
		var rv := v + 2 + rr * 26
		var bu := u + 2
		while bu + 12 <= u + w - 2:
			f.box(bu, 16, rv, 1, 1, 18, Pal.LINE_W)
			if cars < max_cars and rng.randf() < fill:
				f.spawn("car", bu + 6.5, rv + 9.0, 0, -1 if rr % 2 == 0 else 1)
				cars += 1
			bu += 12
		f.box(bu, 16, rv, 1, 1, 18, Pal.LINE_W)

static func parked(f: CityFrame, u: float, v: float, du: float, dv: float, rng: RandomNumberGenerator, chance := 1.0) -> void:
	if rng.randf() < chance:
		f.spawn("car", u, v, du, dv)

static func container(f: CityFrame, u: int, y: int, v: int, along_u: bool, c: int) -> void:
	## 6 m shipping container (24 x 10 x 10 voxels) with ribbed sides.
	var w := 24 if along_u else 10
	var d := 10 if along_u else 24
	f.box(u, y, v, w, 10, d, c)
	var dark: int = SHADE.get(c, Pal.CHARCOAL)
	if along_u:
		f.stripes(u + 1, y + 1, v, w - 2, 8, d, c, dark, 2)
	else:
		f.stripes(u, y + 1, v + 1, w, 8, d - 2, c, dark, 2)

const SHADE := {Pal.RED: Pal.MAROON, Pal.BLUE: Pal.NAVY, Pal.ORANGE: Pal.RUST, Pal.GREEN: Pal.FOREST, Pal.TEAL: Pal.SLATE,
	Pal.YELLOW: Pal.GOLD, Pal.WHITE: Pal.GREY_L, Pal.NAVY: Pal.CHARCOAL, Pal.RUST: Pal.BRICK_D, Pal.GREY: Pal.METAL_D,
	Pal.MAROON: Pal.BRICK_D}

static func container_stack(f: CityFrame, u: int, v: int, cols: int, rows: int, max_h: int, along_u: bool, rng: RandomNumberGenerator) -> void:
	var colors := [Pal.RED, Pal.BLUE, Pal.ORANGE, Pal.GREEN, Pal.TEAL, Pal.MAROON, Pal.YELLOW, Pal.WHITE, Pal.NAVY, Pal.RUST, Pal.GREY]
	var su := 26 if along_u else 11
	var sv := 11 if along_u else 26
	for i in cols:
		for j in rows:
			var hh := rng.randi_range(1, max_h)
			for k in hh:
				var c: int = colors[rng.randi() % colors.size()]
				container(f, u + i * su, Vox.WALK + k * 10, v + j * sv, along_u, c)

static func crane(f: CityFrame, u: int, v: int, h: int, jib: int, c := Pal.YELLOW) -> void:
	## Tower crane: lattice mast at (u, v), jib along +u, counter-jib along -u.
	var y := Vox.WALK
	f.box(u - 3, y, v - 3, 7, 3, 7, Pal.CONC)
	var k := 0
	while k < h:
		f.box(u - 2, y + k, v - 2, 1, 6, 1, c)
		f.box(u + 2, y + k, v - 2, 1, 6, 1, c)
		f.box(u - 2, y + k, v + 2, 1, 6, 1, c)
		f.box(u + 2, y + k, v + 2, 1, 6, 1, c)
		f.box(u - 2, y + k, v - 2, 5, 1, 5, c)
		k += 6
	var ty := y + h
	f.box(u - 3, ty, v - 3, 7, 6, 7, c)
	f.box(u - 2, ty + 1, v - 4, 4, 4, 1, Pal.GLASS)
	f.box(u + 3, ty + 4, v - 1, jib, 3, 3, c)
	f.box(u - 14, ty + 4, v - 1, 14, 3, 3, c)
	f.box(u - 14, ty + 1, v - 2, 6, 3, 5, Pal.CONC_D)
	f.box(u, ty + 6, v, 1, 8, 1, c)
	f.box(u + jib - 6, ty, v, 1, 4, 1, Pal.BLACK)
	f.box(u + jib - 8, ty - 30, v, 1, 30, 1, Pal.BLACK)
	f.box(u + jib - 9, ty - 32, v - 1, 3, 2, 3, Pal.RED)

static func flag(f: CityFrame, u: int, v: int, c: int, c2: int, h := 30) -> void:
	f.box(u, Vox.WALK, v, 1, h, 1, Pal.METAL)
	f.bands(u + 1, Vox.WALK + h - 9, v, 12, 8, 1, c, c2, 2, 2)

static func fountain(f: CityFrame, u: int, v: int, rad: int) -> void:
	var y := Vox.WALK
	var s := rad * 2
	f.cyl(u - rad, y - 1, v - rad, s, 3, s, Pal.CONC_L)
	f.cyl(u - rad + 2, y, v - rad + 2, s - 4, 2, s - 4, Pal.WATER_T)
	f.cyl(u - 3, y, v - 3, 6, 6, 6, Pal.CONC_L)
	f.cyl(u - 2, y + 6, v - 2, 4, 1, 4, Pal.WATER_T)
	f.box(u, y + 6, v, 1, 5, 1, Pal.WATER_T)
	f.box(u - 1, y + 10, v - 1, 3, 1, 3, Pal.WATER_T)

static func statue(f: CityFrame, u: int, v: int, c := Pal.GOLD) -> void:
	var y := Vox.WALK
	f.box(u - 4, y, v - 4, 9, 6, 9, Pal.CONC_L)
	f.box(u - 1, y + 6, v - 1, 3, 4, 2, c)
	f.box(u - 1, y + 10, v - 1, 3, 4, 2, c)
	f.box(u - 2, y + 10, v - 1, 1, 3, 2, c)
	f.box(u + 2, y + 11, v - 1, 1, 6, 1, c)
	f.box(u, y + 14, v - 1, 1, 2, 2, c)

static func playground(f: CityFrame, u: int, v: int) -> void:
	## ~40 x 30 playground: sand pit, slide tower, swings, see-saw.
	var y := Vox.WALK
	f.pave(u, v, 40, 30, Pal.SAND)
	f.box(u, y, v, 40, 1, 1, Pal.WOOD)
	f.box(u, y, v + 29, 40, 1, 1, Pal.WOOD)
	# slide tower
	for k in 4:
		f.box(u + 4 + (k % 2) * 7, y, v + 4 + (k / 2) * 7, 1, 10, 1, Pal.RED)
	f.box(u + 4, y + 9, v + 4, 8, 1, 8, Pal.WOOD)
	f.hip(u + 3, y + 14, v + 3, 10, 4, 10, Pal.BLUE)
	for k in 2:
		f.box(u + 4 + k * 7, y + 10, v + 4, 1, 4, 1, Pal.RED)
		f.box(u + 4 + k * 7, y + 10, v + 11, 1, 4, 1, Pal.RED)
	f.wedge("-u", u + 12, y, v + 6, 12, 10, 3, Pal.YELLOW)
	# swings
	f.box(u + 26, y, v + 4, 1, 12, 1, Pal.BLUE)
	f.box(u + 36, y, v + 4, 1, 12, 1, Pal.BLUE)
	f.box(u + 26, y + 12, v + 4, 11, 1, 1, Pal.BLUE)
	f.box(u + 29, y + 3, v + 3, 2, 1, 3, Pal.BLACK)
	f.box(u + 33, y + 3, v + 3, 2, 1, 3, Pal.BLACK)
	f.box(u + 29, y + 4, v + 4, 1, 8, 1, Pal.GREY)
	f.box(u + 33, y + 4, v + 4, 1, 8, 1, Pal.GREY)
	# see-saw
	f.box(u + 30, y, v + 20, 2, 2, 2, Pal.METAL_D)
	f.box(u + 24, y + 2, v + 20, 14, 1, 2, Pal.ORANGE)
	# roundabout
	f.cyl(u + 6, y, v + 18, 9, 1, 9, Pal.GREEN)
	f.box(u + 10, y + 1, v + 22, 1, 3, 1, Pal.YELLOW)

static func pool(f: CityFrame, u: int, v: int, w: int, d: int) -> void:
	f.box(u, 14, v, w, 3, d, Pal.WHITE)
	f.box(u + 1, 14, v + 1, w - 2, 2, d - 2, Pal.WATER_T)
	f.air(u + 1, 16, v + 1, w - 2, 1, d - 2)
	f.box(u + 1, 16, v + d - 2, 2, 3, 1, Pal.METAL) # ladder rails
	f.box(u + 4, 16, v + d - 2, 1, 3, 1, Pal.METAL)

static func helipad(f: CityFrame, u: int, y: int, v: int, s: int) -> void:
	## Square pad with an H, top surface at y (pad occupies y - 1).
	f.box(u, y - 1, v, s, 1, s, Pal.CHARCOAL)
	f.box(u + 1, y - 1, v + 1, s - 2, 1, 1, Pal.YELLOW)
	f.box(u + 1, y - 1, v + s - 2, s - 2, 1, 1, Pal.YELLOW)
	f.box(u + 1, y - 1, v + 1, 1, 1, s - 2, Pal.YELLOW)
	f.box(u + s - 2, y - 1, v + 1, 1, 1, s - 2, Pal.YELLOW)
	var c := s / 2
	var hh := s / 3
	f.box(u + c - hh / 2, y - 1, v + c - hh / 2, 2, 1, hh, Pal.WHITE)
	f.box(u + c + hh / 2 - 2, y - 1, v + c - hh / 2, 2, 1, hh, Pal.WHITE)
	f.box(u + c - hh / 2, y - 1, v + c - 1, hh, 1, 2, Pal.WHITE)

static func light_mast(f: CityFrame, u: int, v: int, h: int) -> void:
	f.box(u, Vox.WALK, v, 2, h, 2, Pal.METAL_D)
	f.box(u - 4, Vox.WALK + h, v - 1, 10, 4, 4, Pal.METAL_D)
	f.box(u - 4, Vox.WALK + h, v - 2, 10, 4, 1, Pal.LAMP)

static func hedge(f: CityFrame, u: int, v: int, w: int, d: int, h := 4) -> void:
	f.noise(u, Vox.WALK, v, w, h, d, Pal.LEAF_D, Pal.LEAF, 80)

static func bus_stop(f: CityFrame, u: int, v: int) -> void:
	var y := Vox.WALK
	f.box(u, y, v, 1, 10, 1, Pal.METAL_D)
	f.box(u + 13, y, v, 1, 10, 1, Pal.METAL_D)
	f.box(u, y, v + 4, 14, 10, 1, Pal.GLASS_T)
	f.box(u - 1, y + 10, v - 1, 16, 1, 7, Pal.METAL_D)
	f.box(u + 2, y + 2, v + 2, 10, 1, 2, Pal.WOOD)
	f.box(u + 15, y, v, 1, 14, 1, Pal.METAL_D)
	f.box(u + 15, y + 14, v - 1, 1, 4, 3, Pal.BLUE)

# ---------------------------------------------------------------- names

const SURNAMES := ["Archer", "Bennett", "Carver", "Delgado", "Ellis", "Fischer", "Garcia", "Hayes", "Ivers", "Jensen",
	"Kowalski", "Larsen", "Moreau", "Nakamura", "Okafor", "Patel", "Quinn", "Rossi", "Silva", "Tanaka", "Ueda",
	"Vargas", "Walsh", "Xu", "Young", "Zimmer", "Abbott", "Brooks", "Chen", "Dubois", "Evans", "Foster", "Grant",
	"Holt", "Ibarra", "Jones", "Keller", "Lopez", "Murphy", "Novak", "Olsen", "Park", "Reyes", "Stone", "Turner",
	"Vance", "Wright", "Kim", "Mendes", "Russo"]
const FIRST := ["Tony", "Maria", "Sam", "Lucy", "Joe", "Rosa", "Ben", "Mia", "Leo", "Ava", "Max", "Nina", "Ray",
	"Ivy", "Gus", "Zoe", "Eddie", "Lola", "Hank", "Kat", "Otto", "Pia", "Vic", "Bea"]
const TOWER_WORDS := ["Skyline", "Meridian", "Apex", "Summit", "Horizon", "Zenith", "Pinnacle", "Atlas", "Vertex",
	"Crystal", "Liberty", "Empire", "Beacon", "Aurora", "Solstice", "Paragon", "Sterling", "Cobalt", "Orion", "Titan",
	"Equinox", "Granite", "Halcyon", "Monarch", "Nova", "Onyx", "Polaris", "Regent", "Sapphire", "Vanguard"]
const TOWER_SUFFIX := ["Tower", "Center", "Plaza", "Building", "House", "Point", "Exchange", "Heights", "One", "Square"]
const STREETS := ["Oak", "Maple", "Elm", "Cedar", "Pine", "Birch", "Willow", "Harbor", "Main", "King", "Queen",
	"River", "Park", "Hill", "Lake", "Market", "Union", "Bay", "Grove", "Mill"]

# shop kinds: sign text, label pattern (%s = person/surname), sign bg, sign fg, awning c, awning c2, neon
const SHOPS := [
	["PIZZA", "%s's Pizza", Pal.WHITE, Pal.RED, Pal.RED, Pal.WHITE, Pal.NEON_R],
	["BURGERS", "%s's Burgers", Pal.YELLOW, Pal.RED, Pal.RED, Pal.YELLOW, Pal.NEON_Y],
	["CAFE", "Cafe %s", Pal.WOOD_D, Pal.CREAM, Pal.WOOD_D, Pal.CREAM, Pal.NEON_Y],
	["BAKERY", "%s Bakery", Pal.CREAM, Pal.WOOD_D, Pal.PEACH, Pal.WHITE, Pal.NEON_Y],
	["FLOWERS", "%s Flowers", Pal.MINT, Pal.PINK, Pal.GREEN, Pal.WHITE, Pal.NEON_G],
	["BOOKS", "%s Books", Pal.NAVY, Pal.GOLD, Pal.NAVY, Pal.CREAM, Pal.NEON_B],
	["TOYS", "%s Toys", Pal.YELLOW, Pal.BLUE, Pal.BLUE, Pal.YELLOW, Pal.NEON_B],
	["GYM", "%s Gym", Pal.BLACK, Pal.LIME, Pal.CHARCOAL, Pal.LIME, Pal.NEON_G],
	["PHARMACY", "%s Pharmacy", Pal.WHITE, Pal.GREEN, Pal.GREEN, Pal.WHITE, Pal.NEON_G],
	["BARBER", "%s Barbers", Pal.WHITE, Pal.RED, Pal.RED, Pal.BLUE, Pal.NEON_R],
	["SUSHI", "Sushi %s", Pal.BLACK, Pal.WHITE, Pal.RED, Pal.BLACK, Pal.NEON_R],
	["TACOS", "Tacos %s", Pal.ORANGE, Pal.GREEN, Pal.GREEN, Pal.ORANGE, Pal.NEON_G],
	["ARCADE", "%s Arcade", Pal.PURPLE, Pal.NEON_Y, Pal.PURPLE, Pal.PINK, Pal.NEON_P],
	["MUSIC", "%s Music", Pal.BLACK, Pal.NEON_B, Pal.CHARCOAL, Pal.PURPLE, Pal.NEON_B],
	["PETS", "%s Pet Shop", Pal.LIME, Pal.NAVY, Pal.TEAL, Pal.WHITE, Pal.NEON_G],
	["LAUNDRY", "%s Laundry", Pal.SKY, Pal.NAVY, Pal.BLUE, Pal.WHITE, Pal.NEON_B],
	["ICE CREAM", "%s Ice Cream", Pal.PINK, Pal.WHITE, Pal.PINK, Pal.WHITE, Pal.NEON_P],
	["DONUTS", "%s Donuts", Pal.PINK, Pal.WOOD_D, Pal.PINK, Pal.CREAM, Pal.NEON_P],
	["DINER", "%s's Diner", Pal.RED, Pal.WHITE, Pal.RED, Pal.WHITE, Pal.NEON_R],
	["TATTOO", "%s Tattoo", Pal.BLACK, Pal.RED, Pal.BLACK, Pal.MAROON, Pal.NEON_R],
	["DELI", "%s Deli", Pal.FOREST, Pal.CREAM, Pal.FOREST, Pal.CREAM, Pal.NEON_G],
	["NOODLES", "%s Noodles", Pal.RED, Pal.GOLD, Pal.RED, Pal.GOLD, Pal.NEON_R],
	["SHOES", "%s Shoes", Pal.CHARCOAL, Pal.WHITE, Pal.CHARCOAL, Pal.SALMON, Pal.NEON_P],
	["JEWELS", "%s Jewellers", Pal.NAVY, Pal.GOLD, Pal.NAVY, Pal.GOLD, Pal.NEON_Y],
	["GROCER", "%s Grocer", Pal.GREEN, Pal.WHITE, Pal.GREEN, Pal.WHITE, Pal.NEON_G],
	["BIKES", "%s Bikes", Pal.ORANGE, Pal.BLACK, Pal.ORANGE, Pal.CHARCOAL, Pal.NEON_Y],
	["GAMES", "%s Games", Pal.BLUE, Pal.NEON_Y, Pal.BLUE, Pal.CYAN, Pal.NEON_B],
	["PHONES", "%s Phones", Pal.WHITE, Pal.BLUE, Pal.BLUE, Pal.GREY_L, Pal.NEON_B],
	["BAR", "The %s Bar", Pal.MAROON, Pal.GOLD, Pal.MAROON, Pal.BLACK, Pal.NEON_P],
	["NAILS", "%s Nails", Pal.LAVENDER, Pal.PURPLE, Pal.LAVENDER, Pal.WHITE, Pal.NEON_P],
	["KEBAB", "%s Kebab", Pal.YELLOW, Pal.MAROON, Pal.MAROON, Pal.YELLOW, Pal.NEON_Y],
	["POST", "%s Post Office", Pal.RED, Pal.YELLOW, Pal.RED, Pal.YELLOW, Pal.NEON_R],
	["BANK", "%s Savings", Pal.NAVY, Pal.WHITE, Pal.NAVY, Pal.GREY_L, Pal.NEON_B],
	["ART", "%s Gallery", Pal.WHITE, Pal.BLACK, Pal.BLACK, Pal.WHITE, Pal.NEON_P],
	["THAI", "Thai %s", Pal.PURPLE, Pal.GOLD, Pal.PURPLE, Pal.GOLD, Pal.NEON_P],
	["SURF", "%s Surf Shop", Pal.TEAL, Pal.YELLOW, Pal.TEAL, Pal.WHITE, Pal.NEON_B],
]

static func person(rng: RandomNumberGenerator) -> String:
	return FIRST[rng.randi() % FIRST.size()] if rng.randf() < 0.6 else SURNAMES[rng.randi() % SURNAMES.size()]

static func surname(rng: RandomNumberGenerator) -> String:
	return SURNAMES[rng.randi() % SURNAMES.size()]

static func tower_name(rng: RandomNumberGenerator) -> String:
	if rng.randf() < 0.25:
		return "%s %s" % [surname(rng), ["Building", "Tower", "Center"][rng.randi() % 3]]
	return "%s %s" % [TOWER_WORDS[rng.randi() % TOWER_WORDS.size()], TOWER_SUFFIX[rng.randi() % TOWER_SUFFIX.size()]]

static func street(rng: RandomNumberGenerator) -> String:
	return STREETS[rng.randi() % STREETS.size()]

static func pick(rng: RandomNumberGenerator, a: Array) -> Variant:
	return a[rng.randi() % a.size()]
