extends SceneTree
## Windowed render test: loads the city, flies a camera through a few
## viewpoints, saves screenshots to /tmp/cad_shots/ and prints timings.
## Run: ~/.agents/bin/heavy 150 godot --path . --script res://tools/view_test.gd

var world: VoxelWorld
var env: GameEnv
var cam: Camera3D
var city: CityBuilder
var t0 := 0
var shot := 0
var wait := 0
var views: Array = []
var fps_acc := 0.0
var fps_n := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/cad_shots")
	t0 = Time.get_ticks_msec()
	city = CityLayout.generate(1234)
	print("gen %d ms, %d prims" % [Time.get_ticks_msec() - t0, city.count])
	world = VoxelWorld.new()
	root.add_child(world)
	world.setup(city)
	env = GameEnv.new()
	root.add_child(env)
	env.setup(world, {})
	env.cycle = false
	cam = Camera3D.new()
	cam.far = 2500.0
	cam.fov = 70.0
	root.add_child(cam)
	var s := city.player_spawn * Vox.VS
	views = [
		["street", s + Vector3(0, 1.7, 0), s + Vector3(30, 6, 30), 11.0],
		["aerial", s + Vector3(-60, 90, -60), s + Vector3(80, 0, 80), 15.0],
		["skyline", Vector3(600, 60, 300), s, 17.5],
		["night", s + Vector3(-10, 8, -10), s + Vector3(40, 10, 40), 22.0],
	]
	_set_view()

func _set_view() -> void:
	var v: Array = views[shot]
	cam.look_at_from_position(v[1], v[2])
	world.focus = v[1]
	env.time_of_day = v[3]
	wait = 0

func _process(dt: float) -> bool:
	if Time.get_ticks_msec() - t0 > 140000:
		print("timeout")
		quit()
		return true
	wait += 1
	if wait % 120 == 0:
		print("t=%d jobs far/gen/mesh %s  worker ms %s  genq %d meshq %d  inflight %d" % [Time.get_ticks_msec() - t0, str(world.stat_jobs), str(world.stat_us.map(func(u): return u / 1000)), world._gen_queue.size(), world._mesh_q.size(), world._jobs])
	fps_acc += dt
	fps_n += 1
	var ready := world.far_progress() >= 1.0 and world.near_progress() >= 1.0 and wait > 30
	if ready:
		var img := root.get_viewport().get_texture().get_image()
		var name: String = views[shot][0]
		img.save_png("/tmp/cad_shots/%s.png" % name)
		print("%s ready at %d ms, avg frame %.1f ms, chunks %d" % [name, Time.get_ticks_msec() - t0, fps_acc / fps_n * 1000.0, world.chunks.size()])
		fps_acc = 0.0
		fps_n = 0
		shot += 1
		if shot >= views.size():
			quit()
			return true
		_set_view()
	return false
