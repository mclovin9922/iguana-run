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
uniform vec4 caster[24];   // x, z, heading, size (negative: a round blob)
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
	// The first part of the beach has no lava, reef, water or caustics to work out
	bool shore = p > LAVA - 30.0; vec3 gx = dFdx(wp); vec3 gy = dFdy(wp);
	float is_lava = clamp(smoothstep(LAVA - 16.0, LAVA + 7.0, p + (mid - 0.5) * 26.0) + side * 1.2, 0.0, 1.0);
	// Sand: two scales so it never tiles, warm where it is high and dry
	vec3 s1 = texture(sand, wp.xz * 0.31).rgb;
	vec3 s2 = texture(sand, wp.zx * 0.083).rgb;
	vec3 sc = s1 * (0.55 + s2 * 1.5) * vec3(1.42, 1.30, 1.12) * mix(0.74, 1.14, big);
	sc = mix(vec3(dot(sc, vec3(0.3, 0.6, 0.1))), sc, 0.42) * vec3(1.30, 1.27, 1.22);   // pale coral sand
	vec2 uvl = wp.xz * 0.16;
	bool xs = abs(N.x) > abs(N.z); vec3 lv = vec3(0.0); vec2 us = (xs ? wp.zy : wp.xy) * 0.11; vec2 ux = (xs ? gx.zy : gx.xy) * 0.11; vec2 uy = (xs ? gy.zy : gy.xy) * 0.11;
	if (is_lava > 0.002) {
		if (side < 0.998) lv = textureGrad(lava, uvl, gx.xz * 0.16, gy.xz * 0.16).rgb;
		if (side > 0.002) lv = mix(lv, textureGrad(lava, us, ux, uy).rgb, side);
		lv *= mix(0.7, 1.7, mid);
	}
	float w = shore ? water_h(wp.xz, sim_time) * smoothstep(LAVA - 11.0, LAVA + 14.0, p) - 40.0 * (1.0 - smoothstep(LAVA - 11.0, LAVA + 14.0, p)) : -40.0;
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
	if (under > 0.0) alb = mix(alb, textureGrad(reef, wp.xz * 0.13, gx.xz * 0.13, gy.xz * 0.13).rgb * vec3(0.8, 0.9, 0.75) * mix(0.35, 1.2, mid), under * 0.8);
	alb *= mix(1.0, 0.5, damp * (1.0 - under));
	rough = mix(mix(0.96, 0.82, is_lava), 0.22, damp * (1.0 - under));
	spec = mix(0.25, 0.5, damp);
	vec3 t1 = texture(sand_n, wp.xz * 0.31).xyz * 2.0 - 1.0;
	vec3 t2 = texture(sand_n, wp.xz * 0.9 + 0.37).xyz * 2.0 - 1.0;
	vec3 tl = vec3(0.0); if (is_lava > 0.002) tl = (side > 0.5 ? textureGrad(lava_n, us, ux, uy) : textureGrad(lava_n, uvl, gx.xz * 0.16, gy.xz * 0.16)).xyz * 2.0 - 1.0;
	vec2 bump = mix((t1.xy * 1.5 + t2.xy * 0.8), tl.xy * 1.8, is_lava);
	// Wind ripples
	float rp = sin(wp.z * 7.0 + wp.x * 1.7 + big * 26.0 + mid * 5.0);
	bump.y += rp * 0.20 * (1.0 - is_lava) * smoothstep(0.35, 0.7, big);
	vec3 bw = side > 0.5 ? (abs(N.x) > abs(N.z) ? vec3(0.0, bump.y, bump.x) : vec3(bump.x, bump.y, 0.0)) : vec3(bump.x, 0.0, -bump.y);
	nrm = normalize(N + bw);
	nrm = (view * vec4(nrm, 0.0)).xyz;
	// Caustics
	emis = vec3(0.0);
	if (depth > 0.1) {
	vec2 c = wp.xz * 0.14 + sun_dir.xz * wp.y * 0.1; vec2 cx = gx.xz * 0.14 + sun_dir.xz * gx.y * 0.1; vec2 cy = gy.xz * 0.14 + sun_dir.xz * gy.y * 0.1;
	float ca = min(textureGrad(caustic, c + sim_time * 0.021, cx, cy).r, textureGrad(caustic, c * 1.23 - sim_time * 0.017, cx * 1.23, cy * 1.23).r);
	emis = alb * vec3(0.55, 1.0, 0.9) * ca * 5.0 * smoothstep(0.1, 1.0, depth) * exp(-max(depth, 0.0) * 0.13) * max(N.y, 0.0);
	}
	if (casters > 0) {
		float sh = texture(rock_shade, (vec2(wp.x, p) - shade_box.xy) / shade_box.zw).r * step(depth, 0.5);
		vec2 dn = -normalize(sun_dir.xz);
		for (int i = 0; i < casters; i++) {
			float z = caster[i].w; vec2 q = wp.xz - caster[i].xy; float qq = dot(q, q); if (qq > z * z * 4.0 + 0.3) continue;
			if (z < 0.0) { q = (q - dn * 0.12) / -z; sh = max(sh, smoothstep(1.0, 0.35, dot(q, q))); continue; }
			vec2 fw = -vec2(sin(caster[i].z), cos(caster[i].z)); vec2 rt = vec2(-fw.y, fw.x);
			vec2 c1 = (q - dn * 0.20 * z - fw * 0.10 * z) ; vec2 e = vec2(dot(c1, fw) / (0.62 * z), dot(c1, rt) / (0.18 * z));          // trunk and head
			vec2 c2 = (q - dn * 0.10 * z + fw * 0.80 * z); vec2 t = vec2(dot(c2, fw) / (0.50 * z), dot(c2, rt) / (0.08 * z));          // tail
			vec2 c3 = q - dn * 0.06 * z; vec2 k = vec2(dot(c3, fw) / (0.42 * z), dot(c3, rt) / (0.40 * z));                             // contact, under the legs
			sh = max(sh, max(max(smoothstep(1.0, 0.55, dot(e, e)), smoothstep(1.0, 0.4, dot(t, t)) * 0.8), smoothstep(1.0, 0.0, dot(k, k)) * 0.8));
		}
		// Slopes turned from the low sun
		alb *= 1.0 - 0.66 * sh;
	}
	// Thin wash of foam where the sea meets rock
	if (shore && depth > -0.45 && depth < 0.7) {
	float edge = smoothstep(0.55, 0.0, abs(depth - 0.12)) * step(LAVA + 2.0, p);
	vec3 ff = textureGrad(foam, wp.xz * 0.95 + sim_time * vec2(0.01, 0.03), gx.xz * 0.95, gy.xz * 0.95).rgb; float fo = ff.r * 0.6 + ff.g * 0.6;
	alb = mix(alb, vec3(0.85), edge * smoothstep(0.35, 0.8, fo) * 0.7);
	}
}
