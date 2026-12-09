## BeatMods avatars worn as the player's body (content/avatars/, avatar/avatar.gd): 32 of the 463
## in the local BeatMods mirror, picked to cover it: well-known ones, ones heavy with Dynamic Bones,
## full-body-tracking ones, rigs stretched unevenly, odd rigs (a pony, a duck, an emoji, MMD, legs
## bent like an animal's, a huge head) and random ones. Each is converted, loaded, worn, sized for a
## player and driven through Kenbu's own motion (avatar/synthetic.gd: game/autoplay.gd's HUMAN style
## over all 12 grid places, cuts with a duck) and, with MOTION_DIR, a slice of a BeatLeader replay
## around its crouch walls (the Jingo Jungle replays and their manifest.json; third-party data,
## local only). The gate, every frame of every take:
## - the hands within 0.5 mm of their grips;
## - no bone further from its parent than at rest after the calibration, by 0.1 mm;
## - planted feet sliding at most 0.5 mm a frame;
## - no bone pose that is not a number;
## - the solver and the Dynamic Bones within 1.5 ms a frame on average, making no objects.
## Also: the sizing (the eyes at the player's height; in a T-pose the grips as far apart as the
## player's span asks, within a tenth; standing still, knees no more bent than standing asks; the
## per-avatar height setting standing it straight for a player whose head is lower), the loading on a worker thread (the body's shape
## measured there as on the main thread) and the fallback to Kenbu's
## own body with a message, the setting and its page, main.gd's swap between songs, and what
## CustomAvatars' data does (exclusions, VRIK settings, closed hands, Dynamic Bones, events).
## The mirror beside the menu (avatar/showroom.gd) shows Miku V3 upright, arms hanging, with her
## twintails behind her head.
## Avatars switched over and over, on the player's body and beside the menu (shown, hidden, asked
## for again before the last one arrived), log no error: no skeleton runs a modifier once its model
## is taken off, the modifiers are the worn skeleton's, no frame draws a body not posed, and nothing
## is left behind.
## Dynamic Bones are also driven on real frames, as in play (content/avatars/dynamic_bones.gd): Miku
## V3's tie stays on her chest, Chocola's skirt never flips up, both swing and start without a whip,
## nothing whips after a reset in place, a recentre or a teleport, no segment sinks into the legs
## or hips, the solver's bones are left as it
## posed them, a component turned off by an event or an inactive object rests, and the colliders are
## the size the author made them.
## YoRHa No.2 Type A's Cloth sword tassel, run as Dynamic Bone, hangs under its pommel through the cuts.
## Checks failing by a known issue (docs/ARCHITECTURE.md, "Known issues (deferred)") print as KNOWN
## every run and are left out of the exit code.
## A bounded Dynamic Bone (content/dynamic_bone.gd `bounded`, as avatars run them) never flings: a
## rope with no stiffness nor elasticity, an arm's capsule swept up through it at 7 m/s, at 72, 90
## and 120 Hz, through hitches, a teleport and a frame that is not a number (runs without the mirror);
## and Miku V3's twintails stay below their roots while both arms swing from behind her hips to over
## her head and back.
## Skipped (exit 0) without MODELSABER_DIR (default ~/projs/modelsaber) or the importer.
## Conversions go to AVATARS_WORK (default: the system's temp folder), one at a time.
## Run: godot --headless --xr-mode off --path . --script res://tests/avatars_test.gd
extends SceneTree

const Avatar = preload("res://avatar/avatar.gd")
const Humanoid = preload("res://avatar/humanoid.gd")
const Synthetic = preload("res://avatar/synthetic.gd")
const Playback = preload("res://avatar/playback.gd")
const Metrics = preload("res://avatar/metrics.gd")
const Take = preload("res://avatar/take.gd")
const Bsor = preload("res://avatar/bsor.gd")
const Loader = preload("res://content/loader.gd")
const Materials = preload("res://content/materials.gd")
const Model = preload("res://content/model.gd")
const Avatars = preload("res://content/avatars/avatars.gd")
const Wear = preload("res://content/avatars/wear.gd")
const Ik = preload("res://content/avatars/ik.gd")
const DynamicBones = preload("res://content/avatars/dynamic_bones.gd")
const DynamicBone = preload("res://content/dynamic_bone.gd")
const NodeBone = preload("res://content/sabers/dynamic_bone.gd")
const BodyShape = preload("res://content/avatars/body_shape.gd")
const Events = preload("res://content/avatars/events.gd")
const Layers = preload("res://game/layers.gd")
const TPose = preload("res://xr/tpose.gd")
const Settings = preload("res://ui/settings.gd")
const SettingsScreen = preload("res://ui/settings_screen.gd")
const Showroom = preload("res://avatar/showroom.gd")
const Score = preload("res://game/score.gd")

## BeatMods ids. Well-known: Ooka Miko (the old default), 2B, Master Chief, Goku, Rick Sanchez,
## Darth Vader, Luke Skywalker, Miku v4. Dynamic Bones: Ukon (87 of them), Siro, Tifa (kimono),
## Nekomata Rin, Emo Natalie (3,852 nodes), Miku V3 and Chocola (the real-frame checks' tie and
## skirt). Full-body tracking: Strong Knight, Marie Rose, Aerith. Uneven scales: Pepsi Man, Cloud
## Strife, Pocket Noctis. Odd rigs: Rainbow Dash, Duck, Yui Hirasawa (MMD, hips at the floor),
## Thinking (an emoji), Zoroark, Hollow Knight. Random (seed 7): the last five.
const AVATARS: PackedStringArray = ["3936", "5129", "6331", "3965", "4010", "5117", "4567", "6236",
	"5208", "4326", "6260", "5985", "5977", "6349", "6350", "4120", "6351", "6344", "4153", "3989",
	"5226", "4843", "3967", "4405", "4056", "4125", "5107", "4442", "4204", "5039", "5329", "4025"]
## Checked one by one below: FirstPersonExclusion, VRIK settings off VRIK's defaults, a closed hand
## (PoseManager), EventManager calls, no humanoid rig.
const EXCLUDING: String = "3940"
const TUNED: String = "3941"
const CLOSED_HAND: String = "6331"
const EVENTS: String = "3965"
const NO_RIG: String = "3938"
## Real-frame Dynamic Bones: Miku V3's necktie lies on her chest colliders, Chocola's skirt (20
## chains) hangs over her legs' and hips' colliders.
const TIE: String = "6349"
const SKIRT: String = "6350"
## The face materials (BeatSaber/Lit Glow, on textures that wrap) of Chocola and of Vanilla, whose
## faces showed a seam from 4 m away (`_check_faces_clamped`).
const CHOCOLA_FACE: String = "Face New41_1"
const VANILLA: String = "6367"
const VANILLA_FACE: String = "Face New39"
## Unity Cloth carried over as Dynamic Bones (tools/kenbu-import/src/cloth.rs): YoRHa No.2 Type
## A's back sword has a cloth tassel pinned at its pommel, skinned to Weapon1_back_strand_2..7, which
## Kenbu left standing up from the pommel. It hangs below the pommel through the cuts, by at least
## CLOTH_HANG (metres) once settled. Her hair textures ship with one mip level (content/mips.gd).
const CLOTH: String = "6369"
const CLOTH_HANG: float = 0.05
## Rigs too far from a person's build to be fitted (avatar/avatar.gd FIT_SHARE): the duck's arms are
## too short even stretched, 4025's shoulders and arms too wide. Each is refused, and the real path
## then wears Kenbu's own body.
const UNFITTED: PackedStringArray = ["3967", "4025"]
const GATE: Dictionary = {"hand_error_max_mm": 0.5, "bone_length_error_max_mm": 0.1, "foot_slide_max_mm": 0.5}
const COST_MS: float = 1.5
const COST_FRAMES: int = 600
const COST_ROUNDS: int = 3
const EYES: float = 1.65
const SPAN_SHARE: float = 0.1
## A replay is played from this long before its first crouch wall to this long after it.
const BEFORE_DUCK: float = 4.0
const AFTER_DUCK: float = 8.0
const NAN_EVERY: int = 10
## The bounded rope (`_check_bounded`): links, their length, the capsule's sweep up and back and its
## arc's radius, and
## the most its tip may move against its root (m/s, twice
## content/dynamic_bone.gd BOUND_SPEED: a step's clamp, then the link pulled after its parent's).
const ROPE_LINKS: int = 10
const ROPE_LINK: float = 0.15
const SWEEP_UP: float = 0.35
const SWEEP_RADIUS: float = 0.9
const SWEEP_DOWN: float = 0.75
const ROPE_SPEED: float = 2.0 * DynamicBone.BOUND_SPEED
## Dynamic Bone alone swings the rope's tip within ROPE_FLUNG of its length of the root's height;
## bounded, it stays ROPE_HANGS of its length below the root.
const ROPE_FLUNG: float = 0.25
const ROPE_HANGS: float = 0.5
## Miku V3's arms swing from behind her hips to overhead in SWING_UP seconds, every SWING_EVERY.
const SWING_UP: float = 0.2
const SWING_EVERY: float = 1.2
## Real frames: the first SETTLE_FRAMES are only watched for a whip (the Dynamic Bones start on the
## rest shape, which some colliders overlap), and the body is reset at RESET_FRAME of an idle take
## and watched for RESET_WATCH frames.
const SETTLE_FRAMES: int = 90
const RESET_FRAME: int = 300
const RESET_WATCH: int = 60
## The tie may lie further off the chest than at rest by TIE_OFF_P95 on 95% of frames and
## TIE_OFF_MAX at most, and sink at most TIE_IN past its rest gap into it (metres).
const TIE_OFF_P95: float = 0.02
const TIE_OFF_MAX: float = 0.04
const TIE_IN: float = 0.01
## Each skirt chain's root-to-tip direction against its rest one, carried by the bone the chain hangs
## from: on average and at most (degrees); mirrored chains at idle agree within SKIRT_MIRROR.
const SKIRT_MEAN: float = 10.0
const SKIRT_MAX: float = 60.0
const SKIRT_MIRROR: float = 3.0
## After a reset no tie or skirt joint turns further than this from its rest direction (degrees).
const RESET_MAX: float = 30.0
## Through the cuts some tie joint and some skirt chain turn at least this far from rest (degrees):
## the Dynamic Bones run at all.
const MOVES: float = 5.0
## The skirt starts on its rest shape, which its leg colliders overlap: the first steps push it out
## and it springs back to its flare within about 25 frames, as Dynamic Bone's own OnEnable does. While
## it starts no joint turns further than this (degrees) and no chain's tip rises above its root.
const START_MAX: float = 75.0
const COLLIDER_SIZE: float = 0.001
## The most a Dynamic Bone segment may sink into the body at its skin (metres): the guards' capsules
## lie a tenth inside it (0.7 cm on a thigh).
const BODY_IN: float = 0.015
## Standing still with the headset at the eye height it is sized for, a body's knees are bent at
## most STANDING_KNEE degrees (the median frame), or its own rest bend and STANDING_KNEE_SLACK
## (Strong Knight is modelled at 17, Zoroark's legs are an animal's). A leg the solver holds at
## LEG_REACH is 7.2 degrees from straight and the idle take's 4 mm bob adds a degree or two; a body
## sized a centimetre too tall stands at 16 or more (Chocola and Miku V3: 1 cm under the eyes 16,
## 2 cm 24, 3 cm 30 degrees), which is the crouch players see.
const STANDING_KNEE: float = 12.0
const STANDING_KNEE_SLACK: float = 5.0
## A body whose head is further than this off the headset at idle is held down by its reach (its
## arms too short for hands at rest), not by its size: printed, not gated (Goku, Hollow Knight).
const STANDING_HEAD_CM: float = 0.5
## The player of the height check stands this far under the eye height they calibrated.
const STANCE_DROP: float = 0.03
## The mirror beside the menu (avatar/showroom.gd): the player stands upright, eyes at EYES, arms
## hanging with the controllers at their sides: a person's grip hangs about 0.54 of the eye height
## under the eyes with the arm straight (shoulder joint 0.148, arm 0.348, wrist to the palm's middle
## 0.046; ANSUR II), a relaxed arm a little higher. Watched for MIRROR_SECONDS after it is shown,
## from SETTLE_FRAMES on.
const MIRROR_HANG := Vector3(0.2, -0.52, -0.05)
const MIRROR_SECONDS: float = 3.0
## Then the player points at the menu (the grips MIRROR_POINT under and ahead of the eyes) for
## MIRROR_POINT_SECONDS, lowers the arms over MIRROR_LOWER_SECONDS and lets them hang again: within
## MIRROR_STAND_AGAIN seconds of that the knees are straight again, for MIRROR_SECONDS.
const MIRROR_POINT := Vector3(0.2, -0.27, -0.4)
const MIRROR_POINT_SECONDS: float = 1.0
const MIRROR_LOWER_SECONDS: float = 0.6
const MIRROR_STAND_AGAIN: float = 3.0
## Switching (`_check_switching`): the avatars worn in turn (Miku V3's and Chocola's Dynamic Bones,
## Ooka Miko's none, Kenbu's own ""), SWITCH_ROUNDS times over.
const SWITCHED: PackedStringArray = [TIE, SKIRT, "5129", ""]
const SWITCH_ROUNDS: int = 4
const SWITCH_SETTLE: int = 10
## How far a hand drawn after a switch may hold its grip from where `drive` put it (metres): a body
## in its rest pose or a pose from before holds its hands far off.
const SWITCH_HAND_OFF: float = 0.05
## Which of SWITCHED is put on while the body is hidden and not driven, as when the headset loses
## tracking.
const SWITCH_UNTRACKED: int = 2


## Every error logged while it listens.
class Catch extends Logger:
	var errors: PackedStringArray = []
	var mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
			_error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		mutex.lock()
		errors.append("%s:%d %s: %s" % [file, line, function, rationale if not rationale.is_empty() else code])
		mutex.unlock()


## Drives the avatars after the frame's loads land, as main.gd does (its process_priority).
class Driver extends Node:
	var targets: Array[Node3D] = []
	## Called once after the next frame's drive, as a menu click handled late in a frame is.
	var then: Array[Callable] = []

	func _init() -> void:
		process_priority = 50

	func _process(delta: float) -> void:
		# Swaying a little, so that a pose from an earlier frame is not this frame's.
		var sway := Vector3(0.02 * sin(Engine.get_process_frames() * 0.3), 0.0, 0.0)
		var head := Transform3D(Basis.IDENTITY, Vector3(0.0, EYES, 0.0) + sway)
		var left := Transform3D(Basis.IDENTITY, Vector3(-0.22, EYES - 0.52, -0.28) + sway)
		var right := Transform3D(Basis.IDENTITY, Vector3(0.22, EYES - 0.52, -0.28) + sway)
		for target in targets:
			if is_instance_valid(target):
				target.call(&"drive", head, left, right, delta)
		for c in then:
			c.call()
		then.clear()

var _failures: int = 0
var _checks: int = 0
var _store: String = ""
var _work: String = ""
var _replays: Array[Take] = []
var _cost: Dictionary = {}
var _started: bool = false
var _known_issues: Array[String] = []
## Called on every real frame while `_drive_real` drives an avatar.
var _per_frame: Callable = Callable()


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run.call_deferred()
	if _per_frame.is_valid():
		_per_frame.call()
	return false


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL ", what)


## A check that fails by a known issue listed in docs/ARCHITECTURE.md: printed, not a failure.
func _known(ok: bool, what: String) -> void:
	_checks += 1
	if ok:
		print("avatars_test: a known issue passes now, take it off the list: ", what)
	else:
		_known_issues.append(what)
		print("KNOWN ", what)


func _run() -> void:
	_check_bounded()
	var store := OS.get_environment("MODELSABER_DIR")
	_store = (store if not store.is_empty() else OS.get_environment("HOME").path_join("projs/modelsaber")).path_join("avatar")
	if not DirAccess.dir_exists_absolute(_store) or not FileAccess.file_exists(Loader.importer_path()):
		print("avatars_test: skipped (no BeatMods mirror at %s or no kenbu-import)" % _store)
		quit(0)
		return
	_work = OS.get_environment("AVATARS_WORK")
	if _work.is_empty():
		_work = OS.get_temp_dir().path_join("kenbu-avatars-test")
	DirAccess.make_dir_recursive_absolute(_work)
	_read_replays()
	_check_settings()
	_check_own_standing()
	for i in AVATARS.size():
		_check_avatar(AVATARS[i], i)
	_check_vanilla_face()
	_check_data()
	await _check_tie()
	await _check_skirt()
	await _check_cloth()
	await _check_mirror()
	await _check_loading()
	await _check_switching()
	await _check_prepared()
	await _check_main()
	var worst := ""
	for id: String in _cost:
		if worst.is_empty() or float(_cost[id]) > float(_cost[worst]):
			worst = id
	print("avatars_test: heaviest frame %s %.3f ms on average" % [worst, float(_cost.get(worst, 0.0))])
	for issue in _known_issues:
		print("avatars_test: known issue, out of the gate (docs/ARCHITECTURE.md): ", issue)
	print("avatars_test: %d checks, %d failures, %d known issues" % [_checks, _failures, _known_issues.size()])
	Loader.remove_tree(_work)
	quit(1 if _failures > 0 else 0)


## Converts BeatMods avatar `id` into the work folder and loads it, textures and all; null when it
## does not.
func _load(id: String) -> Model:
	var folder := _store.path_join(id)
	var bundle := ""
	for f in DirAccess.get_files_at(folder):
		if f.get_extension().to_lower() == "avatar":
			bundle = folder.path_join(f)
	var dir := _work.path_join(id)
	var summary := Loader.import_bundle(bundle, dir)
	_expect(bool(summary.get("ok", false)), "%s converts: %s" % [id, summary.get("error", "")])
	var model := Loader.load_model(dir)
	_expect(model != null, "%s loads" % id)
	if model != null:
		Loader.finish(model)
	return model


func _new_avatar() -> Node3D:
	var avatar: Node3D = Avatar.new()
	avatar.model = Node3D.new()
	get_root().add_child(avatar)
	avatar.model.free()
	avatar.model = null
	return avatar


func _drop(avatar: Node3D, model: Model, id: String) -> void:
	avatar.free()
	if model != null:
		model.release()
	Loader.remove_tree(_work.path_join(id))


# --- The 30 -------------------------------------------------------------------------------------

func _check_avatar(id: String, index: int) -> void:
	var model := _load(id)
	if model == null:
		Loader.remove_tree(_work.path_join(id))
		return
	var name := String(model.sidecar.get("descriptor", {}).get("name", id))
	var avatar := _new_avatar()
	var problem := Wear.put_on(avatar, model, _work.path_join(id))
	if UNFITTED.has(id):
		_expect(problem.contains("human proportions") and avatar.imported == null,
			"%s %s is refused for its build, keeping the body it wore: %s" % [id, name, problem])
		print("avatars_test: %-5s %-22s | refused: %s" % [id, name.left(22), problem])
		avatar.free()
		Loader.remove_tree(_work.path_join(id))
		return
	_expect(problem.is_empty(), "%s %s is worn: %s" % [id, name, problem])
	if not problem.is_empty():
		avatar.free()
		Loader.remove_tree(_work.path_join(id))
		return
	_check_sizing(avatar, id)
	_check_standing(avatar, id, name)
	if id == TIE or id == SKIRT:
		_check_height_setting(avatar, id, name)
	if id == SKIRT:
		_check_face_clamped(model, SKIRT, CHOCOLA_FACE)
	var span := TPose.span_of(Avatar.PERSON_GRIPS_PER_HEIGHT * TPose.standing_height(EYES), EYES)
	var takes: Array[Take] = [Synthetic.grid_cuts(EYES)]
	var cuts := Synthetic.cuts(6.0, 130.0, EYES)
	Synthetic.duck(cuts, 2.0, 0.5, 1.0)
	cuts.name = "cuts_duck"
	takes.append(cuts)
	if not _replays.is_empty():
		takes.append(_replays[index % _replays.size()])
	var line := "avatars_test: %-5s %-22s" % [id, name.left(22)]
	for take in takes:
		var s := _play(avatar, take, span if take.source == "synthetic" else 0.0, id)
		for key: String in GATE:
			_expect(float(s[key]) <= float(GATE[key]), "%s %s on %s: %s %.4f, at most %.2f" % [id, name, take.name, key, s[key], GATE[key]])
		line += " | %s hand %.3f len %.3f slide %.2f head99 %.1f" % [take.name.left(14), s.hand_error_max_mm,
			s.bone_length_error_max_mm, s.foot_slide_max_mm, s.head_error_p99_cm]
	var cost := _cost_of(avatar, takes[0], span)
	_cost[id] = cost
	_expect(cost <= COST_MS, "%s %s: the solver and Dynamic Bones take %.3f ms a frame, at most %.1f" % [id, name, cost, COST_MS])
	var dynamic_bones: DynamicBones = avatar.extras.dynamic_bones
	print(line + " | arms %.2f particles %d cost %.3f ms" % [avatar.arm_fit,
		dynamic_bones.particle_count() if dynamic_bones != null else 0, cost])
	_drop(avatar, model, id)


## In a T-pose the calibrated avatar's eyes are at the player's and its grips as far apart as the
## player's span asks (the span less a grip-to-fingertip per hand), within SPAN_SHARE.
func _check_sizing(avatar: Node3D, id: String) -> void:
	var span := TPose.span_of(Avatar.PERSON_GRIPS_PER_HEIGHT * TPose.standing_height(EYES), EYES)
	avatar.calibrate(EYES, span)
	var h: Humanoid = avatar.humanoid
	var eyes := _standing_eyes(avatar)
	_expect(absf(eyes - EYES) < 0.001, "%s: calibrated eyes stand at %.4f m for %.2f" % [id, eyes, EYES])
	var apart := 0.0
	var wanted := span - 2.0 * TPose.grip_to_fingertip(EYES)
	for side in 2:
		var shoulder: Vector3 = avatar.model_global() * h.rest[h.upper_arm[side]].origin
		var reach := 0.0
		var at: Vector3 = shoulder
		for bone in [h.lower_arm[side], h.hand[side]]:
			var next: Vector3 = avatar.model_global() * h.rest[bone].origin
			reach += at.distance_to(next)
			at = next
		var grip: Vector3 = avatar.model_global() * (h.rest[h.hand[side]] * h.grip_in_hand[side].origin)
		reach += at.distance_to(grip) * (grip - at).normalized().dot((at - shoulder).normalized())
		apart += reach
	apart += (avatar.model_global() * h.rest[h.upper_arm[0]].origin).distance_to(avatar.model_global() * h.rest[h.upper_arm[1]].origin)
	_expect(absf(apart - wanted) <= SPAN_SHARE * wanted, "%s: in a T-pose the grips are %.3f m apart for the %.3f m a %.2f m span asks (arms %.2f of its own)" % [
		id, apart, wanted, span, avatar.arm_fit])


## Where the sized avatar's eyes are when it stands as the solver stands it, metres.
static func _standing_eyes(avatar: Node3D) -> float:
	var h: Humanoid = avatar.humanoid
	return (avatar.model_global() * h.eyes).y + h.stance_rise * avatar.model.scale.x


## Standing still under a headset at the eye height it is sized for, the body does not crouch.
func _check_standing(avatar: Node3D, id: String, name: String) -> void:
	var s := _stand(avatar, EYES, EYES)
	var rest := _rest_knee(avatar)
	var most := maxf(STANDING_KNEE, rest + STANDING_KNEE_SLACK)
	var line := "avatars_test: %-5s %-22s | standing knees %.1f degrees (rest %.1f), head %.2f cm off" % [
		id, name.left(22), s.standing_knee_p50_deg, rest, s.head_error_p50_cm]
	if float(s.head_error_p50_cm) > STANDING_HEAD_CM:
		print(line, ": held down by its reach, not gated")
		return
	print(line)
	_expect(float(s.standing_knee_p50_deg) <= most, "%s %s stands with its knees bent %.1f degrees, at most %.1f" % [
		id, name, s.standing_knee_p50_deg, most])


## The height setting (ui/settings.gd `avatar_height`), as main.gd applies it: a player whose head
## stands STANCE_DROP under their calibrated eye height sees the body crouch, and lowering the
## avatar's height by that stands it straight again, its eyes at the share of theirs.
func _check_height_setting(avatar: Node3D, id: String, name: String) -> void:
	var head := EYES - STANCE_DROP
	var rest := _rest_knee(avatar)
	var most := maxf(STANDING_KNEE, rest + STANDING_KNEE_SLACK)
	var automatic := _stand(avatar, EYES, head)
	var settings := Settings.new("user://avatars_test_height.cfg")
	settings.set_avatar_height(id.md5_text(), head / EYES)
	var share := settings.avatar_height(id.md5_text())
	var adjusted := _stand(avatar, EYES * share, head)
	var standing := _standing_eyes(avatar)
	print("avatars_test: %s %s with the head %.0f cm low: knees %.1f automatic, %.1f at %.1f%%" % [
		id, name, STANCE_DROP * 100.0, automatic.standing_knee_p50_deg, adjusted.standing_knee_p50_deg, share * 100.0])
	_expect(float(automatic.standing_knee_p50_deg) > most, "%s: a head %.0f cm under the sized eyes crouches (knees %.1f)" % [
		id, STANCE_DROP * 100.0, automatic.standing_knee_p50_deg])
	_expect(float(adjusted.standing_knee_p50_deg) <= most and absf(standing - EYES * share) < 0.001
		and float(adjusted.head_error_p50_cm) <= STANDING_HEAD_CM,
		"%s: at %.1f%% its eyes stand at %.4f m for %.4f and it stands straight (knees %.1f, head %.2f cm off)" % [
		id, share * 100.0, standing, EYES * share, adjusted.standing_knee_p50_deg, adjusted.head_error_p50_cm])


## How `avatar` sized for eyes `sized` metres high stands still with its headset at `head` metres
## and its hands at rest: its knees' bend on the median frame (both knees, degrees) and the
## metrics' head error.
func _stand(avatar: Node3D, sized: float, head: float) -> Dictionary:
	var span := TPose.span_of(Avatar.PERSON_GRIPS_PER_HEIGHT * TPose.standing_height(sized), sized)
	var pb := Playback.new()
	pb.setup(avatar, Synthetic.idle(3.0, head), span)
	avatar.calibrate(sized, span)
	var knees: Array[float] = []
	var h: Humanoid = avatar.humanoid
	pb.on_frame = func(frame: int, a: Node3D) -> void:
		if frame < SETTLE_FRAMES:
			return
		var skeleton: Skeleton3D = a.skeleton
		for side in 2:
			var knee := skeleton.get_bone_global_pose(h.lower_leg[side]).origin
			var bend := (skeleton.get_bone_global_pose(h.upper_leg[side]).origin - knee).angle_to(
				skeleton.get_bone_global_pose(h.foot[side]).origin - knee)
			knees.append(180.0 - rad_to_deg(bend))
	while pb.step(1000):
		pass
	return {"standing_knee_p50_deg": Metrics.percentile(PackedFloat32Array(knees), 50.0),
		"head_error_p50_cm": float(pb.metrics.summary().head_error_p50_cm)}


## The most either knee is bent in the model's rest pose, degrees.
static func _rest_knee(avatar: Node3D) -> float:
	var h: Humanoid = avatar.humanoid
	var most := 0.0
	for side in 2:
		var knee := h.rest[h.lower_leg[side]].origin
		var bend := (h.rest[h.upper_leg[side]].origin - knee).angle_to(h.rest[h.foot[side]].origin - knee)
		most = maxf(most, 180.0 - rad_to_deg(bend))
	return most


## Plays `take` through `avatar` and returns its metrics, with every NAN_EVERY-th frame's bones
## checked for numbers.
func _play(avatar: Node3D, take: Take, span: float, id: String) -> Dictionary:
	var pb := Playback.new()
	pb.setup(avatar, take, span)
	avatar.reset()
	var bad: Array[int] = [0]
	pb.on_frame = func(frame: int, a: Node3D) -> void:
		if frame % NAN_EVERY != 0:
			return
		var skeleton: Skeleton3D = a.skeleton
		for bone in skeleton.get_bone_count():
			var pose := skeleton.get_bone_global_pose(bone)
			if not (pose.origin.is_finite() and pose.basis.x.is_finite() and pose.basis.y.is_finite() and pose.basis.z.is_finite()):
				bad[0] += 1
	while pb.step(1000):
		pass
	_expect(bad[0] == 0, "%s on %s: %d bone poses are not numbers" % [id, take.name, bad[0]])
	return pb.metrics.summary()


## The skeleton's update (the solver's modifiers and the Dynamic Bones) per frame, without
## the metrics, milliseconds on average; nothing in it may make an object. The take is replayed up
## to COST_ROUNDS times and the cheapest round counts: another process taking the CPU only ever
## adds time, so the least is the solver's own.
func _cost_of(avatar: Node3D, take: Take, span: float) -> float:
	var pb := Playback.new()
	pb.setup(avatar, take, span)
	var skeleton: Skeleton3D = avatar.skeleton
	skeleton.skeleton_updated.disconnect(pb._on_updated)
	var frames := mini(COST_FRAMES, take.count())
	var least := INF
	for _attempt in COST_ROUNDS:
		avatar.reset()
		for i in 30:
			_frame(avatar, pb, i)
		var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
		var spent := 0
		for i in range(30, frames):
			spent += _frame(avatar, pb, i)
		_expect(Performance.get_monitor(Performance.OBJECT_COUNT) == objects, "the avatar's frames make no objects: %d -> %d" % [
			objects, Performance.get_monitor(Performance.OBJECT_COUNT)])
		least = minf(least, float(spent) / 1000.0 / maxf(frames - 30, 1))
		if least <= COST_MS:
			break
	return least


func _frame(avatar: Node3D, pb: Playback, i: int) -> int:
	var dt := 1.0 / 90.0
	avatar.drive(pb.head(i), pb.grip(i, 0), pb.grip(i, 1), dt)
	avatar.skeleton.advance(dt)
	var started := Time.get_ticks_usec()
	avatar.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)
	return Time.get_ticks_usec() - started


## Slices of the replays in MOTION_DIR around their first crouch wall (manifest.json), or none.
func _read_replays() -> void:
	var folder := OS.get_environment("MOTION_DIR")
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		print("avatars_test: no replays (set MOTION_DIR to the Jingo Jungle replays)")
		return
	var walls: Dictionary = {}
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("manifest.json")))
	if manifest is Dictionary:
		for r: Variant in (manifest as Dictionary).get("replays", []):
			if r is Dictionary and not ((r as Dictionary).get("crouch_walls_s", []) as Array).is_empty():
				walls[String((r as Dictionary).file)] = float(((r as Dictionary).crouch_walls_s as Array)[0])
	var files := DirAccess.get_files_at(folder)
	files.sort()
	for file in files:
		if not file.ends_with(".bsor"):
			continue
		var take: Take = Bsor.read(folder.path_join(file))
		if take == null:
			continue
		var wall := float(walls.get(file, take.duration() * 0.5))
		var first := 0
		while first < take.count() - 1 and take.time(first) < wall - BEFORE_DUCK:
			first += 1
		var last := first
		while last < take.count() - 1 and take.time(last) < wall + AFTER_DUCK:
			last += 1
		var slice: Take = take.slice(first, last)
		slice.name = file.get_basename().left(14)
		_replays.append(slice)
	print("avatars_test: %d replay slices around their first crouch wall" % _replays.size())


# --- CustomAvatars' data ------------------------------------------------------------------------

func _check_data() -> void:
	# FirstPersonExclusion: what it lists is hidden from cameras at the eyes, seen from the others.
	var model := _load(EXCLUDING)
	var avatar := _new_avatar()
	_expect(Wear.put_on(avatar, model, _work.path_join(EXCLUDING)).is_empty(), "%s is worn" % EXCLUDING)
	var hidden := Wear.excluded_nodes(model)
	var excluded := 0
	for r: Dictionary in model.renderers:
		var instance: MeshInstance3D = r.instance
		if instance == null:
			continue
		if hidden.has(int(r.node)):
			excluded += 1
			_expect(instance.layers == Layers.THIRD_PERSON_ONLY, "an excluded mesh is third-person only")
			_expect(Layers.spectator_mask(true, true, true, true, 0) & instance.layers == 0
				and Layers.spectator_mask(false, true, true, true, 0) & instance.layers != 0,
				"an excluded mesh is hidden in first person and seen in third")
		_expect(Layers.HEADSET_MASK & instance.layers == 0, "the headset never draws the avatar")
	_expect(excluded > 0, "%s has meshes FirstPersonExclusion lists: %d" % [EXCLUDING, excluded])
	_drop(avatar, model, EXCLUDING)
	# VRIK settings the avatar sets off VRIK's defaults reach the solver; minHeadHeight does not.
	model = _load(TUNED)
	var taken: Dictionary = {}
	var settings := Ik.settings_of(model, taken)
	print("avatars_test: %s VRIK settings taken: %s; left out: %s" % [TUNED, taken, Ik.UNUSED.keys()])
	_expect(taken.has("locomotion/footDistance") and is_equal_approx(settings.foot_distance, float(taken["locomotion/footDistance"])),
		"%s's foot distance %.2f reaches the solver" % [TUNED, settings.foot_distance])
	_expect(is_equal_approx(settings.min_head_height, Ik.Settings.new().min_head_height), "minHeadHeight is left out")
	model.release()
	Loader.remove_tree(_work.path_join(TUNED))
	# A closed hand from PoseManager holds the grips in place of the generic curl.
	model = _load(CLOSED_HAND)
	avatar = _new_avatar()
	_expect(Wear.put_on(avatar, model, _work.path_join(CLOSED_HAND)).is_empty(), "%s is worn" % CLOSED_HAND)
	var closed := Wear.closed_hand(model, avatar.skeleton, model.humanoid_bone_names())
	_expect(closed.size() >= 20, "%s closes %d finger bones from its PoseManager" % [CLOSED_HAND, closed.size()])
	var pb := Playback.new()
	pb.setup(avatar, Synthetic.idle(1.0, EYES))
	var worst := [0.0]
	pb.on_frame = func(_frame: int, a: Node3D) -> void:
		for bone: int in closed:
			worst[0] = maxf(worst[0], a.skeleton.get_bone_pose_rotation(bone).angle_to(closed[bone]))
	while pb.step(500):
		pass
	_expect(worst[0] < 1e-4, "the fingers hold PoseManager's closed hand: %.6f radians off" % worst[0])
	_drop(avatar, model, CLOSED_HAND)
	# EventManager: SetActive calls change what draws; Animator calls are logged and left.
	model = _load(EVENTS)
	avatar = _new_avatar()
	_expect(Wear.put_on(avatar, model, _work.path_join(EVENTS)).is_empty(), "%s is worn" % EVENTS)
	var events: Events = avatar.extras.events
	var calls: Array = events.calls.get("OnLevelStart", [])
	_expect(not calls.is_empty(), "%s has OnLevelStart calls: %d" % [EVENTS, calls.size()])
	avatar.raise_event("OnLevelStart")
	var last: Dictionary = {}
	for call: Array in calls:
		if int(call[0]) == Events.Kind.SET_ACTIVE:
			last[int(call[1])] = bool(call[2])
	_expect(not last.is_empty(), "OnLevelStart sets objects active or not")
	for node: int in last:
		_expect((model._active[node] == 1) == bool(last[node]), "OnLevelStart's SetActive(%s) on node %d" % [last[node], node])
	_drop(avatar, model, EVENTS)
	# Dynamic Bones: Ooka Miko's hair swings when the body turns (the skeleton stepped by hand, as
	# avatar/playback.gd does, its modifiers taking each frame's time).
	model = _load("3936")
	avatar = _new_avatar()
	_expect(Wear.put_on(avatar, model, _work.path_join("3936")).is_empty(), "3936 is worn")
	var dynamic_bones: DynamicBones = avatar.extras.dynamic_bones
	_expect(dynamic_bones != null and dynamic_bones.components.size() > 0, "Ooka Miko's Dynamic Bones are run: %d components" % (
		dynamic_bones.components.size() if dynamic_bones != null else 0))
	var turn := Synthetic.idle(3.0, EYES)
	var turn_at := 0.5
	Synthetic.turn(turn, turn_at, PI * 0.5, 0.4)
	var tips := PackedInt32Array()
	var anchors := PackedInt32Array()
	var skeleton: Skeleton3D = avatar.skeleton
	for bone_index in _particle_bones(avatar):
		if skeleton.get_bone_children(bone_index).is_empty():
			tips.append(bone_index)
			var walk := bone_index
			while _is_particle(avatar, skeleton.get_bone_parent(walk)):
				walk = skeleton.get_bone_parent(walk)
			anchors.append(skeleton.get_bone_parent(walk))
	var swing: Array[float] = []
	swing.resize(tips.size())
	swing.fill(0.0)
	var before: Array[Quaternion] = []
	before.resize(tips.size())
	pb = Playback.new()
	pb.setup(avatar, turn)
	# Each chain's tip turned against the bone the chain hangs from, since just before the body
	# turns. A bone's own turn never moves its origin against its parent's, so the chain is read whole.
	pb.on_frame = func(frame: int, a: Node3D) -> void:
		var bones: Skeleton3D = a.skeleton
		for c in tips.size():
			var now := (bones.get_bone_global_pose(anchors[c]).basis.inverse() * bones.get_bone_global_pose(tips[c]).basis).get_rotation_quaternion()
			if turn.time(frame) < turn_at:
				before[c] = now
			else:
				swing[c] = maxf(swing[c], now.angle_to(before[c]))
	while pb.step(500):
		pass
	var widest := 0.0
	for s: float in swing:
		widest = maxf(widest, s)
	_expect(widest > deg_to_rad(1.0), "a Dynamic Bone chain swings when the body turns: %.2f degrees at most over %d chains" % [rad_to_deg(widest), tips.size()])
	_drop(avatar, model, "3936")


# --- Bounded Dynamic Bones -----------------------------------------------------------------------

## A rope of ROPE_LINKS links hanging from a root, no stiffness, no elasticity, light damping and a
## downward force (Miku V3's twintails' settings), and a capsule across it swept on an arc about its
## root from behind it, through it and up in front of it to above the root in SWEEP_UP (about 8 m/s)
## and back in SWEEP_DOWN, over and over, at 72, 90 and 120 Hz
## frames, a 0.3 s hitch every 2 s. Bounded, its tip stays ROPE_HANGS of the rope below its root and
## moves no faster than ROPE_SPEED against it; as Dynamic Bone alone runs it, the sweep flings it up
## to the root's height. Then
## a 3 m teleport in one frame and a frame whose root is not a number: the rope stays below its root
## and every particle is a number again on the next frame.
func _check_bounded() -> void:
	var length := ROPE_LINK * ROPE_LINKS
	for rate: float in [72.0, 90.0, 120.0]:
		var free := _sweep_rope(rate, false)
		var bounded := _sweep_rope(rate, true)
		print("avatars_test: rope swept at %.0f Hz: tip at most %.2f m above its root, %.1f m/s against it bounded; %.2f m, %.1f m/s as Dynamic Bone alone" % [
			rate, bounded[0], bounded[1], free[0], free[1]])
		_expect(free[0] > -ROPE_FLUNG * length, "the sweep flings an unbounded rope up to its root's height at %.0f Hz (the check bites): %.2f m above" % [rate, free[0]])
		_expect(bounded[0] < -ROPE_HANGS * length, "a bounded rope's tip stays %.0f%% of its length below its root as a capsule sweeps through it at %.0f Hz: %.2f m above" % [
			ROPE_HANGS * 100.0, rate, bounded[0]])
		_expect(bounded[1] <= ROPE_SPEED, "a bounded rope's tip moves at most %.0f m/s against its root at %.0f Hz: %.1f" % [ROPE_SPEED, rate, bounded[1]])
		_expect(bounded[2] == 1.0, "a bounded rope stays below its root through a teleport and is a number again after a frame that is not: %s" % [bounded[2] == 1.0])


## `_check_bounded`'s rope at `rate` Hz: [its tip's greatest height above its root, its greatest
## speed against the root (m/s), 1 when it came through the teleport and the frame that is not a
## number, else 0].
func _sweep_rope(rate: float, bounded: bool) -> Array[float]:
	var holder := Node3D.new()
	root.add_child(holder)
	var nodes: Array[Node3D] = []
	var parents := PackedInt32Array()
	var children: Array[PackedInt32Array] = []
	for i in ROPE_LINKS + 2:
		var n := Node3D.new()
		var link := i > 0 and i <= ROPE_LINKS
		n.position = Vector3(0.0, -ROPE_LINK, 0.0) if link else Vector3.ZERO
		(nodes[i - 1] if link else holder).add_child(n)
		nodes.append(n)
		parents.append(i - 1 if link else -1)
		children.append(PackedInt32Array([i + 1]) if i < ROPE_LINKS else PackedInt32Array())
	var arm := ROPE_LINKS + 1
	var components := [{"class": "DynamicBoneCollider", "node": arm, "fields": {"m_Radius": 0.15, "m_Height": 0.6, "m_Direction": 0}}]
	var fields := {"m_Root": {"node": 0}, "m_UpdateMode": 0, "m_UpdateRate": 60.0, "m_Damping": 0.15, "m_Elasticity": 0.0,
		"m_Stiffness": 0.0, "m_Inert": 0.0, "m_Radius": 0.03, "m_Gravity": {"x": 0.0, "y": 0.0, "z": 0.0},
		"m_Force": {"x": 0.0, "y": -0.002, "z": 0.0}, "m_Colliders": [{"node": arm, "component": 0}]}
	var rope := NodeBone.new({"class": "DynamicBone", "node": 0, "enabled": true, "fields": fields}, components, nodes, {}, parents, children)
	rope.bounded = bounded
	var highest := -INF
	var fastest := 0.0
	var dt := 1.0 / rate
	var frames := int(8.0 * rate)
	var last_tip := Vector3.ZERO
	var last_root := Vector3.ZERO
	for f in frames:
		var t := f * dt
		var phase := fmod(t, SWEEP_UP + SWEEP_DOWN)
		var up := phase / SWEEP_UP if phase < SWEEP_UP else 1.0 - (phase - SWEEP_UP) / SWEEP_DOWN
		# Across the rope on an arc about its root, as an arm swings from behind the hips over the head.
		var turn := deg_to_rad(lerpf(-40.0, 150.0, up))
		nodes[arm].position = Vector3(0.0, -SWEEP_RADIUS * cos(turn), -SWEEP_RADIUS * sin(turn))
		var hitch := f > 0 and f % int(2.0 * rate) == 0
		rope.step(0.3 if hitch else dt)
		var tip := rope.particle(rope.particle_count() - 1)
		var top := rope.particle(0)
		highest = maxf(highest, tip.y - top.y)
		if f > 0 and not hitch:
			# Per step: at 120 Hz the 60 Hz steps fall on every other frame.
			fastest = maxf(fastest, ((tip - last_tip) - (top - last_root)).length() / maxf(dt, 1.0 / 60.0))
		last_tip = tip
		last_root = top
	var came_through := 1.0
	holder.position = Vector3(3.0, 0.0, -2.0)
	nodes[arm].position = Vector3(0.0, 5.0, 0.0)
	for f in 30:
		rope.step(dt)
		var tip := rope.particle(rope.particle_count() - 1)
		if not (tip.y < rope.particle(0).y):
			came_through = 0.0
	holder.position = Vector3(NAN, 0.0, 0.0)
	rope.step(dt)
	holder.position = Vector3.ZERO
	for f in 2:
		rope.step(dt)
	for k in rope.particle_count():
		if not rope.particle(k).is_finite():
			came_through = 0.0
	holder.free()
	return [highest, fastest, came_through]


# --- Dynamic Bones on real frames ---------------------------------------------------------------

## Drives `avatar` through `take` on real frames, as in play: each idle frame drives the body and
## advances the skeleton by the take's frame time (MANUAL mode with `advance` is IDLE mode's own
## deferred update at a fixed 1/90 s, so the body and the Dynamic Bones step alike however fast the
## machine runs), and `measure` is called with the frame inside each skeleton update, where the
## final poses are live (Skeleton3D puts the unmodified poses back after it). `happen` is called
## with each frame before it is driven, and from frame `at` on (-1: never) the take is moved by
## `shift` (a recentre or teleport).
func _drive_real(avatar: Node3D, take: Take, span: float, measure: Callable, at: int = -1,
		happen: Callable = Callable(), shift: Transform3D = Transform3D.IDENTITY) -> void:
	var pb := Playback.new()
	pb.setup(avatar, take, span)
	var skeleton: Skeleton3D = avatar.skeleton
	skeleton.skeleton_updated.disconnect(pb._on_updated)
	avatar.reset()
	var frame: Array[int] = [0]
	var on_updated := func() -> void:
		measure.call(frame[0] - 1)
	skeleton.skeleton_updated.connect(on_updated)
	_per_frame = func() -> void:
		var f := frame[0]
		if f >= take.count():
			return
		if happen.is_valid():
			happen.call(f)
		var moved := shift if at >= 0 and f >= at else Transform3D.IDENTITY
		avatar.drive(moved * pb.head(f), moved * pb.grip(f, 0), moved * pb.grip(f, 1), 1.0 / 90.0)
		skeleton.advance(1.0 / 90.0)
		frame[0] = f + 1
	while frame[0] < take.count():
		await process_frame
	await process_frame
	_per_frame = Callable()
	skeleton.skeleton_updated.disconnect(on_updated)


## YoRHa A2's sword tassel (CLOTH) is a Dynamic Bone chain made from its Cloth that hangs under the
## pommel through the grid's cuts; her single-mip hair has mipmaps that keep its cut-out coverage.
func _check_cloth() -> void:
	var worn := _wear_real(CLOTH)
	if worn.is_empty():
		return
	var avatar: Node3D = worn[0]
	var model: Model = worn[1]
	var made := 0
	for c: Dictionary in model.sidecar.get("components", []):
		if String(c.get("class", "")) == "DynamicBone" and c.get("from") != null:
			made += 1
	_expect(made == 1, "%s: one Dynamic Bone chain is made from the sword's Cloth: %d" % [CLOTH, made])
	for info: Dictionary in model.sidecar.get("textures", []):
		if String(info.get("name", "")) == "A2_Hair1_D":
			_expect(int(info.get("mips", 1)) > 1, "%s: the one-level hair texture gets mipmaps: %d" % [CLOTH, int(info.get("mips", 1))])
	var skeleton: Skeleton3D = avatar.skeleton
	var pommel := skeleton.find_bone("Weapon1_back_strand_1")
	var tip := skeleton.find_bone("Weapon1_back_strand_7")
	_expect(pommel >= 0 and tip >= 0, "%s: the tassel's bones are there" % CLOTH)
	if pommel < 0 or tip < 0:
		_drop(avatar, model, CLOTH)
		return
	var span := TPose.span_of(Avatar.PERSON_GRIPS_PER_HEIGHT * TPose.standing_height(EYES), EYES)
	var highest: Array[float] = [-INF, -INF]
	var measure := func(frame: int) -> void:
		var to_world := skeleton.global_transform
		var rise := (to_world * skeleton.get_bone_global_pose(tip).origin).y \
			- (to_world * skeleton.get_bone_global_pose(pommel).origin).y
		highest[0 if frame < SETTLE_FRAMES else 1] = maxf(highest[0 if frame < SETTLE_FRAMES else 1], rise)
	await _drive_real(avatar, Synthetic.grid_cuts(EYES), span, measure)
	_expect(highest[0] < 0.0, "%s: the tassel starts under the pommel: its tip at most %.3f m above it" % [CLOTH, highest[0]])
	_expect(highest[1] < -CLOTH_HANG, "%s: through the cuts the tassel's tip stays %.2f m under the pommel: at most %.3f m" % [
		CLOTH, CLOTH_HANG, highest[1]])
	print("avatars_test: %s tassel tip at most %.3f m from the pommel (start), %.3f m (cuts)" % [CLOTH, highest[0], highest[1]])
	_drop(avatar, model, CLOTH)


## Puts avatar `id` on for the real-frame checks; null when it is not worn.
func _wear_real(id: String) -> Array:
	var model := _load(id)
	if model == null:
		Loader.remove_tree(_work.path_join(id))
		return []
	var avatar := _new_avatar()
	var problem := Wear.put_on(avatar, model, _work.path_join(id))
	_expect(problem.is_empty() and avatar.extras.dynamic_bones != null, "%s is worn with its Dynamic Bones: %s" % [id, problem])
	if not problem.is_empty() or avatar.extras.dynamic_bones == null:
		_drop(avatar, model, id)
		return []
	return [avatar, model]


## The skeleton bones any of `avatar`'s Dynamic Bones move (not those the body solver poses). Their particles are made on their first
## frame, from the transforms as they are; here, from the rest pose.
func _particle_bones(avatar: Node3D) -> PackedInt32Array:
	var out := PackedInt32Array()
	var model: Model = avatar.imported
	var dynamic_bones: DynamicBones = avatar.extras.dynamic_bones
	for component in dynamic_bones.components:
		if component.particle_count() == 0:
			component.setup()
		for k in component.particle_count():
			var b := model.bone(component.particle_node(k))
			var node := component.particle_node(k)
			if not b.is_empty() and b[0] == avatar.skeleton and (node >= component.pinned.size() or component.pinned[node] == 0):
				out.append(int(b[1]))
	return out


func _is_particle(avatar: Node3D, bone: int) -> bool:
	return bone >= 0 and _particle_bones(avatar).has(bone)


## The Dynamic Bone component moving skeleton bone `bone` of `avatar`, else null.
func _component_moving(avatar: Node3D, bone: int) -> DynamicBone:
	var model: Model = avatar.imported
	for component in (avatar.extras.dynamic_bones as DynamicBones).components:
		for k in component.particle_count():
			var b := model.bone(component.particle_node(k))
			if not b.is_empty() and b[0] == avatar.skeleton and int(b[1]) == bone:
				return component
	return null


## The direction from bone `from` to bone `to` against the same at rest, carried by the bone
## `anchor` as it is posed (degrees).
static func _off_rest(skeleton: Skeleton3D, anchor: int, from: int, to: int) -> float:
	var carried := skeleton.get_bone_global_pose(anchor).basis.orthonormalized() \
		* skeleton.get_bone_global_rest(anchor).basis.orthonormalized().inverse()
	var want := carried * (skeleton.get_bone_global_rest(to).origin - skeleton.get_bone_global_rest(from).origin)
	var have := skeleton.get_bone_global_pose(to).origin - skeleton.get_bone_global_pose(from).origin
	return rad_to_deg(want.angle_to(have))


## Chains of bones named `prefix` that Dynamic Bones move: [root, tip, the bone the root hangs from],
## the tip its first child's first child and so on.
func _chains_named(avatar: Node3D, prefix: String) -> Array[PackedInt32Array]:
	var skeleton: Skeleton3D = avatar.skeleton
	var moved := _particle_bones(avatar)
	var out: Array[PackedInt32Array] = []
	for bone in moved:
		var parent := skeleton.get_bone_parent(bone)
		if not skeleton.get_bone_name(bone).begins_with(prefix) or (moved.has(parent) and skeleton.get_bone_name(parent).begins_with(prefix)):
			continue
		var tip := bone
		while not skeleton.get_bone_children(tip).is_empty() and moved.has(skeleton.get_bone_children(tip)[0]):
			tip = skeleton.get_bone_children(tip)[0]
		if tip != bone:
			out.append(PackedInt32Array([bone, tip, parent]))
	return out


## The largest turn from rest of any joint of `chains` (degrees) and where.
static func _worst_joint(skeleton: Skeleton3D, chains: Array[PackedInt32Array]) -> Array:
	var worst := 0.0
	var where := ""
	for chain in chains:
		var walk := chain[1]
		while walk != chain[0]:
			var up := skeleton.get_bone_parent(walk)
			var turned := _off_rest(skeleton, chain[2], up, walk)
			if turned > worst:
				worst = turned
				where = skeleton.get_bone_name(walk)
			walk = up
	return [worst, where]


## Each DynamicBoneCollider is its authored radius (and m_Radius2) times its object's lossyScale, in
## metres. The lossyScale is worked out apart from the component: the product of model.gltf's own
## node scales from the collider's node up to the prefab's root, times the world scale of the Godot
## node the prefab hangs in. The radii a collider keeps follow DynamicBoneCollider.Prepare: one
## sphere or capsule radius unless m_Radius2 differs by 0.01 or more, the larger of the two when the
## capsule is too short for both ends.
func _check_collider_sizes(avatar: Node3D, id: String) -> void:
	var model: Model = avatar.imported
	var colliders := (avatar.extras.dynamic_bones as DynamicBones).colliders
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(model.dir.path_join("model.gltf")))
	var nodes: Array = (parsed as Dictionary).get("nodes", []) if parsed is Dictionary else []
	var parent := PackedInt32Array()
	parent.resize(nodes.size())
	parent.fill(-1)
	for i in nodes.size():
		for child: Variant in (nodes[i] as Dictionary).get("children", []):
			parent[int(child)] = i
	var above := model.root.get_parent_node_3d().global_basis.get_scale().x
	var worst := 0.0
	var checked := 0
	var tapered := 0
	for s in colliders.count():
		var lossy := above
		var walk := colliders.node[s]
		while walk >= 0 and walk < nodes.size():
			var scale: Array = (nodes[walk] as Dictionary).get("scale", [1.0, 1.0, 1.0])
			lossy *= absf(float(scale[0]))
			walk = parent[walk]
		var ra := colliders.radius[s]
		var rb := colliders.radius2[s]
		var want := PackedFloat64Array([ra * lossy])
		if rb > 0.0 and absf(ra - rb) >= 0.01:
			if colliders.height[s] * 0.5 - maxf(ra, rb) <= 0.0:
				want = PackedFloat64Array([maxf(ra, rb) * lossy])
			else:
				want = PackedFloat64Array([ra * lossy, rb * lossy])
				tapered += 1
		worst = maxf(worst, absf(colliders.r0[s] - want[0]))
		if want.size() > 1:
			worst = maxf(worst, absf(colliders.r1[s] - want[1]))
		checked += 1
	print("avatars_test: %s collider radii against authored x lossyScale: %d checked (%d tapered), %.3f mm off at most" % [
		id, checked, tapered, worst * 1000.0])
	_expect(checked > 0 and worst <= COLLIDER_SIZE, "%s: %d colliders are their authored size in metres, %.2f mm off at most" % [
		id, checked, worst * 1000.0])


## The surface gap from `at` to the nearest collider that keeps a particle out, of those `slots` of
## `shapes` lists.
static func _gap(at: Vector3, shapes: DynamicBone.Colliders, slots: PackedInt32Array) -> float:
	var nearest := INF
	for s in slots:
		var kind := shapes.kind[s]
		if kind % 2 == 1 or shapes.enabled[s] == 0:
			continue
		var c0 := shapes.c0[s]
		var r := shapes.r0[s]
		var closest := c0
		if kind >= 2:
			var ab := shapes.c1[s] - c0
			var t := clampf((at - c0).dot(ab) / ab.length_squared(), 0.0, 1.0) if ab.length_squared() > 0.0 else 0.0
			closest = c0 + ab * t
			r = lerpf(shapes.r0[s], shapes.r1[s] if kind >= 4 else shapes.r0[s], t)
		nearest = minf(nearest, at.distance_to(closest) - r)
	return nearest


## Miku V3's necktie: driven through Kenbu's cuts it stays on her chest (each joint's gap to the
## colliders it is kept out of within its rest gap and a little, never deeper), swings, and neither
## starts nor resets with a whip; on her the solver's bones and turning a component off are checked. The gaps are read from the colliders prepared afresh at the final poses,
## and at rest from the same colliders carried back with the bone they hang on.
func _check_tie() -> void:
	var worn := _wear_real(TIE)
	if worn.is_empty():
		return
	var avatar: Node3D = worn[0]
	var model: Model = worn[1]
	var skeleton: Skeleton3D = avatar.skeleton
	var span := TPose.span_of(Avatar.PERSON_GRIPS_PER_HEIGHT * TPose.standing_height(EYES), EYES)
	var tie := PackedInt32Array()
	for bone in _particle_bones(avatar):
		if skeleton.get_bone_name(bone).begins_with("Necktie"):
			tie.append(bone)
	_expect(tie.size() >= 5, "%s: the necktie's joints are Dynamic Bones: %d" % [TIE, tie.size()])
	if tie.is_empty():
		_drop(avatar, model, TIE)
		return
	var component := _component_moving(avatar, tie[0])
	var slots := component.collider_slots()
	var components: Array = model.sidecar.get("components", [])
	var shared := (avatar.extras.dynamic_bones as DynamicBones).colliders
	var now := DynamicBone.Colliders.new()
	var rest := DynamicBone.Colliders.new()
	for s in shared.count():
		now.add(shared.component[s], components[shared.component[s]])
		rest.add(shared.component[s], components[shared.component[s]])
	var holder := PackedInt32Array()
	for s in shared.count():
		holder.append(_bone_holding(model, skeleton, shared.node[s]))
	var rest_gap: Array[float] = []
	var off: Array[Array] = []
	for bone in tie:
		off.append([])
	var deepest: Array[float] = [INF]
	var chains: Array[PackedInt32Array] = [PackedInt32Array([tie[0], tie[tie.size() - 1], skeleton.get_bone_parent(tie[0])])]
	var turned: Array[float] = [0.0, 0.0]
	var measure := func(frame: int) -> void:
		var worst := float(_worst_joint(skeleton, chains)[0])
		if frame < SETTLE_FRAMES:
			turned[0] = maxf(turned[0], worst)
			return
		turned[1] = maxf(turned[1], worst)
		var to_world := skeleton.global_transform
		for s in shared.count():
			var world := component.world_of(shared.node[s])
			now.prepare(s, world, world.basis.get_scale().x)
			var back := to_world * skeleton.get_bone_global_rest(holder[s]) * (to_world * skeleton.get_bone_global_pose(holder[s])).affine_inverse()
			rest.prepare(s, back * world, world.basis.get_scale().x)
		if rest_gap.is_empty():
			for bone in tie:
				rest_gap.append(_gap(to_world * skeleton.get_bone_global_rest(bone).origin, rest, slots))
		for i in tie.size():
			var gap := _gap(to_world * skeleton.get_bone_global_pose(tie[i]).origin, now, slots) - rest_gap[i]
			off[i].append(gap)
			deepest[0] = minf(deepest[0], gap)
	await _drive_real(avatar, Synthetic.grid_cuts(EYES), span, measure)
	var p95 := 0.0
	var most := 0.0
	for i in tie.size():
		var sorted := PackedFloat32Array(off[i])
		sorted.sort()
		if sorted.is_empty():
			continue
		p95 = maxf(p95, sorted[int(sorted.size() * 0.95)])
		most = maxf(most, sorted[sorted.size() - 1])
	_expect(p95 <= TIE_OFF_P95 and most <= TIE_OFF_MAX, "%s: the necktie lies on her chest: %.1f cm further off than at rest on 95%% of frames, %.1f cm at most" % [
		TIE, p95 * 100.0, most * 100.0])
	_expect(deepest[0] >= -TIE_IN, "%s: and never sinks %.1f cm past its rest gap into it" % [TIE, -deepest[0] * 100.0])
	print("avatars_test: %s necktie off its chest beyond rest: p95 %.2f cm, most %.2f cm, deepest %.2f cm" % [
		TIE, p95 * 100.0, most * 100.0, deepest[0] * 100.0])
	print("avatars_test: %s necktie joints off rest: %.1f degrees at most while starting, %.1f in the cuts" % [TIE, turned[0], turned[1]])
	_expect(turned[0] <= RESET_MAX, "%s: the necktie starts without a whip: %.1f degrees from rest at most, at most %.0f" % [
		TIE, turned[0], RESET_MAX])
	_expect(turned[1] >= MOVES, "%s: the necktie swings in the cuts: %.1f degrees from rest at most, at least %.0f" % [TIE, turned[1], MOVES])
	_check_collider_sizes(avatar, TIE)
	await _check_body_kept_out(avatar, span, TIE)
	await _check_reset(avatar, chains, span, TIE)
	await _check_pinned(avatar, span, TIE)
	await _check_toggles(avatar, component, tie, span)
	await _check_swing_through_hair(avatar, span)
	_drop(avatar, model, TIE)


## Miku V3's twintails (no stiffness, no elasticity past their second particle) stay below their
## roots while both arms swing from behind her hips to over her head in SWING_UP and back, every
## SWING_EVERY: her own arm, elbow and hand colliders sweep through them each time. As Dynamic Bone
## alone ran them, the pushes became speed and flung them a metre over her head.
func _check_swing_through_hair(avatar: Node3D, span: float) -> void:
	var skeleton: Skeleton3D = avatar.skeleton
	var chains := _chains_named(avatar, "Hair1_")
	_expect(chains.size() == 2, "%s: her twintails are Dynamic Bones: %d chains" % [TIE, chains.size()])
	var take := Synthetic.idle(8.0, EYES)
	for i in take.count():
		var phase := fmod(take.time(i) - take.time(0), SWING_EVERY)
		var up := clampf(phase / SWING_UP, 0.0, 1.0) if phase < SWING_EVERY * 0.5 \
			else clampf(1.0 - (phase - SWING_EVERY * 0.5) / SWING_UP, 0.0, 1.0)
		for side in 2:
			var x := -0.25 if side == 0 else 0.25
			var grip := take.pose(i, Take.LEFT + side)
			grip.origin = Vector3(x * 1.1, 0.85, 0.25).lerp(Vector3(x * 0.5, 2.05, 0.05), up)
			take.set_pose(i, Take.LEFT + side, grip)
	var highest: Array = [-INF, ""]
	var measure := func(frame: int) -> void:
		if frame < SETTLE_FRAMES:
			return
		for chain in chains:
			var rise := (skeleton.global_transform.basis * (skeleton.get_bone_global_pose(chain[1]).origin - skeleton.get_bone_global_pose(chain[0]).origin)).y
			if rise > float(highest[0]):
				highest[0] = rise
				highest[1] = "%s at frame %d" % [skeleton.get_bone_name(chain[0]), frame]
	await _drive_real(avatar, take, span, measure)
	print("avatars_test: %s arms swung through her twintails: their tips at most %.2f m above their roots (%s)" % [TIE, float(highest[0]), highest[1]])
	_expect(float(highest[0]) < 0.0, "%s: her twintails stay below their roots as her arms swing through them: %.2f m above (%s)" % [
		TIE, float(highest[0]), highest[1]])


## No Dynamic Bone particle, nor the bone between it and its parent (each as wide as its bone's
## mesh, content/avatars/body_shape.gd `reach`), sinks more than BODY_IN into the body capsules its component is kept out of (but where
## its root itself is in it)
## (content/avatars/dynamic_bones.gd), taken at the skin (content/avatars/body_shape.gd's radius
## before SKIN_SHARE), standing, through the cuts, turning and ducking. Chocola's twintails reach
## her thighs; on her the skinned twintail mesh sank up to 5.6 cm into them with Dynamic Bone's
## point collision alone.
func _check_body_kept_out(avatar: Node3D, span: float, id: String) -> void:
	var dynamic_bones: DynamicBones = avatar.extras.dynamic_bones
	var body := dynamic_bones.body
	var shape := dynamic_bones.body_shape
	var guarded := 0
	var legs := 0
	for component in dynamic_bones.components:
		if not component.guard_slots().is_empty():
			guarded += 1
			for s in component.guard_slots():
				legs += 1 if shape.part[s] != "hips" else 0
	_expect(shape.count() == 5 and guarded > 0 and legs > 0, "%s: the body's thighs, shins and hips are measured (%d) and %d components kept out of them" % [
		id, shape.count(), guarded])
	var turn := Synthetic.idle(4.0, EYES)
	Synthetic.turn(turn, 0.5, PI * 0.5, 0.4)
	Synthetic.turn(turn, 2.0, -PI * 0.5, 0.4)
	var cuts := Synthetic.cuts(6.0, 130.0, EYES)
	Synthetic.duck(cuts, 2.0, 0.5, 1.0)
	var takes: Array[Take] = [Synthetic.idle(3.0, EYES), Synthetic.grid_cuts(EYES), turn, cuts]
	var names: Array[String] = ["idle", "grid_cuts", "turn", "cuts_duck"]
	for t in takes.size():
		var deepest: Array = [0.0, ""]
		var measure := func(frame: int) -> void:
			if frame < SETTLE_FRAMES:
				return
			for component in dynamic_bones.components:
				var scale := component.object_scale()
				for s in component.guard_slots():
					var skin := body.r0[s] / BodyShape.SKIN_SHARE
					for k in component.particle_count():
						var p0 := component.particle_parent(k)
						if p0 < 0:
							continue
						var a := component.particle(p0)
						var b := component.particle(k)
						# A root on a bone the body poses into the capsule (a sleeve on a forearm
						# against the hip) is the body meeting itself.
						if component.particle_parent(p0) < 0 and Geometry3D.get_closest_point_to_segment(a, body.c0[s], body.c1[s]).distance_to(a) < skin + component.guard_radius(p0) * scale:
							continue
						for i in 9:
							var u := i / 8.0
							var depth := skin + lerpf(component.guard_radius(p0), component.guard_radius(k), u) * scale \
								- Geometry3D.get_closest_point_to_segment(a.lerp(b, u), body.c0[s], body.c1[s]).distance_to(a.lerp(b, u))
							if depth > float(deepest[0]):
								deepest[0] = depth
								deepest[1] = "%s particle %d in the %s at frame %d" % [(avatar.imported as Model).sidecar.nodes[component.owner_index].name, k, shape.part[s], frame]
		await _drive_real(avatar, takes[t], span, measure)
		print("avatars_test: %s %s: Dynamic Bones in the body at most %.2f cm (%s)" % [id, names[t], float(deepest[0]) * 100.0, deepest[1]])
		_expect(float(deepest[0]) <= BODY_IN, "%s %s: no Dynamic Bone segment sinks more than %.1f cm into the legs or hips: %.2f cm (%s)" % [
			id, names[t], BODY_IN * 100.0, float(deepest[0]) * 100.0, deepest[1]])


## The bones the body solver poses are its own (content/avatars/dynamic_bones.gd): through the cuts
## each ends every skeleton update posed as the solver's modifiers left it, read by a modifier put
## between them and the Dynamic Bones (its position and each axis, against the axis' length).
func _check_pinned(avatar: Node3D, span: float, id: String) -> void:
	var skeleton: Skeleton3D = avatar.skeleton
	var posed := Wear.posed_bones(skeleton, (avatar.imported as Model).humanoid_bone_names())
	var tap := PoseTap.new()
	for bone in skeleton.get_bone_count():
		if posed[bone] == 1:
			tap.bones.append(bone)
	tap.poses.resize(tap.bones.size())
	var dynamic_bones: DynamicBones = avatar.extras.dynamic_bones
	skeleton.add_child(tap)
	skeleton.move_child(tap, dynamic_bones.get_index())
	var apart: Array[float] = [0.0, 0.0]
	var frames: Array[int] = [0]
	var measure := func(frame: int) -> void:
		if frame < 0:
			return
		frames[0] += 1
		for i in tap.bones.size():
			var pose := skeleton.get_bone_global_pose(tap.bones[i])
			apart[0] = maxf(apart[0], pose.origin.distance_to(tap.poses[i].origin))
			var was := tap.poses[i].basis
			for axis in 3:
				apart[1] = maxf(apart[1], (pose.basis[axis] - was[axis]).length() / maxf(was[axis].length(), 1e-9))
	await _drive_real(avatar, Synthetic.cuts(3.0, 130.0, EYES), span, measure)
	var count := tap.bones.size()
	skeleton.remove_child(tap)
	tap.free()
	print("avatars_test: %s the solver's %d bones after the Dynamic Bones against before, over %d frames: %.6f mm apart, axes %.8f apart at most" % [
		id, count, frames[0], apart[0] * 1000.0, apart[1]])
	_expect(frames[0] > 0 and apart[0] <= 1e-6 and apart[1] <= 1e-6, "%s: the Dynamic Bones leave the solver's %d bones as it posed them: %.6f mm apart, axes %.8f apart" % [
		id, count, apart[0] * 1000.0, apart[1]])


## Records the global poses of `bones` where it runs among a skeleton's modifiers.
class PoseTap extends SkeletonModifier3D:
	var bones: PackedInt32Array = PackedInt32Array()
	var poses: Array[Transform3D] = []

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		for i in bones.size():
			poses[i] = skeleton.get_bone_global_pose(bones[i])


## A Dynamic Bone turned off by the avatar's events (set_enabled false, content/avatars/events.gd)
## or under a GameObject set inactive leaves its bones in their rest pose (OnDisable), and runs
## again once turned back on.
func _check_toggles(avatar: Node3D, component: DynamicBone, bones: PackedInt32Array, span: float) -> void:
	var model: Model = avatar.imported
	var skeleton: Skeleton3D = avatar.skeleton
	var dynamic_bones: DynamicBones = avatar.extras.dynamic_bones
	var index := dynamic_bones._component[dynamic_bones.components.find(component)]
	var events: Events = avatar.extras.events
	var switch := func(on: bool) -> Array:
		return events.compile({"m_PersistentCalls": {"m_Calls": [{"m_Target": {"node": component.owner_index, "component": index},
			"m_MethodName": "set_enabled", "m_Arguments": {"m_BoolArgument": 1 if on else 0}, "m_CallState": 2}]}}, "test")
	var off: Array = switch.call(false)
	var on: Array = switch.call(true)
	_expect(off.size() == 1 and int(off[0][0]) == Events.Kind.BEHAVIOUR_ENABLED and int(off[0][1]) == index and not bool(off[0][2]),
		"an EventManager set_enabled on a DynamicBone turns it off and on: %s" % [off])
	if off.size() != 1 or on.size() != 1 or int(off[0][0]) != Events.Kind.BEHAVIOUR_ENABLED:
		return
	var away: Array[float] = [0.0, 0.0, 0.0]
	var toggle := func(frame: int) -> void:
		if frame == 100:
			events._run(off[0])
		elif frame == 160:
			events._run(on[0])
		elif frame == 220:
			model.set_active(component.owner_index, false)
		elif frame == 280:
			model.set_active(component.owner_index, true)
	var measure := func(frame: int) -> void:
		var most := 0.0
		for bone in bones:
			var pose := skeleton.get_bone_pose(bone)
			var rest := skeleton.get_bone_rest(bone)
			most = maxf(most, maxf(pose.origin.distance_to(rest.origin) / maxf(rest.origin.length(), 1e-6),
				pose.basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion())))
		var slot := 0 if (frame >= 101 and frame < 160) else (1 if frame >= 221 and frame < 280 else 2)
		if slot < 2 or frame >= 290:
			away[slot] = maxf(away[slot], most)
	await _drive_real(avatar, Synthetic.idle(4.0, EYES), span, measure, -1, toggle)
	print("avatars_test: %s necktie off its rest pose: %.6f turned off by an event, %.6f under an inactive object, %.4f back on" % [
		TIE, away[0], away[1], away[2]])
	_expect(away[0] <= 1e-5 and away[1] <= 1e-5, "%s: a Dynamic Bone turned off leaves its bones at rest: %.6f, %.6f" % [TIE, away[0], away[1]])
	_expect(away[2] > 1e-3, "%s: and moves them again once on: %.4f" % [TIE, away[2]])


## The skeleton bone at or above glTF node `node`, which carries it.
static func _bone_holding(model: Model, skeleton: Skeleton3D, node: int) -> int:
	var infos: Array = model.sidecar.get("nodes", [])
	var walk := node
	while walk >= 0 and walk < infos.size():
		var b := model.bone(walk)
		if not b.is_empty() and b[0] == skeleton:
			return int(b[1])
		var parent: Variant = (infos[walk] as Dictionary).get("parent")
		walk = int(parent) if parent != null else -1
	return 0


## After the body starts afresh no joint of `chains` turns further than RESET_MAX from rest: reset
## at idle where it stands, recentred (reset with the play space turned a quarter about the head and
## moved a little) and teleported (the head jumping further than avatar.gd JUMP_DISTANCE, turned
## half round, which resets the body by itself). The particles go with each tree's root, so none is
## flung from where the body was.
func _check_reset(avatar: Node3D, chains: Array[PackedInt32Array], span: float, id: String) -> void:
	var take := Synthetic.idle((RESET_FRAME + RESET_WATCH) / 90.0 + 0.5, EYES)
	var head := take.pose(RESET_FRAME, Take.HEAD).origin
	var about_head := Transform3D(Basis.IDENTITY, Vector3(head.x, 0.0, head.z))
	var recentre := Transform3D(Basis.IDENTITY, Vector3(0.3, 0.0, 0.2)) * about_head \
		* Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO) * about_head.affine_inverse()
	var teleport := Transform3D(Basis(Vector3.UP, PI), Vector3(1.5, 0.0, -1.0))
	var reset := func(frame: int) -> void:
		if frame == RESET_FRAME:
			avatar.reset()
	var cases: Array = [["at idle", reset, Transform3D.IDENTITY], ["recentred", reset, recentre],
		["teleported", Callable(), teleport]]
	for case: Array in cases:
		var worst: Array = [0.0, ""]
		var measure := func(frame: int) -> void:
			if frame < RESET_FRAME or frame >= RESET_FRAME + RESET_WATCH:
				return
			var found := _worst_joint(avatar.skeleton, chains)
			if float(found[0]) > float(worst[0]):
				worst[0] = found[0]
				worst[1] = "%s at frame %d" % [found[1], frame]
		await _drive_real(avatar, take, span, measure, RESET_FRAME, case[1], case[2])
		print("avatars_test: %s reset %s, the most a joint turns from rest: %.1f degrees (%s)" % [id, case[0], float(worst[0]), worst[1]])
		_expect(float(worst[0]) <= RESET_MAX, "%s: reset %s, no joint turns more than %.0f degrees from rest: %.1f (%s)" % [
			id, case[0], RESET_MAX, float(worst[0]), worst[1]])


## Chocola's skirt: driven through Kenbu's cuts no chain flips up (its tip above its root), each stays
## near its rest direction carried by the hips yet swings, it starts without a whip, mirrored chains
## hang alike at idle, and after a reset nothing whips.
func _check_skirt() -> void:
	var worn := _wear_real(SKIRT)
	if worn.is_empty():
		return
	var avatar: Node3D = worn[0]
	var model: Model = worn[1]
	var skeleton: Skeleton3D = avatar.skeleton
	var span := TPose.span_of(Avatar.PERSON_GRIPS_PER_HEIGHT * TPose.standing_height(EYES), EYES)
	var chains := _chains_named(avatar, "Skirt")
	_expect(chains.size() >= 10, "%s: the skirt's chains are Dynamic Bones: %d" % [SKIRT, chains.size()])
	if chains.is_empty():
		_drop(avatar, model, SKIRT)
		return
	var stats: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var flips: Array[int] = [0, 0]
	var measure := func(frame: int) -> void:
		if frame < SETTLE_FRAMES:
			stats[3] = maxf(stats[3], float(_worst_joint(skeleton, chains)[0]))
			for chain in chains:
				var rise := skeleton.global_transform.basis * (skeleton.get_bone_global_pose(chain[1]).origin - skeleton.get_bone_global_pose(chain[0]).origin)
				flips[1] += 1 if rise.y > 0.0 else 0
			return
		var up := false
		for chain in chains:
			var turned := _off_rest(skeleton, chain[2], chain[0], chain[1])
			stats[0] += turned
			stats[1] += 1.0
			stats[2] = maxf(stats[2], turned)
			var along := skeleton.global_transform.basis * (skeleton.get_bone_global_pose(chain[1]).origin - skeleton.get_bone_global_pose(chain[0]).origin)
			up = up or along.y > 0.0
		flips[0] += 1 if up else 0
	await _drive_real(avatar, Synthetic.grid_cuts(EYES), span, measure)
	var mean := stats[0] / maxf(stats[1], 1.0)
	_expect(flips[0] == 0, "%s: no skirt chain's tip rises above its root: %d frames" % [SKIRT, flips[0]])
	_expect(mean <= SKIRT_MEAN and stats[2] <= SKIRT_MAX, "%s: the skirt hangs %.1f degrees off its rest on average, %.1f at most" % [
		SKIRT, mean, stats[2]])
	_expect(stats[2] >= MOVES, "%s: the skirt swings in the cuts: %.1f degrees from rest at most, at least %.0f" % [SKIRT, stats[2], MOVES])
	_expect(stats[3] <= START_MAX and flips[1] == 0, "%s: the skirt starts without a whip: %.1f degrees from rest at most, at most %.0f; tips above their roots %d times" % [
		SKIRT, stats[3], START_MAX, flips[1]])
	print("avatars_test: %s skirt off rest: mean %.1f, most %.1f degrees; frames flipped %d; most while starting %.1f" % [
		SKIRT, mean, stats[2], flips[0], stats[3]])
	_check_collider_sizes(avatar, SKIRT)
	await _check_body_kept_out(avatar, span, SKIRT)
	await _check_mirrored(avatar, chains, span)
	await _check_reset(avatar, chains, span, SKIRT)
	_drop(avatar, model, SKIRT)


## At idle each skirt chain and its mirror image across the body hang alike: their mean turns from
## rest differ by at most SKIRT_MIRROR. Chains pair by their roots' rest places mirrored across the
## body's middle.
func _check_mirrored(avatar: Node3D, chains: Array[PackedInt32Array], span: float) -> void:
	var skeleton: Skeleton3D = avatar.skeleton
	var h: Humanoid = avatar.humanoid
	var to_model := h.to_model
	var middle := (to_model * skeleton.get_bone_global_rest(h.hips).origin).dot(h.right)
	var pairs := PackedInt32Array()
	for i in chains.size():
		var at := to_model * skeleton.get_bone_global_rest(chains[i][0]).origin
		var mirrored := at - h.right * (2.0 * (at.dot(h.right) - middle))
		var best := -1
		var nearest := INF
		for j in chains.size():
			var other := to_model * skeleton.get_bone_global_rest(chains[j][0]).origin
			if j != i and other.distance_to(mirrored) < nearest:
				nearest = other.distance_to(mirrored)
				best = j
		pairs.append(best if nearest < 0.01 * at.length() + 0.005 else -1)
	var sums: Array[float] = []
	sums.resize(chains.size())
	sums.fill(0.0)
	var frames: Array[int] = [0]
	var measure := func(frame: int) -> void:
		if frame < SETTLE_FRAMES:
			return
		frames[0] += 1
		for i in chains.size():
			sums[i] += _off_rest(skeleton, chains[i][2], chains[i][0], chains[i][1])
	await _drive_real(avatar, Synthetic.idle(5.0, EYES), span, measure)
	var widest := 0.0
	var paired := 0
	for i in chains.size():
		if pairs[i] < 0:
			continue
		paired += 1
		widest = maxf(widest, absf(sums[i] - sums[pairs[i]]) / maxf(frames[0], 1))
	print("avatars_test: %s mirrored skirt chains at idle: %d of %d paired, %.2f degrees apart at most" % [SKIRT, paired, chains.size(), widest])
	_expect(paired >= chains.size() / 2 and widest <= SKIRT_MIRROR, "%s: mirrored skirt chains (%d of %d paired) hang alike at idle, %.1f degrees apart at most" % [
		SKIRT, paired, chains.size(), widest])


## The face's texture is read clamped (content/materials.gd `Props.on_mesh`): wrapping, the far
## edge of the texture bled into the middle of the face at the small mip levels, a dark seam from
## 4 m away.
func _check_face_clamped(model: Model, id: String, material: String) -> void:
	var entries: Array = model.sidecar.get("materials", [])
	for i in mini(entries.size(), model.materials.size()):
		if String((entries[i] as Dictionary).get("name", "")) != material:
			continue
		var bounds: Variant = (entries[i] as Dictionary).get(Materials.MESH_UV)
		var mat := model.materials[i].get("material") as ShaderMaterial
		var code := mat.shader.code if mat != null and mat.shader != null else ""
		var at := code.find("uniform sampler2D main_tex :")
		var hints := code.substr(at, code.find(";", at) - at) if at >= 0 else ""
		_expect(bounds is Vector2 and hints.contains("repeat_disable"),
			"%s: %s's texture wraps in Unity, and the face keeps inside it (%s), so it is read clamped: %s" % [id, material, bounds, hints])
		return
	_expect(false, "%s has a material %s" % [id, material])


## Vanilla's face, the other one the seam showed on (Chocola's is checked with the skirt's avatar).
func _check_vanilla_face() -> void:
	if not DirAccess.dir_exists_absolute(_store.path_join(VANILLA)):
		print("avatars_test: %s (Vanilla) is not in the mirror, its face is not checked" % VANILLA)
		return
	var model := _load(VANILLA)
	if model != null:
		_check_face_clamped(model, VANILLA, VANILLA_FACE)
		model.release()
	Loader.remove_tree(_work.path_join(VANILLA))


# --- Loading, fallback, settings, main.gd --------------------------------------------------------

## The real path: read on a worker thread, put on in the main thread, `worn` says so; a model with
## no humanoid rig, or a folder that is not there, leaves Kenbu's own body on with a reason.
func _check_loading() -> void:
	for id: String in ["5129", NO_RIG] + Array(UNFITTED):
		var bundle := ""
		for f in DirAccess.get_files_at(_store.path_join(id)):
			if f.get_extension() == "avatar":
				bundle = _store.path_join(id).path_join(f)
		Loader.import_bundle(bundle, _work.path_join(id))
	var avatar: Node3D = Avatar.new()
	get_root().add_child(avatar)
	var heard: Array = []
	avatar.worn.connect(func(ok: bool, message: String) -> void: heard.append([ok, message]))
	avatar.wear_imported(_work.path_join("5129"))
	await _until(func() -> bool: return avatar.imported != null, 600)
	_expect(avatar.imported != null and avatar.imported_dir == _work.path_join("5129"), "an installed avatar is worn from a worker thread")
	var refused := func(what: String) -> bool:
		for h: Array in heard:
			if not bool(h[0]) and String(h[1]).contains(what):
				return true
		return false
	avatar.wear_imported(_work.path_join(NO_RIG))
	await _until(func() -> bool: return refused.call("humanoid") and avatar.imported == null and avatar.model != null and not avatar.pending, 600)
	_expect(refused.call("humanoid"), "an avatar with no humanoid rig is refused with a reason: %s" % [heard])
	_expect(avatar.imported == null and avatar.model != null, "and Kenbu's own body is worn instead")
	avatar.wear_imported(_work.path_join("missing"))
	await _until(func() -> bool: return refused.call("folder"), 600)
	_expect(refused.call("folder"), "a folder that is not there is refused: %s" % [heard])
	var misfits := func() -> int:
		return heard.filter(func(h: Array) -> bool: return not bool(h[0]) and String(h[1]).contains("human proportions")).size()
	for i in UNFITTED.size():
		avatar.wear_imported(_work.path_join(UNFITTED[i]))
		await _until(func() -> bool: return int(misfits.call()) > i and avatar.imported == null and avatar.model != null and not avatar.pending, 600)
	_expect(int(misfits.call()) == UNFITTED.size() and avatar.imported == null and avatar.model != null,
		"an avatar too far from a person's build is refused and Kenbu's own body stays on: %s" % [heard])
	avatar.queue_free()
	await process_frame


## Avatars switched SWITCH_ROUNDS times through SWITCHED, on a body driven every frame and beside the
## menu (avatar/showroom.gd: shown, hidden while one loads, asked for again before the last arrived).
## The body plays a song meanwhile (a score watched, its cuts and events raised as the switches
## land), and one of them is put on while the body is hidden and not driven. No error is logged;
## after each switch every modifier under the avatar, the Dynamic Bones and the bones they move are
## the worn skeleton's; no skeleton updates once its model is taken off; every frame a body is drawn
## it holds its hands where the frame's drive put them; and the objects, resources, nodes and
## rendering memory come back to what they were.
func _check_switching() -> void:
	var content := _work.path_join("switch_content")
	var kept := Loader.content_dir
	Loader.content_dir = content
	Avatars.refresh()
	var md5s: Array[String] = []
	for id in SWITCHED:
		if id.is_empty():
			md5s.append("")
			continue
		var bundle := ""
		for f in DirAccess.get_files_at(_store.path_join(id)):
			if f.get_extension() == "avatar":
				bundle = _store.path_join(id).path_join(f)
		md5s.append(String(Loader.install(bundle).get("md5", "")))
	var catch := Catch.new()
	OS.add_logger(catch)
	var body: Node3D = Avatar.new()
	get_root().add_child(body)
	var room: Showroom = Showroom.new()
	get_root().add_child(room)
	room.size_for(EYES, 0.0)
	var driver := Driver.new()
	driver.targets = [body, room]
	get_root().add_child(driver)
	var score := Score.new(PackedInt64Array(), true)
	# Per skeleton seen: the updates it ran once no longer worn, the drawn frames not posed, and the
	# farthest a drawn hand held its grip from the driven one.
	var stale := [0]
	var unposed := [0]
	var hand_off := [0.0, ""]
	var drawn := [0]
	# Per skeleton: the frame it was last drawn in and the head it was driven to then; drawn again with
	# the same head, it was not driven in between and shows an earlier frame's pose.
	var last_drawn: Dictionary = {}
	var stale_pose := [0]
	var watched: Dictionary = {}
	var watch := func(avatar: Node3D) -> void:
		var skeleton: Skeleton3D = avatar.skeleton
		if skeleton == null or watched.has(skeleton):
			return
		watched[skeleton] = true
		skeleton.skeleton_updated.connect(func() -> void:
			if not is_instance_valid(avatar) or avatar.skeleton != skeleton:
				stale[0] += 1
			elif skeleton.is_visible_in_tree() and not avatar.body_solver.has_targets:
				unposed[0] += 1
			elif skeleton.is_visible_in_tree():
				var frame := Engine.get_process_frames()
				var head: Transform3D = avatar._driven[0]
				if last_drawn.has(skeleton) and int(last_drawn[skeleton][0]) != frame and last_drawn[skeleton][1] == head:
					stale_pose[0] += 1
				last_drawn[skeleton] = [frame, head]
				drawn[0] += 1
				for side in 2:
					var off: float = avatar.held_grip(side).origin.distance_to((avatar._driven[1 + side] as Transform3D).origin)
					if off > float(hand_off[0]):
						hand_off[0] = off
						hand_off[1] = "%s beside the menu" % avatar.imported_dir.get_file() if avatar != body else avatar.imported_dir.get_file())
	var mismatched: Array[String] = []
	var matches := func(avatar: Node3D, what: String) -> void:
		var skeleton: Skeleton3D = avatar.skeleton
		for node in avatar.find_children("*", "SkeletonModifier3D", true, false):
			var on := (node as SkeletonModifier3D).get_skeleton()
			if on != skeleton and (on == null or not avatar.model.is_ancestor_of(on) or node is DynamicBones):
				mismatched.append("%s: %s" % [what, avatar.get_path_to(node)])
		var dynamic_bones: DynamicBones = avatar.extras.dynamic_bones if avatar.extras != null else null
		if avatar.imported != null and (avatar.imported as Model).sidecar.get("components", []).any(
				func(c: Dictionary) -> bool: return String(c.get("class", "")) == "DynamicBone") and dynamic_bones == null:
			mismatched.append("%s: no Dynamic Bones" % what)
		if dynamic_bones == null:
			return
		if dynamic_bones.get_skeleton() != skeleton or not dynamic_bones.active:
			mismatched.append("%s: Dynamic Bones on another skeleton" % what)
		for component: NodeBone in dynamic_bones.components:
			for k in component.particle_count():
				var holding := component._skeleton_holding(component.particle_node(k))
				if holding != null and holding != skeleton:
					mismatched.append("%s: a particle on another skeleton" % what)
	var counted := func() -> PackedInt64Array:
		return PackedInt64Array([Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)])
	var counts := PackedInt64Array()
	var switches := 0
	var settle := func() -> void:
		for f in SWITCH_SETTLE:
			watch.call(body)
			watch.call(room.avatar)
			if f % 3 == 0:
				score.good(115)
			await process_frame
	for round in SWITCH_ROUNDS:
		for i in md5s.size():
			var md5 := md5s[i]
			var dir := Avatars.dir_of(md5) if not md5.is_empty() else ""
			# One model read at a time: the headless renderer's mesh store (servers/rendering/dummy)
			# is not thread-safe, and two models built on workers at once race in it.
			if i == SWITCH_UNTRACKED:
				body.visible = false
				driver.targets.erase(body)
			if md5.is_empty():
				body.wear_default()
			else:
				body.wear_imported(dir)
			await _until(func() -> bool:
				watch.call(body)
				return body.model != null and not body.pending and body.imported_dir == dir, 900)
			body.watch_score(score)
			body.raise_event("OnLevelStart")
			if i == SWITCH_UNTRACKED:
				await settle.call()
				driver.targets.push_front(body)
				body.visible = true
			if round % 2 == 0:
				# Hidden while it loads, then asked for Kenbu's own and this one again before either lands.
				room.show_avatar(md5)
				room.hide_avatar()
				await settle.call()
				room.show_avatar("" if not md5.is_empty() else md5s[0])
			room.show_avatar(md5)
			await _until(func() -> bool:
				watch.call(room.avatar)
				return room.is_showing() and not room.avatar.pending, 900)
			if i % 2 == 1:
				# Hidden, then shown again after a frame's drive: drawn in the pose it had when hidden
				# unless the showroom waits for the next drive.
				room.hide_avatar()
				await settle.call()
				driver.then.append(room.show_avatar.bind(md5))
				await settle.call()
				room.hide_avatar()
			await settle.call()
			switches += 1
			matches.call(body, "%s worn" % SWITCHED[i])
			matches.call(room.avatar, "%s beside the menu" % SWITCHED[i])
			if i == 0 and round == 1:
				counts = counted.call()
			elif i == 0 and round == SWITCH_ROUNDS - 1:
				var now: PackedInt64Array = counted.call()
				var grew := range(now.size()).filter(func(k: int) -> bool: return now[k] > counts[k])
				_expect(grew.is_empty(), "switching avatars %d times leaves nothing behind (objects, resources, nodes, orphans, texture and buffer bytes): %s, %s before" % [
					switches, now, counts])
	OS.remove_logger(catch)
	var errors := catch.errors
	body.watch_score(null)
	print("avatars_test: %d avatar switches, %d errors, %d stale skeleton updates, %d frames drawn unposed, %d in an earlier frame's pose; in %d frames drawn the hands were %.4f m off their grips at most (%s)" % [
		switches, errors.size(), stale[0], unposed[0], stale_pose[0], drawn[0], hand_off[0], hand_off[1]])
	_expect(errors.is_empty(), "switching avatars %d times logs no error: %s" % [switches, errors.slice(0, 4)])
	_expect(mismatched.is_empty(), "after each switch the modifiers and Dynamic Bones are the worn skeleton's: %s" % [mismatched.slice(0, 4)])
	_expect(stale[0] == 0, "no skeleton updates once its model is taken off: %d did" % stale[0])
	_expect(unposed[0] == 0, "no frame draws a body its solver has not posed: %d did" % unposed[0])
	_expect(stale_pose[0] == 0, "no frame draws a body in an earlier frame's pose: %d did" % stale_pose[0])
	_expect(drawn[0] > 0 and float(hand_off[0]) <= SWITCH_HAND_OFF, "every frame drawn holds the hands on the frame's grips: %.3f m off at most (%s), %.2f allowed" % [
		hand_off[0], hand_off[1], SWITCH_HAND_OFF])
	driver.free()
	room.free()
	body.free()
	await process_frame
	Loader.content_dir = kept
	Avatars.refresh()


## Worn from a worker (avatar.gd `wear_imported`), the body's shape is measured on the worker that
## reads the model (content/avatars/wear.gd `prepare`, from the glTF's own arrays): the same capsules
## and reaches as measuring the built meshes on the main thread, and the model's textures and
## materials all made, though over several frames.
func _check_prepared() -> void:
	for id: String in [SKIRT, TIE]:
		var model := _load(id)
		if model == null:
			continue
		var plain := _new_avatar()
		_expect(Wear.put_on(plain, model, _work.path_join(id)).is_empty(), "%s is worn on the main thread" % id)
		var avatar: Node3D = Avatar.new()
		get_root().add_child(avatar)
		avatar.wear_imported(_work.path_join(id))
		await _until(func() -> bool: return avatar.imported != null, 600)
		var loaded := avatar.imported as Model
		_expect(loaded != null and loaded.prepared.has("body"), "%s is prepared on the worker" % id)
		if loaded != null and plain.extras != null and avatar.extras != null:
			var a := (avatar.extras.dynamic_bones as DynamicBones).body_shape
			var b := (plain.extras.dynamic_bones as DynamicBones).body_shape
			_expect(a.count() > 0 and a.bone == b.bone and a.from == b.from and a.to == b.to and a.radius == b.radius
				and a.reach == b.reach, "%s: the body measured on the worker is the one measured on the main thread" % id)
			_expect(loaded.textures.size() == (loaded.sidecar.get("textures", []) as Array).size()
				and loaded.materials.size() == (loaded.sidecar.get("materials", []) as Array).size()
				and loaded.renderers.size() == (loaded.sidecar.get("renderers", []) as Array).size(),
				"%s: finished over frames, every texture, material and renderer is made" % id)
		avatar.queue_free()
		plain.queue_free()
		await process_frame


## The setting, its page, and main.gd putting avatars on between songs only.
func _check_settings() -> void:
	var path := "user://avatars_test_settings.cfg"
	var settings := Settings.new(path)
	settings.avatar_model = "0123456789abcdef0123456789ABCDEF"
	settings.save()
	_expect(Settings.new(path).avatar_model == "0123456789abcdef0123456789abcdef", "the avatar choice is saved")
	settings.avatar_model = "not an md5"
	settings.save()
	_expect(Settings.new(path).avatar_model.is_empty(), "a choice that is not an installed model's key reads as Kenbu's own")
	# Each avatar's height is its own, stepped and within its range; Automatic is not written.
	var chocola := "ec3bc85b31c1a828358c75cda7cc7cf3"
	var miku := "454549948a5a1dec658b9f5f94386e12"
	settings.set_avatar_height(chocola.to_upper(), 0.9731)
	settings.set_avatar_height(miku, 1.5)
	settings.set_avatar_height("", 1.02)
	settings.set_avatar_height("not an md5", 0.95)
	settings.save()
	var read := Settings.new(path)
	_expect(is_equal_approx(read.avatar_height(chocola), 0.975) and is_equal_approx(read.avatar_height(miku), Settings.AVATAR_HEIGHT_MAX)
		and is_equal_approx(read.avatar_height(""), 1.02) and is_equal_approx(read.avatar_height("0123456789abcdef0123456789abcdef"), 1.0)
		and read.avatar_heights.size() == 3,
		"each avatar's height is saved for it: %s" % [read.avatar_heights])
	read.set_avatar_height(chocola, 1.0)
	read.save()
	var file := ConfigFile.new()
	file.load(path)
	_expect(not file.has_section_key("avatar_height", chocola) and Settings.new(path).avatar_heights.size() == 2,
		"Automatic is not kept: %s" % [Settings.new(path).avatar_heights])
	file.set_value("avatar_height", miku, "tall")
	file.set_value("avatar_height", "ffff", 0.95)
	file.set_value("avatar_height", Settings.OWN_AVATAR, 0.5)
	file.save(path)
	read = Settings.new(path)
	_expect(is_equal_approx(read.avatar_height(miku), 1.0) and is_equal_approx(read.avatar_height(""), Settings.AVATAR_HEIGHT_MIN)
		and read.avatar_heights.size() == 1, "a hand-edited height reads within its range: %s" % [read.avatar_heights])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Kenbu's own body stands straight at the eye height it is sized for.
func _check_own_standing() -> void:
	var avatar := _new_avatar()
	_expect(avatar.load_model_now(Avatar.DEFAULT_MODEL), "Kenbu's own body loads")
	_check_standing(avatar, "own", "Kenbu's own")
	avatar.free()


## Miku V3 as the player's reflection in the mirror beside the menu, through avatar/showroom.gd as
## main.gd shows it: standing upright with the arms hanging she stands straight (the knees as
## `_check_standing` allows), and her twintails hang behind her head, never over it or in front.
func _check_mirror() -> void:
	var content := _work.path_join("mirror_content")
	var kept := Loader.content_dir
	Loader.content_dir = content
	Avatars.refresh()
	var bundle := ""
	for f in DirAccess.get_files_at(_store.path_join(TIE)):
		if f.get_extension() == "avatar":
			bundle = _store.path_join(TIE).path_join(f)
	var md5 := String(Loader.install(bundle).get("md5", ""))
	var room: Showroom = Showroom.new()
	get_root().add_child(room)
	room.mirror = true
	var spot := Vector3(0.6, 0.0, -2.4)
	room.place(Transform3D(Basis.looking_at(Vector3(-spot.x, 0.0, -spot.z)), spot), Vector3.ZERO)
	var span := TPose.span_of(Avatar.PERSON_GRIPS_PER_HEIGHT * TPose.standing_height(EYES), EYES)
	room.size_for(EYES, span)
	room.show_avatar(md5)
	await _until(func() -> bool: return room.is_showing(), 600)
	_expect(room.is_showing(), "%s shows in the mirror" % TIE)
	if not room.is_showing():
		room.free()
		Loader.content_dir = kept
		Avatars.refresh()
		return
	var avatar: Node3D = room.avatar
	var h: Humanoid = avatar.humanoid
	var skeleton: Skeleton3D = avatar.skeleton
	var model: Model = avatar.imported
	var tails: Array = []
	for component: DynamicBone in avatar.extras.dynamic_bones.components:
		var owner_name := String(model.sidecar.nodes[component.owner_index].get("name", ""))
		if owner_name.begins_with("Hair1_"):
			tails.append(component)
	_expect(tails.size() == 2, "%s: both twintails are Dynamic Bones: %d" % [TIE, tails.size()])
	var head := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-5.0)), Vector3(0.0, EYES, 0.0))
	var grips: Array[Transform3D] = []
	for side in 2:
		var x := -1.0 if side == 0 else 1.0
		grips.append(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-70.0)),
			Vector3(MIRROR_HANG.x * x, EYES + MIRROR_HANG.y * EYES, MIRROR_HANG.z)))
	var seen := room.reflect(head)
	var face := Vector3(-seen.basis.z.x, 0.0, -seen.basis.z.z).normalized()
	var knees: Array[float] = []
	var knees_again: Array[float] = []
	var ahead := [-INF]
	var above := [-INF]
	var frame := [0]
	var still_frames := int(MIRROR_SECONDS * 90.0)
	var again_from := still_frames + int((MIRROR_POINT_SECONDS + MIRROR_LOWER_SECONDS + MIRROR_STAND_AGAIN) * 90.0)
	var measure := func() -> void:
		if frame[0] < SETTLE_FRAMES or (frame[0] >= still_frames and frame[0] < again_from):
			return
		for side in 2:
			var knee := skeleton.get_bone_global_pose(h.lower_leg[side]).origin
			var bend := (skeleton.get_bone_global_pose(h.upper_leg[side]).origin - knee).angle_to(
				skeleton.get_bone_global_pose(h.foot[side]).origin - knee)
			(knees if frame[0] < still_frames else knees_again).append(180.0 - rad_to_deg(bend))
		var head_bone := skeleton.global_transform * skeleton.get_bone_global_pose(h.head).origin
		for tail: DynamicBone in tails:
			var tip := tail.particle(tail.particle_count() - 1)
			ahead[0] = maxf(ahead[0], (tip - head_bone).dot(face))
			above[0] = maxf(above[0], tip.y - head_bone.y)
	skeleton.skeleton_updated.connect(measure)
	for i in again_from + still_frames:
		frame[0] = i
		var left := grips[0]
		var right := grips[1]
		if i >= still_frames:
			var t := (i - still_frames) / 90.0
			var k := smoothstep(MIRROR_POINT_SECONDS, MIRROR_POINT_SECONDS + MIRROR_LOWER_SECONDS, t)
			left.origin = Vector3(-MIRROR_POINT.x, EYES + MIRROR_POINT.y, MIRROR_POINT.z).lerp(grips[0].origin, k)
			right.origin = Vector3(MIRROR_POINT.x, EYES + MIRROR_POINT.y, MIRROR_POINT.z).lerp(grips[1].origin, k)
		room.drive(head, left, right, 1.0 / 90.0)
		await process_frame
	skeleton.skeleton_updated.disconnect(measure)
	var knee := Metrics.percentile(PackedFloat32Array(knees), 50.0)
	var knee_again := Metrics.percentile(PackedFloat32Array(knees_again), 100.0)
	print("avatars_test: %s in the mirror, arms hanging: knees %.1f degrees (%.1f at most once lowered from pointing), twintail tips at most %.2f m ahead of and %.2f m above the head bone" % [
		TIE, knee, knee_again, ahead[0], above[0]])
	_expect(knee <= STANDING_KNEE, "%s in the mirror stands upright with its knees bent %.1f degrees, at most %.1f" % [TIE, knee, STANDING_KNEE])
	_expect(knee_again <= STANDING_KNEE, "%s in the mirror stands upright again %.1f s after lowering its arms, knees bent %.1f degrees at most, at most %.1f" % [
		TIE, MIRROR_STAND_AGAIN, knee_again, STANDING_KNEE])
	_expect(ahead[0] < 0.0 and above[0] < 0.0, "%s's twintails hang behind its head in the mirror: tips %.2f m ahead, %.2f m above" % [
		TIE, ahead[0], above[0]])
	room.free()
	Loader.content_dir = kept
	Avatars.refresh()


func _check_main() -> void:
	var content := _work.path_join("content")
	var kept := Loader.content_dir
	Loader.content_dir = content
	Avatars.refresh()
	var installed: Array[String] = []
	for id in ["5129", "6331"]:
		var bundle := ""
		for f in DirAccess.get_files_at(_store.path_join(id)):
			if f.get_extension() == "avatar":
				bundle = _store.path_join(id).path_join(f)
		var done := Loader.install(bundle)
		_expect(bool(done.get("ok", false)) and String(done.get("type", "")) == "avatar", "%s installs as an avatar" % id)
		installed.append(String(done.get("md5", "")))
	var listed := Avatars.installed()
	_expect(listed.size() == 2 and bool(listed[0].humanoid), "both installed avatars are listed: %s" % [listed.map(func(a: Dictionary) -> String: return a.name)])
	# The page's picker goes through Kenbu's own and the installed avatars, and names the one in use.
	var path := "user://avatars_test_page.cfg"
	var settings := Settings.new(path)
	var page: Control = SettingsScreen.new()
	get_root().add_child(page)
	page.set_settings(settings)
	page.call(&"_nudge_avatar", 1)
	_expect(installed.has(settings.avatar_model) and page.avatar_text() == String(Avatars.describe(settings.avatar_model).name) + " by " + String(Avatars.describe(settings.avatar_model).author),
		"the page picks an installed avatar and names it: %s" % page.avatar_text())
	# The height row sets the height of the avatar in use, for that avatar alone.
	settings.can_measure = true
	page.call(&"_nudge_avatar_height", -1)
	page.call(&"_nudge_avatar_height", -1)
	page.call(&"_nudge_avatar_height", -1)
	var chosen := settings.avatar_model
	_expect(is_equal_approx(Settings.new(path).avatar_height(chosen), 0.985) and page.avatar_height_text() == "98.5%"
		and is_equal_approx(settings.avatar_height(""), 1.0),
		"the page lowers the height of %s alone: %s, %s" % [chosen, page.avatar_height_text(), settings.avatar_heights])
	page.set_avatar_model("")
	_expect(settings.avatar_model.is_empty() and page.avatar_text() == "Kenbu's own", "and goes back to Kenbu's own")
	_expect(page.avatar_height_text() == "Automatic", "where Kenbu's own keeps its height: %s" % page.avatar_height_text())
	page.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	# main.gd: the Use button's call puts the avatar on between songs, and only then.
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	main.set(&"settings_path", "user://avatars_test_main.cfg")
	get_root().add_child(main)
	await _until(func() -> bool: return main.get(&"avatar") != null and (main.get(&"avatar") as Node3D).model != null, 600)
	var avatar: Node3D = main.get(&"avatar")
	main.call(&"use_avatar", installed[0])
	await _until(func() -> bool: return avatar.imported_dir == Avatars.dir_of(installed[0]), 600)
	_expect(avatar.imported_dir == Avatars.dir_of(installed[0]), "main.gd wears the avatar the Use button picks")
	# main.gd reads the songs folder as it starts and then opens the song list, which would end the
	# song below; it starts once the reading is done.
	var reading_until := Time.get_ticks_msec() + 300000
	while bool(main.call(&"is_scanning")) and Time.get_ticks_msec() < reading_until:
		await process_frame
	main.set(&"state", 2)
	main.call(&"use_avatar", installed[1])
	for i in 30:
		await process_frame
	_expect(avatar.imported_dir == Avatars.dir_of(installed[0]), "a choice made in a song waits for its end")
	main.call(&"_set_state", 0)
	await _until(func() -> bool: return avatar.imported_dir == Avatars.dir_of(installed[1]), 600)
	_expect(avatar.imported_dir == Avatars.dir_of(installed[1]), "and is worn once the song is over")
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://avatars_test_main.cfg"))
	Loader.content_dir = kept
	Avatars.refresh()


## Waits until `done` is true, at most `frames` frames.
func _until(done: Callable, frames: int) -> void:
	for i in frames:
		if done.call():
			return
		await process_frame
