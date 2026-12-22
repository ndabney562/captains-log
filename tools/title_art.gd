extends SceneTree
## Takes the pictures the web page shows while the game downloads: the title view without its words.
## Run it again whenever the outhouse, the trees or the light change:
##   godot --rendering-method gl_compatibility --path . --script res://tools/title_art.gd   then   python3 tools/title_art.py

const SIZES := {"wide": Vector2i(2160, 900), "tall": Vector2i(1200, 1200)}

func _initialize() -> void:
	create_timer(60.0, true).timeout.connect(quit.bind(1))
	await process_frame
	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	for i in 60: await process_frame
	var md: MissionDirector = yard.get_node("MissionDirector")
	md.show_title()
	md.hud.visible = false
	md._title_time = 0.0
	for id: String in SIZES:
		root.size = SIZES[id]
		for i in 20: await process_frame
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("user://title_%s.png" % id)
	print(ProjectSettings.globalize_path("user://"))
	quit()
