class_name VulnaluxDemoFigure
extends RefCounted
## Demo only: the people of a demo stage, built in code (no imported mesh, no texture). Each is
## one MeshInstance3D with one surface, so an effect can take the whole figure as its target
## (GLYPHLUX's rune shell, UNDALUX's wet shell):
##   knight()     a stone statue of a knight in plate armour resting on his sword (GLYPHLUX's
##                hero target), on its own plinth (a child mesh) or standing on the floor
##   mannequin()  a white, faceless jointed mannequin: a body to put an effect on without a
##                real person's face (the stand-in for a buyer's own character)
##   caster()     a hooded caster planting a staff and reaching out with the other hand: where a
##                spell comes from (meta "tip" = just past the staff's stone)
##   soldier()    a soldier on guard behind a round shield with a spear: what an arrow or a
##                bullet hits (meta "aim" = head, chest and shield points)
## All stand on `at` (the feet on the floor, or on the plinth) facing +Z turned by `yaw`, or
## toward `aim`. Human proportions throughout: the head 1/7.3 of the height, the crotch at 47 %,
## a ball in every joint so a bent limb never opens a crack. Meshes are cached and shared.
##
##   var fig: MeshInstance3D = VulnaluxDemoFigure.mannequin(props, Vector3(1.2, 0.0, -0.5))
##   var who: Node3D = VulnaluxDemoFigure.caster(props, Vector3(-1.5, 0, 0.4), Vector3.ZERO)
##   var tip: Vector3 = who.get_meta(&"tip")
##
## Generated from WS/shared/demo_kit/demo_figure.gd by tools/vfxpack/demo_kit_sync.py.

const DEMO_KIT_VERSION: int = 2
const SAND_SHADER: Shader = preload("res://demo/shared/demo_sandstone.gdshader")
const HEAD_SHARE: float = 1.0 / 7.3
const CROTCH_SHARE: float = 0.47
## The knight's plinth: its top, where his feet stand (GLYPHLUX: 0.2 m).
const PLINTH_TOP: float = 0.2

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}


# ---------------------------------------------------------------- materials

## The knight's weathered sandstone (demo_sandstone.gdshader; the vertex colour darkens the
## recesses).
static func sandstone_material(base: Color = Color(0.34, 0.31, 0.26)) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = SAND_SHADER
	m.set_shader_parameter("base_col", base)
	return m


## The mannequin's white: a cool, slightly glossy white (plastic, not skin) a little under pure
## white so the sun does not burn it out.
static func white_material() -> ShaderMaterial:
	if _mats.has(&"white"):
		var hit: ShaderMaterial = _mats[&"white"]
		return hit
	var m: ShaderMaterial = VulnaluxDemoProps.flat_material(Color(0.74, 0.76, 0.79), 0.42, 0.0, 0.02)
	_mats[&"white"] = m
	return m


## The painted figures (caster, soldier): white in the material, the colours in the vertices.
static func paint_material() -> ShaderMaterial:
	if _mats.has(&"paint"):
		var hit: ShaderMaterial = _mats[&"paint"]
		return hit
	var m: ShaderMaterial = VulnaluxDemoProps.flat_material(Color(1.0, 1.0, 1.0), 0.86, 0.0, 0.04)
	m.set_shader_parameter("metal_amount", 0.55)
	m.set_shader_parameter("metal_roughness", 0.42)
	_mats[&"paint"] = m
	return m


# ---------------------------------------------------------------- the rig

## The joints of a person `height` tall standing with the feet on y = `base`, facing +Z.
## Index 0 of the pairs is the side at -X, index 1 the side at +X.
class Rig:
	var height: float = 1.8
	var base: float = 0.0
	## How far the hips are lowered (a crouch, a guard stance).
	var drop: float = 0.0
	var head_size: float = 0.25
	var head: Vector3 = Vector3.ZERO
	var neck: Vector3 = Vector3.ZERO
	var upper_arm: float = 0.3
	var forearm: float = 0.25
	var thigh: float = 0.4
	var shin: float = 0.4
	var shoulder: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var elbow: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var wrist: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var knee: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	## Which way each foot points (on the floor plane).
	var toe_dir: Array[Vector3] = [Vector3.BACK, Vector3.BACK]

	func _init(h: float, floor_y: float = 0.0, lower: float = 0.0) -> void:
		height = h
		base = floor_y
		drop = lower
		head_size = h / 7.3
		upper_arm = h * 0.172
		forearm = h * 0.142
		thigh = h * 0.226
		shin = h * 0.229
		head = Vector3(0.0, y(1.0) - head_size * 0.5, 0.0)
		neck = Vector3(0.0, y(0.82), -0.004 * h)
		for i: int in 2:
			var sx: float = -1.0 if i == 0 else 1.0
			shoulder[i] = Vector3(sx * 0.1 * h, y(0.808), -0.005 * h)
			hip[i] = Vector3(sx * 0.053 * h, y(0.5), 0.0)
		legs([Vector3(-0.06 * h, base + 0.045 * h, 0.0), Vector3(0.06 * h, base + 0.045 * h, 0.0)])
		arms([Vector3(-0.135 * h, y(0.5), 0.03 * h), Vector3(0.135 * h, y(0.5), 0.03 * h)],
			[Vector3(-0.4, 0.0, -1.0), Vector3(0.4, 0.0, -1.0)])

	## A height on the body (a share of the standing height), lowered by the crouch.
	func y(share: float) -> float:
		return base + share * height - drop * clampf(share / 0.5, 0.0, 1.0) if share < 0.5 else base + share * height - drop

	## Places the ankles; the knees bend forward to reach them.
	func legs(ankles: Array[Vector3]) -> void:
		for i: int in 2:
			var r: Array[Vector3] = VulnaluxDemoFigure.reach(hip[i], ankles[i], thigh, shin, Vector3(0.0, 0.0, 1.0))
			knee[i] = r[0]
			ankle[i] = r[1]

	## Places the wrists; each elbow bends toward its pole direction.
	func arms(wrists: Array[Vector3], poles: Array[Vector3]) -> void:
		for i: int in 2:
			var r: Array[Vector3] = VulnaluxDemoFigure.reach(shoulder[i], wrists[i], upper_arm, forearm, poles[i])
			elbow[i] = r[0]
			wrist[i] = r[1]


## Two-bone reach: from `root` toward `target` with bones `l1` and `l2`, the middle joint bent
## toward `pole`. Returns [middle joint, end] (the end stops short when the target is too far).
static func reach(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Array[Vector3]:
	var d: Vector3 = target - root
	var dist: float = clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
	var dir: Vector3 = d.normalized() if d.length() > 0.0001 else Vector3.DOWN
	var a: float = (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var hh: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
	var side: Vector3 = pole - dir * pole.dot(dir)
	if side.length_squared() < 0.000001:
		side = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP)
	side = side.normalized()
	var out: Array[Vector3] = [root + dir * a + side * hh, root + dir * dist]
	return out


# ---------------------------------------------------------------- shapes

static func _grey(s: float) -> Color:
	return Color(s, s, s)


## A paint colour for the vertex colour, as it looks (sRGB): the kit's shaders take vertex
## colours to linear light themselves, the same in every renderer.
static func _paint(r: float, g: float, b: float) -> Color:
	return Color(r, g, b)


static func _ball(b: VulnaluxDemoProps.Builder, p: Vector3, r: float, seg: int = 12) -> void:
	b.ellipsoid(p, Vector3.ONE * r, seg, maxi(seg >> 1, 4))


## An egg (a head): an ellipsoid whose lower half narrows to `chin` of its width.
static func _egg(b: VulnaluxDemoProps.Builder, c: Vector3, r: Vector3, chin: float = 0.82,
		basis: Basis = Basis.IDENTITY, seg: int = 16, rings: int = 12) -> void:
	var loops: Array[PackedVector3Array] = []
	var centres: PackedVector3Array = PackedVector3Array()
	for i: int in rings + 1:
		var phi: float = PI * float(i) / float(rings)
		var yy: float = cos(phi) * r.y
		var k: float = 1.0 if phi < PI * 0.5 else lerpf(1.0, chin, (phi - PI * 0.5) / (PI * 0.5))
		var loop: PackedVector3Array = PackedVector3Array()
		for j: int in seg:
			var th: float = TAU * float(j) / float(seg)
			loop.append(c + basis * Vector3(cos(th) * sin(phi) * r.x * k, yy, sin(th) * sin(phi) * r.z * k))
		loops.append(loop)
		centres.append(c + basis * Vector3(0.0, yy * 0.5, 0.0))
	b.loft(loops, centres)


## A body round a vertical line through `axis` (x, z): rings at heights `ys` with half-widths
## `rx`, depths in front `rf` and behind `rb` (and `zo` shifting each ring forward), closed with
## a rounded end at the bottom and the top. `ridge` raises a crease down the front (a
## breastplate), `fold` and `folds` ripple the outline toward the last ring (cloth).
static func _trunk(b: VulnaluxDemoProps.Builder, axis: Vector2, ys: PackedFloat32Array,
		rx: PackedFloat32Array, rf: PackedFloat32Array, rb: PackedFloat32Array,
		zo: PackedFloat32Array = PackedFloat32Array(), shades: PackedFloat32Array = PackedFloat32Array(),
		ridge: float = 0.0, fold: float = 0.0, folds: int = 0, close_bottom: bool = true,
		close_top: bool = true, seg: int = 18) -> void:
	var nr: int = ys.size()
	var loops: Array[PackedVector3Array] = []
	var centres: PackedVector3Array = PackedVector3Array()
	var sh: PackedFloat32Array = PackedFloat32Array()
	var last: int = nr - 1
	for i: int in nr:
		var z0: float = zo[i] if zo.size() == nr else 0.0
		var t: float = float(i) / float(maxi(last, 1))
		var loop: PackedVector3Array = PackedVector3Array()
		for j: int in seg:
			var th: float = TAU * float(j) / float(seg)
			var s: float = sin(th)
			var dz: float = rf[i] if s > 0.0 else rb[i]
			var k: float = 1.0 + fold * t * t * sin(th * float(folds) + 0.7)
			var px: float = cos(th) * rx[i] * k
			var pz: float = s * dz * k + ridge * pow(maxf(s, 0.0), 14.0)
			loop.append(Vector3(axis.x + px, ys[i], axis.y + z0 + pz))
		loops.append(loop)
		centres.append(Vector3(axis.x, ys[i], axis.y + z0))
		sh.append(shades[i] if shades.size() == nr else 1.0)
	var rings: Array[PackedVector3Array] = []
	var cs: PackedVector3Array = PackedVector3Array()
	var ss: PackedFloat32Array = PackedFloat32Array()
	if close_bottom:
		# A rounded end: a ring halfway in and a point, a little below the first ring.
		var c0: Vector3 = centres[0]
		var dy: float = (ys[1] - ys[0]) * 0.35
		rings.append(_ring_point(c0 - Vector3(0.0, dy, 0.0), seg))
		cs.append(c0 - Vector3(0.0, dy * 0.2, 0.0))
		ss.append(sh[0])
		rings.append(_ring_scaled(loops[0], c0, 0.65, -dy * 0.75))
		cs.append(c0)
		ss.append(sh[0])
	for i: int in nr:
		rings.append(loops[i])
		cs.append(centres[i])
		ss.append(sh[i])
	if close_top:
		var c1: Vector3 = centres[last]
		var dy2: float = (ys[last] - ys[last - 1]) * 0.35
		rings.append(_ring_scaled(loops[last], c1, 0.65, dy2 * 0.75))
		cs.append(c1)
		ss.append(sh[last])
		rings.append(_ring_point(c1 + Vector3(0.0, dy2, 0.0), seg))
		cs.append(c1 + Vector3(0.0, dy2 * 0.2, 0.0))
		ss.append(sh[last])
	b.loft(rings, cs, ss)


static func _ring_point(p: Vector3, seg: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for _j: int in seg:
		out.append(p)
	return out


static func _ring_scaled(loop: PackedVector3Array, c: Vector3, k: float, dy: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for p: Vector3 in loop:
		out.append(c + (p - c) * k + Vector3(0.0, dy, 0.0))
	return out


## A strip lying on a _trunk() ring (half-width rx, front depth rf, the same `ridge`) between
## heights y0 and y1 over the arc th0..th1 (radians: 0 = +X, PI / 2 = the front), `out` proud of
## the surface: a visor slit, a breath, a trim that follows the shape instead of cutting it.
static func _band(b: VulnaluxDemoProps.Builder, axis: Vector2, y0: float, y1: float, rx: float,
		rf: float, ridge: float, th0: float, th1: float, out: float, seg: int = 12) -> void:
	var grid: Array[PackedVector3Array] = []
	for yy: float in [y1, y0]:
		var row: PackedVector3Array = PackedVector3Array()
		for j: int in seg + 1:
			var th: float = lerpf(th0, th1, float(j) / float(seg))
			var s: float = sin(th)
			row.append(Vector3(axis.x + cos(th) * (rx + out), yy, axis.y + s * (rf + out) + ridge * pow(maxf(s, 0.0), 14.0)))
		grid.append(row)
	var mid: float = (th0 + th1) * 0.5
	b.sheet(grid, Vector3(cos(mid), 0.0, sin(mid)), 1.0)


## A turn that takes +Y to `dir` with +Z as close to `front` as it can be.
static func _aim_basis(dir: Vector3, front: Vector3) -> Basis:
	var yy: Vector3 = dir.normalized()
	var zz: Vector3 = front - yy * front.dot(yy)
	if zz.length_squared() < 0.000001:
		zz = yy.cross(Vector3.RIGHT if absf(yy.x) < 0.9 else Vector3.UP)
	zz = zz.normalized()
	var xx: Vector3 = yy.cross(zz).normalized()
	return Basis(xx, yy, zz)


## A shoe or a bare foot under `ankle` pointing along `toe` (on the floor plane), its sole flat
## on y = `floor_y`.
static func _foot(b: VulnaluxDemoProps.Builder, ankle: Vector3, toe: Vector3, floor_y: float,
		width: float, tall: float, length: float) -> void:
	var f: Vector3 = Vector3(toe.x, 0.0, toe.z).normalized()
	var basis: Basis = Basis(Vector3.UP.cross(f).normalized(), Vector3.UP, f)
	var c: Vector3 = Vector3(ankle.x, floor_y + tall, ankle.z) + f * length * 0.3
	b.ellipsoid(c, Vector3(width, tall * 1.15, length * 0.5), 12, 8, basis, -tall)


## An open hand at the end of the forearm (`dir` from the elbow), its palm facing `palm`.
static func _hand(b: VulnaluxDemoProps.Builder, wrist: Vector3, dir: Vector3, palm: Vector3, h: float) -> void:
	var basis: Basis = _aim_basis(dir, palm)
	var c: Vector3 = wrist + dir.normalized() * h * 0.047
	b.ellipsoid(c, Vector3(h * 0.023, h * 0.05, h * 0.011), 10, 7, basis)
	var thumb_side: Vector3 = basis.x
	b.ellipsoid(wrist + dir.normalized() * h * 0.022 + thumb_side * h * 0.019 + basis.z * h * 0.006,
		Vector3(h * 0.008, h * 0.024, h * 0.008), 7, 4, Basis(thumb_side.cross(basis.z).normalized(), deg_to_rad(25.0)) * basis)


## A closed fist round a grip at `c`, the forearm coming in along `dir`.
static func _fist(b: VulnaluxDemoProps.Builder, c: Vector3, dir: Vector3, h: float) -> void:
	var basis: Basis = _aim_basis(dir, Vector3.UP)
	b.ellipsoid(c, Vector3(h * 0.027, h * 0.029, h * 0.025), 10, 7, basis)


# ---------------------------------------------------------------- mannequin

## A white, faceless mannequin `height` tall standing at ease on `at`: arms hanging a little
## away from the body, a ball in every joint (the art-class figure, so nobody reads it as a
## real person). One mesh, one surface.
static func mannequin(parent: Node, at: Vector3, yaw: float = 0.0, mat: Material = null,
		height: float = 1.8) -> MeshInstance3D:
	var key: String = "mannequin_%.2f" % height
	var m: ArrayMesh = _cached(key)
	if m == null:
		var r: Rig = Rig.new(height)
		var h: float = height
		r.legs([Vector3(-0.062 * h, 0.045 * h, 0.006 * h), Vector3(0.062 * h, 0.045 * h, -0.004 * h)])
		r.arms([Vector3(-0.142 * h, 0.505 * h, 0.035 * h), Vector3(0.14 * h, 0.51 * h, 0.022 * h)],
			[Vector3(-0.5, 0.0, -1.0), Vector3(0.5, 0.0, -1.0)])
		r.toe_dir = [Vector3(-0.12, 0.0, 1.0), Vector3(0.12, 0.0, 1.0)]
		var b: VulnaluxDemoProps.Builder = VulnaluxDemoProps.Builder.new()
		b.kind = 1.0
		_mannequin_body(b, r)
		m = _store(key, b)
	return _place(parent, m, mat if mat != null else white_material(), at, yaw, "Mannequin")


static func _mannequin_body(b: VulnaluxDemoProps.Builder, r: Rig) -> void:
	var h: float = r.height
	var joint: float = 0.9
	b.tint = _grey(1.0)
	_egg(b, r.head + Vector3(0.0, 0.0, 0.004 * h), Vector3(0.043 * h, r.head_size * 0.5, 0.053 * h), 0.8)
	b.tube(r.neck + Vector3(0.0, -0.02 * h, 0.0), r.head + Vector3(0.0, -r.head_size * 0.28, -0.004 * h), 0.026 * h, 0.023 * h, 12)
	# The rib cage, the waist ball, the pelvis: three pieces, as on a jointed figure.
	_trunk(b, Vector2(0.0, 0.0),
		_scale(PackedFloat32Array([0.623, 0.66, 0.7, 0.745, 0.785, 0.81, 0.828]), h, r.base - r.drop),
		_scale(PackedFloat32Array([0.072, 0.082, 0.092, 0.097, 0.097, 0.088, 0.06]), h),
		_scale(PackedFloat32Array([0.052, 0.058, 0.066, 0.068, 0.062, 0.052, 0.04]), h),
		_scale(PackedFloat32Array([0.05, 0.054, 0.057, 0.057, 0.054, 0.047, 0.036]), h),
		_scale(PackedFloat32Array([0.004, 0.006, 0.008, 0.008, 0.004, 0.0, -0.004]), h))
	b.tint = _grey(joint)
	b.ellipsoid(Vector3(0.0, r.y(0.6), 0.003 * h), Vector3(0.066 * h, 0.05 * h, 0.05 * h), 14, 8)
	b.tint = _grey(1.0)
	_trunk(b, Vector2(0.0, 0.0),
		_scale(PackedFloat32Array([0.468, 0.482, 0.5, 0.525, 0.55, 0.572, 0.586]), h, r.base - r.drop),
		_scale(PackedFloat32Array([0.034, 0.064, 0.088, 0.095, 0.09, 0.078, 0.056]), h),
		_scale(PackedFloat32Array([0.03, 0.05, 0.06, 0.064, 0.06, 0.054, 0.04]), h),
		_scale(PackedFloat32Array([0.03, 0.052, 0.066, 0.07, 0.064, 0.054, 0.04]), h))
	for i: int in 2:
		b.tint = _grey(joint)
		_ball(b, r.shoulder[i], 0.031 * h)
		_ball(b, r.elbow[i], 0.022 * h)
		_ball(b, r.wrist[i], 0.016 * h)
		_ball(b, r.hip[i], 0.043 * h)
		_ball(b, r.knee[i], 0.031 * h)
		_ball(b, r.ankle[i], 0.02 * h)
		b.tint = _grey(1.0)
		b.tube(r.shoulder[i], r.elbow[i], 0.027 * h, 0.022 * h, 12)
		b.tube(r.elbow[i], r.wrist[i], 0.021 * h, 0.016 * h, 12)
		var sx: float = -1.0 if i == 0 else 1.0
		_hand(b, r.wrist[i], r.wrist[i] - r.elbow[i], Vector3(-sx, 0.0, 0.0), h)
		b.tube(r.hip[i], r.knee[i], 0.042 * h, 0.03 * h, 12)
		var calf: Vector3 = r.knee[i].lerp(r.ankle[i], 0.3) + Vector3(0.0, 0.0, -0.006 * h)
		b.tube(r.knee[i], calf, 0.03 * h, 0.032 * h, 12)
		b.tube(calf, r.ankle[i], 0.032 * h, 0.019 * h, 12)
		_foot(b, r.ankle[i], r.toe_dir[i], r.base, 0.027 * h, 0.022 * h, 0.14 * h)


static func _scale(a: PackedFloat32Array, k: float, add: float = 0.0) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for v: float in a:
		out.append(v * k + add)
	return out


# ---------------------------------------------------------------- knight

## A stone statue of a knight in plate armour, 1.82 m to the crown of his helm's skull, resting
## both hands on the grip of a sword planted point-down in front of him. GLYPHLUX's hero target
## (sabatons, greaves, knee cops with wings, cuisses, tassets, a skirt of lames, a ridged
## breastplate, a gorget, a great helm with an eye slit and breaths, pauldrons of three lames,
## a cloak to the calves) on the kit's proportions. `pedestal`: on a low stepped plinth (its top
## 0.2 m, a child MeshInstance3D named "Plinth" so a rune walk stays on the figure) or standing
## on the floor. One mesh, one surface.
static func knight(parent: Node, at: Vector3, pedestal: bool = true, mat: Material = null,
		yaw: float = 0.0) -> MeshInstance3D:
	var base: float = PLINTH_TOP if pedestal else 0.0
	var key: String = "knight_%.2f" % base
	var m: ArrayMesh = _cached(key)
	if m == null:
		var b: VulnaluxDemoProps.Builder = VulnaluxDemoProps.Builder.new()
		b.kind = 1.0
		_knight_body(b, base)
		m = _store(key, b)
	var material: Material = mat if mat != null else sandstone_material()
	var mi: MeshInstance3D = _place(parent, m, material, at, yaw, "Knight")
	if pedestal:
		var pm: ArrayMesh = _cached("knight_plinth")
		if pm == null:
			var pb: VulnaluxDemoProps.Builder = VulnaluxDemoProps.Builder.new()
			pb.kind = 1.0
			pb.cbox(Vector3(-0.47, 0.0, -0.47), Vector3(0.47, 0.12, 0.47), 0.018)
			pb.tint = _grey(1.06)
			pb.cbox(Vector3(-0.39, 0.12, -0.39), Vector3(0.39, PLINTH_TOP, 0.39), 0.014)
			pm = _store("knight_plinth", pb)
		var plinth: MeshInstance3D = MeshInstance3D.new()
		plinth.name = "Plinth"
		plinth.mesh = pm
		plinth.material_override = material
		mi.add_child(plinth)
	return mi


static func _knight_body(b: VulnaluxDemoProps.Builder, base: float) -> void:
	var h: float = 1.82
	var r: Rig = Rig.new(h, base)
	var sword_z: float = 0.3
	r.legs([Vector3(-0.15, base + 0.082, 0.0), Vector3(0.15, base + 0.082, 0.0)])
	var grip_hi: Vector3 = Vector3(0.0, base + 1.12, sword_z)
	var grip_lo: Vector3 = Vector3(0.0, base + 1.03, sword_z)
	r.arms([grip_lo + Vector3(-0.05, 0.01, -0.05), grip_hi + Vector3(0.05, 0.01, -0.05)],
		[Vector3(-1.0, -0.6, -0.4), Vector3(1.0, -0.6, -0.4)])
	r.toe_dir = [Vector3(-0.1, 0.0, 1.0), Vector3(0.1, 0.0, 1.0)]
	var dk: float = 0.6
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var ank: Vector3 = r.ankle[i]
		var kn: Vector3 = r.knee[i]
		var hp: Vector3 = r.hip[i]
		var f: Vector3 = r.toe_dir[i].normalized()
		# Sabaton and its toe cap, flat on the plinth; a dark ring at the ankle.
		b.tint = _grey(1.0)
		_foot(b, ank, f, base, 0.06, 0.048, 0.29)
		b.tint = _grey(0.9)
		b.ellipsoid(Vector3(ank.x, base + 0.035, ank.z) + f * 0.2, Vector3(0.05, 0.036, 0.06), 10, 6,
			Basis(Vector3.UP.cross(f).normalized(), Vector3.UP, f), -0.035)
		b.tint = _grey(dk)
		b.tube(ank + Vector3(0.0, -0.025, 0.0), ank + Vector3(0.0, 0.012, 0.0), 0.06, 0.058, 12)
		# Greave with a calf, the knee cop with its wing, a dark ring, the cuisse.
		b.tint = _grey(1.0)
		var calf: Vector3 = ank.lerp(kn, 0.45) + Vector3(0.0, 0.0, -0.012)
		b.tube(ank, calf, 0.054, 0.071, 14)
		b.tube(calf, kn, 0.071, 0.062, 14)
		b.ellipsoid(kn + Vector3(0.0, 0.0, 0.03), Vector3(0.07, 0.068, 0.062), 12, 8)
		b.tint = _grey(0.88)
		b.ellipsoid(kn + Vector3(sx * 0.062, 0.0, 0.0), Vector3(0.02, 0.062, 0.058), 8, 6)
		b.tint = _grey(dk)
		b.tube(kn + Vector3(0.0, 0.05, 0.0), kn + Vector3(0.0, 0.075, 0.0), 0.073, 0.074, 12)
		b.tint = _grey(1.0)
		b.tube(kn + Vector3(0.0, 0.07, 0.0), hp, 0.075, 0.1, 14)
		# A tasset hanging over the front of the thigh.
		var mk: int = b.mark()
		b.cbox(Vector3(-0.085, -0.1, -0.016), Vector3(0.085, 0.1, 0.016), 0.012)
		b.xform_from(mk, Transform3D(Basis.from_euler(Vector3(deg_to_rad(-14.0), 0.0, deg_to_rad(sx * 7.0))),
			Vector3(sx * 0.105, hp.y - 0.02, 0.11)))
	# Mail between the thighs; a skirt of four lames; the belt.
	b.tint = _grey(0.5)
	b.ellipsoid(Vector3(0.0, r.y(0.478), 0.0), Vector3(0.085, 0.07, 0.085), 12, 8)
	for k: int in 4:
		var ytop: float = base + 1.13 - float(k) * 0.045
		b.tint = _grey(1.0 if k % 2 == 0 else 0.84)
		b.tube(Vector3(0.0, ytop, 0.004), Vector3(0.0, ytop - 0.052, 0.004), 0.19 + float(k) * 0.012, 0.2 + float(k) * 0.012, 20, k == 3, false)
	b.tint = _grey(0.55)
	b.tube(Vector3(0.0, base + 1.135, 0.004), Vector3(0.0, base + 1.17, 0.004), 0.193, 0.192, 20)
	# The breastplate (ridged down the front) and backplate.
	b.tint = _grey(1.0)
	_trunk(b, Vector2(0.0, 0.0),
		_add(PackedFloat32Array([1.135, 1.2, 1.29, 1.38, 1.45, 1.5, 1.54]), base),
		PackedFloat32Array([0.19, 0.2, 0.214, 0.218, 0.205, 0.17, 0.11]),
		PackedFloat32Array([0.135, 0.15, 0.168, 0.172, 0.16, 0.13, 0.085]),
		PackedFloat32Array([0.13, 0.135, 0.14, 0.14, 0.135, 0.115, 0.08]),
		PackedFloat32Array(), PackedFloat32Array([0.95, 1.0, 1.0, 1.0, 1.0, 0.95, 0.9]), 0.02)
	# Gorget.
	b.tint = _grey(0.85)
	b.tube(Vector3(0.0, base + 1.53, -0.006), Vector3(0.0, base + 1.56, -0.006), 0.135, 0.13, 16)
	b.tint = _grey(1.0)
	b.tube(Vector3(0.0, base + 1.55, -0.006), Vector3(0.0, base + 1.64, -0.006), 0.126, 0.1, 16)
	# The great helm: a flat-topped pot with a vertical ridge, the eye slit, breaths, a crest.
	_trunk(b, Vector2(0.0, -0.004),
		_add(PackedFloat32Array([1.6, 1.66, 1.74, 1.81, 1.85]), base),
		PackedFloat32Array([0.126, 0.12, 0.118, 0.116, 0.1]),
		PackedFloat32Array([0.128, 0.13, 0.129, 0.124, 0.104]),
		PackedFloat32Array([0.124, 0.122, 0.121, 0.118, 0.1]),
		PackedFloat32Array(), PackedFloat32Array(), 0.016, 0.0, 0, true, true, 18)
	b.tint = _grey(0.1)
	_band(b, Vector2(0.0, -0.004), base + 1.733, base + 1.757, 0.118, 0.129, 0.016, 0.45, PI - 0.45, 0.003, 16)
	b.tint = _grey(0.97)
	b.cbox(Vector3(-0.012, base + 1.6, 0.125), Vector3(0.012, base + 1.728, 0.153), 0.006)
	b.tint = _grey(0.25)
	for c: int in 2:
		for row: int in 3:
			var th: float = 0.95 + float(c) * 0.2
			var yb: float = base + 1.645 - float(row) * 0.026
			_band(b, Vector2(0.0, -0.004), yb, yb + 0.012, 0.121, 0.131, 0.016, th - 0.05, th + 0.05, 0.002, 3)
	b.tint = _grey(1.0)
	b.cbox(Vector3(-0.013, base + 1.84, -0.13), Vector3(0.013, base + 1.95, 0.1), 0.008)
	# Pauldrons of three lames, rerebraces, couters with wings, vambraces, gauntlets.
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var sh: Vector3 = r.shoulder[i]
		var el: Vector3 = r.elbow[i]
		var wr: Vector3 = r.wrist[i]
		for k: int in 3:
			b.tint = _grey(1.0 if k == 0 else 0.86)
			b.ellipsoid(sh + Vector3(sx * (0.035 + float(k) * 0.03), 0.07 - float(k) * 0.07, 0.0),
				Vector3(0.165 - float(k) * 0.014, 0.07, 0.15 - float(k) * 0.01), 16, 8,
				Basis(Vector3.BACK, -sx * deg_to_rad(34.0 + float(k) * 10.0)))
		b.tint = _grey(1.0)
		b.tube(sh, el, 0.064, 0.057, 12)
		b.ellipsoid(el, Vector3.ONE * 0.062, 12, 7)
		var arm_dir: Vector3 = (wr - el).normalized()
		var out_dir: Vector3 = Vector3(el.x, 0.0, el.z)
		out_dir = (out_dir - arm_dir * out_dir.dot(arm_dir)).normalized()
		b.tint = _grey(0.88)
		b.ellipsoid(el + out_dir * 0.05 - arm_dir * 0.01, Vector3(0.052, 0.05, 0.016), 10, 6, _aim_basis(out_dir.cross(arm_dir), out_dir))
		b.tint = _grey(1.0)
		b.tube(el, wr, 0.056, 0.047, 12)
		b.tint = _grey(0.95)
		b.tube(wr - arm_dir * 0.012, wr + arm_dir * 0.04, 0.05, 0.058, 12)
		var fist: Vector3 = grip_lo if i == 0 else grip_hi
		b.tint = _grey(0.92)
		_fist(b, fist, arm_dir, h)
		b.tube(wr + arm_dir * 0.03, fist, 0.046, 0.044, 10)
	# The sword, point on the plinth between the feet: a ridged blade tapering to the point,
	# a cross-guard drooping a little at its ends, the grip under the hands, a round pommel.
	b.tint = _grey(1.0)
	var blade: Array[PackedVector3Array] = []
	var bc: PackedVector3Array = PackedVector3Array()
	for yb: float in [0.0, 0.12, 0.5, 0.93]:
		var w: float = 0.034 if yb > 0.05 else 0.002
		var tk: float = 0.011 if yb > 0.05 else 0.002
		if yb > 0.05 and yb < 0.2:
			w = 0.03
		blade.append(PackedVector3Array([Vector3(w, base + yb, sword_z), Vector3(0.0, base + yb, sword_z + tk),
			Vector3(-w, base + yb, sword_z), Vector3(0.0, base + yb, sword_z - tk)]))
		bc.append(Vector3(0.0, base + yb, sword_z))
	b.loft(blade, bc)
	b.tint = _grey(0.95)
	for sx2: float in [-1.0, 1.0]:
		b.tube(Vector3(0.0, base + 0.955, sword_z), Vector3(sx2 * 0.16, base + 0.94, sword_z), 0.021, 0.017, 8)
		_ball(b, Vector3(sx2 * 0.165, base + 0.938, sword_z), 0.024, 8)
	b.tint = _grey(0.8)
	b.tube(Vector3(0.0, base + 0.95, sword_z), Vector3(0.0, base + 1.17, sword_z), 0.02, 0.018, 10)
	b.tint = _grey(1.0)
	b.ellipsoid(Vector3(0.0, base + 1.2, sword_z), Vector3(0.04, 0.035, 0.04), 10, 6)
	# The cloak, from under the pauldrons to the calves, open in front, lined.
	b.tint = _grey(0.86)
	var rows: int = 9
	var cols: int = 15
	var grid: Array[PackedVector3Array] = []
	for ri: int in rows:
		var t: float = float(ri) / float(rows - 1)
		var yy: float = base + lerpf(1.53, 0.44, t)
		var rxx: float = 0.215 + 0.14 * t
		var rzz: float = 0.17 + 0.12 * t
		var row: PackedVector3Array = PackedVector3Array()
		for ci: int in cols:
			var phi: float = lerpf(-1.9, 1.9, float(ci) / float(cols - 1))
			var k: float = 1.0 + 0.07 * t * sin(phi * 7.0 + 0.5)
			row.append(Vector3(sin(phi) * rxx * k, yy, -0.02 - 0.05 * t - cos(phi) * rzz * k))
		grid.append(row)
	b.sheet(grid, Vector3(-1.0, 0.0, -0.3), 0.62)


static func _add(a: PackedFloat32Array, add: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for v: float in a:
		out.append(v + add)
	return out


# ---------------------------------------------------------------- caster

## A hooded caster at `at` facing `aim` (on the floor plane): one hand plants a staff, the other
## reaches toward `aim`, palm out - where a spell comes from. Dark and plain, so it never
## competes with the effect. A root Node3D with the body ("Robe", one mesh) and the staff's
## stone ("Stone", drawn flat in `gem`). Metas: "tip" = the world point just past the stone,
## "tip_local" = the same in the root's space, "hand_local" = the reaching palm, "gem" = the
## stone's material (tint it).
static func caster(parent: Node, at: Vector3, aim: Vector3, gem: Color = Color(0.75, 0.6, 1.0),
		mat: Material = null) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Caster"
	parent.add_child(root)
	root.position = at
	var flat: Vector3 = Vector3(aim.x, at.y, aim.z)
	if flat.distance_to(at) > 0.01:
		root.rotation.y = atan2(flat.x - at.x, flat.z - at.z)
	var m: ArrayMesh = _cached("caster")
	var staff_top: Vector3 = Vector3(0.34, 1.9, 0.14)
	var stone_at: Vector3 = staff_top + Vector3(0.0, 0.085, 0.0)
	var hand_at: Vector3 = Vector3(-0.1, 1.36, 0.56)
	if m == null:
		var b: VulnaluxDemoProps.Builder = VulnaluxDemoProps.Builder.new()
		b.kind = 1.0
		_caster_body(b, staff_top, hand_at)
		m = _store("caster", b)
	var body: MeshInstance3D = _place(root, m, mat if mat != null else paint_material(), Vector3.ZERO, 0.0, "Robe")
	body.set_meta(&"figure", true)
	var gm: ShaderMaterial = VulnaluxDemoProps.glow_material(Color(gem.r * 1.5, gem.g * 1.5, gem.b * 1.5))
	var stone: MeshInstance3D = MeshInstance3D.new()
	stone.name = "Stone"
	var sb: VulnaluxDemoProps.Builder = VulnaluxDemoProps.Builder.new()
	sb.ellipsoid(Vector3.ZERO, Vector3(0.034, 0.046, 0.034), 10, 6)
	stone.mesh = sb.mesh()
	stone.material_override = gm
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stone.position = stone_at
	root.add_child(stone)
	var tip_local: Vector3 = stone_at + Vector3(0.0, 0.06, 0.05)
	root.set_meta(&"tip_local", tip_local)
	root.set_meta(&"hand_local", hand_at + Vector3(0.0, 0.0, 0.06))
	root.set_meta(&"tip", root.global_transform * tip_local if root.is_inside_tree() else at + tip_local)
	root.set_meta(&"gem", gm)
	return root


static func _caster_body(b: VulnaluxDemoProps.Builder, staff_top: Vector3, hand_at: Vector3) -> void:
	var h: float = 1.78
	var r: Rig = Rig.new(h)
	var robe: Color = _paint(0.16, 0.17, 0.27)
	var mantle: Color = _paint(0.27, 0.2, 0.31)
	var trim: Color = _paint(0.62, 0.5, 0.28)
	var dark: Color = _paint(0.04, 0.035, 0.05)
	var glove: Color = _paint(0.24, 0.19, 0.17)
	var wood: Color = _paint(0.46, 0.33, 0.2)
	var staff_x: float = staff_top.x
	var staff_z: float = staff_top.z
	var grip: Vector3 = Vector3(staff_x, 1.2, staff_z)
	r.arms([hand_at - Vector3(0.0, 0.0, 0.05), grip + Vector3(0.03, -0.02, -0.05)],
		[Vector3(-0.6, -1.0, -0.2), Vector3(1.0, -0.4, -0.6)])
	# The robe, from the shoulders to just above the floor, belted, falling in folds.
	# Rings from the neck down to the hem, so the folds (growing with the ring index) ripple the
	# skirt and leave the chest smooth.
	b.tint = robe
	_trunk(b, Vector2(0.0, 0.0),
		PackedFloat32Array([1.52, 1.47, 1.4, 1.28, 1.12, 1.04, 0.92, 0.62, 0.3, 0.03]),
		PackedFloat32Array([0.1, 0.19, 0.205, 0.19, 0.172, 0.188, 0.205, 0.245, 0.29, 0.33]),
		PackedFloat32Array([0.075, 0.11, 0.125, 0.13, 0.125, 0.135, 0.15, 0.19, 0.225, 0.26]),
		PackedFloat32Array([0.07, 0.105, 0.12, 0.125, 0.125, 0.135, 0.15, 0.2, 0.24, 0.28]),
		PackedFloat32Array([0.0, 0.0, 0.008, 0.012, 0.005, 0.005, 0.008, 0.015, 0.02, 0.02]),
		PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.95, 0.88, 0.8]),
		0.0, 0.07, 9, true, false, 36)
	# Under the hem: dark, and the toes of two boots on the floor.
	b.tint = dark
	b.ellipsoid(Vector3(0.0, 0.05, 0.015), Vector3(0.3, 0.012, 0.24), 16, 4)
	b.tint = _paint(0.2, 0.14, 0.1)
	for sx: float in [-1.0, 1.0]:
		_foot(b, Vector3(sx * 0.09, 0.08, 0.14), Vector3(sx * 0.15, 0.0, 1.0), 0.0, 0.045, 0.04, 0.24)
	# A rope belt with a hanging end.
	b.tint = trim
	b.tube(Vector3(0.0, 1.075, 0.006), Vector3(0.0, 1.105, 0.006), 0.18, 0.176, 20)
	b.tube(Vector3(-0.07, 1.08, 0.13), Vector3(-0.09, 0.82, 0.16), 0.012, 0.01, 6)
	# The mantle over the shoulders, a little wider than the robe, its edge trimmed.
	b.tint = mantle
	_trunk(b, Vector2(0.0, 0.0),
		PackedFloat32Array([1.25, 1.3, 1.4, 1.47, 1.525, 1.55]),
		PackedFloat32Array([0.215, 0.235, 0.245, 0.225, 0.15, 0.09]),
		PackedFloat32Array([0.14, 0.15, 0.145, 0.13, 0.1, 0.07]),
		PackedFloat32Array([0.15, 0.158, 0.15, 0.13, 0.1, 0.07]),
		PackedFloat32Array([0.006, 0.008, 0.008, 0.002, 0.0, 0.0]),
		PackedFloat32Array([0.85, 0.95, 1.0, 1.0, 1.0, 1.0]), 0.0, 0.0, 0, false, true, 22)
	b.tint = Color(trim.r * 0.8, trim.g * 0.8, trim.b * 0.8)
	b.tube(Vector3(0.0, 1.235, 0.006), Vector3(0.0, 1.26, 0.006), 0.218, 0.218, 22)
	# Sleeves, wide at the cuff and dark inside; gloved hands.
	for i: int in 2:
		var sh: Vector3 = r.shoulder[i]
		var el: Vector3 = r.elbow[i]
		var wr: Vector3 = r.wrist[i]
		var dir: Vector3 = (wr - el).normalized()
		b.tint = robe
		_ball(b, sh, 0.06)
		b.tube(sh, el, 0.062, 0.064, 12)
		_ball(b, el, 0.064)
		var cuff: Vector3 = wr - dir * 0.02
		b.tube(el, cuff, 0.064, 0.1, 14)
		b.tint = dark
		b.ellipsoid(cuff - dir * 0.004, Vector3(0.094, 0.006, 0.094), 12, 3, _aim_basis(dir, Vector3.UP))
		b.tint = glove
		b.tube(cuff - dir * 0.03, wr + dir * 0.01, 0.035, 0.03, 8)
		if i == 0:
			# The reaching hand, palm toward the target, fingers up.
			_hand(b, wr, Vector3(0.0, 1.0, 0.25), Vector3(0.0, 0.15, 1.0), h)
		else:
			_fist(b, grip, dir, h)
	# Head: dark face in the hood's opening, the hood itself and its peak, a cowl round the neck.
	b.tint = mantle
	b.tube(Vector3(0.0, 1.47, -0.01), Vector3(0.0, 1.6, -0.01), 0.15, 0.11, 18)
	var hood_c: Vector3 = r.head + Vector3(0.0, 0.015, -0.03)
	_trunk(b, Vector2(0.0, hood_c.z),
		_add(PackedFloat32Array([-0.13, -0.07, 0.0, 0.07, 0.12, 0.155]), hood_c.y),
		PackedFloat32Array([0.12, 0.128, 0.13, 0.12, 0.09, 0.04]),
		PackedFloat32Array([0.07, 0.085, 0.09, 0.085, 0.06, 0.03]),
		PackedFloat32Array([0.14, 0.15, 0.15, 0.14, 0.11, 0.05]),
		PackedFloat32Array([0.0, 0.0, 0.0, 0.0, -0.01, -0.03]), PackedFloat32Array(),
		0.0, 0.0, 0, true, true, 18)
	# The opening of the hood: a dark oval set into its front.
	b.tint = dark
	b.ellipsoid(hood_c + Vector3(0.0, -0.025, 0.075), Vector3(0.078, 0.098, 0.03), 14, 8)
	b.tint = mantle
	b.tube(hood_c + Vector3(0.0, 0.13, -0.08), hood_c + Vector3(0.0, 0.07, -0.21), 0.035, 0.004, 8)
	# The staff: from the floor up past the head, three claws holding the stone.
	b.tint = wood
	b.tube(Vector3(staff_x - 0.01, 0.0, staff_z), staff_top, 0.024, 0.02, 8, true, false)
	_ball(b, staff_top, 0.03, 8)
	for k: int in 3:
		var a: float = TAU * float(k) / 3.0
		var c: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var mid: Vector3 = staff_top + c * 0.045 + Vector3(0.0, 0.06, 0.0)
		b.tube(staff_top, mid, 0.011, 0.008, 5)
		b.tube(mid, staff_top + c * 0.02 + Vector3(0.0, 0.13, 0.0), 0.008, 0.004, 5)


# ---------------------------------------------------------------- soldier

## A soldier on guard at `at` facing `aim`: the left foot forward, knees bent, a round shield
## raised before the chest and a spear held upright - the target an arrow or a bullet hits.
## Padded coat, hose and boots, a mail coif and a brimmed kettle hat. One mesh, one surface
## (the shield and spear are part of it). Meta "aim" = {"head", "chest", "shield"} points in
## the mesh's space; aim_point() turns one into a world point.
static func soldier(parent: Node, at: Vector3, aim: Vector3, mat: Material = null) -> MeshInstance3D:
	var m: ArrayMesh = _cached("soldier")
	if m == null:
		var b: VulnaluxDemoProps.Builder = VulnaluxDemoProps.Builder.new()
		b.kind = 1.0
		_soldier_body(b)
		m = _store("soldier", b)
	var yaw: float = 0.0
	var flat: Vector3 = Vector3(aim.x, at.y, aim.z)
	if flat.distance_to(at) > 0.01:
		yaw = atan2(flat.x - at.x, flat.z - at.z)
	var mi: MeshInstance3D = _place(parent, m, mat if mat != null else paint_material(), at, yaw, "Soldier")
	mi.set_meta(&"aim", {"head": Vector3(0.0, 1.62, 0.02), "chest": Vector3(0.05, 1.25, 0.1), "shield": Vector3(-0.08, 1.16, 0.46)})
	return mi


## The world point of one of a figure's "aim" metas (head, chest, shield), or its origin.
static func aim_point(fig: Node3D, which: String) -> Vector3:
	if fig.has_meta(&"aim"):
		var d: Dictionary = fig.get_meta(&"aim")
		if d.has(which):
			var p: Vector3 = d[which]
			return fig.global_transform * p
	return fig.global_position


static func _soldier_body(b: VulnaluxDemoProps.Builder) -> void:
	var h: float = 1.8
	var drop: float = 0.05
	var r: Rig = Rig.new(h, 0.0, drop)
	var coat: Color = _paint(0.55, 0.45, 0.3)
	var hose: Color = _paint(0.27, 0.25, 0.24)
	var boot: Color = _paint(0.3, 0.2, 0.13)
	var leather: Color = _paint(0.36, 0.24, 0.14)
	var steel: Color = _paint(0.62, 0.63, 0.66)
	var face: Color = _paint(0.12, 0.1, 0.09)
	var wood: Color = _paint(0.52, 0.38, 0.23)
	var paint: Color = _paint(0.5, 0.09, 0.07)
	r.legs([Vector3(-0.13, 0.081, 0.19), Vector3(0.15, 0.081, -0.17)])
	r.toe_dir = [Vector3(-0.15, 0.0, 1.0), Vector3(0.55, 0.0, 1.0)]
	var spear_x: float = 0.31
	var spear_z: float = 0.2
	var shield_c: Vector3 = Vector3(-0.08, 1.16, 0.4)
	var spear_hand: Vector3 = Vector3(spear_x, 1.06, spear_z)
	r.arms([shield_c + Vector3(0.02, 0.0, -0.12), spear_hand + Vector3(0.0, 0.0, -0.06)],
		[Vector3(-1.0, -0.8, -0.2), Vector3(0.35, -1.0, -0.5)])
	# Legs: hose, boots to mid-calf, feet.
	for i: int in 2:
		var hp: Vector3 = r.hip[i]
		var kn: Vector3 = r.knee[i]
		var ank: Vector3 = r.ankle[i]
		b.tint = hose
		_ball(b, hp, 0.074)
		b.tube(hp, kn, 0.073, 0.054, 12)
		_ball(b, kn, 0.055)
		var calf: Vector3 = kn.lerp(ank, 0.3)
		b.tube(kn, calf, 0.054, 0.058, 12)
		b.tint = boot
		var boot_top: Vector3 = kn.lerp(ank, 0.5)
		b.tube(boot_top, ank, 0.062, 0.048, 12, true, false)
		_ball(b, ank, 0.048)
		_foot(b, ank, r.toe_dir[i], 0.0, 0.05, 0.045, 0.27)
	# The padded coat: quilted bands from the shoulders to mid-thigh, its skirt flaring.
	var ys: PackedFloat32Array = PackedFloat32Array()
	var rx: PackedFloat32Array = PackedFloat32Array()
	var rf: PackedFloat32Array = PackedFloat32Array()
	var rb: PackedFloat32Array = PackedFloat32Array()
	var sh: PackedFloat32Array = PackedFloat32Array()
	var key_y: Array[float] = [0.7, 0.8, 0.92, 1.02, 1.08, 1.2, 1.3, 1.38, 1.45, 1.48]
	var key_x: Array[float] = [0.245, 0.225, 0.2, 0.175, 0.168, 0.185, 0.2, 0.205, 0.185, 0.12]
	var key_f: Array[float] = [0.19, 0.175, 0.15, 0.125, 0.12, 0.14, 0.15, 0.14, 0.115, 0.075]
	var key_b: Array[float] = [0.2, 0.18, 0.15, 0.12, 0.115, 0.12, 0.125, 0.12, 0.105, 0.07]
	var steps: int = 22
	for k: int in steps + 1:
		var f: float = float(k) / float(steps) * float(key_y.size() - 1)
		var i0: int = mini(int(f), key_y.size() - 2)
		var t: float = f - float(i0)
		ys.append(lerpf(key_y[i0], key_y[i0 + 1], t) - drop)
		rx.append(lerpf(key_x[i0], key_x[i0 + 1], t))
		rf.append(lerpf(key_f[i0], key_f[i0 + 1], t))
		rb.append(lerpf(key_b[i0], key_b[i0 + 1], t))
		sh.append(1.0 if k % 2 == 0 else 0.86)
	b.tint = coat
	_trunk(b, Vector2(0.0, 0.0), ys, rx, rf, rb, PackedFloat32Array(), sh, 0.0, 0.0, 0, false, true, 20)
	b.tint = Color(coat.r * 0.5, coat.g * 0.5, coat.b * 0.5)
	b.ellipsoid(Vector3(0.0, 0.72 - drop, 0.0), Vector3(0.235, 0.01, 0.185), 16, 3)
	b.tint = leather
	b.tube(Vector3(0.0, 1.0 - drop, 0.0), Vector3(0.0, 1.05 - drop, 0.0), 0.185, 0.178, 20)
	b.tint = steel
	b.metal = 1.0
	b.cbox(Vector3(-0.03, 1.0 - drop, 0.16), Vector3(0.03, 1.05 - drop, 0.19), 0.005)
	b.metal = 0.0
	# Arms in quilted sleeves, leather gloves.
	for i: int in 2:
		var sho: Vector3 = r.shoulder[i]
		var el: Vector3 = r.elbow[i]
		var wr: Vector3 = r.wrist[i]
		var dir: Vector3 = (wr - el).normalized()
		b.tint = coat
		_ball(b, sho, 0.066)
		b.tube(sho, el, 0.064, 0.054, 12)
		b.tint = Color(coat.r * 0.88, coat.g * 0.88, coat.b * 0.88)
		_ball(b, el, 0.055)
		b.tint = coat
		b.tube(el, wr, 0.054, 0.044, 12)
		b.tint = leather
		b.tube(wr - dir * 0.03, wr + dir * 0.015, 0.047, 0.04, 10)
		_fist(b, wr + dir * 0.055, dir, h)
	# The head under a mail coif and a kettle hat with a wide brim; the face in shadow.
	var hc: Vector3 = r.head + Vector3(0.0, 0.0, 0.01)
	b.tint = face
	_egg(b, hc + Vector3(0.0, -0.005, 0.012), Vector3(0.075, 0.115, 0.093), 0.82)
	b.tint = steel
	b.metal = 1.0
	b.tint = Color(steel.r * 0.75, steel.g * 0.75, steel.b * 0.75)
	_trunk(b, Vector2(0.0, -0.01),
		_add(PackedFloat32Array([-0.22, -0.17, -0.11, -0.05, 0.02, 0.07]), hc.y),
		PackedFloat32Array([0.16, 0.135, 0.1, 0.095, 0.097, 0.09]),
		PackedFloat32Array([0.115, 0.1, 0.09, 0.08, 0.06, 0.05]),
		PackedFloat32Array([0.12, 0.11, 0.1, 0.105, 0.105, 0.098]),
		PackedFloat32Array(), PackedFloat32Array(), 0.0, 0.0, 0, false, false, 20)
	b.tint = steel
	var brim_y: float = hc.y + 0.055
	var hat: PackedVector2Array = PackedVector2Array([Vector2(0.0, brim_y - 0.004), Vector2(0.12, brim_y - 0.004),
		Vector2(0.2, brim_y - 0.03), Vector2(0.205, brim_y - 0.022), Vector2(0.125, brim_y + 0.006),
		Vector2(0.115, brim_y + 0.07), Vector2(0.08, brim_y + 0.115), Vector2(0.02, brim_y + 0.13), Vector2(0.0, brim_y + 0.13)])
	b.lathe(hat, 24, Vector3(0.0, 0.0, hc.z - 0.005), 40.0)
	b.metal = 0.0
	# The spear: an ash shaft from the floor to well over the head, a leaf-shaped head.
	b.tint = wood
	b.tube(Vector3(spear_x, 0.0, spear_z), Vector3(spear_x, 2.24, spear_z), 0.017, 0.016, 8, true, false)
	b.metal = 1.0
	b.tint = steel
	b.tube(Vector3(spear_x, 2.2, spear_z), Vector3(spear_x, 2.27, spear_z), 0.021, 0.018, 8)
	var leaf: Array[PackedVector3Array] = []
	var lc: PackedVector3Array = PackedVector3Array()
	for yy: float in [2.26, 2.3, 2.38, 2.45, 2.5]:
		var w: float = 0.004
		if yy > 2.27 and yy < 2.49:
			w = 0.042 * sin((yy - 2.26) / 0.24 * PI)
		leaf.append(PackedVector3Array([Vector3(spear_x + w, yy, spear_z), Vector3(spear_x, yy, spear_z + 0.009),
			Vector3(spear_x - w, yy, spear_z), Vector3(spear_x, yy, spear_z - 0.009)]))
		lc.append(Vector3(spear_x, yy, spear_z))
	b.loft(leaf, lc)
	b.metal = 0.0
	# The round shield before the chest: a painted, slightly domed face, an iron rim and boss.
	var mk: int = b.mark()
	var face_prof: PackedVector2Array = PackedVector2Array([Vector2(0.0, -0.02), Vector2(0.3, -0.02),
		Vector2(0.33, -0.004), Vector2(0.3, 0.012), Vector2(0.2, 0.03), Vector2(0.0, 0.04)])
	b.tint = paint
	b.lathe(face_prof, 28, Vector3.ZERO, 30.0, PackedFloat32Array([0.55, 0.55, 0.9, 1.0, 1.0, 1.0]))
	b.metal = 1.0
	b.tint = _paint(0.4, 0.4, 0.42)
	var rim: PackedVector2Array = PackedVector2Array([Vector2(0.295, 0.004), Vector2(0.335, -0.012),
		Vector2(0.345, 0.0), Vector2(0.335, 0.016), Vector2(0.295, 0.02)])
	b.lathe(rim, 28, Vector3.ZERO, 50.0)
	var boss: PackedVector2Array = PackedVector2Array([Vector2(0.085, 0.03), Vector2(0.075, 0.06),
		Vector2(0.05, 0.085), Vector2(0.0, 0.095)])
	b.lathe(boss, 16, Vector3.ZERO, 60.0)
	b.metal = 0.0
	b.xform_from(mk, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(80.0)), shield_c))


# ---------------------------------------------------------------- placing, cache

static func _place(parent: Node, m: Mesh, mat: Material, at: Vector3, yaw: float, label: String) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


static func _cached(key: String) -> ArrayMesh:
	if _cache.has(key):
		var m: ArrayMesh = null
		m = _cache[key]
		return m
	return null


static func _store(key: String, b: VulnaluxDemoProps.Builder) -> ArrayMesh:
	var m: ArrayMesh = b.mesh()
	_cache[key] = m
	return m
