shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float sim_time;
varying float id;
void vertex() { id = float(INSTANCE_ID); }
void fragment() {
	float s = sin(UV.x * 3.14159); float f = 0.5 + 0.5 * sin(sim_time * (0.35 + fract(id * 0.37) * 0.5) + id * 2.1);
	float st = 0.7 + 0.3 * sin(UV.x * 23.0 + id + sim_time * 0.6);
	ALBEDO = to_light(vec3(0.30, 0.85, 0.74));
	ALPHA = s * s * st * f * (1.0 - UV.y) * smoothstep(0.0, 0.12, UV.y) * 0.20 * smoothstep(1.5, 6.0, -VERTEX.z);
}
