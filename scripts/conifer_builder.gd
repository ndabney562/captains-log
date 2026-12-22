class_name ConiferBuilder
extends RefCounted
## Builds the fir trees around the yard: a bark trunk with rings of branches, each branch a bent card showing
## a bough of real scanned needles (assets/textures/conifer, made by tools/bake_conifer_boughs.py).
## The trees used to be 1 m saplings blown up 3 to 8 times, needles and all, and those looked like paper strips.

const VARIANTS := 4
## Metres of branch in one picture of the atlas, and how it is laid out.
const LENGTH_M := 2.8
const WIDTH_M := 1.4
const COLS := 2
const ROWS := 4
const HEIGHTS: Array[float] = [15.5, 12.5, 17.5, 10.0]
## tree_card.png holds two trees side by side, each this many metres tall and half as wide.
const CARD_M := 18.0
const DIR := "res://assets/textures/conifer/"

static var _meshes: Array[ArrayMesh] = []
static var _longest: Array[float] = []
static var _far: ArrayMesh
static var _count := 0  # corners added to the branch surface so far

static func mesh(variant: int) -> ArrayMesh:
	if _meshes.is_empty():
		for i in VARIANTS:
			_longest.append(0.0)
			_meshes.append(_build(i))
	return _meshes[variant]

static func longest_bough(variant: int) -> float:
	mesh(variant)
	return _longest[variant]

static func _build(variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + variant
	var height := HEIGHTS[variant]
	var out := ArrayMesh.new()
	_add_trunk(out, height)
	_add_boughs(out, height, variant, rng)
	out.surface_set_material(0, _bark())
	out.surface_set_material(1, _needles())
	return out

static func _trunk_radius(height: float, y: float) -> float:
	return height * 0.014 * pow(1.0 - y / height, 0.8) + 0.012 + 0.10 * exp(-y * 2.2)

static func _add_trunk(out: ArrayMesh, height: float) -> void:
	const SIDES := 9
	const RINGS := 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		var y := height * 0.97 * pow(float(r) / RINGS, 1.5)
		var rad := _trunk_radius(height, y)
		for s in SIDES + 1:
			var a := TAU * s / SIDES
			var n := Vector3(cos(a), 0.0, sin(a))
			st.set_normal(n)
			st.set_uv(Vector2(2.0 * s / SIDES, y * 0.5))
			st.add_vertex(n * rad + Vector3(0.0, y - (0.4 if r == 0 else 0.0), 0.0))  # rooted below ground
	for r in RINGS:
		for s in SIDES:
			var a := r * (SIDES + 1) + s
			var b := a + SIDES + 1
			for i: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(i)
	st.generate_tangents()
	st.commit(out)

static func _add_boughs(out: ArrayMesh, height: float, variant: int, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_count = 0
	var base := height * 0.075
	var spread := height * 0.235
	var y := base
	var turn := rng.randf() * TAU
	while y < height * 0.985:
		var up := (y - base) / (height - base)  # 0 at the lowest branch, 1 at the top
		var reach := spread * pow(1.0 - up, 0.82) + 0.30
		var count := int(round(lerpf(8.0, 4.0, up)))
		for i in count:
			turn += TAU / count * rng.randf_range(0.8, 1.2)
			var length := minf(reach * rng.randf_range(0.72, 1.12), LENGTH_M * 1.5)
			if up < 0.12: length *= rng.randf_range(0.6, 1.0)
			# Old low branches hang, young top ones reach for the light.
			var pitch := deg_to_rad(lerpf(-20.0, 42.0, pow(up, 1.3)) + rng.randf_range(-8.0, 8.0))
			_add_bough(st, Vector3(0.0, y + rng.randf_range(-0.16, 0.16), 0.0), turn, pitch, length, up, rng)
			_longest[variant] = maxf(_longest[variant], length)
		turn += 1.1
		y += lerpf(0.46, 0.24, up) * height / 14.0
	# The leader at the very top
	for i in 3:
		_add_bough(st, Vector3(0.0, height * 0.95, 0.0), TAU * i / 3.0, deg_to_rad(80.0), height * 0.055 + 0.2, 1.0, rng)
	st.generate_tangents()
	st.commit(out)

static func _add_bough(st: SurfaceTool, root: Vector3, yaw: float, pitch: float, length: float, up: float, rng: RandomNumberGenerator) -> void:
	const SEGMENTS := 3
	var cell := rng.randi_range(0, COLS * ROWS - 1)
	var u0 := float(cell % COLS) / COLS
	var v0 := float(cell / COLS) / ROWS
	var flip := rng.randf() < 0.5
	# Short branches show only the outer end of the picture, so the needles stay the same size on every branch.
	var u_from := clampf(1.0 - length / LENGTH_M, 0.0, 0.75)
	var half := WIDTH_M * 0.5 * maxf(1.0, length / LENGTH_M)
	var out_dir := Vector3(cos(yaw), 0.0, sin(yaw))
	var side := Vector3(-sin(yaw), 0.0, cos(yaw))
	var fold := deg_to_rad(rng.randf_range(18.0, 44.0))
	var roll := deg_to_rad(rng.randf_range(-16.0, 16.0))
	var first := _count
	for s in SEGMENTS + 1:
		var t := float(s) / SEGMENTS
		# Sags in the middle, tip turned up
		var bend := -0.13 * sin(t * PI) + 0.10 * t * t
		var along := out_dir * (cos(pitch) * length * t) + Vector3.UP * (sin(pitch) * length * t + bend * length)
		for k in 3:
			var e := float(k - 1)
			var drop := absf(e) * tan(fold) * 0.62 + e * sin(roll)
			var p := root + along + side * (e * half * cos(fold)) - Vector3.UP * (drop * half)
			var v := (k * 0.5) if not flip else (1.0 - k * 0.5)
			st.set_uv(Vector2(u0 + (u_from + (1.0 - u_from) * t) / COLS, v0 + v / ROWS))
			# Normals point out of the whole tree, so light wraps around it as one soft shape.
			st.set_normal((out_dir * (0.55 + 0.45 * t) + Vector3.UP * (0.55 + 0.35 * up) + side * e * 0.45).normalized())
			# Little light gets in near the trunk and low down.
			var lit := lerpf(0.34, 1.0, pow(t, 0.8)) * lerpf(0.78, 1.0, up)
			st.set_color(Color(lit, lit, lit, t * lerpf(0.6, 1.0, up)))
			st.add_vertex(p)
	for s in SEGMENTS:
		for k in 2:
			var a := first + s * 3 + k
			for i: int in [a, a + 3, a + 1, a + 1, a + 3, a + 4]:
				st.add_index(i)
	_count += (SEGMENTS + 1) * 3

## Two crossed pictures of the first three trees, for woods seen from far away.
static func far_mesh() -> ArrayMesh:
	if _far != null:
		return _far
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for card in 2:
		var side := Vector3.RIGHT.rotated(Vector3.UP, card * PI * 0.5) * CARD_M * 0.25
		for q in 4:
			var x := float(q % 2)
			var y := float(q / 2)
			st.set_uv(Vector2((card + x) * 0.5, 1.0 - y))
			st.set_normal((side.normalized() * (x * 2.0 - 1.0) * 0.6 + Vector3.UP).normalized())
			# A card has no branches to shade it, so the shade between trees is painted: dark at the foot.
			var lit := lerpf(0.16, 0.62, y)
			st.set_color(Color(lit, lit, lit, 0.0))
			st.add_vertex(side * (x * 2.0 - 1.0) + Vector3(0.0, y * CARD_M, 0.0))
		for i: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(n + i)
		n += 4
	st.generate_tangents()
	_far = st.commit()
	var m := _needles()
	m.set_shader_parameter("bough_albedo", load(DIR + "tree_card.png"))
	m.set_shader_parameter("bough_normal", null)
	_far.surface_set_material(0, m)
	return _far

static func _needles() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/conifer_bough.gdshader")
	m.set_shader_parameter("bough_albedo", load(DIR + "bough_albedo.png"))
	m.set_shader_parameter("bough_normal", load(DIR + "bough_normal.png"))
	return m

static func _bark() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + "bark_albedo.jpg")
	m.normal_enabled = true
	m.normal_texture = load(DIR + "bark_normal.jpg")
	m.roughness = 0.95
	return m
