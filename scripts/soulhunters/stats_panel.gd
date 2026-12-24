class_name SHStatsPanel
extends Control

## Panel provisional acuarela/pergamino para ver nivel, XP, stats derivados y
## repartir puntos libres. Pensado para sustituirse luego por arte pintado:
## solo lee SHCharacterBuild y emite peticiones de reparto / respec al juego.

signal spend_requested(attr: String)
signal respec_requested

var game: Node = null
var _level: Label
var _xp: Label
var _xp_bar: ProgressBar
var _points: Label
var _attr_labels: Dictionary = {}
var _attr_buttons: Dictionary = {}
var _derived: Label
var _weapon: Label
var _abilities: Label
var _st_progress: Label


func _ready() -> void:
	z_index = 100
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.08, 0.06, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 480)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.95, 0.89, 0.76, 0.97)
	sb.border_color = Color("4b382d")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	col.add_child(_label("Hoja de la Cazadora", 24, Color("4b382d")))
	_level = _label("", 18)
	col.add_child(_level)
	_xp = _label("", 14)
	col.add_child(_xp)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 12)
	_xp_bar.show_percentage = false
	col.add_child(_xp_bar)
	_points = _label("", 16, Color("b34a1e"))
	col.add_child(_points)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	col.add_child(grid)
	for attr: String in SHCharacterStats.ATTRS:
		var l := _label("", 16)
		_attr_labels[attr] = l
		grid.add_child(l)
		var b := Button.new()
		b.text = "+1"
		b.custom_minimum_size = Vector2(48, 28)
		b.pressed.connect(func() -> void: spend_requested.emit(attr))
		_attr_buttons[attr] = b
		grid.add_child(b)
		grid.add_child(Control.new())
	_derived = _label("", 14)
	_derived.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_derived)
	_weapon = _label("", 15, Color("7a4a22"))
	col.add_child(_weapon)
	_abilities = _label("", 14, Color("2e6b5e"))
	_abilities.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_abilities)
	_st_progress = _label("", 13, Color("7a4a22"))
	_st_progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_st_progress)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var respec := Button.new()
	respec.text = "Respec (pruebas)"
	respec.pressed.connect(func() -> void: respec_requested.emit())
	row.add_child(respec)
	var close := Button.new()
	close.text = "Cerrar (Tab/C)"
	close.pressed.connect(func() -> void: visible = false)
	row.add_child(close)


func _label(text: String, size: int = 16, color: Color = Color("4b382d")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func refresh() -> void:
	if game == null:
		return
	var build: SHCharacterBuild = game.get("build")
	if build == null:
		return
	var s := build.stats
	_level.text = "Nivel %d   ·   Puntos libres: %d" % [s.level, s.unspent_points]
	_xp.text = "XP %d / %d" % [int(s.current_xp), int(s.xp_to_next_level)]
	_xp_bar.max_value = s.xp_to_next_level
	_xp_bar.value = s.current_xp
	_points.text = "Reparte tus puntos (+1) o usa Respec." if s.unspent_points > 0 else "Sin puntos libres."
	for attr: String in SHCharacterStats.ATTRS:
		_attr_labels[attr].text = "%s  %d" % [attr.to_upper(), s.attr(attr)]
		_attr_buttons[attr].disabled = s.unspent_points <= 0
	var w := build.weapon_data()
	_derived.text = "Dano arma %.1f  ·  HP max %.0f  ·  Mitigacion %.0f%%\nVel. ataque x%.2f  ·  Vel. movimiento x%.2f  ·  Esquiva x%.2f\nCritico %.0f%% (x%.2f)  ·  Drop raro x%.2f  ·  Especial x%.2f" % [
		build.weapon_damage(w), build.max_hp(100.0), build.mitigation() * 100.0,
		build.attack_speed_mult(w), build.move_speed_mult(), build.dash_cd_mult(),
		build.crit_chance(w) * 100.0, build.crit_mult(), build.rare_drop_mult(), build.special_power(),
	]
	_weapon.text = "Arma: %s  (%s)" % [w.display_name, w.id]
	# Fase 3: 2 Abilities equipables, estado actual y combinaciones.
	var am: SHAbilityStateMachine = game.get("ability_machine")
	if am != null:
		var a_name := am.slot_a.display_name if am.slot_a != null else "—"
		var b_name := am.slot_b.display_name if am.slot_b != null else "—"
		var combos: Array[String] = []
		for c: Dictionary in am.available_combos():
			var ca: SHAbilityData = c.get("ability")
			if ca != null:
				combos.append(ca.display_name)
		var combo_txt := ", ".join(combos) if not combos.is_empty() else "ninguna"
		_abilities.text = "Abilities: A=%s · B=%s  |  Estado: %s  |  Combos: %s\nH+J ataque fuerte · F guardia · S+Espacio Salto Alto" % [
			a_name, b_name, am.current_state, combo_txt
		]
	# Fase 4: progreso de desbloqueo de ST y parcelas de Land Creation.
	var wd: SHWeaponData = game.get("current_weapon_data")
	var lm: SHLandManager = game.get("land_manager")
	if wd != null:
		var key := SHWeaponData.class_key(wd.weapon_class)
		var st_for_class := SHSTData.all().filter(func(s: SHSTData) -> bool: return s.weapon_class == wd.weapon_class)
		var st_line := "sin ST configurada"
		if not st_for_class.is_empty():
			var target: SHSTData = st_for_class[0]
			var have_w := SHState.weapon_xp(key)
			var have_a := SHState.ability_xp(target.req_ability_id)
			var learned := (SHState.data.get("unlocked_st", []) as Array).has(target.id)
			st_line = "%s %s · arma %d/%d · %s %d/%d" % [
				target.display_name, "(aprendida)" if learned else "",
				have_w, target.req_weapon_xp, target.req_ability_id, have_a, target.req_ability_xp,
			]
		var land_txt := "%d parcelas" % lm.plot_count() if lm != null else "—"
		_st_progress.text = "ST: %s\nTierras: %s" % [st_line, land_txt]