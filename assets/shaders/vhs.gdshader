shader_type canvas_item;
// WARD 13 VHS / night-vision post effect. Uniforms driven by hud.gd.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float grain_strength : hint_range(0.0, 1.0) = 0.16;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.18;
uniform float nv_amount : hint_range(0.0, 1.0) = 0.0;
uniform float static_amount : hint_range(0.0, 1.0) = 0.0;
uniform float chase_amount : hint_range(0.0, 1.0) = 0.0;
uniform float distortion : hint_range(0.0, 1.0) = 0.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;

float hash12(vec2 p) {
        vec3 p3 = fract(vec3(p.xyx) * 0.1031);
        p3 += dot(p3, p3.yzx + 33.33);
        return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
        vec2 uv = SCREEN_UV;
        // Tape wobble / distortion (stronger on static bursts).
        uv.x += sin(uv.y * 90.0 + TIME * 7.0) * 0.0016 * distortion;
        uv.y += sin(uv.x * 61.0 - TIME * 3.3) * 0.0011 * distortion;

        vec3 col = texture(screen_tex, uv).rgb;

        // Night vision: luminance gain + green phosphor tint.
        float lum = dot(col, vec3(0.299, 0.587, 0.114));
        float boosted = pow(clamp(lum * (1.0 + 3.6 * nv_amount), 0.0, 1.0), 0.75);
        vec3 nv_col = vec3(boosted * 0.28, boosted * 0.95, boosted * 0.34);
        col = mix(col, nv_col, nv_amount);

        // VHS grain.
        float g = hash12(uv * vec2(1280.0, 720.0) + vec2(TIME * 91.7, TIME * 47.3)) - 0.5;
        col += g * grain_strength * 0.55;

        // Scanlines.
        float scan = sin(uv.y * 720.0 * 3.14159);
        col *= 1.0 - scanline_strength * 0.5 * (0.5 + 0.5 * scan);

        // Static burst (white noise).
        float n = hash12(uv * vec2(640.0, 360.0) + vec2(TIME * 211.0, TIME * 137.0));
        col = mix(col, vec3(n * 0.85), clamp(static_amount, 0.0, 1.0) * 0.92);

        // Vignette.
        vec2 v = uv * (1.0 - uv);
        float vig = pow(v.x * v.y * 15.0, 0.55);
        col *= mix(1.0, vig, vignette_strength);

        // Danger vignette (chase): red closing in at the edges.
        float edge = 1.0 - smoothstep(0.28, 0.75, distance(uv, vec2(0.5)));
        vec3 danger = vec3(0.55, 0.02, 0.02);
        col = mix(col, mix(col, danger, edge), chase_amount * 0.55);

        COLOR = vec4(col, 1.0);
}
