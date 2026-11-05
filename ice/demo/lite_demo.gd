extends Node3D
## Lite demo (store page "Free Ice Lance VFX for Godot 4"): click the floor, a crate or a
## barrel and an ice lance flies from the camera side, hits that point and shatters there.
## R clears everything that is still flying or breaking. That is the whole of Lite: the ice
## lance (GlaciluxProjectile3D) and the impact it lands with (GlaciluxImpact3D).
##
## The scene only calls fire_at() on the lance preset; the lance itself spawns its impact
## preset where it lands. The corner line names what Full adds; it is 28 px in the 1280x720
## design space, which is 21 px on a 960x540 canvas (the weather Lite line was unreadable, so
## this one is bigger).

const PP := preload("res://demo/shared/glacilux_studio_props.gd")
const DemoUi := preload("res://demo/shared/demo_ui.gd")
const DemoWarmup := preload("res://demo/shared/demo_warmup.gd")
const P3: String = "res://addons/glacilux_fx/presets/3d/"
## Set at the listing step once the store name is chosen.
const FULL_URL: String = "https://gennai.itch.io/ice-frost-vfx-godot-4"
const LITE_LINE: String = "Lite: ice lance only. Full adds Freeze any mesh, thaw, shatter, spikes, breath, 2D"
## Where the lance leaves from, in the camera's own space: low and to the right, like a hand
## throwing it, so it crosses the screen instead of flying straight away from the viewer.
const MUZZLE: Vector3 = Vector3(3.4, -0.7, -2.6)
## The corner button that opens the full pack's page. "»" because the default font has no arrow.
const FULL_TEXT: String = "Full version: 49 presets, Freeze, 2D  »"

var stage: GlaciluxDemoStage
var cam: Camera3D
var root: Node3D
var ui: DemoUi
var autotest: bool = false
var _targets: Array[MeshInstance3D] = []
var _lance: PackedScene
var _t: float = 0.0
var _next_auto: float = 0.6
var _auto_step: int = 0


func _ready() -> void:
	autotest = OS.get_cmdline_user_args().has("--autotest")
	if OS.has_feature("web"):
		Glacilux.quality = Glacilux.Quality.MEDIUM
	_lance = load(P3 + "projectile_ice_lance.tscn") as PackedScene
	# Kit 15 studio: no shadows (blob shadows under the props), GLACILUX's glow.
	stage = GlaciluxDemoStage.new()
	stage.look = GlaciluxDemoStage.LOOK_STUDIO
	stage.glow = true
	add_child(stage)
	var env: Environment = stage.environment
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.5)
	env.set_glow_level(2, 0.8)
	env.set_glow_level(3, 0.6)
	env.set_glow_level(4, 0.2)
	cam = Camera3D.new()
	cam.fov = 60.0
	add_child(cam)
	cam.make_current()
	cam.look_at_from_position(Vector3(0.0, 2.1, 3.5), Vector3(0.0, 0.6, -0.3))
	root = Node3D.new()
	add_child(root)
	_build_targets()
	_build_hud()
	var warm: Node = DemoWarmup.new()
	warm.set("camera", cam)
	warm.set("do_2d", false)
	add_child(warm)


func _build_targets() -> void:
	var spots: Array[Vector3] = [
		Vector3(-2.4, 0.0, -0.4), Vector3(-0.9, 0.0, -1.5), Vector3(0.8, 0.0, -1.1),
		Vector3(2.4, 0.0, -0.4), Vector3(-0.2, 0.0, 1.1),
	]
	for k in spots.size():
		var mi: MeshInstance3D = PP.barrel(stage, spots[k], root) if k % 2 == 1 else PP.crate(stage, spots[k], 1.0, root)
		PP.body(mi)
		_targets.append(mi)


func _build_hud() -> void:
	ui = DemoUi.new()
	add_child(ui)
	ui.set_info("Free Ice Lance VFX", "Click the floor, a crate or a barrel: an ice lance flies there and shatters where it hits.", "lance.fire_at(hit.position)")
	# No hint line here: the band at the bottom is the Lite line, and two bands would fight.
	ui.add_bar_button("Reset", "R", _reset_all)
	ui.add_bar_gap()
	ui.add_bar_button("Help", "H", ui.show_help.bind(false))
	ui.help_heading = "Free Ice Lance VFX  -  an ice lance and its impact, and that is all Lite does"
	ui.card_title = "Free Ice Lance VFX for Godot 4"
	ui.card_subtitle = "Ice projectile & impact  -  free version  -  live demo"
	ui.help_rows = [
		{"keys": PackedStringArray(["Click"]), "text": "Throw an ice lance at the point you clicked: it shatters where it hits"},
		{"keys": PackedStringArray(["R"]), "text": "Reset: clear every lance and impact still on screen"},
		{"keys": PackedStringArray(["H", "?"]), "text": "Show this help again"},
	]
	ui.show_intro_once()
	# --noui is the store-capture flag: it hides every overlay, this line included, so a
	# GIF or a cover carries no text. The shipped demo always shows it.
	if not OS.get_cmdline_user_args().has("--noui"):
		_build_lite_line()
		_add_full_link()


## The Lite line, in its own band just above the button bar, across the whole width. Two
## lines of 28 px in the 1280x720 design space, which is still 21 px on a 960x540 canvas:
## the weather pack's Lite line was one long 16 px line and nobody could read it.
func _build_lite_line() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	# Under the demo UI (layer 10): the start / help card covers this band instead of the
	# band cutting off the bottom of the card. It does not overlap the top panel or the bar.
	layer.layer = 9
	add_child(layer)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_top = -158.0
	panel.offset_bottom = -72.0
	panel.offset_left = 10.0
	panel.offset_right = -10.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.07, 0.72)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	panel.add_theme_stylebox_override(&"panel", sb)
	layer.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)
	box.add_child(_lite_label(LITE_LINE, 28, Color(0.93, 0.96, 1.0)))
	box.add_child(_lite_label(FULL_URL, 27, Color(0.56, 0.86, 1.0)))


## Small link in the bottom-right corner, in the row of the button bar and to the right of its
## buttons, below the Lite line: opens the full pack's itch.io page in the browser. Its own
## layer sits above the demo UI (10), whose bar panel would otherwise swallow the click.
func _add_full_link() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 11
	add_child(layer)
	var b: Button = Button.new()
	b.text = FULL_TEXT
	b.tooltip_text = FULL_URL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override(&"font_size", 18)
	b.add_theme_color_override(&"font_color", Color(0.86, 0.93, 1.0))
	b.add_theme_color_override(&"font_hover_color", Color(1.0, 1.0, 1.0))
	b.add_theme_stylebox_override(&"normal", _box(Color(0.06, 0.12, 0.2, 0.85), Color(0.56, 0.86, 1.0, 0.45)))
	b.add_theme_stylebox_override(&"hover", _box(Color(0.1, 0.2, 0.32, 0.95), Color(0.56, 0.86, 1.0, 0.8)))
	b.add_theme_stylebox_override(&"pressed", _box(Color(0.14, 0.34, 0.56, 0.95), Color(0.7, 0.9, 1.0, 0.9)))
	b.anchor_left = 1.0
	b.anchor_top = 1.0
	b.anchor_right = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = -14.0
	b.offset_top = -12.0
	b.offset_right = -14.0
	b.offset_bottom = -12.0
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.pressed.connect(_open_full)
	layer.add_child(b)


func _open_full() -> void:
	var err: Error = OS.shell_open(FULL_URL)
	if err != OK:
		push_warning("Could not open " + FULL_URL)


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _lite_label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override(&"outline_size", 5)
	return l


## Throws one lance from the camera side at `p`. The lance stops at the first body on its
## way (its own raycast) or at `p`, and plays its impact preset there.
func _throw_at(p: Vector3) -> void:
	if _lance == null:
		return
	var lance: GlaciluxProjectile3D = _lance.instantiate() as GlaciluxProjectile3D
	if lance == null:
		return
	lance.free_when_done = true
	root.add_child(lance)
	lance.global_position = cam.global_transform * MUZZLE
	lance.fire_at(p)


## Clears every lance and impact: the lance spawns its impact as its own sibling, so both
## live under root next to the crates and barrels.
func _reset_all() -> void:
	for c in root.get_children():
		if c is GlaciluxEffect3D:
			c.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_R:
		_reset_all()
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var hit: Dictionary = _pick(mb.position)
		if not hit.is_empty():
			var p: Vector3 = hit["position"]
			_throw_at(p)


func _process(delta: float) -> void:
	_t += delta
	if not autotest or _t < _next_auto:
		return
	_next_auto = _t + 0.9
	var step: int = _auto_step % (_targets.size() + 1)
	_auto_step += 1
	if step < _targets.size():
		_throw_at(_targets[step].global_position + Vector3(0.0, 0.25, 0.3))
	else:
		# A floor hit, then R, so both paths run in the autotest.
		_throw_at(Vector3(1.6, 0.0, 1.4))
		if _auto_step % (2 * (_targets.size() + 1)) == 0:
			_reset_all()


func _pick(screen: Vector2) -> Dictionary:
	var from: Vector3 = cam.project_ray_origin(screen)
	var to: Vector3 = from + cam.project_ray_normal(screen) * 200.0
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	return get_world_3d().direct_space_state.intersect_ray(q)
