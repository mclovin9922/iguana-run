// A shaft of light standing on the ground, brightest at the foot.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float sim_time;
uniform vec3 col = vec3(1.0, 0.82, 0.42);
uniform float k = 1.0;
varying vec3 n; varying vec3 v;
void vertex() { n = normalize(mat3(MODELVIEW_MATRIX) * vec3(NORMAL.x, 0.0, NORMAL.z)); v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float face = abs(dot(normalize(n), normalize(v))); float dust = 0.85 + 0.15 * sin(UV.x * 38.0 + sim_time * 0.7) * sin(UV.x * 17.0 - sim_time * 0.4);
	ALBEDO = to_light(col); ALPHA = k * face * face * dust * pow(UV.y, 1.4) * 0.34 * smoothstep(0.4, 3.0, -v.z);
}
