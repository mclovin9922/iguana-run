// Final lens: vignette, danger pulse and water on the glass.
shader_type canvas_item;
uniform float danger = 0.0;
uniform float under = 0.0;
uniform float fade = 0.0;
void fragment() {
	vec2 q = UV - 0.5; float r = dot(q, q);
	float v = smoothstep(0.12, 0.62, r);
	vec3 c = mix(vec3(0.03, 0.018, 0.01), vec3(0.0, 0.035, 0.04), under);
	c = mix(c, vec3(0.42, 0.015, 0.0), clamp(danger, 0.0, 1.0));
	COLOR = vec4(mix(c, vec3(0.0), fade), max(clamp(v * (0.62 + danger * 0.7), 0.0, 0.95), fade));
}
