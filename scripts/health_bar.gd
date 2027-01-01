extends TextureRect
## Swaps the bar image and number to match a gladiator's health.

## Bar images from 0 to 100 health, in steps of 10.
@export var bars: Array[Texture2D]

@onready var label: Label = $Label


func show_health(health: int) -> void:
	texture = bars[floori(health / 10.0)]
	label.text = str(health)
