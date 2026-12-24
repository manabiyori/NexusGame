shader_type spatial;
// Blends grass / dirt / rock / mud by slope, height and noise. Two UV scales reduce visible tiling.
// Cost notes: a layer is only sampled where its weight is above zero (textureGrad keeps the
// mip choice identical inside the branches), and the normal comes from one fetch of a
// pre-differenced height texture instead of four.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float water_level = 8.0;
uniform float tile = 0.25;
// Per height texel: (h[x-1] - h[x+1], h[z-1] - h[z+1]). Bilinear filtering of these differences
// equals the old four bilinear height fetches differenced in the shader.
uniform sampler2D slope_tex : filter_linear, repeat_disable;
uniform float half_size = 512.0;
uniform float cell = 2.0;
// スマホ: 細かい凹凸（法線の模様）を省く（地形がいちばん重いので）
uniform bool lite = false;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Normal from the shared height data: identical across all detail levels (no seams).
vec3 height_normal(vec2 xz) {
	vec2 ts = 1.0 / vec2(textureSize(slope_tex, 0));
	vec2 uv = (xz + half_size) / (2.0 * half_size) + ts * 0.5;
	vec2 g = texture(slope_tex, uv).rg;
	return normalize(vec3(g.x, 2.0 * cell, g.y));
}

// Integer hash: exact per lattice point (sin-based hashes break into seams on GPUs).
float hash(vec2 p) {
	uvec2 q = uvec2(ivec2(p) + ivec2(65536));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 16u)) * 2246822519u;
	h ^= h >> 13u;
	return float(h) * (1.0 / 4294967295.0);
}
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 samp(sampler2D t, vec2 uv, vec2 dx, vec2 dy, float far) {
	vec3 a = textureGrad(t, uv, dx, dy).rgb;
	if (far <= 0.0) {
		return a;
	}
	vec3 b = textureGrad(t, uv * 0.23 + 0.31, dx * 0.23, dy * 0.23).rgb;
	return mix(a, (a + b) * 0.5, far);
}

void fragment() {
	vec2 uv = world_pos.xz * tile;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float far = smoothstep(20.0, 90.0, dist);
	vec3 world_nrm = height_normal(world_pos.xz);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_nrm, 0.0)).xyz);
	float slope = 1.0 - world_nrm.y; // 0 flat .. 1 vertical
	float n = vnoise(world_pos.xz * 0.05) * 0.6 + vnoise(world_pos.xz * 0.21) * 0.4;

	float w_rock = smoothstep(0.22, 0.34, slope + (n - 0.5) * 0.12);
	float w_mud = (1.0 - smoothstep(water_level + 0.3, water_level + 2.2, world_pos.y)) * (1.0 - w_rock);
	float w_dirt = smoothstep(0.55, 0.75, n) * (1.0 - w_rock) * (1.0 - w_mud) * 0.8;
	w_dirt = max(w_dirt, smoothstep(0.12, 0.22, slope) * (1.0 - w_rock) * (1.0 - w_mud));
	float w_grass = max(0.0, 1.0 - w_rock - w_mud - w_dirt);

	vec3 col = vec3(0.0);
	vec3 nm = vec3(0.0);
	if (w_grass > 0.0) {
		col += samp(grass_albedo, uv, dx, dy, far) * w_grass * vec3(0.92, 1.0, 0.85);
		if (!lite) {
			nm += textureGrad(grass_normal, uv, dx, dy).rgb * w_grass;
		}
	}
	if (w_dirt > 0.0) {
		col += samp(dirt_albedo, uv, dx, dy, far) * w_dirt;
		if (!lite) {
			nm += textureGrad(dirt_normal, uv, dx, dy).rgb * w_dirt;
		}
	}
	if (w_rock > 0.0) {
		col += samp(rock_albedo, uv * 0.5, dx * 0.5, dy * 0.5, far) * w_rock;
		if (!lite) {
			nm += textureGrad(rock_normal, uv * 0.5, dx * 0.5, dy * 0.5).rgb * w_rock;
		}
	}
	if (w_mud > 0.0) {
		col += samp(mud_albedo, uv, dx, dy, far) * w_mud;
		if (!lite) {
			nm += textureGrad(mud_normal, uv, dx, dy).rgb * w_mud;
		}
	}
	// Large-scale color variation breaks repetition.
	col *= mix(0.82, 1.08, vnoise(world_pos.xz * 0.012));
	ALBEDO = col;
	NORMAL_MAP = lite ? vec3(0.5, 0.5, 1.0) : nm;
	NORMAL_MAP_DEPTH = mix(1.0, 0.3, far);
	ROUGHNESS = mix(0.95, 0.55, w_mud);
}
