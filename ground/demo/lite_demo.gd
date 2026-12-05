extends Node3D
## The Lite demo: TerraluxFootfall3D on its own, which is all the free pack is (SPEC "Lite").
## WASD or the arrow keys walk, Space jumps and lands, N changes the ground between the
## three Lite grounds, R clears, H or ? is the help.
## Command line (after --): --autotest, --no-intro, --noui.
##
## The full pack's one line sits in its own band above the buttons, with a button to it in
## the corner (skill 5: the Lite demo says what the paid pack adds, and never less).

const DemoUi := preload("res://demo/shared/demo_ui.gd")
const P3: String = "res://addons/terralux_fx/presets/3d/"
## The three grounds the Lite pack ships. The full one has nine.
const SURFACES: Array[StringName] = [&"dirt", &"grass", &"stone"]
const THEME_NAMES: Array[StringName] = [&"STONE_YARD", &"DIRT_FIELD", &"SAND_FLATS"]
## The camera stays on the figure, close (QA of 2026-10-14: at 3 m the figure and its dust
## were a smudge): 2.0 m framing, 18 degrees up, the middle 0.65 m above the floor, so the
## whole figure and its jump stay in the picture and the landing ring fills about half of it.
const CAM_RADIUS: float = 2.0
const CAM_LIFT: float = 0.65
const CAM_ELEVATION: float = 18.0
const FULL_URL: String = "https://gennai.itch.io/ground-rock-vfx-godot-4"
const LITE_LINE: String = "The full pack adds cracks that split the floor, rock shards, fissures, spikes, rubble, wheel tracks, quakes and the 2D nodes  -  61 presets, nine grounds."

var stage: TerraluxDemoStage
var view: TerraluxDemoView
var timers: TerraluxDemoTimers
var ui: DemoUi
var figure: TerraluxDemoStepper
var foot: TerraluxFootfall3D
var ground_button: PanelContainer
var theme_button: PanelContainer

var surface_i: int = 0
var theme_i: int = 0
var autotest: bool = false

var _clock: float = 0.0
var _auto_next: float = 1.2
var _auto_i: int = 0
var _cam_at: Vector3 = Vector3.ZERO


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--autotest":
			autotest = true
	if OS.has_feature("web"):
		Terralux.quality = Terralux.Quality.MEDIUM
	stage = TerraluxDemoStage.new()
	stage.look = TerraluxDemoStage.LOOK_STUDIO
	add_child(stage)
	# SPEC_look_1128 section 7: the outdoor stage (the 160 m ground floor, the far rocks and
	# the evening sun) instead of the black studio, and no tame_lights - this one has a sun.
	view = TerraluxDemoView.new(stage)
	view.set_theme(THEME_NAMES[theme_i])
	view.open_sky("dusk")
	view.frame_effect(CAM_RADIUS, Vector3(0.0, CAM_LIFT, 0.0), CAM_ELEVATION)
	timers = TerraluxDemoTimers.new()
	add_child(timers)
	var scene: PackedScene = load(P3 + "footfall_dirt.tscn") as PackedScene
	foot = scene.instantiate() as TerraluxFootfall3D
	add_child(foot)
	foot.autoplay = false
	foot.preview_in_editor = false
	TerraluxDemoView.boost_footfall(foot)
	figure = TerraluxDemoStepper.new()
	add_child(figure)
	figure.set_route(Vector3(-2.2, 0.0, 0.4), Vector3(2.2, 0.0, 0.4))
	figure.bounds = 3.4
	figure.foot_down.connect(func(pos: Vector3, _yaw: float, _left: bool) -> void:
		foot.step(pos))
	figure.landed.connect(func(pos: Vector3, fall: float) -> void: foot.land(pos, fall))
	_apply_surface()
	_build_hud()
	var warm: TerraluxDemoWarmup = TerraluxDemoWarmup.new()
	warm.camera = stage.camera
	add_child(warm)


func _build_hud() -> void:
	ui = DemoUi.new()
	add_child(ui)
	ground_button = ui.add_bar_button("Ground: dirt", "N", _cycle_surface)
	theme_button = ui.add_bar_button("Stage: stone yard", "T", _cycle_theme)
	ui.add_bar_button("Jump", "Space", _jump)
	ui.add_bar_button("Reset", "R", _reset)
	ui.add_bar_gap()
	ui.add_bar_button("Help", "H", ui.show_help.bind(false))
	ui.help_heading = "Free footstep and landing dust  -  one node, three grounds"
	ui.help_rows = [
		{"keys": PackedStringArray(["W", "A", "S", "D"]), "text": "Walk (the arrow keys work too). Every step makes its own dust."},
		{"keys": PackedStringArray(["Space"]), "text": "Jump: the landing throws a wider, flatter ring"},
		{"keys": PackedStringArray(["N"]), "text": "Ground: dirt, grass, stone (the full pack has nine)"},
		{"keys": PackedStringArray(["T"]), "text": "Stage: stone yard, dirt field, sand flats"},
		{"keys": PackedStringArray(["R"]), "text": "Clear the dust"},
		{"keys": PackedStringArray(["H", "?"]), "text": "Show this help again"},
	]
	ui.add_lite_line(LITE_LINE, FULL_URL)
	ui.add_full_link("Get the full pack", FULL_URL)
	_update_buttons()
	ui.show_intro_once()
	if ui.is_help_open():
		timers.paused = true
		ui.help_closed.connect(func() -> void: timers.paused = false)


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_N:
			_cycle_surface()
		KEY_T:
			_cycle_theme()
		KEY_SPACE:
			_jump()
		KEY_R:
			_reset()


func _process(delta: float) -> void:
	_clock += delta
	if timers.paused:
		return
	var dir: Vector3 = Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	figure.free_dir = dir
	_follow(delta)
	if not autotest or _clock < _auto_next:
		return
	_auto_next = _clock + 2.0
	_auto_i += 1
	if _auto_i % 2 == 0:
		_cycle_surface()
	else:
		_jump()


## Eases the camera after the figure (it walks up to 3.4 m from the middle).
func _follow(delta: float) -> void:
	var target: Vector3 = Vector3(figure.ground_point().x, 0.0, figure.ground_point().z)
	_cam_at = _cam_at.lerp(target, clampf(delta * 2.5, 0.0, 1.0))
	view.frame_effect(CAM_RADIUS, _cam_at + Vector3(0.0, CAM_LIFT, 0.0), CAM_ELEVATION)


func _jump() -> void:
	figure.jump(1.1)


func _cycle_surface() -> void:
	surface_i = (surface_i + 1) % SURFACES.size()
	_apply_surface()
	_update_buttons()


func _cycle_theme() -> void:
	theme_i = (theme_i + 1) % THEME_NAMES.size()
	view.set_theme(THEME_NAMES[theme_i])
	_apply_surface()
	_update_buttons()


func _apply_surface() -> void:
	foot.surface = SURFACES[surface_i]


func _reset() -> void:
	foot.reset()


func _update_buttons() -> void:
	ui.set_button_text(ground_button,
		"Ground: " + str(SURFACES[surface_i]).replace("_", " "))
	ui.set_button_text(theme_button,
		"Stage: " + str(THEME_NAMES[theme_i]).to_lower().replace("_", " "))
	ui.set_info("Free: footstep and landing dust",
		"One node, TerraluxFootfall3D: a puff per step, a wider ring on landing, and grit that bounces. Three grounds.",
		"Terralux.step(self, foot_position)   /   Terralux.land(self, foot, 7.0)")
