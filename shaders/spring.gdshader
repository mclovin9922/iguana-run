// A hot spring: dark and deep in the middle, crusted pale round its edge, the sky lying on it.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode cull_disabled, depth_draw_opaque;
global uniform float sim_time;
uniform sampler2D wn_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform float r = 2.0;
varying vec3 wp; varying vec2 lp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lp = VERTEX.xz; }
void fragment() {
	vec2 a = texture(wn_tex, wp.xz * 0.11 + sim_time * vec2(0.012, 0.021)).xy + texture(wn_tex, wp.zx * 0.27 - sim_time * vec2(0.03, 0.012)).xy - 1.0;
	float n = texture(foam, wp.xz * 0.21).b - 0.5; float d = length(lp) / r + n * 0.22; if (d > 0.99) discard;
	vec3 N = normalize(vec3(a.x * 0.45, 1.0, a.y * 0.45)); vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz); float f = 0.04 + 0.96 * pow(1.0 - max(dot(N, V), 0.0), 5.0);
	vec3 deep = mix(vec3(0.012, 0.075, 0.095), vec3(0.09, 0.27, 0.27), smoothstep(0.25, 0.85, d)); deep = mix(deep, vec3(0.42, 0.37, 0.27), smoothstep(0.84, 0.97, d) * 0.8);
	ALBEDO = to_light(deep); EMISSION = to_light(mix(vec3(0.20, 0.17, 0.24), vec3(0.62, 0.34, 0.30), clamp(0.5 + a.x * 1.5, 0.0, 1.0)) * f * 0.85);
	ALPHA = clamp(mix(0.93, 0.35, smoothstep(0.80, 0.99, d)) + f * 0.4, 0.0, 1.0); ROUGHNESS = 0.08; SPECULAR = 0.6; NORMAL = (VIEW_MATRIX * vec4(N, 0.0)).xyz;
}
