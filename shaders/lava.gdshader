// Molten rock: dark crust sliding over the glow, brightest in the cracks.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, fog_disabled, shadows_disabled;
global uniform float sim_time;
uniform sampler2D foam : filter_linear_mipmap, repeat_enable;
uniform sampler2D crust : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 q = wp.xz; float t = sim_time * 0.02; vec2 w = vec2(texture(foam, q * 0.045 + t).b, texture(foam, q.yx * 0.045 - t * 0.8).b) - 0.5;
	float a = texture(foam, q * 0.075 + w * 0.35 + vec2(t, 0.0)).b; float b = texture(foam, q * 0.17 - w * 0.3 - vec2(0.0, t * 1.4)).b;
	float h = smoothstep(0.30, 0.75, a * 0.62 + b * 0.46); float pulse = 0.88 + 0.12 * sin(sim_time * 1.3 + q.x * 0.3 + q.y * 0.2);
	vec3 rock = texture(crust, q * 0.12 + w * 0.2).rgb * vec3(0.30, 0.15, 0.12);
	vec3 hot = mix(vec3(0.85, 0.13, 0.02), vec3(1.0, 0.72, 0.22), smoothstep(0.35, 1.0, h)) * pulse;
	ALBEDO = to_light(mix(rock, hot, smoothstep(0.02, 0.45, h)));
}
