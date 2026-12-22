shader_type spatial;
// 深海領域: the water's surface seen from below — a bright, slowly rippling sheet of light.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.4, 0.8, 0.9, 0.5);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz * 0.06;
	float r = sin(p.x * 3.0 + TIME * 0.8 + sin(p.y * 2.0 + TIME * 0.5)) * 0.5 + sin(p.y * 3.7 - TIME * 0.6) * 0.5;
	float glint = pow(clamp(r * 0.5 + 0.5, 0.0, 1.0), 6.0);
	ALBEDO = tint.rgb * (0.9 + glint * 0.8);
	ALPHA = tint.a * (0.7 + glint * 0.3);
}
