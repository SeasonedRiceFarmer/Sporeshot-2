shader_type canvas_item;

uniform float pixel_size = 2.0;

uniform vec4 band_0 : source_color = vec4(0.204, 0.400, 0.690, 1.0);
uniform vec4 band_1 : source_color = vec4(0.294, 0.522, 0.788, 1.0);
uniform vec4 band_2 : source_color = vec4(0.416, 0.647, 0.863, 1.0);
uniform vec4 band_3 : source_color = vec4(0.576, 0.769, 0.918, 1.0);
uniform vec4 band_4 : source_color = vec4(0.761, 0.878, 0.961, 1.0);

uniform vec2 sun_position = vec2(0.8, 0.18);
uniform float sun_radius = 7.0;
uniform vec4 sun_color : source_color = vec4(1.0, 0.969, 0.863, 1.0);
uniform vec4 halo_color : source_color = vec4(1.0, 0.945, 0.769, 1.0);

float bayer4(vec2 p) {
	const float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	return (m[i] + 0.5) / 16.0;
}

vec4 band_color(int i) {
	if (i <= 0) return band_0;
	if (i == 1) return band_1;
	if (i == 2) return band_2;
	if (i == 3) return band_3;
	return band_4;
}

void fragment() {
	vec2 res = floor(1.0 / SCREEN_PIXEL_SIZE / pixel_size);
	vec2 px = floor(FRAGCOORD.xy / pixel_size);

	float f = clamp(px.y / max(res.y, 1.0), 0.0, 0.999) * 5.0;
	float band = floor(f);
	if (bayer4(px) < smoothstep(0.6, 1.0, fract(f)) * 0.5) {
		band += 1.0;
	}
	vec4 col = band_color(int(band));

	float dist = length(px + 0.5 - sun_position * res);
	float halo = sun_radius + 4.0 + floor(sin(TIME * 1.2) * 1.5 + 0.5);
	if (dist < sun_radius) {
		col = sun_color;
	} else if (dist < halo) {
		col = mix(col, halo_color, 0.5);
	} else if (dist < halo + 4.0 && bayer4(px) < 0.5) {
		col = mix(col, halo_color, 0.25);
	}
	COLOR = col;
}
