class_name GlyphluxMeshes
extends RefCounted
## Code-generated meshes shared by the GLYPHLUX nodes. Static functions only, no instance
## state. No textures: every element is a static mesh a vertex shader moves. The free pack
## has the two the bolt and the impact use (a camera-facing quad and the particle puffs);
## the full pack adds shells, rings, discs, motes and surface points.


## A single camera-plane quad, `size` metres, centred on the origin, facing +Z.
static func quad(size: Vector2) -> ArrayMesh:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var verts: PackedVector3Array = PackedVector3Array([
		Vector3(-hx, -hy, 0.0), Vector3(hx, -hy, 0.0), Vector3(hx, hy, 0.0), Vector3(-hx, hy, 0.0),
	])
	var normals: PackedVector3Array = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var uvs: PackedVector2Array = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	var idx: PackedInt32Array = PackedInt32Array([0, 1, 2, 0, 2, 3])
	return _build(verts, normals, uvs, idx)


## `count` camera-facing puffs for mist and smoke, all placed and moved in the vertex shader:
## every vertex sits at the origin, UV is the corner (0..1), CUSTOM0 four per-puff randoms
## (shared by the puff's 4 vertices). The MeshInstance needs a custom_aabb, since the mesh's
## own box is a point. The bolt's and the impact's sparks, motes and smoke.
static func puffs(count: int, seed: int) -> ArrayMesh:
	var n: int = maxi(count, 0)
	var verts: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var customs: PackedFloat32Array = PackedFloat32Array()
	var idx: PackedInt32Array = PackedInt32Array()
	var quad_uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for m in n:
		var r: PackedFloat32Array = PackedFloat32Array()
		for k in 4:
			r.append(_hash11(float(m) * 12.9898 + float(k) * 4.1414 + float(seed) * 78.233))
		var base: int = verts.size()
		for c in 4:
			verts.append(Vector3.ZERO)
			normals.append(Vector3.BACK)
			uvs.append(quad_uvs[c])
			customs.append_array(r)
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
	var out: ArrayMesh = ArrayMesh.new()
	if verts.is_empty():
		return out
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_CUSTOM0] = customs
	arr[Mesh.ARRAY_INDEX] = idx
	var fmt: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	return out


static func _build(verts: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var out: ArrayMesh = ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


static func _hash11(x: float) -> float:
	var p: float = fmod(x * 0.1031, 1.0)
	if p < 0.0:
		p += 1.0
	p *= p + 33.33
	p *= p + p
	return fmod(p, 1.0)
