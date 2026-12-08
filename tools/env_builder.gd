## Meshes for Kenbu's environment presets (tools/env_presets.gd): boxes, cylinders, tori, gears,
## extruded outlines, rays and glows, flat shaded with their shading baked into vertex colours
## (darker towards a part's foot and in its joints, as the body kind draws them:
## game/env/presets/kinds/body.gdshader), one surface per named material. Godot draws a face whose
## corners run clockwise towards the eye as its front; every face here is wound from the side it
## faces out to.
extends RefCounted

## Material name -> SurfaceTool.
var _tools: Dictionary = {}
var _order: PackedStringArray = PackedStringArray()


func _tool(material: String) -> SurfaceTool:
	if not _tools.has(material):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material] = st
		_order.append(material)
	return _tools[material]


## One triangle facing `out` (its corners are reordered to face it).
func tri(material: String, a: Vector3, b: Vector3, c: Vector3, out: Vector3, colors: PackedColorArray,
		uvs: PackedVector2Array = PackedVector2Array()) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	var points := [a, b, c]
	var order := [0, 1, 2]
	if normal.dot(out) > 0.0:
		order = [0, 2, 1]
		normal = -normal
	var st := _tool(material)
	for k: int in order:
		st.set_normal(-normal.normalized())
		st.set_color(colors[k] if colors.size() == 3 else (colors[0] if not colors.is_empty() else Color.WHITE))
		st.set_uv(uvs[k] if uvs.size() == 3 else Vector2.ZERO)
		st.add_vertex(points[k])


## A four-cornered face (a, b, c, d around its edge) facing `out`.
func quad(material: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3,
		colors: PackedColorArray = PackedColorArray(), uvs: PackedVector2Array = PackedVector2Array()) -> void:
	var ca := colors if colors.size() == 4 else PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	if colors.size() == 1:
		ca = PackedColorArray([colors[0], colors[0], colors[0], colors[0]])
	var ua := uvs if uvs.size() == 4 else PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	tri(material, a, b, c, out, PackedColorArray([ca[0], ca[1], ca[2]]), PackedVector2Array([ua[0], ua[1], ua[2]]))
	tri(material, a, c, d, out, PackedColorArray([ca[0], ca[2], ca[3]]), PackedVector2Array([ua[0], ua[2], ua[3]]))


## A box `size` across centred on `xf`'s origin; its shading darkens from `top` down to `foot`.
func box(material: String, xf: Transform3D, size: Vector3, top: float = 1.0, foot: float = 0.55) -> void:
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for k in 8:
		corners.append(xf * Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z))
	var shade := func(k: int) -> Color:
		var v := top if k & 2 else foot
		return Color(v, v, v)
	var centre := xf.origin
	for face: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		var pts: Array[Vector3] = [corners[face[0]], corners[face[1]], corners[face[2]], corners[face[3]]]
		var mid := (pts[0] + pts[1] + pts[2] + pts[3]) * 0.25
		quad(material, pts[0], pts[1], pts[2], pts[3], mid - centre,
			PackedColorArray([shade.call(face[0]), shade.call(face[1]), shade.call(face[2]), shade.call(face[3])]))


## A cylinder along `xf`'s Y axis from y 0 to `height`, `sides` round, capped.
func cylinder(material: String, xf: Transform3D, radius: float, height: float, sides: int,
		top: float = 1.0, foot: float = 0.6, radius_top: float = -1.0) -> void:
	var upper := radius if radius_top < 0.0 else radius_top
	for s in sides:
		var a0 := TAU * float(s) / float(sides)
		var a1 := TAU * float(s + 1) / float(sides)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var out := xf.basis * ((d0 + d1) * 0.5)
		quad(material, xf * (d0 * radius), xf * (d1 * radius), xf * (d1 * upper + Vector3(0, height, 0)),
			xf * (d0 * upper + Vector3(0, height, 0)), out,
			PackedColorArray([Color(foot, foot, foot), Color(foot, foot, foot), Color(top, top, top), Color(top, top, top)]))
		tri(material, xf * Vector3(0, height, 0), xf * (d0 * upper + Vector3(0, height, 0)),
			xf * (d1 * upper + Vector3(0, height, 0)), xf.basis.y, PackedColorArray([Color(top, top, top)]))
		tri(material, xf.origin, xf * (d0 * radius), xf * (d1 * radius), -xf.basis.y,
			PackedColorArray([Color(foot, foot, foot)]))


## A strut from `a` to `b`, `width` square across.
func strut(material: String, a: Vector3, b: Vector3, width: float, top: float = 0.9, foot: float = 0.6) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.0001:
		return
	var y := along / length
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	box(material, Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(width, length, width), top, foot)


## A torus in `xf`'s XY plane around its Z axis: radius `big`, tube `small`; an arc from `from` to
## `to` radians (counter-clockwise from +X) when not whole.
func torus(material: String, xf: Transform3D, big: float, small: float, segments: int, sides: int,
		from: float = 0.0, to: float = TAU, shade: float = 1.0) -> void:
	for s in segments:
		var a0 := lerpf(from, to, float(s) / float(segments))
		var a1 := lerpf(from, to, float(s + 1) / float(segments))
		var c0 := Vector3(cos(a0), sin(a0), 0.0)
		var c1 := Vector3(cos(a1), sin(a1), 0.0)
		for k in sides:
			var b0 := TAU * float(k) / float(sides)
			var b1 := TAU * float(k + 1) / float(sides)
			var p := func(c: Vector3, b: float) -> Vector3:
				return xf * (c * (big + small * cos(b)) + Vector3(0, 0, small * sin(b)))
			var mid := (c0 + c1).normalized()
			var out := xf.basis * (mid * cos((b0 + b1) * 0.5) + Vector3(0, 0, sin((b0 + b1) * 0.5)))
			var v0 := shade * (0.7 + 0.3 * cos(b0))
			var v1 := shade * (0.7 + 0.3 * cos(b1))
			quad(material, p.call(c0, b0), p.call(c1, b0), p.call(c1, b1), p.call(c0, b1), out,
				PackedColorArray([Color(v0, v0, v0), Color(v0, v0, v0), Color(v1, v1, v1), Color(v1, v1, v1)]))
	if to - from < TAU - 0.001:
		for end: float in [from, to]:
			var c := Vector3(cos(end), sin(end), 0.0)
			var tangent := Vector3(-sin(end), cos(end), 0.0) * (-1.0 if end == from else 1.0)
			for k in sides:
				var b0 := TAU * float(k) / float(sides)
				var b1 := TAU * float(k + 1) / float(sides)
				tri(material, xf * (c * big), xf * (c * (big + small * cos(b0)) + Vector3(0, 0, small * sin(b0))),
					xf * (c * (big + small * cos(b1)) + Vector3(0, 0, small * sin(b1))), xf.basis * tangent,
					PackedColorArray([Color(shade, shade, shade)]))


## A flat ring in `xf`'s XY plane facing +Z (and -Z when `both`), from `inner` to `outer` radius.
func annulus(material: String, xf: Transform3D, inner: float, outer: float, segments: int,
		from: float = 0.0, to: float = TAU, both: bool = true) -> void:
	for s in segments:
		var a0 := lerpf(from, to, float(s) / float(segments))
		var a1 := lerpf(from, to, float(s + 1) / float(segments))
		var d0 := Vector3(cos(a0), sin(a0), 0.0)
		var d1 := Vector3(cos(a1), sin(a1), 0.0)
		var pts := [xf * (d0 * inner), xf * (d1 * inner), xf * (d1 * outer), xf * (d0 * outer)]
		quad(material, pts[0], pts[1], pts[2], pts[3], xf.basis.z)
		if both:
			quad(material, pts[0], pts[1], pts[2], pts[3], -xf.basis.z)


## `outline` (counter-clockwise, in `xf`'s XY plane) pushed out `depth` along +Z, its rim and both
## faces; an outline with dents is cut into triangles first.
func extrude(material: String, xf: Transform3D, outline: PackedVector2Array, depth: float,
		face: float = 1.0, side: float = 0.7) -> void:
	var cut := Geometry2D.triangulate_polygon(outline)
	for k in range(0, cut.size(), 3):
		for z: float in [0.0, depth]:
			var pts: Array[Vector3] = []
			for j in 3:
				var p := outline[cut[k + j]]
				pts.append(xf * Vector3(p.x, p.y, z))
			tri(material, pts[0], pts[1], pts[2], xf.basis.z * (1.0 if z > 0.0 else -1.0),
				PackedColorArray([Color(face, face, face)]))
	var centre := Vector2.ZERO
	for p in outline:
		centre += p
	centre /= float(outline.size())
	for i in outline.size():
		var p0 := outline[i]
		var p1 := outline[(i + 1) % outline.size()]
		var edge := p1 - p0
		var out2 := Vector2(edge.y, -edge.x)
		quad(material, xf * Vector3(p0.x, p0.y, 0.0), xf * Vector3(p1.x, p1.y, 0.0),
			xf * Vector3(p1.x, p1.y, depth), xf * Vector3(p0.x, p0.y, depth), xf.basis * Vector3(out2.x, out2.y, 0.0),
			PackedColorArray([Color(side, side, side)]))


## A ring with teeth: `teeth` teeth between `root` and `tip` radius around a bore of `bore` radius,
## `depth` thick along +Z of `xf`, centred on it.
func gear(material: String, xf: Transform3D, teeth: int, bore: float, root: float, tip: float, depth: float) -> void:
	var outer := PackedVector2Array()
	for t in teeth:
		var a := TAU * float(t) / float(teeth)
		var step := TAU / float(teeth)
		for f: Array in [[0.0, root], [0.18, tip], [0.48, tip], [0.66, root]]:
			var angle := a + step * float(f[0])
			outer.append(Vector2(cos(angle), sin(angle)) * float(f[1]))
	var back := xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -depth * 0.5))
	var count := outer.size()
	for i in count:
		var j := (i + 1) % count
		var a0 := atan2(outer[i].y, outer[i].x)
		var a1 := atan2(outer[j].y, outer[j].x)
		var i0 := Vector2(cos(a0), sin(a0)) * bore
		var i1 := Vector2(cos(a1), sin(a1)) * bore
		for z: float in [0.0, depth]:
			quad(material, back * Vector3(i0.x, i0.y, z), back * Vector3(i1.x, i1.y, z),
				back * Vector3(outer[j].x, outer[j].y, z), back * Vector3(outer[i].x, outer[i].y, z),
				xf.basis.z * (1.0 if z > 0.0 else -1.0), PackedColorArray([Color(0.9, 0.9, 0.9)]))
		var edge := outer[j] - outer[i]
		quad(material, back * Vector3(outer[i].x, outer[i].y, 0.0), back * Vector3(outer[j].x, outer[j].y, 0.0),
			back * Vector3(outer[j].x, outer[j].y, depth), back * Vector3(outer[i].x, outer[i].y, depth),
			xf.basis * Vector3(edge.y, -edge.x, 0.0), PackedColorArray([Color(0.75, 0.75, 0.75)]))
		quad(material, back * Vector3(i0.x, i0.y, 0.0), back * Vector3(i1.x, i1.y, 0.0),
			back * Vector3(i1.x, i1.y, depth), back * Vector3(i0.x, i0.y, depth),
			xf.basis * Vector3(-(i0 + i1).x, -(i0 + i1).y, 0.0), PackedColorArray([Color(0.45, 0.45, 0.45)]))


## A ray of light from `xf`'s origin along its -Z, `length` long and `width` across: two crossed
## quads, UV.x across, UV.y from the lamp (0) to the end (1), for the beam kind.
func beam(material: String, xf: Transform3D, length: float, width: float) -> void:
	var h := width * 0.5
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP]:
		var across := xf.basis * axis * h
		var a := xf.origin - across
		var b := xf.origin + across
		var end := xf.basis * Vector3(0, 0, -length)
		var normal := across.cross(end)
		quad(material, a, b, b + end * 1.0 + across * 1.5, a + end - across * 1.5, normal,
			PackedColorArray(), PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))


## A square `size` across in `xf`'s XY plane facing +Z, UV over it, for the glow kind.
func glow(material: String, xf: Transform3D, size: float) -> void:
	var h := size * 0.5
	quad(material, xf * Vector3(-h, -h, 0), xf * Vector3(h, -h, 0), xf * Vector3(h, h, 0), xf * Vector3(-h, h, 0),
		xf.basis.z, PackedColorArray(), PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))


## A low icosphere of `radius` around `xf`'s origin.
func ball(material: String, xf: Transform3D, radius: float, shade: float = 1.0) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var arrays := mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for k in range(0, index.size(), 3):
		var a := verts[index[k]]
		var b := verts[index[k + 1]]
		var c := verts[index[k + 2]]
		var mid := (a + b + c) / 3.0
		var v := shade * (0.55 + 0.45 * clampf(mid.y / radius * 0.5 + 0.5, 0.0, 1.0))
		tri(material, xf * a, xf * b, xf * c, xf.basis * mid, PackedColorArray([Color(v, v, v)]))


## A round bar from `a` to `b`, `radius` round (`radius_b` at `b` when given), capped at both ends.
func tube(material: String, a: Vector3, b: Vector3, radius: float, sides: int = 10, radius_b: float = -1.0,
		top: float = 0.95, foot: float = 0.7) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.0001:
		return
	var y := along / length
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	cylinder(material, Transform3D(Basis(x, y, z), a), radius, length, sides, top, foot, radius_b)


## A ring `depth` deep along `xf`'s Z, centred on it, from `inner` to `outer` radius: both faces and
## its inner and outer walls; an arc from `from` to `to` radians when not whole, its ends closed.
func thick_ring(material: String, xf: Transform3D, inner: float, outer: float, depth: float, segments: int,
		from: float = 0.0, to: float = TAU, face: float = 1.0, wall: float = 0.7) -> void:
	var h := depth * 0.5
	for s in segments:
		var a0 := lerpf(from, to, float(s) / float(segments))
		var a1 := lerpf(from, to, float(s + 1) / float(segments))
		var d0 := Vector3(cos(a0), sin(a0), 0.0)
		var d1 := Vector3(cos(a1), sin(a1), 0.0)
		var fc := PackedColorArray([Color(face, face, face)])
		var wc := PackedColorArray([Color(wall, wall, wall)])
		for zz: float in [-h, h]:
			var off := Vector3(0, 0, zz)
			quad(material, xf * (d0 * inner + off), xf * (d1 * inner + off), xf * (d1 * outer + off),
				xf * (d0 * outer + off), xf.basis.z * signf(zz), fc)
		var mid := (d0 + d1).normalized()
		quad(material, xf * (d0 * outer + Vector3(0, 0, -h)), xf * (d1 * outer + Vector3(0, 0, -h)),
			xf * (d1 * outer + Vector3(0, 0, h)), xf * (d0 * outer + Vector3(0, 0, h)), xf.basis * mid, wc)
		quad(material, xf * (d0 * inner + Vector3(0, 0, -h)), xf * (d1 * inner + Vector3(0, 0, -h)),
			xf * (d1 * inner + Vector3(0, 0, h)), xf * (d0 * inner + Vector3(0, 0, h)), -(xf.basis * mid), wc)
	if to - from < TAU - 0.001:
		for end: float in [from, to]:
			var d := Vector3(cos(end), sin(end), 0.0)
			var tangent := Vector3(-sin(end), cos(end), 0.0) * (-1.0 if end == from else 1.0)
			quad(material, xf * (d * inner + Vector3(0, 0, -h)), xf * (d * outer + Vector3(0, 0, -h)),
				xf * (d * outer + Vector3(0, 0, h)), xf * (d * inner + Vector3(0, 0, h)), xf.basis * tangent,
				PackedColorArray([Color(wall, wall, wall)]))


## A sphere of `radius` around `xf`'s origin, `segments` round and `rings` from pole to pole, shaded
## lighter towards its top; smooth enough to stand large in the sky.
func sphere(material: String, xf: Transform3D, radius: float, segments: int, rings: int, shade: float = 1.0) -> void:
	for r in rings:
		var t0 := PI * float(r) / float(rings)
		var t1 := PI * float(r + 1) / float(rings)
		for s in segments:
			var p0 := TAU * float(s) / float(segments)
			var p1 := TAU * float(s + 1) / float(segments)
			var at := func(t: float, p: float) -> Vector3:
				return Vector3(sin(t) * cos(p), cos(t), sin(t) * sin(p))
			var a: Vector3 = at.call(t0, p0)
			var b: Vector3 = at.call(t0, p1)
			var c: Vector3 = at.call(t1, p1)
			var d: Vector3 = at.call(t1, p0)
			var v0 := shade * (0.55 + 0.45 * (cos(t0) * 0.5 + 0.5))
			var v1 := shade * (0.55 + 0.45 * (cos(t1) * 0.5 + 0.5))
			var colors := PackedColorArray([Color(v0, v0, v0), Color(v0, v0, v0), Color(v1, v1, v1), Color(v1, v1, v1)])
			var out := xf.basis * (a + b + c + d)
			if r == 0:
				tri(material, xf * (a * radius), xf * (c * radius), xf * (d * radius), out,
					PackedColorArray([colors[0], colors[2], colors[3]]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]))
			elif r == rings - 1:
				tri(material, xf * (a * radius), xf * (b * radius), xf * (c * radius), out,
					PackedColorArray([colors[0], colors[1], colors[2]]), PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]))
			else:
				quad(material, xf * (a * radius), xf * (b * radius), xf * (c * radius), xf * (d * radius), out, colors)


## A flat slab between heights `bottom` and `top` whose outline is `outline` (Vector2(x, z) points
## around its edge, either way round): its top, its underside and its sides, shaded darker down.
func slab(material: String, outline: PackedVector2Array, bottom: float, top: float, face: float = 0.85,
		side: float = 0.6) -> void:
	var cut := Geometry2D.triangulate_polygon(outline)
	for k in range(0, cut.size(), 3):
		for y: float in [bottom, top]:
			var pts: Array[Vector3] = []
			for j in 3:
				var p := outline[cut[k + j]]
				pts.append(Vector3(p.x, y, p.y))
			tri(material, pts[0], pts[1], pts[2], Vector3.UP if y == top else Vector3.DOWN,
				PackedColorArray([Color(face, face, face) if y == top else Color(side * 0.6, side * 0.6, side * 0.6)]))
	var area := 0.0
	for i in outline.size():
		area += outline[i].cross(outline[(i + 1) % outline.size()])
	for i in outline.size():
		var p0 := outline[i]
		var p1 := outline[(i + 1) % outline.size()]
		var edge := p1 - p0
		var out := Vector2(edge.y, -edge.x) * (1.0 if area > 0.0 else -1.0)
		quad(material, Vector3(p0.x, bottom, p0.y), Vector3(p1.x, bottom, p1.y), Vector3(p1.x, top, p1.y),
			Vector3(p0.x, top, p0.y), Vector3(out.x, 0.0, out.y),
			PackedColorArray([Color(side * 0.5, side * 0.5, side * 0.5), Color(side * 0.5, side * 0.5, side * 0.5),
				Color(side, side, side), Color(side, side, side)]))


## A light strip from `a` to `b`, `width` across (horizontal) and `height` tall, whose UV.x counts
## `bay`-metre bays from `a`: a light kind's `flow` runs its dashes from `a` towards `b`, one bay a
## beat (game/env/presets/kinds/light.gdshader).
func strip(material: String, a: Vector3, b: Vector3, width: float, height: float, bay: float) -> void:
	var along := b - a
	var length := along.length()
	if length < 0.0001:
		return
	var y := along / length
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT).normalized() * width * 0.5
	var up := x.cross(y).normalized() * height * 0.5
	if up.y < 0.0:
		up = -up
	var u1 := length / bay
	var faces: Array = [[x, up], [-x, up], [up, x], [-up, x]]
	for face: Array in faces:
		var n: Vector3 = face[0]
		var t: Vector3 = face[1]
		quad(material, a + n - t, b + n - t, b + n + t, a + n + t, n, PackedColorArray(),
			PackedVector2Array([Vector2(0.0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(0.0, 1.0)]))


## A disc of `radius` in `xf`'s XY plane facing +Z (and -Z), `segments` round and `rings` from its
## middle out, so a shader reading its place in the world has vertices to spare across it.
func disc(material: String, xf: Transform3D, radius: float, segments: int, rings: int) -> void:
	for r in rings:
		var r0 := radius * float(r) / float(rings)
		var r1 := radius * float(r + 1) / float(rings)
		for s in segments:
			var a0 := TAU * float(s) / float(segments)
			var a1 := TAU * float(s + 1) / float(segments)
			var d0 := Vector3(cos(a0), sin(a0), 0.0)
			var d1 := Vector3(cos(a1), sin(a1), 0.0)
			if r == 0:
				tri(material, xf.origin, xf * (d0 * r1), xf * (d1 * r1), xf.basis.z, PackedColorArray())
			else:
				quad(material, xf * (d0 * r0), xf * (d1 * r0), xf * (d1 * r1), xf * (d0 * r1), xf.basis.z)


## A flat frame in `xf`'s XY plane between two closed outlines of as many points (`inner` inside
## `outer`), `depth` thick along Z about its plane: its faces front and back, its hole's wall facing
## in and its rim facing out, shaded from `top` at the front to `foot` at the back.
func band(material: String, xf: Transform3D, inner: PackedVector2Array, outer: PackedVector2Array, depth: float,
		top: float = 1.0, foot: float = 0.7) -> void:
	var n := inner.size()
	var front := Vector3(0, 0, depth * 0.5)
	var lit := PackedColorArray([Color(top, top, top)])
	var dim := PackedColorArray([Color(foot, foot, foot)])
	var wall := PackedColorArray([Color(top, top, top), Color(top, top, top), Color(foot, foot, foot), Color(foot, foot, foot)])
	for k in n:
		var j := (k + 1) % n
		var i0 := Vector3(inner[k].x, inner[k].y, 0.0)
		var i1 := Vector3(inner[j].x, inner[j].y, 0.0)
		var o0 := Vector3(outer[k].x, outer[k].y, 0.0)
		var o1 := Vector3(outer[j].x, outer[j].y, 0.0)
		quad(material, xf * (i0 + front), xf * (i1 + front), xf * (o1 + front), xf * (o0 + front), xf.basis.z, lit)
		quad(material, xf * (i0 - front), xf * (i1 - front), xf * (o1 - front), xf * (o0 - front), -xf.basis.z, dim)
		var inward := xf.basis * -(i0 + i1).normalized()
		quad(material, xf * (i0 + front), xf * (i1 + front), xf * (i1 - front), xf * (i0 - front), inward, wall)
		var outward := xf.basis * (o0 + o1).normalized()
		quad(material, xf * (o0 + front), xf * (o1 + front), xf * (o1 - front), xf * (o0 - front), outward, wall)


## A flat face filling a closed outline (round its origin) in `xf`'s XY plane, facing +Z, in `rings`
## rings from its middle out, so a shader reading its place in the world has vertices across it.
func fill(material: String, xf: Transform3D, outline: PackedVector2Array, rings: int) -> void:
	var n := outline.size()
	for r in rings:
		var t0 := float(r) / float(rings)
		var t1 := float(r + 1) / float(rings)
		for k in n:
			var j := (k + 1) % n
			var a0 := Vector3(outline[k].x, outline[k].y, 0.0)
			var a1 := Vector3(outline[j].x, outline[j].y, 0.0)
			if r == 0:
				tri(material, xf.origin, xf * (a0 * t1), xf * (a1 * t1), xf.basis.z, PackedColorArray())
			else:
				quad(material, xf * (a0 * t0), xf * (a1 * t0), xf * (a1 * t1), xf * (a0 * t1), xf.basis.z)


## A flat ring of soft light in `xf`'s XY plane facing +Z, for the glow kind: full at `inner` and
## fading to nothing at `outer` in its vertex colour over `bands` steps, its UV at the glow's middle
## so the kind adds it whole.
func corona(material: String, xf: Transform3D, inner: float, outer: float, segments: int, bands: int) -> void:
	var middle := PackedVector2Array([Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5)])
	for k in bands:
		var t0 := float(k) / float(bands)
		var t1 := float(k + 1) / float(bands)
		var r0 := lerpf(inner, outer, t0)
		var r1 := lerpf(inner, outer, t1)
		var c0 := pow(1.0 - t0, 3.0)
		var c1 := pow(1.0 - t1, 3.0)
		var colors := PackedColorArray([Color(c0, c0, c0), Color(c0, c0, c0), Color(c1, c1, c1), Color(c1, c1, c1)])
		for s in segments:
			var a0 := TAU * float(s) / float(segments)
			var a1 := TAU * float(s + 1) / float(segments)
			var d0 := Vector3(cos(a0), sin(a0), 0.0)
			var d1 := Vector3(cos(a1), sin(a1), 0.0)
			quad(material, xf * (d0 * r0), xf * (d1 * r0), xf * (d1 * r1), xf * (d0 * r1), xf.basis.z, colors, middle)


## Materials by name, shared by every mesh built, so the scene names each material once.
static var _named: Dictionary = {}


## Everything added, one surface per material in the order first used, each material named.
func commit(mesh_name: String) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.resource_name = mesh_name
	for material in _order:
		var st: SurfaceTool = _tools[material]
		st.index()
		st.commit(mesh)
		if not _named.has(material):
			var named := StandardMaterial3D.new()
			named.resource_name = material
			named.vertex_color_use_as_albedo = true
			_named[material] = named
		mesh.surface_set_material(mesh.get_surface_count() - 1, _named[material])
	_tools.clear()
	_order.clear()
	return mesh
