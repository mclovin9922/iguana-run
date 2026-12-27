shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
#include "res://shaders/ground.gdshaderinc"
uniform vec3 cut;   // the detailed patch stands in for this mesh here
void vertex() {
	wp = VERTEX; wn = NORMAL;
	vec2 l = abs(VERTEX.xz - cut.xy) / max(cut.z, 0.1); VERTEX.y -= 0.9 * (1.0 - smoothstep(0.52, 0.70, max(l.x, l.y))) * step(0.1, cut.z);
}
void fragment() {
	vec3 a; vec3 n; vec3 e; float r; float s;
	ground(a, r, n, e, s, VIEW_MATRIX);
	ALBEDO = to_light(a); ROUGHNESS = r; NORMAL = n; EMISSION = to_light(e); SPECULAR = s;
}
