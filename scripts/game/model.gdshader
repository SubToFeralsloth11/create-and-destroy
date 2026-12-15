shader_type spatial;
render_mode cull_back, diffuse_burley;

// Voxel models (people, vehicles). Vertex alpha*255 = colour slot:
// 0 literal vertex colour, 1 shirt, 2 pants, 3 skin, 4 hair (from pick / INSTANCE_CUSTOM,
// as indices into people_pal), 10 paint, 11 glowing light, 12 glass.
instance uniform vec4 pick = vec4(-1.0);
instance uniform vec3 paint = vec3(0.8, 0.15, 0.12);
instance uniform float hurt = 0.0;
uniform vec3 people_pal[24];
uniform float night = 0.0;

varying flat int slot;
varying flat vec4 cols;

void vertex() {
	slot = int(round(COLOR.a * 255.0));
	cols = pick.x >= 0.0 ? pick : INSTANCE_CUSTOM * 255.0;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (slot == 1) c = people_pal[int(cols.x) % 24];
	else if (slot == 2) c = people_pal[int(cols.y) % 24];
	else if (slot == 3) c = people_pal[int(cols.z) % 24];
	else if (slot == 4) c = people_pal[int(cols.w) % 24];
	else if (slot == 10) c = paint;
	ALBEDO = mix(c, vec3(1.0, 0.2, 0.1), hurt);
	ROUGHNESS = slot == 12 ? 0.15 : 0.8;
	if (slot == 11) {
		EMISSION = COLOR.rgb * (0.6 + night * 3.0);
	}
}
