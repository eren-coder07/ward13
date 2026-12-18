## Level orchestrator: navmesh baking, objectives, cutscene sequencing,
## enemy windows, checkpoints, death/ending flow, music layers.
class_name LevelFlow
extends Node3D

@export var nav_region_path: NodePath
@export var spawn_point_path: NodePath
@export var stalker_path: NodePath
@export var chaser_path: NodePath
@export var cut_intro_path: NodePath
@export var cut_reveal_path: NodePath
@export var cut_scare_path: NodePath
@export var cut_ending_path: NodePath
@export var cut_death_path: NodePath
@export var ambience_player_path: NodePath
@export var music_player_path: NodePath
@export var chase_player_path: NodePath

@onready var nav_region: NavigationRegion3D = get_node_or_null(nav_region_path) as NavigationRegion3D
@onready var spawn_point: Marker3D = get_node_or_null(spawn_point_path) as Marker3D
@onready var stalker: EnemyStalker = get_node_or_null(stalker_path) as EnemyStalker
@onready var chaser: EnemyChaser = get_node_or_null(chaser_path) as EnemyChaser
@onready var cut_intro: CutscenePlayer = get_node_or_null(cut_intro_path) as CutscenePlayer
@onready var cut_reveal: CutscenePlayer = get_node_or_null(cut_reveal_path) as CutscenePlayer
@onready var cut_scare: CutscenePlayer = get_node_or_null(cut_scare_path) as CutscenePlayer
@onready var cut_ending: CutscenePlayer = get_node_or_null(cut_ending_path) as CutscenePlayer
@onready var cut_death: CutscenePlayer = get_node_or_null(cut_death_path) as CutscenePlayer
@onready var ambience_player: AudioStreamPlayer = get_node_or_null(ambience_player_path) as AudioStreamPlayer
@onready var music_player: AudioStreamPlayer = get_node_or_null(music_player_path) as AudioStreamPlayer
@onready var chase_player: AudioStreamPlayer = get_node_or_null(chase_player_path) as AudioStreamPlayer

var _ended: bool = false
var _death_handled: bool = false


func _ready() -> void:
	add_to_group("level_flow")
	GameState.player_died.connect(_on_player_died)
	GameState.chase_state.connect(_on_chase_state)
	if ambience_player != null and not ambience_player.playing:
		ambience_player.play()
	if music_player != null and not music_player.playing:
		music_player.play()
	_bake_navmesh()
	_apply_pending_load()
	if cut_intro != null:
		cut_intro.finished.connect(_on_intro_finished)
		cut_intro.play_cutscene()
	else:
		_on_intro_finished()


func _bake_navmesh() -> void:
	if nav_region == null:
		_start_enemies()
		return
	nav_region.bake_finished.connect(_on_navmesh_baked, CONNECT_ONE_SHOT)
	nav_region.bake_navigation_mesh(true)


func _on_navmesh_baked() -> void:
	_start_enemies()


func _start_enemies() -> void:
	# Stalker stays dormant until the ward reveal (fresh runs) or resumes
	# immediately when loading a checkpoint past that point.
	if stalker != null and GameState.has_flag("ward_reveal_done"):
		stalker.start_ai()


func _apply_pending_load() -> void:
	if GameState.pending_load.is_empty():
		return
	var data := GameState.pending_load
	GameState.pending_load = {}
	GameState.flags = data.get("flags", {})
	for note_id: String in data.get("notes", []):
		GameState.notes.append(note_id)
	GameState.battery = data.get("battery", 100.0)
	GameState.play_seconds = data.get("play_seconds", 0.0)
	GameState.current_area = data.get("area", "")
	GameState.set_objective(data.get("objective", ""))
	if spawn_point != null and data.has("player_pos"):
		var player := get_tree().get_first_node_in_group("player") as Player
		if player != null:
			player.global_position = data["player_pos"]
	# Resume the scripted chase if the save sits after the power event.
	if GameState.has_flag("power_sequence_done") and not GameState.has_flag("gate_open"):
		call_deferred("_start_chase_sequence")


# ----- flow hooks -----------------------------------------------------------

func _on_intro_finished() -> void:
	GameState.set_objective("Find a way into the ward")
	GameState.show_subtitle("WARD 13. Abandoned since the incident.", 3.4)
	TelegramReporter.screenshot_event("Game started - entrance hall, intro cutscene done")
	save_checkpoint()


func on_area_entered(area_id: String, area_title: String) -> void:
	TelegramReporter.screenshot_event("New area: %s" % area_title)
	save_checkpoint()
	match area_id:
		"ward":
			_trigger_ward_reveal()
		"basement":
			GameState.show_subtitle("The basement. The fuse box is here somewhere.", 3.0)
		"courtyard":
			_end_chase_sequence()


func on_event(event_name: String) -> void:
	match event_name:
		"ward_reveal":
			_trigger_ward_reveal()
		"courtyard_entered":
			_end_chase_sequence()


func _trigger_ward_reveal() -> void:
	if GameState.has_flag("ward_reveal_done"):
		if stalker != null and not stalker.active:
			stalker.start_ai()
		return
	GameState.set_flag("ward_reveal_done")
	if cut_reveal != null:
		var on_reveal_done := func() -> void:
			if stalker != null:
				stalker.start_ai()
		cut_reveal.finished.connect(on_reveal_done, CONNECT_ONE_SHOT)
		cut_reveal.play_cutscene()
	elif stalker != null:
		stalker.start_ai()


func on_power_restored() -> void:
	if GameState.has_flag("power_sequence_done"):
		return
	GameState.set_flag("power_sequence_done")
	GameState.set_objective("ESCAPE - reach the courtyard gate")
	if cut_scare != null:
		cut_scare.finished.connect(_start_chase_sequence, CONNECT_ONE_SHOT)
		cut_scare.play_cutscene()
	else:
		_start_chase_sequence()


func _start_chase_sequence() -> void:
	if chaser != null:
		chaser.start_chase_window()
		GameState.show_subtitle("SOMETHING IS COMING. RUN.", 3.0)


func _end_chase_sequence() -> void:
	if chaser != null and chaser.chase_window_active:
		chaser.end_chase_window()
		chaser.visible = false
		GameState.show_subtitle("The gate is ahead. Get it open.", 2.6)


func on_gate_opened() -> void:
	if _ended:
		return
	_ended = true
	if cut_ending != null:
		cut_ending.finished.connect(_finish_game, CONNECT_ONE_SHOT)
		cut_ending.play_cutscene()
	else:
		_finish_game()


func _finish_game() -> void:
	GameState.set_flag("game_finished")
	SaveSystem.clear_save()
	TelegramReporter.screenshot_event("ENDING REACHED - playthrough complete")
	GameState.goto(GameState.SCENE_CREDITS)


func _on_player_died() -> void:
	if _death_handled or _ended:
		return
	_death_handled = true
	GameState.deaths += 1
	GameState.request_static_burst(1.0)
	TelegramReporter.screenshot_event("PLAYER DIED - death # %d" % GameState.deaths)
	if stalker != null:
		stalker.stop_ai()
	if chaser != null:
		chaser.stop_ai()
	if cut_death != null:
		cut_death.finished.connect(_goto_death_screen, CONNECT_ONE_SHOT)
		cut_death.play_cutscene()
	else:
		_goto_death_screen()


func _goto_death_screen() -> void:
	GameState.goto(GameState.SCENE_DEATH)


func _on_chase_state(active: bool) -> void:
	if chase_player == null:
		return
	var target_db: float = -7.0 if active else -60.0
	var tween := create_tween()
	tween.tween_property(chase_player, "volume_db", target_db, 1.4)


# ----- checkpoints ----------------------------------------------------------

func save_checkpoint() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var data := {
		"flags": GameState.flags.duplicate(),
		"notes": GameState.notes.duplicate(),
		"battery": GameState.battery,
		"objective": GameState.objective,
		"area": GameState.current_area,
		"play_seconds": GameState.play_seconds,
		"player_pos": player.global_position if player != null else Vector3.ZERO,
	}
	SaveSystem.save_checkpoint(data)
