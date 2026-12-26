// A footmark pressed into sand: dark hollow, lit far edge.
shader_type spatial;
render_mode depth_draw_never, shadows_disabled, blend_mix;
void fragment() {
	vec2 q = UV * 2.0 - 1.0; float r = length(q); float lip = smoothstep(0.12, 0.0, abs(r - 0.72)) * step(q.y, 0.2);
	ALBEDO = mix(vec3(0.055, 0.045, 0.035), vec3(0.60, 0.50, 0.40), lip); ROUGHNESS = 1.0;
	ALPHA = max(smoothstep(0.75, 0.25, r), lip * 0.45) * COLOR.a;
}
