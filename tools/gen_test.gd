extends SceneTree
## Headless: generate the city and time chunk rasterisation.
func _init() -> void:
	var t := Time.get_ticks_msec()
	var b := CityLayout.generate(1234)
	print("city: %d prims, %d buildings, %d blocks, %d spawns in %d ms" % [b.count, b.buildings.size(), b.blocks.size(), b.spawns.size(), Time.get_ticks_msec() - t])
	t = Time.get_ticks_msec()
	var n := 0
	var solid := 0
	var c := Vector3i(int(b.player_spawn.x) / 32, 0, int(b.player_spawn.z) / 32)
	for cx in range(c.x - 3, c.x + 3):
		for cz in range(c.z - 3, c.z + 3):
			for cy in 8:
				var d := Raster.gen_chunk(b, cx, cy, cz)
				n += 1
				if not d.is_empty():
					solid += 1
	print("raster: %d chunks (%d non-empty) in %d ms" % [n, solid, Time.get_ticks_msec() - t])
	quit()
