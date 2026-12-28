uniform vec3 cut;   // the detailed patch stands in for this mesh here
void vertex() {
	wp = VERTEX; wn = NORMAL;
	vec2 l = abs(VERTEX.xz - cut.xy) / max(cut.z, 0.1); VERTEX.y -= 0.9 * (1.0 - smoothstep(0.52, 0.70, max(l.x, l.y))) * step(0.1, cut.z);
}
void fragment() {
#ifdef PITS
	if (pitted(wp.xz)) discard;
#endif
	vec3 a; vec3 n; vec3 e; float r; float s;
	ground(a, r, n, e, s, VIEW_MATRIX);
	a *= 1.0 - 0.38 * rained; r = mix(r, min(r, 0.42), rained);
	ALBEDO = to_light(a); ROUGHNESS = r; NORMAL = n; EMISSION = to_light(e); SPECULAR = s;
}
