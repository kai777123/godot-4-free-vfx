extends Node3D
## BLASTLUX Lite demo: the free pack's one node (BlastluxShockwave3D) and its three presets
## in the studio, among barrels and crates that do not react (that is the full pack).
## Space: send a wave. N: next preset. A wave also goes out by itself every WAVE_EVERY seconds.
## Command line (after --): --autotest, --noui.
##
## Self-contained on purpose: the Lite zip carries this file and the kit, not the demo's other
## scripts, so it names nothing that only the full pack has.

const P3: String = "res://addons/blastlux_fx/presets/3d/"
const PRESETS: Array[String] = ["shockwave_dust_ring", "shockwave_pressure_disc", "shockwave_heat_ripple"]
const NAMES: PackedStringArray = ["dust ring", "pressure disc", "heat ripple"]
const WAVE_EVERY: float = 3.0
## Metres the wave runs in the demo (the presets say 5-6 m; the yard here is smaller).
const WAVE_RADIUS: float = 3.6
## The paid page (build_dist checks it against listing/spec.json).
const FULL_URL: String = "https://gennai.itch.io/explosion-vfx-godot-4"
const AT: Vector3 = Vector3(0.0, 0.05, 0.0)

var stage: BlastluxDemoStage
var lite: BlastluxDemoLite
var timers: BlastluxDemoTimers
var _preset: int = 0
var _next_wave: float = 0.8


func _ready() -> void:
	stage = BlastluxDemoStage.new()
	stage.look = BlastluxDemoStage.LOOK_STUDIO
	add_child(stage)
	var props: Node3D = stage.props
	BlastluxDemoProps.barrel(props, Vector3(-2.2, 0.0, -0.6), 0.34, 0.95)
	BlastluxDemoProps.crate(props, Vector3(1.9, 0.0, 0.8), 0.8)
	BlastluxDemoProps.barrel(props, Vector3(2.6, 0.0, -1.4), 0.34, 0.95)
	stage.mannequin(Vector3(-1.4, 0.0, 1.4), props, 0.6)
	# The wave stays inside the props and well short of the camera: at the preset's 6 m the dust
	# ring reached the lens and filled the frame with a brown haze (10/31).
	stage.eye_camera(Vector3(0.0, 0.7, 0.0), 8.6, 10.0, 48.0, 2.2)
	# A soft fill over the yard: the studio's key alone left the free demo too dark to read
	# (store GIF frame 1 mean 10 of 255).
	var fill: OmniLight3D = OmniLight3D.new()
	fill.light_color = Color(1.0, 0.92, 0.82)
	fill.light_energy = 4.0
	fill.omni_range = 10.0
	fill.shadow_enabled = false
	fill.position = Vector3(0.0, 3.2, 2.2)
	props.add_child(fill)
	lite = BlastluxDemoLite.new()
	lite.url = FULL_URL
	lite.help_heading = "Free shockwave  -  one node, three presets"
	lite.add_action("Wave", "Space", KEY_SPACE, _wave, "Wave: a shockwave races out across the yard")
	lite.add_cycle("Preset", "N", KEY_N, NAMES, _on_preset, "Preset: dust ring / pressure disc / heat ripple")
	lite.autotest_steps = [func() -> void: lite.step_cycle("Preset"), _wave]
	lite.autotest_every = WAVE_EVERY
	timers = lite.make_timers()
	add_child(lite)
	lite.start()
	lite.info("Free: shockwave", "A dust ring over the ground, a pressure disc through the air, a heat ripple that bends what is behind it.",
		"wave.wave_at(point, 6.0)   # BlastluxShockwave3D")


func _process(delta: float) -> void:
	if lite == null or lite.is_paused() or lite.autotest:
		return
	_next_wave -= delta
	if _next_wave <= 0.0:
		_next_wave = WAVE_EVERY
		_wave()


func _wave() -> void:
	var scene: PackedScene = load(P3 + PRESETS[_preset] + ".tscn") as PackedScene
	if scene == null:
		return
	var w: BlastluxShockwave3D = scene.instantiate() as BlastluxShockwave3D
	if w == null:
		return
	w.autoplay = false
	w.free_when_done = true
	add_child(w)
	w.wave_at(AT, WAVE_RADIUS)


func _on_preset(i: int) -> void:
	_preset = i
