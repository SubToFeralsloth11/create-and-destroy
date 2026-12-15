class_name Mesher
## Chunk mesher: culls hidden faces and merges runs of equal faces
## (along x for +-y/+-z faces, along z for +-x faces). Thread-safe.
##
## Index layout: i = x | z << 5 | y << 10.

static var SOLID_BELOW: PackedByteArray = _solid()

static func _solid() -> PackedByteArray:
	var a := PackedByteArray()
	a.resize(Vox.CS3)
	a.fill(Pal.BEDROCK)
	return a

## nb: 6 arrays for neighbours (-x, +x, -y, +y, -z, +z); empty = air.
## Returns [verts, normals, colors, indices, collision_faces] or [] if nothing visible.
static func build(data: PackedByteArray, nb: Array, with_collision := true) -> Array:
	if data.is_empty():
		return []
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var lin := Pal.LIN
	var nnx: PackedByteArray = nb[0]
	var npx: PackedByteArray = nb[1]
	var nny: PackedByteArray = nb[2]
	var npy: PackedByteArray = nb[3]
	var nnz: PackedByteArray = nb[4]
	var npz: PackedByteArray = nb[5]
	var e_nx := nnx.is_empty()
	var e_px := npx.is_empty()
	var e_ny := nny.is_empty()
	var e_py := npy.is_empty()
	var e_nz := nnz.is_empty()
	var e_pz := npz.is_empty()
	# x-face runs merged along z, one slot per x column
	var rnx_c := PackedInt32Array(); rnx_c.resize(32)
	var rnx_z := PackedInt32Array(); rnx_z.resize(32)
	var rpx_c := PackedInt32Array(); rpx_c.resize(32)
	var rpx_z := PackedInt32Array(); rpx_z.resize(32)
	for y in 32:
		var yb := y << 10
		rnx_c.fill(0)
		rpx_c.fill(0)
		for z in 32:
			var row := yb | (z << 5)
			# y/z-face runs merged along x
			var ru_c := 0; var ru_x := 0   # +y
			var rd_c := 0; var rd_x := 0   # -y
			var rf_c := 0; var rf_x := 0   # +z
			var rb_c := 0; var rb_x := 0   # -z
			for x in 32:
				var i := row | x
				var v := data[i]
				if v == 0 and ru_c == 0 and rd_c == 0 and rf_c == 0 and rb_c == 0 and rnx_c[x] == 0 and rpx_c[x] == 0:
					continue
				var fu := 0
				var fd := 0
				var ff := 0
				var fb := 0
				var fl := 0
				var fr := 0
				if v != 0:
					var n: int
					# +y
					if y < 31: n = data[i + 1024]
					elif e_py: n = 0
					else: n = npy[i & 1023]
					if n == 0: fu = v
					# -y
					if y > 0: n = data[i - 1024]
					elif e_ny: n = 0
					else: n = nny[i | 31744]
					if n == 0: fd = v
					# +z
					if z < 31: n = data[i + 32]
					elif e_pz: n = 0
					else: n = npz[i & ~992]
					if n == 0: ff = v
					# -z
					if z > 0: n = data[i - 32]
					elif e_nz: n = 0
					else: n = nnz[i | 992]
					if n == 0: fb = v
					# -x
					if x > 0: n = data[i - 1]
					elif e_nx: n = 0
					else: n = nnx[i | 31]
					if n == 0: fl = v
					# +x
					if x < 31: n = data[i + 1]
					elif e_px: n = 0
					else: n = npx[i & ~31]
					if n == 0: fr = v
				# ---- runs along x
				if fu != ru_c:
					if ru_c != 0:
						_quad_y(verts, norms, cols, idx, ru_x, x, y + 1, z, lin[ru_c], true)
					ru_c = fu; ru_x = x
				if fd != rd_c:
					if rd_c != 0:
						_quad_y(verts, norms, cols, idx, rd_x, x, y, z, lin[rd_c], false)
					rd_c = fd; rd_x = x
				if ff != rf_c:
					if rf_c != 0:
						_quad_z(verts, norms, cols, idx, rf_x, x, y, z + 1, lin[rf_c], true)
					rf_c = ff; rf_x = x
				if fb != rb_c:
					if rb_c != 0:
						_quad_z(verts, norms, cols, idx, rb_x, x, y, z, lin[rb_c], false)
					rb_c = fb; rb_x = x
				# ---- runs along z (per column)
				if fl != rnx_c[x]:
					if rnx_c[x] != 0:
						_quad_x(verts, norms, cols, idx, rnx_z[x], z, y, x, lin[rnx_c[x]], false)
					rnx_c[x] = fl; rnx_z[x] = z
				if fr != rpx_c[x]:
					if rpx_c[x] != 0:
						_quad_x(verts, norms, cols, idx, rpx_z[x], z, y, x + 1, lin[rpx_c[x]], true)
					rpx_c[x] = fr; rpx_z[x] = z
			if ru_c != 0: _quad_y(verts, norms, cols, idx, ru_x, 32, y + 1, z, lin[ru_c], true)
			if rd_c != 0: _quad_y(verts, norms, cols, idx, rd_x, 32, y, z, lin[rd_c], false)
			if rf_c != 0: _quad_z(verts, norms, cols, idx, rf_x, 32, y, z + 1, lin[rf_c], true)
			if rb_c != 0: _quad_z(verts, norms, cols, idx, rb_x, 32, y, z, lin[rb_c], false)
		for x in 32:
			if rnx_c[x] != 0: _quad_x(verts, norms, cols, idx, rnx_z[x], 32, y, x, lin[rnx_c[x]], false)
			if rpx_c[x] != 0: _quad_x(verts, norms, cols, idx, rpx_z[x], 32, y, x + 1, lin[rpx_c[x]], true)
	if verts.is_empty():
		return []
	var faces := PackedVector3Array()
	if with_collision:
		faces.resize(idx.size())
		for k in idx.size():
			faces[k] = verts[idx[k]]
	return [verts, norms, cols, idx, faces]

const S := Vox.VS

static func _push(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	var base := verts.size()
	verts.append(a); verts.append(b); verts.append(c); verts.append(d)
	norms.append(n); norms.append(n); norms.append(n); norms.append(n)
	cols.append(col); cols.append(col); cols.append(col); cols.append(col)
	idx.append(base); idx.append(base + 1); idx.append(base + 2)
	idx.append(base); idx.append(base + 2); idx.append(base + 3)

static func _quad_y(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		x0: int, x1: int, py: int, z: int, col: Color, up: bool) -> void:
	var Y := py * S
	var X0 := x0 * S
	var X1 := x1 * S
	var Z0 := z * S
	var Z1 := (z + 1) * S
	if up:
		_push(verts, norms, cols, idx, Vector3(X0, Y, Z0), Vector3(X1, Y, Z0), Vector3(X1, Y, Z1), Vector3(X0, Y, Z1), Vector3.UP, col)
	else:
		_push(verts, norms, cols, idx, Vector3(X0, Y, Z0), Vector3(X0, Y, Z1), Vector3(X1, Y, Z1), Vector3(X1, Y, Z0), Vector3.DOWN, col)

static func _quad_z(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		x0: int, x1: int, y: int, pz: int, col: Color, fwd: bool) -> void:
	var Z := pz * S
	var X0 := x0 * S
	var X1 := x1 * S
	var Y0 := y * S
	var Y1 := (y + 1) * S
	if fwd:
		_push(verts, norms, cols, idx, Vector3(X0, Y0, Z), Vector3(X0, Y1, Z), Vector3(X1, Y1, Z), Vector3(X1, Y0, Z), Vector3.BACK, col)
	else:
		_push(verts, norms, cols, idx, Vector3(X0, Y0, Z), Vector3(X1, Y0, Z), Vector3(X1, Y1, Z), Vector3(X0, Y1, Z), Vector3.FORWARD, col)

static func _quad_x(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		z0: int, z1: int, y: int, px: int, col: Color, pos: bool) -> void:
	var X := px * S
	var Z0 := z0 * S
	var Z1 := z1 * S
	var Y0 := y * S
	var Y1 := (y + 1) * S
	if pos:
		_push(verts, norms, cols, idx, Vector3(X, Y0, Z0), Vector3(X, Y0, Z1), Vector3(X, Y1, Z1), Vector3(X, Y1, Z0), Vector3.RIGHT, col)
	else:
		_push(verts, norms, cols, idx, Vector3(X, Y0, Z0), Vector3(X, Y1, Z0), Vector3(X, Y1, Z1), Vector3(X, Y0, Z1), Vector3.LEFT, col)

## Small arbitrary grids (vehicles, people, props). data index = x + z*sx + y*sx*sz.
## origin offsets the model; returns an ArrayMesh.
static func grid_mesh(data: PackedByteArray, sx: int, sy: int, sz: int, scale: float, origin: Vector3, colors: PackedColorArray = PackedColorArray()) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var lin := Pal.LIN if colors.is_empty() else colors
	var dirs := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for y in sy:
		for z in sz:
			for x in sx:
				var v := data[x + z * sx + y * sx * sz]
				if v == 0:
					continue
				for d: Vector3i in dirs:
					var nx := x + d.x
					var ny := y + d.y
					var nz := z + d.z
					if nx >= 0 and ny >= 0 and nz >= 0 and nx < sx and ny < sy and nz < sz and data[nx + nz * sx + ny * sx * sz] != 0:
						continue
					_grid_face(verts, norms, cols, idx, Vector3(x, y, z), d, lin[v], scale, origin)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	if not verts.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _grid_face(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, idx: PackedInt32Array,
		p: Vector3, d: Vector3i, col: Color, s: float, o: Vector3) -> void:
	var a: Vector3; var b: Vector3; var c: Vector3; var e: Vector3
	var n := Vector3(d)
	match d:
		Vector3i(0, 1, 0):
			a = p + Vector3(0, 1, 0); b = p + Vector3(1, 1, 0); c = p + Vector3(1, 1, 1); e = p + Vector3(0, 1, 1)
		Vector3i(0, -1, 0):
			a = p; b = p + Vector3(0, 0, 1); c = p + Vector3(1, 0, 1); e = p + Vector3(1, 0, 0)
		Vector3i(0, 0, 1):
			a = p + Vector3(0, 0, 1); b = p + Vector3(0, 1, 1); c = p + Vector3(1, 1, 1); e = p + Vector3(1, 0, 1)
		Vector3i(0, 0, -1):
			a = p; b = p + Vector3(1, 0, 0); c = p + Vector3(1, 1, 0); e = p + Vector3(0, 1, 0)
		Vector3i(1, 0, 0):
			a = p + Vector3(1, 0, 0); b = p + Vector3(1, 0, 1); c = p + Vector3(1, 1, 1); e = p + Vector3(1, 1, 0)
		_:
			a = p; b = p + Vector3(0, 1, 0); c = p + Vector3(0, 1, 1); e = p + Vector3(0, 0, 1)
	_push(verts, norms, cols, idx, a * s + o, b * s + o, c * s + o, e * s + o, n, col)
