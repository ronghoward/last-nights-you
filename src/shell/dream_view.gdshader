shader_type canvas_item;
// Drawn over the 3D view, under the interface. A real lens and a real eye:
// a touch of barrel distortion, colour fringing at the edges, motion blur
// when the head turns, and grain that lives in the shadows.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform float hiding : hint_range(0.0, 1.0) = 0.0;
uniform float insight : hint_range(0.0, 1.0) = 0.0;
uniform float distortion : hint_range(0.0, 1.0) = 1.0;
// Screen-space smear from turning the head this frame (uv units).
uniform vec2 turn_blur = vec2(0.0);
// 0 to 1: how much lens character to draw (off with Reduce flashing).
uniform float lens = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 fetch(vec2 uv, vec2 split) {
	return vec3(texture(screen, uv + split).r, texture(screen, uv).g, texture(screen, uv - split).b);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centre = uv - 0.5;
	float edge = dot(centre, centre);
	// A wide lens bows straight lines very slightly.
	uv -= centre * edge * 0.035 * lens;
	float warp = distortion * danger;
	uv -= centre * edge * warp * (0.1 + 0.08 * sin(TIME * 7.0));
	vec2 split = centre * edge * (0.004 + 0.003 * lens + 0.022 * warp);

	vec3 color;
	float smear = length(turn_blur);
	if (smear > 0.0006) {
		// Sample along the turn; the centre stays sharpest, as the eye would.
		color = vec3(0.0);
		float total = 0.0;
		for (int i = 0; i < 9; i++) {
			float t = float(i) / 8.0 - 0.5;
			float w = 1.0 - abs(t);
			color += fetch(uv + turn_blur * t * (0.6 + 0.8 * sqrt(edge * 4.0)), split) * w;
			total += w;
		}
		color /= total;
	} else {
		color = fetch(uv, split);
	}

	color *= 1.0 - smoothstep(0.12, 0.62, edge) * (0.5 + 0.6 * danger);
	color = mix(color, color * vec3(1.15, 0.72, 0.7), danger * smoothstep(0.03, 0.4, edge));
	color += vec3(0.28, 0.42, 0.62) * insight * smoothstep(0.1, 0.5, edge) * 0.35;
	// Film grain: strongest in the dark mid-tones, gone in the highlights.
	float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
	float grain_amount = mix(0.02, 0.055 * lens + 0.02, smoothstep(0.6, 0.05, lum)) * smoothstep(0.0, 0.04, lum + 0.02);
	float g = hash(floor(FRAGCOORD.xy * 0.75) + fract(TIME * 23.17) * 311.0) + hash(FRAGCOORD.xy + fract(TIME * 7.3) * 97.0) - 1.0;
	color += g * grain_amount;
	// Looking out through the round hole of a hideout.
	vec2 round_view = centre * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float hole = smoothstep(0.43, 0.39, length(round_view));
	color *= mix(1.0, hole, hiding);
	COLOR = vec4(color, 1.0);
}
