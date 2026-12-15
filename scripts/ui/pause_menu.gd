class_name PauseMenu
extends Control
## Esc menu: resume, settings, main menu, quit.

var game: Node
var panel: VBoxContainer
var settings: SettingsPanel

func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 12)
	panel.custom_minimum_size = Vector2(380, 0)
	c.add_child(panel)
	var logo := VoxelLogo.new()
	logo.block = 7.0
	logo.custom_minimum_size = Vector2(380, 60)
	panel.add_child(logo)
	var t := UI.label("PAUSED", 22, UI.MUTED, UI.heavy())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(t)
	panel.add_child(UI.button("RESUME", close, 22))
	panel.add_child(UI.button("ARSENAL", func():
		close()
		game.hud.shop.open(), 22))
	panel.add_child(UI.button("SETTINGS", func():
		panel.visible = false
		settings.visible = true, 22))
	panel.add_child(UI.button("SAVE & MAIN MENU", func():
		Save.save_game()
		get_tree().paused = false
		game.get_parent().to_menu(), 22))
	panel.add_child(UI.button("SAVE & QUIT", func():
		Save.save_game()
		get_tree().quit(), 22))
	settings = SettingsPanel.new()
	settings.setup(g)
	settings.visible = false
	settings.closed.connect(func():
		settings.visible = false
		panel.visible = true)
	c.add_child(settings)

func _process(_dt: float) -> void:
	if Input.is_action_just_pressed("pause") and not game.hud.shop.visible:
		if visible:
			if settings.visible:
				settings.visible = false
				panel.visible = true
			else:
				close()
		else:
			open()
	if Input.is_action_just_pressed("time") and not visible and not game.hud.shop.visible:
		game.env.time_of_day = fmod(game.env.time_of_day + 3.0, 24.0)

func open() -> void:
	visible = true
	panel.visible = true
	settings.visible = false
	get_tree().paused = true
	game.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	visible = false
	get_tree().paused = false
	game.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
