## Main menu: New Game / Continue / Settings / Credits / Quit.
## Ambient drone + subtle VHS static keep the found-footage mood.
class_name MainMenu
extends Control

@export var settings_panel: Control
@export var version_label: Label

var _settings_open: bool = false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if version_label != null:
		version_label.text = "v1.0  -  build %s" % "dev"
	$Buttons/NewGame.pressed.connect(_on_new_game)
	$Buttons/Continue.pressed.connect(_on_continue)
	$Buttons/Settings.pressed.connect(_on_settings)
	$Buttons/Credits.pressed.connect(_on_credits)
	$Buttons/Quit.pressed.connect(_on_quit)
	$Buttons/Continue.disabled = not SaveSystem.has_save()
	if settings_panel != null:
		settings_panel.visible = false
	TelegramReporter.notify("WARD 13 main menu loaded (build dev)")


func _on_new_game() -> void:
	GameState.new_run()
	GameState.goto(GameState.SCENE_MAIN_LEVEL)


func _on_continue() -> void:
	var data := SaveSystem.load_checkpoint()
	if data.is_empty():
		GameState.new_run()
	GameState.pending_load = data
	GameState.goto(GameState.SCENE_MAIN_LEVEL)


func _on_settings() -> void:
	_settings_open = not _settings_open
	if settings_panel != null:
		settings_panel.visible = _settings_open


func _on_credits() -> void:
	GameState.goto(GameState.SCENE_CREDITS)


func _on_quit() -> void:
	get_tree().quit()
