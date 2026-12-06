shader_type spatial;

uniform vec4 fabric_color : source_color = vec4(0.18, 0.18, 0.16, 1.0);

void fragment() {
	vec2 threads = UV * vec2(90.0, 150.0);
	vec2 screen_width = fwidth(threads);
	float weave_visibility = 1.0 - smoothstep(0.15, 0.8, max(screen_width.x, screen_width.y));
	float weave = sin(threads.x * TAU) * sin(threads.y * TAU) * weave_visibility;
	float fold = sin(UV.y * 53.0 + sin(UV.x * TAU * 2.0) * 1.7);
	float crease = pow(max(fold, 0.0), 5.0);
	ALBEDO = fabric_color.rgb * (0.93 + 0.14 * weave - 0.27 * crease);
	ROUGHNESS = 0.91;
	SPECULAR = 0.27;
	NORMAL_MAP = vec3(0.5, 0.5 + 0.10 * fold + 0.025 * weave, 1.0);
	NORMAL_MAP_DEPTH = 0.62;
}
