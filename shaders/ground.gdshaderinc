// Shared by the terrain and the close-up sand patch.
#include "res://shaders/waves.gdshaderinc"
global uniform float sim_time;
global uniform vec3 sun_dir;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lava : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lava_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D reef : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D caustic : filter_linear_mipmap, repeat_enable;
// Browser build only: analytic shadows instead of a shadow map
uniform int casters = 0;
uniform vec4 caster[24];   // x, z, half width, length
uniform sampler2D rock_shade : filter_linear, repeat_disable, hint_default_black;
uniform vec4 shade_box;    // x0, p0, width, depth
varying vec3 wp;
varying vec3 wn;

void ground(out vec3 alb, out float rough, out vec3 nrm, out vec3 emis, out float spec, mat4 view) {
	float p = -wp.z;
	vec3 N = normalize(wn);
	float big = texture(foam, wp.xz * 0.011).b;
	float mid = texture(foam, wp.xz * 0.05 + 0.3).b;
	float side = smoothstep(0.80, 0.62, N.y);
	float is_lava = clamp(smoothstep(LAVA - 16.0, LAVA + 7.0, p + (mid - 0.5) * 26.0) + side * 1.2, 0.0, 1.0);
	// Sand: two scales so it never tiles, warm where it is high and dry
	vec3 s1 = texture(sand, wp.xz * 0.31).rgb;
	vec3 s2 = texture(sand, wp.zx * 0.083).rgb;
	vec3 sc = s1 * (0.55 + s2 * 1.5) * vec3(1.42, 1.30, 1.12) * mix(0.82, 1.18, big);
	vec2 uvl = wp.xz * 0.16;
	vec3 lv = mix(texture(lava, uvl).rgb, abs(N.x) > abs(N.z) ? texture(lava, wp.zy * 0.11).rgb : texture(lava, wp.xy * 0.11).rgb, side) * mix(0.7, 1.7, mid);
	vec3 rf = texture(reef, wp.xz * 0.13).rgb;
	float w = water_h(wp.xz, sim_time) * smoothstep(LAVA - 11.0, LAVA + 14.0, p) - 40.0 * (1.0 - smoothstep(LAVA - 11.0, LAVA + 14.0, p));
	float depth = w - wp.y;
	float damp = smoothstep(-1.5, -0.1, depth) * is_lava;
	float under = smoothstep(0.3, 2.0, depth);
	// Green algae turf where the rocks stay wet
	float algae = smoothstep(0.42, 0.7, mid + N.y * 0.25 - 0.1) * smoothstep(-2.6, -0.5, depth) * step(LAVA + 26.0, p) * step(p, SUMMIT - 90.0);
	lv = mix(lv, vec3(0.16, 0.23, 0.05) * (0.5 + lv * 5.0), algae * 0.75);
	alb = mix(sc, lv, is_lava);
	// Turf takes over toward the top of the climb
	float turf = smoothstep(SUMMIT - 62.0, SUMMIT - 4.0, p + (mid - 0.5) * 70.0) * smoothstep(0.55, 0.85, N.y);
	alb = mix(alb, (0.35 + s1 * 1.6) * mix(vec3(0.12, 0.17, 0.03), vec3(0.27, 0.27, 0.07), big), turf);
	alb = mix(alb, rf * vec3(0.8, 0.9, 0.75) * mix(0.35, 1.2, mid), under * 0.8);
	alb *= mix(1.0, 0.5, damp * (1.0 - under));
	rough = mix(mix(0.96, 0.82, is_lava), 0.22, damp * (1.0 - under));
	spec = mix(0.25, 0.5, damp);
	vec3 t1 = texture(sand_n, wp.xz * 0.31).xyz * 2.0 - 1.0;
	vec3 t2 = texture(sand_n, wp.xz * 0.9 + 0.37).xyz * 2.0 - 1.0;
	vec3 tl = texture(lava_n, side > 0.5 ? (abs(N.x) > abs(N.z) ? wp.zy * 0.11 : wp.xy * 0.11) : uvl).xyz * 2.0 - 1.0;
	vec2 bump = mix((t1.xy * 1.5 + t2.xy * 0.8), tl.xy * 1.8, is_lava);
	// Wind ripples
	float rp = sin(wp.z * 7.0 + wp.x * 1.7 + big * 26.0 + mid * 5.0);
	bump.y += rp * 0.20 * (1.0 - is_lava) * smoothstep(0.35, 0.7, big);
	vec3 bw = side > 0.5 ? (abs(N.x) > abs(N.z) ? vec3(0.0, bump.y, bump.x) : vec3(bump.x, bump.y, 0.0)) : vec3(bump.x, 0.0, -bump.y);
	nrm = normalize(N + bw);
	nrm = (view * vec4(nrm, 0.0)).xyz;
	// Caustics
	vec2 c = wp.xz * 0.14 + sun_dir.xz * wp.y * 0.1;
	float ca = min(texture(caustic, c + sim_time * 0.021).r, texture(caustic, c * 1.23 - sim_time * 0.017).r);
	emis = alb * vec3(0.55, 1.0, 0.9) * ca * 5.0 * smoothstep(0.1, 1.0, depth) * exp(-max(depth, 0.0) * 0.13) * max(N.y, 0.0);
	if (casters > 0) {
		float sh = texture(rock_shade, (vec2(wp.x, p) - shade_box.xy) / shade_box.zw).r * step(depth, 0.5);
		vec2 dn = -normalize(sun_dir.xz);
		for (int i = 0; i < casters; i++) {
			vec2 q = wp.xz - caster[i].xy; float L = caster[i].w * 0.5;
			vec2 e = vec2((dot(q, dn) - L) / (L + 0.25), dot(q, vec2(-dn.y, dn.x)) / caster[i].z);
			sh = max(sh, smoothstep(1.0, 0.35, dot(e, e)));
		}
		// Slopes turned from the low sun
		alb *= 1.0 - 0.66 * sh;
	}
	// Thin wash of foam where the sea meets rock
	float edge = smoothstep(0.55, 0.0, abs(depth - 0.12)) * step(LAVA + 2.0, p);
	vec3 ff = texture(foam, wp.xz * 0.95 + sim_time * vec2(0.01, 0.03)).rgb; float fo = ff.r * 0.6 + ff.g * 0.6;
	alb = mix(alb, vec3(0.85), edge * smoothstep(0.35, 0.8, fo) * 0.7);
}
