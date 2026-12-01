shader_type canvas_item;

// Drains everything drawn below it to a dark, slightly cold grey with dark edges. amount 0..1.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 grey = vec3(g) * vec3(0.62, 0.6, 0.7) * 0.5;
	float vignette = smoothstep(0.3, 0.85, distance(SCREEN_UV, vec2(0.5)));
	COLOR = vec4(mix(c, grey, amount) * (1.0 - 0.65 * vignette * amount), 1.0);
}
