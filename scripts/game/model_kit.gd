class_name ModelKit
## Builds voxel model meshes (people, vehicles, props) from box lists.
## Box: [x, y, z, w, h, d, colour] in model voxels; colour = Pal index or a slot
## name ("shirt", "pants", "skin", "hair", "paint", "light", "glass", "eyes", "shoes").

const PERSON_SCALE := 0.14
# joint pivots (person is 5 voxels wide incl. arms, 13 tall incl. hair)
const LEG_L := Vector3(-1.0, 5.0, 0.0) * PERSON_SCALE
const LEG_R := Vector3(1.0, 5.0, 0.0) * PERSON_SCALE
const ARM_L := Vector3(-2.0, 9.0, 0.0) * PERSON_SCALE
const ARM_R := Vector3(2.0, 9.0, 0.0) * PERSON_SCALE

const PEOPLE_PAL := [
	"d83a34", "3a72d8", "3fae5a", "f5cf3a", "ef8a2e", "8a4fd0", "ef7fb0", "f4f4f0", "2f3238", "2f8f8a", "7a2a35", "c49a6c",
	"f1c8a0", "e0ac80", "c68a5e", "a0683f", "7a4a2a", "f5d5b8",
	"2a1a10", "5a3a1a", "c8a040", "a03020", "1d1d21", "8a8a8e",
]

static var _mat: ShaderMaterial
static var _person: Dictionary = {}

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://scripts/game/model.gdshader")
		var pal := PackedVector3Array()
		for h in PEOPLE_PAL:
			var c := Color.html(h).srgb_to_linear()
			pal.append(Vector3(c.r, c.g, c.b))
		_mat.set_shader_parameter("people_pal", pal)
	return _mat

static func _slot_color(spec: Variant) -> Color:
	if spec is int:
		var c: Color = Pal.LIN[spec]
		var slot := 11 if int(round(c.a * 255.0)) > 0 else 0
		return Color(c.r, c.g, c.b, slot / 255.0)
	match spec:
		"shirt": return Color(1, 1, 1, 1 / 255.0)
		"pants": return Color(1, 1, 1, 2 / 255.0)
		"skin": return Color(1, 1, 1, 3 / 255.0)
		"hair": return Color(1, 1, 1, 4 / 255.0)
		"paint": return Color(1, 1, 1, 10 / 255.0)
		"light": return Color(1.0, 0.95, 0.75, 11 / 255.0)
		"tail": return Color(0.9, 0.05, 0.05, 11 / 255.0)
		"glass": return Color(0.12, 0.2, 0.3, 12 / 255.0)
		"eyes": return Color(0.02, 0.02, 0.03, 0.0)
		"shoes": return Color(0.05, 0.05, 0.06, 0.0)
		"tyre": return Color(0.02, 0.02, 0.025, 0.0)
	return Color(1, 0, 1, 0)

static func build(boxes: Array, scale: float, origin: Vector3) -> ArrayMesh:
	## origin is in model voxels; it becomes (0,0,0) of the mesh.
	var mn := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var mx := Vector3i(-(1 << 20), -(1 << 20), -(1 << 20))
	for b in boxes:
		mn = Vector3i(mini(mn.x, b[0]), mini(mn.y, b[1]), mini(mn.z, b[2]))
		mx = Vector3i(maxi(mx.x, b[0] + b[3]), maxi(mx.y, b[1] + b[4]), maxi(mx.z, b[2] + b[5]))
	var size := mx - mn
	var data := PackedByteArray()
	data.resize(size.x * size.y * size.z)
	var table := PackedColorArray([Color(0, 0, 0, 0)])
	var keys := {}
	for b in boxes:
		var spec = b[6]
		var key := str(spec)
		if not keys.has(key):
			keys[key] = table.size()
			table.append(_slot_color(spec))
		var v: int = keys[key]
		for y in range(b[1], b[1] + b[4]):
			for z in range(b[2], b[2] + b[5]):
				for x in range(b[0], b[0] + b[3]):
					data[(x - mn.x) + (z - mn.z) * size.x + (y - mn.y) * size.x * size.z] = v
	return Mesher.grid_mesh(data, size.x, size.y, size.z, scale, (Vector3(mn) - origin) * scale, table)

static func mesh_instance(m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material()
	return mi

# ---------------------------------------------------------------- people

static func person() -> Dictionary:
	## {body, leg, arm} meshes. Body origin = feet centre; legs pivot at hip, arms at shoulder.
	if not _person.is_empty():
		return _person
	var s := PERSON_SCALE
	_person.body = build([
		[0, 5, 0, 3, 1, 2, "pants"],
		[0, 6, 0, 3, 3, 2, "shirt"],
		[1, 8, 1, 1, 1, 1, "skin"],
		[0, 9, 0, 3, 3, 2, "skin"],
		[0, 12, 0, 3, 1, 2, "hair"],
		[0, 10, 0, 3, 2, 1, "hair"],
		[0, 11, 1, 1, 1, 1, "eyes"],
		[2, 11, 1, 1, 1, 1, "eyes"],
	], s, Vector3(1.5, 0, 1))
	_person.leg = build([
		[0, 1, 0, 1, 4, 2, "pants"],
		[0, 0, 0, 1, 1, 2, "shoes"],
	], s, Vector3(0.5, 5, 1))
	_person.arm = build([
		[0, 1, 0, 1, 3, 2, "shirt"],
		[0, 0, 0, 1, 1, 2, "skin"],
	], s, Vector3(0.5, 4, 1))
	return _person

static func random_pick(rng: RandomNumberGenerator) -> Vector4:
	return Vector4(rng.randi_range(0, 11), rng.randi_range(0, 11), rng.randi_range(12, 17), rng.randi_range(18, 23))

class Person extends Node3D:
	## A single animated voxel person (player, ragdolls, drivers).
	var leg_l: MeshInstance3D
	var leg_r: MeshInstance3D
	var arm_l: MeshInstance3D
	var arm_r: MeshInstance3D
	var body: MeshInstance3D
	var phase := 0.0

	func _init(pick: Vector4) -> void:
		var m := ModelKit.person()
		var s := ModelKit.PERSON_SCALE
		body = ModelKit.mesh_instance(m.body)
		leg_l = ModelKit.mesh_instance(m.leg)
		leg_r = ModelKit.mesh_instance(m.leg)
		arm_l = ModelKit.mesh_instance(m.arm)
		arm_r = ModelKit.mesh_instance(m.arm)
		leg_l.position = ModelKit.LEG_L
		leg_r.position = ModelKit.LEG_R
		arm_l.position = ModelKit.ARM_L
		arm_r.position = ModelKit.ARM_R
		for p in [body, leg_l, leg_r, arm_l, arm_r]:
			add_child(p)
			p.set_instance_shader_parameter("pick", Vector4(pick.x, pick.y, pick.z, pick.w))

	func animate(speed: float, dt: float, airborne := false, aim := false) -> void:
		phase += dt * clampf(speed, 0.0, 12.0) * 1.6
		var sw := sin(phase) * clampf(speed / 6.0, 0.0, 1.0) * 0.8
		if airborne:
			sw = 0.0
			leg_l.rotation.x = lerp_angle(leg_l.rotation.x, -0.5, dt * 8.0)
			leg_r.rotation.x = lerp_angle(leg_r.rotation.x, 0.3, dt * 8.0)
			arm_l.rotation.x = lerp_angle(arm_l.rotation.x, -2.6, dt * 8.0)
		else:
			leg_l.rotation.x = sw
			leg_r.rotation.x = -sw
			arm_l.rotation.x = -sw * 0.8
		arm_r.rotation.x = -1.5 if aim else (sw * 0.8 if not airborne else -2.6)

	func set_hurt(v: float) -> void:
		for p in [body, leg_l, leg_r, arm_l, arm_r]:
			p.set_instance_shader_parameter("hurt", v)
