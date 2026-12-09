## The view down the lanes, which an environment preset keeps clear (docs/ARCHITECTURE.md,
## "Environment presets"): from the player's eye looking along the runway, 18° to either side, 14°
## up and 12° down, out to the far plane, only the notes are seen coming. Scenery stands beside,
## above and behind it; a preset's dark, still hall (its Shell) may close it far off, and a hollow
## ring may frame it with its hole around the whole view. The one thing lit inside it is a preset's
## portal: the far, still disc at the lanes' end the notes seem to come out of, drawn by
## game/env/presets/kinds/portal.gdshader, whose brightness, contrast and motion inside the view are
## capped by that shader itself with the limits below.
##
## `audit` checks a preset's every drawn part over the whole range of its motion, triangle by
## triangle, against a guard a little wider than that view: its apex stands a metre behind the eye,
## so the view from any head between 1.55 and 1.85 m tall and 0.3 m to either side lies inside it.
## tools/env_presets.gd refuses to write a Kenbu preset that reaches in, tests/env_presets_test.gd
## checks Kenbu's again in play, and game/env/presets/gltf_preset.gd hides the parts of a player's
## preset that do, saying so. The parts' places come from the same drives the preset plays
## (game/env/presets/drives.gd `extent`), so a sidecar cannot move a part where this did not look.
##
## The checks run off the main thread, in tools and in tests; nothing here runs per frame.
extends RefCounted

const Drives = preload("res://game/env/presets/drives.gd")

## The view the players are promised, from the eye at EYE looking along -Z: degrees either side,
## up and down. tools/env_shot.gd `--keepout` draws it.
const EYE := Vector3(0.0, 1.7, 0.0)
const YAW: float = 18.0
const PITCH_UP: float = 14.0
const PITCH_DOWN: float = 12.0
## The guard checked: a pyramid from APEX along -Z whose sides rise SIDE, UP and DOWN metres per
## metre of depth (tan 19.5°, 15.5° and 13.5°), from NEAR to FAR metres deep.
const APEX := Vector3(0.0, 1.7, 1.0)
const SIDE: float = 0.354
const UP: float = 0.277
const DOWN: float = 0.240
const NEAR: float = 0.05
const FAR: float = 601.0
## The floor (game/world.gd GROUND_DROP): what lies under it is not seen while it is drawn.
const GROUND: float = -10.0
## The spaces kept clear of scenery whatever the view: the notes' corridor, the stand with the
## player and the menus, and the room where custom platforms stand.
const KEEP_OUT: Array[AABB] = [
	AABB(Vector3(-3.5, -1.0, -45.0), Vector3(7.0, 5.0, 46.0)),
	AABB(Vector3(-4.0, -10.5, -2.0), Vector3(8.0, 13.5, 4.5)),
	AABB(Vector3(-8.0, -3.5, -8.0), Vector3(16.0, 7.5, 16.0)),
]
## How bright a Shell surface may be where it stands in the view: linear luminance of its tone,
## shaded by its brightest vertex colour, and of its rim at its strongest, against the haze's.
const SHELL_HAZE_SHARE: float = 1.25
const SHELL_LEAST_CAP: float = 0.035
## The most poses a part is checked in, and in the tools.
const MOST_POSES: int = 512
const MOST_POSES_TOOLS: int = 4096
## A turn is sampled at least every 5°, and finer for a part so wide that 2.5° would carry its rim
## more than STEP metres; a slide or a scale every STEP metres or SCALE_STEP of its size.
const TURN_STEPS: int = 72
const MOST_TURN_STEPS: int = 720
const STEP: float = 0.75
const SCALE_STEP: float = 0.1
const MOST_STEPS: int = 96

## The portal (`audit`): only the still, portal-kind surfaces of the one part row in the Portal
## holder may stand in the view, every point of them at least PORTAL_NEAREST metres deep (notes
## appear within about 40 m, so it is always five times farther), in at most PORTAL_MOST_DRAWS
## draws of PORTAL_MOST_TRIANGLES triangles.
const PORTAL_HOLDER: String = "Portal"
const PORTAL_KIND: String = "portal"
const PORTAL_NEAREST: float = 200.0
const PORTAL_MOST_DRAWS: int = 2
const PORTAL_MOST_TRIANGLES: int = 4096
## What the portal shader lets the view show, in linear light before the linear tonemap (the
## world's glow starts at 1.0). Where notes appear (SPAWN_*: degrees either side, up and down from
## the eye), at most CAP_S and NOTE_SHARE of the darker note colour's luminance, and no more than
## NOTES_SATURATION saturated (of the 8-bit colour shown) within NOTE_HUE_NEAR degrees of a note
## colour's hue, easing to NOTES_SATURATION_FAR past NOTE_HUE_FAR (`notes_saturation`), so a note
## never sits on its own colour and the throat keeps the deep hues far from both;
## elsewhere in the promised view CAP_N and in the guard's margin CAP_G. The shader draws those caps
## as round regions about the hole rather than as these boxes (kinds/portal.gdshader), so no box
## shows in it, and lets its light rise towards CAP_OUT (CAP_OUT_SOFT with reduce_flashing) only on its
## lip and the band just inside it, outside the guard. The caps are high enough for the throat to
## read as light (any hue at the level of a dim room turns to mud); the notes stand out from it by
## being about twice as bright, by a hue a wide turn of the wheel from its own, and by moving
## against its stillness. RATE and GRADIENT
## grow with the caps but less than they do, so it is calmer for its light than it was dim.
const CAP_S: float = 0.150
const NOTE_SHARE: float = 0.47
const CAP_N: float = 0.260
const CAP_G: float = 0.340
const CAP_OUT: float = 0.60
const CAP_OUT_SOFT: float = 0.35
const SPAWN_YAW: float = 8.0
const SPAWN_UP: float = 5.0
const SPAWN_DOWN: float = 9.0
const NOTES_SATURATION: float = 0.5
const NOTES_SATURATION_FAR: float = 0.85
const NOTE_HUE_NEAR: float = 30.0
const NOTE_HUE_FAR: float = 55.0
## Inside the promised view: no pattern finer than WAVELENGTH degrees, none moving faster than
## SPEED degrees a second, none above PATTERN_SHARE of the level there, radial streaks gone within
## STREAK_CLEAR degrees of the portal's axis; brightness changing by at most RATE a second and
## GRADIENT a degree anywhere.
const WAVELENGTH: float = 4.0
const SPEED: float = 4.0
const PATTERN_SHARE: float = 0.25
const STREAK_CLEAR: float = 7.0
const RATE: float = 0.10
const GRADIENT: float = 0.035

## The shapes a portal's hole may have (the sidecar's portal `shape`, `aperture_radius`): an ellipse,
## an octagon (a rectangle with its corners cut), a lancet (a pointed arch over straight sides) and a
## squircle.
const SHAPES: PackedStringArray = ["round", "octagon", "lancet", "squircle"]

const LANE_VIEW: String = "the view down the lanes"
const KEPT_CLEAR: String = "the space kept clear around the player and the notes"


## How saturated the colour `shown` (8-bit, as shown) may be where notes appear, against the note
## colours `notes`: NOTES_SATURATION as near its hue as a note colour's, NOTES_SATURATION_FAR a wide
## turn of the wheel from both (a grey note colour has no hue to keep from). The portal shader
## holds its colour the same way.
static func notes_saturation(shown: Color, notes: PackedColorArray) -> float:
	var near := 0.0
	for note in notes:
		var gap := absf(shown.h - note.h) * 360.0
		gap = minf(gap, 360.0 - gap)
		near = maxf(near, (1.0 - smoothstep(NOTE_HUE_NEAR, NOTE_HUE_FAR, gap)) * smoothstep(0.15, 0.35, note.s))
	return lerpf(NOTES_SATURATION_FAR, NOTES_SATURATION, near)


## The planes bounding the guard (`floor`: the floor is drawn, so nothing under it counts), each a
## Plane whose inside is where `normal.dot(p) - d` is above 0.
static func guard_planes(floor: bool) -> Array[Plane]:
	var planes: Array[Plane] = [
		Plane(Vector3(1.0, 0.0, -SIDE), -SIDE * APEX.z),
		Plane(Vector3(-1.0, 0.0, -SIDE), -SIDE * APEX.z),
		Plane(Vector3(0.0, -1.0, -UP), -(APEX.y + UP * APEX.z)),
		Plane(Vector3(0.0, 1.0, -DOWN), APEX.y - DOWN * APEX.z),
		Plane(Vector3(0.0, 0.0, -1.0), NEAR - APEX.z),
		Plane(Vector3(0.0, 0.0, 1.0), APEX.z - FAR),
	]
	if floor:
		planes.append(Plane(Vector3.UP, GROUND))
	return planes


static func box_planes(box: AABB) -> Array[Plane]:
	var a := box.position
	var b := box.end
	return [
		Plane(Vector3.RIGHT, a.x), Plane(Vector3.LEFT, -b.x),
		Plane(Vector3.UP, a.y), Plane(Vector3.DOWN, -b.y),
		Plane(Vector3.BACK, a.z), Plane(Vector3.FORWARD, -b.z),
	]


## The guard's half width at depth `z` (world space), its top and its bottom.
static func half_width(z: float) -> float:
	return SIDE * (APEX.z - z)


static func top(z: float) -> float:
	return APEX.y + UP * (APEX.z - z)


static func bottom(z: float) -> float:
	return APEX.y - DOWN * (APEX.z - z)


## How far from its middle a portal's hole of shape `shape` (SHAPES) reaches at `angle` radians
## (counter-clockwise from +X, in its plane): `size` is its half width, its height above and below
## its middle, and its corner: for an octagon the share of the lesser half cut off its corners, for a
## lancet its arches' radius against the half width (1 a round arch), for a squircle its exponent.
## game/env/presets/kinds/portal.gdshader draws the same hole.
static func aperture_radius(shape: int, angle: float, size: Vector4) -> float:
	var c := maxf(absf(cos(angle)), 0.00001)
	var s := sin(angle)
	var w := size.x
	var h := size.y if s >= 0.0 else size.z
	var a := maxf(absf(s), 0.00001)
	match shape:
		1:
			var cut := clampf(size.w, 0.0, 1.0) * minf(w, h)
			return minf(minf(w / c, h / a), (w + h - cut) / (c + a))
		2:
			if s <= 0.0:
				return minf(w / c, h / a)
			var radius := maxf(size.w, 1.0) * w
			var k := radius - w
			var spring := size.y - sqrt(maxf(radius * radius - k * k, 0.0))
			var b := k * c - spring * s
			var t := -b + sqrt(maxf(b * b - (k * k + spring * spring - radius * radius), 0.0))
			return t if t * s >= spring else w / c
		3:
			var n := maxf(size.w, 2.0)
			return 1.0 / pow(pow(c / w, n) + pow(a / h, n), 1.0 / n)
	return 1.0 / sqrt((c / w) * (c / w) + (a / h) * (a / h))


## Whether `p` lies inside the guard.
static func holds(p: Vector3, floor: bool) -> bool:
	for plane in guard_planes(floor):
		if plane.normal.dot(p) - plane.d <= 0.0:
			return false
	return true


## How far inside the promised view `p` lies, in degrees from its nearest edge (negative outside).
static func degrees_inside(p: Vector3) -> float:
	var depth := EYE.z - p.z
	if depth <= 0.0:
		return -90.0
	var yaw := rad_to_deg(atan2(absf(p.x - EYE.x), depth))
	var pitch := rad_to_deg(atan2(p.y - EYE.y, depth))
	return minf(YAW - yaw, minf(PITCH_UP - pitch, pitch + PITCH_DOWN))


## Checks every drawn node of a preset over its motion. `nodes` and `layout` are
## game/env/presets/gltf_preset.gd's (`prepare`), `materials` the sidecar's; `options`: `floor`
## (bool, default true), `haze` (Color), `poses` (most poses a part, default MOST_POSES) and
## `budget` (most triangle tests, 0 for no limit; past it parts are judged by their bounds).
## Returns {intrusions: [{path, node, element, region, pose, depth, degrees, reason}], hidden (per
## node, 1 for a node that reaches in or rides on a part that does), endless: [{path, node}] (parts
## that slide or grow without end), coarse (bool), tests (int), portal: {draws, triangles, nearest
## (least depth of its surfaces in the view, INF for none)}}. A portal surface breaking a rule is
## an intrusion whose `reason` says which.
static func audit(nodes: Array[Dictionary], layout: Dictionary, materials: Dictionary, options: Dictionary) -> Dictionary:
	var floor := bool(options.get("floor", true))
	var haze: Color = options.get("haze", Color(0.08, 0.09, 0.16))
	var most_poses := int(options.get("poses", MOST_POSES))
	var budget := int(options.get("budget", 0))
	var regions: Array = [[LANE_VIEW, guard_planes(floor)]]
	for box in KEEP_OUT:
		regions.append([KEPT_CLEAR, box_planes(box)])
	var cap := maxf(SHELL_HAZE_SHARE * _luminance(haze.srgb_to_linear()), SHELL_LEAST_CAP)
	var out := {"intrusions": [], "hidden": PackedByteArray(), "endless": [], "coarse": false, "tests": 0,
		"portal": {"draws": 0, "triangles": 0, "nearest": INF}}
	var hidden := PackedByteArray()
	hidden.resize(nodes.size())
	var node_element: PackedInt32Array = layout.node_element
	var holder_of: PackedStringArray = layout.holder_of
	var element_bad := PackedByteArray()
	element_bad.resize((layout.parent as PackedInt32Array).size())
	var surfaces := {}
	var portal_row := -1
	var portal_meshes := {}
	for n in nodes.size():
		var mesh: Mesh = nodes[n].mesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var e := node_element[n]
		var holder := holder_of[e] if e >= 0 else "Decor"
		if not surfaces.has(mesh):
			surfaces[mesh] = _surfaces(mesh, materials, cap)
		var axes := _axes(e, layout, mesh.get_aabb(), layout.offsets[n])
		if axes.is_empty() and e >= 0 and _endless(e, layout):
			(out.endless as Array).append({"path": nodes[n].path, "node": n})
			element_bad[e] = 1
			continue
		# The portal's own rules: one part row, still, few draws; what breaks one is drawn as any
		# other part and so kept out of the view. The Portal holder's other parts (its lip's lights)
		# are any other part.
		var portal := ""
		if holder == PORTAL_HOLDER and _has_portal(surfaces[mesh]):
			var row: int = (layout.row as PackedInt32Array)[e]
			if portal_row < 0:
				portal_row = row
			if row != portal_row:
				portal = "Portal: a second portal"
			elif not axes.is_empty() or _shown_by_drive(e, layout):
				portal = "Portal: it moves"
			elif not portal_meshes.has(mesh):
				var draws := int(out.portal.draws)
				var triangles := int(out.portal.triangles)
				for surface: Array in surfaces[mesh]:
					if bool(surface[2]):
						draws += 1
						triangles += (surface[0] as PackedVector3Array).size() / 3
				if draws > PORTAL_MOST_DRAWS or triangles > PORTAL_MOST_TRIANGLES:
					portal = "Portal: more than %d draws or %d triangles" % [PORTAL_MOST_DRAWS, PORTAL_MOST_TRIANGLES]
				else:
					portal_meshes[mesh] = true
					out.portal.draws = draws
					out.portal.triangles = triangles
		var poses := _poses(axes, most_poses)
		var found := {}
		for pose: PackedInt32Array in poses:
			var world := _world(n, e, layout, axes, pose)
			found = _test(mesh, surfaces[mesh], world, regions, holder == "Shell",
				holder == PORTAL_HOLDER and portal.is_empty(), out, budget)
			if not found.is_empty():
				found.pose = _describe(axes, pose, layout)
				if not portal.is_empty() and not found.has("reason"):
					found.reason = portal
				break
		if found.is_empty():
			continue
		found.path = nodes[n].path
		found.node = n
		found.element = e
		(out.intrusions as Array).append(found)
		hidden[n] = 1
		if e >= 0:
			element_bad[e] = 1
	# Everything riding on a part that reaches in goes with it.
	for n in nodes.size():
		var e := node_element[n]
		if e >= 0 and _rides_on_bad(e, layout, element_bad):
			hidden[n] = 1
	out.hidden = hidden
	return out


## A line for each intrusion, as tools and warnings print them.
static func describe(result: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	for hit: Dictionary in result.intrusions:
		var degrees := float(hit.degrees)
		var where := "%.1f° inside its edge" % degrees if degrees >= 0.0 else "in its margin, %.1f° short of its edge" % -degrees
		if hit.region != LANE_VIEW:
			where = "at %.0f m" % float(hit.depth)
		elif degrees >= -90.0:
			where = "%.0f m out, %s" % [float(hit.depth), where]
		lines.append("%s%s reaches into %s, %s%s" % [hit.path,
			" (" + String(hit.pose) + ")" if not String(hit.pose).is_empty() else "", hit.region, where,
			" (%s)" % hit.reason if hit.has("reason") else ""])
	for item: Dictionary in result.endless:
		lines.append("%s moves without end" % item.path)
	return lines


static func _luminance(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


## Per surface of `mesh`: [triangles (PackedVector3Array, three corners each), may stand in the
## view as a Shell surface (dark body, lit by no portal), is portal kind].
static func _surfaces(mesh: Mesh, materials: Dictionary, cap: float) -> Array:
	var out: Array = []
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tris := PackedVector3Array()
		if index.is_empty():
			tris = verts
		else:
			tris.resize(index.size())
			for k in index.size():
				tris[k] = verts[index[k]]
		var material := mesh.surface_get_material(s)
		var spec: Dictionary = materials.get(String(material.resource_name) if material != null else "", {})
		var dark := false
		if String(spec.get("kind", "body")) == "body" and float(spec.get("portal_glow", 0.0)) <= 0.0:
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var brightest := 1.0 if colors.is_empty() else 0.0
			for c in colors:
				brightest = maxf(brightest, maxf(c.r, maxf(c.g, c.b)))
			var tone: Color = spec.get("tone", Color(0.03, 0.035, 0.05))
			var rim_color: Color = spec.get("rim_color", Color(0.16, 0.2, 0.42))
			var rim := float(spec.get("rim", 0.35))
			var level := _luminance(tone.srgb_to_linear()) * brightest + _luminance(rim_color.srgb_to_linear()) * rim
			dark = level <= cap
		out.append([tris, dark, String(spec.get("kind", "body")) == PORTAL_KIND])
	return out


## The motions moving node (of element `e`), each [element, drive, PackedFloat32Array values]:
## every turning, sliding and scaling drive of `e` and the elements it hangs from. Empty with no
## motion, and empty too when one slides or grows without end (`_endless` tells which).
static func _axes(e: int, layout: Dictionary, bounds: AABB, offset: Transform3D) -> Array:
	var axes: Array = []
	var drives: Drives = layout.drives
	var reach := 0.0
	var local := offset * bounds
	for k in 8:
		reach = maxf(reach, local.get_endpoint(k).length())
	var chain := PackedInt32Array()
	var at := e
	while at >= 0:
		chain.insert(0, at)
		at = (layout.parent as PackedInt32Array)[at]
	for c in chain:
		var row: int = layout.row[c]
		for d in (layout.row_drives as Array)[row] as PackedInt32Array:
			var channel := drives.channel[d]
			if channel == Drives.Channel.LIGHT or channel == Drives.Channel.VISIBLE:
				continue
			var span := drives.extent(d, layout.index[c], layout.row_count[row], layout.side[c])
			var values := PackedFloat32Array()
			if channel == Drives.Channel.ROTATE:
				var turn_reach := reach if c == e else reach + 50.0
				if span.z > 0.0 or span.y - span.x >= 360.0:
					var steps := clampi(ceili(turn_reach * TAU / STEP), TURN_STEPS, MOST_TURN_STEPS)
					for k in steps:
						values.append(360.0 * float(k) / float(steps))
				else:
					var gap := rad_to_deg(STEP / maxf(turn_reach, 1.0))
					_fill(values, span.x, span.y, clampi(ceili((span.y - span.x) / minf(gap, 5.0)) + 1, 2, MOST_TURN_STEPS))
			else:
				if span.z > 0.0:
					return []
				var size := drives.axis[d].length() if channel == Drives.Channel.TRANSLATE else maxf(reach, 1.0)
				var per := STEP if channel == Drives.Channel.TRANSLATE else SCALE_STEP * maxf(reach, 1.0)
				_fill(values, span.x, span.y, clampi(ceili((span.y - span.x) * size / per) + 1, 2, MOST_STEPS))
			if values.size() > 1 or (values.size() == 1 and values[0] != (1.0 if channel == Drives.Channel.SCALE else 0.0)):
				axes.append([c, d, values])
	return axes


static func _fill(values: PackedFloat32Array, lo: float, hi: float, count: int) -> void:
	if hi - lo < 0.00001:
		values.append(lo)
		return
	for k in count:
		values.append(lerpf(lo, hi, float(k) / float(count - 1)))


## Whether element `e` or one it hangs from is shown and hidden by a drive.
static func _shown_by_drive(e: int, layout: Dictionary) -> bool:
	var drives: Drives = layout.drives
	var at := e
	while at >= 0:
		for d in (layout.row_drives as Array)[layout.row[at]] as PackedInt32Array:
			if drives.channel[d] == Drives.Channel.VISIBLE:
				return true
		at = (layout.parent as PackedInt32Array)[at]
	return false


## Whether element `e` or one it hangs from slides or grows without end.
static func _endless(e: int, layout: Dictionary) -> bool:
	var drives: Drives = layout.drives
	var at := e
	while at >= 0:
		var row: int = layout.row[at]
		for d in (layout.row_drives as Array)[row] as PackedInt32Array:
			var channel := drives.channel[d]
			if channel == Drives.Channel.TRANSLATE or channel == Drives.Channel.SCALE:
				if drives.extent(d, layout.index[at], layout.row_count[row], layout.side[at]).z > 0.0:
					return true
		at = (layout.parent as PackedInt32Array)[at]
	return false


## The poses to check, each a value index per axis: every combination when they are few enough,
## else every corner (each axis at its ends, for up to 8 axes) and a fixed spread of the rest.
static func _poses(axes: Array, most: int) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var total := 1
	for axis: Array in axes:
		total *= (axis[2] as PackedFloat32Array).size()
		if total > most:
			break
	if total <= most:
		var pose := PackedInt32Array()
		pose.resize(axes.size())
		for k in total:
			var rest := k
			for a in axes.size():
				var count := (axes[a][2] as PackedFloat32Array).size()
				pose[a] = rest % count
				rest /= count
			out.append(pose.duplicate())
		return out
	var corners := mini(axes.size(), 8)
	for k in 1 << corners:
		var pose := PackedInt32Array()
		pose.resize(axes.size())
		for a in axes.size():
			var count := (axes[a][2] as PackedFloat32Array).size()
			pose[a] = (count - 1) if a < corners and (k >> a) & 1 == 1 else 0
		out.append(pose)
	var primes := [2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53]
	var k := 1
	while out.size() < most:
		var pose := PackedInt32Array()
		pose.resize(axes.size())
		for a in axes.size():
			var count := (axes[a][2] as PackedFloat32Array).size()
			pose[a] = mini(int(_halton(k, primes[a % primes.size()]) * float(count)), count - 1)
		out.append(pose)
		k += 1
	return out


static func _halton(index: int, base: int) -> float:
	var f := 1.0
	var r := 0.0
	var i := index
	while i > 0:
		f /= float(base)
		r += f * float(i % base)
		i /= base
	return r


## Node `n`'s place in the world with its axes at `pose`.
static func _world(n: int, e: int, layout: Dictionary, axes: Array, pose: PackedInt32Array) -> Transform3D:
	var offset: Transform3D = layout.offsets[n]
	if e < 0:
		return offset
	var chain := PackedInt32Array()
	var at := e
	while at >= 0:
		chain.insert(0, at)
		at = (layout.parent as PackedInt32Array)[at]
	var holder_xf: Transform3D = (layout.holder_xf as Dictionary).get((layout.holder_of as PackedStringArray)[chain[0]],
		Transform3D.IDENTITY)
	var xf := holder_xf
	for c in chain:
		xf = xf * (layout.rest as Array)[c] * local_motion(c, layout, axes, pose)
	return xf * offset


## Element `c`'s own motion with the axes at `pose` (game/env/presets/gltf_preset.gd `advance`
## composes it the same way): its turns in drive order, then its scale, then its slide.
static func local_motion(c: int, layout: Dictionary, axes: Array, pose: PackedInt32Array) -> Transform3D:
	var drives: Drives = layout.drives
	var turn := Basis.IDENTITY
	var shift := Vector3.ZERO
	var size := Vector3.ONE
	var row: int = layout.row[c]
	for d in (layout.row_drives as Array)[row] as PackedInt32Array:
		var v := NAN
		for a in axes.size():
			if axes[a][0] == c and axes[a][1] == d:
				v = (axes[a][2] as PackedFloat32Array)[pose[a]]
		if is_nan(v):
			continue
		match drives.channel[d]:
			Drives.Channel.ROTATE:
				turn = turn * Basis(drives.axis[d], deg_to_rad(v))
			Drives.Channel.TRANSLATE:
				shift += drives.axis[d] * v
			Drives.Channel.SCALE:
				var along := drives.axis[d]
				size *= Vector3(v, v, v) if along == Vector3.ZERO else Vector3.ONE + along * (v - 1.0)
	return Transform3D(turn * Basis.from_scale(size), shift)


static func _describe(axes: Array, pose: PackedInt32Array, layout: Dictionary) -> String:
	var parts := PackedStringArray()
	var drives: Drives = layout.drives
	for a in axes.size():
		var d: int = axes[a][1]
		var source := ""
		for key: String in Drives.SOURCES:
			if Drives.SOURCES[key] == drives.source[d]:
				source = key
		var channel := ""
		for key: String in Drives.CHANNELS:
			if Drives.CHANNELS[key] == drives.channel[d]:
				channel = key
		parts.append("%s by %s at %.1f" % [channel, source, (axes[a][2] as PackedFloat32Array)[pose[a]]])
	return ", ".join(parts)


## The first place `mesh` placed at `world` reaches into a region: {region, depth, degrees}, or {}
## (with `reason` for a portal surface standing nearer than PORTAL_NEAREST). With `portal` its
## portal-kind surfaces may stand in the view down the lanes far enough off.
static func _test(mesh: Mesh, surfaces: Array, world: Transform3D, regions: Array, shell: bool,
		portal: bool, out: Dictionary, budget: int) -> Dictionary:
	var bounds := mesh.get_aabb()
	var corners: Array[Vector3] = []
	for k in 8:
		corners.append(world * bounds.get_endpoint(k))
	for region: Array in regions:
		var planes: Array[Plane] = region[1]
		var apart := false
		for plane in planes:
			var outside := true
			for p in corners:
				if plane.normal.dot(p) - plane.d > 0.0:
					outside = false
					break
			if outside:
				apart = true
				break
		if apart:
			continue
		var lane: bool = region[0] == LANE_VIEW
		if budget > 0 and int(out.tests) > budget:
			out.coarse = true
			if portal and lane and _all_portal(surfaces):
				var nearest := INF
				for p in corners:
					nearest = minf(nearest, APEX.z - p.z)
				if nearest >= PORTAL_NEAREST:
					continue
			var middle := world * bounds.get_center()
			return {"region": region[0], "depth": APEX.z - middle.z, "degrees": degrees_inside(middle)}
		for surface: Array in surfaces:
			if shell and lane and bool(surface[1]):
				continue
			var lit_portal := portal and lane and bool(surface[2])
			var tris: PackedVector3Array = surface[0]
			out.tests = int(out.tests) + tris.size() / 3
			for k in range(0, tris.size() - 2, 3):
				var poly := _clip(world * tris[k], world * tris[k + 1], world * tris[k + 2], planes)
				if poly.size() >= 3:
					if lit_portal:
						var nearest := INF
						for j in poly.size():
							nearest = minf(nearest, APEX.z - poly[j].z)
						out.portal.nearest = minf(float(out.portal.nearest), nearest)
						if nearest >= PORTAL_NEAREST:
							continue
					var worst := -90.0
					var deepest := 0.0
					for j in poly.size():
						var depth_inside := degrees_inside(poly[j])
						if depth_inside > worst:
							worst = depth_inside
							deepest = APEX.z - poly[j].z
					var hit := {"region": region[0], "depth": deepest, "degrees": worst}
					if lit_portal:
						hit.reason = "Portal: nearer than %d m" % int(PORTAL_NEAREST)
					return hit
	return {}


static func _has_portal(surfaces: Array) -> bool:
	for surface: Array in surfaces:
		if bool(surface[2]):
			return true
	return false


static func _all_portal(surfaces: Array) -> bool:
	for surface: Array in surfaces:
		if not bool(surface[2]):
			return false
	return true


## Triangle a b c clipped to the inside of `planes` (Sutherland-Hodgman): the polygon left, empty
## when nothing of it lies inside (a sliver of no depth in from a plane counts as outside).
static func _clip(a: Vector3, b: Vector3, c: Vector3, planes: Array[Plane]) -> PackedVector3Array:
	var poly := PackedVector3Array([a, b, c])
	for plane in planes:
		var next := PackedVector3Array()
		var any_in := false
		var count := poly.size()
		for j in count:
			var p := poly[j]
			var q := poly[(j + 1) % count]
			var dp := plane.normal.dot(p) - plane.d
			var dq := plane.normal.dot(q) - plane.d
			if dp > 0.0005:
				any_in = true
			if dp >= 0.0:
				next.append(p)
			if (dp >= 0.0) != (dq >= 0.0):
				next.append(p + (q - p) * (dp / (dp - dq)))
		if next.size() < 3 or not any_in:
			return PackedVector3Array()
		poly = next
	return poly


static func _rides_on_bad(e: int, layout: Dictionary, bad: PackedByteArray) -> bool:
	var at := e
	while at >= 0:
		if bad[at] == 1:
			return true
		at = (layout.parent as PackedInt32Array)[at]
	return false
