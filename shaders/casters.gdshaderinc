// Soft shadows of whatever moves, worked out rather than drawn. Needs sun_dir.
uniform int casters = 0;
uniform vec4 caster[24];   // x, z, heading, size (negative: a round blob)
float cast_shade(float sh, vec2 at) {
	vec2 dn = -normalize(sun_dir.xz);
	for (int i = 0; i < casters; i++) {
		float z = caster[i].w; vec2 q = at - caster[i].xy; float qq = dot(q, q); if (qq > z * z * 4.0 + 0.3) continue;
		if (z < 0.0) { q = (q - dn * 0.12) / -z; sh = max(sh, smoothstep(1.0, 0.35, dot(q, q))); continue; }
		vec2 fw = -vec2(sin(caster[i].z), cos(caster[i].z)); vec2 rt = vec2(-fw.y, fw.x);
		vec2 c1 = (q - dn * 0.20 * z - fw * 0.10 * z) ; vec2 e = vec2(dot(c1, fw) / (0.62 * z), dot(c1, rt) / (0.18 * z));          // trunk and head
		vec2 c2 = (q - dn * 0.10 * z + fw * 0.80 * z); vec2 t = vec2(dot(c2, fw) / (0.50 * z), dot(c2, rt) / (0.08 * z));          // tail
		vec2 c3 = q - dn * 0.06 * z; vec2 k = vec2(dot(c3, fw) / (0.42 * z), dot(c3, rt) / (0.40 * z));                             // contact, under the legs
		sh = max(sh, max(max(smoothstep(1.0, 0.55, dot(e, e)), smoothstep(1.0, 0.4, dot(t, t)) * 0.8), smoothstep(1.0, 0.0, dot(k, k)) * 0.8));
	}
	return sh;
}
