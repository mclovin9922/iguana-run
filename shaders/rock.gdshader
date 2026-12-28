// Scanned rock: its own colour and relief, a finer lava grain close up, dust on
// the ledges and sand drifted against the foot.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
uniform sampler2D base_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(0.3);
uniform float desat = 0.6;
uniform float grain_scale = 0.35;
uniform float foot = 0.10;          // share of the height the sand climbs
uniform float dust = 0.5;
uniform vec3 sand_col = vec3(0.78, 0.70, 0.58);
varying vec3 wp; varying vec3 wn; varying float hgt; varying float place;
uniform float y0 = 0.0; uniform float y1 = 1.0;
global uniform vec4 cave_in;         // see bones_ground
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz)));
	hgt = (VERTEX.y - y0) / (y1 - y0); place = -MODEL_MATRIX[3].z;
	float cd = length(MODEL_MATRIX[3].xz); if (cd > cave_in.y) VERTEX += (vec4(0.0, -(cd > cave_in.x ? 60.0 : cave_in.z), 0.0, 0.0) * MODEL_MATRIX).xyz / max(dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), 1e-4);
}
void fragment() {
	vec3 a = texture(base_tex, UV).rgb; a = mix(a, vec3(dot(a, vec3(0.3, 0.59, 0.11))), desat);
	vec3 an = abs(normalize(wn)); vec2 g = an.y > max(an.x, an.z) ? wp.xz : an.x > an.z ? wp.zy : wp.xy;
	vec3 gr = texture(grain, g * grain_scale).rgb; float near_ = 1.0 - smoothstep(14.0, 40.0, length(VERTEX));
	float lum = dot(gr, vec3(0.333)); a *= tint * mix(1.0, 0.45 + lum * 5.0, 0.75 * near_ + 0.25);
	vec3 m = texture(nor_tex, UV).xyz * 2.0 - 1.0; vec3 gn = texture(grain_n, g * grain_scale).xyz * 2.0 - 1.0; m.xy = m.xy * 1.3 + gn.xy * 0.8 * near_;
	vec3 N = normalize(NORMAL); vec3 dp1 = dFdx(VERTEX); vec3 dp2 = dFdy(VERTEX); vec2 d1 = dFdx(UV); vec2 d2 = dFdy(UV);
	vec3 p2 = cross(dp2, N); vec3 p1 = cross(N, dp1); vec3 T = p2 * d1.x + p1 * d2.x; vec3 B = p2 * d1.y + p1 * d2.y; float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
	N = normalize(N * max(m.z, 0.3) + (T * m.x - B * m.y) * inv); vec3 Nw = normalize((INV_VIEW_MATRIX * vec4(N, 0.0)).xyz);
	float n = texture(noise, wp.xz * 0.21).b; float dry = 1.0 - smoothstep(330.0, 352.0, place); float sea = (1.0 - dry) * (1.0 - smoothstep(540.0, 556.0, place));   // sand on the beach only
	float s = max(smoothstep(foot * (1.6 * n + 0.35), foot * 0.25 * n, hgt), dust * smoothstep(0.62, 0.95, Nw.y + (n - 0.5) * 0.35)) * dry;
	a = mix(a, sand_col * (0.75 + 0.5 * lum * 3.0), s);
	float wet = sea * smoothstep(3.0, 0.5, wp.y); a = mix(a, a * vec3(0.55, 0.62, 0.5) + vec3(0.02, 0.035, 0.008) * n, wet);
	float under = smoothstep(0.0, -1.2, wp.y) * sea; a = mix(a, a * 0.6 + vec3(0.10, 0.13, 0.05) * (0.4 + n), under * smoothstep(0.0, 0.7, Nw.y));
	ALBEDO = to_light(a); NORMAL = N; ROUGHNESS = mix(0.9, 0.35, wet * (1.0 - under)); SPECULAR = 0.35;
}
