// What a snake makes of movement: rings running out from it, facing whoever looks, more
// of them and faster the harder it moves. COLOR.r how hard, COLOR.g a phase.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float sim_time;
varying float hard; varying float ph;
void vertex() {
	hard = COLOR.r; ph = COLOR.g; float size = length(MODEL_MATRIX[0].xyz); vec3 o = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	size = max(size, -o.z * 0.045 * hard);      // never too small to make out
	MODELVIEW_MATRIX = mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, 0.0, -size, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(o, 1.0));
}
void fragment() {
	float r = length(UV * 2.0 - 1.0); float n = mix(1.0, 3.2, hard);
	float w = fract(r * n - sim_time * mix(0.5, 2.2, hard) + ph); float band = smoothstep(0.55, 0.95, w) * smoothstep(1.0, 0.96, w);
	float core = exp(-r * r * 22.0) * 0.8;
	ALBEDO = to_light(mix(vec3(0.75, 0.80, 0.88), vec3(1.0, 0.93, 0.74), hard)); ALPHA = clamp((band * (1.0 - r) + core) * smoothstep(0.02, 0.35, hard) * (0.30 + 0.70 * hard), 0.0, 1.0) * step(r, 1.0);
}
