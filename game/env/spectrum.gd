## Audio levels of the Music bus in three bands (bass, mids, treble), each 0..1 and smoothed, from
## an AudioEffectSpectrumAnalyzer the bus carries; with `with_bands`, also BAND_COUNT narrow bands
## for a custom platform's spectrograms (content/platforms/platform.gd). `ensure_bus` creates the bus and the analyser
## when missing; game/game.gd plays the song on that bus.
extends RefCounted

const BUS: StringName = &"Music"
const BAND_EDGES: PackedFloat32Array = [30.0, 180.0, 2200.0, 12000.0]
## Magnitudes from FLOOR_DB up to 0 dB map onto 0..1.
const FLOOR_DB: float = -46.0
const RISE: float = 30.0
const FALL: float = 5.0
## The narrow bands: as many as the game's spectrogram has columns a side (CustomPlatforms'
## Spectrogram.cs draws 64), spaced evenly in pitch over the three bands' range.
const BAND_COUNT: int = 64

var bass: float = 0.0
var mids: float = 0.0
var treble: float = 0.0
## The narrow bands, lowest first, each 0..1 and smoothed; filled while `with_bands`.
var bands: PackedFloat32Array = PackedFloat32Array()
var with_bands: bool = false:
	set(value):
		with_bands = value
		bands.resize(BAND_COUNT if value else 0)
		_band_edges = _narrow_edges() if value else PackedFloat32Array()
var _band_edges: PackedFloat32Array = PackedFloat32Array()

var _analyzer: AudioEffectSpectrumAnalyzerInstance = null


## Index of the Music bus, created (sending to Master) with its analyser if either is missing.
static func ensure_bus() -> int:
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, BUS)
		AudioServer.set_bus_send(bus, &"Master")
	if _analyzer_slot(bus) < 0:
		var effect := AudioEffectSpectrumAnalyzer.new()
		effect.buffer_length = 0.1
		effect.fft_size = AudioEffectSpectrumAnalyzer.FFT_SIZE_1024
		AudioServer.add_bus_effect(bus, effect)
	return bus


static func _analyzer_slot(bus: int) -> int:
	for slot in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, slot) is AudioEffectSpectrumAnalyzer:
			return slot
	return -1


## Finds the analyser again; the bus layout may have changed since the last call.
func attach() -> void:
	var bus := ensure_bus()
	_analyzer = AudioServer.get_bus_effect_instance(bus, _analyzer_slot(bus)) \
		as AudioEffectSpectrumAnalyzerInstance


func update(delta: float) -> void:
	if _analyzer == null:
		return
	bass = _follow(bass, _band(0), delta)
	mids = _follow(mids, _band(1), delta)
	treble = _follow(treble, _band(2), delta)
	for k in bands.size():
		bands[k] = _follow(bands[k], _level(_band_edges[k], _band_edges[k + 1]), delta)


static func _narrow_edges() -> PackedFloat32Array:
	var edges := PackedFloat32Array()
	var low := BAND_EDGES[0]
	var high := BAND_EDGES[BAND_EDGES.size() - 1]
	for k in BAND_COUNT + 1:
		edges.append(low * pow(high / low, float(k) / float(BAND_COUNT)))
	return edges


func _band(index: int) -> float:
	return _level(BAND_EDGES[index], BAND_EDGES[index + 1])


func _level(from_hz: float, to_hz: float) -> float:
	var magnitude := _analyzer.get_magnitude_for_frequency_range(
		from_hz, to_hz, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_MAX)
	var level := maxf(magnitude.x, magnitude.y)
	if level <= 0.0:
		return 0.0
	var loudness := clampf(1.0 - linear_to_db(level) / FLOOR_DB, 0.0, 1.0)
	# Squared, so quiet passages rest low and hits stand out.
	return loudness * loudness


static func _follow(shown: float, level: float, delta: float) -> float:
	var rate := RISE if level > shown else FALL
	return lerpf(shown, level, 1.0 - exp(-rate * delta))
