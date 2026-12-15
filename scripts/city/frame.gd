class_name CityFrame
extends RefCounted
## A lot seen from its street. Local coordinates: u runs along the street
## (left to right for someone standing on the street looking at the lot),
## v runs from the street (v = 0) into the lot. y stays world y.
## Every drawing call maps local boxes to world boxes on the builder.

var b: CityBuilder
var r: Rect2i
var face: String   # side of the lot that touches the street ("+z" = street at high z)
var W: int         # lot width along u
var D: int         # lot depth along v
var ux := 1        # world step of +u
var uz := 0
var vx := 0        # world step of +v
var vz := 1
var ox := 0        # world cell of local (0, 0)
var oz := 0

func _init(builder: CityBuilder, rect: Rect2i, street_face: String) -> void:
	b = builder
	r = rect
	face = street_face
	match face:
		"+z":
			ux = 1; uz = 0; vx = 0; vz = -1
			ox = r.position.x; oz = r.end.y - 1
			W = r.size.x; D = r.size.y
		"-z":
			ux = -1; uz = 0; vx = 0; vz = 1
			ox = r.end.x - 1; oz = r.position.y
			W = r.size.x; D = r.size.y
		"-x":
			ux = 0; uz = 1; vx = 1; vz = 0
			ox = r.position.x; oz = r.position.y
			W = r.size.y; D = r.size.x
		_:
			ux = 0; uz = -1; vx = -1; vz = 0
			ox = r.end.x - 1; oz = r.end.y - 1
			W = r.size.y; D = r.size.x

func along_x() -> bool:
	return ux != 0

func wx(u: int, v: int) -> int:
	return ox + ux * u + vx * v

func wz(u: int, v: int) -> int:
	return oz + uz * u + vz * v

func wpos(u: float, y: float, v: float) -> Vector3:
	## World position (voxel units, float) of a local point; cell (0,0) spans u,v in [0,1).
	var cx := ox + 0.5 + ux * (u - 0.5) + vx * (v - 0.5)
	var cz := oz + 0.5 + uz * (u - 0.5) + vz * (v - 0.5)
	return Vector3(cx, y, cz)

func yaw(du: float, dv: float) -> float:
	## World yaw (forward = (sin, cos)) of a local direction.
	var dx := ux * du + vx * dv
	var dz := uz * du + vz * dv
	return atan2(dx, dz)

func yaw_street() -> float:
	return yaw(0, -1)

func dir(local: String) -> String:
	## Maps "+u", "-u", "+v", "-v" to world "+x"/"-x"/"+z"/"-z".
	var dx := 0
	var dz := 0
	match local:
		"+u": dx = ux; dz = uz
		"-u": dx = -ux; dz = -uz
		"+v": dx = vx; dz = vz
		_: dx = -vx; dz = -vz
	if dx > 0: return "+x"
	if dx < 0: return "-x"
	if dz > 0: return "+z"
	return "-z"

func _rect(u: int, v: int, w: int, d: int) -> Rect2i:
	var x0 := ox + ux * u + vx * v
	var z0 := oz + uz * u + vz * v
	var x1 := ox + ux * (u + w - 1) + vx * (v + d - 1)
	var z1 := oz + uz * (u + w - 1) + vz * (v + d - 1)
	return Rect2i(mini(x0, x1), mini(z0, z1), absi(x1 - x0) + 1, absi(z1 - z0) + 1)

func world_rect(u: int, v: int, w: int, d: int) -> Rect2i:
	return _rect(u, v, w, d)

func prim(shape: int, fill: int, u: int, y: int, v: int, w: int, h: int, d: int, c: int, c2 := 0, param := 0) -> void:
	if w <= 0 or h <= 0 or d <= 0:
		return
	var q := _rect(u, v, w, d)
	b.prim(shape, fill, q.position.x, y, q.position.y, q.size.x, h, q.size.y, c, c2, param)

func box(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_BOX, Vox.F_SOLID, u, y, v, w, h, d, c)

func air(u: int, y: int, v: int, w: int, h: int, d: int) -> void:
	prim(Vox.SH_BOX, Vox.F_AIR, u, y, v, w, h, d, 0)

func cyl(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_CYL_Y, Vox.F_SOLID, u, y, v, w, h, d, c)

func ell(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_ELL, Vox.F_SOLID, u, y, v, w, h, d, c)

func ell_noise(u: int, y: int, v: int, w: int, h: int, d: int, c: int, c2: int, chance: int) -> void:
	prim(Vox.SH_ELL, Vox.F_NOISE, u, y, v, w, h, d, c, c2, chance)

func cyl_u(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	## Cylinder lying along u.
	prim(Vox.SH_CYL_X if ux != 0 else Vox.SH_CYL_Z, Vox.F_SOLID, u, y, v, w, h, d, c)

func cyl_v(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_CYL_Z if ux != 0 else Vox.SH_CYL_X, Vox.F_SOLID, u, y, v, w, h, d, c)

func gable_u(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	## Pitched roof with the ridge along u (slopes face the street and the back).
	prim(Vox.SH_GABLE_X if ux != 0 else Vox.SH_GABLE_Z, Vox.F_SOLID, u, y, v, w, h, d, c)

func gable_v(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	## Ridge along v (gable end faces the street).
	prim(Vox.SH_GABLE_Z if ux != 0 else Vox.SH_GABLE_X, Vox.F_SOLID, u, y, v, w, h, d, c)

func hip(u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	prim(Vox.SH_HIP, Vox.F_SOLID, u, y, v, w, h, d, c)

func wedge(local_dir: String, u: int, y: int, v: int, w: int, h: int, d: int, c: int) -> void:
	var q := _rect(u, v, w, d)
	b.wedge(dir(local_dir), q.position.x, y, q.position.y, q.size.x, h, q.size.y, c)

func noise(u: int, y: int, v: int, w: int, h: int, d: int, c: int, c2: int, chance: int) -> void:
	prim(Vox.SH_BOX, Vox.F_NOISE, u, y, v, w, h, d, c, c2, chance)

func bands(u: int, y: int, v: int, w: int, h: int, d: int, c: int, c2: int, a: int, bb: int) -> void:
	prim(Vox.SH_BOX, Vox.F_BANDS, u, y, v, w, h, d, c, c2, Vox.bands_param(a, bb))

func stripes(u: int, y: int, v: int, w: int, h: int, d: int, c: int, c2: int, width: int) -> void:
	prim(Vox.SH_BOX, Vox.F_STRIPES, u, y, v, w, h, d, c, c2, maxi(width, 1))

func checker(u: int, y: int, v: int, w: int, h: int, d: int, c: int, c2: int, cell: int) -> void:
	prim(Vox.SH_BOX, Vox.F_CHECK, u, y, v, w, h, d, c, c2, maxi(cell, 1))

func hazard(u: int, y: int, v: int, w: int, h: int, d: int, c: int, c2: int, width: int) -> void:
	prim(Vox.SH_BOX, Vox.F_HAZARD, u, y, v, w, h, d, c, c2, maxi(width, 1))

func facade(u: int, y: int, v: int, w: int, h: int, d: int, wall: int, glass: int, param: int) -> void:
	prim(Vox.SH_BOX, Vox.F_FACADE, u, y, v, w, h, d, wall, glass, param)

func shell(u: int, y: int, v: int, w: int, h: int, d: int, wall: int, glass: int, floor_c: int,
		floor_h := 12, spacing := 6, win_w := 3, sill := 4, win_h := 5, lit := 5) -> void:
	var q := _rect(u, v, w, d)
	b.shell(q.position.x, y, q.position.y, q.size.x, h, q.size.y, wall, glass, floor_c, floor_h, spacing, win_w, sill, win_h, lit)

func text(u: int, y: int, v: int, s: String, c: int, scale := 1, depth := 1) -> void:
	## Letters readable from the street; (u, y, v) = bottom-left letter voxel, letters extend to +v.
	CityProps.text(b, wx(u, v), y, wz(u, v), s, c, face, scale, depth)

func text_c(cu: int, y: int, v: int, s: String, c: int, scale := 1, depth := 1) -> void:
	## Centred on cu.
	text(cu - CityBuilder.text_width(s, scale) / 2, y, v, s, c, scale, depth)

func text_back_c(cu: int, y: int, v: int, s: String, c: int, scale := 1, depth := 1) -> void:
	## Centred letters readable from the back side (+v); (cu, v) = centre on the letter plane.
	var tw := CityBuilder.text_width(s, scale)
	var u0 := cu + tw / 2 - 1
	CityProps.text(b, wx(u0, v), y, wz(u0, v), s, c, dir("+v"), scale, depth)

func sign_c(cu: int, y: int, v: int, s: String, bg: int, fg: int, scale := 1) -> void:
	## Board centred on cu; the board sits at v, letters at v - 1 (towards the street).
	var w := CityBuilder.text_width(s, scale) + 2 * scale + 2
	var u0 := cu - w / 2
	box(u0, y, v, w, 7 * scale, 1, bg)
	text(u0 + scale + 1, y + scale, v - 1, s, fg, scale, 1)

func spawn(type: String, u: float, v: float, du: float, dv: float, extra := {}) -> void:
	b.spawn(type, wpos(u, Vox.WALK, v), yaw(du, dv), extra)

func zone(u: int, v: int, w: int, d: int) -> void:
	b.spawn("npc_zone", wpos(u + w * 0.5, Vox.WALK, v + d * 0.5), 0.0, {"rect": _rect(u, v, w, d)})

func tree(u: int, v: int, kind := -1) -> void:
	b.tree(wx(u, v), Vox.WALK, wz(u, v), kind)

func bench(u: int, v: int, along_u := true) -> void:
	var q := _rect(u, v, 8 if along_u else 3, 3 if along_u else 8)
	b.bench(q.position.x, Vox.WALK, q.position.y, q.size.x > q.size.y)

func lamp(u: int, v: int) -> void:
	b.lamp(wx(u, v), Vox.WALK, wz(u, v), Vector2i(vx, vz))

func fence(u: int, v: int, length: int, along_u: bool, c := Pal.WHITE, h := 4) -> void:
	var q := _rect(u, v, length if along_u else 1, 1 if along_u else length)
	b.fence(q.position.x, Vox.WALK, q.position.y, length, along_u == (ux != 0), c, h)

func flowerbed(u: int, v: int, w: int, d: int) -> void:
	var q := _rect(u, v, w, d)
	b.flowerbed(q.position.x, Vox.WALK, q.position.y, q.size.x, q.size.y)

func ground(c: int) -> void:
	## Covers the whole lot surface (y 14..16).
	b.box(r.position.x, 14, r.position.y, r.size.x, 3, r.size.y, c)

func pave(u: int, v: int, w: int, d: int, c: int) -> void:
	## Replaces the lot surface layer (y 16) in a local rect.
	box(u, 16, v, w, 1, d, c)
