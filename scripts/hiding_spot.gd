## Hiding spot (locker / under-bed / behind-door). Player enters with E,
## enemies can check the spot and drag the player out.
class_name HidingSpot
extends StaticBody3D

@export var kind: String = "locker"  # locker | bed | door
@export var door_pivot: Node3D       # optional swing door of a locker
@export var check_sound: AudioStream

@onready var audio: AudioStreamPlayer3D = $Audio

var occupied: bool = false


func _ready() -> void:
		add_to_group("hiding_spot")
		add_to_group("interactable")


func get_prompt() -> String:
		return "E - Leave" if occupied else "E - Hide (%s)" % kind


func interact(player: Node) -> void:
		if occupied:
				# Player leaving.
				occupied = false
				_set_collision(true)
				if player.has_method("exit_hiding"):
						player.call("exit_hiding")
		else:
				occupied = true
				_set_collision(false)
				_play_check()
				if player.has_method("enter_hiding"):
						player.call("enter_hiding", self)


## Enemy checks this spot; catches a hiding player.
func enemy_check(enemy: Node) -> void:
		_play_check()
		if occupied:
				var player := get_tree().get_first_node_in_group("player") as Player
				if player != null and player.current_hiding_spot == self:
						player.hidden = false
						occupied = false
						_set_collision(true)
						if enemy is EnemyStalker:
								GameState.show_subtitle("IT FOUND YOU.", 2.0)
								player.catch_player()


func _set_collision(on: bool) -> void:
		for child in get_children():
				if child is CollisionShape3D:
						(child as CollisionShape3D).set_deferred("disabled", not on)


func _play_check() -> void:
		if check_sound != null:
				audio.stream = check_sound
				audio.play()
		if door_pivot != null:
				var tween := create_tween()
				tween.tween_property(door_pivot, "rotation:y", deg_to_rad(65.0), 0.3)
				tween.tween_interval(0.9)
				tween.tween_property(door_pivot, "rotation:y", 0.0, 0.3)
