shader_type canvas_item;
// WARD 13 main-menu backdrop: procedural VHS tape look (static, scanlines,
// travelling tracking band, vignette). Pure 2D math - no screen texture,
// no 3D cost, safe for the weakest mobile GPU.
uniform float noise_strength : hint_range(0.0, 1.0) = 0.10;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.14;
uniform float tracking_speed = 0.11;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.55;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Deep night gradient with a faint cold glow near the top.
	vec3 col = mix(vec3(0.010, 0.011, 0.020), vec3(0.030, 0.040, 0.048), 1.0 - uv.y);
	col += vec3(0.014, 0.030, 0.022) * smoothstep(0.9, 0.0, uv.y);

	// Travelling tracking band: a bright noisy stripe sweeping downward,
	// plus two fainter ghosts (classic tape head switch noise).
	float band_y = fract(t * tracking_speed);
	float band = 1.0 - smoothstep(0.0, 0.055, abs(uv.y - band_y));
	float ghost1 = 1.0 - smoothstep(0.0, 0.020, abs(uv.y - fract(band_y + 0.45)));
	float ghost2 = 1.0 - smoothstep(0.0, 0.012, abs(uv.y - fract(band_y + 0.82)));
	float tape_noise = hash12(vec2(floor(uv.x * 220.0), floor(uv.y * 90.0) + floor(t * 18.0)));
	col += vec3(0.16, 0.17, 0.19) * band * (0.35 + tape_noise * 0.9);
	col += vec3(0.10, 0.11, 0.12) * ghost1 * 0.35;
	col += vec3(0.08, 0.09, 0.10) * ghost2 * 0.25;

	// Horizontal RGB misalignment shimmer inside the band.
	float shift = band * 0.0018 * sin(uv.y * 120.0 + t * 30.0);
	float r = hash12(uv * 320.0 + vec2(t * 61.0, 0.0));
	col.r += (r - 0.5) * shift * 40.0;

	// Fine static grain.
	float g = hash12(uv * vec2(640.0, 360.0) + vec2(t * 91.7, t * 47.3)) - 0.5;
	col += g * noise_strength * 0.5;

	// Scanlines.
	float scan = sin(uv.y * 540.0 * 3.14159);
	col *= 1.0 - scanline_strength * (0.5 + 0.5 * scan);

	// Phosphor tint: slightly green like an old monitor tape dub.
	col *= vec3(0.92, 1.04, 0.94);

	// Vignette.
	vec2 v = uv * (1.0 - uv);
	float vig = pow(v.x * v.y * 15.0, 0.45);
	col *= mix(1.0, vig, vignette_strength);

	COLOR = vec4(col, 1.0);
}
