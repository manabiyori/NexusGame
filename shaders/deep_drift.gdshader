shader_type spatial;
// 深海領域: things carried along a line — bubbles rising in a pillar, streaks in a current, glowing
// motes. Each instance slides along `dir` over `span` metres and wraps round, fading at both ends.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add, fog_disabled;

uniform vec4 tint : source_color = vec4(0.6, 0.95, 1.0, 1.0);
uniform vec3 dir = vec3(0.0, 1.0, 0.0);
uniform float span = 20.0;
uniform float speed = 2.0;
uniform float wobble = 0.15;
uniform float energy = 1.4;

varying float fade;

void vertex() {
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float t = fract(seed + TIME * speed / span);
	vec3 off = dir * (t * span);
	off.x += sin(TIME * 2.0 + seed * 30.0) * wobble;
	off.z += cos(TIME * 1.7 + seed * 20.0) * wobble;
	VERTEX += off; // instances carry no rotation or scale
	fade = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.75, 1.0, t));
}

void fragment() {
	ALBEDO = tint.rgb * energy;
	ALPHA = fade * tint.a;
}
