shader_type spatial;
render_mode cull_disabled;
// Procedural grass blades: vertex COLOR = base->tip gradient, UV.y = height along blade.

uniform vec3 base_color : source_color = vec3(0.12, 0.2, 0.05);
uniform vec3 tip_color : source_color = vec3(0.45, 0.55, 0.2);

varying vec3 tint;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = UV.y * UV.y;
	float t = TIME * 1.6 + wp.x * 0.25 + wp.z * 0.2;
	VERTEX.x += sin(t) * 0.12 * k;
	VERTEX.z += cos(t * 0.7) * 0.08 * k;
	// MultiMesh instances carry a tint; single meshes have none (zero) -> neutral.
	tint = dot(INSTANCE_CUSTOM.rgb, vec3(1.0)) < 0.01 ? vec3(1.0) : INSTANCE_CUSTOM.rgb;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = mix(base_color, tip_color, UV.y) * tint;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25, 0.3, 0.1) * UV.y;
}
