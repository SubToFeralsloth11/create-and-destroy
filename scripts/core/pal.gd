class_name Pal
## Voxel palette. Index 0 is air. Every voxel stores one byte = palette index.

const AIR := 0
const BEDROCK := 1
const DIRT := 2
const STONE := 3
const ASPHALT := 4
const LINE_W := 5
const LINE_Y := 6
const SIDEWALK := 7
const CURB := 8
const GRASS := 9
const GRASS2 := 10
const SAND := 11
const SEABED := 12
const CONC_L := 13
const CONC := 14
const CONC_D := 15
const BRICK := 16
const BRICK_D := 17
const GLASS := 18
const GLASS_D := 19
const GLASS_T := 20
const WHITE := 21
const BLACK := 22
const WOOD := 23
const WOOD_D := 24
const ROOF_R := 25
const ROOF_G := 26
const ROOF_B := 27
const METAL := 28
const METAL_D := 29
const YELLOW := 30
const ORANGE := 31
const RED := 32
const GREEN := 33
const BLUE := 34
const PURPLE := 35
const PINK := 36
const CYAN := 37
const LEAF := 38
const LEAF_D := 39
const TRUNK := 40
const CREAM := 41
const BEIGE := 42
const TAN := 43
const TEAL := 44
const NAVY := 45
const MAROON := 46
const OLIVE := 47
const LIME := 48
const GOLD := 49
const GREY_L := 50
const GREY := 51
const WIN_LIT := 52
const NEON_R := 53
const NEON_B := 54
const NEON_G := 55
const NEON_Y := 56
const NEON_P := 57
const LAMP := 58
const FLOWER_R := 59
const FLOWER_Y := 60
const FLOWER_P := 61
const RUST := 62
const SAND_D := 63
const TERRACOTTA := 64
const MINT := 65
const LAVENDER := 66
const PEACH := 67
const SLATE := 68
const CHARCOAL := 69
const RUNWAY := 70
const SKY := 71
const SALMON := 72
const FOREST := 73
const WATER_T := 74   # pool / fountain water (solid voxel, decorative)
const COUNT := 75

# name, sRGB hex, emission slot (0 none, see EMIT_* in the chunk shader), strength multiplier
const DEF := [
	["air", "000000", 0, 1.0],
	["bedrock", "2b2b30", 0, 0.0],
	["dirt", "7a5636", 0, 1.1],
	["stone", "8a8a8e", 0, 0.9],
	["asphalt", "3a3c42", 0, 1.0],
	["line white", "f2f2ee", 0, 1.0],
	["line yellow", "f2c12e", 0, 1.0],
	["sidewalk", "b9b4aa", 0, 1.0],
	["curb", "9a968e", 0, 1.0],
	["grass", "5fa043", 0, 1.1],
	["grass dark", "4d8a37", 0, 1.1],
	["sand", "e6d29a", 0, 1.2],
	["seabed", "a08f65", 0, 1.1],
	["concrete light", "d6d3cc", 0, 1.0],
	["concrete", "b0aca4", 0, 1.0],
	["concrete dark", "7f7c77", 0, 1.0],
	["brick", "a8513b", 0, 1.0],
	["brick dark", "7d3a2b", 0, 1.0],
	["glass", "6fa8d6", 0, 1.5],
	["glass dark", "3d6a8f", 0, 1.5],
	["glass teal", "5cc0b8", 0, 1.5],
	["white", "f4f4f0", 0, 1.0],
	["black", "1d1d21", 0, 1.0],
	["wood", "b5834e", 0, 1.2],
	["wood dark", "7a5230", 0, 1.2],
	["roof red", "b0433a", 0, 1.1],
	["roof grey", "5d6068", 0, 1.1],
	["roof brown", "6e4a35", 0, 1.1],
	["metal", "a9b0b8", 0, 0.85],
	["metal dark", "5d646c", 0, 0.85],
	["yellow", "f5cf3a", 0, 1.0],
	["orange", "ef8a2e", 0, 1.0],
	["red", "d83a34", 0, 1.0],
	["green", "3fae5a", 0, 1.0],
	["blue", "3a72d8", 0, 1.0],
	["purple", "8a4fd0", 0, 1.0],
	["pink", "ef7fb0", 0, 1.0],
	["cyan", "49c6e5", 0, 1.0],
	["leaf", "4f9a3a", 0, 1.4],
	["leaf dark", "37752c", 0, 1.4],
	["trunk", "6b4a2e", 0, 1.1],
	["cream", "f1e6c8", 0, 1.0],
	["beige", "d9c7a3", 0, 1.0],
	["tan", "c49a6c", 0, 1.0],
	["teal", "2f8f8a", 0, 1.0],
	["navy", "2a3d6b", 0, 1.0],
	["maroon", "7a2a35", 0, 1.0],
	["olive", "7d8a3a", 0, 1.0],
	["lime", "a5d63f", 0, 1.0],
	["gold", "d9a830", 0, 0.9],
	["grey light", "c8cacd", 0, 1.0],
	["grey", "8d9096", 0, 1.0],
	["lit window", "86b3d6", 1, 1.5],
	["neon red", "ff3b5c", 2, 1.3],
	["neon blue", "3bb4ff", 3, 1.3],
	["neon green", "5cff7a", 4, 1.3],
	["neon yellow", "ffe03b", 5, 1.3],
	["neon purple", "d65cff", 6, 1.3],
	["lamp", "fff4d0", 7, 1.3],
	["flower red", "e8344e", 0, 1.4],
	["flower yellow", "f7d23e", 0, 1.4],
	["flower purple", "b45ce0", 0, 1.4],
	["rust", "9c5a32", 0, 0.9],
	["sand dark", "c9b27a", 0, 1.2],
	["terracotta", "c8693f", 0, 1.0],
	["mint", "9fe0c0", 0, 1.0],
	["lavender", "b9a6e0", 0, 1.0],
	["peach", "f3b48a", 0, 1.0],
	["slate", "4f5a66", 0, 1.0],
	["charcoal", "2f3238", 0, 1.0],
	["runway", "2e3036", 0, 1.0],
	["sky blue", "9fd4f0", 0, 1.0],
	["salmon", "e88a78", 0, 1.0],
	["forest", "2f5e33", 0, 1.4],
	["water", "3d8fd1", 0, 1.6],
]

## Linear-space colours with the emission slot packed in alpha (slot / 255).
static var LIN: PackedColorArray = _build_lin()
static var SRGB: PackedColorArray = _build_srgb()
static var STRENGTH: PackedFloat32Array = _build_strength()

static func _build_lin() -> PackedColorArray:
	var a := PackedColorArray()
	for d in DEF:
		var c := Color.html(d[1]).srgb_to_linear()
		c.a = float(d[2]) / 255.0
		a.append(c)
	return a

static func _build_srgb() -> PackedColorArray:
	var a := PackedColorArray()
	for d in DEF:
		a.append(Color.html(d[1]))
	return a

static func _build_strength() -> PackedFloat32Array:
	var a := PackedFloat32Array()
	for d in DEF:
		a.append(float(d[3]))
	return a

static func is_glass(c: int) -> bool:
	return c == GLASS or c == GLASS_D or c == GLASS_T or c == WIN_LIT

## Colours offered by the Creator tool.
const BUILD := [WHITE, CONC_L, CONC, GREY, BLACK, RED, ORANGE, YELLOW, LIME, GREEN, TEAL, CYAN, BLUE, NAVY, PURPLE, PINK, BRICK, WOOD, GLASS, GOLD, NEON_R, NEON_B, NEON_G, NEON_Y, NEON_P, LAMP]
