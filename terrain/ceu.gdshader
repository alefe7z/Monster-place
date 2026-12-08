shader_type sky;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float soft_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = fract(p);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), blend.x),
		mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), blend.x), blend.y);
}

void sky() {
	vec3 ray = EYEDIR;
	float up = max(ray.y, 0.0);
	vec3 zenith = mix(vec3(0.57, 0.79, 0.90), vec3(0.105, 0.49, 0.76), pow(up, 0.52));
	vec2 clouds = ray.xz * (1.4 / max(up + 0.17, 0.18)) + vec2(3.3, 8.6);
	float field = soft_noise(clouds) * 0.63 + soft_noise(clouds * 2.04) * 0.23;
	field += soft_noise(clouds * 4.15) * 0.10 + soft_noise(clouds * 8.9) * 0.04;
	float coverage = smoothstep(0.53, 0.65, field) * smoothstep(0.0, 0.12, up);
	vec3 white_cloud = mix(vec3(0.81, 0.91, 0.97), vec3(1.0, 0.99, 0.94), smoothstep(0.61, 0.76, field));
	COLOR = mix(zenith, white_cloud, coverage);
}
