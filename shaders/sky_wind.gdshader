shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A streak of moving air in 風鳴りの空殿: a soft bright band sliding along the quad.

instance uniform float phase = 0.0;
uniform vec4 tint : source_color = vec4(0.85, 0.95, 1.0, 1.0);
uniform float speed = 0.35;

void fragment() {
	float t = fract(TIME * speed + phase);
	float head = t * 1.6 - 0.3;
	float d = UV.x - head;
	float band = smoothstep(-0.45, 0.0, d) * (1.0 - smoothstep(0.0, 0.06, d));
	float across = 1.0 - abs(UV.y - 0.5) * 2.0;
	float fade = smoothstep(0.0, 0.15, UV.x) * smoothstep(1.0, 0.85, UV.x);
	ALBEDO = tint.rgb;
	ALPHA = band * across * across * fade * 0.35;
}
