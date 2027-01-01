extends Control
## Volume slider, shared by the main menu and the pause menu.

signal closed

@onready var slider: HSlider = $VolumeSlider


func _ready() -> void:
	slider.set_value_no_signal(Settings.volume)
	slider.value_changed.connect(_on_volume_changed)
	$BackButton.pressed.connect(closed.emit)


func _on_volume_changed(value: float) -> void:
	Settings.volume = value
	Settings.save()
