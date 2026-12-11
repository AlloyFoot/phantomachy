extends Control

const CARD_BG := Color("2a2a40")

var joined := [false, false, false, false]
var choice := [0, 1, 2, 3] 
var locked := [false, false, false, false]
var start_timer := -1.0

var fighter_cards := []
var fighter_tags := []
var slots := []
var status_label: Label
var settings_open := false
var settings_panel: PanelContainer
var settings_label: Label
var settings_row := 0


func _ready() -> void:
	Game.match_started = false
	for entry in Game.setup:
		var i: int = entry["player_number"] - 1
		joined[i] = true
		choice[i] = max(0, Game.FIGHTERS.find(entry["fighter"]))
	build_ui()
	refresh()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("ui_cancel"):
		settings_open = not settings_open
		settings_panel.visible = settings_open
		start_timer = -1.0
		if not settings_open:
			Game.save_settings()
	if settings_open:
		if Input.is_action_just_pressed("ui_up"):
			settings_row = wrapi(settings_row - 1, 0, 2)
		if Input.is_action_just_pressed("ui_down"):
			settings_row = wrapi(settings_row + 1, 0, 2)
		
		var dir := 0
		if Input.is_action_just_pressed("ui_left"):
			dir = -1
		if Input.is_action_just_pressed("ui_right"):
			dir = 1
		if dir != 0:
			if settings_row == 0:
				Game.stocks = clampi(Game.stocks + dir, 1, 9)
			else:
				Game.shake_index = clampi(Game.shake_index + dir, 0, Game.SHAKE_LEVELS.size() - 1)
		var mark := ["  ", "  "]
		mark[settings_row] = "> "
		settings_label.text = "SETTINGS\n\n%sLives:  < %d >\n%sScreen shake:  < %s >\n\nUp/Down choose  -  Left/Right change  -  Esc close" % [mark[0], Game.stocks, mark[1], Game.SHAKE_NAMES[Game.shake_index]]
		return
	
	for i in 4:
		var p := "p%d_" % (i + 1)
		if not joined[i]:
			for a in ["left", "right", "jump", "down"]:
				if Input.is_action_just_pressed(p + a):
					joined[i] = true
					refresh()
					break
			continue
		if locked[i]:
			if Input.is_action_just_pressed(p + "down"):
				locked[i] = false
				refresh()
		else:
			if Input.is_action_just_pressed(p + "left"):
				choice[i] = wrapi(choice[i] - 1, 0, Game.FIGHTERS.size())
				refresh()
			elif Input.is_action_just_pressed(p + "right"):
				choice[i] = wrapi(choice[i] + 1, 0, Game.FIGHTERS.size())
				refresh()
			elif Input.is_action_just_pressed(p + "shoot"):
				locked[i] = true
				refresh()
			elif Input.is_action_just_pressed(p + "down"):
				joined[i] = false
				refresh()
	
	if can_start():
		if start_timer < 0.0:
			start_timer = 3.0
		start_timer -= delta
		status_label.text = "Everyone's locked in! Starting in %d..." % ceili(start_timer)
		if start_timer <= 0.0:
			start_match()
	else:
		start_timer = -1.0


func joined_count() -> int:
	return joined.count(true)


func waiting_players() -> PackedStringArray:
	var list := PackedStringArray()
	for i in 4:
		if joined[i] and not locked[i]:
			list.append("P%d" % (i + 1))
	return list


func can_start() -> bool:
	return joined_count() >= 2 and waiting_players().is_empty()


func start_match() -> void:
	Game.setup.clear()
	for i in 4:
		if joined[i]:
			Game.setup.append({"player_number": i + 1, "fighter": Game.FIGHTERS[choice[i]]})
	get_tree().change_scene_to_file("res://scenes/stages/main.tscn")


func refresh() -> void:
	# Fighter cards: border in the colour of the first player hovering, plus "P1" tags
	for f in fighter_cards.size():
		var style := fighter_cards[f].get_theme_stylebox("panel") as StyleBoxFlat
		style.border_color = CARD_BG
		for old in fighter_tags[f].get_children():
			old.queue_free()
		var bordered := false
		for i in 4:
			if joined[i] and choice[i] == f:
				if not bordered:
					style.border_color = Game.PLAYER_COLORS[i]
					bordered = true
				var tag := make_label("P%d" % (i + 1), 16)
				tag.add_theme_color_override("font_color", Game.PLAYER_COLORS[i])
				fighter_tags[f].add_child(tag)

	# Player slot cards
	for i in 4:
		var s: Dictionary = slots[i]
		var k: Dictionary = Game.KEYS[i]
		if not joined[i]:
			s["header"].text = "P%d" % (i + 1)
			s["name"].text = "press %s to join" % k["name"]
			s["role"].text = ""
			s["hint"].text = ""
			s["legend"].text = ""
			s["card"].modulate.a = 0.5
		else:
			var f: FighterData = Game.FIGHTERS[choice[i]]
			s["header"].text = "P%d  %s" % [i + 1, k["name"]]
			s["name"].text = f.fighter_name
			s["role"].text = f.role
			if locked[i]:
				s["hint"].text = "LOCKED IN  -  %s to undo" % k["down"]
			else:
				s["hint"].text = "%s %s choose - %s lock in - %s leave" % [k["left"], k["right"], k["shoot"], k["down"]]
			s["legend"].text = "Jump %s   Shoot %s   Super %s" % [k["jump"], k["shoot"], k["super"]]
			s["card"].modulate.a = 1.0

	# Status line
	var waiting := waiting_players()
	if joined_count() < 2:
		status_label.text = "Need at least 2 players (%d joined)" % joined_count()
	elif not waiting.is_empty():
		status_label.text = "Waiting for %s to lock in" % ", ".join(waiting)


func build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1b1b2a")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	margin.add_child(col)
	col.add_child(make_label("Choose your fighters", 40))

	var fighter_row := HBoxContainer.new()
	fighter_row.alignment = BoxContainer.ALIGNMENT_CENTER
	fighter_row.add_theme_constant_override("separation", 12)
	col.add_child(fighter_row)
	for f in Game.FIGHTERS:
		var card := make_panel(CARD_BG)
		card.custom_minimum_size = Vector2(200, 110)
		fighter_row.add_child(card)
		var box := VBoxContainer.new()
		card.add_child(box)
		box.add_child(make_label(f.fighter_name, 26))
		box.add_child(make_label(f.role, 16))
		var tags := HBoxContainer.new()
		tags.alignment = BoxContainer.ALIGNMENT_CENTER
		tags.add_theme_constant_override("separation", 8)
		box.add_child(tags)
		fighter_cards.append(card)
		fighter_tags.append(tags)

	status_label = make_label("", 22)
	col.add_child(status_label)

	var slot_row := HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", 12)
	slot_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(slot_row)
	for i in 4:
		var card := make_panel(Color("23233a"))
		card.custom_minimum_size = Vector2(250, 0)
		slot_row.add_child(card)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		card.add_child(box)
		var tape := ColorRect.new()
		tape.color = Game.PLAYER_COLORS[i]
		tape.custom_minimum_size = Vector2(0, 10)
		box.add_child(tape)
		var slot := {
			"header": make_label("", 22),
			"name": make_label("", 30),
			"role": make_label("", 16),
			"hint": make_label("", 14),
			"legend": make_label("", 14),
		}
		for key in slot:
			box.add_child(slot[key])
		slot["header"].add_theme_color_override("font_color", Game.PLAYER_COLORS[i])
		slot["card"] = card
		slots.append(slot)

	col.add_child(make_label("Join: any of your direction keys  -  Left/Right: choose  -  Shoot: lock in  -  Down: back  -  Esc: settings", 14))

	settings_panel = make_panel(Color("101018"))
	add_child(settings_panel)
	settings_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	settings_label = make_label("", 26)
	settings_panel.add_child(settings_label)
	settings_panel.hide()


func make_label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	return l


func make_panel(bg_color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg_color
	s.border_color = bg_color
	s.set_border_width_all(4)
	s.set_corner_radius_all(8)
	s.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", s)
	return p
