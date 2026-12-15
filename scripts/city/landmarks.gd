class_name Landmarks
## Unique places: airport, harbour, stadium, park... (placeholder, replaced by content pass)

static func build(b: CityBuilder, name: String, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.GRASS)
	if name == "city_hall":
		b.player_spawn = Vector3(r.get_center().x, Vox.WALK, r.get_center().y)

static func airport(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, Pal.GRASS)
	b.box(r.position.x + 60, 14, r.get_center().y - 30, r.size.x - 120, 3, 60, Pal.RUNWAY)
	b.spawn("plane", Vector3(r.position.x + 120, Vox.WALK, r.get_center().y), PI * 0.5)

static func harbor(b: CityBuilder, r: Rect2i, rng: RandomNumberGenerator) -> void:
	b.box(r.position.x, 14, r.position.y, b.water_x - r.position.x, 3, r.size.y, Pal.SAND)
