// Hawk shadow on the ground. COLOR.a = strength, COLOR.r = 1 when it is after you.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q);
	float body = smoothstep(0.75, 0.1, r) * 0.62;
	float ring = smoothstep(0.10, 0.02, abs(r - 0.86)) * COLOR.r * 0.8;
	ALBEDO = to_light(mix(vec3(0.02, 0.015, 0.01), vec3(0.85, 0.12, 0.05), ring));
	ALPHA = max(body, ring) * COLOR.a;
}
