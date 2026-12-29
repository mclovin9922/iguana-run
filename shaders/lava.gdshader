// Molten rock: plates of dark crust drifting over the glow, brightest in the seams.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
global uniform float sim_time;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D crust : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int kind = 0;              // 0 a lake, 1 pouring off an edge, 2 a stream down a slope (UV in metres: across, along)
uniform float run = 0.0;           // how far the stream has got
uniform float tail = 0.0;          // and where it now begins
uniform float warn = 0.0;          // 0 to 1: the way glows through its cracks before any comes
uniform float wide = 2.0;
uniform float shore = 0.0;         // radius of the lake: hotter along its edge
uniform vec4 boil = vec4(0.0);     // x, z, radius, how hard it boils there
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 rnd(vec2 c) { return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453); }
/// How far from the seam between two plates, and a number for this plate.
vec2 plates(vec2 p, float t) {
	vec2 c = floor(p); vec2 f = p - c; float a = 9.0; float b = 9.0; float id = 0.0;
	for (int j = -1; j < 2; j++) for (int i = -1; i < 2; i++) {
		vec2 g = vec2(float(i), float(j)); vec2 h = rnd(mod(c + g, 289.0)); vec2 o = g + 0.5 + 0.42 * sin(t + 6.2831 * h) - f; float d = dot(o, o);
		if (d < a) { b = a; a = d; id = h.x; } else if (d < b) b = d;
	}
	return vec2(sqrt(b) - sqrt(a), id);
}
void fragment() {
	float t = sim_time * 0.02; vec2 q = wp.xz + vec2(sin(sim_time * 0.05), cos(sim_time * 0.04)) * 1.5;
	if (kind == 1) q = vec2(UV.x, wp.y * 0.35 + sim_time * 1.3); else if (kind == 2) q = vec2(UV.x * 1.3, UV.y * 0.6 - sim_time * 1.1) + 7.0;
	vec2 w = vec2(texture(foam, q * 0.07 + t).b, texture(foam, q.yx * 0.07 - t * 0.8).b) - 0.5; float soft = clamp(length(fwidth(q)) * 1.5, 0.0, 1.0);
	float a = texture(foam, q * 0.05 + w * 0.2 + vec2(t, 0.0)).b; float fine = texture(foam, q * 0.45 + w * 0.6 + t).b;
	vec2 big = plates(q * 0.42 + w * 1.3, sim_time * 0.11); vec2 small = plates(q * 1.25 + w * 2.0 + 5.0, sim_time * 0.17);
	float hard = 0.0; float d = 9.0; if (boil.w > 0.0) { d = distance(wp.xz, boil.xy) / boil.z; hard = boil.w * smoothstep(1.25, 0.6, d) * (0.65 + 0.35 * sin(d * 16.0 - sim_time * 9.0)); }
	float edge = shore > 0.0 ? smoothstep(1.9, 0.0, shore - length(wp.xz)) : 0.0;
	float heat = clamp(smoothstep(0.38, 0.74, a) * 0.8 + 0.22 * big.y + hard + edge * 0.22 + (kind == 0 ? 0.0 : 0.35), 0.0, 1.35);
	float s1 = exp(-big.x * mix(13.0, 4.2, clamp(heat, 0.0, 1.0))); float s2 = exp(-small.x * mix(15.0, 5.5, clamp(heat, 0.0, 1.0)));
	float h = clamp(s1 * (0.75 + 0.45 * heat) + s2 * (0.10 + 0.55 * heat) * (0.6 + fine * 0.8) + smoothstep(0.75, 1.3, heat) * 0.55, 0.0, 1.3); h = mix(h, 0.22 + 0.45 * heat, soft * 0.6);
	float pulse = 0.90 + 0.10 * sin(sim_time * 1.3 + q.x * 0.3 + q.y * 0.2);
	vec3 rock = texture(crust, q * 0.17 + big.y).rgb * vec3(0.30, 0.24, 0.24) * (0.6 + 0.7 * small.y);
	vec3 hot = mix(vec3(0.50, 0.035, 0.0), vec3(1.0, 0.31, 0.03), smoothstep(0.15, 0.62, h)); hot = mix(hot, vec3(1.0, 0.78, 0.34), smoothstep(0.66, 1.12, h)) * pulse;
	if (kind == 2) {
		float rag = (a + fine - 1.0) * 1.4; float side = wide - abs(UV.x) + rag * 0.5; float along = min(run - UV.y, UV.y - tail) + rag;
		if (side < 0.0 || along < 0.0) {      // not here yet, or never: only the glow in the cracks
			float vein = pow(1.0 - abs(texture(foam, UV * 0.21).b * 2.0 - 1.0), 7.0) * step(-0.2, side); if (vein * warn * (0.75 + 0.25 * sin(sim_time * 14.0)) < 0.22) discard; h = 0.5; hot = vec3(1.0, 0.36, 0.05);
		} else h = max(h, smoothstep(0.9, 0.0, along));
	}
	ALBEDO = to_light(mix(rock, hot, smoothstep(0.05, 0.36, h))) * (1.0 + 1.3 * smoothstep(0.55, 1.1, h));
}
