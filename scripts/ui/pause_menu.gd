class_name PauseMenu
extends Control
## Esc menu: resume, restart city, new game, settings, main menu, quit.

var game: Node
var panel: VBoxContainer
var settings: SettingsPanel
var _dialog: ConfirmationDialog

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
	panel.add_child(UI.button("RESTART CITY", func():
		_confirm("Rebuild city #%d from scratch?\nAll destruction is undone. Your Chaos, unlocks and Stars are kept." % Save.city_seed, func():
			Save.save_game()
			game.get_parent().restart_city("RESTARTING CITY #%d" % Save.city_seed)), 22))
	panel.add_child(UI.button("NEW GAME", func():
		_confirm("Start a new game in a brand new city?\nThis erases ALL progress: Chaos, unlocks, Stars and stats.", func():
			Save.reset_all()
			Save.city_seed = randi() % 1000000 + 1
			Save.save_game()
			game.get_parent().restart_city("NEW GAME  ·  CITY #%d" % Save.city_seed)), 22))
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

func _confirm(text: String, on_yes: Callable) -> void:
	var d := ConfirmationDialog.new()
	_dialog = d
	d.dialog_text = text
	d.ok_button_text = "YES"
	d.cancel_button_text = "CANCEL"
	add_child(d)
	d.confirmed.connect(on_yes)
	d.visibility_changed.connect(func():
		if not d.visible:
			d.queue_free())
	d.popup_centered()

func _process(_dt: float) -> void:
	if is_instance_valid(_dialog) and _dialog.visible:
		return  # Esc cancels the dialog, not the menu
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
