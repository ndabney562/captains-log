extends Node3D
class_name HomesteadWorldBuilder

## Studio Environment Dressing & Look-Dev Builder (Godot 4 Forward+)
## Transforms the homestead into a rich, grounded Pacific Northwest backyard:
## - 6,500 GPU wind-swaying grass blades (MultiMeshInstance3D)
## - 48 towering multi-tier Pacific Northwest conifers framing the entire yard
## - Detailed cabin porch deck, railings, glowing warm windows, illuminated H-pad
## - Fluttering clothesline across the mid-yard + split-rail wooden fence + boulders
## - Real 2K Poly Haven PBR textures applied onto outhouse_hero.glb & all structures
## - Live winch tether rope, pulsing outhouse drop beacon, pickup light beam & rain particles

@export var drone_path: NodePath
@export var outhouse_path: NodePath
@export var supply_items_path: NodePath

var _laundry_pivots: Array[Node3D] = []
var _drop_beacon: MeshInstance3D
var _pickup_beam: MeshInstance3D
var _tether_mesh: ImmediateMesh
var _rain_particles: GPUParticles3D
var _drone: DroneController
var _mission: MissionDirector
var _time: float = 0.0

func _ready() -> void:
	_drone = get_node_or_null(drone_path) as DroneController
	_mission = get_node_or_null("../MissionDirector") as MissionDirector

	var wood_mat := _make_pbr_mat("res://assets/textures/wood_planks", Vector3(2.2, 2.2, 1.0), 0.86, 0.0)
	var tin_mat := _make_pbr_mat("res://assets/textures/corrugated_metal", Vector3(2.0, 2.0, 1.0), 0.42, 0.72)

	_build_porch_and_cabin_details(wood_mat, tin_mat)
	_build_clothesline(wood_mat)
	_build_split_rail_fence(wood_mat)
	_build_forest_and_rocks()
	_build_instanced_grass()
	_build_beacons_and_tether()
	_build_rain_particles()

	# Deferred so PBRLookdevLoader finishes instantiating outhouse_hero.glb first
	call_deferred("_upgrade_outhouse_glb_materials", wood_mat, tin_mat)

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
				var sm := mesh.surface_get_material(s_idx)
				if sm == null:
					continue
				var mname := sm.resource_name.to_lower()
				if "cedar" in mname or "timber" in mname or "wood" in mname:
					n.set_surface_override_material(s_idx, wood_mat)
				elif "tin" in mname or "metal" in mname:
					n.set_surface_override_material(s_idx, tin_mat)
				elif "iron" in mname:
					n.set_surface_override_material(s_idx, iron_mat)

func _build_porch_and_cabin_details(wood_mat: StandardMaterial3D, tin_mat: StandardMaterial3D) -> void:
	var porch_root := Node3D.new()
	porch_root.name = "PorchDetails"
	add_child(porch_root)

	# Porch deck
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(11.6, 0.36, 4.8)
	deck.mesh = dm
	deck.material_override = wood_mat
	deck.position = Vector3(0.0, 0.18, 1.4)
	porch_root.add_child(deck)

	# Cabin pitched corrugated metal roof
	var roof := MeshInstance3D.new()
	var rm := PrismMesh.new()
	rm.size = Vector3(13.2, 2.8, 8.2)
	roof.mesh = rm
	roof.material_override = tin_mat
	roof.position = Vector3(0.0, 6.6, 7.2)
	porch_root.add_child(roof)

	# Warm glowing cabin windows
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.85, 0.56)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.68, 0.28)
	win_mat.emission_energy_multiplier = 2.4
	for wx: float in [-3.4, 3.4]:
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(1.85, 1.55, 0.12)
		win.mesh = wm
		win.material_override = win_mat
		win.position = Vector3(wx, 2.7, 3.68)
		porch_root.add_child(win)

	# Illuminated Drone Charging Pad at (0, 0.37, 0.8)
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.85
	pm.bottom_radius = 0.92
	pm.height = 0.06
	pad.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.11, 0.14, 0.18)
	pmat.metallic = 0.7
	pmat.roughness = 0.35
	pad.material_override = pmat
	pad.position = Vector3(0.0, 0.37, 0.8)
	porch_root.add_child(pad)

	var ring := MeshInstance3D.new()
	var rmesh := TorusMesh.new()
	rmesh.inner_radius = 0.68
	rmesh.outer_radius = 0.78
	ring.mesh = rmesh
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.2, 1.0, 0.65)
	rmat.emission_enabled = true
	rmat.emission = Color(0.2, 1.0, 0.65)
	rmat.emission_energy_multiplier = 2.2
	ring.material_override = rmat
	ring.position = Vector3(0.0, 0.41, 0.8)
	porch_root.add_child(ring)

func _build_clothesline(wood_mat: StandardMaterial3D) -> void:
	var cl := Node3D.new()
	cl.name = "Clothesline"
	add_child(cl)

	for cx: float in [-8.0, 8.0]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.09
		cm.bottom_radius = 0.11
		cm.height = 3.8
		post.mesh = cm
		post.material_override = wood_mat
		post.position = Vector3(cx, 1.9, -19.0)
		cl.add_child(post)

	var line := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.015
	lm.bottom_radius = 0.015
	lm.height = 16.0
	line.mesh = lm
	line.position = Vector3(0.0, 3.55, -19.0)
	line.rotation.z = PI * 0.5
	cl.add_child(line)

	var colors := [
		Color(0.76, 0.24, 0.20), Color(0.20, 0.40, 0.66), Color(0.90, 0.88, 0.83),
		Color(0.26, 0.52, 0.32), Color(0.82, 0.60, 0.20), Color(0.45, 0.30, 0.55)
	]
	for i in 6:
		var pivot := Node3D.new()
		pivot.position = Vector3(-5.4 + i * 2.15, 3.52, -19.0)
		var cloth := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.76, 0.96, 0.04)
		cloth.mesh = bm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = colors[i]
		cmat.roughness = 0.92
		cloth.material_override = cmat
		cloth.position = Vector3(0.0, -0.5, 0.0)
		pivot.add_child(cloth)
		cl.add_child(pivot)
		_laundry_pivots.append(pivot)

	# Static collider across the line
	var body := StaticBody3D.new()
	body.position = Vector3(0.0, 3.1, -19.0)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(15.6, 0.95, 0.35)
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
		for ry: float in [0.55, 1.05]:
			var rail := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(seg_len, 0.1, 0.09)
			rail.mesh = bm
			rail.material_override = wood_mat
			rail.position = Vector3(cx, ry, -29.0)
			froot.add_child(rail)
		var px: float = seg.x
		while px <= seg.y + 0.01:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.14, 1.35, 0.14)
			post.mesh = pm
			post.material_override = wood_mat
			post.position = Vector3(px, 0.67, -29.0)
			froot.add_child(post)
			px += 2.5

func _build_forest_and_rocks() -> void:
	var forest := Node3D.new()
	forest.name = "PNWForest"
	add_child(forest)

	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.24, 0.16, 0.10)
	bark.roughness = 0.95

	var foliage_mats: Array[StandardMaterial3D] = []
	for col: Color in [Color(0.11, 0.22, 0.11), Color(0.14, 0.27, 0.13), Color(0.18, 0.31, 0.15)]:
		var fm := StandardMaterial3D.new()
		fm.albedo_color = col
		fm.roughness = 0.88
		foliage_mats.append(fm)

	var rng := RandomNumberGenerator.new()
	rng.seed = 42077

	# 48 Pacific Northwest Douglas firs framing the yard & treeline
	var coords: Array[Vector3] = [
		Vector3(-7.4, 0, -10), Vector3(7.6, 0, -12), Vector3(6.2, 0, -24),
		Vector3(-6.4, 0, -33), Vector3(8.0, 0, -35)
	]
	for i in 43:
		var angle := (float(i) / 43.0) * TAU
		var rx := cos(angle) * rng.randf_range(13.5, 34.0)
		var rz := -22.0 + sin(angle) * rng.randf_range(22.0, 36.0)
		if absf(rx) < 5.2 and rz > -43.0 and rz < 6.0:
			continue
		coords.append(Vector3(rx, 0.0, rz))

	for pos in coords:
		var s := rng.randf_range(0.95, 1.65)
		var tree := Node3D.new()
		tree.position = pos

		var trunk := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.14 * s
		tm.bottom_radius = 0.30 * s
		tm.height = 4.6 * s
		trunk.mesh = tm
		trunk.material_override = bark
		trunk.position.y = 2.3 * s
		tree.add_child(trunk)

		# 5 layered irregular bough tiers
		for t_idx in 5:
			var bough := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			var r_bot := (2.4 - float(t_idx) * 0.42) * s
			bm.top_radius = 0.12 * s
			bm.bottom_radius = maxf(0.4, r_bot)
			bm.height = (2.6 - float(t_idx) * 0.25) * s
			bm.radial_segments = 10
			bough.mesh = bm
			bough.material_override = foliage_mats[t_idx % foliage_mats.size()]
			bough.position.y = (3.4 + float(t_idx) * 1.45) * s
			bough.rotation.y = rng.randf() * TAU
			tree.add_child(bough)

		forest.add_child(tree)

	# Mossy boulders scattered along the yard edges
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.36, 0.38, 0.35)
	rock_mat.roughness = 0.94
	for _r in 36:
		var rx := rng.randf_range(-20.0, 20.0)
		var rz := rng.randf_range(-44.0, -4.0)
		if absf(rx) < 2.4:
			continue
		var rock := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.25, 0.65)
		sm.radial_segments = 7
		sm.rings = 5
		rock.mesh = sm
		rock.material_override = rock_mat
		rock.scale = Vector3(1.3, 0.55, 1.0)
		rock.position = Vector3(rx, sm.radius * 0.2, rz)
		rock.rotation = Vector3(rng.randf(), rng.randf() * TAU, rng.randf())
		forest.add_child(rock)

func _build_instanced_grass() -> void:
	var count := 6500
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count

	var blade := PrismMesh.new()
	blade.size = Vector3(0.075, 0.36, 0.012)
	var mat := ShaderMaterial.new()
	if ResourceLoader.exists("res://shaders/grass_wind.gdshader"):
		mat.shader = load("res://shaders/grass_wind.gdshader")
	blade.material = mat
	mm.mesh = blade

	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var placed := 0
	for _i in count * 2:
		if placed >= count:
			break
		var gx := rng.randf_range(-24.0, 24.0)
		var gz := rng.randf_range(-44.0, -1.5)
		if absf(gx) < 1.95:
			continue
		if Vector2(gx, gz + 40.0).length() < 3.0:
			continue
		var xf := Transform3D(Basis.IDENTITY.rotated(Vector3.UP, rng.randf() * TAU), Vector3(gx, 0.16, gz))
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
	# Outhouse golden drop ring beacon
	_drop_beacon = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.72
	tm.outer_radius = 0.80
	_drop_beacon.mesh = tm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.82, 0.25)
	bmat.emission_enabled = true
	bmat.emission = Color(1.0, 0.78, 0.18)
	bmat.emission_energy_multiplier = 2.6
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color.a = 0.82
	_drop_beacon.material_override = bmat
	_drop_beacon.position = Vector3(0.0, 1.85, -38.45)
	_drop_beacon.rotation.x = PI * 0.5
	add_child(_drop_beacon)

	# Glowing green pickup beam above currently requested item on porch table
	_pickup_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.28
	cm.height = 2.2
	_pickup_beam.mesh = cm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.25, 1.0, 0.65, 0.22)
	pmat.emission_enabled = true
	pmat.emission = Color(0.25, 1.0, 0.65)
	pmat.emission_energy_multiplier = 2.0
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pickup_beam.material_override = pmat
	add_child(_pickup_beam)

	# Dynamic winch tether line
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
	var wind_mag := _drone.wind_vector.length() if _drone != null else 1.4

	for i in _laundry_pivots.size():
		_laundry_pivots[i].rotation.x = 0.14 + sin(_time * (2.6 + wind_mag * 0.5) + float(i) * 1.1) * (0.14 + wind_mag * 0.06)

	if _drop_beacon != null:
		_drop_beacon.rotation.y = _time * 1.3
		var pulse := 1.0 + sin(_time * 4.0) * 0.06
		_drop_beacon.scale = Vector3(pulse, pulse, pulse)

	if _mission != null and _pickup_beam != null:
		var show_beam := _drone != null and _drone.carried_item == null and _mission.current_req != null and _mission.current_req.is_on_table
		_pickup_beam.visible = show_beam
		if show_beam:
			_pickup_beam.global_position = _mission.current_req.global_position + Vector3(0.0, 1.05, 0.0)
		if _rain_particles != null:
			_rain_particles.emitting = (_mission.weather_idx == 1)

	# Draw live winch tether rope when carrying cargo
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
