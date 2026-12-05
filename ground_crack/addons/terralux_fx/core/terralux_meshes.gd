class_name TerraluxMeshes
extends RefCounted
## Every piece of geometry TERRALUX draws, built in code and cached. No OBJ, no glTF, no
## texture: a crack, a rock shard, a clod of soil, a puff of dust and a footprint are all
## static index meshes that the vertex shader puts in place.
##
## Attribute layout, the same for every mesh here:
##   VERTEX  the element's own shape, in its local space, unit sized
##   UV      the surface coordinate: (corner.x, corner.y) for a quad, (radius, angle) for
##           a ground disc or ring, (side, along) for a strip
##   UV2     (element index, sub index). The sub index is the arm of a crossed quad or the
##           face of a solid, 0 otherwise.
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
## **The ground meshes (`ground_quads`, `ground_disc`, `ground_ring`) lie in the XZ plane
## with NORMAL = +Y**, because every one of them is lifted off the floor along its own
## normal by `tx_lift()` in the shader (step 0's probe, NOTES.md A). A ground mesh built
## in XY and rotated by a transform would be lifted sideways.
##
## 2D is the one exception to UV2: a `canvas_item` shader has no UV2, so the 2D meshes
## carry (element index, sub index) in COLOR.r and COLOR.g as index / 255. COLOR is RGBA8,
## so a whole number 0..255 comes back exactly; that is the element cap in 2D.
##
## Nothing here reads or writes a shared resource at draw time and nothing is rebuilt per
## hit: one mesh per (kind, count) is shared by every instance in the project.

## Cache of built meshes, keyed by kind and size.
static var _cache: Dictionary = {}

## The six faces a chip is cut out of (chips()).
const BOX_AXES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN,
	Vector3.BACK, Vector3.FORWARD]


# ---------------------------------------------------------------- flat elements

## `count` unit quads in the XY plane, facing +Z. Dust puffs, grit and sparks are placed
## from these; they are turned towards the camera in the vertex shader.
static func quads(count: int) -> ArrayMesh:
	var key: String = "quad_%d" % count
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		_quad(b, Vector3.RIGHT, Vector3.UP, Vector3.BACK, float(i), 0.0)
	return _store(key, b)


## `count` unit quads lying in the XZ plane, facing +Y: footprints, wheel tracks, scorch
## patches, the flat part of a crack. See the class note on why they are built flat.
static func ground_quads(count: int) -> ArrayMesh:
	var key: String = "gquad_%d" % count
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		_quad(b, Vector3.RIGHT, Vector3.BACK, Vector3.UP, float(i), 0.0)
	return _store(key, b)


## `count` elements of `arms` quads each, crossed around the local Y axis, so a puff of
## dust reads as a volume from any angle instead of as a card.
static func crossed_quads(count: int, arms: int) -> ArrayMesh:
	var n_arms: int = clampi(arms, 1, 8)
	var key: String = "cross_%d_%d" % [count, n_arms]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		for k in n_arms:
			var ang: float = PI * float(k) / float(n_arms)
			var right: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var up: Vector3 = Vector3.UP
			_quad(b, right, up, right.cross(up), float(i), float(k))
		# one quad facing the viewer, so the middle never disappears edge-on
		_quad(b, Vector3.RIGHT, Vector3.UP, Vector3.BACK, float(i), float(n_arms))
	return _store(key, b)


## A disc in the XZ plane, `rings` x `segments` quads, UV = (radius 0..1, angle 0..1).
## The crack layer of a slam is one of these: the shader draws the arms into it as a
## signed distance field, so the geometry stays one draw call however many arms there are.
static func ground_disc(rings: int, segments: int, index: float = 0.0) -> ArrayMesh:
	var nr: int = maxi(rings, 1)
	var ns: int = maxi(segments, 3)
	var key: String = "gdisc_%d_%d_%d" % [nr, ns, int(index)]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	_disc_into(b, nr, ns, 0.0, index)
	return _store(key, b)


## An annulus in the XZ plane from `inner` to 1.0. The crawling dust ring of a slam and the
## rim of a footfall are drawn on this: a disc would waste most of its pixels on a middle
## that is always transparent.
static func ground_ring(rings: int, segments: int, inner: float) -> ArrayMesh:
	var nr: int = maxi(rings, 1)
	var ns: int = maxi(segments, 3)
	var inn: float = clampf(inner, 0.0, 0.95)
	var key: String = "gring_%d_%d_%.3f" % [nr, ns, inn]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	_disc_into(b, nr, ns, inn, 0.0)
	return _store(key, b)


## `count` discs side by side as one mesh, each with its own element index, so a node can
## keep several independent round marks in one draw call.
static func ground_discs(count: int, rings: int, segments: int) -> ArrayMesh:
	var n: int = maxi(count, 1)
	var nr: int = maxi(rings, 1)
	var ns: int = maxi(segments, 3)
	var key: String = "gdiscs_%d_%d_%d" % [n, nr, ns]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in n:
		_disc_into(b, nr, ns, 0.0, float(i))
	return _store(key, b)


## `count` ribbons of `segments` segments in the XZ plane, UV = (side 0..1, along 0..1).
## Wheel tracks, skid marks and the line of a fissure.
static func ground_strips(count: int, segments: int) -> ArrayMesh:
	var seg: int = maxi(segments, 1)
	var key: String = "gstrip_%d_%d" % [count, seg]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		for s in seg:
			var a0: float = float(s) / float(seg)
			var a1: float = float(s + 1) / float(seg)
			var uv2: Vector2 = Vector2(float(i), 0.0)
			var v0: int = b.add(Vector3(-0.5, 0.0, a0), Vector2(0.0, a0), uv2, Vector3.UP)
			var v1: int = b.add(Vector3(0.5, 0.0, a0), Vector2(1.0, a0), uv2, Vector3.UP)
			var v2: int = b.add(Vector3(0.5, 0.0, a1), Vector2(1.0, a1), uv2, Vector3.UP)
			var v3: int = b.add(Vector3(-0.5, 0.0, a1), Vector2(0.0, a1), uv2, Vector3.UP)
			b.tri(v0, v1, v2)
			b.tri(v0, v2, v3)
	return _store(key, b)


## `count` upright ribbons, UV = (side, along). Dust columns and the stem of a spike.
static func strips(count: int, segments: int) -> ArrayMesh:
	var seg: int = maxi(segments, 1)
	var key: String = "strip_%d_%d" % [count, seg]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		for s in seg:
			var a0: float = float(s) / float(seg)
			var a1: float = float(s + 1) / float(seg)
			var uv2: Vector2 = Vector2(float(i), 0.0)
			var v0: int = b.add(Vector3(-0.5, a0, 0.0), Vector2(0.0, a0), uv2, Vector3.BACK)
			var v1: int = b.add(Vector3(0.5, a0, 0.0), Vector2(1.0, a0), uv2, Vector3.BACK)
			var v2: int = b.add(Vector3(0.5, a1, 0.0), Vector2(1.0, a1), uv2, Vector3.BACK)
			var v3: int = b.add(Vector3(-0.5, a1, 0.0), Vector2(0.0, a1), uv2, Vector3.BACK)
			b.tri(v0, v1, v2)
			b.tri(v0, v2, v3)
	return _store(key, b)


# ---------------------------------------------------------------- solid pieces

## `count` rock slabs: a thick wedge of ground standing on an irregular footprint, the piece
## that stands up out of a crack. v1.1.0 (SPEC_look_1128 section 3): a five- to seven-sided
## column, its top a flat tipped face (the floor the buyer was looking at a moment ago), cut
## four to seven more times by oblique planes - 14 to 24 faces, so the silhouette breaks at
## six corners and more and no piece reads as a box. Each face is flat to 85 % of the way out
## and then bends: its rim vertices lean their normal 45 % toward the outside, so the edges
## catch the light like a worn edge does; COLOR.r is 1 on the flat part and 0 on the rim (the
## shader brightens the rim). Proportions are the round 3 slabs' (core_test: 8 of 12 at 1.4 : 1 or taller).
##
## UV2.y is the face kind: 0 the top, 1 a side or a cut, 2 the underside.
static func shards(count: int, seed_value: int) -> ArrayMesh:
	var key: String = "shard_%d_%d" % [count, seed_value]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		var w: float = rng.randf_range(0.25, 0.33)
		var d: float = rng.randf_range(0.19, 0.26)
		var h: float = rng.randf_range(0.95, 1.18)
		var sides: int = rng.randi_range(5, 7)
		var shrink: float = rng.randf_range(0.74, 0.90)
		var off: Vector3 = Vector3(rng.randf_range(-0.08, 0.08), 0.0, rng.randf_range(-0.08, 0.08))
		var planes: Array[Plane] = []
		var kinds: Array[float] = []
		# the underside and the tipped top
		planes.append(Plane(Vector3.DOWN, 0.0))
		kinds.append(2.0)
		var tip: Vector3 = Vector3(rng.randf_range(-0.25, 0.25), 1.0, rng.randf_range(-0.25, 0.25)).normalized()
		planes.append(Plane(tip, tip.dot(Vector3(off.x, h * rng.randf_range(0.9, 1.0), off.z))))
		kinds.append(0.0)
		# the sides: each edge of the footprint, leaning in toward the shrunk top
		var foot: Array[Vector3] = []
		for k in sides:
			var ang: float = TAU * float(k) / float(sides) + rng.randf_range(-0.22, 0.22)
			var r: float = rng.randf_range(0.82, 1.0)
			foot.append(Vector3(cos(ang) * w * r, 0.0, sin(ang) * d * r))
		for k in sides:
			var p0: Vector3 = foot[k]
			var p1: Vector3 = foot[(k + 1) % sides]
			var t0: Vector3 = p0 * shrink + off + Vector3(0.0, h, 0.0)
			var n: Vector3 = (p1 - p0).cross(t0 - p0).normalized()
			if n.dot((p0 + p1) * 0.5) < 0.0:
				n = -n
			planes.append(Plane(n, n.dot(p0)))
			kinds.append(1.0)
		# the cuts: oblique planes that take a corner or an edge off
		var cuts: int = rng.randi_range(4, 7)
		var faces: Array = _hull_faces(planes, kinds)
		var tries: int = 0
		while (cuts > 0 or faces.size() < 14) and tries < 24:
			tries += 1
			var az: float = rng.randf_range(0.0, TAU)
			var n2: Vector3 = Vector3(cos(az), rng.randf_range(-0.35, 0.7), sin(az)).normalized()
			# how far the piece reaches that way; the cut goes a share of that in from the centre
			var reach: float = -INF
			for f: Array in faces:
				var poly: PackedVector3Array = f[0]
				for v: Vector3 in poly:
					reach = maxf(reach, n2.dot(v))
			var cut: Plane = Plane(n2, reach * rng.randf_range(0.5, 0.8))
			var next: Array = _cut_hull(faces, planes, cut, 1.0)
			# keep the piece standing: a cut that takes more than a fifth of the height off is undone
			var top_y: float = _reach(next, Vector3.UP)
			if top_y < h * 0.75 or next.size() <= faces.size() or next.size() > 24:
				continue
			planes.append(cut)
			kinds.append(1.0)
			faces = next
			cuts -= 1
		# still short of 14 faces: more cuts from a generator of the piece's own, so the
		# main sequence (and every other piece of this seed) stays where it was
		var extra: RandomNumberGenerator = RandomNumberGenerator.new()
		extra.seed = seed_value * 31 + i
		var more: int = 0
		while faces.size() < 14 and more < 48:
			more += 1
			var az3: float = extra.randf_range(0.0, TAU)
			var n3: Vector3 = Vector3(cos(az3), extra.randf_range(-0.35, 0.7), sin(az3)).normalized()
			var reach3: float = -INF
			for f3: Array in faces:
				var poly3: PackedVector3Array = f3[0]
				for v3: Vector3 in poly3:
					reach3 = maxf(reach3, n3.dot(v3))
			var cut3: Plane = Plane(n3, reach3 * extra.randf_range(0.6, 0.9))
			var next3: Array = _cut_hull(faces, planes, cut3, 1.0)
			var top3: float = _reach(next3, Vector3.UP)
			if top3 < h * 0.75 or next3.size() <= faces.size():
				continue
			planes.append(cut3)
			kinds.append(1.0)
			faces = next3
		_emit_faces(b, faces, float(i))
	return _store(key, b)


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


## `count` flat plates: the way a stone floor or a slab breaks. Wide, thin and angular,
## the opposite of a wedge, so `shard_style` 1 is a different picture in grey scale.
##
## v1.1.0 (SPEC_look_1128 section 3): the prism is cut three to five more times by oblique
## planes, which bevels its rim and tips one or two of its corners - 9 to 13 faces. A plate
## used to be a flat n-gon with a vertical wall all round, and at the size the slam throws
## them that wall read as the cut edge of a sticker.
##
## UV2.y is the face kind: 0 the top, 1 a side or a cut, 2 the underside.
static func plates(count: int, seed_value: int) -> ArrayMesh:
	var key: String = "plate_%d_%d" % [count, seed_value]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		var t: float = rng.randf_range(0.05, 0.09)
		var sides: int = rng.randi_range(4, 6)
		var planes: Array[Plane] = []
		var kinds: Array[float] = []
		# the two faces of ground the plate came from: the floor the buyer was looking at
		# and the broken underside, both tipped a little so no two plates lie parallel
		var up: Vector3 = Vector3(rng.randf_range(-0.06, 0.06), 1.0,
			rng.randf_range(-0.06, 0.06)).normalized()
		planes.append(Plane(up, t))
		kinds.append(0.0)
		var dn: Vector3 = Vector3(rng.randf_range(-0.06, 0.06), -1.0,
			rng.randf_range(-0.06, 0.06)).normalized()
		planes.append(Plane(dn, t))
		kinds.append(2.0)
		for k in sides:
			var ang: float = TAU * float(k) / float(sides) + rng.randf_range(-0.2, 0.2)
			var r: float = rng.randf_range(0.36, 0.5)
			var n: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			planes.append(Plane(n, r))
			kinds.append(1.0)
		# three to five oblique cuts: nearly flat ones bevel the rim, steeper ones tip a corner
		var faces: Array = _cut_to(rng, planes, kinds, 2 + sides + rng.randi_range(3, 5),
			2 + sides + 5, Vector2(-0.8, 0.8), Vector2(0.78, 0.94), Vector3.UP, t * 0.5, 22)
		_emit_faces(b, faces, float(i))
	return _store(key, b)


## `count` stone columns: a thick five- or six-sided pillar standing on y = 0 and
## reaching y = 1, with a **flat, tilted top** and a slight waist, built the way the
## slam's slabs are. TerraluxSpikes3D stretches it with the shards shader's `tall`.
##
## It was a tapered spike with an off-centre tip until the review of 2026-10-12 (item 4):
## eight of those in a ring read as a bed of nails. A column that is as thick at the top
## as a slab is, with the same three faces (UV2.y: 0 the top, 1 a side, 2 the underside),
## reads as rock breaking through the floor, and the shards shader colours it the same
## way it colours a lifted slab - a dusty top, sunlit and shaded sides.
## v1.1.0 (SPEC_look_1128 section 3): the column tapers and is then cut five to eight times
## by oblique planes - 13 to 16 faces. The taper is a truncated one (the top is still more
## than half the width of the foot), because that review's finding stands: a ring of needles
## is a bed of nails.
static func spikes(count: int, seed_value: int) -> ArrayMesh:
	var key: String = "spike_%d_%d" % [count, seed_value]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var b: _Builder = _Builder.new()
	for i in maxi(count, 1):
		var base_r: float = rng.randf_range(0.42, 0.5)
		# The top keeps more than half the width: a tapered column, not a cone.
		var taper: float = rng.randf_range(0.55, 0.78)
		var h: float = rng.randf_range(0.92, 1.0)
		var off: Vector3 = Vector3(rng.randf_range(-0.10, 0.10), 0.0,
			rng.randf_range(-0.10, 0.10))
		var planes: Array[Plane] = []
		var kinds: Array[float] = []
		planes.append(Plane(Vector3.DOWN, 0.0))
		kinds.append(2.0)
		# the top face is flat but tipped, and shifted off the axis
		var tip: Vector3 = Vector3(rng.randf_range(-0.22, 0.22), 1.0,
			rng.randf_range(-0.22, 0.22)).normalized()
		planes.append(Plane(tip, tip.dot(Vector3(off.x, h, off.z))))
		kinds.append(0.0)
		# six sides, each leaning in toward the tapered top
		var foot: Array[Vector3] = []
		for k in 6:
			var ang: float = TAU * float(k) / 6.0 + rng.randf_range(-0.22, 0.22)
			var r: float = base_r * rng.randf_range(0.84, 1.0)
			foot.append(Vector3(cos(ang) * r, 0.0, sin(ang) * r))
		for k in 6:
			var p0: Vector3 = foot[k]
			var p1: Vector3 = foot[(k + 1) % 6]
			var t0: Vector3 = p0 * taper + off + Vector3(0.0, h, 0.0)
			var n: Vector3 = (p1 - p0).cross(t0 - p0).normalized()
			if n.dot((p0 + p1) * 0.5) < 0.0:
				n = -n
			planes.append(Plane(n, n.dot(p0)))
			kinds.append(1.0)
		var faces: Array = _cut_to(rng, planes, kinds, 8 + rng.randi_range(5, 8), 16,
			Vector2(-0.35, 0.7), Vector2(0.55, 0.85), Vector3.UP, h * 0.88, 26)
		_emit_faces(b, faces, float(i))
	return _store(key, b)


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


# ---------------------------------------------------------------- 2D

## `count` unit quads with 2D vertices, for the Node2D effects. The element index is in
## COLOR, not UV2 (see the class note).
static func quads_2d(count: int) -> ArrayMesh:
	var key: String = "quad2_%d" % count
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	b.flat = true
	for i in maxi(count, 1):
		var uv2: Vector2 = Vector2(float(i), 0.0)
		var v0: int = b.add2(Vector2(-0.5, -0.5), Vector2(0.0, 0.0), uv2)
		var v1: int = b.add2(Vector2(0.5, -0.5), Vector2(1.0, 0.0), uv2)
		var v2: int = b.add2(Vector2(0.5, 0.5), Vector2(1.0, 1.0), uv2)
		var v3: int = b.add2(Vector2(-0.5, 0.5), Vector2(0.0, 1.0), uv2)
		b.tri(v0, v1, v2)
		b.tri(v0, v2, v3)
	return _store(key, b)


## `count` 2D ribbons of `segments` segments.
static func strips_2d(count: int, segments: int) -> ArrayMesh:
	var seg: int = maxi(segments, 1)
	var key: String = "strip2_%d_%d" % [count, seg]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	b.flat = true
	for i in maxi(count, 1):
		for s in seg:
			var a0: float = float(s) / float(seg)
			var a1: float = float(s + 1) / float(seg)
			var uv2: Vector2 = Vector2(float(i), 0.0)
			var v0: int = b.add2(Vector2(-0.5, a0), Vector2(0.0, a0), uv2)
			var v1: int = b.add2(Vector2(0.5, a0), Vector2(1.0, a0), uv2)
			var v2: int = b.add2(Vector2(0.5, a1), Vector2(1.0, a1), uv2)
			var v3: int = b.add2(Vector2(-0.5, a1), Vector2(0.0, a1), uv2)
			b.tri(v0, v1, v2)
			b.tri(v0, v2, v3)
	return _store(key, b)


## A 2D disc, UV = (radius, angle), for the top-down crack and dust ring of the 2D nodes.
static func disc_2d(rings: int, segments: int) -> ArrayMesh:
	var nr: int = maxi(rings, 1)
	var ns: int = maxi(segments, 3)
	var key: String = "disc2_%d_%d" % [nr, ns]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	b.flat = true
	for r in nr:
		var r0: float = float(r) / float(nr)
		var r1: float = float(r + 1) / float(nr)
		for s in ns:
			var a0: float = TAU * float(s) / float(ns)
			var a1: float = TAU * float(s + 1) / float(ns)
			var u0: float = float(s) / float(ns)
			var u1: float = float(s + 1) / float(ns)
			var uv2: Vector2 = Vector2(0.0, 0.0)
			var p00: int = b.add2(Vector2(cos(a0) * r0, sin(a0) * r0), Vector2(r0, u0), uv2)
			var p10: int = b.add2(Vector2(cos(a1) * r0, sin(a1) * r0), Vector2(r0, u1), uv2)
			var p11: int = b.add2(Vector2(cos(a1) * r1, sin(a1) * r1), Vector2(r1, u1), uv2)
			var p01: int = b.add2(Vector2(cos(a0) * r1, sin(a0) * r1), Vector2(r1, u0), uv2)
			b.tri(p00, p10, p11)
			b.tri(p00, p11, p01)
	return _store(key, b)


## `count` copies of disc_2d in one mesh, each carrying its own element index, so a layer
## can draw one disc per live hit slot out of a single draw call (the 2D crack of
## TerraluxSlam2D: `per_hit` is 1 there, so the element index **is** the slot).
static func discs_2d(count: int, rings: int, segments: int) -> ArrayMesh:
	var n: int = maxi(count, 1)
	var nr: int = maxi(rings, 1)
	var ns: int = maxi(segments, 3)
	var key: String = "discs2_%d_%d_%d" % [n, nr, ns]
	var hit: ArrayMesh = _cached(key)
	if hit != null:
		return hit
	var b: _Builder = _Builder.new()
	b.flat = true
	for i in n:
		var uv2: Vector2 = Vector2(float(i), 0.0)
		for r in nr:
			var r0: float = float(r) / float(nr)
			var r1: float = float(r + 1) / float(nr)
			for s in ns:
				var a0: float = TAU * float(s) / float(ns)
				var a1: float = TAU * float(s + 1) / float(ns)
				var u0: float = float(s) / float(ns)
				var u1: float = float(s + 1) / float(ns)
				var p00: int = b.add2(Vector2(cos(a0) * r0, sin(a0) * r0),
					Vector2(r0, u0), uv2)
				var p10: int = b.add2(Vector2(cos(a1) * r0, sin(a1) * r0),
					Vector2(r0, u1), uv2)
				var p11: int = b.add2(Vector2(cos(a1) * r1, sin(a1) * r1),
					Vector2(r1, u1), uv2)
				var p01: int = b.add2(Vector2(cos(a0) * r1, sin(a0) * r1),
					Vector2(r1, u0), uv2)
				b.tri(p00, p10, p11)
				b.tri(p00, p11, p01)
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


## A disc or annulus in XZ, facing +Y, UV = (radius, angle). Shared by ground_disc(),
## ground_ring() and ground_discs().
static func _disc_into(b: _Builder, rings: int, segments: int, inner: float, index: float) -> void:
	for r in rings:
		var f0: float = float(r) / float(rings)
		var f1: float = float(r + 1) / float(rings)
		var r0: float = inner + (1.0 - inner) * f0
		var r1: float = inner + (1.0 - inner) * f1
		for s in segments:
			var a0: float = TAU * float(s) / float(segments)
			var a1: float = TAU * float(s + 1) / float(segments)
			var u0: float = float(s) / float(segments)
			var u1: float = float(s + 1) / float(segments)
			var uv2: Vector2 = Vector2(index, 0.0)
			var p00: int = b.add(Vector3(cos(a0) * r0, 0.0, sin(a0) * r0),
				Vector2(r0, u0), uv2, Vector3.UP)
			var p10: int = b.add(Vector3(cos(a1) * r0, 0.0, sin(a1) * r0),
				Vector2(r0, u1), uv2, Vector3.UP)
			var p11: int = b.add(Vector3(cos(a1) * r1, 0.0, sin(a1) * r1),
				Vector2(r1, u1), uv2, Vector3.UP)
			var p01: int = b.add(Vector3(cos(a0) * r1, 0.0, sin(a0) * r1),
				Vector2(r1, u0), uv2, Vector3.UP)
			b.tri(p00, p10, p11)
			b.tri(p00, p11, p01)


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
	var flat: bool = false
	var v3: PackedVector3Array = PackedVector3Array()
	var v2: PackedVector2Array = PackedVector2Array()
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

	func add2(p: Vector2, p_uv: Vector2, p_uv2: Vector2) -> int:
		v2.append(p)
		uv.append(p_uv)
		uv2.append(p_uv2)
		# canvas_item shaders have no UV2, so the index rides in COLOR as index / 255
		col.append(Color(p_uv2.x / 255.0, p_uv2.y / 255.0, 0.0, 1.0))
		return v2.size() - 1

	func tri(a: int, b: int, c: int) -> void:
		idx.append(a)
		idx.append(b)
		idx.append(c)

	func build() -> ArrayMesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		if flat:
			arrays[Mesh.ARRAY_VERTEX] = v2
			arrays[Mesh.ARRAY_COLOR] = col
		else:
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
