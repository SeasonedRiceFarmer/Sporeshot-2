shader_type canvas_item;

// Red edge glow in chunky dithered pixels. strength 0..1 is animated by damage_vignette.gd.
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.85, 0.06, 0.06, 1.0);
uniform float pixel_size = 4.0;

float bayer4(vec2 p) {
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 px = floor(FRAGCOORD.xy / pixel_size);
	vec2 uv = (px * pixel_size + pixel_size * 0.5) / res;
	vec2 d = (uv - 0.5) * vec2(res.x / res.y, 1.0);
	float edge = smoothstep(0.5, 1.0, length(d) / length(vec2(res.x / res.y, 1.0) * 0.5));
	float a = edge * strength * 1.6;
	float stepped = floor(a * 3.0 + bayer4(px)) / 3.0;  // 3 dithered bands
	COLOR = vec4(tint.rgb, clamp(stepped, 0.0, 0.7));
}
