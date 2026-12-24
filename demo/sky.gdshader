// Daytime sky of the showcase: blue gradient, haze at the horizon, a glow around the sun and fair-weather clouds.
// The clouds stand still (no TIME), so the sky's light and reflections are computed only once.
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.13, 0.32, 0.66);
uniform vec3 middle_color : source_color = vec3(0.36, 0.59, 0.86);
uniform vec3 horizon_color : source_color = vec3(0.76, 0.85, 0.93);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.8);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.46;

float hash(vec2 c) {
	c = mod(c, 289.0);
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 c = floor(p);
	vec2 f = p - c;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(c), hash(c + vec2(1.0, 0.0)), f.x), mix(hash(c + vec2(0.0, 1.0)), hash(c + vec2(1.0)), f.x), f.y);
}

float fbm(vec2 p, int octaves) {
	float sum = 0.0;
	float weight = 0.5;
	for (int i = 0; i < octaves; i++) {
		sum += weight * noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.3;
		weight *= 0.5;
	}
	return sum;
}

float cloud(vec2 p, int octaves) {
	float shape = fbm(p + 0.5 * vec2(fbm(p * 0.7, 3), fbm(p * 0.7 + 5.2, 3)), octaves);
	return smoothstep(0.98 - cloud_cover, 1.3 - cloud_cover, shape * 1.25);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	vec3 color = mix(horizon_color, middle_color, smoothstep(0.0, 0.22, up));
	color = mix(color, zenith_color, smoothstep(0.12, 0.85, up));
	float toward_sun = LIGHT0_ENABLED ? max(dot(d, LIGHT0_DIRECTION), 0.0) : 0.0;
	color += sun_color * (0.16 * pow(toward_sun, 6.0) + 0.3 * pow(toward_sun, 60.0));
	if (d.y > 0.015) {
		// A flat layer of clouds seen in perspective.
		vec2 p = d.xz / (d.y + 0.09) * 1.15;
		float c = cloud(p, AT_CUBEMAP_PASS ? 3 : 6);
		if (c > 0.0) {
			// Darker where there is more cloud between this point and the sun.
			vec2 s = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION.xz + 1e-4) : vec2(1.0, 0.0);
			float shade = cloud(p + s * 0.16, AT_CUBEMAP_PASS ? 2 : 4);
			vec3 lit = mix(vec3(1.0, 0.985, 0.96), vec3(0.62, 0.69, 0.79), 0.75 * shade * c);
			lit += sun_color * 0.25 * pow(toward_sun, 8.0);
			color = mix(color, lit, c * 0.92 * smoothstep(0.015, 0.16, d.y));
		}
	}
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		color += sun_color * 6.0 * smoothstep(0.99988, 0.99996, toward_sun);
	}
	COLOR = color;
}
