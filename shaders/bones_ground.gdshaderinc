// The graveyard's ground: the outer part of it falls in at the end.
global uniform vec4 cave_in;     // gone beyond x; going beyond y, this far down (z); shaking beyond w
#define PITS
bool pitted(vec2 q) {
	float d = length(q) + 0.35 * sin(q.x * 1.7 + 0.6 * sin(q.y * 2.3)) + 0.22 * sin(q.y * 3.1 + q.x);
	return d > cave_in.x || d > cave_in.y && cave_in.z > 0.5;
}
#include "res://shaders/arena.gdshaderinc"
