class_name MidiParser
## Reads a Standard MIDI File (.mid) and turns its notes into chart notes.
##
## MidiParser.load_sides(path) is for chart files: two note tracks, the first is the
## opponent and the second is the player. Four pitches pick the lane (default
## 60 62 64 65 = Left, Right, Up, Down). It returns, sorted by time:
##     [time_seconds, hold_seconds, side]
##   side  0-3 = opponent Left/Right/Up/Down, 4-7 = player (same order as NoteSideEn)
##
## MidiParser.load_side(path, is_player) gives only the player's (true) or the
## opponent's (false) notes, in the same format. A file with ONE note track
## counts as that side.
##
## Pass [] as lane_pitches for quick testing: the lane becomes pitch % 4,
## so any melody becomes playable.
##
## MidiParser.load_chart(path) reads every note of every track instead:
##     [time_seconds, hold_seconds, pitch]
##
## hold_seconds is 0.0 when a note is shorter than min_hold (= a tap).
## If the file can't be read, these print an error and return [].


## Chart notes for both sides as [time, hold, side].
static func load_sides(path: String, lane_pitches: Array[int] = [60, 62, 64, 65], min_hold: float = 0.15) -> Array:
	return _load_sides(path, lane_pitches, min_hold, -1)


## Only one side's notes: is_player = true for the player, false for the opponent.
## side keeps its 0-7 value, so it still matches NoteSideEn.
static func load_side(path: String, is_player: bool, lane_pitches: Array[int] = [60, 62, 64, 65], min_hold: float = 0.15) -> Array:
	var notes := _load_sides(path, lane_pitches, min_hold, 1 if is_player else 0)
	return notes.filter(func(n): return (n[2] >= 4) == is_player)


## Every note as [time, hold, pitch].
static func load_chart(path: String, min_hold: float = 0.15) -> Array:
	var parsed := _parse(path)
	if parsed.is_empty():
		return []
	var notes: Array = []
	for n in parsed[0]:
		var start := _to_seconds(n[0], parsed[1])
		var hold := _to_seconds(n[1], parsed[1]) - start
		notes.append([start, hold if hold >= min_hold else 0.0, n[2]])
	notes.sort_custom(func(a, b): return a[0] < b[0])
	return notes


## single_side: what a file with only one note track counts as (0 = opponent, 1 = player, -1 = no rule).
static func _load_sides(path: String, lane_pitches: Array[int], min_hold: float, single_side: int) -> Array:
	var parsed := _parse(path)
	if parsed.is_empty():
		return []
	var raw_notes: Array = parsed[0]
	var tempo_map: Array = parsed[1]

	# Which tracks have notes, in file order: the first is the opponent, the second the player
	var note_tracks: Array = []
	for n in raw_notes:
		if not note_tracks.has(n[3]):
			note_tracks.append(n[3])
	note_tracks.sort()
	var one_track := note_tracks.size() == 1 and single_side >= 0
	if note_tracks.size() != 2 and not one_track:
		push_warning("MidiParser: expected 2 note tracks (opponent, player) in '%s', found %d" % [path, note_tracks.size()])

	var notes: Array = []
	var skipped := 0
	for n in raw_notes:
		# Lane: one of the 4 lane pitches, or pitch % 4 in quick test mode
		var lane: int = n[2] % 4 if lane_pitches.is_empty() else lane_pitches.find(n[2])
		# 0 = opponent, 1 = player
		var player_index: int = single_side if one_track else note_tracks.find(n[3])
		if lane == -1 or player_index > 1:
			skipped += 1
			continue
		var start := _to_seconds(n[0], tempo_map)
		var hold := _to_seconds(n[1], tempo_map) - start
		notes.append([start, hold if hold >= min_hold else 0.0, lane + player_index * 4])
	if skipped > 0:
		push_warning("MidiParser: skipped %d notes in '%s' (not on a lane pitch, or on a 3rd note track)" % [skipped, path])
	notes.sort_custom(func(a, b): return a[0] < b[0])
	return notes


## Reads the file. Returns [raw_notes, tempo_map], or [] on error.
## raw_notes: [start_tick, end_tick, pitch, track_index]
static func _parse(path: String) -> Array:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		push_error("MidiParser: can't read '%s'" % path)
		return []
	var r := Reader.new(bytes)

	# Header chunk: "MThd", length, format, number of tracks, time division
	if r.read_string(4) != "MThd":
		push_error("MidiParser: '%s' is not a MIDI file" % path)
		return []
	var header_len := r.read_u32()
	r.read_u16() # format (0, 1 or 2): every format is read the same way here
	var track_count := r.read_u16()
	var division := r.read_u16() # ticks per quarter note (or SMPTE timing)
	r.pos += header_len - 6 # skip any extra header bytes

	var tempos: Array = [] # [tick, microseconds per quarter note]
	var raw_notes: Array = []
	for i in track_count:
		if r.pos + 8 > bytes.size():
			break
		var chunk_name := r.read_string(4)
		var chunk_end := r.read_u32() + r.pos
		if chunk_name == "MTrk":
			_read_track(r, chunk_end, tempos, raw_notes, i)
		r.pos = chunk_end # jump to the next chunk, whatever happened above

	return [raw_notes, _build_tempo_map(tempos, division)]


## Reads one track's events. Collects tempo changes and finished notes.
static func _read_track(r: Reader, end: int, tempos: Array, raw_notes: Array, track: int) -> void:
	var tick := 0
	var running := 0 # last channel status byte ("running status")
	var open := {} # channel * 128 + pitch -> start ticks of notes still held (oldest first)

	while r.pos < end:
		tick += r.read_vlq() # every event starts with the time since the previous one
		var b := r.peek()

		# Meta events (FF) and SysEx (F0 / F7)
		if b == 0xFF or b == 0xF0 or b == 0xF7:
			r.pos += 1
			if b == 0xFF:
				var meta_type := r.read_u8()
				var length := r.read_vlq()
				if meta_type == 0x51 and length == 3: # Set Tempo
					tempos.append([tick, r.read_u24()])
				else:
					r.pos += length
				if meta_type == 0x2F: # End of Track
					return
			else:
				r.pos += r.read_vlq() # SysEx: skip it
			running = 0 # meta and SysEx cancel running status
			continue

		# Channel events. A data byte (< 0x80) here means "same status as last time".
		if b >= 0x80:
			running = b
			r.pos += 1
		elif running == 0:
			push_error("MidiParser: broken track data")
			return

		var kind := running & 0xF0
		var channel := running & 0x0F
		match kind:
			0x80, 0x90: # Note Off / Note On
				var pitch := r.read_u8()
				var velocity := r.read_u8()
				var key := channel * 128 + pitch
				if kind == 0x90 and velocity > 0:
					if not open.has(key):
						open[key] = []
					open[key].append(tick)
				elif open.has(key) and not open[key].is_empty():
					# Note On with velocity 0 also means Note Off
					raw_notes.append([open[key].pop_front(), tick, pitch, track])
			0xC0, 0xD0: # Program Change / Channel Pressure: 1 data byte
				r.pos += 1
			_: # Key Pressure / Control Change / Pitch Bend: 2 data bytes
				r.pos += 2


## Tempo map: [start_tick, seconds_at_start_tick, seconds_per_tick] for every tempo section.
static func _build_tempo_map(tempos: Array, division: int) -> Array:
	if division & 0x8000: # SMPTE timing: a fixed number of ticks per second
		var fps := 256 - (division >> 8)
		var real_fps: float = 29.97 if fps == 29 else float(fps)
		return [[0, 0.0, 1.0 / (real_fps * (division & 0xFF))]]

	tempos.sort_custom(func(a, b): return a[0] < b[0])
	var seconds_per_tick := 0.5 / division # MIDI default: 120 BPM (500000 microseconds per beat)
	var tick := 0
	var seconds := 0.0
	var tempo_map: Array = [[0, 0.0, seconds_per_tick]]
	for t in tempos:
		seconds += (t[0] - tick) * seconds_per_tick
		tick = t[0]
		seconds_per_tick = t[1] / 1000000.0 / division
		tempo_map.append([tick, seconds, seconds_per_tick])
	return tempo_map


## Converts a tick to seconds: find the tempo section it is in, then add the rest.
static func _to_seconds(tick: int, tempo_map: Array) -> float:
	var section: Array = tempo_map[0]
	for s in tempo_map:
		if s[0] > tick:
			break
		section = s
	return section[1] + (tick - section[0]) * section[2]


## Reads big-endian numbers from the file's bytes. Reading past the end gives 0.
class Reader:
	var data: PackedByteArray
	var pos := 0

	func _init(p_data: PackedByteArray) -> void:
		data = p_data

	func peek() -> int:
		return data[pos] if pos < data.size() else 0

	func read_u8() -> int:
		pos += 1
		return data[pos - 1] if pos - 1 < data.size() else 0

	func read_u16() -> int:
		var high := read_u8()
		return (high << 8) | read_u8()

	func read_u24() -> int:
		var high := read_u16()
		return (high << 8) | read_u8()

	func read_u32() -> int:
		var high := read_u16()
		return (high << 16) | read_u16()

	func read_string(n: int) -> String:
		var s := data.slice(pos, pos + n).get_string_from_ascii()
		pos += n
		return s

	## Variable-length number: 7 bits per byte, top bit set = "more bytes follow"
	func read_vlq() -> int:
		var value := 0
		for i in 4:
			var b := read_u8()
			value = (value << 7) | (b & 0x7F)
			if b < 0x80:
				break
		return value
