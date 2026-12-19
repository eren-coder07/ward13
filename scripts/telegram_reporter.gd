## In-game progress reporter: pushes screenshots and status text to Telegram.
## Autoload. Config comes from res://config/telegram.cfg (gitignored).
## Never blocks gameplay: uploads are queued and rate-limited; failures are
## logged as warnings only.
extends Node

const CFG_PATH := "res://config/telegram.cfg"
const RATE_LIMIT_SEC := 10.0
const PERIODIC_SEC := 60.0
const TELEGRAM_API := "https://api.telegram.org"

var enabled := true
var bot_token := ""
var chat_id := ""

var _queue: Array[Dictionary] = []
var _http: HTTPRequest
var _http_busy := false
var _last_send_ms: int = -100000
var _periodic_accum := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
                # Dev/CI helper: godot ... ++ --save-shots saves viewport PNGs to /tmp/shots
                # every few seconds (in addition to any Telegram uploads). Works without
                # Telegram config so headless visual checks never depend on secrets.
                if OS.get_cmdline_user_args().has("--save-shots"):
                                _start_local_shots()
                _load_config()
                if not enabled or bot_token.is_empty() or chat_id.is_empty():
                                enabled = false
                                push_warning("WARD13: TelegramReporter disabled (missing/garbled config).")
                                return
                _http = HTTPRequest.new()
                _http.timeout = 20.0
                add_child(_http)
                _rng.randomize()


func _start_local_shots() -> void:
                var timer := Timer.new()
                timer.wait_time = 4.0
                timer.timeout.connect(_save_local_shot)
                add_child(timer)
                timer.start()


func _save_local_shot() -> void:
                var vp := get_viewport()
                if vp == null:
                                return
                var img := vp.get_texture().get_image()
                if img == null or img.is_empty():
                                return
                DirAccess.make_dir_recursive_absolute("/tmp/shots")
                img.save_png("/tmp/shots/shot_%d.png" % Time.get_ticks_msec())


func _load_config() -> void:
                var cfg := ConfigFile.new()
                if cfg.load(CFG_PATH) != OK:
                                enabled = false
                                return
                bot_token = str(cfg.get_value("telegram", "bot_token", ""))
                chat_id = str(cfg.get_value("telegram", "chat_id", ""))
                enabled = bool(cfg.get_value("telegram", "enabled", true))


func _process(delta: float) -> void:
                if not enabled:
                                return
                _flush_queue()
                # Periodic gameplay screenshot (only while actually playing).
                if GameState.is_in_level() and not get_tree().paused:
                                _periodic_accum += delta
                                if _periodic_accum >= PERIODIC_SEC:
                                                _periodic_accum = 0.0
                                                var caption := "Gameplay: %s | t=%.0fs | bat %d%%" % [
                                                                GameState.current_area, GameState.play_seconds, int(GameState.battery)]
                                                enqueue_screenshot(caption)


func _unhandled_input(event: InputEvent) -> void:
                if not enabled:
                                return
                if event.is_action_pressed("screenshot_debug"):
                                enqueue_screenshot("Manual debug screenshot (F9)")


# ----- public API -----------------------------------------------------------

## Queue a plain status message.
func notify(text: String) -> void:
                if not enabled:
                                return
                _queue.append({"kind": "msg", "text": text})


## Capture the current viewport and queue the PNG for upload.
func enqueue_screenshot(caption: String) -> void:
                if not enabled or get_viewport() == null:
                                return
                var img := get_viewport().get_texture().get_image()
                if img == null or img.is_empty():
                                return
                if _is_black(img):
                                return  # headless / blank frames - do not spam the bot
                var png := img.save_png_to_buffer()
                if png.is_empty():
                                return
                _queue.append({"kind": "photo", "caption": caption, "png": png})


## Convenience used by level flow events (area entry, cutscenes, deaths...).
func screenshot_event(caption: String) -> void:
                notify_event_text_then_photo(caption)


## Screenshot plus an explanatory text line (used on milestones).
func notify_event_text_then_photo(caption: String) -> void:
                notify("[event] " + caption)
                enqueue_screenshot(caption)


# ----- internals ------------------------------------------------------------

## Cheap blank-frame detector: samples a grid of pixels.
func _is_black(img: Image) -> bool:
                var w := img.get_width()
                var h := img.get_height()
                if w < 8 or h < 8:
                                return true
                for y: int in range(0, h, max(1, h / 16)):
                                for x: int in range(0, w, max(1, w / 16)):
                                                var c := img.get_pixel(x, y)
                                                if c.r + c.g + c.b > 0.03:
                                                                return false
                return true


func _flush_queue() -> void:
                if _queue.is_empty() or _http_busy:
                                return
                var now := Time.get_ticks_msec()
                if now - _last_send_ms < RATE_LIMIT_SEC * 1000.0:
                                return
                var item: Dictionary = _queue.pop_front()
                _last_send_ms = now
                if item["kind"] == "msg":
                                _send_message(item["text"])
                else:
                                _send_photo(item["png"], item["caption"])


func _on_request_done(_result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
                _http_busy = false
                if _code >= 400:
                                push_warning("WARD13: telegram upload failed (HTTP %d)" % _code)


func _send_message(text: String) -> void:
                var url := "%s/bot%s/sendMessage" % [TELEGRAM_API, bot_token]
                var body := "chat_id=%s&text=%s" % [chat_id, text.uri_encode()]
                _http_busy = true
                _http.request_completed.connect(_on_request_done, CONNECT_ONE_SHOT)
                var err := _http.request(url, ["Content-Type: application/x-www-form-urlencoded"],
                                                HTTPClient.METHOD_POST, body)
                if err != OK:
                                _http_busy = false
                                push_warning("WARD13: telegram request error %d" % err)


func _send_photo(png: PackedByteArray, caption: String) -> void:
                var url := "%s/bot%s/sendPhoto" % [TELEGRAM_API, bot_token]
                var boundary := "ward13boundary%s%d" % [str(_rng.randi()), Time.get_ticks_usec()]
                var body := PackedByteArray()
                body.append_array(_part(boundary, "chat_id", chat_id))
                body.append_array(_part(boundary, "caption", caption))
                var photo_header := ("--%s\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"shot.png\"\r\n"
                                                + "Content-Type: image/png\r\n\r\n") % boundary
                body.append_array(photo_header.to_utf8_buffer())
                body.append_array(png)
                var terminator := "\r\n--%s--\r\n" % boundary
                body.append_array(terminator.to_utf8_buffer())
                _http_busy = true
                _http.request_completed.connect(_on_request_done, CONNECT_ONE_SHOT)
                var err := _http.request_raw(url, [
                                "Content-Type: multipart/form-data; boundary=%s" % boundary], HTTPClient.METHOD_POST, body)
                if err != OK:
                                _http_busy = false
                                push_warning("WARD13: telegram photo error %d" % err)


func _part(boundary: String, field: String, value: String) -> PackedByteArray:
                var text := "--%s\r\nContent-Disposition: form-data; name=\"%s\"\r\n\r\n%s\r\n" % [boundary, field, value]
                return text.to_utf8_buffer()
