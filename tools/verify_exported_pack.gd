extends SceneTree

var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	_check(ProjectSettings.get_setting("application/config/name") == "SoulAnimal: Hunters", "identity")
	var i18n := root.get_node_or_null("I18n")
	_check(i18n != null and i18n.call("get_locale") == "es", "Spanish locale")
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "main scene")
	if packed != null:
		var game := packed.instantiate()
		game.size = Vector2(1280.0, 720.0)
		root.add_child(game)
		await process_frame
		_check(game.get("_title_screen") != null and bool((game.get("_title_screen") as Control).visible), "title screen boots")
		game.call("_start_exploration")
		var before := float(game.get("_player_x"))
		game.set("_touch_direction", 1.0)
		game.call("_process", 0.2)
		_check(float(game.get("_player_x")) > before, "lateral movement")
		game.queue_free()
		await process_frame
	if _failures.is_empty():
		print("[exported-pack] PASS: identity, locale, title and lateral movement")
		quit(0)
		return
	for failure: String in _failures:
		push_error("[exported-pack] " + failure)
	quit(1)

func _check(condition: bool, context: String) -> void:
	if not condition and context not in _failures:
		_failures.append(context)
