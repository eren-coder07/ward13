## Settings panel: volume sliders, mouse sensitivity, fullscreen toggle.
class_name SettingsMenu
extends Control

@onready var master_slider: HSlider = $VBox/MasterRow/MasterSlider
@onready var music_slider: HSlider = $VBox/MusicRow/MusicSlider
@onready var sfx_slider: HSlider = $VBox/SfxRow/SfxSlider
@onready var sens_slider: HSlider = $VBox/SensRow/SensSlider
@onready var fullscreen_check: CheckButton = $VBox/FullscreenCheck
@onready var back_button: Button = $VBox/Back


func _ready() -> void:
	UiMobile.widen($VBox)
	UiMobile.enlarge_controls($VBox)
	master_slider.value = GameState.settings["master_db"]
	music_slider.value = GameState.settings["music_db"]
	sfx_slider.value = GameState.settings["sfx_db"]
	sens_slider.value = GameState.settings["sensitivity"]
	fullscreen_check.button_pressed = GameState.settings["fullscreen"]

	master_slider.value_changed.connect(func(v: float) -> void:
		GameState.settings["master_db"] = v
		GameState.apply_audio_settings())
	music_slider.value_changed.connect(func(v: float) -> void:
		GameState.settings["music_db"] = v
		GameState.apply_audio_settings())
	sfx_slider.value_changed.connect(func(v: float) -> void:
		GameState.settings["sfx_db"] = v
		GameState.apply_audio_settings())
	sens_slider.value_changed.connect(func(v: float) -> void:
		GameState.settings["sensitivity"] = v)
	fullscreen_check.toggled.connect(func(on: bool) -> void:
		GameState.settings["fullscreen"] = on
		_apply_fullscreen(on))
	back_button.pressed.connect(_on_back)


func _apply_fullscreen(on: bool) -> void:
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _on_back() -> void:
	GameState.save_settings()
	visible = false
