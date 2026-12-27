// Stateless particles: each instance carries its own birth, velocity and kind.
// Basis columns: [velocity][gravity,size,grow][colour]; INSTANCE_CUSTOM: birth, life, sprite, spin
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
global uniform float sim_time;
uniform sampler2D atlas : filter_linear_mipmap, repeat_disable;
varying vec4 col;
varying vec2 uv;
varying vec3 lit;        // sun direction on the sprite, and how far through its life
global uniform vec3 sun_dir;
void vertex() {
	float age = sim_time - INSTANCE_CUSTOM.x; float u = age / max(INSTANCE_CUSTOM.y, 0.001);
	vec3 vel = MODEL_MATRIX[0].xyz; vec3 g = MODEL_MATRIX[1].xyz;
	col = vec4(MODEL_MATRIX[2].xyz, 1.0);
	float drag = (1.0 - exp(-age * 2.2)) / 2.2;
	vec3 c = MODEL_MATRIX[3].xyz + vel * drag - vec3(0.0, g.x * 0.5 * age * age, 0.0);
	float sz = g.y * (1.0 + g.z * u);
	if (u < 0.0 || u > 1.0) sz = 0.0;
	float r = INSTANCE_CUSTOM.w * (0.6 + u); float cs = cos(r); float sn = sin(r);
	vec2 q = mat2(vec2(cs, sn), vec2(-sn, cs)) * VERTEX.xy;
	VERTEX = (VIEW_MATRIX * vec4(c, 1.0)).xyz + vec3(q * sz, 0.0);
	vec2 sl = (VIEW_MATRIX * vec4(sun_dir, 0.0)).xy; lit = vec3(vec2(dot(sl, vec2(cs, sn)), dot(sl, vec2(-sn, cs))), clamp(u, 0.0, 1.0));
	uv = vec2((UV.x + INSTANCE_CUSTOM.z) * 0.25, UV.y);
	// Anything living past 2.5 s is drifting haze: nearly clear, slow to appear
	float haze = step(2.5, INSTANCE_CUSTOM.y);
	col.a = mix(smoothstep(0.0, 0.08, u) * (1.0 - u), sin(clamp(u, 0.0, 1.0) * 3.14159) * 0.16, haze) * smoothstep(0.35, 1.1, -VERTEX.z);
	float deep = smoothstep(-0.2, -1.0, c.y) * step(c.z, -340.0) * step(-545.0, c.z); col.a *= 1.0 - 0.72 * deep; col.rgb = mix(col.rgb, col.rgb * vec3(0.45, 0.95, 0.90), deep);
}
void fragment() {
	float a = texture(atlas, uv).a; vec3 c = col.rgb;
	if (uv.x < 0.25) {      // smoke and dust: lit like a ball from the sun's side, breaking up as it ages
		vec2 q = vec2(uv.x * 8.0 - 1.0, 1.0 - uv.y * 2.0); float lump = texture(atlas, vec2(fract(uv.x * 11.0) * 0.23 + 0.01, fract(uv.y * 2.7 + 0.3))).a;
		c *= 0.80 + 0.42 * dot(q, lit.xy) + 0.30 * (lump - 0.4); a = smoothstep(lit.z * 0.55, lit.z * 0.55 + 0.55, a * (0.75 + 0.5 * lump));
	}
	ALBEDO = to_light(c); ALPHA = a * col.a * 0.8;
}
