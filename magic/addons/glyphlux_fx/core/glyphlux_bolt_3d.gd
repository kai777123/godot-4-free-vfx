@tool
@icon("res://addons/glyphlux_fx/icons/bolt.svg")
class_name GlyphluxBolt3D
extends GlyphluxEffect3D
## A spell bolt: a glowing head with a trail, flown from where the node is to a point, with a
## built-in impact flash. The free pack has the dark ORB: a black heart, a violet rim and a
## dark-cored trail that sheds smoke and black chips. The full pack adds the BOLT, LANCE and
## SEEKER styles, the holy and arcane schools, and mark_on_hit: the hit starts a crawling curse
## on whatever was struck (here mark_on_hit finds nothing to mark and does nothing).
##
##   var bolt := GlyphluxBolt3D.new()
##   add_child(bolt)
##   bolt.global_position = hand
##   bolt.fire_at(statue_chest, statue)
##
## Layers: head (camera-facing quad), trail (ribbon rebuilt each frame from the head's path,
## world space), impact (camera-facing quad at the hit), and particles along the flight: sparks or
## motes, wisps (DARK: dark smoke, the others: soft motes), chips (DARK: black flakes with an
## ember rim), and the hit's sparks and motes. Step 7c (blind audit m14): the head is a solid
## white-hot body (it was a dark ring that read as an "O"), the trail tapers to a point and falls
## apart toward its end (it was a tube), DARK trails smoke and black chips and throws a few
## orange embers among its violet sparks (concept 01). Textures: none.

const _SHADER: String = "res://addons/glyphlux_fx/shaders/glyphlux_bolt.gdshader"
const _TRAIL_POINTS_MAX: int = 48
const _IMPACT_SECONDS: float = 0.35
## Desk k48 ("it just appears"): the launch - a small flash with no ring and a spit of sparks
## in the school's colour at the launch point, and the head grows from nothing.
const _MUZZLE_SECONDS: float = 0.18
const _HEAD_GROW_SECONDS: float = 0.1

## The free pack has the ORB only (BOLT, LANCE and SEEKER are in the full pack).
enum Style { ORB }

## Per style: head size, head stretch along the travel, trail width, trail length, speed
## (multipliers).
const _STYLE: Dictionary = {
	Style.ORB: [1.0, 1.0, 1.0, 1.0, 1.0],
}

## Emitted when the bolt arrives, with the world point and the node it was fired at (or null).
signal hit(world_point: Vector3, target: Node)

@export var style: Style = Style.ORB:
	set(value):
		var changed: bool = value != style
		style = value
		if changed and _built:
			_rebuild_queued = true
## Metres per second.
@export_range(0.5, 80.0, 0.1) var speed: float = 9.0
## Head diameter in metres.
@export_range(0.05, 2.0, 0.01) var head_size: float = 0.42
## Trail length in metres and its width at the head.
@export_range(0.0, 10.0, 0.05) var trail_length: float = 2.2
@export_range(0.01, 1.0, 0.01) var trail_width: float = 0.24
## Full pack: start a crawling curse on the target when the bolt hits it. The free pack has no
## curse to start, so this does nothing here; it is kept so a scene upgraded to the full pack
## keeps its setting.
@export var mark_on_hit: bool = true
## mark()'s strength when mark_on_hit fires.
@export_range(0.1, 4.0, 0.05) var mark_strength: float = 1.0
## Draw the bolt's own hit (flash, sparks and hit light). Turn off when a GlyphluxImpact3D (or
## your own effect) bursts on the `hit` signal, or the two flashes stack into one twice as big.
@export var draw_hit: bool = true
## Brightness on top of the palette.
@export_range(0.1, 2.0, 0.01) var brightness: float = 0.9

@export_group("Launch point")
## Where the bolt leaves from: a staff tip, a hand, a gun barrel. When set, fire() and fire_at()
## start the flight at its global position instead of this node's (a spell no longer appears out
## of thin air). Takes precedence over cast_node.
@export var muzzle: Node3D
## Any Node3D the bolt leaves from: its global position (a node with get_launch_point() or a
## `reach`, like the full pack's casting circle, says where its orb is). The bolt adds no launch flash of its own, so it never doubles
## the flash a Cast3D's release already draws.
@export var cast_node: NodePath

var _clock: float = 0.0
var _flying: bool = false
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _target: Node
var _t: float = 0.0
var _flight: float = 0.0
var _trail_pts: PackedVector3Array = PackedVector3Array()
var _trail_fade: float = 0.0
var _impact_t: float = -1.0
var _head: MeshInstance3D
var _trail: MeshInstance3D
var _impact: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_mat: ShaderMaterial
var _head_mat: ShaderMaterial
var _impact_mat: ShaderMaterial
var _ctrl: Vector3 = Vector3.ZERO
var _vel: Vector3 = Vector3.FORWARD
var _fire_t: float = -1.0e9
var _path_mat: ShaderMaterial
var _smoke_mat: ShaderMaterial
var _chips_mat: ShaderMaterial
var _hit_sparks_mat: ShaderMaterial
var _hit_motes_mat: ShaderMaterial
var _head_light: OmniLight3D
var _hit_light: OmniLight3D
var _muzzle: MeshInstance3D
var _muzzle_mat: ShaderMaterial
var _muzzle_sparks_mat: ShaderMaterial


## Flies from this node's current position to `world_point`; `target` is what gets marked.
func fire_at(world_point: Vector3, target: Node = null) -> void:
	if not _built:
		_build()
	global_position = _launch_point()
	_from = global_position
	_to = world_point
	_target = target
	_t = 0.0
	var dist: float = _from.distance_to(_to)
	_flight = maxf(dist / maxf(speed * _style_k(4), 0.01), 0.01)
	# A straight flight (the full pack's SEEKER curves in to the target).
	var dir: Vector3 = (_to - _from).normalized() if dist > 0.0001 else Vector3.FORWARD
	_ctrl = (_from + _to) * 0.5
	_fire_t = _clock
	_flying = true
	_trail_pts.clear()
	# The trail is anchored on the launch point (the staff tip's centre), not on the first
	# step of the flight, so it leaves from inside the cast instead of a little way off.
	_trail_pts.append(_from)
	_trail_fade = 1.0
	if _head:
		_head.visible = true
	if _muzzle:
		_muzzle.global_position = _from + dir * 0.04
		_muzzle.visible = true
		if _muzzle_mat:
			_muzzle_mat.set_shader_parameter("seed", fmod(_clock * 7.3 + float(_effective_seed % 29), 6.28))
	# k48: the head drew one frame at full size with the last flight's velocity (a white streak
	# across the staff tip) when this node had already run its _process this frame: push the
	# new flight's uniforms now.
	_vel = dir * 0.001
	_rebuild_trail()
	_push_uniforms()


## trigger(): flies 3 m along this node's -Z.
func trigger() -> void:
	if not _flying:
		fire(-global_basis.z, 3.0)


## Flies `distance` metres along `direction` (no target, nothing marked).
func fire(direction: Vector3, distance: float = 10.0) -> void:
	fire_at(_launch_point() + direction.normalized() * distance, null)


## The world point the next flight starts from: muzzle, else cast_node, else this node.
func _launch_point() -> Vector3:
	if muzzle != null and is_instance_valid(muzzle) and muzzle.is_inside_tree():
		return muzzle.global_position
	if not cast_node.is_empty() and is_inside_tree():
		var n: Node3D = get_node_or_null(cast_node) as Node3D
		if n != null and n.is_inside_tree():
			# A Cast3D says where its orb is (on the tip in tip_mode, `reach` in front otherwise).
			if n.has_method(&"get_launch_point"):
				var lp: Variant = n.call(&"get_launch_point")
				if lp is Vector3:
					return lp
			# Anything else with a `reach`: that far in front of itself (its -Z).
			var r: Variant = n.get("reach")
			if r is float:
				var reach_m: float = r
				return n.global_transform * Vector3(0.0, 0.0, -reach_m)
			return n.global_position
	return global_position


func is_flying() -> bool:
	return _flying


func _build() -> void:
	_teardown()
	_head = MeshInstance3D.new()
	_head.name = "GlyphluxBoltHead"
	var hs: float = head_size * _style_k(0)
	_head.mesh = GlyphluxMeshes.quad(Vector2(hs * 2.2, hs * 2.2))
	_head.custom_aabb = AABB(Vector3.ONE * -head_size * 2.0, Vector3.ONE * head_size * 4.0)
	_head_mat = _setup(_head, 0, 2)
	_head.visible = false
	_trail_mesh = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.name = "GlyphluxBoltTrail"
	_trail.mesh = _trail_mesh
	_trail.top_level = true
	_trail_mat = _setup(_trail, 1, 1)
	_impact = MeshInstance3D.new()
	_impact.name = "GlyphluxBoltImpact"
	_impact.mesh = GlyphluxMeshes.quad(Vector2(1.3, 1.3))
	_impact.top_level = true
	_impact.custom_aabb = AABB(Vector3.ONE * -1.2, Vector3.ONE * 2.4)
	_impact_mat = _setup(_impact, 2, 3)
	_impact.visible = false
	_muzzle = MeshInstance3D.new()
	_muzzle.name = "GlyphluxBoltMuzzle"
	_muzzle.mesh = GlyphluxMeshes.quad(Vector2(0.42, 0.42))
	_muzzle.top_level = true
	_muzzle.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE * 1.0)
	_muzzle_mat = _setup(_muzzle, 2, 3)
	_muzzle.visible = false
	# Step 7: what PYROLUX's and EDGEFLUX's hits have - light on the scene, sparks off the path and
	# off the struck surface. Path layers are in world space (the curve is world space).
	var q: float = quality_factor()
	_path_mat = _add_particles("GlyphluxBoltPath", GlyphluxMeshes.puffs(maxi(int(70.0 * q), 10), _effective_seed), 2, true, 60.0)
	_smoke_mat = _add_particles("GlyphluxBoltWisps", GlyphluxMeshes.puffs(maxi(int(40.0 * q), 6), _effective_seed + 5), 0, true, 60.0)
	_chips_mat = _add_particles("GlyphluxBoltChips", GlyphluxMeshes.puffs(maxi(int(36.0 * q), 6), _effective_seed + 11), 1, true, 60.0)
	_hit_sparks_mat = _add_particles("GlyphluxBoltHitSparks", GlyphluxMeshes.puffs(maxi(int(64.0 * q), 8), _effective_seed + 9), 4, true, 60.0)
	_hit_motes_mat = _add_particles("GlyphluxBoltHitMotes", GlyphluxMeshes.puffs(maxi(int(30.0 * q), 6), _effective_seed + 13), 4, true, 60.0)
	_muzzle_sparks_mat = _add_particles("GlyphluxBoltMuzzleSparks", GlyphluxMeshes.puffs(maxi(int(18.0 * q), 6), _effective_seed + 17), 4, true, 60.0)
	_head_light = _make_light()
	_hit_light = _make_light()
	if _head_light:
		_head_light.top_level = true
	if _hit_light:
		_hit_light.top_level = true
	_built = true
	_palette_dirty = true
	_apply_palette()
	_push_uniforms()


func _setup(mi: MeshInstance3D, part: int, priority: int) -> ShaderMaterial:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = _make_material(_SHADER)
	mat.set_shader_parameter("part", part)
	mat.render_priority = priority
	mi.material_override = mat
	add_child(mi)
	_layers.append(mi)
	return mat


func _process(delta: float) -> void:
	super._process(delta)
	if not _built:
		return
	_clock += delta
	if _flying:
		_t += delta
		var k: float = clampf(_t / _flight, 0.0, 1.0)
		var prev: Vector3 = global_position
		global_position = _from.lerp(_to, k)
		if global_position.distance_squared_to(prev) > 0.0000001:
			_vel = global_position - prev
		_trail_pts.append(global_position)
		if k >= 1.0:
			_arrive()
	elif _trail_fade > 0.0:
		_trail_fade = maxf(_trail_fade - delta / 0.3, 0.0)
	_trim_trail()
	_rebuild_trail()
	if _muzzle and _muzzle.visible and _clock - _fire_t > _MUZZLE_SECONDS:
		_muzzle.visible = false
	if _impact_t >= 0.0:
		var b: float = (_clock - _impact_t) / _IMPACT_SECONDS
		if b >= 1.0:
			_impact.visible = false
			# The impact's sparks, motes and light outlive its flash; the clock stops when they are done.
			if not _hit_age_ok(_clock - _impact_t):
				_impact_t = -1.0
		elif _impact_mat:
			_impact_mat.set_shader_parameter("burst", b)
	_push_uniforms()


func _arrive() -> void:
	_flying = false
	_head.visible = false
	_impact.global_position = _to
	if draw_hit:
		_impact.visible = true
		if _impact_mat:
			_impact_mat.set_shader_parameter("seed", fmod(_clock * 13.7 + float(_effective_seed % 31), 6.28))
		_impact_t = _clock
	if mark_on_hit and _target != null:
		var m: Node = _find_mark(_target)
		if m != null:
			m.call("mark", _to, mark_strength)
	hit.emit(_to, _target)


## The node to mark: the target itself if it has mark(), else its first descendant that does.
static func _find_mark(n: Node) -> Node:
	if n == null:
		return null
	if n.has_method("mark") and n.has_method("purge"):
		return n
	for c: Node in n.get_children():
		var f: Node = _find_mark(c)
		if f != null:
			return f
	return null


func _trim_trail() -> void:
	if _trail_pts.size() > _TRAIL_POINTS_MAX:
		_trail_pts = _trail_pts.slice(_trail_pts.size() - _TRAIL_POINTS_MAX)
	# Keep only the newest trail_length metres.
	var total: float = 0.0
	var keep_from: int = 0
	for i in range(_trail_pts.size() - 1, 0, -1):
		total += _trail_pts[i].distance_to(_trail_pts[i - 1])
		if total > trail_length * _style_k(3):
			keep_from = i - 1
			break
	if keep_from > 0:
		_trail_pts = _trail_pts.slice(keep_from)


func _rebuild_trail() -> void:
	if _trail_mesh == null:
		return
	_trail_mesh.clear_surfaces()
	if _trail_pts.size() < 2 or _trail_fade <= 0.0:
		return
	# k48 follow-up: right after the launch the trail is one long segment (launch point -> first
	# step, 20-30 cm), and the run-in drawn across one quad read as a flat wedge. Cut it into
	# pieces of 3 cm or less so the run-in is a curve, not a straight-sided triangle.
	var pts: PackedVector3Array = PackedVector3Array()
	pts.append(_trail_pts[0])
	for j in range(1, _trail_pts.size()):
		var a: Vector3 = _trail_pts[j - 1]
		var b: Vector3 = _trail_pts[j]
		var pieces: int = clampi(ceili(a.distance_to(b) / 0.03), 1, 24)
		for k in range(1, pieces + 1):
			pts.append(a.lerp(b, float(k) / float(pieces)))
	var n: int = pts.size()
	# Head first: UV.y 0 at the newest point.
	var lengths: PackedFloat32Array = PackedFloat32Array()
	lengths.resize(n)
	var acc: float = 0.0
	lengths[n - 1] = 0.0
	for i in range(n - 2, -1, -1):
		acc += pts[i + 1].distance_to(pts[i])
		lengths[i] = acc
	var full: float = maxf(trail_length * _style_k(3), 0.01)
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _trail_mat)
	for i in range(n - 1, -1, -1):
		var p: Vector3 = pts[i]
		var tng: Vector3 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)])
		if tng.length_squared() < 0.0000001:
			tng = Vector3.FORWARD
		var t: float = clampf(lengths[i] / full, 0.0, 1.0)
		# UV2.x: metres from the oldest end (the shader grows the trail in from it), UV2.y: metres
		# from the head.
		var from_tail: float = lengths[0] - lengths[i]
		for side: float in [-1.0, 1.0]:
			_trail_mesh.surface_set_normal(tng.normalized())
			_trail_mesh.surface_set_uv(Vector2(side, t))
			_trail_mesh.surface_set_uv2(Vector2(from_tail, lengths[i]))
			_trail_mesh.surface_add_vertex(p)
	_trail_mesh.surface_end()


func reset() -> void:
	super.reset()
	_flying = false
	_trail_pts.clear()
	_trail_fade = 0.0
	_impact_t = -1.0
	_fire_t = -1.0e9
	_head = null
	_trail = null
	_impact = null
	_trail_mesh = null
	_trail_mat = null
	_head_mat = null
	_impact_mat = null
	_path_mat = null
	_smoke_mat = null
	_chips_mat = null
	_hit_sparks_mat = null
	_muzzle = null
	_muzzle_mat = null
	_muzzle_sparks_mat = null
	_hit_motes_mat = null
	_head_light = null
	_hit_light = null


func _push_uniforms() -> void:
	var dark: float = 1.0 if school == Glyphlux.School.DARK else 0.0
	var deep: Vector3 = GlyphluxImpact3D.deep_shift(school)
	_push_particles_and_lights()
	for mat: ShaderMaterial in _materials:
		if mat == null or (mat.shader and mat.shader.resource_path == _PARTICLE_SHADER):
			continue
		mat.set_shader_parameter("style", int(style))
		mat.set_shader_parameter("hdr", 2.4)
		mat.set_shader_parameter("pull", 0.3)
		mat.set_shader_parameter("sg_time", _clock)
		mat.set_shader_parameter("trail_width", trail_width * _style_k(2))
		mat.set_shader_parameter("dark_core", dark)
		mat.set_shader_parameter("seed", float(_effective_seed % 997) * 0.37)
		mat.set_shader_parameter("glow_gain", Glyphlux.renderer_gain_opaque() * brightness)
		mat.set_shader_parameter("deep_shift", deep)
	if _trail_mat:
		_trail_mat.set_shader_parameter("fade", _trail_fade)
		_trail_mat.set_shader_parameter("trail_scroll", speed * _style_k(4) / maxf(trail_length * _style_k(3), 0.05))
	if _impact_mat:
		_impact_mat.set_shader_parameter("dur", _IMPACT_SECONDS)
		_impact_mat.set_shader_parameter("ground", 0.0)
	if _head_mat:
		_head_mat.set_shader_parameter("vel_world", _vel)
		_head_mat.set_shader_parameter("stretch", _style_k(1))
		_head_mat.set_shader_parameter("head_grow", smoothstep(0.0, _HEAD_GROW_SECONDS, _clock - _fire_t))
	if _trail_mat:
		# The trail is as wide as the head allows while the head is still growing (its wide end
		# would stand out beside a small head).
		_trail_mat.set_shader_parameter("head_grow", smoothstep(0.0, _HEAD_GROW_SECONDS, _clock - _fire_t))
	if _muzzle_mat:
		var ms: float = _clock - _fire_t
		_muzzle_mat.set_shader_parameter("burst", clampf(ms / _MUZZLE_SECONDS, 0.0, 1.0))
		_muzzle_mat.set_shader_parameter("dur", _MUZZLE_SECONDS)
		_muzzle_mat.set_shader_parameter("age_s", ms)
		# ground = 1: no ring (a ring facing the camera read as a flat board, k46), a weaker flash.
		_muzzle_mat.set_shader_parameter("ground", 1.0)
		_muzzle_mat.set_shader_parameter("pull", 0.0)


func _push_particles_and_lights() -> void:
	var gain: float = Glyphlux.renderer_gain() * brightness
	var dark: bool = school == Glyphlux.School.DARK
	var travel: Vector3 = (_to - _from).normalized() if _to.distance_squared_to(_from) > 0.0001 else Vector3.FORWARD
	var hs: float = head_size * _style_k(0)
	var deep: Vector3 = GlyphluxImpact3D.deep_shift(school)
	for m: ShaderMaterial in [_path_mat, _smoke_mat, _chips_mat, _hit_sparks_mat, _hit_motes_mat]:
		if m == null:
			continue
		m.set_shader_parameter("deep_shift", deep)
		m.set_shader_parameter("ramp", 1.0)
		m.set_shader_parameter("ember_col", GlyphluxImpact3D.EMBER_COL)
		m.set_shader_parameter("ember_frac", 0.1 if dark and m != _smoke_mat and m != _chips_mat else 0.0)
	for m: ShaderMaterial in [_path_mat, _smoke_mat, _chips_mat]:
		if m == null:
			continue
		m.set_shader_parameter("sg_time", _clock)
		m.set_shader_parameter("mode", 0)
		m.set_shader_parameter("shape", 4)
		m.set_shader_parameter("p_from", _from)
		m.set_shader_parameter("p_ctrl", _ctrl)
		m.set_shader_parameter("p_to", _to)
		m.set_shader_parameter("fire_t", _fire_t)
		m.set_shader_parameter("flight", _flight)
		m.set_shader_parameter("level", 1.0)
		m.set_shader_parameter("glow_gain", gain)
		m.set_shader_parameter("dir_mode", 1)
	if _path_mat:
		var m: ShaderMaterial = _path_mat
		# The full pack's thin styles shed streaks; the ORB sheds motes.
		var streaky: bool = false
		m.set_shader_parameter("kind", 0 if streaky else 1)
		m.set_shader_parameter("inherit", 0.25 if streaky else 0.08)
		m.set_shader_parameter("life_min", 0.18 if streaky else 0.35)
		m.set_shader_parameter("life_max", 0.4 if streaky else 0.8)
		m.set_shader_parameter("speed_min", 0.4 if streaky else 0.15)
		m.set_shader_parameter("speed_max", 2.2 if streaky else 0.7)
		m.set_shader_parameter("drag", 3.0)
		m.set_shader_parameter("gravity", 1.5 if streaky else -0.4)
		m.set_shader_parameter("turbulence", 0.0 if streaky else 0.3)
		m.set_shader_parameter("size_start", hs * (0.06 if streaky else 0.1))
		m.set_shader_parameter("size_end", hs * 0.03)
		m.set_shader_parameter("streak", 0.05)
		m.set_shader_parameter("streak_var", 0.5)
		m.set_shader_parameter("taper", 0.6)
		m.set_shader_parameter("hot_time", 0.35)
		m.set_shader_parameter("fade_in", 0.02)
		m.set_shader_parameter("fade_out", 0.5)
		m.set_shader_parameter("cover", 0.1)
		m.set_shader_parameter("hdr", 2.4)
		m.set_shader_parameter("twinkle", 0.5)
	if _smoke_mat:
		var m: ShaderMaterial = _smoke_mat
		# DARK: dark smoke left hanging along the flight (alpha, it darkens what is behind).
		# Sized on the ORB's head so the thin BOLT / LANCE still leave a readable trail of it.
		var sm: float = maxf(hs, 0.3)
		m.set_shader_parameter("kind", 3 if dark else 1)
		m.set_shader_parameter("inherit", 0.05)
		m.set_shader_parameter("life_min", 0.5)
		m.set_shader_parameter("life_max", 1.0)
		m.set_shader_parameter("speed_min", 0.05)
		m.set_shader_parameter("speed_max", 0.3)
		m.set_shader_parameter("drag", 1.5)
		m.set_shader_parameter("gravity", -0.3)
		m.set_shader_parameter("turbulence", 0.25)
		m.set_shader_parameter("size_start", sm * (0.5 if dark else 0.12))
		m.set_shader_parameter("size_end", sm * (0.85 if dark else 0.05))
		m.set_shader_parameter("fade_in", 0.08)
		m.set_shader_parameter("fade_out", 0.6)
		m.set_shader_parameter("smoke_opacity", 0.38 * (0.8 if Glyphlux.renderer_gain() > 1.0 else 1.0))
		m.set_shader_parameter("smoke_glow", 0.3)
		m.set_shader_parameter("smoke_col", Color(0.045, 0.02, 0.065))
		m.set_shader_parameter("cover", 0.08)
		m.set_shader_parameter("hdr", 2.0)
	if _chips_mat:
		var m: ShaderMaterial = _chips_mat
		# DARK: black flakes thrown off the head, their rims still glowing (concept 01);
		# the others: fine glints.
		m.set_shader_parameter("kind", 2 if dark else 1)
		m.set_shader_parameter("inherit", 0.12)
		m.set_shader_parameter("life_min", 0.45)
		m.set_shader_parameter("life_max", 0.95)
		m.set_shader_parameter("speed_min", 0.3)
		m.set_shader_parameter("speed_max", 1.3)
		m.set_shader_parameter("drag", 2.0)
		m.set_shader_parameter("gravity", 1.2 if dark else -0.3)
		m.set_shader_parameter("turbulence", 0.35)
		m.set_shader_parameter("size_start", 0.024 if dark else 0.022)
		m.set_shader_parameter("size_end", 0.016 if dark else 0.008)
		m.set_shader_parameter("spin", 4.0)
		m.set_shader_parameter("fade_in", 0.03)
		m.set_shader_parameter("fade_out", 0.4)
		m.set_shader_parameter("twinkle", 0.7)
		m.set_shader_parameter("cover", 0.08)
		m.set_shader_parameter("hdr", 2.0)
		if dark:
			m.set_shader_parameter("glow_gain", gain * 0.3)
	var hit_age: float = _clock - _impact_t if _impact_t >= 0.0 else -1.0
	var away: Vector3 = (-travel + Vector3.UP * 0.35).normalized()
	for m: ShaderMaterial in [_hit_sparks_mat, _hit_motes_mat]:
		if m == null:
			continue
		m.set_shader_parameter("sg_time", _clock)
		m.set_shader_parameter("mode", 1)
		m.set_shader_parameter("shape", 0)
		m.set_shader_parameter("origin", _to - travel * 0.05)
		m.set_shader_parameter("age", hit_age if _hit_age_ok(hit_age) else -1.0)
		m.set_shader_parameter("glow_gain", gain)
		m.set_shader_parameter("dir_mode", 0)
		m.set_shader_parameter("emit_dir", away)
	if _hit_sparks_mat:
		var m: ShaderMaterial = _hit_sparks_mat
		m.set_shader_parameter("kind", 0)
		m.set_shader_parameter("spread", 1.25)
		m.set_shader_parameter("life_min", 0.18)
		m.set_shader_parameter("life_max", 0.6)
		m.set_shader_parameter("speed_min", 1.2)
		m.set_shader_parameter("speed_max", 5.0)
		m.set_shader_parameter("drag", 2.4)
		m.set_shader_parameter("gravity", 9.5)
		m.set_shader_parameter("delay_spread", 0.015)
		m.set_shader_parameter("size_start", 0.02)
		m.set_shader_parameter("size_end", 0.008)
		m.set_shader_parameter("streak", 0.05)
		m.set_shader_parameter("streak_var", 0.75)
		m.set_shader_parameter("taper", 0.7)
		m.set_shader_parameter("hot_time", 0.3)
		m.set_shader_parameter("fade_in", 0.0)
		m.set_shader_parameter("fade_out", 0.5)
		m.set_shader_parameter("cover", 0.1)
		m.set_shader_parameter("hdr", 2.8)
	if _hit_motes_mat:
		var m: ShaderMaterial = _hit_motes_mat
		m.set_shader_parameter("kind", 1)
		m.set_shader_parameter("spread", 2.0)
		m.set_shader_parameter("life_min", 0.5)
		m.set_shader_parameter("life_max", 1.1)
		m.set_shader_parameter("speed_min", 0.4)
		m.set_shader_parameter("speed_max", 1.6)
		m.set_shader_parameter("drag", 2.5)
		m.set_shader_parameter("gravity", -0.4)
		m.set_shader_parameter("turbulence", 0.3)
		m.set_shader_parameter("delay_spread", 0.08)
		m.set_shader_parameter("size_start", 0.035)
		m.set_shader_parameter("size_end", 0.012)
		m.set_shader_parameter("fade_in", 0.05)
		m.set_shader_parameter("fade_out", 0.6)
		m.set_shader_parameter("twinkle", 0.6)
		m.set_shader_parameter("cover", 0.08)
		m.set_shader_parameter("hdr", 2.0)
	if _muzzle_sparks_mat:
		var m: ShaderMaterial = _muzzle_sparks_mat
		var ma: float = _clock - _fire_t
		m.set_shader_parameter("deep_shift", deep)
		m.set_shader_parameter("ramp", 1.0)
		m.set_shader_parameter("ember_frac", 0.0)
		m.set_shader_parameter("sg_time", _clock)
		m.set_shader_parameter("mode", 1)
		m.set_shader_parameter("shape", 0)
		m.set_shader_parameter("origin", _from + travel * 0.05)
		m.set_shader_parameter("age", ma if ma >= 0.0 and ma < 0.6 else -1.0)
		m.set_shader_parameter("glow_gain", gain)
		m.set_shader_parameter("dir_mode", 0)
		m.set_shader_parameter("emit_dir", travel)
		m.set_shader_parameter("kind", 0)
		m.set_shader_parameter("spread", 0.75)
		m.set_shader_parameter("life_min", 0.1)
		m.set_shader_parameter("life_max", 0.3)
		m.set_shader_parameter("speed_min", 0.8)
		m.set_shader_parameter("speed_max", 2.6)
		m.set_shader_parameter("drag", 3.0)
		m.set_shader_parameter("gravity", 2.0)
		m.set_shader_parameter("delay_spread", 0.02)
		m.set_shader_parameter("size_start", 0.012)
		m.set_shader_parameter("size_end", 0.005)
		m.set_shader_parameter("streak", 0.035)
		m.set_shader_parameter("streak_var", 0.6)
		m.set_shader_parameter("taper", 0.7)
		m.set_shader_parameter("hot_time", 0.15)
		m.set_shader_parameter("fade_in", 0.0)
		m.set_shader_parameter("fade_out", 0.5)
		m.set_shader_parameter("cover", 0.1)
		m.set_shader_parameter("hdr", 2.0)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if _head_light:
		_head_light.global_position = global_position
		_drive_light(_head_light, (1.9 if dark else 1.3) * (1.0 if _flying else 0.0), 2.0 * clampf(head_size / 0.42, 0.5, 2.0))
	if _hit_light:
		var toward: Vector3 = (cam.global_position - _to).normalized() if cam else -travel
		_hit_light.global_position = _to + toward * 0.35
		var hl: float = 0.0
		if hit_age >= 0.0:
			hl = (4.2 * exp(-hit_age * 9.0) + 1.0 * exp(-hit_age * 3.5)) * smoothstep(0.0, 0.015, hit_age)
		_drive_light(_hit_light, hl, 1.9)


func _hit_age_ok(a: float) -> bool:
	return a >= 0.0 and a < 1.6


func _style_k(i: int) -> float:
	var row: Variant = _STYLE.get(style, [1.0, 1.0, 1.0])
	if row is Array:
		var arr: Array = row
		var v: Variant = arr[i]
		if v is float:
			return v
	return 1.0


func _apply_palette() -> void:
	super._apply_palette()
	_push_uniforms()


func _class_defaults() -> Dictionary:
	return {
		&"style": Style.ORB,
		&"speed": 9.0,
		&"head_size": 0.42,
		&"trail_length": 2.2,
		&"trail_width": 0.24,
		&"mark_on_hit": true,
		&"mark_strength": 1.0,
		&"draw_hit": true,
		&"brightness": 0.9,
	}
