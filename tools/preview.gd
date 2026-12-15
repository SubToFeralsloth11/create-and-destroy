extends SceneTree
## Headless city preview. Run through gt:
##   gt godot <project> --timeout 180 -- --script res://tools/preview.gd -- <args>
## Args (after the second --):
##   --landmark <name> [n]     n-th block holding that landmark (default 0)
##   --block <index>           block by index into b.blocks
##   --district <name> [n]     n-th plain (non-landmark) block of a district
##   --airport | --harbor      the airport / harbour rectangle
##   --rect x z w d            any region in voxels
##   --scale <px per voxel>    output scale (default: fit ~1400 px)
##   --name <file stem>        output file stem (default derived from the args)
##   --stats                   only print generation stats
## Writes /tmp/cad_preview/<stem>_top.png, _south.png, _east.png.

const OUT := "/tmp/cad_preview"
const MARGIN := 12

func _initialize() -> void:
	_run()
	quit()

func _process(_delta: float) -> bool:
	return true # if _run() aborted on a script error we still exit

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_usec()
	var b := CityLayout.generate(1234)
	var gen_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var counts := {}
	for s in b.spawns:
		counts[s.type] = counts.get(s.type, 0) + 1
	print("generation: %.0f ms, prims: %d, buildings: %d, blocks: %d" % [gen_ms, b.count, b.buildings.size(), b.blocks.size()])
	print("spawns: ", counts)
	var dist := {}
	for blk in b.blocks:
		var k: String = blk.landmark if blk.landmark != "" else blk.district
		dist[k] = dist.get(k, 0) + 1
	print("blocks: ", dist)
	print("player_spawn: ", b.player_spawn)
	if args.has("--stats") or args.is_empty():
		return
	var region := Rect2i()
	var stem := ""
	var scale := 0
	var jobs := []
	var i := 0
	while i < args.size():
		var a: String = args[i]
		match a:
			"--landmark":
				var nm: String = args[i + 1]
				var n := 0
				if i + 2 < args.size() and args[i + 2].is_valid_int():
					n = args[i + 2].to_int()
					i += 1
				var k := 0
				for blk in b.blocks:
					if blk.landmark == nm:
						if k == n:
							region = blk.rect
						k += 1
				stem = "%s_%d" % [nm, n] if n > 0 else nm
				jobs.append([region, stem])
				i += 1
			"--block":
				var bi: int = args[i + 1].to_int()
				region = b.blocks[bi].rect
				stem = "block_%d_%s" % [bi, b.blocks[bi].district]
				jobs.append([region, stem])
				i += 1
			"--district":
				var dn: String = args[i + 1]
				region = Rect2i()
				var n := 0
				if i + 2 < args.size() and args[i + 2].is_valid_int():
					n = args[i + 2].to_int()
					i += 1
				var k := 0
				for bi in b.blocks.size():
					var blk: Dictionary = b.blocks[bi]
					if blk.district == dn and blk.landmark == "":
						if k == n:
							region = blk.rect
							stem = "%s_%d_block%d" % [dn, n, bi]
						k += 1
				jobs.append([region, stem])
				i += 1
			"--coast":
				var n: int = args[i + 1].to_int()
				var k := 0
				region = Rect2i()
				for bi in b.blocks.size():
					var blk: Dictionary = b.blocks[bi]
					var rr: Rect2i = blk.rect
					if blk.landmark == "" and rr.end.x + CityBuilder.RW >= b.water_x - 150:
						if k == n:
							region = rr
							stem = "coast_%d_block%d" % [n, bi]
						k += 1
				jobs.append([region, stem])
				i += 1
			"--airport":
				var z0: int = b.road_x[0].z
				var x1 := 0
				for rx in b.road_x:
					if rx.z >= Vox.WZ:
						x1 = rx.x
						break
				region = Rect2i(0, z0, x1, Vox.WZ - z0)
				stem = "airport"
				jobs.append([region, stem])
			"--harbor":
				var hx: int = b.road_x[-1].x + CityBuilder.RW
				region = Rect2i(hx, 0, Vox.WX - hx, Vox.WZ)
				stem = "harbor"
				jobs.append([region, stem])
			"--rect":
				region = Rect2i(args[i + 1].to_int(), args[i + 2].to_int(), args[i + 3].to_int(), args[i + 4].to_int())
				stem = "rect_%d_%d" % [region.position.x, region.position.y]
				jobs.append([region, stem])
				i += 4
			"--scale":
				scale = args[i + 1].to_int()
				i += 1
			"--name":
				if not jobs.is_empty():
					jobs[-1][1] = args[i + 1]
				i += 1
		i += 1
	if args.has("--landmarks"):
		var seen := {}
		for blk in b.blocks:
			if blk.landmark != "" and not seen.has(blk.landmark):
				seen[blk.landmark] = true
				var rr: Rect2i = blk.rect.grow(MARGIN).intersection(Rect2i(0, 0, Vox.WX, Vox.WZ))
				_render(b, rr, scale if scale > 0 else 3, blk.landmark)
		return
	if jobs.is_empty():
		push_error("preview: no region selected from args %s" % [args])
		return
	for job in jobs:
		var rg: Rect2i = job[0]
		if rg.size.x <= 0:
			push_error("preview: empty region for %s" % job[1])
			continue
		rg = rg.grow(MARGIN).intersection(Rect2i(0, 0, Vox.WX, Vox.WZ))
		var sc := scale if scale > 0 else clampi(1400 / maxi(rg.size.x, rg.size.y), 1, 4)
		print("region: ", rg, " scale: ", sc)
		_render(b, rg, sc, job[1])

func _render(b: CityBuilder, r: Rect2i, scale: int, stem: String) -> void:
	var t0 := Time.get_ticks_msec()
	var W := r.size.x
	var D := r.size.y
	var H := Vox.WY
	var top_y := PackedInt32Array()
	top_y.resize(W * D)
	top_y.fill(-1)
	var top_c := PackedByteArray()
	top_c.resize(W * D)
	# south view (viewer at +z): per (x, y) nearest = max z; east view (viewer at +x): per (z, y) max x
	var s_d := PackedInt32Array()
	s_d.resize(W * H)
	s_d.fill(-1)
	var s_c := PackedByteArray()
	s_c.resize(W * H)
	var e_d := PackedInt32Array()
	e_d.resize(D * H)
	e_d.fill(-1)
	var e_c := PackedByteArray()
	e_c.resize(D * H)
	var max_y := 0
	var cx0 := r.position.x >> 5
	var cz0 := r.position.y >> 5
	var cx1 := (r.end.x - 1) >> 5
	var cz1 := (r.end.y - 1) >> 5
	var nchunks := 0
	for cz in range(cz0, cz1 + 1):
		for cx in range(cx0, cx1 + 1):
			for cy in Vox.CY:
				var data := Raster.gen_chunk(b, cx, cy, cz)
				if data.is_empty():
					continue
				nchunks += 1
				var X0 := cx * 32
				var Y0 := cy * 32
				var Z0 := cz * 32
				var lx0 := maxi(r.position.x - X0, 0)
				var lx1 := mini(r.end.x - X0, 32)
				var lz0 := maxi(r.position.y - Z0, 0)
				var lz1 := mini(r.end.y - Z0, 32)
				for ly in 32:
					var y := Y0 + ly
					for lz in range(lz0, lz1):
						var z := Z0 + lz
						var zi := z - r.position.y
						var row := (ly << 10) | (lz << 5)
						for lx in range(lx0, lx1):
							var v := data[row | lx]
							if v == 0:
								continue
							var x := X0 + lx
							var xi := x - r.position.x
							var ti := xi + zi * W
							if y > top_y[ti]:
								top_y[ti] = y
								top_c[ti] = v
							var si := xi + y * W
							if zi > s_d[si]:
								s_d[si] = zi
								s_c[si] = v
							var ei := zi + y * D
							if xi > e_d[ei]:
								e_d[ei] = xi
								e_c[ei] = v
							if y > max_y:
								max_y = y
	print("rasterised %d chunks in %d ms" % [nchunks, Time.get_ticks_msec() - t0])
	DirAccess.make_dir_recursive_absolute(OUT)
	var cols := Pal.SRGB
	# ---- top-down
	var img := PackedByteArray()
	img.resize(W * D * 3)
	for zi in D:
		for xi in W:
			var ti := xi + zi * W
			var y := top_y[ti]
			var c := Color(0, 0, 0)
			if y >= 0:
				c = cols[top_c[ti]]
				var hs := 0.62 + 0.38 * clampf(float(y - 14) / 260.0, 0.0, 1.0)
				# light from the north-west: darken when the neighbour towards it is taller
				if xi > 0 and zi > 0:
					var dn := top_y[ti - 1 - W] - y
					if dn > 0:
						hs *= 0.72
					elif dn < 0:
						hs *= 1.08
				c = c * hs
			if xi + r.position.x >= b.water_x and y < Vox.WATER_Y:
				c = c.lerp(cols[Pal.WATER_T], 0.75)
			var o := ti * 3
			img[o] = clampi(int(c.r * 255.0), 0, 255)
			img[o + 1] = clampi(int(c.g * 255.0), 0, 255)
			img[o + 2] = clampi(int(c.b * 255.0), 0, 255)
	var im := Image.create_from_data(W, D, false, Image.FORMAT_RGB8, img)
	_draw_spawns(b, r, im)
	_save(im, scale, "%s/%s_top.png" % [OUT, stem])
	# ---- elevations (cropped to the tallest voxel)
	var eh := mini(max_y + 8, H)
	_save(_elev(s_d, s_c, W, eh, D, false, b.water_x - r.position.x, true), scale, "%s/%s_south.png" % [OUT, stem])
	_save(_elev(e_d, e_c, D, eh, W, true, b.water_x - r.position.x, false), scale, "%s/%s_east.png" % [OUT, stem])
	print("wrote %s/%s_{top,south,east}.png (max y %d)" % [OUT, stem, max_y])

func _elev(dep: PackedInt32Array, col: PackedByteArray, n: int, eh: int, depth: int, flip: bool, water_i: int, u_is_x: bool) -> Image:
	var img := PackedByteArray()
	img.resize(n * eh * 3)
	var cols := Pal.SRGB
	for py in eh:
		var y := eh - 1 - py
		for u in n:
			var i := u + y * n
			var c := Color(0.62, 0.78, 0.9)
			if dep[i] >= 0:
				c = cols[col[i]] * (0.55 + 0.45 * float(dep[i]) / float(depth))
			if y < Vox.WATER_Y and water_i < depth + n:
				var wet := (u >= water_i) if u_is_x else (dep[i] < 0 or dep[i] >= water_i)
				if wet and (u_is_x or water_i < depth):
					c = c.lerp(cols[Pal.WATER_T], 0.75)
			var px := (n - 1 - u) if flip else u
			var o := (px + py * n) * 3
			img[o] = clampi(int(c.r * 255.0), 0, 255)
			img[o + 1] = clampi(int(c.g * 255.0), 0, 255)
			img[o + 2] = clampi(int(c.b * 255.0), 0, 255)
	return Image.create_from_data(n, eh, false, Image.FORMAT_RGB8, img)

func _draw_spawns(b: CityBuilder, r: Rect2i, im: Image) -> void:
	var colors := {"car": Color.RED, "bus": Color.ORANGE, "truck": Color.BROWN, "plane": Color.MAGENTA,
		"jet": Color.PURPLE, "heli": Color.CYAN, "boat": Color.WHITE, "tank": Color.DARK_GREEN}
	for s in b.spawns:
		var p: Vector3 = s.pos
		if s.type == "npc_zone":
			var zr: Rect2i = s.rect
			for k in [0, 1]:
				for t in range(zr.size.x):
					_px(im, r, zr.position.x + t, zr.position.y + k * (zr.size.y - 1), Color.YELLOW)
				for t in range(zr.size.y):
					_px(im, r, zr.position.x + k * (zr.size.x - 1), zr.position.y + t, Color.YELLOW)
			continue
		var c: Color = colors.get(s.type, Color.WHITE)
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				_px(im, r, int(p.x) + dx, int(p.z) + dz, c)
		var f := Vector2(sin(s.yaw), cos(s.yaw))
		for t in range(3, 12):
			_px(im, r, int(p.x + f.x * t), int(p.z + f.y * t), Color.BLACK)

func _px(im: Image, r: Rect2i, x: int, z: int, c: Color) -> void:
	var xi := x - r.position.x
	var zi := z - r.position.y
	if xi >= 0 and zi >= 0 and xi < im.get_width() and zi < im.get_height():
		im.set_pixel(xi, zi, c)

func _save(im: Image, scale: int, path: String) -> void:
	if scale > 1:
		im.resize(im.get_width() * scale, im.get_height() * scale, Image.INTERPOLATE_NEAREST)
	im.save_png(path)
