// The close-up ground, whatever it is made of. Include a map's ground() first.
uniform highp sampler2D heights : filter_nearest, repeat_disable;
uniform vec4 grid; // x0, p0, cell, half size
uniform highp sampler2D relief : filter_nearest, repeat_enable;   // see relief.gd
uniform int holes = 0;
uniform vec4 hole[10];
uniform sampler2D tracks : filter_linear, repeat_enable;          // see tracks.gd
uniform vec3 track_box = vec3(1e6, 0.0, 0.0);                      // middle, on
float worn(vec2 q) {
	vec2 l = abs(q - track_box.xy); float e = 1.0 - smoothstep(8.6, 9.8, max(l.x, l.y));
	return e > 0.0 ? (texture(tracks, fract(q / 20.48)).r - 0.5) * 0.20 * e : 0.0;
}
float worn_v(vec2 q) {
	vec2 l = abs(q - track_box.xy); if (track_box.z < 0.5 || max(l.x, l.y) > 9.8) return 0.0;
	return (worn(q + vec2(0.035, 0.035)) + worn(q + vec2(-0.035, 0.035)) + worn(q + vec2(0.035, -0.035)) + worn(q + vec2(-0.035, -0.035))) * 0.25;
}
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
	return a * edge * lump_share(q) - (1.0 - edge) * 0.10;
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
	VERTEX.y = h + worn_v(q); NORMAL = wn; pit = 0.0;
	for (int k = 0; k < holes; k++) pit = max(pit, 1.0 - smoothstep(0.5, 1.9, distance(q, hole[k].xy) / hole[k].z));
	wp = vec3(q.x, h, q.y);
}
void fragment() {
#ifdef PITS
	if (pitted(wp.xz)) discard;
#endif
	vec3 a; vec3 n; vec3 e; float r; float s;
	ground(a, r, n, e, s, VIEW_MATRIX);
	vec2 tl = abs(wp.xz - track_box.xy);
	if (track_box.z > 0.5 && max(tl.x, tl.y) < 9.8) {
		// Step along the line of sight so a print looks as deep as it is
		vec3 vd = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz; vec2 q = wp.xz; vec2 sl = vd.xz / max(vd.y, 0.25);
		float h = worn(q); q = wp.xz + sl * h * 0.7; h = worn(q); q = wp.xz + sl * h * 0.7; h = worn(q);
		float hx = worn(q + vec2(0.022, 0.0)) - worn(q - vec2(0.022, 0.0)); float hz = worn(q + vec2(0.0, 0.022)) - worn(q - vec2(0.0, 0.022));
		n = normalize(n + (VIEW_MATRIX * vec4(-hx / 0.044 * 2.2, 0.0, -hz / 0.044 * 2.2, 0.0)).xyz);
		float under = smoothstep(0.002, 0.032, -h); a *= mix(vec3(1.0), vec3(0.42, 0.40, 0.385), under); a *= 1.0 + 0.16 * smoothstep(0.002, 0.012, h);   // damper and darker below the crust
	}
	a *= 1.0 - 0.62 * pit;   // scorched
	a *= 1.0 - 0.38 * rained; r = mix(r, min(r, 0.42), rained);
	ALBEDO = to_light(a); ROUGHNESS = r; NORMAL = n; EMISSION = to_light(e); SPECULAR = s;
}
