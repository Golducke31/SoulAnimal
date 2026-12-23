extends Node

var _failures: Array[String] = []
var _checks := 0

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(ProjectSettings.get_setting("application/config/name") == "SoulAnimal: Hunters", "el nombre de proyecto debe ser SoulAnimal: Hunters")
	_check(I18n.call("get_locale") == "es", "el idioma del juego debe ser español")
	_check(I18n.call("detect_locale", "en_US") == "es", "la detección automática de sistema no debe cambiar el idioma del juego")
	_check(I18n.call("text", "app.title") == "SoulAnimal: Hunters", "el catálogo español debe resolver el título")
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "la escena principal debe cargar")
	if packed != null:
		var game := packed.instantiate()
		game.size = Vector2(1280.0, 720.0)
		get_tree().root.add_child(game)
		await get_tree().process_frame
		_check(game.get("_title_screen") != null and bool((game.get("_title_screen") as Control).visible), "el menú debe mostrarse al iniciar")
		game.call("_start_exploration")
		_check(bool(game.get("_active")), "el botón de inicio debe entrar en la zona de prueba")
		_check(bool((game.get("_hud") as Control).visible), "el HUD aparece durante la exploración")
		var before := float(game.get("_player_x"))
		var touch := InputEventScreenTouch.new()
		touch.pressed = true
		touch.position = Vector2(1000.0, 400.0)
		game.call("_unhandled_input", touch)
		game.call("_process", 0.2)
		_check(float(game.get("_player_x")) > before, "un toque en la mitad derecha mueve al personaje hacia delante")
		touch.pressed = false
		game.call("_unhandled_input", touch)
		_check(is_zero_approx(float(game.get("_touch_direction"))), "al soltar la pantalla el movimiento táctil se detiene")
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		game.call("_unhandled_input", escape)
		_check(not bool(game.get("_active")) and bool((game.get("_title_screen") as Control).visible), "Escape vuelve al menú sin añadir una pausa de combate")
		game.queue_free()
		await get_tree().process_frame
	if _failures.is_empty():
		print("[soulanimal-tests] PASS: %d comprobaciones" % _checks)
		get_tree().quit(0)
		return
	for failure: String in _failures:
		push_error("[soulanimal-tests] " + failure)
	print("[soulanimal-tests] FAIL: %d fallos de %d comprobaciones" % [_failures.size(), _checks])
	get_tree().quit(1)

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
