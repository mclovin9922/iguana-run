// Buried in the nest: dark sand with a hole that opens to the sky.
shader_type canvas_item;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform float open = 0.0;
uniform float kick = 0.0;
uniform float aspect = 2.0;
void fragment() {
	vec2 q = (UV - vec2(0.5, 0.40)) * vec2(aspect, 1.0);
	float an = atan(q.y, q.x);
	float n = texture(noise, q * 0.55 + kick * 0.013).b * 0.6 + texture(noise, q * 1.9).b * 0.28 + texture(noise, q * 5.0).r * 0.10;
	float r = length(q) + (n - 0.5) * 0.42 * min(open * 3.0 + 0.15, 1.0);
	float rad = open * open * 1.7;
	float d = r - rad;
	vec2 par = q * (1.0 - 0.10 / (0.35 + max(d, 0.0)));
	vec3 c = texture(dirt, par * 1.15 + vec2(0.0, -kick * 0.02)).rgb;
	float h = texture(noise, par * 1.7).b; float h2 = texture(noise, par * 1.7 + vec2(0.012, -0.016)).b;
	float lit = clamp(0.55 + (h - h2) * 7.0, 0.1, 1.7);
	vec3 col = c * vec3(0.50, 0.31, 0.19) * lit;
	float glow = open > 0.02 ? exp(-max(d, 0.0) * 5.5) : 0.0;
	col = col * (0.42 + glow * 2.6) + vec3(1.0, 0.62, 0.3) * glow * 0.12;
	col *= smoothstep(1.9, 0.3, length(q));
	COLOR = vec4(col, smoothstep(-0.012, 0.012, d));
}
