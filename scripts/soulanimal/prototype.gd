extends Control

const WORLD_WIDTH := 2600.0
const WALK_SPEED := 260.0
const GROUND_RATIO := 0.80

var _player_x := 180.0
var _touch_direction := 0.0
var _active := false
var _title_screen: Control
var _play_button: Button
var _hud: Control
var _hud_label: Label
var _return_button: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_interface()
	resized.connect(queue_redraw)
	queue_redraw()

func _process(delta: float) -> void:
	if not _active:
		return
	var axis := Input.get_axis("move_left", "move_right")
	if is_zero_approx(axis):
		axis = _touch_direction
	_player_x = clampf(_player_x + axis * WALK_SPEED * delta, 70.0, WORLD_WIDTH - 70.0)
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_direction = -1.0 if event.position.x < size.x * 0.5 else 1.0
		else:
			_touch_direction = 0.0
	elif event is InputEventScreenDrag:
		_touch_direction = -1.0 if event.position.x < size.x * 0.5 else 1.0
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and _active:
		_show_title()

func _build_interface() -> void:
	_title_screen = Control.new()
	_title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_title_screen)
	var title := Label.new()
	title.text = "SoulAnimal: Hunters"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color("fff3d5"))
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-360.0, size.y * 0.20)
	title.size = Vector2(720.0, 72.0)
	_title_screen.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "AVENTURA 2D · PROTOTIPO VISUAL"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color("d6c6b2"))
	subtitle.set_anchors_preset(Control.PRESET_CENTER_TOP)
	subtitle.position = Vector2(-280.0, size.y * 0.31)
	subtitle.size = Vector2(560.0, 32.0)
	_title_screen.add_child(subtitle)
	_play_button = Button.new()
	_play_button.text = "ENTRAR A LA ZONA DE PRUEBA"
	_play_button.custom_minimum_size = Vector2(300.0, 54.0)
	_play_button.set_anchors_preset(Control.PRESET_CENTER)
	_play_button.position = Vector2(-150.0, 60.0)
	_play_button.pressed.connect(_start_exploration)
	_title_screen.add_child(_play_button)
	var note := Label.new()
	note.text = "El arte y las reglas del mundo aún están por definir"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color("d6c6b2"))
	note.set_anchors_preset(Control.PRESET_CENTER)
	note.position = Vector2(-330.0, 130.0)
	note.size = Vector2(660.0, 30.0)
	_title_screen.add_child(note)
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.visible = false
	add_child(_hud)
	_hud_label = Label.new()
	_hud_label.text = "ZONA DE PRUEBA  ·  Mover: A/D o flechas  ·  Esc: menú"
	_hud_label.position = Vector2(24.0, 20.0)
	_hud_label.add_theme_font_size_override("font_size", 16)
	_hud_label.add_theme_color_override("font_color", Color("fff3d5"))
	_hud.add_child(_hud_label)
	_return_button = Button.new()
	_return_button.text = "MENÚ"
	_return_button.position = Vector2(24.0, 58.0)
	_return_button.pressed.connect(_show_title)
	_hud.add_child(_return_button)

func _start_exploration() -> void:
	_active = true
	_player_x = 180.0
	_title_screen.visible = false
	_hud.visible = true
	queue_redraw()

func _show_title() -> void:
	_active = false
	_touch_direction = 0.0
	_title_screen.visible = true
	_hud.visible = false
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var camera_x := 0.0
	if _active:
		camera_x = clampf(_player_x - w * 0.5, 0.0, maxf(0.0, WORLD_WIDTH - w))
	# Temporary code-painted layers stand in for the requested hand-painted art.
	draw_rect(Rect2(Vector2.ZERO, size), Color("788e9b"))
	draw_circle(Vector2(w * 0.78, h * 0.24), minf(w, h) * 0.075, Color("efc989", 0.82))
	_draw_hills(w, h, camera_x, 0.10, h * 0.53, Color("596d78"), 0.12)
	_draw_hills(w, h, camera_x, 0.28, h * 0.64, Color("425f5b"), 0.09)
	_draw_tree_line(w, h, camera_x, 0.55, Color("29483f"))
	_draw_hills(w, h, camera_x, 0.82, h * GROUND_RATIO, Color("32483a"), 0.055)
	draw_rect(Rect2(0, h * GROUND_RATIO, w, h * 0.20), Color("354632"))
	for i in range(14):
		var x := fposmod(float(i) * 135.0 - camera_x * 0.92, w + 135.0) - 60.0
		var y := h * GROUND_RATIO + 12.0 + float((i * 17) % 25)
		draw_line(Vector2(x, y), Vector2(x + 18.0, y - 4.0), Color("81915a"), 2.0)
	if _active:
		var px := _player_x - camera_x
		var ground := h * GROUND_RATIO
		# Temporary avatar silhouette; the final character identity is not decided.
		draw_circle(Vector2(px, ground - 4.0), 14.0, Color(0.05, 0.10, 0.12, 0.35))
		draw_colored_polygon(PackedVector2Array([Vector2(px - 12, ground - 70), Vector2(px - 17, ground - 37), Vector2(px - 9, ground - 14), Vector2(px + 11, ground - 14), Vector2(px + 18, ground - 39), Vector2(px + 10, ground - 70)]), Color("e4cda8"))
		draw_circle(Vector2(px, ground - 84), 13.0, Color("d4a879"))
		draw_line(Vector2(px - 8, ground - 16), Vector2(px - 12, ground - 2), Color("213b39"), 7.0)
		draw_line(Vector2(px + 8, ground - 16), Vector2(px + 13, ground - 2), Color("213b39"), 7.0)

func _draw_hills(w: float, h: float, camera_x: float, factor: float, base_y: float, color: Color, amplitude: float) -> void:
	var points := PackedVector2Array([Vector2(0.0, h)])
	var step := 80.0
	var phase := camera_x * factor
	var x := -step
	while x <= w + step:
		var world_x := x + phase
		var y := base_y + sin(world_x * 0.0041) * h * amplitude + cos(world_x * 0.0073) * h * amplitude * 0.45
		points.append(Vector2(x, y))
		x += step
	points.append(Vector2(w, h))
	draw_colored_polygon(points, color)

func _draw_tree_line(w: float, h: float, camera_x: float, factor: float, color: Color) -> void:
	for i in range(-2, 12):
		var x := fposmod(float(i) * 170.0 - camera_x * factor, w + 340.0) - 170.0
		var scale := 0.78 + float((i * 13) % 5) * 0.08
		draw_rect(Rect2(x - 8.0 * scale, h * 0.48, 16.0 * scale, h * 0.34), color.darkened(0.12))
		draw_circle(Vector2(x, h * 0.49), 46.0 * scale, color)
		draw_circle(Vector2(x - 29.0 * scale, h * 0.53), 32.0 * scale, color.lightened(0.07))
		draw_circle(Vector2(x + 28.0 * scale, h * 0.55), 33.0 * scale, color.darkened(0.06))
