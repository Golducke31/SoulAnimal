extends Node

signal locale_changed(locale: String)

const CATALOG_PATHS := {"es": "res://localization/es.json"}
var _catalogs: Dictionary = {}
var _locale := "es"

func _ready() -> void:
	_catalogs["es"] = _load_catalog(CATALOG_PATHS["es"])
	_locale = "es"

static func detect_locale(_os_locale: String) -> String:
	return "es"

static func resolve_locale(_saved: String, _os_locale: String) -> String:
	return "es"

func _load_catalog(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("I18n: falta el catálogo " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}

func text(key: String, replacements: Dictionary = {}) -> String:
	var result := str(_catalogs.get("es", {}).get(key, key))
	for token: Variant in replacements:
		result = result.replace("{%s}" % str(token), str(replacements[token]))
	return result

func t(key: String, replacements: Dictionary = {}) -> String:
	return text(key, replacements)

func get_locale() -> String:
	return "es"

func set_locale(locale: String) -> void:
	if locale != "es":
		return
	_locale = "es"

func toggle_locale() -> void:
	return

func catalog_keys(locale: String) -> Array:
	return (_catalogs.get("es", {}) as Dictionary).keys() if locale == "es" else []
