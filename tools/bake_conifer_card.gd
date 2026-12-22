extends SceneTree
## Takes the picture of two whole trees that distant woods use: assets/textures/conifer/tree_card.png.
## Run after changing scripts/conifer_builder.gd or the bough atlas:
##   godot --path . --rendering-method gl_compatibility --script res://tools/bake_conifer_card.gd
func _initialize() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = Vector2i(2048, 2048)  # drawn large, saved at half size, so thin needles become soft coverage
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	view.add_child(world)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ConiferBuilder.CARD_M
	cam.position = Vector3(0.0, ConiferBuilder.CARD_M * 0.5, 30.0)
	view.add_child(cam)
	for i in 2:
		var tree := MeshInstance3D.new()
		tree.mesh = ConiferBuilder.mesh([0, 2][i])
		tree.position.x = ConiferBuilder.CARD_M * (i - 0.5) * 0.5
		view.add_child(tree)
	for i in 6:
		await process_frame
		RenderingServer.force_draw()
	var im := view.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	im.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	im.fix_alpha_edges()
	print("saved ", im.save_png("res://assets/textures/conifer/tree_card.png"))
	quit()
