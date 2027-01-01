extends Node
## Autoload. Stores the volume option between runs (was Unity's PlayerPrefs)
## and applies it to all audio through the Master bus.

const PATH := "user://settings.cfg"

var volume := 1.0:
	set(value):
		volume = clampf(value, 0.0, 1.0)
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(&"Master"), volume)


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) == OK:
		volume = config.get_value("options", "volume", 1.0)


func save() -> void:
	var config := ConfigFile.new()
	config.set_value("options", "volume", volume)
	config.save(PATH)
