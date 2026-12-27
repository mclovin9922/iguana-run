// A round eye, murky at the rim.
shader_type canvas_item;
uniform float open = 1.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0; q.y /= max(open, 0.02); float r = length(q);
	vec2 u = UV + (UV - 0.5) * -0.16 * dot(q, q) ;
	vec3 c = texture(TEXTURE, clamp(u, 0.0, 1.0)).rgb; float g = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(g) * vec3(0.55, 0.95, 0.90), 0.55) * (1.6 - 0.95 * r * r);
	c = mix(c, vec3(0.01, 0.03, 0.03), smoothstep(0.90, 0.96, r));
	COLOR = vec4(c, 1.0 - smoothstep(0.985, 1.0, r));
}
