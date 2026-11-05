extends Node3D
## CINELUX Lite demo: the free pack's one node (CineluxDeathBolt3D) and its three ash bolt
## presets, cast from a hooded caster at a crate. The crate does not dissolve (that is the full
## pack); the bolt bursts into sparks where it lands. Speeds are kept slow (6 / 9 / 4 m/s) so the
## helix tail reads across the 3 m flight; the full pack's presets fly at 16. Space: cast. N: next preset. A bolt also goes
## off by itself every SHOT_EVERY seconds, so the scene never sits still.
## Command line (after --): --autotest, --noui.
##
## Self-contained on purpose: the Lite zip carries this file and the kit, not the demo's other
## scripts, so it names nothing that only the full pack has.

const P3: String = "res://addons/cinelux_fx/presets/3d/"
## The full pack's store page (the Lite band and its button point here).
const FULL_URL: String = "https://gennai.itch.io/death-dissolve-petrify-vfx-godot-4"
## The one ASH_BOLT preset and the three settings of it the Lite pack ships: speed (m/s) and size.
const PRESET: String = "bolt_cinder_curse"
const SPEEDS: Array[float] = [6.0, 9.0, 4.0]
const SIZES: Array[float] = [1.0, 0.8, 1.4]
const NAMES: PackedStringArray = ["cinder curse", "fast", "heavy"]
## Seconds between the shots that go off by themselves.
const SHOT_EVERY: float = 2.4
const GEM_REST: float = 1.0
const GEM_FLASH: float = 4.0

var stage: CineluxDemoStage
var lite: CineluxDemoLite
var timers: CineluxDemoTimers
var caster: Node3D
var crate: Node3D
var _preset: int = 0
var _next_shot: float = 0.6


func _ready() -> void:
	stage = CineluxDemoStage.new()
	stage.look = CineluxDemoStage.LOOK_STUDIO
	add_child(stage)
	crate = CineluxDemoProps.crate(stage.props, Vector3(0.5, 0.0, 0.0), 1.0)
	caster = CineluxDemoSdf.caster(stage.props, Vector3(-3.0, 0.0, 0.9), Vector3(0.5, 0.0, 0.0), Color(1.0, 0.5, 0.2))
	stage.adopt(caster)
	var fill: OmniLight3D = OmniLight3D.new()
	fill.light_color = Color(1.0, 0.86, 0.72)
	fill.light_energy = 0.55
	fill.omni_range = 2.4
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	var tip_local: Vector3 = caster.get_meta(&"tip_local")
	fill.position = tip_local + Vector3(0.0, 0.35, 0.3)
	caster.add_child(fill)
	var glow: OmniLight3D = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.82, 0.62)
	glow.light_energy = 1.3
	glow.omni_range = 7.0
	glow.shadow_enabled = false
	glow.position = Vector3(-0.2, 2.8, 1.6)
	stage.props.add_child(glow)
	stage.eye_camera(Vector3(-1.2, 0.85, 0.3), 4.3, 12.0, 46.0, 1.45)
	lite = CineluxDemoLite.new()
	lite.url = FULL_URL
	lite.help_heading = "Free death bolt  -  one node, three presets"
	lite.add_action("Cast", "Space", KEY_SPACE, _cast, "Cast: the caster sends a bolt at the crate")
	lite.add_cycle("Preset", "N", KEY_N, NAMES, _on_preset, "Preset: cinder curse / fast / heavy")
	# The kit runs the steps from the second entry on: the first press is the cast.
	lite.autotest_steps = [func() -> void: lite.step_cycle("Preset"), _cast]
	lite.autotest_every = SHOT_EVERY
	timers = lite.make_timers()
	add_child(lite)
	lite.start()
	lite.info("Free: death bolt", "A cinder bolt with a helix tail and an ash burst where it lands.",
		"bolt.fire_at(target)   # CineluxDeathBolt3D")


func _process(delta: float) -> void:
	if lite == null or lite.is_paused() or lite.autotest:
		return
	_next_shot -= delta
	if _next_shot <= 0.0:
		_next_shot = SHOT_EVERY
		_cast()


func _cast() -> void:
	var gem: ShaderMaterial = caster.get_meta(&"gem")
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: gem.set_shader_parameter("glow", v), GEM_REST, GEM_FLASH, 0.18)
	tw.tween_method(func(v: float) -> void: gem.set_shader_parameter("glow", v), GEM_FLASH, GEM_REST, 0.25)
	timers.later(0.2, _launch)


func _launch() -> void:
	var scene: PackedScene = load(P3 + PRESET + ".tscn") as PackedScene
	var bolt: CineluxDeathBolt3D = scene.instantiate() as CineluxDeathBolt3D
	bolt.autoplay = false
	bolt.free_when_done = true
	bolt.speed = SPEEDS[_preset]
	bolt.scale = Vector3.ONE * SIZES[_preset]
	add_child(bolt)
	var tip_local: Vector3 = caster.get_meta(&"tip_local")
	var from: Vector3 = caster.global_transform * tip_local
	bolt.global_position = from
	var to: Vector3 = crate.global_position + Vector3(-0.1, 0.55, 0.0)
	bolt.hit.connect(func(_p: Vector3, _n: Vector3) -> void: _crate_jolt())
	bolt.fire_at(to)


## The crate takes the hit: a quick shove and settle.
func _crate_jolt() -> void:
	if not is_instance_valid(crate):
		return
	var tw: Tween = crate.create_tween()
	tw.tween_property(crate, "position:x", 0.56, 0.06)
	tw.tween_property(crate, "position:x", 0.5, 0.25).set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)


func _on_preset(i: int) -> void:
	_preset = i
