## Death screen: SIGNAL LOST. Retry from checkpoint or back to menu.
class_name DeathScreen
extends Control

@export var static_player: AudioStreamPlayer

@onready var retry_button: Button = $VBox/Retry
@onready var menu_button: Button = $VBox/Menu


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UiMobile.widen($VBox)
	UiMobile.enlarge_controls($VBox)
	retry_button.pressed.connect(_on_retry)
	menu_button.pressed.connect(_on_menu)
	if static_player != null:
		static_player.play()


func _on_retry() -> void:
	var data := SaveSystem.load_checkpoint()
	if data.is_empty():
		GameState.new_run()
	else:
		GameState.pending_load = data
	GameState.goto(GameState.SCENE_MAIN_LEVEL)


func _on_menu() -> void:
	GameState.goto(GameState.SCENE_MAIN_MENU)
