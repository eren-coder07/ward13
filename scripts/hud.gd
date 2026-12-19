## Found-footage camcorder OSD: REC + timecode, W/T zoom bar, segmented
## battery, lens readout, locker slats, objective, subtitles, VHS control.
## Layout mirrors the reference frames: REC top-left, zoom bar top-center,
## battery + document counter top-right, HD/AUTO/F-stop bottom-left.
class_name HUD
extends CanvasLayer

@export var static_burst_streams: Array[AudioStream] = []
@export var heartbeat_slow: AudioStream
@export var heartbeat_fast: AudioStream
## Lite VHS shader used on LOW quality presets; wired in hud.tscn.
@export var vhs_shader_lite: Shader

@onready var vhs_rect: ColorRect = $VHSRect
@onready var rec_dot: ColorRect = $Overlay/RecDot
@onready var rec_label: Label = $Overlay/RecLabel
@onready var timecode_label: Label = $Overlay/TimecodeLabel
@onready var objective_label: Label = $Overlay/ObjectiveLabel
@onready var zoom_marker: ColorRect = $Overlay/ZoomBar/BarMarker
@onready var f_label: Label = $Overlay/LensStack/FLabel
@onready var battery_segs: Array[ColorRect] = [
        $Overlay/BatteryBox/Seg1, $Overlay/BatteryBox/Seg2, $Overlay/BatteryBox/Seg3,
        $Overlay/BatteryBox/Seg4, $Overlay/BatteryBox/Seg5,
]
@onready var doc_label: Label = $Overlay/DocCount
@onready var fps_label: Label = $Overlay/FPSLabel
@onready var slats: Control = $Overlay/Slats
@onready var prompt_label: Label = $Overlay/PromptLabel
@onready var skip_label: Label = $Overlay/SkipLabel
@onready var subtitle_label: Label = $Overlay/SubtitleLabel
@onready var note_panel: PanelContainer = $NotePanel
@onready var note_title: Label = $NotePanel/VBox/NoteTitle
@onready var note_body: RichTextLabel = $NotePanel/VBox/NoteBody
@onready var burst_player: AudioStreamPlayer = $BurstPlayer
@onready var heart_player: AudioStreamPlayer = $HeartPlayer

var _static_amount: float = 0.0
var _nv_amount: float = 0.0
var _chase_amount: float = 0.0
var _rec_blink: float = 0.0
var _bat_blink: float = 0.0
var _subtitle_left: float = 0.0
var _subtitle_texts: Array[String] = []
var _subtitle_times: Array[float] = []
var _nv_on: bool = false
var _chase_target: float = 0.0
var _note_open: bool = false
var _threat: float = 0.0
var _fps_accum: float = 0.0
var _bat_pct: float = 100.0
var _slat_kind: String = "locker"


func _ready() -> void:
        add_to_group("hud")
        note_panel.visible = false
        skip_label.visible = false
        slats.visible = false
        GameState.objective_changed.connect(_on_objective)
        GameState.subtitle_requested.connect(show_subtitle)
        GameState.static_burst_requested.connect(burst)
        GameState.battery_changed.connect(_on_battery)
        GameState.nv_state_changed.connect(_on_nv)
        GameState.note_found.connect(_on_note_found)
        GameState.quality_changed.connect(_apply_quality)
        GameState.chase_state.connect(func(active: bool) -> void:
                _chase_target = 1.0 if active else 0.0)
        _apply_quality()
        _on_battery(GameState.battery)
        _on_note_found("", GameState.notes.size(), GameState.NOTE_TOTAL)
        if GameState.objective.is_empty():
                _on_objective("")


## Live graphics application: VHS filter toggle + lite shader on LOW quality.
func _apply_quality() -> void:
        vhs_rect.visible = bool(GameState.settings["vhs"])
        fps_label.visible = bool(GameState.settings["show_fps"])
        var mat := vhs_rect.material as ShaderMaterial
        if mat != null and vhs_shader_lite != null:
                if int(GameState.settings["quality"]) == GameState.QUALITY_LOW:
                        mat.shader = vhs_shader_lite


func _process(delta: float) -> void:
        # REC dot blink; timecode runs like a tape counter with frame field.
        _rec_blink += delta
        var dot_on := fmod(_rec_blink, 1.0) < 0.62
        rec_dot.visible = dot_on
        rec_label.visible = dot_on
        var total: float = GameState.play_seconds
        @warning_ignore("integer_division")
        var hh: int = int(total) / 3600
        @warning_ignore("integer_division")
        var mm: int = (int(total) % 3600) / 60
        var ss: int = int(total) % 60
        var ff: int = int(fmod(total, 1.0) * 30.0)
        timecode_label.text = "%02d:%02d:%02d:%02d" % [hh, mm, ss, ff]

        # Zoom bar marker tracks the camcorder FOV pull (0 = W, 1 = T).
        var camcorder := get_tree().get_first_node_in_group("camcorder")
        if camcorder != null and "zoom_fraction" in camcorder:
                var frac: float = clampf(float(camcorder.zoom_fraction), 0.0, 1.0)
                zoom_marker.offset_left = 28.0 + frac * 121.0
                zoom_marker.offset_right = zoom_marker.offset_left + 5.0
        if camcorder != null and "aperture_text" in camcorder:
                f_label.text = str(camcorder.aperture_text)

        # Low battery: last segments blink red.
        if _bat_pct < 22.0:
                _bat_blink += delta
                var blink := fmod(_bat_blink, 0.7) < 0.35
                for i in range(battery_segs.size()):
                        var seg := battery_segs[i]
                        if seg.visible and _bat_pct < 22.0:
                                seg.color = Color(0.95, 0.14, 0.08, 0.95) if blink \
                                                else Color(0.5, 0.1, 0.08, 0.6)

        # Smooth shader params (only when the filter is shown).
        if vhs_rect.visible:
                var mat := vhs_rect.material as ShaderMaterial
                if mat != null:
                        _static_amount = lerpf(_static_amount, 0.0, delta * 2.4)
                        mat.set_shader_parameter("static_amount", clampf(_static_amount, 0.0, 1.0))
                        _nv_amount = lerpf(_nv_amount, 1.0 if _nv_on else 0.0, delta * 6.0)
                        mat.set_shader_parameter("nv_amount", _nv_amount)
                        _chase_amount = lerpf(_chase_amount, _chase_target, delta * 3.0)
                        mat.set_shader_parameter("chase_amount", _chase_amount)
        _update_heartbeat(delta)

        # FPS counter (toggle in settings - proves performance changes live).
        if fps_label.visible:
                _fps_accum += delta
                if _fps_accum >= 0.5:
                        _fps_accum = 0.0
                        fps_label.text = "%d FPS" % Engine.get_frames_per_second()

        # Subtitle timing.
        if _subtitle_left > 0.0:
                _subtitle_left -= delta
                if _subtitle_left <= 0.0:
                        _next_subtitle()

        # Note reader close.
        if _note_open and Input.is_action_just_pressed("interact"):
                close_note()


func _on_nv(on: bool) -> void:
        _nv_on = on


func _on_battery(pct: float) -> void:
        _bat_pct = pct
        var lit := int(ceil(clampf(pct, 0.0, 100.0) / 20.0))
        var low := pct < 22.0
        for i in range(battery_segs.size()):
                var seg := battery_segs[i]
                seg.visible = i < lit
                if not low:
                        seg.color = Color(0.93, 0.95, 0.93, 0.95)


func _on_objective(text: String) -> void:
        # Outlast-style terse objective line under the timecode.
        objective_label.text = ("+ " + text.to_upper()) if not text.is_empty() else ""
        objective_label.visible = not text.is_empty()


func _on_note_found(_id: String, count: int, total: int) -> void:
        doc_label.text = "%d/%d" % [count, total]


func show_subtitle(text: String, duration: float = 3.0) -> void:
        _subtitle_texts.append(text)
        _subtitle_times.append(duration)
        if _subtitle_left <= 0.0:
                _next_subtitle()


func _next_subtitle() -> void:
        if _subtitle_texts.is_empty():
                subtitle_label.text = ""
                return
        subtitle_label.text = _subtitle_texts.pop_front()
        _subtitle_left = _subtitle_times.pop_front()


func show_prompt(text: String) -> void:
        prompt_label.text = text


## Hiding view: locker shows horizontal slat bars, bed occludes top/bottom.
func set_hidden_state(on: bool, kind: String = "locker") -> void:
        slats.visible = on
        if on:
                _slat_kind = kind if kind != "" else "locker"
                var is_bed := _slat_kind.contains("bed")
                for i in range(1, 5):
                        var node := slats.get_node_or_null("Slat%d" % i) as ColorRect
                        if node != null:
                                node.visible = not is_bed
                var bed_top := slats.get_node_or_null("BedTop") as ColorRect
                var bed_bottom := slats.get_node_or_null("BedBottom") as ColorRect
                if bed_top != null:
                        bed_top.visible = is_bed
                if bed_bottom != null:
                        bed_bottom.visible = is_bed


func show_skip_hint(on: bool) -> void:
        skip_label.visible = on


func burst(strength: float) -> void:
        _static_amount = maxf(_static_amount, strength)
        if not burst_player.playing and static_burst_streams.size() > 0 \
                        and strength > 0.3:
                burst_player.stream = static_burst_streams[randi() % static_burst_streams.size()]
                burst_player.play()


## Death sequence: heavy static.
func death_static() -> void:
        _static_amount = 1.0
        burst(1.0)


func open_note(title: String, body: String) -> void:
        _note_open = true
        note_title.text = title
        note_body.text = body
        note_panel.visible = true


func close_note() -> void:
        _note_open = false
        note_panel.visible = false


func is_note_open() -> bool:
        return _note_open


func _update_heartbeat(_delta: float) -> void:
        # Heartbeat follows enemy threat level (set by enemies via GameState).
        _threat = GameState.threat
        var stream: AudioStream = null
        if _threat > 0.65:
                stream = heartbeat_fast
        elif _threat > 0.3:
                stream = heartbeat_slow
        if stream != null:
                if heart_player.stream != stream:
                        heart_player.stream = stream
                        heart_player.play()
                heart_player.volume_db = linear_to_db(0.35 + _threat * 0.5)
                heart_player.pitch_scale = 1.0 + (1.0 - _threat) * -0.12
        elif heart_player.playing:
                heart_player.stop()
