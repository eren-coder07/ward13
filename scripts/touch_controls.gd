## Mobile touch controls: virtual joystick (left thumb), look pad (right thumb)
## and on-screen action buttons. Pure scene logic - all visuals are
## StyleBoxFlat panels, no texture assets.
## The layer drives the SAME input actions the desktop build uses
## (move_*, sprint, crouch, interact, night_vision, lean_*, pause, skip_hold),
## so gameplay code stays identical across platforms.
## Active only on mobile builds (or when force_visible is set for testing).
class_name TouchControls
extends CanvasLayer

## Multiplier applied to look-pad drag pixels before passing to the player.
@export var look_sensitivity: float = 1.1
## Joystick working radius in canvas pixels (base panel is radius * 2).
@export var joystick_radius: float = 180.0
## Debug flag: show the controls on desktop too.
@export var force_visible: bool = false

@onready var look_pad: Control = $LookPad
@onready var joystick_base: Panel = $JoystickBase
@onready var knob: Panel = $Knob
@onready var buttons_root: Control = $Buttons

var _joy_touch: int = -1
var _look_touch: int = -1
var _look_last: Vector2 = Vector2.ZERO
var _held_buttons: Dictionary = {}          # touch index -> button Panel
var _player: Player = null
var _button_list: Array[Panel] = []


func _ready() -> void:
		# Visible on mobile builds; "--touch-preview" (after ++ on the
		# command line) forces it on for desktop layout testing.
		visible = force_visible or OS.has_feature("mobile") \
				or OS.get_cmdline_user_args().has("--touch-preview")
		if not visible:
				return
		add_to_group("touch_controls")
		for child in buttons_root.get_children():
				if child is Panel:
						_button_list.append(child as Panel)
		_reset_knob()
		# Found-footage wording for touch users (desktop keeps "HOLD E").
		var hud := get_parent() as CanvasLayer
		if hud != null and hud.has_node("Overlay/SkipLabel"):
				var skip_label := hud.get_node("Overlay/SkipLabel") as Label
				skip_label.text = "HOLD SKIP TO FAST FORWARD"
		if hud != null and hud.has_node("NotePanel/VBox/Hint"):
				var hint := hud.get_node("NotePanel/VBox/Hint") as Label
				hint.text = "[ACT] close"


func _notification(what: int) -> void:
		# Never leak held actions into the pause menu or scene changes.
		if what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE:
				_release_all()


func _exit_tree() -> void:
		_release_all()


func _unhandled_input(event: InputEvent) -> void:
		if not visible:
				return
		var touch := event as InputEventScreenTouch
		if touch != null:
				if touch.pressed:
						_handle_touch_start(touch.index, touch.position)
				else:
						_handle_touch_end(touch.index)
				return
		var drag := event as InputEventScreenDrag
		if drag != null:
						if drag.index == _joy_touch:
								_update_joystick(drag.position)
						elif drag.index == _look_touch:
								_update_look(drag.position)


# ----- touch routing --------------------------------------------------------

func _handle_touch_start(index: int, pos: Vector2) -> void:
		# 1) Buttons win over the look pad (manual hit test, rects overlap).
		for btn in _button_list:
				if btn.get_global_rect().has_point(pos):
						_press_button(btn, index)
						return
		# 2) Joystick: only one controlling finger.
		var center := joystick_base.global_position + joystick_base.size * 0.5
		if _joy_touch == -1 and pos.distance_to(center) <= joystick_radius * 1.2:
				_joy_touch = index
				_update_joystick(pos)
				return
		# 3) Look pad (right side of the screen).
		if _look_touch == -1 and look_pad.get_global_rect().has_point(pos):
				_look_touch = index
				_look_last = pos


func _handle_touch_end(index: int) -> void:
		if index == _joy_touch:
				_joy_touch = -1
				_set_move_axis("move_forward", "move_back", 0.0)
				_set_move_axis("move_left", "move_right", 0.0)
				_reset_knob()
		elif index == _look_touch:
				_look_touch = -1
		elif _held_buttons.has(index):
						var btn := _held_buttons[index] as Panel
						_held_buttons.erase(index)
						_release_button(btn)


# ----- joystick -------------------------------------------------------------

func _update_joystick(pos: Vector2) -> void:
		var center := joystick_base.global_position + joystick_base.size * 0.5
		var v := (pos - center) / joystick_radius
		if v.length() > 1.0:
				v = v.normalized()
		_set_move_axis("move_left", "move_right", v.x)
		_set_move_axis("move_forward", "move_back", v.y)
		var half := knob.size * 0.5
		knob.position = center + v * (joystick_radius - half.x) - half


func _reset_knob() -> void:
		var center := joystick_base.global_position + joystick_base.size * 0.5
		knob.position = center - knob.size * 0.5


func _set_move_axis(neg_action: StringName, pos_action: StringName, value: float) -> void:
		if value > 0.08:
				Input.action_release(neg_action)
				Input.action_press(pos_action, clampf(value, 0.0, 1.0))
		elif value < -0.08:
				Input.action_release(pos_action)
				Input.action_press(neg_action, clampf(-value, 0.0, 1.0))
		else:
				Input.action_release(neg_action)
				Input.action_release(pos_action)


# ----- look pad -------------------------------------------------------------

func _update_look(pos: Vector2) -> void:
		var delta := pos - _look_last
		_look_last = pos
		if _player == null or not is_instance_valid(_player):
				_player = get_tree().get_first_node_in_group("player") as Player
		if _player != null:
				_player.add_look_delta(delta * look_sensitivity)


# ----- buttons --------------------------------------------------------------

func _press_button(btn: Panel, index: int) -> void:
		var action := btn.get_meta("action") as StringName
		var mode := btn.get_meta("mode") as String
		btn.modulate = Color(1.25, 1.25, 1.25)
		if mode == "hold":
				_held_buttons[index] = btn
				Input.action_press(action)
		else:
				# Tap: fire BOTH ways - a parsed event for consumers using
				# event.is_action_pressed() (interact, night vision, pause) and
				# a real action press for polling consumers like the note reader
				# (Input.is_action_just_pressed). Released shortly after.
				Input.action_press(action)
				var ev := InputEventAction.new()
				ev.action = action
				ev.pressed = true
				Input.parse_input_event(ev)
				get_tree().create_timer(0.15).timeout.connect(
								func() -> void: Input.action_release(action))


func _release_button(btn: Panel) -> void:
		btn.modulate = Color(1, 1, 1)
		var action := btn.get_meta("action") as StringName
		var mode := btn.get_meta("mode") as String
		if mode == "hold":
				Input.action_release(action)


func _release_all() -> void:
		_joy_touch = -1
		_look_touch = -1
		_set_move_axis("move_forward", "move_back", 0.0)
		_set_move_axis("move_left", "move_right", 0.0)
		for btn in _held_buttons.values():
				_release_button(btn as Panel)
		_held_buttons.clear()
