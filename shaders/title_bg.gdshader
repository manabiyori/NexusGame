shader_type canvas_item;
// Slow drifting misty forest-night gradient with floating motes.

float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + ivec2(65536));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2246822519u;
	return float(h) * (1.0 / 4294967295.0);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec3 top = vec3(0.03, 0.06, 0.08);
	vec3 bottom = vec3(0.05, 0.14, 0.12);
	vec3 col = mix(top, bottom, uv.y);
	float mist = vnoise(uv * vec2(3.0, 6.0) + vec2(TIME * 0.03, 0.0)) * vnoise(uv * vec2(7.0, 3.0) - vec2(TIME * 0.02, 0.0));
	col += vec3(0.1, 0.18, 0.16) * mist * smoothstep(0.3, 1.0, uv.y);
	vec2 g = uv * vec2(48.0, 27.0) + vec2(0.0, -TIME * 0.25);
	vec2 cell = floor(g);
	float h = hash(cell);
	if (h > 0.93) {
		vec2 c = vec2(hash(cell + 1.7), hash(cell + 3.1));
		float d = length(fract(g) - c);
		float tw = 0.6 + 0.4 * sin(TIME * 2.0 + h * 40.0);
		col += vec3(0.5, 1.0, 0.85) * smoothstep(0.08, 0.0, d) * tw;
	}
	COLOR = vec4(col, 1.0);
}
