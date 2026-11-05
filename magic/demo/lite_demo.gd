extends Node3D
## The Lite demo, on the shared demo kit (GlyphluxDemoLite): the dark bolt and its impact,
## which is all the free pack is. Space fires at the statue, R resets, H or ? is help; the line
## above the buttons and the corner button say what the full pack adds and open its page.
## Command line (after --): --autotest, --no-intro, --noui, --nowarm.
##
## Progressive first load (godot-vfx-pack 2b-1b, the showcase's way in miniature): the stage
## starts on its one quick shader with no sun shadow, so the start card is on screen in the
## first frames; then one job per frame, behind the card, compiles the bolt (its head and trail,
## then its particles), the impact, the sun's shadow and each real stage material on the stage's
## own meshes (stage.lite_restore_steps), and lite_finish() ends the light mode. The card counts
## "Loading effects N / M" meanwhile and cannot be closed until the bolt and the impact are
## compiled (first_ready); after it closes, the rest shows as a small line on the page
## (demo_ui.lock_card_until, web_note.js), so a stall never lands on a bolt in flight.

## The full pack's page (pack.json itch.full_slug; build_dist checks it against the listing).
const FULL_URL: String = "https://gennai.itch.io/magic-spell-vfx-godot-4"
const P3: String = "res://addons/glyphlux_fx/presets/3d/"
## Upper left of the breastplate, off the sword: on the grip (0, 1.3) the curse's bright heart
## framed the crossguard as a dark cross (blind check 2026-10-22: "a grave cross").
## The studio figure's chest (kit 13 mannequin, 1.8 m); the bolt comes in from the back left
## of the studio (studio rollout 11/01; the stone knight and a front-left bolt until 10/31).
const CHEST: Vector3 = Vector3(-0.1, 1.33, 0.12)
const FROM: Vector3 = Vector3(-2.6, 2.2, -1.6)

var stage: GlyphluxDemoStage
var cam: Camera3D
var lite: GlyphluxDemoLite
var bolt: GlyphluxBolt3D
var knight: MeshInstance3D
var warm: WarmJobs
var _warm_b: GlyphluxBolt3D


## One small job per frame (the frame after START_DELAY), each copy kept FRAMES frames so it
## really draws; emits progress / finished for the card (demo_ui.watch_warmup).
class WarmJobs extends Node:
	signal progress(done: int, total: int)
	signal first_ready
	signal finished
	const START_DELAY: int = 3
	const FRAMES: int = 4
	var jobs: Array[Callable] = []
	## first_ready goes after this many jobs (the effects; the stage comes after).
	var first_count: int = 0
	var _frame: int = 0
	var _done: int = 0
	var _end: int = -1

	func _process(_delta: float) -> void:
		_frame += 1
		if _frame <= START_DELAY:
			return
		if _done < jobs.size():
			jobs[_done].call()
			_done += 1
			progress.emit(_done, jobs.size())
			if _done == first_count:
				first_ready.emit()
			if _done == jobs.size():
				_end = _frame + FRAMES
			return
		if _frame >= _end:
			finished.emit()
			queue_free()


func _ready() -> void:
	var progressive: bool = not OS.get_cmdline_user_args().has("--nowarm")
	stage = GlyphluxDemoStage.new()
	stage.lite_start = progressive
	stage.look = GlyphluxDemoStage.LOOK_STUDIO
	stage.glow = true
	add_child(stage)
	stage.environment.glow_intensity = 0.6
	stage.environment.glow_hdr_threshold = 1.0
	cam = stage.aim_hero_camera(Vector3.ZERO, 1.85)
	var fig_mat: ShaderMaterial = GlyphluxDemoFigure.white_material().duplicate() as ShaderMaterial
	for k: String in ["side_color", "top_color", "under_color"]:
		fig_mat.set_shader_parameter(k, Color(0.74, 0.74, 0.76))
	knight = GlyphluxDemoFigure.mannequin(self, Vector3.ZERO, 0.0, fig_mat)
	stage.adopt(knight)
	bolt = (load(P3 + "dark_bolt_orb.tscn") as PackedScene).instantiate() as GlyphluxBolt3D
	add_child(bolt)
	bolt.global_position = FROM
	# Its particle layers would draw (and compile) in the first frame: hidden until the warm-up.
	bolt.visible = not progressive
	lite = GlyphluxDemoLite.new()
	lite.url = FULL_URL
	lite.help_heading = "Free dark bolt  -  one bolt and its impact"
	lite.add_action("Fire", "Space", KEY_SPACE, _fire, "Fire: a dark bolt with its trail and impact")
	lite.add_action("Reset", "R", KEY_R, _reset, "Reset: clears the bolt in flight")
	lite.autotest_steps = [_fire]
	add_child(lite)
	lite.start()
	lite.info("Free: dark bolt",
		"A black-hearted bolt with a violet trail and its impact. In the full pack the bolt curses whatever it hits: violet veins crawl over the body.",
		"$Bolt3D.fire_at(target)")
	_warm_up(progressive)


## The page's "Preparing the effects" note (web_note.js) goes once the start card is up.
func _clear_page_note() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	JavaScriptBridge.eval("window.fxNoteDone && window.fxNoteDone()")


## The free pack's two effects drawn once, tiny and 30 m out behind the wall, so the first Space
## does not stall. Not the kit's GlyphluxDemoWarmup: that draws every preset 0.6 m in front of
## the lens, where GLYPHLUX's rings keep their size (3 frames of rings over the statue).
## `progressive`: one job per frame behind the start card (see the top of the file); otherwise
## everything at once (--nowarm, the captures).
func _warm_up(progressive: bool) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Warmup3D"
	holder.position = Vector3(0.0, 0.0, -30.0)
	holder.scale = Vector3.ONE * 0.05
	cam.add_child(holder)
	if not progressive:
		_warm_bolt(holder, true)
		_warm_impact(holder)
		get_tree().create_timer(1.0).timeout.connect(holder.queue_free)
		return
	warm = WarmJobs.new()
	warm.jobs.append(_warm_bolt.bind(holder, false))
	warm.jobs.append(_warm_bolt_particles)
	warm.jobs.append(_warm_impact.bind(holder))
	warm.first_count = warm.jobs.size()
	warm.jobs.append(stage.lite_shadow_on)
	warm.jobs.append_array(stage.lite_restore_steps())
	warm.jobs.append(stage.lite_finish)
	warm.jobs.append(stage.lite_post)
	warm.finished.connect(func() -> void:
		bolt.visible = true
		if is_instance_valid(holder):
			holder.queue_free())
	add_child(warm)
	lite.ui.watch_warmup(warm)


## The bolt's head and trail (glyphlux_bolt) in one frame; with `particles` off its particle
## layers (glyphlux_particles, another shader) wait for the next job.
func _warm_bolt(holder: Node3D, particles: bool) -> void:
	_warm_b = (load(P3 + "dark_bolt_orb.tscn") as PackedScene).instantiate() as GlyphluxBolt3D
	holder.add_child(_warm_b)
	if not particles:
		_show_particles(_warm_b, false)
	_warm_b.fire_at(holder.global_transform * Vector3(0.0, 0.0, -2.0))


func _warm_bolt_particles() -> void:
	if is_instance_valid(_warm_b):
		_show_particles(_warm_b, true)


func _show_particles(n: Node, on: bool) -> void:
	for c: Node in n.get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi == null:
			continue
		var sm: ShaderMaterial = mi.material_override as ShaderMaterial
		if sm != null and sm.shader != null and sm.shader.resource_path.ends_with("glyphlux_particles.gdshader"):
			mi.visible = on


func _warm_impact(holder: Node3D) -> void:
	var im: GlyphluxEffect3D = (load(P3 + "dark_impact.tscn") as PackedScene).instantiate() as GlyphluxEffect3D
	holder.add_child(im)
	im.trigger()


func _fire() -> void:
	if bolt.is_flying():
		return
	bolt.visible = true
	bolt.global_position = FROM
	bolt.fire_at(knight.global_transform * CHEST, knight)


func _reset() -> void:
	bolt.reset()
	bolt.global_position = FROM
