class_name WeatherLook
extends RefCounted
## The one place that sets the yard's sun, exposure and fog for each weather.
## fog_sky is how much the fog covers the sky: low by day so the blue shows, full in rain and at night.

const LOOKS := [
	{ # Clear golden afternoon
		"sun_color": Color(1.0, 0.86, 0.64), "sun": 1.7, "exposure": 0.80,
		"fog_color": Color(0.94, 0.78, 0.58), "fog_energy": 0.7, "fog_density": 0.0021, "fog_sky": 0.15,
	},
	{ # Rain
		"sun_color": Color(0.76, 0.84, 0.94), "sun": 0.9, "exposure": 0.78,
		"fog_color": Color(0.58, 0.66, 0.74), "fog_energy": 0.7, "fog_density": 0.012, "fog_sky": 0.95,
	},
	{ # Night
		"sun_color": Color(0.54, 0.68, 0.92), "sun": 0.52, "exposure": 0.78,
		"fog_color": Color(0.14, 0.20, 0.30), "fog_energy": 0.7, "fog_density": 0.010, "fog_sky": 0.95,
	},
]

static func apply(env: Environment, sun: DirectionalLight3D, weather_idx: int) -> void:
	var look: Dictionary = LOOKS[clampi(weather_idx, 0, LOOKS.size() - 1)]
	sun.light_color = look.sun_color
	sun.light_energy = look.sun
	if env == null:
		return
	env.tonemap_exposure = look.exposure
	env.fog_light_color = look.fog_color
	env.fog_light_energy = look.fog_energy
	env.fog_density = look.fog_density
	env.fog_sky_affect = look.fog_sky
	env.fog_aerial_perspective = 0.3
