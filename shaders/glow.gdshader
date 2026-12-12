shader_type spatial;
// Glowing fantasy flora: pulsing emission (vertex COLOR.a = emission weight).

uniform vec3 base_color : source_color = vec3(0.08, 0.2, 0.18);
uniform vec3 glow_color : source_color = vec3(0.2, 0.95, 0.85);
uniform float strength = 3.0;

void fragment() {
	float pulse = 0.75 + 0.25 * sin(TIME * 1.7 + NODE_POSITION_WORLD.x * 0.3);
	ALBEDO = mix(base_color, glow_color, COLOR.a);
	EMISSION = glow_color * COLOR.a * strength * pulse;
	ROUGHNESS = 0.4;
}
