// Any scanned or modelled thing in an arena: its own textures, and the shade it stands in.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/gamma.gdshaderinc"
global uniform vec3 sun_dir;
#include "res://shaders/shade.gdshaderinc"
uniform sampler2D base_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 tint = vec4(1.0);
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float cut = 0.0;             // leaves: where alpha becomes a hole
uniform float sway = 0.0;
uniform float shade_k = 0.62;
uniform vec3 stripe = vec3(0.0);     // every other panel of a parasol
uniform vec3 glow = vec3(0.0);
global uniform float sim_time;
global uniform vec4 cave_in;         // see bones_ground
varying vec3 wp; varying vec2 mid;
void vertex() {
	mid = VERTEX.xz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (cave_in.w < 1e5) {
		vec2 om = MODEL_MATRIX[3].xz; float d = dot(om, om) > 0.01 ? length(om) : length(wp.xz); float down = d > cave_in.x + 0.4 ? 60.0 : d > cave_in.y + 0.4 ? cave_in.z * (1.0 + 0.4 * sin(wp.x * 1.3 + wp.z)) : 0.0;
		float jolt = d > cave_in.w && down <= 0.0 ? 0.03 * sin(sim_time * 61.0 + wp.x * 2.0) : 0.0;
		if (down + abs(jolt) > 0.0) VERTEX += (vec4(jolt, -down, jolt, 0.0) * MODEL_MATRIX).xyz / max(dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), 1e-4);
	}
	if (sway > 0.0) { vec3 o = MODEL_MATRIX[3].xyz; float h = max(wp.y - o.y, 0.0); vec2 s = vec2(sin(sim_time * 1.3 + o.x + wp.y * 0.6), sin(sim_time * 1.7 + o.z + wp.x * 0.5)) * sway * h * 0.04; VERTEX += (vec4(s.x, 0.0, s.y, 0.0) * MODEL_MATRIX).xyz / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz); }
}
void fragment() {
	vec4 a = texture(base_tex, UV); a.rgb *= tint.rgb; if (a.a < cut) discard;
	if (stripe.r > 0.0) a.rgb = mix(a.rgb, stripe, step(0.5, fract(atan(mid.y, mid.x) * 0.63662 + 0.125)));
	vec3 orm = texture(orm_tex, UV).rgb;
	if (bump > 0.0) {
		vec3 m = vec3(texture(nor_tex, UV).xy * 2.0 - 1.0, 0.0); m.z = sqrt(max(0.0, 1.0 - dot(m.xy, m.xy))); m.xy *= bump; vec3 N = normalize(NORMAL); vec3 dp1 = dFdx(VERTEX); vec3 dp2 = dFdy(VERTEX); vec2 d1 = dFdx(UV); vec2 d2 = dFdy(UV);
		vec3 p2 = cross(dp2, N); vec3 p1 = cross(N, dp1); vec3 T = p2 * d1.x + p1 * d2.x; vec3 B = p2 * d1.y + p1 * d2.y; float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
		NORMAL = normalize(N * max(m.z, 0.3) + (T * m.x - B * m.y) * inv);
	}
	a.rgb *= 1.0 - shade_k * still_shade(wp, 0.7);
	if (cut > 0.0) BACKLIGHT = to_light(a.rgb * 0.5);
	ALBEDO = to_light(a.rgb); ROUGHNESS = rough * orm.g; METALLIC = metal * orm.b; SPECULAR = 0.4; EMISSION = to_light(a.rgb * glow);
}
