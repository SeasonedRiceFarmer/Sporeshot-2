shader_type canvas_item;

// Golden hour: turns everything drawn below it into dark amber (by brightness), with dark
// edges. amount 0..1 fades it in. Used by the victory ceremony.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float amount : hint_range(0.0, 1.0) = 0.0;

const vec3 SHADOW = vec3(0.10, 0.05, 0.016);
const vec3 MID = vec3(0.54, 0.35, 0.12);
const vec3 HIGH = vec3(1.0, 0.82, 0.54);

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float g = pow(dot(c, vec3(0.299, 0.587, 0.114)), 1.5);  // deeper mids, like late sun
	vec3 amber = g < 0.5 ? mix(SHADOW, MID, g * 2.0) : mix(MID, HIGH, (g - 0.5) * 2.0);
	float vignette = smoothstep(0.3, 0.9, distance(SCREEN_UV, vec2(0.5)));
	amber *= 0.7 * (1.0 - 0.6 * vignette);
	COLOR = vec4(mix(c, amber, amount), 1.0);
}
