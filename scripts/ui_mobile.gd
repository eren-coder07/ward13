## Shared mobile UI scaling helpers. Menus call UiMobile.enlarge(root) in
## _ready: on mobile builds buttons/labels get touch-friendly sizes and menu
## containers are widened. Desktop layouts stay pixel-identical (no-op).
## Logic only - no asset paths.
class_name UiMobile
extends RefCounted

const BUTTON_FONT := 38
const LABEL_FONT := 30
const MIN_BUTTON_HEIGHT := 84.0
const OPTION_FONT := 30
const OPTION_MIN_HEIGHT := 56.0
const CHECK_FONT := 30
const CHECK_MIN_HEIGHT := 64.0
## Widening factor for centered menu containers (buttons column, panels).
const CONTAINER_GROW := 1.8

## Desktop testing aid: run with `++ --mobile-ui` to preview phone layout.
static func is_mobile() -> bool:
	return OS.has_feature("mobile") \
			or OS.get_cmdline_user_args().has("--mobile-ui")


## Enlarge every Button / small Label / Slider under root for touch input.
static func enlarge_controls(root: Node) -> void:
	if not is_mobile():
		return
	_walk(root)


## Widen a horizontally-centered container around its anchor point.
static func widen(container: Control) -> void:
	if not is_mobile():
		return
	var anchor_x := (container.anchor_left + container.anchor_right) * 0.5
	var parent_w := container.get_parent_area_size().x
	if parent_w <= 0.0:
		parent_w = 1920.0
	var center := anchor_x * parent_w + (container.offset_left + container.offset_right) * 0.5
	var half_w := (container.offset_right - container.offset_left) * 0.5 * CONTAINER_GROW
	container.offset_left = center - half_w - anchor_x * parent_w
	container.offset_right = center + half_w - anchor_x * parent_w


static func _walk(node: Node) -> void:
	var option := node as OptionButton
	if option != null:
		option.add_theme_font_size_override("font_size", OPTION_FONT)
		option.custom_minimum_size.y = maxf(option.custom_minimum_size.y, OPTION_MIN_HEIGHT)
	var check := node as CheckButton
	if check != null:
		check.add_theme_font_size_override("font_size", CHECK_FONT)
		check.custom_minimum_size.y = maxf(check.custom_minimum_size.y, CHECK_MIN_HEIGHT)
	var btn := node as Button
	if btn != null:
		btn.add_theme_font_size_override("font_size", BUTTON_FONT)
		btn.custom_minimum_size.y = maxf(btn.custom_minimum_size.y, MIN_BUTTON_HEIGHT)
	else:
		var slider := node as HSlider
		if slider != null:
			slider.custom_minimum_size.y = 48
		else:
			var label := node as Label
			if label != null:
				var size := label.get_theme_font_size("font_size")
				if size > 0 and size <= 26:
					label.add_theme_font_size_override("font_size", LABEL_FONT)
	for child in node.get_children():
		_walk(child)
