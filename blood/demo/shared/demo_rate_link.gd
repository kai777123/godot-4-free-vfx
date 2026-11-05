extends CanvasLayer
## Demo only: a small "Rate it on itch »" link in a corner of every demo scene.
## It is an autoload (project.godot [autoload] RateLink), so the scene scripts stay as they
## are. Pressing it opens the /rate page of the product the demo belongs to in the browser:
## the Lite demo (lite scene below) opens the Lite's own page, every other demo scene the full
## pack's page. No popup, no timer, no count: one quiet button.
##
## Where it sits, found by looking at the scene's own UI (no per-pack layout):
##  - a Lite demo has a "Get the full pack" / "Full version: ..." button in the corner (found by
##    its text, or by a gennai.itch.io tooltip): the link tries the place to the left of it, in
##    the same row;
##  - with a button bar along the bottom edge (a wide, low Control touching the bottom) and no
##    Full button, the link sits in the right corner just above the bar;
##  - with neither, it takes the bottom-right corner.
## Then the spot is checked against what the scene draws there: a button, a label's text, or a
## panel (a card, the bar, an info box) that the link would only partly cover. A panel that
## would hold the whole link is fine. When the spot is taken the link tries the bottom-left
## corner, then goes up in small steps (right, then left) until nothing is under it. When no
## spot is free: with a big panel open (the start or help card) it stays out of sight until the
## card closes, otherwise it keeps the spot with the least in the way. Re-checked every second
## or two, so a card that opens or a bar that grows moves it out of the way.
## Hidden with --noui (the store-capture flag) and in the benchmark scene.
##
## Generated from WS/shared/rate_link/demo_rate_link.gd by tools/vfxpack/rate_link_sync.py.
## Edit the canonical file, never this copy.
##   --ratecheck   prints "RATELINK scene=<name> url=<rate url> lite=<0|1> visible=<0|1>" once.

const RATE_LINK_VERSION: int = 5
const FULL_RATE_URL: String = "https://gennai.itch.io/blood-hit-vfx-godot-4/rate"
const LITE_RATE_URL: String = "https://gennai.itch.io/free-hit-spark-vfx-godot-4/rate"
const LITE_SCENES: Array = ["lite_demo"]
const LINK_TEXT: String = "Rate it on itch »"
const NO_UI_ARG: String = "--noui"
const GAP: float = 8.0
const MARGIN: float = 14.0
const BASE_ABOVE: float = 12.0
const CLEAR: float = 6.0
const STEP: float = 4.0
const BAR_MAX_HEIGHT: float = 140.0
const SCAN_LIMIT: int = 3000
const MODAL_AREA: float = 0.2
const BAR_RISE: float = 130.0

var _button: Button
var _full_button: Button
var _clock: float = 0.0
var _next_scan: float = 0.0
var _scanned: int = 0
var _printed: bool = false
var _solids: Array[Rect2] = []
var _frames: Array[Rect2] = []
var _bars: Array[Rect2] = []
var _covered: bool = false


func _ready() -> void:
	name = "RateLink"
	layer = 11
	if OS.get_cmdline_user_args().has(NO_UI_ARG):
		set_process(false)
		return
	_button = Button.new()
	_button.name = "RateButton"
	_button.text = LINK_TEXT
	_button.tooltip_text = FULL_RATE_URL
	_button.focus_mode = Control.FOCUS_NONE
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.add_theme_font_size_override(&"font_size", 16)
	_button.add_theme_color_override(&"font_color", Color(0.86, 0.9, 0.95, 0.9))
	_button.add_theme_color_override(&"font_hover_color", Color(1.0, 1.0, 1.0))
	_button.add_theme_stylebox_override(&"normal", _box(Color(0.04, 0.06, 0.09, 0.8), Color(0.8, 0.88, 1.0, 0.3)))
	_button.add_theme_stylebox_override(&"hover", _box(Color(0.1, 0.14, 0.2, 0.95), Color(0.8, 0.9, 1.0, 0.7)))
	_button.add_theme_stylebox_override(&"pressed", _box(Color(0.16, 0.22, 0.32, 0.95), Color(0.9, 0.95, 1.0, 0.9)))
	_button.anchor_left = 1.0
	_button.anchor_top = 1.0
	_button.anchor_right = 1.0
	_button.anchor_bottom = 1.0
	_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_apply(1280.0 - MARGIN, 720.0 - BASE_ABOVE)
	_button.pressed.connect(_open)
	add_child(_button)
	visible = false


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


## The scene name of the running demo ("" before the first scene).
func _scene_name() -> String:
	var s: Node = get_tree().current_scene
	if s == null:
		return ""
	return s.scene_file_path.get_file().get_basename()


func _is_lite() -> bool:
	return LITE_SCENES.has(_scene_name())


func rate_url() -> String:
	return LITE_RATE_URL if _is_lite() else FULL_RATE_URL


func _open() -> void:
	var url: String = rate_url()
	var err: Error = OS.shell_open(url)
	if err != OK:
		push_warning("Could not open " + url)


## Puts the link's right edge at `right` and its bottom edge at `bottom` (screen pixels of the
## viewport): both are given to the bottom-right anchors as offsets from the corner.
func _apply(right: float, bottom: float) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var r: float = right - vp.x
	var b: float = bottom - vp.y
	_button.offset_left = r
	_button.offset_right = r
	_button.offset_top = b
	_button.offset_bottom = b


## The "Full version" button of a Lite demo: a button whose tooltip is a gennai.itch.io page or
## whose text says it opens the full pack.
func _is_full_button(b: Button) -> bool:
	if b == _button:
		return false
	var t: String = b.text.to_lower()
	if t.begins_with("full version") or t.begins_with("get the full") or t.contains("full pack"):
		return true
	return b.tooltip_text.begins_with("https://gennai.itch.io/") and not b.tooltip_text.ends_with("/rate")


## A Control's rectangle on the screen (its own scale and its parents' included).
func _screen_rect(c: Control) -> Rect2:
	return c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)


## The part of a label that holds text: a centred line in a wide label covers only its width.
func _text_rect(l: Label, r: Rect2) -> Rect2:
	if l.text.strip_edges() == "":
		return Rect2()
	if l.autowrap_mode != TextServer.AUTOWRAP_OFF or l.text.contains("\n") or l.size.x <= 0.0:
		return r
	var font: Font = l.get_theme_font(&"font")
	if font == null:
		return r
	var w: float = font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, l.get_theme_font_size(&"font_size")).x
	w *= r.size.x / l.size.x
	if w >= r.size.x:
		return r
	var x: float = r.position.x
	if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER:
		x += (r.size.x - w) * 0.5
	elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		x += r.size.x - w
	return Rect2(x, r.position.y, w, r.size.y)


## Sorts one visible Control of the scene's UI: a panel with a look of its own is a frame (the
## link may sit wholly inside it, never across its edge); buttons, text and pictures are solid
## (the link may not touch them). Plain containers and hidden or see-through things count for
## nothing, and neither does anything that fills most of the screen (a fade, the root).
func _collect(c: Control, r: Rect2, vp: Vector2) -> void:
	if c == _button or c == _full_button or r.size.x < 2.0 or r.size.y < 2.0 or c.modulate.a < 0.05:
		return
	if r.size.x * r.size.y >= vp.x * vp.y * 0.7:
		return
	if c is PanelContainer or c is Panel:
		var sb: StyleBox = c.get_theme_stylebox(&"panel")
		if sb != null and not (sb is StyleBoxEmpty):
			_frames.append(r)
	elif c is BaseButton:
		_solids.append(r)
	elif c is Label:
		var t: Rect2 = _text_rect(c as Label, r)
		if t.size.x > 0.0:
			_solids.append(t)
	elif c is RichTextLabel or c is TextureRect or c is ColorRect or c is Range or c is LineEdit or c is TextEdit:
		_solids.append(r)


## Looks through the scene's UI for the Full button, the bottom bar and everything the link must
## stay off. Does not go into the 3D world (the effects), and stops after SCAN_LIMIT nodes.
func _scan(n: Node, vp: Vector2) -> void:
	if _scanned >= SCAN_LIMIT or n == self or (n is Node3D and n != get_tree().current_scene):
		return
	_scanned += 1
	var b: Button = n as Button
	if b != null and _full_button == null and b.visible and _is_full_button(b):
		_full_button = b
	var c: Control = n as Control
	if c != null and c.is_visible_in_tree():
		var r: Rect2 = _screen_rect(c)
		if r.size.x >= vp.x * 0.6 and r.size.y > 8.0 and r.size.y <= BAR_MAX_HEIGHT and r.end.y >= vp.y - 3.0 and r.position.y > vp.y * 0.5:
			_bars.append(r)
		_collect(c, r, vp)
	for k: Node in n.get_children():
		_scan(k, vp)



## How much of the link's rectangle `q` lies on something it must not cover (0.0 = nothing).
func _in_the_way(q: Rect2, bars_solid: bool) -> float:
	var g: Rect2 = q.grow(CLEAR)
	var hit: float = 0.0
	for s: Rect2 in _solids:
		if g.intersects(s):
			hit += g.intersection(s).get_area() + 1.0
	for f: Rect2 in _frames:
		if g.intersects(f) and not f.grow(-CLEAR).encloses(q):
			hit += g.intersection(f).get_area() + 1.0
	if bars_solid:
		for bar: Rect2 in _bars:
			if g.intersects(bar):
				hit += g.intersection(bar).get_area() + 1.0
	return hit


## The first free spot, going up from the corner row in steps (right before left) until `max_rise`;
## returns (right edge, bottom edge, how much is in the way). The least bad spot when none is free.
func _search(sz: Vector2, right: float, left_edge: float, vp: Vector2, bars_solid: bool, max_rise: float) -> Vector3:
	var best: Vector3 = Vector3(right, vp.y - BASE_ABOVE, INF)
	var rise: float = 0.0
	while rise <= max_rise:
		var bottom: float = vp.y - BASE_ABOVE - rise
		for xe: float in [right, left_edge]:
			var q: Rect2 = Rect2(xe - sz.x, bottom - sz.y, sz.x, sz.y)
			if q.position.x < 0.0 or q.position.y < 0.0:
				continue
			var hit: float = _in_the_way(q, bars_solid)
			if hit <= 0.0:
				return Vector3(xe, bottom, 0.0)
			if hit < best.z:
				best = Vector3(xe, bottom, hit)
		rise += STEP
	return best


## Chooses the spot: the corner row first (left of the Full button when there is one), then the
## bottom-left corner, then higher up in steps, right before left. A bottom bar is kept clear
## (the link sits above it) unless that would take it high up, and then the empty end of the
## bar will do. When nothing is free: with a big panel open (the start or help card) the link
## waits out of sight until it closes, and otherwise it takes the spot with the least in the way.
func _choose(vp: Vector2) -> void:
	var sz: Vector2 = _button.get_combined_minimum_size()
	var right: float = vp.x - MARGIN
	var has_full: bool = _full_button != null and is_instance_valid(_full_button) and _full_button.is_inside_tree()
	if has_full:
		right = _screen_rect(_full_button).position.x - GAP
	var left_edge: float = MARGIN + sz.x
	var top_limit: float = vp.y * 0.55
	var spot: Vector3 = _search(sz, right, left_edge, vp, not has_full, BAR_RISE)
	if spot.z > 0.0:
		spot = _search(sz, right, left_edge, vp, false, top_limit)
	_covered = false
	if spot.z > 0.0:
		for f: Rect2 in _frames:
			if f.get_area() >= vp.x * vp.y * MODAL_AREA:
				_covered = true
	_apply(spot.x, spot.y)


func _process(delta: float) -> void:
	_clock += delta
	if _button == null:
		return
	var scene_name: String = _scene_name()
	var want: bool = scene_name != "" and not scene_name.contains("bench")
	if not want:
		visible = false
		return
	_button.tooltip_text = rate_url()
	if _clock >= _next_scan:
		_next_scan = _clock + (0.4 if _clock < 8.0 or _covered else 1.5)
		if _full_button != null and (not is_instance_valid(_full_button) or not _full_button.is_inside_tree()):
			_full_button = null
		_scanned = 0
		_solids.clear()
		_frames.clear()
		_bars.clear()
		var vp: Vector2 = get_viewport().get_visible_rect().size
		_scan(get_tree().root, vp)
		_choose(vp)
	if visible == _covered:
		visible = not _covered
	if not _printed and OS.get_cmdline_user_args().has("--ratecheck") and _clock > 1.0:
		_printed = true
		print("RATELINK scene=%s url=%s lite=%d visible=%d" % [scene_name, rate_url(), 1 if _is_lite() else 0, 1 if visible else 0])
