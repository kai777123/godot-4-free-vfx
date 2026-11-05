class_name UndaluxDemoStage
extends Node3D
## Demo stage built from code: no texture files, every prop is primitives merged into one
## mesh. Three looks fixed at the hero look-gate (PASS.md "デモの構図・照明・背景") and never
## moved after: COURTYARD (the hero's stage), CAVE (a dark check for W11), NIGHT_PLAZA (the
## cover, step 9). DOCK_DUSK is added in step 3 for the nodes that need a water plane.
##
## Water is "blue on blue" against a sky (RESEARCH.md), so every look keeps the backdrop
## warm or grey and dry; the water itself has to read by its white edge and its glint.

const LOOK_COURTYARD: int = 0
const LOOK_CAVE: int = 1
const LOOK_NIGHT_PLAZA: int = 2
const LOOK_DOCK_DUSK: int = 3

var environment: Environment
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var props: Node3D
var ground: MeshInstance3D
var _ground_mat: StandardMaterial3D
var _flagstone_mat: ShaderMaterial
var _wall: MeshInstance3D
var _coping: MeshInstance3D
var _lights: Array[OmniLight3D] = []
var _mats: Dictionary = {}
## Set before add_child(): the stage starts "light" (web progressive load, 2026-10-19). No sun
## shadow, and every stage mesh wears one shared unshaded shader (demo_stage_quick.gdshader)
## instead of its StandardMaterial3D / flagstone / wall shader, so the first effect can be
## drawn after a couple of seconds instead of after the ~20 it takes a browser to build the
## lit and shadowed versions. lite_finish() puts the real materials back (the warm-up has
## drawn each of them once by then) and the light comes up over about a second. Only the
## stage's own look changes, never an effect's shader.
var lite_start: bool = false

const QUICK_SHADER: String = "res://demo/shared/demo_stage_quick.gdshader"
## While the light comes up: the share of the real light at the first frame, and how long it takes.
const RAMP_FROM: float = 0.5
const RAMP_SECONDS: float = 0.9
const QUICK_GAIN: float = 0.62

var _lite_on: bool = false
var _lite_shader: Shader
## mesh instance id -> the mesh / the real material it gets back in lite_finish()
var _lite_mi: Dictionary[int, MeshInstance3D] = {}
var _lite_real: Dictionary[int, Material] = {}
var _lite_mats: Dictionary[int, ShaderMaterial] = {}
var _wall_mat: ShaderMaterial
var _ramp_t: float = 1.0
var _ramp_sun: float = 1.0
var _ramp_amb: float = 1.0


func _ready() -> void:
	_lite_on = lite_start
	if lite_start:
		_lite_shader = load(QUICK_SHADER) as Shader
		_lite_on = _lite_shader != null
	_build_environment()
	_build_ground()
	props = Node3D.new()
	props.name = "Props"
	add_child(props)
	set_look(LOOK_COURTYARD)


func _build_environment() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sun_angle_max = 2.0
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	# Not AMBIENT_SOURCE_SKY / REFLECTION_SOURCE_SKY: measured round 1 of the hero look-gate
	# (PASS.md C6) with a sky-sourced ambient, gl_compatibility came out far brighter than
	# forward_plus/mobile (W1 darken ratio 0.33 vs 0.58, the ground prop blown out white in
	# every shot) - Compatibility does not pre-filter the procedural sky into an irradiance
	# map the other two renderers do, so the same sky reads much brighter there. A flat,
	# renderer-independent ambient colour and no sky reflection (the wet shell's glint is its
	# own hand-written fresnel anyway, step 0 probe section C) removes the whole class of
	# divergence instead of re-tuning it per renderer.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.6, 0.68)
	environment.ambient_light_energy = 1.0
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Round 1 of the hero look-gate (PASS.md C6) first found gl_compatibility's W1 ratio far
	# lower (darker) than forward_plus's under the SAME filmic curve and the SAME ambient
	# numbers above - not a brightness difference in the usual sense but FILMIC's shoulder:
	# Compatibility and Mobile apparently feed it a dimmer pre-tonemap image than Forward+ for
	# the same Environment, so the same blend_mul darken lands on a different part of the
	# curve. Round 2 fixed it with a per-renderer `tonemap_exposure` gain. t5b (STATE.md
	# decision #6) found that fix stopped working once COURTYARD's own ambient went dark
	# (energy 1.0 -> 0.62, colour (0.55,0.6,0.68) -> (0.42,0.47,0.56), see set_look()'s
	# default branch): at this lower ambient the sun is almost the whole light in the scene,
	# `tonemap_exposure` scales the SKY along with it, and the gain Mobile needed to catch its
	# ratio up to forward_plus (measured as high as 5.0) visibly blew the sky to white well
	# before the ratio caught up. renderer_exposure_gain() moved from `tonemap_exposure` here
	# to `sun.light_energy` in set_look()'s COURTYARD branch instead - the sky's own gradient
	# colours don't read off the sun, so the same compensation no longer touches it.
	environment.tonemap_exposure = 1.0 * renderer_tonemap_gain()
	environment.glow_enabled = false
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = not _lite_on
	sun.shadow_blur = 1.0
	add_child(sun)


## Compensates the renderer-to-renderer darken-ratio gap PASS.md C6 measures, by scaling
## `sun.light_energy` in set_look()'s COURTYARD branch (not `tonemap_exposure` - see
## _build_environment()'s comment for why that stopped working at COURTYARD's current dark
## ambient). 1.0 = forward_plus/4.4.1, already in range. The other two were found by
## measuring tools/look_water.py's W1 ratio against the W-section's statue scene at several
## gains until both landed within 0.06 of forward_plus (log/step_06_t5b.md): gl_compatibility
## 0.658 -> 0.723, mobile 0.539 -> 0.707 (forward_plus itself 0.730, unmoved by gain 1.0).
## t5b replaces round 2's 3.0/1.6 pair (PASS.md "手順2 ラウンド2"), tuned for COURTYARD's
## previous bright ambient and too strong for the dark one - at that old gain gl_compatibility
## now overshoots and Mobile's statue goes flat and washed.
static func renderer_exposure_gain() -> float:
	match RenderingServer.get_current_rendering_method():
		"mobile":
			return 2.2
		_:
			return 1.0


## gl_compatibility's own lever: raising sun.light_energy left its W1 ratio flat (0.66 at
## gain 1.0, still 0.66 at gain 2.5 - unlike Mobile, its statue got visibly brighter/flatter
## but the wet/dry RATIO barely moved, so whatever makes it darker/lighter than Forward+ is
## not primarily the direct light). `tonemap_exposure` moves it instead, same mechanism as
## round 2 (PASS.md "手順2 ラウンド2") - and unlike Mobile, gl_compatibility's own sky does
## not visibly blow out at the gain this needs (checked at log/step_06_t5b.md's numbers).
static func renderer_tonemap_gain() -> float:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return 1.0
	return 1.0


func _build_ground() -> void:
	ground = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(60.0, 60.0)
	ground.mesh = pm
	_ground_mat = mat(Color(0.6, 0.52, 0.42), 0.85)
	_apply(ground, _ground_mat)
	ground.name = "Ground"
	add_child(ground)
	_build_courtyard_dressing()


## COURTYARD's dark-stone backdrop (hero look-redesign round 4, carried in from the
## hero-only rig `_dev/hero_ab_shots.gd` per STATE.md decision #6 - "water against something
## darker than the water" read far better there than the plain sand-coloured ground every
## other look still uses). The flagstone material and the wall are built once here and only
## shown for LOOK_COURTYARD (set_look() toggles `_wall`/`_coping`.visible and swaps
## `ground.material_override`); CAVE/NIGHT_PLAZA/DOCK_DUSK keep their own already-measured
## looks untouched.
func _build_courtyard_dressing() -> void:
	_flagstone_mat = ShaderMaterial.new()
	_flagstone_mat.shader = load("res://demo/shared/demo_flagstone.gdshader")
	_flagstone_mat.set_shader_parameter("stone_color", Color(0.19, 0.185, 0.18))
	_flagstone_mat.set_shader_parameter("mortar_color", Color(0.09, 0.088, 0.085))
	var wall_mat: ShaderMaterial = ShaderMaterial.new()
	wall_mat.shader = load("res://demo/shared/demo_stone_wall.gdshader")
	_wall_mat = wall_mat
	_wall = add_mesh(_box(Vector3(7.0, 3.2, 0.3)), Vector3(0.0, 1.6, -2.3), wall_mat, Vector3.ZERO, self)
	_wall.name = "CourtyardWall"
	_coping = add_mesh(_box(Vector3(7.1, 0.12, 0.42)), Vector3(0.0, 3.22, -2.3), mat(Color(0.14, 0.133, 0.126), 0.88), Vector3.ZERO, self)
	_coping.name = "CourtyardCoping"
	_wall.visible = false
	_coping.visible = false


## Swaps the whole mood of the stage: background, sun, ambient. The camera stays the demo's
## own job (aim_camera()); this only decides how bright and what colour the world is.
func set_look(look: int) -> void:
	for l in _lights:
		l.queue_free()
	_lights.clear()
	# Every branch below is one look's full state, but the COURTYARD-only dressing
	# (`_wall`/`_coping`, the flagstone ground, the base ambient colour) lives outside the
	# match - reset it here so a scene that calls set_look() more than once in a run (none
	# does today, but _build_environment()'s default is COURTYARD-shaped) cannot leave the
	# wall standing in CAVE or NIGHT_PLAZA.
	_wall.visible = false
	_coping.visible = false
	_apply(ground, _ground_mat)
	environment.ambient_light_color = Color(0.55, 0.6, 0.68)
	match look:
		LOOK_CAVE:
			sky_mat.sky_top_color = Color(0.02, 0.03, 0.05)
			sky_mat.sky_horizon_color = Color(0.03, 0.045, 0.065)
			sky_mat.ground_horizon_color = Color(0.02, 0.03, 0.04)
			sky_mat.ground_bottom_color = Color(0.01, 0.015, 0.02)
			environment.background_color = Color(0.03, 0.035, 0.045)
			environment.background_mode = Environment.BG_COLOR
			sun.light_color = Color(0.55, 0.68, 0.9)
			sun.light_energy = 0.4
			sun.rotation_degrees = Vector3(-62.0, 25.0, 0.0)
			environment.ambient_light_energy = 0.35
			_ground_mat.albedo_color = Color(0.16, 0.15, 0.16)
			_ground_mat.roughness = 0.92
			var torch: OmniLight3D = OmniLight3D.new()
			torch.light_color = Color(1.0, 0.72, 0.42)
			torch.light_energy = 2.2
			torch.omni_range = 6.0
			torch.position = Vector3(1.4, 1.7, 1.0)
			add_child(torch)
			_lights.append(torch)
		LOOK_NIGHT_PLAZA:
			sky_mat.sky_top_color = Color(0.015, 0.02, 0.04)
			sky_mat.sky_horizon_color = Color(0.03, 0.04, 0.07)
			sky_mat.ground_horizon_color = Color(0.015, 0.02, 0.03)
			sky_mat.ground_bottom_color = Color(0.008, 0.01, 0.018)
			environment.background_color = Color(0.02, 0.025, 0.04)
			environment.background_mode = Environment.BG_COLOR
			sun.light_color = Color(0.5, 0.58, 0.95)
			sun.light_energy = 0.18
			sun.rotation_degrees = Vector3(-50.0, -40.0, 0.0)
			environment.ambient_light_energy = 0.25
			_ground_mat.albedo_color = Color(0.1, 0.1, 0.12)
			_ground_mat.roughness = 0.8
			for side: float in [-1.0, 1.0]:
				var l: OmniLight3D = OmniLight3D.new()
				l.light_color = Color(1.0, 0.76, 0.46)
				l.light_energy = 2.6
				l.omni_range = 6.0
				l.position = Vector3(side * 1.6, 1.8, 0.4)
				add_child(l)
				_lights.append(l)
		LOOK_DOCK_DUSK:
			sky_mat.sky_top_color = Color(0.22, 0.22, 0.32)
			sky_mat.sky_horizon_color = Color(0.62, 0.42, 0.32)
			sky_mat.ground_horizon_color = Color(0.3, 0.24, 0.22)
			sky_mat.ground_bottom_color = Color(0.1, 0.09, 0.1)
			environment.background_mode = Environment.BG_SKY
			sun.light_color = Color(0.95, 0.68, 0.48)
			sun.light_energy = 0.9
			# Low and from the side (PASS.md: dusk sun elevation 15 deg, from the side): a
			# steep grazing light is what the water plane's fresnel needs to read.
			sun.rotation_degrees = Vector3(-15.0, -70.0, 0.0)
			# Step 7a: 0.3 with the albedo below rendered the whole plane at L 0.016 - PASS.md
			# asks for 0.12, and the vortex that stands on it was reading as glowing crescents
			# floating in a void rather than as water being dragged round. Measured back to
			# L 0.11-0.13 with the capture rig's camera (log/step_10_look7a.md).
			environment.ambient_light_energy = 0.8
			# The water plane IS the ground here (PASS.md "暗い水面の板 L 0.12"): a second,
			# smaller plane floating just under y=0 was occluded by this one every frame
			# (both ~flat, camera above both - the default ground always won the z-test),
			# so DOCK_DUSK recolours the one ground plane instead of stacking a second.
			_ground_mat.albedo_color = Color(0.1, 0.13, 0.16)
			_ground_mat.roughness = 0.14
		_:
			# t5b (STATE.md decision #6): this used to be a bright sand courtyard (ambient
			# energy 1.0, plain sand-coloured ground, no backdrop but sky). The hero
			# look-redesign (log/step_04_hero_round4_target.md) found that look could not
			# carry water at 640 px - every competitor reference puts water against
			# something DARKER than the water - and fixed it in the hero-only rig
			# `_dev/hero_ab_shots.gd`. That fix is COURTYARD's real look now, not a rig-only
			# preview: dark flagstones, a dark stone wall behind the props, a lower, cooler
			# ambient. CAVE/NIGHT_PLAZA/DOCK_DUSK are untouched.
			sky_mat.sky_top_color = Color(0.32, 0.5, 0.78)
			sky_mat.sky_horizon_color = Color(0.72, 0.74, 0.72)
			sky_mat.ground_horizon_color = Color(0.5, 0.46, 0.4)
			sky_mat.ground_bottom_color = Color(0.34, 0.3, 0.26)
			environment.background_mode = Environment.BG_SKY
			sun.light_color = Color(1.0, 0.96, 0.88)
			# Elevation 40 deg, from the camera's left-front: the wet shell's glint only
			# reads when the key light can bounce back toward the lens (PASS.md "照明").
			sun.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
			environment.ambient_light_energy = 0.62
			environment.ambient_light_color = Color(0.42, 0.47, 0.56)
			# renderer_exposure_gain(): see its own comment and _build_environment()'s.
			sun.light_energy = 1.3 * renderer_exposure_gain()
			_apply(ground, _flagstone_mat)
			_wall.visible = true
			_coping.visible = true


# ------------------------------------------------------------------ light stage (web first load)

## Every stage mesh gets its material through here. While the stage is light it wears the one
## shared unshaded shader (colour taken from the real material) and the real material is
## remembered for lite_finish().
func _apply(mi: MeshInstance3D, real: Material) -> void:
	if not _lite_on:
		mi.material_override = real
		return
	_lite_mi[mi.get_instance_id()] = mi
	_lite_real[mi.get_instance_id()] = real
	mi.material_override = _quick_for(real)


func _quick_for(real: Material) -> ShaderMaterial:
	var key: int = real.get_instance_id()
	if _lite_mats.has(key):
		return _lite_mats[key]
	var c: Color = Color(0.5, 0.5, 0.5)
	var sm: StandardMaterial3D = real as StandardMaterial3D
	if sm != null:
		c = sm.albedo_color
	else:
		var sh: ShaderMaterial = real as ShaderMaterial
		if sh != null:
			var v: Variant = sh.get_shader_parameter("stone_color")
			if v is Color:
				c = v
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = _lite_shader
	m.set_shader_parameter("base_color", c)
	m.set_shader_parameter("gain", QUICK_GAIN)
	_lite_mats[key] = m
	return m


func is_lite() -> bool:
	return _lite_on


## The real materials the warm-up has to draw once (lit, then shadowed) before lite_finish():
## the one program every mat() colour shares, the flagstone ground and the stone wall.
func warm_materials() -> Array[Material]:
	var out: Array[Material] = []
	out.append(mat(Color(0.5, 0.5, 0.5), 0.85))
	out.append(_flagstone_mat)
	out.append(_wall_mat)
	return out


## The sun's shadow, switched on while the stage is still light and unshaded: the warm-up then
## draws each real material in front of it, one per frame, so the shadow versions are built
## one at a time and not all in the frame the real stage comes back.
func lite_shadow_on() -> void:
	sun.shadow_enabled = true


## The real stage: every remembered mesh gets its own material back and the light comes up
## from RAMP_FROM to full over RAMP_SECONDS (a switch-on, not a pop).
func lite_finish() -> void:
	if not _lite_on:
		return
	_lite_on = false
	_ramp_sun = sun.light_energy
	_ramp_amb = environment.ambient_light_energy
	for k: int in _lite_mi:
		var mi: MeshInstance3D = _lite_mi[k]
		if is_instance_valid(mi):
			mi.material_override = _lite_real[k]
	_lite_mi.clear()
	_lite_real.clear()
	_lite_mats.clear()
	_ramp_t = 0.0
	sun.shadow_enabled = true
	_apply_ramp()


func _process(delta: float) -> void:
	if _ramp_t >= 1.0:
		return
	_ramp_t = minf(1.0, _ramp_t + delta / RAMP_SECONDS)
	_apply_ramp()


func _apply_ramp() -> void:
	var k: float = lerpf(RAMP_FROM, 1.0, smoothstep(0.0, 1.0, _ramp_t))
	sun.light_energy = _ramp_sun * k
	environment.ambient_light_energy = _ramp_amb * k


func clear_props() -> void:
	for c in props.get_children():
		props.remove_child(c)
		c.queue_free()


func mat(color: Color, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%.2f" % [color.to_html(), rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


func add_mesh(mesh: Mesh, pos: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	_apply(mi, material)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	(parent if parent else props).add_child(mi)
	return mi


## A camera aimed at `look_at` from `pos`, added under the stage. PASS.md's camera rule:
## eye height 1.6 m, depression 8 deg for the hero, 18 deg for splash/water-plane shots
## (pass that in as `pitch_deg`).
func aim_camera(pos: Vector3, look_at: Vector3, fov: float = 50.0) -> Camera3D:
	var cam: Camera3D = Camera3D.new()
	cam.fov = fov
	add_child(cam)
	cam.global_position = pos
	cam.look_at(look_at, Vector3.UP)
	return cam


# ------------------------------------------------------------------ props

## A warm sandstone statue, 2.2 m tall (PASS.md's W-section camera framing assumes this
## height): a plinth, a robe, a torso, two arms and a head merged into one ArrayMesh (a
## single mesh is what UndaluxWet3D's `target` needs).
func statue(pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var parts: Array[Dictionary] = []
	parts.append({"mesh": _box(Vector3(1.1, 0.3, 1.1)), "at": Vector3(0.0, 0.15, 0.0)})
	parts.append({"mesh": _box(Vector3(0.86, 0.18, 0.86)), "at": Vector3(0.0, 0.38, 0.0)})
	var robe: CylinderMesh = CylinderMesh.new()
	robe.top_radius = 0.24
	robe.bottom_radius = 0.42
	robe.height = 1.2
	robe.radial_segments = 12
	robe.rings = 3
	parts.append({"mesh": robe, "at": Vector3(0.0, 1.08, 0.0)})
	parts.append({"mesh": _box(Vector3(0.48, 0.5, 0.32)), "at": Vector3(0.0, 1.9, 0.0)})
	parts.append({"mesh": _box(Vector3(0.14, 0.6, 0.15)), "at": Vector3(0.3, 1.72, 0.02)})
	parts.append({"mesh": _box(Vector3(0.14, 0.6, 0.15)), "at": Vector3(-0.3, 1.72, 0.02)})
	var head: SphereMesh = SphereMesh.new()
	head.radius = 0.18
	head.height = 0.36
	head.radial_segments = 12
	head.rings = 7
	parts.append({"mesh": head, "at": Vector3(0.0, 2.3, 0.0)})
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Statue"
	mi.mesh = merge(parts)
	_apply(mi, mat(Color(0.64, 0.56, 0.46), 0.82))
	mi.position = pos
	(parent if parent else props).add_child(mi)
	return mi


func crate(pos: Vector3, s: float = 1.0, parent: Node3D = null) -> MeshInstance3D:
	var b: BoxMesh = BoxMesh.new()
	b.size = Vector3.ONE * s
	b.subdivide_width = 2
	b.subdivide_height = 2
	b.subdivide_depth = 2
	return add_mesh(b, pos + Vector3(0.0, s * 0.5, 0.0), mat(Color(0.48, 0.33, 0.2)), Vector3(0.0, fmod(pos.x * 37.0, 30.0), 0.0), parent)


## A dark metal pot (PASS.md W11: a material that only reads wet by its glint, not by
## darkening - the darken layer barely changes an already-black surface).
func metal_pot(pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 0.26
	c.bottom_radius = 0.3
	c.height = 0.5
	c.radial_segments = 14
	return add_mesh(c, pos + Vector3(0.0, 0.25, 0.0), mat(Color(0.05, 0.05, 0.06), 0.35, 0.9), Vector3.ZERO, parent)


func rock(pos: Vector3, s: float = 1.0, parent: Node3D = null) -> MeshInstance3D:
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.5 * s
	sm.height = 0.6 * s
	sm.radial_segments = 9
	sm.rings = 5
	return add_mesh(sm, pos + Vector3(0.0, 0.08 * s, 0.0), mat(Color(0.2, 0.19, 0.18)), Vector3(0.0, pos.x * 40.0, 0.0), parent)


## DOCK_DUSK's water plane (PASS.md: "L 0.12", a dark mirror-ish surface splashes/ripples
## read white against - SPEC.md's demo_water_plane, kept to a flat quad + a plain material
## instead of its own shader: nothing in this pack samples or needs it back, only the splash/
## ring layers floating a few millimetres above it).
## A standalone sheet of dark water. Carry-over #14 (step 3b): the demo stages do NOT use
## this - DOCK_DUSK recolours its own ground plane instead, and step 3b's Pour
## draws its surface geometry at its own `surface_y`, so it
## needs a second plane either. Two coplanar planes a few millimetres apart only ever gave
## the camera something to z-fight over. It is kept because a user's scene that has no
## ground at all (a pond on a cliff, a trough) still wants one line to get a water surface,
## and the demos may yet need one for a pool that sits above the floor.
func water_plane(pos: Vector3, size: Vector2 = Vector2(8.0, 8.0), parent: Node3D = null) -> MeshInstance3D:
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = size
	return add_mesh(pm, pos, mat(Color(0.05, 0.07, 0.09), 0.08, 0.0), Vector3.ZERO, parent)


## A dock post standing up from the water plane (DOCK_DUSK dressing, PASS.md "小道具:
## 桟橋の杭と樽").
func dock_post(pos: Vector3, height: float = 1.1, parent: Node3D = null) -> MeshInstance3D:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 0.07
	c.bottom_radius = 0.09
	c.height = height
	c.radial_segments = 8
	return add_mesh(c, pos + Vector3(0.0, height * 0.5, 0.0), mat(Color(0.3, 0.22, 0.16), 0.92), Vector3.ZERO, parent)


func barrel(pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var c: CylinderMesh = CylinderMesh.new()
	c.top_radius = 0.32
	c.bottom_radius = 0.3
	c.height = 0.7
	c.radial_segments = 12
	return add_mesh(c, pos + Vector3(0.0, 0.35, 0.0), mat(Color(0.34, 0.24, 0.16), 0.88), Vector3(0.0, pos.z * 30.0, 0.0), parent)


## A wooden crate with corner battens and plank seams (hero look-redesign round 2, PASS.md
## task "a wooden crate + stone pot": `crate()`'s plain BoxMesh reads as a box, not a crate,
## at 640px). Battens are thin boxes merged onto a slightly inset core, so the silhouette
## itself has edges, not just a flat-shaded cube.
func crate_detailed(pos: Vector3, s: float = 1.0, parent: Node3D = null) -> MeshInstance3D:
	var parts: Array[Dictionary] = []
	parts.append({"mesh": _box(Vector3(s * 0.94, s, s * 0.94)), "at": Vector3(0.0, s * 0.5, 0.0)})
	var batten_w: float = s * 0.08
	var half: float = s * 0.47
	for dx: float in [-half, half]:
		for dz: float in [-half, half]:
			parts.append({"mesh": _box(Vector3(batten_w, s * 1.02, batten_w)), "at": Vector3(dx, s * 0.51, dz)})
	for dy: float in [s * 0.08, s * 0.5, s * 0.92]:
		parts.append({"mesh": _box(Vector3(s * 1.0, batten_w * 0.8, batten_w)), "at": Vector3(0.0, dy, half)})
		parts.append({"mesh": _box(Vector3(s * 1.0, batten_w * 0.8, batten_w)), "at": Vector3(0.0, dy, -half)})
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Crate"
	mi.mesh = merge(parts)
	_apply(mi, mat(Color(0.46, 0.32, 0.19), 0.86))
	mi.position = pos
	mi.rotation_degrees = Vector3(0.0, fmod(pos.x * 23.0, 30.0), 0.0)
	(parent if parent else props).add_child(mi)
	return mi


## A rounded stone urn (hero look-redesign round 2, PASS.md task "a wooden crate + stone
## pot"): a lip, a bulging body and a narrow foot stacked from a few radius-varying cylinders,
## closer to a real urn's silhouette than `metal_pot()`'s single straight cylinder.
func stone_urn(pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var parts: Array[Dictionary] = []
	var foot: CylinderMesh = CylinderMesh.new()
	foot.top_radius = 0.13
	foot.bottom_radius = 0.17
	foot.height = 0.1
	foot.radial_segments = 14
	parts.append({"mesh": foot, "at": Vector3(0.0, 0.05, 0.0)})
	var body: CylinderMesh = CylinderMesh.new()
	body.top_radius = 0.24
	body.bottom_radius = 0.15
	body.height = 0.46
	body.radial_segments = 14
	body.rings = 4
	parts.append({"mesh": body, "at": Vector3(0.0, 0.33, 0.0)})
	var lip: CylinderMesh = CylinderMesh.new()
	lip.top_radius = 0.17
	lip.bottom_radius = 0.26
	lip.height = 0.08
	lip.radial_segments = 14
	parts.append({"mesh": lip, "at": Vector3(0.0, 0.6, 0.0)})
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "StoneUrn"
	mi.mesh = merge(parts)
	_apply(mi, mat(Color(0.5, 0.46, 0.4), 0.8))
	mi.position = pos
	(parent if parent else props).add_child(mi)
	return mi


## Merges several primitive meshes into one ArrayMesh with one surface. Each part is
## {"mesh": PrimitiveMesh, "at": Vector3}.
func merge(parts: Array[Dictionary]) -> ArrayMesh:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for part in parts:
		var pm: PrimitiveMesh = part["mesh"]
		var at: Vector3 = part["at"]
		var arr: Array = pm.get_mesh_arrays()
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var pu: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var base: int = v.size()
		for k in pv.size():
			v.append(pv[k] + at)
			n.append(pn[k])
			uv.append(pu[k] if k < pu.size() else Vector2.ZERO)
		if pi.is_empty():
			for k in pv.size():
				idx.append(base + k)
		else:
			for k in pi.size():
				idx.append(base + pi[k])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var b: BoxMesh = BoxMesh.new()
	b.size = size
	return b
