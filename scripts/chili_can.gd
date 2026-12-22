class_name ChiliCan
extends PayloadItem
## A two-dollar can of chili: a turned steel can with a ribbed wall, rolled rims and a paper label.

const R := 0.13
const H := 0.34

func _init() -> void:
	name = "Item_Chili"
	item_id = "chili"
	display_name = "Store-bought chili"
	item_mass_kg = 0.45
	is_water_sensitive = false
	add_to_group("payload_items")
	add_to_group(ShaderWarmup.GROUP)

func _ready() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.71, 0.69)
	steel.metallic = 1.0
	steel.roughness = 0.34
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = load("res://assets/textures/chili_label.png")
	paper.roughness = 0.62
	paper.metallic_specular = 0.35
	var y := H * 0.5
	# radius and height, from the middle of the lid out, down the wall and in under the base
	var can: Array[Vector2] = [Vector2(0.0, y - 0.012), Vector2(R * 0.55, y - 0.012), Vector2(R * 0.58, y - 0.008), Vector2(R * 0.84, y - 0.008), Vector2(R * 0.88, y - 0.014),
		Vector2(R * 0.93, y - 0.014), Vector2(R * 0.955, y), Vector2(R * 1.02, y), Vector2(R * 1.035, y - 0.006), Vector2(R * 1.02, y - 0.013), Vector2(R * 0.985, y - 0.018),
		Vector2(R * 0.985, -y + 0.018), Vector2(R * 1.02, -y + 0.013), Vector2(R * 1.035, -y + 0.006), Vector2(R * 1.02, -y), Vector2(R * 0.95, -y), Vector2(R * 0.9, -y + 0.01), Vector2(0.0, -y + 0.01)]
	_add(_turned(can), steel)
	var label: Array[Vector2] = []
	for i in 25:
		var t := i / 24.0
		label.append(Vector2(R * (1.0 + 0.006 * cos(t * TAU * 6.0)), lerpf(y - 0.024, -y + 0.024, t)))
	_add(_turned(label), paper)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = R
	shape.height = H
	col.shape = shape
	add_child(col)
	super()

func _add(mesh: Mesh, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	add_child(m)

static func _turned(line: Array[Vector2]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 40
	for i in line.size():
		var before := line[maxi(i - 1, 0)]
		var after := line[mini(i + 1, line.size() - 1)]
		var along := (after - before).normalized()
		for j in N + 1:
			var a := TAU * j / N
			st.set_normal(Vector3(-along.y * cos(a), along.x, -along.y * sin(a)))
			st.set_uv(Vector2(1.0 - float(j) / N, float(i) / (line.size() - 1)))
			st.add_vertex(Vector3(line[i].x * cos(a), line[i].y, line[i].x * sin(a)))
	for i in line.size() - 1:
		for j in N:
			var a := i * (N + 1) + j
			var b := a + N + 1
			for k in [a, a + 1, b, a + 1, b + 1, b]: st.add_index(k)
	st.generate_tangents()
	return st.commit()
