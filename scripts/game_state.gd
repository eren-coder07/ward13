## Global game state for WARD 13: flags, objectives, notes, battery, settings.
## Autoload. Contains no asset paths - all resources are wired in scenes.
extends Node

signal objective_changed(text: String)
signal note_found(note_id: String, count: int, total: int)
signal battery_changed(pct: float)
signal nv_state_changed(on: bool)
signal area_changed(id: String, title: String)
signal flag_set(name: String)
signal noise_emitted(pos: Vector3, loudness: float)
signal chase_state(active: bool)
signal player_died
signal subtitle_requested(text: String, duration: float)
signal static_burst_requested(strength: float)
signal chase_started
signal chase_ended
signal quality_changed

## Scene routes (level flow only - never asset classes).
const SCENE_MAIN_LEVEL := "res://scenes/levels/main_level.tscn"
const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_DEATH := "res://scenes/ui/death_screen.tscn"
const SCENE_CREDITS := "res://scenes/ui/credits.tscn"

const NOTE_TOTAL := 5
const BATTERY_DRAIN_PER_SEC := 0.9

## Quality presets. 0 = LOW (mobile default), 1 = MEDIUM, 2 = HIGH.
const QUALITY_LOW := 0
const QUALITY_MEDIUM := 1
const QUALITY_HIGH := 2

var flags: Dictionary = {}
var notes: Array[String] = []
var battery: float = 100.0
var objective: String = ""
var current_area: String = ""
var play_seconds: float = 0.0
var deaths: int = 0
## Enemy proximity threat 0..1; updated by enemies each frame.
var threat: float = 0.0
## Checkpoint payload waiting to be applied by the level on load (Continue).
var pending_load: Dictionary = {}

## Settings persisted to user://settings.cfg. Graphics defaults are chosen
## per platform in _default_settings(): old devices get LOW quality.
var settings: Dictionary = {}


func _ready() -> void:
	settings = _default_settings()
	load_settings()


func _process(delta: float) -> void:
	if is_in_level() and not get_tree().paused:
		play_seconds += delta
	# Threat decays unless enemies keep refreshing it.
	threat = maxf(threat - delta * 0.6, 0.0)


func is_in_level() -> bool:
	return get_tree().current_scene != null \
			and get_tree().current_scene.scene_file_path == SCENE_MAIN_LEVEL


# ----- quality presets ------------------------------------------------------

## Per-preset graphics values. Toggles (show_fps, invert_y, audio) are
## independent of the preset and are never touched here.
func preset_values(preset: int) -> Dictionary:
	match preset:
		QUALITY_LOW:
			return {
				"render_scale": 0.55, "shadows": false, "glow": false,
				"fog": true, "vhs": true, "fps_cap": 30,
			}
		QUALITY_MEDIUM:
			return {
				"render_scale": 0.75, "shadows": true, "glow": false,
				"fog": true, "vhs": true, "fps_cap": 60,
			}
		_:
			return {
				"render_scale": 1.0, "shadows": true, "glow": true,
				"fog": true, "vhs": true, "fps_cap": 0,
			}


## Writes a preset into settings (without touching independent toggles).
func apply_preset(preset: int) -> void:
	settings["quality"] = clampi(preset, QUALITY_LOW, QUALITY_HIGH)
	var values := preset_values(settings["quality"])
	for key: String in values:
		settings[key] = values[key]
	apply_quality_settings()
	quality_changed.emit()


func is_mobile_device() -> bool:
	return OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--mobile-ui")


## True when the project renders through the GL compatibility renderer
## (Android export uses it). Compat has no SSAO and no volumetric fog.
func using_compat_renderer() -> bool:
	var method: String = str(ProjectSettings.get_setting(
			"rendering/renderer/rendering_method", "forward_plus"))
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		method = str(ProjectSettings.get_setting(
				"rendering/renderer/rendering_method.mobile", method))
	return method == "gl_compatibility"


## Applies every graphics setting live. Lights must join the "quality_light"
## group and WorldEnvironment nodes the "quality_env" group in their scenes.
func apply_quality_settings() -> void:
	var compat := using_compat_renderer()
	var shadows_on := bool(settings["shadows"])
	var glow_on := bool(settings["glow"]) and not compat
	var fog_on := bool(settings["fog"])
	var quality: int = int(settings["quality"])

	# 3D resolution scaling (bilinear). Supported in Godot 4.3 compat too.
	var viewport := get_viewport()
	if viewport != null:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = clampf(float(settings["render_scale"]), 0.3, 1.0)

	# FPS cap saves battery and avoids thermal throttling on old phones.
	Engine.max_fps = int(settings["fps_cap"])

	for node in get_tree().get_nodes_in_group("quality_light"):
		var light := node as Light3D
		if light != null:
			light.shadow_enabled = shadows_on and quality >= QUALITY_MEDIUM

	for node in get_tree().get_nodes_in_group("quality_env"):
		var world_env := node as WorldEnvironment
		if world_env == null or world_env.environment == null:
			continue
		var env := world_env.environment
		env.glow_enabled = glow_on
		env.volumetric_fog_enabled = fog_on and not compat
		env.ssao_enabled = env.ssao_enabled and not compat
		# Compat renderer has no volumetric fog: use cheap depth fog instead.
		env.fog_enabled = fog_on and compat

	quality_changed.emit()


# ----- core run state -------------------------------------------------------

## Wipes transient state for a fresh playthrough.
func new_run() -> void:
	flags.clear()
	notes.clear()
	battery = 100.0
	objective = ""
	current_area = ""
	play_seconds = 0.0
	deaths = 0
	pending_load = {}


func set_flag(name: String, value: bool = true) -> void:
	flags[name] = value
	if value:
		flag_set.emit(name)


func has_flag(name: String) -> bool:
	return flags.get(name, false)


func set_objective(text: String) -> void:
	objective = text
	objective_changed.emit(text)


func add_note(note_id: String) -> void:
	if note_id in notes:
		return
	notes.append(note_id)
	note_found.emit(note_id, notes.size(), NOTE_TOTAL)


func drain_battery(amount: float) -> void:
	battery = clampf(battery - amount, 0.0, 100.0)
	battery_changed.emit(battery)


func recharge_battery(amount: float) -> void:
	battery = clampf(battery + amount, 0.0, 100.0)
	battery_changed.emit(battery)


func emit_noise(pos: Vector3, loudness: float) -> void:
	noise_emitted.emit(pos, loudness)


func set_chase(active: bool) -> void:
	if active:
		chase_started.emit()
	else:
		chase_ended.emit()
	chase_state.emit(active)


func request_static_burst(strength: float) -> void:
	static_burst_requested.emit(strength)


func show_subtitle(text: String, duration: float = 3.0) -> void:
	subtitle_requested.emit(text, duration)


func set_area(id: String, title: String) -> void:
	if current_area == id:
		return
	current_area = id
	area_changed.emit(id, title)


func goto(scene_path: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(scene_path)


# ----- settings -------------------------------------------------------------

## Platform-aware defaults: phones ship with LOW quality so the game is
## playable out of the box; desktops get the full effect stack.
func _default_settings() -> Dictionary:
	if is_mobile_device():
		return {
			"master_db": 0.0, "music_db": -4.0, "sfx_db": 0.0,
			"sensitivity": 1.0, "invert_y": false, "fullscreen": false,
			"quality": QUALITY_LOW, "render_scale": 0.55,
			"shadows": false, "glow": false, "fog": true, "vhs": true,
			"fps_cap": 30, "show_fps": true,
		}
	return {
		"master_db": 0.0, "music_db": -4.0, "sfx_db": 0.0,
		"sensitivity": 1.0, "invert_y": false, "fullscreen": false,
		"quality": QUALITY_HIGH, "render_scale": 1.0,
		"shadows": true, "glow": true, "fog": true, "vhs": true,
		"fps_cap": 0, "show_fps": false,
	}


func apply_audio_settings() -> void:
	var buses: Dictionary = {
		"Master": settings["master_db"],
		"Music": settings["music_db"],
		"SFX": settings["sfx_db"],
	}
	for bus_name: String in buses:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			AudioServer.set_bus_volume_db(idx, buses[bus_name])


## Applies fullscreen (desktop only - Android is always fullscreen).
func apply_display_settings() -> void:
	if OS.has_feature("mobile"):
		return
	var on := bool(settings["fullscreen"])
	if on:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key: String in settings:
		cfg.set_value("settings", key, settings[key])
	var err := cfg.save("user://settings.cfg")
	if err != OK:
		push_warning("WARD13: could not save settings (%s)" % err)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") != OK:
		apply_audio_settings()
		apply_display_settings()
		apply_quality_settings()
		return
	# Merge saved keys over defaults so old saves gain the new graphics keys.
	for key: String in settings:
		settings[key] = cfg.get_value("settings", key, settings[key])
	apply_audio_settings()
	apply_display_settings()
	apply_quality_settings()
