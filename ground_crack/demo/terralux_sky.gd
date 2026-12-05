class_name TerraluxDemoSky
extends RefCounted
## Demo only (SPEC_look_1128 section 7): the evening and the noon light the TERRALUX demo is
## shown in, laid over whatever the stage's studio_mood() left. The shared kit stays as it
## is; this replaces its sky, sun, ambient, fog, tone mapping, glow, SSAO and shadow
## settings, and builds the 160 m floor and the far rocks.
##
##   TerraluxDemoSky.apply(stage, "dusk", camera_yaw_deg)
##   TerraluxDemoSky.make_floor(root, 0, palette.ground)
##
## Blue and dark come from the light, not from paint: a low sun from the camera's front left
## (half against the light), a blue sky that lights every face turned away from it, and the
## fog that takes the far field into the sky's own colour at the horizon.
##
## The sun of the evening is a warm white, not the orange of the SPEC (1.0, 0.58, 0.30):
## VESTILUX measured the whole picture turning pink under an orange sun and a mauve sky
## (look1128 step 14), and the lit faces of soil and rock read as paint. Warm in the light,
## blue in the shade is what is kept.

const SKY_SHADER: Shader = preload("res://demo/terralux_sky.gdshader")
const GROUND_SHADER: Shader = preload("res://addons/terralux_fx/shaders/terralux_ground.gdshader")

## Degrees the sun stands from the camera's view direction, to its left (half against the light).
const SUN_FROM_VIEW_DEG: float = 55.0

const LOOKS: Dictionary = {
	"dusk": {
		"elev": 14.0, "color": Color(1.0, 0.85, 0.66), "energy": 2.6,
		"zenith": Color(0.10, 0.17, 0.36), "hz_sun": Color(0.78, 0.66, 0.60),
		"hz_away": Color(0.52, 0.60, 0.76), "sun_side": 1.0, "exposure": 3.0, "sky_gain": 0.4,
		"below": Color(0.42, 0.33, 0.25),
	},
	"noon": {
		"elev": 42.0, "color": Color(1.0, 0.95, 0.88), "energy": 2.0,
		"zenith": Color(0.16, 0.33, 0.68), "hz_sun": Color(0.62, 0.74, 0.88),
		"hz_away": Color(0.62, 0.74, 0.88), "sun_side": 0.0, "exposure": 2.2, "sky_gain": 0.5,
		"below": Color(0.45, 0.37, 0.28),
	},
}


## `stage` is a TerraluxDemoStage (its `environment` and `sun`). `view_yaw_deg` is the yaw
## the camera looks along (0 = toward -Z); the sun is placed SUN_FROM_VIEW_DEG to its left.
static func apply(stage: TerraluxDemoStage, look: String, view_yaw_deg: float = 0.0) -> void:
	if stage == null:
		return
	apply_to(stage.environment, stage.sun, look, view_yaw_deg)


static func apply_to(env: Environment, sun: DirectionalLight3D, look: String,
		view_yaw_deg: float = 0.0) -> void:
	var p: Dictionary = LOOKS.get(look, LOOKS["dusk"])
	var elev: float = p["elev"]
	var hz_sun: Color = p["hz_sun"]
	var hz_away: Color = p["hz_away"]
	var exposure: float = p["exposure"]
	# The soil is dark and the evening sun low: the exposure is three times VESTILUX's snow.
	# The sky is drawn that much dimmer (sky_gain) so it does not burn out, and the ambient it
	# casts is given back by the same factor, so the shade keeps its share of blue.
	var sky_gain: float = p["sky_gain"]
	var forward_plus: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
	if sun != null:
		sun.visible = true
		sun.light_color = p["color"]
		sun.light_energy = p["energy"]
		sun.rotation_degrees = Vector3(-elev, view_yaw_deg + 180.0 + SUN_FROM_VIEW_DEG, 0.0)
		sun.shadow_enabled = true
		sun.shadow_blur = 1.0
		sun.directional_shadow_max_distance = 22.0
		sun.directional_shadow_mode = (DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if forward_plus
				else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)
		sun.light_angular_distance = 0.5
		# a low sun grazes the ground: without more normal bias the slopes turned away
		# from it break into stripes of shadow acne
		sun.shadow_normal_bias = 2.5
		RenderingServer.directional_shadow_atlas_set_size(4096, true)
		# the pack's own effects light their dust and grooves from this
		Terralux.sun_direction = sun.global_transform.basis.z if sun.is_inside_tree() \
				else Basis.from_euler(sun.rotation).z
	if env == null:
		return
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SKY_SHADER
	mat.set_shader_parameter("zenith", p["zenith"])
	mat.set_shader_parameter("horizon_sun", hz_sun)
	mat.set_shader_parameter("horizon_away", hz_away)
	mat.set_shader_parameter("sun_side", p["sun_side"])
	mat.set_shader_parameter("sun_tint", p["color"])
	mat.set_shader_parameter("sky_energy", sky_gain)
	mat.set_shader_parameter("below", p["below"])
	# the Sky the environment already has (a second Sky leaves its radiance textures behind at exit on Compatibility)
	var sky: Sky = env.sky if env.sky != null else Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.52 / sky_gain
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = exposure
	env.tonemap_white = 1.0
	# Compatibility's glow is a framebuffer blit that WebGL reports as a feedback loop: left off there
	env.glow_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	env.glow_hdr_threshold = 1.0
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.ssao_enabled = forward_plus
	env.ssao_radius = 0.35
	env.ssao_intensity = 1.4
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 14.0
	env.fog_depth_end = 70.0
	env.fog_depth_curve = 1.4
	env.fog_density = 1.0
	env.fog_light_color = hz_sun.lerp(hz_away, 0.5)
	# The far field, fogged out, has to come out the same brightness as the sky it meets:
	# at 1.4 it stood above the horizon as a pale band 40 rows deep (look1128 1d, camera A).
	env.fog_light_energy = 1.43 * sky_gain
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.0


## The 160 m floor (terralux_ground) under `parent`, its top at y = `y`. `surface` is the
## ground table row (TerraluxSurfaces.IDS), `color` the palette's ground colour.
static func make_floor(parent: Node3D, surface: int, color: Color, y: float = 0.0) -> MeshInstance3D:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20000.0, 20000.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "TerraluxFloor"
	mi.mesh = plane
	mi.position = Vector3(0.0, y, 0.0)
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter("ground_color", color)
	m.set_shader_parameter("surface", surface)
	mi.material_override = m
	parent.add_child(mi)
	return mi

