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

## Scene routes (level flow only - never asset classes).
const SCENE_MAIN_LEVEL := "res://scenes/levels/main_level.tscn"
const SCENE_MAIN_MENU := "res://scenes/ui/main_menu.tscn"
const SCENE_DEATH := "res://scenes/ui/death_screen.tscn"
const SCENE_CREDITS := "res://scenes/ui/credits.tscn"

const NOTE_TOTAL := 5
const BATTERY_DRAIN_PER_SEC := 0.9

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

## Settings persisted to user://settings.cfg.
var settings: Dictionary = {
		"master_db": 0.0,
		"music_db": -4.0,
		"sfx_db": 0.0,
		"sensitivity": 1.0,
		"fullscreen": false,
}


func _ready() -> void:
		load_settings()


func _process(delta: float) -> void:
		if is_in_level() and not get_tree().paused:
				play_seconds += delta
		# Threat decays unless enemies keep refreshing it.
		threat = maxf(threat - delta * 0.6, 0.0)


func is_in_level() -> bool:
		return get_tree().current_scene != null \
						and get_tree().current_scene.scene_file_path == SCENE_MAIN_LEVEL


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
				return
		for key: String in settings:
				settings[key] = cfg.get_value("settings", key, settings[key])
		apply_audio_settings()
