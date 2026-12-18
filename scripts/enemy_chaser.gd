## Scripted chaser for chase sequences: always knows where the player is while
## its chase window is active; faster than the stalker.
class_name EnemyChaser
extends EnemyStalker

@export var chase_window_active: bool = false
@export var scripted_speed: float = 6.25


func _ready() -> void:
	super()
	patrol_points.clear()


func _physics_process(delta: float) -> void:
	if not active:
		return
	_vision_accum += delta
	if _vision_accum >= 0.2:
		_vision_accum = 0.0
		_vision_tick()
	_update_threat()
	_repath_accum += delta
	if chase_window_active:
		state = State.CHASE
		_do_chase(delta)
	else:
		_do_state(delta)
	_apply_gravity_and_move(delta)
	_update_steps(delta)
	_update_breath()


func _do_chase(delta: float) -> void:
	chase_speed = scripted_speed
	super(delta)


func _can_see_player() -> bool:
	if chase_window_active:
		return true
	return super()


func start_chase_window() -> void:
	chase_window_active = true
	_start_chase()


func end_chase_window() -> void:
	chase_window_active = false
	state = State.IDLE
	GameState.set_chase(false)
