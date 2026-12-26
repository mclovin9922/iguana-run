// Fine, lumpy ground that follows the camera so sand has real relief at eye level.
shader_type spatial;
#include "res://shaders/ground.gdshaderinc"
uniform highp sampler2D heights : filter_nearest, repeat_disable;
uniform vec4 grid; // x0, p0, cell, half size
float hsh(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hsh(i), hsh(i + vec2(1, 0)), f.x), mix(hsh(i + vec2(0, 1)), hsh(i + vec2(1, 1)), f.x), f.y);
}
float base(vec2 xz) {
	vec2 g = (vec2(xz.x, -xz.y) - grid.xy) / grid.z;
	ivec2 i = ivec2(floor(g)); vec2 f = fract(g);
	return mix(mix(texelFetch(heights, i, 0).r, texelFetch(heights, i + ivec2(1, 0), 0).r, f.x),
		mix(texelFetch(heights, i + ivec2(0, 1), 0).r, texelFetch(heights, i + ivec2(1, 1), 0).r, f.x), f.y);
}
float lump(vec2 q, float edge) {
	float a = vn(q * 1.3) * 0.12 + vn(q * 3.1 + 7.0) * 0.075 + vn(q * 7.3) * 0.04;
	return (a - 0.085) * edge - (1.0 - edge) * 0.10;
}
void vertex() {
	vec2 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec2 l = abs(VERTEX.xz) / grid.w;
	float edge = 1.0 - smoothstep(0.72, 0.98, max(l.x, l.y));
	float e = 0.1;
	float h = base(q) + lump(q, edge);
	float hx = base(q + vec2(e, 0)) + lump(q + vec2(e, 0), edge);
	float hz = base(q + vec2(0, e)) + lump(q + vec2(0, e), edge);
	wn = normalize(vec3(h - hx, e, h - hz));
	VERTEX.y = h; NORMAL = wn;
	wp = vec3(q.x, h, q.y);
}
void fragment() {
	vec3 a; vec3 n; vec3 e; float r; float s;
	ground(a, r, n, e, s, VIEW_MATRIX);
	ALBEDO = a; ROUGHNESS = r; NORMAL = n; EMISSION = e; SPECULAR = s;
}
