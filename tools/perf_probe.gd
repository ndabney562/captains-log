extends SceneTree
## Render-cost probe. Run on a real GPU (not --headless):
##   godot --path . --rendering-method gl_compatibility --script tools/perf_probe.gd
## Prints triangles, draw calls and frame time for the homestead scene.
## Add `-- --max-prims=N` to exit 1 when the scene draws more than N triangles.

const WARMUP := 60
const SAMPLES := 90
var _n := 0
var _t0 := 0
var _prims := 0
var _draws := 0

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(1280, 800))
	change_scene_to_file("res://scenes/homestead_main.tscn")

func _process(_d: float) -> bool:
	_n += 1
	if _n == 5:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--cam="):  # --cam=x,y,z,tx,ty,tz : free camera, HUD hidden
				var v := a.get_slice("=", 1).split_floats(",")
				if v.size() != 6:
					push_error("--cam needs six numbers: x,y,z,tx,ty,tz")
					quit(1)
					return true
				var cam := Camera3D.new()
				root.add_child(cam)
				cam.look_at_from_position(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
				cam.make_current()
				for l in current_scene.find_children("*", "CanvasLayer", true, false):
					l.visible = false
	if _n == WARMUP:
		_t0 = Time.get_ticks_usec()
	if _n > WARMUP:
		_prims = maxi(_prims, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		_draws = maxi(_draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if _n < WARMUP + SAMPLES:
		return false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			root.get_texture().get_image().save_png(a.get_slice("=", 1))
	var ms := float(Time.get_ticks_usec() - _t0) / 1000.0 / SAMPLES
	print("PERF method=%s prims=%d draws=%d frame_ms=%.1f fps=%.1f" % [RenderingServer.get_current_rendering_method(), _prims, _draws, ms, 1000.0 / ms])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--max-prims=") and _prims > int(a.get_slice("=", 1)):
			print("PERF FAIL: over the triangle budget")
			quit(1)
			return false
	quit(0)
	return false
