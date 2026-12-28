// Molten rock: dark crust sliding over the glow, brightest in the cracks.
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
uniform vec4 boil = vec4(0.0);     // x, z, radius, how hard it boils there
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float t = sim_time * 0.02; vec2 q = wp.xz;
	if (kind == 1) q = vec2(UV.x, wp.y * 0.35 + sim_time * 1.3); else if (kind == 2) q = vec2(UV.x * 1.6, UV.y * 0.6 - sim_time * 1.1) + 7.0;
	vec2 w = vec2(texture(foam, q * 0.045 + t).b, texture(foam, q.yx * 0.045 - t * 0.8).b) - 0.5;
	float a = texture(foam, q * 0.075 + w * 0.35 + vec2(t, 0.0)).b; float b = texture(foam, q * 0.17 - w * 0.3 - vec2(0.0, t * 1.4)).b;
	float hard = 0.0; if (boil.w > 0.0) { float d = distance(wp.xz, boil.xy) / boil.z; hard = boil.w * smoothstep(1.15, 0.5, d) * (0.6 + 0.4 * sin(d * 16.0 - sim_time * 9.0)); }
	float h = smoothstep(0.36, 0.82, a * 0.50 + b * 0.56 + hard * 0.35); float pulse = 0.88 + 0.12 * sin(sim_time * 1.3 + q.x * 0.3 + q.y * 0.2);
	vec3 rock = texture(crust, q * 0.12 + w * 0.2).rgb * vec3(0.30, 0.15, 0.12);
	float fine = texture(foam, q * 0.41 + w * 0.6 + t).b; vec3 hot = mix(vec3(0.62, 0.07, 0.01), vec3(1.0, 0.40, 0.06), smoothstep(0.30, 1.0, h * (0.55 + fine * 0.75))) * pulse; hot = mix(hot, vec3(1.0, 0.66, 0.20), smoothstep(0.82, 1.0, h) * smoothstep(0.55, 0.8, fine));
	if (kind == 2) {
		float rag = (a + b - 1.0) * 1.6; float edge = wide - abs(UV.x) + rag * 0.5; float along = min(run - UV.y, UV.y - tail) + rag;
		if (edge < 0.0 || along < 0.0) {      // not here yet, or never: only the glow in the cracks
			float vein = pow(1.0 - abs(texture(foam, UV * 0.21).b * 2.0 - 1.0), 7.0) * step(-0.2, edge); if (vein * warn * (0.75 + 0.25 * sin(sim_time * 14.0)) < 0.22) discard; h = 1.0; hot = vec3(1.0, 0.45, 0.08);
		} else h = max(h, smoothstep(0.9, 0.0, along));
	}
	ALBEDO = to_light(mix(rock, hot, smoothstep(0.02, 0.45, h)));
}
