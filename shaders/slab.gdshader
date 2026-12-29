// The throne: a raft of basalt columns with a ring cut into its top. The ring is where to
// stand, and what standing there is worth: it fills, an eighth at a time, for whoever holds it.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
global uniform float sim_time;
global uniform vec3 sun_dir;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D base_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float crack = 0.0;
uniform float lava_y = 6.2;
uniform float r = 3.1;
uniform float fill = 0.0;          // eighths, for whoever is on it
uniform float call = 0.0;          // 1: nobody on it, come and take it
uniform float strife = 0.0;        // 1: more than one, and nobody gets anything
uniform vec3 fire = vec3(1.0, 0.72, 0.22);
#include "res://shaders/casters.gdshaderinc"
varying vec3 wp; varying vec3 lp; varying vec3 ln;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lp = VERTEX; ln = NORMAL; }
void fragment() {
	bool top = ln.y > 0.6; vec2 q = top ? lp.xz : vec2(atan(lp.z, lp.x) * 2.9, lp.y);
	vec3 c = texture(base_tex, q * 0.30).rgb * mix(0.7, 1.3, texture(foam, q * 0.11).b) * (top ? mix(vec3(1.75, 1.68, 1.62), vec3(0.85, 0.80, 0.82), smoothstep(0.60, 0.66, length(lp.xz) / r)) : vec3(0.50, 0.44, 0.46));
	float f = texture(foam, q * 0.10 + 0.37).b; float f2 = texture(foam, q.yx * 0.23).b; float vein = pow(1.0 - abs(f * 1.3 + f2 * 0.7 - 1.0), 9.0 - 5.0 * crack);
	float low = smoothstep(0.75, 0.0, wp.y - lava_y); float glow = max(vein * crack * 1.6 * (0.8 + 0.2 * sin(sim_time * 17.0 + lp.x * 3.0)), low * 0.55 + vein * low);
	if (top) c *= 1.0 - 0.62 * cast_shade(0.0, wp.xz);
	c = mix(c, vec3(0.05, 0.03, 0.03), smoothstep(0.05, 0.3, vein * crack));
	vec3 em = mix(vec3(0.9, 0.16, 0.02), vec3(1.0, 0.70, 0.22), clamp(glow, 0.0, 1.0)) * clamp(glow, 0.0, 1.0);
	if (top) {
		float d = length(lp.xz) / r; float a = fract(atan(lp.x, lp.z) / 6.28318 + 1.0) * 8.0; float px = fwidth(d) + 0.001; float worn = (f2 - 0.5) * 0.03;
		float gap = min(fract(a), 1.0 - fract(a)) / 8.0 * 6.28318 * d; float cut_ = smoothstep(px, -px, abs(d + worn * 0.4 - 0.80) - 0.085) * smoothstep(0.030 - px, 0.030 + px, gap);
		float line = smoothstep(px, -px, abs(d + worn * 0.3 - 0.60) - 0.010); float lip = smoothstep(px, -px, abs(d + worn * 0.4 - 0.80) - 0.115);
		c *= 1.0 - 0.55 * lip; c *= 1.0 - 0.6 * line;
		float full = smoothstep(0.03, -0.03, a - fill); float mol = texture(foam, lp.xz * 0.42 + vec2(sim_time * 0.05, 0.0) + 0.25 * texture(foam, lp.zx * 0.3 - sim_time * 0.03).b).b;
		vec3 ember = vec3(0.80, 0.16, 0.02) * (0.10 + 1.1 * pow(1.0 - abs(texture(foam, lp.xz * 0.8).b * 2.0 - 1.0), 5.0));
		float wave = call * (0.45 + 0.55 * pow(0.5 + 0.5 * sin(sim_time * 3.2 - d * 7.0), 2.0)); vec3 come = vec3(1.0, 0.62, 0.20) * wave;
		vec3 on = mix(ember, mix(fire * vec3(0.80, 0.45, 0.30), min(fire * vec3(1.0, 1.15, 1.5) + 0.05, vec3(1.0)), smoothstep(0.30, 0.68, mol)), full); on = max(on, come); on = mix(on, vec3(1.0, 0.10, 0.03) * (0.35 + 0.65 * step(0.45, fract(sim_time * 3.0 + floor(a) * 0.37))), strife * (1.0 - full * 0.4));
		c *= 1.0 - 0.92 * cut_; em = max(em, on * cut_ * (1.0 - crack * 0.5)); em = max(em, (come + fire * (1.0 - call) * 0.55 * (1.0 - strife) * step(0.001, fill)) * line);
		em += c * fire * 0.7 * smoothstep(0.42, 0.0, abs(d - 0.80)) * max(call * wave, step(0.001, fill)) * (1.0 - strife);
	}
	ALBEDO = to_light(c); ROUGHNESS = 0.85; SPECULAR = 0.35;
	if (top) { vec3 m = texture(nor_tex, q * 0.30).xyz * 2.0 - 1.0; NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * vec3(m.x, 0.0, -m.y) * 1.2); }
	EMISSION = to_light(em) * 1.25;
}
