// Draws a baked, animated animal per MultiMesh instance.
// INSTANCE_CUSTOM: x frame, y body-wave size, z body-wave phase, w lift(int/10) + variation(fract)
shader_type spatial;
render_mode cull_disabled;
uniform highp sampler2D vat_pos : filter_nearest, repeat_disable;
uniform highp sampler2D vat_nrm : filter_nearest, repeat_disable;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int rows = 1;
uniform float wave_k = 7.0;
uniform float wave_vertical = 0.0;
uniform float wave_head = 0.0;
uniform vec3 tint = vec3(1.0);
uniform vec3 tint_b = vec3(1.0);
uniform float desat = 0.0;
uniform float contrast = 1.0;
uniform float rough = 0.6;
uniform float bump = 1.0;
uniform float glow = 0.0;
uniform float belly = 0.0;
varying float vary;
varying float eye;
varying float obj_y;
varying vec3 vpos;
void vertex() {
	int f = int(INSTANCE_CUSTOM.x); float k = fract(INSTANCE_CUSTOM.x);
	ivec2 b = ivec2(int(UV2.x + 0.5), int(UV2.y + 0.5));
	ivec2 i0 = b + ivec2(0, f * rows); ivec2 i1 = b + ivec2(0, (f + 1) * rows);
	vec3 v = mix(texelFetch(vat_pos, i0, 0).xyz, texelFetch(vat_pos, i1, 0).xyz, k);
	vec3 n = mix(texelFetch(vat_nrm, i0, 0).xyz, texelFetch(vat_nrm, i1, 0).xyz, k) * 2.0 - 1.0;
	float s = mix(smoothstep(-0.45, 0.5, v.z), 1.0, wave_head);
	float w = INSTANCE_CUSTOM.y * s * sin(v.z * wave_k - INSTANCE_CUSTOM.z);
	float dw = INSTANCE_CUSTOM.y * s * wave_k * cos(v.z * wave_k - INSTANCE_CUSTOM.z);
	if (wave_vertical > 0.5) { v.y += w; n.z -= dw * n.y; } else { v.x += w; n.z -= dw * n.x; }
	float lift = floor(INSTANCE_CUSTOM.w) * 0.1; vary = fract(INSTANCE_CUSTOM.w);
	float front = clamp((-0.12 - v.z) / 0.38, 0.0, 1.0);
	v.y += lift * front * front * 0.35;
	eye = COLOR.r; obj_y = n.y;
	VERTEX = v; NORMAL = normalize(n);
	vpos = (MODELVIEW_MATRIX * vec4(v, 1.0)).xyz;
}
void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	float l = dot(a, vec3(0.3, 0.59, 0.11));
	a = mix(a, vec3(l), desat);
	a = pow(a, vec3(contrast)) * mix(tint, tint_b, vary);
	a = mix(a, a * 1.6 + 0.02, belly * smoothstep(0.0, -0.7, obj_y));
	// Cotangent frame, so no baked tangents are needed
	vec3 N = normalize(NORMAL);
	vec3 dp1 = dFdx(vpos); vec3 dp2 = dFdy(vpos); vec2 du1 = dFdx(UV); vec2 du2 = dFdy(UV);
	vec3 p2 = cross(dp2, N); vec3 p1 = cross(N, dp1);
	vec3 T = p2 * du1.x + p1 * du2.x; vec3 B = p2 * du1.y + p1 * du2.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
	vec3 m = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	N = normalize(N + (T * m.x - B * m.y) * inv * bump);
	NORMAL = mix(N, normalize(NORMAL), eye);
	ALBEDO = mix(a, vec3(0.01), eye);
	ROUGHNESS = mix(rough, 0.05, eye);
	SPECULAR = 0.45;
	EMISSION = a * glow;
}
