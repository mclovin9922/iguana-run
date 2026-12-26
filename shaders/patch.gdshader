// Fine, lumpy ground that follows the camera so sand has real relief at eye level.
shader_type spatial;
#include "res://shaders/ground.gdshaderinc"
uniform highp sampler2D heights : filter_nearest, repeat_disable;
uniform vec4 grid; // x0, p0, cell, half size
uniform highp sampler2D relief : filter_nearest, repeat_enable;   // see relief.gd
uniform int holes = 0;
uniform vec4 hole[10];
float base(vec2 xz) {
	vec2 g = (vec2(xz.x, -xz.y) - grid.xy) / grid.z;
	ivec2 i = ivec2(floor(g)); vec2 f = fract(g);
	return mix(mix(texelFetch(heights, i, 0).r, texelFetch(heights, i + ivec2(1, 0), 0).r, f.x),
		mix(texelFetch(heights, i + ivec2(0, 1), 0).r, texelFetch(heights, i + ivec2(1, 1), 0).r, f.x), f.y);
}
float lump(vec2 q, float edge) {
	ivec2 i = ivec2(floor(q / 0.1 + 0.5)); i = ((i % 200) + 200) % 200;
	float a = texelFetch(relief, i, 0).r;
	for (int k = 0; k < holes; k++) {
		float d = distance(q, hole[k].xy) / hole[k].z;
		if (d < 2.0) a += hole[k].w * (0.38 * exp(-(d - 1.05) * (d - 1.05) * 14.0) - max(0.0, 1.0 - d * d));
	}
	return a * edge - (1.0 - edge) * 0.10;
}
varying float pit;
void vertex() {
	vec2 q = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	vec2 l = abs(VERTEX.xz) / grid.w;
	float edge = 1.0 - smoothstep(0.72, 0.98, max(l.x, l.y));
	float e = 0.1;
	float h = base(q) + lump(q, edge);
	float hx = base(q + vec2(e, 0)) + lump(q + vec2(e, 0), edge);
	float hz = base(q + vec2(0, e)) + lump(q + vec2(0, e), edge);
	wn = normalize(vec3(h - hx, e, h - hz));
	VERTEX.y = h; NORMAL = wn; pit = 0.0;
	for (int k = 0; k < holes; k++) pit = max(pit, 1.0 - smoothstep(0.5, 1.9, distance(q, hole[k].xy) / hole[k].z));
	wp = vec3(q.x, h, q.y);
}
void fragment() {
	vec3 a; vec3 n; vec3 e; float r; float s;
	ground(a, r, n, e, s, VIEW_MATRIX);
	a *= 1.0 - 0.62 * pit;   // scorched
	ALBEDO = a; ROUGHNESS = r; NORMAL = n; EMISSION = e; SPECULAR = s;
}
