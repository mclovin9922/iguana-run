shader_type spatial;
#include "res://shaders/ground.gdshaderinc"
void vertex() { wp = VERTEX; wn = NORMAL; }
void fragment() {
	vec3 a; vec3 n; vec3 e; float r; float s;
	ground(a, r, n, e, s, VIEW_MATRIX);
	ALBEDO = a; ROUGHNESS = r; NORMAL = n; EMISSION = e; SPECULAR = s;
}
