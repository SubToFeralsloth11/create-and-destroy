shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Far LOD variant of chunk.gdshader: clipped below the loaded near voxels.
// Vertex colour = linear albedo; alpha * 255 = emission slot (0 = none).
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float flash = 0.0; // brief global flash for big explosions

const vec3 EMIT_COL[8] = vec3[8](
	vec3(0.0), vec3(1.0, 0.72, 0.38), vec3(1.0, 0.13, 0.25), vec3(0.15, 0.6, 1.0),
	vec3(0.25, 1.0, 0.4), vec3(1.0, 0.85, 0.2), vec3(0.8, 0.3, 1.0), vec3(1.0, 0.9, 0.7));
const float EMIT_DAY[8] = float[8](0.0, 0.0, 0.5, 0.5, 0.5, 0.5, 0.5, 0.0);
const float EMIT_NIGHT[8] = float[8](0.0, 1.4, 3.0, 3.0, 3.0, 3.0, 3.0, 4.0);

varying flat int slot;
varying float world_y;
instance uniform float clip_y = -1000.0; // far LOD: hide everything below (near voxels shown there)

void vertex() {
	slot = int(round(COLOR.a * 255.0));
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y < clip_y) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	if (slot > 0 && slot < 8) {
		float s = mix(EMIT_DAY[slot], EMIT_NIGHT[slot], night);
		EMISSION = EMIT_COL[slot] * s;
		if (slot == 1) {
			ALBEDO = mix(COLOR.rgb, vec3(0.35, 0.3, 0.2), night);
		}
	}
	EMISSION += ALBEDO * flash;
}
