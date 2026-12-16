extends Node
## App flow: main menu -> loading screen -> game, plus rebirth restarts.

const TIPS := [
	"Cut through a tower's base and the whole top breaks off and falls.",
	"Glass is fragile: it shatters from further away and is worth extra Chaos.",
	"Keep destroying to build your combo. Higher combos multiply everything.",
	"Hold M to open the city map. The airport is in the south-west.",
	"Press X for Create mode and build your own things to wreck.",
	"TAB opens the Arsenal. New weapons unlock as your Chaos grows.",
	"Rebirth for Stars: permanent bonuses and a brand new city.",
	"Fly a plane into a skyscraper. You know you want to.",
	"Sticky C4: plant up to ten, then right-click to set them all off.",
	"Explosive barrels set each other off. Build a chain.",
	"Titan Mode makes you six times bigger for twenty seconds.",
	"Every city is generated: no two rebirths look the same.",
	"Press T to skip time of day. The city glows at night.",
	"Fire spreads through wood, trees and grass. Burn a tree's trunk and the top falls.",
	"Watch for city events: frenzies, golden targets, supply drops and blimp hunts.",
	"Supply drops let you try a locked weapon for 90 seconds.",
	"Hold Space while falling with the Wingsuit to glide between rooftops.",
]

var menu: Control
var diorama: MenuDiorama
var game: Game
var loading: Control
var _load_bar: ProgressBar
var _load_lbl: Label
var _tip_lbl: Label
var _load_t := 0.0
var _gen_task := -1
var _gen_city: CityBuilder
var _stage := ""
var _tip_t := 0.0
var _cube: Control

func _ready() -> void:
	# Only physics bodies (player, cars) opt in to interpolation; everything
	# else is animated per frame and must not be interpolated.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().root.theme = UI.theme()
	if "--bot" in OS.get_cmdline_user_args():
		Save.reset_all()
		add_child(load("res://tools/bot.gd").new())
	if "--autoplay" in OS.get_cmdline_user_args():
		start_game()
	else:
		to_menu()

# ---------------------------------------------------------------- menu

func to_menu() -> void:
	_end_game()
	if loading:
		loading.queue_free()
		loading = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	diorama = MenuDiorama.new()
	add_child(diorama)
	var layer := CanvasLayer.new()
	add_child(layer)
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.theme = UI.theme()
	layer.add_child(menu)
	menu.set_meta("layer", layer)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(0.03, 0.04, 0.06, 0.85), Color(0.03, 0.04, 0.06, 0.0)])
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.65, 0)
	grad.texture = gt
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(grad)
	var v := VBoxContainer.new()
	v.position = Vector2(70, 70)
	v.add_theme_constant_override("separation", 14)
	menu.add_child(v)
	var logo := VoxelLogo.new()
	logo.block = 13.0
	logo.custom_minimum_size = Vector2(760, 110)
	v.add_child(logo)
	var sub := UI.shadow(UI.label("A MASSIVE VOXEL CITY. NOTHING IS SAFE.", 20, UI.ACCENT2, UI.heavy()))
	v.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 26)
	v.add_child(sp)
	var has_save := Save.lifetime_chaos > 0.0
	var bw := 360.0
	for b in [
		[("CONTINUE" if has_save else "PLAY"), start_game],
		["SETTINGS", _open_settings],
		["HOW TO PLAY", _open_help],
		["QUIT", func(): get_tree().quit()],
	]:
		var btn := UI.button(b[0], b[1], 26)
		btn.custom_minimum_size = Vector2(bw, 58)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(btn)
	var rk := Catalog.rank(Save.lifetime_chaos)
	var info := UI.shadow(UI.label("RANK  %s     ◆ %s CHAOS     ★ %d STARS     REBIRTHS %d     CITY #%d" % [String(rk[1]).to_upper(), Catalog.fmt(Save.chaos), Save.stars_total, Save.rebirths, Save.city_seed], 16, UI.FG, UI.heavy()))
	info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	info.position = Vector2(70, -60)
	menu.add_child(info)
	var ver := UI.label("v1.0  ·  made with Godot", 13, UI.MUTED)
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-220, -34)
	menu.add_child(ver)
	Sfx.music("menu")

func _clear_menu() -> void:
	if menu:
		menu.get_meta("layer").queue_free()
		menu = null
	if diorama:
		diorama.queue_free()
		diorama = null

func _modal(content: Control) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(c)
	c.add_child(content)
	content.set_meta("dim", dim)

func _open_settings() -> void:
	var s := SettingsPanel.new()
	s.setup(null)
	s.closed.connect(func(): s.get_meta("dim").queue_free())
	_modal(s)

func _open_help() -> void:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(760, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(UI.label("HOW TO PLAY", 32, UI.FG, UI.heavy()))
	for line in [
		"You start in a huge voxel city with a sledgehammer. Everything is made of voxels, and every voxel can be destroyed.",
		"Destruction earns CHAOS. Spend it in the Arsenal (TAB) on 12 weapons, 5 powers, vehicles and upgrades.",
		"Blast away a building's supports and everything above breaks off and falls. Wrecked buildings pay a huge bonus. Chain destruction quickly to build a combo multiplier.",
		"Hijack any car (E), fly the planes at the airport, sail a boat in the harbour or spawn tanks and jets.",
		"CREATE mode (X) lets you build with voxels and spawn barrels, towers, castles and ramps.",
		"Random city events pop up every couple of minutes: Chaos frenzies, golden buildings, rampages, supply drops and blimp hunts.",
		"Complete challenges for bonus Chaos. When you've earned enough, REBIRTH for Stars and a brand new city.",
	]:
		var l := UI.label("■  " + line, 18, UI.FG)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(720, 0)
		v.add_child(l)
	var b := UI.button("GOT IT", func(): p.get_meta("dim").queue_free())
	v.add_child(b)
	_modal(p)

# ---------------------------------------------------------------- loading

func start_game() -> void:
	_clear_menu()
	Sfx.stop_music()
	_build_loading()
	_stage = "gen"
	_load_t = 0.0
	var seed := Save.city_seed
	_gen_task = WorkerThreadPool.add_task(func(): _gen_city = CityLayout.generate(seed), true)

func _build_loading() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	loading = Control.new()
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.theme = UI.theme()
	loading.set_meta("layer", layer)
	layer.add_child(loading)
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.add_child(bg)
	_cube = LoadingCubes.new()
	_cube.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.add_child(_cube)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.custom_minimum_size = Vector2(760, 0)
	c.add_child(v)
	var logo := VoxelLogo.new()
	logo.block = 10.0
	logo.custom_minimum_size = Vector2(760, 90)
	v.add_child(logo)
	_load_lbl = UI.label("", 20, UI.FG, UI.heavy())
	_load_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_load_lbl)
	_load_bar = UI.bar(UI.ACCENT, 18)
	v.add_child(_load_bar)
	_tip_lbl = UI.label("", 17, UI.MUTED)
	_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_tip_lbl)
	_next_tip()

func _next_tip() -> void:
	_tip_lbl.text = "TIP: " + TIPS[randi() % TIPS.size()]
	_tip_t = 5.0

func _process(dt: float) -> void:
	if loading == null:
		return
	_load_t += dt
	_tip_t -= dt
	if _tip_t <= 0.0:
		_next_tip()
	match _stage:
		"gen":
			_load_lbl.text = "Designing city #%d..." % Save.city_seed
			_load_bar.value = minf(_load_t * 0.05, 0.1)
			if WorkerThreadPool.is_task_completed(_gen_task):
				WorkerThreadPool.wait_for_task_completion(_gen_task)
				game = Game.new()
				add_child(game)
				move_child(game, 0)
				game.setup(_gen_city)
				_stage = "stream"
		"stream":
			var far: float = game.world.far_progress()
			var near: float = game.world.near_progress() if far > 0.15 else 0.0
			var chunks: int = game.world.chunks.size()
			_load_lbl.text = "Building %d blocks of city...  (%d chunks)" % [game.city.blocks.size(), chunks] if far < 1.0 else "Placing every last voxel...  (%d chunks)" % chunks
			var target := 0.1 + far * 0.45 + near * 0.45
			_load_bar.value = lerpf(_load_bar.value, target, clampf(dt * 4.0, 0.0, 1.0))
			if far >= 1.0 and near >= 1.0 and _load_t > 1.5:
				_stage = "done"
				game.start_play()
				var layer: CanvasLayer = loading.get_meta("layer")
				var tw := create_tween()
				tw.tween_property(loading, "modulate:a", 0.0, 0.6)
				tw.tween_callback(func():
					layer.queue_free())
				loading = null

## Frees the running game. A supply-drop trial weapon is never kept past it.
func _end_game() -> void:
	get_tree().paused = false
	Sfx.stop_all()
	if Save.trial_id != "":
		Save.owned.erase(Save.trial_id)
		if Save.equipped == Save.trial_id:
			Save.equipped = "hammer"
		Save.trial_id = ""
	if game:
		game.queue_free()
		game = null
		Game.inst = null

func rebirth_restart(stars: int) -> void:
	restart_city("REBIRTH!  +%d STARS" % stars)

## Rebuilds Save.city_seed from scratch behind the loading screen (all destruction undone).
func restart_city(title: String) -> void:
	_end_game()
	Sfx.stop_music()
	_build_loading()
	_load_lbl.text = title
	_stage = "wait"
	var t := get_tree().create_timer(1.6)
	t.timeout.connect(func():
		_stage = "gen"
		_load_t = 0.0
		var seed := Save.city_seed
		_gen_task = WorkerThreadPool.add_task(func(): _gen_city = CityLayout.generate(seed), true))

class LoadingCubes extends Control:
	## Falling voxel cubes in the loading-screen background.
	var cubes: Array = []
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		for i in 70:
			cubes.append([Vector2(randf(), randf()), randf_range(20.0, 90.0), randf_range(6.0, 22.0), [Color("3fd47a"), Color("ff8a2a"), Color("4fb4ff"), Color("ffd23e"), Color("b0aca4")][i % 5], randf() * TAU])
	func _process(dt: float) -> void:
		for c in cubes:
			c[0].y += c[1] * dt / maxf(size.y, 1.0)
			c[4] += dt
			if c[0].y > 1.05:
				c[0] = Vector2(randf(), -0.05)
		queue_redraw()
	func _draw() -> void:
		for c in cubes:
			var p: Vector2 = c[0] * size
			var s: float = c[2]
			draw_set_transform(p, c[4] * 0.5, Vector2.ONE)
			draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), Color(c[3], 0.18))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
