## Swinging door: player opens/closes with E; locked doors need keys;
## enemies force doors open. Audio streams assigned in door.tscn.
class_name Door
extends StaticBody3D

@export var locked: bool = false
@export var key_required: String = ""   # GameState flag name that unlocks it
@export var opens_inward: bool = true
@export var open_angle_deg: float = 95.0

@onready var pivot: Node3D = $Pivot
@onready var audio: AudioStreamPlayer3D = $Audio

var open: bool = false
var _tween: Tween

@export var creak_streams: Array[AudioStream] = []
@export var close_stream: AudioStream
@export var locked_stream: AudioStream


func _ready() -> void:
		add_to_group("door")


func get_prompt() -> String:
		if locked and not is_unlocked():
				return "E - LOCKED"
		return "E - Close door" if open else "E - Open door"


func is_unlocked() -> bool:
		return key_required.is_empty() or GameState.has_flag(key_required)


func interact(_player: Node) -> void:
		if locked and not is_unlocked():
				if locked_stream != null:
						audio.stream = locked_stream
						audio.play()
				GameState.show_subtitle("Locked. There must be a key somewhere.", 2.2)
				return
		if locked and is_unlocked():
				locked = false
				GameState.show_subtitle("Unlocked.", 1.6)
		toggle()


func toggle() -> void:
		open = not open
		if open:
				_play_stream_random()
		else:
				if close_stream != null:
						audio.stream = close_stream
						audio.play()
		var target := open_angle_deg if open else 0.0
		target *= -1.0 if opens_inward else 1.0
		if _tween != null and _tween.is_valid():
				_tween.kill()
		_tween = create_tween()
		_tween.tween_property(pivot, "rotation:y", deg_to_rad(target), 0.55) \
						.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		# Emit noise so the enemy can hear doors.
		GameState.emit_noise(global_position, 7.0)


func _play_stream_random() -> void:
		if creak_streams.is_empty():
				return
		audio.stream = creak_streams[randi() % creak_streams.size()]
		audio.play()


func force_open() -> void:
		if open:
				return
		open = true
		_play_stream_random()
		if _tween != null and _tween.is_valid():
				_tween.kill()
		_tween = create_tween()
		var target := open_angle_deg * (-1.0 if opens_inward else 1.0)
		_tween.tween_property(pivot, "rotation:y", deg_to_rad(target), 0.4)
