// Mirror of the water functions in sim/course.gd. Change both together.
const float SHORE = 372.0;
const float LAVA = 340.0;
const float SUMMIT = 688.0;
const float SURGE_GAP = 58.0;
const float SURGE_SPEED = 9.0;
float w_calm(float p) { return smoothstep(SHORE - 14.0, SHORE + 14.0, p); }
float surge_d(float x, float p, float t) { return mod(p + t * SURGE_SPEED + sin(x * 0.09) * 5.0, SURGE_GAP) - SURGE_GAP * 0.5; }
float surge_amp(float x, float p) { return (0.35 + 1.55 * w_calm(p)) * (0.72 + 0.28 * sin(x * 0.13 + 1.7)); }
float water_h(vec2 xz, float t) {
	float x = xz.x; float p = -xz.y;
	float a = 0.12 + 0.3 * w_calm(p);
	float h = a * (sin(p * 0.33 + t * 1.5 + x * 0.12) * 0.6 + sin(x * 0.41 - t * 1.15 + p * 0.17) * 0.4);
	float d = surge_d(x, p, t);
	float w = d < 0.0 ? 2.1 : 5.5;
	return h + surge_amp(x, p) * exp(-(d * d) / (w * w));
}
