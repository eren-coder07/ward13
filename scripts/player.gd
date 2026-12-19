## First-person player: walk/sprint/crouch/lean/vault, stamina, footsteps,
## interaction, hiding, noise emission. No weapons - run, hide and film.
## All sounds are assigned in player.tscn via exports.
class_name Player
extends CharacterBody3D

@export var walk_speed: float = 3.1
@export var sprint_speed: float = 5.7
@export var crouch_speed: float = 1.6
@export var acceleration: float = 11.0
@export var mouse_sensitivity: float = 1.0
@export var stamina_max: float = 100.0
@export var stamina_drain: float = 16.0
@export var stamina_regen: float = 11.0
@export var vault_check_distance: float = 1.1
@export var vault_max_height: float = 1.25

## Footstep sets per surface; filled in player.tscn.
@export var steps_stone: Array[AudioStream] = []
@export var steps_wood: Array[AudioStream] = []
@export var steps_gravel: Array[AudioStream] = []
@export var steps_dirt: Array[AudioStream] = []
@export var breathing_stream: AudioStream

@onready var head: Node3D = $Head
@onready var lean_pivot: Node3D = $Head/LeanPivot
@onready var camera: Camera3D = $Head/LeanPivot/Camera3D
@onready var interact_ray: RayCast3D = $Head/LeanPivot/Camera3D/InteractRay
@onready var floor_ray: RayCast3D = $FloorRay
@onready var vault_ray_low: RayCast3D = $VaultRayLow
@onready var vault_ray_high: RayCast3D = $VaultRayHigh
@onready var collider: CollisionShape3D = $Collider
@onready var step_player: AudioStreamPlayer3D = $StepPlayer
@onready var breath_player: AudioStreamPlayer = $BreathPlayer

var stamina: float = 100.0
var exhausted: bool = false
var crouching: bool = false
var hidden: bool = false
var frozen: bool = false
var vaulting: bool = false
var current_hiding_spot: Node3D = null

var _step_distance: float = 0.0
var _stamina_regen_delay: float = 0.0
var _capsule_standing: float = 1.8
var _capsule_crouched: float = 1.15
var _head_standing_y: float = 1.62
var _head_crouched_y: float = 0.95
var _lean_target: float = 0.0
var _noise_radius_step: float = 4.0


func _ready() -> void:
                add_to_group("player")
                stamina = stamina_max
                _apply_audio()
                # Capture the mouse for desktop look input. On mobile (touch) the cursor
                # stays visible so emulated mouse motion never double-rotates the camera.
                if not OS.has_feature("mobile"):
                                Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Look input from the touch look pad (mobile). Shares the mouse sensitivity
## pipeline so the settings slider affects touch the same way as mouse look.
func add_look_delta(touch_delta: Vector2) -> void:
                if frozen:
                                return
                var sens := 0.0022 * mouse_sensitivity * float(GameState.settings["sensitivity"])
                rotate_y(-touch_delta.x * sens)
                head.rotation.x = clampf(head.rotation.x + touch_delta.y * sens * _look_y_sign(),
                                                -1.45, 1.45)


func _look_y_sign() -> float:
        # Settings > INVERT LOOK flips vertical look for mouse, touch and pad.
        return 1.0 if bool(GameState.settings["invert_y"]) else -1.0


func _apply_audio() -> void:
                if breathing_stream != null:
                                breath_player.stream = breathing_stream


func _unhandled_input(event: InputEvent) -> void:
                if frozen:
                                return
                # Mouse look. Allowed while hidden too: you can peek around inside
                # a locker / under the bed, which is core to the hiding fantasy.
                if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
                                var motion := event as InputEventMouseMotion
                                var sens := 0.0022 * mouse_sensitivity * float(GameState.settings["sensitivity"])
                                rotate_y(-motion.relative.x * sens)
                                head.rotation.x = clampf(head.rotation.x + motion.relative.y * sens * _look_y_sign(),
                                                                -1.45, 1.45)
                # Interact / exit hiding (direct - the spot's collision is disabled
                # while occupied, so the interact ray cannot hit it).
                if event.is_action_pressed("interact"):
                                if hidden:
                                                _leave_hiding()
                                else:
                                                _try_interact()
                # Night vision toggle.
                if event.is_action_pressed("night_vision"):
                                var nv := get_node_or_null("Head/LeanPivot/Camera3D/Camcorder") as Node
                                if nv != null and nv.has_method("toggle_night_vision"):
                                                nv.toggle_night_vision()
                # Camcorder zoom toggle (Z / L1 / touch ZM).
                if event.is_action_pressed("zoom"):
                                var cam := get_node_or_null("Head/LeanPivot/Camera3D/Camcorder") as Node
                                if cam != null and cam.has_method("toggle_zoom"):
                                                cam.toggle_zoom()


func _physics_process(delta: float) -> void:
                # Gamepad right-stick look (works even while frozen? no - only when active).
                if not frozen and not hidden:
                                var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
                                if look.length() > 0.05:
                                                var sens := 2.6 * mouse_sensitivity * float(GameState.settings["sensitivity"])
                                                rotate_y(-look.x * sens * delta)
                                                head.rotation.x = clampf(head.rotation.x + look.y * sens * delta * _look_y_sign(),
                                                                                -1.45, 1.45)

                _update_stamina(delta)
                _update_crouch(delta)
                _update_lean(delta)

                if frozen or hidden:
                                velocity.x = move_toward(velocity.x, 0.0, acceleration * delta)
                                velocity.z = move_toward(velocity.z, 0.0, acceleration * delta)
                                if not is_on_floor():
                                                velocity += get_gravity() * delta
                                move_and_slide()
                                return

                var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
                var wish := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y))
                wish.y = 0.0
                wish = wish.normalized() * input_dir.length()

                var wants_sprint := Input.is_action_pressed("sprint") and wish.z < -0.1
                var sprinting := wants_sprint and not exhausted and not crouching
                var target_speed := sprint_speed
                if crouching:
                                target_speed = crouch_speed
                elif sprinting:
                                target_speed = sprint_speed
                else:
                                target_speed = walk_speed

                velocity.x = move_toward(velocity.x, wish.x * target_speed, acceleration * delta * target_speed)
                velocity.z = move_toward(velocity.z, wish.z * target_speed, acceleration * delta * target_speed)

                if not is_on_floor():
                                velocity += get_gravity() * delta
                else:
                                _try_vault(input_dir, sprinting)

                move_and_slide()
                _update_footsteps(delta, sprinting)


func _update_stamina(delta: float) -> void:
                var sprinting := Input.is_action_pressed("sprint") and velocity.length() > 4.0 \
                                                and not crouching and not exhausted
                if sprinting:
                                stamina = maxf(stamina - stamina_drain * delta, 0.0)
                                _stamina_regen_delay = 0.9
                                if stamina <= 0.0:
                                                exhausted = true
                else:
                                _stamina_regen_delay = maxf(_stamina_regen_delay - delta, 0.0)
                                if _stamina_regen_delay <= 0.0 and stamina < stamina_max:
                                                stamina = minf(stamina + stamina_regen * delta, stamina_max)
                if exhausted and stamina >= 25.0:
                                exhausted = false
                # Tired breathing volume.
                var breath_target := 1.0 - clampf((stamina - 15.0) / 45.0, 0.0, 1.0)
                if not breath_player.playing and breath_target > 0.0:
                                breath_player.play()
                breath_player.volume_db = linear_to_db(maxf(breath_target * 0.8, 0.001)) \
                                                if breath_target > 0.01 else -60.0


func _update_crouch(delta: float) -> void:
                var want := Input.is_action_pressed("crouch") and not hidden
                if want and not crouching:
                                crouching = true
                elif not want and crouching:
                                # Stand up only if there is headroom.
                                var space := get_world_3d().direct_space_state
                                var params := PhysicsShapeQueryParameters3D.new()
                                var test_capsule := CapsuleShape3D.new()
                                test_capsule.radius = 0.3
                                test_capsule.height = _capsule_standing
                                params.shape = test_capsule
                                params.transform = Transform3D(Basis(), global_position)
                                var excluded: Array[RID] = [get_rid()]
                                params.exclude = excluded
                                if space.intersect_shape(params, 1).is_empty():
                                                crouching = false
                var target_h := _capsule_crouched if crouching else _capsule_standing
                var capsule := collider.shape as CapsuleShape3D
                capsule.height = lerpf(capsule.height, target_h, delta * 10.0)
                var head_target := _head_crouched_y if crouching else _head_standing_y
                head.position.y = lerpf(head.position.y, head_target, delta * 10.0)


func _update_lean(delta: float) -> void:
                if Input.is_action_pressed("lean_left") and not hidden:
                                _lean_target = 1.0
                elif Input.is_action_pressed("lean_right") and not hidden:
                                _lean_target = -1.0
                else:
                                _lean_target = 0.0
                var target_angle := _lean_target * 0.21
                var target_offset := _lean_target * 0.38
                lean_pivot.rotation.z = lerpf(lean_pivot.rotation.z, -target_angle, delta * 8.0)
                lean_pivot.position.x = lerpf(lean_pivot.position.x, -target_offset, delta * 8.0)


func _try_vault(input_dir: Vector2, sprinting: bool) -> void:
                if input_dir.length() < 0.2 or vaulting:
                                return
                var fwd := -transform.basis.z
                vault_ray_low.position = Vector3(0, 0.55, 0)
                vault_ray_low.target_position = fwd * vault_check_distance
                vault_ray_high.position = Vector3(0, vault_max_height + 0.25, 0)
                vault_ray_high.target_position = fwd * vault_check_distance
                if vault_ray_low.is_colliding() and not vault_ray_high.is_colliding():
                                velocity.y = 4.3
                                var push := fwd * (5.2 if sprinting else 3.6)
                                velocity.x = push.x
                                velocity.z = push.z
                                vaulting = true
                                get_tree().create_timer(0.55).timeout.connect(func() -> void:
                                                vaulting = false)


func _update_footsteps(delta: float, sprinting: bool) -> void:
                if not is_on_floor() or vaulting:
                                return
                var speed := Vector2(velocity.x, velocity.z).length()
                if speed < 0.4:
                                return
                _step_distance += speed * delta
                var stride := 2.1 if sprinting else 1.75
                if crouching:
                                stride = 2.3
                if _step_distance >= stride:
                                _step_distance = 0.0
                                _play_step(sprinting)


func _play_step(sprinting: bool) -> void:
                var set_steps: Array[AudioStream] = _pick_step_set()
                if set_steps.is_empty():
                                return
                step_player.stream = set_steps[randi() % set_steps.size()]
                step_player.pitch_scale = randf_range(0.92, 1.08)
                step_player.play()
                # Noise for enemy hearing.
                var radius: float = 8.5 if sprinting else (4.0 if not crouching else 1.5)
                GameState.emit_noise(global_position, radius)


func _pick_step_set() -> Array[AudioStream]:
                var set_steps: Array[AudioStream] = steps_stone
                if floor_ray.is_colliding():
                                var col := floor_ray.get_collider() as Node
                                if col != null:
                                                if col.is_in_group("surface_wood"):
                                                                set_steps = steps_wood
                                                elif col.is_in_group("surface_gravel"):
                                                                set_steps = steps_gravel
                                                elif col.is_in_group("surface_dirt"):
                                                                set_steps = steps_dirt
                return set_steps


func _try_interact() -> void:
                if not interact_ray.is_colliding():
                                return
                var col := interact_ray.get_collider() as Object
                if col != null and col.has_method("interact"):
                                col.call("interact", self)


func _process(_delta: float) -> void:
                # Interaction prompt.
                if frozen or hidden:
                                return
                if interact_ray.is_colliding():
                                var col := interact_ray.get_collider() as Object
                                if col != null and col.has_method("get_prompt"):
                                                var hud := get_tree().get_first_node_in_group("hud")
                                                if hud != null and hud.has_method("show_prompt"):
                                                                hud.call("show_prompt", col.call("get_prompt"))
                                                return
                var hud2 := get_tree().get_first_node_in_group("hud")
                if hud2 != null and hud2.has_method("show_prompt"):
                                hud2.call("show_prompt", "")


# ----- hiding ---------------------------------------------------------------

func enter_hiding(spot: Node3D) -> void:
                if hidden:
                                return
                hidden = true
                current_hiding_spot = spot
                crouching = true
                var marker := spot.get_node_or_null("EnterMarker") as Node3D
                if marker != null:
                                global_position = marker.global_position
                rotation = spot.global_rotation
                # Face the open side (+Z of the spot: locker door / bed edge) so the
                # hiding view looks out at the room, like the reference frames.
                rotate_y(PI)
                head.rotation.x = 0.0
                GameState.show_subtitle("PRESS [ACT] TO LEAVE", 2.0)
                var hud := get_tree().get_first_node_in_group("hud")
                if hud != null and hud.has_method("set_hidden_state"):
                                hud.call("set_hidden_state", true, str(spot.get("kind")))


func _leave_hiding() -> void:
                # Route through the spot so it restores its own collision and occupancy.
                if current_hiding_spot != null:
                                current_hiding_spot.call("interact", self)
                else:
                                exit_hiding()


func exit_hiding() -> void:
                if not hidden:
                                return
                hidden = false
                current_hiding_spot = null
                crouching = false
                var hud := get_tree().get_first_node_in_group("hud")
                if hud != null and hud.has_method("set_hidden_state"):
                                hud.call("set_hidden_state", false, "")


# ----- death ----------------------------------------------------------------

func catch_player() -> void:
                if hidden or frozen:
                                return
                GameState.player_died.emit()


func set_frozen(value: bool) -> void:
                frozen = value
