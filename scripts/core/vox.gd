class_name Vox
## World constants and small helpers shared by every voxel system.
## Voxel coordinates are integers; world position = voxel * VS.

const VS := 0.25            # voxel edge in metres (people are 7 voxels tall)
const CS := 32              # chunk edge in voxels
const CS2 := CS * CS
const CS3 := CS * CS * CS
const WX := 4096            # city size in voxels (1024 m)
const WZ := 4096
const WY := 640             # build height (160 m)
const CX := WX / CS
const CY := WY / CS
const CZ := WZ / CS
const CELL := 128           # LOD cell edge in voxels (4x4 chunk columns)
const CELLS := WX / CELL    # cells per side
const GROUND := 16          # first air voxel above the road surface
const WALK := 17            # first air voxel above sidewalks and lots
const WATER_Y := 12         # harbour water surface (voxels)

# Prim shapes (low 4 bits of the pattern field)
const SH_BOX := 0
const SH_CYL_Y := 1
const SH_ELL := 2
const SH_GABLE_X := 3       # ridge runs along x, slopes face +-z
const SH_GABLE_Z := 4       # ridge runs along z, slopes face +-x
const SH_CYL_X := 5
const SH_CYL_Z := 6
const SH_HIP := 7
const SH_WEDGE_PX := 8      # rises towards +x
const SH_WEDGE_NX := 9      # rises towards -x
const SH_WEDGE_PZ := 10
const SH_WEDGE_NZ := 11

# Prim fills (pattern >> 4)
const F_SOLID := 0
const F_AIR := 1
const F_FACADE := 2
const F_BANDS := 3
const F_NOISE := 4
const F_STRIPES := 5
const F_CHECK := 6
const F_HAZARD := 7

static func w2v(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / VS), floori(p.y / VS), floori(p.z / VS))

static func v2w(v: Vector3i) -> Vector3:
	return Vector3(v) * VS

static func vc(v: Vector3i) -> Vector3:
	## centre of a voxel in world space
	return (Vector3(v) + Vector3(0.5, 0.5, 0.5)) * VS

static func h3(x: int, y: int, z: int) -> int:
	var h := (x * 374761393 + y * 668265263 + z * 1274126177) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	return (h ^ (h >> 16)) & 0xffff

static func facade_param(floor_h: int, spacing: int, win_w: int, sill: int, win_h: int, lit16: int) -> int:
	## Packs window-grid parameters for F_FACADE.
	return (floor_h & 31) | ((spacing & 31) << 5) | ((win_w & 31) << 10) | ((sill & 31) << 15) | ((win_h & 31) << 20) | ((lit16 & 15) << 25)

static func bands_param(a: int, b: int) -> int:
	return (a & 255) | ((b & 255) << 8)
