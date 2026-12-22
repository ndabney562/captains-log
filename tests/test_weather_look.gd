extends SceneTree
## Guards the yard's light: the sky stays visible by day, the picture is not boosted after tone mapping,
## and every weather goes back to exactly the same daylight.

var _passed := 0
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if ok: _passed += 1
	else: _failed += 1

func snapshot(env: Environment, sun: DirectionalLight3D) -> Array:
	return [env.tonemap_exposure, env.fog_light_color, env.fog_light_energy, env.fog_density, env.fog_sky_affect,
		env.fog_aerial_perspective, sun.light_color, sun.light_energy]

func _init() -> void:
	const PATH := "res://scripts/weather_look.gd"
	if not ResourceLoader.exists(PATH):
		check(false, "scripts/weather_look.gd exists")
	else:
		var look: GDScript = load(PATH)
		var env := Environment.new()
		var sun := DirectionalLight3D.new()
		look.apply(env, sun, 0)
		var day := snapshot(env, sun)
		check(env.fog_sky_affect <= 0.2, "day fog leaves the blue sky visible")
		check(exp(-env.fog_density * 250.0) >= 0.55, "hills 250 m away keep most of their own color by day")
		check(env.tonemap_exposure * sun.light_energy <= 1.5, "day sun and exposure do not burn out white surfaces")
		look.apply(env, sun, 1)
		check(env.fog_sky_affect >= 0.8, "rain hides the blue sky")
		look.apply(env, sun, 2)
		check(env.fog_sky_affect >= 0.8 and sun.light_energy < 1.0, "night hides the day sky and dims the sun")
		look.apply(env, sun, 0)
		check(snapshot(env, sun) == day, "clear weather returns to the same daylight")
		sun.light_energy = 9.0
		look.apply(null, sun, 0)
		check(is_equal_approx(sun.light_energy, day[7]), "the sun is set even when the scene has no environment")
		sun.free()
	for file in ["res://scripts/mission_director.gd", "res://scripts/homestead_world_builder.gd"]:
		var code := FileAccess.get_file_as_string(file)
		check(code.contains("WeatherLook.apply("), "%s uses the shared look" % file.get_file())
		check(not code.contains("tonemap_exposure"), "%s keeps no light values of its own" % file.get_file())
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
