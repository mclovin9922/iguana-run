// Ground of the smaller arenas: four materials laid out by a map of them, with
// the shadows of everything that stands still painted in beforehand.
global uniform float sim_time;
global uniform float rained;      // how wet everything is
global uniform vec3 sun_dir;
uniform sampler2D m0 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m0_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m1 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m1_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m2 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m2_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m3 : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D m3_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D caustic : filter_linear_mipmap, repeat_enable;
uniform sampler2D lay : filter_linear, repeat_disable;       // how much of 1, 2 and 3; and how lumpy
uniform vec4 lay_box;                                         // x0, z0, 1 / width, 1 / depth
uniform vec4 m_scale = vec4(0.2);
uniform mat4 m_tint;                                          // colour, and gloss in w
uniform float rag = 0.5;                                      // how frayed the borders are
uniform float shade_k = 0.62;
uniform float water = -99.0;                                  // a pool's surface
uniform vec4 pool;                                            // x0, z0, x1, z1
uniform vec4 ring = vec4(0.0, 0.0, 1e6, 0.0);                 // outside this circle: middle, radius, strength
uniform vec3 ring_col = vec3(0.2, 1.0, 0.5);
uniform vec4 spot = vec4(0.0, 0.0, 1.0, 0.0);                 // inside this one
uniform vec3 spot_col = vec3(1.0, 0.8, 0.35);
uniform vec4 hearth = vec4(0.0);                              // a lake of lava: middle, how far its heat shows, strength
uniform float hot_y = -99.0;                                  // and the surface of whatever is rising from below
#include "res://shaders/casters.gdshaderinc"
#include "res://shaders/shade.gdshaderinc"
varying vec3 wp;
varying vec3 wn;

float lump_share(vec2 q) { return textureLod(lay, (q - lay_box.xy) * lay_box.zw, 0.0).a; }

void ground(out vec3 alb, out float rough, out vec3 nrm, out vec3 emis, out float spec, mat4 view) {
	vec3 N = normalize(wn); vec3 gx = dFdx(wp); vec3 gy = dFdy(wp);
	float big = texture(foam, wp.xz * 0.013).b; float mid = texture(foam, wp.xz * 0.06 + 0.3).b;
	vec4 w = texture(lay, (wp.xz - lay_box.xy) * lay_box.zw); w.rgb = smoothstep(vec3(0.5 - 0.5 * rag), vec3(0.5 + 0.5 * rag), w.rgb + (mid - 0.5) * rag * 0.8);
	w = vec4(max(0.0, 1.0 - w.r - w.g - w.b), w.rgb); w /= dot(w, vec4(1.0));
	// Steep faces take their texture from the side
	bool side = N.y < 0.62; bool xs = abs(N.x) > abs(N.z);
	vec2 q = side ? (xs ? wp.zy : wp.xy) : wp.xz; vec2 qx = side ? (xs ? gx.zy : gx.xy) : gx.xz; vec2 qy = side ? (xs ? gy.zy : gy.xy) : gy.xz;
	alb = vec3(0.0); rough = 0.0; vec2 bump = vec2(0.0);
#define LAYER(T, TN, I) if (w[I] > 0.01) { float k = m_scale[I]; vec3 c = textureGrad(T, q * k, qx * k, qy * k).rgb; vec3 c2 = textureGrad(T, q.yx * k * 0.27, qx.yx * k * 0.27, qy.yx * k * 0.27).rgb; c = mix(c, c * (0.45 + c2 * 1.3), 0.6 * step(0.5, m_tint[I].w)); alb += w[I] * c * m_tint[I].rgb * mix(0.8, 1.15, big); bump += w[I] * (textureGrad(TN, q * k, qx * k, qy * k).xy * 2.0 - 1.0); rough += w[I] * mix(0.35, 0.95, step(0.5, m_tint[I].w)); }
	LAYER(m0, m0_n, 0)
	LAYER(m1, m1_n, 1)
	LAYER(m2, m2_n, 2)
	LAYER(m3, m3_n, 3)
	bump *= 1.4; spec = 0.35; emis = vec3(0.0);
	nrm = normalize(N + (side ? (xs ? vec3(0.0, bump.y, bump.x) : vec3(bump.x, bump.y, 0.0)) : vec3(bump.x, 0.0, -bump.y)));
	nrm = (view * vec4(nrm, 0.0)).xyz;
	float in_pool = step(pool.x, wp.x) * step(wp.x, pool.z) * step(pool.y, wp.z) * step(wp.z, pool.w);
	if (in_pool > 0.5 && wp.y < 0.12) {
		float line = smoothstep(0.08, 0.0, abs(wp.y + 0.05)); alb = mix(alb * vec3(0.52, 1.05, 1.12) * 1.25, vec3(0.05, 0.22, 0.42), line);
		float d = water - wp.y;
		if (d > 0.0) { vec2 c = wp.xz * 0.16 + sun_dir.xz * wp.y * 0.1; float ca = min(texture(caustic, c + sim_time * 0.021).r, texture(caustic, c * 1.23 - sim_time * 0.017).r); emis = alb * vec3(0.6, 1.0, 0.95) * ca * 4.0 * smoothstep(0.0, 0.6, d); }
	}
	float sh = cast_shade(still_shade(wp, 0.5) * (hearth.w > 0.0 ? smoothstep(-0.05, 0.3, dot(N, sun_dir)) : 1.0), wp.xz);
	alb *= 1.0 - shade_k * sh; emis *= 1.0 - sh;
	if (ring.w > 0.0) { float d = distance(wp.xz, ring.xy) - ring.z; float e = smoothstep(-0.6, 0.2, d + (mid - 0.5) * 1.6); alb = mix(alb, alb * 0.35, e * ring.w); emis += ring_col * ring.w * (e * 0.05 + 0.5 * exp(-d * d * 1.6)) * (0.6 + 0.8 * mid); }
	if (hearth.w > 0.0) {      // the third floor is a crust, alight in its cracks where there is fire near
		float near = max(smoothstep(hearth.z, hearth.z * 0.62, distance(wp.xz, hearth.xy)), smoothstep(1.5, 0.0, wp.y - hot_y)); float cr = textureGrad(m2, q * m_scale.z, qx * m_scale.z, qy * m_scale.z).g;
		float seam = smoothstep(0.30, 0.10, cr) * w.b * near * (0.55 + 0.75 * mid) * (0.85 + 0.15 * sin(sim_time * 1.7 + wp.x + wp.z * 1.3)); emis += mix(vec3(0.75, 0.10, 0.01), vec3(1.0, 0.50, 0.10), seam) * seam * hearth.w * 1.5;
		float by = smoothstep(hearth.z, hearth.z * 0.5, distance(wp.xz, hearth.xy)); emis += alb * vec3(1.0, 0.38, 0.13) * by * by * 0.55 * hearth.w; emis += alb * vec3(1.0, 0.34, 0.08) * smoothstep(2.6, 0.0, wp.y - hot_y) * step(hot_y, wp.y) * 1.3;
	}
	if (spot.w > 0.0) { float d = distance(wp.xz, spot.xy) / spot.z; float e = 1.0 - smoothstep(0.93, 1.0, d); alb = mix(alb, alb * (1.0 + spot_col * 0.9), e * spot.w); emis += spot_col * spot.w * (e * 0.10 + 0.75 * smoothstep(0.10, 0.0, abs(d - 0.97))); }
}
