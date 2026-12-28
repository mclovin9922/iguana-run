// The throne: a slab of basalt, glowing through its cracks before it goes under.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
global uniform float sim_time;
global uniform vec3 sun_dir;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D base_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float crack = 0.0;
uniform float lava_y = 6.2;
#include "res://shaders/casters.gdshaderinc"
varying vec3 wp; varying vec3 lp; varying vec3 ln;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lp = VERTEX; ln = NORMAL; }
void fragment() {
	bool top = ln.y > 0.6; vec2 q = top ? lp.xz : vec2(atan(lp.z, lp.x) * 2.9, lp.y);
	vec3 c = texture(base_tex, q * 0.22).rgb * mix(0.75, 1.25, texture(foam, q * 0.11).b) * (top ? vec3(0.62, 0.52, 0.48) : vec3(0.40, 0.31, 0.29));
	float f = texture(foam, q * 0.10 + 0.37).b; float f2 = texture(foam, q.yx * 0.23).b; float vein = pow(1.0 - abs(f * 1.3 + f2 * 0.7 - 1.0), 9.0 - 5.0 * crack);
	float low = smoothstep(0.55, 0.0, wp.y - lava_y); float glow = max(vein * crack * 1.6 * (0.8 + 0.2 * sin(sim_time * 17.0 + lp.x * 3.0)), low * 0.55 + vein * low);
	if (top) c *= 1.0 - 0.62 * cast_shade(0.0, wp.xz);
	c = mix(c, vec3(0.05, 0.03, 0.03), smoothstep(0.05, 0.3, vein * crack));
	ALBEDO = to_light(c); ROUGHNESS = 0.9; SPECULAR = 0.3;
	if (top) { vec3 m = texture(nor_tex, q * 0.22).xyz * 2.0 - 1.0; NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(m.x, 0.0, -m.y) * 1.2); }
	EMISSION = to_light(mix(vec3(0.9, 0.16, 0.02), vec3(1.0, 0.70, 0.22), clamp(glow, 0.0, 1.0)) * clamp(glow, 0.0, 1.0));
}
