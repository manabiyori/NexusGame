shader_type spatial;
// 忘却都市: a forgotten thing (a bridge, stairs, a wall) seen only as its outline: a faint pale
// fill, bright lines along its edges and a soft rim, slowly breathing. `fade` goes 0 → 1 while it
// is remembered (the stone shows through instead).
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.78, 0.9, 1.0, 1.0);
uniform float fill = 0.10;
uniform float line_w = 0.07;
uniform float fade = 0.0;

void fragment() {
	// UV: 0..1 across each face; UV2: the face's size in metres (edges stay as thin everywhere)
	vec2 d = min(UV, vec2(1.0) - UV) * UV2;
	float edge = 1.0 - smoothstep(line_w * 0.4, line_w, min(d.x, d.y));
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float breathe = 0.8 + 0.2 * sin(TIME * 1.7 + (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).x * 0.15);
	ALBEDO = tint.rgb * (1.0 + edge * 1.5);
	ALPHA = clamp((fill + rim * 0.25 + edge * 0.75) * breathe, 0.0, 1.0) * (1.0 - fade);
}
