class_name AtmoluxDemoProps
extends RefCounted
## Demo only: the scale props of the stage, built in code. No texture, no imported mesh.
## Barrels (a lathe with a bulge and two hoops), crates (planked boxes with edge
## boards), a bookshelf with books, trees (a tapered trunk and lumpy leaf clumps), rocks
## (an icosphere warped by smooth lumps and cut flat underneath, TERRALUX's way) and
## the attic's walls with their windows, rafters and ridge.
##
## Every mesh carries UV2.y = face kind (0 top, 1 side, 2 underside) for
## demo_prop.gdshader, and every triangle goes in clockwise seen from outside, which is
## Godot's front face (see Builder.tri). Callers pass the corners anticlockwise around the
## outward normal; tri() turns them round.

const PROP_SHADER: Shader = preload("res://demo/shared/demo_prop.gdshader")

static var _cache: Dictionary = {}


## A prop material: `side` on the sides, a lighter top, a dark underside.
static func material(side: Color, top_lift: float = 1.15, mottle: float = 0.12,
		planks: float = 0.0) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PROP_SHADER
	mat.set_shader_parameter("side_color", side)
	mat.set_shader_parameter("top_color", side * top_lift)
	mat.set_shader_parameter("under_color", side * 0.35)
	mat.set_shader_parameter("mottle", mottle)
	mat.set_shader_parameter("planks", planks)
	return mat


# ---------------------------------------------------------------- builder

class Builder:
	var v: PackedVector3Array = PackedVector3Array()
	var n: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var idx: PackedInt32Array = PackedInt32Array()

	## A flat-shaded triangle; the face kind comes from the normal unless given.
	## a, b, c go anticlockwise around the outward normal (b - a) x (c - a).
	## `inward` keeps that normal for the shading but turns the face the other way: a thin
	## panel - a wall, a roof slab - lit from outside and seen from the room side.
	func tri(a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2,
			kind: float = -1.0, inward: bool = false) -> void:
		var nrm: Vector3 = (b - a).cross(c - a)
		if nrm.length_squared() < 0.00000001:
			return
		nrm = nrm.normalized()
		var k: float = kind
		if k < 0.0:
			k = 1.0
			if nrm.y > 0.55:
				k = 0.0
			elif nrm.y < -0.55:
				k = 2.0
		var base: int = v.size()
		# `nrm` is (b - a) x (c - a): a, b, c run anticlockwise seen from the side it points
		# to. Godot's front face is clockwise, so the corners go in as a, c, b. Writing them
		# a, b, c drew every crate, barrel and rock inside out under cull_back
		# (TERRALUX 1.0.1, the Reddit report of 2026-10-15). The normal stays `nrm`, which
		# already points out of the prop, so the lit side stays the one you see.
		for p: Vector3 in ([a, b, c] if inward else [a, c, b]):
			v.append(p)
			n.append(nrm)
		uv.append(ua)
		uv.append(uc if not inward else ub)
		uv.append(ub if not inward else uc)
		for _i: int in 3:
			uv2.append(Vector2(0.0, k))
		idx.append(base)
		idx.append(base + 1)
		idx.append(base + 2)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, kind: float = -1.0,
			uv_scale: float = 1.0, inward: bool = false) -> void:
		var w: float = (b - a).length() * uv_scale
		var h: float = (d - a).length() * uv_scale
		tri(a, b, c, Vector2(0, 0), Vector2(w, 0), Vector2(w, h), kind, inward)
		tri(a, c, d, Vector2(0, 0), Vector2(w, h), Vector2(0, h), kind, inward)

	## A box from `lo` to `hi`, faces outward.
	func box(lo: Vector3, hi: Vector3, uv_scale: float = 1.0) -> void:
		var p: Array[Vector3] = [
			Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
			Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
		]
		quad(p[3], p[2], p[6], p[7], -1.0, uv_scale)
		quad(p[1], p[0], p[4], p[5], -1.0, uv_scale)
		quad(p[0], p[3], p[7], p[4], -1.0, uv_scale)
		quad(p[2], p[1], p[5], p[6], -1.0, uv_scale)
		quad(p[7], p[6], p[5], p[4], 0.0, uv_scale)
		quad(p[0], p[1], p[2], p[3], 2.0, uv_scale)

	func mesh() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = idx
		var m: ArrayMesh = ArrayMesh.new()
		if v.size() > 0:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m


static func _instance(parent: Node3D, m: Mesh, mat: Material, at: Vector3, yaw: float = 0.0) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- lathe things

## A barrel of `radius` and `height` standing on `at`: 14 staves, a bulge in the middle,
## two hoops a little proud of the staves.
static func barrel(parent: Node3D, at: Vector3, radius: float, height: float, mat: Material,
		hoop_mat: Material, yaw: float = 0.0) -> Node3D:
	var key: String = "barrel_%.2f_%.2f" % [radius, height]
	var m: ArrayMesh = _cached(key)
	var hm: ArrayMesh = _cached(key + "_hoops")
	if m == null:
		var b: Builder = Builder.new()
		var hb: Builder = Builder.new()
		var staves: int = 14
		var rings: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
		for s: int in staves:
			var a0: float = TAU * float(s) / float(staves)
			var a1: float = TAU * float(s + 1) / float(staves)
			for r: int in rings.size() - 1:
				var y0: float = rings[r] * height
				var y1: float = rings[r + 1] * height
				var r0: float = radius * (0.86 + 0.14 * sin(rings[r] * PI))
				var r1: float = radius * (0.86 + 0.14 * sin(rings[r + 1] * PI))
				b.quad(Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a1) * r0, y0, sin(a1) * r0),
					Vector3(cos(a1) * r1, y1, sin(a1) * r1), Vector3(cos(a0) * r1, y1, sin(a0) * r1), 1.0)
			# lid
			b.tri(Vector3(0, height, 0), Vector3(cos(a1) * radius * 0.86, height, sin(a1) * radius * 0.86),
				Vector3(cos(a0) * radius * 0.86, height, sin(a0) * radius * 0.86),
				Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), 0.0)
		for hy: float in [0.22, 0.78]:
			var y0: float = (hy - 0.035) * height
			var y1: float = (hy + 0.035) * height
			var rr: float = radius * (0.86 + 0.14 * sin(hy * PI)) + 0.012
			for s: int in staves * 2:
				var a0: float = TAU * float(s) / float(staves * 2)
				var a1: float = TAU * float(s + 1) / float(staves * 2)
				hb.quad(Vector3(cos(a0) * rr, y0, sin(a0) * rr), Vector3(cos(a1) * rr, y0, sin(a1) * rr),
					Vector3(cos(a1) * rr, y1, sin(a1) * rr), Vector3(cos(a0) * rr, y1, sin(a0) * rr), 1.0)
		m = _store(key, b)
		hm = _store(key + "_hoops", hb)
	var root: Node3D = Node3D.new()
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	_instance(root, m, mat, Vector3.ZERO)
	_instance(root, hm, hoop_mat, Vector3.ZERO)
	return root


## A crate of `size` metres standing on `at`: planked sides and corner boards.
static func crate(parent: Node3D, at: Vector3, size: float, mat: Material, edge_mat: Material,
		yaw: float = 0.0) -> Node3D:
	var key: String = "crate_%.2f" % size
	var m: ArrayMesh = _cached(key)
	var em: ArrayMesh = _cached(key + "_edges")
	if m == null:
		var b: Builder = Builder.new()
		var h: float = size * 0.5
		b.box(Vector3(-h, 0.0, -h), Vector3(h, size, h), 1.0 / size)
		var eb: Builder = Builder.new()
		var t: float = size * 0.07
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var cx: float = sx * h
				var cz: float = sz * h
				eb.box(Vector3(minf(cx, cx - sx * t), 0.0, minf(cz, cz - sz * t)) - Vector3(0.004, 0, 0.004) * 0.0,
					Vector3(maxf(cx, cx - sx * t), size, maxf(cz, cz - sz * t)) + Vector3(0.01 * sx, 0.01, 0.01 * sz))
		# a top rim
		eb.box(Vector3(-h - 0.01, size - t, -h - 0.01), Vector3(h + 0.01, size + 0.01, -h + t))
		eb.box(Vector3(-h - 0.01, size - t, h - t), Vector3(h + 0.01, size + 0.01, h + 0.01))
		m = _store(key, b)
		em = _store(key + "_edges", eb)
	var root: Node3D = Node3D.new()
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	_instance(root, m, mat, Vector3.ZERO)
	_instance(root, em, edge_mat, Vector3.ZERO)
	return root


## A bookshelf `width` wide and `height` tall against a wall, its back at `at` facing
## `yaw`, with four shelves of books.
static func bookshelf(parent: Node3D, at: Vector3, width: float, height: float, mat: Material,
		book_mats: Array[Material], yaw: float = 0.0, seed_value: int = 3) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = at
	root.rotation.y = yaw
	parent.add_child(root)
	var depth: float = 0.32
	var t: float = 0.03
	var b: Builder = Builder.new()
	var hw: float = width * 0.5
	b.box(Vector3(-hw, 0, 0), Vector3(-hw + t, height, depth))
	b.box(Vector3(hw - t, 0, 0), Vector3(hw, height, depth))
	b.box(Vector3(-hw, 0, 0), Vector3(hw, height, t))
	b.box(Vector3(-hw, height - t, 0), Vector3(hw, height, depth))
	var shelves: int = 4
	for s: int in shelves:
		var y: float = height * float(s) / float(shelves)
		b.box(Vector3(-hw, y, 0), Vector3(hw, y + t, depth))
	_instance(root, b.mesh(), mat, Vector3.ZERO)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var bb: Array[Builder] = []
	for _i: int in book_mats.size():
		bb.append(Builder.new())
	for s: int in shelves:
		var y: float = height * float(s) / float(shelves) + t
		var x: float = -hw + t + 0.02
		var limit: float = hw - t - 0.02
		while x < limit - 0.03:
			var w: float = rng.randf_range(0.025, 0.06)
			if x + w > limit:
				break
			var h: float = rng.randf_range(0.16, 0.26)
			var d: float = rng.randf_range(0.16, 0.24)
			var lean: float = 0.0
			bb[rng.randi_range(0, bb.size() - 1)].box(Vector3(x, y, depth - d - 0.02 + lean),
				Vector3(x + w, y + h, depth - 0.02))
			x += w + rng.randf_range(0.0, 0.012)
			if rng.randf() < 0.12:
				x += rng.randf_range(0.03, 0.08)
	for i: int in bb.size():
		_instance(root, bb[i].mesh(), book_mats[i], Vector3.ZERO)
	return root


# ---------------------------------------------------------------- walls, rafters

## A wall quad from `a` to `b` on the floor, `height` tall, facing `inward` (the side
## the room is on), with rectangular `holes` cut out: each hole is (along from a, bottom,
## width, height). The wall is built as strips around the holes.
static func wall(parent: Node3D, a: Vector3, b: Vector3, height: float, holes: Array[Rect2],
		mat: Material, uv_scale: float = 1.0) -> MeshInstance3D:
	var bld: Builder = Builder.new()
	var dir: Vector3 = (b - a).normalized()
	var len: float = (b - a).length()
	# Cut the wall into vertical bands at every hole edge, then each band into the
	# pieces under, between and over its holes.
	var xs: Array[float] = [0.0, len]
	for h: Rect2 in holes:
		xs.append(clampf(h.position.x, 0.0, len))
		xs.append(clampf(h.position.x + h.size.x, 0.0, len))
	xs.sort()
	for i: int in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.0001:
			continue
		var mid: float = (x0 + x1) * 0.5
		var ys: Array[float] = [0.0, height]
		for h: Rect2 in holes:
			if mid > h.position.x and mid < h.position.x + h.size.x:
				ys.append(clampf(h.position.y, 0.0, height))
				ys.append(clampf(h.position.y + h.size.y, 0.0, height))
		ys.sort()
		for j: int in ys.size() - 1:
			var y0: float = ys[j]
			var y1: float = ys[j + 1]
			if y1 - y0 < 0.0001:
				continue
			var ym: float = (y0 + y1) * 0.5
			var in_hole: bool = false
			for h: Rect2 in holes:
				if mid > h.position.x and mid < h.position.x + h.size.x \
						and ym > h.position.y and ym < h.position.y + h.size.y:
					in_hole = true
			if in_hole:
				continue
			var p0: Vector3 = a + dir * x0 + Vector3.UP * y0
			var p1: Vector3 = a + dir * x1 + Vector3.UP * y0
			var p2: Vector3 = a + dir * x1 + Vector3.UP * y1
			var p3: Vector3 = a + dir * x0 + Vector3.UP * y1
			# A wall has no thickness: two faces back to back, each `inward` so it keeps
			# the normal of the side it is lit from. The room side of a window wall is in
			# the sun's shadow; shading it with the outward normal is the demo's stand-in
			# for the light that bounces in, and it is the look ATMOLUX 1.0.0 shipped.
			bld.quad(p0, p1, p2, p3, 1.0, uv_scale, true)
			bld.quad(p1, p0, p3, p2, 1.0, uv_scale, true)
	return _instance(parent, bld.mesh(), mat, Vector3.ZERO)


## A beam of square section `t` from `p0` to `p1`.
static func beam(parent: Node3D, p0: Vector3, p1: Vector3, t: float, mat: Material) -> MeshInstance3D:
	var bld: Builder = Builder.new()
	var d: Vector3 = p1 - p0
	var len: float = d.length()
	bld.box(Vector3(-t * 0.5, -t * 0.5, 0.0), Vector3(t * 0.5, t * 0.5, len))
	var mi: MeshInstance3D = _instance(parent, bld.mesh(), mat, p0)
	if len > 0.0001:
		# In the parent's space (look_at_from_position is global: a branch of a tree
		# placed at (-6, 0, -6) landed at the world origin, step 2b). The box runs along
		# +Z and looking_at points -Z at the target, so look away from it.
		var dn: Vector3 = d / len
		var up: Vector3 = Vector3.UP if absf(dn.y) < 0.99 else Vector3.RIGHT
		mi.basis = Basis.looking_at(-dn, up)
	return mi


## A flat lit card (an unshaded bright quad behind a window: the day outside).
static func card(parent: Node3D, centre: Vector3, right: Vector3, up: Vector3, color: Color) -> MeshInstance3D:
	var bld: Builder = Builder.new()
	var r: Vector3 = right * 0.5
	var u: Vector3 = up * 0.5
	bld.quad(centre - r - u, centre + r - u, centre + r + u, centre - r + u, 0.0)
	bld.quad(centre + r - u, centre - r - u, centre - r + u, centre + r + u, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return _instance(parent, bld.mesh(), mat, Vector3.ZERO)


# ---------------------------------------------------------------- trees, rocks

## A tree at `at`: a tapered trunk, two branches and 3 to 5 lumpy leaf clumps.
static func tree(parent: Node3D, at: Vector3, height: float, seed_value: int, trunk_mat: Material,
		leaf_mat: Material) -> Node3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var root: Node3D = Node3D.new()
	root.position = at
	root.rotation.y = rng.randf_range(0.0, TAU)
	parent.add_child(root)
	var trunk_h: float = height * 0.62
	var r0: float = height * 0.045
	_instance(root, _cone_mesh("trunk_%d" % seed_value, r0, r0 * 0.45, trunk_h, 9, rng), trunk_mat, Vector3.ZERO)
	for i: int in 2:
		var y: float = trunk_h * rng.randf_range(0.55, 0.85)
		var ang: float = rng.randf_range(0.0, TAU) if i == 0 else rng.randf_range(0.0, TAU)
		var out: Vector3 = Vector3(cos(ang), 0.9, sin(ang)).normalized() * height * 0.28
		var br: MeshInstance3D = beam(root, Vector3(0, y, 0), Vector3(0, y, 0) + out, r0 * 0.5, trunk_mat)
		br.set_meta(&"branch", true)
	var clumps: int = rng.randi_range(3, 5)
	for c: int in clumps:
		var s: float = height * rng.randf_range(0.22, 0.34)
		var p: Vector3 = Vector3(rng.randf_range(-0.22, 0.22) * height, trunk_h + rng.randf_range(-0.08, 0.22) * height,
			rng.randf_range(-0.22, 0.22) * height)
		if c == 0:
			p = Vector3(0.0, trunk_h + height * 0.12, 0.0)
			s = height * 0.38
		rock(root, p - Vector3(0, s * 0.5, 0), Vector3(s * 1.25, s, s * 1.25), rng.randf_range(0.0, TAU),
			seed_value * 7 + c, leaf_mat, true)
	return root


## One rock of `size` at `at` (the point on the floor under its middle).
static func rock(parent: Node3D, at: Vector3, size: Vector3, yaw: float, seed_value: int,
		mat: Material, blob: bool = false) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = rock_mesh(size, seed_value, blob)
	mi.material_override = mat
	mi.position = at + Vector3(0.0, -0.02, 0.0)
	mi.rotation.y = yaw
	parent.add_child(mi)
	return mi


## A cluster of rocks round `at`: one of about `big` metres and the rest smaller.
static func rock_cluster(parent: Node3D, at: Vector3, big: float, count: int, seed_value: int,
		mat: Material) -> Node3D:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 7
	var group: Node3D = Node3D.new()
	group.position = at
	parent.add_child(group)
	var main_size: Vector3 = Vector3(big * rng.randf_range(0.95, 1.25), big * rng.randf_range(0.7, 0.95),
		big * rng.randf_range(0.85, 1.1))
	rock(group, Vector3.ZERO, main_size, rng.randf_range(0.0, TAU), seed_value, mat)
	for i: int in clampi(count, 1, 8) - 1:
		var s: float = big * rng.randf_range(0.3, 0.58)
		var ang: float = rng.randf_range(0.0, TAU)
		var d: float = main_size.x * 0.5 + s * rng.randf_range(0.25, 0.55)
		rock(group, Vector3(cos(ang) * d, 0.0, sin(ang) * d),
			Vector3(s * rng.randf_range(0.9, 1.3), s * rng.randf_range(0.6, 0.95), s * rng.randf_range(0.85, 1.2)),
			rng.randf_range(0.0, TAU), seed_value + 101 + i, mat)
	return group


## A rock mesh: an icosahedron subdivided once, warped by three smooth lumps, cut flat
## underneath, flat shaded.
static func rock_mesh(size: Vector3, seed_value: int, blob: bool = false) -> ArrayMesh:
	var key: String = "rock_%d_%.2f_%.2f_%.2f_%s" % [seed_value, size.x, size.y, size.z, str(blob)]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var verts: PackedVector3Array = PackedVector3Array()
	var tris: PackedInt32Array = PackedInt32Array()
	_icosphere(verts, tris)
	var ph: Array[float] = []
	for _i: int in 6:
		ph.append(rng.randf_range(0.0, TAU))
	var fq: Vector3 = Vector3(rng.randf_range(2.2, 3.4), rng.randf_range(2.0, 3.2), rng.randf_range(2.4, 3.6))
	var amp: float = rng.randf_range(0.1, 0.17)
	var cut: float = -1.0 if blob else rng.randf_range(-0.52, -0.36)
	var warped: PackedVector3Array = PackedVector3Array()
	for p0: Vector3 in verts:
		var nn: Vector3 = p0.normalized()
		var lump: float = 1.0 + amp * sin(nn.x * fq.x + ph[0]) * cos(nn.y * fq.y + ph[1]) \
			+ amp * 0.8 * sin(nn.z * fq.z + ph[2]) * sin(nn.x * fq.y + ph[3]) \
			+ amp * 0.5 * cos(nn.y * fq.x * 1.7 + ph[4]) * cos(nn.z * fq.y * 1.3 + ph[5])
		var p: Vector3 = nn * lump
		p.y = maxf(p.y, cut)
		warped.append(Vector3(p.x * size.x * 0.5, (p.y - cut) / (1.0 - cut) * size.y, p.z * size.z * 0.5))
	var b: Builder = Builder.new()
	var k: int = 0
	while k + 2 < tris.size():
		var a: Vector3 = warped[tris[k]]
		var bb: Vector3 = warped[tris[k + 1]]
		var c: Vector3 = warped[tris[k + 2]]
		b.tri(a, bb, c, Vector2(a.x, a.z), Vector2(bb.x, bb.z), Vector2(c.x, c.z))
		k += 3
	return _store(key, b)


static func _cone_mesh(key: String, r0: float, r1: float, h: float, sides: int,
		rng: RandomNumberGenerator) -> ArrayMesh:
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: Builder = Builder.new()
	var rings: int = 4
	var radii: Array[float] = []
	var wob: Array[float] = []
	for r: int in rings + 1:
		var f: float = float(r) / float(rings)
		radii.append(lerpf(r0, r1, f) * (1.0 + (0.18 if r == 0 else 0.0)))
		wob.append(rng.randf_range(-0.06, 0.06) * h)
	for s: int in sides:
		var a0: float = TAU * float(s) / float(sides)
		var a1: float = TAU * float(s + 1) / float(sides)
		for r: int in rings:
			var y0: float = h * float(r) / float(rings)
			var y1: float = h * float(r + 1) / float(rings)
			var o0: Vector3 = Vector3(wob[r], 0, wob[(r + 2) % (rings + 1)]) * 0.3
			var o1: Vector3 = Vector3(wob[r + 1], 0, wob[(r + 3) % (rings + 1)]) * 0.3
			b.quad(o0 + Vector3(cos(a0) * radii[r], y0, sin(a0) * radii[r]), o0 + Vector3(cos(a1) * radii[r], y0, sin(a1) * radii[r]),
				o1 + Vector3(cos(a1) * radii[r + 1], y1, sin(a1) * radii[r + 1]), o1 + Vector3(cos(a0) * radii[r + 1], y1, sin(a0) * radii[r + 1]), 1.0)
	return _store(key, b)


static func _icosphere(verts: PackedVector3Array, tris: PackedInt32Array) -> void:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var base: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for v: Vector3 in base:
		verts.append(v.normalized())
	var faces: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var mids: Dictionary = {}
	for f: Array in faces:
		var a: int = f[0]
		var b: int = f[1]
		var c: int = f[2]
		var ab: int = _mid(verts, mids, a, b)
		var bc: int = _mid(verts, mids, b, c)
		var ca: int = _mid(verts, mids, c, a)
		tris.append_array(PackedInt32Array([a, ab, ca, b, bc, ab, c, ca, bc, ab, bc, ca]))


static func _mid(verts: PackedVector3Array, mids: Dictionary, a: int, b: int) -> int:
	var key: int = mini(a, b) * 1000 + maxi(a, b)
	if mids.has(key):
		var got: int = 0
		got = mids[key]
		return got
	var p: Vector3 = ((verts[a] + verts[b]) * 0.5).normalized()
	verts.append(p)
	mids[key] = verts.size() - 1
	return verts.size() - 1


static func _cached(key: String) -> ArrayMesh:
	if _cache.has(key):
		var m: ArrayMesh = null
		m = _cache[key]
		return m
	return null


static func _store(key: String, b: Builder) -> ArrayMesh:
	var m: ArrayMesh = b.mesh()
	_cache[key] = m
	return m
