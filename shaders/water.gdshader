shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled;

uniform sampler2D wave_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.16, 0.36, 0.33);
uniform vec3 deep : source_color = vec3(0.03, 0.12, 0.16);

void fragment() {
	vec2 uv = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz * 0.05;
	vec3 n1 = texture(wave_normal, uv + TIME * vec2(0.010, 0.006)).rgb;
	vec3 n2 = texture(wave_normal, uv * 1.7 - TIME * vec2(0.007, 0.011)).rgb;
	NORMAL_MAP = normalize(n1 + n2 - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(shallow, deep, 0.5 + fres * 0.5);
	ALPHA = mix(0.72, 0.95, fres);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
