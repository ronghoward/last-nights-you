shader_type sky;
// Never seen directly. Gives glossy plastic something to reflect: rows of strip lights.

void sky() {
	vec3 color = vec3(0.10, 0.10, 0.095);
	if (EYEDIR.y > 0.03) {
		vec2 p = EYEDIR.xz / EYEDIR.y * 2.6;
		vec2 cell = fract(p / 8.0 + 0.5) * 8.0 - 4.0;
		float strip = smoothstep(1.5, 1.3, abs(cell.x)) * smoothstep(0.62, 0.5, abs(cell.y));
		color = vec3(0.16, 0.16, 0.15) + vec3(1.0, 0.95, 0.86) * strip * 5.0 * smoothstep(0.03, 0.3, EYEDIR.y);
	}
	COLOR = color;
}
