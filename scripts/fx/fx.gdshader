shader_type spatial;
render_mode cull_back, diffuse_burley;

// MultiMesh particles: instance colour rgb = albedo, alpha = emission strength.
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * COLOR.a * 5.0;
	ROUGHNESS = 0.9;
}
