## Credits + asset licensing summary. CC0 everywhere - no attribution owed,
## but credits are given anyway because it is the decent thing to do.
class_name Credits
extends Control

@onready var back_button: Button = $Back


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiMobile.enlarge_controls(self)
	back_button.pressed.connect(_on_back)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_on_back()


func _on_back() -> void:
	GameState.goto(GameState.SCENE_MAIN_MENU)
