## Mipmaps for a converted model's textures that ship with one level. Unity samples such a texture
## at full size however far away it is drawn; seen from across the room or in the headset, alpha-cut
## hair breaks into black-and-white specks and skin shimmers. `complete` gives it a full chain on the
## loader's worker: the levels below the first are made from it, the alpha of a cut-out texture
## scaled per level so that as much of it passes a 0.5 cut-off as at full size (the alpha test a hair
## card's material makes), and a DXT texture's levels are compressed in its own format. The first
## level keeps the bundle's own bytes, so the texture still shows exactly what Unity shows up close.
extends RefCounted

## Smaller sides are lookup tables (ramps, gradients) read at computed coordinates, where a mip
## level chosen from screen derivatives would blur the table.
const MIN_SIDE: int = 64
## The alpha a cut-out material most often cuts at (Unity's _Cutoff default), 0..255.
const CUT: int = 128
## An alpha channel is a cut-out when at most this share of its texels is neither clear nor solid
## (alpha below 32 or from 224) and both kinds are there.
const MAX_SOFT_SHARE: float = 0.05
const MIN_KIND_SHARE: float = 0.01


## Whether `complete` would give a texture with sidecar entry `info` (content/loader.gd) mipmaps.
static func wanted(info: Dictionary) -> bool:
	return String(info.get("kind", "2d")) == "2d" and int(info.get("mips", 1)) <= 1 \
		and int(info.get("filter", 1)) != 0 \
		and mini(int(info.get("width", 0)), int(info.get("height", 0))) >= MIN_SIDE


## Gives `image` (the texture `info` describes) its mipmaps when `wanted`, and records them in
## `info["mips"]` so that its samplers filter between levels. Blocking: run it on a worker.
static func complete(image: Image, info: Dictionary) -> void:
	if not wanted(info) or image.has_mipmaps() or mini(image.get_width(), image.get_height()) < MIN_SIDE:
		return
	var format := image.get_format()
	if format == Image.FORMAT_DXT1 or format == Image.FORMAT_DXT5:
		_complete_dxt(image, info)
	elif not image.is_compressed() and image.generate_mipmaps() == OK:
		if format == Image.FORMAT_RGBA8:
			_keep_coverage(image)
		info["mips"] = image.get_mipmap_count() + 1


## `complete` for a DXT1 or DXT5 image: the levels are made from its decoded pixels and compressed
## as Godot's S3TC compressor picks from the first level (DXT1 without alpha, DXT5 with); a DXT5
## texture whose alpha is all opaque gets a texel of that level, which the bundle's bytes replace, at
## 254 so that it stays DXT5. When the format would
## still change the image is left as it came.
static func _complete_dxt(image: Image, info: Dictionary) -> void:
	var format := image.get_format()
	var w := image.get_width()
	var h := image.get_height()
	var first := image.get_data()
	var levels := image.duplicate() as Image
	if levels.decompress() != OK:
		return
	levels.convert(Image.FORMAT_RGBA8)
	var cut_out := levels.detect_alpha() != Image.ALPHA_NONE
	if levels.generate_mipmaps() != OK:
		return
	if cut_out:
		_keep_coverage(levels)
	elif format == Image.FORMAT_DXT5:
		var data := levels.get_data()
		data[3] = 254
		levels.set_data(w, h, true, Image.FORMAT_RGBA8, data)
	var source := Image.COMPRESS_SOURCE_SRGB if bool(info.get("srgb", true)) else Image.COMPRESS_SOURCE_GENERIC
	if levels.compress(Image.COMPRESS_S3TC, source) != OK or levels.get_format() != format \
			or levels.get_mipmap_offset(1) != first.size():
		return
	image.set_data(w, h, true, format, first + levels.get_data().slice(first.size()))
	info["mips"] = image.get_mipmap_count() + 1


## Scales each mip level's alpha so that the share of texels at or above CUT is the full-size
## image's (alpha-to-coverage preserving mipmaps: Castaño, "Computing Alpha Mipmaps", 2010), when the
## alpha channel is a cut-out. Averaging thins cut-out strands level by level until they vanish.
static func _keep_coverage(image: Image) -> void:
	var data := image.get_data()
	var w := image.get_width()
	var h := image.get_height()
	var base := _histogram(data, 0, w * h)
	var texels := float(w * h)
	var clear := 0
	var solid := 0
	for a in 32:
		clear += base[a]
	for a in range(224, 256):
		solid += base[a]
	var soft := texels - clear - solid
	if soft > MAX_SOFT_SHARE * texels or clear < MIN_KIND_SHARE * texels or solid < MIN_KIND_SHARE * texels:
		return
	var covered := 0
	for a in range(CUT, 256):
		covered += base[a]
	for level in range(1, image.get_mipmap_count() + 1):
		var start := image.get_mipmap_offset(level)
		var count := maxi(w >> level, 1) * maxi(h >> level, 1)
		var hist := _histogram(data, start, count)
		var want := int(round(float(covered) / texels * count))
		if want <= 0:
			continue
		# The alpha above which `want` texels lie becomes CUT.
		var above := 0
		var threshold := 255
		while threshold > 0 and above + hist[threshold] < want:
			above += hist[threshold]
			threshold -= 1
		if threshold <= 0 or threshold == CUT:
			continue
		var scale := float(CUT) / float(threshold)
		var lut := PackedByteArray()
		lut.resize(256)
		for a in 256:
			lut[a] = mini(int(round(a * scale)), 255)
		var i := start + 3
		var end := start + count * 4
		while i < end:
			data[i] = lut[data[i]]
			i += 4
	image.set_data(w, h, true, Image.FORMAT_RGBA8, data)


## Counts of each alpha value among `count` RGBA8 texels from byte `start` of `data`.
static func _histogram(data: PackedByteArray, start: int, count: int) -> PackedInt32Array:
	var hist := PackedInt32Array()
	hist.resize(256)
	var i := start + 3
	var end := start + count * 4
	while i < end:
		hist[data[i]] += 1
		i += 4
	return hist
