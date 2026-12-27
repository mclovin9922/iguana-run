// A long body bent along a spine: each instance reads its own row of points,
// so it can follow a path, rear up, lunge and wrap round things.
// INSTANCE_CUSTOM: x row, y thickness, z gape 0..1, w variation
shader_type spatial;
#include "res://shaders/gamma.gdshaderinc"
render_mode cull_disabled, skip_vertex_transform;
uniform highp sampler2D spine : filter_nearest, repeat_disable;
uniform sampler2D albedo_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float points = 32.0;
uniform float len = 4.0;
uniform float mid_y = 0.02;      // body axis height in the source mesh
uniform float jaw_z = -0.4545;    // where the jaw hinges, 0 = none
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
varying vec3 part;               // racer: r jaw side, g what it is (0 skin, .25 tooth, .5 gum, .75 throat, 1 tongue), b eye
varying vec3 vpos;
global uniform float sim_time;
vec3 at(float s, int row) {
	float f = clamp(s, 0.0, 1.0) * (points - 1.0); int i = min(int(f), int(points) - 2); float t = f - float(i); int n = int(points) - 1;
	vec3 a = texelFetch(spine, ivec2(max(i - 1, 0), row), 0).xyz; vec3 b = texelFetch(spine, ivec2(i, row), 0).xyz;
	vec3 c = texelFetch(spine, ivec2(i + 1, row), 0).xyz; vec3 d = texelFetch(spine, ivec2(min(i + 2, n), row), 0).xyz;
	return 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
}
void vertex() {
	int row = int(INSTANCE_CUSTOM.x + 0.5); float s = VERTEX.z + 0.5; part = racer > 0.5 ? COLOR.rgb : vec3(0.0); float vz = VERTEX.z; float g = INSTANCE_CUSTOM.z;
	if (racer > 0.5 && part.g > 0.9 && part.b < 0.5) { float out_ = max(smoothstep(0.55, 0.95, sin(sim_time * 5.0 + INSTANCE_CUSTOM.w * 40.0)), step(0.5, g) * 0.6); vz += 0.034 * (1.0 - out_); s = vz + 0.5; }
	vec3 p = at(s, row); vec3 q = at(s - 0.015, row) - at(s + 0.015, row);
	vec3 f = normalize(q + vec3(0.0, 0.0, -1e-5));
	vec3 r = cross(f, vec3(0.0, 1.0, 0.0)); r = length(r) < 0.05 ? vec3(1.0, 0.0, 0.0) : normalize(r); vec3 u = cross(r, f);
	loc = vec3(s, VERTEX.x, VERTEX.y - mid_y); vec2 c = vec2(VERTEX.x, VERTEX.y - mid_y); float back = 0.0; vec3 n = NORMAL;
	mouth = 0.0; jaw = 1.0; deep = 0.0;
	if (racer > 0.5) {
		float side = part.r > 0.75 ? 1.0 : part.r < 0.25 ? -1.0 : 0.0; float k = max(jaw_z - vz, 0.0); float a = g * (side > 0.0 ? 0.50 : 0.80);
		if (part.g > 0.2 && part.g < 0.3) c *= mix(0.6, 1.0, smoothstep(0.0, 0.3, g));     // teeth fold away in a shut mouth
		c.y += side * k * sin(a); back = k * (1.0 - cos(a)) * abs(side); mouth = g;
	} else if (jaw_z < 0.0 && VERTEX.z < jaw_z) {
		// Jaws swing open about the hinge; faces that turn inward show the gullet
		float k = jaw_z - VERTEX.z; float side = c.y > -0.001 ? 1.0 : -1.0; float a = g * (side > 0.0 ? 0.50 : 0.80) * smoothstep(0.0, 0.012, k);
		c.y += side * k * sin(a); back = k * (1.0 - cos(a)); mouth = g; jaw = side; deep = smoothstep(0.0, 0.02, k);
	}
	c *= len * INSTANCE_CUSTOM.y;
	vec3 w = p + r * c.x + u * c.y - f * back * len;
	under = -n.y; vary = INSTANCE_CUSTOM.w;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz; vpos = VERTEX;
	NORMAL = normalize((VIEW_MATRIX * vec4(r * n.x + u * n.y - f * n.z, 0.0)).xyz);
}
void fragment() {
	vec3 a = pow(texture(albedo_tex, UV).rgb, vec3(contrast)) * mix(tint, tint_b, vary);
	float gloss = 0.0;
	if (racer > 0.5) {
		float an = abs(atan(loc.y, loc.z + 0.0004)); float row = an * 5.4; float al = loc.x * 150.0;
		vec2 g = vec2(al + 0.5 * step(1.0, mod(row, 2.0)), row); vec2 cell = fract(g) - 0.5; float edge = max(abs(cell.x) * 0.9 + abs(cell.y) * 0.55, abs(cell.y));
		float px = max(fwidth(row), fwidth(al)); float scale = mix(smoothstep(0.52, 0.30, edge), 0.75, clamp(px * 1.2, 0.0, 1.0));
		vec3 back = mix(vec3(0.085, 0.052, 0.030), vec3(0.17, 0.105, 0.055), vary); vec3 pale = vec3(0.60, 0.50, 0.26); vec3 belly = vec3(0.70, 0.62, 0.40);
		a = mix(back, back * 1.5, smoothstep(0.7, 1.5, an));
		a = mix(a, pale, smoothstep(0.16, 0.08, abs(an - 0.62)));                 // the stripe down each side
		a = mix(a, belly, smoothstep(1.55, 1.95, an)); a *= 0.55 + 0.55 * scale; gloss = scale * 0.08;
		// Every scale catches the light on its own edge
		float near_ = 1.0 - clamp(px * 1.6, 0.0, 1.0);
		if (near_ > 0.0 && part.g < 0.1) {
			vec3 N = normalize(NORMAL); vec3 dx = dFdx(vpos); vec3 dy = dFdy(vpos); float hh = scale * 0.0011 * (1.0 - 0.7 * smoothstep(0.055, 0.035, loc.x)); vec3 r1 = cross(dy, N); vec3 r2 = cross(N, dx); float det = dot(dx, r1);
			NORMAL = normalize(abs(det) * N - sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2) * near_);
		}
		float hd = 1.0 - smoothstep(0.028, 0.040, loc.x); a = mix(a, a * 0.9 + pale * 0.12, hd);
		a = mix(a, belly * 1.05, smoothstep(1.35, 1.5, an) * hd);                   // pale lips
		if (part.b > 0.5) {                                                         // eye: round pupil, amber ring, dark rim
			float q = part.g; a = mix(vec3(0.003), vec3(0.46, 0.27, 0.05), smoothstep(0.26, 0.31, q)); a = mix(a, vec3(0.02, 0.014, 0.01), smoothstep(0.50, 0.60, q)); gloss = 0.34;
		} else if (part.g > 0.9) { a = vec3(0.035, 0.012, 0.016); gloss = 0.1; }
		else if (part.g > 0.7) a = vec3(0.10, 0.012, 0.014);
		else if (part.g > 0.4) { a = mix(vec3(0.62, 0.24, 0.23), vec3(0.40, 0.10, 0.11), smoothstep(0.012, 0.045, loc.x)); gloss = 0.22; }
		else if (part.g > 0.2) { a = vec3(0.80, 0.74, 0.60); gloss = 0.15; }
	} else a = mix(a, a * 1.4 + 0.02, smoothstep(0.0, 0.8, under));
	float gap = racer > 0.5 ? 0.0 : 1.0 - abs(jaw);
	// Open jaws: drop the skin stretched across the gap and show the lining behind it
	if (mouth > 0.12 && gap > 0.10 && deep > 0.4) discard;
	if (!FRONT_FACING && racer < 0.5) a = mix(a, vec3(0.62, 0.20, 0.19), smoothstep(0.0, 0.2, mouth));
	ALBEDO = to_light(a); ROUGHNESS = rough - gloss; SPECULAR = racer > 0.5 ? 0.3 : 0.5; EMISSION = to_light(a * glow);
}
