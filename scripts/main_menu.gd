## Main menu: New Game / Continue / Settings / Credits / Quit.
## Ambient drone + subtle VHS static keep the found-footage mood.
class_name MainMenu
extends Control

@export var settings_panel: Control
@export var version_label: Label

var _settings_open: bool = false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Mobile: touch-friendly menu (buttons/labels enlarged, column widened,
	# title bumped, hint line describes touch controls).
	if UiMobile.is_mobile():
		UiMobile.widen($Buttons)
		UiMobile.enlarge_controls(self)
		$Title.add_theme_font_size_override("font_size", 140)
		$Hint.text = "LEFT STICK move - RUN sprint - DUCK crouch - ACT interact - NV night vision - MENU pause"
	if version_label != null:
		var version := str(ProjectSettings.get_setting("application/config/version", "1.0"))
		version_label.text = "v%s  -  build %s" % [version, OS.get_name()]
	$Buttons/NewGame.pressed.connect(_on_new_game)
	$Buttons/Continue.pressed.connect(_on_continue)
	$Buttons/Settings.pressed.connect(_on_settings)
	$Buttons/Credits.pressed.connect(_on_credits)
	$Buttons/Quit.pressed.connect(_on_quit)
	$Buttons/Continue.disabled = not SaveSystem.has_save()
	if settings_panel != null:
		settings_panel.visible = false
	var version := str(ProjectSettings.get_setting("application/config/version", "1.0"))
	TelegramReporter.notify("WARD 13 v%s main menu loaded (%s)" % [version, OS.get_name()])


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
