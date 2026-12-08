## An environment preset's sidecar, `preset.json` beside its glTF scene: what the preset is called,
## which of Eclipse's sky stays, the air's colours, what each glTF material is drawn as, and the part
## rows that bind the scene's named nodes to Kenbu's scenery roles, light types and drives
## (docs/ARCHITECTURE.md, "Environment presets"). `read` checks a sidecar and gives it back with its
## defaults filled in, or the reason it cannot be used.
extends RefCounted

const Drives = preload("res://game/env/presets/drives.gd")
const SightLine = preload("res://game/env/presets/sight_line.gd")

const FORMAT: int = 1
const FILE: String = "preset.json"
## The holders a part row may put its elements in, each a role of Kenbu's scenery (game/world.gd
## `part`): the centrepiece, the light types' rigs, the music's spectrum, small rings, still decor,
## the Shell: a hall's still walls and roof, which alone (dark) may close the view down the lanes
## far off, and the Portal: the still disc at the lanes' end that alone may glow in that view
## (game/env/presets/sight_line.gd).
const HOLDERS: PackedStringArray = [
	"Moon", "Fans", "Halo", "BladesLeft", "BladesRight", "Strips", "ShardsLeft", "ShardsRight", "Aurora",
	"Spectrum", "SmallRings", "Decor", "Shell", "Portal",
]
## Eclipse parts a preset may keep: its moon and halo glow, the aurora in its sky, the drifting motes.
const KEEPABLE: PackedStringArray = ["moon", "aurora", "motes"]
const KINDS: PackedStringArray = ["body", "light", "glow", "beam", "panel", "portal"]
## The portal's looks (game/env/presets/kinds/portal.gdshader `style`): a heat throat, a nebula eye,
## a light veil, warp shells.
const PORTAL_STYLES: int = 4
## How often a band of the portal's light leaves its lip: each bar or each beat.
const PORTAL_FLOWS: PackedStringArray = ["bar", "beat"]
## The most the portal's pattern twists (turns over its depth) and swirls (degrees a second).
const PORTAL_MOST_TWIST: float = 1.0
const PORTAL_MOST_SWIRL: float = 4.0
## The most a portal's corner (sight_line.gd `aperture_radius`) may be.
const PORTAL_MOST_CORNER: float = 8.0
## What a video screen hides while it stands, unless the sidecar names its own.
const SCREEN_HIDES: PackedStringArray = ["Portal"]
const LIGHT_TYPES: PackedInt32Array = [0, 1, 2, 3, 4, 6, 7, 10, 11]
## Light types every preset must show somewhere, so no light a map plays goes unseen (10 and 11
## may stay in Eclipse's sky with `keep: aurora`).
const REQUIRED_TYPES: PackedInt32Array = [0, 1, 2, 3, 4, 6, 7]
const ORDERS: PackedStringArray = ["name", "near"]
## Limits on a player's preset, which it is refused for passing.
const MOST_BYTES: int = 32 * 1024 * 1024
const MOST_PARTS: int = 64
const MOST_MATERIALS: int = 64
const MOST_DRIVES: int = 8
## A drive's keys by the kind of value each must have (game/env/presets/drives.gd `add`).
const DRIVE_NUMBERS: PackedStringArray = ["gain", "offset", "spring", "spread", "bar_accent", "max_rate"]
const DRIVE_FLAGS: PackedStringArray = ["flash", "integrate", "clamp"]
const DRIVE_TEXTS: PackedStringArray = ["channel", "source", "shape", "mirror"]


## The sidecar in `dir`, checked: {ok, problem, warnings, name, author, about, scene, preview, keep,
## atmosphere, focal_size, materials, parts, portal, screen_hides}. `scene` and `preview` are full
## paths ("" for no preview); unknown keys and drives with an unknown source are left out with a warning.
static func read(dir: String) -> Dictionary:
	var out := {"ok": false, "problem": "", "warnings": [], "dir": dir}
	var path := dir.path_join(FILE)
	if not FileAccess.file_exists(path):
		out.problem = "it has no %s" % FILE
		return out
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		out.problem = "its %s is not JSON: %s on line %d" % [FILE, json.get_error_message(), json.get_error_line()]
		return out
	var parsed: Variant = json.data
	if not parsed is Dictionary:
		out.problem = "its %s is not a JSON object" % FILE
		return out
	var raw: Dictionary = parsed
	if not _is_number(raw.get("format")) or int(raw.format) != FORMAT:
		out.problem = "its format is %s; Kenbu reads format %d" % [str(raw.get("format", "missing")), FORMAT]
		return out
	out.name = _text(raw.get("name"), dir.get_file())
	out.author = _text(raw.get("author"), "")
	out.about = _text(raw.get("about"), "")
	var scene := _text(raw.get("scene"), "scene.glb")
	if not _inside(scene) or not scene.get_extension().to_lower() in ["glb", "gltf"]:
		out.problem = "its scene \"%s\" is not a .glb or .gltf in its folder" % scene
		return out
	out.scene = dir.path_join(scene)
	if not FileAccess.file_exists(out.scene):
		out.problem = "its scene %s is missing" % scene
		return out
	var preview := _text(raw.get("preview"), "preview.png")
	out.preview = dir.path_join(preview) if _inside(preview) and FileAccess.file_exists(dir.path_join(preview)) else ""
	var keep := PackedStringArray()
	for item: Variant in raw.get("keep", []) if raw.get("keep") is Array else []:
		if str(item) in KEEPABLE:
			keep.append(str(item))
		else:
			out.warnings.append("keep \"%s\" is not one of %s" % [item, ", ".join(KEEPABLE)])
	out.keep = keep
	out.atmosphere = _atmosphere(raw.get("atmosphere", {}), out.warnings)
	out.focal_size = maxf(number(raw.get("focal_size"), 40.0, out.warnings, "focal_size"), 1.0)
	out.far_wall = maxf(number(raw.get("far_wall"), 0.0, out.warnings, "far_wall"), 0.0)
	out.attachments = _attachments(raw.get("attachments", []), out.warnings)
	out.portal = _portal(raw.get("portal", {}), out.warnings)
	var hides := PackedStringArray()
	var named: Variant = raw.get("screen_hides")
	for item: Variant in named if named is Array else Array(SCREEN_HIDES):
		if item is String and String(item) in HOLDERS and String(item) != "Shell":
			hides.append(String(item))
		else:
			out.warnings.append("screen_hides \"%s\" is not a part a screen may hide" % item)
	out.screen_hides = hides
	var materials := {}
	var raw_materials: Dictionary = raw.get("materials", {}) if raw.get("materials") is Dictionary else {}
	if raw_materials.size() > MOST_MATERIALS:
		out.problem = "it names %d materials, more than %d" % [raw_materials.size(), MOST_MATERIALS]
		return out
	for key: Variant in raw_materials:
		var spec: Dictionary = raw_materials[key] if raw_materials[key] is Dictionary else {}
		var kind := _text(spec.get("kind"), "body")
		if not kind in KINDS:
			out.warnings.append("material \"%s\": kind \"%s\" is drawn as body" % [key, kind])
			kind = "body"
		materials[String(key)] = _material(kind, spec, "material \"%s\"" % key, out.warnings)
	out.materials = materials
	var parts: Array[Dictionary] = []
	var raw_parts: Array = raw.get("parts", []) if raw.get("parts") is Array else []
	if raw_parts.is_empty():
		out.problem = "it has no parts"
		return out
	if raw_parts.size() > MOST_PARTS:
		out.problem = "it has %d part rows, more than %d" % [raw_parts.size(), MOST_PARTS]
		return out
	for r in raw_parts.size():
		var row := _part(raw_parts[r], r, keep, out.warnings)
		if row.has("problem"):
			out.problem = row.problem
			return out
		parts.append(row)
	out.parts = parts
	var missing := PackedStringArray()
	for type in REQUIRED_TYPES:
		if not _binds(parts, type):
			missing.append(str(type))
	if not missing.is_empty():
		out.problem = "no part shows light type %s" % ", ".join(missing)
		return out
	if not "aurora" in keep and not _binds(parts, 10) and not _binds(parts, 11):
		out.warnings.append("nothing shows light types 10 and 11 (keep \"aurora\" shows them in the sky)")
	out.ok = true
	return out


static func _binds(parts: Array[Dictionary], type: int) -> bool:
	for row in parts:
		if row.has("light") and type in (row.light.types as PackedInt32Array):
			return true
	return false


static func _part(raw: Variant, r: int, keep: PackedStringArray, warnings: Array) -> Dictionary:
	var where := "part row %d" % (r + 1)
	if not raw is Dictionary:
		return {"problem": "%s is not an object" % where}
	var spec: Dictionary = raw
	var row := {}
	row.nodes = _text(spec.get("nodes"), "")
	if row.nodes.is_empty():
		return {"problem": "%s names no nodes" % where}
	var holders := _text(spec.get("part"), "Decor").split("|")
	if holders.size() > 2:
		return {"problem": "%s: part \"%s\" splits more than two ways" % [where, spec.get("part")]}
	for holder in holders:
		if not holder in HOLDERS:
			return {"problem": "%s: part \"%s\" is not one of %s" % [where, holder, ", ".join(HOLDERS)]}
		if holder == "Moon" and "moon" in keep:
			return {"problem": "%s: the moon is kept, so it cannot have a Moon part" % where}
	row.holders = holders
	row.rings = spec.get("rings") is bool and bool(spec.rings)
	row.per_ring = maxi(int(number(spec.get("per_ring"), 1.0, warnings, where + " per_ring")), 1)
	if spec.get("light") is Dictionary:
		var light: Dictionary = spec.light
		var types := PackedInt32Array()
		var raw_type: Variant = light.get("type", -1)
		for item: Variant in raw_type if raw_type is Array else [raw_type]:
			if not _is_number(item) or not int(item) in LIGHT_TYPES:
				return {"problem": "%s: light type %s is not one Kenbu shows" % [where, item]}
			types.append(int(item))
		if types.is_empty() or types.size() > 2:
			return {"problem": "%s: light type takes one type or a [left, right] pair" % where}
		var order := _text(light.get("order"), "name")
		if not order in ORDERS:
			warnings.append("%s: light order \"%s\" is read as name" % [where, order])
			order = "name"
		row.light = {"types": types, "per_element": _text(light.get("ids"), "element") == "element",
			"order": order}
	var drives: Array[Dictionary] = []
	for item: Variant in spec.get("drives", []) if spec.get("drives") is Array else []:
		var drive := check_drive(item, "%s drive %d" % [where, drives.size() + 1], warnings)
		if not drive.is_empty():
			drives.append(drive)
	if drives.size() > MOST_DRIVES:
		return {"problem": "%s has %d drives, more than %d" % [where, drives.size(), MOST_DRIVES]}
	if "Shell" in holders and not drives.is_empty():
		warnings.append("%s: the Shell stands still, so its drives are left out" % where)
		drives.clear()
	if "Portal" in holders and not drives.is_empty():
		warnings.append("%s: the Portal stands still (its light moves), so its drives are left out" % where)
		drives.clear()
	row.drives = drives
	return row


## `raw` as a drive, or {} (with a warning) when its channel or source is unknown; its idle drive is
## checked the same way and left out alone when it is wrong.
static func check_drive(raw: Variant, where: String, warnings: Array) -> Dictionary:
	if not raw is Dictionary:
		warnings.append("%s is not an object" % where)
		return {}
	var drive: Dictionary = (raw as Dictionary).duplicate(true)
	for key: String in DRIVE_NUMBERS:
		if drive.has(key) and not _is_number(drive[key]):
			warnings.append("%s: %s %s is not a number, so it is left out" % [where, key, drive[key]])
			drive.erase(key)
	for key: String in DRIVE_FLAGS:
		if drive.has(key) and not drive[key] is bool:
			warnings.append("%s: %s %s is not true or false, so it is left out" % [where, key, drive[key]])
			drive.erase(key)
	for key: String in DRIVE_TEXTS:
		if drive.has(key) and not drive[key] is String:
			warnings.append("%s: %s %s is not text, so it is left out" % [where, key, drive[key]])
			drive.erase(key)
	if drive.has("ratio") and not drive.ratio is String and not _is_number(drive.ratio):
		warnings.append("%s: ratio %s is neither a number nor a name, so it is left out" % [where, drive.ratio])
		drive.erase("ratio")
	for key: String in ["axis", "range"]:
		if drive.has(key) and not _numbers(drive[key], 3 if key == "axis" else 2):
			warnings.append("%s: %s %s is not %s numbers, so it is left out" % [where, key, drive[key], "3" if key == "axis" else "2"])
			drive.erase(key)
	if not Drives.CHANNELS.has(_text(drive.get("channel"), "rotate")):
		warnings.append("%s: channel \"%s\" is unknown" % [where, drive.get("channel")])
		return {}
	if Drives.parse_source(_text(drive.get("source"), "const"))[0] < 0:
		warnings.append("%s: source \"%s\" is unknown" % [where, drive.get("source")])
		return {}
	if drive.has("idle"):
		var idle := check_drive(drive.idle, where + " idle", warnings)
		if idle.is_empty():
			drive.erase("idle")
		else:
			idle.erase("idle")
			drive.idle = idle
	return drive


static func _material(kind: String, spec: Dictionary, where: String, warnings: Array) -> Dictionary:
	var out := {"kind": kind}
	for key: String in ["gain", "rim", "spill", "taper", "billboard", "fog_end", "flow", "flow_duty", "portal_glow"]:
		if spec.has(key):
			if _is_number(spec[key]):
				out[key] = float(spec[key])
			else:
				warnings.append("%s: %s %s is not a number, so it is left out" % [where, key, spec[key]])
	for key: String in ["tone", "rim_color", "rest"]:
		if spec.get(key) is String and Color.html_is_valid(spec[key]):
			out[key] = Color.html(spec[key])
	return out


## The portal's look: {style, core and rim (the light types its colours follow), flow (bands leave
## its lip each "bar" or "beat"), twist (turns), swirl (degrees a second)}, clamped.
static func _portal(raw: Variant, warnings: Array) -> Dictionary:
	var spec: Dictionary = raw if raw is Dictionary else {}
	var light: Dictionary = spec.get("light", {}) if spec.get("light") is Dictionary else {}
	var out := {"style": clampi(int(number(spec.get("style"), 0.0, warnings, "portal style")), 0, PORTAL_STYLES - 1),
		"core": 4, "rim": 1, "flow": _text(spec.get("flow"), "bar"),
		"twist": clampf(number(spec.get("twist"), 0.0, warnings, "portal twist"), -PORTAL_MOST_TWIST, PORTAL_MOST_TWIST),
		"swirl": clampf(number(spec.get("swirl"), 1.0, warnings, "portal swirl"), 0.0, PORTAL_MOST_SWIRL),
		"shape": maxi(SightLine.SHAPES.find(_text(spec.get("shape"), "round")), 0),
		"corner": clampf(number(spec.get("corner"), 0.0, warnings, "portal corner"), 0.0, PORTAL_MOST_CORNER)}
	if spec.has("shape") and not _text(spec.get("shape"), "") in SightLine.SHAPES:
		warnings.append("portal shape %s is read as round" % [spec.shape])
	for key: String in ["core", "rim"]:
		if light.has(key):
			if _is_number(light[key]) and int(light[key]) in LIGHT_TYPES:
				out[key] = int(light[key])
			else:
				warnings.append("portal light %s %s is not a type Kenbu shows" % [key, light[key]])
	if not String(out.flow) in PORTAL_FLOWS:
		warnings.append("portal flow \"%s\" is read as bar" % out.flow)
		out.flow = "bar"
	return out


## {background, zenith, haze, floor_base, floor_line: Color; fog: Vector2 (begin, end); floor (the
## shared floor is drawn, default true); floor_react (0..1, how much the floor's beat ripple and
## glow follow the music, default 0: a still floor under the lanes); clear_cone (the sky's veils
## and pulse and the motes keep out of the view down the lanes, default true)}.
static func _atmosphere(raw: Variant, warnings: Array) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for key: String in ["background", "zenith", "haze", "floor_base", "floor_line"]:
		var value: Variant = (raw as Dictionary).get(key)
		if value is String and Color.html_is_valid(value):
			out[key] = Color.html(value)
		elif value != null:
			warnings.append("atmosphere %s \"%s\" is not a colour" % [key, value])
	var air := raw as Dictionary
	out.floor = bool(air.get("floor", true)) if air.get("floor") is bool or not air.has("floor") else true
	out.floor_react = clampf(number(air.get("floor_react"), 0.0, warnings, "atmosphere floor_react"), 0.0, 1.0)
	out.clear_cone = bool(air.get("clear_cone", true)) if air.get("clear_cone", true) is bool else true
	var fog: Variant = (raw as Dictionary).get("fog")
	if _numbers(fog, 2):
		out.fog = Vector2(maxf(float(fog[0]), 0.0), maxf(float(fog[1]), float(fog[0]) + 1.0))
	elif fog != null:
		warnings.append("atmosphere fog %s is not [begin, end] in metres" % [fog])
	return out


## A path that stays inside the preset's folder.
## The fixings its maker declared, kept for tools/env_presets.gd and tests to hold the machinery
## to: each {node, point [x, y, z] in that node's space, in (another node), box [x, y, z, width,
## height, depth] in that one's space}. The game itself never reads them.
static func _attachments(raw: Variant, warnings: Array) -> Array:
	var out: Array = []
	for item: Variant in raw if raw is Array else []:
		var spec: Dictionary = item if item is Dictionary else {}
		var point: Variant = spec.get("point")
		var box: Variant = spec.get("box")
		if _text(spec.get("node"), "").is_empty() or _text(spec.get("in"), "").is_empty() \
				or not point is Array or (point as Array).size() != 3 or not box is Array or (box as Array).size() != 6:
			warnings.append("an attachment is not {node, point [3], in, box [6]}: %s" % [item])
			continue
		out.append(spec)
	return out


static func _inside(path: String) -> bool:
	return not path.is_empty() and not path.is_absolute_path() and not ".." in path.split("/") \
		and not path.begins_with("/") and not ":" in path


## `value` when it is a number, else `fallback`, with a warning saying `where` when it is not left
## out but of the wrong kind.
static func number(value: Variant, fallback: float, warnings: Array, where: String) -> float:
	if _is_number(value):
		return float(value)
	if value != null:
		warnings.append("%s %s is not a number, so it is read as %s" % [where, value, fallback])
	return fallback


static func _is_number(value: Variant) -> bool:
	return value is float or value is int


## Whether `value` is an array of `count` numbers.
static func _numbers(value: Variant, count: int) -> bool:
	if not value is Array or (value as Array).size() != count:
		return false
	for item: Variant in value:
		if not _is_number(item):
			return false
	return true


static func _text(value: Variant, fallback: String) -> String:
	return String(value) if value is String and not String(value).is_empty() else fallback
