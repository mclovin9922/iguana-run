shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode cull_disabled, depth_draw_opaque, blend_mix;
#include "res://shaders/waves.gdshaderinc"
global uniform float sim_time;
global uniform vec3 sun_dir;
uniform sampler2D wn_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam : filter_linear_mipmap_anisotropic, repeat_enable;
uniform highp sampler2D heights : filter_nearest, repeat_disable;
uniform vec4 grid;
uniform float lift = 1.0;
varying vec3 wp;
varying float bed;
void vertex() {
	vec2 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float far = 1.0 - smoothstep(110.0, 220.0, length(q - CAMERA_POSITION_WORLD.xz));
	float h = water_h(q, sim_time);
	float e = 0.35;
	NORMAL = normalize(vec3(h - water_h(q + vec2(e, 0), sim_time), e, h - water_h(q + vec2(0, e), sim_time)) * vec3(far, 1.0, far));
	VERTEX.y = h * mix(0.25, 1.0, far);
	wp = vec3(q.x, VERTEX.y, q.y);
	vec2 g = clamp((vec2(q.x, -q.y) - grid.xy) / grid.z, vec2(0.0), vec2(179.0, 1099.0));
	bed = texelFetch(heights, ivec2(g + 0.5), 0).r;
}
void fragment() {
	float p = -wp.z; float t = sim_time;
	vec2 a = texture(wn_tex, wp.xz * 0.11 + t * vec2(0.012, 0.045)).xy - 0.5;
	vec2 b = texture(wn_tex, wp.zx * 0.037 + t * vec2(-0.02, 0.011)).xy - 0.5;
	vec2 c = texture(wn_tex, wp.xz * 0.43 + t * vec2(-0.03, 0.08)).xy - 0.5;
	float fade = 1.0 / (1.0 + length(VERTEX) * 0.025);
	vec3 N = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (!FRONT_FACING) N = -N;
	N = normalize(N + vec3(a.x + b.x * 1.3 + c.x * 0.6, 0.0, a.y + b.y * 1.3 + c.y * 0.6) * mix(0.35, 0.9, fade));
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float depth = max(wp.y - bed, 0.0);
	float d = surge_d(wp.x, p, t); float amp = surge_amp(wp.x, p);
	float crest = exp(-(d * d) / (d < 0.0 ? 3.2 : 22.0)) * smoothstep(0.6, 1.7, amp);
	// Foam: rollers, their trailing lace, and the shoreline
	vec3 f1 = texture(foam, wp.xz * 0.13 + vec2(0.0, t * 0.05)).rgb;
	vec3 f2 = texture(foam, wp.xz * 0.37 + vec2(t * 0.02, t * 0.11)).rgb;
	float trail = smoothstep(26.0, 1.0, d) * step(0.0, d) * smoothstep(0.5, 1.6, amp);
	float lace = f1.r * 0.6 + f2.r * 0.4;
	float fm = crest * smoothstep(0.12, 0.65, lace + crest * 0.55);
	fm = max(fm, trail * smoothstep(0.62, 0.95, lace + trail * 0.34) * 0.85);
	fm = max(fm, smoothstep(1.3, 0.0, depth) * smoothstep(0.42, 0.8, lace + 0.2));
	fm = max(fm, smoothstep(0.7, 0.95, f1.b) * smoothstep(0.6, 0.95, lace) * 0.3 * w_calm(p));
	fm *= mix(1.0, 0.7 + f2.g * 0.5, fade);
	fm = clamp(fm, 0.0, 1.0);
	if (FRONT_FACING) {
		vec3 deep = vec3(0.006, 0.055, 0.062); vec3 shallow = vec3(0.05, 0.27, 0.23);
		vec3 col = mix(shallow, deep, 1.0 - exp(-depth * 0.35));
		// Light glowing through the thin top of a wave, looking toward the sun
		float back = pow(max(dot(-V, normalize(sun_dir * vec3(1.0, 0.3, 1.0))), 0.0), 3.0);
		float thin = smoothstep(0.25, 1.9, wp.y);
		EMISSION = vec3(0.07, 0.42, 0.34) * thin * (0.12 + back * 0.75) * (1.0 - fm);
		col *= lift; EMISSION = (EMISSION + col * 0.22 * (lift - 1.0) * (1.0 - fm)) * mix(1.0, 1.6, lift - 1.0);
		EMISSION = to_light(EMISSION); ALBEDO = to_light(mix(col, vec3(0.86, 0.9, 0.9), fm));
		ROUGHNESS = mix(0.07 + 0.16 * (1.0 - fade), 0.85, fm);
		SPECULAR = 0.5;
		float fr = pow(1.0 - max(dot(N, V), 0.0), 4.0);
		ALPHA = clamp(max(1.0 - exp(-depth * 0.75) + 0.12, fm) + fr * 0.6, 0.0, 1.0);
		NORMAL = (VIEW_MATRIX * vec4(N, 0.0)).xyz;
	} else {
		// From below: a bright window overhead, dark mirror at glancing angles
		float up = max(dot(-V, vec3(0, 1, 0)) + (a.x + b.y + c.x) * 0.9, 0.0);
		float win = smoothstep(0.35, 0.85, up);
		ALBEDO = vec3(0.0);
		EMISSION = to_light(mix(vec3(0.012, 0.12, 0.125) * lift, vec3(0.42, 0.86, 0.80), win) * (1.0 - fm * 0.55));
		ROUGHNESS = 1.0; SPECULAR = 0.0; ALPHA = 0.96;
	}
}
