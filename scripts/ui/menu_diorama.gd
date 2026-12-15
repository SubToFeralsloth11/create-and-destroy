class_name MenuDiorama
extends Node3D
## Main-menu background: a little voxel city block that builds itself cube by
## cube, gets blown to pieces, and builds itself again. Create & destroy.

const S := 0.5
var cubes: Array = []        # [home: Vector3, pos, vel, col: Color, delay: float, rot: Vector3, spin]
var mm: MultiMesh
var phase := 0               # 0 building, 1 standing, 2 exploding
var t := 0.0
var cam: Camera3D
var _orbit := 0.0
var _rng := RandomNumberGenerator.new()
var _blast := Vector3.ZERO
var _flash: OmniLight3D

func _ready() -> void:
	_rng.seed = 5
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("2c4f8c")
	sm.sky_horizon_color = Color("f3a96a")
	sm.ground_horizon_color = Color("f3a96a")
	sm.ground_bottom_color = Color("1a1d24")
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.8, 0)
	sun.light_color = Color(1.0, 0.85, 0.7)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	_flash = OmniLight3D.new()
	_flash.omni_range = 40.0
	_flash.light_color = Color(1, 0.6, 0.3)
	_flash.light_energy = 0.0
	add_child(_flash)
	cam = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.current = true
	_make_scene()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * S
	mm.mesh = bm
	mm.instance_count = cubes.size()
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)
	# static ground plate
	var g := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(40, 1, 40)
	g.mesh = gb
	g.position = Vector3(0, -0.5 - S * 0.5, 0)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("3a3c42")
	g.material_override = gm
	add_child(g)
	_start_build()

func _add_box(x0: int, y0: int, z0: int, w: int, h: int, d: int, col: Color, win := Color(0, 0, 0, 0), hollow := true) -> void:
	for y in range(y0, y0 + h):
		for z in range(z0, z0 + d):
			for x in range(x0, x0 + w):
				var edge := x == x0 or x == x0 + w - 1 or z == z0 or z == z0 + d - 1 or y == y0 + h - 1
				if hollow and not edge:
					continue
				var c := col
				if win.a > 0.0 and y % 2 == 1 and (x + z) % 2 == 0 and y < y0 + h - 1:
					c = win
				cubes.append([Vector3(x, y, z) * S, Vector3.ZERO, Vector3.ZERO, c, 0.0, Vector3.ZERO, Vector3.ZERO])

func _make_scene() -> void:
	# sidewalk + three buildings + a tree + a car
	_add_box(-12, 0, -12, 24, 1, 24, Color("b9b4aa"), Color(0, 0, 0, 0), false)
	_add_box(-9, 1, -9, 8, 26, 8, Color("3d6a8f"), Color("9fd4f0"))
	_add_box(-8, 27, -8, 6, 3, 6, Color("2b2b30"))
	_add_box(2, 1, -9, 8, 14, 7, Color("a8513b"), Color("f1e6c8"))
	_add_box(2, 15, -9, 8, 1, 7, Color("7d3a2b"), Color(0, 0, 0, 0), false)
	_add_box(1, 1, 3, 8, 6, 7, Color("f1e6c8"), Color("6fa8d6"))
	for k in 4:
		_add_box(1 + k, 7 + k, 3, 8 - k * 2, 1, 7, Color("b0433a"), Color(0, 0, 0, 0), false)
	_add_box(-8, 1, 6, 1, 4, 1, Color("6b4a2e"))
	_add_box(-10, 5, 4, 5, 4, 5, Color("4f9a3a"), Color(0, 0, 0, 0), false)
	_add_box(-4, 1, 8, 3, 2, 5, Color("d83a34"), Color(0, 0, 0, 0), false)

func _start_build() -> void:
	phase = 0
	t = 0.0
	for c in cubes:
		var home: Vector3 = c[0]
		c[1] = home + Vector3(0, 25.0 + _rng.randf() * 10.0, 0)
		c[2] = Vector3.ZERO
		c[4] = home.y * 0.12 + _rng.randf() * 0.6
		c[5] = Vector3.ZERO

func _explode() -> void:
	phase = 2
	t = 0.0
	_blast = Vector3(_rng.randf_range(-4, 4), 3.0, _rng.randf_range(-4, 4))
	for c in cubes:
		var d: Vector3 = c[1] - _blast
		c[2] = d.normalized() * _rng.randf_range(8.0, 22.0) / maxf(d.length() * 0.12, 0.6) + Vector3(0, _rng.randf_range(4, 12), 0)
		c[6] = Vector3(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8), _rng.randf_range(-8, 8))
	_flash.position = _blast
	_flash.light_energy = 12.0
	Sfx.play("boom", null, -6.0)

func _process(dt: float) -> void:
	t += dt
	_orbit += dt * 0.12
	cam.position = Vector3(sin(_orbit) * 30.0, 16.0 + sin(_orbit * 0.7) * 3.0, cos(_orbit) * 30.0)
	cam.look_at(Vector3(0, 5, 0))
	_flash.light_energy = maxf(_flash.light_energy - dt * 30.0, 0.0)
	match phase:
		0:
			var all := true
			for c in cubes:
				if t > c[4]:
					c[1] = c[1].lerp(c[0], clampf(dt * 9.0, 0.0, 1.0))
					if c[1].distance_squared_to(c[0]) > 0.0004:
						all = false
					else:
						c[1] = c[0]
				else:
					all = false
			if all:
				phase = 1
				t = 0.0
		1:
			if t > 3.0:
				_explode()
		2:
			for c in cubes:
				var v: Vector3 = c[2]
				v.y -= 25.0 * dt
				var p: Vector3 = c[1] + v * dt
				if p.y < 0.0:
					p.y = 0.0
					v = Vector3(v.x * 0.5, -v.y * 0.3, v.z * 0.5)
					c[6] *= 0.5
				c[1] = p
				c[2] = v
				c[5] += c[6] * dt
			if t > 3.2:
				_start_build()
	for i in cubes.size():
		var c: Array = cubes[i]
		var b := Basis.from_euler(c[5]) if phase == 2 else Basis()
		mm.set_instance_transform(i, Transform3D(b, c[1]))
		mm.set_instance_color(i, c[3])
