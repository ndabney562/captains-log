extends SceneTree
## Guards every hero GLB in assets/models/ against the Blender procedural-node white-bug
## (materials exported with neither baseColorFactor nor baseColorTexture), checks embedded textures
## decode in Godot 4.8, checks triangle/size budgets for the upgraded yard props, and verifies
## gnomes stand upright on sloped terrain.

var _passed := 0
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if ok: _passed += 1
	else: _failed += 1

func _glb_json(res_path: String) -> Dictionary:
	var raw := FileAccess.get_file_as_bytes(res_path)
	if raw.size() < 20 or raw.slice(0, 4).get_string_from_ascii() != "glTF":
		return {}
	var jlen := raw.decode_u32(12)
	if 20 + jlen > raw.size():
		return {}
	var parsed: Variant = JSON.parse_string(raw.slice(20, 20 + jlen).get_string_from_utf8())
	return parsed if parsed is Dictionary else {}

func _scene_stats(res_path: String) -> Dictionary:
	var packed := load(res_path) as PackedScene
	if packed == null:
		return {"ok": false}
	var root_n := packed.instantiate() as Node3D
	var tris := 0
	var tex_mats := 0
	var bad_tex := 0
	var box := AABB()
	var mats_seen := {}
	for m: MeshInstance3D in root_n.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		tris += m.mesh.get_faces().size() / 3
		var xf := Transform3D.IDENTITY
		var cur: Node = m
		while cur != root_n:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var part := xf * m.mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
		for s in m.mesh.get_surface_count():
			var mat := m.get_active_material(s)
			if mat is BaseMaterial3D and not mats_seen.has(mat):
				mats_seen[mat] = true
				var bm := mat as BaseMaterial3D
				if bm.albedo_texture != null:
					tex_mats += 1
					if bm.albedo_texture.get_width() <= 0 or bm.albedo_texture.get_height() <= 0:
						bad_tex += 1
	root_n.free()
	return {"ok": true, "tris": tris, "box": box.size, "tex_mats": tex_mats, "bad_tex": bad_tex}

func _initialize() -> void:
	create_timer(30.0, true).timeout.connect(quit.bind(1))
	await process_frame

	# 1. Every hero GLB must have real baseColorFactor or baseColorTexture on every material,
	#    and every embedded image must be image/png (Godot 4.8 cannot decode Blender 5.3 color JPEGs).
	var dir := DirAccess.open("res://assets/models")
	check(dir != null, "assets/models directory opens")
	var white_bugs := PackedStringArray()
	var non_png_imgs := PackedStringArray()
	var glb_tex_counts := {}
	var glb_count := 0
	if dir != null:
		dir.list_dir_begin()
		var fn := dir.get_next()
		while fn != "":
			if fn.ends_with(".glb"):
				glb_count += 1
				var g := _glb_json("res://assets/models/" + fn)
				if g.is_empty():
					white_bugs.append(fn + "(bad-json)")
				else:
					var expected_tex := 0
					for m: Variant in g.get("materials", []):
						if m is Dictionary:
							var pbr: Dictionary = m.get("pbrMetallicRoughness", {})
							if not pbr.has("baseColorFactor") and not pbr.has("baseColorTexture"):
								white_bugs.append("%s:%s" % [fn, str(m.get("name", "?"))])
							if pbr.has("baseColorTexture"):
								expected_tex += 1
					glb_tex_counts[fn] = expected_tex
					for img: Variant in g.get("images", []):
						if img is Dictionary and str(img.get("mimeType", "")) != "image/png":
							non_png_imgs.append("%s:%s" % [fn, str(img.get("mimeType", "?"))])
			fn = dir.get_next()
		dir.list_dir_end()
	check(glb_count >= 20, "audited all %d hero GLBs" % glb_count)
	check(white_bugs.is_empty(), "zero hero GLB materials missing color (%s)" % ", ".join(white_bugs))
	check(non_png_imgs.is_empty(), "all embedded GLB images are image/png (%s)" % ", ".join(non_png_imgs))

	# 2. Upgraded props: triangle budgets, exact textured PNG material count, and expected footprints
	var specs := {
		"homestead_clothesline.glb": {"max_tris": 18000, "min_size": Vector3(15.0, 3.4, 0.5)},
		"bbq_garden_gnome.glb": {"max_tris": 12000, "min_size": Vector3(0.35, 0.85, 0.35)},
		"valley_hawk_body.glb": {"max_tris": 5000, "min_size": Vector3(0.25, 0.15, 0.85)},
		"valley_hawk_wing_l.glb": {"max_tris": 3000, "min_size": Vector3(0.90, 0.05, 0.30)},
		"valley_hawk_wing_r.glb": {"max_tris": 3000, "min_size": Vector3(0.90, 0.05, 0.30)},
		"homestead_crate.glb": {"max_tris": 6000, "min_size": Vector3(0.50, 0.50, 0.50)},
		"bbq_string_light_post.glb": {"max_tris": 4000, "min_size": Vector3(0.20, 3.30, 0.15)},
		"homestead_cabin_roof.glb": {"max_tris": 8000, "min_size": Vector3(13.0, 2.8, 8.0)},
		"homestead_chimney.glb": {"max_tris": 12000, "min_size": Vector3(0.85, 2.2, 0.85)},
	}
	for fn: String in specs:
		var s := _scene_stats("res://assets/models/" + fn)
		var sp: Dictionary = specs[fn]
		var expected_tex: int = int(glb_tex_counts.get(fn, 0))
		check(s.get("ok", false), "%s loads in Godot" % fn)
		if s.get("ok", false):
			check(s["tris"] > 0 and s["tris"] <= sp["max_tris"], "%s: %d tris (budget %d)" % [fn, s["tris"], sp["max_tris"]])
			check(expected_tex > 0 and s["tex_mats"] == expected_tex and s["bad_tex"] == 0,
				"%s: %d/%d textured materials decoded (%d broken)" % [fn, s["tex_mats"], expected_tex, s["bad_tex"]])
			var sz: Vector3 = s["box"]
			var mn: Vector3 = sp["min_size"]
			check(sz.x >= mn.x and sz.y >= mn.y and sz.z >= mn.z, "%s footprint %s >= %s" % [fn, sz, mn])

	# 3. Lawn gnomes stand upright on the yard slope (and do not fall through terrain) even when woken
	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	await physics_frame
	var builder := yard.find_child("HomesteadWorldBuilder", true, false)
	var gnomes: Array = builder._gnomes if builder != null else []
	check(gnomes.size() == 3, "three lawn gnomes spawned (%d)" % gnomes.size())
	var spawn_pos: Array[Vector3] = []
	for g: RigidBody3D in gnomes:
		spawn_pos.append(g.global_position)
		g.sleeping = false
	for _f in 60:
		await physics_frame
	var tipped := 0
	var drifted := 0
	for i: int in gnomes.size():
		var g: RigidBody3D = gnomes[i]
		if g.global_basis.y.dot(Vector3.UP) < 0.90:
			tipped += 1
		if g.global_position.distance_to(spawn_pos[i]) > 0.35:
			drifted += 1
	check(tipped == 0 and drifted == 0, "all woken lawn gnomes stand upright in place (%d tipped, %d drifted)" % [tipped, drifted])
	yard.queue_free()

	print("Prop materials: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
