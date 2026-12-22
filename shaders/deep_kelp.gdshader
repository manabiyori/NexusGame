shader_type spatial;
// 深海領域: kelp swaying with the water (one shader shared by every strand; MultiMesh).
render_mode cull_disabled, specular_disabled;

uniform vec4 tint : source_color = vec4(0.25, 0.5, 0.3, 1.0);
uniform vec4 tip : source_color = vec4(0.55, 0.75, 0.35, 1.0);
uniform float height = 6.0;

void vertex() {
	float k = clamp(VERTEX.y / height, 0.0, 1.0);
	float ph = TIME * 1.2 + MODEL_MATRIX[3].x * 0.1 + float(INSTANCE_ID) * 0.37;
	VERTEX.x += sin(ph) * 0.4 * VERTEX.y * 0.35 * k;
	VERTEX.z += cos(ph * 0.8) * 0.25 * VERTEX.y * 0.25 * k;
	COLOR = mix(tint, tip, k);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	BACKLIGHT = COLOR.rgb * 0.4;
}
