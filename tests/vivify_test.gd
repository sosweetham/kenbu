## Vivify (maps/vivify.gd, game/vivify/): the reader on events worked by hand (kinds, times, Godot
## space, properties, what is skipped, which note prefab a note takes); Vivify counted as supported;
## the library's two Vivify maps through the loader (SONGS_DIR, default ~/projs/bs-levels): what each
## asks for, Lifelike's missing bundle, and Turret Orchestra's bundle converted (tools/bin must be
## built), checked against its info checksum, its prefabs placed, shown and removed at their times and
## moved by their tracks, a global property animated and put back, its note prefabs pooled, and a
## paused play quit taking its scene out of the world.
## Run: godot --headless --xr-mode off --path . --script res://tests/vivify_test.gd
extends SceneTree

const Beatmap = preload("res://maps/beatmap.gd")
const Vivify = preload("res://maps/vivify.gd")
const Points = preload("res://maps/points.gd")
const Tempo = preload("res://maps/tempo.gd")
const Loader = preload("res://maps/loader.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const ContentLoader = preload("res://content/loader.gd")
const VivifyBundle = preload("res://game/vivify/bundle.gd")
const VivifyScene = preload("res://game/vivify/scene.gd")
const Model = preload("res://content/model.gd")
const Game = preload("res://game/game.gd")
const Song = preload("res://maps/song.gd")
const VivifyPost = preload("res://maps/vivify_post.gd")
const Post = preload("res://game/vivify/post.gd")
const PostEffect = preload("res://game/vivify/post_effect.gd")
const BlitShader = preload("res://game/vivify/blit_shader.gd")
const Layers = preload("res://game/layers.gd")
const ChromaStage = preload("res://game/chroma/stage.gd")
const Shaders = preload("res://content/shaders.gd")

const EPSILON: float = 0.001
const CONTENT_DIR: String = "user://vivify_test_content"
const TURRET: String = "4a2b3"
const LIFELIKE: String = "43a25"
## The AudioServer lets a freed play's playback go on a later mix (tests/flow_test.gd); 250 ms left
## it leaked at exit here, 500 ms did not in four runs (4.7.2 headless).
const AUDIO_SETTLE_MS: int = 500

var _failures: int = 0
var _checks: int = 0
var _started: bool = false
var _errors: ErrorCounter = ErrorCounter.new()


## A script error aborts the function it happens in and the run still exits 0: counted, it fails.
class ErrorCounter:
	extends Logger
	var count: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			count += 1


func _initialize() -> void:
	OS.add_logger(_errors)


func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_check_reader()
	_check_post_reader()
	_check_blit_shader()
	_check_post_plan()
	_check_support()
	var songs_dir := OS.get_environment("SONGS_DIR")
	if songs_dir.is_empty():
		songs_dir = OS.get_environment("HOME").path_join("projs/bs-levels")
	_check_lifelike(songs_dir)
	_check_turret(songs_dir)
	_expect(_errors.count == 0, "%d script errors while testing" % _errors.count)
	print("vivify_test: %d checks, %d failures" % [_checks, _failures])
	create_timer(AUDIO_SETTLE_MS / 1000.0).timeout.connect(quit.bind(1 if _failures > 0 else 0))
	return false


func _points(raw: Variant, kind: int, unit: float, position: bool) -> Variant:
	return Points.compile(raw, kind, unit, {}, [], position)


## 120 BPM: a beat is half a second.
func _check_reader() -> void:
	var beatmap := Beatmap.new()
	beatmap.tempo = Tempo.from_bpm_changes(120.0)
	beatmap.track_names = PackedStringArray(["Notes", "Thing"])
	var events := [
		{"b": 2.0, "t": "InstantiatePrefab", "d": {"asset": "Assets/Box.prefab", "id": "box", "track": "Thing",
			"position": [1.0, 2.0, 3.0], "localRotation": [0.0, 90.0, 0.0], "scale": [2.0, 2.0, 2.0]}},
		{"b": 4.0, "t": "DestroyObject", "d": {"id": ["box", "other"]}},
		{"b": 1.0, "t": "SetMaterialProperty", "d": {"asset": "assets/m.mat", "duration": 2.0, "easing": "easeInQuad",
			"properties": [{"id": "_Glow", "type": "Float", "value": [[0.0, 0.0], [1.0, 1.0]]},
				{"id": "_Tint", "type": "Color", "value": [1.0, 0.5, 0.25, 1.0]},
				{"id": "_Tex", "type": "Texture", "value": "x"}]}},
		{"b": 0.0, "t": "SetGlobalProperty", "d": {"properties": [{"id": "_Dir", "type": "Vector", "value": [1.0, 2.0, 3.0, 4.0]},
			{"id": "_Kw", "type": "Keyword", "value": true}]}},
		{"b": 0.0, "t": "AssignObjectPrefab", "d": {"loadMode": "Additive", "colorNotes": {"track": "Notes",
			"asset": "assets/a.prefab", "anyDirectionAsset": "assets/d.prefab", "debrisAsset": "assets/c.prefab"},
			"saber": {"type": "Both", "asset": "assets/s.prefab", "trailAsset": "assets/t.mat",
				"trailTopPos": [0.0, 0.0, 0.975], "trailDuration": 0.2}}},
		{"b": 8.0, "t": "AssignObjectPrefab", "d": {"colorNotes": {"track": "Notes", "asset": "assets/b.prefab"},
			"burstSliders": {"track": "Notes", "asset": null}, "saber": {"type": "Right", "asset": null}}},
		{"b": 2.0, "t": "SetAnimatorProperty", "d": {"id": "box", "duration": 2.0, "properties": [
			{"id": "open", "type": "Bool", "value": true}, {"id": "go", "type": "Trigger", "value": true},
			{"id": "speed", "type": "Float", "value": [[0.0, 0.0], [2.0, 1.0]]}]}},
		{"b": 0.0, "t": "Blit", "d": {"asset": "x"}},
		{"b": 0.0, "t": "SetRenderingSettings", "d": {"renderSettings": {"fog": true}}},
		{"b": 0.0, "t": "SetAnimatorProperty", "d": {"id": "a", "properties": []}},
	]
	var v := Vivify.read(events, beatmap, "/nowhere", {"windows2019": 7}, _points) as Vivify
	_expect_eq("events read", v.events.size(), 5)
	_expect_eq("sorted: global first", v.events[0].kind, Vivify.Kind.GLOBAL)
	var make: Vivify.Event = v.events[2]
	_expect_eq("instantiate kind", make.kind, Vivify.Kind.INSTANTIATE)
	_expect_near("instantiate time", make.time, 1.0)
	_expect_eq("asset lower case", make.asset, "assets/box.prefab")
	_expect_eq("position mirrored", make.position, Vector3(1.0, 2.0, -3.0))
	_expect(make.has_local_rotation and not make.has_rotation, "local rotation only")
	_expect(make.local_rotation.is_equal_approx(Points.unity_euler(Vector3(0.0, 90.0, 0.0))), "local rotation converted")
	_expect_eq("instance track", make.tracks, PackedInt32Array([1]))
	_expect_eq("destroy ids", v.events[4].ids, PackedStringArray(["box", "other"]))
	var animator: Vivify.Event = v.events[3]
	_expect_eq("animator kind", animator.kind, Vivify.Kind.ANIMATOR)
	_expect_eq("animator id", animator.ids, PackedStringArray(["box"]))
	_expect_eq("animator properties", animator.animator_properties.size(), 3)
	_expect_eq("bool constant", animator.animator_properties[0].value, true)
	_expect_eq("trigger type", animator.animator_properties[1].type, Vivify.AnimatorType.TRIGGER)
	_expect(animator.animator_properties[2].points != null, "animated float over the duration")
	var material: Vivify.Event = v.events[1]
	_expect_near("material duration in seconds", material.duration, 1.0)
	_expect_eq("texture property dropped", material.properties.size(), 2)
	_expect(material.properties[0].points != null, "animated float is a curve")
	_expect_eq("constant colour", material.properties[1].value, Color(1.0, 0.5, 0.25, 1.0))
	var global: Vivify.Event = v.events[0]
	_expect_eq("vector stays Unity's", global.properties[0].value, Vector4(1.0, 2.0, 3.0, 4.0))
	_expect_eq("keyword dropped", global.properties.size(), 1)
	# Entries: notes a, dots d, debris c, two sabers and two trails at 0; notes b and chains null at 8,
	# then the right saber null.
	_expect_eq("object prefab entries", v.object_prefabs.size(), 10)
	var notes := PackedInt32Array([0])
	var first := v.look_for(Vivify.Target.COLOR_NOTES, notes, 3.0)
	_expect(first >= 0 and v.look(first).assets == PackedStringArray(["assets/a.prefab"]), "additive note look")
	_expect(not v.look(first).hide_original, "additive keeps the game's own note")
	var second := v.look_for(Vivify.Target.COLOR_NOTES, notes, 5.0)
	_expect(v.look(second).assets == PackedStringArray(["assets/b.prefab"]) and v.look(second).hide_original,
		"Single replaces the set and hides the game's note")
	_expect_eq("note on another track", v.look_for(Vivify.Target.COLOR_NOTES, PackedInt32Array([1]), 5.0), -1)
	_expect_eq("same set, same look", v.look_for(Vivify.Target.COLOR_NOTES, PackedInt32Array([0, 1]), 5.0), second)
	var dot := v.look_for(Vivify.Target.ANY_DIRECTION, notes, 5.0)
	_expect(v.look(dot).assets == PackedStringArray(["assets/d.prefab"]), "dots keep their own assignment")
	var debris := v.look_for(Vivify.Target.NOTE_DEBRIS, notes, 1.0)
	_expect(debris >= 0 and v.look(debris).assets == PackedStringArray(["assets/c.prefab"]), "debris look")
	_expect_eq("null chain heads show the game's own", v.look_for(Vivify.Target.CHAIN_HEADS, notes, 5.0), -1)
	_expect_eq("assignment times", v.assign_times, PackedFloat64Array([0.0, 4.0]))
	var left: Array = v.hand_timeline(Vivify.Target.LEFT_SABER)
	_expect_eq("left saber changes once", left.size(), 1)
	_expect(v.look(int(left[0][1])).assets == PackedStringArray(["assets/s.prefab"]), "left saber prefab")
	var right: Array = v.hand_timeline(Vivify.Target.RIGHT_SABER)
	_expect_eq("right saber back to the game's at beat 8", right.size(), 2)
	_expect_near("at its time", float(right[1][0]), 4.0)
	_expect(not v.look(int(right[1][1])).hide_original, "a Single null shows the game's saber")
	var trail: Array = v.hand_timeline(Vivify.Target.RIGHT_TRAIL)
	var trail_entry := v.object_prefabs[v.look(int(trail[0][1])).entries[0]]
	_expect_eq("trail top", trail_entry.top, Vector3(0.0, 0.0, 0.975))
	_expect_near("trail duration", trail_entry.seconds, 0.2)
	# customEvents need not be in time order: the later assignment in time wins, not the later in the file.
	var unsorted := Vivify.read([events[5], events[4]], beatmap, "/nowhere", {}, _points) as Vivify
	var late := unsorted.look_for(Vivify.Target.COLOR_NOTES, notes, 5.0)
	_expect(unsorted.look(late).assets == PackedStringArray(["assets/b.prefab"]), "unsorted: the later in time wins")
	for key: String in ["SetRenderingSettings renderSettings.fog", "texture properties", "keyword properties"]:
		_expect(v.skipped.has(key), "skipped lists " + key)
	for key: String in ["Blit", "SetAnimatorProperty", "AssignObjectPrefab saber"]:
		_expect(not v.skipped.has(key), key + " is played")
	_expect_eq("a blit read", v.post.blits.size(), 1)
	_expect_eq("no bundle in the folder", v.bundle_file()[0], "")


## Blit, CreateScreenTexture, DestroyTexture, CreateCamera, SetCameraProperty and SetRenderingSettings
## at 120 BPM.
func _check_post_reader() -> void:
	var beatmap := Beatmap.new()
	beatmap.tempo = Tempo.from_bpm_changes(120.0)
	beatmap.track_names = PackedStringArray(["Hidden"])
	var events := [
		{"b": 2.0, "t": "Blit", "d": {"asset": "Assets/Warm.mat", "duration": 4.0, "priority": 3, "pass": 1,
			"order": "BeforeAlpha", "source": "_Tex", "destination": ["_Main", "_Other"],
			"properties": [{"id": "_Warmth", "type": "Float", "value": 0.5}]}},
		{"b": 0.0, "t": "Blit", "d": {}},
		{"b": 1.0, "t": "CreateScreenTexture", "d": {"id": "_Tex", "xRatio": 2.0, "width": 512, "colorFormat": "RHalf",
			"filterMode": "Point"}},
		{"b": 3.0, "t": "DestroyTexture", "d": {"id": "_Tex"}},
		{"b": 1.0, "t": "CreateCamera", "d": {"id": "Cam", "texture": "_CamTex", "depthTexture": "_CamDepth",
			"properties": {"culling": {"track": "Hidden", "whitelist": true}}}},
		{"b": 0.5, "t": "SetCameraProperty", "d": {"properties": {"depthTextureMode": ["Depth", "MotionVectors"],
			"clearFlags": "SolidColor", "backgroundColor": [1.0, 0.0, 0.0], "mainEffect": false}}},
		{"b": 0.0, "t": "SetRenderingSettings", "d": {"renderSettings": {"ambientIntensity": 2.0,
			"ambientEquatorColor": [0.5, 0.5, 0.5, 1.0], "skybox": "x"}, "qualitySettings": {"shadows": 1, "shadowCascades": 2, "nonsense": 2, "pixelLightCount": 2}}},
	]
	var v := Vivify.read(events, beatmap, "/nowhere", {}, _points) as Vivify
	var post := v.post
	_expect_eq("blits", post.blits.size(), 2)
	var blit := post.blits[0]
	_expect_near("blit time", blit.time, 1.0)
	_expect_near("blit duration in seconds", blit.duration, 2.0)
	_expect_eq("blit asset lower case", blit.asset, "assets/warm.mat")
	_expect_eq("blit priority", blit.priority, 3)
	_expect_eq("blit pass", blit.pass_index, 1)
	_expect_eq("blit order", blit.order, VivifyPost.Order.BEFORE_ALPHA)
	_expect_eq("blit source", blit.source, "_Tex")
	_expect_eq("blit destinations", blit.destinations, PackedStringArray(["_Main", "_Other"]))
	var plain := post.blits[1]
	_expect(plain.asset.is_empty() and plain.duration == 0.0 and plain.pass_index == -1, "a bare blit copies once")
	_expect_eq("defaults: AfterMainEffect", plain.order, VivifyPost.Order.AFTER_MAIN_EFFECT)
	_expect_eq("defaults: the image", plain.source, "_Main")
	_expect_eq("screen textures", post.textures.size(), 1)
	var texture := post.textures[0]
	_expect_near("texture ends at its DestroyTexture", texture.end, 1.5)
	_expect_near("texture ratio", texture.x_ratio, 2.0)
	_expect_eq("texture width", texture.width, 512)
	_expect_eq("texture format", texture.format, "RHalf")
	_expect_eq("texture filter", texture.filter, VivifyPost.Filter.POINT)
	_expect_eq("cameras", post.cameras.size(), 1)
	_expect_eq("camera depth texture", post.cameras[0].depth_texture, "_CamDepth")
	_expect_eq("camera properties: SetCameraProperty and CreateCamera's", post.camera_properties.size(), 2)
	var main := post.camera_properties[0]
	_expect(main.id == "_Main" and main.depth_mode == 5, "depth texture flags combined")
	_expect_eq("solid colour", main.clear, VivifyPost.Clear.SOLID_COLOR)
	_expect_eq("background", main.background, Color(1.0, 0.0, 0.0, 1.0))
	_expect(main.has_main_effect and main.main_effect == false and not main.has_bloom, "main effect off")
	var culling := post.camera_properties[1]
	_expect(culling.id == "Cam" and culling.whitelist and culling.culling_tracks == PackedInt32Array([0]),
		"CreateCamera's culling")
	# The Blit's properties and SetRenderingSettings are material and global property events.
	var kinds := {}
	for event in v.events:
		kinds[event.kind] = event
	_expect(kinds.has(Vivify.Kind.MATERIAL) and kinds[Vivify.Kind.MATERIAL].asset == "assets/warm.mat",
		"the blit's properties go on its material")
	var settings: Vivify.Event = kinds.get(Vivify.Kind.GLOBAL)
	_expect(settings != null, "rendering settings become globals")
	if settings != null:
		var by_name := {}
		for property in settings.properties:
			by_name[String(property.name)] = property.value
		_expect_near("ambient intensity alone keeps Beat Saber's black ambient",
			(by_name.get("unity_SHAr", Vector4.ONE) as Vector4).w, 0.0)
		var equator: Color = by_name.get("unity_AmbientEquator", Color.BLACK)
		_expect_near("equator colour made linear", equator.r, Color(0.5, 0.5, 0.5).srgb_to_linear().r)
		_expect_eq("pixelLightCount is played", by_name.get(String(VivifyPost.PIXEL_LIGHT_COUNT)), 2.0)
		_expect_eq("shadows are played", by_name.get(VivifyPost.SHADOW_PREFIX + "shadows"), 1.0)
	_expect(not v.skipped.has("SetRenderingSettings qualitySettings.shadows"), "shadows are not counted as skipped")
	for key: String in ["SetRenderingSettings renderSettings.skybox", "SetRenderingSettings qualitySettings.shadowCascades"]:
		_expect(v.skipped.has(key), "not played: " + key)
	_expect(not v.skipped.has("SetRenderingSettings qualitySettings.nonsense"), "keys Vivify ignores are not counted")


## A translated pass as blit GLSL, and a block member written as std140 wants it.
func _check_blit_shader() -> void:
	var code := """shader_type spatial;
render_mode unshaded, blend_mix;
#define KENBU_GLOW(c) (c).a
uniform sampler2D _MainTex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D _CameraDepthTexture : hint_depth_texture, filter_nearest;
uniform float _Warmth = 0.0;
uniform vec4 _Tint : source_color = vec4(1.0);
uniform vec4 _Rows[3];
uniform mat4 _Space;
varying vec4 vs_TEXCOORD0;
const float GLOW_ENERGY = 2.0;
void kenbu_vs(in mat4 unity_MatrixVP, in vec4 v0, out vec4 o0) {
	o0 = unity_MatrixVP * v0;
}
void kenbu_fs(in vec4 v0, out vec4 o0) {
	if (v0.x < 0.0) { discard; }
	o0 = texture(_MainTex, v0.xy) * _Warmth;
}
void vertex() {
	mat4 unity_MatrixVP = PROJECTION_MATRIX * VIEW_MATRIX * KENBU_MIRROR_Z;
	vec4 v0 = vec4(-VERTEX.x, VERTEX.y, VERTEX.z, 1.0);
	vec4 o1;
	kenbu_vs(unity_MatrixVP, v0, o1);
	POSITION = o1;
	vs_TEXCOORD0 = vec4(UV, 0.0, 1.0);
}
void fragment() {
	vec4 v0 = vs_TEXCOORD0;
	vec4 o0;
	kenbu_fs(v0, o0);
#ifdef KENBU_NO_GLOW
	ALBEDO = o0.rgb;
#else
	ALBEDO = kenbu_glowing(o0.rgb, KENBU_GLOW(o0));
#endif
}
"""
	var r := BlitShader.convert(code)
	_expect(bool(r.get("ok", false)), "a translated pass converts: " + String(r.get("error", "")))
	if not bool(r.get("ok", false)):
		return
	var vertex: String = r.vertex
	var fragment: String = r.fragment
	_expect(vertex.begins_with("#version 450") and fragment.begins_with("#version 450"), "GLSL 450")
	_expect(vertex.contains("kb_proj * kb_view * KENBU_MIRROR_Z") and vertex.contains("kb_position = o1;"),
		"the vertex stage runs through the blit's matrices")
	_expect(not vertex.contains("kenbu_fs(") and not fragment.contains("void kenbu_vs("), "each stage keeps its function")
	_expect(fragment.contains("kb_out = o0;") and not fragment.contains("ALBEDO"), "the pixel stage writes SV_Target0")
	_expect(fragment.contains("layout(location = 0) in vec4 vs_TEXCOORD0;"), "varyings linked")
	_expect(fragment.contains("#define KENBU_GLOW(c) (c).a"), "defines kept")
	var block: Array = r.block
	_expect_eq("block members", block.size(), 4)
	_expect_eq("offsets at 16-byte boundaries", block.map(func(m: Dictionary) -> int: return m.offset), [16, 32, 48, 96])
	_expect_eq("block size", r.block_size, 160)
	var samplers: Array = r.samplers
	_expect_eq("samplers after the blocks", samplers.map(func(s: Dictionary) -> int: return s.binding), [2, 3])
	var bytes := PackedByteArray()
	bytes.resize(int(r.block_size))
	BlitShader.encode(bytes, block[0], 0.25)
	BlitShader.encode(bytes, block[1], Color(0.5, 1.0, 0.0, 1.0))
	BlitShader.encode(bytes, block[2], PackedVector4Array([Vector4(1, 2, 3, 4), Vector4(5, 6, 7, 8)]))
	_expect_near("float written", bytes.decode_float(16), 0.25)
	_expect_near("source_color linearised", bytes.decode_float(32), Color(0.5, 0.5, 0.5).srgb_to_linear().r)
	_expect_near("array element 1", bytes.decode_float(64), 5.0)
	_expect_near("missing element zero", bytes.decode_float(80), 0.0)
	var lanes := PackedByteArray()
	lanes.resize(16)
	BlitShader.encode(lanes, {"name": "v", "type": "vec3", "array": 0, "offset": 0, "color": false}, Vector3(1, 2, 3))
	_expect_eq("vec3 lanes", [lanes.decode_float(0), lanes.decode_float(4), lanes.decode_float(8)], [1.0, 2.0, 3.0])
	BlitShader.encode(lanes, {"name": "i", "type": "ivec2", "array": 0, "offset": 0, "color": false}, 7)
	_expect_eq("a scalar fills an ivec2's first lane", [lanes.decode_s32(0), lanes.decode_s32(4)], [7, 0])
	# Vivify's _StereoActiveEye (kenbu-shader builtins.rs) compares against Godot's view constants.
	var eye_code := code.replace("	kenbu_fs(v0, o0);",
		"	kenbu_fs(v0, o0);\n	o0.x += (VIEW_INDEX == VIEW_RIGHT ? 1.0 : 0.0);")
	var eye := BlitShader.convert(eye_code)
	_expect(bool(eye.get("ok", false)) and String(eye.get("fragment", "")).contains("(int(kb_clock.y) == 1 ? 1.0 : 0.0)"),
		"a blit's eye test becomes the drawn view's")
	# A global's right-eye twin (emit.rs per_eye) is fed as its global, which a blit binds per view: a
	# declared screen texture's, and the image's for a _MainTex the shader's Properties leave out.
	var twin_code := code.replace("#define KENBU_GLOW(c) (c).a", "#define KENBU_GLOW(c) (c).a\n#define KENBU_MIRROR_Z mat4(1.0)\n#define KENBU_NO_GLOW")
	twin_code = twin_code.replace("uniform float _Warmth",
		"uniform sampler2D _MainTex_kenbu_eye1;\nuniform sampler2D _R;\nuniform sampler2D _R_kenbu_eye1;\nuniform float _Warmth")
	twin_code = twin_code.replace("	o0 = texture(_MainTex, v0.xy) * _Warmth;",
		"	o0 = (unity_StereoEyeIndex == 1 ? texture(_MainTex_kenbu_eye1, v0.xy) : texture(_MainTex, v0.xy)) * _Warmth;\n"
		+ "	o0 += (unity_StereoEyeIndex == 1 ? texture(_R_kenbu_eye1, v0.xy) : texture(_R, v0.xy));")
	twin_code = twin_code.replace("void kenbu_fs(in vec4 v0, out vec4 o0) {",
		"void kenbu_fs(in int unity_StereoEyeIndex, in vec4 v0, out vec4 o0) {")
	twin_code = twin_code.replace("	kenbu_fs(v0, o0);",
		"	int unity_StereoEyeIndex = int(VIEW_INDEX);\n	kenbu_fs(unity_StereoEyeIndex, v0, o0);")
	var twin_material := ShaderMaterial.new()
	twin_material.shader = Shader.new()
	twin_material.shader.code = twin_code
	var uniforms := [{"name": "_MainTex", "role": "global"}, {"name": "_MainTex_kenbu_eye1", "role": "global"},
		{"name": "_R", "role": "global"}, {"name": "_R_kenbu_eye1", "role": "global"}]
	var twin_program := Post.program_for(twin_material, uniforms, {}, PackedStringArray(["_R"]))
	_expect(not twin_program.failed, "a pass with twins converts: " + twin_program.error)
	var feeds := {}
	for s: Dictionary in twin_program.samplers:
		feeds[String(s.name)] = [int(s.feed), String(s.id)]
	_expect_eq("the right eye's screen texture is the declared one", feeds.get("_R_kenbu_eye1"),
		[PostEffect.Feed.NAMED, "_R"])
	_expect_eq("the left eye's too", feeds.get("_R"), [PostEffect.Feed.NAMED, "_R"])
	_expect_eq("the right eye's _MainTex is the image", feeds.get("_MainTex_kenbu_eye1"),
		[PostEffect.Feed.SOURCE, "_MainTex"])


## What runs when (ApplyPostProcessing, RenderImage's order), screen textures' lives, camera properties
## and culling, on the main thread with copies only (no bundle).
func _check_post_plan() -> void:
	var beatmap := Beatmap.new()
	beatmap.tempo = Tempo.from_bpm_changes(60.0)
	beatmap.track_names = PackedStringArray(["Culled"])
	var events := [
		{"b": 1.0, "t": "Blit", "d": {"destination": "_A", "duration": 4.0, "priority": 1}},
		{"b": 1.0, "t": "Blit", "d": {"destination": "_B", "duration": 4.0, "priority": 5}},
		{"b": 1.0, "t": "Blit", "d": {"source": "_A", "destination": ["_Main", "_B"], "duration": 4.0, "priority": 5}},
		{"b": 1.0, "t": "Blit", "d": {"destination": "_C", "duration": 4.0, "order": "BeforeOpaque"}},
		{"b": 3.0, "t": "Blit", "d": {"destination": "_A"}},
		{"b": 1.0, "t": "Blit", "d": {"duration": 4.0}},
		{"b": 0.0, "t": "CreateScreenTexture", "d": {"id": "_A"}},
		{"b": 4.0, "t": "DestroyTexture", "d": {"id": "_A"}},
		{"b": 2.0, "t": "SetCameraProperty", "d": {"properties": {"culling": {"track": "Culled"}}}},
		{"b": 2.5, "t": "SetCameraProperty", "d": {"id": "Other", "properties": {"culling": {"track": "Culled",
			"whitelist": true}}}},
	]
	var v := Vivify.read(events, beatmap, "/nowhere", {}, _points) as Vivify
	var post := Post.new()
	root.add_child(post)
	post.setup(v, null, Callable(), [], func(_tracks: PackedInt32Array) -> Array[Node3D]: return [] as Array[Node3D])
	post.advance(0.5)
	_expect(post.plan.steps.is_empty(), "nothing before the blits")
	_expect(post.plan.textures.has("_A"), "a screen texture from its time")
	post.advance(1.5)
	var route := post.plan.steps.map(func(s: PostEffect.Step) -> String: return "%s>%s" % [s.source, s.destination])
	_expect_eq("order, then priority, then file order; a material-less image onto itself skipped", route,
		["_Main>_C", "_Main>_B", "_A>_Main", "_A>_B", "_Main>_A"])
	post.advance(2.9)
	_expect_eq("still running", post.plan.steps.size(), 5)
	post.advance(3.05)
	_expect_eq("a zero-duration blit runs the frame it fires", post.plan.steps.size(), 6)
	post.advance(3.1)
	_expect_eq("and only that frame", post.plan.steps.size(), 5)
	post.advance(4.5)
	_expect(not post.plan.textures.has("_A"), "DestroyTexture ends a screen texture")
	post.advance(6.0)
	_expect(post.plan.steps.is_empty(), "blits end with their duration")
	post.advance(1.5)
	_expect_eq("seeking back replays", post.plan.steps.size(), 5)
	post.advance(3.05)
	_expect_eq("passing a zero-duration blit again after a seek back runs it again", post.plan.steps.size(), 6)
	# Culling: the main camera leaves the culled set's layer out, a whitelisting camera draws it alone.
	post.advance(3.0)
	var main_mask: int = post._mask_for(Layers.HEADSET_MASK, post._properties.get("_Main", {}))
	_expect_eq("culled sets", post._cull_sets.size(), 1)
	_expect_eq("the main camera culls the set", main_mask & Post.CULL_LAYERS[0], 0)
	_expect_eq("a whitelisting camera draws only the set", post._mask_for(Layers.HEADSET_MASK,
		post._properties.get("Other", {})), Post.CULL_LAYERS[0])
	_expect(post._mask_for(Layers.HEADSET_MASK, {}) & Post.CULL_LAYERS[0] != 0, "other cameras draw it")
	post.advance(1.0)
	_expect(post._cull_sets.is_empty(), "seeking before the culling ends it")
	# Shader.SetGlobalTexture of a texture drawn per eye: each eye's materials read their own (the right
	# eye through the translation's twin, emit.rs per_eye); one picture (the desktop) serves both.
	var eyes: Array[RID] = [rid_from_int64(7), rid_from_int64(8)]
	post._effect._expose("_R", eyes)
	_expect(not is_same(post.plan.exposed["_R"], eyes), "the render thread publishes a copy of its textures")
	_expect(post._eye_texture("_R", 0) == eyes[0] and post._eye_texture("_R", 1) == eyes[1],
		"each eye reads its own screen texture")
	post._effect._expose("_R", [eyes[0]] as Array[RID])
	_expect(post._eye_texture("_R", 1) == eyes[0], "one picture serves both eyes")
	post.plan.cameras["Cam"] = {"color": [eyes[1], eyes[0]] as Array[RID], "depth": [] as Array[RID]}
	post.plan.camera_names["_CamTex"] = ["Cam", false]
	post.plan.camera_names["_CamDepth"] = ["Cam", true]
	_expect(post._eye_texture("_CamTex", 0) == eyes[1] and post._eye_texture("_CamTex", 1) == eyes[0],
		"each eye reads its own second camera's picture")
	_expect(not post._eye_texture("_CamDepth", 1).is_valid(), "a camera without depth gives none")
	post.plan.exposed.erase("_R")
	post.plan.cameras.erase("Cam")
	post.plan.camera_names.erase("_CamTex")
	post.plan.camera_names.erase("_CamDepth")
	var reader := ShaderMaterial.new()
	reader.shader = Shader.new()
	reader.shader.code = "shader_type spatial;\nuniform sampler2D _R;\nuniform sampler2D _R_kenbu_eye1;\n"
	post._readers["_R"] = [reader]
	post._twins["_R"] = "_R" + Post.EYE1_SUFFIX
	post._show(post._twins["_R"], "_R", RID())
	_expect(reader.get_shader_parameter(&"_R_kenbu_eye1") == null, "no texture leaves the twin on its default")
	post._readers.erase("_R")
	post._twins.erase("_R")
	post.finish()
	post.free()


## Lifelike's warm filter: its material as a blit program, running for its 160 beats with the
## material's animated _Warmth, and the depth texture its camera asks for.
func _check_lifelike_post(beatmap: Beatmap, v: Vivify) -> void:
	var world := Node3D.new()
	root.add_child(world)
	var holder := WorldEnvironment.new()
	holder.name = "Environment"
	holder.environment = Environment.new()
	world.add_child(holder)
	var scene := VivifyScene.start(world, beatmap, Callable(), PackedColorArray([Color.RED, Color.BLUE])) as VivifyScene
	var post := scene.post
	_expect(post != null, "Lifelike's scene plays its post-processing")
	if post == null:
		scene.finish()
		world.free()
		return
	_expect(holder.compositor != null and holder.compositor.compositor_effects.size() == 1,
		"the world's cameras draw through the effect")
	_expect_eq("one program for camerawarm.mat", post.plan.programs.size(), 1)
	var program: PostEffect.Program = post.plan.programs[0] if not post.plan.programs.is_empty() else null
	if program != null:
		_expect(not program.failed, "camerawarm converts: " + program.error)
		_expect(program.fragment.contains("_Warmth"), "the program reads _Warmth")
		_expect_eq("its sampler is the source", program.samplers[0].feed, PostEffect.Feed.SOURCE)
	scene.advance(1.0)
	_expect_eq("the filter runs from the start", post.plan.steps.size(), 1)
	var depth := post.get_parent().get_node_or_null(^"DepthTextureMode") as MeshInstance3D
	_expect(depth != null and depth.visible, "depthTextureMode Depth asks Godot for the depth texture")
	scene.advance(60.0)
	if program != null:
		var warmth: float = program.bytes.decode_float(int(program.block[0].offset))
		_expect(warmth > 0.0, "the animated _Warmth reaches the program: %f" % warmth)
	scene.advance(96.0)
	_expect(post.plan.steps.is_empty(), "the filter ends after 160 beats")
	_check_lifelike_text_and_grass(scene)
	scene.finish()
	_expect(holder.compositor == null, "finish takes the effect off the world")
	world.free()


## The track text shows in its component's faceColor (white), not the atlas material's near-black
## _FaceColor; the grass grows its blades: 2048 base triangles, each cut into rings of 5 parts
## (_MaxStages 2 + _BaseStages 3), 37 triangles and as many blades.
func _check_lifelike_text_and_grass(scene: VivifyScene) -> void:
	var texts := scene.find_children("KenbuText", "MeshInstance3D", true, false)
	_expect(not texts.is_empty(), "Lifelike's track text is drawn")
	for node: Node in texts:
		var face: Variant = _face((node as MeshInstance3D).get_surface_override_material(0))
		_expect(face is Color and (face as Color).is_equal_approx(Color.WHITE), "the text's face is its faceColor: %s" % str(face))
	var grass := scene.find_children("KenbuGrass", "MultiMeshInstance3D", true, false)
	_expect(not grass.is_empty(), "Lifelike's grass grows blades")
	for node: Node in grass:
		_expect_eq("blades on the grass", (node as MultiMeshInstance3D).multimesh.instance_count, 2048 * 37)


static func _face(material: Material) -> Variant:
	return (material as ShaderMaterial).get_shader_parameter(&"_FaceColor") if material is ShaderMaterial else null


## Billie's "Mirror", which Lifelike turns on over its sunset (track "Mirror", beat 122 to 153.75), is a
## planar mirror on the stage it clears, not Kenbu's floor.
func _check_lifelike_mirror(beatmap: Beatmap) -> void:
	var world := Node3D.new()
	root.add_child(world)
	var holder := WorldEnvironment.new()
	holder.name = "Environment"
	holder.environment = Environment.new()
	world.add_child(holder)
	var floor_part := MeshInstance3D.new()
	floor_part.name = "Floor"
	world.add_child(floor_part)
	var billie := Difficulty.new()
	billie.environment = "BillieEnvironment"
	var stage := ChromaStage.start(world, beatmap, billie)
	_expect(stage != null and bool(stage.get(&"cleared")), "Lifelike clears the stage")
	var mirror := stage.find_child("Mirror", false, false) as Node3D if stage != null else null
	_expect(mirror != null, "the stage draws the game's mirror")
	if mirror != null:
		_expect(not floor_part.visible, "Kenbu's floor stands down for the mirror")
		_expect(not mirror.visible, "the mirror is flat before the sunset")
		stage.call(&"advance", beatmap.tempo.seconds(130.0))
		_expect(mirror.visible, "the mirror shows over the sunset")
		_expect_near("the mirror's height", mirror.position.y, -0.11)
		_expect_near("Billie's mirror gives back a tenth of the light", float(mirror.get(&"reflectance")), 0.1)
		_expect(_skyline_ahead(stage), "Billie's back mountains stand on the horizon ahead over the sunset")
		stage.call(&"advance", beatmap.tempo.seconds(160.0))
		_expect(not mirror.visible, "the mirror goes after the sunset")
	if stage != null:
		stage.call(&"finish")
	_expect(floor_part.visible, "the floor is back after the song")
	world.free()


## Lifelike stands BackMountains up at beat 122 ([-90, 180, 20] from [0, -10, 0]): the range shows, far
## ahead of the player, its crest above the eye.
func _skyline_ahead(stage: Node3D) -> bool:
	for i in int(stage.call(&"item_count")):
		var entry: RefCounted = stage.call(&"item", i)
		var node := entry.get(&"node") as Node3D
		if not node.visible or node.get_child_count() == 0 or not node.get_child(0) is MeshInstance3D:
			continue
		var box := node.global_transform * (node.get_child(0) as MeshInstance3D).get_aabb()
		if box.get_center().z < -50.0 and box.end.y > 2.0 and box.position.y < -5.0:
			return true
	return false


func _check_support() -> void:
	var d := Difficulty.new()
	d.requirements = PackedStringArray(["Vivify", "Chroma"])
	d.vivify = true
	_expect(d.unsupported_requirements().is_empty(), "Vivify counts as supported")
	_expect(d.heck(), "Vivify reads Heck's tracks")


func _load(songs_dir: String, key: String, characteristic: String, name: String) -> Beatmap:
	for folder in DirAccess.get_directories_at(songs_dir):
		if not folder.begins_with(key + " "):
			continue
		var song := Loader.load_song(songs_dir.path_join(folder))
		for difficulty in song.difficulties:
			if difficulty.characteristic == characteristic and difficulty.name == name:
				return Loader.load_beatmap(song, difficulty)
	print("vivify_test: %s %s %s is not in the songs folder, skipped" % [key, characteristic, name])
	return null


func _check_lifelike(songs_dir: String) -> void:
	var beatmap := _load(songs_dir, LIFELIKE, "Standard", "Normal")
	if beatmap == null:
		return
	var v := beatmap.vivify as Vivify
	_expect(v != null, "Lifelike reads Vivify")
	if v == null:
		return
	var counts := {}
	for event in v.events:
		counts[event.kind] = int(counts.get(event.kind, 0)) + 1
	_expect_eq("Lifelike instantiations", counts.get(Vivify.Kind.INSTANTIATE, 0), 14)
	_expect_eq("Lifelike destructions", counts.get(Vivify.Kind.DESTROY, 0), 14)
	_expect_eq("Lifelike material events", counts.get(Vivify.Kind.MATERIAL, 0), 10)
	_expect_eq("Lifelike global events", counts.get(Vivify.Kind.GLOBAL, 0), 1)
	for key: String in ["Blit", "SetCameraProperty", "AssignObjectPrefab saber", "AssignObjectPrefab burstSliders",
			"AssignObjectPrefab burstSliderElements"]:
		_expect(not v.skipped.has(key), "Lifelike plays " + key)
	_expect_eq("Lifelike blits", v.post.blits.size(), 1)
	_expect_near("Lifelike's warm filter lasts 160 beats", v.post.blits[0].duration, 160.0 * 60.0 / 100.72)
	_expect_eq("Lifelike asks for the depth texture", v.post.camera_properties[0].depth_mode, 1)
	var link_tracks := PackedInt32Array()
	for entry in v.object_prefabs:
		if entry.target == Vivify.Target.CHAIN_LINKS:
			link_tracks = entry.tracks
	var link := v.look_for(Vivify.Target.CHAIN_LINKS, link_tracks, 1.0)
	_expect(link >= 0 and v.look(link).hide_original, "Lifelike's chain links take its prefab")
	for hand in 2:
		var saber: Array = v.hand_timeline(Vivify.Target.LEFT_SABER + hand)
		_expect(int((saber.back() as Array)[1]) >= 0, "Lifelike gives hand %d a saber" % hand)
	_expect_eq("Lifelike checksums", v.checksums.get("windows2019"), 2049252416)
	_check_lifelike_mirror(beatmap)
	for entry in v.object_prefabs:
		if entry.target == Vivify.Target.LEFT_TRAIL or entry.target == Vivify.Target.RIGHT_TRAIL:
			_expect(entry.samples == 50 and entry.granularity == 60,
				"a trail samples 50 times a second over 60 sections, FollowedSaberTrail's defaults")
	for line in v.skipped_lines():
		_expect(beatmap.warnings.has(line), "warnings name " + line)
	if not Vivify.has_bundle(v.folder):
		VivifyBundle.prepare(v)
		_expect(v.model == null and v.problem.contains("no bundle"), "Lifelike has no bundle: " + v.problem)
		return
	if not FileAccess.file_exists(ContentLoader.importer_path()):
		return
	ContentLoader.content_dir = CONTENT_DIR
	VivifyBundle.prepare(v)
	_expect(v.model != null, "Lifelike's bundle loads: " + v.problem)
	if v.model != null:
		_check_lifelike_post(beatmap, v)
	VivifyBundle.release()
	ContentLoader.remove_tree(CONTENT_DIR)
	ContentLoader.content_dir = "user://content"


func _check_turret(songs_dir: String) -> void:
	var beatmap := _load(songs_dir, TURRET, "Standard", "ExpertPlus")
	if beatmap == null:
		return
	var v := beatmap.vivify as Vivify
	_expect(v != null, "Turret Orchestra reads Vivify")
	if v == null:
		return
	_expect_eq("Turret checksum", v.checksums.get("windows2019"), 3014206072)
	if not FileAccess.file_exists(ContentLoader.importer_path()):
		print("vivify_test: tools/bin is not built, the bundle is not checked")
		return
	ContentLoader.content_dir = CONTENT_DIR
	var wrong := Vivify.read([], beatmap, v.folder, {"windows2019": 1}, Callable()) as Vivify
	VivifyBundle.prepare(wrong)
	_expect(wrong.model == null and wrong.problem.contains("checksum"), "a wrong checksum refuses the bundle")
	var prepared := Time.get_ticks_usec()
	VivifyBundle.prepare(v)
	print("vivify_test: Turret Orchestra's bundle converted and read in %.0f ms (worker side)" % ((Time.get_ticks_usec() - prepared) / 1000.0))
	_expect(v.model != null, "Turret bundle loads: " + v.problem)
	if v.model != null:
		_check_turret_scene(beatmap, v)
		_check_quit_paused(beatmap, v)
	VivifyBundle.release()
	ContentLoader.remove_tree(CONTENT_DIR)
	ContentLoader.content_dir = "user://content"


## A material property animated on a uniform the bundle's translated shaders declare, on the
## material asset `asset` ("" makes it a global).
func _tolerance_probe(asset: String) -> Vivify.Event:
	var probe := Vivify.Event.new()
	probe.kind = Vivify.Kind.MATERIAL if not asset.is_empty() else Vivify.Kind.GLOBAL
	probe.asset = asset
	probe.time = 1.0
	probe.duration = 2.0
	var property := Vivify.Property.new()
	property.name = &"_Tolerance"
	property.type = Vivify.Type.FLOAT
	property.points = Points.compile([[0.0, 0.0], [1.0, 1.0]], Points.Kind.FLOAT, 1.0, {}, [])
	probe.properties.append(property)
	return probe


func _check_turret_scene(beatmap: Beatmap, v: Vivify) -> void:
	var asset := _asset_of(v.model, "_Tolerance")
	_expect(not asset.is_empty(), "a material of the bundle declares _Tolerance")
	var probe := _tolerance_probe(asset)
	# Unity's Shader.SetGlobal* never reaches a property a shader declares: its material's value wins.
	var global := _tolerance_probe("")
	v.events.append(probe)
	v.events.append(global)
	var holder := Node3D.new()
	root.add_child(holder)
	var ground := MeshInstance3D.new()
	ground.name = "Floor"
	holder.add_child(ground)
	var started := Time.get_ticks_usec()
	var scene := VivifyScene.start(holder, beatmap, Callable(), PackedColorArray([Color.RED, Color.BLUE])) as VivifyScene
	print("vivify_test: Turret Orchestra's scene built on the main thread in %.0f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	v.events.erase(probe)
	v.events.erase(global)
	# Song time 0 at the start, before the probe: the bundle's own value.
	var material := _first_with(v.model, &"_Tolerance", asset)
	var original: Variant = material.get_shader_parameter(&"_Tolerance") if material != null else null
	_expect_eq("Turret instances", scene.instance_count(), 8)
	var tempo := beatmap.tempo
	scene.advance(tempo.seconds(1.0))
	_expect_eq("shown at beat 1", scene.shown_count(), 6)
	_expect(not ground.visible, "Kenbu's ground is hidden under the map's prefabs")
	scene.advance(tempo.seconds(321.0))
	_expect_eq("shown at beat 321", scene.shown_count(), 3)
	scene.advance(tempo.seconds(400.0))
	_expect_eq("shown at beat 400", scene.shown_count(), 2)
	# The elevator (third instance) rides track "ell": localPosition y 6.3 once its rise has ended.
	scene.advance(tempo.seconds(10.0))
	_expect_eq("shown again after seeking back", scene.shown_count(), 6)
	_expect_near("elevator raised by its track", scene.instance(2).position.y, 6.3)
	_expect_near("elevator keeps its x", scene.instance(2).position.x, 0.2)
	_expect_eq("the material property reaches its material, the global nothing",
		scene._channels.filter(func(c: VivifyScene.Channel) -> bool: return c.name == &"_Tolerance").size(), 1)
	var look := v.look_for(Vivify.Target.COLOR_NOTES, beatmap.notes[0].tracks, 1.0)
	_expect(scene.has_look(look, 0) and scene.has_look(look, 1), "note looks for both colours")
	var note := scene.take_look(look, 1)
	_expect(note != null, "a note look is taken")
	VivifyScene.set_look_cutout(note, 0.25, 1.0)
	scene.give_look(look, 1, note)
	_check_turret_animators(scene, tempo)
	_check_turret_mirrored_faces(v, scene)
	_check_turret_lights(v, scene, tempo)
	_check_turret_shadows(v, scene)
	_expect(material != null, "a translated pass reads _Tolerance")
	if material != null:
		scene.advance(2.0)
		_expect_near("property halfway", float(material.get_shader_parameter(&"_Tolerance")), 0.5)
		scene.advance(5.0)
		_expect_near("property at its end", float(material.get_shader_parameter(&"_Tolerance")), 1.0)
		scene.advance(0.5)
		_expect_eq("property before its event", material.get_shader_parameter(&"_Tolerance"), original)
		scene.advance(5.0)
	var pooled: Array[Node3D] = []
	for key: int in scene._look_pools:
		pooled.append_array(scene._look_pools[key])
	for key: int in scene._look_prototypes:
		if scene._look_prototypes[key] != null:
			pooled.append(scene._look_prototypes[key])
	_expect(not pooled.is_empty(), "looks are pooled out of the tree")
	scene.finish()
	if material != null:
		_expect_eq("finish puts the bundle's value back", material.get_shader_parameter(&"_Tolerance"), original)
	_expect(pooled.all(func(n: Node3D) -> bool: return n.is_queued_for_deletion()), "finish frees the pooled looks")
	_expect(RenderingServer.global_shader_parameter_get(&"kenbu_shadow_map") == null,
		"the shadow picture leaves the shader global with the scene")
	var late := Node3D.new()
	scene.give_look(look, 1, late)
	_expect(late.is_queued_for_deletion() and not scene.has_look(look, 1), "a look given back after finish is freed")
	_expect(ground.visible, "Kenbu's ground shows again after the scene")
	holder.free()


## Unity keeps VFACE true on the faces it shows of a mirrored renderer; Godot shows them with
## FRONT_FACING false. The arena ("Main Area") is mirrored, and the Poiyomi passes on it flip their
## normal on VFACE, so their reading of it must undo the mirror or the arena is lit from behind.
func _check_turret_mirrored_faces(v: Vivify, scene: VivifyScene) -> void:
	var arena: Array[Node] = []
	for i in scene.instance_count():
		arena.append_array(scene.instance(i).find_children("Main Area", "MeshInstance3D", true, false))
	_expect(not arena.is_empty(), "the arena mesh is placed")
	if not arena.is_empty():
		_expect((arena[0] as Node3D).global_basis.determinant() < 0.0, "the arena is mirrored")
	var reading := 0
	var undone := 0
	for built: Dictionary in (v.model as Model).materials:
		var m: Material = built.get("material")
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				var code := (m as ShaderMaterial).shader.code
				if code.contains("FRONT_FACING"):
					reading += 1
					if code.contains("FRONT_FACING != (determinant(mat3(MODEL_MATRIX)) < 0.0)"):
						undone += 1
			m = m.next_pass
	_expect(reading > 0, "the bundle's translated passes read VFACE")
	_expect_eq("passes reading VFACE that undo a mirrored instance", undone, reading)


## Beat Saber draws no pixel lights unless a map asks (pixelLightCount 0): the hall's point lights
## reach the Poiyomi base passes as Unity's four vertex lights, and no light pass is linked, so the
## light strips, whose light pass adds their texture once per light, show the texture alone. The
## bundle's translated passes glow as Beat Saber's bloom adds, without whitening.
func _check_turret_lights(v: Vivify, scene: VivifyScene, tempo: Tempo) -> void:
	_expect(scene._slots.is_empty(), "no light passes without pixelLightCount")
	_expect(not scene._vertex_lit.is_empty(), "base passes read the vertex lights")
	scene.advance(tempo.seconds(204.0))
	var lit := 0
	for k in VivifyScene.VERTEX_LIGHTS:
		if scene._vertex_colors[k] != Vector4.ZERO:
			lit += 1
			_expect(scene._vertex_atten[k] > 0.0, "a vertex light falls off over its range")
	_expect(lit > 0, "the hall's point lights are vertex lights at 60 s")
	var scene_glow := 0
	var other := 0
	for built: Dictionary in (v.model as Model).materials:
		var m: Material = built.get("material")
		if built.get("translated", false) and m is ShaderMaterial:
			var code := (m as ShaderMaterial).shader.code
			if code.contains("const float GLOW_ENERGY = %s;" % str(Shaders.SCENE_GLOW_ENERGY)) \
					and code.contains("const float GLOW_WHITEN = %s;" % str(Shaders.SCENE_GLOW_WHITEN)):
				scene_glow += 1
			else:
				other += 1
	_expect(scene_glow > 0 and other == 0, "a Vivify bundle glows as Beat Saber's bloom (%d of %d)" % [scene_glow, scene_glow + other])


## Turret Orchestra turns hard shadows on at 10 m (SetRenderingSettings at beat 0) and its outside's
## Directional Light casts soft ones: the Poiyomi base passes of the shed and ground take the main
## light's shadow at the pixel, the wheat's depth prepass casts in the light's view only, and the
## shadow is drawn while that light is the main light.
func _check_turret_shadows(v: Vivify, scene: VivifyScene) -> void:
	_expect_eq("the map's shadow settings", scene._shadow_settings, PackedVector4Array([Vector4(1.0, 10.0, 0.0, 1.0)]))
	var receivers := scene._shadow_receivers.filter(func(m: ShaderMaterial) -> bool:
		return m.shader.code.contains("kenbu_screen_shadow(INV_VIEW_MATRIX, VERTEX, NORMAL)"))
	_expect(not receivers.is_empty() and receivers.size() == scene._shadow_receivers.size(),
		"opaque base passes take the shadow at the pixel (%d)" % scene._shadow_receivers.size())
	var wheat := 0
	for built: Dictionary in (v.model as Model).materials:
		var caster := built.get("caster") as ShaderMaterial
		if caster != null and caster.shader.code.contains("if (PROJECTION_MATRIX[3][3] < 0.5) {"):
			wheat += 1
			_expect(VivifyScene._in_chain(built.get("material"), caster), "a caster pass is chained after its material")
	_expect(wheat > 0, "the wheat's depth prepass casts in the light's view")
	scene.advance(108.0)
	_expect(scene._main_sun != null and scene._shadow != null and scene._shadow.is_on(), "the outside's sun casts at 108 s")
	scene.advance(10.0)
	_expect(scene._shadow == null or not scene._shadow.is_on(), "no shadow in the hall, whose lights cast none")


## The elevator's Animator ("elivator open", Unity Euler curves on its two door bones) opens its
## doors 2.7 s after the elevator is placed and keeps them open; the turrets' Animators play too.
func _check_turret_animators(scene: VivifyScene, tempo: Tempo) -> void:
	_expect(scene.animator_count() > 50, "Turret's Animators play: %d" % scene.animator_count())
	var doors := scene.instance(2).find_children("*", "Skeleton3D", true, false)
	_expect(not doors.is_empty(), "the elevator has a skeleton")
	if doors.is_empty():
		return
	var skeleton := doors[0] as Skeleton3D
	scene.advance(tempo.seconds(1.0))
	var shut := _door_angles(skeleton)
	scene.advance(10.0)
	var open := _door_angles(skeleton)
	_expect(absf(open - shut) > 80.0, "the elevator's doors turn open: %.1f -> %.1f degrees" % [shut, open])
	scene.advance(tempo.seconds(1.0))
	_expect_near("seeking back shuts them", _door_angles(skeleton), shut)


func _door_angles(skeleton: Skeleton3D) -> float:
	var total := 0.0
	for bone in skeleton.get_bone_count():
		total += rad_to_deg(skeleton.get_bone_pose_rotation(bone).get_angle())
	return total


## A paused play quit or restarted (main.gd frees the game, `_finish` never runs) takes its scene
## out of the world, where it stands, and puts the kept bundle's materials back.
func _check_quit_paused(beatmap: Beatmap, v: Vivify) -> void:
	var world := Node3D.new()
	world.add_to_group(Game.WORLD_GROUP)
	root.add_child(world)
	var asset := _asset_of(v.model, "_Tolerance")
	var material := _first_with(v.model, &"_Tolerance", asset)
	var original: Variant = material.get_shader_parameter(&"_Tolerance") if material != null else null
	var probe := _tolerance_probe(asset)
	v.events.append(probe)
	var game := Game.new()
	root.add_child(game)
	game.start(Song.new(), Difficulty.new(), beatmap, AudioStreamWAV.new(), null, {"autoplay": true})
	v.events.erase(probe)
	_expect(_scenes_in(world) == 1, "a Vivify play stands its scene in the world")
	# As the probe leaves it halfway through.
	if material != null:
		material.set_shader_parameter(&"_Tolerance", 0.5)
	game.pause()
	root.remove_child(game)
	game.free()
	_expect(_scenes_in(world) == 0, "a paused Vivify play quit leaves no scene in the world")
	if material != null:
		_expect_eq("quitting puts the bundle's value back", material.get_shader_parameter(&"_Tolerance"), original)
	world.free()


func _scenes_in(world: Node) -> int:
	var n := 0
	for child in world.get_children():
		if child.get_script() == VivifyScene:
			n += 1
	return n


## A bundle path for the first material whose shader declares `property` ("" when none does).
## Turret Orchestra's bundle lists only its prefabs by path, so the material is listed here as a
## map's SetMaterialProperty would name it.
func _asset_of(model: RefCounted, property: String) -> String:
	var sidecar := (model as Model).sidecar
	var materials: Array = sidecar.get("materials", [])
	for i in materials.size():
		var shader: Dictionary = (materials[i] as Dictionary).get("shader", {})
		for p: Dictionary in shader.get("properties", []):
			if p.get("name") == property:
				var path := "assets/kenbu test/%d.mat" % i
				(sidecar.get_or_add("by_path", {}) as Dictionary)[path] = {"material": i}
				return path
	return ""


## The first pass declaring uniform `name`, in the material of bundle path `asset` when one is given.
func _first_with(model: RefCounted, name: StringName, asset: String = "") -> ShaderMaterial:
	var built_materials: Array = (model as Model).materials
	if not asset.is_empty():
		var entry: Dictionary = ((model as Model).sidecar.get("by_path", {}) as Dictionary).get(asset, {})
		built_materials = [built_materials[int(entry.get("material", 0))]]
	for built: Dictionary in built_materials:
		var m: Material = built.get("material")
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				for u: Dictionary in (m as ShaderMaterial).shader.get_shader_uniform_list():
					if StringName(String(u.get("name", ""))) == name:
						return m
			m = m.next_pass
	return null


func _expect_near(label: String, actual: float, expected: float) -> void:
	_expect(absf(actual - expected) <= EPSILON, "%s: %s, expected %s" % [label, actual, expected])


func _expect_eq(label: String, actual: Variant, expected: Variant) -> void:
	_expect(actual == expected, "%s: %s, expected %s" % [label, actual, expected])


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL: " + message)
