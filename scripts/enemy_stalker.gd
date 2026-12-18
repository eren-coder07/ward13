## Stalker enemy: patrols with NavigationAgent3D, hears noise, sees the player
## (much farther if night vision is on), chases, searches and checks hiding
## spots. States: PATROL, INVESTIGATE, CHASE, SEARCH, CHECK_SPOT.
class_name EnemyStalker
extends CharacterBody3D

enum State { IDLE, PATROL, INVESTIGATE, CHASE, SEARCH, CHECK_SPOT }

@export var patrol_points: Array[NodePath] = []
@export var patrol_speed: float = 2.1
@export var investigate_speed: float = 3.0
@export var chase_speed: float = 5.85
@export var vision_range_dark: float = 6.5
@export var vision_range_lit: float = 16.0
@export var vision_fov_deg: float = 105.0
@export var catch_distance: float = 1.2
@export var lose_sight_time: float = 3.5

@export var footstep_streams: Array[AudioStream] = []
@export var growl_streams: Array[AudioStream] = []
@export var breath_stream: AudioStream
@export var alert_stream: AudioStream

@onready var nav: NavigationAgent3D = $NavAgent
@onready var eyes: Node3D = $Eyes
@onready var step_player: AudioStreamPlayer3D = $StepPlayer
@onready var growl_player: AudioStreamPlayer3D = $GrowlPlayer
@onready var breath_player: AudioStreamPlayer3D = $BreathPlayer
@onready var door_ray: RayCast3D = $DoorRay

var state: State = State.IDLE
var active: bool = false
var _patrol_idx: int = 0
var _investigate_pos: Vector3
var _last_known: Vector3
var _lose_timer: float = 0.0
var _scan_timer: float = 0.0
var _spots_to_check: Array[Node3D] = []
var _current_spot: Node3D = null
var _vision_accum: float = 0.0
var _repath_accum: float = 0.0
var _step_accum: float = 0.0
var _scan_dir: float = 1.0
var _saw_player_once: bool = false


func _ready() -> void:
		add_to_group("enemy")
		GameState.noise_emitted.connect(_on_noise)
		if breath_stream != null:
				breath_player.stream = breath_stream
				breath_player.play()


## Called by LevelFlow once the navmesh is baked.
func start_ai() -> void:
		active = true
		state = State.PATROL


func stop_ai() -> void:
		active = false
		state = State.IDLE


func _on_noise(pos: Vector3, loudness: float) -> void:
		if not active:
				return
		if global_position.distance_to(pos) <= loudness * 2.2:
				if state == State.CHASE or state == State.CHECK_SPOT:
						return
				_investigate_pos = pos
				state = State.INVESTIGATE
				_play_growl(0.6)


func _physics_process(delta: float) -> void:
		if not active:
				return
		_vision_accum += delta
		if _vision_accum >= 0.2:
				_vision_accum = 0.0
				_vision_tick()
		_update_threat()
		_repath_accum += delta
		_do_state(delta)
		_apply_gravity_and_move(delta)
		_update_steps(delta)
		_update_breath()


func _do_state(delta: float) -> void:
		match state:
				State.PATROL:
						_do_patrol()
				State.INVESTIGATE:
						_do_investigate(delta)
				State.CHASE:
						_do_chase(delta)
				State.SEARCH:
						_do_search(delta)
				State.CHECK_SPOT:
						_do_check_spot(delta)
				State.IDLE:
						pass


func _do_patrol() -> void:
		if patrol_points.is_empty():
				return
		var target := _get_patrol_point(_patrol_idx)
		_nav_to(target, patrol_speed)
		if _reached(target):
				_patrol_idx = (_patrol_idx + 1) % patrol_points.size()


func _do_investigate(_delta: float) -> void:
		_nav_to(_investigate_pos, investigate_speed)
		if _reached(_investigate_pos):
				state = State.SEARCH
				_last_known = _investigate_pos
				_scan_timer = 2.6


func _do_chase(delta: float) -> void:
		var player := _get_player()
		if player == null:
				state = State.SEARCH
				return
		if _repath_accum >= 0.25:
				_repath_accum = 0.0
				_nav_to(player.global_position, chase_speed)
		# Catch.
		if global_position.distance_to(player.global_position) <= catch_distance:
				player.catch_player()
				return
		# Losing the player.
		if not _can_see_player():
				_lose_timer -= delta
				if _lose_timer <= 0.0:
						_last_known = player.global_position
						state = State.SEARCH
						_scan_timer = 3.2
						GameState.set_chase(false)
		else:
				_lose_timer = lose_sight_time


func _do_search(delta: float) -> void:
		if _nav_to(_last_known, investigate_speed) or _reached(_last_known):
				# Scan the area by rotating.
				_scan_timer -= delta
				rotate_y(_scan_dir * 1.5 * delta)
				if fmod(_scan_timer, 1.0) < delta:
						_scan_dir = -_scan_dir
				if _scan_timer <= 0.0:
						_spots_to_check = _nearby_hiding_spots()
						if _spots_to_check.is_empty():
								state = State.PATROL
						else:
								state = State.CHECK_SPOT
								_current_spot = null


func _do_check_spot(_delta: float) -> void:
		if _current_spot == null:
				if _spots_to_check.is_empty():
						state = State.PATROL
						return
				_current_spot = _spots_to_check.pop_front()
		_nav_to(_current_spot.global_position, investigate_speed)
		if _reached(_current_spot.global_position):
				var spot := _current_spot as Object
				if spot != null and spot.has_method("enemy_check"):
						spot.call("enemy_check", self)
				_current_spot = null




# ----- navigation helpers ---------------------------------------------------

func _nav_to(pos: Vector3, speed: float) -> bool:
		if _repath_accum >= 0.25 or nav.target_position.distance_to(pos) > 1.0:
				_repath_accum = 0.0
				nav.target_position = pos
		var next := nav.get_next_path_position()
		var dir := next - global_position
		dir.y = 0.0
		if dir.length() > 0.05:
				var wish := dir.normalized() * speed
				velocity.x = wish.x
				velocity.z = wish.z
				# Face movement direction.
				var look := Transform3D()
				look = look.looking_at(dir.normalized(), Vector3.UP)
				rotation.y = lerp_angle(rotation.y, look.basis.get_euler().y, 0.12)
		else:
				velocity.x = 0.0
				velocity.z = 0.0
		_open_blocked_door()
		return _reached(pos)


func _reached(pos: Vector3) -> bool:
		return Vector2(global_position.x - pos.x, global_position.z - pos.z).length() < 1.0


func _open_blocked_door() -> void:
		if door_ray.is_colliding():
				var col := door_ray.get_collider() as Object
				if col != null and col.is_in_group("door") and col.has_method("force_open"):
						col.call("force_open")


func _apply_gravity_and_move(delta: float) -> void:
		if not is_on_floor():
				velocity += get_gravity() * delta
		move_and_slide()


func _get_patrol_point(idx: int) -> Vector3:
		var np := patrol_points[idx % patrol_points.size()]
		var node := get_node_or_null(np) as Node3D
		return node.global_position if node != null else global_position


func _nearby_hiding_spots() -> Array[Node3D]:
		var found: Array[Node3D] = []
		for spot: Node3D in get_tree().get_nodes_in_group("hiding_spot"):
				if global_position.distance_to(spot.global_position) < 9.0:
						found.append(spot)
		return found


# ----- senses ---------------------------------------------------------------

func _vision_tick() -> void:
		if _can_see_player():
				var player := _get_player()
				if player != null:
						_last_known = player.global_position
						if state != State.CHASE:
								_start_chase()
						_lose_timer = lose_sight_time


func _start_chase() -> void:
		state = State.CHASE
		_repath_accum = 1.0
		_play_growl(1.0)
		GameState.set_chase(true)
		if not _saw_player_once:
				_saw_player_once = true
				GameState.set_flag("enemy_first_sight")
				TelegramReporter.screenshot_event("ENEMY FIRST SIGHT - the stalker has spotted the player")


func _can_see_player() -> bool:
		var player := _get_player()
		if player == null or player.hidden:
				return false
		var to_player := player.global_position - eyes.global_position
		var dist := to_player.length()
		var lit := _player_is_lit()
		var range_now := vision_range_lit if lit else vision_range_dark
		if dist > range_now:
				return false
		var angle := rad_to_deg(eyes.global_transform.basis.z.angle_to(-to_player))
		if angle > vision_fov_deg * 0.5 and dist > 1.6:
				return false
		# Line of sight.
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(
						eyes.global_position, player.global_position + Vector3.UP * 1.2)
		var excluded: Array[RID] = [get_rid()]
		query.exclude = excluded
		query.collision_mask = 1
		var hit := space.intersect_ray(query)
		if hit.is_empty():
				return true
		return false


func _player_is_lit() -> bool:
		# Night vision IR illumination makes the player visible from far away.
		var camcorder := get_tree().get_first_node_in_group("camcorder")
		if camcorder != null and "nv_on" in camcorder:
				return bool(camcorder.nv_on)
		return false


func _get_player() -> Player:
		return get_tree().get_first_node_in_group("player") as Player



# ----- audio & threat -------------------------------------------------------

func _update_threat() -> void:
		var player := _get_player()
		if player == null:
				GameState.threat = 0.0
				return
		var dist := global_position.distance_to(player.global_position)
		var t := 0.0
		match state:
				State.CHASE:
						t = clampf(1.1 - dist / 14.0, 0.0, 1.0)
				State.SEARCH, State.CHECK_SPOT:
						t = clampf(0.62 - dist / 12.0, 0.0, 0.6)
				State.INVESTIGATE:
						t = clampf(0.45 - dist / 10.0, 0.0, 0.45)
				_:
						t = clampf(0.5 - dist / 9.0, 0.0, 0.42)
		GameState.threat = maxf(GameState.threat, t)


func _update_steps(delta: float) -> void:
		var speed := Vector2(velocity.x, velocity.z).length()
		if speed < 0.5 or not is_on_floor():
				return
		_step_accum += speed * delta
		var stride := 1.6 if state == State.CHASE else 2.0
		if _step_accum >= stride:
				_step_accum = 0.0
				if footstep_streams.size() > 0:
						step_player.stream = footstep_streams[randi() % footstep_streams.size()]
						step_player.pitch_scale = randf_range(0.9, 1.05)
						step_player.play()


func _update_breath() -> void:
		var player := _get_player()
		if player == null:
				return
		var dist := global_position.distance_to(player.global_position)
		breath_player.volume_db = linear_to_db(clampf(1.0 - dist / 16.0, 0.05, 1.0) * 0.9)


func _play_growl(volume: float) -> void:
		if growl_streams.is_empty():
				return
		growl_player.stream = growl_streams[randi() % growl_streams.size()]
		growl_player.volume_db = linear_to_db(volume)
		growl_player.play()
