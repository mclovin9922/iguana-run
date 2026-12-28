// Rain, small hail, blown sand and embers: streaks that fill a box round the camera and
// wrap round it, so a few hundred look like a skyful. Nothing is worked out on the CPU.
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform vec3 shift;                 // how far everything has moved so far
uniform vec3 way = vec3(0.0, -1.0, 0.0);
uniform vec3 box = vec3(22.0, 13.0, 22.0);
uniform vec2 size = vec2(0.012, 0.6);
uniform vec4 colour = vec4(1.0);
uniform float flutter = 0.0;
varying float a;
varying vec2 uv;
void vertex() {
	vec3 r = MODEL_MATRIX[3].xyz;                                   // its own place in the box, 0 to 1
	vec3 c = INV_VIEW_MATRIX[3].xyz - INV_VIEW_MATRIX[2].xyz * box.z * 0.34;
	vec3 p = fract(r + (shift * (0.8 + 0.4 * r.y) - c) / box) * box - box * 0.5;
	p += vec3(sin(shift.y * 1.9 + r.x * 40.0), sin(shift.x * 1.3 + r.z * 40.0) * 0.5, cos(shift.z * 1.7 + r.y * 40.0)) * flutter;
	vec3 v = (VIEW_MATRIX * vec4(c + p, 1.0)).xyz; vec3 w = (VIEW_MATRIX * vec4(way, 0.0)).xyz;
	vec3 s = normalize(cross(w, v) + vec3(0.0001));
	VERTEX = v + w * VERTEX.y * size.y * (0.6 + 0.8 * r.x) + s * VERTEX.x * size.x * (1.0 + 0.06 * -v.z);
	uv = UV * 2.0 - 1.0; vec3 e = abs(p) / (box * 0.5);
	a = smoothstep(1.0, 0.7, max(e.x, max(e.y, e.z))) * smoothstep(0.5, 1.6, -v.z);
}
void fragment() { ALBEDO = to_light(colour.rgb); ALPHA = colour.a * a * (1.0 - uv.x * uv.x) * smoothstep(1.0, 0.2, abs(uv.y)); }
