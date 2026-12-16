class_name SettingsPanel
extends PanelContainer
## Settings + controls; used from the main menu and the pause menu.

signal closed

var _game: Node

func setup(game: Node) -> void:
	_game = game
	custom_minimum_size = Vector2(760, 620)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	v.add_child(UI.label("SETTINGS", 32, UI.FG, UI.heavy()))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	var gen := _page(tabs, "GAME")
	_slider(gen, "Mouse sensitivity", "sensitivity", 0.2, 3.0, 0.05)
	_slider(gen, "Field of view", "fov", 55.0, 110.0, 1.0)
	_check(gen, "Invert mouse Y", "invert_y")
	_check(gen, "First-person camera", "first_person")
	_check(gen, "Day / night cycle", "day_cycle")
	_check(gen, "Show FPS", "show_fps")
	var gfx := _page(tabs, "GRAPHICS")
	_slider(gfx, "View distance (m)", "view", 300.0, 1600.0, 50.0)
	_slider(gfx, "Render scale (lower = faster)", "render_scale", 0.5, 1.0, 0.05)
	_check(gfx, "Shadows", "shadows")
	_check(gfx, "Ambient occlusion (SSAO)", "ssao")
	_check(gfx, "Fullscreen", "fullscreen")
	var snd := _page(tabs, "AUDIO")
	_slider(snd, "Master volume", "master", 0.0, 1.0, 0.01)
	_slider(snd, "Effects volume", "sfx", 0.0, 1.0, 0.01)
	_slider(snd, "Music volume", "music", 0.0, 1.0, 0.01)
	var ctl := _page(tabs, "CONTROLS")
	var keys := [
		["WASD", "Move / drive"], ["Mouse", "Look and aim"], ["LMB", "Fire / place voxels"], ["RMB", "Detonate C4 / erase voxels"],
		["Space", "Jump · jetpack (hold) · brake"], ["Shift", "Sprint"], ["Q", "Rocket dash"], ["F", "Ground slam (in air)"],
		["G", "Titan mode"], ["Y", "Bullet time"], ["J (hold)", "Laser eyes"], ["Space (falling)", "Wingsuit glide"], ["Z / MMB", "Weapon wheel"], ["E", "Enter / exit vehicle"], ["1-0, wheel", "Switch weapon / colour"], ["X", "Create mode"],
		["R", "Brush size · flip car"], ["TAB", "Arsenal / shop"], ["M (hold)", "City map"], ["V", "Camera view"],
		["T", "Skip time of day"], ["H", "Horn"], ["Esc", "Pause"],
	]
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	ctl.add_child(g)
	for k in keys:
		g.add_child(UI.label(k[0], 17, UI.ACCENT2, UI.heavy()))
		g.add_child(UI.label(k[1], 17, UI.FG))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(row)
	row.add_child(UI.button("RESET PROGRESS", _confirm_reset, 14))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	row.add_child(UI.button("DONE", func():
		Save.save_game()
		closed.emit()))

func _page(tabs: TabContainer, name: String) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.name = name
	tabs.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	s.add_child(v)
	return v

func _slider(parent: Control, text: String, key: String, lo: float, hi: float, step: float) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := UI.label(text, 17)
	l.custom_minimum_size = Vector2(260, 0)
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = Save.settings[key]
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(300, 24)
	h.add_child(s)
	var val := UI.label("", 17, UI.ACCENT2, UI.heavy())
	val.custom_minimum_size = Vector2(70, 0)
	h.add_child(val)
	var upd := func(x: float):
		val.text = ("%d" % x) if step >= 1.0 else ("%.2f" % x)
		Save.settings[key] = x
		_apply(key)
	s.value_changed.connect(upd)
	upd.call(s.value)

func _check(parent: Control, text: String, key: String) -> void:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = Save.settings[key]
	c.add_theme_font_size_override("font_size", 17)
	c.toggled.connect(func(on: bool):
		Save.settings[key] = on
		_apply(key))
	parent.add_child(c)

func _apply(key: String) -> void:
	Save.apply_settings()
	var g := _game
	if g == null or not is_instance_valid(g) or not g.is_loaded:
		return
	match key:
		"fov": g.player.cam.fov = Save.settings.fov
		"view": g.env.set_view_distance(Save.settings.view)
		"shadows": g.env.sun.shadow_enabled = Save.settings.shadows
		"ssao": g.env.env.ssao_enabled = Save.settings.ssao
		"day_cycle": g.env.cycle = Save.settings.day_cycle
		"first_person": g.player.first_person = Save.settings.first_person

func _confirm_reset() -> void:
	var d := ConfirmationDialog.new()
	d.dialog_text = "Erase ALL progress (Chaos, unlocks, Stars, stats)?"
	d.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(d)
	d.confirmed.connect(func():
		Save.reset_all()
		Sfx.play("boom"))
	d.popup_centered()
