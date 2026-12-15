shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform float night = 0.0;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(w.x * 0.15 + TIME * 1.1) * 0.08 + cos(w.z * 0.11 + TIME * 0.8) * 0.08;
}

void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float n = sin(w.x * 0.9 + TIME * 1.7) * cos(w.z * 0.7 - TIME * 1.3);
	float facet = step(0.55, n) * 0.06;
	vec3 deep = mix(vec3(0.07, 0.33, 0.55), vec3(0.01, 0.03, 0.08), night);
	vec3 shallow = mix(vec3(0.18, 0.55, 0.72), vec3(0.02, 0.06, 0.12), night);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, fres) + facet;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
