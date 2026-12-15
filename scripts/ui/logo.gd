class_name VoxelLogo
extends Control
## "CREATE & DESTROY" built from chunky 3D-looking voxel blocks. Every few
## seconds DESTROY blows apart and rebuilds itself.

const WORDS := [["CREATE", Color("3fd47a")], ["&", Color("eef2f6")], ["DESTROY", Color("ff8a2a")]]

var block := 14.0
var blocks: Array = []   # [home: Vector2, pos: Vector2, vel: Vector2, col: Color, word: int, rot: float, spin: float]
var _t := 0.0
var _state := 0          # 0 idle, 1 exploding, 2 rebuilding
var _st := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	resized.connect(_build)

func _build() -> void:
	blocks.clear()
	var widths := []
	var total := 0.0
	for w in WORDS:
		var ww: float = CityBuilder.text_width(w[0]) * block
		widths.append(ww)
		total += ww
	total += block * 4.0 * (WORDS.size() - 1)
	custom_minimum_size = Vector2(total, block * 7)
	var x := (size.x - total) * 0.5
	var y := (size.y - block * 5) * 0.5
	for wi in WORDS.size():
		var word: String = WORDS[wi][0]
		var col: Color = WORDS[wi][1]
		var cx := x
		for ch in word:
			var g: Array = CityBuilder.FONT.get(ch, CityBuilder.FONT["?"])
			for gy in 5:
				for gx in 3:
					if g[gy][gx] == "1":
						var home := Vector2(cx + gx * block, y + gy * block)
						var shade := col.lightened(0.08 * (2 - gy) * 0.5)
						blocks.append([home, home, Vector2.ZERO, shade, wi, 0.0, 0.0])
			cx += 4 * block
		x += widths[wi] + block * 4.0

func _process(dt: float) -> void:
	_t += dt
	_st += dt
	match _state:
		0:
			if _st > 4.5:
				_state = 1
				_st = 0.0
				var c := Vector2(size.x * 0.72, size.y * 0.5)
				for b in blocks:
					if b[4] == 2:
						var d: Vector2 = b[1] - c
						b[2] = d.normalized() * randf_range(250.0, 700.0) + Vector2(0, -randf_range(150.0, 450.0))
						b[6] = randf_range(-12.0, 12.0)
		1:
			for b in blocks:
				if b[4] == 2:
					b[2].y += 1100.0 * dt
					b[1] += b[2] * dt
					b[5] += b[6] * dt
			if _st > 1.1:
				_state = 2
				_st = 0.0
		2:
			var done := true
			for b in blocks:
				if b[4] == 2:
					b[1] = b[1].lerp(b[0], clampf(dt * 7.0, 0.0, 1.0))
					b[5] = lerpf(b[5], 0.0, clampf(dt * 7.0, 0.0, 1.0))
					if b[1].distance_to(b[0]) > 0.5:
						done = false
			if done or _st > 2.0:
				for b in blocks:
					b[1] = b[0]
					b[5] = 0.0
				_state = 0
				_st = 0.0
	queue_redraw()

func _draw() -> void:
	var s := block
	var depth := s * 0.35
	for b in blocks:
		var p: Vector2 = b[1]
		var c: Color = b[3]
		var bob := sin(_t * 2.0 + p.x * 0.01) * 2.0 if _state == 0 else 0.0
		p.y += bob
		if b[5] != 0.0:
			draw_set_transform(p + Vector2(s, s) * 0.5, b[5], Vector2.ONE)
			draw_rect(Rect2(-Vector2(s, s) * 0.5, Vector2(s, s)), c)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			continue
		# shadow + side faces for a chunky 3D look
		draw_rect(Rect2(p + Vector2(depth, depth) + Vector2(3, 3), Vector2(s, s)), Color(0, 0, 0, 0.35))
		draw_colored_polygon(PackedVector2Array([p + Vector2(s, 0), p + Vector2(s + depth, depth), p + Vector2(s + depth, s + depth), p + Vector2(s, s)]), c.darkened(0.45))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, s), p + Vector2(s, s), p + Vector2(s + depth, s + depth), p + Vector2(depth, s + depth)]), c.darkened(0.3))
		draw_rect(Rect2(p, Vector2(s, s)), c)
		draw_rect(Rect2(p, Vector2(s, s * 0.22)), c.lightened(0.25))
