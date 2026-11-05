@tool
class_name VulnaluxSpray3D
extends VulnaluxEffect3D
## Sparks thrown off a hit: sparks that streak out on a parabola, bounce once off the floor or
## a wall and burn out, and a puff of dust. No physics and no GPUParticles: the vertex shader
## solves each spark's flight and the moment it meets the floor or a wall
## (vulnalux_drop.gdshader). The free pack is bloodless and leaves nothing behind; the full pack
## throws blood that splats on the floor and the walls and stays there.
##
##   var s := VulnaluxSpray3D.new()
##   add_child(s)
##   s.walls = [Plane(Vector3(0, 0, 1), -2.0)]           # a wall at z = -2 facing +z
##   s.burst(hit_point, blow_direction, surface_normal)

const _SHADER: String = "res://addons/vulnalux_fx/shaders/vulnalux_drop.gdshader"
## Drops one node can hold in flight at once; a new burst reuses the oldest.
const SLOTS: int = 64
const GRAVITY: float = 9.8

## Sparks per burst at strength 1 (before quality).
@export_range(0, 60) var drop_count: int = 54
## Soft puffs of dust per burst.
@export_range(0, 16) var puff_count: int = 10
## Launch speed range, metres per second.
@export var speed_min: float = 1.2
@export var speed_max: float = 4.2
## Spread round the throw direction, degrees.
@export_range(0.0, 90.0) var cone_deg: float = 32.0
## How much of the throw follows the blow (the rest goes out of the surface).
@export_range(0.0, 1.0) var follow_blow: float = 0.6
## Largest blood drop, metres (the full pack's blood; sparks have their own size).
@export var drop_size_m: float = 0.024
## How thick the mist is.
@export_range(0.0, 3.0, 0.01) var mist: float = 1.0
## World height of the floor the sparks bounce on.
@export var floor_height: float = 0.0
## Walls the sparks can hit: world planes, normal towards the side the sparks fly in.
@export var walls: Array[Plane] = []:
	set(value):
		walls = value
		_push()
@export_group("Editor")
## In the editor: a burst along -Z every preview_seconds.
@export var editor_preview: bool = true
@export_range(1.0, 60.0, 0.5) var preview_seconds: float = 3.0

var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _p0: PackedVector4Array = PackedVector4Array()
var _v0: PackedVector4Array = PackedVector4Array()
var _next: int = 0
var _next_preview: float = -1.0


func _ready() -> void:
	super._ready()
	_p0.resize(SLOTS)
	_v0.resize(SLOTS)
	for i in SLOTS:
		_p0[i] = Vector4(0.0, -1000.0, 0.0, -1.0e6)
		_v0[i] = Vector4()
	_mi = MeshInstance3D.new()
	_mi.name = "VulnaluxSprayDrops"
	_mi.mesh = VulnaluxMeshes.batch(SLOTS, _effective_seed)
	_mi.top_level = true
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.custom_aabb = AABB(Vector3(-500.0, -500.0, -500.0), Vector3(1000.0, 1000.0, 1000.0))
	_mat = _make_material(_SHADER)
	_mi.material_override = _mat
	add_child(_mi, false, Node.INTERNAL_MODE_BACK)
	_mi.global_transform = Transform3D.IDENTITY
	_push()


## Throws one burst from `world_point`: `dir` is the blow (a slash's sweep, a bullet's path),
## `normal` the surface it was hit on. `drops` / `puffs` (-1 = drop_count / puff_count),
## `cone` (degrees, -1 = cone_deg) and `speed_scale` override this node's settings for this
## burst. Returns the number of drops and puffs thrown.
func burst(world_point: Vector3, dir: Vector3 = Vector3.ZERO, normal: Vector3 = Vector3.UP, strength: float = 1.0, drops: int = -1, puffs: int = -1, cone: float = -1.0, speed_scale: float = 1.0) -> int:
	if _mat == null:
		return 0
	var blood: bool = is_blood()
	var n: Vector3 = normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	var d: Vector3 = dir.normalized() if dir.length_squared() > 0.0001 else n
	var throw: Vector3 = (d * follow_blow + n * (1.0 - follow_blow) + Vector3.UP * 0.15).normalized()
	var base_drops: int = drop_count if drops < 0 else drops
	var count: int = roundi(float(base_drops) * quality_factor() * clampf(strength, 0.2, 2.0))
	var n_puffs: int = roundi(float(puff_count if puffs < 0 else puffs) * clampf(strength, 0.3, 1.5))
	var cone_r: float = deg_to_rad(cone_deg if cone < 0.0 else cone)
	var sm: float = (1.0 if blood else 1.6) * speed_scale
	var made: int = 0
	var base_seed: int = _next * 7 + _effective_seed
	var axis: Vector3 = throw.cross(Vector3.UP if absf(throw.y) < 0.95 else Vector3.RIGHT).normalized()
	for i in count + n_puffs:
		var slot: int = _next % SLOTS
		_next += 1
		var r1: float = rand01(base_seed + i, 1.0)
		var r2: float = rand01(base_seed + i, 2.0)
		var r3: float = rand01(base_seed + i, 3.0)
		var r4: float = rand01(base_seed + i, 4.0)
		var puff: bool = i >= count
		var cr: float = cone_r * (1.6 if puff else 1.0)
		var v_dir: Vector3 = throw.rotated(axis, cr * sqrt(r1)).rotated(throw, TAU * r2)
		# Spread the start along the blow a little: a cut is a line, not a point.
		# Step 7 (comparison with the sword / fire packs: the hit read as a few specks): the fan
		# leaves along the whole cut line, with more medium and heavy drops.
		var along: float = (r3 - 0.5) * (0.2 if d != n else 0.02) * clampf(strength, 0.5, 1.5)
		var p: Vector3 = world_point + d * along + n * 0.01
		var t_start: float = _t + r4 * 0.05
		var size: float
		var speed: float
		if puff:
			size = -(0.065 + 0.08 * r3) * (1.0 if blood else 1.8)
			speed = 0.5 + 0.9 * r1
		else:
			# Mostly fine droplets, a few heavy ones that go less far and splat big.
			var big: bool = r3 > 0.76
			size = drop_size_m * (0.8 + 0.35 * r4 if big else 0.3 + 0.35 * r4)
			if not blood:
				size = 0.0035 + 0.003 * r4
			speed = lerpf(speed_min, speed_max, pow(r1, 0.7)) * (0.7 if big else 1.0) * sm
		var vel: Vector3 = v_dir * speed
		_p0[slot] = Vector4(p.x, p.y, p.z, t_start)
		_v0[slot] = Vector4(vel.x, vel.y, vel.z, size)
		made += 1
	_push()
	return made


## Seconds until a spark thrown from `p` with `vel` meets the floor, and where (the floor only;
## first_hit() also tries the walls).
func landing(p: Vector3, vel: Vector3) -> Dictionary:
	var h0: float = maxf(p.y - floor_height, 0.0)
	var tl: float = (vel.y + sqrt(vel.y * vel.y + 2.0 * GRAVITY * h0)) / GRAVITY
	var at: Vector3 = p + vel * tl + Vector3(0.0, -0.5 * GRAVITY * tl * tl, 0.0)
	at.y = floor_height
	return {"t": tl, "pos": at}


## The first surface a spark from `p` with `vel` meets: {"t", "pos", "vel", "n", "floor"}.
## The same solution as vulnalux_drop.gdshader plane_t().
func first_hit(p: Vector3, vel: Vector3) -> Dictionary:
	var best_t: float = _plane_t(p, vel, Plane(Vector3.UP, floor_height))
	var best_n: Vector3 = Vector3.UP
	var on_floor: bool = true
	for k in mini(walls.size(), 2):
		var pl: Plane = walls[k]
		var tw: float = _plane_t(p, vel, pl)
		if tw < best_t:
			best_t = tw
			best_n = pl.normal
			on_floor = false
	if best_t >= 1.0e5:
		return {}
	var at: Vector3 = p + vel * best_t + Vector3(0.0, -0.5 * GRAVITY * best_t * best_t, 0.0)
	var v_at: Vector3 = vel + Vector3(0.0, -GRAVITY * best_t, 0.0)
	if on_floor:
		at.y = floor_height
	return {"t": best_t, "pos": at, "vel": v_at, "n": best_n, "floor": on_floor}


static func _plane_t(p: Vector3, v: Vector3, pl: Plane) -> float:
	var c: float = pl.normal.dot(p) - pl.d
	if c <= 0.0:
		return 1.0e6
	var a: float = -0.5 * GRAVITY * pl.normal.y
	var b: float = pl.normal.dot(v)
	if absf(a) < 1.0e-5:
		return -c / b if b < -1.0e-5 else 1.0e6
	var disc: float = b * b - 4.0 * a * c
	if disc < 0.0:
		return 1.0e6
	var sq: float = sqrt(disc)
	var t1: float = (-b - sq) / (2.0 * a)
	var t2: float = (-b + sq) / (2.0 * a)
	var lo: float = minf(t1, t2)
	var hi: float = maxf(t1, t2)
	return lo if lo > 1.0e-4 else (hi if hi > 1.0e-4 else 1.0e6)


func _tick(_delta: float) -> void:
	if Engine.is_editor_hint() and editor_preview and (_next_preview < 0.0 or _t >= _next_preview):
		_next_preview = _t + preview_seconds
		reset()
		trigger()


func reset() -> void:
	for i in SLOTS:
		_p0[i] = Vector4(0.0, -1000.0, 0.0, -1.0e6)
		_v0[i] = Vector4()
	_next = 0
	_push()


func trigger() -> void:
	burst(global_position, -global_basis.z, global_basis.y, 1.0)


func _push() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("d_p0", _p0)
	_mat.set_shader_parameter("d_v0", _v0)
	_mat.set_shader_parameter("d_n", SLOTS)
	_mat.set_shader_parameter("floor_y", floor_height)
	_mat.set_shader_parameter("mist", mist)
	var w: PackedVector4Array = PackedVector4Array()
	w.resize(2)
	for k in mini(walls.size(), 2):
		var pl: Plane = walls[k]
		w[k] = Vector4(pl.normal.x, pl.normal.y, pl.normal.z, pl.d)
	_mat.set_shader_parameter("walls", w)
	_mat.set_shader_parameter("wall_n", mini(walls.size(), 2))
