## An environment preset built from a glTF scene and its sidecar (game/env/presets/sidecar.gd): the
## world's "Preset" node, standing in for Eclipse's scenery while it is chosen (game/world.gd
## `set_preset`). Under it is one holder per scenery role (sidecar.gd HOLDERS); game/world.gd `part`
## hands those out, so a Chroma map's commands, a platform's hide flags and a video screen act on
## the preset as they do on Eclipse.
##
## The scene's nodes that the part rows name are its elements, each moved, turned, scaled and lit
## every frame by its row's drives (game/env/presets/drives.gd) from the world's signals
## (game/env/signals.gd). Nothing of the glTF is drawn as it is: every mesh is drawn as instances of
## one MultiMesh per holder and mesh, written with one buffer a frame, and every material as one of
## Kenbu's five kinds (game/env/presets/kinds/). docs/ARCHITECTURE.md, "Environment presets".
##
## `prepare` reads a preset off the main thread; `build` makes its nodes on the main thread.
extends Node3D

const Sidecar = preload("res://game/env/presets/sidecar.gd")
const Drives = preload("res://game/env/presets/drives.gd")
const Signals = preload("res://game/env/signals.gd")
const Layers = preload("res://game/layers.gd")
const SightLine = preload("res://game/env/presets/sight_line.gd")

const KIND_SHADERS: Dictionary = {
	"body": preload("res://game/env/presets/kinds/body.gdshader"),
	"light": preload("res://game/env/presets/kinds/light.gdshader"),
	"glow": preload("res://game/env/presets/kinds/glow.gdshader"),
	"beam": preload("res://game/env/presets/kinds/beam.gdshader"),
	"panel": preload("res://game/env/presets/kinds/panel.gdshader"),
	"portal": preload("res://game/env/presets/kinds/portal.gdshader"),
}
## GLTFDocument flag: no mesh compression on import (content/loader.gd), so meshes keep exact
## vertex colours.
const GLTF_NO_COMPRESSION: int = 64
## Limits on a player's preset (sidecar.gd has those on its sidecar).
const MOST_NODES: int = 2000
const MOST_TRIANGLES: int = 200000
const MOST_DRAWS: int = 48
const MOST_ELEMENTS: int = 4096
## How deep a player's preset folder is looked into, and how many files and folders it may hold.
const MOST_FOLDER_DEPTH: int = 8
const MOST_FOLDER_FILES: int = 4096
## Most triangle tests the sight-line check of a player's preset makes before it judges the rest
## of its parts by their bounds alone (game/env/presets/sight_line.gd `audit`).
const MOST_SIGHT_TESTS: int = 600000
## The part draws a hall's far wall, which a video screen standing past it takes away.
const FAR_WALL_PREFIX: String = "FarWall"
## Drawn instances move with their elements, so their bounds are not their meshes': never cull them
## (as game/world.gd `_add_multimesh`).
const UNCULLED := AABB(Vector3(-600.0, -200.0, -600.0), Vector3(1200.0, 900.0, 1200.0))
## Per instance: the transform's 12 floats, a white colour, then the custom light. The colour is
## never read: without it the Compatibility renderer garbles the mesh's vertex colour (COLOR)
## where a MultiMesh carries custom data alone (Godot 4.7 GLES3).
const FLOATS_PER_INSTANCE: int = 20
const CUSTOM_AT: int = 16

## The portal's feed (`_feed_portal`): every value its shader reads, eased so that none steps. Its
## level rests at PORTAL_IDLE in the menus and in a song follows its core light between
## PORTAL_LEAST (lights off) and 1, at most PORTAL_LEVEL_RATE a second; the bass swells it by up to
## PORTAL_BREATH (PORTAL_BREATH_SOFT with reduce_flashing), quickly outside the view and at most
## PORTAL_BREATH_RATE a second inside it; its colours follow its lights' over PORTAL_COLOR_TIME
## seconds (twice that with reduce_flashing); a band of light leaves its
## lip each bar or beat in a song, locked to the beat but never more than PORTAL_MOST_FLOW a second
## (the period doubles), and PORTAL_IDLE_FLOW a second in the menus. With these and the shader's own
## limits (sight_line.gd) its light in the view changes by at most sight_line.gd RATE a second.
const PORTAL_IDLE: float = 0.7
const PORTAL_LEAST: float = 0.5
const PORTAL_LEVEL_RATE: float = 0.2
const PORTAL_BREATH: float = 0.2
const PORTAL_BREATH_SOFT: float = 0.067
const PORTAL_BREATH_RATE: float = 0.3
const PORTAL_ATTACK: float = 0.15
const PORTAL_RELEASE: float = 0.5
const PORTAL_COLOR_TIME: float = 0.6
const PORTAL_IDLE_FLOW: float = 0.25
const PORTAL_MOST_FLOW: float = 1.0
const PORTAL_IDLE_SWIRL: float = 0.5
const PORTAL_SOFT_SWIRL: float = 2.0
## The rim's flash on its light's events, outside the view only: rising over PORTAL_FLASH_ATTACK
## seconds (PORTAL_FLASH_SOFT with reduce_flashing) and fading over PORTAL_FLASH_FADE.
const PORTAL_FLASH_ATTACK: float = 0.05
const PORTAL_FLASH_SOFT: float = 0.3
const PORTAL_FLASH_FADE: float = 0.3
## How much of the portal's light falls on a body material with `portal_glow` 1, and how far it
## reaches against the portal's radius.
const PORTAL_SPILL: float = 0.2
const PORTAL_REACH: float = 1.8
## The least light a light material with `portal_glow` 1 shows, as a share of the portal's level:
## the frames round the portal stay lit by it when the map's lights go dark.
const PORTAL_FLOOR: float = 0.35
## Beats a dash runs along a light's `flow` line in the menus, a second.
const FLOW_IDLE: float = 1.0
## The glow at the turned lanes' end (kinds/lane_end.gdshaderinc): each portal style's own hue
## (kinds/portal.gdshader, its bright one), at LANE_GLOW_SHARE of LANE_GLOW_CAP (dimmed as the cap
## where notes appear is for dark note colours) and never past LANE_GLOW_ROOM of it with the haze it
## adds to, paled LANE_GLOW_PALE towards white as the portal is where notes appear (sight_line.gd
## NOTES_SATURATION); none without a portal. It is a soft stand-in round the whole turned view, not
## the portal's throat, so it keeps the faint cap it was shaped for rather than the throat's.
const LANE_GLOW_HUES: Array[Color] = [Color(1.0, 0.0, 0.3), Color(0.48, 0.0, 1.0), Color(1.0, 0.03, 0.4),
	Color(0.3, 0.06, 1.0)]
const LANE_GLOW_CAP: float = 0.03
const LANE_GLOW_SHARE: float = 0.6
const LANE_GLOW_PALE: float = 0.5
const LANE_GLOW_ROOM: float = 0.9

var id: String = ""
var title: String = ""
## Kept Eclipse parts (sidecar.gd KEEPABLE) and the air's colours (sidecar.gd `_atmosphere`).
var keep: PackedStringArray = PackedStringArray()
var atmosphere: Dictionary = {}
var warnings: PackedStringArray = PackedStringArray()
## How many of a player's preset's parts are hidden for reaching into the view down the lanes or
## the space kept clear (game/env/presets/sight_line.gd).
var hidden_parts: int = 0
## The depth of its hall's far wall in metres, 0 for none (sidecar.gd `far_wall`).
var far_wall: float = 0.0

var _focal_size: float = 40.0
var _holders: Dictionary = {}
var _drives: Drives = Drives.new()
var _wants_bands: bool = false
var _rings: int = 0

## Per element, parents before children.
var _parent: PackedInt32Array = PackedInt32Array()
var _rest: Array[Transform3D] = []
var _pose: Array[Transform3D] = []
var _row: PackedInt32Array = PackedInt32Array()
var _index: PackedInt32Array = PackedInt32Array()
var _side: PackedFloat32Array = PackedFloat32Array()
var _ring: PackedInt32Array = PackedInt32Array()
var _light_type: PackedInt32Array = PackedInt32Array()
var _light_k: PackedInt32Array = PackedInt32Array()
var _light_n: PackedInt32Array = PackedInt32Array()
var _live: PackedByteArray = PackedByteArray()
## Per element, the light it gives off: linear, its colour times its brightness.
var _glow: PackedColorArray = PackedColorArray()
## Per part row: its element count and its drives.
var _row_count: PackedInt32Array = PackedInt32Array()
var _row_drives: Array[PackedInt32Array] = []
## Per draw (a MultiMesh): its instances' elements (-1 still) and offsets from them, its buffer.
var _draw_rid: Array[RID] = []
var _draw_elements: Array[PackedInt32Array] = []
var _draw_offsets: Array[Array] = []
var _draw_buffers: Array[PackedFloat32Array] = []
var _draw_meshes: Array[Mesh] = []
var _draw_holders: Array[StringName] = []
var _live_draws: PackedInt32Array = PackedInt32Array()
var _spare: PackedFloat32Array = PackedFloat32Array()
var _triangles: int = 0
var _draws: int = 0
var _additive: int = 0

## The portal's materials, the light materials with dashes flowing (`flow`), the body materials its
## light falls on and how much (`portal_glow`).
var _portal_materials: Array[ShaderMaterial] = []
var _flow_materials: Array[ShaderMaterial] = []
var _glow_materials: Array[ShaderMaterial] = []
## Every material its draws use, and the lanes' turn last written on them (`_turn_lanes`).
var _all_materials: Array[ShaderMaterial] = []
var _lane_turn: float = 0.0
var _glow_weights: PackedFloat32Array = PackedFloat32Array()
## The sidecar's portal block (sidecar.gd `_portal`) and what the feed last gave its shader.
var _portal: Dictionary = {}
var _portal_level: float = PORTAL_IDLE
var _portal_breath: float = 0.0
var _portal_swell: float = 0.0
var _portal_core: Color = Color(0.0, 0.0, 0.0)
var _portal_rim: Color = Color(0.0, 0.0, 0.0)
var _portal_flash: float = 0.0
var _portal_rim_level: float = 0.0
var _portal_flow: float = 0.0
var _portal_flow_rate: float = PORTAL_IDLE_FLOW
var _portal_swirl: float = 0.0
var _portal_swirl_rate: float = 0.0
var _portal_beats: float = 0.0
var _portal_primed: bool = false
var _note_luminance: float = 1.0
## The linear luminance of the world's haze (`set_air`), which the turned lanes' glow adds to.
var _haze_luminance: float = 0.0
## What a video screen hides while it stands (sidecar.gd `screen_hides`).
var screen_hides: PackedStringArray = PackedStringArray()


## Reads the preset in `dir` (its sidecar and glTF scene) and works out its elements and draws, off
## the main thread: {ok, problem, sidecar, nodes, rows, layout, sight, ...} for `build`. `user`
## holds a player's preset to the limits.
## `audit` checks its sight line and keep-out spaces (game/env/presets/sight_line.gd): what reaches in
## is hidden with a warning; Kenbu's own are checked by their generator and tests instead.
static func prepare(dir: String, user: bool, audit: bool = user) -> Dictionary:
	var out := {"ok": false, "problem": "", "dir": dir}
	if user and _folder_bytes(dir) > Sidecar.MOST_BYTES:
		out.problem = "its folder holds more than %d MiB" % (Sidecar.MOST_BYTES / 1048576)
		return out
	var sidecar := Sidecar.read(dir)
	out.sidecar = sidecar
	if not sidecar.ok:
		out.problem = sidecar.problem
		return out
	if user and Sidecar.linked(dir, String(sidecar.scene).trim_prefix(dir).trim_prefix("/")):
		out.problem = "its scene is a link, which may lead out of its folder"
		return out
	if user:
		var outside := _outside_files(dir, String(sidecar.scene).trim_prefix(dir).trim_prefix("/"))
		if not outside.is_empty():
			out.problem = outside
			return out
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err := document.append_from_file(sidecar.scene, state, GLTF_NO_COMPRESSION)
	if err != OK:
		out.problem = "its scene cannot be read (%s)" % error_string(err)
		return out
	if user and state.get_materials().size() > Sidecar.MOST_MATERIALS:
		out.problem = "its scene has %d materials, more than %d" % [state.get_materials().size(), Sidecar.MOST_MATERIALS]
		return out
	var scene := document.generate_scene(state)
	if scene == null:
		out.problem = "its scene has nothing in it"
		return out
	var nodes: Array[Dictionary] = []
	_walk(scene, "", -1, Transform3D.IDENTITY, nodes)
	scene.free()
	out.nodes = nodes
	if user and nodes.size() > MOST_NODES:
		out.problem = "its scene has %d nodes, more than %d" % [nodes.size(), MOST_NODES]
		return out
	var claimed := _claim(nodes, sidecar.parts)
	if claimed.has("problem"):
		out.problem = claimed.problem
		return out
	out.rows = claimed.rows
	var elements := 0
	for row: PackedInt32Array in claimed.rows:
		elements += row.size()
	if user and elements > MOST_ELEMENTS:
		out.problem = "its parts have %d elements, more than %d" % [elements, MOST_ELEMENTS]
		return out
	out.layout = _layout(nodes, claimed.rows, sidecar.parts)
	if audit:
		var air: Dictionary = sidecar.atmosphere
		out.sight = SightLine.audit(nodes, out.layout, sidecar.materials, {"floor": bool(air.get("floor", true)),
			"haze": air.get("haze", Color(0.08, 0.09, 0.16)), "budget": MOST_SIGHT_TESTS if user else 0,
			"poses": SightLine.MOST_POSES if user else SightLine.MOST_POSES_TOOLS})
		var drawn := 0
		for n in nodes.size():
			if nodes[n].mesh != null and (out.sight.hidden as PackedByteArray)[n] == 0:
				drawn += 1
		if drawn == 0:
			out.problem = "every part of it stands in the view down the lanes"
			return out
	if user:
		var cost := _cost(nodes, out.layout, out.sight.hidden if audit else PackedByteArray())
		if cost.x > MOST_DRAWS:
			out.problem = "it draws in %d draws, more than %d" % [cost.x, MOST_DRAWS]
			return out
		if cost.y > MOST_TRIANGLES:
			out.problem = "it draws %d triangles, more than %d" % [cost.y, MOST_TRIANGLES]
			return out
	out.ok = true
	return out


## What `_make_draws` will draw, as Vector2i(draws, triangles): a draw a surface of each mesh in each
## holder, every node's triangles; nodes `hidden` (1) left out.
static func _cost(nodes: Array[Dictionary], layout: Dictionary, hidden: PackedByteArray) -> Vector2i:
	var keys := {}
	var draws := 0
	var triangles := 0
	var holder_of: PackedStringArray = layout.holder_of
	for n in nodes.size():
		var mesh: Mesh = nodes[n].mesh
		if mesh == null or (n < hidden.size() and hidden[n] == 1):
			continue
		var e: int = layout.node_element[n]
		var key := "%s/%d" % [holder_of[e] if e >= 0 else "Decor", mesh.get_instance_id()]
		if not keys.has(key):
			keys[key] = true
			draws += mesh.get_surface_count()
		for s in mesh.get_surface_count():
			triangles += mesh.surface_get_array_index_len(s) / 3 if mesh.surface_get_array_index_len(s) > 0 \
				else mesh.surface_get_array_len(s) / 3
	return Vector2i(draws, triangles)


## Why a player's scene at `scene` (inside `dir`) may not be read, or "": a .gltf names its buffers
## and images by URI, and GLTFDocument follows any of them, out of the folder too, so each must be
## a data: URI or a file inside the folder reached through no link (it then counts in the folder's
## bytes).
static func _outside_files(dir: String, scene: String) -> String:
	if scene.get_extension().to_lower() != "gltf":
		return ""
	var text := FileAccess.get_file_as_string(dir.path_join(scene))
	var json: Variant = JSON.parse_string(text)
	if not json is Dictionary:
		return "its scene is not glTF JSON"
	for list: String in ["buffers", "images"]:
		var items: Variant = (json as Dictionary).get(list, [])
		if not items is Array:
			continue
		for item: Variant in items:
			if not item is Dictionary or not (item as Dictionary).has("uri"):
				continue
			var uri := String((item as Dictionary).uri)
			if uri.begins_with("data:"):
				continue
			var path := scene.get_base_dir().path_join(uri.uri_decode()).simplify_path()
			if not Sidecar._inside(path) or not FileAccess.file_exists(dir.path_join(path)) or Sidecar.linked(dir, path):
				return "its scene reads %s, which is not a file inside its folder" % uri
	return ""


## Every element's place in the preset, worked out from its nodes and part rows without making a
## node, so the sight-line check can read it off the main thread: {element_node, holder_of, parent,
## rest, row, index, side, ring, node_element (per node, the element it rides on or -1), offsets
## (per node, its place on that element or in Decor), holder_xf, row_count, row_drives, drives,
## rings, wants_bands}.
static func _layout(nodes: Array[Dictionary], rows: Array, parts: Array) -> Dictionary:
	var element_of := PackedInt32Array()
	element_of.resize(nodes.size())
	element_of.fill(-1)
	var order := PackedInt32Array()
	var place_of := {}
	for r in rows.size():
		for i in (rows[r] as PackedInt32Array).size():
			order.append(rows[r][i])
			place_of[rows[r][i]] = [r, i]
	order.sort()
	var element_node := PackedInt32Array()
	var holder_of := PackedStringArray()
	var parent := PackedInt32Array()
	var rest: Array[Transform3D] = []
	var row_of := PackedInt32Array()
	var index := PackedInt32Array()
	var sides := PackedFloat32Array()
	var ring := PackedInt32Array()
	var node_element := PackedInt32Array()
	var offsets: Array[Transform3D] = []
	var holder_xf := {}
	var middle := Vector3.ZERO
	var moons := 0
	for n in order:
		element_of[n] = element_node.size()
		element_node.append(n)
		var place: Array = place_of[n]
		var row: Dictionary = parts[place[0]]
		var side := -1.0 if (nodes[n].xf as Transform3D).origin.x < 0.0 else 1.0
		var holders: PackedStringArray = row.holders
		var holder := holders[0] if holders.size() == 1 or side < 0.0 else holders[1]
		holder_of.append(holder)
		row_of.append(place[0])
		index.append(place[1])
		sides.append(side)
		ring.append(int(place[1]) / int(row.per_ring))
		if holder == "Moon":
			middle += (nodes[n].xf as Transform3D).origin
			moons += 1
	# The centrepiece's holder stands at its middle, so a Chroma map that moves and scales the moon
	# moves and scales it about itself.
	if moons > 0:
		holder_xf["Moon"] = Transform3D(Basis.IDENTITY, middle / float(moons))
	for e in element_node.size():
		var node := nodes[element_node[e]]
		var p := _element_above(nodes, element_of, int(node.parent))
		if p >= 0 and holder_of[p] != holder_of[e]:
			p = -1
		parent.append(p)
		var frame: Transform3D = nodes[element_node[p]].xf if p >= 0 \
			else holder_xf.get(holder_of[e], Transform3D.IDENTITY)
		rest.append(frame.affine_inverse() * (node.xf as Transform3D))
	for n in nodes.size():
		var e := _element_above(nodes, element_of, n)
		node_element.append(e)
		var frame: Transform3D = nodes[element_node[e]].xf if e >= 0 else Transform3D.IDENTITY
		offsets.append(frame.affine_inverse() * (nodes[n].xf as Transform3D))
	var drives := Drives.new()
	var row_count := PackedInt32Array()
	var row_drives: Array[PackedInt32Array] = []
	var rings := 0
	for r in rows.size():
		var count := (rows[r] as PackedInt32Array).size()
		row_count.append(count)
		if parts[r].rings:
			rings = maxi(rings, ceili(float(count) / float(parts[r].per_ring)))
		var list := PackedInt32Array()
		for spec: Dictionary in parts[r].drives:
			list.append(drives.add(spec, count))
		row_drives.append(list)
	var wants_bands := false
	for d in drives.count():
		if drives.source[d] in [Drives.Source.BAND, Drives.Source.BAND_SPREAD]:
			wants_bands = true
	return {"element_node": element_node, "holder_of": holder_of, "parent": parent, "rest": rest, "row": row_of,
		"index": index, "side": sides, "ring": ring, "node_element": node_element, "offsets": offsets,
		"holder_xf": holder_xf, "row_count": row_count, "row_drives": row_drives, "drives": drives, "rings": rings,
		"wants_bands": wants_bands}


static func _walk(node: Node, path: String, parent: int, frame: Transform3D, out: Array[Dictionary]) -> void:
	for child in node.get_children():
		var spatial := child as Node3D
		if spatial == null:
			continue
		var xf := frame * spatial.transform
		var child_path := String(child.name) if path.is_empty() else path + "/" + String(child.name)
		var mesh: Mesh = (child as MeshInstance3D).mesh if child is MeshInstance3D else null
		out.append({"path": child_path, "name": String(child.name), "parent": parent, "xf": xf, "mesh": mesh})
		_walk(child, child_path, out.size() - 1, xf, out)


## The nodes each part row names, in natural order of their paths; a node is the first row's that
## names it. {rows: Array of PackedInt32Array node indices} or {problem}.
static func _claim(nodes: Array[Dictionary], parts: Array) -> Dictionary:
	var taken := {}
	var rows: Array[PackedInt32Array] = []
	for r in parts.size():
		var pattern: String = parts[r].nodes
		var by_path := "/" in pattern
		var found: Array[int] = []
		for n in nodes.size():
			if taken.has(n):
				continue
			var node := nodes[n]
			if String(node.path if by_path else node.name).match(pattern):
				found.append(n)
				taken[n] = true
		if found.is_empty():
			return {"problem": "part row %d names \"%s\", which is no node of its scene" % [r + 1, pattern]}
		found.sort_custom(func(a: int, b: int) -> bool:
			return String(nodes[a].path).naturalnocasecmp_to(String(nodes[b].path)) < 0)
		rows.append(PackedInt32Array(found))
	return {"rows": rows}


## The bytes in a player's preset folder, counted no further than past Sidecar.MOST_BYTES: links are
## not followed (one to the disk's root or back up to its own folder would have the count walk the
## disk or never end), nor folders deeper than MOST_FOLDER_DEPTH, and a folder of more than
## MOST_FOLDER_FILES entries counts as too big.
static func _folder_bytes(dir: String, depth: int = 0, total: int = 0, seen: Array[int] = [0]) -> int:
	var access := DirAccess.open(dir)
	if access == null or depth > MOST_FOLDER_DEPTH:
		return total
	for file in access.get_files():
		seen[0] += 1
		if seen[0] > MOST_FOLDER_FILES:
			return Sidecar.MOST_BYTES + 1
		if access.is_link(file):
			continue
		var handle := FileAccess.open(dir.path_join(file), FileAccess.READ)
		if handle != null:
			total += handle.get_length()
		if total > Sidecar.MOST_BYTES:
			return total
	for sub in access.get_directories():
		seen[0] += 1
		if seen[0] > MOST_FOLDER_FILES:
			return Sidecar.MOST_BYTES + 1
		if not access.is_link(sub):
			total = _folder_bytes(dir.path_join(sub), depth + 1, total, seen)
		if total > Sidecar.MOST_BYTES:
			return total
	return total


## Builds the preset `prepare` read (it must be ok): its holders, elements and draws.
func build(prepared: Dictionary, preset_id: String) -> void:
	name = "Preset"
	id = preset_id
	var sidecar: Dictionary = prepared.sidecar
	title = sidecar.name
	keep = sidecar.keep
	atmosphere = sidecar.atmosphere
	far_wall = float(sidecar.get("far_wall", 0.0))
	_portal = sidecar.get("portal", {})
	screen_hides = sidecar.get("screen_hides", Sidecar.SCREEN_HIDES)
	_focal_size = sidecar.focal_size
	for text: String in sidecar.warnings:
		warnings.append(text)
	var nodes: Array[Dictionary] = prepared.nodes
	var parts: Array = sidecar.parts
	var layout: Dictionary = prepared.layout
	var hidden := PackedByteArray()
	hidden.resize(nodes.size())
	if prepared.has("sight"):
		var sight: Dictionary = prepared.sight
		hidden = sight.hidden
		for n in nodes.size():
			if hidden[n] == 1 and nodes[n].mesh != null:
				hidden_parts += 1
		var lines := SightLine.describe(sight)
		if hidden_parts > 0:
			warnings.append("%d %s hidden: %s" % [hidden_parts, "part is" if hidden_parts == 1 else "parts are",
				"; ".join(lines.slice(0, 4)) + (" and more" if lines.size() > 4 else "")])
		if bool(sight.coarse):
			warnings.append("it is large, so some parts were checked against the view by their bounds alone")
	_parent = layout.parent
	_row = layout.row
	_index = layout.index
	_side = layout.side
	_ring = layout.ring
	_row_count = layout.row_count
	_drives = layout.drives
	_rings = layout.rings
	_wants_bands = layout.wants_bands
	for list: PackedInt32Array in layout.row_drives:
		_row_drives.append(list)
	var element_node: PackedInt32Array = layout.element_node
	var holder_of: PackedStringArray = layout.holder_of
	for holder_name in Sidecar.HOLDERS:
		var holder := Node3D.new()
		holder.name = holder_name
		holder.transform = (layout.holder_xf as Dictionary).get(holder_name, Transform3D.IDENTITY)
		add_child(holder)
		_holders[StringName(holder_name)] = holder
	var count := element_node.size()
	_rest.resize(count)
	_pose.resize(count)
	_glow.resize(count)
	for e in count:
		_rest[e] = layout.rest[e]
		var p := _parent[e]
		_pose[e] = _rest[e] if p < 0 else _pose[p] * _rest[e]
	_bind_lights(nodes, element_node, parts)
	for e in count:
		var moving := not _row_drives[_row[e]].is_empty() or _light_type[e] >= 0
		var p := _parent[e]
		_live.append(1 if moving or (p >= 0 and _live[p] == 1) else 0)
	_make_draws(nodes, layout, hidden, sidecar.materials)
	_place_portal()


## Each element's light binding: per row and type, element k of n in the row's order.
func _bind_lights(nodes: Array[Dictionary], element_node: PackedInt32Array, parts: Array) -> void:
	var count := element_node.size()
	_light_type.resize(count)
	_light_type.fill(-1)
	_light_k.resize(count)
	_light_n.resize(count)
	var groups := {}
	for e in count:
		var row: Dictionary = parts[_row[e]]
		if not row.has("light"):
			continue
		var types: PackedInt32Array = row.light.types
		var type := types[0] if types.size() == 1 or _side[e] < 0.0 else types[1]
		_light_type[e] = type
		var key := "%d/%d" % [_row[e], type]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(e)
	for key: String in groups:
		var members: Array = groups[key]
		var row: Dictionary = parts[_row[members[0]]]
		if row.light.order == "near":
			members.sort_custom(func(a: int, b: int) -> bool:
				return (nodes[element_node[a]].xf as Transform3D).origin.length() \
					< (nodes[element_node[b]].xf as Transform3D).origin.length())
		for k in members.size():
			_light_k[members[k]] = k
			_light_n[members[k]] = members.size() if row.light.per_element else 0


static func _element_above(nodes: Array[Dictionary], element_of: PackedInt32Array, n: int) -> int:
	while n >= 0:
		if element_of[n] >= 0:
			return element_of[n]
		n = int(nodes[n].parent)
	return -1


## One MultiMesh per holder and mesh, its instances every node drawing that mesh in that holder,
## each riding on its nearest element (or still in the Decor holder when none is above it); nodes
## the sight-line check hid are left out.
func _make_draws(nodes: Array[Dictionary], layout: Dictionary, hidden: PackedByteArray, materials: Dictionary) -> void:
	var made := {}
	var draws := {}
	var holder_of: PackedStringArray = layout.holder_of
	for n in nodes.size():
		var mesh: Mesh = nodes[n].mesh
		if mesh == null or mesh.get_surface_count() == 0 or hidden[n] == 1:
			continue
		var e: int = layout.node_element[n]
		var holder: String = holder_of[e] if e >= 0 else "Decor"
		if not made.has(mesh):
			_dress(mesh, materials)
			made[mesh] = true
		var key := "%s/%d" % [holder, mesh.get_instance_id()]
		if not draws.has(key):
			draws[key] = [holder, mesh, [], []]
		var draw: Array = draws[key]
		(draw[2] as Array).append(e)
		(draw[3] as Array).append(layout.offsets[n])
		for s in mesh.get_surface_count():
			_triangles += mesh.surface_get_array_index_len(s) / 3 if mesh.surface_get_array_index_len(s) > 0 \
				else mesh.surface_get_array_len(s) / 3
	for key: String in draws:
		var draw: Array = draws[key]
		_add_draw(draw[0], draw[1], PackedInt32Array(draw[2]), draw[3])


func _add_draw(holder: String, mesh: Mesh, elements: PackedInt32Array, offsets: Array) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = elements.size()
	var node := MultiMeshInstance3D.new()
	node.name = String(mesh.resource_name).validate_node_name() if not mesh.resource_name.is_empty() else "Draw"
	node.multimesh = multimesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = UNCULLED
	node.layers = Layers.WORLD
	(_holders[StringName(holder)] as Node3D).add_child(node, true)
	var buffer := PackedFloat32Array()
	buffer.resize(elements.size() * FLOATS_PER_INSTANCE)
	for j in elements.size():
		for c in 4:
			buffer[j * FLOATS_PER_INSTANCE + 12 + c] = 1.0
	var k := _draw_rid.size()
	_draw_rid.append(multimesh.get_rid())
	_draw_elements.append(elements)
	_draw_offsets.append(offsets)
	_draw_buffers.append(buffer)
	_draw_meshes.append(mesh)
	_draw_holders.append(StringName(holder))
	var live := false
	for e in elements:
		live = live or (e >= 0 and _live[e] == 1)
	if live:
		_live_draws.append(k)
	_write_draw(k)
	_draws += mesh.get_surface_count()
	for s in mesh.get_surface_count():
		var material := mesh.surface_get_material(s) as ShaderMaterial
		if material == null:
			continue
		if material.shader in [KIND_SHADERS["glow"], KIND_SHADERS["beam"]]:
			_additive += 1
		if not _all_materials.has(material):
			_all_materials.append(material)
		if material.shader == KIND_SHADERS["portal"] and not _portal_materials.has(material):
			_portal_materials.append(material)
		var flow: Variant = material.get_shader_parameter(&"flow")
		if material.shader == KIND_SHADERS["light"] and flow != null and float(flow) > 0.0 \
				and not _flow_materials.has(material):
			_flow_materials.append(material)
		var spill: Variant = material.get_meta(&"portal_glow", 0.0)
		if material.shader in [KIND_SHADERS["body"], KIND_SHADERS["light"]] and float(spill) > 0.0 \
				and not _glow_materials.has(material):
			_glow_materials.append(material)
			_glow_weights.append(float(spill) * (PORTAL_FLOOR / PORTAL_SPILL if material.shader == KIND_SHADERS["light"] else 1.0))


## Writes sight_line.gd's limits on every portal material, whatever its sidecar said, and the
## portal's place (the pivot of what its Portal holder draws, and how far that reaches from it each
## way: its hole's size) on it and on the bodies its light falls on.
func _place_portal() -> void:
	if _portal_materials.is_empty():
		return
	var bounds := AABB()
	var pivot := Vector3.ZERO
	var first := true
	for k in _draw_rid.size():
		if _draw_holders[k] != &"Portal" or not _draws_portal(k):
			continue
		for j in _draw_elements[k].size():
			var place := draw_place(k, j)
			var box := place * _draw_meshes[k].get_aabb()
			if first:
				pivot = place.origin
			bounds = box if first else bounds.merge(box)
			first = false
	var centre := Vector3(pivot.x, pivot.y, bounds.get_center().z)
	var aperture := Vector4(maxf(absf(bounds.position.x - centre.x), absf(bounds.end.x - centre.x)),
		bounds.end.y - centre.y, centre.y - bounds.position.y, float(_portal.get("corner", 0.0)))
	for material in _portal_materials:
		portal_limits(material)
		material.set_shader_parameter(&"style", int(_portal.get("style", 0)))
		material.set_shader_parameter(&"shape", int(_portal.get("shape", 0)))
		material.set_shader_parameter(&"twist", float(_portal.get("twist", 0.0)))
		material.set_shader_parameter(&"centre", centre)
		material.set_shader_parameter(&"aperture", aperture)
	var reach := maxf(aperture.x, maxf(aperture.y, aperture.z))
	for material in _glow_materials:
		material.set_shader_parameter(&"glow_centre", centre)
		material.set_shader_parameter(&"glow_reach", reach * PORTAL_REACH)


## Whether draw `k` draws the portal's disc: the Portal holder also holds its lip's lights.
func _draws_portal(k: int) -> bool:
	var mesh := _draw_meshes[k]
	for s in mesh.get_surface_count():
		var material := mesh.surface_get_material(s) as ShaderMaterial
		if material != null and material.shader == KIND_SHADERS["portal"]:
			return true
	return false


## Sets the limits the portal shader holds its light in the view to (sight_line.gd) on `material`.
static func portal_limits(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"cap_s", SightLine.CAP_S)
	material.set_shader_parameter(&"cap_s_rest", SightLine.CAP_S)
	material.set_shader_parameter(&"cap_n", SightLine.CAP_N)
	material.set_shader_parameter(&"cap_g", SightLine.CAP_G)
	material.set_shader_parameter(&"cap_out", SightLine.CAP_OUT)
	material.set_shader_parameter(&"wavelength", SightLine.WAVELENGTH)
	material.set_shader_parameter(&"speed", SightLine.SPEED)
	material.set_shader_parameter(&"pattern_share", SightLine.PATTERN_SHARE)
	material.set_shader_parameter(&"streak_clear", SightLine.STREAK_CLEAR)
	material.set_shader_parameter(&"rate", SightLine.RATE)
	material.set_shader_parameter(&"gradient", SightLine.GRADIENT)
	material.set_shader_parameter(&"saturation_near", SightLine.NOTES_SATURATION)
	material.set_shader_parameter(&"saturation_far", SightLine.NOTES_SATURATION_FAR)
	material.set_shader_parameter(&"hue_near", SightLine.NOTE_HUE_NEAR)
	material.set_shader_parameter(&"hue_far", SightLine.NOTE_HUE_FAR)
	material.set_shader_parameter(&"eye", SightLine.EYE)
	material.set_shader_parameter(&"apex", SightLine.APEX)
	material.set_shader_parameter(&"guard", Vector3(SightLine.SIDE, SightLine.UP, SightLine.DOWN))
	material.set_shader_parameter(&"view", Vector3(SightLine.YAW, SightLine.PITCH_UP, SightLine.PITCH_DOWN))
	material.set_shader_parameter(&"spawn", Vector3(SightLine.SPAWN_YAW, SightLine.SPAWN_UP, SightLine.SPAWN_DOWN))


## The note colours' luminance (linear, the darker of the two), which dims the portal where notes
## appear (sight_line.gd NOTE_SHARE).
func set_note_luminance(luminance: float) -> void:
	_note_luminance = luminance
	var cap := minf(SightLine.CAP_S, SightLine.NOTE_SHARE * luminance)
	for material in _portal_materials:
		material.set_shader_parameter(&"cap_s", cap)


## The note colours (as shown), whose hues the portal keeps its colour from where notes appear
## (sight_line.gd `notes_saturation`).
func set_note_colours(colours: PackedColorArray) -> void:
	for material in _portal_materials:
		for k in 2:
			var linear := colours[k].srgb_to_linear()
			material.set_shader_parameter(&"note_a" if k == 0 else &"note_b", Vector3(linear.r, linear.g, linear.b))


func has_portal() -> bool:
	return not _portal_materials.is_empty()


## What the feed last gave the portal's shader, for tests: {level, breath, breath_fast, core, rim,
## flash, flow_phase, flow_rate, swirl_phase, swirl_rate}.
func portal_state(out: Dictionary) -> void:
	out.level = _portal_level
	out.breath = _portal_breath
	out.breath_fast = _portal_swell
	out.core = _portal_core
	out.rim = _portal_rim
	out.flash = _portal_flash
	out.flow_phase = _portal_flow
	out.flow_rate = _portal_flow_rate
	out.swirl_phase = _portal_swirl
	out.swirl_rate = _portal_swirl_rate


## Draws each of `mesh`'s surfaces as the kind its material is named for in the sidecar.
func _dress(mesh: Mesh, materials: Dictionary) -> void:
	var array_mesh := mesh as ArrayMesh
	for s in mesh.get_surface_count():
		var source := mesh.surface_get_material(s)
		var material_name := String(source.resource_name) if source != null else ""
		var spec: Dictionary = materials.get(material_name, {})
		if spec.is_empty():
			if not warnings.has("material \"%s\" is drawn as body" % material_name):
				warnings.append("material \"%s\" is drawn as body" % material_name)
			spec = {"kind": "body"}
		if array_mesh != null:
			array_mesh.surface_set_material(s, kind_material(spec))


## A material of kind `spec.kind` with the sidecar's settings, one per spec (sidecar.gd `_material`).
static func kind_material(spec: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = KIND_SHADERS.get(String(spec.get("kind", "body")), KIND_SHADERS["body"])
	for key: String in spec:
		if key == "portal_glow":
			material.set_meta(&"portal_glow", spec[key])
		elif key != "kind":
			material.set_shader_parameter(StringName(key), spec[key])
	return material


## The holder of scenery role `part_name` (sidecar.gd HOLDERS), null when the preset keeps Eclipse's.
func holder(part_name: StringName) -> Node3D:
	if part_name == &"Moon" and keep.has("moon"):
		return null
	return _holders.get(part_name) as Node3D


## Whether the preset keeps Eclipse's part `part_name` (Moon, Motes) or its sky's aurora (Aurora).
func keeps(part_name: StringName) -> bool:
	match part_name:
		&"Moon", &"Halo":
			return keep.has("moon") and part_name == &"Moon"
		&"Motes":
			return keep.has("motes")
		&"Aurora":
			return keep.has("aurora")
	return false


## Takes the hall's far wall away while a video screen stands at or past it, and puts it back.
func hide_far_wall(hide: bool) -> void:
	var shell := _holders.get(&"Shell") as Node3D
	if shell == null:
		return
	for child in shell.get_children():
		if String(child.name).begins_with(FAR_WALL_PREFIX):
			(child as Node3D).visible = not hide


## The draws, for tests and tools: how many, the mesh of draw `k`, its instances and the place of
## instance `j` in the preset's space as last advanced.
func draw_count() -> int:
	return _draw_rid.size()


func draw_mesh(k: int) -> Mesh:
	return _draw_meshes[k]


func draw_size(k: int) -> int:
	return _draw_elements[k].size()


func draw_holder(k: int) -> StringName:
	return _draw_holders[k]


func draw_place(k: int, j: int) -> Transform3D:
	var e := _draw_elements[k][j]
	var offset: Transform3D = _draw_offsets[k][j]
	var holder_xf := (_holders[_draw_holders[k]] as Node3D).transform
	return holder_xf * (_pose[e] * offset if e >= 0 else offset)


func focal_size() -> float:
	return _focal_size


## How many rings the preset turns and spreads with the map's ring events (types 8 and 9).
func rings() -> int:
	return _rings


## Whether any drive follows the music's narrow bands (game/env/spectrum.gd `with_bands`).
func wants_bands() -> bool:
	return _wants_bands


func element_count() -> int:
	return _parent.size()


## Element `e`'s pose in its holder's space and the light it gives off, as last advanced.
func element_pose(e: int) -> Transform3D:
	return _pose[e]


func element_light(e: int) -> Color:
	return _glow[e]


## The scene name of element `e`'s row and its place there, for tests and tools: [row, index].
func element_place(e: int) -> PackedInt32Array:
	return PackedInt32Array([_row[e], _index[e]])


func element_light_type(e: int) -> int:
	return _light_type[e]


## The cost of drawing the preset: {draws (surfaces drawn), additive, triangles, elements, live}.
func cost() -> Dictionary:
	var live := 0
	for flag in _live:
		live += flag
	return {"draws": _draws, "additive": _additive, "triangles": _triangles, "elements": _parent.size(),
		"live": live}


## Holds every drive at `t` of its range, -1 to let them go (drives.gd `force`); for tools.
func force(t: float) -> void:
	_drives.force(t)


## Starts the machinery over from rest, as at a song's start.
func rewind() -> void:
	_drives.rewind()
	_portal_beats = 0.0


## Moves and lights every element for `signals`, `step` seconds after the last frame, and writes the
## draws that changed.
func advance(signals: Signals, step: float) -> void:
	for e in _parent.size():
		if _live[e] == 0:
			continue
		var row := _row[e]
		var light := Color(0.0, 0.0, 0.0, 0.0)
		var type := _light_type[e]
		if type >= 0:
			light = signals.light(type, _light_k[e], _light_n[e])
		var level := light.a
		var shift := Vector3.ZERO
		var turn := Basis.IDENTITY
		var size := Vector3.ONE
		var bright := 1.0
		var drives := _row_drives[row]
		for d in drives:
			var v := _drives.value(d, _index[e], _row_count[row], _side[e], level, _ring[e], signals, step)
			match _drives.channel[d]:
				Drives.Channel.ROTATE:
					turn = turn * Basis(_drives.axis[d], deg_to_rad(v))
				Drives.Channel.TRANSLATE:
					shift += _drives.axis[d] * v
				Drives.Channel.SCALE:
					var along := _drives.axis[d]
					size *= Vector3(v, v, v) if along == Vector3.ZERO else Vector3.ONE + along * (v - 1.0)
				Drives.Channel.LIGHT:
					bright *= maxf(v, 0.0)
				Drives.Channel.VISIBLE:
					if v < 0.5:
						size = Vector3(0.0001, 0.0001, 0.0001)
		var local := _rest[e] * Transform3D(turn * Basis.from_scale(size), shift)
		var p := _parent[e]
		_pose[e] = local if p < 0 else _pose[p] * local
		if type >= 0:
			var linear := Color(light.r, light.g, light.b).srgb_to_linear()
			var amount := level * bright
			_glow[e] = Color(linear.r * amount, linear.g * amount, linear.b * amount, 1.0)
	for k in _live_draws:
		_write_draw(k)
	if not is_equal_approx(signals.lane_turn, _lane_turn):
		_turn_lanes(signals.lane_turn)
	if not _portal_materials.is_empty():
		_feed_portal(signals, step)
	if not _flow_materials.is_empty():
		var phase := lerpf(signals.clock * FLOW_IDLE, signals.beats, signals.cross) if signals.has_tempo \
			else signals.clock * FLOW_IDLE
		for material in _flow_materials:
			material.set_shader_parameter(&"flow_phase", phase)


## Turns the view down the lanes the preset keeps clear with the lanes, `turn` radians: what stands
## in the turned view fades into the haze (kinds/kind.gdshaderinc `kind_lane`) and the portal holds
## its caps there. Kenbu's presets keep the straight view by their build, so 0 changes nothing.
func _turn_lanes(turn: float) -> void:
	_lane_turn = turn
	var glow := lane_glow()
	for material in _all_materials:
		material.set_shader_parameter(&"lane_turn", turn)
		material.set_shader_parameter(&"lane_mask", 0.0 if turn == 0.0 else 1.0)
		material.set_shader_parameter(&"lane_glow", glow)


## The world's air (game/world.gd `_apply_atmosphere`): its depth fog's begin and end in metres and
## its haze and zenith (sRGB), which the kinds fog themselves with and fade into where the lanes turn.
func set_air(fog: Vector2, haze: Color, zenith: Color) -> void:
	var low := haze.srgb_to_linear()
	var high := zenith.srgb_to_linear()
	_haze_luminance = low.r * 0.2126 + low.g * 0.7152 + low.b * 0.0722
	var glow := lane_glow()
	for material in _all_materials:
		material.set_shader_parameter(&"air_fog", fog)
		material.set_shader_parameter(&"lane_haze", Vector3(low.r, low.g, low.b))
		material.set_shader_parameter(&"lane_zenith", Vector3(high.r, high.g, high.b))
		material.set_shader_parameter(&"lane_glow", glow)


## The linear light at the heart of the glow the turned lanes' end shows (kinds/lane_end.gdshaderinc):
## the portal's hue under the cap where notes appear, which dims with dark note colours and leaves
## room for the haze.
func lane_glow() -> Vector3:
	if _portal_materials.is_empty():
		return Vector3.ZERO
	var hue: Color = LANE_GLOW_HUES[clampi(int(_portal.get("style", 0)), 0, LANE_GLOW_HUES.size() - 1)].lerp(Color.WHITE, LANE_GLOW_PALE)
	var luminance := hue.r * 0.2126 + hue.g * 0.7152 + hue.b * 0.0722
	var cap := LANE_GLOW_CAP * minf(1.0, SightLine.NOTE_SHARE * _note_luminance / SightLine.CAP_S)
	var level := minf(LANE_GLOW_SHARE * cap, maxf(LANE_GLOW_ROOM * LANE_GLOW_CAP - _haze_luminance, 0.0)) / luminance
	return Vector3(hue.r * level, hue.g * level, hue.b * level)


## Eases every value the portal shader reads towards what the lights and the music ask of it, within
## the limits above, and writes them.
func _feed_portal(signals: Signals, step: float) -> void:
	var soft := signals.soft
	var cross := signals.cross
	var core_light := signals.light(int(_portal.get("core", 4)), 0, 0)
	var rim_light := signals.light(int(_portal.get("rim", 1)), 0, 0)
	var core_target := _hue(core_light, _portal_core)
	var rim_target := _hue(rim_light, _portal_rim)
	var level := lerpf(PORTAL_IDLE, lerpf(PORTAL_LEAST, 1.0, clampf(core_light.a, 0.0, 1.0)), cross)
	var depth := (PORTAL_BREATH_SOFT if soft else PORTAL_BREATH) * cross
	var swell := clampf(signals.bass, 0.0, 1.0) * depth
	# A flash is the rim light rising above where it has lately been.
	var flash := clampf(rim_light.a - _portal_rim_level, 0.0, 1.0) * cross * signals.react
	_portal_rim_level += (rim_light.a - _portal_rim_level) * (1.0 - exp(-step / PORTAL_RELEASE))
	if not _portal_primed:
		_portal_primed = true
		_portal_core = core_target
		_portal_rim = rim_target
		_portal_level = level
	var colour_time := PORTAL_COLOR_TIME * (2.0 if soft else 1.0)
	var ease := 1.0 - exp(-step / colour_time)
	_portal_core = _ease_hue(_portal_core, core_target, ease)
	_portal_rim = _ease_hue(_portal_rim, rim_target, ease)
	_portal_level = move_toward(_portal_level, level, PORTAL_LEVEL_RATE * step)
	_portal_swell += (swell - _portal_swell) * (1.0 - exp(-step / (PORTAL_ATTACK if swell > _portal_swell else PORTAL_RELEASE)))
	_portal_breath = move_toward(_portal_breath, _portal_swell, PORTAL_BREATH_RATE * step)
	var attack := PORTAL_FLASH_SOFT if soft else PORTAL_FLASH_ATTACK
	_portal_flash += (flash - _portal_flash) * (1.0 - exp(-step / (attack if flash > _portal_flash else PORTAL_FLASH_FADE)))
	# Bands per second: the menus' slow flow, or one a bar (a beat) locked to the song's beat, the
	# period doubling until it is slow enough.
	var rate := PORTAL_IDLE_FLOW
	var beats_per_second := (signals.beats - _portal_beats) / step if step > 0.0 and signals.has_tempo else 0.0
	_portal_beats = signals.beats
	if signals.has_tempo and beats_per_second > 0.0 and beats_per_second < 20.0:
		var period := 1.0 if String(_portal.get("flow", "bar")) == "beat" else 4.0
		while beats_per_second / period > PORTAL_MOST_FLOW:
			period *= 2.0
		var song_rate := beats_per_second / period
		var behind := wrapf(signals.beats / period - _portal_flow, -0.5, 0.5)
		rate = lerpf(PORTAL_IDLE_FLOW, song_rate + clampf(behind, -0.1, 0.1), cross)
	_portal_flow_rate = rate
	_portal_flow = fposmod(_portal_flow + rate * step, 1024.0)
	var swirl := float(_portal.get("swirl", 1.0))
	var swirl_rate := lerpf(swirl * PORTAL_IDLE_SWIRL, minf(swirl * (1.0 + signals.mids),
		PORTAL_SOFT_SWIRL if soft else Sidecar.PORTAL_MOST_SWIRL), cross)
	_portal_swirl = fposmod(_portal_swirl + swirl_rate * step, 360.0)
	_portal_swirl_rate = swirl_rate
	var cap_out := SightLine.CAP_OUT_SOFT if soft else SightLine.CAP_OUT
	for material in _portal_materials:
		material.set_shader_parameter(&"level", _portal_level)
		material.set_shader_parameter(&"breath", _portal_breath)
		material.set_shader_parameter(&"breath_fast", _portal_swell)
		material.set_shader_parameter(&"core", Vector3(_portal_core.r, _portal_core.g, _portal_core.b))
		material.set_shader_parameter(&"rim", Vector3(_portal_rim.r, _portal_rim.g, _portal_rim.b))
		material.set_shader_parameter(&"rim_flash", _portal_flash)
		material.set_shader_parameter(&"flow_phase", _portal_flow)
		material.set_shader_parameter(&"flow_rate", _portal_flow_rate)
		material.set_shader_parameter(&"swirl_phase", _portal_swirl)
		material.set_shader_parameter(&"swirl_rate", swirl_rate)
		material.set_shader_parameter(&"cap_out", cap_out)
	var lit := _portal_level * (1.0 + _portal_swell) * PORTAL_SPILL
	for k in _glow_materials.size():
		# A light's floor follows the portal's level only: its bass swell would flicker the frames.
		var w := _glow_weights[k] * (_portal_level * PORTAL_SPILL if _glow_materials[k].shader == KIND_SHADERS["light"] else lit)
		_glow_materials[k].set_shader_parameter(&"glow_from", Vector3(_portal_rim.r * w, _portal_rim.g * w, _portal_rim.b * w))


## `from` moved `t` of the way to `to` round the colour wheel the short way, so a change of colour
## passes through the hues between them rather than through grey.
static func _ease_hue(from: Color, to: Color, t: float) -> Color:
	var h := from.h if from.s > 0.05 else to.h
	var turn := wrapf(to.h - h, -0.5, 0.5) if to.s > 0.05 else 0.0
	return Color.from_hsv(fposmod(h + turn * t, 1.0), lerpf(from.s, to.s, t), lerpf(from.v, to.v, t))


## The linear hue of `light` (its colour scaled to luminance 1), or `last` while it has none.
static func _hue(light: Color, last: Color) -> Color:
	var linear := Color(light.r, light.g, light.b).srgb_to_linear()
	var luminance := linear.r * 0.2126 + linear.g * 0.7152 + linear.b * 0.0722
	if luminance < 0.0001:
		return last if last.r + last.g + last.b > 0.0 else Color(1.0, 1.0, 1.0)
	return Color(linear.r / luminance, linear.g / luminance, linear.b / luminance)


func _write_draw(k: int) -> void:
	# The buffer is taken out of its array while written, so writing it never copies it.
	var buffer := _draw_buffers[k]
	_draw_buffers[k] = _spare
	var elements := _draw_elements[k]
	var offsets := _draw_offsets[k]
	for j in elements.size():
		var e := elements[j]
		var xf: Transform3D = _pose[e] * (offsets[j] as Transform3D) if e >= 0 else offsets[j]
		var glow := _glow[e] if e >= 0 else Color(0.0, 0.0, 0.0, 1.0)
		var o := j * FLOATS_PER_INSTANCE
		var b := xf.basis
		buffer[o] = b.x.x
		buffer[o + 1] = b.y.x
		buffer[o + 2] = b.z.x
		buffer[o + 3] = xf.origin.x
		buffer[o + 4] = b.x.y
		buffer[o + 5] = b.y.y
		buffer[o + 6] = b.z.y
		buffer[o + 7] = xf.origin.y
		buffer[o + 8] = b.x.z
		buffer[o + 9] = b.y.z
		buffer[o + 10] = b.z.z
		buffer[o + 11] = xf.origin.z
		buffer[o + CUSTOM_AT] = glow.r
		buffer[o + CUSTOM_AT + 1] = glow.g
		buffer[o + CUSTOM_AT + 2] = glow.b
		buffer[o + CUSTOM_AT + 3] = glow.a
	RenderingServer.multimesh_set_buffer(_draw_rid[k], buffer)
	_draw_buffers[k] = buffer
