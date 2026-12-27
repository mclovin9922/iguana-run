// Shadows of everything that stands still, painted once by view/shade.gd: how
// dark, and how high up what casts it is. Needs sun_dir.
uniform sampler2D still : filter_linear, repeat_disable, hint_default_black;
uniform vec4 still_box = vec4(0.0, 0.0, 0.0, 0.0);      // x0, z0, 1 / width, 1 / depth
float still_shade(vec3 at, float clear) {
	if (still_box.z <= 0.0) return 0.0;
	vec2 q = (at.xz - sun_dir.xz / max(sun_dir.y, 0.2) * at.y - still_box.xy) * still_box.zw; float o = 0.0;
	for (int i = 0; i < 4; i++) { vec3 s = texture(still, q + (vec2(float(i & 1), float(i >> 1)) - 0.5) * 0.0016).rgb; o += s.r * smoothstep(0.0, 0.3, s.g * 24.0 - at.y - clear); }
	return o * 0.25;
}
