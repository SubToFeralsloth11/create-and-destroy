extends SceneTree
## Headless micro-benchmark of far LOD, rasteriser and mesher.

func _init() -> void:
	var b := CityLayout.generate(1234)
	var s := b.player_spawn
	var cx := int(s.x) >> 7
	var cz := int(s.z) >> 7
	var t := Time.get_ticks_usec()
	var n := 0
	for i in 8:
		FarLod.build_cell(b, cx + i % 4, cz + i / 4)
		n += 1
	print("far lod: %.1f ms/cell" % ((Time.get_ticks_usec() - t) / 1000.0 / n))
	# pick chunks across a downtown block
	var keys: Array[Vector3i] = []
	var tall: Dictionary = b.buildings[0]
	for bl in b.buildings:
		if bl.max.y > tall.max.y:
			tall = bl
	var m: Vector3i = tall.min
	for y in 6:
		for x in 4:
			keys.append(Vector3i((m.x >> 5) + x, y, (m.z >> 5) + 1))
	t = Time.get_ticks_usec()
	var datas := {}
	for k in keys:
		datas[k] = Raster.gen_chunk(b, k.x, k.y, k.z)
	print("raster: %.2f ms/chunk" % ((Time.get_ticks_usec() - t) / 1000.0 / keys.size()))
	t = Time.get_ticks_usec()
	var quads := 0
	var empty := []
	for i in 6:
		empty.append(PackedByteArray())
	for k in keys:
		var r := Mesher.build(datas[k], empty, true)
		if not r.is_empty():
			quads += r[0].size() / 4
	print("mesh: %.2f ms/chunk, %d quads/chunk" % [(Time.get_ticks_usec() - t) / 1000.0 / keys.size(), quads / keys.size()])
	quit()
