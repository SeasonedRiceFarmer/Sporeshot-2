shader_type canvas_item;
// Platform-fighter KO beam, drawn as pixel art. Everything is worked out on a world-aligned
// pixel grid (PIX world pixels per cell, so it lines up with the map's chunky pixels).
// An endless band of energy runs through `origin` along `dir`: it shoots out toward the
// stage, has no visible ends (it carries on behind the islands and off screen both ways),
// throbs, with energy dashes racing through its core, flame-like edges, speed lines and
// twinkling sparkles around it. At the end it pinches down to a thin bright line that
// breaks apart. Colour comes in hard bands from a white core out through hue-shifted shades
// of `tint` (lighter and warmer toward the middle, deeper and cooler toward the edge).

uniform vec2 origin;  // where the fighter left the screen, world space
uniform vec2 dir = vec2(1.0, 0.0);  // toward the stage, normalised
uniform vec4 tint : source_color = vec4(1.0, 0.23, 0.16, 1.0);
uniform float progress = 0.0;  // 0..1 over the effect's life
uniform float life = 1.6;  // seconds, so things move at a steady speed whatever the life
uniform float width = 32.0;  // band half-width, world px
uniform float pix = 4.0;  // world px per effect pixel
uniform float seed = 0.0;
uniform float rainbow = 0.0;  // 1 = ignore tint: the hue sweeps along the beam and over time

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 17.13) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float ease_out(float x) {
	x = clamp(x, 0.0, 1.0);
	return 1.0 - (1.0 - x) * (1.0 - x) * (1.0 - x);
}

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// A shade of the base hue: shifted by dh, with the given saturation and brightness.
vec3 shade(float base_hue, float dh, float s, float v) {
	return hsv2rgb(vec3(fract(base_hue + dh), s, v));
}

void fragment() {
	vec2 cell = floor(world / pix);
	vec2 rel = (cell + 0.5) * pix - origin;
	float x = dot(rel, dir);  // along the band (negative = back off screen, where it came from)
	float y = dot(rel, vec2(-dir.y, dir.x));  // across it
	float t = progress;
	float time = t * life;

	// Band width over time: pops open, holds thick and throbbing, then pinches to a thin line.
	float open = 0.5 + 0.5 * ease_out(t / 0.04);
	float pinch = mix(1.0, pix * 0.75 / width, smoothstep(0.5, 0.82, t));
	float throb = 1.0 + 0.1 * sin(time * 32.0) + 0.05 * sin(time * 71.0);
	float w = width * open * pinch * throb;

	// Band: shoots out toward the stage fast; already full length behind the blast point.
	float ext = 4000.0 * ease_out(t / 0.07);
	float r = w * (0.8 + 0.4 * noise(vec2(x / 40.0 - time * 16.0, sign(y) * 3.0 + seed)));
	float k = 0.0;
	if (x < ext) {
		k = 1.0 - abs(y) / max(r, 0.001);
		// Energy dashes racing through the core toward the stage.
		if (k > 0.35 && t < 0.75) {
			float lane = floor(y / (pix * 2.0));
			float dash = fract((x - time * 2400.0) / 220.0 + hash(vec2(lane, 13.0)));
			if (dash < 0.22) {
				k = max(k, 0.9);
			}
		}
	}

	// Speed lines running alongside the band.
	float off = abs(y) / max(width * open, 1.0);
	if (t < 0.7) {
		float lane = floor(y / (pix * 2.0));
		float h = hash(vec2(lane, 7.0));
		if (h > 0.8 && off > 1.1 && off < 2.6 && fract(y / (pix * 2.0)) < 0.5) {
			float speed = mix(1800.0, 3000.0, hash(vec2(lane, 3.0)));
			float len = mix(120.0, 320.0, hash(vec2(lane, 5.0)));
			float head = mod(time * speed + hash(vec2(lane, 11.0)) * 2000.0, 2400.0) - 600.0;
			if (x < head && x > head - len) {
				k = max(k, (hash(vec2(lane, 9.0)) > 0.5) ? 0.9 : 0.4);
			}
		}
	}

	// Twinkling four-point sparkles scattered around the band, drifting toward the stage.
	if (t < 0.85 && off > 1.0 && off < 3.4) {
		vec2 g = vec2(x - time * 300.0, y) / pix;  // in pixels, drifting along the band
		vec2 sc = floor(g / 7.0);
		if (hash(sc) > 0.86) {
			vec2 centre = sc * 7.0 + 3.0;
			vec2 q = abs(floor(g) - centre);
			float tw = sin(time * 18.0 + hash(sc + 5.0) * 6.28);  // twinkle
			float arm = tw > 0.3 ? 2.0 : (tw > -0.4 ? 1.0 : 0.0);
			if ((q.x == 0.0 && q.y <= arm) || (q.y == 0.0 && q.x <= arm)) {
				k = max(k, (q.x + q.y == 0.0) ? 0.95 : 0.7);
			}
		}
	}

	// The thin line breaks apart at the very end.
	if (t > 0.78) {
		k -= (t - 0.78) * 4.5 * (0.4 + hash(floor(cell / 3.0)));
	}
	if (k <= 0.0) {
		discard;
	}

	// Base colour: the tint, or for a rainbow KO a hue that sweeps along the beam over time.
	vec3 tint_hsv = rgb2hsv(tint.rgb);
	float hue = tint_hsv.x;
	vec3 base = tint.rgb;
	if (rainbow > 0.5) {
		hue = fract(x / 700.0 - time * 1.4);
		base = hsv2rgb(vec3(hue, 0.85, 1.0));
	}

	vec3 col;
	if (t < 0.025 || k > 0.82) {
		col = vec3(1.0);  // white-hot core (and a white first flash)
	} else if (k > 0.66) {
		col = shade(hue, 0.14, 0.3, 1.0);  // pale, warm
	} else if (k > 0.5) {
		col = shade(hue, 0.07, 0.7, 1.0);  // bright, warm
	} else if (k > 0.33) {
		col = base;
	} else if (k > 0.17) {
		col = shade(hue, -0.07, 0.9, 0.85);  // deeper, cooler
	} else {
		col = shade(hue, -0.13, 0.85, 0.45);  // dark outline
	}
	COLOR = vec4(col, 1.0);
}
