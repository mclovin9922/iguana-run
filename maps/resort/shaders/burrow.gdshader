// The inside of a burrow: dug sand, lit by what falls in through the hole and a
// little that follows whoever is looking.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/gamma.gdshaderinc"
uniform sampler2D sand : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float day = 1.0;          // how bright it is outside
uniform float mine = 0.0;         // 1 for the one the camera is in
varying vec3 wp; varying vec3 wn;
void vertex() { wp = VERTEX; wn = NORMAL; }
void fragment() {
	vec3 b = pow(abs(wn), vec3(4.0)); b /= b.x + b.y + b.z; vec3 q = wp * 0.55;
	vec3 a = texture(sand, q.zy).rgb * b.x + texture(sand, q.xz).rgb * b.y + texture(sand, q.xy).rgb * b.z;
	vec3 m = (texture(sand_n, q.zy).xyz * b.x + texture(sand_n, q.xz).xyz * b.y + texture(sand_n, q.xy).xyz * b.z) * 2.0 - 1.0;
	vec3 n = normalize(wn + vec3(m.x, m.y * 0.5, m.y) * 0.75); vec3 eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - wp; float d = length(eye);
	float near = mine * (0.25 + 0.75 * abs(dot(n, eye / max(d, 0.01)))) * 0.95 / (0.60 + d * d * 0.16);
	vec3 light = vec3(1.62, 1.50, 1.30) * day * COLOR.r * (0.72 + 0.28 * n.y) + vec3(1.0, 0.80, 0.58) * near * COLOR.g + vec3(0.13, 0.10, 0.075);
	a *= mix(vec3(1.0), vec3(0.80, 0.72, 0.62), 1.0 - COLOR.r);      // damp, further in
	ALBEDO = to_light(a * light);
}
