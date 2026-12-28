extends Node3D
## Wires the touch layer to the player and keeps the HUD thumb-sized on any screen.

@onready var _player: Player = $Player
@onready var _info: Label = $HUD/Info


func _ready() -> void:
	$HUD/TouchControls.looked.connect(_player.look)
	get_window().size_changed.connect(_fit_screen)
	_fit_screen()


func _fit_screen() -> void:
	var pixel_ratio := maxf(1.0, DisplayServer.screen_get_scale())
	# One HUD unit is one iPhone point, whatever the pixel density.
	get_window().content_scale_factor = pixel_ratio
	# Draw the 3D view at no more than 2x density; a 3x phone gains little from more.
	get_viewport().scaling_3d_scale = minf(1.0, 2.0 / pixel_ratio)


func _process(_delta: float) -> void:
	var at := _player.position
	_info.text = "Miami 87  test %s   %d fps   x %.1f  y %.1f  z %.1f" % [
		ProjectSettings.get_setting("application/config/version"),
		Engine.get_frames_per_second(), at.x, at.y, at.z]
