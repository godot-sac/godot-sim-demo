// Sky of the showcase for any time and weather: gradient, haze, clouds, sun, moon and stars. conditions.gd sets the
// colours from the sun's elevation and the weather. The clouds stand still (no TIME), so the sky's light and
// reflections are computed only when something changes.
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.13, 0.32, 0.66);
uniform vec3 middle_color : source_color = vec3(0.36, 0.59, 0.86);
uniform vec3 horizon_color : source_color = vec3(0.76, 0.85, 0.93);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.8);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.985, 0.96);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.69, 0.79);
uniform vec3 haze_color : source_color = vec3(0.7, 0.8, 0.9);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_direction = vec3(0.0, -1.0, 0.0);
uniform float sun_glow = 1.0; // 0 behind a closed cloud cover
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.46;
uniform float haze : hint_range(0.0, 1.0) = 0.0; // 1 = only haze to be seen
uniform float night : hint_range(0.0, 1.0) = 0.0;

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

vec3 hash3(vec3 c) {
	c = fract(c * vec3(0.1031, 0.1030, 0.0973));
	c += dot(c, c.yxz + 33.33);
	return fract((c.xxy + c.yxx) * c.zyx);
}

float cloud(vec2 p, int octaves) {
	float shape = fbm(p + 0.5 * vec2(fbm(p * 0.7, 3), fbm(p * 0.7 + 5.2, 3)), octaves);
	float c = smoothstep(0.98 - cloud_cover, 1.3 - cloud_cover, shape * 1.25);
	return max(c, smoothstep(0.85, 1.0, cloud_cover)); // no gaps in an overcast sky
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = max(d.y, 0.0);
	vec3 color = mix(horizon_color, middle_color, smoothstep(0.0, 0.22, up));
	color = mix(color, zenith_color, smoothstep(0.12, 0.85, up));
	float toward_sun = max(dot(d, sun_direction), 0.0);
	color += sun_glow * sun_color * (0.16 * pow(toward_sun, 6.0) + 0.3 * pow(toward_sun, 60.0));
	float c = 0.0;
	if (!AT_CUBEMAP_PASS && night > 0.0 && d.y > 0.0) {
		vec3 q = d * 70.0;
		vec3 h = hash3(floor(q) + 200.0);
		if (h.x > 0.985) {
			float r = length(fract(q) - 0.5 - (h.yzx - 0.5) * 0.6);
			color += night * smoothstep(0.0, 0.12, d.y) * (0.25 + 1.2 * h.z * h.z) * smoothstep(0.1, 0.02, r);
		}
	}
	if (d.y > 0.015) {
		// A flat layer of clouds seen in perspective.
		vec2 p = d.xz / (d.y + 0.09) * 1.15;
		c = cloud(p, AT_CUBEMAP_PASS ? 3 : 6) * 0.92 * smoothstep(0.015, 0.16, d.y);
		if (c > 0.0) {
			// Darker where there is more cloud between this point and the sun.
			vec2 s = normalize(sun_direction.xz + 1e-4);
			float shade = cloud(p + s * 0.16, AT_CUBEMAP_PASS ? 2 : 4);
			// Waves of thicker and thinner cloud keep an overcast sky from being one flat grey.
			shade *= mix(1.0, 0.6 + 0.8 * fbm(p * 0.9 + 3.1, 3), smoothstep(0.6, 1.0, cloud_cover));
			vec3 lit = mix(cloud_lit, cloud_shade, clamp(0.75 * shade * c, 0.0, 1.0));
			lit += sun_glow * sun_color * 0.25 * pow(toward_sun, 8.0);
			color = mix(color, lit, c);
		}
	}
	if (!AT_CUBEMAP_PASS) {
		color += (1.0 - c) * sun_glow * sun_color * 6.0 * smoothstep(0.99988, 0.99996, toward_sun);
		// The moon, twice its true size, lit from where the sun stands.
		float m = dot(d, moon_direction);
		const float RADIUS = 0.0092;
		if (m > 1.0 - RADIUS * RADIUS * 0.6) {
			vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), moon_direction));
			vec3 y = cross(moon_direction, x);
			vec2 f = vec2(dot(d, x), dot(d, y)) / RADIUS;
			float r2 = dot(f, f);
			if (r2 < 1.0) {
				vec3 n = x * f.x + y * f.y - moon_direction * sqrt(1.0 - r2);
				float lit = smoothstep(-0.05, 0.25, dot(n, sun_direction));
				float spots = 0.75 + 0.35 * noise(f * 2.3 + 4.0);
				float edge = smoothstep(1.0, 0.86, r2);
				color = mix(color, mix(color, vec3(0.9, 0.89, 0.84) * mix(0.45, 1.5, night) * spots, 0.95), lit * edge * (1.0 - c));
			}
		}
	}
	// Haze lies low; thick fog hides the whole sky.
	color = mix(color, haze_color, haze * exp(-up * mix(14.0, 0.4, haze)));
	COLOR = color;
}
