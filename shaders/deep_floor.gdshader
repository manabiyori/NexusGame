shader_type spatial;
// 深海領域: the sea floor and the valley's walls. Vertex colours carry the layer's colour; near
// the surface (the light shallows) a slow pattern of caustics plays over the sand, fading with depth.
render_mode diffuse_burley, specular_disabled;

uniform float caustic_top = -8.0;   // full caustics at or above this height (realm space)
uniform float caustic_bottom = -40.0; // none below this
uniform float origin_y = 150.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float caustic(vec2 p, float t) {
	vec2 q = p * 0.23;
	float a = sin(q.x * 2.1 + t * 0.9 + sin(q.y * 1.7 + t * 0.6) * 1.3);
	float b = sin(q.y * 2.4 - t * 0.7 + sin(q.x * 1.3 - t * 0.5) * 1.5);
	float c = sin((q.x + q.y) * 1.6 + t * 0.4);
	float v = abs(a + b + c) / 3.0;
	return pow(1.0 - v, 6.0);
}

void fragment() {
	float depth_k = clamp(((wpos.y - origin_y) - caustic_bottom) / (caustic_top - caustic_bottom), 0.0, 1.0);
	float up = clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0);
	float c = caustic(wpos.xz, TIME) * depth_k * up;
	ALBEDO = COLOR.rgb * (1.0 + c * 1.1);
	EMISSION = vec3(0.35, 0.75, 0.85) * c * 0.35;
	ROUGHNESS = 1.0;
}
