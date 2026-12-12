extends CanvasLayer

const OPTIONS := ["Resume", "Restart", "Back to select"]

var is_open := false
var wants_open := false
var choice := 0
var backdrop: ColorRect
var option_labels: Array[Label] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	build_ui()
	backdrop.hide()


func _process(_delta: float) -> void:
	if not Game.match_started:
		if is_open:
			close()  # never leave the tree paused with no way out
		wants_open = false
		return
	if Input.is_action_just_pressed("ui_cancel"):
		if is_open:
			close()
			return
		wants_open = not wants_open
	if not is_open:
		if wants_open and not get_tree().paused:
			open()
		return
	if pressed_any("ui_up", "jump"):
		choice = wrapi(choice - 1, 0, OPTIONS.size())
		update_highlight()
	if pressed_any("ui_down", "down"):
		choice = wrapi(choice + 1, 0, OPTIONS.size())
		update_highlight()
	if Input.is_action_just_pressed("ui_accept"):
		confirm()


# True if the ui action or any player's p<N>_<player_action> was just pressed.
# One combined check, so a key bound to both (Up = ui_up and p2_jump) only counts once.
func pressed_any(ui_action: String, player_action: String) -> bool:
	if Input.is_action_just_pressed(ui_action):
		return true
	for n in range(1, 5):
		if Input.is_action_just_pressed("p%d_%s" % [n, player_action]):
			return true
	return false


func open() -> void:
	is_open = true
	wants_open = false
	choice = 0
	update_highlight()
	backdrop.show()
	get_tree().paused = true


func close() -> void:
	is_open = false
	backdrop.hide()
	get_tree().paused = false


func confirm() -> void:
	if choice == 0:
		close()
		return
	get_tree().paused = false
	Engine.time_scale = 1.0
	Game.match_started = false
	if choice == 1:
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file("res://ui/character_select.tscn")


func build_ui() -> void:
	backdrop = ColorRect.new()
	backdrop.color = Color(0, 0, 0, 0.6)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var panel := make_panel(Color("101018"))
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)
	
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(make_label("PAUSED", 48))
	for t in OPTIONS:
		var l := make_label(t, 32)
		box.add_child(l)
		option_labels.append(l)
	box.add_child(make_label("Jump/Down: choose - Enter: confirm - Esc: resume", 16))
	update_highlight()


func update_highlight() -> void:
	for i in option_labels.size():
		var selected := i == choice
		option_labels[i].modulate = Color.WHITE if selected else Color(1, 1, 1, 0.4)
		option_labels[i].text = ("> %s <" if selected else "%s") % OPTIONS[i]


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
