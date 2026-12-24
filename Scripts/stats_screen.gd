extends Control

const GOLD: Color = Color("#E4D17A")
const MUTED: Color = Color("#A5BFAE")
var store: RefCounted
var body: VBoxContainer
var heading: Label
var footer: Button
var sound: AudioStreamPlayer
var view: String = "overview"
var selected_card: Dictionary = {}
var scorecard_return_view: String = "overview"

func _ready() -> void:
	theme = preload("res://retro_menu_theme.tres").duplicate()
	theme.default_font_size = 8
	store = GameManager.stats
	store.changed.connect(_stats_changed)
	sound = AudioStreamPlayer.new()
	sound.stream = preload("res://Assets/Sounds/bong_001.wav")
	sound.volume_db = -7
	add_child(sound)
	var background := ColorRect.new()
	background.color = Color("#082C1B")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 34
	layout.add_child(top)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(titles)
	heading = label(titles, "STATS", 19, Color.WHITE)
	label(titles, "TROPHY ROOM", 8, GOLD)
	var lifetime_holder := Control.new()
	lifetime_holder.name = "LifetimeButtonHolder"
	lifetime_holder.custom_minimum_size = Vector2(92, 34)
	top.add_child(lifetime_holder)
	var lifetime := button(lifetime_holder, "LIFETIME", show_lifetime)
	lifetime.name = "LifetimeButton"
	lifetime.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lifetime.add_theme_font_size_override("font_size", 8)
	lifetime.custom_minimum_size = Vector2(92, 34)
	body = VBoxContainer.new()
	body.name = "StatsBody"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	layout.add_child(body)
	# Let the layout position a holder so it cannot reset the button's press movement.
	var footer_holder := Control.new()
	footer_holder.name = "BackButtonHolder"
	footer_holder.custom_minimum_size.y = 36
	layout.add_child(footer_holder)
	footer = button(footer_holder, "BACK", go_back)
	footer.name = "BackButton"
	footer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	footer.custom_minimum_size.y = 36
	refresh()

func clear_body() -> void:
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()

func panel(parent: Node, fill: Color = Color("#102B1D"), edge: Color = Color.WHITE) -> VBoxContainer:
	var frame := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_content_margin_all(9)
	style.anti_aliasing = false
	frame.add_theme_stylebox_override("panel", style)
	parent.add_child(frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	frame.add_child(content)
	return content

func label(parent: Node, text: String, font_size: int = 8, color: Color = Color.WHITE) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

func button(parent: Node, text: String, action: Callable) -> Button:
	var item: Button = preload("res://retro_button.gd").new() if text in ["BACK", "LIFETIME"] else Button.new()
	item.text = text
	item.custom_minimum_size.y = 34
	if text == "BACK":
		item.button_down.connect(play_back_sound)
	else:
		item.button_down.connect(func() -> void: sound.play())
	item.pressed.connect(action)
	parent.add_child(item)
	return item

func signed_score(value: int) -> String:
	return "E" if value == 0 else ("%+d" % value)

func refresh() -> void:
	clear_body()
	heading.text = "STATS"
	if not store.last_error.is_empty():
		var warning := label(body, store.last_error, 7, GOLD)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if view == "scorecard":
		build_scorecard()
	elif view == "lifetime":
		build_lifetime()
	elif view == "history":
		build_history()
	else:
		build_overview()

func build_overview() -> void:
	var data: Dictionary = store.data
	var handicap_box := panel(body)
	var row := HBoxContainer.new()
	handicap_box.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	label(left, "FORE! HANDICAP", 8)
	var value: Variant = data.handicap
	var handicap_text: String = "--"
	var status: String = "NO COMPLETED ROUNDS"
	if value != null:
		handicap_text = format_handicap(value)
		status = "ESTIMATED" if int(data.counts.rounds) < 4 else "18-HOLE BASIS"
		if float(value) < 0.0:
			status += " / UNDER PAR"
	var handicap_label := label(left, handicap_text, 24, Color("#9DDF9D") if value != null and float(value) < 0.0 else GOLD)
	handicap_label.name = "HandicapValue"
	label(left, status, 7, MUTED)
	var right := VBoxContainer.new()
	row.add_child(right)
	label(right, "%d %s" % [int(data.counts.rounds), "ROUND" if int(data.counts.rounds) == 1 else "ROUNDS"], 8)
	var delta: Variant = data.handicap_change
	label(right, format_handicap_change(delta), 8, MUTED if delta == null else GOLD)
	var best := panel(body)
	var best_row := HBoxContainer.new()
	best.add_child(best_row)
	var nine: String = "--" if data.best_9 == null else str(int(data.best_9))
	var eighteen: String = "--" if data.best_18 == null else str(int(data.best_18))
	label(best_row, "BEST 9: " + nine, 9).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(best_row, "BEST 18: " + eighteen, 9)
	var recent := panel(body)
	recent.get_parent().name = "RecentPanel"
	var recent_heading := HBoxContainer.new()
	recent.add_child(recent_heading)
	label(recent_heading, "RECENT ROUNDS", 10).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cards: Array = data.recent
	if cards.size() > 3:
		var history_button := button(recent_heading, "ALL ROUNDS", show_history)
		history_button.name = "HistoryButton"
		history_button.custom_minimum_size.y = 22
		history_button.add_theme_font_size_override("font_size", 7)
	if cards.is_empty():
		label(recent, "COMPLETE 9 OR 18 HOLES TO RECORD A ROUND.", 7, MUTED)
	else:
		var history := ScrollContainer.new()
		history.name = "RecentScroll"
		history.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var visible_count: int = mini(3, cards.size())
		history.custom_minimum_size.y = float(visible_count * 36 + (visible_count - 1) * 4)
		recent.add_child(history)
		var rows := VBoxContainer.new()
		rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_theme_constant_override("separation", 4)
		history.add_child(rows)
		var recent_three: Array = cards.slice(maxi(0, cards.size() - 3))
		recent_three.reverse()
		for card in recent_three:
			add_round_button(rows, card)
	var trophies := panel(body)
	trophies.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	var trophy_title := HBoxContainer.new()
	trophies.add_child(trophy_title)
	label(trophy_title, "TROPHIES", 11, GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var trophy_counter := label(trophy_title, "%d / %d" % [store.unlocked_count(), store.TROPHIES.size()], 8, MUTED)
	trophy_counter.name = "UnlockedTrophyCount"
	var scroll := ScrollContainer.new()
	scroll.name = "TrophyScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	trophies.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 7)
	scroll.add_child(list)
	for trophy in store.TROPHIES:
		add_trophy(list, trophy)
	label(trophies, "SWIPE TROPHIES TO SCROLL", 7, MUTED)

func add_trophy(parent: Node, trophy: Dictionary) -> void:
	var unlocked: bool = store.data.unlocked.has(trophy.id)
	var content := panel(parent, Color("#173C25") if unlocked else Color("#0B2216"), GOLD if unlocked else Color("#486C53"))
	content.get_parent().name = "Trophy_" + str(trophy.id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	var icon: Control = preload("res://Scripts/trophy_icon.gd").new()
	icon.kind = trophy.icon
	icon.trophy_id = trophy.id
	icon.unlocked = unlocked
	icon.custom_minimum_size = Vector2(32, 32)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 4)
	row.add_child(details)
	label(details, trophy.name, 8, Color.WHITE if unlocked else MUTED)
	var counts := HBoxContainer.new()
	details.add_child(counts)
	label(counts, "UNLOCKED" if unlocked else "LOCKED", 7, GOLD if unlocked else MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label(counts, "%d / %d" % [store.progress(trophy), int(trophy.target)], 8)
	var progress := ProgressBar.new()
	progress.name = "Progress"
	progress.custom_minimum_size.y = 9
	progress.max_value = int(trophy.target)
	progress.value = store.progress(trophy)
	progress.show_percentage = false
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.tooltip_text = trophy.detail
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#05170D")
	track.border_color = Color("#688573")
	track.set_border_width_all(1)
	track.anti_aliasing = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD if unlocked else Color("#73B75A")
	progress.add_theme_stylebox_override("background", track)
	progress.add_theme_stylebox_override("fill", fill)
	details.add_child(progress)
	# Descriptions are actual goals, readable without relying on hover.
	var caption := label(details, trophy.detail.to_upper(), 8, MUTED)
	caption.name = "Description"
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func show_scorecard(card: Dictionary) -> void:
	scorecard_return_view = "history" if view == "history" else "overview"
	selected_card = card
	view = "scorecard"
	refresh()

func build_scorecard() -> void:
	var card: Dictionary = selected_card
	heading.text = "SCORECARD"
	var summary := panel(body)
	label(summary, str(card.course).to_upper(), 10, GOLD)
	label(summary, "%s  |  %d HOLES" % [str(card.date).substr(0, 10), int(card.target)], 8)
	label(summary, "%d STROKES  %s  |  %d PUTTS" % [int(card.strokes), signed_score(int(card.score)), int(card.putts)], 9)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	score_row(rows, ["HOLE", "PAR", "STK", "PUTT", "+/-"], true)
	for hole in card.holes:
		score_row(rows, [str(int(hole.hole)), str(int(hole.par)), str(int(hole.strokes)), str(int(hole.putts)), signed_score(int(hole.score))])
	score_row(rows, ["TOTAL", str(int(card.par)), str(int(card.strokes)), str(int(card.putts)), signed_score(int(card.score))], true)
	label(body, "BACK RETURNS TO YOUR ROUND HISTORY", 7, MUTED)

func score_row(parent: Node, values: Array, header: bool = false) -> void:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 24
	line.add_theme_constant_override("separation", 0)
	parent.add_child(line)
	for text in values:
		var item := label(line, str(text), 8, GOLD if header else Color.WHITE)
		item.custom_minimum_size.x = 62
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func show_lifetime() -> void:
	view = "lifetime"
	refresh()

func build_lifetime() -> void:
	heading.text = "LIFETIME"
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	var fields: Dictionary = {"handicap":"FORE! HANDICAP", "rounds":"COMPLETED ROUNDS", "rounds_9":"9-HOLE ROUNDS", "rounds_18":"18-HOLE ROUNDS", "best_9":"BEST 9-HOLE SCORE", "best_18":"BEST 18-HOLE SCORE", "holes":"COMPLETED HOLES", "strokes":"SCORED STROKES", "putts":"TOTAL PUTTS", "aces":"HOLES-IN-ONE", "albatrosses":"ALBATROSSES", "eagles":"EAGLES", "birdies":"BIRDIES", "pars":"PARS", "bogeys":"BOGEYS", "double_bogeys":"DOUBLE BOGEYS", "triple_bogeys":"TRIPLE BOGEYS", "water_penalties":"WATER PENALTIES", "out_of_bounds_penalties":"OUT OF BOUNDS", "best_par_streak":"BEST PAR STREAK", "best_birdie_streak":"BEST BIRDIE STREAK"}
	for key in fields:
		var content := panel(rows)
		var row := HBoxContainer.new()
		content.add_child(row)
		label(row, fields[key], 9).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value: Variant = store.data.get(key) if key in ["best_9", "best_18", "handicap"] else store.data.counts.get(key, 0)
		var text: String = format_handicap(value) if key == "handicap" else ("--" if value == null else str(int(value)))
		label(row, text, 10, GOLD)
	label(body, "LIFETIME HOLES SAVE AS YOU PLAY.", 7, MUTED)

func go_back() -> void:
	if view == "scorecard":
		view = scorecard_return_view
		refresh()
	elif view != "overview":
		view = "overview"
		refresh()
	else:
		get_tree().change_scene_to_file("res://main_menu.tscn")

func _stats_changed() -> void:
	call_deferred("refresh")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func add_round_button(parent: Node, card: Dictionary) -> Button:
	var date: String = str(card.date).substr(5, 5).replace("-", "/")
	var text: String = "%s  %dH  %d STK  %s\n%s" % [date, int(card.target), int(card.strokes), signed_score(int(card.score)), str(card.course).to_upper()]
	var entry := button(parent, text, show_scorecard.bind(card))
	entry.name = "Round_" + str(card.id)
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.add_theme_font_size_override("font_size", 8)
	entry.custom_minimum_size.y = 36
	return entry

func show_history() -> void:
	view = "history"
	refresh()

func build_history() -> void:
	heading.text = "HISTORY"
	label(body, "ALL SAVED ROUNDS / LATEST 10", 8, MUTED)
	var scroll := ScrollContainer.new()
	scroll.name = "HistoryScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 8)
	scroll.add_child(rows)
	var cards: Array = store.data.recent.duplicate()
	cards.reverse()
	for card in cards:
		add_round_button(rows, card)


# Presentation only: internal differentials remain signed scores relative to par.
func format_handicap(value: Variant) -> String:
	if value == null:
		return "--"
	var rounded: float = snappedf(float(value), 0.1)
	if is_zero_approx(rounded):
		return "0.0"
	return "+%.1f" % absf(rounded) if rounded < 0.0 else "%.1f" % rounded

func format_handicap_change(value: Variant) -> String:
	if value == null:
		return "CHANGE --"
	var rounded: float = snappedf(float(value), 0.1)
	if is_zero_approx(rounded):
		return "NO CHANGE"
	# A lower signed differential is better, including deeper into plus-handicap.
	return "%.1f %s" % [absf(rounded), "BETTER" if rounded < 0.0 else "WORSE"]


func play_back_sound() -> void:
	# Keep button-down feedback alive when its screen closes on release.
	var player := $BackButtonSound.duplicate() as AudioStreamPlayer
	if player.stream == null:
		player.free()
		return
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
