// Flesh giving way under talons, coils and jaws. Numbers shared with view/grip.gd.
// Works in lizard lengths, round the rib axis: z along it, ph round it (0 at the spine).
float grip_axis(float z) {
	float s = (z + 0.47) * 345.0;
	return 0.080 + 0.010 * clamp((110.0 - s) / 40.0, 0.0, 1.0) + 0.018 * clamp((70.0 - s) / 25.0, 0.0, 1.0) + 0.010 * clamp((45.0 - s) / 25.0, 0.0, 1.0);
}
// One thing of radius rt pressing in at distance d, its middle at radius rc. o: dent, bulge, contact
void press(inout vec3 o, float d, float r, float rc, float rt, float on) {
	float dep = max(r - (rc - rt), 0.0) * on; float g = exp(-d * d / (2.2 * rt * max(dep, 0.35 * rt)));
	float e = (abs(d) - 2.1 * rt) / (0.75 * rt);
	o.x = max(o.x, dep * g); o.y += min(dep, rt) * 0.62 * exp(-e * e); o.z = max(o.z, on * g);
}
// How far out the skin moves (negative is in)
float flesh(float z, float ph, float r, float kind, float amt, float pulse, out float hold) {
	vec3 o = vec3(0.0);
	if (kind < 3.0) {
		float ap = abs(ph); float dz = 0.010 + 0.026 * smoothstep(0.0, 1.3, ap); float on = 1.0 - 0.45 * smoothstep(1.35, 1.6, ap) - 0.55 * smoothstep(2.05, 2.25, ap);
		for (int f = 0; f < 2; f++) {
			float d = z - (f == 0 ? -0.205 : -0.110);
			press(o, d - dz, r, 0.0425, 0.0112, on); press(o, d + dz, r, 0.0425, 0.0112, on);
		}
	} else if (kind < 5.0) {
		float p = ph < 0.0 ? ph + TAU : ph;
		for (int k = 0; k < 3; k++) {
			float a = p + TAU * float(k); if (a > 13.6) break;
			float zc = a < PI ? mix(-0.285, -0.205, smoothstep(0.0, PI, a)) : -0.205 + (a - PI) * 0.01027; float rt = mix(0.0225, 0.0318, clamp(a / 11.0, 0.0, 1.0));
			press(o, (z - zc) * (a < PI ? 0.88 : 1.0), r, 0.030 + rt - 0.004 * pulse, rt, 1.0 - smoothstep(13.2, 13.6, a));
		}
		press(o, ph * r, r, 0.050, 0.0200, smoothstep(-0.40, -0.375, z) * (1.0 - smoothstep(-0.29, -0.27, z)));   // the head along the nape
	} else {
		press(o, z + 0.155, r, 0.066, 0.040, 1.0);
	}
	hold = o.z * amt; float free_ = 1.0 - o.z;
	return (o.y * free_ * free_ - o.x) * amt;
}
