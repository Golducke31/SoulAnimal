class_name TelegraphZona
extends Node2D

## Ground-anchored telegraph for the 2.5D sanctuary battlefield.
## Drawn with _draw() so it can be cancelled instantly (no awaits).

signal carga_completada(zona)

enum Tipo { OVALO, CARRIL, ABANICO, LINEA }

@export var achatamiento_y: float = 0.36

var tipo: Tipo = Tipo.OVALO
var duracion_carga: float = 0.65
var color_base: Color = Color(0.95, 0.66, 0.29, 1.0)
var mirando_izquierda: bool = true

var radio: float = 95.0
var largo: float = 340.0
var ancho: float = 72.0
var angulo_apertura: float = 0.72
var direccion: Vector2 = Vector2.LEFT

var _tiempo: float = 0.0
var _progreso: float = 0.0
var _activo: bool = false
var _cerrando: bool = false
var _aviso_flash: float = 0.0
var _overlay: Polygon2D


func iniciar_ovalo(pos_suelo: Vector2, p_radio: float, p_duracion: float, p_color: Color) -> void:
	tipo = Tipo.OVALO
	global_position = pos_suelo
	radio = p_radio
	duracion_carga = maxf(0.1, p_duracion)
	color_base = p_color
	_arrancar()


func iniciar_carril(pos_origen: Vector2, p_largo: float, p_ancho: float, p_izq: bool, p_duracion: float, p_color: Color) -> void:
	tipo = Tipo.CARRIL
	global_position = pos_origen
	largo = p_largo
	ancho = p_ancho
	mirando_izquierda = p_izq
	duracion_carga = maxf(0.1, p_duracion)
	color_base = p_color
	_arrancar()


func iniciar_abanico(pos_origen: Vector2, p_radio: float, p_apertura_rad: float, p_izq: bool, p_duracion: float, p_color: Color) -> void:
	tipo = Tipo.ABANICO
	global_position = pos_origen
	radio = p_radio
	angulo_apertura = p_apertura_rad
	mirando_izquierda = p_izq
	duracion_carga = maxf(0.1, p_duracion)
	color_base = p_color
	_arrancar()


func iniciar_linea(pos_origen: Vector2, p_dir: Vector2, p_largo: float, p_grosor: float, p_duracion: float, p_color: Color) -> void:
	tipo = Tipo.LINEA
	global_position = pos_origen
	direccion = p_dir.normalized() if p_dir.length() > 0.0 else Vector2.LEFT
	largo = p_largo
	ancho = p_grosor
	duracion_carga = maxf(0.1, p_duracion)
	color_base = p_color
	_arrancar()


func cancelar() -> void:
	if _cerrando:
		return
	_activo = false
	_cerrando = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.14)
	tw.tween_callback(queue_free)


func _arrancar() -> void:
	_overlay = Polygon2D.new()
	_overlay.color = Color(color_base.r, color_base.g, color_base.b, 0.42)
	add_child(_overlay)
	_actualizar_overlay()
	_tiempo = 0.0
	_progreso = 0.0
	_activo = true
	_cerrando = false
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.10)
	queue_redraw()


func _process(delta: float) -> void:
	if not _activo or _cerrando:
		return
	_tiempo += delta
	_progreso = clampf(_tiempo / duracion_carga, 0.0, 1.0)
	if _progreso >= 0.84:
		var t_flash := (_progreso - 0.84) / 0.16
		_aviso_flash = sin(t_flash * PI)
	else:
		_aviso_flash = 0.0
	_actualizar_overlay()
	queue_redraw()
	if _progreso >= 1.0:
		_activo = false
		_cerrando = true
		carga_completada.emit(self)
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.16)
		tw.tween_callback(queue_free)


func _actualizar_overlay() -> void:
	if _overlay == null:
		return
	var pts := PackedVector2Array()
	match tipo:
		Tipo.OVALO:
			for i in 32:
				var a := TAU * float(i) / 32.0
				pts.append(Vector2(cos(a) * radio, sin(a) * radio * achatamiento_y))
		Tipo.CARRIL:
			var x_base := -largo if mirando_izquierda else 0.0
			pts = PackedVector2Array([
				Vector2(x_base, -ancho * 0.5), Vector2(x_base + largo, -ancho * 0.5),
				Vector2(x_base + largo, ancho * 0.5), Vector2(x_base, ancho * 0.5),
			])
		Tipo.ABANICO:
			var centro := PI if mirando_izquierda else 0.0
			pts = _puntos_abanico(radio, centro - angulo_apertura * 0.5, centro + angulo_apertura * 0.5, 20)
		Tipo.LINEA:
			var fin := direccion * largo
			var perp := Vector2(-direccion.y, direccion.x) * (ancho * 0.5)
			pts = PackedVector2Array([perp, fin + perp, fin - perp, -perp])
	_overlay.polygon = pts
	_overlay.color = Color(color_base.r, color_base.g, color_base.b, 0.10 + 0.20 * _progreso + 0.14 * _aviso_flash)


func _draw() -> void:
	var col_borde := color_base.lerp(Color(1.0, 0.98, 0.92), _aviso_flash * 0.75)
	col_borde.a = 0.72 + 0.25 * _aviso_flash
	var col_fondo := Color(color_base.r, color_base.g, color_base.b, 0.13 + 0.08 * _aviso_flash)
	var col_relleno := color_base.lerp(Color.WHITE, _aviso_flash * 0.5)
	col_relleno.a = 0.22 + 0.26 * _progreso + 0.20 * _aviso_flash
	var col_tinta := Color(0.17, 0.12, 0.08, 0.55)
	match tipo:
		Tipo.OVALO:
			_dibujar_ovalo(col_tinta, col_borde, col_fondo, col_relleno)
		Tipo.CARRIL:
			_dibujar_carril(col_tinta, col_borde, col_fondo, col_relleno)
		Tipo.ABANICO:
			_dibujar_abanico(col_tinta, col_borde, col_fondo, col_relleno)
		Tipo.LINEA:
			_dibujar_linea(col_tinta, col_borde, col_fondo, col_relleno)


func _dibujar_ovalo(tinta: Color, borde: Color, fondo: Color, relleno: Color) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, achatamiento_y))
	draw_circle(Vector2.ZERO, radio, fondo)
	draw_circle(Vector2.ZERO, radio * maxf(0.03, _progreso), relleno)
	draw_arc(Vector2.ZERO, radio + 2.0, 0.0, TAU, 48, tinta, 4.5, true)
	draw_arc(Vector2.ZERO, radio, 0.0, TAU, 48, borde, 2.6, true)
	draw_arc(Vector2.ZERO, radio * 0.72, 0.0, TAU, 36, Color(borde.r, borde.g, borde.b, 0.42), 1.6, true)
	for i in 4:
		var ang := float(i) * (PI * 0.5)
		draw_line(Vector2.from_angle(ang) * (radio * 0.86), Vector2.from_angle(ang) * (radio * 1.04), borde, 2.2, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _dibujar_carril(tinta: Color, borde: Color, fondo: Color, relleno: Color) -> void:
	var dir_x := -1.0 if mirando_izquierda else 1.0
	var x_base := -largo if mirando_izquierda else 0.0
	var rect_total := Rect2(x_base, -ancho * 0.5, largo, ancho)
	draw_rect(rect_total, fondo, true)
	var largo_act := largo * _progreso
	var x_fill := -largo_act if mirando_izquierda else 0.0
	draw_rect(Rect2(x_fill, -ancho * 0.5, largo_act, ancho), relleno, true)
	draw_rect(rect_total, tinta, false, 4.5)
	draw_rect(rect_total, borde, false, 2.4)
	for i in 3:
		var t := fmod((float(i) / 3.0) + _progreso * 0.85, 1.0)
		var cx := dir_x * (largo * t)
		var col_ch := Color(borde.r, borde.g, borde.b, 0.45 + 0.35 * _aviso_flash)
		draw_polyline(PackedVector2Array([
			Vector2(cx - dir_x * 10.0, -ancho * 0.34),
			Vector2(cx + dir_x * 16.0, 0.0),
			Vector2(cx - dir_x * 10.0, ancho * 0.34),
		]), col_ch, 2.2, true)


func _dibujar_abanico(tinta: Color, borde: Color, fondo: Color, relleno: Color) -> void:
	var ang_centro := PI if mirando_izquierda else 0.0
	var medio := angulo_apertura * 0.5
	var pts_total := _puntos_abanico(radio, ang_centro - medio, ang_centro + medio, 20)
	var pts_fill := _puntos_abanico(radio * maxf(0.05, _progreso), ang_centro - medio, ang_centro + medio, 20)
	draw_colored_polygon(pts_total, fondo)
	draw_colored_polygon(pts_fill, relleno)
	var contorno := pts_total.duplicate()
	contorno.append(pts_total[0])
	draw_polyline(contorno, tinta, 4.5, true)
	draw_polyline(contorno, borde, 2.4, true)


func _dibujar_linea(tinta: Color, borde: Color, fondo: Color, relleno: Color) -> void:
	var fin := direccion * largo
	var perp := Vector2(-direccion.y, direccion.x) * (ancho * 0.5)
	draw_colored_polygon(PackedVector2Array([perp, fin + perp, fin - perp, -perp]), fondo)
	var fin_fill := direccion * (largo * _progreso)
	draw_colored_polygon(PackedVector2Array([perp * 0.72, fin_fill + perp * 0.72, fin_fill - perp * 0.72, -perp * 0.72]), relleno)
	draw_line(Vector2.ZERO, fin, tinta, 4.2, true)
	draw_line(Vector2.ZERO, fin, borde, 2.0, true)
	draw_line(perp, fin + perp, Color(borde.r, borde.g, borde.b, 0.45), 1.4, true)
	draw_line(-perp, fin - perp, Color(borde.r, borde.g, borde.b, 0.45), 1.4, true)


func _puntos_abanico(r: float, ang_ini: float, ang_fin: float, pasos: int) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in pasos + 1:
		var a := lerpf(ang_ini, ang_fin, float(i) / float(pasos))
		pts.append(Vector2(cos(a) * r, sin(a) * r * achatamiento_y))
	return pts
