shader_type spatial;
// 天原 (4-5): a fall pouring over the rim into the open sky. Streaks run down and the water thins
// into mist toward the bottom (UV.y = 1), so it never needs to touch the clouds.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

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
	vec2 uv = vec2(UV.x * 5.0, UV.y * 9.0 - TIME * 3.0);
	float n = vnoise(uv * vec2(1.0, 3.0)) * 0.6 + vnoise(uv * vec2(3.0, 7.0)) * 0.4;
	float spread = mix(0.18, 0.02, UV.y);
	float edge = smoothstep(0.0, spread + 0.05, UV.x) * smoothstep(1.0, 0.95 - spread, UV.x);
	float fade = 1.0 - smoothstep(0.35, 1.0, UV.y);
	ALBEDO = mix(vec3(0.72, 0.84, 0.95), vec3(1.0), n);
	ALPHA = edge * fade * (0.4 + 0.5 * n);
	ROUGHNESS = 0.3;
	EMISSION = vec3(0.12, 0.14, 0.16) * n;
}
