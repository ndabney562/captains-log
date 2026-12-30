extends Node3D
class_name HomesteadWorldBuilder

## Studio PNW Homestead Environment & Photogrammetry World Builder (Godot 4.8 Forward+)
## Zero programmer-art primitives, MS Paint fronds, or neon tubes:
## - Sculpted 136x136 undulating terrain with 2K Poly Haven 3-layer PBR splat shader + rain wetness
## - 13 real CC0 Poly Haven photogrammetry 3D models (ferns, grass clumps,
##   mossy boulders, shrubs, fallen logs, stumps, moss, rustic lantern, wooden table, barrel)
## - Architectural cabin porch (posts, railings, steps, framed 4-pane windows, eaves) & framed shed
## - Grounded warm SpotLight3D supply lighting + cinematic Forward+ lighting (ACES Filmic, SSIL)

@export var drone_path: NodePath
@export var outhouse_path: NodePath
@export var supply_items_path: NodePath

var _laundry_pivots: Array[Node3D] = []
var _windmill_hub: Node3D
var _windsock_pivot: Node3D
var _windsock_segs: Array[Node3D] = []
var _hawk_root: Node3D
var _hawk_wing_l: Node3D
var _hawk_wing_r: Node3D
var _dad_root: BigDave
var _dog_root: Node3D
var _gnomes: Array[RigidBody3D] = []
var _gnome_bonked: Array[bool] = []
var _grill_pos: Vector3 = Vector3(5.4, 0.9, -14.2)
var _fireflies: GPUParticles3D
var _sun_motes: GPUParticles3D
var _pickup_spot: SpotLight3D
var _tether_mesh: ImmediateMesh
var _rain_particles: GPUParticles3D
var _terrain_mat: ShaderMaterial
var _drone: DroneController
var _mission: MissionDirector
## The modelled ground is a square this far each way from its middle; the hills start at its edge.
const YARD_HALF_M := 68.0
const YARD_CENTER_Z := -20.0
const HILLS_END_M := 420.0
## The scanned ground is dry and brown. This share of it takes on a leaf green of the same brightness.
const GRASS_GREEN := Color(0.66, 1.05, 0.44)
const GRASS_GREEN_MIX := 0.72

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
	return h + hill_rise(x, z)

## Metres outside the yard's square of modelled ground.
static func _outside(x: float, z: float) -> float:
	return Vector2(maxf(0.0, absf(x) - YARD_HALF_M), maxf(0.0, absf(z - YARD_CENTER_Z) - YARD_HALF_M)).length()

## Height added by the wooded hills around the yard: nothing inside it, then two ridges, one behind the other.
static func hill_rise(x: float, z: float) -> float:
	var d := _outside(x, z)
	if d <= 0.0:
		return 0.0
	var a := atan2(z - YARD_CENTER_Z, x)
	var near := 24.0 + 7.0 * sin(a * 3.0 + 0.7) + 5.0 * sin(a * 7.0 + 2.1) + 2.5 * sin(a * 17.0)
	var far := 78.0 + 22.0 * sin(a * 2.0 + 2.4) + 13.0 * sin(a * 5.0 + 0.4) + 6.0 * sin(a * 11.0 + 1.3) + 2.5 * sin(a * 29.0)
	return near * smoothstep(0.0, 75.0, d) + (far - near) * smoothstep(95.0, 290.0, d)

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
	_build_windmill_and_crates(wood_mat, tin_mat)
	_build_homestead_windsock(wood_mat)
	_build_photogrammetry_env()
	_build_forest()
	_build_hills()
	_build_inlaw_bbq_party(wood_mat)
	_build_beacons_and_tether()
	_build_rain_particles()
	_build_living_sky_and_atmosphere()

	call_deferred("_upgrade_outhouse_glb_materials", wood_mat, tin_mat)
	_warm_up_shaders.call_deferred()

func _warm_up_shaders() -> void:
	var warm := ShaderWarmup.new()
	warm.extra = [spawn_delivery_burst(false, true)]
	add_child(warm)

func _upgrade_cinematic_lighting() -> void:
	var we := get_node_or_null("../WorldEnvironment") as WorldEnvironment
	if we != null and we.environment != null:
		var env: Environment = we.environment
		# Crisp Firewatch-inspired ProceduralSky that renders vividly on WebGL2 AND Metal
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.14, 0.36, 0.68)
		sky_mat.sky_horizon_color = Color(0.98, 0.72, 0.46)
		sky_mat.sky_curve = 0.22
		sky_mat.ground_bottom_color = Color(0.18, 0.24, 0.16)
		sky_mat.ground_horizon_color = Color(0.84, 0.68, 0.48)
		sky_mat.sun_angle_max = 18.0
		sky_mat.sun_curve = 0.12
		var sky := Sky.new()
		sky.sky_material = sky_mat
		env.sky = sky
		env.background_mode = Environment.BG_SKY

		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.85
		env.ambient_light_energy = 0.78

		var is_mobile: bool = OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("web")
		env.ssao_enabled = not is_mobile
		env.ssao_radius = 1.4
		env.ssao_intensity = 1.6
		env.ssil_enabled = not is_mobile
		env.sdfgi_enabled = not is_mobile
		env.glow_enabled = true
		env.glow_intensity = 0.32
		env.glow_bloom = 0.10

		# Crisp depth fog that works identically on WebGL2, iOS & macOS
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.volumetric_fog_enabled = false

		# No brightness/contrast/saturation boost: it burned out the sky and turned the grass neon
		env.adjustment_enabled = false

	var sun := get_node_or_null("../SunLight") as DirectionalLight3D
	if sun != null:
		sun.rotation_degrees = Vector3(-24.0, 42.0, 0.0)
		WeatherLook.apply(we.environment if we != null else null, sun, 0)
		sun.shadow_enabled = true
		var light := is_light_renderer()
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if light else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = 55.0 if light else 95.0
		sun.shadow_bias = 0.04

func _build_sculpted_terrain() -> void:
	# Hide legacy flat greybox slabs
	for node_path: String in ["../Ground/Mesh", "../DirtTrail", "../MudPuddle"]:
		var n := get_node_or_null(node_path) as Node3D
		if n != null:
			n.visible = false

	var grid: int = 96
	var size: float = YARD_HALF_M * 2.0
	var half: float = size * 0.5
	var z_off: float = YARD_CENTER_Z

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
		_terrain_mat.set_shader_parameter("grass_green", Vector3(GRASS_GREEN.r, GRASS_GREEN.g, GRASS_GREEN.b))
		_terrain_mat.set_shader_parameter("grass_green_mix", GRASS_GREEN_MIX)
		_terrain_mat.set_shader_parameter("yard", Vector3(0.0, YARD_CENTER_Z, YARD_HALF_M))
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
	return pbr_mat(folder, uv_scale, rough, metal)

static func pbr_mat(folder: String, uv_scale: Vector3, rough: float, metal: float) -> StandardMaterial3D:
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

## True on the WebGL2 / mobile renderer, where every shadow pass redraws the scene on the CPU's time.
static func is_light_renderer() -> bool:
	return RenderingServer.get_current_rendering_method() != "forward_plus"

func _set_geometry(root: Node, apply: Callable) -> void:
	for g: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		apply.call(g)

## Small ground plants: hidden past max_dist and never in the shadow passes on the light renderer.
func _spawn_ground_plant(res_path: String, parent: Node3D, pos: Vector3, rot_y: float, scl: float, max_dist: float) -> void:
	var plant := _spawn_gltf(res_path, parent, pos, rot_y, scl)
	if plant == null or not is_light_renderer():
		return
	_set_geometry(plant, func(g: GeometryInstance3D) -> void:
		g.visibility_range_end = max_dist
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

func _spawn_gltf(res_path: String, parent: Node3D, pos: Vector3, rot_y: float = 0.0, scl: float = 1.0) -> Node3D:
	if not ResourceLoader.exists(res_path):
		return null
	# Hero .glb props are dozens of loose parts, so merge them. The .gltf plants and rocks are
	# already single meshes and keep the LODs Godot built at import.
	var inst: Node3D = null
	if res_path.ends_with(".glb"):
		inst = MeshMerger.instantiate(res_path)
	else:
		var packed := load(res_path) as PackedScene
		if packed != null:
			inst = packed.instantiate() as Node3D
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

	# Studio Blender 5.3.1 hero cabin porch (with primitive fallback if .glb absent)
	if _spawn_gltf("res://assets/models/cabin_porch.glb", root, Vector3.ZERO, 0.0, 1.0) == null:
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
	if _spawn_gltf("res://assets/models/homestead_cabin_roof.glb", root, Vector3(0.0, 6.6, 7.2), 0.0, 1.0) == null:
		var roof := MeshInstance3D.new()
		var rmesh := PrismMesh.new()
		rmesh.size = Vector3(13.6, 2.9, 8.6)
		roof.mesh = rmesh
		roof.material_override = tin_mat
		roof.position = Vector3(0.0, 6.6, 7.2)
		root.add_child(roof)

	# Rustic stone cabin chimney + rising hearth smoke wisps
	if _spawn_gltf("res://assets/models/homestead_chimney.glb", root, Vector3(3.4, 7.4, 6.8), 0.0, 1.0) == null:
		var chimney := MeshInstance3D.new()
		var chm := BoxMesh.new(); chm.size = Vector3(0.85, 2.2, 0.85)
		chimney.mesh = chm; chimney.material_override = dark_trim
		chimney.position = Vector3(3.4, 7.4, 6.8)
		root.add_child(chimney)

	var smoke := GPUParticles3D.new()
	smoke.name = "ChimneySmoke"
	smoke.amount = 28
	smoke.lifetime = 3.8
	smoke.position = Vector3(3.4, 8.65, 6.8)
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.25, 1.0, -0.15)
	spm.spread = 18.0
	spm.initial_velocity_min = 0.7
	spm.initial_velocity_max = 1.4
	spm.gravity = Vector3(0.15, 0.25, 0.0)
	spm.scale_min = 0.6
	spm.scale_max = 2.2
	smoke.process_material = spm
	SoftPuff.apply(smoke, 0.9, Color(0.82, 0.84, 0.86, 0.34))
	root.add_child(smoke)

	# Warm interior lantern glow behind outhouse crescent vent (diegetic 2x bullseye cue)
	var vent_glow := MeshInstance3D.new()
	vent_glow.name = "MoonGlow"
	vent_glow.mesh = OuthouseInterior.moon_mesh()
	var vgmat := StandardMaterial3D.new()
	vgmat.albedo_color = Color(1.0, 0.76, 0.36)
	vgmat.emission_enabled = true
	vgmat.emission = Color(1.0, 0.68, 0.24)
	vgmat.emission_energy_multiplier = 3.0
	vent_glow.material_override = vgmat
	vent_glow.position = Vector3(0.0, 2.06, -38.985)
	root.add_child(vent_glow)

	# Framed 4-pane warm glowing cabin windows
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.84, 0.52)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.64, 0.24)
	win_mat.emission_energy_multiplier = 2.2
	for wx: float in [-3.5, 3.5]:
		if _spawn_gltf("res://assets/models/homestead_cabin_window.glb", root, Vector3(wx, 2.55, 3.66), 0.0, 1.0) == null:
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
	var tbl_inst := _spawn_gltf("res://assets/models/env/WoodenTable_03/WoodenTable_03_1k.gltf", root, Vector3(0.0, 0.0, -3.2), 0.0, 1.48)
	if tbl_inst != null and tbl_mesh != null:
		tbl_mesh.visible = false

	# Real photogrammetry rustic lanterns at Porch & Outhouse
	_spawn_gltf("res://assets/models/env/Lantern_01/Lantern_01_1k.gltf", root, Vector3(-2.1, 2.65, -0.52), 0.2, 1.25)
	_spawn_gltf("res://assets/models/env/Lantern_01/Lantern_01_1k.gltf", root, Vector3(0.95, 2.15, -38.82), -0.3, 1.15)

	# Illuminated Drone Charging H-Pad
	if _spawn_gltf("res://assets/models/homestead_landing_pad.glb", root, Vector3(0.0, 0.37, 0.8), 0.0, 1.0) == null:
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

	# Studio Blender 5.3.1 hero Metal Shed (hides legacy ShedMesh when loaded, with primitive fallback)
	var shed_mesh := get_node_or_null("../MetalShed/ShedMesh") as Node3D
	var shed_inst := _spawn_gltf("res://assets/models/metal_shed.glb", root, Vector3(-10.0, 0.0, -22.0), 0.0, 1.0)
	if shed_inst != null:
		if shed_mesh != null:
			shed_mesh.visible = false
	else:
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

	var gy_mid: float = get_terrain_height(0.0, -19.0)
	if _spawn_gltf("res://assets/models/homestead_clothesline.glb", cl, Vector3(0.0, gy_mid, -19.0), 0.0, 1.0) == null:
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
			Color(0.32, 0.29, 0.25), Color(0.22, 0.27, 0.33), Color(0.72, 0.69, 0.62),
			Color(0.25, 0.30, 0.24), Color(0.46, 0.38, 0.28), Color(0.38, 0.24, 0.20)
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
		if _spawn_gltf("res://assets/models/homestead_split_rail_fence.glb", froot, Vector3(cx, mid_y, -29.0), 0.0, 1.0) == null:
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
		var rz: float = rng.randf_range(-44.0, -5.0)
		var px: float = sin((rz + 4.0) * 0.16) * 1.45
		if absf(rx - px) < 2.6:
			continue
		var gy: float = get_terrain_height(rx, rz)
		_spawn_gltf(rock_p, env_root, Vector3(rx, gy - 0.08, rz), rng.randf() * TAU, rng.randf_range(0.75, 1.55))

	# 42 Photogrammetry Forest Ferns along the trail edges, outhouse & treeline
	var fern_p := "res://assets/models/env/fern_02/fern_02_1k.gltf"
	for _i in 42:
		var fx: float = rng.randf_range(-16.0, 16.0)
		var fz: float = rng.randf_range(-43.0, -4.5)
		var px: float = sin((fz + 4.0) * 0.16) * 1.45
		if absf(fx - px) < 2.1:
			continue
		var gy: float = get_terrain_height(fx, fz)
		_spawn_ground_plant(fern_p, env_root, Vector3(fx, gy - 0.03, fz), rng.randf() * TAU, rng.randf_range(1.1, 2.0), 34.0)

	# 22 Dense Photogrammetry Shrubs framing the clearing
	var sh1 := "res://assets/models/env/shrub_01/shrub_01_1k.gltf"
	var sh2 := "res://assets/models/env/shrub_02/shrub_02_1k.gltf"
	for i in 22:
		var sx: float = rng.randf_range(-22.0, 22.0)
		var sz: float = rng.randf_range(-46.0, -5.0)
		var px: float = sin((sz + 4.0) * 0.16) * 1.45
		if absf(sx - px) < 3.4 or BigDave.on_the_way(sx, sz, 1.4):
			continue
		var gy: float = get_terrain_height(sx, sz)
		var spath: String = sh1 if i % 2 == 0 else sh2
		_spawn_gltf(spath, env_root, Vector3(sx, gy - 0.05, sz), rng.randf() * TAU, rng.randf_range(1.0, 1.8))

	# 56 Photogrammetry Grass Clumps bordering the trail & outhouse
	var grass_p := "res://assets/models/env/grass_medium_01/grass_medium_01_1k.gltf"
	for _i in 56:
		var gx: float = rng.randf_range(-14.0, 14.0)
		var gz: float = rng.randf_range(-42.0, -4.5)
		var px: float = sin((gz + 4.0) * 0.16) * 1.45
		if absf(gx - px) < 1.85:
			continue
		var gy: float = get_terrain_height(gx, gz)
		_spawn_ground_plant(grass_p, env_root, Vector3(gx, gy - 0.02, gz), rng.randf() * TAU, rng.randf_range(1.1, 1.9), 22.0)

## Where every full tree stands, how it is turned and how big it is.
static func conifer_spots() -> Array[Transform3D]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42077
	# Hand-placed trees framing the flight corridor, then woods that thicken away from the yard
	var spots: Array[Vector2] = [Vector2(-12.5, -9.5), Vector2(12.5, -11.0), Vector2(8.5, -23.5),
		Vector2(-8.4, -33.0), Vector2(9.0, -35.5), Vector2(-7.2, -46.5), Vector2(6.6, -47.5)]
	var tries := 0
	while spots.size() < 135 and tries < 4000:
		tries += 1
		var angle := rng.randf() * TAU
		var r := lerpf(17.0, 66.0, sqrt(rng.randf()))
		var p := Vector2(cos(angle) * r, YARD_CENTER_Z - 2.0 + sin(angle) * r)
		if p.y > -52.0 and p.y < 34.0 and absf(p.x) < 13.0: continue  # trail, house and grill
		if p.distance_to(Vector2(-10.0, -22.0)) < 8.0: continue  # shed
		if spots.any(func(q: Vector2) -> bool: return q.distance_to(p) < 3.6): continue
		spots.append(p)
	var out: Array[Transform3D] = []
	for i in spots.size():
		var p := spots[i]
		var scl := rng.randf_range(0.62, 0.82) if i < 7 else rng.randf_range(0.7, 1.15)
		# Low where the evening sun comes from, so that shadows stop short of the grill and the trail
		var room := (p - Vector2(clampf(p.x, -5.0, 5.0), clampf(p.y, -38.0, -5.0))).dot(Vector2(0.67, 0.74))
		if room > 0.0 and p.y > -44.0:
			scl = minf(scl, maxf(0.30, room * 0.42 / ConiferBuilder.HEIGHTS[i % ConiferBuilder.VARIANTS]))
		out.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(scl, scl * rng.randf_range(0.92, 1.1), scl)),
			Vector3(p.x, get_terrain_height(p.x, p.y) - 0.06, p.y)))
	return out

func _build_forest() -> void:
	var forest := Node3D.new()
	forest.name = "Conifers"
	add_child(forest)
	# Neighbours share one draw call, split by direction so that trees behind the camera are skipped.
	const SECTORS := 8
	var groups := {}
	var spots := conifer_spots()
	for i in spots.size():
		var p := spots[i].origin
		var sector := int(fposmod(atan2(p.z - YARD_CENTER_Z, p.x), TAU) / TAU * SECTORS) % SECTORS
		var key := Vector2i(sector, i % ConiferBuilder.VARIANTS)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(spots[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for key: Vector2i in groups:
		_scatter(forest, ConiferBuilder.mesh(key.y), groups[key], rng)

## Draws many copies of one mesh at once, each a slightly different green.
func _scatter(parent: Node3D, mesh: Mesh, places: Array, rng: RandomNumberGenerator) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = places.size()
	for i in places.size():
		mm.set_instance_transform(i, places[i])
		var b := rng.randf_range(0.80, 1.12)
		mm.set_instance_color(i, Color(b * rng.randf_range(0.92, 1.10), b, b * rng.randf_range(0.88, 1.06)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	parent.add_child(node)
	return node

## Wooded hills from the edge of the yard to HILLS_END_M, so the world never stops at a bare edge.
func _build_hills() -> void:
	const AROUND := 160
	var rings: Array[float] = [-3.0, 0.0, 4.0, 9.0, 16.0, 25.0, 36.0, 50.0, 66.0, 84.0, 105.0, 130.0, 160.0, 195.0, 235.0, 280.0, 330.0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d in rings:
		for i in AROUND + 1:
			var p := _hill_point(TAU * i / AROUND, d)
			st.set_uv(p * 0.1)
			st.add_vertex(Vector3(p.x, get_terrain_height(p.x, p.y) - (0.5 if d < 0.0 else 0.0), p.y))
	for r in rings.size() - 1:
		for i in AROUND:
			var a := r * (AROUND + 1) + i
			var b := a + AROUND + 1
			for k: int in [a, b, a + 1, a + 1, b, b + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var hills := MeshInstance3D.new()
	hills.name = "Hills"
	hills.mesh = st.commit()
	hills.material_override = _terrain_mat
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hills)
	var body := StaticBody3D.new()
	body.name = "HillsCollisionBody"
	var col := CollisionShape3D.new()
	col.shape = hills.mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

	# From this far a tree is a picture of itself on two crossed cards.
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var places: Array = [[], []]
	for i in 7000:
		var d := 330.0 * pow(rng.randf(), 0.72)
		var p := _hill_point(rng.randf() * TAU, d)
		var scl := rng.randf_range(0.7, 1.25)
		places[0 if d < 110.0 else 1].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scl),
			Vector3(p.x, get_terrain_height(p.x, p.y) - 0.3, p.y)))
	for list: Array in places:
		var far := _scatter(hills, ConiferBuilder.far_mesh(), list, rng)
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The point `d` metres outside the yard's square, in direction `a` from its middle.
static func _hill_point(a: float, d: float) -> Vector2:
	var dir := Vector2(cos(a), sin(a))
	var edge := YARD_HALF_M / maxf(absf(dir.x), absf(dir.y))
	# The square's outline rounds off into a circle with distance.
	var r := lerpf(edge, YARD_HALF_M * 1.2, clampf(d / 80.0, 0.0, 1.0)) + d
	return Vector2(0.0, YARD_CENTER_Z) + dir * r

func _build_windmill_and_crates(wood_mat: StandardMaterial3D, tin_mat: StandardMaterial3D) -> void:
	var wm := Node3D.new()
	wm.name = "HomesteadWindmill"
	var wx: float = 9.5
	var wz: float = -26.5
	var wy: float = get_terrain_height(wx, wz)
	wm.position = Vector3(wx, wy, wz)
	add_child(wm)

	# Studio Blender 5.3.1 hero windmill tower (with primitive fallback if .glb absent)
	if _spawn_gltf("res://assets/models/homestead_windmill.glb", wm, Vector3.ZERO, 0.0, 1.0) == null:
		# 4 angled timber lattice legs
		for leg_i in 4:
			var ang: float = float(leg_i) * (PI * 0.5) + PI * 0.25
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.16, 6.4, 0.16)
			leg.mesh = lm
			leg.material_override = wood_mat
			leg.position = Vector3(cos(ang) * 0.65, 3.1, sin(ang) * 0.65)
			leg.rotation = Vector3(-sin(ang) * 0.14, 0.0, cos(ang) * 0.14)
			wm.add_child(leg)

	# Tower collision body
	var tbody := StaticBody3D.new()
	var tcol := CollisionShape3D.new()
	var tbox := BoxShape3D.new()
	tbox.size = Vector3(1.1, 6.2, 1.1)
	tcol.shape = tbox
	tcol.position = Vector3(0.0, 3.1, 0.0)
	tbody.add_child(tcol)
	wm.add_child(tbody)

	# Spinning rotor hub facing the flight corridor (Blender 5.3.1 hero rotor with primitive fallback)
	_windmill_hub = Node3D.new()
	_windmill_hub.position = Vector3(-0.35, 5.8, 0.0)
	_windmill_hub.rotation.y = PI * 0.5
	wm.add_child(_windmill_hub)

	if _spawn_gltf("res://assets/models/homestead_windmill_rotor.glb", _windmill_hub, Vector3.ZERO, 0.0, 1.0) == null:
		var hub_cap := MeshInstance3D.new()
		var hcm := CylinderMesh.new()
		hcm.top_radius = 0.22; hcm.bottom_radius = 0.22; hcm.height = 0.45
		hub_cap.mesh = hcm; hub_cap.material_override = tin_mat
		hub_cap.rotation.x = PI * 0.5
		_windmill_hub.add_child(hub_cap)

		for b_i in 4:
			var blade_p := Node3D.new()
			blade_p.rotation.z = float(b_i) * (PI * 0.5)
			var blade := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.36, 2.2, 0.04)
			blade.mesh = bm; blade.material_override = tin_mat
			blade.position = Vector3(0.0, 1.25, 0.14)
			blade.rotation.y = 0.22
			blade_p.add_child(blade)
			_windmill_hub.add_child(blade_p)

	# Knockable backyard physics crate pyramid (6 RigidBody3D crates)
	var crate_root := Node3D.new()
	crate_root.name = "PhysicsCrates"
	add_child(crate_root)
	var cx0: float = -4.6
	var cz0: float = -15.5
	var cy0: float = get_terrain_height(cx0, cz0)
	var offsets: Array[Vector3] = [
		Vector3(-0.62, 0.30, 0.0), Vector3(0.0, 0.30, 0.0), Vector3(0.62, 0.30, 0.0),
		Vector3(-0.31, 0.90, 0.0), Vector3(0.31, 0.90, 0.0),
		Vector3(0.0, 1.50, 0.0)
	]
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(0.56, 0.56, 0.56)
	var cshape := BoxShape3D.new()
	cshape.size = Vector3(0.56, 0.56, 0.56)
	for off: Vector3 in offsets:
		var rb := RigidBody3D.new()
		rb.mass = 1.4
		rb.position = Vector3(cx0 + off.x, cy0 + off.y, cz0 + off.z)
		if _spawn_gltf("res://assets/models/homestead_crate.glb", rb, Vector3.ZERO, 0.0, 1.0) == null:
			var mi := MeshInstance3D.new()
			mi.mesh = cmesh; mi.material_override = wood_mat
			rb.add_child(mi)
		var col := CollisionShape3D.new()
		col.shape = cshape
		rb.add_child(col)
		crate_root.add_child(rb)

func _build_homestead_windsock(wood_mat: StandardMaterial3D) -> void:
	var ws := Node3D.new()
	ws.name = "HomesteadWindsock"
	var wx: float = 5.4
	var wz: float = -6.2
	var wy: float = get_terrain_height(wx, wz)
	ws.position = Vector3(wx, wy, wz)
	add_child(ws)

	if _spawn_gltf("res://assets/models/homestead_windsock_pole.glb", ws, Vector3.ZERO, 0.0, 1.0) == null:
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.045; pm.bottom_radius = 0.065; pm.height = 4.2
		pole.mesh = pm; pole.material_override = wood_mat
		pole.position = Vector3(0.0, 2.05, 0.0)
		ws.add_child(pole)

	_windsock_pivot = Node3D.new()
	_windsock_pivot.position = Vector3(0.0, 4.05, 0.0)
	ws.add_child(_windsock_pivot)

	var orange_mat := StandardMaterial3D.new()
	orange_mat.albedo_color = Color(0.92, 0.34, 0.12)
	orange_mat.roughness = 0.86
	var cream_mat := StandardMaterial3D.new()
	cream_mat.albedo_color = Color(0.93, 0.90, 0.84)
	cream_mat.roughness = 0.88

	var parent_seg: Node3D = _windsock_pivot
	for seg_i: int in 5:
		var seg_p := Node3D.new()
		seg_p.position = Vector3(0.0, 0.0, 0.34 if seg_i > 0 else 0.14)
		var seg_scale: float = maxf(0.45, 1.0 - float(seg_i) * 0.13)
		if _spawn_gltf("res://assets/models/homestead_windsock_cone.glb", seg_p, Vector3.ZERO, 0.0, seg_scale) == null:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.24 - float(seg_i) * 0.032
			cm.bottom_radius = 0.21 - float(seg_i) * 0.032
			cm.height = 0.36
			mi.mesh = cm
			mi.material_override = orange_mat if (seg_i % 2 == 0) else cream_mat
			mi.rotation.x = PI * 0.5
			mi.position = Vector3(0.0, 0.0, 0.18)
			seg_p.add_child(mi)
		parent_seg.add_child(seg_p)
		_windsock_segs.append(seg_p)
		parent_seg = seg_p

func _build_beacons_and_tether() -> void:
	# Subtle warm overhead SpotLight3D illuminating the requested supply on the table (no arcade neon tubes)
	_pickup_spot = SpotLight3D.new()
	_pickup_spot.name = "SupplyPickupSpot"
	_pickup_spot.light_color = Color(1.0, 0.90, 0.68)
	_pickup_spot.light_energy = 4.5
	_pickup_spot.spot_range = 4.5
	_pickup_spot.spot_angle = 26.0
	_pickup_spot.spot_attenuation = 1.6
	_pickup_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	add_child(_pickup_spot)

	_tether_mesh = ImmediateMesh.new()
	var tether_inst := MeshInstance3D.new()
	tether_inst.mesh = _tether_mesh
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.18, 0.20, 0.24)
	lmat.roughness = 0.85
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
	_rain_particles.add_to_group(ShaderWarmup.GROUP)
	add_child(_rain_particles)

func get_hawk_position() -> Vector3:
	if _hawk_root != null:
		return _hawk_root.global_position
	return Vector3(0.0, 999.0, 0.0)

func get_dave() -> BigDave:
	return _dad_root

func get_dad_position() -> Vector3:
	if _dad_root != null:
		return _dad_root.global_position
	return Vector3(999.0, 0.0, 0.0)

func get_grill_position() -> Vector3:
	return _grill_pos

func check_gnome_bonk(drone_pos: Vector3, drone_vel: Vector3) -> bool:
	for i: int in _gnomes.size():
		if _gnome_bonked[i]:
			continue
		var g: RigidBody3D = _gnomes[i]
		if g != null and drone_pos.distance_to(g.global_position) < 2.25:
			_gnome_bonked[i] = true
			var launch: Vector3 = (g.global_position - drone_pos).normalized() * 8.5 + Vector3(0.0, 6.5, 0.0) + drone_vel * 0.45
			g.apply_central_impulse(launch)
			g.apply_torque_impulse(Vector3(randf_range(-4.0, 4.0), randf_range(-4.0, 4.0), randf_range(-4.0, 4.0)))
			return true
	return false

func _build_inlaw_bbq_party(wood_mat: StandardMaterial3D) -> void:
	var bbq := Node3D.new()
	bbq.name = "InLawBackyardBBQ"
	add_child(bbq)

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.11, 0.11, 0.13); iron_mat.metallic = 0.78; iron_mat.roughness = 0.42
	var coal_mat := StandardMaterial3D.new()
	coal_mat.albedo_color = Color(1.0, 0.34, 0.08); coal_mat.emission_enabled = true
	coal_mat.emission = Color(1.0, 0.32, 0.06); coal_mat.emission_energy_multiplier = 3.8
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.88, 0.16, 0.14); red_mat.roughness = 0.72
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.95, 0.92); white_mat.roughness = 0.80
	var blue_mat := StandardMaterial3D.new()
	blue_mat.albedo_color = Color(0.16, 0.40, 0.82); blue_mat.roughness = 0.75
	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.92, 0.74, 0.60); skin_mat.roughness = 0.85
	var gold_fur := StandardMaterial3D.new()
	gold_fur.albedo_color = Color(0.86, 0.62, 0.28); gold_fur.roughness = 0.92

	# 1. Big Dave's Barrel Smoker Grill + Glowing Coals + Rising BBQ Smoke
	var gx: float = 5.4; var gz: float = -14.2
	var gy: float = get_terrain_height(gx, gz)
	_grill_pos = Vector3(gx, gy + 1.0, gz)
	if _spawn_gltf("res://assets/models/bbq_grill.glb", bbq, Vector3(gx, gy, gz), 0.15, 1.0) == null:
		var barrel := MeshInstance3D.new()
		var bm := CylinderMesh.new(); bm.top_radius = 0.42; bm.bottom_radius = 0.42; bm.height = 1.25
		barrel.mesh = bm; barrel.material_override = iron_mat
		barrel.position = Vector3(gx, gy + 0.96, gz); barrel.rotation.z = PI * 0.5
		bbq.add_child(barrel)
		var coals := MeshInstance3D.new()
		var cm := BoxMesh.new(); cm.size = Vector3(1.05, 0.08, 0.55)
		coals.mesh = cm; coals.material_override = coal_mat
		coals.position = Vector3(gx, gy + 1.22, gz)
		bbq.add_child(coals)
		for lx: float in [-0.45, 0.45]:
			for lz: float in [-0.26, 0.26]:
				var leg := MeshInstance3D.new()
				var lm := CylinderMesh.new(); lm.top_radius = 0.03; lm.bottom_radius = 0.03; lm.height = 0.95
				leg.mesh = lm; leg.material_override = iron_mat
				leg.position = Vector3(gx + lx, gy + 0.48, gz + lz)
				bbq.add_child(leg)
	var bbq_smoke := GPUParticles3D.new()
	bbq_smoke.name = "BBQSmoke"
	bbq_smoke.amount = 36; bbq_smoke.lifetime = 2.8
	bbq_smoke.position = Vector3(gx, gy + 1.38, gz)
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0.15, 1.0, 0.0); spm.spread = 22.0
	spm.initial_velocity_min = 0.8; spm.initial_velocity_max = 1.6
	spm.gravity = Vector3(0.1, 0.3, 0.0); spm.scale_min = 0.5; spm.scale_max = 1.9
	bbq_smoke.process_material = spm
	SoftPuff.apply(bbq_smoke, 0.75, Color(0.88, 0.86, 0.84, 0.38))
	bbq.add_child(bbq_smoke)

	# 2. Checkered Catering Picnic Table & Cooler
	var tx: float = 5.6; var tz: float = -10.4; var ty: float = get_terrain_height(tx, tz)
	if _spawn_gltf("res://assets/models/bbq_picnic_table.glb", bbq, Vector3(tx, ty, tz), 0.0, 1.0) == null:
		var tabletop := MeshInstance3D.new()
		var ttm := BoxMesh.new(); ttm.size = Vector3(2.2, 0.14, 1.1)
		tabletop.mesh = ttm; tabletop.material_override = red_mat
		tabletop.position = Vector3(tx, ty + 0.82, tz)
		bbq.add_child(tabletop)
		var stripe := MeshInstance3D.new()
		var stm := BoxMesh.new(); stm.size = Vector3(2.22, 0.15, 0.34)
		stripe.mesh = stm; stripe.material_override = white_mat
		stripe.position = Vector3(tx, ty + 0.82, tz)
		bbq.add_child(stripe)
	if _spawn_gltf("res://assets/models/bbq_cooler.glb", bbq, Vector3(tx - 0.55, ty + 0.82, tz), 0.12, 1.0) == null:
		var cooler := MeshInstance3D.new()
		var clm := BoxMesh.new(); clm.size = Vector3(0.68, 0.45, 0.44)
		cooler.mesh = clm; cooler.material_override = blue_mat
		cooler.position = Vector3(tx - 0.55, ty + 1.12, tz)
		bbq.add_child(cooler)

	# 3. Festive Warm Backyard String Lights along the Party Corridor
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.90, 0.52); bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.82, 0.36); bulb_mat.emission_energy_multiplier = 3.6
	var bulb_mesh := SphereMesh.new(); bulb_mesh.radius = 0.08; bulb_mesh.height = 0.16
	var posts: Array[Vector3] = [Vector3(-5.6, 3.6, -0.7), Vector3(5.6, 3.6, -0.7), Vector3(6.2, 3.3, -12.5), Vector3(-6.2, 3.3, -12.5)]
	for pi: int in range(posts.size() - 1):
		var a: Vector3 = posts[pi]; var b: Vector3 = posts[pi + 1]
		for bi: int in 7:
			var t: float = float(bi + 1) / 8.0
			var p: Vector3 = a.lerp(b, t) - Vector3(0.0, sin(t * PI) * 0.55, 0.0)
			var bulb := MeshInstance3D.new(); bulb.mesh = bulb_mesh; bulb.material_override = bulb_mat
			bulb.position = p; bbq.add_child(bulb)
	for side_p: Vector3 in [Vector3(6.2, 0.0, -12.5), Vector3(-6.2, 0.0, -12.5)]:
		var py: float = get_terrain_height(side_p.x, side_p.z)
		var post_yaw: float = PI if side_p.x > 0.0 else 0.0
		if _spawn_gltf("res://assets/models/bbq_string_light_post.glb", bbq, Vector3(side_p.x, py, side_p.z), post_yaw, 1.0) == null:
			var sp := MeshInstance3D.new()
			var spm2 := CylinderMesh.new(); spm2.top_radius = 0.06; spm2.bottom_radius = 0.07; spm2.height = 3.5
			sp.mesh = spm2; sp.material_override = wood_mat
			sp.position = Vector3(side_p.x, py + 1.7, side_p.z); bbq.add_child(sp)

	# 4. Three Physics-Knockable Prized Lawn Gnomes (flat cylinder collider keeps them standing upright on slopes)
	var gnome_spots: Array[Vector2] = [Vector2(-3.8, -11.5), Vector2(3.6, -21.5), Vector2(-3.5, -31.5)]
	var gnome_yaws: Array[float] = [0.45, -0.55, 0.35]
	for gi: int in gnome_spots.size():
		var gs: Vector2 = gnome_spots[gi]
		var ggy: float = get_terrain_height(gs.x, gs.y)
		var grb := RigidBody3D.new()
		grb.mass = 0.85
		grb.angular_damp = 2.0
		grb.sleeping = true
		grb.position = Vector3(gs.x, ggy + 0.42, gs.y)
		grb.rotation.y = gnome_yaws[gi]
		var gcol := CollisionShape3D.new()
		var gsh := CylinderShape3D.new(); gsh.radius = 0.21; gsh.height = 0.84
		gcol.shape = gsh; grb.add_child(gcol)
		if _spawn_gltf("res://assets/models/bbq_garden_gnome.glb", grb, Vector3(0.0, -0.42, 0.0), 0.0, 1.0) == null:
			var coat := MeshInstance3D.new()
			var gcm := CylinderMesh.new(); gcm.top_radius = 0.16; gcm.bottom_radius = 0.21; gcm.height = 0.42
			coat.mesh = gcm; coat.material_override = blue_mat; coat.position = Vector3(0.0, -0.14, 0.0); grb.add_child(coat)
			var head := MeshInstance3D.new()
			var ghm := SphereMesh.new(); ghm.radius = 0.14; ghm.height = 0.28
			head.mesh = ghm; head.material_override = skin_mat; head.position = Vector3(0.0, 0.16, 0.0); grb.add_child(head)
			var beard := MeshInstance3D.new()
			var gbm := CylinderMesh.new(); gbm.top_radius = 0.0; gbm.bottom_radius = 0.12; gbm.height = 0.22
			beard.mesh = gbm; beard.material_override = white_mat; beard.position = Vector3(0.0, 0.05, -0.11); beard.rotation.x = PI; grb.add_child(beard)
			var hat := MeshInstance3D.new()
			var ghat := CylinderMesh.new(); ghat.top_radius = 0.0; ghat.bottom_radius = 0.15; ghat.height = 0.34
			hat.mesh = ghat; hat.material_override = red_mat; hat.position = Vector3(0.0, 0.40, 0.0); grb.add_child(hat)
		bbq.add_child(grb)
		_gnomes.append(grb)
		_gnome_bonked.append(false)

	# 5. Patrolling Father-in-Law ("Big Dave") in Hawaiian BBQ Shirt & White Apron
	_dad_root = BigDave.new(); _dad_root.name = "BigDaveInLaw"
	if not _dad_root.setup(get_terrain_height):
		var d_torso := MeshInstance3D.new()
		var dtm := CapsuleMesh.new(); dtm.radius = 0.32; dtm.height = 0.92
		d_torso.mesh = dtm; d_torso.material_override = red_mat; d_torso.position = Vector3(0.0, 1.05, 0.0); _dad_root.add_child(d_torso)
		var d_apron := MeshInstance3D.new()
		var dam := BoxMesh.new(); dam.size = Vector3(0.46, 0.65, 0.12)
		d_apron.mesh = dam; d_apron.material_override = white_mat; d_apron.position = Vector3(0.0, 0.96, 0.28); _dad_root.add_child(d_apron)
		var d_head := MeshInstance3D.new()
		var dhm := SphereMesh.new(); dhm.radius = 0.21; dhm.height = 0.42
		d_head.mesh = dhm; d_head.material_override = skin_mat; d_head.position = Vector3(0.0, 1.66, 0.0); _dad_root.add_child(d_head)
		var d_legs := MeshInstance3D.new()
		var dlm := BoxMesh.new(); dlm.size = Vector3(0.42, 0.62, 0.26)
		d_legs.mesh = dlm; d_legs.material_override = blue_mat; d_legs.position = Vector3(0.0, 0.34, 0.0); _dad_root.add_child(d_legs)
	bbq.add_child(_dad_root)

	# 6. Family Golden Retriever ("Barnaby") Trotting Near the Porch
	_dog_root = Node3D.new(); _dog_root.name = "BarnabyDog"
	if _spawn_gltf("res://assets/models/bbq_dog_barnaby.glb", _dog_root, Vector3.ZERO, 0.0, 1.0) == null:
		var dog_b := MeshInstance3D.new()
		var dogm := BoxMesh.new(); dogm.size = Vector3(0.32, 0.28, 0.68)
		dog_b.mesh = dogm; dog_b.material_override = gold_fur; dog_b.position = Vector3(0.0, 0.36, 0.0); _dog_root.add_child(dog_b)
		var dog_h := MeshInstance3D.new()
		var doghm := SphereMesh.new(); doghm.radius = 0.16; doghm.height = 0.30
		dog_h.mesh = doghm; dog_h.material_override = gold_fur; dog_h.position = Vector3(0.0, 0.52, 0.34); _dog_root.add_child(dog_h)
	bbq.add_child(_dog_root)

func _build_living_sky_and_atmosphere() -> void:
	# Circling PNW Red-Tailed Hawk soaring high over the conifer valley
	_hawk_root = Node3D.new()
	_hawk_root.name = "ValleyHawk"
	_hawk_root.position = Vector3(0.0, 11.5, -22.0)
	add_child(_hawk_root)

	var feather_dark := StandardMaterial3D.new()
	feather_dark.albedo_color = Color(0.18, 0.13, 0.09)
	feather_dark.roughness = 0.88
	var tail_russet := StandardMaterial3D.new()
	tail_russet.albedo_color = Color(0.56, 0.22, 0.12)
	tail_russet.roughness = 0.85

	if _spawn_gltf("res://assets/models/valley_hawk_body.glb", _hawk_root, Vector3.ZERO, 0.0, 1.0) == null:
		var body := MeshInstance3D.new()
		var bm := CapsuleMesh.new(); bm.radius = 0.13; bm.height = 0.72
		body.mesh = bm; body.material_override = feather_dark
		body.rotation.x = PI * 0.5
		_hawk_root.add_child(body)

		var tail := MeshInstance3D.new()
		var tm := BoxMesh.new(); tm.size = Vector3(0.32, 0.03, 0.34)
		tail.mesh = tm; tail.material_override = tail_russet
		tail.position = Vector3(0.0, 0.0, 0.45)
		_hawk_root.add_child(tail)

	_hawk_wing_l = Node3D.new(); _hawk_wing_l.position = Vector3(-0.08, 0.02, -0.05)
	if _spawn_gltf("res://assets/models/valley_hawk_wing_l.glb", _hawk_wing_l, Vector3.ZERO, 0.0, 1.0) == null:
		var wl := MeshInstance3D.new()
		var wlm := BoxMesh.new(); wlm.size = Vector3(0.92, 0.035, 0.34)
		wl.mesh = wlm; wl.material_override = feather_dark
		wl.position = Vector3(-0.46, 0.0, 0.0)
		_hawk_wing_l.add_child(wl)
	_hawk_root.add_child(_hawk_wing_l)

	_hawk_wing_r = Node3D.new(); _hawk_wing_r.position = Vector3(0.08, 0.02, -0.05)
	if _spawn_gltf("res://assets/models/valley_hawk_wing_r.glb", _hawk_wing_r, Vector3.ZERO, 0.0, 1.0) == null:
		var wr := MeshInstance3D.new()
		var wrm := BoxMesh.new(); wrm.size = Vector3(0.92, 0.035, 0.34)
		wr.mesh = wrm; wr.material_override = feather_dark
		wr.position = Vector3(0.46, 0.0, 0.0)
		_hawk_wing_r.add_child(wr)
	_hawk_root.add_child(_hawk_wing_r)

	# Night Run glowing fireflies drifting over the ferns & dirt trail
	_fireflies = GPUParticles3D.new()
	_fireflies.name = "NightFireflies"
	_fireflies.amount = 64
	_fireflies.lifetime = 4.2
	_fireflies.emitting = false
	_fireflies.position = Vector3(0.0, 1.8, -22.0)
	var fpm := ParticleProcessMaterial.new()
	fpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fpm.emission_box_extents = Vector3(14.0, 1.6, 20.0)
	fpm.direction = Vector3(0.0, 0.3, 0.0)
	fpm.spread = 180.0
	fpm.initial_velocity_min = 0.25
	fpm.initial_velocity_max = 0.65
	fpm.gravity = Vector3(0.0, 0.05, 0.0)
	_fireflies.process_material = fpm
	var fmesh := SphereMesh.new(); fmesh.radius = 0.045; fmesh.height = 0.09
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.82, 1.0, 0.42)
	fmat.emission_enabled = true
	fmat.emission = Color(0.86, 1.0, 0.38)
	fmat.emission_energy_multiplier = 4.2
	fmesh.material = fmat
	_fireflies.draw_pass_1 = fmesh
	_fireflies.add_to_group(ShaderWarmup.GROUP)
	add_child(_fireflies)

	# Golden-Hour subtle sunlit pollen motes
	_sun_motes = GPUParticles3D.new()
	_sun_motes.name = "GoldenHourMotes"
	_sun_motes.amount = 48
	_sun_motes.lifetime = 5.0
	_sun_motes.emitting = true
	_sun_motes.position = Vector3(0.0, 3.2, -18.0)
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(13.0, 2.5, 18.0)
	spm.direction = Vector3(0.4, 0.1, -0.2)
	spm.spread = 45.0
	spm.initial_velocity_min = 0.2
	spm.initial_velocity_max = 0.55
	spm.gravity = Vector3(0.0, -0.02, 0.0)
	_sun_motes.process_material = spm
	var mmesh := SphereMesh.new(); mmesh.radius = 0.028; mmesh.height = 0.056
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(1.0, 0.90, 0.62, 0.45)
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.emission_enabled = true
	mmat.emission = Color(1.0, 0.86, 0.52)
	mmat.emission_energy_multiplier = 1.6
	mmesh.material = mmat
	_sun_motes.draw_pass_1 = mmesh
	_sun_motes.add_to_group(ShaderWarmup.GROUP)
	add_child(_sun_motes)

func _process(delta: float) -> void:
	_time += delta
	var wind_mag: float = _drone.wind_vector.length() if _drone != null else 1.4

	for i in _laundry_pivots.size():
		_laundry_pivots[i].rotation.x = 0.14 + sin(_time * (2.6 + wind_mag * 0.5) + float(i) * 1.1) * (0.14 + wind_mag * 0.06)
	if _windmill_hub != null:
		_windmill_hub.rotation.z += delta * (1.1 + wind_mag * 1.15)
	if _windsock_pivot != null and _drone != null:
		var wv: Vector3 = _drone.wind_vector
		if wv.length() > 0.05:
			var target_yaw: float = atan2(wv.x, wv.z)
			_windsock_pivot.rotation.y = lerp_angle(_windsock_pivot.rotation.y, target_yaw, delta * 3.5)
		var droop_base: float = clampf(0.42 - wind_mag * 0.10, 0.04, 0.42)
		for si: int in _windsock_segs.size():
			var wave: float = sin(_time * (5.2 + wind_mag * 1.6) - float(si) * 0.95) * (0.04 + wind_mag * 0.022)
			_windsock_segs[si].rotation.x = -(droop_base * (0.28 if si > 0 else 1.0)) + wave * 0.45
			_windsock_segs[si].rotation.y = wave

	if _mission != null:
		if _pickup_spot != null:
			var show_spot: bool = _drone != null and _drone.carried_item == null and _mission.current_req != null and _mission.current_req.is_on_table
			_pickup_spot.visible = show_spot
			if show_spot:
				_pickup_spot.global_position = _mission.current_req.global_position + Vector3(0.0, 1.85, 0.0)
		var is_rain: bool = (_mission.weather_idx == 1)
		if _rain_particles != null:
			_rain_particles.emitting = is_rain
		if _fireflies != null:
			_fireflies.emitting = (_mission.weather_idx == 2)
		if _sun_motes != null:
			_sun_motes.emitting = (_mission.weather_idx == 0)
	if _dog_root != null:
		var bx: float = -2.2 + cos(_time * 1.1) * 3.2
		var bz: float = -6.5 + sin(_time * 1.1) * 2.4
		var by: float = get_terrain_height(bx, bz)
		_dog_root.position = Vector3(bx, by + absf(sin(_time * 12.0)) * 0.09, bz)
		_dog_root.rotation.y = atan2(-sin(_time * 1.1), cos(_time * 1.1))
	if _hawk_root != null:
		var ha: float = _time * 0.38
		var hx: float = cos(ha) * 14.5
		var hz: float = -22.0 + sin(ha) * 12.0
		var hy: float = 10.8 + sin(ha * 2.0) * 1.4
		var next_p: Vector3 = Vector3(cos(ha + 0.08) * 14.5, 10.8 + sin((ha + 0.08) * 2.0) * 1.4, -22.0 + sin(ha + 0.08) * 12.0)
		_hawk_root.position = Vector3(hx, hy, hz)
		_hawk_root.look_at(next_p, Vector3.UP)
		var flap: float = sin(_time * 6.5) * 0.28 if (sin(_time * 0.85) > 0.2) else 0.06
		if _hawk_wing_l != null: _hawk_wing_l.rotation.z = flap
		if _hawk_wing_r != null: _hawk_wing_r.rotation.z = -flap
		_wetness_cur = lerpf(_wetness_cur, 1.0 if (_mission != null and _mission.weather_idx == 1) else 0.0, delta * 1.2)
		if _terrain_mat != null:
			_terrain_mat.set_shader_parameter("rain_wetness", _wetness_cur)

	if _tether_mesh != null:
		_tether_mesh.clear_surfaces()
		if _drone != null and _drone.carried_item != null:
			_tether_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			_tether_mesh.surface_add_vertex(_drone.global_position + Vector3(0.0, -0.06, 0.0))
			_tether_mesh.surface_add_vertex(_drone.carried_item.global_position + Vector3(0.0, 0.08, 0.0))
			_tether_mesh.surface_end()

## For the warm-up the sparks keep going until ShaderWarmup frees them, however slow the browser is.
func spawn_delivery_burst(is_skill_shot: bool, for_warm_up := false) -> GPUParticles3D:
	var burst := GPUParticles3D.new()
	burst.name = "DeliveryBurst"
	burst.one_shot = not for_warm_up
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
	if not for_warm_up: get_tree().create_timer(1.6).timeout.connect(burst.queue_free)
	return burst
