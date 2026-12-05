extends Node3D
## The free Ground Crack demo: TerraluxFissure3D on its own.
## Space tears the floor open, N changes the ground (dirt, grass, stone), R clears it.
## Command line (after --): --autotest, --no-intro, --noui.

const DemoUi := preload("res://demo/shared/demo_ui.gd")
const P3: String = "res://addons/terralux_fx/presets/3d/"
## The three grounds this free sample ships. The full pack has nine.
const SURFACES: Array[StringName] = [&"dirt", &"grass", &"stone"]
const CAM_RADIUS: float = 7.0
const CAM_LIFT: float = 0.3
const CAM_ELEVATION: float = 24.0
const FULL_URL: String = "https://gennai.itch.io/ground-rock-vfx-godot-4"
const LITE_LINE: String = "The full pack adds the ground slam, rock shards, spikes, rubble, footprints and tracks that stay, an earthquake, a crumbling floor, nine grounds and the 2D nodes  -  70 presets."

var stage: TerraluxDemoStage
var view: TerraluxDemoView
var timers: TerraluxDemoTimers
var ui: DemoUi
var fissure: TerraluxFissure3D
var ground_button: PanelContainer

var surface_i: int = 0
var autotest: bool = false

var _clock: float = 0.0
var _auto_next: float = 1.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--autotest":
			autotest = true
	if OS.has_feature("web"):
		Terralux.quality = Terralux.Quality.MEDIUM
	stage = TerraluxDemoStage.new()
	stage.look = TerraluxDemoStage.LOOK_STUDIO
	add_child(stage)
	# SPEC_look_1128 section 7: the outdoor stage, same as the main Lite demo, minus the far
	# rocks (Full-only: a TerraluxPalette and TerraluxDemoRocks).
	view = TerraluxDemoView.new(stage)
	view.set_theme(&"STONE_YARD")
	view.open_sky("dusk")
	view.frame_effect(CAM_RADIUS, Vector3(0.0, CAM_LIFT, 0.3), CAM_ELEVATION)
	timers = TerraluxDemoTimers.new()
	add_child(timers)
	var scene: PackedScene = load(P3 + "fissure_rip.tscn") as PackedScene
	fissure = scene.instantiate() as TerraluxFissure3D
	fissure.autoplay = false
	fissure.preview_in_editor = false
	add_child(fissure)
	_build_hud()
	var warm: TerraluxDemoWarmup = TerraluxDemoWarmup.new()
	warm.camera = stage.camera
	add_child(warm)
	_rip()


func _build_hud() -> void:
	ui = DemoUi.new()
	add_child(ui)
	ground_button = ui.add_bar_button("Ground: dirt", "N", _cycle_surface)
	ui.add_bar_button("Tear", "Space", _rip)
	ui.add_bar_button("Reset", "R", _reset)
	ui.add_bar_gap()
	ui.add_bar_button("Help", "H", ui.show_help.bind(false))
	ui.help_heading = "Free ground crack  -  one node, three grounds"
	ui.help_rows = [
		{"keys": PackedStringArray(["Space"]), "text": "Tear the floor open along a line"},
		{"keys": PackedStringArray(["N"]), "text": "Ground: dirt, grass, stone (the full pack has nine)"},
		{"keys": PackedStringArray(["R"]), "text": "Clear the crack"},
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
		KEY_SPACE:
			_rip()
		KEY_R:
			_reset()


func _process(delta: float) -> void:
	_clock += delta
	if timers.paused or not autotest or _clock < _auto_next:
		return
	_auto_next = _clock + 2.4
	_cycle_surface()
	_rip()


func _rip() -> void:
	fissure.rip(Vector3(-4.0, 0.0, 0.0), Vector3(4.0, 0.0, 0.6))


func _cycle_surface() -> void:
	surface_i = (surface_i + 1) % SURFACES.size()
	fissure.surface = SURFACES[surface_i]
	_update_buttons()


func _reset() -> void:
	fissure.clear()


func _update_buttons() -> void:
	ui.set_button_text(ground_button, "Ground: " + str(SURFACES[surface_i]).replace("_", " "))
	ui.set_info("Free: ground crack",
		"One node, TerraluxFissure3D: the floor tears open along a line, rock stands up beside it, grit flies off and a line of dust rolls out. Three grounds.",
		"fissure.rip(from, to)   /   Terralux.play(self, \"fissure_rip\", from)")
