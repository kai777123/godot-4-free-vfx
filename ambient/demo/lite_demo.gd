extends Node3D
## The Lite demo: AtmoluxFireflies3D on its own, which is all the free pack is (SPEC "Lite").
## N changes the preset between the three Lite presets, T changes the stage, R clears the
## fireflies and lets them come back, H or ? is the help.
## Command line (after --): --autotest, --no-intro, --noui.
##
## The full pack's one line sits in its own band above the buttons, with a button to it in
## the corner (skill 5: the Lite demo says what the paid pack adds, and never less).

const DemoUi := preload("res://demo/shared/demo_ui.gd")
const P3: String = "res://addons/atmolux_fx/presets/3d/"
## The three presets the Lite pack ships. The full one has 64.
const PRESETS: Array[String] = ["fireflies_forest_night", "fireflies_meadow", "fireflies_swamp"]
const PRESET_NAMES: Array[String] = ["forest night", "meadow", "swamp"]
const THEME_NAMES: Array[StringName] = [&"FOREST_NIGHT", &"ATTIC", &"MEADOW_NOON"]
## The box the fireflies are shown in and where it stands (the fx scenes' spot).
const BOX: Vector3 = Vector3(5.0, 2.6, 4.0)
const LEAD: float = 0.5
const FULL_URL: String = "https://gennai.itch.io/light-shafts-ambient-vfx-godot-4"
## One line, not two: the shared band is 86 px tall and holds the line plus the URL
## (demo rule 2 / 8 - at 960x540 a wrapped line pushed the URL under the button bar).
const LITE_LINE: String = "The full pack adds light shafts, god rays, dust, leaves, haze, steam and 2D  -  64 presets."

## Moonlight on the night forest, for this demo only (the showcase's own night slot keeps
## the measured stage, and set_theme puts the theme's numbers back on every rebuild).
## FOREST_NIGHT is PASS.md's background L 0.04: a buyer opening the free pack saw dots on
## a black rectangle for the first seconds and could not tell what the scene was (desk QA
## 10/17). A moonlit dark-blue sky, the showcase's lifted ambient and a little more moon
## give the trees a silhouette and the ground a sheen from the very first frame; the
## fireflies are still far the brightest thing in the picture.
const NIGHT_AMBIENT: float = 0.40
const NIGHT_SUN: float = 0.75
const NIGHT_SKY_TOP: Color = Color(0.035, 0.050, 0.098)
const NIGHT_SKY_HORIZON: Color = Color(0.085, 0.112, 0.175)

var stage: AtmoluxDemoStage
var timers: AtmoluxDemoTimers
var ui: DemoUi
var fireflies: AtmoluxFireflies3D
var preset_button: PanelContainer
var theme_button: PanelContainer

var preset_i: int = 0
var theme_i: int = 0
var autotest: bool = false

var _clock: float = 0.0
var _auto_next: float = 3.0
var _auto_i: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--autotest":
			autotest = true
	if OS.has_feature("web"):
		Atmolux.quality = Atmolux.Quality.MEDIUM
	stage = AtmoluxDemoStage.new()
	add_child(stage)
	timers = AtmoluxDemoTimers.new()
	add_child(timers)
	_build_fireflies()
	_build_hud()
	# The Lite warm-up has no 2D half: the Lite pack ships no 2D node.
	var warm: AtmoluxDemoWarmup = AtmoluxDemoWarmup.new()
	warm.camera = stage.camera
	add_child(warm)


## Where the box stands on each stage.
func _box_centre() -> Vector3:
	match stage.get_theme_id():
		&"ATTIC":
			return Vector3(-0.6, 1.5, -1.4)
		&"FOREST_NIGHT":
			return Vector3(-0.8, 1.5, -2.4)
	return Vector3(-0.6, 1.5, -1.6)


func _light_stage() -> void:
	if stage.get_theme_id() != &"FOREST_NIGHT":
		return
	stage.lift_ambient(NIGHT_AMBIENT)
	stage.lift_sun(NIGHT_SUN)
	stage.lift_sky(NIGHT_SKY_TOP, NIGHT_SKY_HORIZON)


## Builds the current preset on the current stage, from the untouched scene: it appears
## LEAD seconds later.
func _build_fireflies() -> void:
	timers.clear()
	if fireflies != null:
		remove_child(fireflies)
		fireflies.queue_free()
		fireflies = null
	stage.window_count = 1
	stage.set_theme(THEME_NAMES[theme_i])
	_light_stage()
	var at: Vector3 = _box_centre()
	var scene: PackedScene = load(P3 + PRESETS[preset_i] + ".tscn") as PackedScene
	fireflies = scene.instantiate() as AtmoluxFireflies3D
	fireflies.autoplay = false
	fireflies.preview_in_editor = false
	fireflies.position = at
	fireflies.box = BOX
	fireflies.count = 160
	fireflies.brightness = 1.2
	add_child(fireflies)
	stage.frame_box(at, BOX, 0.5)
	var f: AtmoluxFireflies3D = fireflies
	timers.later(LEAD, func() -> void:
		if is_instance_valid(f):
			f.play())


func _build_hud() -> void:
	ui = DemoUi.new()
	add_child(ui)
	AtmoluxDemoCard.shrink(ui)
	preset_button = ui.add_bar_button("Preset: forest night", "N", _cycle_preset)
	theme_button = ui.add_bar_button("Stage: forest night", "T", _cycle_theme)
	ui.add_bar_button("Reset", "R", _reset)
	ui.add_bar_gap()
	ui.add_bar_button("Help", "H", ui.show_help.bind(false))
	ui.help_heading = "Free fireflies  -  one node, three presets"
	ui.help_rows = [
		{"keys": PackedStringArray(["N"]), "text": "Preset: forest night, meadow, swamp (the full pack has 64 presets)"},
		{"keys": PackedStringArray(["T"]), "text": "Stage: night forest, attic, noon meadow"},
		{"keys": PackedStringArray(["R"]), "text": "Clear the fireflies and let them come back"},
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
			_cycle_preset()
		KEY_T:
			_cycle_theme()
		KEY_R:
			_reset()


func _process(delta: float) -> void:
	_clock += delta
	if timers.paused:
		return
	if not autotest or _clock < _auto_next:
		return
	_auto_next = _clock + 2.5
	_auto_i += 1
	if _auto_i % 2 == 0:
		_cycle_theme()
	else:
		_cycle_preset()


func _cycle_preset() -> void:
	preset_i = (preset_i + 1) % PRESETS.size()
	_build_fireflies()
	_update_buttons()


func _cycle_theme() -> void:
	theme_i = (theme_i + 1) % THEME_NAMES.size()
	_build_fireflies()
	_update_buttons()


func _reset() -> void:
	_build_fireflies()


func _update_buttons() -> void:
	ui.set_button_text(preset_button, "Preset: " + PRESET_NAMES[preset_i])
	ui.set_button_text(theme_button,
		"Stage: " + str(THEME_NAMES[theme_i]).to_lower().replace("_", " "))
	ui.set_info("Free: fireflies",
		"One node, AtmoluxFireflies3D: each firefly wanders its own path and blinks on its own clock, never in step with the others. Three presets.",
		"Atmolux.play(self, \"%s\", Vector3(0, 1.5, 0))" % PRESETS[preset_i])
