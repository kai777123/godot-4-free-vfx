extends Node3D
## The MUZZLUX Lite demo: impacts only, three surfaces. Click a panel and an impact appears
## where you clicked; R clears and starts again. Lite has no gun, no muzzle flash and no tracer,
## so the only thing on screen is the hit - which is exactly what the page says it is.
##
## This scene is written against the Lite API alone (MuzzluxImpact3D and Muzzlux.impact), so the
## same file runs in the Lite build with nothing taken out. Full-only classes are not named here.
## Command line (after --): --autotest hits every panel by itself and quits.

const P3: String = "res://addons/muzzlux_fx/presets/3d/"
## The three surfaces Lite ships. Written out here rather than read from the surface table,
## because MuzzluxSurfaces is not in Lite.
const SURFACES: Array[StringName] = [&"concrete", &"metal", &"wood"]
## The paid page. build_dist.py checks this against the slug in listing/spec.json, so the
## corner line in the Lite demo can never point somewhere the store page does not.
const FULL_URL: String = "https://gennai.itch.io/gun-shooting-vfx-godot-4"
const LITE_LINE: String = "Lite: impacts only, 3 surfaces. Full adds muzzle flashes, tracers, holes, casings, smoke, 9 surfaces, 2D  -  " + FULL_URL

var stage: MuzzluxDemoStage
var ui: MuzzluxDemoUI
var timers: MuzzluxDemoTimers
var root: Node3D
var panels: Array[StaticBody3D] = []
var impacts: Array[MuzzluxImpact3D] = []
var autotest: bool = false
var t: float = 0.0
var visitor_shot: bool = false
var last_surface: StringName = &""
var _step: int = 0
var _shown_surface: StringName = &"?"
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 77
	if OS.has_feature("web"):
		Muzzlux.quality = Muzzlux.Quality.MEDIUM
	for a: String in OS.get_cmdline_user_args():
		if a == "--autotest":
			autotest = true
	stage = MuzzluxDemoStage.new()
	add_child(stage)
	timers = MuzzluxDemoTimers.new()
	add_child(timers)
	root = Node3D.new()
	root.name = "Lite"
	add_child(root)
	_build()
	_make_ui()
	# Already playing behind the start panel, and it keeps going until the visitor clicks.
	timers.every(0.9, 0.25, _auto_shot)
	ui.start()
	if autotest:
		timers.later(6.0, func() -> void:
			print("LITE done surface=%s" % String(last_surface))
			get_tree().quit())


func _build() -> void:
	# Close enough that a hit fills a useful part of the frame. The first pass sat 9.6 m
	# back and the three panels were thumbnails across an empty room, which is the one
	# thing a page selling the look of an impact cannot afford.
	# Aimed a little below the middle of the wall, so the panels sit high enough in the
	# frame that their name plates clear the corner line at the bottom of the screen.
	stage.aim_camera(Vector3(0.0, 2.05, -0.4), Vector3(0.0, 1.5, -5.0), 52.0)
	var size: Vector3 = Vector3(2.0, 2.4, 0.3)
	for i: int in SURFACES.size():
		var at: Vector3 = Vector3((float(i) - 1.0) * 2.3, 1.8, -5.0)
		panels.append(stage.make_panel(root, at, size, SURFACES[i]))
		# One impact node per surface, each from the shipped preset for it.
		var scene: PackedScene = load(P3 + "impact_" + String(SURFACES[i]) + ".tscn") as PackedScene
		var fx: MuzzluxImpact3D = scene.instantiate() as MuzzluxImpact3D
		fx.name = "Impact_" + String(SURFACES[i])
		fx.preview_in_editor = false
		fx.autoplay = false
		root.add_child(fx)
		impacts.append(fx)
		# Warm-up: one burst each, behind the wall, while the start panel is still up, so the
		# first click does not wait for a shader to compile.
		fx.burst(at + Vector3(0.0, 0.0, -2.0), Vector3.BACK, SURFACES[i])
	# Muzzlux.impact() needs somewhere to put a fire-and-forget hit. The button uses it, so the
	# demo shows both ways of asking for an impact.
	Muzzlux.impact_parent = root


func _make_ui() -> void:
	ui = MuzzluxDemoUI.new()
	add_child(ui)
	ui.add_button("Reset", "R", _reset)
	ui.add_button("Help", "H", ui.show_help)
	ui.set_help("The free Lite version of a gun VFX pack for Godot 4: material-specific bullet impacts for concrete, metal and wood. Click a panel to put a hit on it.", [
		[["Mouse"], "Click a panel to put an impact where you clicked"],
		[["R"], "Clear and start again"],
		[["H", "?"], "Show this help again"],
	], LITE_LINE)
	_update_info()


func _update_info() -> void:
	_shown_surface = last_surface
	# Demo rule: the caption agrees with the screen. The line of code under the header
	# names the surface that was actually hit, not a fixed example.
	var shown: StringName = last_surface if last_surface != &"" else SURFACES[0]
	var hit_text: String = "   |   hit: %s" % String(last_surface) if last_surface != &"" else ""
	ui.set_header("Bullet impacts - concrete, metal, wood",
		"Click a panel: the impact knows what it hit. Chips and a dust cone on concrete, white-hot sparks on metal, long splinters on wood.",
		"Code:  Muzzlux.impact(position, normal, &\"%s\")" % String(shown),
		"Lite%s" % hit_text)
	ui.show_tip(LITE_LINE)


func _unhandled_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_R:
		_reset()
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		visitor_shot = true
		_shoot_at(mb.position)


## An impact is a one-shot and clears itself, so a reset only hands the demo back to its own
## slow loop and forgets what was last hit.
func _reset() -> void:
	visitor_shot = false
	last_surface = &""
	_update_info()
	timers.clear()
	timers.every(0.9, 0.25, _auto_shot)


func _shoot_at(screen: Vector2) -> void:
	var cam: Camera3D = stage.camera
	var from: Vector3 = cam.project_ray_origin(screen)
	var dir: Vector3 = cam.project_ray_normal(screen)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + dir * 60.0)
	var r: Dictionary = space.intersect_ray(q)
	if r.is_empty():
		return
	# Through a typed local: `as Node` on a Variant is refused by the strict check.
	var hit_object: Object = r["collider"]
	var body: StaticBody3D = hit_object as StaticBody3D
	var surface: StringName = &"concrete"
	var index: int = panels.find(body)
	if index >= 0:
		surface = SURFACES[index]
	var at: Vector3 = r["position"]
	var nrm: Vector3 = r["normal"]
	if index >= 0:
		impacts[index].burst(at, nrm, surface)
	else:
		# Anything that is not one of the three panels goes through the helper instead, which
		# is the one-line way a game asks for a hit.
		Muzzlux.impact(at, nrm, surface, root)
	last_surface = surface
	_update_info()


func _auto_shot() -> void:
	if visitor_shot:
		return
	var i: int = _step % SURFACES.size()
	_step += 1
	var panel: StaticBody3D = panels[i]
	var at: Vector3 = panel.global_position + Vector3(_rng.randf_range(-0.7, 0.7),
		_rng.randf_range(-0.8, 0.8), 0.16)
	impacts[i].burst(at, Vector3.BACK, SURFACES[i])
	last_surface = SURFACES[i]
	_update_info()


func _process(delta: float) -> void:
	t += delta
	timers.paused = ui.is_help_open()
	if last_surface != _shown_surface:
		_update_info()
