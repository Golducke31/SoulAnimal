class_name SHVictoryPanel
extends Control

## Panel narrativo de cierre tras purificar al Guardian y reclamar el cofre.

signal continue_pressed
signal retry_pressed

var _reward: Label


func _ready() -> void:
	z_index = 101
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.07, 0.05, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 300)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.95, 0.89, 0.76, 0.97)
	sb.border_color = Color("4b382d")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var title := Label.new()
	title.text = "Guardián Purificado"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("2e6b5e"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var body := Label.new()
	body.text = "El Ciervo Guardián se disuelve en luz y el claro respira de nuevo.\nLa salida Sur queda libre."
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color("4b382d"))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(body)
	_reward = Label.new()
	_reward.add_theme_font_size_override("font_size", 18)
	_reward.add_theme_color_override("font_color", Color("b34a1e"))
	_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_reward)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	var cont := Button.new()
	cont.text = "Continuar"
	cont.custom_minimum_size = Vector2(160, 40)
	cont.pressed.connect(func() -> void: continue_pressed.emit())
	row.add_child(cont)
	var retry := Button.new()
	retry.text = "Reintentar"
	retry.custom_minimum_size = Vector2(160, 40)
	retry.pressed.connect(func() -> void: retry_pressed.emit())
	row.add_child(retry)


func show_reward(reward_name: String) -> void:
	_reward.text = "Recompensa obtenida: %s" % reward_name
	visible = true