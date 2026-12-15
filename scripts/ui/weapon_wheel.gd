class_name WeaponWheel
extends Control
## Hold Z (or middle mouse) for a radial menu of every owned weapon; move the
## mouse towards one and release to equip it. Works for any number of weapons.

var game: Node
var aim := Vector2.ZERO
var sel := -1
var items: Array = []

func setup(g: Node) -> void:
	game = g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func is_open() -> bool:
	return visible

func _process(_dt: float) -> void:
	var p: Player = game.player
	if p == null or game.paused:
		return
	var held := Input.is_action_pressed("weapon_wheel") and p.vehicle == null and not p.creating
	if held and not visible:
		visible = true
		aim = Vector2.ZERO
		items = p.owned_weapons()
		sel = items.find(p.arsenal.weapon_id)
		Engine.time_scale = 0.3
		Sfx.play("hover")
	elif not held and visible:
		visible = false
		Engine.time_scale = 1.0
		if sel >= 0 and sel < items.size() and items[sel] != p.arsenal.weapon_id:
			p.equip(items[sel])
			Sfx.play("click")
	if visible:
		queue_redraw()

func _input(e: InputEvent) -> void:
	if visible and e is InputEventMouseMotion:
		aim += e.relative
		if aim.length() > 120.0:
			aim = aim.normalized() * 120.0
		if aim.length() > 30.0 and not items.is_empty():
			var a := fposmod(aim.angle() + PI * 0.5 + PI / items.size(), TAU)
			var s := int(a / TAU * items.size()) % items.size()
			if s != sel:
				sel = s
				Sfx.play("hover", null, -8.0)
		get_viewport().set_input_as_handled()

func _draw() -> void:
	var c := size * 0.5
	var n := items.size()
	if n == 0:
		return
	var r_out := 230.0
	var r_in := 90.0
	draw_circle(c, r_out + 10.0, Color(0.03, 0.04, 0.06, 0.75))
	for i in n:
		var a0 := -PI * 0.5 + TAU * (i - 0.5) / n
		var a1 := a0 + TAU / n
		var pts := PackedVector2Array()
		for k in 9:
			var a := lerpf(a0, a1, k / 8.0)
			pts.append(c + Vector2(cos(a), sin(a)) * r_out)
		for k in 9:
			var a := lerpf(a1, a0, k / 8.0)
			pts.append(c + Vector2(cos(a), sin(a)) * r_in)
		var d := Catalog.weapon(items[i])
		var col := Color.html(d.color)
		draw_colored_polygon(pts, Color(col, 0.85) if i == sel else Color(0.12, 0.15, 0.2, 0.85))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1, 0.15), 2.0)
		var am := (a0 + a1) * 0.5
		var tp := c + Vector2(cos(am), sin(am)) * (r_in + r_out) * 0.5
		draw_string(UI.heavy(), tp - Vector2(50, -6), d.short, HORIZONTAL_ALIGNMENT_CENTER, 100, 16, Color.WHITE if i == sel else Color(0.8, 0.85, 0.9))
	if sel >= 0 and sel < n:
		var d := Catalog.weapon(items[sel])
		draw_string(UI.heavy(), c - Vector2(90, 4), String(d.name).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 180, 18, Color.WHITE)
		draw_string(UI.bold(), c - Vector2(90, -18), "release to equip", HORIZONTAL_ALIGNMENT_CENTER, 180, 13, Color(1, 1, 1, 0.6))
	draw_circle(c + aim * 0.6, 5.0, UI.ACCENT2)
