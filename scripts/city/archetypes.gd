class_name Archetypes
## Fills ordinary city blocks with buildings. (placeholder, replaced by content pass)

static func fill_block(b: CityBuilder, r: Rect2i, district: String, rng: RandomNumberGenerator) -> void:
	var y := Vox.WALK
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.CONC_L)
	var h := 40
	match district:
		"downtown": h = rng.randi_range(160, 420)
		"commercial": h = rng.randi_range(48, 140)
		_: h = rng.randi_range(24, 60)
	b.begin_building("office", "Office")
	b.shell(r.position.x + 8, y, r.position.y + 8, r.size.x - 16, h, r.size.y - 16, Pal.CONC, Pal.GLASS, Pal.CONC_D)
	b.end_building()
