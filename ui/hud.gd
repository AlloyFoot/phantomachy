extends CanvasLayer

var cards := []
var results_open := false
var results_choice := 0
var results_delay := 0.0
var option_labels := []

func setup(players: Array) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -150
	row.offset_bottom = -10
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	for p in players:
		var color: Color = Game.PLAYER_COLORS[p.player_number - 1]
		var panel := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0, 0, 0, 0.6)
		style.set_corner_radius_all(8)
		style.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", style)
		panel.custom_minimum_size = Vector2(170, 0)
		row.add_child(panel)
		
		var box := VBoxContainer.new()
		panel.add_child(box)
		var tape := ColorRect.new()
		tape.color = color
		tape.custom_minimum_size = Vector2(0, 6)
		box.add_child(tape)
		
		var top := HBoxContainer.new()
		box.add_child(top)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var anims: PackedStringArray = p.fighter.sprite_frames.get_animation_names()
		if anims.size() > 0:
			icon.texture = p.fighter.sprite_frames.get_frame_texture(anims[0], 0)
		top.add_child(icon)
		var name_label := make_label("P%d %s" % [p.player_number, p.fighter.fighter_name], 16)
		name_label.add_theme_color_override("font_color", color)
		top.add_child(name_label)
		
		var percent := make_label("0%", 36)
		box.add_child(percent)
		var weapon_line := make_label("", 14)
		weapon_line.add_theme_color_override("font_color", Color(0.75, 0.75, 0.75))
		box.add_child(weapon_line)
		
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.max_value = p.super_max
		bar.modulate = color
		box.add_child(bar)
		
		var dot_row := HBoxContainer.new()
		dot_row.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(dot_row)
		var dots := []
		for d in p.stocks:
			var dot := ColorRect.new()
			dot.color = color
			dot.custom_minimum_size = Vector2(10, 10)
			dot_row.add_child(dot)
			dots.append(dot)

		var arrow := make_arrow(p.player_number, color)
		cards.append({"player": p, "panel": panel, "percent": percent, "dots": dots, "weapon": weapon_line, "bar": bar, "color": color, "arrow": arrow})


func _process(delta: float) -> void:
	for c in cards:
		var p = c["player"]
		c["bar"].value = p.super_meter
		var full: bool = p.super_meter >= p.super_max
		c["bar"].modulate = Color.WHITE if full and Time.get_ticks_msec() / 150 % 2 == 0 else c["color"]
		c["percent"].text = "%d%%" % int(p.damage_percent)
		var heat := clampf(p.damage_percent / 150.0, 0.0, 1.0)
		c["percent"].add_theme_color_override("font_color", Color.WHITE.lerp(Color("ff3030"), heat))
		if p.reload_timer > 0:
			c["weapon"].text = "RELOADING"
		elif p.weapon != null:
			c["weapon"].text = "%s %d" % [p.weapon.weapon_name, p.ammo]
		else:
			c["weapon"].text = ""
		for d in c["dots"].size():
			c["dots"][d].visible = d < p.stocks
		c["panel"].modulate.a = 0.35 if p.is_out else 1.0
		update_arrow(c["arrow"], p)
	if results_open:
		handle_results_input(delta)


# --- Off-screen arrows (like Smash's bubbles) ---
const ARROW_MARGIN := 40.0      # how far from the screen edge arrows sit
const ARROW_HUD_HEIGHT := 170.0 # keep arrows above the HUD cards
const ARROW_SIZE := 20.0        # triangle length in pixels
const ARROW_FAR := 800.0        # distance (px) at which the arrow is smallest
const ARROW_MIN_SCALE := 0.6


# Builds one arrow: a holder Node2D with an outline, a coloured triangle and a "P#" label.
func make_arrow(number: int, color: Color) -> Node2D:
	var holder := Node2D.new()
	holder.visible = false
	add_child(holder)
	# Triangle pointing right (+x). We rotate it later to face the player.
	var s := ARROW_SIZE
	var tri := PackedVector2Array([Vector2(s * 0.6, 0), Vector2(-s * 0.4, -s * 0.5), Vector2(-s * 0.4, s * 0.5)])
	var outline := Polygon2D.new()
	outline.name = "Outline"
	outline.polygon = tri
	outline.color = Color.BLACK
	outline.scale = Vector2(1.4, 1.4) # slightly bigger, so it shows as a dark border
	holder.add_child(outline)
	var fill := Polygon2D.new()
	fill.name = "Fill"
	fill.polygon = tri
	fill.color = color
	holder.add_child(fill)
	var label := make_label("P%d" % number, 14)
	label.name = "Tag"
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)
	label.size = Vector2(40, 20)
	holder.add_child(label)
	return holder


# Shows the arrow at the screen edge if the player is off-screen, hides it otherwise.
func update_arrow(arrow: Node2D, p) -> void:
	if p.is_out or not p.visible:
		arrow.visible = false
		return
	var screen := get_viewport().get_visible_rect().size
	var pos: Vector2 = get_viewport().get_canvas_transform() * p.global_position
	var inside := Rect2(Vector2(ARROW_MARGIN, ARROW_MARGIN), screen - Vector2(ARROW_MARGIN, ARROW_MARGIN) * 2)
	if inside.has_point(pos):
		arrow.visible = false
		return
	arrow.visible = true
	# Clamp to the edge, staying above the HUD cards.
	var edge := Vector2(
		clampf(pos.x, ARROW_MARGIN, screen.x - ARROW_MARGIN),
		clampf(pos.y, ARROW_MARGIN, screen.y - ARROW_HUD_HEIGHT))
	arrow.position = edge
	# Point the triangle at the player (only the triangles rotate, so the label stays upright).
	var dir := (pos - edge).normalized()
	if dir == Vector2.ZERO:
		dir = (pos - screen / 2).normalized()
	arrow.get_node("Outline").rotation = dir.angle()
	arrow.get_node("Fill").rotation = dir.angle()
	# Shrink the arrow the farther away the player is.
	var t := clampf(pos.distance_to(edge) / ARROW_FAR, 0.0, 1.0)
	arrow.scale = Vector2.ONE * lerpf(1.0, ARROW_MIN_SCALE, t)
	# Put the label on the side away from the player (toward the screen).
	var tag: Label = arrow.get_node("Tag")
	tag.position = -dir * 26 - tag.size / 2


func run_countdown(fighter_count: int, stage_name: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var banner := make_label("%d fighters  /  %s" % [fighter_count, stage_name], 28)
	dim.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 20
	banner.offset_bottom = 60

	var big := make_label("", 120)
	big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dim.add_child(big)
	big.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for n in [3, 2, 1]:
		big.text = str(n)
		await get_tree().create_timer(0.8).timeout
	big.text = "FIGHT!"
	dim.color.a = 0.0
	Game.match_started = true
	await get_tree().create_timer(0.6).timeout
	dim.queue_free()


func show_results(winner) -> void:
	if results_open:
		return
	results_open = true
	option_labels.clear()
	Game.match_started = false
	results_delay = 1.0

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	dim.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title := make_label("Draw!", 64)
	if winner != null:
		title.text = "%s (P%d) wins!" % [winner.fighter.fighter_name, winner.player_number]
		title.add_theme_color_override("font_color", Game.PLAYER_COLORS[winner.player_number - 1])
	box.add_child(title)
	for t in ["Rematch", "Back to select"]:
		var l := make_label(t, 32)
		box.add_child(l)
		option_labels.append(l)
	box.add_child(make_label("Jump/Down: choose   -   Shoot or Enter: confirm", 18))
	update_results_highlight()


func handle_results_input(delta: float) -> void:
	results_delay -= delta
	if results_delay > 0.0:
		return
	for n in range(1, 5):
		if Input.is_action_just_pressed("p%d_jump" % n) or Input.is_action_just_pressed("p%d_down" % n):
			results_choice = 1 - results_choice
			update_results_highlight()
		if Input.is_action_just_pressed("p%d_shoot" % n):
			confirm_results()
			return
	if Input.is_action_just_pressed("ui_accept"):
		confirm_results()


func update_results_highlight() -> void:
	for i in option_labels.size():
		var selected := i == results_choice
		option_labels[i].modulate = Color.WHITE if selected else Color(1, 1, 1, 0.4)
		option_labels[i].text = ("> %s <" if selected else "%s") % ["Rematch", "Back to select"][i]


func confirm_results() -> void:
	if results_choice == 0:
		get_tree().reload_current_scene()
	else:
		get_tree().change_scene_to_file("res://ui/character_select.tscn")


func make_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	return l


var banner_slots: Array[int] = []

func show_super_banner(p) -> void:
	var col: Color = Game.PLAYER_COLORS[p.player_number - 1]
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.6)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8)
	style.border_color = col
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	icon.custom_minimum_size = Vector2(48, 48)
	icon.texture = p.fighter.sprite_frames.get_frame_texture("idle", 0)
	row.add_child(icon)
	var label := make_label(p.fighter.super_name, 26)
	label.add_theme_color_override("font_color", col)
	row.add_child(label)
	add_child(panel)
	var slot := 0
	while slot in banner_slots:
		slot += 1
	banner_slots.append(slot)
	var w := 300.0
	var screen_w := get_viewport().get_visible_rect().size.x
	var on_left: bool = (get_viewport().get_canvas_transform() * p.global_position).x < screen_w / 2
	var off_x := -w if on_left else screen_w
	var in_x := 20.0 if on_left else screen_w - w - 20
	panel.custom_minimum_size.x = w
	panel.position = Vector2(off_x, 20 + slot * 80)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tw.tween_property(panel, "position:x", in_x, 0.15)
	tw.tween_interval(0.5)
	tw.tween_property(panel, "position:x", off_x, 0.2)
	tw.tween_callback(func(): banner_slots.erase(slot))
	tw.tween_callback(panel.queue_free)
	
