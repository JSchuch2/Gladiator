extends CanvasLayer
## Escape pauses and resumes the match. Runs while the tree is paused.


func _ready() -> void:
	hide()
	%PlayButton.pressed.connect(_set_paused.bind(false))
	%ExitButton.pressed.connect(get_tree().quit)
	%OptionsButton.pressed.connect(_show_options.bind(true))
	$Root/OptionsMenu.closed.connect(_show_options.bind(false))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused


func _show_options(shown: bool) -> void:
	$Root/Buttons.visible = not shown
	$Root/OptionsMenu.visible = shown
