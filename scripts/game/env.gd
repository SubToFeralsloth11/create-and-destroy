class_name GameEnv
extends Node3D
## Sky, sun, fog, day/night cycle, sea and the countryside around the city.

const DAY_LENGTH := 720.0      # seconds for a full day

var sun: DirectionalLight3D
var moon: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var world: VoxelWorld
var time_of_day := 10.0         # hours
var night := 0.0
var cycle := true
var water_mat: ShaderMaterial

func setup(w: VoxelWorld, quality: Dictionary) -> void:
	world = w
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.35, 0.42, 0.3)
	sky_mat.ground_horizon_color = Color(0.72, 0.8, 0.86)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	# The sky is re-baked whenever its colours change; do it incrementally and small.
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.7
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 250.0
	env.fog_depth_end = quality.get("view", 900.0)
	env.fog_light_color = Color(0.72, 0.8, 0.88)
	env.fog_sky_affect = 0.3
	env.ssao_enabled = quality.get("ssao", true)
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = quality.get("shadows", true)
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.light_angular_distance = 0.5
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	add_child(moon)
	_build_sea()
	_build_land()
	_apply()

var _sky_flash := 0.0

func flash_sky(t: float) -> void:
	_sky_flash = t

func set_view_distance(d: float) -> void:
	env.fog_depth_end = d
	env.fog_depth_begin = d * 0.3

var _applied_tod := -100.0

func _process(dt: float) -> void:
	if cycle:
		time_of_day = fmod(time_of_day + dt * 24.0 / DAY_LENGTH, 24.0)
	# Re-light only when the time has visibly moved (sky re-bakes are costly).
	if absf(time_of_day - _applied_tod) > 0.04 or _sky_flash > 0.0:
		_apply()

func _apply() -> void:
	_applied_tod = time_of_day
	# sun elevation: 6h sunrise, 18h sunset
	var t := (time_of_day - 6.0) / 12.0 * PI
	var elev := sin(t)
	sun.rotation = Vector3(-asin(clampf(elev, -1.0, 1.0)) - 0.05, deg_to_rad(-35.0) + t * 0.3, 0)
	if elev < 0.0:
		sun.rotation.x = -0.6
	var day := clampf(elev * 3.0 + 0.3, 0.0, 1.0)
	night = 1.0 - day
	var dusk := clampf(1.0 - absf(elev) * 4.0, 0.0, 1.0) * (1.0 if elev > -0.2 else 0.0)
	sun.light_energy = lerpf(0.0, 1.15, day)
	sun.light_color = Color(1.0, 0.97, 0.9).lerp(Color(1.0, 0.55, 0.3), dusk)
	sun.visible = day > 0.01
	moon.light_energy = 0.28 * night
	moon.rotation = Vector3(-0.9, 0.6, 0)
	var top_day := Color(0.28, 0.52, 0.86)
	var hor_day := Color(0.72, 0.84, 0.95)
	var top_n := Color(0.02, 0.03, 0.08)
	var hor_n := Color(0.07, 0.08, 0.16)
	sky_mat.sky_top_color = top_n.lerp(top_day, day)
	sky_mat.sky_horizon_color = hor_n.lerp(hor_day, day).lerp(Color(1.0, 0.6, 0.38), dusk * 0.7)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.sun_angle_max = 30.0
	env.fog_light_color = sky_mat.sky_horizon_color
	env.ambient_light_energy = lerpf(0.35, 1.0, day)
	if _sky_flash > 0.0:
		_sky_flash -= get_process_delta_time()
		if _sky_flash <= 0.0:
			_applied_tod = -100.0   # restore normal colours next frame
		var dark := clampf(_sky_flash, 0.0, 1.0) * 0.6
		sky_mat.sky_top_color = sky_mat.sky_top_color.darkened(dark)
		sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.darkened(dark * 0.8)
		sun.light_energy *= 1.0 - dark
	env.glow_intensity = lerpf(0.4, 1.0, night)
	if world:
		world.night(night)
	if water_mat:
		water_mat.set_shader_parameter("night", night)

func _build_sea() -> void:
	var m := PlaneMesh.new()
	var x0 := world.city.water_x * Vox.VS
	m.size = Vector2(4000.0, 6000.0)
	m.subdivide_width = 0
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = Vector3(x0 + 2000.0, Vox.WATER_Y * Vox.VS - 0.12, Vox.WZ * Vox.VS * 0.5)
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://scripts/game/water.gdshader")
	mi.material_override = water_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_land() -> void:
	## Flat countryside around the city plus a ring of chunky low-poly hills.
	var g := Vox.GROUND * Vox.VS
	var size := Vox.WX * Vox.VS
	var x_sea := world.city.water_x * Vox.VS
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("5c9a40")
	grass.roughness = 1.0
	var parts := [
		[Vector3(-1500.0, g, size * 0.5), Vector2(3000.0, size + 6000.0)],   # west
		[Vector3(x_sea * 0.5, g, -1500.0), Vector2(x_sea, 3000.0)],           # north
		[Vector3(x_sea * 0.5, g, size + 1500.0), Vector2(x_sea, 3000.0)],     # south
	]
	for p in parts:
		var pm := PlaneMesh.new()
		pm.size = p[1]
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.position = p[0] - Vector3(0, 0.02, 0)
		mi.material_override = grass
		add_child(mi)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var hill_cols := [Color("4f8a3a"), Color("5d9a44"), Color("6f8f4a"), Color("7d8f6a"), Color("8a8f96")]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	var items := []
	for i in 140:
		var ang := rng.randf_range(PI * 0.55, PI * 1.95)  # skip the sea side (east)
		var dist := rng.randf_range(1300.0, 2300.0)
		var ctr := Vector3(size * 0.5 + cos(ang) * dist, 0, size * 0.5 + sin(ang) * dist)
		var w := rng.randf_range(120.0, 320.0)
		var h := rng.randf_range(40.0, 160.0)
		var steps := rng.randi_range(3, 5)
		for s in steps:
			var f := 1.0 - float(s) / steps
			var bw := w * f
			var sh := h / steps
			items.append([Vector3(ctr.x, g + sh * (s + 0.5), ctr.z), Vector3(bw, sh, bw * rng.randf_range(0.7, 1.2)), hill_cols[mini(s + (1 if h > 120 else 0), hill_cols.size() - 1)]])
	mm.instance_count = items.size()
	for i in items.size():
		var it: Array = items[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(it[1]), it[0]))
		mm.set_instance_color(i, it[2])
	var hm := StandardMaterial3D.new()
	hm.vertex_color_use_as_albedo = true
	hm.vertex_color_is_srgb = true
	hm.roughness = 1.0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = hm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
