extends Control
## A gladiator's health: a gold-framed bar in the gladiator's colour. The bar drops at once
## when hit, leaving a pale strip that shows how much was lost before it follows.

## Colour of the bar: the same as the gladiator's plume.
@export var accent := Color(0.1, 0.72, 1.0)
## Name shown over the bar.
@export var title := "YOU"
## True for the bar on the right side of the screen, which drains the other way.
@export var mirrored := false

const MAX_HEALTH := 100.0
const GOLD := Color(0.66, 0.53, 0.27)
const PARCHMENT := Color(0.93, 0.88, 0.76)
const BAR_TOP := 44.0
const BAR_HEIGHT := 30.0
const INSET := 5.0

var _frame := StyleBoxFlat.new()
var _fill: Panel
var _lost: Panel
var _shown := 1.0
var _change: Tween

@onready var label: Label = $Label


func _ready() -> void:
	_frame.bg_color = Color(0.02, 0.03, 0.05, 0.88)
	_frame.border_color = GOLD
	_frame.set_border_width_all(2)
	_frame.set_corner_radius_all(10)
	_frame.corner_detail = 1
	_frame.shadow_color = Color(0, 0, 0, 0.5)
	_frame.shadow_size = 8
	var frame := _panel(self, _frame)
	frame.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	frame.offset_top = BAR_TOP
	frame.offset_bottom = BAR_TOP + BAR_HEIGHT

	var inside := Control.new()
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(inside)
	inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(INSET))
	_lost = _panel(inside, _flat(Color(1.0, 0.93, 0.8)))
	_fill = _panel(inside, _flat(accent))
	# A pale band along the top of the bar, so it looks rounded rather than flat.
	var sheen := _panel(_fill, _flat(Color(1, 1, 1, 0.22)))
	sheen.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	sheen.offset_bottom = (BAR_HEIGHT - INSET * 2.0) * 0.4
	for bar in [_lost, _fill]:
		bar.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# A notch at every ten points of health.
	for notch in range(1, 10):
		var line := ColorRect.new()
		line.color = Color(0, 0, 0, 0.45)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		inside.add_child(line)
		line.anchor_left = notch / 10.0
		line.anchor_right = notch / 10.0
		line.anchor_bottom = 1.0
		line.offset_left = -1.0
		line.offset_right = 1.0

	var caption := Label.new()
	caption.text = title
	caption.add_theme_font_size_override("font_size", 28)
	caption.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.55))
	add_child(caption)
	label.add_theme_font_size_override("font_size", 34)
	for text: Label in [caption, label]:
		var number := text == label
		# The name sits at the screen edge and the number toward the middle.
		var at_right := mirrored != number
		text.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT if at_right else PRESET_TOP_LEFT)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if at_right else HORIZONTAL_ALIGNMENT_LEFT
		text.grow_horizontal = GROW_DIRECTION_BEGIN if at_right else GROW_DIRECTION_END
		text.offset_top = -4.0 if number else 2.0
		text.offset_left += -6.0 if at_right else 6.0
		text.offset_right += -6.0 if at_right else 6.0
	_show(_shown, _fill)
	_show(_shown, _lost)


## Sets the bar and the number to `health`, out of 100.
func show_health(health: int) -> void:
	label.text = str(health)
	label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.3) if health <= 30 else PARCHMENT)
	var share := clampf(health / MAX_HEALTH, 0.0, 1.0)
	if is_equal_approx(share, _shown):
		return
	var hit := share < _shown
	_shown = share
	if _change:
		_change.kill()
	_change = create_tween()
	_change.tween_method(_show.bind(_fill), _fill_share(_fill), share, 0.12)
	if hit:
		# The frame flashes, and the strip that was lost lingers before it drains.
		_frame.border_color = Color.WHITE
		_change.parallel().tween_property(_frame, "border_color", GOLD, 0.45)
		_change.tween_interval(0.25)
	_change.tween_method(_show.bind(_lost), _fill_share(_lost), share, 0.35)


func _fill_share(bar: Panel) -> float:
	return bar.anchor_right - bar.anchor_left


## Fills `share` of the bar, from the screen edge inward.
func _show(share: float, bar: Panel) -> void:
	bar.anchor_left = 1.0 - share if mirrored else 0.0
	bar.anchor_right = 1.0 if mirrored else share


func _panel(parent: Control, style: StyleBox) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _flat(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	style.corner_detail = 1
	return style
