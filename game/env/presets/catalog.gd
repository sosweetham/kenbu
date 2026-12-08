## The environment presets to choose from: Eclipse (Kenbu's own world, game/world.gd), Kenbu's built
## presets in res://assets/environments/<id>/ (written by tools/env_presets.gd), and a player's own,
## each a folder in user://environments/ with a glTF scene and its preset.json
## (docs/ARCHITECTURE.md, "Environment presets"). An id is "kenbu/<folder>" or "user/<folder>";
## ui/settings.gd `environment` keeps the player's choice, and main.gd loads it (`load_async`).
extends RefCounted

const GltfPreset = preload("res://game/env/presets/gltf_preset.gd")
const Sidecar = preload("res://game/env/presets/sidecar.gd")

const ECLIPSE: String = "kenbu/eclipse"
const BUILT_IN_DIR: String = "res://assets/environments"
const USER_ROOT: String = "user://environments"
## Kenbu's own presets in the order they are offered, after Eclipse.
const BUILT_IN: PackedStringArray = ["foundry", "orrery", "nave", "transit"]
const ECLIPSE_INFO: Dictionary = {
	"id": ECLIPSE, "name": "Eclipse", "author": "Kenbu", "preview": "",
	"about": "A still night under an eclipsed moon: fans of light, halo arcs and blades of light.",
}

## Where players' presets are read from; tests point it elsewhere.
static var user_dir: String = USER_ROOT
## id -> why the preset could not be shown when it was last loaded.
static var _problems: Dictionary = {}
## id -> what was left out of it when it was last built (parts hidden from the view down the lanes).
static var _notes: Dictionary = {}
## id -> what `describe` last read of its sidecar, and the sidecar's modified time and size then, so the
## settings page's refreshes read it again only when it changes.
static var _described: Dictionary = {}


static func dir_of(id: String) -> String:
	if id.begins_with("kenbu/"):
		return BUILT_IN_DIR.path_join(id.substr(6))
	if id.begins_with("user/"):
		return user_dir.path_join(id.substr(5))
	return ""


## Whether `id` names a preset that can be offered (its folder has a preset.json), Eclipse always.
static func is_installed(id: String) -> bool:
	if id == ECLIPSE:
		return true
	var dir := dir_of(id)
	return not dir.is_empty() and not id.get_file().is_empty() and FileAccess.file_exists(dir.path_join(Sidecar.FILE))


## Every preset's id: Eclipse, Kenbu's in BUILT_IN order, then the player's by folder name.
static func installed() -> PackedStringArray:
	var out := PackedStringArray([ECLIPSE])
	for folder in BUILT_IN:
		if is_installed("kenbu/" + folder):
			out.append("kenbu/" + folder)
	if DirAccess.dir_exists_absolute(user_dir):
		var folders := Array(DirAccess.get_directories_at(user_dir))
		folders.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
		for folder: String in folders:
			if FileAccess.file_exists(user_dir.path_join(folder).path_join(Sidecar.FILE)):
				out.append("user/" + folder)
	return out


## {id, name, author, about, preview (a picture's full path or ""), problem ("" when it can be
## shown), note (what was left out of it when it last stood, or "")}.
static func describe(id: String) -> Dictionary:
	if id == ECLIPSE or not is_installed(id):
		var eclipse := ECLIPSE_INFO.duplicate()
		eclipse.preview = BUILT_IN_DIR.path_join("eclipse/preview.png")
		eclipse.problem = "" if id == ECLIPSE else "it is not installed"
		eclipse.note = ""
		return eclipse
	var path := dir_of(id).path_join(Sidecar.FILE)
	var file := FileAccess.open(path, FileAccess.READ)
	var stamp := "%d/%d" % [FileAccess.get_modified_time(path), file.get_length() if file != null else -1]
	var read: Dictionary = _described.get(id, {})
	if read.is_empty() or String(read.stamp) != stamp:
		var sidecar := Sidecar.read(dir_of(id))
		read = {"stamp": stamp, "name": sidecar.get("name", id.get_file()), "author": sidecar.get("author", ""),
			"about": sidecar.get("about", ""), "preview": sidecar.get("preview", ""),
			"problem": "" if sidecar.ok else String(sidecar.problem)}
		_described[id] = read
	return {"id": id, "name": read.name, "author": read.author, "about": read.about, "preview": read.preview,
		"problem": read.problem if not String(read.problem).is_empty() else String(_problems.get(id, "")),
		"note": String(_notes.get(id, ""))}


## Reads preset `id` on a worker and calls `done` on the main thread with the built preset
## (gltf_preset.gd, not yet in the tree), or null when it cannot be shown (`describe` then says
## why). Eclipse is null too: it is the world itself.
static func load_async(id: String, done: Callable) -> void:
	if id == ECLIPSE or not is_installed(id):
		done.call_deferred(null)
		return
	var dir := dir_of(id)
	var user := id.begins_with("user/")
	# WorkerThreadPool keeps every task, and what its callable holds, until someone waits on it.
	var task: Array[int] = [-1]
	task[0] = WorkerThreadPool.add_task(func() -> void:
		var prepared := GltfPreset.prepare(dir, user)
		var complete := func() -> void:
			WorkerThreadPool.wait_for_task_completion(task[0])
			done.call(build(prepared, id))
		complete.call_deferred(), false, "Load environment")


## Reads and builds preset `id` on this thread: the preset, or null (`describe` then says why).
static func load_now(id: String) -> Node3D:
	if id == ECLIPSE or not is_installed(id):
		return null
	return build(GltfPreset.prepare(dir_of(id), id.begins_with("user/")), id)


## The preset `prepared` (gltf_preset.gd `prepare`) built, or null, noting why.
static func build(prepared: Dictionary, id: String) -> Node3D:
	if not bool(prepared.get("ok", false)):
		_problems[id] = String(prepared.get("problem", "it cannot be read"))
		push_warning("The environment %s cannot be shown: %s." % [id, _problems[id]])
		return null
	_problems.erase(id)
	var preset: Node3D = GltfPreset.new()
	preset.call(&"build", prepared, id)
	var hidden := int(preset.get(&"hidden_parts"))
	_notes.erase(id)
	if hidden > 0:
		_notes[id] = "%d %s hidden: %s the view down the lanes." % [hidden, "part" if hidden == 1 else "parts",
			"it crosses" if hidden == 1 else "they cross"]
	for text: String in preset.get(&"warnings"):
		push_warning("Environment %s: %s." % [id, text])
	return preset
