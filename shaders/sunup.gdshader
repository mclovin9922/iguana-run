// The sun coming up behind a graveyard: a disc, and the glow round it that comes first.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float k = 0.0;      // how far through the night it is
uniform float high = 0.0;   // where the disc has got to, in this picture
void fragment() {
	vec2 q = vec2((UV.x - 0.5) * 3.0, 0.5 - UV.y); float d = length(q - vec2(0.0, high));
	float glow = exp(-length(q * vec2(0.8, 2.4) - vec2(0.0, high * 1.2)) * 2.6); float disc = smoothstep(0.062, 0.055, d);
	vec3 c = mix(vec3(0.75, 0.22, 0.20), vec3(1.0, 0.66, 0.30), k) * glow * k * 1.5 + vec3(1.0, 0.82, 0.52) * (disc * 1.6 + 0.5 * exp(-d * 9.0)) * smoothstep(0.55, 0.9, k);
	float e = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x) * smoothstep(0.0, 0.25, UV.y); ALBEDO = to_light(c * e); ALPHA = 1.0;
}
