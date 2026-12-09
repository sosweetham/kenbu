## The mesh a TextMeshPro component (TMPro.TextMeshPro, TextMeshPro 2.x) builds for its text, laid out as
## TMP_Text.GenerateTextMesh does for one font with no fallback: glyph quads from the font asset's
## SDF atlas (kenbu-import sidecar asset `font`), in the RectTransform's rectangle less the margins,
## wrapped at spaces, aligned, in the component's colour. Drawn with the component's own material
## (the bundle's TextMeshPro/Distance Field translation), which reads the atlas place in UV and the
## glyphs' scale in UV2.y. Rich text tags are left out; characters the font lacks advance as spaces.
##
## Space: Unity's local frame (TextMeshPro faces -Z, text runs along +X) with x negated, as the glTF
## nodes are (content/space.gd).
extends RefCounted

## TMP_Text: a TextMeshPro in a perspective view sizes its text a tenth of a point per unit.
const WORLD_SCALE: float = 0.1
## HorizontalAlignmentOptions and VerticalAlignmentOptions.
const CENTER: int = 2
const RIGHT: int = 4
const MIDDLE: int = 512
const BOTTOM: int = 1024


## The mesh for `fields` (the component's) with `font` (TMP_FontAsset) in `rect` (the RectTransform's
## fields); null when nothing shows.
static func mesh(fields: Dictionary, font: Dictionary, rect: Dictionary) -> ArrayMesh:
	var text := _plain(String(fields.get("m_text", "")), int(fields.get("m_isRichText", 1)) != 0)
	var face: Dictionary = font.get("m_FaceInfo", {}) if font.get("m_FaceInfo") is Dictionary else {}
	var point_size := float(face.get("m_PointSize", 0.0))
	if text.strip_edges().is_empty() or point_size <= 0.0:
		return null
	var glyphs: Dictionary = {}
	for g: Variant in font.get("m_GlyphTable", []):
		if g is Dictionary:
			glyphs[int(g.get("m_Index", -1))] = g
	var characters: Dictionary = {}
	for c: Variant in font.get("m_CharacterTable", []):
		if c is Dictionary and glyphs.has(int(c.get("m_GlyphIndex", -1))):
			characters[int(c.get("m_Unicode", -1))] = glyphs[int(c.get("m_GlyphIndex", -1))]
	var atlas := Vector2(maxf(float(font.get("m_AtlasWidth", 1)), 1.0), maxf(float(font.get("m_AtlasHeight", 1)), 1.0))
	var size := float(fields.get("m_fontSize", 36.0))
	var scale := size / point_size * float(face.get("m_Scale", 1.0)) * WORLD_SCALE
	var em := size * 0.01 * WORLD_SCALE
	var spacing := float(fields.get("m_characterSpacing", 0.0)) * em
	var word_spacing := float(fields.get("m_wordSpacing", 0.0)) * em
	var line_height := float(face.get("m_LineHeight", point_size)) * scale + float(fields.get("m_lineSpacing", 0.0)) * em
	var space_advance := _advance(characters.get(32, {})) * scale

	# The text area: the rectangle about its pivot, less the margins (left, top, right, bottom).
	var w := _xy(rect.get("m_SizeDelta"), Vector2.ZERO)
	var pivot := _xy(rect.get("m_Pivot"), Vector2(0.5, 0.5))
	var margin: Dictionary = fields.get("m_margin", {}) if fields.get("m_margin") is Dictionary else {}
	var left := -pivot.x * w.x + float(margin.get("x", 0.0))
	var right := (1.0 - pivot.x) * w.x - float(margin.get("z", 0.0))
	var top := (1.0 - pivot.y) * w.y - float(margin.get("y", 0.0))
	var bottom := -pivot.y * w.y + float(margin.get("w", 0.0))
	var wraps := int(fields.get("m_enableWordWrapping", 1)) != 0 and right > left

	# Lines of [unicode, x] pairs, broken at newlines and, past the right edge, at the last space.
	var lines: Array = [[]]
	var widths: Array[float] = [0.0]
	var x := 0.0
	for ch in text:
		var code := ch.unicode_at(0)
		if code == 10:
			lines.append([])
			widths.append(0.0)
			x = 0.0
			continue
		var advance := _advance(characters[code]) * scale if characters.has(code) else space_advance
		advance += spacing + (word_spacing if code == 32 else 0.0)
		var line: Array = lines[-1]
		if wraps and code != 32 and x + advance > right - left and not line.is_empty():
			var cut := line.size() - 1
			while cut >= 0 and int(line[cut][0]) != 32:
				cut -= 1
			var carried: Array = line.slice(cut + 1) if cut >= 0 else []
			if cut >= 0:
				line.resize(cut)
			widths[-1] = _width(line, characters, scale, space_advance, spacing, word_spacing)
			var shift := float(carried[0][1]) if not carried.is_empty() else 0.0
			for pair: Array in carried:
				pair[1] = float(pair[1]) - shift
			lines.append(carried)
			widths.append(0.0)
			x = x - shift if not carried.is_empty() else 0.0
			line = lines[-1]
		line.append([code, x])
		x += advance
		widths[-1] = x

	var ascent := float(face.get("m_AscentLine", point_size)) * scale
	var descent := float(face.get("m_DescentLine", 0.0)) * scale
	var block := ascent - descent + line_height * float(lines.size() - 1)
	var vertical := int(fields.get("m_VerticalAlignment", 256))
	var first := top - ascent
	if vertical == MIDDLE:
		first = (top + bottom) * 0.5 + block * 0.5 - ascent
	elif vertical == BOTTOM:
		first = bottom - descent + line_height * float(lines.size() - 1)
	var horizontal := int(fields.get("m_HorizontalAlignment", 1))
	var color := _color(fields.get("m_fontColor"))

	var positions := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	for row in lines.size():
		var start := left
		if horizontal == CENTER:
			start = (left + right - widths[row]) * 0.5
		elif horizontal == RIGHT:
			start = right - widths[row]
		var baseline := first - line_height * float(row)
		for pair: Array in lines[row]:
			var glyph: Dictionary = characters.get(int(pair[0]), {})
			var metrics: Dictionary = glyph.get("m_Metrics", {}) if glyph.get("m_Metrics") is Dictionary else {}
			var place: Dictionary = glyph.get("m_GlyphRect", {}) if glyph.get("m_GlyphRect") is Dictionary else {}
			var gw := float(metrics.get("m_Width", 0.0))
			var gh := float(metrics.get("m_Height", 0.0))
			if gw <= 0.0 or gh <= 0.0:
				continue
			var x0 := start + float(pair[1]) + float(metrics.get("m_HorizontalBearingX", 0.0)) * scale
			var y1 := baseline + float(metrics.get("m_HorizontalBearingY", 0.0)) * scale
			var x1 := x0 + gw * scale
			var y0 := y1 - gh * scale
			var u0 := float(place.get("m_X", 0)) / atlas.x
			var v0 := float(place.get("m_Y", 0)) / atlas.y
			var u1 := (float(place.get("m_X", 0)) + float(place.get("m_Width", 0))) / atlas.x
			var v1 := (float(place.get("m_Y", 0)) + float(place.get("m_Height", 0))) / atlas.y
			var base := positions.size()
			for corner: Vector4 in [Vector4(x0, y0, u0, v0), Vector4(x0, y1, u0, v1), Vector4(x1, y1, u1, v1),
					Vector4(x1, y0, u1, v0)]:
				positions.append(Vector3(-corner.x, corner.y, 0.0))
				normals.append(Vector3(0.0, 0.0, -1.0))
				colors.append(color)
				uvs.append(Vector2(corner.z, corner.w))
				uv2s.append(Vector2(0.0, scale))
			indices.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	if positions.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


static func _advance(glyph: Variant) -> float:
	if not glyph is Dictionary:
		return 0.0
	var metrics: Variant = (glyph as Dictionary).get("m_Metrics")
	return float((metrics as Dictionary).get("m_HorizontalAdvance", 0.0)) if metrics is Dictionary else 0.0


static func _width(line: Array, characters: Dictionary, scale: float, space: float, spacing: float,
		word_spacing: float) -> float:
	if line.is_empty():
		return 0.0
	var last: Array = line[-1]
	var code := int(last[0])
	var advance := _advance(characters[code]) * scale if characters.has(code) else space
	return float(last[1]) + advance + spacing + (word_spacing if code == 32 else 0.0)


## The text without rich text tags (`<...>`), as shown.
static func _plain(text: String, rich: bool) -> String:
	if not rich:
		return text
	var tags := RegEx.create_from_string("<[^<>]*>")
	return tags.sub(text, "", true)


static func _xy(v: Variant, fallback: Vector2) -> Vector2:
	if not v is Dictionary:
		return fallback
	return Vector2(float((v as Dictionary).get("x", fallback.x)), float((v as Dictionary).get("y", fallback.y)))


static func _color(v: Variant) -> Color:
	if not v is Dictionary:
		return Color.WHITE
	var c: Dictionary = v
	return Color(float(c.get("r", 1.0)), float(c.get("g", 1.0)), float(c.get("b", 1.0)), float(c.get("a", 1.0)))
