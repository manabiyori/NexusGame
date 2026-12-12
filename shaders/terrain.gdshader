shader_type spatial;
// Blends grass / dirt / rock / mud by slope, height and noise. Two UV scales reduce visible tiling.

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

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

vec3 samp(sampler2D t, vec2 uv, float far) {
	vec3 a = texture(t, uv).rgb;
	vec3 b = texture(t, uv * 0.23 + 0.31).rgb;
	return mix(a, (a + b) * 0.5, far);
}

void fragment() {
	vec2 uv = world_pos.xz * tile;
	float dist = length(world_pos - CAMERA_POSITION_WORLD);
	float far = smoothstep(20.0, 90.0, dist);
	float slope = 1.0 - world_nrm.y; // 0 flat .. 1 vertical
	float n = vnoise(world_pos.xz * 0.05) * 0.6 + vnoise(world_pos.xz * 0.21) * 0.4;

	float w_rock = smoothstep(0.22, 0.34, slope + (n - 0.5) * 0.12);
	float w_mud = (1.0 - smoothstep(water_level + 0.3, water_level + 2.2, world_pos.y)) * (1.0 - w_rock);
	float w_dirt = smoothstep(0.55, 0.75, n) * (1.0 - w_rock) * (1.0 - w_mud) * 0.8;
	w_dirt = max(w_dirt, smoothstep(0.12, 0.22, slope) * (1.0 - w_rock) * (1.0 - w_mud));
	float w_grass = max(0.0, 1.0 - w_rock - w_mud - w_dirt);

	vec3 col = samp(grass_albedo, uv, far) * w_grass * vec3(0.92, 1.0, 0.85)
		+ samp(dirt_albedo, uv, far) * w_dirt
		+ samp(rock_albedo, uv * 0.5, far) * w_rock
		+ samp(mud_albedo, uv, far) * w_mud;
	vec3 nm = texture(grass_normal, uv).rgb * w_grass + texture(dirt_normal, uv).rgb * w_dirt
		+ texture(rock_normal, uv * 0.5).rgb * w_rock + texture(mud_normal, uv).rgb * w_mud;
	// Large-scale color variation breaks repetition.
	col *= mix(0.82, 1.08, vnoise(world_pos.xz * 0.012));
	ALBEDO = col;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = mix(1.0, 0.3, far);
	ROUGHNESS = mix(0.95, 0.55, w_mud);
}
