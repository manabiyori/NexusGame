shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never;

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
	vec2 uv = vec2(UV.x * 6.0, UV.y * 3.0 - TIME * 2.2);
	float n = vnoise(uv * vec2(1.0, 4.0)) * 0.6 + vnoise(uv * vec2(3.0, 9.0)) * 0.4;
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	ALBEDO = mix(vec3(0.55, 0.7, 0.75), vec3(0.95), n);
	ALPHA = edge * (0.45 + 0.5 * n);
	ROUGHNESS = 0.2;
	EMISSION = vec3(0.05, 0.07, 0.08) * n;
}
