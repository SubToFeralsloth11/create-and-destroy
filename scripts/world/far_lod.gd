class_name FarLod
## Cheap distant representation of a 32 m LOD cell, built straight from prims:
## low things (ground, roads, markings, low walls) become a 0.5 m heightmap,
## tall prims become boxes / roofs with window bands. Thread-safe.

const LOW_TOP := Vox.WALK + 10      # prims whose top is at or below this go to the heightmap
const MIN_VOL := 200                 # tall prims smaller than this are skipped
const STEP := 4                      # heightmap sample size in voxels (1 m)
const N := Vox.CELL / STEP           # samples per cell side

static func build_cell(b: CityBuilder, cx: int, cz: int) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var X0 := cx * Vox.CELL
	var Z0 := cz * Vox.CELL
	var top := PackedInt32Array(); top.resize(N * N)
	var col := PackedInt32Array(); col.resize(N * N)
	var prims := b.prims
	var items := b.cell_items
	var c := cx + cz * Vox.CELLS
	for k in range(b.cell_start[c], b.cell_start[c + 1]):
		var pi: int = items[k]
		var o := pi * CityBuilder.STRIDE
		var y1: int = prims[o + 4]
		var pat: int = prims[o + 8]
		var fill := pat >> 4
		if y1 <= LOW_TOP:
			if y1 > 14 or fill == Vox.F_AIR:   # deep ground layers are always covered
				_low(prims, o, X0, Z0, top, col)
		elif fill != Vox.F_AIR:
			var vol: int = (prims[o + 3] - prims[o]) * (y1 - prims[o + 1]) * (prims[o + 5] - prims[o + 2])
			if vol >= MIN_VOL:
				_tall(verts, norms, cols, idx, prims, o, X0, Z0, X0 + Vox.CELL, Z0 + Vox.CELL)
		elif prims[o + 1] < LOW_TOP:
			_low(prims, o, X0, Z0, top, col)
	_heightmap(verts, norms, cols, idx, top, col, X0, Z0)
	if verts.is_empty():
		return []
	return [verts, norms, cols, idx]

static func build_prims(b: CityBuilder, p0: int, p1: int, origin: Vector3i) -> Array:
	## Mesh of a prim range (a whole building) relative to origin; used for collapse proxies.
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for pi in range(p0, p1):
		var o := pi * CityBuilder.STRIDE
		if (b.prims[o + 8] >> 4) == Vox.F_AIR:
			continue
		var vol: int = (b.prims[o + 3] - b.prims[o]) * (b.prims[o + 4] - b.prims[o + 1]) * (b.prims[o + 5] - b.prims[o + 2])
		if vol < 24:
			continue
		_tall(verts, norms, cols, idx, b.prims, o, -100000, -100000, 100000, 100000)
	var off := Vector3(origin) * Vox.VS
	for i in verts.size():
		verts[i] -= off
	if verts.is_empty():
		return []
	return [verts, norms, cols, idx]

# ---------------------------------------------------------------- heightmap part

static func _low(prims: PackedInt32Array, o: int, X0: int, Z0: int, top: PackedInt32Array, col: PackedInt32Array) -> void:
	var px0: int = prims[o]
	var pz0: int = prims[o + 2]
	var px1: int = prims[o + 3]
	var pz1: int = prims[o + 5]
	var y0: int = prims[o + 1]
	var y1: int = prims[o + 4]
	var pat: int = prims[o + 8]
	var shape := pat & 15
	var fill := pat >> 4
	var c: int = prims[o + 6]
	var c2: int = prims[o + 7]
	var param: int = prims[o + 9]
	var sx0 := maxi((px0 - X0) / STEP, 0)
	var sz0 := maxi((pz0 - Z0) / STEP, 0)
	var sx1 := mini((px1 - X0 + STEP - 1) / STEP, N)
	var sz1 := mini((pz1 - Z0 + STEP - 1) / STEP, N)
	var cxm := (px0 + px1) * 0.5
	var czm := (pz0 + pz1) * 0.5
	var rx := maxf((px1 - px0) * 0.5, 0.5)
	var rz := maxf((pz1 - pz0) * 0.5, 0.5)
	for sz in range(sz0, sz1):
		var z := Z0 + sz * STEP
		if z < pz0:
			z = pz0
		for sx in range(sx0, sx1):
			var x := X0 + sx * STEP
			if x < px0:
				x = px0
			if shape == Vox.SH_CYL_Y or shape == Vox.SH_ELL:
				var dx := (x + 0.5 - cxm) / rx
				var dz := (z + 0.5 - czm) / rz
				if dx * dx + dz * dz > 1.0:
					continue
			var i := sx + sz * N
			if fill == Vox.F_AIR:
				if y0 < top[i] and y1 >= top[i]:
					top[i] = y0
					col[i] = Pal.DIRT
				continue
			if y1 < top[i]:
				continue
			var v := c
			var lx := x - px0
			var lz := z - pz0
			match fill:
				Vox.F_NOISE:
					if (Vox.h3(x, y1 - 1, z) & 255) < param:
						v = c2
				Vox.F_STRIPES:
					if ((lx + lz) / param) % 2 == 1:
						v = c2
				Vox.F_CHECK:
					if ((lx / param) + ((y1 - 1 - y0) / param) + (lz / param)) % 2 == 1:
						v = c2
				Vox.F_HAZARD:
					if ((lx + (y1 - 1 - y0) + lz) / param) % 2 == 1:
						v = c2
				Vox.F_BANDS:
					var a := param & 255
					var t := a + ((param >> 8) & 255)
					if t > 0 and ((y1 - 1 - y0) % t) >= a:
						v = c2
			if v == 0:
				continue
			top[i] = y1
			col[i] = v

static func _heightmap(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		top: PackedInt32Array, col: PackedInt32Array, X0: int, Z0: int) -> void:
	var lin := Pal.LIN
	var s := Vox.VS
	var st := STEP * s
	var bx := X0 * s
	var bz := Z0 * s
	for sz in N:
		var sx := 0
		while sx < N:
			var i := sx + sz * N
			var h := top[i]
			var cc := col[i]
			var e := sx + 1
			while e < N and top[e + sz * N] == h and col[e + sz * N] == cc:
				e += 1
			if h > 0 and cc > 0:
				var Y := h * s
				var c := lin[cc]
				Mesher._push(verts, norms, cols, idx, Vector3(bx + sx * st, Y, bz + sz * st), Vector3(bx + e * st, Y, bz + sz * st),
					Vector3(bx + e * st, Y, bz + (sz + 1) * st), Vector3(bx + sx * st, Y, bz + (sz + 1) * st), Vector3.UP, c)
			sx = e
	# vertical steps between samples
	for sz in N:
		for sx in N:
			var i := sx + sz * N
			var h := top[i]
			var cc := col[i]
			if cc == 0:
				continue
			var c := lin[cc]
			var Y1 := h * s
			if sx + 1 < N and top[i + 1] < h:
				var X := bx + (sx + 1) * st
				var Y0 := top[i + 1] * s
				Mesher._push(verts, norms, cols, idx, Vector3(X, Y0, bz + sz * st), Vector3(X, Y0, bz + (sz + 1) * st), Vector3(X, Y1, bz + (sz + 1) * st), Vector3(X, Y1, bz + sz * st), Vector3.RIGHT, c)
			if sx > 0 and top[i - 1] < h:
				var X := bx + sx * st
				var Y0 := top[i - 1] * s
				Mesher._push(verts, norms, cols, idx, Vector3(X, Y0, bz + sz * st), Vector3(X, Y1, bz + sz * st), Vector3(X, Y1, bz + (sz + 1) * st), Vector3(X, Y0, bz + (sz + 1) * st), Vector3.LEFT, c)
			if sz + 1 < N and top[i + N] < h:
				var Z := bz + (sz + 1) * st
				var Y0 := top[i + N] * s
				Mesher._push(verts, norms, cols, idx, Vector3(bx + sx * st, Y0, Z), Vector3(bx + sx * st, Y1, Z), Vector3(bx + (sx + 1) * st, Y1, Z), Vector3(bx + (sx + 1) * st, Y0, Z), Vector3.BACK, c)
			if sz > 0 and top[i - N] < h:
				var Z := bz + sz * st
				var Y0 := top[i - N] * s
				Mesher._push(verts, norms, cols, idx, Vector3(bx + sx * st, Y0, Z), Vector3(bx + (sx + 1) * st, Y0, Z), Vector3(bx + (sx + 1) * st, Y1, Z), Vector3(bx + sx * st, Y1, Z), Vector3.FORWARD, c)

# ---------------------------------------------------------------- tall prims

static func _tall(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		prims: PackedInt32Array, o: int, cx0: int, cz0: int, cx1: int, cz1: int) -> void:
	var px0: int = prims[o]
	var py0: int = prims[o + 1]
	var pz0: int = prims[o + 2]
	var px1: int = prims[o + 3]
	var py1: int = prims[o + 4]
	var pz1: int = prims[o + 5]
	var pat: int = prims[o + 8]
	var shape := pat & 15
	var fill := pat >> 4
	var c: int = prims[o + 6]
	var c2: int = prims[o + 7]
	var param: int = prims[o + 9]
	var lin := Pal.LIN
	var s := Vox.VS
	# clip footprint to the cell
	var x0 := maxi(px0, cx0)
	var z0 := maxi(pz0, cz0)
	var x1 := mini(px1, cx1)
	var z1 := mini(pz1, cz1)
	if x1 <= x0 or z1 <= z0:
		return
	var a := Vector3(x0, py0, z0) * s
	var bb := Vector3(x1, py1, z1) * s
	var colr := lin[c]
	if fill == Vox.F_NOISE and param > 128:
		colr = lin[c2]
	match shape:
		Vox.SH_GABLE_X, Vox.SH_GABLE_Z, Vox.SH_HIP:
			var along_x := shape == Vox.SH_GABLE_X
			var span := (pz1 - pz0) if along_x else (px1 - px0)
			if shape == Vox.SH_HIP:
				span = mini(pz1 - pz0, px1 - px0)
			var rh := mini(py1 - py0, (span + 1) / 2) * s
			_roof(verts, norms, cols, idx, Vector3(px0, py0, pz0) * s, Vector3(px1, py0, pz1) * s, rh, shape, colr)
			return
		Vox.SH_CYL_Y:
			_octa(verts, norms, cols, idx, a, bb, colr)
			return
		Vox.SH_ELL:
			var ctr := (a + bb) * 0.5
			var hs := (bb - a) * 0.36
			_box(verts, norms, cols, idx, ctr - hs, ctr + hs, colr, true)
			return
		Vox.SH_WEDGE_PX, Vox.SH_WEDGE_NX, Vox.SH_WEDGE_PZ, Vox.SH_WEDGE_NZ:
			_box(verts, norms, cols, idx, a, Vector3(bb.x, (a.y + bb.y) * 0.5, bb.z), colr, true)
			return
	if fill == Vox.F_BANDS:
		var ba := param & 255
		var bt := ba + ((param >> 8) & 255)
		if bt > 0 and ba < bt:
			_box(verts, norms, cols, idx, a, bb, colr, true)
			var y := py0 + ba
			var c2l := lin[c2]
			while y < py1:
				var yt := mini(y + bt - ba, py1)
				_bands(verts, norms, cols, idx, Vector3(x0, y, z0) * s, Vector3(x1, yt, z1) * s, c2l, px0 == x0, px1 == x1, pz0 == z0, pz1 == z1)
				y += bt
			return
	_box(verts, norms, cols, idx, a, bb, colr, true)
	if fill == Vox.F_FACADE:
		var fh := param & 31
		var sill := (param >> 15) & 31
		var wh := (param >> 20) & 31
		var lit := (param >> 25) & 15
		if fh <= 0 or wh <= 0:
			return
		var y := py0 + sill
		var fl := 0
		while y + wh <= py1:
			var wc := c2
			if lit > 0 and (Vox.h3(px0, fl, pz0) & 15) < lit:
				wc = Pal.WIN_LIT
			_bands(verts, norms, cols, idx, Vector3(x0, y, z0) * s, Vector3(x1, y + wh, z1) * s, lin[wc], px0 == x0, px1 == x1, pz0 == z0, pz1 == z1)
			y += fh
			fl += 1

static func _box(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Color, bottom := false) -> void:
	Mesher._push(verts, norms, cols, idx, Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3.UP, c)
	if bottom:
		Mesher._push(verts, norms, cols, idx, Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3.DOWN, c)
	Mesher._push(verts, norms, cols, idx, Vector3(a.x, a.y, b.z), Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3.BACK, c)
	Mesher._push(verts, norms, cols, idx, Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3.FORWARD, c)
	Mesher._push(verts, norms, cols, idx, Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3.RIGHT, c)
	Mesher._push(verts, norms, cols, idx, Vector3(a.x, a.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3.LEFT, c)

static func _bands(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Color, nx: bool, px: bool, nz: bool, pz: bool) -> void:
	## Coloured strips hovering just outside the box faces (window rows).
	const E := 0.03
	if pz:
		Mesher._push(verts, norms, cols, idx, Vector3(a.x, a.y, b.z + E), Vector3(a.x, b.y, b.z + E), Vector3(b.x, b.y, b.z + E), Vector3(b.x, a.y, b.z + E), Vector3.BACK, c)
	if nz:
		Mesher._push(verts, norms, cols, idx, Vector3(a.x, a.y, a.z - E), Vector3(b.x, a.y, a.z - E), Vector3(b.x, b.y, a.z - E), Vector3(a.x, b.y, a.z - E), Vector3.FORWARD, c)
	if px:
		Mesher._push(verts, norms, cols, idx, Vector3(b.x + E, a.y, a.z), Vector3(b.x + E, a.y, b.z), Vector3(b.x + E, b.y, b.z), Vector3(b.x + E, b.y, a.z), Vector3.RIGHT, c)
	if nx:
		Mesher._push(verts, norms, cols, idx, Vector3(a.x - E, a.y, a.z), Vector3(a.x - E, b.y, a.z), Vector3(a.x - E, b.y, b.z), Vector3(a.x - E, a.y, b.z), Vector3.LEFT, c)

static func _tri(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	## (a, b, c) given counter-clockwise seen from outside; emitted clockwise (Godot front).
	var n := (b - a).cross(c - a).normalized()
	var base := verts.size()
	verts.append(a); verts.append(c); verts.append(b)
	norms.append(n); norms.append(n); norms.append(n)
	cols.append(col); cols.append(col); cols.append(col)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)

static func _quad(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(verts, norms, cols, idx, a, b, c, col)
	_tri(verts, norms, cols, idx, a, c, d, col)

static func _roof(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, h: float, shape: int, c: Color) -> void:
	## Clockwise-from-outside winding, normals computed per triangle.
	var y0 := a.y
	var y1 := a.y + h
	if shape == Vox.SH_GABLE_X:
		var zm := (a.z + b.z) * 0.5
		_quad(verts, norms, cols, idx, Vector3(a.x, y0, a.z), Vector3(a.x, y1, zm), Vector3(b.x, y1, zm), Vector3(b.x, y0, a.z), c)
		_quad(verts, norms, cols, idx, Vector3(b.x, y0, b.z), Vector3(b.x, y1, zm), Vector3(a.x, y1, zm), Vector3(a.x, y0, b.z), c)
		_tri(verts, norms, cols, idx, Vector3(a.x, y0, b.z), Vector3(a.x, y1, zm), Vector3(a.x, y0, a.z), c)
		_tri(verts, norms, cols, idx, Vector3(b.x, y0, a.z), Vector3(b.x, y1, zm), Vector3(b.x, y0, b.z), c)
	elif shape == Vox.SH_GABLE_Z:
		var xm := (a.x + b.x) * 0.5
		_quad(verts, norms, cols, idx, Vector3(a.x, y0, b.z), Vector3(xm, y1, b.z), Vector3(xm, y1, a.z), Vector3(a.x, y0, a.z), c)
		_quad(verts, norms, cols, idx, Vector3(b.x, y0, a.z), Vector3(xm, y1, a.z), Vector3(xm, y1, b.z), Vector3(b.x, y0, b.z), c)
		_tri(verts, norms, cols, idx, Vector3(a.x, y0, a.z), Vector3(xm, y1, a.z), Vector3(b.x, y0, a.z), c)
		_tri(verts, norms, cols, idx, Vector3(b.x, y0, b.z), Vector3(xm, y1, b.z), Vector3(a.x, y0, b.z), c)
	else:
		var ins := minf(h, minf(b.x - a.x, b.z - a.z) * 0.5)
		var p := [Vector3(a.x, y0, a.z), Vector3(b.x, y0, a.z), Vector3(b.x, y0, b.z), Vector3(a.x, y0, b.z)]
		var q := [Vector3(a.x + ins, y1, a.z + ins), Vector3(b.x - ins, y1, a.z + ins), Vector3(b.x - ins, y1, b.z - ins), Vector3(a.x + ins, y1, b.z - ins)]
		for k in 4:
			var k2 := (k + 1) % 4
			_quad(verts, norms, cols, idx, p[k], q[k], q[k2], p[k2], c)
		_quad(verts, norms, cols, idx, q[0], q[3], q[2], q[1], c)

static func _octa(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Color) -> void:
	var ctr := (a + b) * 0.5
	var rx := (b.x - a.x) * 0.5
	var rz := (b.z - a.z) * 0.5
	var ring: Array[Vector3] = []
	for k in 8:
		var t := TAU * (k + 0.5) / 8.0
		ring.append(Vector3(ctr.x + cos(t) * rx, 0, ctr.z + sin(t) * rz))
	for k in 8:
		var p := ring[k]
		var q := ring[(k + 1) % 8]
		_quad(verts, norms, cols, idx, Vector3(p.x, a.y, p.z), Vector3(p.x, b.y, p.z), Vector3(q.x, b.y, q.z), Vector3(q.x, a.y, q.z), c)
		_tri(verts, norms, cols, idx, Vector3(ctr.x, b.y, ctr.z), Vector3(q.x, b.y, q.z), Vector3(p.x, b.y, p.z), c)
