## Pause menu (Esc): resume, settings, quit to menu. Tree is paused while open.
class_name PauseMenu
extends CanvasLayer

@export var settings_panel: Control

var _open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiMobile.widen($Panel)
	UiMobile.enlarge_controls($Panel)
	$Panel/VBox/Resume.pressed.connect(toggle)
	$Panel/VBox/Settings.pressed.connect(_on_settings)
	$Panel/VBox/Quit.pressed.connect(_on_quit)
	visible = false
	if settings_panel != null:
		settings_panel.visible = false
		settings_panel.process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _note_open():
		toggle()


func _note_open() -> bool:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("is_note_open"):
		return bool(hud.call("is_note_open"))
	return false


func toggle() -> void:
	_open = not _open
	visible = _open
	get_tree().paused = _open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _open else Input.MOUSE_MODE_CAPTURED


func _on_settings() -> void:
	if settings_panel != null:
		settings_panel.visible = not settings_panel.visible


func _on_quit() -> void:
	GameState.save_settings()
	get_tree().paused = false
	GameState.goto(GameState.SCENE_MAIN_MENU)
