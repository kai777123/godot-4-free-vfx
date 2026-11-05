extends Node3D
## The Lite demo, on the shared demo kit (UndaluxDemoLite): UndaluxProjectile3D's water bolt
## on its own, which is all the free pack is. Space fires at the crate, R resets, H or ? is
## help. Command line (after --): --autotest, --no-intro, --noui.

const P3: String = "res://addons/undalux_fx/presets/3d/"
const BOLT_PRESET: String = "projectile_bolt"
const FULL_URL: String = "https://gennai.itch.io/water-splash-vfx-godot-4"

var stage: UndaluxDemoStage
var cam: Camera3D
var lite: UndaluxDemoLite
var bolt: UndaluxProjectile3D
var target: MeshInstance3D


func _ready() -> void:
	stage = UndaluxDemoStage.new()
	add_child(stage)
	cam = stage.aim_camera(Vector3(0.0, 1.3, 3.2), Vector3(0.0, 0.6, -1.2), 50.0)
	target = stage.crate_detailed(Vector3(0.0, 0.0, -2.4), 0.9)
	var scene: PackedScene = load(P3 + BOLT_PRESET + ".tscn") as PackedScene
	bolt = scene.instantiate() as UndaluxProjectile3D
	bolt.position = Vector3(0.0, 0.9, 0.5)
	bolt.autoplay = false
	bolt.preview_in_editor = false
	add_child(bolt)
	lite = UndaluxDemoLite.new()
	lite.url = FULL_URL
	lite.help_heading = "Free water bolt  -  one node, one shape"
	lite.add_help_row(PackedStringArray(["Space"]), "Fire a water bolt at the crate")
	lite.add_action("Fire", "Space", KEY_SPACE, _fire, "Fire: launches a water bolt, splashing where it lands")
	lite.add_action("Reset", "R", KEY_R, _reset, "Reset: clears the bolt in flight")
	lite.autotest_steps = [_fire]
	add_child(lite)
	lite.start()
	lite.info("Free: water bolt",
		"One node, UndaluxProjectile3D: a round water bolt with a drip trail and an impact splash. The full pack adds soaking, jets and more.",
		"$Projectile3D.fire(Vector3.FORWARD)")
	var warm: UndaluxDemoWarmup = UndaluxDemoWarmup.new()
	warm.camera = cam
	warm.do_2d = false
	add_child(warm)


func _fire() -> void:
	bolt.fire(Vector3(0.0, -0.1, -1.0).normalized())


func _reset() -> void:
	if bolt.has_method(&"reset"):
		bolt.call(&"reset")
