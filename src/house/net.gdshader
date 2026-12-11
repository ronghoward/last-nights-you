shader_type spatial;
render_mode cull_disabled;
// Safety netting. Diamond mesh cords, cut out rather than blended.

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(world.x + world.z, world.y);
	p.y += sin(p.x * 0.8) * 0.02;
	vec2 d = vec2(p.x + p.y, p.x - p.y) / 0.13;
	vec2 cell = abs(fract(d) - 0.5);
	float cord = 0.5 - max(cell.x, cell.y);
	float width = 0.055 + clamp(length(fwidth(d)) * 0.35, 0.0, 0.3);
	float thin = clamp(0.055 / width, 0.0, 1.0);
	ALBEDO = vec3(0.045, 0.05, 0.06);
	ROUGHNESS = 0.9;
	// Far away the cords are thinner than a pixel: thin them out with noise instead of shimmering.
	float grain = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5);
	if (cord > width || grain > thin + 0.25) {
		discard;
	}
}
