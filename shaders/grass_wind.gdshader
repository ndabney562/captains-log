shader_type spatial;
render_mode cull_disabled;

uniform vec3 tip_color : source_color = vec3(0.36, 0.48, 0.20);
uniform vec3 base_color : source_color = vec3(0.14, 0.21, 0.09);
uniform float wind_strength = 0.22;
uniform vec2 wind_dir = vec2(0.85, 0.35);

varying float v_height;

void vertex() {
	v_height = clamp(VERTEX.y / 0.38, 0.0, 1.0);
	vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float wave = sin(TIME * 2.4 + world_pos.x * 0.45 + world_pos.z * 0.38) * 0.65
	           + sin(TIME * 4.1 + world_pos.x * 1.1) * 0.35;
	float bend = v_height * v_height * wind_strength * (0.5 + wave * 0.5);
	VERTEX.x += wind_dir.x * bend;
	VERTEX.z += wind_dir.y * bend;
}

void fragment() {
	ALBEDO = mix(base_color, tip_color, v_height);
	ROUGHNESS = 0.86;
	SPECULAR = 0.15;
}
