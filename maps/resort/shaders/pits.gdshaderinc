// Where the sand opens into a burrow, there is no sand.
uniform int pits = 0;
uniform vec4 den_at[8];      // mouth x, z, and the way in
uniform vec2 pit_size = vec2(1.65, 0.6);
bool pitted(vec2 q) {
	for (int i = 0; i < pits; i++) { vec2 d = q - den_at[i].xy; float s = dot(d, den_at[i].zw); float l = d.y * den_at[i].z - d.x * den_at[i].w; if (s > 0.0 && s < pit_size.x && abs(l) < pit_size.y) return true; }
	return false;
}
#define PITS
