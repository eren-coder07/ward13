## Final exit gate: needs gate key + restored power. Opens -> ending sequence.
class_name ExitGate
extends StaticBody3D

@export var open_sound: AudioStream

@onready var audio: AudioStreamPlayer3D = $Audio
@onready var panel: Node3D = $Panel

var opened: bool = false


func _ready() -> void:
	add_to_group("interactable")


func get_prompt() -> String:
	if opened:
		return ""
	if not GameState.has_flag("power_on"):
		return "E - Gate (no power)"
	if not GameState.has_flag("gate_key"):
		return "E - Gate (locked)"
	return "E - Unlock gate"


func interact(_player: Node) -> void:
	if opened:
		return
	if not GameState.has_flag("power_on"):
		GameState.show_subtitle("The gate motor is dead. Restore the power.", 2.4)
		return
	if not GameState.has_flag("gate_key"):
		GameState.show_subtitle("Heavy padlock. Needs the gate key.", 2.4)
		return
	opened = true
	GameState.set_flag("gate_open")
	if open_sound != null:
		audio.stream = open_sound
		audio.play()
	var tween := create_tween()
	tween.tween_property(panel, "position:y", panel.position.y + 2.6, 2.2) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var level := get_tree().get_first_node_in_group("level_flow") as Node
	if level != null and level.has_method("on_gate_opened"):
		level.call("on_gate_opened")
