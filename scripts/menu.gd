extends Control
## Buttons shared by the main menu, the win screen and the lose screen.

const GAME := "res://scenes/game.tscn"


func _ready() -> void:
	%PlayButton.pressed.connect(get_tree().change_scene_to_file.bind(GAME))
	%ExitButton.pressed.connect(get_tree().quit)
	# Only the main menu has an options page.
	if has_node(^"OptionsMenu"):
		%OptionsButton.pressed.connect(_show_options.bind(true))
		$OptionsMenu.closed.connect(_show_options.bind(false))


func _show_options(shown: bool) -> void:
	$Buttons.visible = not shown
	$OptionsMenu.visible = shown
