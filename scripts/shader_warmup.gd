class_name ShaderWarmup
extends Node
## Draws the whole yard once, small and off screen, while the menu is up. A browser builds a shader the first
## time something is drawn with it, or lit by a new mix of lamps, and that froze the flight for about a second.
## Anything hidden until the flight starts has to join GROUP so that it is drawn here too.

const GROUP := &"first_seen_in_flight"
## Omni lamp, spot lamp, spot shadow.
const LAMPS := [[false, false, false], [true, false, false], [false, true, false], [true, true, false],
	[false, true, true], [true, true, true]]
const FRAMES_EACH := 2

var camera := Camera3D.new()
var omni := OmniLight3D.new()
var spot := SpotLight3D.new()
## One-off effects made only to be drawn here. They are freed at the end.
var extra: Array[Node] = []

## The yard's own lamps and whether each was on. They are off meanwhile, so that every mix below is exact.
var lamps_before := {}

var _view := SubViewport.new()
var _frame := 0
var _shown := {}
var _modes := {}

func was_visible(n: Node3D) -> bool:
	return _shown[n][0]

func _ready() -> void:
	name = "ShaderWarmup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000  # after the scripts that hide these effects every frame
	_view.size = Vector2i(64, 64)
	_view.msaa_3d = get_viewport().msaa_3d
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 400.0
	camera.far = 200.0
	camera.position = Vector3(0.0, 60.0, -20.0)  # within reach of the sun's shadow
	camera.rotation_degrees.x = -90.0
	_view.add_child(camera)
	for lamp: Light3D in [omni, spot]:
		lamp.light_energy = 0.0001  # counts as a lamp but cannot be seen
		lamp.position = camera.position
		lamp.rotation_degrees.x = -90.0
		_view.add_child(lamp)
	omni.omni_range = 400.0
	spot.spot_range = 400.0
	spot.spot_angle = 80.0  # from 60 m up this lights 340 m around, past the corners of the picture
	for n in get_tree().get_nodes_in_group(GROUP):
		_shown[n] = [n.visible, n.emitting if n is GPUParticles3D else false]
	for lamp in get_parent().get_parent().find_children("*", "Light3D", true, false):
		if not lamp is DirectionalLight3D and lamp != omni and lamp != spot:
			lamps_before[lamp] = lamp.visible
	# The menu pauses the game, and a paused effect never builds the shader that moves it.
	for p in get_parent().get_parent().find_children("*", "GPUParticles3D", true, false):
		_modes[p] = p.process_mode
		p.process_mode = Node.PROCESS_MODE_ALWAYS
	_cover_screen()
	_show_all()

## Each step can stop the picture for up to a second, so PLAY waits until they are done.
func _cover_screen() -> void:
	var cover := CanvasLayer.new()
	cover.layer = 100
	add_child(cover)
	var back := ColorRect.new()
	back.color = Color("0b1508")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	var text := UiLook.column(6)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.add_child(UiLook.title("Captain's Log", 54))
	text.add_child(UiLook.words("Getting the yard ready…", 18))
	cover.add_child(text)
	get_tree().root.gui_disable_input = true

func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	get_tree().root.gui_disable_input = false
	# On the web a picture of the title covers all this until now (tools/web_loader.js, whenReady).
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.captainsLogIsReady = true; if (window.captainsLogReady) window.captainsLogReady();", true)

func _process(_delta: float) -> void:
	_frame += 1
	if _frame >= LAMPS.size() * FRAMES_EACH:
		for n in _shown:
			n.visible = _shown[n][0]
			if n is GPUParticles3D: n.emitting = _shown[n][1]
		for lamp in lamps_before: lamp.visible = lamps_before[lamp]
		for p in _modes:
			if is_instance_valid(p): p.process_mode = _modes[p]
		for n in extra:
			if is_instance_valid(n): n.queue_free()
		queue_free()
		return
	_show_all()

func _show_all() -> void:
	var mix: Array = LAMPS[_frame / FRAMES_EACH]
	for lamp in lamps_before: lamp.visible = false
	omni.visible = mix[0]
	spot.visible = mix[1]
	spot.shadow_enabled = mix[2]
	for n in _shown:
		n.visible = true
		if n is GPUParticles3D: n.emitting = true
