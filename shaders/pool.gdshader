// Still water in a tiled pool.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
#include "res://shaders/gamma.gdshaderinc"
global uniform float sim_time;
global uniform vec3 sun_dir;
#include "res://shaders/shade.gdshaderinc"
uniform sampler2D wn_tex : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 a = texture(wn_tex, wp.xz * 0.09 + sim_time * vec2(0.010, 0.023)).xy + texture(wn_tex, wp.zx * 0.23 - sim_time * vec2(0.03, 0.012)).xy - 1.0;
	vec3 N = normalize(vec3(a.x * 0.5, 1.0, a.y * 0.5)); if (!FRONT_FACING) N = -N; vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); float f = pow(1.0 - max(dot(N, V), 0.0), 4.0);
	if (FRONT_FACING) { ALBEDO = to_light(vec3(0.03, 0.42, 0.48)); ALPHA = clamp(0.30 + f * 0.65, 0.0, 1.0); ROUGHNESS = 0.05; SPECULAR = 0.6; float sh = still_shade(wp, 0.5); ALBEDO *= 1.0 - 0.5 * sh; }
	else { ALBEDO = vec3(0.0); EMISSION = to_light(mix(vec3(0.05, 0.35, 0.42), vec3(0.6, 0.95, 0.98), smoothstep(0.3, 0.8, dot(N, V)))); ALPHA = 0.92; ROUGHNESS = 1.0; }
	NORMAL = (VIEW_MATRIX * vec4(N, 0.0)).xyz;
}
