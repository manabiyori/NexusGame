shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
// Leaf cards: alpha-scissor, wind sway (vertex COLOR.r = sway weight), per-instance tint, back-lit.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float sway = 0.25;
uniform vec3 backlight_color : source_color = vec3(0.35, 0.45, 0.12);

varying vec3 tint;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.1 + wp.x * 0.13 + wp.z * 0.11;
	VERTEX.x += sin(t) * sway * COLOR.r;
	VERTEX.z += cos(t * 0.83) * sway * 0.7 * COLOR.r;
	// MultiMesh instances carry a tint; single meshes have none (zero) -> neutral.
	tint = dot(INSTANCE_CUSTOM.rgb, vec3(1.0)) < 0.01 ? vec3(1.0) : INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb * tint * 1.15;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = backlight_color;
}
