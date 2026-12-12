shader_type canvas_item;
// Map with fog of war. center/zoom select the shown area (in map UV); optional circular mask.

uniform sampler2D base_tex : filter_linear;
uniform sampler2D fog_tex : filter_linear;
uniform vec2 center = vec2(0.5);
uniform float zoom = 1.0;
uniform bool circle = false;

void fragment() {
	vec2 uv = center + (UV - 0.5) * zoom;
	vec3 base = texture(base_tex, uv).rgb;
	float fog = texture(fog_tex, uv).r;
	bool inside = uv.x >= 0.0 && uv.y >= 0.0 && uv.x <= 1.0 && uv.y <= 1.0;
	vec3 unknown = vec3(0.06, 0.08, 0.1) + base * 0.06;
	vec3 col = inside ? mix(unknown, base, smoothstep(0.15, 0.85, fog)) : vec3(0.03, 0.04, 0.05);
	float a = 1.0;
	if (circle) {
		float d = length(UV - 0.5) * 2.0;
		a = 1.0 - smoothstep(0.96, 1.0, d);
		col = mix(col, vec3(0.85, 0.8, 0.6), smoothstep(0.9, 0.95, d) * (1.0 - smoothstep(0.98, 1.0, d)));
	}
	COLOR = vec4(col, a * 0.95);
}
