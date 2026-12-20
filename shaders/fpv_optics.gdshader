shader_type canvas_item;

// Crisp Cinematic FPV Optics Shader (Godot 4 Forward+)
// Subtle optical barrel curvature, mild edge CA, dynamic RF static near metal shed, optional NVG.

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float barrel_power : hint_range(0.0, 0.15) = 0.028;
uniform float chroma_offset : hint_range(0.0, 0.006) = 0.0012;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.28;
uniform float grain_amount : hint_range(0.0, 0.08) = 0.012;
uniform float static_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float nvg_amount : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 barrel_distort(vec2 uv, float k) {
	vec2 c = uv - 0.5;
	return 0.5 + c * (1.0 + k * dot(c, c));
}

void fragment() {
	vec2 uv = barrel_distort(SCREEN_UV, barrel_power);
	if (static_intensity > 0.05) {
		float band = step(0.92, hash(vec2(floor(uv.y * 90.0), floor(TIME * 24.0))));
		uv.x += (hash(vec2(TIME, uv.y)) - 0.5) * 0.035 * static_intensity * band;
	}
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		vec2 dir = uv - 0.5;
		float ca = chroma_offset * (1.0 + static_intensity * 2.5);
		float r = texture(screen_texture, uv + dir * ca).r;
		float g = texture(screen_texture, uv).g;
		float b = texture(screen_texture, uv - dir * ca).b;
		vec3 col = vec3(r, g, b);

		float n = hash(uv * 640.0 + vec2(TIME * 37.0, TIME * 19.0)) - 0.5;
		col += n * (grain_amount + static_intensity * 0.34);

		if (nvg_amount > 0.01) {
			float lum = dot(col, vec3(0.299, 0.587, 0.114));
			vec3 nvg = vec3(0.10, 1.0, 0.36) * pow(clamp(lum * 2.1, 0.0, 1.0), 0.8);
			col = mix(col, nvg, nvg_amount);
		}

		float dist = length(dir) * 1.42;
		float vig = smoothstep(1.18, 0.48, dist);
		col *= mix(1.0 - vignette_strength, 1.0, vig);
		COLOR = vec4(col, 1.0);
	}
}
