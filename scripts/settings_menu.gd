## Settings panel: graphics quality, controls, audio, display.
## Every control applies its change LIVE (the game updates instantly);
## leaving the panel persists everything to user://settings.cfg.
class_name SettingsMenu
extends Control

const FPS_CAP_VALUES: Array[int] = [30, 60, 0]

@onready var quality_option: OptionButton = $VBox/Scroll/Inner/QualityRow/QualityOption
@onready var scale_slider: HSlider = $VBox/Scroll/Inner/ScaleRow/ScaleSlider
@onready var scale_value: Label = $VBox/Scroll/Inner/ScaleRow/ScaleValue
@onready var shadows_check: CheckButton = $VBox/Scroll/Inner/ShadowsCheck
@onready var glow_check: CheckButton = $VBox/Scroll/Inner/GlowCheck
@onready var fog_check: CheckButton = $VBox/Scroll/Inner/FogCheck
@onready var vhs_check: CheckButton = $VBox/Scroll/Inner/VhsCheck
@onready var fps_cap_option: OptionButton = $VBox/Scroll/Inner/FpsCapRow/FpsCapOption
@onready var show_fps_check: CheckButton = $VBox/Scroll/Inner/ShowFpsCheck
@onready var sens_slider: HSlider = $VBox/Scroll/Inner/SensRow/SensSlider
@onready var sens_value: Label = $VBox/Scroll/Inner/SensRow/SensValue
@onready var invert_y_check: CheckButton = $VBox/Scroll/Inner/InvertYCheck
@onready var master_slider: HSlider = $VBox/Scroll/Inner/MasterRow/MasterSlider
@onready var master_value: Label = $VBox/Scroll/Inner/MasterRow/MasterValue
@onready var music_slider: HSlider = $VBox/Scroll/Inner/MusicRow/MusicSlider
@onready var music_value: Label = $VBox/Scroll/Inner/MusicRow/MusicValue
@onready var sfx_slider: HSlider = $VBox/Scroll/Inner/SfxRow/SfxSlider
@onready var sfx_value: Label = $VBox/Scroll/Inner/SfxRow/SfxValue
@onready var fullscreen_check: CheckButton = $VBox/Scroll/Inner/FullscreenCheck
@onready var back_button: Button = $VBox/Back

var _updating: bool = false


func _ready() -> void:
        UiMobile.widen($VBox)
        UiMobile.enlarge_controls(self)
        # Fullscreen is meaningless on handhelds (always fullscreen).
        if OS.has_feature("mobile"):
                $VBox/Scroll/Inner/FullscreenCheck.visible = false
                $VBox/Scroll/Inner/SecDisplay.visible = false
        _build_options()
        _refresh_controls()
        _connect_signals()


func _build_options() -> void:
        if quality_option.item_count == 0:
                quality_option.add_item("LOW (BEST PERFORMANCE)")
                quality_option.add_item("MEDIUM")
                quality_option.add_item("HIGH (FULL EFFECTS)")
        if fps_cap_option.item_count == 0:
                fps_cap_option.add_item("30 FPS (SAVES BATTERY)")
                fps_cap_option.add_item("60 FPS")
                fps_cap_option.add_item("UNLIMITED")


## Pushes current GameState settings into every control (also used after a
## preset switch, which overwrites the graphics values).
func _refresh_controls() -> void:
        _updating = true
        quality_option.select(clampi(int(GameState.settings["quality"]), 0, 2))
        scale_slider.value = float(GameState.settings["render_scale"])
        scale_value.text = "%d%%" % roundi(float(GameState.settings["render_scale"]) * 100.0)
        shadows_check.button_pressed = bool(GameState.settings["shadows"])
        glow_check.button_pressed = bool(GameState.settings["glow"])
        fog_check.button_pressed = bool(GameState.settings["fog"])
        vhs_check.button_pressed = bool(GameState.settings["vhs"])
        _fps_cap_select(int(GameState.settings["fps_cap"]))
        show_fps_check.button_pressed = bool(GameState.settings["show_fps"])
        sens_slider.value = float(GameState.settings["sensitivity"])
        sens_value.text = "%.2f" % float(GameState.settings["sensitivity"])
        invert_y_check.button_pressed = bool(GameState.settings["invert_y"])
        master_slider.value = float(GameState.settings["master_db"])
        master_value.text = "%d dB" % roundi(float(GameState.settings["master_db"]))
        music_slider.value = float(GameState.settings["music_db"])
        music_value.text = "%d dB" % roundi(float(GameState.settings["music_db"]))
        sfx_slider.value = float(GameState.settings["sfx_db"])
        sfx_value.text = "%d dB" % roundi(float(GameState.settings["sfx_db"]))
        fullscreen_check.button_pressed = bool(GameState.settings["fullscreen"])
        _updating = false


func _fps_cap_select(cap: int) -> void:
        for i: int in FPS_CAP_VALUES.size():
                if FPS_CAP_VALUES[i] == cap:
                        fps_cap_option.select(i)
                        return
        fps_cap_option.select(0)


func _connect_signals() -> void:
        quality_option.item_selected.connect(_on_quality_selected)
        scale_slider.value_changed.connect(_on_scale_changed)
        shadows_check.toggled.connect(_on_shadows_toggled)
        glow_check.toggled.connect(_on_glow_toggled)
        fog_check.toggled.connect(_on_fog_toggled)
        vhs_check.toggled.connect(_on_vhs_toggled)
        fps_cap_option.item_selected.connect(_on_fps_cap_selected)
        show_fps_check.toggled.connect(_on_show_fps_toggled)
        sens_slider.value_changed.connect(_on_sens_changed)
        invert_y_check.toggled.connect(_on_invert_y_toggled)
        master_slider.value_changed.connect(_on_master_changed)
        music_slider.value_changed.connect(_on_music_changed)
        sfx_slider.value_changed.connect(_on_sfx_changed)
        fullscreen_check.toggled.connect(_on_fullscreen_toggled)
        back_button.pressed.connect(_on_back)


# ----- graphics -------------------------------------------------------------

func _on_quality_selected(idx: int) -> void:
        if _updating:
                return
        GameState.apply_preset(idx)
        _refresh_controls()


func _on_scale_changed(v: float) -> void:
        GameState.settings["render_scale"] = v
        scale_value.text = "%d%%" % roundi(v * 100.0)
        GameState.apply_quality_settings()


func _on_shadows_toggled(on: bool) -> void:
        GameState.settings["shadows"] = on
        GameState.apply_quality_settings()


func _on_glow_toggled(on: bool) -> void:
        GameState.settings["glow"] = on
        GameState.apply_quality_settings()


func _on_fog_toggled(on: bool) -> void:
        GameState.settings["fog"] = on
        GameState.apply_quality_settings()


func _on_vhs_toggled(on: bool) -> void:
        GameState.settings["vhs"] = on
        # HUD reacts through the quality_changed signal.
        GameState.apply_quality_settings()


func _on_fps_cap_selected(idx: int) -> void:
        GameState.settings["fps_cap"] = FPS_CAP_VALUES[idx]
        GameState.apply_quality_settings()


func _on_show_fps_toggled(on: bool) -> void:
        GameState.settings["show_fps"] = on
        GameState.apply_quality_settings()


# ----- controls -------------------------------------------------------------

func _on_sens_changed(v: float) -> void:
        GameState.settings["sensitivity"] = v
        sens_value.text = "%.2f" % v


func _on_invert_y_toggled(on: bool) -> void:
        GameState.settings["invert_y"] = on


# ----- audio ----------------------------------------------------------------

func _on_master_changed(v: float) -> void:
        GameState.settings["master_db"] = v
        master_value.text = "%d dB" % roundi(v)
        GameState.apply_audio_settings()


func _on_music_changed(v: float) -> void:
        GameState.settings["music_db"] = v
        music_value.text = "%d dB" % roundi(v)
        GameState.apply_audio_settings()


func _on_sfx_changed(v: float) -> void:
        GameState.settings["sfx_db"] = v
        sfx_value.text = "%d dB" % roundi(v)
        GameState.apply_audio_settings()


# ----- display --------------------------------------------------------------

func _on_fullscreen_toggled(on: bool) -> void:
        GameState.settings["fullscreen"] = on
        GameState.apply_display_settings()


func _on_back() -> void:
        GameState.save_settings()
        visible = false
