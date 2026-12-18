## Camcorder logic: night vision toggle, battery drain, IR light, lens flicker.
## Lives on the player Camera3D. Battery lives in GameState so it persists.
class_name Camcorder
extends Camera3D

@export var nv_light: SpotLight3D
@export var battery_drain_per_sec: float = 0.9
@export var flicker_min_interval: float = 4.0
@export var flicker_max_interval: float = 11.0

var nv_on: bool = false
var _flicker_timer: float = 6.0
var _flicker_active: float = 0.0
var _base_light_energy: float = 1.35


func _ready() -> void:
	if nv_light != null:
		nv_light.visible = false
		_base_light_energy = nv_light.light_energy


func toggle_night_vision() -> void:
	if nv_on:
		nv_on = false
	elif GameState.battery > 0.5:
		nv_on = true
		GameState.show_subtitle("NIGHT VISION ON", 1.6)
	if nv_light != null:
		nv_light.visible = nv_on
	GameState.nv_state_changed.emit(nv_on)


func _process(delta: float) -> void:
	if nv_on:
		GameState.drain_battery(battery_drain_per_sec * delta)
		if GameState.battery <= 0.0:
			nv_on = false
			if nv_light != null:
				nv_light.visible = false
			GameState.nv_state_changed.emit(false)
			GameState.show_subtitle("BATTERY DEAD", 2.2)
		_update_flicker(delta)


## Random lens flicker: brief light dips, stronger when battery is low.
func _update_flicker(delta: float) -> void:
	if nv_light == null:
		return
	if _flicker_active > 0.0:
		_flicker_active -= delta
		var low_factor: float = 0.55 if GameState.battery < 20.0 else 0.85
		nv_light.light_energy = _base_light_energy * low_factor * randf_range(0.75, 1.0)
		if _flicker_active <= 0.0:
			nv_light.light_energy = _base_light_energy
	else:
		_flicker_timer -= delta
		if _flicker_timer <= 0.0:
			_flicker_timer = randf_range(flicker_min_interval, flicker_max_interval)
			_flicker_active = randf_range(0.08, 0.3)
			# Faint static pop on the lens.
			GameState.request_static_burst(0.12)
