## Main menu: found-footage tape OSD. Animated VHS backdrop (menu_fx shader),
## chroma-bleed title with random flicker, blinking REC, styled buttons.
class_name MainMenu
extends Control

@export var settings_panel: Control
@export var version_label: Label

var _settings_open: bool = false
var _blink: float = 0.0
var _flicker_in: float = 1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var mode_label: Label = $TopBar/ModeLabel
@onready var title_label: Label = $TitleGroup/Title


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_rng.randomize()
	# Mobile: touch-friendly menu (buttons/labels enlarged, column widened,
	# hint line describes touch controls).
	if UiMobile.is_mobile():
		UiMobile.widen($Buttons)
		UiMobile.enlarge_controls(self)
		$Hint.text = "LEFT STICK move - RUN sprint - DUCK crouch - ACT interact - NV night vision - MENU pause"
	if version_label != null:
		var version := str(ProjectSettings.get_setting("application/config/version", "1.0"))
		version_label.text = "v%s  -  %s" % [version, OS.get_name()]
	$Buttons/NewGame.pressed.connect(_on_new_game)
	$Buttons/Continue.pressed.connect(_on_continue)
	$Buttons/Settings.pressed.connect(_on_settings)
	$Buttons/Credits.pressed.connect(_on_credits)
	$Buttons/Quit.pressed.connect(_on_quit)
	$Buttons/Continue.disabled = not SaveSystem.has_save()
	$Buttons/NewGame.grab_focus()
	if settings_panel != null:
		settings_panel.visible = false
	var version := str(ProjectSettings.get_setting("application/config/version", "1.0"))
	TelegramReporter.notify("WARD 13 v%s main menu loaded (%s)" % [version, OS.get_name()])


func _process(delta: float) -> void:
	# Blinking REC dot.
	_blink += delta
	mode_label.visible = fmod(_blink, 1.2) < 0.8
	# Random title luminance flicker, like a worn tape.
	_flicker_in -= delta
	if _flicker_in <= 0.0:
		_flicker_in = _rng.randf_range(0.7, 2.6)
		title_label.modulate.a = _rng.randf_range(0.72, 1.0)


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
