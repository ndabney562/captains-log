shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Boughs of real needles on bent cards. COLOR.rgb is how much light reaches this part of the tree,
// COLOR.a is how far it moves in the wind.
uniform sampler2D bough_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bough_normal : hint_normal, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.55, 1.75, 1.45);
uniform vec3 glow_through : source_color = vec3(0.30, 0.40, 0.12);

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.1 + at.x * 0.21 + at.z * 0.17) * 0.6 + sin(TIME * 2.7 + at.x * 0.9 + at.y * 0.7) * 0.4;
	VERTEX.xz += vec2(0.8, 0.45) * gust * COLOR.a * 0.09;
	VERTEX.y += gust * COLOR.a * 0.04;
}

void fragment() {
	vec4 t = texture(bough_albedo, UV);
	ALPHA = t.a;  // the import keeps needle coverage in the smaller mipmaps, so far trees stay full
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = t.rgb * tint * COLOR.rgb;
	NORMAL_MAP = texture(bough_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	// Card backs are lit like fronts: the normals already point out of the tree.
	if (!FRONT_FACING) NORMAL = -NORMAL;
	BACKLIGHT = glow_through * COLOR.rgb * 0.8;
	ROUGHNESS = 0.9;
}
