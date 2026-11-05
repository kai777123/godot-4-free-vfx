class_name MuzzluxDemoStage
extends Node3D
## Demo only: the stage every 3D demo scene stands on, built from code so the demo ships no
## scene files to keep in step. Three looks, because this pack has the opposite problem to most
## VFX packs: a muzzle flash is the brightest thing on screen, so it has to be shown against a
## dim range (where it reads easily), a night street (warm lamps to compete with) and one
## deliberately bright white room (the hard case: white on white, SPEC demo rule 2).
##
## It also makes the props the shooting range needs - the nine labelled surface panels, steel
## plates, bottles, crates, sandbags, a water trough, a dirt mound. The weapons a MuzzluxGun3D
## hangs off are MuzzluxDemoGuns (kept out of this file, which the Lite demo ships too).

const GROUND_SHADER: Shader = preload("res://demo/shared/demo_ground.gdshader")

enum Look { DIM_RANGE, NIGHT_STREET, WHITE_ROOM }

## The nine surfaces of MuzzluxSurfaces, in the order the range wall shows them.
const WALL_SURFACES: Array[StringName] = [
	&"concrete", &"metal", &"metal_plate",
	&"wood", &"dirt", &"sand",
	&"water", &"glass", &"flesh",
]
## What the label under each panel says. The caption in the UI always comes from the hit
## signal instead (SPEC demo rule 3); these are only the painted-on names of the targets.
const SURFACE_LABELS: Dictionary[StringName, String] = {
	&"concrete": "CONCRETE",
	&"metal": "METAL",
	&"metal_plate": "STEEL PLATE",
	&"wood": "WOOD",
	&"dirt": "DIRT",
	&"sand": "SAND",
	&"water": "WATER",
	&"glass": "GLASS",
	&"flesh": "FLESH",
	&"energy": "ENERGY",
}
const SURFACE_COLORS: Dictionary[StringName, Color] = {
	&"concrete": Color(0.44, 0.44, 0.43),
	&"metal": Color(0.41, 0.44, 0.48),
	&"metal_plate": Color(0.3, 0.33, 0.37),
	&"wood": Color(0.37, 0.24, 0.13),
	&"dirt": Color(0.27, 0.2, 0.13),
	&"sand": Color(0.6, 0.53, 0.36),
	&"water": Color(0.08, 0.2, 0.28),
	&"glass": Color(0.5, 0.64, 0.68),
	&"flesh": Color(0.37, 0.2, 0.18),
	&"energy": Color(0.14, 0.2, 0.32),
}

var environment: Environment
var camera: Camera3D
var ground: MeshInstance3D
var ground_material: ShaderMaterial
var sun: DirectionalLight3D
var fill: DirectionalLight3D
## Look 2 (2026-10-11): a cool light from behind and above the targets, towards the camera,
## so the props and the gun have a bright edge against the dark range and the additive
## effects have something dark to glow against. Off in the white room.
var rim: DirectionalLight3D
var look: Look = Look.DIM_RANGE

var _lamps: Array[OmniLight3D] = []
var _lamp_meshes: Array[MeshInstance3D] = []
var _reapply: int = 0
var _wall_material: StandardMaterial3D
var _metal: StandardMaterial3D
var _dark_metal: StandardMaterial3D


func _ready() -> void:
	# Same reason as panel_material(): a metallic over about 0.5 is black on Compatibility.
	_metal = make_material(Color(0.6, 0.62, 0.66), 0.45, 0.3)
	_dark_metal = make_material(Color(0.24, 0.25, 0.28), 0.35, 0.5)
	var we: WorldEnvironment = WorldEnvironment.new()
	environment = Environment.new()
	var sky: Sky = Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.65
	environment.glow_bloom = 0.04
	environment.glow_hdr_threshold = 1.0
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.fog_enabled = true
	environment.fog_density = 0.008
	we.environment = environment
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	# A soft fill pointing down the range, so the face of a target wall is lit and a bullet
	# hole has something to be a hole in. No shadow: it is a fill, not a key.
	fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-22.0, 184.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)
	rim = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-38.0, 158.0, 0.0)
	rim.shadow_enabled = false
	# No specular: with it, the rim put a sheen on the metal panels that halved the dark
	# pit of a bullet hole (PASS H2 metal 0.06 -> 0.02).
	rim.light_specular = 0.0
	add_child(rim)
	ground = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(90.0, 90.0)
	ground.mesh = pm
	ground_material = ShaderMaterial.new()
	ground_material.shader = GROUND_SHADER
	ground.material_override = ground_material
	add_child(ground)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.name = "Floor"
	floor_body.set_meta(&"muzzlux_surface", &"concrete")
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(cs)
	add_child(floor_body)
	_build_room()
	# Two of the six stand level with the target wall: without them the panels at the far end
	# are lit by the ambient alone and read as one dark rectangle.
	for p: Vector3 in [Vector3(-7.5, 0.0, -2.0), Vector3(7.5, 0.0, -2.0),
			Vector3(-7.5, 0.0, 5.0), Vector3(7.5, 0.0, 5.0),
			Vector3(-5.2, 0.0, -7.4), Vector3(5.2, 0.0, -7.4)]:
		_lamp(p)
	camera = Camera3D.new()
	camera.fov = 55.0
	add_child(camera)
	aim_camera(Vector3(0.0, 2.3, 3.4), Vector3(0.0, 2.0, -8.0))
	set_look(look)


## The side and back walls. A range with no walls looks like an empty void, and the muzzle
## flash needs something close enough to light up.
func _build_room() -> void:
	_wall_material = make_material(Color(0.3, 0.31, 0.33), 0.0, 0.9)
	var sizes: Array[Vector3] = [Vector3(0.4, 7.0, 34.0), Vector3(0.4, 7.0, 34.0), Vector3(24.0, 7.0, 0.4)]
	var spots: Array[Vector3] = [Vector3(-11.6, 3.5, -4.0), Vector3(11.6, 3.5, -4.0), Vector3(0.0, 3.5, -20.0)]
	for i: int in sizes.size():
		var mi: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = sizes[i]
		mi.mesh = bm
		mi.position = spots[i]
		mi.material_override = _wall_material
		add_child(mi)


func _lamp(at: Vector3) -> void:
	var post: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.07
	cm.bottom_radius = 0.1
	cm.height = 3.6
	post.mesh = cm
	post.material_override = _dark_metal
	post.position = at + Vector3(0.0, 1.8, 0.0)
	add_child(post)
	var bulb: MeshInstance3D = MeshInstance3D.new()
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	bulb.mesh = sm
	var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.82, 0.55)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.78, 0.45)
	bulb_mat.emission_energy_multiplier = 2.2
	bulb.material_override = bulb_mat
	bulb.position = at + Vector3(0.0, 3.5, 0.0)
	add_child(bulb)
	_lamp_meshes.append(bulb)
	var l: OmniLight3D = OmniLight3D.new()
	l.light_color = Color(1.0, 0.76, 0.46)
	l.omni_range = 13.0
	l.position = at + Vector3(0.0, 3.4, 0.0)
	add_child(l)
	_lamps.append(l)


## Switches the whole stage between its three looks in one frame: ground shader, sky, ambient,
## sun and the lamps. Nothing is instanced or freed, so a demo can do this on a key press.
##
## The values are written again on the next two frames (`_reapply`). A demo scene builds its
## stage and picks its look inside one _ready(), and a sky changed in the same frame it was
## created with does not reach the renderer: the Environment reads back as the bright room and
## the picture stays the dark one. Writing the same values again a frame later fixes it, and
## costs nothing on a scene that never changes look.
func set_look(value: Look) -> void:
	look = value
	_reapply = 2
	_apply_look()


func _process(_delta: float) -> void:
	if _reapply <= 0:
		return
	_reapply -= 1
	_apply_look()


func _apply_look() -> void:
	ground_material.set_shader_parameter(&"look", int(look))
	var sky_mat: ProceduralSkyMaterial = environment.sky.sky_material as ProceduralSkyMaterial
	match look:
		Look.DIM_RANGE:
			sky_mat.sky_top_color = Color(0.03, 0.035, 0.05)
			sky_mat.sky_horizon_color = Color(0.09, 0.1, 0.13)
			sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.025)
			sky_mat.ground_horizon_color = Color(0.07, 0.07, 0.09)
			environment.ambient_light_color = Color(0.34, 0.37, 0.44)
			# 0.95 and not the 0.55 of the first pass: a dim range is right for a muzzle
			# flash, but the nine panel materials still have to be told apart in a still
			# frame, and at 0.55 concrete, metal and steel plate were all black.
			# Look 2 tried 0.85 with the rim light doing the separating; the bullet holes'
			# dark pit (PASS H2, metal 0.06 -> 0.02) lost most of its contrast against the
			# darker wall, so the ambient stays and the key and the rim do the work.
			environment.ambient_light_energy = 0.95
			environment.fog_light_color = Color(0.07, 0.08, 0.1)
			environment.fog_density = 0.01
			sun.light_color = Color(0.62, 0.7, 0.88)
			sun.light_energy = 0.5
			fill.light_color = Color(0.66, 0.72, 0.85)
			fill.light_energy = 0.55
			# Off here for now: even without specular the rim halves the dark pit of a
			# bullet hole on the metal panel (PASS H2 0.06 -> 0.02 at 0.6). Look 3 decides
			# whether a rim that misses the target wall is worth building.
			rim.light_color = Color(0.55, 0.72, 1.0)
			rim.light_energy = 0.0
			_set_lamps(1.7, Color(1.0, 0.76, 0.46))
			_wall_material.albedo_color = Color(0.3, 0.31, 0.33)
		Look.NIGHT_STREET:
			sky_mat.sky_top_color = Color(0.02, 0.025, 0.06)
			sky_mat.sky_horizon_color = Color(0.1, 0.08, 0.13)
			sky_mat.ground_bottom_color = Color(0.015, 0.015, 0.02)
			sky_mat.ground_horizon_color = Color(0.08, 0.06, 0.09)
			environment.ambient_light_color = Color(0.22, 0.24, 0.34)
			environment.ambient_light_energy = 0.4
			environment.fog_light_color = Color(0.09, 0.07, 0.11)
			environment.fog_density = 0.016
			sun.light_color = Color(0.5, 0.6, 0.9)
			sun.light_energy = 0.18
			fill.light_color = Color(0.6, 0.62, 0.85)
			fill.light_energy = 0.3
			rim.light_color = Color(0.5, 0.65, 1.0)
			rim.light_energy = 0.7
			_set_lamps(2.6, Color(1.0, 0.62, 0.28))
			_wall_material.albedo_color = Color(0.22, 0.21, 0.24)
		Look.WHITE_ROOM:
			sky_mat.sky_top_color = Color(0.86, 0.88, 0.92)
			sky_mat.sky_horizon_color = Color(0.92, 0.93, 0.95)
			sky_mat.ground_bottom_color = Color(0.8, 0.81, 0.84)
			sky_mat.ground_horizon_color = Color(0.88, 0.89, 0.92)
			environment.ambient_light_color = Color(0.95, 0.96, 1.0)
			environment.ambient_light_energy = 1.0
			environment.fog_light_color = Color(0.9, 0.91, 0.94)
			environment.fog_density = 0.004
			sun.light_color = Color(1.0, 0.98, 0.95)
			sun.light_energy = 1.1
			fill.light_color = Color(1.0, 0.99, 0.97)
			fill.light_energy = 0.3
			rim.light_color = Color(1.0, 1.0, 1.0)
			rim.light_energy = 0.0
			_set_lamps(0.0, Color(1.0, 0.95, 0.9))
			_wall_material.albedo_color = Color(0.84, 0.85, 0.88)


func _set_lamps(energy: float, c: Color) -> void:
	for l: OmniLight3D in _lamps:
		l.light_energy = energy
		l.light_color = c
		l.visible = energy > 0.0
	for m: MeshInstance3D in _lamp_meshes:
		m.visible = energy > 0.0
		var sm: StandardMaterial3D = m.material_override as StandardMaterial3D
		sm.emission = c


## `fov` is part of the framing: the target wall is eight metres away so a round has somewhere
## to fly, and a narrower lens is what makes it fill the frame anyway.
func aim_camera(from: Vector3, at: Vector3, fov: float = 55.0) -> void:
	camera.fov = fov
	camera.position = from
	camera.rotation = Vector3.ZERO
	camera.look_at(at)


func make_material(albedo: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = albedo
	m.metallic = metallic
	m.roughness = rough
	return m


## -1 = not looked up yet, 0 = text shown, 1 = text hidden (--noui).
static var _no_text: int = -1


static func surface_color(surface: StringName) -> Color:
	if SURFACE_COLORS.has(surface):
		return SURFACE_COLORS[surface]
	return Color(0.4, 0.4, 0.42)


## True when this run was started with --noui: the store GIFs and the cover are captured that
## way and the SPEC forbids any text in them, so the name plates on the panels and the captions
## in the showcase go with the overlay.
static func text_hidden() -> bool:
	if _no_text < 0:
		_no_text = 1 if OS.get_cmdline_user_args().has(MuzzluxDemoUI.NO_UI_ARG) else 0
	return _no_text == 1


static func surface_label(surface: StringName) -> String:
	if SURFACE_LABELS.has(surface):
		return SURFACE_LABELS[surface]
	return String(surface).to_upper()


# ---------------------------------------------------------------- props

## One target panel. It names its surface with the `muzzlux_surface` meta, which is the first
## thing MuzzluxSurfaces.resolve() looks at, and it carries its own collider so the gun's
## raycast finds it.
func make_panel(parent: Node, at: Vector3, size: Vector3, surface: StringName,
		labelled: bool = true) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Panel_" + String(surface)
	body.position = at
	body.set_meta(&"muzzlux_surface", surface)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = panel_material(surface)
	body.add_child(mi)
	parent.add_child(body)
	if labelled and not text_hidden():
		var l: Label3D = Label3D.new()
		l.text = surface_label(surface)
		l.font_size = 72
		l.pixel_size = 0.0026
		l.modulate = Color(0.95, 0.96, 1.0)
		l.outline_size = 26
		l.outline_modulate = Color(0.02, 0.03, 0.06, 0.9)
		l.position = Vector3(0.0, -size.y * 0.5 - 0.17, size.z * 0.5 + 0.02)
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		body.add_child(l)
	return body


## Metallic is deliberately kept under about 0.5 here. Compatibility is the Web renderer, and
## it has no sky reflection for a metal surface, so a nearly-pure metal (the steel plate was
## 0.92) renders as a solid black rectangle in the browser while it looks like steel on
## Forward+. Half-metal still reads as steel because the lamps give it a specular highlight,
## and it reads the same on all three renderers.
func panel_material(surface: StringName) -> StandardMaterial3D:
	var m: StandardMaterial3D = make_material(surface_color(surface), 0.0, 0.85)
	match surface:
		&"metal":
			m.metallic = 0.45
			m.roughness = 0.35
		&"metal_plate":
			m.metallic = 0.48
			m.roughness = 0.3
		&"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.5, 0.64, 0.68, 0.4)
			m.roughness = 0.08
			m.metallic = 0.15
		&"water":
			m.roughness = 0.05
			m.metallic = 0.25
		&"sand", &"dirt":
			m.roughness = 1.0
	return m


## The nine-panel wall: the shot that sells the pack. Returns the panels in WALL_SURFACES order.
func make_panel_wall(parent: Node, centre: Vector3) -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	var cell: Vector2 = Vector2(2.05, 1.5)
	var size: Vector3 = Vector3(1.85, 1.2, 0.3)
	# A frame behind the panels, so a round that goes between them still hits something.
	var back: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(7.2, 5.4, 0.2)
	back.mesh = bm
	back.position = centre + Vector3(0.0, 0.0, -0.3)
	back.material_override = make_material(Color(0.17, 0.18, 0.2), 0.1, 0.8)
	parent.add_child(back)
	for i: int in WALL_SURFACES.size():
		var col: int = i % 3
		var row: int = i / 3
		var at: Vector3 = centre + Vector3(float(col - 1) * cell.x, float(1 - row) * cell.y, 0.0)
		out.append(make_panel(parent, at, size, WALL_SURFACES[i]))
	return out


## A steel plate hung on a post: rings and throws a fan of sparks along itself.
func make_plate(parent: Node, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = make_panel(parent, at, Vector3(1.1, 1.1, 0.12), &"metal_plate", false)
	var post: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.05
	cm.height = maxf(at.y, 0.2)
	post.mesh = cm
	post.material_override = _dark_metal
	post.position = Vector3(0.0, -maxf(at.y, 0.2) * 0.5 - 0.5, 0.0)
	body.add_child(post)
	return body


func make_bottle(parent: Node, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Bottle"
	body.position = at
	body.set_meta(&"muzzlux_surface", &"glass")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.11
	shape.height = 0.42
	cs.shape = shape
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.11
	cm.height = 0.42
	mi.mesh = cm
	var m: StandardMaterial3D = make_material(Color(0.35, 0.62, 0.45, 0.45), 0.25, 0.1)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	body.add_child(mi)
	parent.add_child(body)
	return body


func make_crate(parent: Node, at: Vector3, size: float = 0.9) -> StaticBody3D:
	return make_panel(parent, at, Vector3(size, size, size), &"wood", false)


func make_sandbag(parent: Node, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Sandbag"
	body.position = at
	body.set_meta(&"muzzlux_surface", &"sand")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.0, 0.34, 0.55)
	cs.shape = shape
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cm: CapsuleMesh = CapsuleMesh.new()
	cm.radius = 0.19
	cm.height = 1.0
	mi.mesh = cm
	mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	mi.material_override = make_material(Color(0.52, 0.46, 0.33), 0.0, 1.0)
	body.add_child(mi)
	parent.add_child(body)
	return body


func make_trough(parent: Node, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Trough"
	body.position = at
	body.set_meta(&"muzzlux_surface", &"water")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(2.4, 0.1, 1.6)
	cs.shape = shape
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(2.4, 0.08, 1.6)
	mi.mesh = bm
	mi.material_override = panel_material(&"water")
	body.add_child(mi)
	var rim: MeshInstance3D = MeshInstance3D.new()
	var rb: BoxMesh = BoxMesh.new()
	rb.size = Vector3(2.6, 0.3, 1.8)
	rim.mesh = rb
	rim.position = Vector3(0.0, -0.14, 0.0)
	rim.material_override = _dark_metal
	body.add_child(rim)
	parent.add_child(body)
	return body


func make_mound(parent: Node, at: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Mound"
	body.position = at
	body.set_meta(&"muzzlux_surface", &"dirt")
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(2.6, 1.1, 1.6)
	cs.shape = shape
	body.add_child(cs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PrismMesh = PrismMesh.new()
	pm.size = Vector3(2.8, 1.2, 1.7)
	mi.mesh = pm
	mi.material_override = make_material(Color(0.25, 0.19, 0.12), 0.0, 1.0)
	body.add_child(mi)
	parent.add_child(body)
	return body
