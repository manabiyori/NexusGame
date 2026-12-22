shader_type spatial;
// 深海領域: a bubble pillar's faint column of light. Added light, brighter at its rim, fading at
// its foot, its top and close to the camera — a guide seen in the dark, never a wall of light.
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(0.5, 0.9, 1.0, 1.0);
uniform float strength = 0.05;
uniform float height = 26.0;

varying float vy;

void vertex() {
	vy = VERTEX.y / height + 0.5;
}

void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	float along = smoothstep(0.0, 0.08, vy) * (1.0 - smoothstep(0.55, 1.0, vy));
	float near = smoothstep(2.0, 9.0, length(VERTEX));
	ALBEDO = tint.rgb * strength * (0.25 + 0.75 * rim) * along * near;
}
