// Draws a baked, animated animal per MultiMesh instance.
#include "res://shaders/gamma.gdshaderinc"
// INSTANCE_CUSTOM: x frame, y body-wave size, z body-wave phase, w team colours, from 1 (int) + variation(fract)
uniform highp sampler2D vat_pos : filter_nearest, repeat_disable;
uniform highp sampler2D vat_nrm : filter_nearest, repeat_disable;
uniform sampler2D albedo_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cavity_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D scale_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sculpt = 0.0;     // 1 when the species has cavity and scale maps
uniform float scale_n = 10.0;
uniform float near_fade = 0.0;  // metres: big animals dissolve rather than fill the lens
uniform float grips = 0.0;      // 1: can be held, see grip.gdshaderinc
uniform int rows = 1;
uniform float still = 0.0;      // 1: a rigid scan, drawn from its own vertices, no baked animation
uniform float nfix = 0.0;       // 1: hero vertices carry their own normal, relative to the light mesh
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
uniform vec3 edge_lit = vec3(0.0);   // firelight from all round: catches the outline
global uniform float sense;      // looked at by a snake: scorch_ is then how plainly this one shows
uniform float belly = 0.0;
global uniform float sim_time;
global uniform float gore;       // 0 low, 1 full
varying float along_;            // rest position down the body
varying float lost;              // 1 no tail, 2 nothing but a tail
varying float touch;            // how hard something is pressing here
varying float wound;
#include "res://shaders/grip.gdshaderinc"
varying float vary;
varying flat float side_;       // which team, 0 for none
varying float up_;
const vec3 TEAM[8] = { vec3(0.95, 0.10, 0.07), vec3(0.06, 0.34, 1.0), vec3(1.0, 0.72, 0.03), vec3(0.10, 0.75, 0.16), vec3(0.62, 0.14, 0.95), vec3(1.0, 0.36, 0.02), vec3(0.04, 0.80, 0.85), vec3(1.0, 0.36, 0.66) };
varying float eye;
varying float obj_y;
varying vec3 vpos;
varying float horn;             // 0 skin, up to 1 at the tip of a spine
varying float scorch_;          // 0 to 1, baked by the throne
#ifdef CREST
varying vec2 face_;             // across a spine's face, and up it
varying float lit_;
#endif
void fetch(float id, int f, out vec3 p, out vec3 q) {
	int k = int(id + 0.5); ivec2 b = ivec2(k % 2048, k / 2048 + f * rows);
	p = texelFetch(vat_pos, b, 0).xyz; q = texelFetch(vat_nrm, b, 0).xyz;
}
void vertex() {
	int f = int(INSTANCE_CUSTOM.x); float k = fract(INSTANCE_CUSTOM.x);
	horn = 0.0;
#ifdef HERO
	vec3 v = vec3(0.0); vec3 n = vec3(0.0);
	if (still > 0.5) { v = VERTEX; n = NORMAL; } else {
	// A point on the light mesh plus a push along its normal
	vec3 bw = vec3(CUSTOM1.xy, 1.0 - CUSTOM1.x - CUSTOM1.y); vec3 bn = nfix > 0.5 ? clamp(bw, 0.0, 1.0) : bw; vec3 c0 = vec3(0.0); vec3 c1 = vec3(0.0);
	for (int c = 0; c < 3; c++) {
		vec3 p0; vec3 q0; vec3 p1; vec3 q1; fetch(CUSTOM0[c], f, p0, q0); fetch(CUSTOM0[c], f + 1, p1, q1);
		v += bw[c] * mix(p0, p1, k); n += bn[c] * (mix(q0, q1, k) * 2.0 - 1.0);
		if (c == 0) c0 = mix(p0, p1, k); else if (c == 1) c1 = mix(p0, p1, k);
	}
	n = normalize(n); v += n * CUSTOM0.w;
#ifdef CREST
	// w: how many groups are lit, and how big to draw them from here
	float many = floor(INSTANCE_CUSTOM.w); float far_ = 1.0 + fract(INSTANCE_CUSTOM.w) * 5.0; lit_ = step(UV2.y + 0.5, many); face_ = vec2(CUSTOM1.z, UV2.x);
	float flick = 1.0 + 0.10 * lit_ * sin(sim_time * 9.0 + UV2.y * 1.7); float tall = mix(0.017, 0.105 * flick, lit_) * mix(1.0, far_, lit_); float fat = mix(0.55, 1.15, lit_) * mix(1.0, min(far_, 1.7), lit_);
	v += normalize(n * 0.18 + vec3(0.0, 1.0, 0.0)) * (UV2.x * tall - 0.006) + vec3(UV.y * 0.0125, 0.0, UV.x * 0.0125 + UV2.x * 0.018) * fat;
#endif
	if (nfix > 0.5) {
		vec3 t1 = c1 - c0; t1 = normalize(t1 - n * dot(t1, n) + vec3(1e-6)); vec3 t2 = cross(n, t1);
		n = normalize(n + (t1 * CUSTOM1.z + t2 * CUSTOM1.w / 0.49) * 1.5);
	} else if (CUSTOM1.w > 0.5) { horn = clamp(CUSTOM1.w - 1.0, 0.001, 1.0); n = normalize(n * 0.35 + vec3(CUSTOM1.z, 0.0, 0.0)); }
	}
#else
	vec3 v = VERTEX; vec3 n = NORMAL;
	if (still < 0.5) {
	ivec2 b = ivec2(int(UV2.x + 0.5), int(UV2.y + 0.5));
	ivec2 i0 = b + ivec2(0, f * rows); ivec2 i1 = b + ivec2(0, (f + 1) * rows);
	v = mix(texelFetch(vat_pos, i0, 0).xyz, texelFetch(vat_pos, i1, 0).xyz, k);
	n = mix(texelFetch(vat_nrm, i0, 0).xyz, texelFetch(vat_nrm, i1, 0).xyz, k) * 2.0 - 1.0;
	}
#endif
	if (INSTANCE_CUSTOM.y < -0.5) {    // limp: folded at the hips by angles from Phys
		float ea = -INSTANCE_CUSTOM.y - 1.0; float eb = INSTANCE_CUSTOM.z - 1.0; float j = v.z - 0.0;
		vec2 qa = (vec2(mod(ea + 0.5, 32.0), (ea + 0.5) / 32.0) - 0.5); qa.x = floor(qa.x + 0.5); qa.y = floor(qa.y + 0.5);
		vec2 qb = (vec2(mod(eb + 0.5, 32.0), (eb + 0.5) / 32.0) - 0.5); qb.x = floor(qb.x + 0.5); qb.y = floor(qb.y + 0.5);
		vec2 an = mix((qa - 15.5) / 15.5 * 1.6, (qb - 15.5) / 15.5 * 1.6, smoothstep(-0.10, 0.10, j));
		vec3 fw = normalize(vec3(sin(an.y), sin(an.x), -sqrt(max(0.05, 1.0 - sin(an.y) * sin(an.y) - sin(an.x) * sin(an.x)))));
		vec3 rt = normalize(cross(fw, vec3(0.0, 1.0, 0.0))); vec3 uu = cross(rt, fw); float mid = 0.085;
		v = rt * v.x + uu * (v.y - mid) - fw * j + vec3(0.0, mid, 0.0); n = rt * n.x + uu * n.y - fw * n.z;
	}
	float s = mix(smoothstep(-0.45, 0.5, v.z), 1.0, wave_head) * step(-0.5, INSTANCE_CUSTOM.y);
	float w = INSTANCE_CUSTOM.y * s * sin(v.z * wave_k - INSTANCE_CUSTOM.z);
	float dw = INSTANCE_CUSTOM.y * s * wave_k * cos(v.z * wave_k - INSTANCE_CUSTOM.z);
	if (wave_vertical > 0.5) { v.y += w; n.z -= dw * n.y; } else { v.x += w; n.z -= dw * n.x; }
	side_ = grips > 0.5 ? mod(floor(INSTANCE_CUSTOM.w), 16.0) : 0.0; scorch_ = grips > 0.5 ? floor(INSTANCE_CUSTOM.w / 16.0) / 7.0 : 0.0; vary = fract(INSTANCE_CUSTOM.w); up_ = v.y;
	touch = 0.0; wound = 0.0; along_ = v.z; lost = 0.0; float hold_ = COLOR.a;
	if (grips > 0.5 && hold_ > 7.5) {      // injuries ride on top of the grip number, eight at a time
		float fl = floor(hold_ / 8.0 + 0.001); hold_ -= fl * 8.0;
		if (fl > 7.5) lost = 2.0; else {
			lost = mod(fl, 2.0); float leg = floor(fl * 0.5 + 0.01);
			if (leg > 0.5) {           // broken: hangs folded, and trails
				float sd = leg < 1.5 ? -1.0 : 1.0; float m = smoothstep(0.045, 0.095, v.x * sd) * smoothstep(-0.235, -0.175, v.z) * (1.0 - smoothstep(0.12, 0.16, v.z));
				v.y = mix(v.y, 0.052 + (v.y - 0.052) * 0.35, m); v.z += 0.055 * m; v.x -= sd * 0.030 * m;
			}
		}
	}
	if (grips > 0.5 && hold_ > 1.5) {
		float kind = hold_ < 3.5 ? 2.0 : hold_ < 5.5 ? 4.0 : 6.0; float amt = clamp(hold_ - kind, 0.0, 1.0); float pulse = pow(0.5 + 0.5 * sin(sim_time * 4.2), 2.0);
		vec2 c = vec2(v.x, v.y - grip_axis(v.z)); float r = length(c); float ph = atan(c.x, c.y);
		float in_ = (1.0 - smoothstep(0.072, 0.088, r)) * smoothstep(0.002, 0.008, r) * smoothstep(0.03, 0.0, v.z);
		if (in_ > 0.0) {
			float t0; float t1; float d0 = flesh(v.z, ph, r, kind, amt, pulse, t0); vec2 ra = c / r; vec2 ta = vec2(ra.y, -ra.x);
			float dz = (flesh(v.z + 0.003, ph, r, kind, amt, pulse, t1) - d0) / 0.003; float dp = (flesh(v.z, ph + 0.05, r, kind, amt, pulse, t1) - d0) / (0.05 * r);
			d0 *= in_; v.xy += ra * d0; touch = t0 * in_;
			n = normalize(n - in_ * (vec3(0.0, 0.0, dz) + vec3(ta * dp, 0.0)));
			if (kind < 3.0) { float zz = min(abs(v.z + 0.205), abs(v.z + 0.110)) - 0.036; float w = (abs(ph) - 2.08) * 0.040; wound = exp(-(zz * zz + w * w) / 0.00009) * amt; }
		}
	}
	eye = COLOR.r; obj_y = n.y;
	VERTEX = v; NORMAL = normalize(n);
	vpos = (MODELVIEW_MATRIX * vec4(v, 1.0)).xyz;
}
void fragment() {
#ifdef CREST
	float edge = 1.0 - abs(face_.x); float w = fwidth(face_.x); float from_ = 0.18 * (1.0 - smoothstep(0.25, 0.9, w)); float rim_ = smoothstep(from_, from_ + clamp(w, 0.05, 0.22), edge * (1.0 - face_.y * 0.45) + 0.12 * smoothstep(0.4, 1.0, w));
	vec3 fire = mix(vec3(1.0, 0.34, 0.03), vec3(1.0, 0.86, 0.36), smoothstep(0.25, 0.95, edge * (1.0 - face_.y * 0.55)));
	ALBEDO = to_light(mix(vec3(0.15, 0.125, 0.11) * (0.5 + 0.7 * edge), mix(vec3(0.03, 0.008, 0.006), fire, rim_), lit_));
#else
	if (lost > 0.5) { float edge = 0.165 + 0.006 * sin(vpos.x * 90.0) ; if (lost < 1.5 ? along_ > edge : along_ < edge) discard; }
	vec3 a = texture(albedo_tex, UV).rgb;
	float l = dot(a, vec3(0.3, 0.59, 0.11));
	a = mix(a, vec3(l), desat);
	a = pow(a, vec3(contrast)) * mix(tint, tint_b, vary);
	a = mix(a, a * 1.6 + 0.02, belly * smoothstep(0.0, -0.7, FRONT_FACING ? obj_y : -obj_y));
	if (near_fade > 0.0 && length(vpos) < near_fade * (0.55 + 0.45 * fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))))) discard;
	// Cotangent frame, so no baked tangents are needed
	vec3 N = normalize(NORMAL);
	vec3 dp1 = dFdx(vpos); vec3 dp2 = dFdy(vpos); vec2 du1 = dFdx(UV); vec2 du2 = dFdy(UV);
	vec3 p2 = cross(dp2, N); vec3 p1 = cross(N, dp1);
	vec3 T = p2 * du1.x + p1 * du2.x; vec3 B = p2 * du1.y + p1 * du2.y;
	float inv = inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));
	vec3 m = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	float cav = mix(1.0, texture(cavity_tex, UV).r, sculpt);
	float close = sculpt * (1.0 - smoothstep(2.5, 9.0, length(vpos))) * (1.0 - step(0.0005, horn));
	vec3 sc = texture(scale_tex, UV * scale_n).rgb;
	m.xy = m.xy * bump + (sc.xy * 2.0 - 1.0) * close * 0.55;
	N = normalize(N + (T * m.x - B * m.y) * inv);
	a *= mix(1.0, 0.62 + 0.62 * cav, sculpt) * mix(1.0, 0.66 + 0.5 * sc.z, close);
	a = mix(a, mix(vec3(0.10, 0.085, 0.07), vec3(0.42, 0.37, 0.29), horn), step(0.0005, horn));
	if (sense > 0.0) a *= 1.0 - 0.80 * sense; else
	if (scorch_ > 0.01) { float ch = smoothstep(1.0 - scorch_ * 1.15, 1.25 - scorch_ * 0.9, 0.55 * cav + 0.45 * sc.z); a = mix(a, vec3(0.018, 0.016, 0.017) + 0.10 * ch * (1.0 - sc.z), scorch_ * 0.90); a = mix(a, vec3(0.42, 0.40, 0.39), scorch_ * 0.30 * smoothstep(0.62, 0.95, sc.x) * smoothstep(0.04, 0.10, up_)); }
	a *= 1.0 - 0.62 * smoothstep(0.25, 1.0, touch); a = mix(a, mix(vec3(0.05, 0.04, 0.035), vec3(0.16, 0.012, 0.010), gore), wound * 0.85);   // shut off from the sky, and where the claws went in
	if (lost > 0.5 && !FRONT_FACING) a = mix(vec3(0.10, 0.075, 0.065), vec3(0.24, 0.02, 0.018), gore);      // the stump
	float paint = 0.0;
	if (side_ > 0.5) {      // broad bands over the back, worn thin where the skin is rough
		vec3 tc = side_ > 8.5 ? vec3(0.46, 0.53, 0.60) : TEAM[int(side_ - 0.5) % 8]; float band = smoothstep(0.10, 0.34, sin(along_ * 34.0 + 1.1 + sin(up_ * 60.0) * 0.25)) * smoothstep(0.036, 0.060, up_) * smoothstep(-0.37, -0.33, along_) * (1.0 - smoothstep(0.30, 0.42, along_));
		paint = max(band, step(0.0005, horn) * 0.9) * (1.0 - eye) * (0.72 + 0.28 * sc.z); a = mix(a, tc * (0.35 + 0.65 * clamp(l * 2.2, 0.0, 1.0) + 0.2), paint * 0.88);
	}
	NORMAL = mix(N, normalize(NORMAL), eye);
	ALBEDO = to_light(mix(a, vec3(0.01), eye));
	ROUGHNESS = mix(mix(rough, clamp(rough + 0.22 - 0.34 * cav * mix(1.0, sc.z, close), 0.3, 1.0), sculpt), 0.05, eye);
	SPECULAR = 0.45; AO = mix(1.0, smoothstep(0.05, 0.6, cav), sculpt); AO_LIGHT_AFFECT = 0.35;
	vec3 em = a * (glow + 0.22 * paint) * (1.0 - eye);
	if (sense > 0.0) { float st = 0.62 + 0.38 * smoothstep(0.2, 0.8, sin(along_ * 46.0 - sim_time * (4.0 + 14.0 * scorch_)) * 0.5 + 0.5); em += vec3(1.0, 0.95, 0.80) * scorch_ * scorch_ * st * (0.55 + 0.9 * l) * 1.25; }      // seen by how it moves
#ifdef HERO
	vec3 hv = normalize(VIEW + (VIEW_MATRIX * vec4(0.409, 0.358, -0.839, 0.0)).xyz + vec3(0.0, 0.5, 0.0));
	em += vec3(1.0, 0.95, 0.85) * eye * pow(max(dot(normalize(NORMAL), hv), 0.0), 60.0) * 1.4;
#endif
	float brim = 1.0 - max(dot(normalize(NORMAL), normalize(VIEW)), 0.0); em += edge_lit * brim * brim * brim * (0.55 + 0.9 * a) * (1.0 - eye) * (1.0 - 0.6 * paint);
	EMISSION = to_light(em);
#endif
}
