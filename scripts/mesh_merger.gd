extends RefCounted
class_name MeshMerger

## Collapses a multi-part .glb into one mesh with one surface per material.
## The hero props are built from dozens of small parts; each part is its own draw call, and
## WebGL2 pays heavily per call. Merged meshes are cached, so repeated props share one copy.

static var _cache: Dictionary = {}

static func instantiate(res_path: String) -> Node3D:
	if not _cache.has(res_path):
		_cache[res_path] = _merge(res_path)
	var merged: ArrayMesh = _cache[res_path]
	if merged == null:
		var packed := load(res_path) as PackedScene
		return packed.instantiate() as Node3D if packed != null else null
	var root := Node3D.new()
	root.name = res_path.get_file().get_basename()
	var mi := MeshInstance3D.new()
	mi.name = "Merged"
	mi.mesh = merged
	root.add_child(mi)
	return root

## Returns null (caller keeps the original scene) for anything skinned, animated or empty.
static func _merge(res_path: String) -> ArrayMesh:
	var packed := load(res_path) as PackedScene
	if packed == null:
		return null
	var scene := packed.instantiate() as Node3D
	if scene == null:
		return null
	var out := _merge_tree(scene)
	scene.free()
	return out

static func _merge_tree(scene: Node3D) -> ArrayMesh:
	if not scene.find_children("*", "AnimationPlayer", true, false).is_empty():
		return null
	var tools: Dictionary = {}
	var parts: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	if scene is MeshInstance3D:
		parts.append(scene)
	for part: MeshInstance3D in parts:
		if part.mesh == null:
			continue
		if part.skin != null or part.mesh.get_blend_shape_count() > 0:
			return null
		var xf := Transform3D.IDENTITY
		var n: Node = part
		while n != scene:
			if n is Node3D:
				xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for s in part.mesh.get_surface_count():
			var mat: Material = part.get_active_material(s)
			if not tools.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				tools[mat] = st
			(tools[mat] as SurfaceTool).append_from(part.mesh, s, xf)
	if tools.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for mat: Material in tools:
		(tools[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh
