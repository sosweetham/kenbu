## A Vivify map's asset bundle, made ready on the map loader's worker (main.gd `_load_level`): the
## bundle Kenbu can read is converted by tools/kenbu-import and kenbu-shader into
## user://content/unknown/<md5>/ once (content/loader.gd `install`), its checksum is held against the
## info's (Vivify AssetBundleManager.cs refuses a bundle whose CRC differs, and so does Kenbu), and
## the converted model is read without touching the GPU. game/vivify/scene.gd finishes it on the main
## thread. The last model read is kept, so a retry of the same map reads nothing again.
extends RefCounted

const Vivify = preload("res://maps/vivify.gd")
const ContentLoader = preload("res://content/loader.gd")
const Model = preload("res://content/model.gd")

static var _kept_dir: String = ""
static var _kept: Model = null
static var _lock: Mutex = Mutex.new()


## Fills `vivify.model`, or `vivify.problem` with why there is none. Blocking: run it on a worker.
static func prepare(vivify: Vivify) -> void:
	if vivify == null:
		return
	var found := vivify.bundle_file()
	var path := String(found[0])
	if path.is_empty():
		vivify.problem = "the song has no bundle Kenbu reads (%s)" % ", ".join(Vivify.BUNDLE_FILES)
		return
	var installed := ContentLoader.install(path)
	if not bool(installed.get("ok", false)):
		vivify.problem = "%s could not be read: %s" % [path.get_file(), installed.get("error", "")]
		return
	var dir := String(installed["dir"])
	var expected := int(found[1])
	var crc := checksum(dir)
	if expected >= 0 and crc != expected:
		vivify.problem = "%s has checksum %d, the info file says %d" % [path.get_file(), crc, expected]
		return
	_lock.lock()
	var kept := _kept if _kept_dir == dir else null
	_lock.unlock()
	if kept == null:
		kept = ContentLoader.load_model(dir)
		if kept == null:
			vivify.problem = "%s converted, but its model could not be loaded" % path.get_file()
			return
		_lock.lock()
		var old := _kept
		_kept_dir = dir
		_kept = kept
		_lock.unlock()
		# Its nodes are freed on the main thread, which no longer draws them. The lambda holds the
		# model until then: a bound method's Callable does not keep a RefCounted alive.
		if old != null:
			(func() -> void: old.release()).call_deferred()
	vivify.model = kept


## The CRC-32 of the converted bundle's unpacked data (kenbu-import's sidecar `source.crc`), -1 when
## the folder does not say.
static func checksum(dir: String) -> int:
	var text := FileAccess.get_file_as_string(dir.path_join("sidecar.json"))
	var sidecar: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not sidecar is Dictionary:
		return -1
	var source: Variant = (sidecar as Dictionary).get("source")
	var crc: Variant = (source as Dictionary).get("crc") if source is Dictionary else null
	return int(crc) if crc is float else -1


## Frees the kept model (main thread; main.gd at quit): nothing static may hold a GPU resource past
## the RenderingServer.
static func release() -> void:
	_lock.lock()
	var old := _kept
	_kept = null
	_kept_dir = ""
	_lock.unlock()
	if old != null:
		old.release()
