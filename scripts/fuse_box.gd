## Fuse box: needs the fuse; when interacted with the fuse, raises "power_on"
## and calls the level flow hook that starts the mid-game scare sequence.
class_name FuseBox
extends StaticBody3D

@onready var audio: AudioStreamPlayer3D = $Audio

@export var fuse_stream: AudioStream
@export var empty_stream: AudioStream


func _ready() -> void:
		add_to_group("interactable")


func get_prompt() -> String:
		if GameState.has_flag("power_on"):
				return ""
		if GameState.has_flag("fuse"):
				return "E - Insert fuse"
		return "E - Fuse box (empty)"


func interact(_player: Node) -> void:
		if GameState.has_flag("power_on"):
				return
		if not GameState.has_flag("fuse"):
				if empty_stream != null:
						audio.stream = empty_stream
						audio.play()
				GameState.show_subtitle("The fuse slot is empty. Find a fuse.", 2.4)
				return
		GameState.set_flag("power_on")
		if fuse_stream != null:
				audio.stream = fuse_stream
				audio.play()
		GameState.show_subtitle("Power restored.", 2.0)
		var level := get_tree().get_first_node_in_group("level_flow") as Node
		if level != null and level.has_method("on_power_restored"):
				level.call("on_power_restored")
