## Unity Animators on a copy of a Vivify prefab, played from song time as Vivify's
## AnimatorSyncController drives them (github.com/Aeroluna/Vivify, MIT): an Animator starts when its
## prefab is placed and runs at the song's pace, so its time is the song time since then, and seeking
## back replays it from the start. Each layer runs its controller's state machine (default state,
## exit-time and parameter transitions, cross-fades, 1D blend trees, the entry and exit selectors) as
## Unity's Animator does, and the clips kenbu-import decoded (sidecar asset `clip`) move nodes and
## bones, show and hide GameObjects, enable renderers and set lights, blend shapes and material
## properties. SetAnimatorProperty sets the parameters (`set_parameter`).
##
## Clip values are Unity's: positions, rotations and Euler angles are mirrored into the glTF frame
## as kenbu-import mirrors the nodes (content/space.gd; Euler angles compose as Quaternion.Euler).
extends RefCounted

const Model = preload("res://content/model.gd")
const Space = preload("res://content/space.gd")
const Translated = preload("res://content/translated/translated.gd")

## Unity's class ids a binding names (GenericBinding.typeID).
const GAME_OBJECT: int = 1
const TRANSFORM: int = 4
const MESH_RENDERER: int = 23
const LIGHT: int = 108
const SKINNED_MESH_RENDERER: int = 137
## A transition's destination at or past this is a selector state (entry or exit) of its machine.
const SELECTOR: int = 30000
## AnimatorConditionMode.
enum Condition { IF = 1, IF_NOT = 2, GREATER = 3, LESS = 4, EQUALS = 6, NOT_EQUAL = 7 }
## AnimatorControllerParameterType.
const TRIGGER: int = 9
## What a target is: a node's or bone's transform, a GameObject's activity, a renderer's enabled
## flag, a light's property, a blend shape, a material property component.
enum Kind { TRANSFORM, ACTIVE, ENABLED, LIGHT, BLEND_SHAPE, MATERIAL }
## How a binding writes its target's values (the transform's floats: position 0-2, rotation 3-6,
## scale 7-9).
enum Write { POSITION, ROTATION, EULER, SCALE, SCALAR }
const TRANSFORM_WIDTH: int = 10
## The transform's floats that blend linearly (position and scale).
const LINEAR: PackedInt32Array = [0, 1, 2, 7, 8, 9]
## Transitions taken in one advance at most, against a machine that loops without time passing.
const MAX_STEPS: int = 256
## Shared read-only defaults: the per-frame paths read the controller's data without allocating.
const NONE: Array = []
const NO_STATE: Dictionary = {}


## The clips and controllers of one model, decoded once and shared by every copy.
class Library:
	extends RefCounted
	var model: Model = null
	## Asset index -> Clip.
	var clips: Dictionary = {}
	## Prefab root glTF index -> Array[Template].
	var templates: Dictionary = {}

	func _init(model_: Model) -> void:
		model = model_

	func clip(asset: int) -> Clip:
		if clips.has(asset):
			return clips[asset]
		var assets: Array = model.sidecar.get("assets", [])
		var c: Clip = null
		if asset >= 0 and asset < assets.size() and (assets[asset] as Dictionary).get("clip") is Dictionary:
			c = Clip.new((assets[asset] as Dictionary)["clip"])
			c.asset = asset
		clips[asset] = c
		return c


## One AnimationClip: per binding its path hash, what it binds and its curves.
class Clip:
	extends RefCounted
	var asset: int = -1
	var length: float = 0.0
	var looping: bool = false
	var paths: PackedInt64Array = PackedInt64Array()
	var classes: PackedInt32Array = PackedInt32Array()
	var properties: Array[StringName] = []
	## Per binding, per component: [times: PackedFloat32Array, coeffs: PackedFloat32Array].
	var curves: Array = []

	func _init(data: Dictionary) -> void:
		length = float(data.get("length", 0.0))
		looping = bool(data.get("loop", false))
		for b: Dictionary in data.get("bindings", []):
			if b.get("property") == null:
				continue
			paths.append(int(b.get("path", 0)))
			classes.append(int(b.get("class", 0)))
			properties.append(StringName(String(b["property"])))
			var list: Array = []
			for c: Dictionary in b.get("curves", []):
				list.append([PackedFloat32Array(c.get("times", [])), PackedFloat32Array(c.get("coeffs", []))])
			curves.append(list)

	## Curve `k` of binding `b` at clip time `t`.
	func sample(b: int, k: int, t: float) -> float:
		var curve: Array = curves[b][k]
		var times: PackedFloat32Array = curve[0]
		var coeffs: PackedFloat32Array = curve[1]
		if times.is_empty():
			return 0.0
		var i := times.bsearch(t, true) - 1
		if i < 0:
			return coeffs[3]
		if i == times.size() - 1:
			return coeffs[i * 4 + 3]
		var dt := t - times[i]
		return ((coeffs[i * 4] * dt + coeffs[i * 4 + 1]) * dt + coeffs[i * 4 + 2]) * dt + coeffs[i * 4 + 3]


## One Animator component of a prefab: its controller, what its clips bind (as paths from the
## prefab's root, valid in every copy), and per clip where each binding writes.
class Template:
	extends RefCounted
	var controller: Dictionary = {}
	var library: Library = null
	## Per target: Kind, the node path from the prefab root, a bone index or -1, a name (light,
	## material or blend shape property), the slot of its first value and the rest values.
	var kinds: PackedInt32Array = PackedInt32Array()
	var target_paths: Array[NodePath] = []
	var bones: PackedInt32Array = PackedInt32Array()
	var names: Array[StringName] = []
	var slots: PackedInt32Array = PackedInt32Array()
	## For ACTIVE targets: the renderer paths each shows or hides, and per renderer its other bound
	## ancestors (target indices) and whether its unbound ancestors are active.
	var active_renderers: Array = []
	var rest: PackedFloat32Array = PackedFloat32Array()
	## Asset index -> [per binding: target index or -1, Write].
	var bindings: Dictionary = {}
	## Renderers drawn only while the animator shows them: [path, mesh, materials].
	var revive: Array = []
	## Parameter name -> id, id -> [type, default].
	var parameter_ids: Dictionary = {}
	var parameters: Dictionary = {}


## A state of a layer as it plays: which state, its time in seconds of clip, and a transition.
class Layer:
	extends RefCounted
	var machine: Dictionary = {}
	var weight: float = 1.0
	var additive: bool = false
	var state: int = -1
	var time: float = 0.0
	var next_state: int = -1
	var next_time: float = 0.0
	var fade: float = 0.0
	var fade_elapsed: float = 0.0


var template: Template = null
var _root: Node3D = null
var _layers: Array[Layer] = []
var _values: PackedFloat32Array = PackedFloat32Array()
var _scratch: PackedFloat32Array = PackedFloat32Array()
var _shown: PackedFloat32Array = PackedFloat32Array()
var _nodes: Array[Node] = []
var _materials: Dictionary = {}
var _parameters: Dictionary = {}
## Per MATERIAL target: the uniform its name addresses and the component (0-3) it writes.
var _material_names: Array[StringName] = []
var _material_lanes: PackedInt32Array = PackedInt32Array()
## `_refresh_active`'s renderers -> shown, reused.
var _seen: Dictionary = {}
var _time: float = 0.0


## The Animators of the prefab whose root is glTF node `prefab` in `library`'s model, as templates
## (made once per prefab), or [] when it has none Kenbu can play.
static func templates_for(library: Library, prefab: int, source: Node3D) -> Array:
	if library.templates.has(prefab):
		return library.templates[prefab]
	var out: Array = []
	var model := library.model
	var components: Array = model.sidecar.get("components", [])
	for c: Dictionary in components:
		if String(c.get("class", "")) != "Animator" or not bool(c.get("enabled", true)):
			continue
		var node := int(c.get("node", -1))
		if not _under(model, node, prefab):
			continue
		var t := _template(library, c, prefab, source)
		if t != null:
			out.append(t)
	library.templates[prefab] = out
	return out


## A player of `t` on `copy`, a duplicate of the prefab's source node; null when nothing binds.
## A renderer whose material properties it animates gets materials of its own; `adopt` is called
## with each pass it copies and the copy (game/vivify/scene.gd `_adopt`), so the map's material and
## global properties go on reaching it, as Unity's Animator only overrides the properties it animates.
static func play(t: Template, copy: Node3D, adopt: Callable = Callable()) -> RefCounted:
	var player: RefCounted = new()
	player.call(&"_bind", t, copy, adopt)
	return player


static func _under(model: Model, node: int, root: int) -> bool:
	var walk := node
	while walk >= 0:
		if walk == root:
			return true
		var parent: Variant = model.node_info(walk).get("parent")
		walk = int(parent) if parent != null else -1
	return false


static func _template(library: Library, component: Dictionary, prefab: int, source: Node3D) -> Template:
	var model := library.model
	var fields: Dictionary = component.get("fields", {})
	var reference: Variant = fields.get("m_Controller")
	if not reference is Dictionary or not (reference as Dictionary).has("asset"):
		return null
	var assets: Array = model.sidecar.get("assets", [])
	var asset := int(reference["asset"])
	if asset < 0 or asset >= assets.size() or not (assets[asset] as Dictionary).get("controller") is Dictionary:
		return null
	var t := Template.new()
	t.library = library
	t.controller = assets[asset]["controller"]
	for p: Dictionary in t.controller.get("parameters", []):
		var id := int(p.get("id", 0))
		t.parameters[id] = [int(p.get("type", 1)), p.get("default", 0.0)]
		if p.get("name") is String:
			t.parameter_ids[StringName(String(p["name"]))] = id
	var paths: Dictionary = component.get("paths", {})
	var targets: Dictionary = {}
	for machine: Dictionary in t.controller.get("machines", []):
		for state: Dictionary in machine.get("states", []):
			for clip_asset: Variant in state.get("clips", []):
				if clip_asset == null or t.bindings.has(int(clip_asset)):
					continue
				var clip := library.clip(int(clip_asset))
				if clip == null:
					continue
				var writes: Array = []
				for b in clip.paths.size():
					var node: Variant = paths.get(str(clip.paths[b]))
					var bound := [-1, Write.SCALAR]
					if node != null:
						bound = _target(t, targets, model, int(node), clip.classes[b], clip.properties[b], prefab, source)
					writes.append(bound)
				t.bindings[int(clip_asset)] = writes
	return t if not t.kinds.is_empty() else null


## The target a binding writes and how, made on first use: [target index or -1, Write].
static func _target(t: Template, targets: Dictionary, model: Model, node: int, unity_class: int,
		property: StringName, prefab: int, source: Node3D) -> Array:
	var kind := -1
	var write := Write.SCALAR
	var name := &""
	match unity_class:
		TRANSFORM:
			kind = Kind.TRANSFORM
			write = {&"position": Write.POSITION, &"rotation": Write.ROTATION, &"euler": Write.EULER,
				&"scale": Write.SCALE}.get(property, -1)
			if write < 0:
				return [-1, Write.SCALAR]
		GAME_OBJECT:
			if property != &"m_IsActive":
				return [-1, Write.SCALAR]
			kind = Kind.ACTIVE
		MESH_RENDERER, SKINNED_MESH_RENDERER:
			if property == &"m_Enabled":
				kind = Kind.ENABLED
			elif String(property).begins_with("blendShape."):
				kind = Kind.BLEND_SHAPE
				name = StringName(String(property).trim_prefix("blendShape."))
			elif String(property).begins_with("material."):
				kind = Kind.MATERIAL
				name = StringName(String(property).trim_prefix("material."))
		LIGHT:
			kind = Kind.LIGHT
			name = property
	if kind < 0:
		return [-1, Write.SCALAR]
	var key := "%d|%d|%s" % [node, kind, name]
	if targets.has(key):
		return [targets[key], write]
	var index := t.kinds.size()
	var rest: Array[float] = []
	var path := NodePath()
	var bone := -1
	var b := model.bone(node)
	var godot_node: Node3D = model.node(node)
	if kind == Kind.TRANSFORM:
		var pose := Transform3D.IDENTITY
		if godot_node == null and not b.is_empty():
			var skeleton: Skeleton3D = b[0]
			path = source.get_path_to(skeleton)
			bone = int(b[1])
			pose = skeleton.get_bone_pose(bone)
		elif godot_node != null:
			path = source.get_path_to(godot_node)
			pose = godot_node.transform if node != prefab else Transform3D.IDENTITY
		else:
			return [-1, Write.SCALAR]
		var q := pose.basis.get_rotation_quaternion() if pose.basis.determinant() != 0.0 else Quaternion.IDENTITY
		var s := pose.basis.get_scale()
		rest = [pose.origin.x, pose.origin.y, pose.origin.z, q.x, q.y, q.z, q.w, s.x, s.y, s.z]
	elif kind == Kind.ACTIVE:
		rest = [1.0 if bool(model.node_info(node).get("active", true)) else 0.0]
		t.active_renderers.append(_renderers_under(t, model, node, prefab, source))
	else:
		var r := _renderer_of(model, node)
		var instance: MeshInstance3D = model.renderers[r].instance if r >= 0 else null
		if kind == Kind.LIGHT:
			var light := _light_of(godot_node)
			if light == null:
				return [-1, Write.SCALAR]
			path = source.get_path_to(light)
			rest = [_light_rest(model, node, name)]
		elif instance == null:
			return [-1, Write.SCALAR]
		else:
			path = source.get_path_to(instance)
			match kind:
				Kind.ENABLED:
					rest = [1.0 if bool(model.renderers[r].enabled) else 0.0]
				Kind.BLEND_SHAPE:
					var shape := instance.find_blend_shape_by_name(name) if instance.mesh != null else -1
					if shape < 0:
						return [-1, Write.SCALAR]
					bone = shape
					rest = [instance.get_blend_shape_value(shape) * 100.0]
				Kind.MATERIAL:
					rest = [_material_rest(instance, name)]
	if kind == Kind.ACTIVE:
		path = NodePath()
	t.kinds.append(kind)
	t.target_paths.append(path)
	t.bones.append(bone)
	t.names.append(name)
	t.slots.append(t.rest.size())
	if kind != Kind.ACTIVE:
		t.active_renderers.append([])
	for v in rest:
		t.rest.append(v)
	targets[key] = index
	return [index, write]


## The renderers a GameObject's activity shows or hides: those on it or under it in Unity's
## hierarchy, wherever Godot hung them. Each is [path, other ancestors' activity: Array of node
## indices bound later are checked at play by `_active_ok`].
static func _renderers_under(t: Template, model: Model, node: int, prefab: int, source: Node3D) -> Array:
	var out: Array = []
	var records: Array = model.sidecar.get("renderers", [])
	for r in model.renderers.size():
		var instance: MeshInstance3D = model.renderers[r].instance
		if instance == null:
			continue
		var owner := int(model.renderers[r].node)
		if not _under(model, owner, node) or not _under(model, owner, prefab):
			continue
		var path := source.get_path_to(instance)
		var static_ok := bool(model.renderers[r].enabled)
		var walk := owner
		while walk >= 0 and walk != prefab:
			if walk != node and not bool(model.node_info(walk).get("active", true)):
				static_ok = false
			var parent: Variant = model.node_info(walk).get("parent")
			walk = int(parent) if parent != null else -1
		var materials: Array = []
		var record: Dictionary = records[r] if r < records.size() else {}
		for slot: Variant in record.get("materials", []):
			var built: Dictionary = model.materials[int(slot)] if slot != null and int(slot) < model.materials.size() else {}
			materials.append(built.get("material"))
		t.revive.append([path, model.renderers[r].mesh, materials])
		out.append([path, static_ok])
	return out


static func _renderer_of(model: Model, node: int) -> int:
	for r in model.renderers.size():
		if int(model.renderers[r].node) == node:
			return r
	return -1


static func _light_of(node: Node) -> Light3D:
	if node == null:
		return null
	if node is Light3D:
		return node as Light3D
	for child in node.get_children():
		if child is Light3D:
			return child as Light3D
	return null


## A Light property's serialized value, for scaling the Godot light's own by the clip's.
static func _light_rest(model: Model, node: int, property: StringName) -> float:
	for c: Variant in model.node_info(node).get("components", []):
		var component := model.component(int(c))
		if String(component.get("class", "")) == "Light":
			var fields: Dictionary = component.get("fields", {})
			var v: Variant = fields.get(String(property).get_slice(".", 0))
			if v is float or v is int:
				return float(v)
	return 1.0


static func _material_rest(instance: MeshInstance3D, name: StringName) -> float:
	var property := StringName(String(name).get_slice(".", 0))
	var component := String(name).get_slice(".", 1)
	var m := instance.get_surface_override_material(0) as ShaderMaterial if instance.mesh != null and instance.mesh.get_surface_count() > 0 else null
	var v: Variant = m.get_shader_parameter(property) if m != null else null
	return _component(v, component)


static func _component(v: Variant, component: String) -> float:
	var index := "xyzw".find(component) if "xyzw".contains(component) else "rgba".find(component)
	if v is float or v is int:
		return float(v)
	if v is Color:
		return (v as Color)[maxi(index, 0)]
	if v is Vector4:
		return (v as Vector4)[maxi(index, 0)]
	if v is Vector3 and index < 3:
		return (v as Vector3)[maxi(index, 0)]
	return 0.0


# --- One Animator on one copy --------------------------------------------------------------------

func _bind(t: Template, copy: Node3D, adopt: Callable) -> void:
	template = t
	_root = copy
	_values = t.rest.duplicate()
	_scratch = t.rest.duplicate()
	_shown = PackedFloat32Array()
	_shown.resize(t.rest.size())
	_shown.fill(NAN)
	for revive: Array in t.revive:
		var instance := copy.get_node_or_null(revive[0]) as MeshInstance3D
		if instance == null or instance.mesh != null or revive[1] == null:
			continue
		instance.mesh = revive[1]
		var materials: Array = revive[2]
		for k in mini(materials.size(), instance.mesh.get_surface_count()):
			instance.set_surface_override_material(k, materials[k])
	var owned: Dictionary = {}
	_material_names.resize(t.kinds.size())
	_material_lanes.resize(t.kinds.size())
	for i in t.kinds.size():
		var kind := t.kinds[i]
		if kind == Kind.MATERIAL:
			var name := String(t.names[i])
			var component := name.get_slice(".", 1)
			_material_names[i] = StringName(name.get_slice(".", 0))
			_material_lanes[i] = "xyzw".find(component) if "xyzw".contains(component) else "rgba".find(component)
		if kind == Kind.ACTIVE:
			var list: Array = []
			for entry: Array in t.active_renderers[i]:
				list.append([copy.get_node_or_null(entry[0]), entry[1]])
			_nodes.append(null)
			_materials[i] = list
			continue
		var n := copy.get_node_or_null(t.target_paths[i]) if not t.target_paths[i].is_empty() else copy
		_nodes.append(n)
		if kind == Kind.MATERIAL and n is MeshInstance3D:
			var instance := n as MeshInstance3D
			if not owned.has(instance):
				owned[instance] = _own_materials(instance, adopt)
			_materials[i] = owned[instance]
	reset()


## Gives `instance` a copy of each of its materials, once however many curves animate it.
static func _own_materials(instance: MeshInstance3D, adopt: Callable) -> Array:
	var own: Array = []
	for s in instance.mesh.get_surface_count() if instance.mesh != null else 0:
		var m := instance.get_surface_override_material(s)
		if m != null:
			var copy := m.duplicate(true) as Material
			var source := m
			var walk := copy
			while walk != null and source != null and adopt.is_valid():
				if walk is ShaderMaterial:
					adopt.call(source, walk)
				walk = walk.next_pass
				source = source.next_pass
			instance.set_surface_override_material(s, copy)
			m = copy
		own.append(m)
	return own


## Back to the controller's start: every layer in its default state at time 0, parameters at their
## defaults.
func reset() -> void:
	_layers.clear()
	_time = 0.0
	var machines: Array = template.controller.get("machines", [])
	var layers: Array = template.controller.get("layers", [])
	for k in layers.size():
		var spec: Dictionary = layers[k]
		var m := int(spec.get("machine", 0))
		if m < 0 or m >= machines.size():
			continue
		var layer := Layer.new()
		layer.machine = machines[m]
		# The base layer always weighs 1 (Animator.GetLayerWeight(0)).
		layer.weight = 1.0 if k == 0 else float(spec.get("weight", 0.0))
		layer.additive = int(spec.get("blending", 0)) == 1
		layer.state = _enter(layer, int(layer.machine.get("default", 0)))
		_layers.append(layer)
	_parameters.clear()
	for id: int in template.parameters:
		_parameters[id] = template.parameters[id][1]


## Animator.SetFloat / SetInteger / SetBool / SetTrigger by name; false when it has no such
## parameter.
func set_parameter(name: StringName, value: Variant) -> bool:
	if not template.parameter_ids.has(name):
		return false
	_parameters[template.parameter_ids[name]] = value
	return true


func time() -> float:
	return _time


## Runs the state machines `dt` seconds of animator time on.
func advance(dt: float) -> void:
	if dt <= 0.0:
		return
	_time += dt
	for layer in _layers:
		_advance_layer(layer, dt)


## Samples every layer and writes what changed to the copy.
func apply() -> void:
	for i in _values.size():
		_values[i] = template.rest[i]
	for layer in _layers:
		if layer.weight <= 0.0 or layer.state < 0:
			continue
		for i in _scratch.size():
			_scratch[i] = template.rest[i]
		var w := clampf(layer.fade_elapsed / layer.fade, 0.0, 1.0) if layer.next_state >= 0 and layer.fade > 0.0 else 0.0
		_sample_state(layer, layer.state, layer.time, 1.0 - w if layer.next_state >= 0 else 1.0, true)
		if layer.next_state >= 0:
			_sample_state(layer, layer.next_state, layer.next_time, w, false)
		_mix_layer(layer)
	_write()


func _state(layer: Layer, index: int) -> Dictionary:
	var states: Array = layer.machine.get("states", NONE)
	return states[index] if index >= 0 and index < states.size() else NO_STATE


func _clip(state: Dictionary, k: int) -> Clip:
	var clips: Array = state.get("clips", NONE)
	if k >= clips.size() or clips[k] == null:
		return null
	return template.library.clip(int(clips[k]))


func _length(state: Dictionary) -> float:
	var c := _clip(state, 0)
	return c.length if c != null and c.length > 0.0 else 1.0


func _speed(state: Dictionary) -> float:
	var speed := float(state.get("speed", 1.0))
	var parameter := int(state.get("speed_parameter", 0))
	if parameter != 0 and _parameters.has(parameter):
		speed *= float(_parameters[parameter])
	return speed


## The state a destination leads to: a state index, or through the entry and exit selectors the
## first option whose conditions hold (AnimatorStateMachine's entry transitions; exit goes back to
## entry).
func _enter(layer: Layer, destination: int) -> int:
	var hops := 0
	while destination >= SELECTOR and hops < 8:
		var selectors: Array = layer.machine.get("selectors", NONE)
		var s := destination - SELECTOR
		if s >= selectors.size():
			return -1
		var next := -1
		for option: Dictionary in (selectors[s] as Dictionary).get("options", NONE):
			if _holds(option.get("conditions", NONE), false):
				next = int(option.get("to", -1))
				break
		destination = next
		hops += 1
	return destination


func _holds(conditions: Array, consume: bool) -> bool:
	for c: Dictionary in conditions:
		var id := int(c.get("parameter", 0))
		var v: Variant = _parameters.get(id, 0.0)
		var x := float(v) if (v is float or v is int) else (1.0 if v == true else 0.0)
		var threshold := float(c.get("threshold", 0.0))
		var ok := true
		match int(c.get("mode", 0)):
			Condition.IF:
				ok = x != 0.0
			Condition.IF_NOT:
				ok = x == 0.0
			Condition.GREATER:
				ok = x > threshold
			Condition.LESS:
				ok = x < threshold
			Condition.EQUALS:
				ok = x == threshold
			Condition.NOT_EQUAL:
				ok = x != threshold
		if not ok:
			return false
	if consume:
		for c: Dictionary in conditions:
			var id := int(c.get("parameter", 0))
			if template.parameters.has(id) and int(template.parameters[id][0]) == TRIGGER:
				_parameters[id] = false
	return true


func _advance_layer(layer: Layer, dt: float) -> void:
	var steps := 0
	while dt > 0.0 and layer.state >= 0 and steps < MAX_STEPS:
		steps += 1
		var state := _state(layer, layer.state)
		var speed := _speed(state)
		if layer.next_state >= 0:
			var step := minf(dt, layer.fade - layer.fade_elapsed)
			layer.time += step * speed
			layer.next_time += step * _speed(_state(layer, layer.next_state))
			layer.fade_elapsed += step
			dt -= step
			if layer.fade_elapsed >= layer.fade:
				layer.state = layer.next_state
				layer.time = layer.next_time
				layer.next_state = -1
			continue
		var now := _instant(layer, state)
		if not now.is_empty():
			_start(layer, now, state)
			continue
		var length := _length(state)
		var best := INF
		var chosen: Dictionary = NO_STATE
		if speed > 0.0:
			for tr: Dictionary in state.get("transitions", NONE):
				if not bool(tr.get("has_exit_time", false)) or not _holds(tr.get("conditions", NONE), false):
					continue
				var wait := (_exit_at(layer.time / length, float(tr.get("exit_time", 1.0))) - layer.time / length) * length / speed
				if wait < best:
					best = wait
					chosen = tr
		if chosen.is_empty() or best > dt:
			layer.time += dt * speed
			return
		layer.time += best * speed
		dt -= best
		_holds(chosen.get("conditions", NONE), true)
		_start(layer, chosen, state)


## The normalized time at which an exit time is next reached from `n`: an exit time below 1 is
## reached once each loop (AnimatorStateTransition.exitTime).
static func _exit_at(n: float, exit: float) -> float:
	if exit >= 1.0:
		return maxf(exit, n)
	var at := floorf(n - exit) + exit
	if at < n - 1e-6:
		at += 1.0
	return maxf(at, n)


## A transition whose conditions hold now without an exit time: Any State's first, then the state's.
func _instant(layer: Layer, state: Dictionary) -> Dictionary:
	for tr: Dictionary in layer.machine.get("any", NONE):
		var conditions: Array = tr.get("conditions", NONE)
		if conditions.is_empty() and not bool(tr.get("has_exit_time", false)):
			continue
		if bool(tr.get("has_exit_time", false)):
			continue
		if int(tr.get("to", -1)) == layer.state and not bool(tr.get("to_self", true)):
			continue
		if _holds(conditions, true):
			return tr
	for tr: Dictionary in state.get("transitions", NONE):
		var conditions: Array = tr.get("conditions", NONE)
		if bool(tr.get("has_exit_time", false)) or conditions.is_empty():
			continue
		if _holds(conditions, true):
			return tr
	return NO_STATE


func _start(layer: Layer, tr: Dictionary, from: Dictionary) -> void:
	var to := _enter(layer, int(tr.get("to", -1)))
	if to < 0:
		return
	var duration := float(tr.get("duration", 0.0))
	if not bool(tr.get("fixed", true)):
		duration *= _length(from)
	var start := float(tr.get("offset", 0.0)) * _length(_state(layer, to))
	if duration <= 0.0:
		layer.state = to
		layer.time = start
		layer.next_state = -1
		return
	layer.next_state = to
	layer.next_time = start
	layer.fade = duration
	layer.fade_elapsed = 0.0


## The state's clips at its time into `_scratch`, weighted: a 1D blend tree mixes its two leaves
## around the parameter.
func _sample_state(_layer: Layer, index: int, t: float, weight: float, first: bool) -> void:
	if weight <= 0.0:
		return
	var state := _state(_layer, index)
	var clips: Array = state.get("clips", NONE)
	if clips.size() <= 1 or state.get("blend") == null:
		_sample_clip(_clip(state, 0), t, weight, first)
		return
	var thresholds: Array = state.get("thresholds", NONE)
	var x := float(_parameters.get(int(state.get("blend", 0)), 0.0))
	var lo := 0
	var hi := 0
	for k in thresholds.size():
		if float(thresholds[k]) <= x:
			lo = k
	hi = mini(lo + 1, thresholds.size() - 1)
	var u := 0.0
	if hi != lo and float(thresholds[hi]) != float(thresholds[lo]):
		u = clampf((x - float(thresholds[lo])) / (float(thresholds[hi]) - float(thresholds[lo])), 0.0, 1.0)
	_sample_clip(_clip(state, lo), t, weight * (1.0 - u), first)
	if u > 0.0:
		_sample_clip(_clip(state, hi), t, weight * u, false)


func _sample_clip(clip: Clip, t: float, weight: float, first: bool) -> void:
	if clip == null or weight <= 0.0:
		return
	var writes: Array = template.bindings.get(clip.asset, NONE)
	var at := t
	if clip.length > 0.0:
		at = fposmod(t, clip.length) if clip.looping else clampf(t, 0.0, clip.length)
	for b in writes.size():
		var target := int(writes[b][0])
		if target < 0:
			continue
		var slot := template.slots[target]
		match int(writes[b][1]):
			Write.POSITION:
				var p := Vector3(-clip.sample(b, 0, at), clip.sample(b, 1, at), clip.sample(b, 2, at))
				_blend3(slot, p, weight, first)
			Write.SCALE:
				_blend3(slot + 7, Vector3(clip.sample(b, 0, at), clip.sample(b, 1, at), clip.sample(b, 2, at)), weight, first)
			Write.ROTATION:
				var q := Quaternion(clip.sample(b, 0, at), -clip.sample(b, 1, at), -clip.sample(b, 2, at), clip.sample(b, 3, at))
				_blend_rotation(slot + 3, q.normalized(), weight, first)
			Write.EULER:
				var e := Vector3(clip.sample(b, 0, at), clip.sample(b, 1, at), clip.sample(b, 2, at)) * (PI / 180.0)
				var unity := Quaternion(Vector3.UP, e.y) * Quaternion(Vector3.RIGHT, e.x) * Quaternion(Vector3.BACK, e.z)
				_blend_rotation(slot + 3, Quaternion(unity.x, -unity.y, -unity.z, unity.w), weight, first)
			_:
				var v := clip.sample(b, 0, at)
				_scratch[slot] = v if first and weight >= 1.0 else lerpf(_scratch[slot], v, weight)


func _blend3(slot: int, v: Vector3, weight: float, first: bool) -> void:
	for k in 3:
		_scratch[slot + k] = v[k] if first and weight >= 1.0 else lerpf(_scratch[slot + k], v[k], weight)


func _blend_rotation(slot: int, q: Quaternion, weight: float, first: bool) -> void:
	var r := q
	if not (first and weight >= 1.0):
		var from := Quaternion(_scratch[slot], _scratch[slot + 1], _scratch[slot + 2], _scratch[slot + 3]).normalized()
		r = from.slerp(q, weight)
	_scratch[slot] = r.x
	_scratch[slot + 1] = r.y
	_scratch[slot + 2] = r.z
	_scratch[slot + 3] = r.w


## A layer's pose onto the animator's: an override layer by its weight, an additive one as its
## difference from rest.
func _mix_layer(layer: Layer) -> void:
	var w := layer.weight
	for target in template.kinds.size():
		var slot := template.slots[target]
		var width := TRANSFORM_WIDTH if template.kinds[target] == Kind.TRANSFORM else 1
		if template.kinds[target] == Kind.TRANSFORM:
			var q := Quaternion(_scratch[slot + 3], _scratch[slot + 4], _scratch[slot + 5], _scratch[slot + 6])
			var base := Quaternion(_values[slot + 3], _values[slot + 4], _values[slot + 5], _values[slot + 6])
			var rest := Quaternion(template.rest[slot + 3], template.rest[slot + 4], template.rest[slot + 5], template.rest[slot + 6])
			var r := base * (rest.inverse() * q) if layer.additive else q
			r = base.slerp(r.normalized(), w) if w < 1.0 else r.normalized()
			for k in LINEAR:
				var v: float = _values[slot + k] + (_scratch[slot + k] - template.rest[slot + k]) if layer.additive else _scratch[slot + k]
				_values[slot + k] = lerpf(_values[slot + k], v, w)
			_values[slot + 3] = r.x
			_values[slot + 4] = r.y
			_values[slot + 5] = r.z
			_values[slot + 6] = r.w
			continue
		for k in width:
			var v: float = _values[slot + k] + (_scratch[slot + k] - template.rest[slot + k]) if layer.additive else _scratch[slot + k]
			_values[slot + k] = lerpf(_values[slot + k], v, w)


func _changed(slot: int, width: int) -> bool:
	var changed := false
	for k in width:
		if _shown[slot + k] != _values[slot + k]:
			_shown[slot + k] = _values[slot + k]
			changed = true
	return changed


func _write() -> void:
	for target in template.kinds.size():
		var slot := template.slots[target]
		var kind := template.kinds[target]
		if kind == Kind.TRANSFORM:
			if not _changed(slot, TRANSFORM_WIDTH):
				continue
			var q := Quaternion(_values[slot + 3], _values[slot + 4], _values[slot + 5], _values[slot + 6]).normalized()
			var origin := Vector3(_values[slot], _values[slot + 1], _values[slot + 2])
			var s := Vector3(_values[slot + 7], _values[slot + 8], _values[slot + 9])
			var bone := template.bones[target]
			var n := _nodes[target]
			if bone >= 0 and n is Skeleton3D:
				var skeleton := n as Skeleton3D
				skeleton.set_bone_pose_position(bone, origin)
				skeleton.set_bone_pose_rotation(bone, q)
				skeleton.set_bone_pose_scale(bone, s)
			elif n == _root:
				_root.transform = Transform3D(Space.TURN, Vector3.ZERO) * Transform3D(Basis(q).scaled(s), origin)
			elif n is Node3D:
				(n as Node3D).transform = Transform3D(Basis(q) * Basis.from_scale(s), origin)
			continue
		if not _changed(slot, 1):
			continue
		var v := _values[slot]
		match kind:
			Kind.ACTIVE:
				_refresh_active()
			Kind.ENABLED:
				if _nodes[target] is Node3D:
					(_nodes[target] as Node3D).visible = v > 0.5
			Kind.LIGHT:
				var light := _nodes[target] as Light3D
				if light != null:
					var rest := template.rest[slot]
					if not light.has_meta(&"kenbu_rest_energy"):
						light.set_meta(&"kenbu_rest_energy", light.light_energy)
					var base := float(light.get_meta(&"kenbu_rest_energy"))
					match template.names[target]:
						&"m_Intensity":
							light.light_energy = base * (v / rest) if rest != 0.0 else v
						&"m_Range":
							if light is OmniLight3D:
								(light as OmniLight3D).omni_range = v
							elif light is SpotLight3D:
								(light as SpotLight3D).spot_range = v
						&"m_SpotAngle":
							if light is SpotLight3D:
								(light as SpotLight3D).spot_angle = v * 0.5
						&"m_Enabled":
							light.visible = v > 0.5
						&"m_Color.r":
							light.light_color.r = v
						&"m_Color.g":
							light.light_color.g = v
						&"m_Color.b":
							light.light_color.b = v
			Kind.BLEND_SHAPE:
				var mesh := _nodes[target] as MeshInstance3D
				if mesh != null and mesh.mesh != null:
					mesh.set_blend_shape_value(template.bones[target], v / 100.0)
			Kind.MATERIAL:
				_write_material(target, v)


## GameObject activity: a renderer draws while every bound GameObject above it is active and its
## other ancestors were.
func _refresh_active() -> void:
	var seen := _seen
	seen.clear()
	for target in template.kinds.size():
		if template.kinds[target] != Kind.ACTIVE:
			continue
		for entry: Array in _materials[target]:
			var n := entry[0] as Node3D
			if n == null:
				continue
			var shows: bool = bool(entry[1]) and _values[template.slots[target]] > 0.5
			if seen.has(n):
				shows = shows and bool(seen[n])
			seen[n] = shows
	for n: Node3D in seen:
		n.visible = seen[n]


func _write_material(target: int, v: float) -> void:
	var property := _material_names[target]
	var index := _material_lanes[target]
	for m: Variant in _materials.get(target, NONE):
		if not m is ShaderMaterial:
			continue
		var current: Variant = (m as ShaderMaterial).get_shader_parameter(property)
		var value: Variant = v
		if current is Color:
			var c: Color = current
			c[maxi(index, 0)] = v
			value = c
		elif current is Vector4:
			var c4: Vector4 = current
			c4[maxi(index, 0)] = v
			value = c4
		elif current is Vector3:
			var c3: Vector3 = current
			c3[clampi(index, 0, 2)] = v
			value = c3
		Translated.set_parameter(m as Material, property, value)
