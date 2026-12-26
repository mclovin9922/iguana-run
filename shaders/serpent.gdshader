// A long body bent along a spine: each instance reads its own row of points,
// so it can follow a path, rear up, lunge and wrap round things.
// INSTANCE_CUSTOM: x row, y thickness, z gape 0..1, w variation
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
uniform highp sampler2D spine : filter_nearest, repeat_disable;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float points = 32.0;
uniform float len = 4.0;
uniform float mid_y = 0.02;      // body axis height in the source mesh
uniform float jaw_z = -0.455;    // where the jaw hinges, 0 = none
uniform vec3 tint = vec3(1.0);
uniform vec3 tint_b = vec3(1.0);
uniform float contrast = 1.0;
uniform float rough = 0.4;
uniform float glow = 0.0;
uniform float racer = 0.0;       // 1: painted as a racer snake, striped, instead of using the texture
varying vec3 loc;                // along the body, and which way round it
varying float jaw;     // +1 upper, -1 lower; skin stretched between them reads as gullet
varying float mouth;
varying float deep;
varying float vary;
varying float under;
vec3 at(float s, int row) {
	float f = clamp(s, 0.0, 1.0) * (points - 1.0); int i = min(int(f), int(points) - 2); float t = f - float(i); int n = int(points) - 1;
	vec3 a = texelFetch(spine, ivec2(max(i - 1, 0), row), 0).xyz; vec3 b = texelFetch(spine, ivec2(i, row), 0).xyz;
	vec3 c = texelFetch(spine, ivec2(i + 1, row), 0).xyz; vec3 d = texelFetch(spine, ivec2(min(i + 2, n), row), 0).xyz;
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
void vertex() {
	int row = int(INSTANCE_CUSTOM.x + 0.5); float s = VERTEX.z + 0.5;
	vec3 p = at(s, row); vec3 q = at(s - 0.015, row) - at(s + 0.015, row);
	vec3 f = normalize(q + vec3(0.0, 0.0, -1e-5));
	vec3 r = cross(f, vec3(0.0, 1.0, 0.0)); r = length(r) < 0.05 ? vec3(1.0, 0.0, 0.0) : normalize(r); vec3 u = cross(r, f);
	loc = vec3(s, VERTEX.x, VERTEX.y - mid_y); vec2 c = vec2(VERTEX.x, VERTEX.y - mid_y); float back = 0.0; vec3 n = NORMAL;
	float g = INSTANCE_CUSTOM.z; mouth = 0.0; jaw = 1.0; deep = 0.0;
	if (jaw_z < 0.0 && VERTEX.z < jaw_z) {
		// Jaws swing open about the hinge; faces that turn inward show the gullet
		float k = jaw_z - VERTEX.z; float side = c.y > -0.001 ? 1.0 : -1.0; float a = g * (side > 0.0 ? 0.50 : 0.80) * smoothstep(0.0, 0.012, k);
		c.y += side * k * sin(a); back = k * (1.0 - cos(a)); mouth = g; jaw = side; deep = smoothstep(0.0, 0.02, k);
	}
	if (jaw_z < 0.0) c *= mix(0.25, 1.0, smoothstep(1.0, 0.90, s));   // no rattle: racers have whip tails
	c *= len * INSTANCE_CUSTOM.y;
	vec3 w = p + r * c.x + u * c.y - f * back * len;
	under = -n.y; vary = INSTANCE_CUSTOM.w;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(r * n.x + u * n.y - f * n.z, 0.0)).xyz);
}
void fragment() {
	vec3 a = pow(texture(albedo_tex, UV).rgb, vec3(contrast)) * mix(tint, tint_b, vary);
	float gloss = 0.0;
	if (racer > 0.5) {
		float an = abs(atan(loc.y, loc.z + 0.0004)); float row = an * 5.4; float al = loc.x * 150.0;
		vec2 g = vec2(al + 0.5 * step(1.0, mod(row, 2.0)), row); vec2 cell = fract(g) - 0.5; float edge = max(abs(cell.x) * 0.9 + abs(cell.y) * 0.55, abs(cell.y));
		float px = max(fwidth(row), fwidth(al)); float scale = mix(smoothstep(0.52, 0.30, edge), 0.75, clamp(px * 1.2, 0.0, 1.0));
		vec3 back = mix(vec3(0.085, 0.052, 0.030), vec3(0.17, 0.105, 0.055), vary); vec3 pale = vec3(0.66, 0.53, 0.22); vec3 belly = vec3(0.70, 0.62, 0.40);
		a = mix(back, back * 1.5, smoothstep(0.7, 1.5, an));
		a = mix(a, pale, smoothstep(0.16, 0.08, abs(an - 0.62)));                 // the stripe down each side
		a = mix(a, belly, smoothstep(1.55, 1.95, an)); a *= 0.45 + 0.65 * scale; gloss = scale * 0.12;
		float hd = 1.0 - smoothstep(0.028, 0.040, loc.x); a = mix(a, a * 0.9 + pale * 0.12, hd);
		float e = length(vec2((loc.x - 0.0235) * 1.0, (an - 1.12) * 0.0105)); a = mix(a, vec3(0.50, 0.33, 0.06), smoothstep(0.0040, 0.0034, e)); a = mix(a, vec3(0.004), smoothstep(0.0028, 0.0023, e)); gloss += 0.3 * smoothstep(0.0040, 0.0034, e);
	} else a = mix(a, a * 1.4 + 0.02, smoothstep(0.0, 0.8, under));
	float gap = 1.0 - abs(jaw);
	// Open jaws: drop the skin stretched across the gap and show the lining behind it
	if (mouth > 0.12 && gap > 0.10 && deep > 0.4) discard;
	if (!FRONT_FACING) a = mix(a, vec3(0.62, 0.20, 0.19), smoothstep(0.0, 0.2, mouth));
	ALBEDO = a; ROUGHNESS = rough - gloss; SPECULAR = 0.5; EMISSION = a * glow;
}
