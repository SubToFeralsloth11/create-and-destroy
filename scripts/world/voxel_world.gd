class_name VoxelWorld
extends Node3D
## Streams the voxel city around a focus point. Near cells get full voxel
## chunks (generated + meshed on worker threads); everything else shows the
## far LOD. Edited cells are pinned and stay loaded at full detail.

const NEAR_R := 70.0          # metres: cells closer than this load full voxels
const FAR_KEEP := 94.0        # metres: unpinned cells further than this unload
const VERT_R := 28.0          # metres above the focus that load full voxels
const COLL_R := 56.0          # metres: chunks closer than this get collision
const CRITICAL_R := 14.0      # metres: collision built immediately, no budget
const CHUNK_M := Vox.CS * Vox.VS
const APPLY_BUDGET_MS := 4
var MAX_JOBS := maxi(OS.get_processor_count() - 1, 2) * 8   # queued tasks; the pool runs them on all cores

class Chunk:
	var key: Vector3i
	var data := PackedByteArray()
	var state := 0            # 0 new, 1 gen queued, 2 has data, 3 mesh queued
	var version := 0          # bumps on any change that needs a remesh (incl. neighbours)
	var dver := 0             # bumps only when this chunk's own voxel data changes
	var meshed_version := -1
	var dirty := false
	var want_mesh := false
	var urgent := false
	var mi: MeshInstance3D
	var faces := PackedVector3Array()
	var body: StaticBody3D
	var coll_dirty := false

class Cell:
	var idx := 0
	var far: MeshInstance3D
	var node: Node3D
	var active := false
	var pinned := false
	var layers := 0           # chunk layers requested (from the ground up)
	var shown := 0            # layers fully meshed and displayed (far LOD clipped below)
	var top_layers := 1
	var max_edit := -1
	var keys: Array[Vector3i] = []

var city: CityBuilder
var material: ShaderMaterial
var far_material: ShaderMaterial
var chunks := {}
var cells: Array[Cell] = []
var focus := Vector3.ZERO

var _mutex := Mutex.new()
var _results: Array = []
var _jobs := 0
var _gen_queue: Array[Vector3i] = []
var _gen_sorted := true
var _mesh_q := {}            # keys waiting to be meshed
var _far_queue: Array[int] = []
var _far_done := 0
var _tick := 0
var _bld_cells := {}         # cell index -> Array[int] building ids
var _clear_ops: Array = []   # [key, min, max, building_id]
var _tasks: Array[int] = []

# ---- structural support
signal island_broken(island: Dictionary)
var _sup_pending: Array = []     # [mn, mx, seeds]
var _sup_busy := false
var _sup_t := 0.0

func _add_task(c: Callable) -> void:
	_tasks.append(WorkerThreadPool.add_task(c, true))

func _reap_tasks() -> void:
	## Every pooled task must be waited on once; drop the finished ones.
	var keep: Array[int] = []
	for id in _tasks:
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
		else:
			keep.append(id)
	_tasks = keep

func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


var debug_spikes := "--bot" in OS.get_cmdline_user_args()

var stat_jobs := [0, 0, 0, 0]    # far, gen, mesh, edit jobs finished
var stat_us := [0, 0, 0, 0]      # summed worker time per kind

# ---------------------------------------------------------------- setup

func setup(b: CityBuilder) -> void:
	city = b
	material = ShaderMaterial.new()
	material.shader = load("res://scripts/world/chunk.gdshader")
	far_material = ShaderMaterial.new()
	far_material.shader = load("res://scripts/world/far.gdshader")
	cells.resize(Vox.CELLS * Vox.CELLS)
	for i in cells.size():
		var c := Cell.new()
		c.idx = i
		c.top_layers = clampi((city.cell_top[i] + Vox.CS - 1) / Vox.CS, 1, Vox.CY)
		c.node = Node3D.new()
		add_child(c.node)
		cells[i] = c
		_far_queue.append(i)
	for bl in city.buildings:
		var mn: Vector3i = bl.min
		var mx: Vector3i = bl.max
		for cz in range(mn.z >> 7, ((mx.z - 1) >> 7) + 1):
			for cx in range(mn.x >> 7, ((mx.x - 1) >> 7) + 1):
				var k := cx + cz * Vox.CELLS
				if not _bld_cells.has(k):
					_bld_cells[k] = []
				_bld_cells[k].append(bl.id)

func far_progress() -> float:
	return float(_far_done) / float(cells.size())

func near_progress() -> float:
	## Fraction of active cells whose requested layers are all displayed.
	var want := 0
	var ok := 0
	for c in cells:
		if c.active:
			want += 1
			if c.shown >= c.layers:
				ok += 1
	return 1.0 if want == 0 else float(ok) / want

func night(v: float) -> void:
	material.set_shader_parameter("night", v)
	far_material.set_shader_parameter("night", v)

func flash(v: float) -> void:
	material.set_shader_parameter("flash", v)
	far_material.set_shader_parameter("flash", v)

# ---------------------------------------------------------------- per frame

func _process(_dt: float) -> void:
	if not Prof.on:
		_p__process(_dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(_dt)
	Prof.add("world", Time.get_ticks_usec() - _t)

func _p__process(_dt: float) -> void:
	if city == null:
		return
	_tick += 1
	var t0 := Time.get_ticks_usec()
	if _tick % 10 == 1:
		_update_cells()
	var t1 := Time.get_ticks_usec()
	_dispatch()
	if _tick % 30 == 0:
		_reap_tasks()
	var t2 := Time.get_ticks_usec()
	_apply_results()
	var t3 := Time.get_ticks_usec()
	_process_clears()
	_support_tick()
	var t4 := Time.get_ticks_usec()
	if _tick % 3 == 0:
		_update_collision()
	var t5 := Time.get_ticks_usec()
	if _tick % 120 == 7:
		_cleanup()
	var t6 := Time.get_ticks_usec()
	if debug_spikes and t6 - t0 > 20000:
		print("WORLD SPIKE %d us: cells %d dispatch %d apply %d clears %d coll %d cleanup %d (meshq %d)" % [t6 - t0, t1 - t0, t2 - t1, t3 - t2, t4 - t3, t5 - t4, t6 - t5, _mesh_q.size()])

func _cell_dist(i: int) -> float:
	var cx := (i % Vox.CELLS) * Vox.CELL
	var cz := (i / Vox.CELLS) * Vox.CELL
	var fx := focus.x / Vox.VS
	var fz := focus.z / Vox.VS
	var dx := maxf(maxf(cx - fx, fx - (cx + Vox.CELL)), 0.0)
	var dz := maxf(maxf(cz - fz, fz - (cz + Vox.CELL)), 0.0)
	return sqrt(dx * dx + dz * dz) * Vox.VS

func _update_cells() -> void:
	var fc := Vector2i(int(focus.x / Vox.VS) >> 7, int(focus.z / Vox.VS) >> 7)
	var r := int(ceil(FAR_KEEP / (Vox.CELL * Vox.VS))) + 1
	for cz in range(maxi(fc.y - r, 0), mini(fc.y + r + 1, Vox.CELLS)):
		for cx in range(maxi(fc.x - r, 0), mini(fc.x + r + 1, Vox.CELLS)):
			var i := cx + cz * Vox.CELLS
			var d := _cell_dist(i)
			var c := cells[i]
			if not c.active and d < NEAR_R:
				_activate(c)
			elif c.active and not c.pinned and d > FAR_KEEP:
				_deactivate(c)
	# grow layers when the focus climbs, then check readiness
	for c in cells:
		if not c.active:
			continue
		var want := _desired_layers(c)
		if want > c.layers:
			_add_layers(c, want)
		if c.shown < c.layers:
			var all_ok := true
			for k in c.keys:
				var ch: Chunk = chunks.get(k)
				if ch == null or ch.meshed_version < 0:
					all_ok = false
					break
			if all_ok:
				c.shown = c.layers
				_refresh_cell_view(c)
	if not _gen_sorted:
		_sort_gen()

func _desired_layers(c: Cell) -> int:
	var want := ceili((focus.y + VERT_R) / CHUNK_M)
	return clampi(maxi(want, c.max_edit + 1), 1, c.top_layers)

func _refresh_cell_view(c: Cell) -> void:
	## Near chunks show below `shown` layers; the far LOD is clipped above that.
	for k in c.keys:
		var ch: Chunk = chunks.get(k)
		if ch and ch.mi:
			ch.mi.visible = k.y < c.shown
	if c.far:
		c.far.visible = c.shown < c.top_layers
		c.far.set_instance_shader_parameter("clip_y", c.shown * CHUNK_M - 0.01 if c.shown > 0 else -1000.0)

func _activate(c: Cell) -> void:
	c.active = true
	c.layers = 0
	c.shown = 0
	c.keys.clear()
	_add_layers(c, _desired_layers(c))

func _add_layers(c: Cell, to: int) -> void:
	var cx := c.idx % Vox.CELLS
	var cz := c.idx / Vox.CELLS
	for y in range(c.layers, to):
		for z in 4:
			for x in 4:
				var k := Vector3i(cx * 4 + x, y, cz * 4 + z)
				c.keys.append(k)
				var ch := _get_chunk(k)
				ch.want_mesh = true
				if ch.state == 0:
					_queue_gen(ch)
				elif ch.state == 2:
					_mesh_q[k] = true
	c.layers = to

func _deactivate(c: Cell) -> void:
	c.active = false
	for k in c.keys:
		_free_chunk(k)
	c.keys.clear()
	c.layers = 0
	c.shown = 0
	_refresh_cell_view(c)

func _free_chunk(k: Vector3i) -> void:
	var ch: Chunk = chunks.get(k)
	if ch == null:
		return
	if ch.mi:
		ch.mi.queue_free()
	if ch.body:
		ch.body.queue_free()
	if ch.state == 1 or ch.state == 3:
		# a job is in flight; keep the entry so the result can be dropped safely
		ch.want_mesh = false
		ch.mi = null
		ch.body = null
		ch.meshed_version = -1
		return
	chunks.erase(k)

func _get_chunk(k: Vector3i) -> Chunk:
	var ch: Chunk = chunks.get(k)
	if ch == null:
		ch = Chunk.new()
		ch.key = k
		chunks[k] = ch
	return ch

func _queue_gen(ch: Chunk) -> void:
	ch.state = 1
	_gen_queue.append(ch.key)
	_gen_sorted = false

func _sort_gen() -> void:
	## Farthest first, so pop_back() yields the nearest chunk.
	var fv := focus / CHUNK_M
	_gen_queue.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		return (Vector3(a) - fv).length_squared() > (Vector3(b) - fv).length_squared())
	_gen_sorted = true

# ---------------------------------------------------------------- jobs

func _dispatch() -> void:
	## Priority: edited chunks, then generation, then meshing (nearest first), then far LOD.
	if _jobs < MAX_JOBS and not _mesh_q.is_empty():
		var fv := focus / CHUNK_M
		var cands: Array[Chunk] = []
		var drop: Array[Vector3i] = []
		for k: Vector3i in _mesh_q:
			var ch: Chunk = chunks.get(k)
			if ch == null or not ch.want_mesh:
				drop.append(k)
			elif ch.state == 2:
				cands.append(ch)
		for k in drop:
			_mesh_q.erase(k)
		cands.sort_custom(func(a: Chunk, b: Chunk) -> bool:
			if a.urgent != b.urgent:
				return a.urgent
			return (Vector3(a.key) - fv).length_squared() < (Vector3(b.key) - fv).length_squared())
		var started := 0
		for ch in cands:
			if _jobs >= MAX_JOBS or (not ch.urgent and started >= 2 and not _gen_queue.is_empty()):
				break
			var nb := _neighbours(ch.key)
			if nb.is_empty():
				continue
			_mesh_q.erase(ch.key)
			ch.state = 3
			ch.dirty = false
			ch.urgent = false
			_jobs += 1
			started += 1
			_add_task(_job_mesh.bind(ch.key, ch.data, nb, ch.version))
	while _jobs < MAX_JOBS and not _gen_queue.is_empty():
		var k: Vector3i = _gen_queue.pop_back()
		var ch: Chunk = chunks.get(k)
		if ch == null or ch.state != 1:
			continue
		_jobs += 1
		_add_task(_job_gen.bind(k))
	while _jobs < MAX_JOBS and not _far_queue.is_empty():
		var i: int = _far_queue.pop_back()
		_jobs += 1
		_add_task(_job_far.bind(i))

const _DIRS := [Vector3i(-1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 1)]
static var _EMPTY := PackedByteArray()

func _neighbours(k: Vector3i) -> Array:
	## Neighbour data for meshing, or [] if some neighbour is still generating.
	var out := []
	for d: Vector3i in _DIRS:
		var n := k + d
		if n.y < 0:
			out.append(Mesher.SOLID_BELOW)
			continue
		if n.x < 0 or n.z < 0 or n.x >= Vox.CX or n.z >= Vox.CZ or n.y >= Vox.CY:
			out.append(_EMPTY)
			continue
		var ch: Chunk = chunks.get(n)
		if ch == null:
			var ci := (n.x >> 2) + (n.z >> 2) * Vox.CELLS
			if n.y * Vox.CS >= city.cell_top[ci]:
				out.append(_EMPTY)
				continue
			ch = _get_chunk(n)
			_queue_gen(ch)
			return []
		if ch.state == 0:
			_queue_gen(ch)
			return []
		if ch.state == 1:
			return []
		out.append(ch.data)
	return out

func _job_far(i: int) -> void:
	var t := Time.get_ticks_usec()
	var arr := FarLod.build_cell(city, i % Vox.CELLS, i / Vox.CELLS)
	if not arr.is_empty():
		arr.append(_array_mesh(arr))
	_mutex.lock()
	stat_us[0] += Time.get_ticks_usec() - t
	_results.append([0, i, arr])
	_mutex.unlock()

func _job_gen(k: Vector3i) -> void:
	var t := Time.get_ticks_usec()
	var d := Raster.gen_chunk(city, k.x, k.y, k.z)
	_mutex.lock()
	stat_us[1] += Time.get_ticks_usec() - t
	_results.append([1, k, d])
	_mutex.unlock()

func _job_mesh(k: Vector3i, data: PackedByteArray, nb: Array, version: int) -> void:
	var t := Time.get_ticks_usec()
	var arr := Mesher.build(data, nb, true)
	if not arr.is_empty():
		arr.append(_array_mesh(arr))   # index 5: ready-made mesh
	_mutex.lock()
	stat_us[2] += Time.get_ticks_usec() - t
	_results.append([2, k, arr, version])
	_mutex.unlock()

func _apply_results() -> void:
	var t0 := Time.get_ticks_msec()
	while true:
		_mutex.lock()
		var r: Array = _results.pop_front() if not _results.is_empty() else []
		_mutex.unlock()
		if r.is_empty():
			break
		if r[0] != 4:
			_jobs -= 1
			stat_jobs[r[0]] += 1
		match r[0]:
			0:
				_apply_far(r[1], r[2])
			1:
				var ch: Chunk = chunks.get(r[1])
				if ch != null and ch.state == 1:
					ch.data = r[2]
					ch.state = 2
					if ch.want_mesh:
						_mesh_q[ch.key] = true
			2:
				_apply_mesh(r[1], r[2], r[3])
			3:
				_apply_edit(r[1], r[2], r[3], r[4])
			4:
				_apply_support(r[1])
		if Time.get_ticks_msec() - t0 > APPLY_BUDGET_MS:
			break

func _apply_far(i: int, arr: Array) -> void:
	_far_done += 1
	if arr.is_empty():
		return
	var c := cells[i]
	var mi := MeshInstance3D.new()
	mi.mesh = arr[4]
	mi.material_override = far_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	c.far = mi
	_refresh_cell_view(c)

func _array_mesh(arr: Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = arr[0]
	a[Mesh.ARRAY_NORMAL] = arr[1]
	a[Mesh.ARRAY_COLOR] = arr[2]
	a[Mesh.ARRAY_INDEX] = arr[3]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _apply_mesh(k: Vector3i, arr: Array, version: int) -> void:
	var ch: Chunk = chunks.get(k)
	if ch == null:
		return
	if ch.state == 3:
		ch.state = 2
	if not ch.want_mesh:
		if ch.mi == null and ch.body == null and not _cell_of(k).pinned:
			chunks.erase(k)
		return
	if version != ch.version:
		ch.dirty = true
		ch.urgent = true
		_mesh_q[k] = true
	var cell := _cell_of(k)
	if arr.is_empty():
		if ch.mi:
			ch.mi.queue_free()
			ch.mi = null
		ch.faces = PackedVector3Array()
		_set_body(ch, false)
	else:
		if ch.mi == null:
			ch.mi = MeshInstance3D.new()
			ch.mi.material_override = material
			ch.mi.position = Vector3(k) * CHUNK_M
			ch.mi.visible = k.y < cell.shown
			cell.node.add_child(ch.mi)
		ch.mi.mesh = arr[5]
		ch.faces = arr[4]
		if ch.body:
			# near the player: rebuild collision now; further out: budgeted
			var d := (Vector3(k) * CHUNK_M + Vector3.ONE * CHUNK_M * 0.5).distance_to(focus)
			if d < CRITICAL_R + CHUNK_M:
				_set_body(ch, true)
			else:
				ch.coll_dirty = true
	ch.meshed_version = version

func _cell_of(k: Vector3i) -> Cell:
	return cells[(k.x >> 2) + (k.z >> 2) * Vox.CELLS]

# ---------------------------------------------------------------- collision

func _set_body(ch: Chunk, on: bool) -> void:
	if not on or ch.faces.is_empty():
		if ch.body:
			ch.body.queue_free()
			ch.body = null
		return
	if ch.body == null:
		ch.body = StaticBody3D.new()
		ch.body.collision_layer = 1
		ch.body.collision_mask = 0
		ch.body.position = Vector3(ch.key) * (Vox.CS * Vox.VS)
		var cs := CollisionShape3D.new()
		cs.shape = ConcavePolygonShape3D.new()
		ch.body.add_child(cs)
		add_child(ch.body)
	var shape: ConcavePolygonShape3D = ch.body.get_child(0).shape
	shape.set_faces(ch.faces)

func _update_collision() -> void:
	## Nearest chunks first. Anything within CRITICAL_R of the focus is built
	## immediately regardless of budget, so the player never outruns collision.
	var half := Vector3.ONE * (CHUNK_M * 0.5)
	var want: Array = []
	for ch: Chunk in chunks.values():
		if ch.faces.is_empty() and ch.body == null:
			continue
		var c := Vector3(ch.key) * CHUNK_M + half
		var d := maxf(Vector2(c.x - focus.x, c.z - focus.z).length() - CHUNK_M * 0.7, 0.0) + absf(c.y - focus.y) * 0.5
		if d < COLL_R and (ch.body == null or ch.coll_dirty) and not ch.faces.is_empty():
			want.append([d, ch])
		elif d > COLL_R + 24.0 and ch.body != null:
			_set_body(ch, false)
	if want.is_empty():
		return
	want.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var t0 := Time.get_ticks_msec()
	for w in want:
		if w[0] > CRITICAL_R and Time.get_ticks_msec() - t0 > 4:
			return
		w[1].coll_dirty = false
		_set_body(w[1], true)

func ensure_collision_now(p: Vector3, r: float) -> void:
	## Synchronously build collision around p (used when spawning / teleporting).
	for ch: Chunk in chunks.values():
		if ch.body == null and not ch.faces.is_empty():
			var c := Vector3(ch.key) * (Vox.CS * Vox.VS) + Vector3.ONE * 4.0
			if c.distance_to(p) < r:
				_set_body(ch, true)

func _cleanup() -> void:
	## Drops data-only chunks (made by rays and neighbour meshing) once far away,
	## so repeated long raycasts don't keep regenerating the same chunks.
	var dead: Array[Vector3i] = []
	for k: Vector3i in chunks:
		var ch: Chunk = chunks[k]
		if ch.want_mesh or ch.state == 1 or ch.state == 3 or ch.mi != null:
			continue
		var c := _cell_of(k)
		if c.pinned or c.active:
			continue
		if (Vector3(k) * CHUNK_M - focus).length() < 320.0:
			continue
		dead.append(k)
	for k in dead:
		chunks.erase(k)

# ---------------------------------------------------------------- voxel access

func _data_for(k: Vector3i, create: bool) -> Chunk:
	## Chunk with generated data (synchronously generated if needed).
	if k.x < 0 or k.y < 0 or k.z < 0 or k.x >= Vox.CX or k.y >= Vox.CY or k.z >= Vox.CZ:
		return null
	var ch: Chunk = chunks.get(k)
	if ch == null:
		var ci := (k.x >> 2) + (k.z >> 2) * Vox.CELLS
		if not create and k.y * Vox.CS >= city.cell_top[ci]:
			return null
		ch = _get_chunk(k)
	if ch.state < 2 or ch.state == 1:
		ch.data = Raster.gen_chunk(city, k.x, k.y, k.z)
		ch.state = 2
	return ch

func get_voxel(x: int, y: int, z: int) -> int:
	if y < 0:
		return Pal.BEDROCK
	if x < 0 or z < 0 or x >= Vox.WX or z >= Vox.WZ or y >= Vox.WY:
		return 0
	var ch := _data_for(Vector3i(x >> 5, y >> 5, z >> 5), false)
	if ch == null or ch.data.is_empty():
		return 0
	return ch.data[(x & 31) | ((z & 31) << 5) | ((y & 31) << 10)]

func is_solid_at(p: Vector3) -> bool:
	return get_voxel(floori(p.x / Vox.VS), floori(p.y / Vox.VS), floori(p.z / Vox.VS)) != 0

func set_voxel(x: int, y: int, z: int, c: int) -> bool:
	if x < 0 or z < 0 or y < 1 or x >= Vox.WX or z >= Vox.WZ or y >= Vox.WY:
		return false
	var k := Vector3i(x >> 5, y >> 5, z >> 5)
	var ch := _data_for(k, true)
	if ch.data.is_empty():
		if c == 0:
			return false
		ch.data.resize(Vox.CS3)
	var i := (x & 31) | ((z & 31) << 5) | ((y & 31) << 10)
	if ch.data[i] == c:
		return false
	ch.data[i] = c
	_touched(k, Vector3i(x & 31, y & 31, z & 31))
	return true

func _touched(k: Vector3i, local: Vector3i) -> void:
	_bump_data(k)
	_mark_dirty(k)
	if local.x == 0: _mark_dirty(k + Vector3i(-1, 0, 0))
	if local.x == 31: _mark_dirty(k + Vector3i(1, 0, 0))
	if local.y == 0: _mark_dirty(k + Vector3i(0, -1, 0))
	if local.y == 31: _mark_dirty(k + Vector3i(0, 1, 0))
	if local.z == 0: _mark_dirty(k + Vector3i(0, 0, -1))
	if local.z == 31: _mark_dirty(k + Vector3i(0, 0, 1))

func _mark_dirty(k: Vector3i) -> void:
	var ch: Chunk = chunks.get(k)
	if ch == null:
		return
	ch.version += 1
	ch.dirty = true
	ch.urgent = true
	var c := _cell_of(k)
	c.pinned = true
	if k.y > c.max_edit:
		c.max_edit = k.y
		c.top_layers = maxi(c.top_layers, k.y + 1)
	if not c.active:
		_activate(c)
	elif k.y >= c.layers:
		_add_layers(c, k.y + 1)
	if ch.want_mesh:
		_mesh_q[k] = true

# ---------------------------------------------------------------- destruction

func buildings_near(mn: Vector3i, mx: Vector3i) -> Array[int]:
	var out: Array[int] = []
	for cz in range(maxi(mn.z >> 7, 0), mini((mx.z >> 7) + 1, Vox.CELLS)):
		for cx in range(maxi(mn.x >> 7, 0), mini((mx.x >> 7) + 1, Vox.CELLS)):
			for id: int in _bld_cells.get(cx + cz * Vox.CELLS, []):
				if out.has(id):
					continue
				var b: Dictionary = city.buildings[id - 1]
				var bmn: Vector3i = b.min
				var bmx: Vector3i = b.max
				if bmx.x > mn.x and bmn.x <= mx.x and bmx.y > mn.y and bmn.y <= mx.y and bmx.z > mn.z and bmn.z <= mx.z:
					out.append(id)
	return out

func carve_sphere(center: Vector3, radius: float, max_samples := 80, scorch := false) -> Dictionary:
	## Removes voxels in a sphere (radius in metres, scaled per material strength).
	## Returns {removed, glass, samples: [[Vector3, Color]], buildings: {id: [total, base]}}
	var cv := center / Vox.VS
	var r := radius / Vox.VS
	var rr := r * 1.5 # glass reaches further
	var mn := Vector3i(floori(cv.x - rr), maxi(floori(cv.y - rr), 1), floori(cv.z - rr))
	var mx := Vector3i(ceili(cv.x + rr), ceili(cv.y + rr), ceili(cv.z + rr))
	var blds := buildings_near(mn, mx)
	var bstats := {}
	var removed := 0
	var glass := 0
	var ground := 0
	var samples := []
	var strength := Pal.STRENGTH
	var srgb := Pal.SRGB
	var vol := (2 * rr) * (2 * rr) * (2 * rr)
	var every := maxi(int(vol * 0.5 / max_samples), 1)
	for ky in range(mn.y >> 5, (mx.y >> 5) + 1):
		for kz in range(mn.z >> 5, (mx.z >> 5) + 1):
			for kx in range(mn.x >> 5, (mx.x >> 5) + 1):
				var k := Vector3i(kx, ky, kz)
				var ch := _data_for(k, false)
				if ch == null or ch.data.is_empty():
					continue
				var data := ch.data
				var changed := false
				var lo := Vector3i(99, 99, 99)
				var hi := Vector3i(-1, -1, -1)
				var bx := kx << 5
				var by := ky << 5
				var bz := kz << 5
				for y in range(maxi(mn.y, by), mini(mx.y, by + 32)):
					var dy := y + 0.5 - cv.y
					for z in range(maxi(mn.z, bz), mini(mx.z, bz + 32)):
						var dz := z + 0.5 - cv.z
						var dyz := dy * dy + dz * dz
						if dyz > rr * rr:
							continue
						var row := ((y - by) << 10) | ((z - bz) << 5)
						for x in range(maxi(mn.x, bx), mini(mx.x, bx + 32)):
							var i := row | (x - bx)
							var v := data[i]
							if v == 0:
								continue
							var dx := x + 0.5 - cv.x
							var lim := r * strength[v]
							var d2 := dx * dx + dyz
							if d2 > lim * lim:
								# blackened rim around the hole
								if scorch and d2 < lim * lim * 1.7 and v != Pal.BEDROCK and v != Pal.CHARCOAL and v != Pal.BLACK and not Pal.is_glass(v) and (Vox.h3(x, y, z) & 3) != 0:
									data[i] = Pal.CHARCOAL if (Vox.h3(z, x, y) & 1) == 0 else Pal.BLACK
									changed = true
									var sx := x - bx
									var sy := y - by
									var sz := z - bz
									lo = Vector3i(mini(lo.x, sx), mini(lo.y, sy), mini(lo.z, sz))
									hi = Vector3i(maxi(hi.x, sx), maxi(hi.y, sy), maxi(hi.z, sz))
								continue
							data[i] = 0
							changed = true
							var lx := x - bx
							var ly := y - by
							var lz := z - bz
							if lx < lo.x: lo.x = lx
							if lx > hi.x: hi.x = lx
							if ly < lo.y: lo.y = ly
							if ly > hi.y: hi.y = ly
							if lz < lo.z: lo.z = lz
							if lz > hi.z: hi.z = lz
							removed += 1
							if Pal.is_glass(v):
								glass += 1
							elif v <= Pal.SEABED:
								ground += 1
							if removed % every == 0 and samples.size() < max_samples:
								samples.append([Vector3(x + 0.5, y + 0.5, z + 0.5) * Vox.VS, srgb[v]])
							for id in blds:
								var b: Dictionary = city.buildings[id - 1]
								var bmn: Vector3i = b.min
								var bmx: Vector3i = b.max
								if x >= bmn.x and x < bmx.x and y >= bmn.y and y < bmx.y and z >= bmn.z and z < bmx.z:
									var st: Array = bstats.get(id, [0, 0])
									st[0] += 1
									if y < bmn.y + 16:
										st[1] += 1
									bstats[id] = st
									break
				if changed:
					ch.data = data
					_touched_range(k, lo, hi)
	return {"removed": removed, "glass": glass, "ground": ground, "samples": samples, "buildings": bstats}

func _bump_data(k: Vector3i) -> void:
	var ch: Chunk = chunks.get(k)
	if ch:
		ch.dver += 1

func _touched_range(k: Vector3i, lo: Vector3i, hi: Vector3i) -> void:
	## Remesh k, plus only the neighbours whose shared face actually changed.
	_bump_data(k)
	_mark_dirty(k)
	if lo.x == 0: _mark_dirty(k + Vector3i(-1, 0, 0))
	if hi.x == 31: _mark_dirty(k + Vector3i(1, 0, 0))
	if lo.y == 0: _mark_dirty(k + Vector3i(0, -1, 0))
	if hi.y == 31: _mark_dirty(k + Vector3i(0, 1, 0))
	if lo.z == 0: _mark_dirty(k + Vector3i(0, 0, -1))
	if hi.z == 31: _mark_dirty(k + Vector3i(0, 0, 1))

func _touched_box(k: Vector3i) -> void:
	_bump_data(k)
	_mark_dirty(k)
	for d: Vector3i in _DIRS:
		_mark_dirty(k + d)

func fill_sphere(center: Vector3, radius: float, c: int) -> void:
	## Creator tool: add a ball of voxels.
	var cv := center / Vox.VS
	var r := radius / Vox.VS
	for y in range(floori(cv.y - r), ceili(cv.y + r)):
		for z in range(floori(cv.z - r), ceili(cv.z + r)):
			for x in range(floori(cv.x - r), ceili(cv.x + r)):
				var d := Vector3(x + 0.5, y + 0.5, z + 0.5) - cv
				if d.length_squared() <= r * r and get_voxel(x, y, z) == 0:
					set_voxel(x, y, z, c)

func stamp(shape: int, fill: int, x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2 := 0, param := 0) -> void:
	## Rasterise one prim straight into the live world (rubble, player builds).
	var x1 := mini(x + w, Vox.WX)
	var y1 := mini(y + h, Vox.WY)
	var z1 := mini(z + d, Vox.WZ)
	x = maxi(x, 0); y = maxi(y, 1); z = maxi(z, 0)
	for ky in range(y >> 5, ((y1 - 1) >> 5) + 1):
		for kz in range(z >> 5, ((z1 - 1) >> 5) + 1):
			for kx in range(x >> 5, ((x1 - 1) >> 5) + 1):
				var k := Vector3i(kx, ky, kz)
				var ch := _data_for(k, true)
				if ch == null:
					continue
				if ch.data.is_empty():
					if fill == Vox.F_AIR:
						continue
					ch.data.resize(Vox.CS3)
				var data := ch.data
				Raster._raster(data, kx << 5, ky << 5, kz << 5, x, y, z, x1, y1, z1, shape, fill, c, c2, param)
				ch.data = data
				_touched_box(k)

func stamp_async(shape: int, fill: int, x: int, y: int, z: int, w: int, h: int, d: int, c: int, c2 := 0, param := 0) -> void:
	## Like stamp(), but one chunk per op, spread over frames with the clears.
	var x1 := mini(x + w, Vox.WX)
	var y1 := mini(y + h, Vox.WY)
	var z1 := mini(z + d, Vox.WZ)
	x = maxi(x, 0); y = maxi(y, 1); z = maxi(z, 0)
	for ky in range(y >> 5, ((y1 - 1) >> 5) + 1):
		for kz in range(z >> 5, ((z1 - 1) >> 5) + 1):
			for kx in range(x >> 5, ((x1 - 1) >> 5) + 1):
				_clear_ops.append(["stamp", Vector3i(kx, ky, kz), [x, y, z, x1, y1, z1, shape, fill, c, c2, param]])

func _process_clears() -> void:
	## Rubble / falling-block stamps run on worker threads, one chunk per job.
	var started := 0
	while not _clear_ops.is_empty() and _jobs < MAX_JOBS and started < 12:
		var op: Array = _clear_ops.pop_front()
		var k: Vector3i = op[1]
		var ch := _data_for(k, true)
		if ch == null:
			continue
		_jobs += 1
		started += 1
		_add_task(_job_edit.bind(op, k, ch.data, ch.dver))

func _job_edit(op: Array, k: Vector3i, src: PackedByteArray, version: int) -> void:
	var data := src.duplicate()   # packed arrays are shared by reference; never write the live chunk here
	if data.is_empty():
		data.resize(Vox.CS3)
	var a: Array = op[2]
	Raster._raster(data, k.x << 5, k.y << 5, k.z << 5, a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10])
	_mutex.lock()
	_results.append([3, k, data, version, op])
	_mutex.unlock()

func _apply_edit(k: Vector3i, data: PackedByteArray, version: int, op: Array) -> void:
	if not data.is_empty() and data.size() != Vox.CS3:
		push_error("edit produced %d bytes for %s op %s" % [data.size(), k, str(op.slice(0, 1))])
		data = PackedByteArray()
	var ch: Chunk = chunks.get(k)
	if ch == null:
		return
	if ch.dver != version:
		# edited meanwhile: redo on top of the fresh data
		_clear_ops.push_front(op)
		return
	ch.data = data
	_touched_box(k)

# ---------------------------------------------------------------- queries

func raycast(origin: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	## Voxel DDA. Returns {hit, voxel: Vector3i, normal: Vector3i, point, dist, color}.
	dir = dir.normalized()
	var p := origin / Vox.VS
	var v := Vector3i(floori(p.x), floori(p.y), floori(p.z))
	var step := Vector3i(signi(int(signf(dir.x))), signi(int(signf(dir.y))), signi(int(signf(dir.z))))
	var inv := Vector3(1.0 / dir.x if dir.x != 0 else INF, 1.0 / dir.y if dir.y != 0 else INF, 1.0 / dir.z if dir.z != 0 else INF)
	var tmax := Vector3(
		((v.x + (1 if step.x > 0 else 0)) - p.x) * inv.x if dir.x != 0 else INF,
		((v.y + (1 if step.y > 0 else 0)) - p.y) * inv.y if dir.y != 0 else INF,
		((v.z + (1 if step.z > 0 else 0)) - p.z) * inv.z if dir.z != 0 else INF)
	var tdelta := Vector3(absf(inv.x), absf(inv.y), absf(inv.z))
	var maxv := max_dist / Vox.VS
	var t := 0.0
	var n := Vector3i.ZERO
	while t <= maxv:
		if v.y < 0:
			return {"hit": true, "voxel": v, "normal": n, "point": (p + dir * t) * Vox.VS, "dist": t * Vox.VS, "color": Pal.BEDROCK}
		if v.y < Vox.WY:
			var c := get_voxel(v.x, v.y, v.z)
			if c != 0:
				return {"hit": true, "voxel": v, "normal": n, "point": (p + dir * t) * Vox.VS, "dist": t * Vox.VS, "color": c}
		elif dir.y >= 0:
			break
		if tmax.x < tmax.y and tmax.x < tmax.z:
			t = tmax.x; tmax.x += tdelta.x; v.x += step.x; n = Vector3i(-step.x, 0, 0)
		elif tmax.y < tmax.z:
			t = tmax.y; tmax.y += tdelta.y; v.y += step.y; n = Vector3i(0, -step.y, 0)
		else:
			t = tmax.z; tmax.z += tdelta.z; v.z += step.z; n = Vector3i(0, 0, -step.z)
	return {"hit": false}

func surface_fix(p: Vector3, feet_up := 0.25) -> float:
	## If p is buried inside voxels, returns the y (metres) of the surface above
	## it; otherwise returns NAN. Used as a safety net against falling through.
	if not is_solid_at(p + Vector3(0, feet_up, 0)):
		return NAN
	var vx := floori(p.x / Vox.VS)
	var vz := floori(p.z / Vox.VS)
	var vy := floori((p.y + feet_up) / Vox.VS)
	for i in 48:
		if get_voxel(vx, vy + i, vz) == 0 and get_voxel(vx, vy + i + 1, vz) == 0:
			return (vy + i) * Vox.VS
	return NAN

func ground_y(x: float, z: float, from_y: float) -> float:
	## Height (metres) of the first solid surface at or below from_y.
	var vx := floori(x / Vox.VS)
	var vz := floori(z / Vox.VS)
	var vy := mini(floori(from_y / Vox.VS), Vox.WY - 1)
	while vy >= 0:
		if get_voxel(vx, vy, vz) != 0:
			return (vy + 1) * Vox.VS
		vy -= 1
	return 0.0

func in_water(p: Vector3) -> bool:
	return p.x / Vox.VS >= city.water_x and p.y < Vox.WATER_Y * Vox.VS

# ---------------------------------------------------------------- structural support

func column_top(mn: Vector3i, mx: Vector3i) -> int:
	## Highest voxel y that may be solid over the xz area (city prims + edits).
	var top := 0
	for cz in range(maxi(mn.z >> 7, 0), mini(((mx.z - 1) >> 7) + 1, Vox.CELLS)):
		for cx in range(maxi(mn.x >> 7, 0), mini(((mx.x - 1) >> 7) + 1, Vox.CELLS)):
			var c := cells[cx + cz * Vox.CELLS]
			top = maxi(top, maxi(city.cell_top[c.idx], (c.max_edit + 1) * Vox.CS))
	return mini(top, Vox.WY)

func request_support(mn: Vector3i, mx: Vector3i, seeds: PackedInt32Array) -> void:
	## Queue a support check of region [mn, mx) starting from the seed voxels.
	mn = Vector3i(maxi(mn.x, 0), maxi(mn.y, 1), maxi(mn.z, 0))
	mx = Vector3i(mini(mx.x, Vox.WX), mini(mx.y, Vox.WY), mini(mx.z, Vox.WZ))
	if mx.x <= mn.x or mx.y <= mn.y or mx.z <= mn.z or seeds.is_empty():
		return
	# merge with an overlapping pending request
	for p in _sup_pending:
		var a: Vector3i = p[0]
		var b: Vector3i = p[1]
		if a.x < mx.x and mn.x < b.x and a.y < mx.y and mn.y < b.y and a.z < mx.z and mn.z < b.z:
			p[0] = Vector3i(mini(a.x, mn.x), mini(a.y, mn.y), mini(a.z, mn.z))
			p[1] = Vector3i(maxi(b.x, mx.x), maxi(b.y, mx.y), maxi(b.z, mx.z))
			if p[2].size() < 600:
				p[2].append_array(seeds)
			return
	_sup_pending.append([mn, mx, seeds])

func _support_tick() -> void:
	_sup_t -= get_process_delta_time()
	if _sup_busy or _sup_pending.is_empty() or _sup_t > 0.0:
		return
	_sup_t = 0.15
	var p: Array = _sup_pending.pop_front()
	var mn: Vector3i = p[0]
	var mx: Vector3i = p[1]
	var chunks_in := {}
	var dvers := {}
	for ky in range(mn.y >> 5, ((mx.y - 1) >> 5) + 1):
		for kz in range(mn.z >> 5, ((mx.z - 1) >> 5) + 1):
			for kx in range(mn.x >> 5, ((mx.x - 1) >> 5) + 1):
				var k := Vector3i(kx, ky, kz)
				var ch: Chunk = chunks.get(k)
				if ch != null and ch.state >= 2:
					chunks_in[k] = ch.data
					dvers[k] = ch.dver
				else:
					dvers[k] = -1
	_sup_busy = true
	var job := {"mn": mn, "mx": mx, "seeds": p[2], "chunks": chunks_in, "city": city}
	_add_task(func():
		var t0 := Time.get_ticks_msec()
		var r := Support.run(job)
		r["ms"] = Time.get_ticks_msec() - t0
		r["dvers"] = dvers
		r["req"] = p
		_mutex.lock()
		_results.append([4, r])
		_mutex.unlock())

func _apply_support(r: Dictionary) -> void:
	_sup_busy = false
	if debug_spikes:
		print("SUPPORT %d ms, region %s, islands %s" % [r.ms, str(r.req[1] - r.req[0]), str(r.islands.map(func(i): return [i.count, i.min]))])
	var out: Dictionary = r.chunks
	if out.is_empty():
		return
	var dvers: Dictionary = r.dvers
	# the world changed under the job: check again with fresh data
	for k: Vector3i in out:
		var ch: Chunk = chunks.get(k)
		var was: int = dvers.get(k, -1)
		if (ch != null and ch.state >= 2 and ch.dver != was and not (was == -1 and ch.dver == 0)):
			var req: Array = r.req
			if debug_spikes:
				print("SUPPORT stale: chunk %s dver %d was %d state %d" % [k, ch.dver, was, ch.state])
			request_support(req[0], req[1], req[2])
			return
	for k: Vector3i in out:
		var ch := _get_chunk(k)
		ch.data = out[k]
		if ch.state != 3:
			ch.state = 2
		ch.want_mesh = _cell_of(k).active
		_touched_box(k)
	if debug_spikes:
		var nz := 0
		for k: Vector3i in out:
			nz += out[k].count(0)
		print("SUPPORT applied %d chunks, zero voxels now %d" % [out.size(), nz])
	for isl in r.islands:
		island_broken.emit(isl)
