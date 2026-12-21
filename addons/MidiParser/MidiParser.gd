class_name MidiParser
## Reads a Standard MIDI File (.mid) and turns its notes into chart notes.
##
## MidiParser.load_chart(path) returns an Array sorted by time, one entry per note:
##     [time_seconds, hold_seconds, pitch]
##   time_seconds  when the note starts (tempo changes are handled)
##   hold_seconds  how long it lasts, or 0.0 if shorter than min_hold (= a tap)
##   pitch         the MIDI note number (60 = C4). Use it to pick a lane later.
##
## Every track and channel is read. If the file can't be read, it prints an
## error and returns [].


static func load_chart(path: String, min_hold: float = 0.15) -> Array:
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
	var raw_notes: Array = [] # [start_tick, end_tick, pitch]
	for i in track_count:
		if r.pos + 8 > bytes.size():
			break
		var chunk_name := r.read_string(4)
		var chunk_end := r.read_u32() + r.pos
		if chunk_name == "MTrk":
			_read_track(r, chunk_end, tempos, raw_notes)
		r.pos = chunk_end # jump to the next chunk, whatever happened above

	# Ticks -> seconds, using the tempo map
	var tempo_map := _build_tempo_map(tempos, division)
	var notes: Array = []
	for n in raw_notes:
		var start := _to_seconds(n[0], tempo_map)
		var hold := _to_seconds(n[1], tempo_map) - start
		notes.append([start, hold if hold >= min_hold else 0.0, n[2]])
	notes.sort_custom(func(a, b): return a[0] < b[0])
	return notes


## Reads one track's events. Collects tempo changes and finished notes.
static func _read_track(r: Reader, end: int, tempos: Array, raw_notes: Array) -> void:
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
					raw_notes.append([open[key].pop_front(), tick, pitch])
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
