class_name Raster
## Turns city prims into chunk voxel data. Pure function of the builder's
## read-only arrays, so it is safe to call from worker threads.

static func gen_chunk(b: CityBuilder, ccx: int, ccy: int, ccz: int) -> PackedByteArray:
	var data := PackedByteArray()
	var X0 := ccx * Vox.CS
	var Y0 := ccy * Vox.CS
	var Z0 := ccz * Vox.CS
	var X1 := X0 + Vox.CS
	var Y1 := Y0 + Vox.CS
	var Z1 := Z0 + Vox.CS
	var cell := (X0 >> 7) + (Z0 >> 7) * Vox.CELLS
	if Y0 >= b.cell_top[cell]:
		return data
	var prims := b.prims
	var items := b.cell_items
	for k in range(b.cell_start[cell], b.cell_start[cell + 1]):
		var o: int = items[k] * CityBuilder.STRIDE
		var px0: int = prims[o]
		var py0: int = prims[o + 1]
		var pz0: int = prims[o + 2]
		var px1: int = prims[o + 3]
		var py1: int = prims[o + 4]
		var pz1: int = prims[o + 5]
		if px1 <= X0 or px0 >= X1 or py1 <= Y0 or py0 >= Y1 or pz1 <= Z0 or pz0 >= Z1:
			continue
		var pat: int = prims[o + 8]
		var fill := pat >> 4
		if data.is_empty():
			if fill == Vox.F_AIR:
				continue
			data.resize(Vox.CS3)
		_raster(data, X0, Y0, Z0, px0, py0, pz0, px1, py1, pz1, pat & 15, fill, prims[o + 6], prims[o + 7], prims[o + 9])
	return data

static func _raster(data: PackedByteArray, X0: int, Y0: int, Z0: int,
		px0: int, py0: int, pz0: int, px1: int, py1: int, pz1: int,
		shape: int, fill: int, c: int, c2: int, param: int) -> void:
	var ax0 := maxi(px0, X0)
	var ay0 := maxi(py0, Y0)
	var az0 := maxi(pz0, Z0)
	var ax1 := mini(px1, X0 + Vox.CS)
	var ay1 := mini(py1, Y0 + Vox.CS)
	var az1 := mini(pz1, Z0 + Vox.CS)
	# shape helpers
	var cx := (px0 + px1) * 0.5
	var cy := (py0 + py1) * 0.5
	var cz := (pz0 + pz1) * 0.5
	var rx := maxf((px1 - px0) * 0.5, 0.5)
	var ry := maxf((py1 - py0) * 0.5, 0.5)
	var rz := maxf((pz1 - pz0) * 0.5, 0.5)
	var w := px1 - px0
	var h := py1 - py0
	var d := pz1 - pz0
	# facade unpack
	var fh := param & 31
	var ws := (param >> 5) & 31
	var ww := (param >> 10) & 31
	var sill := (param >> 15) & 31
	var wh := (param >> 20) & 31
	var lit := (param >> 25) & 15
	var band_a := param & 255
	var band_t := band_a + ((param >> 8) & 255)
	var simple := shape == Vox.SH_BOX and fill <= Vox.F_AIR
	var val := c if fill == Vox.F_SOLID else 0
	for y in range(ay0, ay1):
		var ly := y - py0
		var row_y := (y - Y0) << 10
		for z in range(az0, az1):
			var row := row_y | ((z - Z0) << 5)
			if simple:
				for x in range(ax0, ax1):
					data[row | (x - X0)] = val
				continue
			var lz := z - pz0
			if fill == Vox.F_FACADE and shape == Vox.SH_BOX and lz >= 2 and lz < d - 2:
				# only the two-voxel x shells carry windows; fill the middle directly
				var m0 := maxi(ax0, px0 + 2)
				var m1 := mini(ax1, px1 - 2)
				for x in range(m0, m1):
					data[row | (x - X0)] = c
				if m1 > m0:
					for x in range(ax0, m0):
						data[row | (x - X0)] = _facade_val(x - px0, ly, lz, w, d, px0, pz0, c, c2, fh, ws, ww, sill, wh, lit)
					for x in range(m1, ax1):
						data[row | (x - X0)] = _facade_val(x - px0, ly, lz, w, d, px0, pz0, c, c2, fh, ws, ww, sill, wh, lit)
					continue
			for x in range(ax0, ax1):
				var lx := x - px0
				# ---- shape test
				match shape:
					Vox.SH_BOX:
						pass
					Vox.SH_CYL_Y:
						var dx := (x + 0.5 - cx) / rx
						var dz := (z + 0.5 - cz) / rz
						if dx * dx + dz * dz > 1.0:
							continue
					Vox.SH_ELL:
						var dx := (x + 0.5 - cx) / rx
						var dy := (y + 0.5 - cy) / ry
						var dz := (z + 0.5 - cz) / rz
						if dx * dx + dy * dy + dz * dz > 1.0:
							continue
					Vox.SH_GABLE_X:
						if ly >= mini(lz, d - 1 - lz) + 1:
							continue
					Vox.SH_GABLE_Z:
						if ly >= mini(lx, w - 1 - lx) + 1:
							continue
					Vox.SH_HIP:
						if ly >= mini(mini(lx, w - 1 - lx), mini(lz, d - 1 - lz)) + 1:
							continue
					Vox.SH_CYL_X:
						var dy := (y + 0.5 - cy) / ry
						var dz := (z + 0.5 - cz) / rz
						if dy * dy + dz * dz > 1.0:
							continue
					Vox.SH_CYL_Z:
						var dx := (x + 0.5 - cx) / rx
						var dy := (y + 0.5 - cy) / ry
						if dx * dx + dy * dy > 1.0:
							continue
					Vox.SH_WEDGE_PX:
						if ly * w > (lx + 1) * h:
							continue
					Vox.SH_WEDGE_NX:
						if ly * w > (w - lx) * h:
							continue
					Vox.SH_WEDGE_PZ:
						if ly * d > (lz + 1) * h:
							continue
					Vox.SH_WEDGE_NZ:
						if ly * d > (d - lz) * h:
							continue
				# ---- fill
				var v := c
				match fill:
					Vox.F_AIR:
						v = 0
					Vox.F_FACADE:
						v = _facade_val(lx, ly, lz, w, d, px0, pz0, c, c2, fh, ws, ww, sill, wh, lit)
					Vox.F_BANDS:
						if band_t > 0 and (ly % band_t) >= band_a:
							v = c2
					Vox.F_NOISE:
						if (Vox.h3(x, y, z) & 255) < param:
							v = c2
					Vox.F_STRIPES:
						if ((lx + lz) / param) % 2 == 1:
							v = c2
					Vox.F_CHECK:
						if ((lx / param) + (ly / param) + (lz / param)) % 2 == 1:
							v = c2
					Vox.F_HAZARD:
						if ((lx + ly + lz) / param) % 2 == 1:
							v = c2
				if v == 0 and fill == Vox.F_NOISE:
					continue # noise with AIR as c2/c leaves existing voxels alone
				data[row | (x - X0)] = v

static func _facade_val(lx: int, ly: int, lz: int, w: int, d: int, px0: int, pz0: int, c: int, c2: int,
		fh: int, ws: int, ww: int, sill: int, wh: int, lit: int) -> int:
	## Wall or window colour for a voxel of an F_FACADE box (windows on the 2-voxel shell).
	var on_x := lx < 2 or lx >= w - 2
	var on_z := lz < 2 or lz >= d - 2
	if not (on_x or on_z) or fh <= 0 or ws <= 0 or (on_x and on_z):
		return c
	var u := lz if on_x else lx
	var span := d if on_x else w
	if u < 2 or u >= span - 2:
		return c
	var fy := ly % fh
	var cu := (u - 2) % ws
	var off := (ws - ww) >> 1
	if fy < sill or fy >= sill + wh or cu < off or cu >= off + ww:
		return c
	if lit > 0:
		var side := 0 if on_x else 1
		if lx >= w - 2 or lz >= d - 2:
			side += 2
		if (Vox.h3((u - 2) / ws + px0, ly / fh, side + pz0 * 7) & 15) < lit:
			return Pal.WIN_LIT
	return c2
