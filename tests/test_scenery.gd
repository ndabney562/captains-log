extends SceneTree
## Guards the woods around the yard: conifers with real-size needles that stand on the ground,
## and wooded hills in every direction, so the world never ends at a bare edge.

var _passed := 0
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if ok: _passed += 1
	else: _failed += 1

func _init() -> void:
	const BUILDER := "res://scripts/conifer_builder.gd"
	if not ResourceLoader.exists(BUILDER):
		check(false, "scripts/conifer_builder.gd exists")
		_done()
		return
	var conifers: GDScript = load(BUILDER)
	for i: int in conifers.VARIANTS:
		var mesh: ArrayMesh = conifers.mesh(i)
		var n := mesh.get_faces().size() / 3
		var size := mesh.get_aabb().size
		check(n > 800 and n <= 4500, "tree %d: %d triangles (budget 4500)" % [i, n])
		check(size.y >= 9.0 and size.y <= 20.0, "tree %d is %.1f m tall" % [i, size.y])
		check(maxf(size.x, size.z) < size.y * 0.65, "tree %d is taller than wide: %s" % [i, size])
		check(mesh == conifers.mesh(i), "tree %d is built once and shared" % i)
		# The atlas shows LENGTH_M of real branch. Stretching it is what made the needles look like paper strips.
		check(conifers.longest_bough(i) <= conifers.LENGTH_M * 1.6, "tree %d keeps its needles near real size" % i)

	var world: GDScript = load("res://scripts/homestead_world_builder.gd")
	var trees: Array = world.conifer_spots()
	check(trees.size() >= 90, "%d trees stand around the yard" % trees.size())
	var bad_ground := 0
	var in_the_way := 0
	for t: Transform3D in trees:
		var p := t.origin
		if absf(p.y - world.get_terrain_height(p.x, p.z)) > 0.5: bad_ground += 1
		if p.z > -43.0 and p.z < 10.0 and absf(p.x - sin((p.z + 4.0) * 0.16) * 1.45) < 4.0: in_the_way += 1
	check(bad_ground == 0, "every tree stands on the ground (%d do not)" % bad_ground)
	check(in_the_way == 0, "no tree blocks the trail (%d do)" % in_the_way)

	# The evening sun is low, so a tall tree on its side of the yard would keep the grill and trail in the dark.
	var sun_side := Vector2(sin(deg_to_rad(42.0)), cos(deg_to_rad(42.0)))
	var shaded := 0
	var points := 0
	for gx in range(-6, 7, 2):
		for gz in range(-38, -5, 2):
			points += 1
			for i in trees.size():
				var to := Vector2(trees[i].origin.x - gx, trees[i].origin.z - gz)
				var along := to.dot(sun_side)
				var tall: float = conifers.HEIGHTS[i % conifers.VARIANTS] * trees[i].basis.y.length()
				if along > 0.0 and along * tan(deg_to_rad(24.0)) < tall * 0.8 and absf(to.cross(sun_side)) < tall * 0.12:
					shaded += 1
					break
	check(shaded < points * 0.20, "the yard stays sunny (%d of %d spots in tree shade)" % [shaded, points])

	# From up in the drone, looking any way, wooded hills must rise above eye level.
	var lowest := 90.0
	for eye: Vector3 in [Vector3(0, 9, -12), Vector3(20, 14, -40), Vector3(-25, 14, 10)]:
		for step in 72:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
			var top := -90.0
			for d in range(60, 420, 6):
				var g := eye + dir * d
				if Vector2(g.x, g.z + 20.0).length() > world.HILLS_END_M: break
				top = maxf(top, rad_to_deg(atan2(world.get_terrain_height(g.x, g.z) - eye.y, d)))
			lowest = minf(lowest, top)
	check(lowest >= 3.0, "hills fill the horizon all round (lowest %.1f degrees)" % lowest)

	# The hills carry on from the yard's ground with no step or gap.
	var worst := 0.0
	for i in 200:
		var s := -68.0 + 136.0 * i / 199.0
		for e: Array in [[s, -88.0, 0.0, -1.0], [s, 48.0, 0.0, 1.0], [-68.0, s - 20.0, -1.0, 0.0], [68.0, s - 20.0, 1.0, 0.0]]:
			worst = maxf(worst, absf(world.get_terrain_height(e[0] + e[2] * 0.1, e[1] + e[3] * 0.1) - world.get_terrain_height(e[0], e[1])))
	check(worst < 0.15, "hills join the yard smoothly (biggest step %.2f m)" % worst)
	check(is_equal_approx(world.hill_rise(0.0, -20.0), 0.0) and is_equal_approx(world.hill_rise(67.0, 47.0), 0.0), "the yard itself keeps its shape")

	# Grass has to stay green in the evening sun, which is orange and used to turn it yellow.
	var constants := world.get_script_constant_map()
	check(constants.has("GRASS_GREEN"), "the grass color is set in one place")
	if constants.has("GRASS_GREEN"):
		var im := (load("res://assets/textures/forest_ground/albedo.jpg") as Texture2D).get_image()
		if im.is_compressed(): im.decompress()
		im.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		var raw := im.get_pixel(0, 0).srgb_to_linear()
		var sun := DirectionalLight3D.new()
		load("res://scripts/weather_look.gd").apply(Environment.new(), sun, 0)
		var lum := raw.r * 0.3 + raw.g * 0.6 + raw.b * 0.1
		var seen: Color = raw.lerp(constants.GRASS_GREEN * lum, constants.GRASS_GREEN_MIX) * sun.light_color.srgb_to_linear()
		# Judged by eye on screenshots: 0.56 was the old yellow, 0.70 still leaned yellow in full sun, and 0.94 was neon.
		var ratio := seen.g / seen.r
		check(ratio > 0.76 and ratio < 0.88, "sunlit grass is green, not yellow or neon (%.2f)" % ratio)
		sun.free()
	_done()

func _done() -> void:
	print("Scenery: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
