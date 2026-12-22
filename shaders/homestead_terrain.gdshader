shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// v0.7.0 Sunlit PNW Meadow & Golden-Hour Homestead Terrain Splat Shader
// Lifted vibrant meadow greens, warm golden dirt path, and sky-catching mud puddle
// tuned to look rich and crisp on BOTH WebGL2 (gl_compatibility) and Forward+ Metal.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough  : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_rough  : filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_rough  : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float grass_uv_scale = 0.24;
uniform vec3 grass_green = vec3(0.66, 1.05, 0.44);
uniform float grass_green_mix = 0.72;
// Middle x, middle z and half width of the yard. The woods begin outside it.
uniform vec3 yard = vec3(0.0, -20.0, 68.0);
uniform float dirt_uv_scale  = 0.34;
uniform float mud_uv_scale   = 0.45;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec2 puddle_center = vec2(0.65, -36.8);
uniform float puddle_radius = 1.95;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float n_macro = fbm(wp * 0.12);
	float n_edge  = fbm(wp * 0.55) - 0.5;

	float path_x = sin((wp.y + 4.0) * 0.16) * 1.45;
	float z_mask = smoothstep(-0.5, -3.5, wp.y) * smoothstep(-42.5, -39.0, wp.y);
	float dist_to_path = abs(wp.x - path_x) + n_edge * 0.85;
	float trail_mask = (1.0 - smoothstep(1.15, 2.35, dist_to_path)) * z_mask;

	float outhouse_pad = 1.0 - smoothstep(1.8, 3.6, length(wp - vec2(0.0, -39.2)) + n_edge * 0.7);
	float porch_pad = 1.0 - smoothstep(3.2, 5.8, length(wp - vec2(0.0, -2.2)) + n_edge * 0.8);
	trail_mask = clamp(max(trail_mask, max(outhouse_pad * 0.85, porch_pad * 0.7)), 0.0, 1.0);

	float d_mud = length(wp - puddle_center) + n_edge * 0.45;
	float mud_mask = 1.0 - smoothstep(puddle_radius * 0.55, puddle_radius * 1.15, d_mud);

	// Lush sunlit PNW meadow tint (eliminates muddy dark WebGL2 look)
	vec2 g_uv1 = wp * grass_uv_scale;
	vec2 g_uv2 = wp * (grass_uv_scale * 0.37) + vec2(0.41, 0.73);
	vec3 g_raw = mix(texture(grass_albedo, g_uv1).rgb, texture(grass_albedo, g_uv2).rgb, 0.38);
	float g_lum = dot(g_raw, vec3(0.3, 0.6, 0.1));
	// Greener in the hollows, a little drier in patches
	float g_mix = grass_green_mix * mix(1.12, 0.80, smoothstep(0.42, 0.68, n_macro));
	vec3 g_alb = mix(g_raw, grass_green * g_lum, g_mix) * mix(0.66, 0.94, n_macro);
	// Shady forest floor under the trees on the hills
	vec2 off = max(abs(wp - yard.xy) - vec2(yard.z - 14.0), 0.0);
	g_alb = mix(g_alb, g_alb * vec3(0.36, 0.44, 0.40), smoothstep(0.0, 26.0, length(off)));
	vec3 g_nrm = texture(grass_normal, g_uv1).rgb;
	float g_rgh = texture(grass_rough, g_uv1).r;

	// Warm golden-ochre homestead dirt path
	vec2 d_uv = wp * dirt_uv_scale;
	vec3 d_alb = texture(dirt_albedo, d_uv).rgb * vec3(0.96, 0.86, 0.72) * mix(0.92, 1.14, n_macro);
	vec3 d_nrm = texture(dirt_normal, d_uv).rgb;
	float d_rgh = texture(dirt_rough, d_uv).r;

	vec2 m_uv = wp * mud_uv_scale;
	vec3 m_alb = texture(mud_albedo, m_uv).rgb * vec3(0.75, 0.68, 0.60);
	vec3 m_nrm = texture(mud_normal, m_uv).rgb;
	float m_rgh = texture(mud_rough, m_uv).r;

	vec3 alb = mix(g_alb, d_alb, trail_mask);
	vec3 nrm = mix(g_nrm, d_nrm, trail_mask);
	float rgh = mix(g_rgh, d_rgh, trail_mask);

	alb = mix(alb, m_alb, mud_mask);
	nrm = mix(nrm, mix(m_nrm, vec3(0.5, 0.5, 1.0), 0.72), mud_mask);
	rgh = mix(rgh, 0.08, mud_mask);
	float spec = mix(0.32, 0.85, mud_mask);

	alb *= mix(1.0, 0.78, rain_wetness);
	rgh = mix(rgh, min(rgh * 0.42, 0.24), rain_wetness);
	spec = mix(spec, 0.75, rain_wetness);

	ALBEDO = alb;
	NORMAL_MAP = nrm;
	NORMAL_MAP_DEPTH = mix(0.45, 0.30, mud_mask);  // stronger bumps speckle under this low sun
	ROUGHNESS = clamp(rgh, 0.08, 0.96);
	SPECULAR = spec;
	METALLIC = mud_mask * 0.14;
}
