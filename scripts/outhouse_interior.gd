class_name OuthouseInterior
extends Node3D
## The inside of the outhouse, one sat-down person wide. Every board is its own strip of the yard's plank
## texture with a gap beside it, so the evening shows through between them and through the moon in the door.
## The camera looks along +z at the door.

const HALF := 0.96     ## to the side walls
const FRONT := 0.92    ## to the door
const BACK := -0.95
const TOP := 2.92
const STRIPS := 13     ## boards in one tile of the plank texture
const TILE := 2.7      ## metres of board in one tile
const DEEP := 0.036    ## how thick a board is

var door: MeshInstance3D
var latch: Node3D
var roll: Node3D
var lamp: OmniLight3D

## The moon cut in the outhouse model's door, so inside and outside agree.
static func moon() -> PackedVector2Array:
	var full := PackedVector2Array()
	var bite := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		full.append(Vector2(0.0, 2.06) + Vector2.from_angle(a) * 0.26)
		bite.append(Vector2(0.11, 2.08) + Vector2.from_angle(a) * 0.22)
	return Geometry2D.clip_polygons(full, bite)[0]

## A flat moon, for the lamplight seen from the yard.
static func moon_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m := moon()
	st.set_normal(Vector3.BACK)
	var order := Geometry2D.triangulate_polygon(m)
	order.reverse()  # so it faces the yard
	for i in order: st.add_vertex(Vector3(m[i].x, m[i].y - 2.06, 0.0))
	return st.commit()

## The door's boards as flat shapes. Each is cut at the moon's middle, so no piece has a hole in it.
static func door_boards() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var n := 8
	var w := 2.0 * HALF / n
	for i in n:
		var a := -HALF + w * i + 0.006
		var b := -HALF + w * (i + 1) - 0.006
		for span: Vector2 in [Vector2(0.02 + 0.012 * (i % 3), 2.06), Vector2(2.06, 2.7)]:
			var board := PackedVector2Array([Vector2(a, span.x), Vector2(b, span.x), Vector2(b, span.y), Vector2(a, span.y)])
			for piece: PackedVector2Array in Geometry2D.clip_polygons(board, moon()):
				if not Geometry2D.is_polygon_clockwise(piece): out.append(piece)
	return out

func _init() -> void:
	name = "OuthouseInterior"

func build(wood: StandardMaterial3D, tin: StandardMaterial3D) -> void:
	var boards := wood.duplicate() as StandardMaterial3D
	boards.uv1_triplanar = false
	boards.uv1_scale = Vector3.ONE
	boards.vertex_color_use_as_albedo = true
	boards.cull_mode = BaseMaterial3D.CULL_DISABLED
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.13, 0.12, 0.115)
	iron.metallic = 0.75
	iron.roughness = 0.55

	var walls := _begin()
	var n := 9
	var w := (FRONT - BACK) / n
	for side: float in [-1.0, 1.0]:
		for i in n:
			var z := BACK + w * (i + 0.5)
			_board(walls, Vector3(side * (HALF + DEEP * 0.5), TOP * 0.5, z), Vector3(DEEP, TOP, w - 0.009), 1, i * 5 + (3 if side > 0.0 else 0))
		# the rails the boards are nailed to, and a post in each front corner
		for y: float in [0.72, 1.86]:
			_board(walls, Vector3(side * (HALF - 0.03), y, 0.0), Vector3(0.05, 0.1, FRONT - BACK), 2, int(y * 7.0))
		_board(walls, Vector3(side * (HALF - 0.045), TOP * 0.5, FRONT - 0.06), Vector3(0.09, TOP, 0.09), 1, 9)
	for i in 8:
		_board(walls, Vector3(-HALF + 0.24 * (i + 0.5), TOP * 0.5, BACK), Vector3(0.235, TOP, DEEP), 1, i * 3 + 1)
		_board(walls, Vector3(-HALF + 0.24 * (i + 0.5), 0.0, 0.0), Vector3(0.232, DEEP, FRONT - BACK), 2, i * 7)
	_board(walls, Vector3(0.0, TOP - 0.13, FRONT + 0.02), Vector3(2.0 * HALF, 0.2, 0.07), 0, 6)
	# a shelf by the right hand, with everything on it except paper
	_board(walls, Vector3(-HALF + 0.13, 1.16, 0.52), Vector3(0.24, 0.028, 0.46), 2, 4)
	for z: float in [0.36, 0.68]:
		_board(walls, Vector3(-HALF + 0.1, 1.08, z), Vector3(0.16, 0.13, 0.026), 0, 8)
	_mesh("Walls", walls, boards, self)

	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	var sheet := BoxMesh.new()
	sheet.size = Vector3(2.2, 0.02, 2.2)
	roof.mesh = sheet
	roof.material_override = tin
	roof.position = Vector3(0.0, TOP + 0.05, 0.0)
	add_child(roof)

	var planks := _begin()
	for shape in door_boards(): _cut_board(planks, shape)
	# the ledges and the brace that hold a plank door together
	_board(planks, Vector3(0.0, 0.62, -DEEP), Vector3(1.7, 0.13, 0.032), 0, 10)
	_board(planks, Vector3(0.0, 1.62, -DEEP), Vector3(1.7, 0.13, 0.032), 0, 3)
	var low := Vector3(0.76, 0.69, -DEEP)
	var high := Vector3(-0.76, 1.55, -DEEP)
	_board(planks, (low + high) * 0.5, Vector3(low.distance_to(high), 0.12, 0.03), 0, 7, Basis(Vector3.BACK, (high - low).angle_to(Vector3.LEFT) * -1.0))
	door = _mesh("Door", planks, boards, self)
	door.position.z = FRONT

	var nails := _begin()
	for y: float in [0.62, 1.62]:
		for i in 8:
			for dx: float in [-0.05, 0.05]:
				_disc(nails, Vector3(-HALF + 0.24 * (i + 0.5) + dx, y + dx * 0.5, -DEEP - 0.0175), 0.007)
	_mesh("Nails", nails, iron, door)

	latch = Node3D.new()
	latch.name = "Latch"
	latch.position = Vector3(-0.66, 1.4, FRONT - DEEP - 0.012)
	add_child(latch)
	_rod(latch, Vector3(-0.13, 0.0, 0.0), Vector3(0.13, 0.0, 0.0), 0.011, iron)
	_rod(latch, Vector3(0.07, 0.0, 0.0), Vector3(0.07, 0.035, -0.045), 0.008, iron)
	for x: float in [-0.08, 0.02, 0.12]:
		var staple := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.012
		ring.outer_radius = 0.02
		ring.rings = 16
		ring.ring_segments = 8
		staple.mesh = ring
		staple.material_override = iron
		staple.rotation.z = PI * 0.5
		staple.position = Vector3(-0.66 + x, 1.4, FRONT - DEEP - 0.012)
		add_child(staple)

	# the empty roll, on a bent wire by the left hand
	roll = Node3D.new()
	roll.name = "EmptyRoll"
	roll.position = Vector3(HALF - 0.13, 1.17, 0.44)
	add_child(roll)
	_rod(self, Vector3(HALF - 0.01, 1.26, 0.35), Vector3(HALF - 0.13, 1.17, 0.35), 0.004, iron)
	_rod(self, Vector3(HALF - 0.13, 1.17, 0.35), Vector3(HALF - 0.13, 1.17, 0.54), 0.004, iron)
	_rod(self, Vector3(HALF - 0.13, 1.17, 0.54), Vector3(HALF - 0.13, 1.2, 0.55), 0.004, iron)
	var card := StandardMaterial3D.new()
	card.albedo_color = Color(0.52, 0.41, 0.29)
	card.roughness = 0.95
	card.cull_mode = BaseMaterial3D.CULL_DISABLED
	var tube := _begin()
	_tube(tube, 0.022, 0.1)
	_mesh("Tube", tube, card, roll)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.86, 0.84, 0.79)
	paper.roughness = 1.0
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	var scrap := _begin()  # the last torn corner of it
	var edge := [0.0, 0.011, 0.004, 0.015, 0.007, 0.018, 0.009]
	for i in 6:
		var z0 := -0.045 + 0.009 * i
		scrap.set_normal(Vector3.LEFT)
		for v: Vector3 in [Vector3(-0.0235, 0.004, z0), Vector3(-0.0235, 0.004, z0 + 0.009), Vector3(-0.0265, -0.028 - edge[i + 1], z0 + 0.009),
				Vector3(-0.0235, 0.004, z0), Vector3(-0.0265, -0.028 - edge[i + 1], z0 + 0.009), Vector3(-0.0265, -0.028 - edge[i], z0)]:
			scrap.add_vertex(v)
	_mesh("Scrap", scrap, paper, roll)

	var lantern: PackedScene = load("res://assets/models/env/Lantern_01/Lantern_01_1k.gltf")
	if lantern != null:
		var l := lantern.instantiate() as Node3D
		l.name = "Lantern"
		l.position = Vector3(-HALF + 0.13, 1.175, 0.6)
		l.scale = Vector3.ONE * 0.62
		add_child(l)
	lamp = OmniLight3D.new()
	lamp.name = "LanternLight"
	lamp.light_color = Color(1.0, 0.70, 0.38)
	lamp.light_energy = 0.75
	lamp.omni_range = 4.0
	lamp.omni_attenuation = 1.3
	lamp.position = Vector3(-HALF + 0.42, 1.42, 0.42)
	add_child(lamp)
	# the evening that comes in through the moon
	var sky := OmniLight3D.new()
	sky.name = "MoonLight"
	sky.light_color = Color(0.80, 0.76, 1.0)
	sky.light_energy = 0.4
	sky.omni_range = 3.0
	sky.position = Vector3(0.25, 1.95, 0.45)
	add_child(sky)

# ---- board by board ---------------------------------------------------------------------------------------------

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _mesh(called: String, st: SurfaceTool, mat: Material, under: Node) -> MeshInstance3D:
	if mat is StandardMaterial3D and mat.normal_enabled: st.generate_tangents()
	var m := MeshInstance3D.new()
	m.name = called
	m.mesh = st.commit()
	m.material_override = mat
	under.add_child(m)
	return m

## Corners, the floor and the roof get less light than the middle of a wall.
static func _shade(at: Vector3) -> Color:
	var k := 1.0
	k *= lerpf(0.42, 1.0, smoothstep(0.0, 0.9, at.y))
	k *= lerpf(0.3, 1.0, smoothstep(0.0, 0.75, TOP - at.y))
	k *= lerpf(0.5, 1.0, smoothstep(0.0, 0.35, HALF - absf(at.x)) if absf(at.x) < HALF - 0.1 else smoothstep(0.0, 0.35, FRONT - at.z))
	return Color(k, k, k)

## A straight board: `along` is the axis its grain runs on (0 x, 1 y, 2 z), `strip` picks its piece of the texture.
static func _board(st: SurfaceTool, at: Vector3, size: Vector3, along: int, strip: int, turn := Basis.IDENTITY) -> void:
	var tint := 0.88 + 0.12 * sin(strip * 2.4)
	var steps := maxi(1, ceili(size[along] / 0.36))
	for face in 6:
		var axis := face >> 1
		var normal := Vector3.ZERO
		normal[axis] = 1.0 if face & 1 else -1.0
		if axis == along:
			_sawn_end(st, at, size, axis, normal, strip, tint, turn)
			continue
		var across := 3 - axis - along
		for s in steps:
			var quad: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var p := normal * size * 0.5
				var t := (s + c.x) / steps
				p[along] = (t - 0.5) * size[along]
				p[across] = (c.y - 0.5) * size[across]
				quad.append(at + turn * p)
				var narrow := minf(1.0, size[across] / 0.12)
				uvs.append(Vector2(t * size[along] / TILE + strip * 0.37, (strip % STRIPS + 0.05 + 0.9 * c.y * narrow) / STRIPS))
			var out := turn * normal
			var order := [0, 1, 2, 0, 2, 3]
			if (quad[1] - quad[0]).cross(quad[2] - quad[0]).dot(out) > 0.0: order = [0, 2, 1, 0, 3, 2]
			for i: int in order:
				st.set_normal(out)
				st.set_uv(uvs[i])
				st.set_color(_shade(quad[i]) * tint)
				st.add_vertex(quad[i])

static func _sawn_end(st: SurfaceTool, at: Vector3, size: Vector3, axis: int, normal: Vector3, strip: int, tint: float, turn: Basis) -> void:
	var a := (axis + 1) % 3
	var b := (axis + 2) % 3
	var quad: Array[Vector3] = []
	for c: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var p := normal * size * 0.5
		p[a] = c.x * size[a]
		p[b] = c.y * size[b]
		quad.append(at + turn * p)
	for i: int in ([0, 2, 1, 0, 3, 2] if normal[axis] > 0.0 else [0, 1, 2, 0, 2, 3]):
		st.set_normal(turn * normal)
		st.set_uv(Vector2(strip * 0.37 + 0.004 * (i & 1), (strip % STRIPS + 0.3 + 0.1 * (i >> 1)) / STRIPS))
		st.set_color(_shade(quad[i]) * tint * 0.75)
		st.add_vertex(quad[i])

## A door board that may be cut by the moon: a flat shape given some thickness.
static func _cut_board(st: SurfaceTool, shape: PackedVector2Array) -> void:
	var middle := 0.0
	for p in shape: middle += p.x / shape.size()
	var i := clampi(int((middle + HALF) / 0.24), 0, 7)
	var left := -HALF + 0.24 * i
	var strip := (i * 5 + 2) % STRIPS
	var tint := 0.88 + 0.12 * sin(strip * 2.4)
	var put := func(p: Vector2, z: float, normal: Vector3) -> void:
		st.set_normal(normal)
		st.set_uv(Vector2(p.y / TILE + strip * 0.37, (strip + 0.05 + 0.9 * (p.x - left) / 0.24) / STRIPS))
		st.set_color(_shade(Vector3(p.x * 0.8, p.y, 0.0)) * tint)
		st.add_vertex(Vector3(p.x, p.y, z))
	for k in Geometry2D.triangulate_polygon(shape):
		put.call(shape[k], -DEEP * 0.5, Vector3.FORWARD)
	for k in shape.size():
		var a := shape[k]
		var b := shape[(k + 1) % shape.size()]
		var side := (b - a).normalized()
		var out := Vector3(side.y, -side.x, 0.0)
		for v: Array in [[a, -1], [b, -1], [b, 1], [a, -1], [b, 1], [a, 1]]:
			put.call(v[0], DEEP * 0.5 * v[1], out)

static func _disc(st: SurfaceTool, at: Vector3, r: float) -> void:
	st.set_normal(Vector3.FORWARD)
	for i in 8:
		st.add_vertex(at)
		st.add_vertex(at + Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0.0) * r)
		st.add_vertex(at + Vector3(cos(TAU * (i + 1) / 8.0), sin(TAU * (i + 1) / 8.0), 0.0) * r)

## An open cardboard tube lying along z.
static func _tube(st: SurfaceTool, r: float, long: float) -> void:
	for i in 24:
		var a := Vector3(cos(TAU * i / 24.0), sin(TAU * i / 24.0), 0.0)
		var b := Vector3(cos(TAU * (i + 1) / 24.0), sin(TAU * (i + 1) / 24.0), 0.0)
		var h := Vector3(0.0, 0.0, long * 0.5)
		for v: Array in [[a, -1], [b, 1], [b, -1], [a, -1], [a, 1], [b, 1]]:
			st.set_normal(v[0])
			st.add_vertex(v[0] * r + h * v[1])

static func _rod(under: Node, a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 10
	c.rings = 1
	m.mesh = c
	m.material_override = mat
	var up := (b - a).normalized()
	m.basis = Basis(Quaternion(Vector3.UP, up))
	m.position = (a + b) * 0.5
	under.add_child(m)
