class_name TerraluxMeshes
extends RefCounted
## Every piece of geometry TERRALUX draws, built in code and cached. No OBJ, no glTF, no
## texture: a puff of dust and a bit of grit are static index meshes that the vertex
## shader puts in place.
##
## Lite version: the camera-facing quads of the dust and the chips of the grit. The full
## pack adds the ground discs, rings and strips its cracks and prints lie on, the rock
## slabs, plates and columns, and the 2D meshes.
##
## Attribute layout, the same for every mesh here:
##   VERTEX  the element's own shape, in its local space, unit sized
##   UV      the surface coordinate: (corner.x, corner.y) for a quad
##   UV2     (element index, sub index). The sub index is 1 on the faces of a chip, 0 on
##           a quad.
##   NORMAL  the element's flat face normal, in the element's local space
##
## **Winding (1.0.1).** Godot draws a triangle's front when its corners run clockwise as the
## camera sees them, and lights it with the normal on that side. Every solid here (shards,
## plates, spikes, chips) is wound clockwise seen from outside and carries the outward
## normal, so `cull_back` shows its outside lit from the right side. Up to 1.0 the normal
## was taken from the other side of the triangle, and `tx_basis()` (a mirror) flipped the
## winding on top of that: the slabs were drawn inside out and lit from behind. The shards
## shader now undoes the mirror for the piece's own shape (terralux_shards.gdshader).
##
## Nothing here reads or writes a shared resource at draw time and nothing is rebuilt per
## hit: one mesh per (kind, count) is shared by every instance in the project.

## Cache of built meshes, keyed by kind and size.
static var _cache: Dictionary = {}

## The six faces a chip is cut out of (chips()).
const BOX_AXES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN,
	Vector3.BACK, Vector3.FORWARD]


# ---------------------------------------------------------------- flat elements

## `count` unit quads in the XY plane, facing +Z. Dust puffs are placed from these; they
## are turned towards the camera in the vertex shader.
static func quads(count: int) -> ArrayMesh:
	var key: String = "quad_%d" % count
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		_quad(b, Vector3.RIGHT, Vector3.UP, Vector3.BACK, float(i), 0.0)
	return _store(key, b)


# ---------------------------------------------------------------- solid pieces

## The faces of the convex piece bounded by `planes` (each keeps the side its normal points
## away from), as [PackedVector3Array polygon (anticlockwise seen from outside), kind, normal].
static func _hull_faces(planes: Array[Plane], kinds: Array[float]) -> Array:
	var out: Array = []
	for pi in planes.size():
		var poly: PackedVector3Array = _face_of(planes, planes[pi], pi)
		if poly.size() >= 3:
			out.append([poly, kinds[pi], planes[pi].normal])
	return out


## The face `pl` contributes to the piece bounded by `planes`: `pl`'s own infinite plane
## clipped by all of them except index `skip` (-1 for none), wound anticlockwise seen from
## outside, or empty if `pl` touches nothing or leaves only a sliver.
static func _face_of(planes: Array[Plane], pl: Plane, skip: int) -> PackedVector3Array:
	var n: Vector3 = pl.normal
	var t: Vector3 = (Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).cross(n).normalized()
	var bt: Vector3 = n.cross(t)
	var c: Vector3 = n * pl.d
	var big: float = 8.0
	var poly: PackedVector3Array = PackedVector3Array([c - t * big - bt * big,
		c + t * big - bt * big, c + t * big + bt * big, c - t * big + bt * big])
	for pj in planes.size():
		if pj == skip:
			continue
		poly = _clip_poly(poly, planes[pj])
		if poly.size() < 3:
			return PackedVector3Array()
	# anticlockwise seen from outside: the corners' cross product points along n
	var nn: Vector3 = (poly[1] - poly[0]).cross(poly[2] - poly[0])
	if nn.dot(n) < 0.0:
		poly.reverse()
	return PackedVector3Array() if _area(poly) <= 1e-5 else poly


## The area of a polygon, as a fan from its first corner.
static func _area(poly: PackedVector3Array) -> float:
	var out: float = 0.0
	for k in range(1, poly.size() - 1):
		out += (poly[k] - poly[0]).cross(poly[k + 1] - poly[0]).length() * 0.5
	return out


## `faces` after one more plane: the faces it keeps, clipped, plus its own. One cut costs a
## clip of each old face and one new face built against `planes`, where rebuilding the whole
## hull costs a face built against every plane for every plane - and a solid takes five to
## eight cuts. `pl` may be in `planes` already or not; clipping a plane's own quad by itself
## changes nothing (every corner is on it, none outside it).
static func _cut_hull(faces: Array, planes: Array[Plane], pl: Plane, kind: float) -> Array:
	var out: Array = []
	for f: Array in faces:
		var src: PackedVector3Array = f[0]
		var poly: PackedVector3Array = _clip_poly(src, pl)
		if poly.size() >= 3 and _area(poly) > 1e-5:
			out.append([poly, f[1], f[2]])
	var own: PackedVector3Array = _face_of(planes, pl, -1)
	if own.size() >= 3:
		out.append([own, kind, pl.normal])
	return out


## The box a set of faces fills.
static func _faces_box(faces: Array) -> AABB:
	var out: AABB = AABB()
	var started: bool = false
	for f: Array in faces:
		var poly: PackedVector3Array = f[0]
		for v: Vector3 in poly:
			if started:
				out = out.expand(v)
			else:
				out = AABB(v, Vector3.ZERO)
				started = true
	return out


## How far a set of faces reaches along `dir` (the largest dot of any corner).
static func _reach(faces: Array, dir: Vector3) -> float:
	var out: float = -INF
	for f: Array in faces:
		var poly: PackedVector3Array = f[0]
		for v: Vector3 in poly:
			out = maxf(out, dir.dot(v))
	return out


## Cuts the convex piece bounded by `planes` with oblique planes until it has `want` faces
## (SPEC_look_1128 section 3: no piece of rock in the pack is a box or a prism). Each cut is
## taken `depth` of the way in from how far the piece already reaches that way, so it takes a
## corner or an edge off instead of halving the piece. A cut that adds no face, that takes the
## count over `cap`, or that drops the piece's reach along `keep` below `keep_min` is undone.
## `y_range` is how far a cut's normal may tip out of the horizontal.
##
## shards() has its own copy of this loop on purpose: its sequence of random numbers is what
## the 1c look gate was measured on and must not move.
static func _cut_to(rng: RandomNumberGenerator, planes: Array[Plane], kinds: Array[float],
		want: int, cap: int, y_range: Vector2, depth: Vector2,
		keep: Vector3, keep_min: float, tries_max: int) -> Array:
	var faces: Array = _hull_faces(planes, kinds)
	var tries: int = 0
	while faces.size() < want and tries < tries_max:
		tries += 1
		var az: float = rng.randf_range(0.0, TAU)
		var n: Vector3 = Vector3(cos(az), rng.randf_range(y_range.x, y_range.y),
			sin(az)).normalized()
		var cut: Plane = Plane(n, _reach(faces, n) * rng.randf_range(depth.x, depth.y))
		var next: Array = _cut_hull(faces, planes, cut, 1.0)
		if next.size() <= faces.size() or next.size() > cap \
				or _reach(next, keep) < keep_min:
			continue
		planes.append(cut)
		kinds.append(1.0)
		faces = next
	return faces


## Sutherland-Hodgman: the part of `poly` on the inside of `pl` (dot(n, p) <= d).
static func _clip_poly(poly: PackedVector3Array, pl: Plane) -> PackedVector3Array:
	var n: int = poly.size()
	# Most planes of a piece do not touch most of its faces. Finding that out first, and
	# handing the polygon straight back, is what keeps a solid of sixteen planes from
	# building two new arrays for each of its two hundred and forty (face, plane) pairs.
	var outside: int = 0
	for k in n:
		if pl.distance_to(poly[k]) > 0.0:
			outside += 1
	if outside == 0:
		return poly
	if outside == n:
		return PackedVector3Array()
	var out: PackedVector3Array = PackedVector3Array()
	for k in n:
		var a: Vector3 = poly[k]
		var c: Vector3 = poly[(k + 1) % n]
		var da: float = pl.distance_to(a)
		var dc: float = pl.distance_to(c)
		if da <= 0.0:
			out.append(a)
		if (da <= 0.0) != (dc <= 0.0):
			out.append(a.lerp(c, da / (da - dc)))
	# corners that sit on top of each other are one corner
	var clean: PackedVector3Array = PackedVector3Array()
	for v: Vector3 in out:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(v) > 1e-5:
			clean.append(v)
	if clean.size() > 1 and clean[0].distance_to(clean[clean.size() - 1]) <= 1e-5:
		clean.remove_at(clean.size() - 1)
	return clean


## Each face as a fan from its centre (see shards()): the centre carries the face normal and
## COLOR.r = 1, the rim leans its normal 45 % toward the outside of the piece and COLOR.r = 0.
##
## `band` false drops the flat inner ring and fans straight from the centre to the bent rim.
## A slab the size of the frame needs the ring (without it every face shades like a pillow);
## a two centimetre clod of grit is three pixels across, where the ring is invisible and its
## three times the vertices are not - the grit layer of a slam is 128 pieces (step 10).
static func _emit_faces(b: _Builder, faces: Array, index: float, band: bool = true) -> void:
	var mid: Vector3 = Vector3.ZERO
	var nv: int = 0
	for f: Array in faces:
		var poly: PackedVector3Array = f[0]
		for v: Vector3 in poly:
			mid += v
			nv += 1
	mid /= maxf(float(nv), 1.0)
	for f: Array in faces:
		var poly: PackedVector3Array = f[0]
		var kind: float = f[1]
		var n: Vector3 = f[2]
		var cen: Vector3 = Vector3.ZERO
		for v: Vector3 in poly:
			cen += v
		cen /= float(poly.size())
		var uv2: Vector2 = Vector2(index, kind)
		var ci: int = b.add_c(cen, Vector2(0.5, 0.5), uv2, n, Color(1.0, 0.0, 0.0, 1.0))
		# an inner ring at 85 % keeps the face flat; only the band outside it bends (a fan
		# straight from the centre to the bent rim shaded every face as a pillow)
		var inner: Array[int] = []
		var rim: Array[int] = []
		for v: Vector3 in poly:
			if band:
				var vi: Vector3 = cen.lerp(v, 0.85)
				inner.append(b.add_c(vi, Vector2(vi.x + 0.5, vi.y), uv2, n,
					Color(1.0, 0.0, 0.0, 1.0)))
			var out_dir: Vector3 = (v - mid).normalized()
			var rn: Vector3 = n.lerp(out_dir, 0.45).normalized()
			rim.append(b.add_c(v, Vector2(v.x + 0.5, v.y), uv2, rn, Color(0.0, 0.0, 0.0, 1.0)))
		var m: int = poly.size()
		for k in m:
			var k2: int = (k + 1) % m
			# clockwise seen from outside (the class note): centre, next, this
			if band:
				b.tri(ci, inner[k2], inner[k])
				b.tri(inner[k], inner[k2], rim[k2])
				b.tri(inner[k], rim[k2], rim[k])
			else:
				b.tri(ci, rim[k2], rim[k])


## `count` small irregular pieces: grit, clods, pebbles, splinters.
##
## v1.1.0 (SPEC_look_1128 section 3): a convex piece of 8 to 14 faces, cut from a box whose
## six planes already stand at their own distance and lean out of their axis. It was a
## tetrahedron until now, and four faces on a piece that tumbles means two of them are
## turned away from the low sun at any moment: a slam's 128 pieces of grit came out as a
## clot of black dots over the start of the crack (STATE carry-over 56). The rim band of
## `_emit_faces` is dropped here - at two centimetres across it is invisible, and it would
## treble the vertices of the biggest layer in the pack.
static func chips(count: int, seed_value: int) -> ArrayMesh:
	var key: String = "chip_%d_%d" % [count, seed_value]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		var planes: Array[Plane] = []
		var kinds: Array[float] = []
		for ax: Vector3 in BOX_AXES:
			var n: Vector3 = (ax + Vector3(rng.randf_range(-0.28, 0.28),
				rng.randf_range(-0.28, 0.28), rng.randf_range(-0.28, 0.28))).normalized()
			planes.append(Plane(n, 0.5 * rng.randf_range(0.70, 1.0)))
			kinds.append(1.0)
		var faces: Array = _cut_to(rng, planes, kinds, rng.randi_range(8, 12), 14,
			Vector2(-1.3, 1.3), Vector2(0.60, 0.90), Vector3.UP, 0.18, 24)
		# Each piece is then centred on its own box and taken to a longest edge of its own.
		# A chip of eight to fourteen faces is a far fatter body than the tetrahedron this
		# used to be, and at the same nominal size the grit of a slam came out as pale
		# boulders strewn over the floor; the spread is also the second half of carry-over
		# 56, which asks for grains of more than one size.
		var box: AABB = _faces_box(faces)
		var span: float = maxf(maxf(box.size.x, box.size.y), box.size.z)
		var k: float = rng.randf_range(0.50, 0.95) / maxf(span, 0.001)
		var mid: Vector3 = box.get_center()
		for f: Array in faces:
			var poly: PackedVector3Array = f[0]
			for vi in poly.size():
				poly[vi] = (poly[vi] - mid) * k
			f[0] = poly
		_emit_faces(b, faces, float(i), false)
	return _store(key, b)


## Drops every cached mesh. Only needed in tests.
static func clear_cache() -> void:
	_cache.clear()


## How many meshes are cached. The tests use it to prove nothing is rebuilt per hit.
static func cache_size() -> int:
	return _cache.size()


# ---------------------------------------------------------------- internals

## The mesh cached under `key`, or null. Written without `as` on purpose: casting a
## Variant is flagged by the strict typed-warning check.
static func _cached(key: String) -> ArrayMesh:
	if not _cache.has(key):
		return null
	return _cache[key]


static func _store(key: String, b: _Builder) -> ArrayMesh:
	var mesh: ArrayMesh = b.build()
	_cache[key] = mesh
	return mesh


static func _quad(b: _Builder, right: Vector3, up: Vector3, nrm: Vector3, index: float, sub: float) -> void:
	var uv2: Vector2 = Vector2(index, sub)
	var v0: int = b.add(-right * 0.5 - up * 0.5, Vector2(0.0, 0.0), uv2, nrm)
	var v1: int = b.add(right * 0.5 - up * 0.5, Vector2(1.0, 0.0), uv2, nrm)
	var v2: int = b.add(right * 0.5 + up * 0.5, Vector2(1.0, 1.0), uv2, nrm)
	var v3: int = b.add(-right * 0.5 + up * 0.5, Vector2(0.0, 1.0), uv2, nrm)
	b.tri(v0, v1, v2)
	b.tri(v0, v2, v3)


## Collects vertices and indices for one surface.
class _Builder extends RefCounted:
	var v3: PackedVector3Array = PackedVector3Array()
	var uv: PackedVector2Array = PackedVector2Array()
	var uv2: PackedVector2Array = PackedVector2Array()
	var nrm: PackedVector3Array = PackedVector3Array()
	var col: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()

	func add(p: Vector3, p_uv: Vector2, p_uv2: Vector2, p_n: Vector3) -> int:
		v3.append(p)
		uv.append(p_uv)
		uv2.append(p_uv2)
		nrm.append(p_n)
		return v3.size() - 1

	## A vertex with a colour (the solid pieces: COLOR.r is 1 at a face's centre, 0 on its rim).
	func add_c(p: Vector3, p_uv: Vector2, p_uv2: Vector2, p_n: Vector3, c: Color) -> int:
		col.append(c)
		return add(p, p_uv, p_uv2, p_n)

	func tri(a: int, b: int, c: int) -> void:
		idx.append(a)
		idx.append(b)
		idx.append(c)

	func build() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v3
		arrays[Mesh.ARRAY_NORMAL] = nrm
		if col.size() == v3.size() and not col.is_empty():
			arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
