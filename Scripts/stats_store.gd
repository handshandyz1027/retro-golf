extends RefCounted

signal changed
const VERSION: int = 1
const SAVE_PATH: String = "user://fore_stats.json"
const TROPHIES: Array[Dictionary] = [
	{"id":"ace","name":"HOLE-IN-ONE HUNTER","key":"aces","target":5,"icon":"flag","detail":"Make 5 holes-in-one."},
	{"id":"birdie","name":"BIRDIE COLLECTOR","key":"birdies","target":25,"icon":"bird","detail":"Finish 25 holes one under par."},
	{"id":"eagle","name":"EAGLE CLUB","key":"eagles","target":10,"icon":"bird","detail":"Finish 10 holes two under par."},
	{"id":"albatross","name":"ALBATROSS LEGEND","key":"albatrosses","target":3,"icon":"bird","detail":"Finish 3 holes three under par."},
	{"id":"par","name":"PAR MACHINE","key":"pars","target":100,"icon":"cup","detail":"Make 100 pars."},
	{"id":"bogey","name":"BOGEY KING","key":"bogeys","target":100,"icon":"plus","detail":"Make 100 bogeys."},
	{"id":"double","name":"DOUBLE TROUBLE","key":"double_bogeys","target":50,"icon":"plus","detail":"Make 50 double bogeys."},
	{"id":"triple","name":"TRIPLE BOGEY CLUB","key":"triple_bogeys","target":25,"icon":"plus","detail":"Make 25 triple bogeys."},
	{"id":"first","name":"FIRST SCORECARD","key":"rounds","target":1,"icon":"card","detail":"Complete your first 9- or 18-hole round."},
	{"id":"regular","name":"CLUB REGULAR","key":"rounds","target":10,"icon":"cup","detail":"Complete 10 full rounds."},
	{"id":"legend","name":"CLUBHOUSE LEGEND","key":"rounds","target":50,"icon":"cup","detail":"Complete 50 full rounds."},
	{"id":"nine","name":"NINE LIVES","key":"rounds_9","target":10,"icon":"card","detail":"Complete ten 9-hole rounds."},
	{"id":"eighteen","name":"THE LONG WALK","key":"rounds_18","target":10,"icon":"card","detail":"Complete ten 18-hole rounds."},
	{"id":"red","name":"RED NUMBERS","key":"under_par_rounds","target":1,"icon":"flag","detail":"Complete a round under par."},
	{"id":"low","name":"LOW RIDER","key":"under_par_rounds","target":10,"icon":"flag","detail":"Complete 10 rounds under par."},
	{"id":"flawless","name":"BOGEY-FREE","key":"bogey_free_rounds","target":1,"icon":"cup","detail":"Every hole at par or better in a complete round."},
	{"id":"steady","name":"STEADY HAND","key":"best_par_streak","target":5,"icon":"flag","detail":"Make 5 consecutive pars in one round."},
	{"id":"hot","name":"HOT STREAK","key":"best_birdie_streak","target":3,"icon":"bird","detail":"Make 3 consecutive birdies or better in one round."},
	{"id":"water","name":"SPLASH ZONE","key":"water_penalties","target":50,"icon":"water","detail":"Receive 50 water penalties."},
	{"id":"bounds","name":"SCENIC ROUTE","key":"out_of_bounds_penalties","target":25,"icon":"plus","detail":"Receive 25 out-of-bounds penalties."},
	{"id":"century","name":"CENTURY CLUB","key":"holes","target":100,"icon":"cup","detail":"Complete 100 scored holes."},
	{"id":"oneputt","name":"ONE-PUTT WIZARD","key":"one_putts","target":25,"icon":"flag","detail":"Complete 25 holes with exactly one putt."},
	{"id":"noputt","name":"NO PUTTER NEEDED","key":"no_putts","target":10,"icon":"flag","detail":"Hole out from the course 10 times."},
	{"id":"forty","name":"BREAKING 40","key":"under_40_nine","target":1,"icon":"card","detail":"Complete 9 holes in fewer than 40 strokes."},
	{"id":"eighty","name":"BREAKING 80","key":"under_80_eighteen","target":1,"icon":"card","detail":"Complete 18 holes in fewer than 80 strokes."}
]
var data: Dictionary
var save_path: String = SAVE_PATH
var auto_save: bool = true
var save_blocked: bool = false
var recovered_from_backup: bool = false
var last_error: String = ""

func _init() -> void:
	data = fresh_data()

func fresh_data() -> Dictionary:
	var counts: Dictionary = {}
	for trophy in TROPHIES:
		counts[trophy.key] = 0
	counts["par_streak"] = 0
	counts["birdie_streak"] = 0
	counts["putts"] = 0
	counts["strokes"] = 0
	return {"version": VERSION, "counts": counts, "recent": [], "active": {},
		"best_9": null, "best_18": null, "handicap": null, "handicap_change": null, "unlocked": {}}

func load_save(path: String = SAVE_PATH) -> Error:
	save_path = path
	save_blocked = false
	recovered_from_backup = false
	last_error = ""
	var exists: bool = FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var parser := JSON.new()
		if parser.parse(FileAccess.get_file_as_string(candidate)) != OK:
			continue
		var parsed: Variant = parser.data
		if parsed is Dictionary and int(parsed.get("version", 0)) > VERSION:
			save_blocked = true
			last_error = "Stats were saved by a newer version. Existing data was preserved."
			return ERR_UNAVAILABLE
		if parsed is Dictionary and int(parsed.get("version", 0)) == VERSION and parsed.get("counts") is Dictionary and parsed.get("recent") is Array and parsed.get("active") is Dictionary:
			var clean: Dictionary = fresh_data()
			clean.merge(parsed, true)
			for key in fresh_data().counts:
				clean.counts[key] = maxi(0, int(parsed.counts.get(key, 0)))
			var valid: Array = []
			for card in parsed.recent:
				if card is Dictionary and valid_card(card):
					valid.append(card)
			clean.recent = valid.slice(maxi(0, valid.size() - 10))
			if not clean.unlocked is Dictionary:
				clean.unlocked = {}
			data = clean
			# Recompute derived handicap in memory, preserving all saved scorecards/counters.
			recalculate_handicap()
			recovered_from_backup = candidate != path
			return OK
	if exists:
		save_blocked = true
		last_error = "Stats save could not be read. Existing files were preserved."
		return ERR_PARSE_ERROR
	data = fresh_data()
	return OK

func save() -> Error:
	if save_blocked:
		return ERR_UNAVAILABLE
	var temp: String = save_path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		last_error = "Could not save statistics."
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	# Keep the previous complete save; rename commits the new snapshot.
	if FileAccess.file_exists(save_path) and not recovered_from_backup:
		var backup_error: Error = DirAccess.copy_absolute(save_path, save_path + ".bak")
		if backup_error != OK:
			last_error = "Could not back up statistics."
			return backup_error
	var result: Error = DirAccess.rename_absolute(temp, save_path)
	last_error = "" if result == OK else "Could not commit statistics."
	if result == OK:
		recovered_from_backup = false
	return result

func commit() -> void:
	award_trophies()
	if auto_save:
		save()
	changed.emit()

func begin_round(holes: int, course: String = "Lakeside Links") -> String:
	if save_blocked or holes not in [9, 18]:
		return ""
	var id: String = Crypto.new().generate_random_bytes(12).hex_encode()
	data.active = {"id": id, "target": holes, "course": course, "holes": [], "penalties": {}, "shot_sequence": 0, "finalized": false}
	data.counts.par_streak = 0
	data.counts.birdie_streak = 0
	commit()
	return id

func begin_shot(round_id: String) -> String:
	if not active_matches(round_id) or bool(data.active.finalized):
		return ""
	data.active.shot_sequence = int(data.active.shot_sequence) + 1
	commit()
	return "%s:%d" % [round_id, int(data.active.shot_sequence)]

func active_matches(round_id: String) -> bool:
	return not save_blocked and not round_id.is_empty() and data.active.get("id", "") == round_id

func record_penalty(round_id: String, token: String, kind: String) -> bool:
	if not active_matches(round_id) or token.is_empty() or kind not in ["water", "out_of_bounds"] or bool(data.active.finalized):
		return false
	if not token.begins_with(round_id + ":") or data.active.penalties.has(token):
		return false
	data.active.penalties[token] = kind
	var key: String = "water_penalties" if kind == "water" else "out_of_bounds_penalties"
	increment(key)
	commit()
	return true

func record_hole(round_id: String, result: Dictionary, pending_front_nine: bool = false) -> bool:
	if not active_matches(round_id) or bool(data.active.finalized):
		return false
	var hole: int = int(result.get("hole", 0))
	if hole < 1 or hole > int(data.active.target) or int(result.get("strokes", 0)) < 1 or int(result.get("par", 0)) < 1:
		return false
	# Stable round + hole identity protects both save callers and hole restarts.
	for completed in data.active.holes:
		if int(completed.hole) == hole:
			return false
	if hole != data.active.holes.size() + 1:
		return false
	var entry: Dictionary = result.duplicate(true)
	entry.score = int(entry.strokes) - int(entry.par)
	entry.putts = clampi(int(entry.get("putts", 0)), 0, int(entry.strokes))
	data.active.holes.append(entry)
	increment("holes")
	increment("strokes", int(entry.strokes))
	increment("putts", int(entry.putts))
	var scoring: Dictionary = {-3:"albatrosses", -2:"eagles", -1:"birdies", 0:"pars", 1:"bogeys", 2:"double_bogeys", 3:"triple_bogeys"}
	if scoring.has(int(entry.score)):
		increment(scoring[int(entry.score)])
	if int(entry.strokes) == 1:
		increment("aces")
	if int(entry.putts) == 1:
		increment("one_putts")
	if int(entry.putts) == 0:
		increment("no_putts")
	data.counts.par_streak = int(data.counts.par_streak) + 1 if int(entry.score) == 0 else 0
	data.counts.birdie_streak = int(data.counts.birdie_streak) + 1 if int(entry.score) < 0 else 0
	data.counts.best_par_streak = maxi(int(data.counts.best_par_streak), int(data.counts.par_streak))
	data.counts.best_birdie_streak = maxi(int(data.counts.best_birdie_streak), int(data.counts.birdie_streak))
	if data.active.holes.size() == int(data.active.target) and not pending_front_nine:
		finalize_round()
	commit()
	return true

func choose_round_length(round_id: String, target: int) -> bool:
	if not active_matches(round_id) or target not in [9, 18]:
		return false
	if data.active.finalized or data.active.holes.size() != 9:
		return false
	# Keep the choice retryable if saving the scorecard fails.
	var previous := data.duplicate(true)
	data.active.target = target
	if target == 9:
		finalize_round()
		award_trophies()
	if auto_save and save() != OK:
		data = previous
		return false
	changed.emit()
	return true

func increment(key: String, amount: int = 1) -> void:
	data.counts[key] = int(data.counts.get(key, 0)) + amount

func valid_card(card: Dictionary) -> bool:
	if card.get("holes") is not Array or int(card.get("target", 0)) not in [9, 18] or card.holes.size() != int(card.target):
		return false
	var seen: Dictionary = {}
	for hole in card.holes:
		if not hole is Dictionary or int(hole.get("strokes", 0)) < 1 or int(hole.get("par", 0)) < 1:
			return false
		var number: int = int(hole.get("hole", 0))
		if number < 1 or number > int(card.target) or seen.has(number):
			return false
		seen[number] = true
	return true

func finalize_round() -> void:
	if bool(data.active.finalized) or not valid_card(data.active):
		return
	var card: Dictionary = data.active.duplicate(true)
	card.erase("penalties")
	card.erase("shot_sequence")
	card.erase("finalized")
	card.date = Time.get_datetime_string_from_system(false, true)
	card.strokes = 0
	card.par = 0
	card.putts = 0
	var bogey_free: bool = true
	for hole in card.holes:
		card.strokes += int(hole.strokes)
		card.par += int(hole.par)
		card.putts += int(hole.putts)
		if int(hole.score) > 0:
			bogey_free = false
	card.score = int(card.strokes) - int(card.par)
	card.normalized = float(card.score) * 18.0 / float(card.target)
	data.active.finalized = true
	increment("rounds")
	increment("rounds_%d" % int(card.target))
	if int(card.score) < 0:
		increment("under_par_rounds")
	if bogey_free:
		increment("bogey_free_rounds")
	if int(card.target) == 9 and int(card.strokes) < 40:
		increment("under_40_nine")
	if int(card.target) == 18 and int(card.strokes) < 80:
		increment("under_80_eighteen")
	var best_key: String = "best_%d" % int(card.target)
	if data[best_key] == null or int(card.strokes) < int(data[best_key]):
		data[best_key] = int(card.strokes)
	data.recent.append(card)
	while data.recent.size() > 10:
		data.recent.pop_front()
	var previous: Variant = data.handicap
	data.handicap = calculate_handicap(data.recent, int(data.counts.rounds))
	data.handicap_change = null
	if previous != null:
		data.handicap_change = snappedf(float(data.handicap) - float(previous), 0.1)

func card_differential(card: Dictionary) -> float:
	# The recorded hole strokes and pars are authoritative; cached totals can go stale.
	var strokes: int = 0
	var par: int = 0
	for hole in card.holes:
		strokes += int(hole.strokes)
		par += int(hole.par)
	return float(strokes - par) * 18.0 / float(card.target)

func calculate_handicap(cards: Array, total_rounds: int) -> Variant:
	var completed: Array = []
	for card in cards:
		if card is Dictionary and valid_card(card):
			completed.append(card)
	if completed.is_empty():
		return null
	var results: Array[float] = []
	for card in completed.slice(maxi(0, completed.size() - 10)):
		results.append(card_differential(card))
	if total_rounds >= 4:
		results.sort()
		results = results.slice(0, mini(3, results.size()))
	var sum: float = 0.0
	for result in results:
		sum += result
	return snappedf(sum / float(results.size()), 0.1)

func recalculate_handicap() -> void:
	var corrected: Variant = calculate_handicap(data.recent, int(data.counts.rounds))
	if corrected != data.handicap:
		data.handicap = corrected
		# A cache repair is not a new round or a real handicap trend.
		data.handicap_change = null

func unlocked_count() -> int:
	var total: int = 0
	for trophy in TROPHIES:
		if data.unlocked.has(trophy.id):
			total += 1
	return total

func award_trophies() -> void:
	for trophy in TROPHIES:
		if int(data.counts.get(trophy.key, 0)) >= int(trophy.target) and not data.unlocked.has(trophy.id):
			data.unlocked[trophy.id] = Time.get_datetime_string_from_system(false, true)

func progress(trophy: Dictionary) -> int:
	return mini(int(data.counts.get(trophy.key, 0)), int(trophy.target))
