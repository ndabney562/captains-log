extends Node
class_name PBRLookdevLoader

## v0.7.0 Look-Dev Loader
## - Applies Poly Haven PBR maps to architecture & props
## - Uses crisp ProceduralSky on WebGL2/Mobile (avoids muddy LDR HDRI fallback)
## - Fixes duplicate fpv_quadcopter.glb clipping into CarbonFPVRig

@export var world_env_path: NodePath
@export var ground_mesh_path: NodePath
@export var trail_mesh_path: NodePath
@export var mud_mesh_path: NodePath
@export var cabin_mesh_path: NodePath
@export var table_mesh_path: NodePath
@export var shed_mesh_path: NodePath
@export var outhouse_node_path: NodePath
@export var drone_node_path: NodePath
@export var supply_items_path: NodePath

const ITEM_GLBS := {
	"Item_ToiletPaper": "res://assets/models/item_toilet_paper.glb",
	"Item_Plunger": "res://assets/models/item_plunger.glb",
	"Item_Phone": "res://assets/models/item_phone_charger.glb",
	"Item_BugSpray": "res://assets/models/item_bug_spray.glb",
	"Item_Coffee": "res://assets/models/item_coffee_mug.glb"
}

func _ready() -> void:
	# Only use HDR panorama on desktop Forward+; WebGL2 & mobile use crisp ProceduralSky
	var is_web_or_mobile: bool = OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")
	if not is_web_or_mobile:
		load_hdri("res://assets/textures/sky_golden_hour.hdr")

	_apply_pbr_set(ground_mesh_path, "res://assets/textures/forest_ground", Vector3(26, 26, 1))
	_apply_pbr_set(trail_mesh_path, "res://assets/textures/dirt_trail", Vector3(1.2, 11, 1))
	_apply_pbr_set(mud_mesh_path, "res://assets/textures/wet_mud", Vector3(2, 2, 1), 0.12, 0.18)
	_apply_pbr_set(cabin_mesh_path, "res://assets/textures/wood_planks", Vector3(3.2, 2.0, 1))
	_apply_pbr_set(table_mesh_path, "res://assets/textures/wood_planks", Vector3(2.0, 1.0, 1))
	_apply_pbr_set(shed_mesh_path, "res://assets/textures/corrugated_metal", Vector3(2.2, 1.6, 1), 0.42, 0.72)

	var oh := get_node_or_null(outhouse_node_path)
	if oh != null:
		var oh_mesh := oh.get_node_or_null("OuthouseBody/OuthouseMesh")
		if oh_mesh != null:
			_apply_pbr_set(oh_mesh.get_path(), "res://assets/textures/wood_planks", Vector3(1.5, 1.5, 1))

	_swap_hero_glb(outhouse_node_path, "res://assets/models/outhouse_hero.glb", "OuthouseBody/OuthouseMesh")
	# NOTE: Do not swap fpv_quadcopter.glb onto VisualRig — CarbonFPVRig is the single clean drone model.

	var items_root := get_node_or_null(supply_items_path)
	if items_root != null:
		for node_name in ITEM_GLBS:
			var item_node := items_root.get_node_or_null(node_name)
			if item_node != null:
				_swap_hero_glb(item_node.get_path(), ITEM_GLBS[node_name], "Mesh")

func load_hdri(hdr_path: String) -> void:
	var is_web_or_mobile: bool = OS.has_feature("web") or OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")
	if is_web_or_mobile:
		return
	var we := get_node_or_null(world_env_path) as WorldEnvironment
	if we == null or we.environment == null:
		return
	if not ResourceLoader.exists(hdr_path):
		return
	var tex := load(hdr_path) as Texture2D
	if tex == null:
		return
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = tex
	var sky := Sky.new()
	sky.sky_material = pano
	we.environment.sky = sky

func _apply_pbr_set(mesh_path: NodePath, folder: String, uv_scale: Vector3, rough_override: float = -1.0, metal: float = 0.0) -> void:
	var mi := get_node_or_null(mesh_path) as MeshInstance3D
	if mi == null:
		return
	var albedo_p := _find_tex(folder + "/albedo")
	if albedo_p.is_empty():
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(albedo_p)
	mat.albedo_color = Color(1.12, 1.08, 1.02)
	var norm_p := _find_tex(folder + "/normal")
	if not norm_p.is_empty():
		mat.normal_enabled = true
		mat.normal_texture = load(norm_p)
	var rough_p := _find_tex(folder + "/roughness")
	if not rough_p.is_empty():
		mat.roughness_texture = load(rough_p)
	if rough_override >= 0.0:
		mat.roughness = rough_override
	mat.metallic = metal
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mi.material_override = mat

func _find_tex(base_path: String) -> String:
	for ext in [".jpg", ".png", ".exr"]:
		if ResourceLoader.exists(base_path + ext):
			return base_path + ext
	return ""

func _swap_hero_glb(parent_path: NodePath, glb_path: String, hide_subpath: String, attach_subpath: String = "") -> void:
	if not ResourceLoader.exists(glb_path):
		return
	var parent := get_node_or_null(parent_path)
	if parent == null:
		return
	var packed := load(glb_path) as PackedScene
	if packed == null:
		return
	var attach_node := parent.get_node_or_null(attach_subpath) if not attach_subpath.is_empty() else parent
	if attach_node == null:
		attach_node = parent
	var inst := packed.instantiate()
	attach_node.add_child(inst)
	var old_mesh := parent.get_node_or_null(hide_subpath)
	if old_mesh is Node3D:
		old_mesh.visible = false
