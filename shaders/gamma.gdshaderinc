// The browser renderer takes shader colours as painted (sRGB); the phone one
// wants linear light. Everything here is painted in sRGB, so textures are read
// without source_color and the last step is always to_light().
vec3 to_light(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	c = max(c, vec3(0.0)); return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#endif
}
