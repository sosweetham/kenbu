## Swing grace (game/cutter.gd `grace`, xr/stream_latency.gd): a swing made late by up to the
## grace still cuts a note where it stood, plain or in a turned lane, scored from where it is drawn;
## later than that, or without grace, the blade passes behind it. Bad cuts and bombs are judged
## where objects are, misses wait the grace longer, and the head must be inside a wall both where it
## is and where it stood. The game takes the grace from its options (never under autoplay, never
## past Cutter.MAX_GRACE) and waits for it at the end. Automatic grace is OpenLoop's measured lag
## while its latency file is fresh, a measured default without one, and none for other runtimes.
## Settings keep the choice.
##   godot --headless --xr-mode off --path . --script res://tests/grace_test.gd
extends SceneTree

const Game = preload("res://game/game.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const Beatmap = preload("res://maps/beatmap.gd")
const Tempo = preload("res://maps/tempo.gd")
const Looks = preload("res://game/looks.gd")
const Space = preload("res://game/space.gd")
const Spawner = preload("res://game/spawner.gd")
const Score = preload("res://game/score.gd")
const Debris = preload("res://game/debris.gd")
const Blade = preload("res://game/blade.gd")
const Cutter = preload("res://game/cutter.gd")
const Rules = preload("res://game/rules.gd")
const StreamLatency = preload("res://xr/stream_latency.gd")
const Settings = preload("res://ui/settings.gd")

const BPM: float = 120.0
const NJS: float = 16.0
const BEAT: float = 4.0
const SWEEP_SPEED: float = 6.0
## The tip passes this far beyond the note's middle where the note stood at its time, the blade
## reaching back towards the player from there.
const TIP: float = 0.2
const SETTINGS_PATH: String = "user://grace_test_settings.cfg"

var _failures: PackedStringArray = PackedStringArray()


class Play:
	extends RefCounted
	var spawner: Spawner
	var cutter: Cutter
	var score: Score
	var debris: Debris
	var blade: Blade


func _initialize() -> void:
	_check_late_swings()
	_check_turned_lane()
	_check_bad_cuts_and_bombs()
	_check_misses()
	_check_walls()
	_check_game_options()
	_check_stream_latency()
	_check_settings()
	if _failures.is_empty():
		print("grace_test: all checks passed")
		quit(0)
	else:
		for failure in _failures:
			printerr("FAIL: ", failure)
		quit(1)


## A down swing through the place a down note stood at its time, `late` seconds after it. The
## swing takes 0.1 s, and the blade reaches 0.8 m back towards the player from its tip: without grace
## a swing centred 120 ms late begins with the note's good-cut box already past the blade's base.
func _check_late_swings() -> void:
	# [what, late (s), grace (s), expected]
	var cases: Array[Array] = [
		["on time, no grace", 0.0, 0.0, "hit"],
		["on time, with grace", 0.0, 0.1, "hit"],
		["early, with grace", -0.04, 0.1, "hit"],
		["120 ms late, no grace", 0.12, 0.0, ""],
		["120 ms late, the grace OpenLoop measured", 0.12, StreamLatency.OPENLOOP_LAG, "hit"],
		["150 ms late, 30 ms of grace", 0.15, 0.03, ""],
		["150 ms late, 150 ms of grace", 0.15, 0.15, "hit"],
	]
	for sweep in cases:
		var play := _play(_map(Beatmap.Cut.DOWN), float(sweep[2]))
		_sweep(play, 1, Vector2(0.0, 0.3), Vector2(0.0, -0.3), float(sweep[1]))
		var judged := _judged(play)
		_expect(judged == String(sweep[3]),
			"late swing: %s judged \"%s\", expected \"%s\"" % [sweep[0], judged, sweep[3]])
		if judged == "hit":
			# Scored as a swing through the middle, whichever copy it met.
			_expect(play.score.score == Rules.cut_score(SWEEP_SPEED, 0.0),
				"late swing: %s scored %d" % [sweep[0], play.score.score])
		_free(play)


## A note in a turned lane (lane rotation 90: the player's right) is taken back along its own flight.
func _check_turned_lane() -> void:
	for sweep: Array in [[0.0, 0.0, "hit"], [0.12, 0.0, ""], [0.12, 0.12, "hit"]]:
		var map := _map(Beatmap.Cut.DOWN)
		map.rotates = true
		map.notes[0].rotation = 90.0
		var play := _play(map, float(sweep[1]))
		_sweep(play, 1, Vector2(0.0, 0.3), Vector2(0.0, -0.3), float(sweep[0]))
		var judged := _judged(play)
		_expect(judged == String(sweep[2]), "turned lane: %s s late with %s s of grace judged \"%s\"" % [
			sweep[0], sweep[1], judged])
		_free(play)


## Grace is for good cuts: a late swing of the wrong colour or a late pass through a bomb's old
## place counts for nothing, while the same on time is a bad cut and a bomb.
func _check_bad_cuts_and_bombs() -> void:
	var wrong := _play(_map(Beatmap.Cut.DOWN), 0.12)
	_sweep(wrong, 0, Vector2(0.1, 0.3), Vector2(0.1, -0.3), 0.12)
	_expect(_judged(wrong) == "", "a late swing of the other colour judged \"%s\"" % _judged(wrong))
	_free(wrong)
	var bad := _play(_map(Beatmap.Cut.DOWN), 0.12)
	_sweep(bad, 0, Vector2(0.1, 0.3), Vector2(0.1, -0.3), 0.0)
	_expect(_judged(bad) == "bad", "the other colour on time judged \"%s\"" % _judged(bad))
	_free(bad)
	for late: float in [0.0, 0.12]:
		var map := _map(Beatmap.Cut.DOWN)
		map.notes.clear()
		var bomb := Beatmap.Bomb.new()
		bomb.beat = BEAT
		bomb.time = map.tempo.seconds(BEAT)
		bomb.x = 1.0
		bomb.y = 1.0
		map.bombs.append(bomb)
		var play := _play(map, 0.12)
		_sweep(play, 1, Vector2(0.1, 0.3), Vector2(0.1, -0.3), late)
		var expected := "bomb" if late == 0.0 else ""
		_expect(_judged(play) == expected, "a bomb passed %s s late judged \"%s\"" % [late, _judged(play)])
		_free(play)


## An uncut note is missed MISS_SECONDS plus the grace after its time.
func _check_misses() -> void:
	for grace: float in [0.0, 0.06]:
		var play := _play(_map(Beatmap.Cut.DOWN), grace)
		var time := play.spawner.times[0]
		var deadline := time + Spawner.MISS_SECONDS + grace
		play.spawner.spawn_due(time)
		play.spawner.place(time)
		play.spawner.place(deadline - 0.005)
		play.cutter.update(time, deadline - 0.005)
		_expect(play.score.misses == 0, "with %s s of grace a note was missed before its deadline" % grace)
		play.spawner.place(deadline + 0.005)
		play.cutter.update(deadline - 0.005, deadline + 0.005)
		_expect(play.score.misses == 1, "with %s s of grace a note was not missed after its deadline" % grace)
		_free(play)


## A wall's front face at the head only now, or only as it stood 60 ms earlier, is not yet inside.
func _check_walls() -> void:
	var map := _map(Beatmap.Cut.DOWN)
	map.notes.clear()
	var wall := Beatmap.Obstacle.new()
	wall.beat = BEAT
	wall.time = map.tempo.seconds(BEAT)
	wall.duration = map.tempo.seconds(BEAT + 2.0) - wall.time
	wall.x = 1.0
	wall.y = 0.0
	wall.width = 2.0
	wall.height = 5.0
	map.obstacles.append(wall)
	for grace: float in [0.0, 0.06]:
		var play := _play(map, grace)
		var time := play.spawner.times[0]
		play.spawner.spawn_due(time)
		play.spawner.place(time)
		var head := Vector3(0.0, 1.6, Space.HIT_Z)
		# The front face reaches the head at the wall's time; just after, only the wall now does.
		var now_only := time + 0.02
		_expect(play.cutter.head_in_wall(head, now_only) == (grace == 0.0),
			"with %s s of grace the head just inside a wall's front face is %s" % [grace,
				"inside" if play.cutter.head_in_wall(head, now_only) else "outside"])
		_expect(play.cutter.head_in_wall(head, time + 0.2),
			"with %s s of grace the head well inside a wall is outside" % grace)
		_free(play)


## The game hands the grace to its cutter, never past the cap nor under autoplay, and waits for it.
func _check_game_options() -> void:
	var map := _map(Beatmap.Cut.DOWN)
	var difficulty := _difficulty()
	# [options, expected grace]
	var cases: Array[Array] = [
		[{}, 0.0],
		[{"swing_grace": -1.0}, 0.0],
		[{"swing_grace": 0.056}, 0.056],
		[{"swing_grace": 1.0}, Cutter.MAX_GRACE],
		[{"swing_grace": 0.056, "autoplay": true}, 0.0],
	]
	var ends: Array[float] = []
	for case in cases:
		var options: Dictionary = (case[0] as Dictionary).duplicate()
		options["player_height"] = 1.65
		var game := Game.new()
		game.start(null, difficulty, map, null, null, options)
		var cutter: Cutter = game.get("_cutter")
		_expect(is_equal_approx(cutter.grace, float(case[1])),
			"options %s gave the cutter %s s of grace" % [case[0], cutter.grace])
		ends.append(float(game.get("_end_time")))
		game.free()
	_expect(is_equal_approx(ends[2] - ends[0], 0.056), "the play does not wait for the grace: %s" % [ends])


func _check_stream_latency() -> void:
	var now := 1_800_000_000.0
	var fresh := JSON.stringify({"format": "openloop-latency", "version": 1,
		"updated_unix_ms": now * 1000.0 - 800.0, "display_latency_ms": 63.0, "lateness_ms": 0.5,
		"sample_age_ms": -7.0, "pose_lag_ms": 56.5})
	var stale := fresh.replace(str(int(now * 1000.0 - 800.0)), str(int(now * 1000.0 - 9000.0)))
	_expect(is_equal_approx(StreamLatency.lag("OpenLoop", fresh, now), 0.0565),
		"a fresh latency file gave %s s" % StreamLatency.lag("OpenLoop", fresh, now))
	_expect(StreamLatency.parse(stale, now) < 0.0, "a stale latency file was taken")
	_expect(StreamLatency.lag("OpenLoop", stale, now) == StreamLatency.OPENLOOP_LAG,
		"OpenLoop with a stale file did not fall back to its measured lag")
	_expect(StreamLatency.lag("OpenLoop", "", now) == StreamLatency.OPENLOOP_LAG,
		"OpenLoop without a file did not fall back to its measured lag")
	_expect(StreamLatency.lag("OpenLoop", "{not json", now) == StreamLatency.OPENLOOP_LAG,
		"OpenLoop with a broken file did not fall back to its measured lag")
	_expect(StreamLatency.lag("Oculus", fresh, now) == 0.0, "another runtime was given grace")
	_expect(StreamLatency.lag("", "", now) == 0.0, "an unnamed runtime was given grace")
	var huge := fresh.replace("\"pose_lag_ms\":56.5", "\"pose_lag_ms\":900")
	_expect(StreamLatency.parse(huge, now) == StreamLatency.MAX_LAG, "a huge lag was not capped")
	var other := fresh.replace("openloop-latency", "something-else")
	_expect(StreamLatency.parse(other, now) < 0.0, "a file of another format was taken")
	_check_latency_path()


## Where the latency file is looked for: where OpenLoop keeps it, by XDG_STATE_HOME as it reads it.
func _check_latency_path() -> void:
	var home := OS.get_environment("HOME")
	var kept := OS.get_environment("XDG_STATE_HOME")
	var fallback := home.path_join(".local/state/openloop/latency.json")
	var examples: Array[Array] = [["", fallback], ["relative/state", fallback],
		["/var/tmp/kenbu-state", "/var/tmp/kenbu-state/openloop/latency.json"]]
	for example: Array in examples:
		OS.set_environment("XDG_STATE_HOME", example[0])
		var want: String = example[1]
		if OS.get_name() == "macOS":
			want = home.path_join(StreamLatency.FILE_MACOS)
		_expect(StreamLatency.default_path() == want, "with XDG_STATE_HOME %s the latency file is %s"
			% [example[0], StreamLatency.default_path()])
	if kept.is_empty():
		OS.unset_environment("XDG_STATE_HOME")
	else:
		OS.set_environment("XDG_STATE_HOME", kept)


func _check_settings() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	var fresh := Settings.new(SETTINGS_PATH)
	_expect(fresh.swing_grace_ms == Settings.SWING_GRACE_AUTO, "swing grace is not Automatic by default")
	_expect(float(fresh.game_options(true)["swing_grace"]) < 0.0, "Automatic does not reach the options")
	fresh.swing_grace_ms = 40.0
	fresh.save()
	var again := Settings.new(SETTINGS_PATH)
	_expect(again.swing_grace_ms == 40.0 and is_equal_approx(float(again.game_options(true)["swing_grace"]), 0.04),
		"a manual swing grace did not survive a save: %s" % again.swing_grace_ms)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))


func _map(cut: int) -> Beatmap:
	var map := Beatmap.new()
	map.tempo = Tempo.from_bpm_changes(BPM) as Tempo
	var note := Beatmap.Note.new()
	note.beat = BEAT
	note.time = map.tempo.seconds(BEAT)
	note.x = 1.0
	note.y = 1.0
	note.color = 1
	note.cut = cut
	map.notes.append(note)
	return map


static func _difficulty() -> Difficulty:
	var difficulty := Difficulty.new()
	difficulty.name = "Expert"
	difficulty.njs = NJS
	return difficulty


func _play(map: Beatmap, grace: float) -> Play:
	var play := Play.new()
	var difficulty := _difficulty()
	var looks := Looks.new(difficulty)
	play.spawner = Spawner.new()
	play.spawner.setup(map, difficulty, looks, 1.65, BPM)
	play.score = Score.new(PackedInt64Array([0, Rules.NOTE_MAX]), true)
	play.debris = Debris.new()
	play.debris.setup(looks, play.spawner.njs)
	play.blade = Blade.new()
	var blades: Array[Blade] = [play.blade]
	play.cutter = Cutter.new()
	play.cutter.setup(play.spawner, blades, play.score, play.debris, null, false,
		func(_hand: int, _amplitude: float, _seconds: float) -> void: pass, map)
	play.cutter.grace = grace
	return play


## Sweeps a blade of colour `hand`, pointing away from the player, with its tip moving from `from`
## to `to` (in the note's face) TIP beyond where object 0 stood at its time, centred on `late`
## seconds after that time while the object flies on as the spawner places it.
func _sweep(play: Play, hand: int, from: Vector2, to: Vector2, late: float) -> void:
	var spawner := play.spawner
	var time := spawner.times[0]
	var pose := spawner.pose_at(0, time)
	var seconds := from.distance_to(to) / SWEEP_SPEED
	var t0 := time + late - seconds * 0.5
	var t1 := time + late + seconds * 0.5
	spawner.spawn_due(t0)
	spawner.place(t0)
	spawner.place(t1)
	var along := pose.basis * Vector3.FORWARD
	var across := pose.basis * Vector3.RIGHT
	var up := pose.basis * Vector3.UP
	var blade := play.blade
	blade.hand = hand
	blade.prev_tip = pose.origin + across * from.x + up * from.y + along * TIP
	blade.prev_base = blade.prev_tip - along * Blade.LENGTH
	blade.tip = pose.origin + across * to.x + up * to.y + along * TIP
	blade.base = blade.tip - along * Blade.LENGTH
	var motion := across * (to.x - from.x) + up * (to.y - from.y)
	blade.tip_velocity = motion / seconds
	play.cutter.update(t0, t1)


func _judged(play: Play) -> String:
	if play.score.bombs_hit > 0:
		return "bomb"
	if play.score.bad_cuts > 0:
		return "bad"
	if play.score.hits > 0:
		return "hit"
	return ""


func _free(play: Play) -> void:
	play.spawner.free()
	play.debris.free()
	play.blade.free()


func _expect(ok: bool, what: String) -> void:
	if not ok:
		_failures.append(what)
