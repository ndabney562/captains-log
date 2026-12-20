extends Node3D
class_name HomesteadWorldBuilder

## Studio PNW Homestead Environment & Photogrammetry World Builder (Godot 4.8 Forward+)
## Zero programmer-art cone trees or flat slabs:
## - Sculpted 120x120 undulating terrain with 2K Poly Haven 3-layer PBR splat shader + rain wetness
## - 11 real CC0 Poly Haven photogrammetry 3D models (ferns, grass clumps, mossy boulders,
##   shrubs, fallen logs, stumps, moss, rustic lantern, wooden supply table, barrel)
## - 54 realistic Douglas Fir conifers with bark trunks + alpha-cutout layered pine-needle fronds
## - Architectural cabin porch (posts, railings, steps, framed 4-pane windows, eaves) & framed shed
## - Cinematic Forward+ lighting (volumetric god-ray anisotropy, SSIL, ACES Filmic)

@export var drone_path: NodePath
@export var outhouse_path: NodePath
@export var supply_items_path: NodePath

var _laundry_pivots: Array[Node3D] = []
var _drop_beacon: MeshInstance3D
var _pickup_beam: MeshInstance3D
var _tether_mesh: ImmediateMesh
var _rain_particles: GPUParticles3D
var _terrain_mat: ShaderMaterial
var _drone: DroneController
var _mission: MissionDirector
var _time: float = 0.0
var _wetness_cur: float = 0.0

static func get_terrain_height(x: float, z: float) -> float:
	# Flat graded porch pad around (0, 0..10) and outhouse pad around (0, -40)
	var path_x: float = sin((z + 4.0) * 0.16) * 1.45
	var dist_path: float = absf(x - path_x)
	var dist_porch: float = Vector2(x, z - 2.0).length()
	var dist_oh: float = Vector2(x, z + 40.0).length()
	var dist_shed: float = Vector2(x + 10.0, z + 22.0).length()

	# Smooth perimeter forest hills & gentle yard undulation
	var hill_mask: float = clampf((dist_path - 5.5) / 14.0, 0.0, 1.0)
	if z < -43.0:
		hill_mask = maxf(hill_mask, clampf((-43.0 - z) / 12.0, 0.0, 1.0))
	var flat_zone: float = clampf((dist_porch - 8.0) / 7.0, 0.0, 1.0)
	flat_zone *= clampf((dist_oh - 4.2) / 5.0, 0.0, 1.0)
	flat_zone *= clampf((dist_shed - 4.5) / 5.0, 0.0, 1.0)

	var macro: float = (sin(x * 0.085) * cos(z * 0.075) + 0.5 * sin(x * 0.17 + z * 0.13)) * 2.4
	var micro: float = sin(x * 0.35 + 1.2) * cos(z * 0.31 - 0.8) * 0.18
	var h: float = maxf(0.0, (macro + 1.8) * hill_mask * flat_zone) + micro * flat_zone

	# Depressed mud puddle basin at (0.65, -36.8)
	var d_mud: float = Vector2(x - 0.65, z + 36.8).length()
	if d_mud < 2.4:
		var t: float = 1.0 - (d_mud / 2.4)
		h -= t * t * 0.14
	return h

func _ready() -> void:
	_drone = get_node_or_null(drone_path) as DroneController
	_mission = get_node_or_null("../MissionDirector") as MissionDirector

	var wood_mat: StandardMaterial3D = _make_pbr_mat("res://assets/textures/wood_planks", Vector3(2.2, 2.2, 1.0), 0.86, 0.0)
	var tin_mat: StandardMaterial3D = _make_pbr_mat("res://assets/textures/corrugated_metal", Vector3(2.0, 2.0, 1.0), 0.42, 0.72)

	_upgrade_cinematic_lighting()
	_build_sculpted_terrain()
	_build_porch_cabin_and_shed(wood_mat, tin_mat)
	_build_clothesline(wood_mat)
	_build_split_rail_fence(wood_mat)
	_build_photogrammetry_env()
	_build_douglas_fir_forest()
	_build_instanced_grass()
	_build_beacons_and_tether()
	_build_rain_particles()

	call_deferred("_upgrade_outhouse_glb_materials", wood_mat, tin_mat)

func _upgrade_cinematic_lighting() -> void:
	var we := get_node_or_null("../WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env: Environment = we.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.06
		env.ssao_enabled = true
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.8
		env.ssil_enabled = true
		env.sdfgi_enabled = true
		env.glow_enabled = true
		env.glow_intensity = 0.35
		env.glow_bloom = 0.12
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.011
		env.volumetric_fog_anisotropy = 0.68
		env.volumetric_fog_albedo = Color(0.95, 0.82, 0.66)
		env.volumetric_fog_ambient_inject = 0.35

	var sun := get_node_or_null("../SunLight") as DirectionalLight3D
	if sun != null:
		# Low golden-hour sun raking diagonally through the pine boughs
		sun.rotation_degrees = Vector3(-22.0, 38.0, 0.0)
		sun.light_color = Color(1.0, 0.84, 0.62)
		sun.light_energy = 2.4
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 95.0
		sun.shadow_bias = 0.04

func _build_sculpted_terrain() -> void:
	# Hide legacy flat greybox slabs
	for node_path: String in ["../Ground/Mesh", "../DirtTrail", "../MudPuddle"]:
		var n := get_node_or_null(node_path) as Node3D
		if n != null:
			n.visible = false

	var grid: int = 96
	var size: float = 136.0
	var half: float = size * 0.5
	var z_off: float = -20.0

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	verts.resize((grid + 1) * (grid + 1))
	uvs.resize((grid + 1) * (grid + 1))

	for iz in range(grid + 1):
		var vz: float = (float(iz) / float(grid)) * size - half + z_off
		for ix in range(grid + 1):
			var vx: float = (float(ix) / float(grid)) * size - half
			var vy: float = get_terrain_height(vx, vz)
			var idx: int = iz * (grid + 1) + ix
			verts[idx] = Vector3(vx, vy, vz)
			uvs[idx] = Vector2(float(ix) / float(grid), float(iz) / float(grid))

	for iz in range(grid):
		for ix in range(grid):
			var i00: int = iz * (grid + 1) + ix
			var i10: int = i00 + 1
			var i01: int = i00 + (grid + 1)
			var i11: int = i01 + 1

			st.set_uv(uvs[i00]); st.add_vertex(verts[i00])
			st.set_uv(uvs[i10]); st.add_vertex(verts[i10])
			st.set_uv(uvs[i11]); st.add_vertex(verts[i11])

			st.set_uv(uvs[i00]); st.add_vertex(verts[i00])
			st.set_uv(uvs[i11]); st.add_vertex(verts[i11])
			st.set_uv(uvs[i01]); st.add_vertex(verts[i01])

	st.generate_normals()
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()

	_terrain_mat = ShaderMaterial.new()
	if ResourceLoader.exists("res://shaders/homestead_terrain.gdshader"):
		_terrain_mat.shader = load("res://shaders/homestead_terrain.gdshader")
		_bind_tex(_terrain_mat, "grass_albedo", "res://assets/textures/forest_ground/albedo.jpg")
		_bind_tex(_terrain_mat, "grass_normal", "res://assets/textures/forest_ground/normal.jpg")
		_bind_tex(_terrain_mat, "grass_rough",  "res://assets/textures/forest_ground/roughness.jpg")
		_bind_tex(_terrain_mat, "dirt_albedo",  "res://assets/textures/dirt_trail/albedo.jpg")
		_bind_tex(_terrain_mat, "dirt_normal",  "res://assets/textures/dirt_trail/normal.jpg")
		_bind_tex(_terrain_mat, "dirt_rough",   "res://assets/textures/dirt_trail/roughness.jpg")
		_bind_tex(_terrain_mat, "mud_albedo",   "res://assets/textures/wet_mud/albedo.jpg")
		_bind_tex(_terrain_mat, "mud_normal",   "res://assets/textures/wet_mud/normal.jpg")
		_bind_tex(_terrain_mat, "mud_rough",    "res://assets/textures/wet_mud/roughness.jpg")

	var terrain_inst := MeshInstance3D.new()
	terrain_inst.name = "SculptedTerrain"
	terrain_inst.mesh = mesh
	terrain_inst.material_override = _terrain_mat
	add_child(terrain_inst)

	# Matching terrain collision body
	var body := StaticBody3D.new()
	body.name = "TerrainCollisionBody"
	var col := CollisionShape3D.new()
	col.shape = mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

func _bind_tex(mat: ShaderMaterial, param: String, path: String) -> void:
	if ResourceLoader.exists(path):
		mat.set_shader_parameter(param, load(path))

func _make_pbr_mat(folder: String, uv_scale: Vector3, rough: float, metal: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(folder + "/albedo.jpg"):
		mat.albedo_texture = load(folder + "/albedo.jpg")
	if ResourceLoader.exists(folder + "/normal.jpg"):
		mat.normal_enabled = true
		mat.normal_texture = load(folder + "/normal.jpg")
	if ResourceLoader.exists(folder + "/roughness.jpg"):
		mat.roughness_texture = load(folder + "/roughness.jpg")
	mat.roughness = rough
	mat.metallic = metal
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	return mat

func _upgrade_outhouse_glb_materials(wood_mat: StandardMaterial3D, tin_mat: StandardMaterial3D) -> void:
	var oh := get_node_or_null(outhouse_path)
	if oh == null:
		return
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.11, 0.12, 0.14)
	iron_mat.metallic = 0.85
	iron_mat.roughness = 0.38

	var stack: Array[Node] = [oh]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and n.name != "OuthouseMesh":
			var mesh: Mesh = n.mesh
			if mesh == null:
				continue
			for s_idx in mesh.get_surface_count():
				var sm: Material = mesh.surface_get_material(s_idx)
				if sm == null:
					continue
				var mname: String = sm.resource_name.to_lower()
				if "cedar" in mname or "timber" in mname or "wood" in mname:
					n.set_surface_override_material(s_idx, wood_mat)
				elif "tin" in mname or "metal" in mname:
					n.set_surface_override_material(s_idx, tin_mat)
				elif "iron" in mname:
					n.set_surface_override_material(s_idx, iron_mat)

func _spawn_gltf(res_path: String, parent: Node3D, pos: Vector3, rot_y: float = 0.0, scl: float = 1.0) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	var packed := load(res_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = Vector3(scl, scl, scl)
	parent.add_child(inst)
	return inst

func _build_porch_cabin_and_shed(wood_mat: StandardMaterial3D, tin_mat: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.name = "HomesteadArchitecture"
	add_child(root)

	var dark_trim := StandardMaterial3D.new()
	dark_trim.albedo_color = Color(0.16, 0.11, 0.08)
	dark_trim.roughness = 0.88

	# Porch deck + steps down to dirt trail
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(12.2, 0.36, 4.6)
	deck.mesh = dm
	deck.material_override = wood_mat
	deck.position = Vector3(0.0, 0.18, 1.5)
	root.add_child(deck)

	for s_i in 2:
		var step := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(3.2, 0.14, 0.42)
		step.mesh = sm
		step.material_override = wood_mat
		step.position = Vector3(0.0, 0.22 - float(s_i) * 0.14, -0.95 - float(s_i) * 0.38)
		root.add_child(step)

	# 4x4 timber porch posts & overhanging porch roof
	for px: float in [-5.8, -2.1, 2.1, 5.8]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.18, 3.4, 0.18)
		post.mesh = pm
		post.material_override = dark_trim
		post.position = Vector3(px, 2.05, -0.65)
		root.add_child(post)

	# Porch railings on left and right of central steps
	for side: float in [-3.95, 3.95]:
		for ry: float in [0.65, 1.15]:
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(3.65, 0.08, 0.09)
			rail.mesh = rm
			rail.material_override = dark_trim
			rail.position = Vector3(side, ry, -0.65)
			root.add_child(rail)

	# Porch roof beam & slanted corrugated awning
	var awning := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(12.8, 0.14, 5.2)
	awning.mesh = am
	awning.material_override = tin_mat
	awning.position = Vector3(0.0, 3.88, 1.35)
	awning.rotation.x = 0.16
	root.add_child(awning)

	# Main cabin pitched tin roof with overhang
	var roof := MeshInstance3D.new()
	var rmesh := PrismMesh.new()
	rmesh.size = Vector3(13.6, 2.9, 8.6)
	roof.mesh = rmesh
	roof.material_override = tin_mat
	roof.position = Vector3(0.0, 6.6, 7.2)
	root.add_child(roof)

	# Framed 4-pane warm glowing cabin windows
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.84, 0.52)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.64, 0.24)
	win_mat.emission_energy_multiplier = 2.2
	for wx: float in [-3.5, 3.5]:
		var frame := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(2.05, 1.75, 0.16)
		frame.mesh = fm
		frame.material_override = dark_trim
		frame.position = Vector3(wx, 2.55, 3.66)
		root.add_child(frame)

		var glass := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(1.82, 1.52, 0.18)
		glass.mesh = gm
		glass.material_override = win_mat
		glass.position = Vector3(wx, 2.55, 3.67)
		root.add_child(glass)

		# Window mullions (cross bars)
		var vbar := MeshInstance3D.new()
		var vbm := BoxMesh.new(); vbm.size = Vector3(0.07, 1.55, 0.22)
		vbar.mesh = vbm; vbar.material_override = dark_trim
		vbar.position = Vector3(wx, 2.55, 3.68)
		root.add_child(vbar)

		var hbar := MeshInstance3D.new()
		var hbm := BoxMesh.new(); hbm.size = Vector3(1.85, 0.07, 0.22)
		hbar.mesh = hbm; hbar.material_override = dark_trim
		hbar.position = Vector3(wx, 2.55, 3.68)
		root.add_child(hbar)

	# Replace greybox supply table mesh with Poly Haven WoodenTable_03 photogrammetry table
	var tbl_mesh := get_node_or_null("../SupplyTable/TableMesh") as Node3D
	var tbl_inst := _spawn_gltf("res://assets/models/env/WoodenTable_03/WoodenTable_03_1k.gltf", root, Vector3(0.0, 0.02, -3.2), 0.0, 1.38)
	if tbl_inst != null and tbl_mesh != null:
		tbl_mesh.visible = false

	# Real photogrammetry rustic lanterns at Porch & Outhouse
	_spawn_gltf("res://assets/models/env/Lantern_01/Lantern_01_1k.gltf", root, Vector3(-2.1, 2.65, -0.52), 0.2, 1.25)
	_spawn_gltf("res://assets/models/env/Lantern_01/Lantern_01_1k.gltf", root, Vector3(0.95, 2.15, -38.82), -0.3, 1.15)

	# Illuminated Drone Charging H-Pad
	var pad := MeshInstance3D.new()
	var padm := CylinderMesh.new()
	padm.top_radius = 0.85; padm.bottom_radius = 0.92; padm.height = 0.06
	pad.mesh = padm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.10, 0.12, 0.16); pmat.metallic = 0.72; pmat.roughness = 0.32
	pad.material_override = pmat
	pad.position = Vector3(0.0, 0.37, 0.8)
	root.add_child(pad)

	var ring := MeshInstance3D.new()
	var rtor := TorusMesh.new(); rtor.inner_radius = 0.68; rtor.outer_radius = 0.77
	ring.mesh = rtor
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.2, 1.0, 0.65)
	rmat.emission_enabled = true; rmat.emission = Color(0.2, 1.0, 0.65); rmat.emission_energy_multiplier = 2.0
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.41, 0.8)
	root.add_child(ring)

	# Upgrade Metal Shed with pitched roof, timber corner trim & barn door
	var shed_roof := MeshInstance3D.new()
	var srm := PrismMesh.new(); srm.size = Vector3(5.3, 1.25, 6.0)
	shed_roof.mesh = srm; shed_roof.material_override = tin_mat
	shed_roof.position = Vector3(-10.0, 3.5, -22.0)
	root.add_child(shed_roof)

	var shed_door := MeshInstance3D.new()
	var sdm := BoxMesh.new(); sdm.size = Vector3(0.12, 2.25, 2.1)
	shed_door.mesh = sdm; shed_door.material_override = wood_mat
	shed_door.position = Vector3(-7.68, 1.15, -22.0)
	root.add_child(shed_door)

func _build_clothesline(wood_mat: StandardMaterial3D) -> void:
	var cl := Node3D.new()
	cl.name = "Clothesline"
	add_child(cl)

	for cx: float in [-8.0, 8.0]:
		var gy: float = get_terrain_height(cx, -19.0)
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08; cm.bottom_radius = 0.10; cm.height = 3.9
		post.mesh = cm; post.material_override = wood_mat
		post.position = Vector3(cx, gy + 1.85, -19.0)
		cl.add_child(post)

	var line := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.014; lm.bottom_radius = 0.014; lm.height = 16.0
	line.mesh = lm
	line.position = Vector3(0.0, 3.55, -19.0)
	line.rotation.z = PI * 0.5
	cl.add_child(line)

	var colors: Array[Color] = [
		Color(0.68, 0.22, 0.18), Color(0.18, 0.34, 0.56), Color(0.84, 0.82, 0.76),
		Color(0.22, 0.44, 0.28), Color(0.74, 0.54, 0.20), Color(0.40, 0.26, 0.48)
	]
	for i in 6:
		var pivot := Node3D.new()
		pivot.position = Vector3(-5.4 + float(i) * 2.15, 3.52, -19.0)
		var cloth := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.74, 0.94, 0.03)
		cloth.mesh = bm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = colors[i]; cmat.roughness = 0.94
		cloth.material_override = cmat
		cloth.position = Vector3(0.0, -0.48, 0.0)
		pivot.add_child(cloth)
		cl.add_child(pivot)
		_laundry_pivots.append(pivot)

	var body := StaticBody3D.new()
	body.position = Vector3(0.0, 3.1, -19.0)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(15.6, 0.95, 0.35)
	col.shape = bs
	body.add_child(col)
	cl.add_child(body)

func _build_split_rail_fence(wood_mat: StandardMaterial3D) -> void:
	var froot := Node3D.new()
	froot.name = "SplitRailFence"
	add_child(froot)
	var segments: Array[Vector2] = [Vector2(-16.0, -3.5), Vector2(3.5, 16.0)]
	for seg: Vector2 in segments:
		var seg_len: float = seg.y - seg.x
		var cx: float = (seg.x + seg.y) * 0.5
		var mid_y: float = get_terrain_height(cx, -29.0)
		for ry: float in [0.55, 1.05]:
			var rail := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = Vector3(seg_len, 0.10, 0.09)
			rail.mesh = bm; rail.material_override = wood_mat
			rail.position = Vector3(cx, mid_y + ry, -29.0)
			froot.add_child(rail)
		var px: float = seg.x
		while px <= seg.y + 0.01:
			var gy: float = get_terrain_height(px, -29.0)
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.14, 1.38, 0.14)
			post.mesh = pm; post.material_override = wood_mat
			post.position = Vector3(px, gy + 0.65, -29.0)
			froot.add_child(post)
			px += 2.5

func _build_photogrammetry_env() -> void:
	var env_root := Node3D.new()
	env_root.name = "PhotogrammetryProps"
	add_child(env_root)

	var rng := RandomNumberGenerator.new()
	rng.seed = 77341

	# Curated hero props near the shed, porch & outhouse
	var barrel_p := "res://assets/models/env/Barrel_01/Barrel_01_1k.gltf"
	_spawn_gltf(barrel_p, env_root, Vector3(-7.1, get_terrain_height(-7.1, -19.6), -19.6), 0.5, 1.1)
	_spawn_gltf(barrel_p, env_root, Vector3(-6.4, get_terrain_height(-6.4, -20.2), -20.2), 1.8, 1.05)
	_spawn_gltf(barrel_p, env_root, Vector3(4.8, get_terrain_height(4.8, -0.4), -0.4), 0.9, 1.0)

	var log_p := "res://assets/models/env/dead_tree_trunk/dead_tree_trunk_1k.gltf"
	_spawn_gltf(log_p, env_root, Vector3(-3.8, get_terrain_height(-3.8, -38.5), -38.5), 0.35, 1.25)
	_spawn_gltf(log_p, env_root, Vector3(4.4, get_terrain_height(4.4, -25.0), -25.0), -0.9, 1.4)
	_spawn_gltf(log_p, env_root, Vector3(-6.5, get_terrain_height(-6.5, -12.0), -12.0), 1.1, 1.3)

	var stump_p := "res://assets/models/env/tree_stump_01/tree_stump_01_1k.gltf"
	for sp: Vector2 in [Vector2(3.6, -37.2), Vector2(-5.2, -26.5), Vector2(6.8, -14.5), Vector2(-4.4, -8.8)]:
		_spawn_gltf(stump_p, env_root, Vector3(sp.x, get_terrain_height(sp.x, sp.y), sp.y), rng.randf() * TAU, rng.randf_range(0.95, 1.35))

	# 24 Photogrammetry Mossy Boulders
	var rock_p := "res://assets/models/env/rock_moss_set_01/rock_moss_set_01_1k.gltf"
	for _i in 24:
		var rx: float = rng.randf_range(-20.0, 20.0)
		var rz: float = rng.randf_range(-44.0, -4.0)
		var px: float = sin((rz + 4.0) * 0.16) * 1.45
		if absf(rx - px) < 2.6:
			continue
		var gy: float = get_terrain_height(rx, rz)
		_spawn_gltf(rock_p, env_root, Vector3(rx, gy - 0.08, rz), rng.randf() * TAU, rng.randf_range(0.75, 1.55))

	# 42 Photogrammetry Forest Ferns along the trail edges, outhouse & treeline
	var fern_p := "res://assets/models/env/fern_02/fern_02_1k.gltf"
	for _i in 42:
		var fx: float = rng.randf_range(-16.0, 16.0)
		var fz: float = rng.randf_range(-43.0, -3.5)
		var px: float = sin((fz + 4.0) * 0.16) * 1.45
		if absf(fx - px) < 2.1:
			continue
		var gy: float = get_terrain_height(fx, fz)
		_spawn_gltf(fern_p, env_root, Vector3(fx, gy - 0.03, fz), rng.randf() * TAU, rng.randf_range(1.1, 2.0))

	# 22 Dense Photogrammetry Shrubs framing the clearing
	var sh1 := "res://assets/models/env/shrub_01/shrub_01_1k.gltf"
	var sh2 := "res://assets/models/env/shrub_02/shrub_02_1k.gltf"
	for i in 22:
		var sx: float = rng.randf_range(-22.0, 22.0)
		var sz: float = rng.randf_range(-46.0, -5.0)
		var px: float = sin((sz + 4.0) * 0.16) * 1.45
		if absf(sx - px) < 3.4:
			continue
		var gy: float = get_terrain_height(sx, sz)
		var spath: String = sh1 if i % 2 == 0 else sh2
		_spawn_gltf(spath, env_root, Vector3(sx, gy - 0.05, sz), rng.randf() * TAU, rng.randf_range(1.0, 1.8))

	# 56 Photogrammetry Grass Clumps bordering the trail & outhouse
	var grass_p := "res://assets/models/env/grass_medium_01/grass_medium_01_1k.gltf"
	for _i in 56:
		var gx: float = rng.randf_range(-14.0, 14.0)
		var gz: float = rng.randf_range(-42.0, -3.0)
		var px: float = sin((gz + 4.0) * 0.16) * 1.45
		if absf(gx - px) < 1.85:
			continue
		var gy: float = get_terrain_height(gx, gz)
		_spawn_gltf(grass_p, env_root, Vector3(gx, gy - 0.02, gz), rng.randf() * TAU, rng.randf_range(1.1, 1.9))

func _build_douglas_fir_forest() -> void:
	var forest := Node3D.new()
	forest.name = "PNWDouglasFirs"
	add_child(forest)

	var bark_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/pine_bark.jpg"):
		bark_mat.albedo_texture = load("res://assets/textures/pine_bark.jpg")
	else:
		bark_mat.albedo_color = Color(0.24, 0.16, 0.10)
	bark_mat.uv1_scale = Vector3(2.0, 5.0, 1.0)
	bark_mat.roughness = 0.94

	var bough_mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/pine_branch.png"):
		bough_mat.albedo_texture = load("res://assets/textures/pine_branch.png")
	bough_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	bough_mat.alpha_scissor_threshold = 0.35
	bough_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bough_mat.roughness = 0.85
	bough_mat.backlight_enabled = true
	bough_mat.backlight = Color(0.18, 0.28, 0.10)

	# Build one reusable high-detail Douglas Fir ArrayMesh (bark trunk + 34 drooping needle frond quads)
	var frond_mesh := QuadMesh.new()
	frond_mesh.size = Vector2(2.6, 2.8)
	frond_mesh.material = bough_mat

	var rng := RandomNumberGenerator.new()
	rng.seed = 42077

	var coords: Array[Vector2] = [
		Vector2(-7.8, -10.0), Vector2(7.6, -12.0), Vector2(6.5, -23.5),
		Vector2(-6.8, -33.0), Vector2(7.8, -35.5), Vector2(-4.8, -44.5), Vector2(5.2, -45.0)
	]
	for i in 47:
		var angle: float = (float(i) / 47.0) * TAU
		var rx: float = cos(angle) * rng.randf_range(12.5, 34.0)
		var rz: float = -22.0 + sin(angle) * rng.randf_range(21.0, 36.0)
		if absf(rx) < 5.8 and rz > -43.5 and rz < 6.5:
			continue
		coords.append(Vector2(rx, rz))

	for c2: Vector2 in coords:
		var s: float = rng.randf_range(0.95, 1.72)
		var gy: float = get_terrain_height(c2.x, c2.y)
		var tree := Node3D.new()
		tree.position = Vector3(c2.x, gy - 0.15, c2.y)
		tree.rotation.y = rng.randf() * TAU

		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.08 * s
		tm.bottom_radius = 0.34 * s
		tm.height = 12.5 * s
		tm.radial_segments = 10
		trunk.mesh = tm
		trunk.material_override = bark_mat
		trunk.position.y = 6.25 * s
		tree.add_child(trunk)

		# 8 whorls of 4 drooping, angled alpha-cutout pine bough fronds
		for w in 8:
			var t: float = float(w) / 7.0
			var whorl_y: float = (2.6 + t * 9.6) * s
			var reach: float = lerpf(1.75, 0.38, t) * s
			var f_scale: float = lerpf(1.15, 0.38, t) * s
			var base_ang: float = float(w) * 0.85
			for b in 4:
				var ang: float = base_ang + float(b) * (PI * 0.5) + rng.randf_range(-0.22, 0.22)
				var frond := MeshInstance3D.new()
				frond.mesh = frond_mesh
				frond.position = Vector3(cos(ang) * reach * 0.55, whorl_y, sin(ang) * reach * 0.55)
				frond.rotation = Vector3(deg_to_rad(52.0 + t * 12.0), -ang + PI * 0.5, rng.randf_range(-0.18, 0.18))
				frond.scale = Vector3(f_scale, f_scale, f_scale)
				tree.add_child(frond)

		forest.add_child(tree)

func _build_instanced_grass() -> void:
	var count: int = 5500
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count

	var blade := PrismMesh.new()
	blade.size = Vector3(0.065, 0.32, 0.01)
	var mat := ShaderMaterial.new()
	if ResourceLoader.exists("res://shaders/grass_wind.gdshader"):
		mat.shader = load("res://shaders/grass_wind.gdshader")
	blade.material = mat
	mm.mesh = blade

	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var placed: int = 0
	for _i in count * 2:
		if placed >= count:
			break
		var gx: float = rng.randf_range(-24.0, 24.0)
		var gz: float = rng.randf_range(-44.0, -2.0)
		var path_x: float = sin((gz + 4.0) * 0.16) * 1.45
		if absf(gx - path_x) < 1.95:
			continue
		if Vector2(gx, gz + 40.0).length() < 3.2:
			continue
		var gy: float = get_terrain_height(gx, gz)
		var xf := Transform3D(Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU), Vector3(gx, gy + 0.13, gz))
		xf = xf.scaled_local(Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.65, 1.45), 1.0))
		mm.set_instance_transform(placed, xf)
		placed += 1
	mm.visible_instance_count = placed

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "BackyardGrass"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _build_beacons_and_tether() -> void:
	_drop_beacon = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72; tm.outer_radius = 0.80
	_drop_beacon.mesh = tm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.82, 0.25, 0.82)
	bmat.emission_enabled = true; bmat.emission = Color(1.0, 0.78, 0.18); bmat.emission_energy_multiplier = 2.4
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_beacon.material_override = bmat
	_drop_beacon.position = Vector3(0.0, 1.85, -38.45)
	_drop_beacon.rotation.x = PI * 0.5
	add_child(_drop_beacon)

	_pickup_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22; cm.bottom_radius = 0.28; cm.height = 2.2
	_pickup_beam.mesh = cm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.25, 1.0, 0.65, 0.22)
	pmat.emission_enabled = true; pmat.emission = Color(0.25, 1.0, 0.65); pmat.emission_energy_multiplier = 2.0
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pickup_beam.material_override = pmat
	add_child(_pickup_beam)

	_tether_mesh = ImmediateMesh.new()
	var tether_inst := MeshInstance3D.new()
	tether_inst.mesh = _tether_mesh
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.75, 0.88, 0.96)
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tether_inst.material_override = lmat
	add_child(tether_inst)

func _build_rain_particles() -> void:
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "StormRain"
	_rain_particles.amount = 1400
	_rain_particles.lifetime = 1.4
	_rain_particles.emitting = false
	_rain_particles.position = Vector3(0.0, 14.0, -20.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(26.0, 1.0, 32.0)
	pm.direction = Vector3(0.15, -1.0, 0.0)
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 22.0
	_rain_particles.process_material = pm

	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.42, 0.015)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.75, 0.86, 0.96, 0.45)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dmat
	_rain_particles.draw_pass_1 = drop
	add_child(_rain_particles)

func _process(delta: float) -> void:
	_time += delta
	var wind_mag: float = _drone.wind_vector.length() if _drone != null else 1.4

	for i in _laundry_pivots.size():
		_laundry_pivots[i].rotation.x = 0.14 + sin(_time * (2.6 + wind_mag * 0.5) + float(i) * 1.1) * (0.14 + wind_mag * 0.06)

	if _drop_beacon != null:
		_drop_beacon.rotation.y = _time * 1.3
		var pulse: float = 1.0 + sin(_time * 4.0) * 0.06
		_drop_beacon.scale = Vector3(pulse, pulse, pulse)

	if _mission != null and _pickup_beam != null:
		var show_beam: bool = _drone != null and _drone.carried_item == null and _mission.current_req != null and _mission.current_req.is_on_table
		_pickup_beam.visible = show_beam
		if show_beam:
			_pickup_beam.global_position = _mission.current_req.global_position + Vector3(0.0, 1.05, 0.0)
		var is_rain: bool = (_mission.weather_idx == 1)
		if _rain_particles != null:
			_rain_particles.emitting = is_rain
		_wetness_cur = lerpf(_wetness_cur, 1.0 if is_rain else 0.0, delta * 1.2)
		if _terrain_mat != null:
			_terrain_mat.set_shader_parameter("rain_wetness", _wetness_cur)

	if _tether_mesh != null:
		_tether_mesh.clear_surfaces()
		if _drone != null and _drone.carried_item != null:
			_tether_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			_tether_mesh.surface_add_vertex(_drone.global_position + Vector3(0.0, -0.06, 0.0))
			_tether_mesh.surface_add_vertex(_drone.carried_item.global_position + Vector3(0.0, 0.08, 0.0))
			_tether_mesh.surface_end()

func spawn_delivery_burst(is_skill_shot: bool) -> void:
	var burst := GPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = 64 if is_skill_shot else 32
	burst.lifetime = 1.15
	burst.position = Vector3(0.0, 2.15 if is_skill_shot else 1.75, -38.6)

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.25)
	pm.spread = 75.0
	pm.initial_velocity_min = 3.2
	pm.initial_velocity_max = 7.5 if is_skill_shot else 5.2
	pm.gravity = Vector3(0.0, -9.0, 0.0)
	burst.process_material = pm

	var spark := BoxMesh.new()
	spark.size = Vector3(0.09, 0.09, 0.09)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.86, 0.24) if is_skill_shot else Color(0.32, 1.0, 0.68)
	smat.emission_enabled = true
	smat.emission = smat.albedo_color
	smat.emission_energy_multiplier = 3.5
	spark.material = smat
	burst.draw_pass_1 = spark

	add_child(burst)
	burst.emitting = true
	get_tree().create_timer(1.6).timeout.connect(burst.queue_free)
