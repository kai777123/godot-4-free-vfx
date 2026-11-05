extends Node3D
## The Lite demo, on the shared demo kit (VulnaluxDemoLite): a hit with no blood in it - sparks and
## dust where a hit lands on a white mannequin statue, every 1.2 seconds. That is all the free
## pack is: an impact and a spray with blood_mode OFF and the "spark" palette. Space hits at once,
## R resets, H or ? is help; the line above the buttons and the corner button say what the full
## pack adds and open its page.
## Command line (after --): --autotest, --no-intro, --noui, --nowarm.
##
## Progressive first load (godot-vfx-pack 2b-1b in miniature, as magic's lite_demo): the stage
## starts on its one quick shader with no sun shadow so the start card is on screen at once; then
## one job per frame, behind the card, draws the free pack's effects tiny and 30 m out behind the
## wall, the sun's shadow and each real stage material, and lite_finish() ends the light mode.
## Only what is in the Lite pack is drawn (an impact and a spray): nothing of the full pack is
## named here.

const FULL_URL: String = "https://gennai.itch.io/blood-hit-vfx-godot-4"
const P3: String = "res://addons/vulnalux_fx/presets/3d/"
## Where on the statue (local) the hits land: chest, left shoulder, belly, right shoulder.
const SPOTS: Array[Vector3] = [Vector3(0.02, 1.36, 0.2), Vector3(-0.2, 1.46, 0.12),
	Vector3(0.0, 1.05, 0.18), Vector3(0.2, 1.46, 0.12)]
const HIT_EVERY: float = 1.2

var stage: VulnaluxDemoStage
var cam: Camera3D
var lite: VulnaluxDemoLite
var statue: MeshInstance3D
var impact_spark: VulnaluxImpact3D
var impact_dust: VulnaluxImpact3D
var spray: VulnaluxSpray3D
var warm: WarmJobs
var _hits: int = 0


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
	stage = VulnaluxDemoStage.new()
	stage.lite_start = progressive
	add_child(stage)
	VulnaluxDemoDusk.apply(stage)
	VulnaluxDemoDusk.key_brazier(stage)
	cam = stage.aim_hero_camera(Vector3.ZERO, 1.9)
	statue = stage.mannequin(Vector3.ZERO)
	# Step 8: on the web the effect nodes are made by the first warm-up job, behind the start
	# card (made here, they warmed themselves on the first frame: 6.7 s before the card showed).
	if not progressive:
		_make_effects()
	lite = VulnaluxDemoLite.new()
	lite.url = FULL_URL
	lite.line = "Full pack: a hit leaves a wound that bleeds, drips and pools on the floor."
	lite.help_heading = "Free hit sparks  -  sparks and dust where a hit lands"
	lite.add_action("Hit", "Space", KEY_SPACE, _hit, "Hit: sparks and dust on the statue")
	lite.add_action("Reset", "R", KEY_R, _reset, "Reset: clears the effects")
	add_child(lite)
	lite.make_timers().every(HIT_EVERY, 0.6, _hit)
	lite.start()
	lite.info("Free: hit sparks",
		"A hit with no blood in it: a flash, a ring, sparks and dust, every 1.2 seconds. The full pack leaves a wound where it hits.",
		"$Impact3D.burst(point, dir)   $Spray3D.burst(point, dir)")
	_warm_up(progressive)
	if OS.has_feature("web"):
		_clear_page_note()


func _make_effects() -> void:
	if impact_spark != null:
		return
	impact_spark = _make_impact("impact_metal_spark")
	impact_dust = _make_impact("impact_blunt_dust")
	spray = (load(P3 + "spray_sparks.tscn") as PackedScene).instantiate() as VulnaluxSpray3D
	_lock_bloodless(spray)
	add_child(spray)


## The free pack's looks are bloodless whatever Vulnalux.blood says: blood_mode OFF, palette spark.
func _lock_bloodless(n: VulnaluxEffect3D) -> void:
	n.blood_mode = Vulnalux.BloodMode.OFF
	n.palette = Vulnalux.default_palette("spark")


func _make_impact(preset: String) -> VulnaluxImpact3D:
	var n: VulnaluxImpact3D = (load(P3 + preset + ".tscn") as PackedScene).instantiate() as VulnaluxImpact3D
	_lock_bloodless(n)
	add_child(n)
	return n


## The page's "Preparing the effects" note (web_note.js) goes once the start card is up.
func _clear_page_note() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	JavaScriptBridge.eval("window.fxNoteDone && window.fxNoteDone()")


## The free pack's effects drawn once, tiny and 30 m out behind the wall, so the first hit does
## not stall. `progressive`: one job per frame behind the start card; otherwise everything at
## once (--nowarm, the captures).
func _warm_up(progressive: bool) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "Warmup3D"
	holder.position = Vector3(0.0, 0.0, -30.0)
	holder.scale = Vector3.ONE * 0.05
	cam.add_child(holder)
	if not progressive:
		_warm_effect(holder, "impact_metal_spark")
		_warm_effect(holder, "impact_blunt_dust")
		_warm_effect(holder, "spray_sparks")
		get_tree().create_timer(1.0).timeout.connect(holder.queue_free)
		return
	warm = WarmJobs.new()
	# Step 8: the sun's shadow and the waiting lights first, while only the quick shader is
	# compiled, so the lit effects compile once with the final lights (warmed before them, the
	# first real hit after the warm-up compiled them again: 8 s).
	warm.jobs.append(stage.lite_shadow_on)
	warm.jobs.append(stage.lite_lights_on)
	warm.jobs.append(_make_effects)
	warm.jobs.append(_warm_effect.bind(holder, "impact_metal_spark"))
	warm.jobs.append(_warm_effect.bind(holder, "impact_blunt_dust"))
	warm.jobs.append(_warm_effect.bind(holder, "spray_sparks"))
	warm.first_count = warm.jobs.size()
	# Step 8 (magic 10b): the real materials back on their own meshes, one shader per job; the
	# torch flame (not on the stage yet) on a quad.
	for step: Callable in stage.lite_restore_steps():
		warm.jobs.append(step)
	warm.jobs.append(_warm_material.bind(holder, VulnaluxDemoProps.flame_material()))
	warm.jobs.append(stage.lite_finish)
	# Step 8: one real hit on the statue, still inside the warm-up: the first hit after the card
	# closed (the timers wait for it) compiled what the tiny copies never drew - the hit's light on
	# the statue and the floor - in one 7.7 s frame.
	warm.jobs.append(_hit)
	warm.finished.connect(func() -> void:
		if is_instance_valid(holder):
			holder.queue_free())
	add_child(warm)
	lite.ui.watch_warmup(warm)
	lite.ui.lock_card_until(warm, &"first_ready")


func _warm_effect(holder: Node3D, preset: String) -> void:
	var n: VulnaluxEffect3D = (load(P3 + preset + ".tscn") as PackedScene).instantiate() as VulnaluxEffect3D
	_lock_bloodless(n)
	holder.add_child(n)
	n.trigger()


func _warm_material(holder: Node3D, mat: Material) -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1.6, 1.6)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	holder.add_child(mi)
	get_tree().create_timer(0.2).timeout.connect(mi.queue_free)


func _hit() -> void:
	if impact_spark == null:
		return
	var local: Vector3 = SPOTS[_hits % SPOTS.size()]
	var p: Vector3 = statue.global_transform * local
	var back: Vector3 = cam.global_position - p
	back.y *= 0.3
	var normal: Vector3 = back.normalized()
	var dir: Vector3 = -normal
	var use_dust: bool = _hits % 2 == 1
	_hits += 1
	if use_dust:
		impact_dust.burst(p, dir, 1.0, normal)
	else:
		impact_spark.burst(p, dir, 1.0, normal)
		spray.burst(p, dir, normal, 0.8)


func _reset() -> void:
	if impact_spark == null:
		return
	impact_spark.reset()
	impact_dust.reset()
	spray.reset()
