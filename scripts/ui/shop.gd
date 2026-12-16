class_name ShopMenu
extends Control
## TAB menu: unlock weapons, powers and vehicles, buy upgrades, spawn
## things in Create, rebirth for Stars and view stats.

const TABS := ["WEAPONS", "POWERS", "VEHICLES", "UPGRADES", "CREATE", "REBIRTH", "STATS"]

var game: Node
var tab := 0
var chaos_lbl: Label
var tab_row: HBoxContainer
var grid: GridContainer
var scroll: ScrollContainer
var info: Label

func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 70)
	m.add_theme_constant_override("margin_top", 40)
	m.add_theme_constant_override("margin_bottom", 40)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UI.shadow(UI.label("ARSENAL", 40, UI.FG, UI.heavy()))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	chaos_lbl = UI.label("", 30, UI.ACCENT2, UI.heavy())
	head.add_child(chaos_lbl)
	head.add_child(UI.button("CLOSE  [TAB]", close))
	tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 6)
	v.add_child(tab_row)
	for i in TABS.size():
		var b := UI.button(TABS[i], _set_tab.bind(i), 16)
		b.toggle_mode = true
		tab_row.add_child(b)
	info = UI.label("", 16, UI.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(info)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)

func _process(_dt: float) -> void:
	if Input.is_action_just_pressed("shop") and not game.hud.pause.visible:
		if visible:
			close()
		else:
			open()
	if visible:
		chaos_lbl.text = "◆ %s   " % Catalog.fmt(Save.chaos)
		grid.columns = clampi(int(size.x / 330.0), 2, 5)
		if Input.is_action_just_pressed("pause"):
			close()

func open(t := -1) -> void:
	if t >= 0:
		tab = t
	visible = true
	get_tree().paused = true
	game.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	Sfx.play("click")

func close() -> void:
	visible = false
	get_tree().paused = false
	game.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Save.save_game()

func _set_tab(i: int) -> void:
	tab = i
	_refresh()

func _refresh() -> void:
	for i in tab_row.get_child_count():
		(tab_row.get_child(i) as Button).button_pressed = i == tab
	for c in grid.get_children():
		c.queue_free()
	match TABS[tab]:
		"WEAPONS":
			info.text = "Unlock weapons with Chaos. Switch with 1-0 or the mouse wheel. Everything scales with your upgrades."
			for w in Catalog.WEAPONS:
				_item_card(w, "weapon")
		"POWERS":
			info.text = "Powers are always on once unlocked: Q dash, F slam, hold Space to jetpack or glide, G titan, Y bullet time, hold J laser eyes."
			for p in Catalog.POWERS:
				_item_card(p, "power")
		"VEHICLES":
			info.text = "Unlocked vehicles can be spawned from the CREATE tab. Any car in the city can be hijacked with E."
			for p in Catalog.VEHICLES:
				_item_card(p, "vehicle")
		"UPGRADES":
			info.text = "Upgrades reset when you rebirth. Prices climb with each level."
			for u in Catalog.UPGRADES:
				_upgrade_card(u)
		"CREATE":
			info.text = "Spawn things in front of you. Press X in the city for voxel building mode (LMB place, RMB erase, scroll colour, R brush)."
			for s in Creator.SPAWNS:
				_spawn_card(s)
		"REBIRTH":
			_rebirth_tab()
		"STATS":
			_stats_tab()

func _card(col: Color) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(UI.PANEL, UI.LINE, 2, 10, 14))
	pc.custom_minimum_size = Vector2(300, 190)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var sw := ColorRect.new()
	sw.color = col
	sw.custom_minimum_size = Vector2(0, 8)
	v.add_child(sw)
	return v

func _item_card(it: Dictionary, kind: String) -> void:
	var v := _card(Color.html(it.color))
	var owned := Save.level(it.id) > 0
	v.add_child(UI.label(String(it.name).to_upper(), 22, UI.FG, UI.heavy()))
	var d := UI.label(it.desc, 15, UI.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size = Vector2(260, 60)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	if kind == "weapon" and it.has("radius"):
		v.add_child(UI.label("Blast %.1f m  ·  %.1f /s" % [it.radius, 1.0 / it.cooldown], 13, UI.BLUE))
	if owned:
		if kind == "weapon":
			var eq: bool = game.player.arsenal.weapon_id == it.id
			var b := UI.button("EQUIPPED" if eq else "EQUIP", func():
				game.player.equip(it.id)
				_refresh(), 16)
			b.disabled = eq
			v.add_child(b)
		else:
			v.add_child(UI.label("✓ UNLOCKED", 18, UI.GOOD, UI.heavy()))
	else:
		var price: float = it.price
		var b := UI.button("UNLOCK  ◆ %s" % Catalog.fmt(price), func():
			if Save.spend(price):
				Save.owned[it.id] = 1
				Sfx.play("unlock")
				if kind == "weapon":
					game.player.equip(it.id)
				game.banner("%s UNLOCKED" % String(it.name).to_upper(), "")
				Save.save_game()
			else:
				Sfx.play("error")
			_refresh(), 16)
		b.disabled = Save.chaos < price
		v.add_child(b)

func _upgrade_card(u: Dictionary) -> void:
	var v := _card(Color.html(u.color))
	var lvl := Save.level(u.id)
	var h := HBoxContainer.new()
	var n := UI.label(String(u.name).to_upper(), 22, UI.FG, UI.heavy())
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	h.add_child(UI.label("LV %d/%d" % [lvl, u.max], 16, UI.ACCENT2, UI.heavy()))
	v.add_child(h)
	var d := UI.label(u.desc, 15, UI.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(d)
	var pips := HBoxContainer.new()
	for i in u.max:
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(14, 8)
		r.color = Color.html(u.color) if i < lvl else UI.LINE
		pips.add_child(r)
	v.add_child(pips)
	if lvl >= u.max:
		v.add_child(UI.label("MAXED", 18, UI.GOOD, UI.heavy()))
		return
	var price := Catalog.upgrade_price(u, lvl)
	var b := UI.button("UPGRADE  ◆ %s" % Catalog.fmt(price), func():
		if Save.spend(price):
			Save.owned[u.id] = lvl + 1
			Sfx.play("unlock")
			Save.save_game()
		else:
			Sfx.play("error")
		_refresh(), 16)
	b.disabled = Save.chaos < price
	v.add_child(b)

func _spawn_card(s: Dictionary) -> void:
	var cols := {"Props": Color("d83a34"), "Structures": Color("b0aca4"), "Vehicles": Color("3a72d8")}
	var v := _card(cols.get(s.group, UI.ACCENT))
	v.get_parent().custom_minimum_size = Vector2(300, 130)
	v.add_child(UI.label(String(s.name).to_upper(), 20, UI.FG, UI.heavy()))
	v.add_child(UI.label(s.group, 14, UI.MUTED))
	var ok: bool = game.creator.can_spawn(s)
	var b := UI.button("SPAWN" if ok else "LOCKED (unlock in VEHICLES)", func():
		close()
		game.creator.spawn(s.id), 16)
	b.disabled = not ok or game.player.vehicle != null
	v.add_child(b)

func _rebirth_tab() -> void:
	var need := Catalog.rebirth_need(Save.rebirths)
	var stars := Catalog.rebirth_stars(Save.run_chaos, Save.rebirths)
	info.text = "Rebirth wipes your Chaos, weapons and upgrades and drops you into a brand new city, but you keep Stars. Each Star adds +5%% Chaos forever, and Stars buy permanent perks below.\nThis life: ◆ %s / %s needed  ·  Rebirths: %d  ·  Stars to spend: ★ %d" % [Catalog.fmt(Save.run_chaos), Catalog.fmt(need), Save.rebirths, Save.stars]
	var v := _card(UI.ACCENT2)
	v.add_child(UI.label("REBIRTH", 26, UI.ACCENT2, UI.heavy()))
	var p := UI.bar(UI.ACCENT2, 12)
	p.value = clampf(Save.run_chaos / need, 0.0, 1.0)
	v.add_child(p)
	v.add_child(UI.label("Gain ★ %d Stars and a new city" % stars if stars > 0 else "Earn %s more Chaos this life" % Catalog.fmt(need - Save.run_chaos), 16, UI.FG))
	var b := UI.button("REBIRTH NOW", func():
		var got: int = game.chaos.rebirth()
		if got > 0:
			Sfx.play("rebirth")
			close()
			game.get_parent().rebirth_restart(got), 18)
	b.disabled = stars <= 0
	v.add_child(b)
	for pk in Catalog.PERKS:
		var c := _card(Color("ffd23e"))
		var lvl := Save.perk(pk.id)
		c.add_child(UI.label("★ " + String(pk.name).to_upper(), 20, UI.FG, UI.heavy()))
		var d := UI.label(pk.desc, 15, UI.MUTED)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD
		d.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.add_child(d)
		c.add_child(UI.label("LV %d/%d" % [lvl, pk.max], 14, UI.ACCENT2))
		if lvl >= pk.max:
			c.add_child(UI.label("MAXED", 18, UI.GOOD, UI.heavy()))
			continue
		var pb := UI.button("BUY  ★ %d" % pk.price, func():
			if Save.stars >= pk.price:
				Save.stars -= pk.price
				Save.perks[pk.id] = lvl + 1
				Sfx.play("unlock")
				Save.save_game()
				if pk.id == "golden":
					game.player.equip(game.player.arsenal.weapon_id)
			_refresh(), 16)
		pb.disabled = Save.stars < pk.price
		c.add_child(pb)

func _stats_tab() -> void:
	info.text = "Your career of chaos."
	var s := Save.stats
	var rows := [
		["Lifetime Chaos", Catalog.fmt(Save.lifetime_chaos)], ["Rank", Catalog.rank(Save.lifetime_chaos)[1]],
		["Voxels destroyed", Catalog.fmt(s.voxels)], ["Glass shattered", Catalog.fmt(s.glass)],
		["Buildings wrecked", Catalog.fmt(s.buildings)], ["Vehicles wrecked", Catalog.fmt(s.cars)],
		["Aircraft downed", Catalog.fmt(s.planes)], ["People sent flying", Catalog.fmt(s.people)],
		["Best combo", "x%d" % int(s.best_combo)], ["Challenges done", Catalog.fmt(s.get("challenges_done", 0))],
		["Rebirths", str(Save.rebirths)], ["Stars earned", str(Save.stars_total)],
		["Time played", "%dh %dm" % [int(s.time) / 3600, (int(s.time) % 3600) / 60]],
	]
	for r in rows:
		var v := _card(UI.LINE)
		v.get_parent().custom_minimum_size = Vector2(300, 90)
		v.add_child(UI.label(String(r[0]).to_upper(), 14, UI.MUTED, UI.heavy()))
		v.add_child(UI.label(str(r[1]), 28, UI.FG, UI.heavy()))
