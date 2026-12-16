class_name Hud
extends CanvasLayer
## In-game HUD: Chaos counter, rank, combo meter, challenges, hotbar,
## crosshair, building health, popups, banners, minimap, hints and menus.

var game: Node
var root: Control
var chaos_lbl: Label
var rank_lbl: Label
var rank_bar: ProgressBar
var combo_box: Control
var combo_lbl: Label
var combo_bar: ProgressBar
var chal_box: VBoxContainer
var hotbar: HBoxContainer
var cross: Control
var target_box: PanelContainer
var target_lbl: Label
var target_bar: ProgressBar
var hint_lbl: Label
var power_lbl: Label
var popups: Control
var banner_box: VBoxContainer
var banner_t := 0.0
var flash_rect: ColorRect
var minimap: Minimap
var fps_lbl: Label
var shop: ShopMenu
var pause: PauseMenu
var full_map: Minimap
var unlock_toast: Label
var wheel: WeaponWheel
var _hint_t := 0.0
var _aim_t := 0.0
var _shown_chaos := 0.0
var _last_hotbar := ""
var _afford_seen := {}

func setup(g: Node) -> void:
	game = g
	layer = 5
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	add_child(root)
	_build_top_left()
	_build_combo()
	_build_challenges()
	_build_event()
	_build_hotbar()
	_build_center()
	minimap = Minimap.new()
	minimap.setup(g, false)
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-236, 16)
	minimap.size = Vector2(220, 220)
	root.add_child(minimap)
	full_map = Minimap.new()
	full_map.setup(g, true)
	full_map.set_anchors_preset(Control.PRESET_CENTER)
	full_map.size = Vector2(760, 760)
	full_map.position = Vector2(-380, -380)
	full_map.visible = false
	root.add_child(full_map)
	popups = Control.new()
	popups.set_anchors_preset(Control.PRESET_FULL_RECT)
	popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(popups)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)
	fps_lbl = UI.label("", 14, UI.MUTED)
	fps_lbl.position = Vector2(16, 0)
	fps_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	fps_lbl.position = Vector2(16, -26)
	root.add_child(fps_lbl)
	unlock_toast = UI.shadow(UI.label("", 18, UI.ACCENT2, UI.heavy()))
	unlock_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	unlock_toast.position = Vector2(-300, -150)
	unlock_toast.size = Vector2(600, 30)
	unlock_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(unlock_toast)
	wheel = WeaponWheel.new()
	wheel.setup(g)
	root.add_child(wheel)
	shop = ShopMenu.new()
	shop.setup(g)
	root.add_child(shop)
	pause = PauseMenu.new()
	pause.setup(g)
	root.add_child(pause)
	g.chaos.popup.connect(_on_popup)
	g.chaos.combo_changed.connect(_on_combo)
	g.chaos.challenge_done.connect(_on_challenge)
	_refresh_challenges()
	if not Save.tutorial_done:
		_tutorial()

# ---------------------------------------------------------------- layout

func _build_top_left() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.08, 0.1, 0.72), UI.LINE, 2, 10, 14))
	pc.position = Vector2(16, 16)
	root.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var icon := UI.label("◆", 26, UI.ACCENT, UI.heavy())
	h.add_child(icon)
	chaos_lbl = UI.label("0", 34, UI.FG, UI.heavy())
	h.add_child(chaos_lbl)
	h.add_child(UI.label(" CHAOS", 15, UI.MUTED, UI.heavy()))
	rank_lbl = UI.label("", 15, UI.ACCENT2, UI.heavy())
	v.add_child(rank_lbl)
	rank_bar = UI.bar(UI.ACCENT2, 6)
	rank_bar.custom_minimum_size = Vector2(240, 6)
	v.add_child(rank_bar)
	power_lbl = UI.label("", 14, UI.BLUE)
	v.add_child(power_lbl)

func _build_combo() -> void:
	combo_box = VBoxContainer.new()
	combo_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_box.position = Vector2(-140, 18)
	combo_box.size = Vector2(280, 70)
	combo_box.alignment = BoxContainer.ALIGNMENT_CENTER
	combo_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(combo_box)
	combo_lbl = UI.shadow(UI.label("", 40, UI.ACCENT2, UI.heavy()))
	combo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_box.add_child(combo_lbl)
	combo_bar = UI.bar(UI.ACCENT, 8)
	combo_box.add_child(combo_bar)
	combo_box.visible = false
	banner_box = VBoxContainer.new()
	banner_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_box.position = Vector2(-500, 130)
	banner_box.size = Vector2(1000, 110)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_box)

var ev_box: PanelContainer
var ev_title: Label
var ev_detail: Label
var ev_bar: ProgressBar
var ev_prog: ProgressBar

func _build_event() -> void:
	ev_box = PanelContainer.new()
	ev_box.add_theme_stylebox_override("panel", UI.box(Color(0.25, 0.12, 0.02, 0.85), UI.ACCENT2, 2, 10, 12))
	ev_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	ev_box.position = Vector2(16, 150)
	ev_box.custom_minimum_size = Vector2(300, 0)
	root.add_child(ev_box)
	var v := VBoxContainer.new()
	ev_box.add_child(v)
	ev_title = UI.label("", 20, UI.ACCENT2, UI.heavy())
	v.add_child(ev_title)
	ev_detail = UI.label("", 14, UI.FG)
	ev_detail.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(ev_detail)
	ev_prog = UI.bar(UI.GOOD, 8)
	v.add_child(ev_prog)
	ev_bar = UI.bar(UI.ACCENT, 5)
	v.add_child(ev_bar)
	ev_box.visible = false

func _event_panel() -> void:
	var e: Events = game.events
	ev_box.visible = e.active()
	if not e.active():
		return
	ev_title.text = "★ %s  ·  %ds" % [e.title, int(ceil(e.time_left))]
	ev_detail.text = e.detail
	ev_bar.value = e.time_left / e.duration
	ev_prog.visible = e.kind in ["rampage", "blimps", "golden"]
	if ev_prog.visible:
		ev_prog.value = clampf(e.progress / maxf(e.goal, 0.001), 0.0, 1.0)

func _build_challenges() -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.08, 0.1, 0.62), UI.LINE, 2, 10, 12))
	pc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pc.position = Vector2(-300, 250)
	pc.custom_minimum_size = Vector2(284, 0)
	root.add_child(pc)
	var v := VBoxContainer.new()
	pc.add_child(v)
	v.add_child(UI.label("CHALLENGES", 13, UI.MUTED, UI.heavy()))
	chal_box = VBoxContainer.new()
	chal_box.add_theme_constant_override("separation", 6)
	v.add_child(chal_box)

func _build_hotbar() -> void:
	hotbar = HBoxContainer.new()
	hotbar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hotbar.add_theme_constant_override("separation", 5)
	hotbar.offset_top = -96
	hotbar.offset_bottom = -16
	hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hotbar)
	hint_lbl = UI.shadow(UI.label("", 18, UI.FG, UI.heavy()))
	hint_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint_lbl.position = Vector2(-400, -128)
	hint_lbl.size = Vector2(800, 26)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint_lbl)

func _build_center() -> void:
	cross = Crosshair.new()
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cross)
	target_box = PanelContainer.new()
	target_box.add_theme_stylebox_override("panel", UI.box(Color(0.06, 0.08, 0.1, 0.7), UI.LINE, 1, 8, 10))
	target_box.set_anchors_preset(Control.PRESET_CENTER)
	target_box.position = Vector2(-130, 40)
	target_box.custom_minimum_size = Vector2(260, 0)
	root.add_child(target_box)
	var v := VBoxContainer.new()
	target_box.add_child(v)
	target_lbl = UI.label("", 15, UI.FG, UI.heavy())
	target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(target_lbl)
	target_bar = UI.bar(UI.BAD, 8)
	v.add_child(target_bar)
	target_box.visible = false

# ---------------------------------------------------------------- per frame

func _process(dt: float) -> void:
	if not Prof.on:
		_p__process(dt)
		return
	var _t := Time.get_ticks_usec()
	_p__process(dt)
	Prof.add("hud", Time.get_ticks_usec() - _t)

func _p__process(dt: float) -> void:
	if game.player == null:
		return
	_shown_chaos = lerpf(_shown_chaos, Save.chaos, clampf(dt * 10.0, 0.0, 1.0))
	if absf(_shown_chaos - Save.chaos) < 1.0:
		_shown_chaos = Save.chaos
	chaos_lbl.text = Catalog.fmt(_shown_chaos)
	var rk := Catalog.rank(Save.lifetime_chaos)
	var stars := ("  ★%d" % Save.stars_total) if Save.stars_total > 0 else ""
	rank_lbl.text = "%s%s" % [String(rk[1]).to_upper(), stars]
	if rk[2] > 0:
		var lo: float = Catalog.RANKS[rk[0]][0]
		rank_bar.value = (Save.lifetime_chaos - lo) / (rk[2] - lo)
	else:
		rank_bar.value = 1.0
	_powers()
	_event_panel()
	_hotbar()
	_hint_t -= dt
	if _hint_t <= 0.0:
		_hint_t = 0.2
		_hints()
	_aim(dt)
	fps_lbl.visible = Save.settings.show_fps
	if fps_lbl.visible:
		fps_lbl.text = "%d FPS  ·  %d chunks" % [Engine.get_frames_per_second(), game.world.chunks.size()]
	if banner_t > 0.0:
		banner_t -= dt
		banner_box.modulate.a = clampf(banner_t * 2.0, 0.0, 1.0)
	flash_rect.color.a = maxf(flash_rect.color.a - dt * 0.8, 0.0)
	full_map.visible = Input.is_action_pressed("map") and not shop.visible
	minimap.visible = not full_map.visible
	_afford_check()
	if Input.is_action_just_pressed("create") and not shop.visible and not pause.visible and game.player.vehicle == null:
		game.creator.set_active(not game.player.creating)
		banner("CREATE MODE" if game.player.creating else "DESTROY MODE", "Paint voxels with LMB, erase with RMB, scroll for colour, R for brush size. TAB > Create to spawn things." if game.player.creating else "")

func _powers() -> void:
	var p: Player = game.player
	var bits := []
	if p.titan_t > 0.0:
		bits.append("TITAN %.0fs" % p.titan_t)
	if Save.level("jetpack") > 0:
		bits.append("JET %d%%" % int(p.jet_fuel * 100))
	if Save.level("dash") > 0:
		bits.append("DASH " + ("READY" if p.dash_cd <= 0.0 else "%.1f" % p.dash_cd))
	if Save.level("bullet_time") > 0:
		bits.append("SLOW-MO %.0fs" % p.bt_t if p.bt_t > 0.0 else ("SLOW-MO [Y] " + ("READY" if p.bt_cd <= 0.0 else "%.0f" % p.bt_cd)))
	if Save.level("laser_eyes") > 0:
		bits.append("EYES [J]")
	if p.gliding:
		bits.append("GLIDING")
	if game.events.trial_id != "":
		bits.append("TRIAL %.0fs" % game.events.trial_left)
	var burning: int = game.fire.burning()
	if burning > 0:
		bits.append("FIRE x%d" % burning)
	power_lbl.text = "  ·  ".join(bits)

func _hotbar() -> void:
	var p: Player = game.player
	var key := ""
	if p.creating:
		key = "c%d_%d" % [game.creator.color_i, game.creator.brush_i]
	else:
		key = p.arsenal.weapon_id + str(p.owned_weapons().size())
	if key == _last_hotbar:
		_cooldowns()
		return
	_last_hotbar = key
	for c in hotbar.get_children():
		c.queue_free()
	if p.creating:
		var i := 0
		for ci in Pal.BUILD:
			var r := ColorRect.new()
			r.color = Pal.SRGB[ci]
			r.custom_minimum_size = Vector2(26, 26) if i != game.creator.color_i else Vector2(36, 36)
			hotbar.add_child(r)
			i += 1
		hotbar.add_child(UI.label("  BRUSH %d" % game.creator.brush(), 18, UI.FG, UI.heavy()))
		return
	var k := 1
	for id in p.owned_weapons():
		var d := Catalog.weapon(id)
		var sel: bool = id == p.arsenal.weapon_id
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UI.box(Color(0.08, 0.1, 0.13, 0.85) if not sel else Color(0.2, 0.12, 0.05, 0.92), UI.ACCENT if sel else UI.LINE, 3 if sel else 1, 8, 8))
		var many := p.owned_weapons().size() > 12
		pc.custom_minimum_size = Vector2((70 if sel else 54) if many else (84 if sel else 70), 64)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		pc.add_child(v)
		var sw := ColorRect.new()
		sw.color = Color.html(d.color)
		sw.custom_minimum_size = Vector2(0, 14)
		v.add_child(sw)
		var n := UI.label(d.short, 10 if many else 11, UI.FG if sel else UI.MUTED, UI.heavy())
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.clip_text = true
		v.add_child(n)
		var kl := UI.label(str(k % 10) if k <= 10 else ("-" if k == 11 else ("=" if k == 12 else "Z")), 11, UI.MUTED)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(kl)
		pc.set_meta("id", id)
		hotbar.add_child(pc)
		k += 1
	var wl := UI.label("  Z / MMB\n  WHEEL", 11, UI.MUTED, UI.heavy())
	hotbar.add_child(wl)

func _cooldowns() -> void:
	var p: Player = game.player
	if p.creating:
		return
	var d := p.arsenal.def()
	for c in hotbar.get_children():
		if c.get_meta("id", "") == p.arsenal.weapon_id:
			var f: float = clampf(p.arsenal.cooldown / maxf(d.cooldown, 0.01), 0.0, 1.0)
			c.modulate = Color(1, 1, 1, 1.0 - f * 0.5)

func _hints() -> void:
	var p: Player = game.player
	if p.vehicle != null:
		var k: String = p.vehicle.kind
		var t := "E exit  ·  W/S throttle  ·  A/D steer  ·  Space brake  ·  H horn"
		if p.vehicle is Aircraft:
			t = "E exit  ·  W/S throttle  ·  mouse steers  ·  LMB fire" if k != "heli" else "E exit  ·  WASD fly  ·  Space up / Ctrl down  ·  LMB rockets"
		elif k == "tank":
			t += "  ·  LMB cannon"
		elif p.vehicle is Boat:
			t = "E exit  ·  W/S throttle  ·  A/D steer"
		hint_lbl.text = t
		return
	var v: Node = null
	for o in game.vehicles:
		if is_instance_valid(o) and not o.wrecked and o.get("enterable") != false and o.global_position.distance_to(p.global_position) < 5.0 + o.size_radius() * 0.5:
			v = o
			break
	if v:
		hint_lbl.text = "Press E to take the %s" % String(v.kind).capitalize()
	else:
		var near := false
		for c in game.traffic.cars:
			if c.node.position.distance_to(p.global_position) < 5.0:
				near = true
				break
		hint_lbl.text = "Press E to hijack the car" if near else ""

func _aim(dt: float) -> void:
	_aim_t -= dt
	if _aim_t > 0.0:
		return
	_aim_t = 0.2
	var p: Player = game.player
	if p.vehicle != null:
		target_box.visible = false
		return
	var hit: Dictionary = game.world.raycast(p.cam.global_position, -p.cam.global_basis.z, 150.0)
	target_box.visible = false
	if not hit.hit:
		return
	var v: Vector3i = hit.voxel
	var ids: Array[int] = game.world.buildings_near(v, v)
	for id in ids:
		var b: Dictionary = game.city.buildings[id - 1]
		var mn: Vector3i = b.min
		var mx: Vector3i = b.max
		if v.x >= mn.x and v.x < mx.x and v.y >= mn.y and v.y < mx.y and v.z >= mn.z and v.z < mx.z:
			var hp: float = game.chaos.building_health(id)
			if hp <= 0.0:
				return
			target_box.visible = true
			target_lbl.text = String(b.label).to_upper()
			target_bar.value = hp
			return

func _afford_check() -> void:
	for list in [Catalog.WEAPONS, Catalog.POWERS]:
		for it in list:
			if Save.level(it.id) == 0 and it.price > 0 and Save.chaos >= it.price and not _afford_seen.has(it.id):
				_afford_seen[it.id] = true
				unlock_toast.text = "NEW UNLOCK AVAILABLE: %s  ·  press TAB" % String(it.name).to_upper()
				unlock_toast.modulate.a = 1.0
				Sfx.play("coin", null, -4.0)
	unlock_toast.modulate.a = maxf(unlock_toast.modulate.a - get_process_delta_time() * 0.15, 0.0)

# ---------------------------------------------------------------- events

func _on_popup(text: String, value: float, pos: Vector3, kind: int) -> void:
	var cam: Camera3D = game.player.cam
	var sp := root.size * 0.5 + Vector2(randf_range(-60, 60), randf_range(-80, -20))
	if pos != Vector3.ZERO and not cam.is_position_behind(pos) and kind == 0:
		sp = cam.unproject_position(pos)
	var s := ("+" + Catalog.fmt(value)) if text == "" else ("%s  +%s" % [text, Catalog.fmt(value)])
	var fsize: int = [22, 30, 40][kind]
	var col: Color = [UI.ACCENT2, UI.ACCENT, UI.GOOD][kind]
	var l := UI.shadow(UI.label(s, fsize, col, UI.heavy()))
	popups.add_child(l)
	if kind == 2:
		sp = Vector2(root.size.x * 0.5, root.size.y * 0.32)
		Sfx.play("coin", null, -2.0, 0.8)
	l.position = sp - Vector2(l.get_minimum_size().x * 0.5, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - (60 if kind == 0 else 90), 1.1 if kind == 0 else 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1 if kind == 0 else 2.2).set_delay(0.4 if kind == 0 else 1.2)
	tw.tween_callback(l.queue_free)
	if popups.get_child_count() > 40:
		popups.get_child(0).queue_free()

func _on_combo(combo: int, mult: float, frac: float) -> void:
	combo_box.visible = combo > 1
	combo_lbl.text = "x%d COMBO  ·  %.1fx" % [combo, mult]
	combo_bar.value = frac
	var heat := clampf(combo / 40.0, 0.0, 1.0)
	combo_lbl.add_theme_color_override("font_color", UI.ACCENT2.lerp(UI.BAD, heat))
	combo_lbl.add_theme_font_size_override("font_size", 34 + int(heat * 14))

func _on_challenge(text: String, reward: float) -> void:
	banner("CHALLENGE COMPLETE", "%s  ·  +%s Chaos" % [text, Catalog.fmt(reward)])
	Sfx.play("challenge")
	_refresh_challenges()

func _refresh_challenges() -> void:
	for c in chal_box.get_children():
		c.queue_free()
	for c in Save.challenges:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		var h := HBoxContainer.new()
		var t := UI.label(c.text, 14, UI.FG)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		h.add_child(UI.label("+" + Catalog.fmt(c.reward), 13, UI.GOOD, UI.heavy()))
		v.add_child(h)
		var b := UI.bar(UI.BLUE, 5)
		b.set_meta("c", c)
		v.add_child(b)
		chal_box.add_child(v)
	_update_chal_bars()

func _update_chal_bars() -> void:
	for v in chal_box.get_children():
		var b: ProgressBar = v.get_child(1)
		var c: Dictionary = b.get_meta("c")
		b.value = clampf(float(c.progress) / float(c.goal), 0.0, 1.0)

func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 15 == 0:
		_update_chal_bars()

func banner(title: String, sub: String) -> void:
	for c in banner_box.get_children():
		c.queue_free()
	var t := UI.shadow(UI.label(title, 46, UI.FG, UI.heavy()), 4)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.add_child(t)
	if sub != "":
		var s := UI.shadow(UI.label(sub, 20, UI.ACCENT2, UI.bold()))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD
		banner_box.add_child(s)
	banner_t = 3.5
	banner_box.modulate.a = 1.0
	banner_box.scale = Vector2(1.15, 1.15)
	banner_box.pivot_offset = banner_box.size * 0.5
	banner_box.create_tween().tween_property(banner_box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)

func flash(a: float) -> void:
	flash_rect.color.a = a

func _tutorial() -> void:
	var steps := [
		["WELCOME TO THE CITY", "Everything here can be destroyed. Left-click to swing your sledgehammer."],
		["EARN CHAOS", "Destruction earns Chaos. Chain it fast for combos. Press TAB to spend it on new weapons."],
		["NOTHING FLOATS", "Every block needs support. Cut through a building and everything above breaks off and falls."],
		["CREATE TOO", "Press X for Create mode: build with voxels and spawn props, structures and vehicles."],
		["GET MOVING", "Press E near any car to drive it. Planes wait at the airport in the south-west."],
	]
	var i := 0
	for s in steps:
		get_tree().create_timer(1.5 + i * 6.5).timeout.connect(banner.bind(s[0], s[1]))
		i += 1
	Save.tutorial_done = true

class Crosshair extends Control:
	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var g := Game.inst
		if g == null or g.player == null or g.player.vehicle != null and not (g.player.vehicle is Aircraft or g.player.vehicle.kind == "tank"):
			return
		var c := Color(1, 1, 1, 0.9)
		var gap := 6.0
		if g.player.creating:
			draw_rect(Rect2(-5, -5, 10, 10), c, false, 2.0)
			return
		var cd: float = g.player.arsenal.cooldown
		gap += cd * 20.0
		for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_line(d * gap, d * (gap + 9.0), Color(0, 0, 0, 0.6), 4.0)
			draw_line(d * gap, d * (gap + 9.0), c, 2.0)
		draw_circle(Vector2.ZERO, 1.6, c)
