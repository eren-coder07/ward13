## Area / checkpoint / event trigger volume. Reacts to the player body.
class_name AreaTrigger
extends Area3D

enum Kind { AREA, CHECKPOINT, EVENT }

@export var kind: Kind = Kind.AREA
@export var area_id: String = "entrance"
@export var area_title: String = "Entrance Hall"
@export var event_name: String = ""

var _triggered_once: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return
	match kind:
		Kind.AREA:
			if GameState.current_area != area_id:
				GameState.set_area(area_id, area_title)
				var level := get_tree().get_first_node_in_group("level_flow") as Node
				if level != null and level.has_method("on_area_entered"):
					level.call("on_area_entered", area_id, area_title)
		Kind.CHECKPOINT:
			var level2 := get_tree().get_first_node_in_group("level_flow") as Node
			if level2 != null and level2.has_method("save_checkpoint"):
				level2.call("save_checkpoint")
		Kind.EVENT:
			if _triggered_once or event_name.is_empty():
				return
			_triggered_once = true
			var level3 := get_tree().get_first_node_in_group("level_flow") as Node
			if level3 != null and level3.has_method("on_event"):
				level3.call("on_event", event_name)
