class_name Minimap
extends Control
## North-up map drawn from the city layout (blocks, roads, sea, landmarks).

static var _tex: ImageTexture
static var _tex_seed := -1

const PX := 4.0   # metres per texture pixel

var game: Node
var full := false
var zoom := 0.55   # texture pixels per screen pixel (minimap)

func setup(g: Node, is_full: bool) -> void:
	game = g
	full = is_full
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if _tex == null or _tex_seed != Save.city_seed:
		_tex = ImageTexture.create_from_image(_render(g.city))
		_tex_seed = Save.city_seed

static func _render(c: CityBuilder) -> Image:
	var n := int(Vox.WX * Vox.VS / PX)
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color("3a3c42"))
	var k := Vox.VS / PX
	var water := Rect2i(int(c.water_x * k), 0, n - int(c.water_x * k), n)
	img.fill_rect(water, Color("2f6f9f"))
	var district_col := {"downtown": Color("6d7480"), "commercial": Color("8a7f6e"), "residential": Color("6f9a52"),
		"industrial": Color("7d7468"), "waterfront": Color("b8a77a")}
	for blk in c.blocks:
		var r: Rect2i = blk.rect
		var rr := Rect2i(Vector2i(Vector2(r.position) * k), Vector2i(Vector2(r.size) * k))
		img.fill_rect(rr.grow(int(CityBuilder.SW * k)), Color("a9a59c"))
		var col: Color = district_col.get(blk.district, Color("777777"))
		if blk.landmark in ["central_park", "pocket_park"]:
			col = Color("4f9a3a")
		elif blk.landmark != "":
			col = col.lightened(0.2)
		img.fill_rect(rr, col)
	for b in c.buildings:
		var mn: Vector3i = b.min
		var mx: Vector3i = b.max
		var h := clampf((mx.y - Vox.WALK) / 400.0, 0.0, 1.0)
		var rr := Rect2i(int(mn.x * k), int(mn.z * k), maxi(int((mx.x - mn.x) * k), 1), maxi(int((mx.z - mn.z) * k), 1))
		img.fill_rect(rr, Color(0.78, 0.78, 0.8).lerp(Color(0.95, 0.95, 1.0), h).darkened(0.25 - h * 0.25))
	return img

func _process(_dt: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if not Prof.on:
		_p__draw()
		return
	var _t := Time.get_ticks_usec()
	_p__draw()
	Prof.add("minimap", Time.get_ticks_usec() - _t)

func _p__draw() -> void:
	if game == null or game.player == null:
		return
	var p: Vector3 = game.player.global_position
	if game.player.vehicle:
		p = game.player.vehicle.global_position
	var tp := Vector2(p.x, p.z) / PX
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0, 0, 0, 0.6))
	var tex_size := _tex.get_size()
	var scale := (size.x / tex_size.x) if full else (1.0 / zoom)
	var origin := (size * 0.5 - tp * scale) if not full else Vector2.ZERO
	draw_texture_rect(_tex, Rect2(origin, tex_size * scale), false)
	# vehicles & landmarks
	for v in game.vehicles:
		if is_instance_valid(v) and not v.wrecked and v.get("enterable") != false:
			var vp := origin + Vector2(v.global_position.x, v.global_position.z) / PX * scale
			if r.has_point(vp):
				var col := Color("ffd23e") if v is Aircraft else (Color("4fb4ff") if v is Boat else Color("ff8a2a"))
				draw_rect(Rect2(vp - Vector2(2, 2), Vector2(4, 4)), col)
	if full:
		for blk in game.city.blocks:
			if blk.landmark != "" and blk.landmark != "pocket_park":
				var rc: Rect2i = blk.rect
				var cp := origin + Vector2(rc.get_center()) * Vox.VS / PX * scale
				draw_string(UI.bold(), cp - Vector2(40, 0), String(blk.landmark).replace("_", " ").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 80, 10, Color(1, 1, 1, 0.85))
		draw_string(UI.heavy(), Vector2(16, 30), "CITY MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	# event markers
	if game.events:
		var gt: Vector3 = game.events.golden_target()
		if gt != Vector3.INF:
			var gp := origin + Vector2(gt.x, gt.z) / PX * scale
			gp = gp.clamp(Vector2(6, 6), size - Vector2(6, 6))
			draw_circle(gp, 6.0 + sin(Time.get_ticks_msec() * 0.01) * 2.0, Color(1.0, 0.8, 0.2))
		for b in game.events._blimps:
			if is_instance_valid(b[0]) and b[1] > 0:
				var bp: Vector2 = (origin + Vector2(b[0].position.x, b[0].position.z) / PX * scale).clamp(Vector2(6, 6), size - Vector2(6, 6))
				draw_rect(Rect2(bp - Vector2(5, 3), Vector2(10, 6)), Color(1.0, 0.4, 0.6))
		if game.events._crate and is_instance_valid(game.events._crate):
			var cp: Vector2 = (origin + Vector2(game.events._crate.position.x, game.events._crate.position.z) / PX * scale).clamp(Vector2(6, 6), size - Vector2(6, 6))
			draw_rect(Rect2(cp - Vector2(4, 4), Vector2(8, 8)), Color(0.4, 1.0, 0.5))
	# player arrow
	var pp := origin + tp * scale
	var yaw: float = game.player.yaw
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(fwd.y, -fwd.x)
	var pts := PackedVector2Array([pp + fwd * 9.0, pp - fwd * 6.0 + side * 6.0, pp - fwd * 3.0, pp - fwd * 6.0 - side * 6.0])
	draw_colored_polygon(pts, Color.WHITE)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.8), 1.5)
	draw_rect(r, Color(1, 1, 1, 0.25), false, 2.0)
	if not full:
		draw_string(UI.heavy(), Vector2(size.x * 0.5 - 4, 14), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
