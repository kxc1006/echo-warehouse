shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_tint : source_color = vec4(0.42, 0.43, 0.40, 1.0);
uniform float surface_kind = 0.0;
varying vec3 surface_position;

float hash_cell(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1097, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float cloudy(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 s = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash_cell(i), hash_cell(i + vec3(1, 0, 0)), s.x), mix(hash_cell(i + vec3(0, 1, 0)), hash_cell(i + vec3(1, 1, 0)), s.x), s.y);
	float b = mix(mix(hash_cell(i + vec3(0, 0, 1)), hash_cell(i + vec3(1, 0, 1)), s.x), mix(hash_cell(i + vec3(0, 1, 1)), hash_cell(i + vec3(1, 1, 1)), s.x), s.y);
	return mix(a, b, s.z);
}

void vertex() {
	surface_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = surface_position;
	float worn = cloudy(p * vec3(1.45, 4.1, 1.45));
	float grain = hash_cell(floor(p * 80.0));
	vec3 surface_color = base_tint.rgb * (0.83 + 0.29 * worn + 0.072 * grain);
	if (surface_kind > 1.5) {
		vec2 slab = abs(fract(p.xz / vec2(3.2, 3.6) + 0.5) - 0.5);
		float seam = smoothstep(0.489, 0.499, max(slab.x, slab.y));
		surface_color *= 1.0 - seam * 0.25;
	} else if (surface_kind > 0.5) {
		float height = mod(p.y, 3.1);
		float band = (1.0 - smoothstep(0.77, 0.8, height)) * 0.43;
		surface_color = mix(surface_color, surface_color * vec3(0.62, 0.77, 0.64), band);
	} else {
		float edge = smoothstep(0.64, 0.98, worn * 0.84 + grain * 0.16);
		surface_color = mix(surface_color, vec3(0.34, 0.26, 0.16), edge * 0.19);
	}
	ALBEDO = surface_color;
	ROUGHNESS = 0.72 + worn * 0.23;
	SPECULAR = 0.24;
}
