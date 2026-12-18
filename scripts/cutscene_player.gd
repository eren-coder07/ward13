## Plays an AnimationPlayer-driven cutscene: swaps to the scene camera,
## freezes the player, supports skip-by-holding-E, keeps the REC HUD on.
## Caption Labels are animated inside the cutscene scene via value tracks.
class_name CutscenePlayer
extends Node3D

signal finished

@export var cutscene_name: String = "cutscene"
@export var anim_player_path: NodePath
@export var scene_cam_path: NodePath
@export var skippable: bool = true
## Times (seconds) at which a static burst is fired during playback.
@export var burst_times: Array[float] = []
@export var burst_strength: float = 0.45
## Optional background drone for this cutscene (stream assigned in scene).
@export var drone_stream: AudioStream
@export var drone_db: float = -6.0

@onready var anim_player: AnimationPlayer = get_node_or_null(anim_player_path) as AnimationPlayer
@onready var scene_cam: Camera3D = get_node_or_null(scene_cam_path) as Camera3D

var _playing: bool = false
var _skip_hold: float = 0.0
var _burst_idx: int = 0
var _anim_time: float = 0.0
var _drone: AudioStreamPlayer


func _ready() -> void:
	if drone_stream != null:
		_drone = AudioStreamPlayer.new()
		_drone.stream = drone_stream
		_drone.bus = "Music"
		_drone.volume_db = drone_db
		add_child(_drone)


func play_cutscene() -> void:
	if _playing:
		return
	_playing = true
	_burst_idx = 0
	_anim_time = 0.0
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		player.set_frozen(true)
	if scene_cam != null:
		scene_cam.current = true
	var camcorder := get_tree().get_first_node_in_group("camcorder") as Camera3D
	if camcorder != null:
		camcorder.current = false
	if _drone != null:
		_drone.play()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_skip_hint"):
		hud.call("show_skip_hint", skippable)
	TelegramReporter.screenshot_event("Cutscene started: %s" % cutscene_name)
	if anim_player != null:
		anim_player.play("cutscene")


func _process(delta: float) -> void:
	if not _playing:
		return
	_anim_time += delta
	if _burst_idx < burst_times.size() and _anim_time >= burst_times[_burst_idx]:
		_burst_idx += 1
		GameState.request_static_burst(burst_strength)
	if skippable:
		if Input.is_action_pressed("skip_hold"):
			_skip_hold += delta
			if _skip_hold >= 1.2:
				finish()
		else:
			_skip_hold = 0.0
	if anim_player != null and not anim_player.is_playing():
		finish()


func finish() -> void:
	if not _playing:
		return
	_playing = false
	if anim_player != null:
		anim_player.stop()
	if _drone != null:
		_drone.stop()
	if scene_cam != null:
		scene_cam.current = false
	var camcorder := get_tree().get_first_node_in_group("camcorder") as Camera3D
	if camcorder != null:
		camcorder.current = true
	var player := get_tree().get_first_node_in_group("player") as Player
	if player != null:
		player.set_frozen(false)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("show_skip_hint"):
		hud.call("show_skip_hint", false)
	finished.emit()
