class_name MMBuf
## Packs MultiMesh instance data into one float buffer so a whole MultiMesh
## is uploaded with a single call per frame instead of one call per instance.
## Layout per instance: 12 floats transform (row-major 3x4), then 4 floats
## colour and/or 4 floats custom data, in that order.

static func put(buf: PackedFloat32Array, o: int, t: Transform3D) -> void:
	var b := t.basis
	buf[o] = b.x.x; buf[o + 1] = b.y.x; buf[o + 2] = b.z.x; buf[o + 3] = t.origin.x
	buf[o + 4] = b.x.y; buf[o + 5] = b.y.y; buf[o + 6] = b.z.y; buf[o + 7] = t.origin.y
	buf[o + 8] = b.x.z; buf[o + 9] = b.y.z; buf[o + 10] = b.z.z; buf[o + 11] = t.origin.z

static func put4(buf: PackedFloat32Array, o: int, c: Color) -> void:
	buf[o] = c.r; buf[o + 1] = c.g; buf[o + 2] = c.b; buf[o + 3] = c.a
