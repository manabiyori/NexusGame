shader_type spatial;
// 浮遊大陸: the sea of clouds under the islands. World-space noise drifting slowly, lit by the
// sun (so it turns gold at dusk and grey at night). No image files: the noise is generated.
render_mode cull_disabled, depth_draw_never, specular_disabled, diffuse_lambert_wrap;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 top_color : source_color = vec4(0.97, 0.98, 1.0, 1.0);
uniform vec4 low_color : source_color = vec4(0.62, 0.7, 0.86, 1.0);
uniform float alpha = 0.85;
uniform float scale = 0.0035;
uniform vec2 drift = vec2(0.0035, 0.0018);
uniform float puff = 0.55; // how much the clouds break up (0 = a flat sheet)

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * scale;
	float a = texture(noise_tex, uv + TIME * drift).r;
	float b = texture(noise_tex, uv * 2.6 - TIME * drift * 1.7).r;
	float n = a * 0.68 + b * 0.32;
	ALBEDO = mix(low_color.rgb, top_color.rgb, smoothstep(0.28, 0.78, n));
	ROUGHNESS = 1.0;
	ALPHA = alpha * mix(1.0, smoothstep(0.22, 0.62, n), puff);
}
