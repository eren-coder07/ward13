## Pickups: batteries, keys, fuse, collectible notes. Meshes/audio are assigned
## in pickup scene variants (battery_pickup.tscn etc.) via exports.
class_name Pickup
extends Area3D

enum Kind { BATTERY, KEY, FUSE, NOTE }

@export var kind: Kind = Kind.BATTERY
@export var key_flag: String = ""            # flag set for keys/fuse
@export var note_id: String = ""
@export var note_title: String = ""
@export var note_body: String = ""
@export var pickup_sound: AudioStream
@export var prompt_text: String = "E - Pick up"

var _collected: bool = false


func _ready() -> void:
		add_to_group("interactable")


func get_prompt() -> String:
		return prompt_text


func interact(player: Node) -> void:
		if _collected:
				return
		_collected = true
		if pickup_sound != null:
				var audio := AudioStreamPlayer3D.new()
				add_child(audio)
				audio.stream = pickup_sound
				audio.play()
				var timer := get_tree().create_timer(1.2)
				timer.timeout.connect(audio.queue_free)
		match kind:
				Kind.BATTERY:
						GameState.recharge_battery(50.0)
						GameState.show_subtitle("Battery +50%", 1.8)
				Kind.KEY, Kind.FUSE:
						GameState.set_flag(key_flag)
						GameState.show_subtitle("Picked up: %s" % _display_name(), 2.4)
				Kind.NOTE:
						GameState.add_note(note_id)
						var hud := get_tree().get_first_node_in_group("hud")
						if hud != null and hud.has_method("open_note"):
								hud.call("open_note", note_title, note_body)
		# Remove the pickup shortly after (lets the sound finish).
		set_deferred("monitoring", false)
		for child in get_children():
				if child is CollisionShape3D:
						(child as CollisionShape3D).set_deferred("disabled", true)
				elif child is MeshInstance3D:
						(child as MeshInstance3D).visible = false
		var t := get_tree().create_timer(1.3)
		t.timeout.connect(queue_free)


func _display_name() -> String:
		match kind:
				Kind.KEY:
						return key_flag.replace("_", " ")
				Kind.FUSE:
						return "Fuse"
				_:
						return "Item"
