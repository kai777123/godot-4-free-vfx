@tool
@icon("res://addons/terralux_fx/icons/surfaces.svg")
class_name TerraluxSurfaces
extends Resource
## The ground table: what each kind of floor does when something hits it, and how the
## ground under a character is worked out from the collider.
##
## `resolve()` looks, in this order:
##   1. `collider.get_meta("terralux_surface")` - the explicit way, and the only one a game
##      should rely on
##   2. the resource name of the collider's `PhysicsMaterial`
##   3. a name hint found in the collider's node name, then in its parent's name
##   4. `default_surface`
## The longest hint wins, so a floor called "WoodFloor_01" resolves to `wood_floor`, not to
## `wood_floor` by accident through "floor". Add your own ids by filling `extra_hints` and
## `overrides`; the id is a StringName, not an enum, so a new ground never needs a code
## change.
##
## **The nine grounds differ in more than colour.** That was the main complaint about the
## previous pack's material table (gun/log/step_look2_impact.md: nine materials that were
## one warm blob with different tints). Here sand does not crack at all and its dust hangs
## low and long; mud throws spatter and almost no dust but takes the deepest print; snow
## throws a high white powder; a stone floor cracks in straight joints and breaks into flat
## plates; grass has two colours and keeps its dust at ankle height; ash climbs and never
## settles. A grey-scale picture of any two of them is a different picture.

## Meta key a game sets on a body to name the ground it is.
const META_KEY: StringName = &"terralux_surface"

## Rows the shader arrays hold. Must stay equal to TX_SURFACES in
## terralux_surfaces.gdshaderinc: 9 shipped ids and 7 slots for ids a buyer adds.
const MAX_ROWS: int = 16

## The ids the pack ships a look for. The shaders get the index of the id in this array as
## `surface_id`, so the order is part of the shader contract: never reorder, only append.
const IDS: Array[StringName] = [
	&"dirt", &"grass", &"sand", &"gravel", &"stone", &"mud", &"snow", &"wood_floor",
	&"ash",
]

## Row fields, 0..1 unless said otherwise:
##   ground       colour of the ground itself: crack walls, clods and chips are tinted
##                with it, so a crack in red clay is red inside
##   dust         colour of the airborne powder
##   chips        how much solid debris comes off
##   grain        size of one piece, multiplying the node's own `debris_size`. A clod of
##                soil is five times a grain of sand
##   dust_amount  how much cloud there is
##   dust_rise    0 hangs at ankle height, 1 climbs like a column of soil
##   dust_drift   how far the ground-hugging ring crawls outward, in metres
##   dust_life    seconds the cloud lasts
##   crack        0 this ground does not crack at all (sand, snow, ash), 1 it cracks wide
##   crack_style  0 forked and organic, 1 straight and jointed (a stone floor breaks along
##                its joints, a plank along its grain), 2 a soft rim with no groove
##   crack_depth  how much darker the groove is than the ground
##   crack_life   seconds the crack stays before it fades. Soil keeps it, snow fills in
##   shard        how many rock shards stand up out of the crack
##   shard_style  0 wedge, 1 flat plate, 2 rounded clod, 3 none
##   mark_depth   how dark a footprint or a wheel track is on this ground
##   mark_life    seconds that print lasts (mud and snow keep it, stone shows nothing)
##   bounce       how much speed a piece of grit keeps when it lands. Gravel skips across
##                a floor, wet mud stops dead
##   gravity      how fast debris falls, multiplying 9.8
##   duration     seconds a one-shot on this ground lasts
const TABLE: Dictionary = {
	&"dirt": {
		"ground": Color(0.34, 0.25, 0.17), "dust": Color(0.49, 0.39, 0.27),
		"chips": 0.8, "grain": 1.0,
		"dust_amount": 1.0, "dust_rise": 0.55, "dust_drift": 1.5, "dust_life": 1.6,
		"crack": 1.0, "crack_style": 0, "crack_depth": 0.8, "crack_life": 6.0,
		"shard": 1.0, "shard_style": 0, "mark_depth": 0.5, "mark_life": 7.0,
		"bounce": 0.25, "gravity": 1.0, "duration": 2.2,
	},
	&"grass": {
		# Two colours on purpose: torn blades are far lighter and greener than the soil
		# under them, which is what tells grass from dirt with the colour taken out too -
		# the dust stays at ankle height because the sward holds it down.
		"ground": Color(0.26, 0.31, 0.16), "dust": Color(0.45, 0.42, 0.26),
		"chips": 1.0, "grain": 0.8,
		"dust_amount": 0.55, "dust_rise": 0.15, "dust_drift": 1.0, "dust_life": 1.2,
		"crack": 0.65, "crack_style": 0, "crack_depth": 0.9, "crack_life": 5.0,
		"shard": 0.7, "shard_style": 2, "mark_depth": 0.35, "mark_life": 5.0,
		"bounce": 0.1, "gravity": 1.0, "duration": 2.0,
	},
	&"sand": {
		# Sand does not crack: the hole closes behind the impact. All of its character is
		# in a low cloud that stays up twice as long as anything else.
		"ground": Color(0.72, 0.62, 0.42), "dust": Color(0.84, 0.76, 0.56),
		"chips": 0.0, "grain": 0.2,
		"dust_amount": 1.0, "dust_rise": 0.12, "dust_drift": 2.6, "dust_life": 3.2,
		"crack": 0.0, "crack_style": 2, "crack_depth": 0.2, "crack_life": 1.2,
		"shard": 0.0, "shard_style": 3, "mark_depth": 0.45, "mark_life": 9.0,
		"bounce": 0.0, "gravity": 1.1, "duration": 3.4,
	},
	&"gravel": {
		# Almost no cloud, a lot of skipping stones. The sound of this one is the picture.
		"ground": Color(0.47, 0.44, 0.40), "dust": Color(0.58, 0.55, 0.50),
		"chips": 1.0, "grain": 1.4,
		"dust_amount": 0.3, "dust_rise": 0.2, "dust_drift": 0.9, "dust_life": 0.9,
		"crack": 0.0, "crack_style": 2, "crack_depth": 0.25, "crack_life": 1.0,
		"shard": 0.5, "shard_style": 2, "mark_depth": 0.2, "mark_life": 2.5,
		"bounce": 0.55, "gravity": 1.0, "duration": 2.0,
	},
	&"stone": {
		# A stone floor fails along its joints: straight cracks, flat plates, little dust
		# and nothing left underfoot.
		"ground": Color(0.44, 0.43, 0.41), "dust": Color(0.74, 0.73, 0.70),
		"chips": 0.9, "grain": 1.2,
		"dust_amount": 0.5, "dust_rise": 0.35, "dust_drift": 1.2, "dust_life": 1.4,
		"crack": 1.0, "crack_style": 1, "crack_depth": 1.0, "crack_life": 12.0,
		"shard": 1.0, "shard_style": 1, "mark_depth": 0.0, "mark_life": 0.0,
		"bounce": 0.4, "gravity": 1.0, "duration": 2.4,
	},
	&"mud": {
		# Spatter, not dust: heavy drops that fall straight back down, and the deepest,
		# darkest, longest-lived print of the nine.
		"ground": Color(0.24, 0.18, 0.13), "dust": Color(0.30, 0.23, 0.17),
		"chips": 0.9, "grain": 1.3,
		"dust_amount": 0.22, "dust_rise": 0.08, "dust_drift": 0.5, "dust_life": 0.7,
		"crack": 0.3, "crack_style": 2, "crack_depth": 1.0, "crack_life": 4.0,
		"shard": 0.3, "shard_style": 2, "mark_depth": 1.0, "mark_life": 14.0,
		"bounce": 0.0, "gravity": 1.2, "duration": 1.8,
	},
	&"snow": {
		# A high white powder, and a print that is a hole rather than a stain: the ground
		# is the brightest of the nine, so its mark has to read as a shadow.
		"ground": Color(0.86, 0.88, 0.92), "dust": Color(0.95, 0.96, 0.99),
		"chips": 0.4, "grain": 0.5,
		"dust_amount": 0.95, "dust_rise": 0.85, "dust_drift": 1.4, "dust_life": 2.2,
		"crack": 0.0, "crack_style": 2, "crack_depth": 0.55, "crack_life": 2.0,
		"shard": 0.25, "shard_style": 1, "mark_depth": 0.9, "mark_life": 16.0,
		"bounce": 0.05, "gravity": 0.85, "duration": 2.6,
	},
	&"wood_floor": {
		# Planks split along the grain: long straight cracks, long splinters standing up,
		# and barely any cloud.
		"ground": Color(0.42, 0.29, 0.17), "dust": Color(0.62, 0.48, 0.30),
		"chips": 1.0, "grain": 1.6,
		"dust_amount": 0.35, "dust_rise": 0.3, "dust_drift": 0.8, "dust_life": 1.1,
		"crack": 0.9, "crack_style": 1, "crack_depth": 0.95, "crack_life": 10.0,
		"shard": 1.0, "shard_style": 0, "mark_depth": 0.0, "mark_life": 0.0,
		"bounce": 0.3, "gravity": 1.0, "duration": 2.0,
	},
	&"ash": {
		# The only ground whose cloud goes up and stays up. Nothing solid comes off it and
		# the print it takes is shallow, because there is nothing underneath to hold one.
		"ground": Color(0.22, 0.21, 0.20), "dust": Color(0.52, 0.50, 0.48),
		"chips": 0.15, "grain": 0.3,
		"dust_amount": 1.0, "dust_rise": 1.0, "dust_drift": 1.8, "dust_life": 3.6,
		"crack": 0.0, "crack_style": 2, "crack_depth": 0.3, "crack_life": 1.5,
		"shard": 0.0, "shard_style": 3, "mark_depth": 0.6, "mark_life": 6.0,
		"bounce": 0.0, "gravity": 0.7, "duration": 3.6,
	},
}

## Substrings looked for in a node or PhysicsMaterial name. Longest match wins.
const HINTS: Dictionary = {
	"dirt": &"dirt", "soil": &"dirt", "earth": &"dirt", "ground": &"dirt",
	"terrain": &"dirt", "field": &"dirt",
	"grass": &"grass", "lawn": &"grass", "turf": &"grass", "meadow": &"grass",
	"sand": &"sand", "dune": &"sand", "beach": &"sand", "desert": &"sand",
	"gravel": &"gravel", "pebble": &"gravel", "shingle": &"gravel", "scree": &"gravel",
	"stone": &"stone", "rock": &"stone", "concrete": &"stone", "cobble": &"stone",
	"tile": &"stone", "marble": &"stone", "asphalt": &"stone", "pavement": &"stone",
	"mud": &"mud", "swamp": &"mud", "bog": &"mud", "clay": &"mud", "puddle": &"mud",
	"snow": &"snow", "ice": &"snow", "frost": &"snow",
	"wood_floor": &"wood_floor", "woodfloor": &"wood_floor", "floorboard": &"wood_floor",
	"plank": &"wood_floor", "deck": &"wood_floor", "wood": &"wood_floor",
	"ash": &"ash", "cinder": &"ash", "soot": &"ash", "volcanic": &"ash",
}

## Ground used when nothing else matched.
@export var default_surface: StringName = &"dirt"
## Look up the collider's PhysicsMaterial name (step 2 of resolve()).
@export var use_physics_material: bool = true
## Look up the collider's node name and its parent's (step 3 of resolve()).
@export var use_node_name: bool = true
## Extra name hints, `"substring": &"surface_id"`. Merged over HINTS.
@export var extra_hints: Dictionary = {}
## Per-ground field overrides, `&"surface_id": {"dust_rise": 0.2, ...}`. Merged over TABLE,
## so a new id only has to fill the fields it changes; the rest comes from `fallback_row`.
@export var overrides: Dictionary = {}
## Row a completely unknown id falls back to.
@export var fallback_row: StringName = &"dirt"

var _hint_keys: Array = []


## One field of a row as a float. A dictionary read gives a Variant, and handing that to
## float() is exactly what the strict typed-warning check forbids, so the value goes
## through a typed variable instead - which is also the only form that stays safe when a
## buyer puts an int in a row the shaders read as a float.
static func num(row: Dictionary, key: String, fallback: float) -> float:
	if not row.has(key):
		return fallback
	var out: float = fallback
	out = row[key]
	return out


## One field of a row as a colour, the same way.
static func col(row: Dictionary, key: String, fallback: Color) -> Color:
	if not row.has(key):
		return fallback
	var out: Color = fallback
	out = row[key]
	return out


## Index of `surface` in IDS, or -1 for a user id. Shaders use this as `surface_id`.
static func index_of(surface: StringName) -> int:
	return IDS.find(surface)


## Row index `surface` gets in the shader arrays: its place in IDS, or a slot after the
## shipped ids for a user-added one. Unknown ids fall back to row 0 (`dirt`), which is also
## what `fallback_row` draws, so a typo in a ground name shows soil instead of nothing.
func index_for(surface: StringName) -> int:
	var i: int = IDS.find(surface)
	if i >= 0:
		return i
	var extra: int = 0
	for k: Variant in overrides.keys():
		if StringName(str(k)) == surface:
			var slot: int = IDS.size() + extra
			return slot if slot < MAX_ROWS else 0
		if not IDS.has(StringName(str(k))):
			extra += 1
	return 0


## The whole table as the six `vec4` arrays terralux_surfaces.gdshaderinc reads. Built once
## per material, not per hit.
func pack_rows() -> Array[PackedVector4Array]:
	var out: Array[PackedVector4Array] = []
	for i in 6:
		var arr: PackedVector4Array = PackedVector4Array()
		arr.resize(MAX_ROWS)
		out.append(arr)
	var ids: Array[StringName] = all_ids()
	for i in MAX_ROWS:
		var id: StringName = ids[i] if i < ids.size() else fallback_row
		var r: Dictionary = row(id)
		var gnd: Color = col(r, "ground", Color.WHITE)
		var dst: Color = col(r, "dust", Color.WHITE)
		out[0][i] = Vector4(gnd.r, gnd.g, gnd.b, num(r, "chips", 0.0))
		out[1][i] = Vector4(dst.r, dst.g, dst.b, num(r, "dust_amount", 0.0))
		out[2][i] = Vector4(num(r, "dust_rise", 0.5), num(r, "dust_drift", 1.0),
			num(r, "dust_life", 1.5), num(r, "grain", 1.0))
		out[3][i] = Vector4(num(r, "crack", 1.0), num(r, "crack_style", 0.0),
			num(r, "crack_depth", 0.8), num(r, "crack_life", 6.0))
		out[4][i] = Vector4(num(r, "shard", 1.0), num(r, "shard_style", 0.0),
			num(r, "mark_depth", 0.5), num(r, "mark_life", 6.0))
		out[5][i] = Vector4(num(r, "bounce", 0.2), num(r, "gravity", 1.0),
			num(r, "duration", 2.0), 0.0)
	return out


## Uploads pack_rows() to one material.
func apply_rows_to(mat: ShaderMaterial) -> void:
	var rows: Array[PackedVector4Array] = pack_rows()
	var names: Array[String] = ["tx_surf_a", "tx_surf_b", "tx_surf_c", "tx_surf_d",
		"tx_surf_e", "tx_surf_f"]
	for i in names.size():
		mat.set_shader_parameter(names[i], rows[i])


## Longest `duration` in the table, so a one-shot knows how long it lasts even when the
## next hit is on a different ground than the last one.
func longest_duration() -> float:
	var best: float = 0.5
	for id: StringName in all_ids():
		best = maxf(best, num(row(id), "duration", 2.0))
	return best


## Longest time anything this table leaves behind stays visible: the slowest crack or
## print. TerraluxTracks3D sizes its ring from this.
func longest_mark_life() -> float:
	var best: float = 1.0
	for id: StringName in all_ids():
		var r: Dictionary = row(id)
		best = maxf(best, maxf(num(r, "mark_life", 6.0), num(r, "crack_life", 6.0)))
	return best


## The full row for a ground: TABLE merged with `overrides`.
func row(surface: StringName) -> Dictionary:
	var base: Dictionary = TABLE.get(surface, TABLE[fallback_row])
	var out: Dictionary = base.duplicate()
	if overrides.has(surface):
		var ov: Dictionary = overrides[surface]
		for k: Variant in ov.keys():
			out[k] = ov[k]
	return out


func has_surface(surface: StringName) -> bool:
	return TABLE.has(surface) or overrides.has(surface)


## Every id this resource can describe, shipped plus user-added.
func all_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in IDS:
		out.append(id)
	for k: Variant in overrides.keys():
		var id: StringName = StringName(str(k))
		if not out.has(id):
			out.append(id)
	return out


## Hint substrings, longest first, so the most specific one wins.
func _keys_by_length() -> Array:
	if _hint_keys.is_empty() or not extra_hints.is_empty():
		var keys: Array = HINTS.keys()
		for k: Variant in extra_hints.keys():
			if not keys.has(k):
				keys.append(k)
		keys.sort_custom(func(a: Variant, b: Variant) -> bool:
			return str(a).length() > str(b).length())
		_hint_keys = keys
	return _hint_keys


## The ground a free-text name points at, or &"" when nothing matched.
func from_name(raw: String) -> StringName:
	var low: String = raw.to_lower()
	for k: Variant in _keys_by_length():
		if low.contains(str(k)):
			var v: Variant = extra_hints.get(k, HINTS.get(k, &""))
			return StringName(str(v))
	return &""


## The ground a collider is. `position` is accepted so a game can override this method and
## key off where on the floor the hit landed; the shipped version does not use it.
func resolve(collider: Object, _position: Vector3 = Vector3.ZERO) -> StringName:
	var node: Node = collider as Node
	if node == null:
		return default_surface
	if node.has_meta(META_KEY):
		return StringName(str(node.get_meta(META_KEY)))
	if use_physics_material:
		var pm: PhysicsMaterial = _physics_material_of(node)
		if pm != null:
			var by_pm: StringName = from_name(pm.resource_name)
			if by_pm != &"":
				return by_pm
	if use_node_name:
		var by_node: StringName = from_name(String(node.name))
		if by_node != &"":
			return by_node
		var parent: Node = node.get_parent()
		if parent != null:
			var by_parent: StringName = from_name(String(parent.name))
			if by_parent != &"":
				return by_parent
	return default_surface


static func _physics_material_of(node: Node) -> PhysicsMaterial:
	var sb: StaticBody3D = node as StaticBody3D
	if sb != null:
		return sb.physics_material_override
	var rb: RigidBody3D = node as RigidBody3D
	if rb != null:
		return rb.physics_material_override
	var sb2: StaticBody2D = node as StaticBody2D
	if sb2 != null:
		return sb2.physics_material_override
	var rb2: RigidBody2D = node as RigidBody2D
	if rb2 != null:
		return rb2.physics_material_override
	return null
