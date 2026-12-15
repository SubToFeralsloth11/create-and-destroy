class_name Landmarks
## Unique places: civic buildings, parks, stadium, airport and harbour.
## Each landmark fills one whole block, drawn in a CityFrame facing the street
## closest to downtown (so fronts face the busy side of town).

const Y := Vox.WALK

static func build(b: CityBuilder, name: String, r: Rect2i, rng: RandomNumberGenerator) -> void:
	var f := CityFrame.new(b, r, _face_downtown(r))
	match name:
		"city_hall": city_hall(f, rng)
		"central_park": central_park(f, rng)
		"tv_tower": tv_tower(f, rng)
		"bank": bank(f, rng)
		"hotel": grand_hotel(f, rng)
		"museum": museum(f, rng)
		"construction": construction(f, rng)
		"stadium": stadium(f, rng)
		"hospital": hospital(f, rng)
		"police": police(f, rng)
		"fire_station": fire_station(f, rng)
		"school": school(f, rng)
		"mall": mall(f, rng)
		"cinema": cinema(f, rng)
		"church": church(f, rng)
		"power_plant": power_plant(f, rng)
		"water_tower": water_tower(f, rng)
		"gas_station": gas_station(f, rng)
		"supermarket": supermarket(f, rng)
		"car_dealer": car_dealer(f, rng)
		"parking_garage": parking_garage(f, rng)
		"skate_park": skate_park(f, rng)
		"fun_fair": fun_fair(f, rng)
		"pocket_park": pocket_park(f, rng)
		_:
			f.ground(Pal.GRASS)

static func _face_downtown(r: Rect2i) -> String:
	var d := CityLayout.DOWNTOWN - Vector2(r.get_center())
	if d.length() < 60:
		return "+z"
	if absf(d.x) > absf(d.y):
		return "+x" if d.x > 0 else "-x"
	return "+z" if d.y > 0 else "-z"

# ================================================================ helpers

static func _columns(f: CityFrame, u: int, v: int, w: int, h: int, step: int, c: int, dia := 4) -> void:
	## Row of round columns along u with base and capital.
	var k := u
	while k + dia <= u + w:
		f.box(k - 1, Y, v - 1, dia + 2, 2, dia + 2, c)
		f.cyl(k, Y + 2, v, dia, h - 4, dia, c)
		f.box(k - 1, Y + h - 2, v - 1, dia + 2, 2, dia + 2, c)
		k += step

static func _steps(f: CityFrame, u: int, v: int, w: int, n: int, c: int) -> void:
	## Grand steps rising towards +v, ending at v + n * 2 at height n.
	for i in n:
		f.box(u, Y + i, v + i * 2, w, 1, (n - i) * 2, c)

static func _ring_v(f: CityFrame, u: int, y: int, v: int, dia: int, thick: int, depth: int, c: int) -> void:
	## Vertical ring in the u-y plane.
	var sh := Vox.SH_CYL_Z if f.ux != 0 else Vox.SH_CYL_X
	f.prim(sh, Vox.F_SOLID, u, y, v, dia, dia, depth, c)
	f.prim(sh, Vox.F_AIR, u + thick, y + thick, v, dia - 2 * thick, dia - 2 * thick, depth, 0)

static func _line(f: CityFrame, u0: float, y0: float, u1: float, y1: float, v: int, s: int, depth: int, c: int) -> void:
	## Beam in the u-y plane drawn as small cubes.
	var n := maxi(int(maxf(absf(u1 - u0), absf(y1 - y0)) / s), 1)
	for i in n + 1:
		var t := float(i) / n
		f.box(int(u0 + (u1 - u0) * t), int(y0 + (y1 - y0) * t), v, s, s, depth, c)

static func flat_text(b: CityBuilder, x: int, y: int, z: int, s: String, c: int, scale := 1) -> void:
	## Letters lying on the ground, readable from above with -z up.
	var col := 0
	for ch in s.to_upper():
		var g: Array = CityBuilder.FONT.get(ch, CityBuilder.FONT["?"])
		for gy in 5:
			var row: String = g[gy]
			var gx := 0
			while gx < 3:
				if row[gx] != "1":
					gx += 1
					continue
				var g1 := gx
				while g1 < 3 and row[g1] == "1":
					g1 += 1
				b.box(x + (col + gx) * scale, y, z + gy * scale, (g1 - gx) * scale, 1, scale, c)
				gx = g1
		col += 4

static func _lawn(f: CityFrame) -> void:
	f.ground(Pal.GRASS)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.GRASS, Pal.GRASS2, 60)

static func _cluster(f: CityFrame, u: int, v: int, w: int, d: int, n: int, rng: RandomNumberGenerator, kinds := [0, 1, 2]) -> void:
	for i in n:
		f.tree(u + rng.randi_range(0, maxi(w, 0)), v + rng.randi_range(0, maxi(d, 0)), kinds[rng.randi() % kinds.size()])

static func _sign_big(f: CityFrame, cu: int, y: int, v: int, s: String, bg: int, fg: int, scale: int) -> void:
	var w := CityBuilder.text_width(s, scale) + 4 * scale
	f.box(cu - w / 2, y, v, w, 5 * scale + 4 * scale / 2 + 2, 1, bg)
	f.text_c(cu, y + scale + 1, v - 1, s, fg, scale)

# ================================================================ civic

static func city_hall(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	var plaza := int(f.D * 0.42)
	f.checker(0, 16, 0, f.W, 1, plaza, Pal.CONC_L, Pal.GREY_L, 6)
	var cu := f.W / 2
	# plaza: fountain, flags, trees, benches
	CityProps.fountain(f, cu, plaza / 2, mini(plaza / 4, 18))
	for i in 3:
		CityProps.flag(f, cu - 30 + i * 30, plaza - 10, [Pal.BLUE, Pal.RED, Pal.GREEN][i], Pal.WHITE, 40)
	for side in 2:
		var tu := 12 if side == 0 else f.W - 12
		var k := 12
		while k < plaza - 8:
			f.box(tu - 3, Y, k - 3, 7, 2, 7, Pal.CONC)
			f.tree(tu, k, 0)
			k += 22
		f.bench(cu + (-46 if side == 0 else 38), plaza / 2 - 1, true)
	f.zone(20, 4, f.W - 40, plaza - 8)
	f.b.player_spawn = f.wpos(cu, Y, plaza * 0.75)
	# building
	var bw := mini(f.W - 30, 220)
	var bd := clampi(f.D - plaza - 20, 60, 110)
	var u0 := cu - bw / 2
	var v0 := plaza + 8
	var wall := Pal.CREAM
	f.b.begin_building("civic", "City Hall")
	_steps(f, cu - 50, plaza - 2, 100, 5, Pal.CONC_L)
	f.box(u0 - 4, Y, v0 - 4, bw + 8, 5, bd + 8, Pal.CONC_L)
	f.shell(u0, Y + 5, v0, bw, 48, bd, wall, Pal.GLASS_D, Pal.WOOD, 16, 10, 4, 4, 9, 4)
	f.bands(u0, Y + 5, v0 - 1, bw, 6, 1, Pal.CONC_L, wall, 1, 1)
	cornice(f, u0, Y + 51, v0, bw, bd, Pal.CONC_L)
	f.box(u0, Y + 53, v0, bw, 4, bd, Pal.SLATE)
	# portico
	var pw := 84
	f.box(cu - pw / 2, Y + 5, v0 - 22, pw, 1, 22, Pal.CONC_L)
	_columns(f, cu - pw / 2 + 2, v0 - 20, pw - 4, 42, 12, Pal.WHITE, 5)
	f.box(cu - pw / 2 - 2, Y + 45, v0 - 24, pw + 4, 6, 26, Pal.WHITE)
	f.text_c(cu, Y + 46, v0 - 25, "CITY HALL", Pal.GOLD, 1)
	_tri_u(f, cu - pw / 2 - 2, Y + 51, v0 - 24, pw + 4, 26, Pal.WHITE)
	f.air(cu - 6, Y + 6, v0, 12, 20, 2)
	f.box(cu - 6, Y + 6, v0 + 1, 12, 20, 1, Pal.WOOD_D)
	# dome on a drum with a clock and a flag
	var dd := 56
	var dv := v0 + bd / 2 - dd / 2
	f.cyl(cu - dd / 2, Y + 57, dv, dd, 20, dd, wall)
	_columns_ring(f, cu, Y + 57, dv + dd / 2, dd / 2, 20, Pal.WHITE)
	f.cyl(cu - dd / 2 - 2, Y + 77, dv - 2, dd + 4, 3, dd + 4, Pal.CONC_L)
	f.ell(cu - dd / 2, Y + 66, dv, dd, 56, dd, Pal.TEAL)
	f.cyl(cu - 6, Y + 93, dv + dd / 2 - 6, 12, 10, 12, Pal.WHITE)
	f.ell(cu - 6, Y + 99, dv + dd / 2 - 6, 12, 10, 12, Pal.GOLD)
	f.box(cu, Y + 108, dv + dd / 2, 1, 24, 1, Pal.METAL)
	f.bands(cu + 1, Y + 124, dv + dd / 2, 14, 8, 1, Pal.BLUE, Pal.WHITE, 2, 2)
	# clock on the drum
	f.cyl_v(cu - 8, Y + 58, dv - 1, 16, 16, 2, Pal.WHITE)
	f.box(cu, Y + 66, dv - 2, 1, 6, 1, Pal.BLACK)
	f.box(cu, Y + 66, dv - 2, 5, 1, 1, Pal.BLACK)
	# side wings with pitched roofs
	for side in 2:
		var wu := u0 - 26 if side == 0 else u0 + bw
		if wu < 2 or wu + 26 > f.W - 2:
			continue
		f.shell(wu, Y, v0 + 14, 26, 36, bd - 28, wall, Pal.GLASS_D, Pal.WOOD, 12, 8, 4, 4, 6, 4)
		f.hip(wu - 1, Y + 36, v0 + 13, 28, 10, bd - 26, Pal.SLATE)
	f.b.end_building()
	# back garden
	var by := v0 + bd + 6
	if f.D - by > 10:
		f.pave(0, by, f.W, f.D - by, Pal.GRASS)
		trees_row_l(f, 10, f.D - 8, f.W - 20, 24)

static func _tri_u(f: CityFrame, u: int, y: int, v: int, w: int, d: int, c: int) -> void:
	## Low triangle in the u-y plane (slope 1:3) made of stacked boxes.
	var k := 0
	while w - 6 * k > 4:
		f.box(u + 3 * k, y + k, v, w - 6 * k, 1, d, c)
		k += 1

static func _columns_ring(f: CityFrame, cu: int, y: int, cv: int, rad: int, h: int, c: int) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var pu := cu + int(cos(a) * (rad + 1)) - 1
		var pv := cv + int(sin(a) * (rad + 1)) - 1
		f.box(pu, y, pv, 3, h, 3, c)

static func cornice(f: CityFrame, u: int, y: int, v: int, w: int, d: int, c: int) -> void:
	f.box(u - 1, y, v - 1, w + 2, 2, d + 2, c)

static func trees_row_l(f: CityFrame, u: int, v: int, w: int, step: int, kind := 0) -> void:
	var k := u
	while k <= u + w:
		f.tree(k, v, kind)
		k += step

static func central_park(f: CityFrame, rng: RandomNumberGenerator) -> void:
	_lawn(f)
	var W := f.W
	var D := f.D
	# perimeter path + cross paths
	f.pave(6, 6, W - 12, 6, Pal.SAND_D)
	f.pave(6, D - 12, W - 12, 6, Pal.SAND_D)
	f.pave(6, 6, 6, D - 12, Pal.SAND_D)
	f.pave(W - 12, 6, 6, D - 12, Pal.SAND_D)
	f.pave(W / 2 - 4, 0, 8, D, Pal.SAND_D)
	f.pave(0, D / 2 - 4, W, 8, Pal.SAND_D)
	# lake in one quadrant, built from overlapping discs
	var lu := int(W * 0.08)
	var lv := int(D * 0.56)
	var lw := int(W * 0.38)
	var ld := int(D * 0.36)
	f.cyl(lu - 3, 13, lv - 3, lw + 6, 4, ld + 6, Pal.SAND)
	f.cyl(lu, 12, lv, lw, 5, ld, Pal.WATER_T)
	f.cyl(lu + lw / 3, 12, lv + ld / 3, lw * 3 / 4, 5, ld * 3 / 4, Pal.WATER_T)
	_water_top(f, lu, lv, lw, ld)
	# island with a tree and a little bridge
	f.cyl(lu + lw / 2 - 7, 14, lv + ld / 2 - 7, 14, 3, 14, Pal.GRASS)
	f.tree(lu + lw / 2, lv + ld / 2, 0)
	var bv := lv + ld / 2 - 3
	f.box(lu - 4, Y, bv, lw / 2 - 2, 1, 6, Pal.WOOD)
	f.box(lu - 4, Y + 1, bv, lw / 2 - 2, 3, 1, Pal.WOOD_D)
	f.box(lu - 4, Y + 1, bv + 5, lw / 2 - 2, 3, 1, Pal.WOOD_D)
	# boathouse and rowing boats
	f.b.begin_building("pavilion", "Lake Boathouse")
	f.box(lu + lw - 18, Y, lv + 2, 24, 12, 14, Pal.WOOD)
	f.gable_u(lu + lw - 20, Y + 12, lv, 28, 9, 18, Pal.ROOF_G)
	f.air(lu + lw - 12, Y + 1, lv + 15, 10, 8, 1)
	f.b.end_building()
	for i in 3:
		var bu := lu + lw / 4 + i * 14
		f.box(bu, 15, lv + ld - 16, 8, 2, 4, [Pal.RED, Pal.WHITE, Pal.BLUE][i])
	# central fountain plaza
	var cu := W / 2
	var cv := D / 2
	f.cyl(cu - 26, 16, cv - 26, 52, 1, 52, Pal.CONC_L)
	CityProps.fountain(f, cu, cv, 16)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4
		f.bench(cu + int(cos(a) * 22) - 4, cv + int(sin(a) * 22) - 1, true)
	f.zone(cu - 26, cv - 26, 52, 52)
	# bandstand / gazebo in the upper right
	var gu := int(W * 0.72)
	var gv := int(D * 0.25)
	f.b.begin_building("pavilion", "Park Bandstand")
	f.cyl(gu - 14, Y - 1, gv - 14, 28, 3, 28, Pal.WHITE)
	for i in 8:
		var a := TAU * i / 8.0
		f.box(gu + int(cos(a) * 11) - 1, Y + 2, gv + int(sin(a) * 11) - 1, 2, 12, 2, Pal.WHITE)
	f.hip(gu - 15, Y + 14, gv - 15, 30, 10, 30, Pal.ROOF_R)
	f.b.end_building()
	f.zone(gu - 20, gv - 20, 40, 40)
	# playground in the upper left
	CityProps.playground(f, int(W * 0.12), int(D * 0.14))
	f.zone(int(W * 0.12), int(D * 0.14), 40, 30)
	# cafe kiosk on the crossing
	f.b.begin_building("kiosk", "Park Cafe")
	f.box(cu + 12, Y, cv - 46, 18, 12, 14, Pal.CREAM)
	f.box(cu + 10, Y + 12, cv - 48, 22, 2, 18, Pal.FOREST)
	f.air(cu + 14, Y + 4, cv - 46, 12, 5, 1)
	f.text(cu + 13, Y + 14, cv - 49, "CAFE", Pal.CREAM)
	f.b.end_building()
	for i in 3:
		CityProps.umbrella(f, cu + 16 + i * 10, cv - 58, Pal.FOREST)
	# flower gardens, hedges, sports lawn
	for i in 4:
		f.flowerbed(int(W * 0.6) + i * 16, int(D * 0.6), 12, 12)
	CityProps.hedge(f, int(W * 0.56), int(D * 0.75), int(W * 0.36), 3, 4)
	# picnic tables
	for i in 4:
		var pu := int(W * 0.6) + i * 18
		var pv := int(D * 0.85)
		f.box(pu, Y + 3, pv, 10, 1, 5, Pal.WOOD)
		f.box(pu, Y + 2, pv - 2, 10, 1, 1, Pal.WOOD_D)
		f.box(pu, Y + 2, pv + 6, 10, 1, 1, Pal.WOOD_D)
		f.box(pu + 4, Y, pv + 2, 2, 3, 1, Pal.WOOD_D)
	# lots of trees in groves (avoid the lake and paths roughly)
	_cluster(f, 16, 16, int(W * 0.3), int(D * 0.06), 6, rng, [0, 2])
	_cluster(f, int(W * 0.55), 16, int(W * 0.4), int(D * 0.06), 6, rng, [0, 1])
	_cluster(f, 16, int(D * 0.44), int(W * 0.3), int(D * 0.04), 5, rng, [1])
	_cluster(f, int(W * 0.56), int(D * 0.4), int(W * 0.38), int(D * 0.05), 6, rng, [0, 2])
	_cluster(f, 16, D - 24, int(W * 0.4), 6, 5, rng, [0, 1, 2])
	_cluster(f, int(W * 0.56), D - 24, int(W * 0.38), 6, 5, rng, [0, 1])
	# lamps along the cross paths
	var k := 20
	while k < W - 20:
		if absi(k - cu) > 30:
			f.lamp(k, D / 2 - 6)
		k += 30
	f.zone(8, 8, W - 16, 10)
	f.zone(cu - 5, 10, 10, D - 20)

static func _water_top(f: CityFrame, lu: int, lv: int, lw: int, ld: int) -> void:
	## Lake surface sits 1 voxel below the lawn.
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, lu, 16, lv, lw, 1, ld, 0)
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, lu + lw / 3, 16, lv + ld / 3, lw * 3 / 4, 1, ld * 3 / 4, 0)

static func tv_tower(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	f.checker(0, 16, 0, f.W, 1, f.D, Pal.CONC_L, Pal.SIDEWALK, 8)
	var cu := f.W / 2
	var cv := f.D / 2
	f.cyl(cu - 50, 16, cv - 50, 100, 1, 100, Pal.GREY_L)
	f.zone(cu - 60, 6, 120, cv - 50)
	# visitor centre ring
	f.b.begin_building("civic", "Sky Tower Visitor Centre")
	f.cyl(cu - 40, Y, cv - 40, 80, 18, 80, Pal.WHITE)
	f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, cu - 38, Y + 2, cv - 38, 76, 12, 76, Pal.GLASS_T, Pal.WHITE, Vox.bands_param(10, 2))
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, cu - 36, Y + 1, cv - 36, 72, 16, 72, 0)
	f.air(cu - 6, Y + 1, cv - 42, 12, 10, 8)
	_sign_big(f, cu, Y + 19, cv - 40, "SKY TOWER", Pal.NAVY, Pal.WHITE, 2)
	f.b.end_building()
	f.b.begin_building("tower", "Sky Tower")
	# tapering shaft
	var y := Y
	var dia := 30
	var segs := [[30, 120], [26, 120], [22, 120], [20, 40]]
	for s in segs:
		var dd: int = s[0]
		var hh: int = s[1]
		f.cyl(cu - dd / 2, y, cv - dd / 2, dd, hh, dd, Pal.CONC_L)
		y += hh
	# lift shafts stripes
	f.box(cu - 1, Y + 18, cv - 16, 2, 380, 2, Pal.GLASS_D)
	# pod (observation deck + restaurant) around y 400-440
	var py := Y + 384
	f.cyl(cu - 30, py, cv - 30, 60, 4, 60, Pal.CONC_L)
	f.cyl(cu - 40, py + 4, cv - 40, 80, 6, 80, Pal.WHITE)
	f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, cu - 38, py + 10, cv - 38, 76, 18, 76, Pal.GLASS_T, Pal.WIN_LIT, Vox.bands_param(7, 2))
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, cu - 36, py + 10, cv - 36, 72, 17, 72, 0)
	f.cyl(cu - 11, py + 10, cv - 11, 22, 18, 22, Pal.CONC_L)
	f.cyl(cu - 40, py + 28, cv - 40, 80, 4, 80, Pal.WHITE)
	f.cyl(cu - 34, py + 32, cv - 34, 68, 4, 68, Pal.CONC_L)
	f.cyl(cu - 24, py + 36, cv - 24, 48, 4, 48, Pal.WHITE)
	f.cyl(cu - 40, py + 9, cv - 40, 80, 1, 80, Pal.WHITE)
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, cu - 36, py + 9, cv - 36, 72, 1, 72, 0)
	f.cyl(cu - 36, py + 9, cv - 36, 72, 1, 72, Pal.CONC_D)
	# second small pod
	f.cyl(cu - 16, py + 60, cv - 16, 32, 10, 32, Pal.WHITE)
	f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, cu - 15, py + 62, cv - 15, 30, 6, 30, Pal.GLASS_D, Pal.WHITE, Vox.bands_param(4, 2))
	# antenna mast with red/white bands to near the height limit
	var my := py + 70
	f.cyl(cu - 5, my, cv - 5, 10, 20, 10, Pal.WHITE)
	f.prim(Vox.SH_BOX, Vox.F_BANDS, cu - 2, my + 20, cv - 2, 4, Vox.WY - (my + 20) - 4, 4, Pal.RED, Pal.WHITE, Vox.bands_param(8, 8))
	f.box(cu - 1, Vox.WY - 4, cv - 1, 2, 2, 2, Pal.NEON_R)
	f.b.end_building()
	# lawn ring with trees
	for i in 10:
		var a := TAU * i / 10.0
		var rr := mini(f.W, f.D) / 2 - 16
		f.tree(cu + int(cos(a) * rr), cv + int(sin(a) * rr), 2)

static func bank(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	f.pave(0, 0, f.W, 30, Pal.GREY_L)
	var cu := f.W / 2
	var bw := mini(f.W - 20, 160)
	var u0 := cu - bw / 2
	var v0 := 34
	var bd := clampi(f.D - v0 - 20, 60, 120)
	var stone := Pal.BEIGE
	f.b.begin_building("bank", "First City Bank")
	_steps(f, cu - 40, v0 - 12, 80, 4, Pal.CONC_L)
	f.box(u0, Y, v0 - 4, bw, 4, bd + 4, Pal.CONC_L)
	f.shell(u0, Y + 4, v0, bw, 44, bd, stone, Pal.GLASS_D, Pal.CONC_D, 44, 10, 4, 6, 30, 3)
	_columns(f, u0 + 4, v0 - 10, bw - 8, 40, 14, Pal.WHITE, 6)
	f.box(u0 + 2, Y + 4, v0 - 12, bw - 4, 1, 12, Pal.CONC_L)
	f.box(u0 - 2, Y + 44, v0 - 14, bw + 4, 8, bd + 16, Pal.WHITE)
	f.text_c(cu, Y + 45, v0 - 15, "FIRST CITY BANK", Pal.GOLD, 1)
	_tri_u(f, u0 - 2, Y + 52, v0 - 14, bw + 4, 16, Pal.WHITE)
	f.box(cu - 7, Y + 5, v0, 14, 22, 2, Pal.GOLD)
	f.air(cu - 5, Y + 5, v0, 10, 20, 2)
	# office tower behind
	var tw := mini(bw - 40, 100)
	var td := mini(bd - 30, 70)
	var tv := v0 + bd - td - 6
	f.shell(cu - tw / 2, Y + 48, tv, tw, 200, td, Pal.SLATE, Pal.GLASS_T, Pal.CONC_D, 12, 5, 3, 2, 9, 6)
	f.box(cu - tw / 2 - 1, Y + 248, tv - 1, tw + 2, 4, td + 2, Pal.GOLD)
	f.text_c(cu, Y + 230, tv - 1, "BANK", Pal.GOLD, 3)
	f.b.end_building()
	# ATMs and security bollards
	for i in 3:
		f.box(u0 + 8 + i * 8, Y, v0 - 2, 5, 9, 2, Pal.METAL_D)
		f.box(u0 + 9 + i * 8, Y + 5, v0 - 3, 3, 2, 1, Pal.GLASS_T)
	var k := 6
	while k < f.W - 6:
		f.box(k, Y, 4, 2, 4, 2, Pal.METAL_D)
		k += 10
	f.zone(10, 4, f.W - 20, 22)

static func grand_hotel(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	var cu := f.W / 2
	var tw := mini(f.W - 50, 140)
	var td := mini(f.D - 90, 70)
	var v0 := 60
	# forecourt with porte-cochere, fountain, palms, taxis
	f.checker(0, 16, 0, f.W, 1, v0, Pal.CONC_L, Pal.TAN, 5)
	CityProps.fountain(f, cu, v0 / 2 - 4, 12)
	f.tree(10, 10, 3)
	f.tree(f.W - 10, 10, 3)
	f.tree(10, v0 - 10, 3)
	f.tree(f.W - 10, v0 - 10, 3)
	for i in 3:
		f.spawn("car", cu - 50 + i * 12, v0 - 14, 1, 0)
	f.zone(20, 6, f.W - 40, v0 - 14)
	f.b.begin_building("hotel", "Grand Hotel")
	# podium with ballroom
	f.shell(cu - tw / 2 - 10, Y, v0, tw + 20, 30, td + 20, Pal.CREAM, Pal.GLASS_T, Pal.CONC_D, 15, 10, 7, 2, 11, 6)
	f.box(cu - 20, Y + 18, v0 - 18, 40, 3, 18, Pal.GOLD)
	f.box(cu - 20, Y, v0 - 18, 3, 18, 3, Pal.GOLD)
	f.box(cu + 17, Y, v0 - 18, 3, 18, 3, Pal.GOLD)
	f.air(cu - 8, Y + 1, v0, 16, 14, 2)
	f.pave(cu - 4, 0, 8, v0, Pal.RED)
	# tower: two slabs in a T with lit windows
	var h := 340
	f.shell(cu - tw / 2, Y + 30, v0 + 10, tw, h - 30, 36, Pal.CREAM, Pal.GLASS, Pal.CONC_D, 12, 6, 3, 4, 6, 9)
	f.shell(cu - 20, Y + 30, v0 + 10, 40, h, td, Pal.CREAM, Pal.GLASS, Pal.CONC_D, 12, 6, 3, 4, 6, 9)
	var ky := Y + 42
	while ky < Y + h:
		f.box(cu - tw / 2, ky, v0 + 7, tw, 1, 3, Pal.WHITE)
		f.box(cu - tw / 2, ky + 1, v0 + 7, tw, 2, 1, Pal.GOLD)
		ky += 24
	f.box(cu - tw / 2 - 1, Y + h - 2, v0 + 9, tw + 2, 3, 38, Pal.GOLD)
	f.hip(cu - 22, Y + h + 30, v0 + 8, 44, 18, td + 4, Pal.ROOF_G)
	# rooftop neon sign
	f.box(cu - 46, Y + h + 1, v0 + 20, 1, 12, 1, Pal.METAL_D)
	f.box(cu + 46, Y + h + 1, v0 + 20, 1, 12, 1, Pal.METAL_D)
	f.text_c(cu, Y + h + 4, v0 + 20, "GRAND HOTEL", Pal.NEON_Y, 2)
	f.b.end_building()
	# pool deck on the podium
	if v0 + td + 30 < f.D:
		CityProps.roof_garden(f, cu - tw / 2 - 8, Y + 30, v0 + 48, tw + 16, td - 20, rng)

static func museum(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	var plaza := int(f.D * 0.38)
	f.checker(0, 16, 0, f.W, 1, plaza, Pal.CONC_L, Pal.BEIGE, 8)
	var cu := f.W / 2
	# glass pyramid in the plaza
	f.b.begin_building("pavilion", "Museum Pyramid")
	f.hip(cu - 30, Y, plaza / 2 - 26, 60, 30, 52, Pal.GLASS_T)
	f.prim(Vox.SH_HIP, Vox.F_AIR, cu - 28, Y, plaza / 2 - 24, 56, 27, 48, 0)
	f.b.end_building()
	# dinosaur skeleton
	var du := 16
	var dv := plaza / 2 - 10
	f.b.begin_building("statue", "T-Rex Skeleton")
	f.box(du + 4, Y, dv + 8, 2, 14, 2, Pal.WHITE)
	f.box(du + 12, Y, dv + 8, 2, 14, 2, Pal.WHITE)
	f.box(du, Y + 14, dv + 7, 20, 4, 4, Pal.WHITE)
	var k := 0
	while k < 18:
		f.box(du + k, Y + 11, dv + 6, 1, 8, 6, Pal.WHITE)
		k += 3
	f.box(du + 20, Y + 16, dv + 7, 6, 8, 4, Pal.WHITE)
	f.box(du + 24, Y + 22, dv + 6, 10, 6, 6, Pal.WHITE)
	f.box(du + 24, Y + 20, dv + 7, 8, 2, 4, Pal.WHITE)
	f.box(du - 12, Y + 12, dv + 8, 12, 3, 2, Pal.WHITE)
	f.box(du + 22, Y + 12, dv + 8, 3, 6, 2, Pal.WHITE)
	f.b.end_building()
	f.zone(10, 4, f.W - 20, plaza - 8)
	# main building
	var bw := mini(f.W - 24, 230)
	var bd := clampi(f.D - plaza - 16, 60, 120)
	var u0 := cu - bw / 2
	var v0 := plaza + 10
	f.b.begin_building("museum", "City Museum")
	_steps(f, cu - 60, plaza - 4, 120, 6, Pal.CONC_L)
	f.box(u0 - 2, Y, v0 - 16, bw + 4, 6, bd + 16, Pal.CONC_L)
	f.shell(u0, Y + 6, v0, bw, 50, bd, Pal.BEIGE, Pal.GLASS_D, Pal.CONC_D, 50, 14, 4, 10, 26, 2)
	_columns(f, u0 + 4, v0 - 14, bw - 8, 44, 12, Pal.WHITE, 6)
	f.box(u0 - 2, Y + 50, v0 - 16, bw + 4, 8, bd + 18, Pal.WHITE)
	f.text_c(cu, Y + 51, v0 - 17, "MUSEUM OF HISTORY", Pal.CHARCOAL, 1)
	_tri_u(f, u0 - 2, Y + 58, v0 - 16, bw + 4, 18, Pal.WHITE)
	f.box(u0, Y + 58, v0 + 4, bw, 3, bd - 4, Pal.SLATE)
	# banners
	for i in 4:
		var bu := u0 + 18 + i * (bw - 36) / 3
		f.box(bu, Y + 16, v0 - 1, 6, 26, 1, [Pal.RED, Pal.BLUE, Pal.GOLD, Pal.PURPLE][i])
	f.air(cu - 8, Y + 7, v0, 16, 24, 2)
	f.b.end_building()

static func construction(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.DIRT)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.DIRT, Pal.SAND_D, 70)
	# hoarding with signs
	f.box(0, Y, 0, f.W / 2 - 14, 10, 1, Pal.WHITE)
	f.box(f.W / 2 + 14, Y, 0, f.W / 2 - 14, 10, 1, Pal.WHITE)
	f.box(0, Y, 0, 1, 10, f.D, Pal.WHITE)
	f.box(f.W - 1, Y, 0, 1, 10, f.D, Pal.WHITE)
	f.box(0, Y, f.D - 1, f.W, 10, 1, Pal.WHITE)
	f.hazard(0, Y, 0, f.W / 2 - 14, 2, 1, Pal.YELLOW, Pal.BLACK, 3)
	f.hazard(f.W / 2 + 14, Y, 0, f.W / 2 - 14, 2, 1, Pal.YELLOW, Pal.BLACK, 3)
	_sign_big(f, f.W / 4, Y + 2, -1, "DANGER", Pal.YELLOW, Pal.BLACK, 1)
	_sign_big(f, f.W * 3 / 4, Y + 2, -1, "HARD HATS", Pal.BLUE, Pal.WHITE, 1)
	# half-built frame: columns + slabs, upper levels partial
	var fw := mini(f.W - 60, 150)
	var fd := mini(f.D - 70, 110)
	var u0 := 24
	var v0 := 40
	var floors := rng.randi_range(14, 22)
	f.box(u0 - 4, 14, v0 - 4, fw + 8, 3, fd + 8, Pal.CONC)
	f.b.begin_building("construction", "Unfinished Tower")
	for i in floors:
		var y := Y + i * 14
		var shrink := 0 if i < floors - 4 else (i - floors + 5) * 18
		var ww := fw - shrink
		if ww < 20:
			break
		if i < floors - 1:
			f.box(u0, y + 13, v0, ww, 1, fd, Pal.CONC_L)
		var cu := u0
		while cu <= u0 + ww - 3:
			var cv := v0
			while cv <= v0 + fd - 3:
				f.box(cu, y, cv, 3, 13, 3, Pal.CONC)
				cv += 22
			cu += 22
		if i < floors / 2:
			f.box(u0, y, v0, ww, 13, 2, Pal.CONC_L)
			f.box(u0 + 3, y + 3, v0, ww - 6, 7, 2, Pal.GLASS_T)
	# rebar sticking out of the top floor
	var top := Y + (floors - 1) * 14
	var k := u0
	while k < u0 + fw - 60:
		f.box(k, top + 13, v0, 1, 6, 1, Pal.RUST)
		k += 6
	# scaffolding on the front
	_scaffold(f, u0, v0 - 4, fw, mini(floors * 7, 110))
	f.b.end_building()
	# crane, mixer, materials, portacabins, excavator
	f.b.begin_building("crane", "Tower Crane")
	CityProps.crane(f, u0 + fw + 16, v0 + fd / 2, floors * 14 + 40, mini(f.W, 140) - 20)
	f.b.end_building()
	f.b.begin_building("site", "Site Office")
	f.box(f.W - 40, Y, f.D - 30, 30, 10, 12, Pal.WHITE)
	f.box(f.W - 40, Y + 10, f.D - 30, 30, 10, 12, Pal.BLUE)
	f.box(f.W - 36, Y + 3, f.D - 31, 8, 4, 1, Pal.GLASS)
	f.box(f.W - 36, Y + 13, f.D - 31, 8, 4, 1, Pal.GLASS)
	f.b.end_building()
	# cement mixer truck body
	f.cyl_v(30, Y + 6, 14, 12, 10, 16, Pal.ORANGE)
	f.box(28, Y, 10, 16, 6, 24, Pal.WHITE)
	f.box(30, Y + 6, 30, 12, 8, 6, Pal.ORANGE)
	# excavator
	var eu := f.W - 60
	f.box(eu, Y, 18, 20, 4, 14, Pal.CHARCOAL)
	f.box(eu + 2, Y + 4, 19, 16, 8, 12, Pal.YELLOW)
	f.box(eu + 4, Y + 12, 20, 6, 6, 6, Pal.GLASS)
	_line(f, eu + 18, Y + 12, eu + 34, Y + 22, 24, 2, 3, Pal.YELLOW)
	_line(f, eu + 34, Y + 22, eu + 40, Y + 4, 24, 2, 3, Pal.YELLOW)
	f.box(eu + 38, Y, 22, 6, 5, 7, Pal.METAL_D)
	# material piles
	f.ell_noise(f.W / 2 - 10, Y - 4, f.D - 30, 24, 16, 20, Pal.SAND, Pal.SAND_D, 80)
	for i in 4:
		f.cyl_u(14, Y + i * 3, f.D - 40 + (i % 2) * 2, 30, 3, 3, Pal.CONC_D)
	for i in 3:
		f.box(60 + i * 12, Y, f.D - 20, 10, 2 + i, 10, Pal.WOOD)
	f.spawn("truck", f.W * 0.5, 16, 0, -1)

static func _scaffold(f: CityFrame, u: int, v: int, w: int, h: int) -> void:
	var k := u
	while k <= u + w:
		f.box(k, Y, v, 1, h, 1, Pal.METAL)
		k += 10
	var y := Y + 7
	while y < Y + h:
		f.box(u, y, v - 2, w, 1, 3, Pal.WOOD)
		f.box(u, y + 3, v - 2, w, 1, 1, Pal.ORANGE)
		y += 14

# ================================================================ sport & leisure

static func stadium(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	var W := f.W
	var D := f.D
	var cu := W / 2
	var cv := D / 2
	# pitch with mowing stripes + track
	var pw := mini(W - 120, 200)
	var pd := mini(D - 120, 130)
	var pu := cu - pw / 2
	var pv := cv - pd / 2
	f.pave(pu - 14, pv - 14, pw + 28, pd + 28, Pal.TERRACOTTA)
	f.stripes(pu, 16, pv, pw, 1, pd, Pal.GRASS, Pal.GRASS2, 12)
	f.box(pu, 16, pv, pw, 1, 1, Pal.WHITE)
	f.box(pu, 16, pv + pd - 1, pw, 1, 1, Pal.WHITE)
	f.box(pu, 16, pv, 1, 1, pd, Pal.WHITE)
	f.box(pu + pw - 1, 16, pv, 1, 1, pd, Pal.WHITE)
	f.box(cu, 16, pv, 1, 1, pd, Pal.WHITE)
	f.prim(Vox.SH_CYL_Y, Vox.F_SOLID, cu - 18, 16, cv - 18, 36, 1, 36, Pal.WHITE)
	f.prim(Vox.SH_CYL_Y, Vox.F_SOLID, cu - 17, 16, cv - 17, 34, 1, 34, Pal.GRASS)
	for side in 2:
		var gu := pu if side == 0 else pu + pw - 30
		f.box(gu, 16, cv - 30, 30, 1, 60, Pal.WHITE)
		f.box(gu + (1 if side == 0 else 0), 16, cv - 29, 29, 1, 58, Pal.GRASS)
		var gx := pu - 3 if side == 0 else pu + pw
		f.box(gx, Y, cv - 12, 3, 10, 1, Pal.WHITE)
		f.box(gx, Y, cv + 11, 3, 10, 1, Pal.WHITE)
		f.box(gx, Y + 9, cv - 12, 3, 1, 24, Pal.WHITE)
	f.zone(pu, pv, pw, pd)
	# stands: four stepped tiers with coloured seats
	var colors := [Pal.RED, Pal.BLUE, Pal.RED, Pal.BLUE]
	var seat2 := Pal.WHITE
	var tiers := 12
	var gap := 18
	var names := ["North Stand", "South Stand", "West Stand", "East Stand"]
	for s in 4:
		f.b.begin_building("stand", "Stadium " + names[s])
		for i in tiers:
			var off := gap + i * 3
			var y := Y + i * 3
			var c: int = colors[s] if (i / 3) % 2 == 0 else seat2
			match s:
				0: f.box(pu - off, y, pv - off - 3, pw + 2 * off, 3, 3, c)
				1: f.box(pu - off, y, pv + pd + off, pw + 2 * off, 3, 3, c)
				2: f.box(pu - off - 3, y, pv - off, 3, 3, pd + 2 * off, c)
				_: f.box(pu + pw + off, y, pv - off, 3, 3, pd + 2 * off, c)
		var outer := gap + tiers * 3
		var oh := tiers * 3
		# solid underside / outer wall with gates
		match s:
			0:
				f.stripes(pu - outer, Y, pv - outer, pw + 2 * outer, oh, 4, Pal.CONC, Pal.CONC_D, 8)
				f.box(pu - outer, Y + oh - 4, pv - outer - 1, pw + 2 * outer, 2, 1, colors[s])
				f.box(pu - outer, Y + oh, pv - outer, pw + 2 * outer, 4, 20, Pal.METAL) # roof canopy
			1:
				f.stripes(pu - outer, Y, pv + pd + outer - 4, pw + 2 * outer, oh, 4, Pal.CONC, Pal.CONC_D, 8)
				f.box(pu - outer, Y + oh - 4, pv + pd + outer, pw + 2 * outer, 2, 1, colors[s])
				f.box(pu - outer, Y + oh, pv + pd + outer - 20, pw + 2 * outer, 4, 20, Pal.METAL)
			2:
				f.stripes(pu - outer, Y, pv - outer, 4, oh, pd + 2 * outer, Pal.CONC, Pal.CONC_D, 8)
				f.box(pu - outer - 1, Y + oh - 4, pv - outer, 1, 2, pd + 2 * outer, colors[s])
			_:
				f.stripes(pu + pw + outer - 4, Y, pv - outer, 4, oh, pd + 2 * outer, Pal.CONC, Pal.CONC_D, 8)
				f.box(pu + pw + outer, Y + oh - 4, pv - outer, 1, 2, pd + 2 * outer, colors[s])
		f.b.end_building()
	var outer2 := gap + tiers * 3
	# gates in the front wall + big sign
	for i in 3:
		f.air(cu - 60 + i * 50, Y, pv - outer2, 14, 14, 4)
	_sign_big(f, cu, Y + tiers * 3 + 4, pv - outer2 - 1, "CITY STADIUM", Pal.NAVY, Pal.WHITE, 4)
	# scoreboard behind a goal
	f.b.begin_building("sign", "Stadium Scoreboard")
	f.box(pu - outer2 + 4, Y + tiers * 3, cv - 20, 3, 30, 40, Pal.BLACK)
	f.box(pu - outer2 + 7, Y + tiers * 3 + 22, cv - 18, 1, 4, 36, Pal.NEON_Y)
	f.b.end_building()
	# floodlight masts at the corners
	for c in 4:
		var mu := pu - outer2 - 6 if c % 2 == 0 else pu + pw + outer2 + 2
		var mv := pv - outer2 - 6 if c < 2 else pv + pd + outer2 + 2
		mu = clampi(mu, 2, W - 8)
		mv = clampi(mv, 2, D - 8)
		f.b.begin_building("mast", "Floodlight")
		f.box(mu, Y, mv, 4, 110, 4, Pal.METAL_D)
		f.box(mu - 6, Y + 110, mv - 6, 16, 10, 16, Pal.METAL_D)
		f.box(mu - 6, Y + 111, mv - 6, 16, 8, 16, Pal.LAMP)
		f.box(mu - 5, Y + 112, mv - 5, 14, 6, 14, Pal.METAL_D)
		f.b.end_building()
	# concourse zone + bus
	f.zone(4, 4, W - 8, maxi(pv - outer2 - 6, 8))
	f.spawn("bus", 30.0, 12.0, 1, 0)

static func skate_park(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.CONC, Pal.CONC_L, 40)
	var W := f.W
	var D := f.D
	# half-pipe
	var hw := mini(W - 40, 70)
	f.box(20, Y, 20, hw, 16, 40, Pal.CONC_L)
	_halfpipe_air(f, 20, 22, hw)
	f.box(20, Y + 16, 18, hw, 1, 4, Pal.METAL)
	f.box(20, Y + 16, 58, hw, 1, 4, Pal.METAL)
	# bowl
	var bv := D - 60
	f.box(20, 12, bv, 50, 5, 44, Pal.CONC_L)
	f.prim(Vox.SH_ELL, Vox.F_AIR, 22, 6, bv + 2, 46, 22, 40, 0)
	# funbox, ramps, rails
	var fu := W - 70
	f.box(fu, Y, 30, 30, 6, 20, Pal.CONC_L)
	f.wedge("+u", fu - 16, Y, 30, 16, 6, 20, Pal.CONC_L)
	f.wedge("-u", fu + 30, Y, 30, 16, 6, 20, Pal.CONC_L)
	f.box(fu + 4, Y + 6, 40, 22, 2, 1, Pal.METAL)
	for i in 3:
		f.box(fu - 10 + i * 20, Y, 80, 1, 4, 1, Pal.METAL_D)
	f.box(fu - 10, Y + 4, 80, 41, 1, 1, Pal.METAL)
	f.wedge("+v", fu, Y, 100, 26, 10, 18, Pal.CONC_L)
	f.wedge("-v", fu, Y, 118, 26, 10, 18, Pal.CONC_L)
	# graffiti walls
	f.b.begin_building("wall", "Graffiti Wall")
	f.box(4, Y, D - 8, W - 8, 14, 3, Pal.CONC_D)
	f.noise(4, Y + 1, D - 9, W - 8, 12, 1, Pal.AIR, Pal.PINK, 40)
	f.noise(4, Y + 2, D - 9, W - 8, 10, 1, Pal.AIR, Pal.LIME, 30)
	f.noise(4, Y + 4, D - 9, W - 8, 8, 1, Pal.AIR, Pal.CYAN, 30)
	f.text(12, Y + 4, D - 10, "SKATE OR DIE", Pal.PURPLE, 1)
	f.b.end_building()
	f.lamp(W / 2, D / 2)
	f.bench(6, D / 2, false)
	f.zone(4, 4, W - 8, D - 8)

static func _halfpipe_air(f: CityFrame, u: int, v: int, w: int) -> void:
	## Carves the quarter-circle transitions of a half-pipe (axis along u).
	var sh := Vox.SH_CYL_X if f.ux != 0 else Vox.SH_CYL_Z
	f.prim(sh, Vox.F_AIR, u, Y + 1, v, w, 36, 36, 0)

static func fun_fair(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.GRASS)
	f.noise(0, 16, 0, f.W, 1, f.D, Pal.GRASS, Pal.SAND_D, 90)
	var W := f.W
	var D := f.D
	# entrance arch
	f.b.begin_building("sign", "Fun Fair Gate")
	f.box(W / 2 - 34, Y, 4, 6, 34, 6, Pal.RED)
	f.box(W / 2 + 28, Y, 4, 6, 34, 6, Pal.RED)
	f.box(W / 2 - 38, Y + 34, 3, 76, 14, 8, Pal.YELLOW)
	f.text_c(W / 2, Y + 37, 2, "FUN FAIR", Pal.RED, 2)
	f.stripes(W / 2 - 38, Y + 48, 3, 76, 2, 8, Pal.RED, Pal.WHITE, 4)
	f.b.end_building()
	f.pave(W / 2 - 14, 0, 28, D - 10, Pal.SAND_D)
	f.zone(W / 2 - 14, 10, 28, D - 30)
	# ferris wheel (vertical plane along u)
	var wu := 30
	var dia := mini(130, W / 2 - 20)
	var wv := D / 2 - 6
	var wy := Y + 14
	var cu := wu + dia / 2
	var cy := wy + dia / 2
	f.b.begin_building("ride", "Ferris Wheel")
	_ring_v(f, wu, wy, wv, dia, 3, 2, Pal.WHITE)
	_ring_v(f, wu + 12, wy + 12, wv, dia - 24, 2, 2, Pal.RED)
	for i in 8:
		var a := TAU * i / 8.0
		_line(f, cu, cy, cu + cos(a) * (dia / 2 - 2), cy + sin(a) * (dia / 2 - 2), wv, 2, 2, Pal.WHITE)
	f.box(cu - 3, cy - 3, wv - 2, 6, 6, 6, Pal.METAL_D)
	for i in 12:
		var a := TAU * i / 12.0
		var gu := int(cu + cos(a) * (dia / 2)) - 3
		var gy := int(cy + sin(a) * (dia / 2)) - 8
		f.box(gu, gy, wv - 3, 7, 6, 8, [Pal.RED, Pal.YELLOW, Pal.BLUE, Pal.GREEN, Pal.PINK, Pal.ORANGE][i % 6])
		f.box(gu + 3, gy + 6, wv, 1, 2, 2, Pal.METAL_D)
	# A-frame legs
	_line(f, cu - dia / 3, Y, cu, cy, wv - 6, 3, 3, Pal.METAL)
	_line(f, cu + dia / 3, Y, cu, cy, wv - 6, 3, 3, Pal.METAL)
	_line(f, cu - dia / 3, Y, cu, cy, wv + 5, 3, 3, Pal.METAL)
	_line(f, cu + dia / 3, Y, cu, cy, wv + 5, 3, 3, Pal.METAL)
	f.box(cu - 16, Y, wv - 10, 32, 8, 20, Pal.BLUE)
	f.b.end_building()
	# roller coaster around the back half of the lot
	f.b.begin_building("ride", "Roller Coaster")
	var path := []
	var x0 := W / 2 + 20
	var x1 := W - 14
	var z0 := 30
	var z1 := D - 20
	var per := 2 * ((x1 - x0) + (z1 - z0))
	var t := 0
	var last_h := -1
	while t < per:
		var pu: int
		var pv: int
		if t < x1 - x0:
			pu = x0 + t
			pv = z0
		elif t < (x1 - x0) + (z1 - z0):
			pu = x1
			pv = z0 + t - (x1 - x0)
		elif t < 2 * (x1 - x0) + (z1 - z0):
			pu = x1 - (t - (x1 - x0) - (z1 - z0))
			pv = z1
		else:
			pu = x0
			pv = z1 - (t - 2 * (x1 - x0) - (z1 - z0))
		var hgt := 8 + int(50.0 * pow(absf(sin(t * TAU / per * 3.0)), 2.0)) + int(20.0 * absf(sin(t * TAU / per)))
		var lo := hgt if last_h < 0 else mini(hgt, last_h)
		var hi := hgt if last_h < 0 else maxi(hgt, last_h)
		f.box(pu - 2, Y + lo, pv - 2, 5, hi - lo + 1, 5, Pal.RED)
		last_h = hgt
		if t % 16 == 0:
			f.box(pu, Y, pv, 1, hgt, 1, Pal.WHITE)
		t += 3
	f.b.end_building()
	# carousel
	var ku := W / 2 + 60
	var kv := D / 2
	f.b.begin_building("ride", "Carousel")
	f.cyl(ku - 22, Y, kv - 22, 44, 3, 44, Pal.GOLD)
	f.cyl(ku - 3, Y + 3, kv - 3, 6, 20, 6, Pal.GOLD)
	for i in 8:
		var a := TAU * i / 8.0
		var hu := ku + int(cos(a) * 15)
		var hv := kv + int(sin(a) * 15)
		f.box(hu, Y + 3, hv, 1, 20, 1, Pal.GOLD)
		f.box(hu - 3, Y + 7, hv - 1, 7, 5, 3, [Pal.WHITE, Pal.TAN, Pal.BLACK, Pal.PINK][i % 4])
	f.cyl(ku - 24, Y + 23, kv - 24, 48, 2, 48, Pal.RED)
	f.hip(ku - 24, Y + 25, kv - 24, 48, 14, 48, Pal.RED)
	f.stripes(ku - 24, Y + 25, kv - 24, 48, 4, 48, Pal.RED, Pal.WHITE, 4)
	f.hip(ku - 22, Y + 27, kv - 22, 44, 12, 44, Pal.RED)
	f.b.end_building()
	# drop tower
	f.b.begin_building("ride", "Drop Tower")
	f.box(W - 40, Y, 50, 8, 180, 8, Pal.METAL)
	f.box(W - 44, Y + 80, 46, 16, 8, 16, Pal.ORANGE)
	f.box(W - 42, Y + 180, 48, 12, 6, 12, Pal.RED)
	f.box(W - 37, Y + 186, 53, 2, 10, 2, Pal.NEON_R)
	f.b.end_building()
	# stalls along the midway
	var k := 30
	var cols := [Pal.RED, Pal.BLUE, Pal.GREEN, Pal.PURPLE, Pal.ORANGE]
	var stalls := ["POPCORN", "CANDY", "HOT DOGS", "PRIZES", "DARTS"]
	var i := 0
	while k < D - 40:
		var c: int = cols[i % cols.size()]
		f.b.begin_building("stall", stalls[i % stalls.size()].capitalize() + " Stall")
		f.box(W / 2 + 16, Y, k, 14, 10, 16, Pal.WHITE)
		f.air(W / 2 + 16, Y + 4, k + 2, 1, 5, 12)
		f.stripes(W / 2 + 14, Y + 10, k - 1, 18, 2, 18, c, Pal.WHITE, 3)
		f.b.end_building()
		k += 24
		i += 1
	# bumper cars
	f.b.begin_building("ride", "Bumper Cars")
	f.box(14, Y, D - 50, 50, 1, 36, Pal.METAL_D)
	for j in 4:
		f.box(14 + (j % 2) * 48, Y, D - 50 + (j / 2) * 34, 2, 16, 2, Pal.YELLOW)
	f.stripes(12, Y + 16, D - 52, 54, 2, 40, Pal.YELLOW, Pal.BLUE, 6)
	for j in 5:
		f.box(20 + j * 8, Y + 1, D - 40 + (j % 2) * 10, 6, 3, 4, [Pal.RED, Pal.BLUE, Pal.GREEN, Pal.YELLOW, Pal.PINK][j])
	f.b.end_building()
	f.zone(10, 10, W / 2 - 20, D - 20)

static func pocket_park(f: CityFrame, rng: RandomNumberGenerator) -> void:
	_lawn(f)
	var W := f.W
	var D := f.D
	var style := rng.randi() % 3
	f.pave(W / 2 - 4, 0, 8, D, Pal.SIDEWALK)
	f.pave(0, D / 2 - 4, W, 8, Pal.SIDEWALK)
	match style:
		0:
			CityProps.fountain(f, W / 2, D / 2, 12)
			for i in 4:
				f.flowerbed(10 + (i % 2) * (W - 34), 10 + (i / 2) * (D - 34), 24, 24)
		1:
			CityProps.statue(f, W / 2, D / 2, Pal.TEAL)
			CityProps.playground(f, 8, 8)
			# dog run
			f.fence(W / 2 + 8, D / 2 + 8, W / 2 - 16, true, Pal.METAL, 4)
			f.fence(W / 2 + 8, D - 8, W / 2 - 16, true, Pal.METAL, 4)
			f.fence(W / 2 + 8, D / 2 + 8, D / 2 - 16, false, Pal.METAL, 4)
			f.fence(W - 8, D / 2 + 8, D / 2 - 16, false, Pal.METAL, 4)
		_:
			# chess tables + pergola
			for i in 4:
				var tu := 14 + i * 14
				f.box(tu, Y, D / 2 + 14, 2, 4, 2, Pal.CONC)
				f.checker(tu - 2, Y + 4, D / 2 + 12, 6, 1, 6, Pal.WHITE, Pal.BLACK, 1)
			f.b.begin_building("pavilion", "Park Pergola")
			for i in 4:
				f.box(W / 2 + 12 + (i % 2) * 30, Y, 12 + (i / 2) * 20, 2, 14, 2, Pal.WOOD)
			f.stripes(W / 2 + 10, Y + 14, 10, 36, 1, 26, Pal.WOOD, Pal.AIR, 2)
			f.noise(W / 2 + 10, Y + 15, 10, 36, 2, 26, Pal.AIR, Pal.LEAF, 120)
			f.b.end_building()
	_cluster(f, 8, 8, W - 16, D - 16, clampi(W * D / 2500, 4, 14), rng)
	for i in 4:
		f.bench(W / 2 + (8 if i % 2 == 0 else -16), D / 2 + (8 if i < 2 else -11), true)
	f.zone(4, 4, W - 8, D - 8)

# ================================================================ services

static func hospital(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	var W := f.W
	var D := f.D
	var cu := W / 2
	var bw := mini(W - 40, 200)
	var bd := clampi(D / 2, 60, 100)
	var u0 := cu - bw / 2
	var v0 := 40
	f.pave(0, 0, W, v0, Pal.SIDEWALK)
	var floors := 8
	var h := 16 + floors * 12
	f.b.begin_building("hospital", "St. Mary's Hospital")
	f.shell(u0, Y, v0, bw, 16, bd, Pal.WHITE, Pal.GLASS_T, Pal.CONC_D, 16, 10, 8, 2, 11, 4)
	f.shell(u0, Y + 16, v0, bw, floors * 12, bd, Pal.WHITE, Pal.GLASS, Pal.CONC_D, 12, 6, 4, 3, 6, 8)
	f.box(u0, Y + 16, v0 - 1, bw, 2, 1, Pal.CYAN)
	# big red crosses on the facade and the sign
	for s in 2:
		var xu := u0 + 12 if s == 0 else u0 + bw - 36
		f.box(xu, Y + h - 40, v0 - 1, 24, 8, 1, Pal.RED)
		f.box(xu + 8, Y + h - 48, v0 - 1, 8, 24, 1, Pal.RED)
	f.box(cu - 36, Y + h - 22, v0 - 2, 72, 14, 1, Pal.WHITE)
	f.text_c(cu, Y + h - 20, v0 - 3, "HOSPITAL", Pal.RED, 2)
	cornice(f, u0, Y + h, v0, bw, bd, Pal.CYAN)
	# roof helipad with a helicopter
	var ps := 44
	var pu := cu - ps / 2
	var pv := v0 + bd / 2 - ps / 2
	f.box(pu - 2, Y + h + 2, pv - 2, ps + 4, 2, ps + 4, Pal.METAL_D)
	CityProps.helipad(f, pu, Y + h + 5, pv, ps)
	f.box(pu - 2, Y + h + 5, pv - 2, 1, 1, 1, Pal.NEON_G)
	f.box(pu + ps + 1, Y + h + 5, pv + ps + 1, 1, 1, 1, Pal.NEON_G)
	f.b.spawn("heli", f.wpos(pu + ps * 0.5, Y + h + 5, pv + ps * 0.5), f.yaw(1, 0))
	CityProps.ac_unit(f, u0 + 6, Y + h + 2, v0 + 6)
	CityProps.ac_unit(f, u0 + bw - 14, Y + h + 2, v0 + 6)
	# side wing
	f.shell(u0 + bw - 50, Y, v0 + bd, 50, 52, mini(D - v0 - bd - 30, 60), Pal.WHITE, Pal.GLASS, Pal.CONC_D, 12, 6, 4, 3, 6, 6)
	f.b.end_building()
	# emergency entrance canopy
	f.b.begin_building("canopy", "Emergency Entrance")
	f.box(u0 + 8, Y + 14, v0 - 22, 50, 2, 22, Pal.RED)
	f.box(u0 + 8, Y, v0 - 22, 2, 14, 2, Pal.WHITE)
	f.box(u0 + 56, Y, v0 - 22, 2, 14, 2, Pal.WHITE)
	f.box(u0 + 8, Y + 16, v0 - 23, 50, 7, 1, Pal.WHITE)
	f.text_c(u0 + 33, Y + 17, v0 - 24, "EMERGENCY", Pal.RED)
	f.b.end_building()
	f.air(u0 + 20, Y + 1, v0, 24, 12, 2)
	f.box(u0 + 12, 16, v0 - 30, 1, 1, 28, Pal.LINE_Y)
	f.zone(cu - 30, 4, 60, v0 - 8)
	# visitor parking + garden
	var by := v0 + bd + 4
	if D - by > 40:
		CityProps.car_park(f, 4, by, bw - 60, D - by - 4, rng, 0.25, 6)
	f.tree(6, 8, 2)
	f.tree(W - 8, 8, 2)

static func police(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	var W := f.W
	var D := f.D
	var cu := W / 2
	var bw := mini(W - 30, 150)
	var bd := clampi(D / 3, 50, 80)
	var u0 := cu - bw / 2
	var v0 := 24
	f.pave(0, 0, W, v0, Pal.SIDEWALK)
	f.b.begin_building("police", "Police Headquarters")
	f.shell(u0, Y, v0, bw, 52, bd, Pal.GREY_L, Pal.GLASS_D, Pal.CONC_D, 13, 8, 5, 3, 6, 6)
	f.box(u0, Y + 14, v0 - 1, bw, 4, 1, Pal.BLUE)
	f.box(u0, Y + 18, v0 - 1, bw, 1, 1, Pal.WHITE)
	# blue POLICE sign + lamp
	f.box(cu - 30, Y + 54, v0 + 2, 60, 18, 2, Pal.BLUE)
	f.text_c(cu, Y + 57, v0 + 1, "POLICE", Pal.WHITE, 2)
	f.box(cu - 30, Y + 71, v0 + 1, 60, 1, 1, Pal.NEON_B)
	f.box(cu - 12, Y, v0 - 12, 24, 2, 12, Pal.CONC_L)
	f.air(cu - 5, Y + 1, v0, 10, 10, 2)
	f.box(cu - 8, Y + 12, v0 - 10, 16, 2, 10, Pal.NAVY)
	f.box(cu - 2, Y + 14, v0 - 6, 4, 4, 4, Pal.NEON_B)
	cornice(f, u0, Y + 52, v0, bw, bd, Pal.NAVY)
	CityProps.antenna(f, u0 + 10, Y + 54, v0 + bd - 12, 40)
	CityProps.dish(f, u0 + bw - 14, Y + 54, v0 + bd - 14)
	f.b.end_building()
	CityProps.flag(f, 8, 10, Pal.NAVY, Pal.WHITE, 40)
	# secure vehicle yard with patrol cars and the tank
	var yv := v0 + bd + 8
	var yd := D - yv - 6
	f.pave(4, yv, W - 8, yd, Pal.ASPHALT)
	f.fence(4, yv, W - 8, true, Pal.METAL, 10)
	f.fence(4, yv, yd, false, Pal.METAL, 10)
	f.fence(W - 5, yv, yd, false, Pal.METAL, 10)
	f.fence(4, D - 6, W - 8, true, Pal.METAL, 10)
	f.air(cu - 14, Y, yv, 28, 10, 1)
	var k := 10
	var n := 0
	while k < W - 20 and n < 5:
		f.box(k, 16, yv + 6, 1, 1, 22, Pal.LINE_W)
		f.spawn("car", k + 6.5, yv + 17.0, 0, -1)
		k += 14
		n += 1
	f.spawn("tank", cu + 0.5, yv + yd * 0.6, 0, -1)
	f.hazard(cu - 20, 16, yv + yd / 2 - 18, 40, 1, 36, Pal.YELLOW, Pal.ASPHALT, 4)

static func fire_station(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC_L)
	var W := f.W
	var D := f.D
	var bw := mini(W - 40, 140)
	var u0 := 10
	var v0 := 36
	var bd := clampi(D / 2, 50, 80)
	f.pave(u0, 0, bw, v0, Pal.CONC)
	f.b.begin_building("fire", "Fire Station No. 7")
	f.shell(u0, Y, v0, bw, 46, bd, Pal.BRICK, Pal.GLASS, Pal.CONC_D, 23, 8, 4, 6, 8, 5)
	var nd := clampi(bw / 32, 2, 4)
	for i in nd:
		var du := u0 + 6 + i * 32
		f.air(du, Y + 1, v0, 24, 20, 2)
		f.bands(du, Y + 1, v0 + 1, 24, 20, 1, Pal.RED, Pal.MAROON, 2, 1)
		f.box(du - 2, Y + 21, v0 - 1, 28, 2, 1, Pal.WHITE)
		f.text_c(du + 12, Y + 24, v0 - 1, str(i + 1), Pal.GOLD)
		f.box(du + 6, 16, 0, 12, 1, v0, Pal.CONC_L)
	f.box(u0, Y + 31, v0 - 2, bw, 12, 1, Pal.RED)
	f.text_c(u0 + bw / 2, Y + 33, v0 - 3, "FIRE STATION", Pal.WHITE, 1 if bw < 110 else 2)
	cornice(f, u0, Y + 46, v0, bw, bd, Pal.WHITE)
	# hose tower
	var tu := u0 + bw + 4
	f.shell(tu, Y, v0 + 10, 20, 90, 20, Pal.BRICK, Pal.GLASS, Pal.CONC_D, 15, 6, 3, 5, 6, 3)
	f.hip(tu - 1, Y + 90, v0 + 9, 22, 8, 22, Pal.SLATE)
	f.box(tu + 6, Y + 74, v0 + 9, 8, 8, 1, Pal.WHITE)
	f.box(tu + 9, Y + 77, v0 + 8, 1, 4, 1, Pal.BLACK)
	f.b.end_building()
	f.b.hydrant(f.wx(u0 + bw + 30, 6), Y, f.wz(u0 + bw + 30, 6))
	# training yard
	var by := v0 + bd + 6
	if D - by > 30:
		f.pave(4, by, W - 8, D - by - 4, Pal.ASPHALT)
		f.box(20, Y, by + 10, 30, 30, 20, Pal.CONC_D)
		f.air(22, Y + 1, by + 10, 10, 10, 1)
		f.hazard(4, 16, by, W - 8, 1, 2, Pal.YELLOW, Pal.ASPHALT, 3)
	f.spawn("truck", u0 + 18.0, v0 * 0.5, 0, -1)

static func school(f: CityFrame, rng: RandomNumberGenerator) -> void:
	_lawn(f)
	var W := f.W
	var D := f.D
	var u0 := 10
	var v0 := 24
	var bw := mini(W - 20, 200)
	var wing := 40
	var bd := clampi(D / 2 - 10, 60, 110)
	f.pave(0, 0, W, v0, Pal.SIDEWALK)
	f.b.begin_building("school", "Maple Grove School")
	f.shell(u0, Y, v0, bw, 38, wing, Pal.BRICK, Pal.GLASS, Pal.WOOD, 12, 8, 6, 3, 7, 4)
	f.shell(u0, Y, v0 + wing, wing, 38, bd - wing, Pal.BRICK, Pal.GLASS, Pal.WOOD, 12, 8, 6, 3, 7, 4)
	f.shell(u0 + bw - wing, Y, v0 + wing, wing, 38, bd - wing, Pal.BRICK, Pal.GLASS, Pal.WOOD, 12, 8, 6, 3, 7, 4)
	f.box(u0 - 1, Y + 38, v0 - 1, bw + 2, 2, wing + 2, Pal.CONC_L)
	f.box(u0 - 1, Y + 38, v0 + wing, wing + 2, 2, bd - wing + 1, Pal.CONC_L)
	f.box(u0 + bw - wing - 1, Y + 38, v0 + wing, wing + 2, 2, bd - wing + 1, Pal.CONC_L)
	# entrance with clock tower
	var cu := u0 + bw / 2
	f.shell(cu - 10, Y, v0 - 4, 20, 60, 20, Pal.BRICK_D, Pal.GLASS, Pal.WOOD, 15, 6, 3, 4, 6, 3)
	f.hip(cu - 11, Y + 60, v0 - 5, 22, 10, 22, Pal.SLATE)
	f.cyl_v(cu - 6, Y + 46, v0 - 5, 12, 12, 1, Pal.WHITE)
	f.box(cu, Y + 52, v0 - 6, 1, 5, 1, Pal.BLACK)
	f.air(cu - 4, Y + 1, v0 - 4, 8, 10, 2)
	f.box(cu - 34, Y + 26, v0 - 1, 68, 9, 1, Pal.CREAM)
	f.text_c(cu, Y + 28, v0 - 2, "SCHOOL", Pal.NAVY, 1)
	f.b.end_building()
	CityProps.flag(f, cu + 18, 8, Pal.RED, Pal.WHITE, 36)
	# sports field with track, basketball court, playground
	var fv := v0 + bd + 10
	var fd := D - fv - 8
	if fd > 50:
		var fw := mini(W - 80, 180)
		f.pave(8, fv, fw, fd, Pal.TERRACOTTA)
		f.stripes(16, 16, fv + 8, fw - 16, 1, fd - 16, Pal.GRASS, Pal.GRASS2, 10)
		f.box(16, 16, fv + fd / 2, fw - 16, 1, 1, Pal.WHITE)
		f.zone(8, fv, fw, fd)
		# basketball court
		var bu := fw + 16
		if W - bu > 40:
			f.pave(bu, fv, mini(W - bu - 6, 50), mini(fd, 80), Pal.BLUE)
			f.box(bu + 2, 16, fv + mini(fd, 80) / 2, mini(W - bu - 10, 46), 1, 1, Pal.WHITE)
			f.box(bu + mini(W - bu - 6, 50) / 2, Y, fv + 2, 1, 14, 1, Pal.METAL_D)
			f.box(bu + mini(W - bu - 6, 50) / 2 - 3, Y + 14, fv + 2, 7, 5, 1, Pal.WHITE)
	CityProps.playground(f, u0 + wing + 10, v0 + wing + 8)
	f.zone(u0 + wing + 6, v0 + wing + 4, bw - 2 * wing - 12, bd - wing - 8)
	f.spawn("bus", u0 + bw * 0.5 + 40, 10.0, 1, 0)

static func church(f: CityFrame, rng: RandomNumberGenerator) -> void:
	_lawn(f)
	var W := f.W
	var D := f.D
	var cu := W / 2
	var nw := 48
	var nd := mini(D - 60, 120)
	var v0 := 36
	f.pave(cu - 6, 0, 12, v0, Pal.SIDEWALK)
	f.b.begin_building("church", "St. Andrew's Church")
	# nave + aisles
	f.shell(cu - nw / 2, Y, v0, nw, 40, nd, Pal.STONE, Pal.PURPLE, Pal.WOOD, 40, 10, 3, 10, 20, 0)
	f.gable_v(cu - nw / 2 - 2, Y + 40, v0, nw + 4, nw / 2 + 2, nd, Pal.SLATE)
	f.shell(cu - nw / 2 - 14, Y, v0 + 24, 14, 24, nd - 24, Pal.STONE, Pal.BLUE, Pal.WOOD, 24, 10, 3, 6, 12, 0)
	f.shell(cu + nw / 2, Y, v0 + 24, 14, 24, nd - 24, Pal.STONE, Pal.BLUE, Pal.WOOD, 24, 10, 3, 6, 12, 0)
	f.wedge("+u", cu - nw / 2 - 15, Y + 24, v0 + 24, 16, 10, nd - 24, Pal.SLATE)
	f.wedge("-u", cu + nw / 2 - 1, Y + 24, v0 + 24, 16, 10, nd - 24, Pal.SLATE)
	# transept
	f.shell(cu - nw / 2 - 26, Y, v0 + nd - 50, nw + 52, 40, 30, Pal.STONE, Pal.PURPLE, Pal.WOOD, 40, 8, 3, 10, 20, 0)
	f.gable_u(cu - nw / 2 - 28, Y + 40, v0 + nd - 50, nw + 56, 16, 30, Pal.SLATE)
	# apse
	f.cyl(cu - nw / 2 + 4, Y, v0 + nd - 20, nw - 8, 36, 40, Pal.STONE)
	f.ell(cu - nw / 2 + 4, Y + 26, v0 + nd - 20, nw - 8, 24, 40, Pal.SLATE)
	# tower and spire over the entrance
	var ts := 26
	var tv := v0 - ts + 6
	f.shell(cu - ts / 2, Y, tv, ts, 90, ts, Pal.STONE, Pal.GLASS_D, Pal.WOOD, 30, 8, 3, 12, 12, 0)
	f.box(cu - ts / 2 - 1, Y + 88, tv - 1, ts + 2, 3, ts + 2, Pal.CONC_L)
	f.air(cu - 4, Y + 70, tv, 8, 12, ts)
	f.box(cu - 3, Y + 70, tv + ts / 2 - 3, 6, 6, 6, Pal.GOLD) # bell
	var y := Y + 91
	var s := ts - 4
	while s > 2:
		f.box(cu - s / 2, y, tv + (ts - s) / 2, s, 6, s, Pal.SLATE)
		y += 6
		s -= 2
	f.box(cu, y, tv + ts / 2, 1, 10, 1, Pal.GOLD)
	f.box(cu - 3, y + 6, tv + ts / 2, 7, 1, 1, Pal.GOLD)
	# rose window + door
	f.cyl_v(cu - 8, Y + 30, v0 - 1, 16, 16, 2, Pal.PURPLE)
	f.cyl_v(cu - 5, Y + 33, v0 - 2, 10, 10, 1, Pal.RED)
	f.air(cu - 4, Y + 1, tv, 8, 14, 2)
	f.box(cu - 4, Y + 1, tv + 1, 8, 14, 1, Pal.WOOD_D)
	f.b.end_building()
	# graveyard
	var gu := 10
	var gw := mini(cu - nw / 2 - 40, 90)
	var gv0 := v0 + 20
	var gv1 := mini(D - 14, gv0 + 110)
	if gw > 20:
		var k := 0
		for gv in range(gv0, gv1, 14):
			for gx in range(gu + 4, gu + gw, 11):
				f.box(gx, Y, gv, 4, 5 + (k % 3), 1, Pal.GREY)
				if k % 4 == 0:
					f.box(gx - 1, Y + 3, gv, 6, 1, 1, Pal.GREY)
				k += 1
		f.fence(gu, gv0 - 6, gw, true, Pal.BLACK, 4)
		f.fence(gu, gv1, gw, true, Pal.BLACK, 4)
		f.fence(gu, gv0 - 6, gv1 - gv0 + 6, false, Pal.BLACK, 4)
		f.fence(gu + gw, gv0 - 6, gv1 - gv0 + 6, false, Pal.BLACK, 4)
		_cluster(f, gu, gv0, gw, gv1 - gv0, 4, rng, [1])
	# parish hall behind the church
	var hv := v0 + nd + 24
	if D - hv > 40:
		f.b.begin_building("hall", "St. Andrew's Parish Hall")
		f.shell(cu - 30, Y, hv, 60, 20, 30, Pal.CREAM, Pal.GLASS, Pal.WOOD, 20, 8, 4, 6, 10, 3)
		f.gable_u(cu - 32, Y + 20, hv - 2, 64, 17, 34, Pal.ROOF_R)
		f.b.end_building()
		f.pave(cu - 3, v0 + nd, 6, 24, Pal.SIDEWALK)
	_cluster(f, cu + nw / 2 + 30, 10, W - cu - nw / 2 - 40, D - 20, 10, rng, [0, 1, 2])
	_cluster(f, 10, 8, cu - nw / 2 - 20, 20, 4, rng, [0, 2])
	f.bench(cu + 12, v0 - 12, true)
	f.bench(cu - 20, v0 - 12, true)
	f.zone(cu - 30, 4, 60, v0 - 8)

static func power_plant(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC)
	var W := f.W
	var D := f.D
	f.noise(0, 16, 0, W, 1, D, Pal.CONC, Pal.CONC_D, 50)
	# cooling towers (hyperboloid from stacked discs)
	for t in 2:
		var R := 34
		var cu := 46 + t * 82
		var cv := D - 54
		if cu + R > W - 4:
			break
		f.b.begin_building("cooling_tower", "Cooling Tower %d" % (t + 1))
		var H := 150
		var n := 15
		for i in n:
			var yy := float(i) / (n - 1)
			var rr := int(R * (0.68 + 0.32 * pow((yy - 0.72) / 0.72, 2.0)))
			f.cyl(cu - rr, Y + i * H / n, cv - rr, rr * 2, H / n + 1, rr * 2, Pal.CONC_L if i % 5 != 4 else Pal.GREY_L)
		f.prim(Vox.SH_CYL_Y, Vox.F_AIR, cu - 20, Y + 10, cv - 20, 40, H, 40, 0)
		f.b.end_building()
		f.ell_noise(cu - 20, Y + H - 4, cv - 20, 40, 30, 40, Pal.WHITE, Pal.AIR, 80)
	# turbine hall + chimney
	var hw := mini(W - 40, 140)
	f.b.begin_building("plant", "City Power Station")
	f.shell(20, Y, 30, hw, 50, 60, Pal.GREY_L, Pal.GLASS_D, Pal.CONC_D, 25, 10, 6, 10, 10, 3)
	f.box(18, Y + 50, 28, hw + 4, 3, 64, Pal.METAL_D)
	f.box(22, Y + 30, 29, hw - 4, 6, 1, Pal.YELLOW)
	f.text_c(20 + hw / 2, Y + 39, 29, "POWER STATION", Pal.NAVY, 1)
	f.b.end_building()
	f.b.begin_building("chimney", "Power Station Chimney")
	f.cyl(20 + hw + 4, Y, 40, 16, 8, 16, Pal.CONC)
	f.prim(Vox.SH_CYL_Y, Vox.F_BANDS, 20 + hw + 6, Y + 8, 42, 12, 220, 12, Pal.WHITE, Pal.RED, Vox.bands_param(20, 10))
	f.b.end_building()
	# transformer yard with pylons
	for i in 6:
		for j in 2:
			f.box(24 + i * 14, Y, 100 + j * 16, 8, 10, 8, Pal.METAL_D)
			f.box(26 + i * 14, Y + 10, 102 + j * 16, 1, 4, 1, Pal.WHITE)
			f.box(29 + i * 14, Y + 10, 102 + j * 16, 1, 4, 1, Pal.WHITE)
	f.b.begin_building("pylon", "Pylon")
	_line(f, 120, Y, 128, Y + 70, 108, 2, 2, Pal.METAL)
	_line(f, 136, Y, 128, Y + 70, 108, 2, 2, Pal.METAL)
	f.box(116, Y + 54, 108, 24, 2, 2, Pal.METAL)
	f.box(120, Y + 66, 108, 16, 2, 2, Pal.METAL)
	f.b.end_building()
	f.fence(0, 0, W, true, Pal.METAL, 10)
	f.air(W / 2 - 12, Y, 0, 24, 10, 1)
	f.hazard(W / 2 - 12, 16, 2, 24, 1, 6, Pal.YELLOW, Pal.BLACK, 3)
	f.spawn("truck", W * 0.5, 16, 0, 1)

static func water_tower(f: CityFrame, rng: RandomNumberGenerator) -> void:
	_lawn(f)
	var cu := f.W / 2
	var cv := f.D / 2
	f.b.begin_building("tower", "Water Tower")
	for i in 6:
		var a := TAU * i / 6.0
		f.box(cu + int(cos(a) * 18) - 1, Y, cv + int(sin(a) * 18) - 1, 3, 90, 3, Pal.METAL)
	f.box(cu - 2, Y, cv - 2, 4, 90, 4, Pal.METAL_D)
	f.cyl(cu - 21, Y + 40, cv - 21, 42, 1, 42, Pal.METAL)
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, cu - 19, Y + 40, cv - 19, 38, 1, 38, 0)
	f.cyl(cu - 26, Y + 88, cv - 26, 52, 3, 52, Pal.METAL_D)
	f.cyl(cu - 24, Y + 90, cv - 24, 48, 30, 48, Pal.SKY)
	f.ell(cu - 24, Y + 80, cv - 24, 48, 20, 48, Pal.SKY)
	f.ell(cu - 24, Y + 110, cv - 24, 48, 22, 48, Pal.WHITE)
	f.text_c(cu, Y + 100, cv - 24, "CITY", Pal.NAVY, 2)
	f.box(cu - 1, Y + 120, cv - 1, 2, 6, 2, Pal.NEON_R)
	f.b.end_building()
	f.pave(cu - 30, 0, 6, f.D, Pal.SIDEWALK)
	f.fence(cu - 30, cv - 30, 60, true, Pal.METAL, 6)
	f.fence(cu - 30, cv + 30, 60, true, Pal.METAL, 6)
	_cluster(f, 8, 8, f.W - 16, 20, 4, rng, [0, 1])

static func gas_station(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var brands := [["PETRO", Pal.GREEN, Pal.YELLOW], ["FUEL+", Pal.RED, Pal.WHITE], ["GO GAS", Pal.BLUE, Pal.ORANGE], ["SUNOIL", Pal.ORANGE, Pal.WHITE]]
	var br: Array = brands[rng.randi() % brands.size()]
	var name: String = br[0]
	var c1: int = br[1]
	var c2: int = br[2]
	f.ground(Pal.ASPHALT)
	var W := f.W
	var D := f.D
	# landscaped verges on the sides and back
	f.pave(0, 0, 8, D, Pal.GRASS)
	f.pave(W - 8, 0, 8, D, Pal.GRASS)
	f.pave(0, D - 10, W, 10, Pal.GRASS)
	for i in 4:
		f.tree(4, 30 + i * (D - 50) / 3, 4)
		f.tree(W - 5, 30 + i * (D - 50) / 3, 4)
	trees_row_l(f, 14, D - 5, W - 28, 30, 0)
	# canopy + pumps
	var cw := mini(W - 40, 110)
	var cu0 := 20
	var cv0 := 24
	var cd := 50
	f.b.begin_building("gas", "%s Gas Station" % name.capitalize())
	for i in 4:
		f.box(cu0 + 6 + (i % 2) * (cw - 16), Y, cv0 + 8 + (i / 2) * (cd - 20), 4, 26, 4, Pal.WHITE)
	f.box(cu0, Y + 26, cv0, cw, 5, cd, c1)
	f.box(cu0, Y + 26, cv0 - 1, cw, 5, 1, c2)
	f.box(cu0, Y + 25, cv0 + 2, cw, 1, cd - 4, Pal.LAMP)
	f.text_c(cu0 + cw / 2, Y + 26, cv0 - 2, name, c2, 1)
	f.b.end_building()
	var np := clampi(cw / 26, 2, 4)
	for i in np:
		for j in 2:
			var pu := cu0 + 14 + i * 26
			var pv := cv0 + 12 + j * 22
			f.box(pu - 1, Y, pv - 2, 10, 1, 6, Pal.CONC_L)
			f.box(pu, Y + 1, pv - 1, 8, 10, 4, Pal.WHITE)
			f.box(pu, Y + 7, pv - 2, 8, 3, 1, c1)
			f.box(pu + 3, Y + 4, pv - 2, 2, 2, 1, Pal.BLACK)
			if (i + j) % 3 == 0:
				f.spawn("car", pu + 4.0, pv + (9.0 if j == 0 else -9.0), 1, 0)
	# shop
	var su := cu0 + cw + 10
	var sw := W - su - 8
	if sw < 40:
		su = 20
		sw = mini(W - 40, 80)
	var sv := cv0 + cd + 16
	if sv + 30 > D:
		sv = D - 34
	f.b.begin_building("shop", "%s Mart" % name.capitalize())
	f.shell(su, Y, sv, sw, 18, 30, Pal.WHITE, Pal.GLASS, Pal.CONC_D, 18, 8, 6, 2, 10, 5)
	f.box(su - 1, Y + 14, sv - 2, sw + 2, 5, 2, c1)
	f.text_c(su + sw / 2, Y + 14, sv - 3, "24/7 MART", c2)
	f.air(su + sw / 2 - 3, Y + 1, sv, 6, 9, 2)
	f.b.end_building()
	# price pylon
	f.b.begin_building("sign", name + " Price Sign")
	f.box(6, Y, 6, 3, 30, 3, Pal.METAL_D)
	f.box(1, Y + 30, 6, 14, 24, 2, c1)
	f.text_c(8, Y + 46, 5, name.left(4), c2)
	f.box(2, Y + 32, 5, 12, 12, 1, Pal.BLACK)
	f.text(3, Y + 39, 4, "199", Pal.NEON_Y)
	f.text(3, Y + 33, 4, "209", Pal.NEON_G)
	f.b.end_building()
	# car wash
	if D - (sv + 34) > 26 or W > 160:
		var wu := 20
		var wv := mini(sv, D - 40)
		if wu + 30 < su or wv + 30 < sv:
			f.b.begin_building("carwash", "%s Car Wash" % name.capitalize())
			f.box(wu, Y, wv, 30, 18, 26, Pal.SKY)
			f.air(wu + 2, Y, wv, 26, 15, 26)
			f.box(wu + 8, Y + 12, wv + 6, 14, 2, 14, Pal.BLUE)
			f.text_c(wu + 15, Y + 12, wv - 1, "WASH", Pal.NAVY)
			f.b.end_building()
	# air pump
	f.box(W - 10, Y, 6, 3, 8, 3, Pal.RED)

static func supermarket(f: CityFrame, rng: RandomNumberGenerator) -> void:
	var names := [["FRESH MART", Pal.GREEN, Pal.WHITE], ["VALUE FOODS", Pal.RED, Pal.YELLOW], ["SUPERSAVER", Pal.BLUE, Pal.WHITE], ["GREEN GROCER", Pal.FOREST, Pal.LIME]]
	var nm: Array = names[rng.randi() % names.size()]
	var title: String = nm[0]
	var c1: int = nm[1]
	var c2: int = nm[2]
	f.ground(Pal.ASPHALT)
	var W := f.W
	var D := f.D
	var lot := int(D * 0.45)
	CityProps.car_park(f, 4, 4, W - 8, lot - 8, rng, 0.2, 10)
	var bw := W - 16
	var bd := D - lot - 20
	f.b.begin_building("shop", title.capitalize())
	f.shell(8, Y, lot, bw, 28, bd, Pal.CREAM, Pal.GLASS, Pal.CONC_D, 28, 10, 8, 2, 12, 5)
	f.box(8, Y + 1, lot, bw / 3, 13, 2, Pal.GLASS)
	f.air(8 + bw / 6 - 6, Y + 1, lot, 12, 11, 2)
	f.box(6, Y + 22, lot - 1, bw + 4, 8, 1, c1)
	var sc := 2 if CityBuilder.text_width(title, 2) < bw - 20 else 1
	f.box(8 + bw / 2 - CityBuilder.text_width(title, sc) / 2 - 4, Y + 28, lot - 1, CityBuilder.text_width(title, sc) + 8, 5 * sc + 6, 2, c1)
	f.text_c(8 + bw / 2, Y + 31, lot - 2, title, c2, sc)
	f.box(8, Y + 14, lot - 8, bw / 3, 2, 8, c1)
	CityProps.rooftop(f, 8, Y + 28, lot, bw, bd, rng, 0)
	f.b.end_building()
	# trolley shelter
	f.box(W - 40, Y, lot - 14, 24, 1, 8, Pal.CONC_L)
	f.box(W - 40, Y + 10, lot - 14, 24, 1, 8, c1)
	f.box(W - 40, Y, lot - 14, 1, 10, 1, Pal.METAL)
	f.box(W - 17, Y, lot - 14, 1, 10, 1, Pal.METAL)
	for i in 5:
		f.box(W - 38 + i * 4, Y + 2, lot - 12, 3, 4, 5, Pal.METAL)
	f.zone(8, lot - 16, bw / 2, 14)
	f.spawn("truck", W * 0.8, D - 10.0, 1, 0)

static func car_dealer(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.ASPHALT)
	var W := f.W
	var D := f.D
	var name := "%s Motors" % CityProps.surname(rng)
	# glass showroom
	var sw := mini(W - 30, 140)
	var sv := D - 70
	f.b.begin_building("shop", name)
	f.shell(15, Y, sv, sw, 30, 54, Pal.GLASS_T, Pal.GLASS_T, Pal.WHITE, 30, 12, 10, 1, 26, 5)
	f.box(14, Y + 30, sv - 1, sw + 2, 3, 56, Pal.WHITE)
	f.box(14, Y + 30, sv - 2, sw + 2, 8, 1, Pal.RED)
	f.text_c(15 + sw / 2, Y + 31, sv - 3, name.to_upper(), Pal.WHITE)
	f.air(15 + sw / 2 - 8, Y + 1, sv, 16, 14, 2)
	f.b.end_building()
	f.spawn("car", 15 + sw * 0.3, sv + 27.0, 1, 0)
	f.spawn("car", 15 + sw * 0.7, sv + 27.0, -1, 0)
	# display ramp
	f.wedge("+v", W / 2 - 10, Y, 8, 20, 6, 20, Pal.CONC_L)
	f.box(W / 2 - 10, Y, 28, 20, 6, 14, Pal.CONC_L)
	f.spawn("car", W * 0.5, 36.0, 0, -1, {"y": Y + 6})
	# outdoor lot: rows of cars for sale with bunting
	var rows := 3
	for rr in rows:
		var rv := 50 + rr * 26
		if rv + 20 > sv - 4:
			break
		var k := 8
		while k + 12 < W - 8:
			f.box(k, 16, rv, 1, 1, 18, Pal.LINE_W)
			f.spawn("car", k + 6.5, rv + 9.0, 0, -1)
			k += 13
	for i in 4:
		f.box(4 + i * (W - 8) / 3, Y, 2, 1, 20, 1, Pal.METAL)
	f.stripes(4, Y + 19, 2, W - 8, 1, 1, Pal.RED, Pal.YELLOW, 3)
	f.stripes(4, Y + 17, 3, W - 8, 2, 1, Pal.BLUE, Pal.AIR, 3)
	f.b.begin_building("sign", name + " Sign")
	f.box(W - 12, Y, 6, 3, 36, 3, Pal.METAL_D)
	f.box(W - 26, Y + 36, 6, 30, 12, 2, Pal.RED)
	f.text_c(W - 11, Y + 39, 5, "CARS", Pal.WHITE, 1)
	f.b.end_building()

static func parking_garage(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.CONC)
	var W := f.W
	var D := f.D
	var m := 6
	var gw := W - 2 * m
	var gd := D - 2 * m
	var levels := rng.randi_range(5, 7)
	var lh := 12
	f.b.begin_building("parking", "City Parking Garage")
	for i in levels + 1:
		var y := Y + i * lh
		f.box(m, y - 1, m, gw, 1, gd, Pal.CONC)
		if i > 0:
			# parapet barriers
			f.box(m, y, m, gw, 3, 1, Pal.CONC_L)
			f.box(m, y, m + gd - 1, gw, 3, 1, Pal.CONC_L)
			f.box(m, y, m, 1, 3, gd, Pal.CONC_L)
			f.box(m + gw - 1, y, m, 1, 3, gd, Pal.CONC_L)
			f.box(m, y + 1, m - 1, gw, 1, 1, Pal.YELLOW)
		if i < levels:
			# columns
			var cu := m
			while cu <= m + gw - 3:
				var cv := m
				while cv <= m + gd - 3:
					f.box(cu, y, cv, 3, lh - 1, 3, Pal.CONC_L)
					cv += 40
				cu += 30
			# ramp to the next level
			f.air(m + gw - 30, y + lh - 1, m + 20, 24, 1, 50)
			f.wedge("+v", m + gw - 30, y, m + 20, 24, lh - 1, 50, Pal.CONC_D)
			# bay lines + parked cars
			var k := m + 6
			var n := 0
			while k < m + gw - 40:
				f.box(k, y - 1, m + 4, 1, 1, 18, Pal.LINE_W)
				if rng.randf() < 0.18 and n < 2:
					f.b.spawn("car", f.wpos(k + 6.5, y, m + 13.0), f.yaw(0, -1))
					n += 1
				k += 12
	f.box(m + gw / 2 - 12, Y + 12, m - 2, 24, 24, 1, Pal.BLUE)
	f.text_c(m + gw / 2, Y + 16, m - 3, "P", Pal.WHITE, 3)
	f.air(m + 10, Y, m, 30, 10, 2)
	f.b.end_building()
	f.hazard(m + 10, Y + 9, m - 1, 30, 1, 1, Pal.YELLOW, Pal.BLACK, 2)

static func mall(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.ASPHALT)
	var W := f.W
	var D := f.D
	var lot := int(D * 0.3)
	CityProps.car_park(f, 4, 4, W - 8, lot - 8, rng, 0.12, 8)
	var bw := W - 20
	var bd := D - lot - 14
	var u0 := 10
	var v0 := lot
	var cu := u0 + bw / 2
	f.b.begin_building("mall", "Galleria Mall")
	f.shell(u0, Y, v0, bw, 46, bd, Pal.BEIGE, Pal.GLASS, Pal.CONC_D, 15, 10, 8, 2, 9, 5)
	# anchor stores on both ends with their own signage
	var anchors := [["MEGASTORE", Pal.RED], ["FASHION", Pal.PURPLE]]
	for s in 2:
		var au := u0 + 6 if s == 0 else u0 + bw - 76
		f.box(au, Y + 1, v0 - 1, 70, 44, 2, anchors[s][1])
		f.box(au + 6, Y + 1, v0 - 2, 58, 14, 2, Pal.GLASS)
		f.air(au + 29, Y + 1, v0 - 2, 12, 11, 4)
		f.text_c(au + 35, Y + 26, v0 - 3, anchors[s][0], Pal.WHITE, 1)
	# glass atrium in the middle
	var aw := mini(bw - 180, 120)
	f.box(cu - aw / 2, Y, v0 - 16, aw, 60, bd / 2 + 16, Pal.GLASS_T)
	f.air(cu - aw / 2 + 1, Y + 1, v0 - 15, aw - 2, 58, bd / 2 + 14)
	f.box(cu - aw / 2 + 1, Y, v0 - 15, aw - 2, 1, bd / 2 + 14, Pal.WHITE)
	var k := cu - aw / 2
	while k < cu + aw / 2:
		f.box(k, Y, v0 - 16, 1, 60, 1, Pal.METAL)
		k += 10
	f.prim(Vox.SH_CYL_X if f.ux != 0 else Vox.SH_CYL_Z, Vox.F_SOLID, cu - aw / 2, Y + 44, v0 - 16, aw, 32, bd / 2 + 16, Pal.GLASS_T)
	f.prim(Vox.SH_CYL_X if f.ux != 0 else Vox.SH_CYL_Z, Vox.F_AIR, cu - aw / 2 + 1, Y + 45, v0 - 15, aw - 2, 30, bd / 2 + 14, 0)
	f.air(cu - 10, Y + 1, v0 - 16, 20, 14, 1)
	_sign_big(f, cu, Y + 62, v0 - 17, "GALLERIA MALL", Pal.WHITE, Pal.NAVY, 2)
	# indoor fountain & trees in the atrium
	f.cyl(cu - 8, Y + 1, v0 + 6, 16, 2, 16, Pal.WATER_T)
	f.box(cu - aw / 2 + 6, Y + 1, v0 + 2, 4, 4, 4, Pal.CONC)
	CityProps.rooftop(f, u0, Y + 46, v0 + bd / 2 + 4, bw, bd / 2 - 6, rng, 0)
	f.b.end_building()
	f.pave(cu - aw / 2, lot - 20, aw, 4, Pal.CONC_L)
	f.zone(cu - aw / 2, lot - 30, aw, 14)
	f.zone(cu - aw / 2 + 2, v0 - 14, aw - 4, bd / 2 + 10)

static func cinema(f: CityFrame, rng: RandomNumberGenerator) -> void:
	f.ground(Pal.SIDEWALK)
	var W := f.W
	var D := f.D
	var bw := mini(W - 30, 160)
	var u0 := (W - bw) / 2
	var v0 := 30
	var bd := clampi(D - 70, 60, 120)
	var cu := u0 + bw / 2
	f.pave(0, 0, W, v0, Pal.CHARCOAL)
	f.checker(cu - 30, 16, 4, 60, 1, v0 - 4, Pal.RED, Pal.MAROON, 4)
	f.b.begin_building("cinema", "Starlight Cinema")
	f.shell(u0, Y, v0, bw, 54, bd, Pal.MAROON, Pal.GOLD, Pal.BLACK, 54, 20, 2, 20, 2, 0)
	f.bands(u0, Y + 20, v0 - 1, bw, 34, 1, Pal.MAROON, Pal.GOLD, 6, 1)
	# marquee with chaser bulbs
	f.box(u0 + 6, Y + 14, v0 - 14, bw - 12, 10, 14, Pal.BLACK)
	f.stripes(u0 + 6, Y + 13, v0 - 14, bw - 12, 1, 1, Pal.LAMP, Pal.GOLD, 2)
	f.stripes(u0 + 6, Y + 24, v0 - 14, bw - 12, 1, 1, Pal.LAMP, Pal.GOLD, 2)
	f.text_c(cu, Y + 16, v0 - 15, "NOW SHOWING", Pal.NEON_Y, 1)
	# neon CINEMA blade above
	f.box(cu - 36, Y + 30, v0 - 2, 72, 18, 2, Pal.BLACK)
	f.text_c(cu, Y + 33, v0 - 3, "CINEMA", Pal.NEON_R, 2)
	f.box(cu - 36, Y + 47, v0 - 3, 72, 1, 1, Pal.NEON_P)
	f.box(cu - 36, Y + 30, v0 - 3, 72, 1, 1, Pal.NEON_P)
	# vertical blade
	f.box(cu - 3, Y + 54, v0 - 4, 6, 30, 6, Pal.BLACK)
	f.bands(cu - 3, Y + 56, v0 - 5, 6, 26, 1, Pal.NEON_B, Pal.BLACK, 2, 3)
	# doors + posters + ticket booth
	f.box(u0 + 20, Y + 1, v0, bw - 40, 12, 2, Pal.GLASS_D)
	f.air(cu - 10, Y + 1, v0, 20, 10, 2)
	for i in 4:
		var pu := u0 + 6 + i * (bw - 18) / 3
		f.box(pu, Y + 2, v0 - 1, 6, 10, 1, [Pal.BLUE, Pal.ORANGE, Pal.GREEN, Pal.PURPLE][i])
	f.b.end_building()
	f.b.begin_building("kiosk", "Ticket Booth")
	f.box(cu - 5, Y, v0 - 26, 10, 12, 8, Pal.GOLD)
	f.box(cu - 4, Y + 5, v0 - 27, 8, 4, 1, Pal.GLASS)
	f.ell(cu - 6, Y + 12, v0 - 27, 12, 6, 10, Pal.MAROON)
	f.b.end_building()
	f.zone(4, 2, W - 8, v0 - 4)
	if D - v0 - bd > 30:
		CityProps.car_park(f, 4, v0 + bd + 4, W - 8, D - v0 - bd - 8, rng, 0.1, 4)

# ================================================================ airport

static func _runway(f: CityFrame, u0: int, v0: int, l: int, w: int, num_a: String, num_b: String, lights := 40) -> void:
	## Runway along u with edge lines, centre dashes, piano keys, numbers and lights.
	## num_a is painted at the u0 end, num_b at the far end.
	f.pave(u0 - 16, v0 - 8, l + 32, w + 16, Pal.CONC_D)
	f.pave(u0, v0, l, w, Pal.RUNWAY)
	f.box(u0, 16, v0 + 3, l, 1, 2, Pal.LINE_W)
	f.box(u0, 16, v0 + w - 5, l, 1, 2, Pal.LINE_W)
	f.stripes(u0 + w, 16, v0 + w / 2 - 1, l - 2 * w, 1, 2, Pal.LINE_W, Pal.RUNWAY, 24)
	var key := maxi(w / 12, 3)
	for e in 2:
		var eu := u0 + 6 if e == 0 else u0 + l - 6 - w * 2 / 5
		var k := v0 + 10
		while k < v0 + w - 10:
			f.box(eu, 16, k, w * 2 / 5, 1, key, Pal.LINE_W)
			k += key * 2
		var tz := u0 + w + 20 if e == 0 else u0 + l - w - 80
		f.box(tz, 16, v0 + w / 4, 60, 1, maxi(w / 12, 3), Pal.LINE_W)
		f.box(tz, 16, v0 + w * 3 / 4 - maxi(w / 12, 3), 60, 1, maxi(w / 12, 3), Pal.LINE_W)
		var label := num_a if e == 0 else num_b
		var sc := maxi(w / 25, 2)
		var tw := CityBuilder.text_width(label, sc)
		var nu := eu + w * 2 / 5 + 12 + tw / 2 if e == 0 else eu - 12 - tw / 2
		var q := f.world_rect(nu, v0 + w / 2, 1, 1)
		flat_text(f.b, q.position.x - tw / 2, 16, q.position.y - 5 * sc / 2, label, Pal.LINE_W, sc)
		var au := u0 - 70 if e == 0 else u0 + l + 10
		for i in 6:
			f.box(au + i * 10, Y, v0 + w / 2 - 6, 2, 2, 12, Pal.LAMP)
	var k2 := u0
	while k2 < u0 + l:
		f.box(k2, Y, v0 - 3, 1, 1, 1, Pal.LAMP)
		f.box(k2, Y, v0 + w + 2, 1, 1, 1, Pal.LAMP)
		k2 += lights

static func _jet_stand(f: CityFrame, u: int, v: int) -> void:
	## Lead-in line and stop bar for a parked jet nose at (u, v), facing +v.
	f.box(u, 16, v - 60, 1, 1, 140, Pal.LINE_Y)
	f.box(u - 6, 16, v + 70, 13, 1, 1, Pal.LINE_W)

static func _ground_kit(f: CityFrame, u: int, v: int, rng: RandomNumberGenerator) -> void:
	## Baggage carts, stairs truck and a tug near a stand.
	for i in 3:
		f.box(u + i * 8, Y, v, 6, 4, 5, Pal.METAL)
		f.box(u + i * 8, Y + 4, v, 6, 1, 5, Pal.BLUE)
	f.box(u - 12, Y, v, 8, 5, 6, Pal.YELLOW)
	f.box(u + 30, Y, v - 2, 8, 6, 14, Pal.WHITE)
	f.wedge("+v", u + 31, Y + 6, v - 2, 6, 10, 14, Pal.METAL_D)

static func airport(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	## Landside faces the road at the north edge (-z): local u runs towards -x (east end at u = 0),
	## v runs south into the airfield.
	var f := CityFrame.new(b, r, "-z")
	var W := f.W
	var D := f.D
	f.ground(Pal.GRASS)
	f.noise(0, 16, 0, W, 1, D, Pal.GRASS, Pal.GRASS2, 50)
	# ---- landside: access road, car parks, terminal
	f.pave(0, 0, W, 40, Pal.ASPHALT)
	f.stripes(0, 16, 19, W, 1, 1, Pal.LINE_W, Pal.ASPHALT, 6)
	var tw := mini(620, W - 520)
	var tu0 := W / 2 - tw / 2 - 60
	var tv0 := 104
	var td := 96
	CityProps.car_park(f, tu0, 44, tw, 54, rng, 0.06, 5)
	CityProps.car_park(f, tu0 + tw + 90, 44, mini(300, W - tu0 - tw - 100), 160, rng, 0.05, 6)
	trees_row_l(f, 20, 60, tu0 - 40, 26, 2)
	f.zone(tu0 + 20, tv0 - 22, tw - 40, 20)
	f.b.begin_building("terminal", "City Airport Terminal")
	f.cyl_u(tu0 - 4, Y + 22, tv0 - 6, tw + 8, 44, td + 12, Pal.METAL)
	f.shell(tu0, Y, tv0, tw, 44, td, Pal.WHITE, Pal.GLASS_T, Pal.CONC_D, 22, 6, 6, 2, 18, 6)
	f.box(tu0 + 10, Y + 1, tv0, tw - 20, 40, 2, Pal.GLASS_T)
	f.box(tu0 + 10, Y + 22, tv0, tw - 20, 1, 2, Pal.WHITE)
	var k3 := tu0 + 10
	while k3 < tu0 + tw - 10:
		f.box(k3, Y, tv0 - 1, 2, 44, 1, Pal.METAL)
		f.air(k3 + 8, Y + 1, tv0, 8, 10, 2)
		k3 += 40
	f.box(tu0 + 20, Y + 18, tv0 - 22, tw - 40, 2, 22, Pal.METAL_D)
	var j := tu0 + 20
	while j < tu0 + tw - 20:
		f.box(j, Y, tv0 - 22, 2, 18, 2, Pal.METAL)
		j += 30
	_sign_big(f, tu0 + tw / 2, Y + 46, tv0 - 3, "AIRPORT", Pal.NAVY, Pal.WHITE, 5)
	# departure board strip inside the glass
	f.box(tu0 + tw / 2 - 30, Y + 12, tv0 + 3, 60, 6, 1, Pal.BLACK)
	f.stripes(tu0 + tw / 2 - 28, Y + 13, tv0 + 2, 56, 4, 1, Pal.NEON_Y, Pal.BLACK, 3)
	var gates := 4
	var gstep := (tw - 120) / (gates - 1)
	for g in gates:
		var gu := tu0 + 60 + g * gstep
		f.box(gu - 4, Y + 8, tv0 + td, 8, 10, 40, Pal.METAL)
		f.box(gu - 3, Y + 9, tv0 + td, 6, 8, 40, Pal.GLASS_D)
		f.box(gu - 2, Y, tv0 + td + 34, 4, 8, 4, Pal.METAL_D)
		f.text_back_c(gu, Y + 26, tv0 + td, "G%d" % (g + 1), Pal.YELLOW)
	f.b.end_building()
	f.spawn("bus", tu0 + 50.0, 28.0, -1, 0)
	f.spawn("bus", tu0 + tw - 50.0, 28.0, -1, 0)
	# ---- control tower
	var cu2 := tu0 + tw + 40
	var cv2 := 200
	f.b.begin_building("tower", "Air Traffic Control Tower")
	f.cyl(cu2 - 14, Y, cv2 - 14, 28, 12, 28, Pal.CONC_L)
	f.cyl(cu2 - 8, Y + 12, cv2 - 8, 16, 140, 16, Pal.WHITE)
	f.box(cu2 - 1, Y + 12, cv2 - 9, 2, 140, 1, Pal.GLASS_D)
	f.cyl(cu2 - 16, Y + 150, cv2 - 16, 32, 4, 32, Pal.WHITE)
	f.cyl(cu2 - 15, Y + 154, cv2 - 15, 30, 14, 30, Pal.GLASS_T)
	f.prim(Vox.SH_CYL_Y, Vox.F_AIR, cu2 - 13, Y + 154, cv2 - 13, 26, 13, 26, 0)
	f.cyl(cu2 - 17, Y + 168, cv2 - 17, 34, 4, 34, Pal.CHARCOAL)
	CityProps.antenna(f, cu2, Y + 172, cv2, 30)
	CityProps.dish(f, cu2 + 6, Y + 172, cv2 - 8)
	f.b.end_building()
	# ---- apron with jet stands, cargo terminal and maintenance hangars
	var av := 216
	var tv := 470
	f.pave(70, av, W - 140, tv - av, Pal.CONC)
	f.noise(70, 16, av, W - 140, 1, tv - av, Pal.CONC, Pal.CONC_L, 25)
	for g in gates:
		var gu := tu0 + 60 + g * gstep
		_jet_stand(f, gu, tv0 + td + 60)
		if g % 2 == 1:
			_ground_kit(f, gu + 50, tv0 + td + 30, rng)
	f.spawn("jet", tu0 + 60.0, tv0 + td + 110.0, 0, 1)
	f.spawn("jet", tu0 + 60.0 + 2 * gstep, tv0 + td + 110.0, 0, 1)
	f.zone(tu0 + 10, tv0 + td + 4, tw - 20, 10)
	# cargo terminal at the east end (low u)
	f.b.begin_building("warehouse", "Air Cargo Terminal")
	f.stripes(90, Y, av + 10, 150, 34, 70, Pal.METAL, Pal.GREY_L, 3)
	f.air(92, Y + 1, av + 12, 146, 32, 66)
	for i in 4:
		f.bands(100 + i * 34, Y + 1, av + 79, 24, 20, 1, Pal.GREY_L, Pal.METAL_D, 1, 1)
	f.box(90, Y + 34, av + 10, 150, 2, 70, Pal.METAL_D)
	f.text_back_c(165, Y + 24, av + 80, "CARGO", Pal.NAVY, 2)
	f.b.end_building()
	CityProps.container_stack(f, 96, av + 100, 5, 2, 2, true, rng)
	f.spawn("truck", 170.0, av + 140.0, 1, 0)
	# maintenance hangars at the west end (high u), doors facing the apron
	for h in 3:
		var hu := W - 190 - h * 110
		var hv := av + 10
		f.b.begin_building("hangar", "Hangar %d" % (h + 1))
		f.cyl_v(hu, Y - 30, hv, 96, 100, 90, Pal.METAL)
		f.prim(Vox.SH_CYL_Z if f.ux != 0 else Vox.SH_CYL_X, Vox.F_AIR, hu + 2, Y - 28, hv + 2, 92, 96, 86, 0)
		f.air(hu, 6, hv, 96, Y - 6, 90)
		f.box(hu, 14, hv, 96, 3, 90, Pal.CONC)
		f.box(hu + 4, Y, hv + 88, 88, 2, 2, Pal.METAL_D)
		f.box(hu + 4, Y + 46, hv + 88, 88, 6, 2, Pal.NAVY)
		f.text_back_c(hu + 48, Y + 47, hv + 90, "HANGAR %d" % (h + 1), Pal.WHITE)
		f.b.end_building()
	# ---- taxiway parallel to the runway + connectors
	var rv := 600
	var rw := 100
	var ru0 := 90
	var rl := W - 180
	f.pave(ru0, tv, rl, 36, Pal.ASPHALT)
	f.box(ru0, 16, tv + 17, rl, 1, 1, Pal.LINE_Y)
	for i in 4:
		var cu := ru0 + 10 + i * (rl - 50) / 3
		f.pave(cu, tv, 36, rv - tv, Pal.ASPHALT)
		f.box(cu + 17, 16, tv, 1, 1, rv - tv, Pal.LINE_Y)
		f.box(cu, 16, rv - 24, 36, 1, 2, Pal.LINE_Y) # holding point
	_runway(f, ru0, rv, rl, rw, "27", "09")
	# ---- general aviation: south taxiway, apron with small planes + helipad, GA runway
	var gv := 820
	var r2v := 1060
	var r2u := 300
	var r2l := mini(800, W - 500)
	f.pave(r2u + 40, rv + rw, 30, gv - rv - rw, Pal.ASPHALT)
	f.box(r2u + 55, 16, rv + rw, 1, 1, gv - rv - rw, Pal.LINE_Y)
	f.pave(r2u, gv, 520, 130, Pal.CONC)
	f.pave(r2u + 480, gv + 130, 30, r2v - gv - 130, Pal.ASPHALT)
	f.box(r2u + 495, 16, gv + 130, 1, 1, r2v - gv - 130, Pal.LINE_Y)
	for p in 4:
		var pu := r2u + 80 + p * 70
		f.box(pu, 16, gv + 30, 1, 1, 70, Pal.LINE_Y)
		f.box(pu - 20, 16, gv + 100, 41, 1, 1, Pal.LINE_W)
		f.spawn("plane", pu + 0.5, gv + 70.0, 0, 1)
	CityProps.helipad(f, r2u + 400, Y + 1, gv + 40, 44)
	b.spawn("heli", f.wpos(r2u + 422.0, Y + 1, gv + 62.0), f.yaw(0, 1))
	f.box(r2u + 398, Y, gv + 38, 2, 2, 2, Pal.NEON_G)
	f.box(r2u + 444, Y, gv + 84, 2, 2, 2, Pal.NEON_G)
	_runway(f, r2u, r2v, r2l, 50, "27L", "09R", 32)
	# flying club hangars + clubhouse behind the GA apron (north side)
	for h in 3:
		var hu := r2u + 30 + h * 64
		f.b.begin_building("hangar", "Flying Club Hangar %d" % (h + 1))
		f.box(hu, Y, gv - 50, 54, 26, 46, Pal.METAL_D)
		f.gable_u(hu - 1, Y + 26, gv - 51, 56, 12, 48, Pal.RED)
		f.air(hu + 4, Y, gv - 6, 46, 22, 2)
		f.b.end_building()
	f.b.begin_building("office", "Flying Club")
	f.shell(r2u + 230, Y, gv - 40, 70, 26, 34, Pal.CREAM, Pal.GLASS, Pal.WOOD, 13, 7, 4, 3, 6, 5)
	f.box(r2u + 230, Y + 26, gv - 7, 70, 7, 1, Pal.NAVY)
	f.text_back_c(r2u + 265, Y + 27, gv - 6, "FLYING CLUB", Pal.WHITE)
	for i in 3:
		CityProps.umbrella(f, r2u + 240 + i * 20, gv - 12, Pal.NAVY)
	f.b.end_building()
	f.zone(r2u + 230, gv - 14, 70, 12)
	# windsocks
	for ws in [[ru0 + 60, rv + rw + 30], [r2u + r2l - 40, r2v - 30]]:
		var wu: int = ws[0]
		var wv: int = ws[1]
		f.box(wu, Y, wv, 1, 26, 1, Pal.METAL)
		for i in 5:
			f.box(wu + 1 + i * 3, Y + 22 - i / 2, wv - 2 + i / 3, 3, 5 - i / 2, 5 - (i / 2) * 2, Pal.ORANGE if i % 2 == 0 else Pal.WHITE)
	# ---- south field: fuel farm, fire station, radar, solar farm
	var sv := 1200
	for i in 6:
		var fu := 120 + (i % 3) * 46
		var fv := sv + (i / 3) * 46
		f.b.begin_building("tank", "Jet Fuel Tank %d" % (i + 1))
		f.cyl(fu, Y, fv, 38, 26, 38, Pal.WHITE)
		f.ell(fu, Y + 22, fv, 38, 8, 38, Pal.GREY_L)
		f.box(fu + 18, Y, fv - 1, 2, 26, 1, Pal.RED)
		f.b.end_building()
	f.pave(112, sv - 8, 150, 100, Pal.CONC_D)
	f.spawn("truck", 190.0, sv - 20.0, 1, 0)
	f.b.begin_building("fire", "Airport Fire Station")
	f.shell(360, Y, sv - 20, 100, 28, 44, Pal.RED, Pal.GLASS, Pal.CONC_D, 28, 24, 18, 2, 22, 0)
	f.box(360, Y + 28, sv - 21, 100, 7, 1, Pal.WHITE)
	f.text_c(410, Y + 29, sv - 22, "AIRPORT FIRE", Pal.RED)
	f.b.end_building()
	f.pave(360, sv - 70, 100, 50, Pal.ASPHALT)
	f.spawn("truck", 400.0, sv - 45.0, 0, -1)
	var ra := W - 200
	var rd := sv
	f.b.begin_building("tower", "Airport Radar")
	for i in 4:
		f.box(ra + (i % 2) * 14, Y, rd + (i / 2) * 14, 2, 50, 2, Pal.METAL)
	f.box(ra, Y + 50, rd, 16, 3, 16, Pal.METAL_D)
	f.box(ra + 6, Y + 53, rd + 6, 4, 4, 4, Pal.METAL)
	f.box(ra - 6, Y + 57, rd + 7, 28, 8, 2, Pal.WHITE)
	f.b.end_building()
	# solar farm rows
	var su := 560
	var k := sv - 40
	while k < D - 60:
		f.box(su, Y, k, mini(500, W - su - 260), 2, 1, Pal.METAL_D)
		f.wedge("+v", su, Y + 2, k - 4, mini(500, W - su - 260), 5, 10, Pal.NAVY)
		k += 18
	# perimeter fence and landside trees
	f.fence(0, 42, tu0 - 4, true, Pal.METAL, 8)
	f.fence(1, 42, D - 44, false, Pal.METAL, 8)
	f.fence(W - 2, 42, D - 44, false, Pal.METAL, 8)
	f.fence(0, D - 2, W, true, Pal.METAL, 8)

# ================================================================ harbour

static func harbor(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	## Land strip from r.position.x to b.water_x; sea beyond. Drawn in world coordinates
	## (x towards the sea, z along the coast).
	var x0 := r.position.x
	var wx := b.water_x
	var land := wx - x0
	var Z := Vox.WZ
	# promenade along the road, then sand
	b.box(x0, 14, 0, land, 3, Z, Pal.SAND)
	b.box(x0, 14, 0, 24, 3, Z, Pal.SIDEWALK)
	b.box(x0 + 24, 14, 0, 2, 4, Z, Pal.CONC_L)
	# sloping beach into the sea (seabed rises from y 6 to the sand)
	b.wedge("-x", wx - 50, 6, 0, 130, 11, Z, Pal.SAND)
	b.noise(wx - 50, 16, 0, 40, 1, Z, Pal.SAND, Pal.SAND_D, 50)
	var sec := [
		["port", 0, 1150],
		["lighthouse", 1150, 1350],
		["beach", 1350, 2600],
		["marina", 2600, 3250],
		["ferry", 3250, Z],
	]
	for s in sec:
		var z0: int = s[1]
		var z1: int = s[2]
		match s[0]:
			"port": _port(b, x0, wx, z0, z1, rng)
			"lighthouse": _lighthouse(b, x0, wx, z0, z1, rng)
			"beach": _beach(b, x0, wx, z0, z1, rng)
			"marina": _marina(b, x0, wx, z0, z1, rng)
			_: _ferry(b, x0, wx, z0, z1, rng)
	# palms along the promenade
	var z := 30
	while z < Z - 30:
		if z < 1100 or z > 1400:
			b.tree(x0 + 12, Vox.WALK, z, 3)
		z += rng.randi_range(40, 70)

static func _posts(b: CityBuilder, x: int, z: int, w: int, d: int, step: int, top: int) -> void:
	## Wooden piles under a deck from the seabed up to `top`.
	var px := x
	while px < x + w:
		var pz := z
		while pz < z + d:
			b.box(px, 3, pz, 2, top - 3, 2, Pal.WOOD_D)
			pz += step
		px += step

static func _port(b: CityBuilder, x0: int, wx: int, z0: int, z1: int, rng: RandomNumberGenerator) -> void:
	# concrete quay reaching into deep water
	var qx := wx + 140
	b.box(x0 + 26, 14, z0, qx - x0 - 26, 3, z1 - z0 - 20, Pal.CONC)
	b.box(wx - 50, 1, z0, qx - wx + 50, 16, z1 - z0 - 20, Pal.CONC_D)
	b.box(wx - 50, 16, z0, qx - wx + 50, 1, z1 - z0 - 20, Pal.CONC)
	b.box(qx - 3, 16, z0, 3, 1, z1 - z0 - 20, Pal.YELLOW)
	var k := z0 + 20
	while k < z1 - 40:
		b.box(qx - 6, Vox.WALK, k, 3, 3, 3, Pal.BLACK) # bollards
		b.box(qx, 8, k - 4, 2, 8, 10, Pal.BLACK) # fenders
		k += 50
	# container stacks
	var f := CityFrame.new(b, Rect2i(x0 + 40, z0 + 40, qx - x0 - 120, z1 - z0 - 120), "-x")
	CityProps.container_stack(f, 0, 0, (f.W) / 26, mini(f.D / 11, 10), 4, true, rng)
	# ship-to-shore cranes along the quay edge
	for i in 3:
		var cz := z0 + 150 + i * 300
		if cz + 40 > z1:
			break
		b.begin_building("crane", "Harbour Crane %d" % (i + 1))
		var cx := qx - 70
		for lz in [cz, cz + 36]:
			b.box(cx, Vox.WALK, lz, 4, 110, 4, Pal.RED)
			b.box(cx + 50, Vox.WALK, lz, 4, 110, 4, Pal.RED)
			b.box(cx, Vox.WALK + 60, lz, 54, 4, 4, Pal.RED)
		b.box(cx - 40, Vox.WALK + 110, cz, 210, 6, 40, Pal.RED)
		b.air(cx - 38, Vox.WALK + 111, cz + 4, 206, 4, 32)
		b.box(cx + 10, Vox.WALK + 116, cz + 10, 30, 14, 20, Pal.WHITE)
		b.box(cx + 120, Vox.WALK + 96, cz + 14, 12, 14, 12, Pal.METAL_D)
		b.box(cx + 125, Vox.WALK + 50, cz + 19, 1, 46, 1, Pal.BLACK)
		b.box(cx + 126, Vox.WALK + 130, cz + 20, 1, 1, 1, Pal.NEON_R)
		b.end_building()
	# moored cargo ship
	var sx := qx + 6
	var sz := z0 + 220
	var sl := mini(560, z1 - z0 - 300)
	b.begin_building("ship", "Cargo Ship Neptune")
	b.box(sx, 4, sz, 60, 14, sl, Pal.NAVY)
	b.box(sx, 4, sz, 60, 5, sl, Pal.MAROON)
	b.box(sx + 2, 18, sz + 2, 56, 2, sl - 4, Pal.RED)
	_bow(b, sx, sz + sl, 60, 14)
	b.box(sx + 6, 20, sz + 20, 48, 40, 50, Pal.WHITE)
	b.facade(sx + 6, 20, sz + 20, 48, 40, 50, Pal.WHITE, Pal.GLASS_D, Vox.facade_param(10, 6, 4, 4, 4, 6))
	b.box(sx + 4, 60, sz + 18, 52, 3, 54, Pal.WHITE)
	b.box(sx + 22, 63, sz + 40, 16, 20, 10, Pal.ORANGE)
	CityProps.text(b, sx + 60, 9, sz + 160, "NEPTUNE", Pal.WHITE, "+x", 2, 1)
	_ship_cargo(b, sx + 4, sz + 80, 52, sl - 130, rng)
	b.end_building()
	# port office + warehouse + trucks
	b.begin_building("office", "Port Authority")
	b.shell(x0 + 30, Vox.WALK, z1 - 90, 60, 50, 50, Pal.WHITE, Pal.GLASS_D, Pal.CONC_D, 12, 6, 4, 3, 6, 6)
	CityProps.text(b, x0 + 29, Vox.WALK + 40, z1 - 46, "PORT", Pal.NAVY, "-x", 2, 1)
	b.end_building()
	for i in 3:
		b.spawn("truck", Vector3(x0 + 60 + i * 24, Vox.WALK, z0 + 20), PI * 0.5 * 0.0)
	b.box(x0 + 26, Vox.WALK, z0, 1, 8, z1 - z0 - 20, Pal.METAL)

static func _bow(b: CityBuilder, x: int, z: int, w: int, h: int) -> void:
	## Pointed bow towards +z made of narrowing slabs.
	var k := 0
	while w - 4 * k > 4:
		b.box(x + 2 * k, 4, z + k * 3, w - 4 * k, h, 3, Pal.NAVY)
		k += 1

static func _ship_cargo(b: CityBuilder, x: int, z: int, w: int, d: int, rng: RandomNumberGenerator) -> void:
	var cols := [Pal.RED, Pal.BLUE, Pal.ORANGE, Pal.GREEN, Pal.TEAL, Pal.WHITE, Pal.YELLOW, Pal.MAROON]
	var zz := z
	while zz + 24 <= z + d:
		var xx := x
		while xx + 10 <= x + w:
			var hh := rng.randi_range(1, 3)
			for k in hh:
				b.box(xx, 20 + k * 10, zz, 10, 10, 24, cols[rng.randi() % cols.size()])
			xx += 10
		zz += 26

static func _lighthouse(b: CityBuilder, x0: int, wx: int, z0: int, z1: int, rng: RandomNumberGenerator) -> void:
	var cz := (z0 + z1) / 2
	var cx := wx + 60
	# rocky point / breakwater
	b.ell_noise(cx - 60, -10, cz - 60, 120, 40, 120, Pal.STONE, Pal.CONC_D, 90)
	b.box(wx - 50, 1, cz - 10, 110, 16, 20, Pal.STONE)
	b.box(wx - 50, 16, cz - 6, 110, 1, 12, Pal.CONC)
	b.begin_building("lighthouse", "Old Point Lighthouse")
	b.cyl(cx - 12, 18, cz - 12, 24, 8, 24, Pal.WHITE)
	var y := 26
	var d := 20
	for i in 10:
		b.cyl(cx - d / 2, y, cz - d / 2, d, 12, d, Pal.RED if i % 2 == 0 else Pal.WHITE)
		y += 12
		if i % 3 == 2:
			d -= 2
	b.cyl(cx - 10, y, cz - 10, 20, 2, 20, Pal.BLACK)
	b.cyl(cx - 7, y + 2, cz - 7, 14, 10, 14, Pal.GLASS_T)
	b.cyl(cx - 3, y + 4, cz - 3, 6, 6, 6, Pal.LAMP)
	b.cyl(cx - 8, y + 12, cz - 8, 16, 3, 16, Pal.RED)
	b.ell(cx - 6, y + 14, cz - 6, 12, 8, 12, Pal.RED)
	b.end_building()
	# keeper's cottage
	b.begin_building("house", "Lighthouse Keeper's Cottage")
	b.box(x0 + 60, Vox.WALK, cz - 15, 36, 14, 30, Pal.WHITE)
	b.gable_x(x0 + 58, Vox.WALK + 14, cz - 17, 40, 16, 34, Pal.RED)
	b.end_building()
	b.spawn("npc_zone", Vector3(wx - 20, Vox.WALK, cz), 0.0, {"rect": Rect2i(wx - 50, cz - 6, 100, 12)})

static func _beach(b: CityBuilder, x0: int, wx: int, z0: int, z1: int, rng: RandomNumberGenerator) -> void:
	var Yw := Vox.WALK
	# boardwalk on posts along the land
	var bx := x0 + 30
	b.box(bx, 15, z0, 30, 3, z1 - z0, Pal.WOOD)
	b.stripes(bx, 17, z0, 30, 1, z1 - z0, Pal.WOOD, Pal.WOOD_D, 2)
	b.box(bx + 29, 18, z0, 1, 3, z1 - z0, Pal.WOOD_D)
	b.spawn("npc_zone", Vector3(bx + 15, 18, (z0 + z1) / 2), 0.0, {"rect": Rect2i(bx, z0, 30, z1 - z0)})
	b.spawn("npc_zone", Vector3(bx + 70, Yw, (z0 + z1) / 2), 0.0, {"rect": Rect2i(bx + 34, z0, wx - bx - 30, z1 - z0)})
	# beach props: umbrellas + towels, lifeguard towers, volleyball, kiosks
	var f := CityFrame.new(b, Rect2i(bx + 34, z0, wx - bx - 40, z1 - z0), "-x")
	var cols := [Pal.RED, Pal.BLUE, Pal.YELLOW, Pal.GREEN, Pal.ORANGE, Pal.PINK, Pal.CYAN]
	var v := 10
	while v < f.W - 10:
		var u := rng.randi_range(10, 18)
		while u < f.D - 10:
			if rng.randf() < 0.55:
				var c: int = cols[rng.randi() % cols.size()]
				CityProps.umbrella(f, v, u, c)
				f.box(v + 3, 16, u - 2, 4, 1, 8, cols[rng.randi() % cols.size()])
			u += rng.randi_range(22, 36)
		v += rng.randi_range(20, 34)
	# lifeguard towers
	for i in 3:
		var lz := z0 + 150 + i * (z1 - z0 - 300) / 2
		var lx := wx - 30
		b.begin_building("tower", "Lifeguard Tower %d" % (i + 1))
		for c in 4:
			b.box(lx + (c % 2) * 10, Yw - 4, lz + (c / 2) * 10, 1, 18, 1, Pal.WHITE)
		b.box(lx - 1, Yw + 14, lz - 1, 13, 1, 13, Pal.WOOD)
		b.box(lx, Yw + 15, lz, 11, 8, 11, Pal.RED)
		b.air(lx + 10, Yw + 17, lz + 1, 1, 4, 9)
		b.box(lx - 1, Yw + 23, lz - 1, 13, 2, 13, Pal.YELLOW)
		b.wedge("+x", lx - 10, Yw - 4, lz + 4, 10, 18, 3, Pal.WOOD)
		b.box(lx + 5, Yw + 25, lz + 5, 1, 8, 1, Pal.WHITE)
		b.bands(lx + 6, Yw + 29, lz + 5, 6, 4, 1, Pal.RED, Pal.YELLOW, 2, 2)
		b.end_building()
	# volleyball nets
	for i in 2:
		var nz := z0 + 400 + i * 400
		var nx := bx + 60
		b.box(nx, Yw, nz, 1, 10, 1, Pal.WHITE)
		b.box(nx, Yw, nz + 36, 1, 10, 1, Pal.WHITE)
		b.checker(nx, Yw + 6, nz, 1, 4, 37, Pal.WHITE, Pal.AIR, 1)
	# kiosks on the boardwalk
	var kiosks := [["ICE CREAM", Pal.PINK], ["HOT DOGS", Pal.RED], ["DRINKS", Pal.CYAN], ["SURF", Pal.TEAL]]
	for i in kiosks.size():
		var kz := z0 + 100 + i * (z1 - z0 - 200) / 3
		var nm: String = kiosks[i][0]
		var c: int = kiosks[i][1]
		b.begin_building("kiosk", nm.capitalize() + " Kiosk")
		b.box(x0 + 4, Yw, kz, 16, 12, 22, Pal.WHITE)
		b.air(x0 + 19, Yw + 4, kz + 3, 1, 5, 16)
		b.stripes(x0 + 2, Yw + 12, kz - 2, 22, 2, 26, c, Pal.WHITE, 3)
		CityProps.text(b, x0 + 24, Yw + 14, kz + 22, nm, c, "+x", 1, 1)
		b.end_building()
	# pleasure pier into the sea
	var pz := (z0 + z1) / 2 - 20
	var pl := 360
	b.begin_building("pier", "Pleasure Pier")
	_posts(b, wx - 60, pz, pl + 60, 40, 20, 16)
	b.box(wx - 60, 16, pz, pl + 60, 2, 40, Pal.WOOD)
	b.stripes(wx - 60, 17, pz, pl + 60, 1, 40, Pal.WOOD, Pal.WOOD_D, 3)
	b.fence(wx - 60, 18, pz, pl + 60, true, Pal.WHITE, 4)
	b.fence(wx - 60, 18, pz + 39, pl + 60, true, Pal.WHITE, 4)
	b.box(wx + pl - 60, 16, pz - 30, 60, 2, 100, Pal.WOOD)
	_posts(b, wx + pl - 60, pz - 30, 60, 100, 20, 16)
	b.end_building()
	b.begin_building("pavilion", "Pier Pavilion")
	b.box(wx + pl - 50, 18, pz - 20, 40, 20, 80, Pal.WHITE)
	b.air(wx + pl - 48, 19, pz - 18, 36, 18, 76)
	b.air(wx + pl - 50, 19, pz + 10, 1, 12, 20)
	b.ell(wx + pl - 50, 30, pz - 20, 40, 24, 80, Pal.MINT)
	b.box(wx + pl - 50, 18, pz - 20, 40, 1, 80, Pal.WOOD_D)
	CityProps.text(b, wx + pl - 51, 40, pz + 41, "PIER", Pal.RED, "-x", 2, 1)
	b.end_building()
	b.spawn("npc_zone", Vector3(wx + 100, 18, pz + 20), 0.0, {"rect": Rect2i(wx - 60, pz, pl + 60, 40)})
	for i in 2:
		b.spawn("boat", Vector3(wx + 120 + i * 120, Vox.WATER_Y, pz - 30), PI * 0.5)

static func _marina(b: CityBuilder, x0: int, wx: int, z0: int, z1: int, rng: RandomNumberGenerator) -> void:
	# yacht club
	b.begin_building("club", "Bay Yacht Club")
	b.shell(x0 + 40, Vox.WALK, z0 + 60, 70, 30, 60, Pal.WHITE, Pal.GLASS_T, Pal.WOOD, 15, 8, 6, 2, 10, 6)
	b.box(x0 + 38, Vox.WALK + 30, z0 + 58, 74, 2, 64, Pal.NAVY)
	CityProps.text(b, x0 + 111, Vox.WALK + 20, z0 + 110, "YACHT CLUB", Pal.NAVY, "+x", 1, 1)
	b.end_building()
	# main walkway + finger piers with boats
	var mz := z0 + 40
	var ml := z1 - z0 - 80
	_posts(b, wx - 40, mz, 260, 10, 30, 15)
	b.box(wx - 40, 15, mz, 260, 2, 10, Pal.WOOD)
	b.box(wx + 210, 15, mz, 10, 2, ml, Pal.WOOD)
	_posts(b, wx + 210, mz, 10, ml, 30, 15)
	var z := mz + 40
	var n := 0
	while z < mz + ml - 30:
		b.box(wx + 60, 15, z, 150, 2, 6, Pal.WOOD)
		_posts(b, wx + 60, z, 150, 6, 50, 15)
		if n < 8:
			b.spawn("boat", Vector3(wx + 140, Vox.WATER_Y, z + 18), PI * 0.5 if n % 2 == 0 else -PI * 0.5)
			n += 1
		z += 60
	# sailing boats as decoration on the far side
	for i in 4:
		var sz := mz + 70 + i * 120
		b.box(wx + 240, 10, sz, 8, 4, 24, Pal.WHITE)
		b.box(wx + 243, 14, sz + 10, 1, 40, 1, Pal.METAL)
		b.wedge("-z", wx + 243, 16, sz + 2, 1, 34, 8, Pal.WHITE)
	b.spawn("npc_zone", Vector3(x0 + 75, Vox.WALK, z0 + 30), 0.0, {"rect": Rect2i(x0 + 30, z0 + 10, 100, 40)})

static func _ferry(b: CityBuilder, x0: int, wx: int, z0: int, z1: int, rng: RandomNumberGenerator) -> void:
	var cz := z0 + 120
	# ferry terminal building on the shore + long jetty
	b.begin_building("terminal", "Ferry Terminal")
	b.shell(x0 + 36, Vox.WALK, cz, 90, 34, 80, Pal.GLASS_T, Pal.GLASS_T, Pal.WHITE, 17, 10, 8, 2, 13, 5)
	b.cyl_x(x0 + 34, Vox.WALK + 24, cz - 2, 94, 30, 84, Pal.WHITE)
	b.shell(x0 + 36, Vox.WALK, cz, 90, 34, 80, Pal.GLASS_T, Pal.GLASS_T, Pal.WHITE, 17, 10, 8, 2, 13, 5)
	CityProps.text(b, x0 + 33, Vox.WALK + 20, cz + 70, "FERRY", Pal.NAVY, "-x", 2, 1)
	b.end_building()
	b.begin_building("pier", "Ferry Jetty")
	b.box(wx - 50, 1, cz + 30, 250, 16, 20, Pal.CONC_D)
	b.box(wx - 50, 16, cz + 30, 250, 1, 20, Pal.CONC)
	b.box(wx + 180, 1, cz, 40, 16, 80, Pal.CONC_D)
	b.box(wx + 180, 16, cz, 40, 1, 80, Pal.CONC)
	b.end_building()
	# moored ferry
	b.begin_building("ship", "Island Ferry")
	b.box(wx + 222, 6, cz - 30, 36, 10, 140, Pal.WHITE)
	b.box(wx + 222, 6, cz - 30, 36, 4, 140, Pal.BLUE)
	b.box(wx + 226, 16, cz - 10, 28, 12, 100, Pal.WHITE)
	b.facade(wx + 226, 16, cz - 10, 28, 12, 100, Pal.WHITE, Pal.GLASS_D, Vox.facade_param(12, 6, 4, 3, 5, 5))
	b.box(wx + 232, 28, cz + 20, 16, 10, 30, Pal.WHITE)
	b.box(wx + 236, 38, cz + 30, 8, 10, 8, Pal.YELLOW)
	b.end_building()
	# fishing piers with fishing boats
	for i in 3:
		var pz := z0 + 300 + i * 160
		if pz + 20 > z1:
			break
		b.begin_building("pier", "Fishing Pier %d" % (i + 1))
		_posts(b, wx - 40, pz, 220, 12, 30, 16)
		b.box(wx - 40, 16, pz, 220, 2, 12, Pal.WOOD)
		b.fence(wx - 40, 18, pz, 220, true, Pal.WOOD_D, 3)
		b.end_building()
		b.spawn("boat", Vector3(wx + 100, Vox.WATER_Y, pz + 30), PI * 0.5)
		# fish crates
		for k in 3:
			b.box(wx + 150 + k * 7, 18, pz + 3, 5, 3, 5, Pal.BLUE)
	# fish market
	b.begin_building("market", "Fish Market")
	b.box(x0 + 40, Vox.WALK, z0 + 330, 80, 22, 60, Pal.TEAL)
	b.air(x0 + 42, Vox.WALK, z0 + 332, 76, 20, 56)
	b.air(x0 + 118, Vox.WALK, z0 + 340, 2, 14, 40)
	b.gable_z(x0 + 38, Vox.WALK + 22, z0 + 328, 84, 14, 64, Pal.WHITE)
	CityProps.text(b, x0 + 121, Vox.WALK + 15, z0 + 380, "FISH MARKET", Pal.WHITE, "+x", 1, 1)
	b.end_building()
	b.spawn("npc_zone", Vector3(x0 + 80, Vox.WALK, cz + 40), 0.0, {"rect": Rect2i(x0 + 30, cz - 20, 100, 30)})
	b.spawn("boat", Vector3(wx + 300, Vox.WATER_Y, cz + 200), 0.0)
