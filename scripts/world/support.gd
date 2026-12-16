class_name Support
## Structural support. After damage, flood-fills the solid voxels around the
## hole; any connected group that no longer reaches the ground (y < Vox.WALK)
## or the edge of the checked region is "unsupported" and breaks off.
##
## Runs entirely on a worker thread against a snapshot of chunk arrays.

const CAP := 700000          # bigger groups are treated as supported
const EXACT_MAX := 6000      # islands up to this size keep their exact voxels when they land

## job: {mn, mx (region, voxels), seeds: PackedInt32Array xyz triples,
##       chunks: {Vector3i: PackedByteArray}, dvers: {Vector3i: int}, city}
## returns {islands: [ {count, min, max, mesh_arrays, res, bottom: PackedVector3Array,
##          voxels: PackedInt32Array (xyzc, only if small), colors: PackedInt32Array} ],
##          chunks: {Vector3i: PackedByteArray modified}, dvers}
static func run(job: Dictionary) -> Dictionary:
	var mn: Vector3i = job.mn
	var mx: Vector3i = job.mx
	var city: CityBuilder = job.city
	var given: Dictionary = job.chunks
	# chunk table covering the region (generate missing chunks from the city prims)
	var k0 := Vector3i(mn.x >> 5, mn.y >> 5, mn.z >> 5)
	var k1 := Vector3i((mx.x - 1) >> 5, (mx.y - 1) >> 5, (mx.z - 1) >> 5)
	var kd := k1 - k0 + Vector3i.ONE
	var table: Array[PackedByteArray] = []
	table.resize(kd.x * kd.y * kd.z)
	var generated := {}
	for ky in kd.y:
		for kz in kd.z:
			for kx in kd.x:
				var k := k0 + Vector3i(kx, ky, kz)
				var d: PackedByteArray
				if given.has(k):
					d = given[k]
				else:
					d = Raster.gen_chunk(city, k.x, k.y, k.z)
					generated[k] = true
				table[kx + kz * kd.x + ky * kd.x * kd.z] = d
	var sx := mx.x - mn.x
	var sy := mx.y - mn.y
	var sz := mx.z - mn.z
	var visited := PackedByteArray()
	visited.resize(sx * sy * sz)
	var seeds: PackedInt32Array = job.seeds
	var islands: Array = []
	var stack := PackedInt32Array()
	var comp := PackedInt32Array()
	for si in range(0, seeds.size(), 3):
		var x0 := seeds[si] - mn.x
		var y0 := seeds[si + 1] - mn.y
		var z0 := seeds[si + 2] - mn.z
		if x0 < 0 or y0 < 0 or z0 < 0 or x0 >= sx or y0 >= sy or z0 >= sz:
			continue
		var vi0 := x0 + z0 * sx + y0 * sx * sz
		if visited[vi0] != 0 or _vox(table, kd, k0, x0 + mn.x, y0 + mn.y, z0 + mn.z) == 0:
			continue
		# flood fill one component
		stack.resize(0)
		comp = PackedInt32Array()   # fresh array: islands keep a reference to theirs
		stack.append(vi0)
		visited[vi0] = 1
		var supported := false
		while not stack.is_empty():
			var vi := stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			comp.append(vi)
			if comp.size() > CAP:
				supported = true
				break
			var ly := vi / (sx * sz)
			var rem := vi - ly * sx * sz
			var lz := rem / sx
			var lx := rem - lz * sx
			var wy := ly + mn.y
			if wy < Vox.WALK:
				supported = true
				break
			if lx == 0 or lz == 0 or ly == 0 or lx == sx - 1 or lz == sz - 1 or ly == sy - 1:
				supported = true   # touches the edge of the region: attached to something outside
				break
			for n in 6:
				var nx := lx
				var ny := ly
				var nz := lz
				match n:
					0: nx -= 1
					1: nx += 1
					2: ny -= 1
					3: ny += 1
					4: nz -= 1
					_: nz += 1
				if nx < 0 or ny < 0 or nz < 0 or nx >= sx or ny >= sy or nz >= sz:
					continue
				var ni := nx + nz * sx + ny * sx * sz
				if visited[ni] != 0:
					continue
				if _vox(table, kd, k0, nx + mn.x, ny + mn.y, nz + mn.z) == 0:
					continue
				visited[ni] = 1
				stack.append(ni)
		if supported:
			# mark the rest of this component reachable as supported: let remaining
			# stack entries stay visited so other seeds in it are skipped
			for vi in stack:
				visited[vi] = 2
			continue
		islands.append(_island(comp, table, kd, k0, mn, sx, sz))
	# remove island voxels from copies of the affected chunks
	var out := {}
	for isl in islands:
		var cells: PackedInt32Array = isl._cells
		for vi in cells:
			var ly := vi / (sx * sz)
			var rem := vi - ly * sx * sz
			var lz := rem / sx
			var lx := rem - lz * sx
			var w := Vector3i(lx + mn.x, ly + mn.y, lz + mn.z)
			var k := Vector3i(w.x >> 5, w.y >> 5, w.z >> 5)
			if not out.has(k):
				var ti := (k.x - k0.x) + (k.z - k0.z) * kd.x + (k.y - k0.y) * kd.x * kd.z
				out[k] = table[ti].duplicate()
			var arr: PackedByteArray = out[k]
			arr[(w.x & 31) | ((w.z & 31) << 5) | ((w.y & 31) << 10)] = 0
			out[k] = arr
		isl.erase("_cells")
	return {"islands": islands, "chunks": out, "generated": generated}

static func _vox(table: Array[PackedByteArray], kd: Vector3i, k0: Vector3i, x: int, y: int, z: int) -> int:
	var kx := (x >> 5) - k0.x
	var ky := (y >> 5) - k0.y
	var kz := (z >> 5) - k0.z
	var d := table[kx + kz * kd.x + ky * kd.x * kd.z]
	if d.is_empty():
		return 0
	return d[(x & 31) | ((z & 31) << 5) | ((y & 31) << 10)]

static func _island(comp: PackedInt32Array, table: Array[PackedByteArray], kd: Vector3i, k0: Vector3i,
		mn: Vector3i, sx: int, sz: int) -> Dictionary:
	var lo := Vector3i(1 << 30, 1 << 30, 1 << 30)
	var hi := Vector3i(-1, -1, -1)
	var n := comp.size()
	for vi in comp:
		var ly := vi / (sx * sz)
		var rem := vi - ly * sx * sz
		var lz := rem / sx
		var lx := rem - lz * sx
		lo = Vector3i(mini(lo.x, lx), mini(lo.y, ly), mini(lo.z, lz))
		hi = Vector3i(maxi(hi.x, lx), maxi(hi.y, ly), maxi(hi.z, lz))
	var wlo := lo + mn
	var whi := hi + mn + Vector3i.ONE
	# resolution: 1 voxel for small pieces, 4-voxel bricks for big ones
	var res := 1 if n <= 120000 else 4
	var gs := Vector3i((whi.x - wlo.x + res - 1) / res, (whi.y - wlo.y + res - 1) / res, (whi.z - wlo.z + res - 1) / res)
	var grid := PackedByteArray()
	grid.resize(gs.x * gs.y * gs.z)
	var bottom := {}           # column -> lowest voxel y
	var voxels := PackedInt32Array()
	var colors := {}
	for vi in comp:
		var ly := vi / (sx * sz)
		var rem := vi - ly * sx * sz
		var lz := rem / sx
		var lx := rem - lz * sx
		var w := Vector3i(lx, ly, lz) + mn
		var c := _vox(table, kd, k0, w.x, w.y, w.z)
		var g := (w - wlo) / res
		var gi := g.x + g.z * gs.x + g.y * gs.x * gs.z
		if grid[gi] == 0:
			grid[gi] = c
		var col := (w.x - wlo.x) / 2 + ((w.z - wlo.z) / 2) * 4096
		if not bottom.has(col) or w.y < bottom[col]:
			bottom[col] = w.y
		if n <= EXACT_MAX:
			voxels.append_array([w.x, w.y, w.z, c])
		if colors.size() < 8:
			colors[c] = true
	# contact samples: lowest voxel of up to ~96 columns
	var keys := bottom.keys()
	var step := maxi(keys.size() / 96, 1)
	var samples := PackedVector3Array()
	for i in range(0, keys.size(), step):
		var col: int = keys[i]
		var cx := (col % 4096) * 2 + wlo.x
		var cz := (col / 4096) * 2 + wlo.z
		samples.append(Vector3(cx - wlo.x + 0.5, bottom[col] - wlo.y, cz - wlo.z + 0.5) * Vox.VS)
	return {"count": n, "min": wlo, "max": whi, "res": res, "mesh": _mesh_grid(grid, gs, res),
		"bottom": samples, "voxels": voxels, "colors": PackedInt32Array(colors.keys()), "_cells": comp}

static func _mesh_grid(grid: PackedByteArray, gs: Vector3i, res: int) -> Array:
	## Meshes a dense grid in 32^3 tiles with the chunk mesher; returns surface arrays.
	var tn := Vector3i((gs.x + 31) / 32, (gs.y + 31) / 32, (gs.z + 31) / 32)
	var tiles := {}
	for ty in tn.y:
		for tz in tn.z:
			for tx in tn.x:
				var t := PackedByteArray()
				var any := false
				for y in 32:
					var gy := ty * 32 + y
					if gy >= gs.y:
						break
					for z in 32:
						var gz := tz * 32 + z
						if gz >= gs.z:
							break
						var row := gz * gs.x + gy * gs.x * gs.z
						for x in 32:
							var gx := tx * 32 + x
							if gx >= gs.x:
								break
							var v := grid[row + gx]
							if v != 0:
								if not any:
									t.resize(Vox.CS3)
									any = true
								t[x | (z << 5) | (y << 10)] = v
				if any:
					tiles[Vector3i(tx, ty, tz)] = t
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var empty := PackedByteArray()
	const DIRS := [Vector3i(-1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 1)]
	for tk: Vector3i in tiles:
		var nb := []
		for d: Vector3i in DIRS:
			nb.append(tiles.get(tk + d, empty))
		var arr := Mesher.build(tiles[tk], nb, false)
		if arr.is_empty():
			continue
		var off := Vector3(tk) * 32.0 * Vox.VS * res
		var base := verts.size()
		var v: PackedVector3Array = arr[0]
		for i in v.size():
			v[i] = v[i] * res + off
		verts.append_array(v)
		norms.append_array(arr[1])
		cols.append_array(arr[2])
		var ii: PackedInt32Array = arr[3]
		for i in ii.size():
			ii[i] += base
		idx.append_array(ii)
	if verts.is_empty():
		return []
	return [verts, norms, cols, idx]
