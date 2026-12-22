class_name SoftPuff
extends RefCounted
## Smoke and dust: soft round puffs that always face the camera, swell and fade out.

static func apply(particles: GPUParticles3D, size: float, color: Color) -> void:
	var fall_off := Gradient.new()
	fall_off.set_color(0, Color.WHITE)
	fall_off.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	fall_off.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var disc := GradientTexture2D.new()
	disc.gradient = fall_off
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.albedo_texture = disc
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA  # never a grey wall in front of the camera
	mat.distance_fade_min_distance = 0.3
	mat.distance_fade_max_distance = 1.5

	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = mat
	particles.draw_pass_1 = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var life := Gradient.new()
	life.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	life.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	life.add_point(0.15, Color.WHITE)
	var ramp := GradientTexture1D.new()
	ramp.gradient = life
	(particles.process_material as ParticleProcessMaterial).color_ramp = ramp
